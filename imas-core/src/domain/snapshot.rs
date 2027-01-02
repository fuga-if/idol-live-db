//! マスタ DB の不変インメモリスナップショット (Phase 2 の中核)。
//!
//! 設計 (docs/SHARED_CORE_STUDY.md「インメモリスナップショット方式」):
//! - SQLite は永続の正 (CloudKit 同期の着地・UserMark 保全)。読み取りはここには来ない。
//! - 本構造体は起動時 + sync 後に outbound::sqlite_loader が一括構築する派生キャッシュ。
//!   不変なのでロック不要・メインスレッドから同期で読んで良い (µs 級)。
//! - 実測 (2026-08-25): 12万行ロード 61ms / +37MB / 全曲走査 268µs (Mac, release)。
//! - **user_marks (担当/お気に入り/メモ/回収) は載せない**。ユーザーデータは書き込みが
//!   頻繁でプラットフォーム側が正。必要な判定は解決済み id 集合を引数で受け取る
//!   (SongListFiltering と同じ流儀)。
//! - **song_videos も載せない**。コミュニティ投稿はローカル編集経路が
//!   スナップショット再ロードを促さない契約 (iOS CoreSnapshotManager の
//!   SnapshotInvalidatingSongWriting) で確定済みで、載せると「投稿直後に自分の投稿が
//!   見えない」回帰になる。読み取りは SQL 経路 (fallback) に残す。
//!
//! 索引は「クエリ関数が O(1)/O(log n) で入れる形」をロード時に前計算する。
//! 行の参照は Vec の添字 (u32) で持つ (String id の再引きを避ける)。
//! SQL 時代に毎回払っていた ORDER BY (sort_order 順・日付順・position 順) も
//! 構築時に一度だけ払い、クエリ側は前計算済みの並びをそのまま流す。
//!
//! ## Documents 専用の列・表 (Phase 3-5 引き継ぎ)
//! アプリ側マイグレーションが Documents DB にだけ足すもの。Bundle の master.sqlite には
//! 無いので、ローダが PRAGMA/sqlite_master で有無を動的検出し「あれば読む・無ければ既定値」:
//! - 列: events/shows の has_streaming・has_live_viewing、brands.icon_url → 無い DB では None。
//! - 表: event_releases → 無い DB では空 Vec。

use std::collections::{BTreeMap, HashMap, HashSet};
use crate::domain::display_language::tr;
use crate::domain::text_search_index::TextSearchIndex;

// 生テーブルの行型には serde を付けてある。ブラウザ (wasm) が
// `snapshot_build::build` で Snapshot を組めるように、行だけを配るため。
//
// ⚠️ 付いているのは**生テーブルの行だけ**で、`Snapshot` 本体には付けない。
//    Snapshot は逆引き索引と畳み済み索引 (派生データ) を抱えており、そのまま配ると
//    正データと派生データが二重に存在してズレても気づけない。派生は受け手側で
//    `build` を通して組み直すこと。

/// songs 全カラム。GRDB Record / Room Entity と同じ「Record = Entity 兼用」の現実的判断。
///
/// `Default` は**テストのときだけ**付ける。テストで「見たい列だけ書く」ための足場が要る
/// 一方、本番の生成経路 (`sqlite_loader` / `web_export::emit`) には付けてはいけない —
/// 列を足したときにコンパイラが構築漏れを叩くのが、この repo の列落ち対策の柱だから
/// (`is_collab` の事故がそれ)。`..Default::default()` で埋められるようになると、
/// 「本番経路が 1 箇所だけ既定値に落ちている」が型検査を素通りする。
#[cfg_attr(test, derive(Default))]
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct Song {
    pub id: String,
    pub title: String,
    pub title_kana: Option<String>,
    pub brand_id: Option<String>,
    pub song_type: Option<String>,
    pub release_date: Option<String>,
    pub duration_sec: Option<i64>,
    pub composer: Option<String>,
    pub lyricist: Option<String>,
    pub arranger: Option<String>,
    pub cd_series: Option<String>,
    pub cd_title: Option<String>,
    pub artwork_url: Option<String>,
    /// 試聴音源 (Apple の音源 URL)。**出面には配らない** ので、
    /// None のときはキーごと出さない (`web_export::emit::shippable_tables`)。
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub preview_url: Option<String>,
    pub apple_music_id: Option<String>,
    pub apple_music_album_id: Option<String>,
    pub isrc: Option<String>,
    /// 歌詞の在り処。**出面には配らない** (歌詞は D1 だけ = JASRAC 許諾の条件)。
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub lyrics_url: Option<String>,
    pub parent_song_id: Option<String>,
    pub singer_label: Option<String>,
    pub unit_name: Option<String>,
    pub unit_id: Option<String>,
    /// ユニットの版 (`unit_versions.id`)。同じユニットでも時期で顔ぶれが違うとき、
    /// どの版の曲かを指す。**出面には配らない** (`web_export::emit::shippable_song`)。
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub unit_version_id: Option<String>,
    pub series_group: Option<String>,
    pub jasrac_code: Option<String>,
    /// 合同曲 (コラボ曲) で、`brand_id` 以外に参加しているブランド (カンマ区切り)。
    /// events の `joint_brand_ids` と同じ形。**在籍の重なりでは入れない** —
    /// ML の曲に 765AS の面々が居るのも、876 の曲に秋月涼が居るのも合同ではない。
    pub joint_brand_ids: Option<String>,
    /// シリーズ横断の合同曲か。判断は人が持つ (原唱者のブランドから導くと、上の
    /// 「在籍の重なり」を合同と取り違える)。立てるなら `joint_brand_ids` も入れる。
    pub is_collab: bool,
    /// 音楽カードゲーム「KAMISABI」にこの曲のカードがあるか。
    ///
    /// KAMISABI はカード 1 枚 = 1 曲なので、収録は曲の真偽値で足りる
    /// (どのブランドのセットかは `brand_id` で分かる)。曲の性質ではなく
    /// **商品への収録**なので、データからは導けない。人が公式のカードリストを見て立てる。
    pub has_kamisabi_card: bool,
    /// 曲の補足 (自由文)。「ミリシタ 1 周年記念楽曲」のように、他の列では持てない
    /// 由来や位置づけを一文で書く。公式の出典があるものだけ入れる。無ければ `None`。
    pub note: Option<String>,
    /// 配信開始日 (YYYY-MM-DD)。`release_date` は初出 (ゲームへの実装・MV 公開・放送を含む)
    /// なので、配信はそれより後になることがある。分からなければ `None`。
    pub streaming_date: Option<String>,
    /// その曲が最初に収録された CD の発売日 (YYYY-MM-DD)。CD になっていなければ `None`。
    /// 画面に出す行は [`crate::domain::song_dates::song_date_rows`] が決める。
    pub cd_release_date: Option<String>,
    /// 初出が何だったか (「TVアニメ第14話 新OP」「ミリシタ実装」)。初出の行に添える。
    /// 公式の出典があるものだけ。無ければ `None` (ライブが初出の曲は公演名が自動で添わる)。
    pub first_appearance_note: Option<String>,
    /// テンポ (BPM)。曲の頭から並べた JSON の配列 (`[{"bpm":120,"sec":0},{"bpm":180,"sec":75}]`)。
    /// 書き方と読み方は [`crate::domain::song_tempo`]。分からなければ `None`。
    pub bpm: Option<String>,
}

/// idols 全カラム (Bundle スキーマ基準)。
///
/// Phase 2 では一覧・検索に要る主要カラムだけだったが、Phase 3 で idol 詳細
/// (fetchIdol) とフィルタ (星座・出身地・血液型) が乗るため全カラムに拡張した。
/// height/weight/bust/waist/hip は REAL 列なので f64 で持つ。
#[derive(Debug, Clone, Default, serde::Serialize, serde::Deserialize)]
pub struct Idol {
    pub id: String,
    pub brand_id: Option<String>,
    pub name: String,
    pub name_kana: Option<String>,
    pub name_romaji: Option<String>,
    pub color: Option<String>,
    pub sort_order: Option<i64>,
    pub birthday: Option<String>,
    pub blood_type: Option<String>,
    pub height: Option<f64>,
    pub weight: Option<f64>,
    pub birth_place: Option<String>,
    pub age: Option<i64>,
    pub bust: Option<f64>,
    pub waist: Option<f64>,
    pub hip: Option<f64>,
    pub constellation: Option<String>,
    pub hobbies: Option<String>,
    pub talents: Option<String>,
    pub description: Option<String>,
    pub gender: Option<String>,
    pub handedness: Option<String>,
    pub family_name: Option<String>,
    pub given_name: Option<String>,
    pub nickname: Option<String>,
    pub debut_date: Option<String>,
    pub attribute: Option<String>,
    pub is_external: bool,
    pub aliases: Option<String>,
    /// 属性をさらに分けたサブ属性 (ミリシタ BATTLE OF THEATER の `pretty` 等)。
    /// 値と表示名は [`crate::domain::idol_attributes`]。
    #[serde(default)]
    pub sub_attribute: Option<String>,
}

impl Idol {
    /// 公式順 (`sort_order`) の並べ替えキー。NULL のアイドルは末尾に置く (Q-07)。
    pub fn official_order_key(&self) -> i64 {
        self.sort_order.unwrap_or(i64::MAX)
    }
}

/// シリーズ全体の合同曲の `songs.brand_id` (VOY@GER・なんどでも笑おう・→→→SP など)。
///
/// どれか 1 ブランドを主にすると、色・ブランド名・集計がそのブランドの曲になってしまう
/// (以前は全部 `765as` だった)。**`brands` 表に行は無い** — 行を作るとアイドル・ライブ・
/// クイズなどのブランドの並びすべてに、中身の無い「合同」が出る。だから色は無し (ニュートラル) に
/// 落ち、名前が要る曲の画面だけが [`joint_brand`] を使う。
/// 参加ブランドは **765AS も含めて全部** `joint_brand_ids` に書く。
///
/// `is_collab` とは別物: 765AS の曲の Remix に他ブランドが参加したものは、合同曲の札が付いても
/// 主ブランドは 765AS のまま。
pub const JOINT_BRAND_ID: &str = "joint";

/// 合同曲の区分を、ブランドと同じ形で (曲の画面の名前と、曲の集計の 1 行に使う)。
pub fn joint_brand() -> Brand {
    Brand {
        id: JOINT_BRAND_ID.to_string(),
        name: tr("合同曲").to_string(),
        short_name: tr("合同").to_string(),
        color: None,
        // アイマス他 (90) の次、カバー・外部 (`brands` の 99) の前。
        sort_order: 95,
        icon_url: None,
    }
}

/// 「カバー・外部」の区分 (カバー曲・ほかの作品の曲・ほかの作品が主役の催し)。`brands` 表に行がある。
pub const OUTSIDE_BRAND_ID: &str = "other";

/// 「アイマス他」の区分。アイドルマスターだが、どのブランドにも入らないもの
/// (.KR・ゼノグラシア・シリーズ全体の催しなど)。
///
/// 前は [`OUTSIDE_BRAND_ID`] に一緒に入っていて、既定の一覧で隠れていた。こちらは隠さない。
/// **`brands` 表に行は無い** ([`JOINT_BRAND_ID`] と同じ)。合同と違ってライブとユニットもこの区分に
/// なるので、使う行が 1 つでもあれば [`build`](crate::domain::snapshot_build::build) が
/// [`inside_brand`] を [`Snapshot::brands`] に足す。アイドルは居ないので、アイドルの並びと
/// クイズ・担当ブランドが使う `brand_records` には入れない。
pub const INSIDE_BRAND_ID: &str = "imas";

/// 「アイマス他」の区分を、ブランドと同じ形で。
pub fn inside_brand() -> Brand {
    Brand {
        id: INSIDE_BRAND_ID.to_string(),
        name: tr("アイマス他").to_string(),
        short_name: tr("アイマス他").to_string(),
        color: None,
        // 学マスなどのブランドの次。
        sort_order: 90,
        icon_url: None,
    }
}

/// 1 つのブランドではなく寄せ集めの区分か。ブランドを選ぶ遊びやお題・担当ブランドには出さない。
pub fn is_mixed_brand(brand_id: &str) -> bool {
    brand_id == OUTSIDE_BRAND_ID || brand_id == INSIDE_BRAND_ID
}

impl Song {
    /// 参加ブランドを順に (`brand_id` が先頭、続いて `joint_brand_ids`)。
    /// 合同曲の [`JOINT_BRAND_ID`] は参加ブランドではないので含めない。
    pub fn brand_ids(&self) -> impl Iterator<Item = &str> {
        self.brand_id
            .as_deref()
            .into_iter()
            .chain(split_csv(self.joint_brand_ids.as_deref()))
            .filter(|b| !b.is_empty() && *b != JOINT_BRAND_ID)
    }

    /// そのブランドの曲一覧に出るか。**合同曲は参加ブランド全部に出る**
    /// (VOY@GER は 765AS の一覧にもシンデレラの一覧にも出る)。
    /// [`JOINT_BRAND_ID`] を渡すと合同曲だけに当たる。
    pub fn belongs_to_brand(&self, brand_id: &str) -> bool {
        self.brand_id.as_deref() == Some(brand_id) || self.brand_ids().any(|b| b == brand_id)
    }

    /// 選んだブランドのどれかの曲一覧に出るか ([`Self::belongs_to_brand`] の複数版)。
    pub fn belongs_to_any_brand(&self, brand_ids: &HashSet<&str>) -> bool {
        brand_ids.iter().any(|b| self.belongs_to_brand(b))
    }
}

/// マスタのカンマ区切りの複数値 (`joint_brand_ids` / `aliases`) を割る。前後の空白と
/// 空要素は捨てる (`"ml, cg,"` → `ml` / `cg`)。
///
/// 割り方は**ここ 1 つ** (L-3)。曲・イベントの参加ブランド、Web の別名と合同ブランド、
/// 出席表の母集団がここを通る。呼び出し側ごとに書くと空白の扱いが揃わず、
/// 「別名が 1 つだけ空文字になる」「`ml, cg` の ` cg` がどのブランドにも当たらない」が起きる。
pub fn split_csv(raw: Option<&str>) -> impl Iterator<Item = &str> {
    raw.unwrap_or_default().split(',').map(str::trim).filter(|b| !b.is_empty())
}

impl Event {
    /// 参加ブランドを順に (`brand_id` が先頭、続いて合同の追加ブランド)。
    pub fn brand_ids(&self) -> impl Iterator<Item = &str> {
        self.brand_id
            .as_deref()
            .into_iter()
            .chain(split_csv(self.joint_brand_ids.as_deref()))
    }

    /// 合同ライブか (追加ブランドが 1 つでもある)。一覧のリードバーを虹色にする根拠。
    pub fn is_joint(&self) -> bool {
        split_csv(self.joint_brand_ids.as_deref()).next().is_some()
    }
}

/// 表示用の短い名: nickname > given_name > name。空文字は「無い」扱い。
///
/// アバターのモノグラム (iOS `ImasAvatar` / Android) に出す文字。Web は丸を置かないので使わない。
/// **規則はここ 1 つ**で、iOS/Android は `inbound::idol_queries::idol_short_name` 越しに
/// これを呼ぶ (以前は Swift に同じ規則が手書きされ、Android には無かった)。
/// 推測はせず、DB の列の値をそのまま信じる。
pub fn idol_short_name<'a>(
    name: &'a str,
    given_name: Option<&'a str>,
    nickname: Option<&'a str>,
) -> &'a str {
    [nickname, given_name]
        .into_iter()
        .flatten()
        .find(|candidate| !candidate.is_empty())
        .unwrap_or(name)
}

/// 1 行に収まるとみなす字数。ティアー表の札 (幅 60・11pt) に全角で入る数。
const NAME_LINE_CHARS: usize = 5;
/// 少し縮めれば 1 行に入るとみなす字数。
const NAME_LINE_CHARS_SHRUNK: usize = 7;

/// 幅の狭い札に氏名を最後まで出すための行の分け方 (1 行か 2 行)。つなげると元の氏名に戻る (空白で割った所を除く)。
///
/// - 空白があれば、最初の空白で姓と名に割る (韓国語・英語など)。
/// - 無ければ 5 字まで 1 行。6 字からは、名 (given_name、無ければ nickname) の境目か「・」「=」の後ろで割る。
/// - 割れない名前は 7 字まで 1 行のまま (出す側が少し縮める)。割っても片方が 7 字を超えるなら、真ん中で割る。
///
/// 端末ごとの折り返しに任せると、語の途中で切れたり 1 字だけ次の行に残ったりするので、行はここで決める。
pub fn idol_name_lines(name: &str, given_name: Option<&str>, nickname: Option<&str>) -> Vec<String> {
    let name = name.trim();
    if let Some((family, given)) = name.split_once([' ', '\u{3000}']) {
        return vec![family.to_string(), given.trim_start().to_string()];
    }
    let chars = |s: &str| s.chars().count();
    if chars(name) <= NAME_LINE_CHARS {
        return vec![name.to_string()];
    }
    let by_part = [given_name, nickname]
        .into_iter()
        .flatten()
        .filter(|part| !part.is_empty() && *part != name)
        .find_map(|part| {
            let cut = if name.ends_with(part) { name.len() - part.len() } else { name.strip_prefix(part).map(|_| part.len())? };
            // 「イヴ・サンタクロース」の「・」は、行の頭ではなく前の行の終わりに置く。
            let mark = name[cut..].chars().next().filter(|c| matches!(c, '・' | '=' | '＝'));
            Some(cut + mark.map_or(0, char::len_utf8))
        });
    let by_mark = || name.char_indices().find(|(_, c)| matches!(c, '・' | '=' | '＝')).map(|(i, c)| i + c.len_utf8());
    let cut = by_part.or_else(by_mark).filter(|&cut| cut < name.len());
    match cut.map(|cut| name.split_at(cut)) {
        Some((a, b)) if chars(a).max(chars(b)) <= NAME_LINE_CHARS_SHRUNK => vec![a.to_string(), b.to_string()],
        _ if chars(name) <= NAME_LINE_CHARS_SHRUNK => vec![name.to_string()],
        _ => {
            let half = name.char_indices().nth(chars(name).div_ceil(2)).map_or(name.len(), |(i, _)| i);
            vec![name[..half].to_string(), name[half..].to_string()]
        }
    }
}

impl Idol {
    /// [`idol_short_name`] をこの行に当てたもの。
    pub fn short_name(&self) -> &str {
        idol_short_name(&self.name, self.given_name.as_deref(), self.nickname.as_deref())
    }
}

#[cfg(test)]
mod brand_ids_tests {
    use super::*;

    /// 曲の参加ブランドも同じ割り方 (以前は空白を trim せず ` cg` がどのブランドにも当たらなかった)。
    #[test]
    fn song_joint_brands_are_trimmed_like_events() {
        let song = Song {
            brand_id: Some("765as".into()),
            joint_brand_ids: Some("ml, cg ,".into()),
            ..Default::default()
        };
        assert_eq!(song.brand_ids().collect::<Vec<_>>(), ["765as", "ml", "cg"]);
        assert!(song.belongs_to_brand("cg"));
    }

    #[test]
    fn a_series_wide_song_belongs_to_every_participant_but_to_no_main_brand() {
        let song = Song {
            brand_id: Some(JOINT_BRAND_ID.into()),
            joint_brand_ids: Some("765as,cg".into()),
            ..Song::default()
        };
        assert_eq!(song.brand_ids().collect::<Vec<_>>(), ["765as", "cg"], "合同は参加ブランドではない");
        assert!(song.belongs_to_brand("765as") && song.belongs_to_brand("cg") && song.belongs_to_brand(JOINT_BRAND_ID));
        assert!(!song.belongs_to_brand("ml"));
    }
}

#[cfg(test)]
mod idol_short_name_tests {
    use super::*;

    fn idol(name: &str, given_name: Option<&str>, nickname: Option<&str>) -> Idol {
        Idol {
            name: name.to_string(),
            given_name: given_name.map(str::to_string),
            nickname: nickname.map(str::to_string),
            ..Idol::default()
        }
    }

    #[test]
    fn prefers_nickname_then_given_name_then_name() {
        assert_eq!(idol("園田海未", Some("海未"), Some("うみちゃん")).short_name(), "うみちゃん");
        assert_eq!(idol("春日未来", Some("未来"), None).short_name(), "未来");
        assert_eq!(idol("ジュリア", None, None).short_name(), "ジュリア");
    }

    #[test]
    fn treats_an_empty_column_as_missing() {
        // DB に '' が入っていても「無い」として次の候補へ落ちる (Swift の実装と同じ)。
        assert_eq!(idol("亜夜", Some(""), Some("")).short_name(), "亜夜");
        assert_eq!(idol("最上静香", Some("静香"), Some("")).short_name(), "静香");
    }
}

#[cfg(test)]
mod idol_name_lines_tests {
    use super::*;

    fn lines(name: &str, given_name: Option<&str>, nickname: Option<&str>) -> Vec<String> {
        idol_name_lines(name, given_name, nickname)
    }

    #[test]
    fn names_with_a_space_break_there() {
        assert_eq!(lines("아마미 하루카", Some("하루카"), None), ["아마미", "하루카"]);
        assert_eq!(lines("호시이 미키", Some("미키"), None), ["호시이", "미키"]);
        assert_eq!(lines("아슬란=벨제뷔트 2세", None, None), ["아슬란=벨제뷔트", "2세"]);
        assert_eq!(lines("Haruka Amami", Some("Haruka"), None), ["Haruka", "Amami"]);
    }

    #[test]
    fn short_names_stay_on_one_line() {
        for name in ["天海春香", "ロコ", "周防桃子", "아나스타샤", "シャルロッ"] {
            assert_eq!(lines(name, None, None), [name]);
        }
    }

    #[test]
    fn long_japanese_names_break_between_family_and_given_names() {
        assert_eq!(lines("宮本フレデリカ", Some("フレデリカ"), None), ["宮本", "フレデリカ"]);
        assert_eq!(lines("エミリースチュアート", Some("エミリー"), None), ["エミリー", "スチュアート"]);
        assert_eq!(lines("平安名すみれ", None, Some("すみれ")), ["平安名", "すみれ"]);
        assert_eq!(lines("イヴ・サンタクロース", Some("イヴ"), None), ["イヴ・", "サンタクロース"]);
        assert_eq!(lines("イム・ユジン", Some("ユジン"), None), ["イム・", "ユジン"]);
        assert_eq!(lines("ウィーン・マルガレーテ", None, Some("メグ")), ["ウィーン・", "マルガレーテ"]);
    }

    #[test]
    fn names_without_a_good_break_still_show_every_character() {
        assert_eq!(lines("アナスタシア", None, None), ["アナスタシア"]);
        assert_eq!(lines("アスラン=ベルゼビュートⅡ世", None, None), ["アスラン=ベル", "ゼビュートⅡ世"]);
        assert_eq!(lines("アナスタシア", Some(""), Some("アナスタシア")), ["アナスタシア"]);
        assert_eq!(lines("", None, None), [""]);
    }
}

/// events 全カラム。
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct Event {
    pub id: String,
    pub brand_id: Option<String>,
    pub name: String,
    /// ライブ名の読み。漢字のライブ名をかなで引けるようにする (曲・アイドルと同じ扱い)。
    pub name_kana: Option<String>,
    pub event_type: String,
    /// 互換のため残置 (iOS Event と同じ注記)。新コードからは参照しない。
    pub is_streaming: bool,
    /// 互換のため残置。新コードからは参照しない。
    pub is_solo: bool,
    /// イベント種別 ("live"/"festival"/"release_event"/"radio"/"stream")。
    /// 回収判定の「リアルライブのみ」(live/festival) の絞り込みに使う。
    pub kind: String,
    /// **廃止・読まない。** チケット受付の日程は `ticket_sales` (このスナップショットの
    /// `ticket_sales` / `ticket_sales_by_event`) が正。DB の列自体は旧版アプリが
    /// CloudKit の Event レコードから読むために残っている (domain/ck_record_mapping.rs
    /// の `CkEventRow` はそのまま素通しする)。
    pub ticket_url: Option<String>,
    /// 合同ライブの追加ブランド ID (カンマ区切り)。nil なら単一ブランド。
    pub joint_brand_ids: Option<String>,
    /// Documents 専用列 (配信あり)。Bundle DB では常に None (列自体が無い)。
    pub has_streaming: Option<bool>,
    /// Documents 専用列 (ライブビューイングあり)。Bundle DB では常に None。
    pub has_live_viewing: Option<bool>,
}

/// shows 全カラム。event は events Vec の添字。
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct Show {
    pub id: String,
    /// 親イベント (events の添字)。FK 孤児はロード時に読み飛ばすので必ず有効。
    pub event: u32,
    pub name: String,
    /// YYYY-MM-DD。並びの前計算はすべてこの文字列順 (辞書順 = 日付順)。
    pub date: String,
    pub venue: Option<String>,
    pub venue_city: Option<String>,
    pub start_time: Option<String>,
    pub sort_order: i64,
    pub performer_type: Option<String>,
    pub venue_id: Option<String>,
    pub hall: Option<String>,
    pub stream_platform: Option<String>,
    /// 会場の形態 (`shows.venue_mode`)。NULL = 観客のいる会場。規則は
    /// [`crate::domain::event_detail_queries::counts_as_performance`]。
    pub venue_mode: Option<String>,
    /// Documents 専用列 (公演単位の配信有無)。Bundle DB では常に None。
    pub has_streaming: Option<bool>,
    /// Documents 専用列 (公演単位の LV 有無)。Bundle DB では常に None。
    pub has_live_viewing: Option<bool>,
}

impl Show {
    /// この公演の曲を披露として数えるか
    /// ([`crate::domain::event_detail_queries::counts_as_performance`])。
    pub fn counts_as_performance(&self) -> bool {
        crate::domain::event_detail_queries::counts_as_performance(
            self.performer_type.as_deref(),
            self.venue_mode.as_deref(),
        )
    }
}

/// setlist_items の行。show / song は各 Vec の添字。
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct SetlistItem {
    pub id: String,
    pub show: u32,
    pub song: u32,
    pub position: i64,
    pub section: Option<String>,
    pub notes: Option<String>,
    /// この披露限りのユニット表記 (恒常ユニットは songs.unit_name 側)。
    pub unit_name: Option<String>,
    /// 行の種類 (`setlist_items.kind`)。NULL = 出演者が歌った披露。
    /// [`SETLIST_KIND_PLAYBACK`] は DJ・BGM などの音源再生 (歌唱なし)の行。規則は [`SetlistItem::is_sung`]。
    pub kind: Option<String>,
}

/// `setlist_items.kind` の値: DJ タイムや BGM などの音源再生 (歌唱なし)の行。
/// セトリには並べるが、曲の披露には数えない。
pub const SETLIST_KIND_PLAYBACK: &str = "playback";

impl SetlistItem {
    /// 出演者がその場で歌った行か。`kind` が空でなければ (今は [`SETLIST_KIND_PLAYBACK`]、
    /// 将来ほかの「音源再生」の種類が増えても) 披露ではない。
    /// 公演そのものが披露に数えないもの ([`Show::counts_as_performance`]) とは別の軸で、
    /// 披露に数えるのは両方を満たす行だけ。
    pub fn is_sung(&self) -> bool {
        is_sung_kind(self.kind.as_deref())
    }
}

/// [`SetlistItem::is_sung`] の規則そのもの (列の値だけで決まる)。
pub fn is_sung_kind(kind: Option<&str>) -> bool {
    kind.map_or(true, |k| k.trim().is_empty())
}

/// units 全カラム。
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct Unit {
    pub id: String,
    pub brand_id: String,
    pub name: String,
    pub is_permanent: bool,
    pub name_alt: Option<String>,
    /// 読み。漢字のユニット名 (「可惜夜月」「星纏天女」) を かなで引くために持つ。
    /// 表記から機械的に起こせないので、入っているのは人が確かめた分だけ。
    pub name_kana: Option<String>,
}

/// brands 全カラム。
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct Brand {
    pub id: String,
    pub name: String,
    pub short_name: String,
    pub color: Option<String>,
    pub sort_order: i64,
    /// Documents 専用列。Bundle DB では常に None。
    pub icon_url: Option<String>,
}

/// 作詞・作曲・編曲の作家。
///
/// **読みを持つためだけに存在する。** 曲側のクレジット欄 (`songs.composer` 等) は
/// 「BNSI(中川浩二)／烏屋茶房」のような自由文字列で、そのままでは かなで引けない。
/// `credit_names` で人ごとに割った表記を鍵に、ここの `name_kana` を当てる。
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct Creator {
    pub id: String,
    /// `canonical_credit_key` を通した後の表記。
    pub name: String,
    pub name_kana: String,
    /// 曲側に現れる別表記 (改行区切り)。
    pub aliases: Option<String>,
}

/// venues 全カラム (会場マスタ)。VenueDirectory 相当の解決はクエリ層がメモリ上で行う。
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct Venue {
    pub id: String,
    /// 現行名。過去公演の表示当時名は venue_names 側。
    pub name: String,
    pub name_kana: Option<String>,
    pub prefecture: Option<String>,
    pub city: Option<String>,
    /// 検索用の別名 (改行区切り)。
    pub aliases: Option<String>,
    pub capacity: Option<i64>,
    pub sort_order: i64,
}

/// venue_names (会場の期間つき名称履歴)。venue は venues Vec の添字。
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct VenueName {
    pub id: String,
    pub venue: u32,
    pub name: String,
    pub valid_from: Option<String>,
    pub valid_to: Option<String>,
}

/// venue_halls (会場のホール/構成)。venue は venues Vec の添字。
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct VenueHall {
    pub id: String,
    pub venue: u32,
    pub name: String,
    pub capacity: Option<i64>,
}

/// staff 全カラム (アイドル本人ではない関係者。カレンダー誕生日用)。
/// brand_id は brands に無い id でも保持する (表示に FK 整合は不要なため)。
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct Staff {
    pub id: String,
    pub brand_id: String,
    pub name: String,
    pub name_kana: Option<String>,
    pub name_romaji: Option<String>,
    pub role: Option<String>,
    /// '--MM-DD' (年なし)。Idol.birthday と同じ形式。
    pub birthday: Option<String>,
    pub sort_order: i64,
}

/// anniversaries 全カラム (ブランド/アプリの記念日)。date は YYYY-MM-DD (年あり)。
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct Anniversary {
    pub id: String,
    pub brand_id: String,
    pub label: String,
    pub date: String,
    pub kind: String,
    pub sort_order: i64,
}

/// idol_voice_actors (期間つき CV 履歴)。idol は idols Vec の添字。
/// 現任は valid_to IS NULL。交代発表後・後任未定の間は現任が居ないこともある。
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct IdolVoiceActor {
    pub id: String,
    pub idol: u32,
    pub name: String,
    pub valid_from: Option<String>,
    pub valid_to: Option<String>,
}

/// event_releases (ライブ円盤。Documents 専用表)。event は events Vec の添字。
/// 公演単位の円盤なら show を持つ (イベント全体 BOX は None)。
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct EventRelease {
    pub id: String,
    pub event: u32,
    pub show: Option<u32>,
    pub product_type: String,
    pub title: String,
    pub catalog_number: Option<String>,
    pub release_date: Option<String>,
    pub jacket_url: Option<String>,
    pub purchase_url: Option<String>,
    pub sort_order: i64,
}

/// costumes 全カラム (ライブ衣装の目録)。
///
/// **画像は持たない。** 版権物を配らない方針なので、衣装は名前と出典で見分ける。
///
/// `unit_id` / `idol_id` は「誰のための衣装か」。両方 NULL なら公演の共通衣装、
/// `unit_id` があればその編成の衣装、`idol_id` があればその人のソロ衣装。
/// 「実際に誰が着たか」は [`CostumeWear`] 側にあり、ここは目録としての帰属だけ。
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct Costume {
    pub id: String,
    pub brand_id: Option<String>,
    pub name: String,
    pub name_kana: Option<String>,
    pub unit_id: Option<String>,
    pub idol_id: Option<String>,
    pub description: Option<String>,
    /// 出典 (公式サイト・公式物販ページ等)。二次情報しか無い衣装は入れない。
    pub source_url: Option<String>,
    pub sort_order: i64,
}

/// costume_wears (その公演で衣装が着られた記録)。
/// costume / show は各 Vec の添字、setlist_item / idol は分かっている時だけ。
///
/// **粗さをそのまま持てる形にしてある。** 衣装は「公演で使われたのは確かだが
/// どの曲かまでは分からない」ことが多いので、`setlist_item` が None の行を許す。
/// `idol` が None なら「その場の全員」= 共通衣装で、入っていればその人だけ
/// (同じ曲でユニットごとに違う衣装、という記録ができる)。
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct CostumeWear {
    pub id: String,
    pub costume: u32,
    pub show: u32,
    pub setlist_item: Option<u32>,
    pub idol: Option<u32>,
    pub sort_order: i64,
}

/// idol_facets の 1 行 (髪以外のアイドルの項目 1 値)。定義は [`crate::domain::idol_facets`]。
///
/// 複数値の項目は値ごとに 1 行。`origin` は `official` か `promoted` (タグの票から昇格した値)。
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct IdolFacetRow {
    pub id: String,
    pub idol_id: String,
    pub facet: String,
    pub value: String,
    pub origin: String,
    pub source_note: Option<String>,
    pub sort_order: i64,
}

/// idol_hairstyles の 1 行 (髪型 1 つぶん)。`styles` / `accessories` は複数値。
#[derive(Debug, Clone, Default, PartialEq, Eq, serde::Serialize, serde::Deserialize)]
pub struct IdolHairstyleRow {
    pub id: String,
    pub idol_id: String,
    /// 「基本」「セカンドヘア」「覚醒後」など。1 人の中で重複しない。
    pub label: String,
    pub is_main: bool,
    pub hair_color: Option<String>,
    pub hair_color_secondary: Option<String>,
    pub hair_length: Option<String>,
    pub styles: Vec<String>,
    pub bangs: Option<String>,
    pub accessories: Vec<String>,
    pub origin: String,
    pub source_note: Option<String>,
    pub sort_order: i64,
}

/// song_facets の 1 行 (曲の項目 1 値)。`song` は songs Vec の添字。定義は [`crate::domain::song_facets`]。
///
/// 1 曲の同じ項目に複数の値があり得る (収録ゲーム・タイアップなど)。並びは
/// [`Snapshot::song_facets`]、曲ごとの引き方は [`crate::domain::song_facets::facets_of_song`]。
///
/// `facet` / `value` / `date` 以外は、ブラウザに配る生テーブルでは落とす
/// (`web_export::emit::shippable_tables`)。落とした欄は行ごと書かれないよう、空なら省く。
#[derive(Debug, Clone, Default, PartialEq, Eq, serde::Serialize, serde::Deserialize)]
pub struct SongFacetRow {
    #[serde(default, skip_serializing_if = "String::is_empty")]
    pub id: String,
    pub song: u32,
    pub facet: String,
    pub value: String,
    /// その事実の日 (`YYYY-MM-DD` / `YYYY-MM` / `YYYY`)。分からなければ None。
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub date: Option<String>,
    /// `official` (公式で確かめた) / `reference` (二次情報)。ブラウザでは空 (配らない)。
    #[serde(default, skip_serializing_if = "String::is_empty")]
    pub origin: String,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub source_url: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub source_note: Option<String>,
    #[serde(default, skip_serializing_if = "is_zero")]
    pub sort_order: i64,
}

fn is_zero(v: &i64) -> bool {
    *v == 0
}

/// ticket_sales 全カラム。event は events Vec の添字。
///
/// `show_ids` は生の文字列 id のまま持つ (show 添字への解決はしない)。1 イベントの
/// 公演数は高々数桁で、行の総数も少ないので、逆引き索引を作るコストに見合わない。
/// 検査 ([`crate::domain::ticket_sales::validate_draft`]) 以外では文字列のまま
/// 「対象公演の短い名」を作るのに使う。
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct TicketSaleRow {
    pub id: String,
    pub event: u32,
    /// 空 = 全公演対象。
    pub show_ids: Vec<String>,
    pub kind: crate::domain::ticket_sales::TicketSaleKind,
    pub name: String,
    pub starts_at: Option<String>,
    pub ends_at: Option<String>,
    pub result_at: Option<String>,
    pub url: Option<String>,
    pub note: Option<String>,
    pub source_url: String,
    pub sort_order: i64,
}

/// 曲がサブスク・ストアで聴ける (買える) かの記録 1 行 (`song_streams`)。`song` は songs Vec の添字。
///
/// 行が無い = 未確認。`service` は `apple_music` / `itunes` / `spotify` / `youtube_music` /
/// `amazon_music` / `line_music`。`itunes` だけは「買える」の意味で、サブスクには数えない
/// (判定は [`crate::domain::song_streams`])。
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct SongStreamRow {
    pub song: u32,
    pub service: String,
    pub service_id: Option<String>,
    pub available: bool,
    /// 確かめた日 (`YYYY-MM-DD`)。
    pub checked_at: String,
}

/// 配信のアーカイブ (見逃し配信) の期間。`show_tickets` のうち `archive_starts_at` /
/// `archive_ends_at` のどちらかが入った券種だけを持つ (価格は要らない)。`show` は shows Vec の添字。
///
/// 同じ公演に期間の同じ券種 (DAY1 のみ / 通し 等) が並ぶことがあるので、まとめ方は
/// [`crate::domain::stream_archives`] が決める。
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct ShowArchiveRow {
    pub ticket_id: String,
    pub show: u32,
    pub archive_starts_at: Option<String>,
    pub archive_ends_at: Option<String>,
}

/// 曲→歌唱者リンク。`idol` は idols Vec の添字。
#[derive(Debug, Clone)]
pub struct SongArtistLink {
    pub idol: u32,
    pub role: String,
}

/// アイドル→曲リンク (song_artists の逆引き)。`song` は songs Vec の添字。
/// role を持つのは fetchIdolSongs(role:) 相当の role 絞り込みを O(links) で行うため。
#[derive(Debug, Clone)]
pub struct IdolSongLink {
    pub song: u32,
    pub role: String,
}

/// 公演→出演者リンク (show_cast)。`idol` は idols Vec の添字。
/// cast_role は 'member' / 'lead' / 'guest' (スキーマ既定 'member')。
#[derive(Debug, Clone)]
pub struct ShowCastLink {
    pub idol: u32,
    pub cast_role: String,
}

/// 公演でアイドルを演じた人 (show_cast_performers)。`idol` は idols Vec の添字。
///
/// **声優以外が演じたときだけ行がある** (舞台の俳優など)。行が無ければ演者は
/// 公演日の CV。決め方は `event_detail_queries::show_performer` の 1 か所。
#[derive(Debug, Clone)]
pub struct ShowCastPerformer {
    pub idol: u32,
    pub name: String,
}

/// ブランド→所属アイドルリンク (idol_brands)。`idol` は idols Vec の添字。
/// is_external の除外や DISTINCT はクエリ層の責務 (リンクは表の生データを保つ)。
#[derive(Debug, Clone)]
pub struct BrandMemberLink {
    pub idol: u32,
    pub is_primary: bool,
}

/// アイドル→所属ブランドリンク (idol_brands の逆引き)。`brand` は brands Vec の添字。
#[derive(Debug, Clone)]
pub struct IdolBrandLink {
    pub brand: u32,
    pub is_primary: bool,
}

/// 不変スナップショット本体。構築は outbound::sqlite_loader のみが行う。
///
/// 「◯◯_by_△△」の Vec は △△ 側と同じ添字で並ぶ逆引き索引。各索引の並び順は
/// SQL 時代の ORDER BY を構築時に前計算したもの (各フィールドの doc に明記)。
/// SQL では未規定だった同順位の並びは、添字を最終キーに使って決定的にしてある
/// (プラットフォーム間で同一結果を返すことが共有コアの目的なので、非決定性は残さない)。
#[derive(Debug, Default)]
pub struct Snapshot {
    pub songs: Vec<Song>,
    pub idols: Vec<Idol>,
    pub events: Vec<Event>,
    pub shows: Vec<Show>,
    pub setlist_items: Vec<SetlistItem>,
    pub units: Vec<Unit>,
    pub brands: Vec<Brand>,
    pub creators: Vec<Creator>,
    /// 作家の読み・別表記を畳んだ検索用の綴り列 (`creators` と同じ並び)。
    /// 打鍵ごとに組み直さないよう読み込み時に 1 回だけ作る。
    pub creator_spellings: Vec<Vec<String>>,

    // ---- 検索用の畳み済み索引 (それぞれ対応する Vec と同じ並び) ----
    //
    // 打鍵ごとに全行を舐める経路のためだけに持つ。行ごとに畳むと 1 文字ごとに
    // `char::to_lowercase` が走り、3,154 曲の走査で 7.4ms かかっていた
    // (畳み済みなら 0.6ms)。読み込みは元々 DB を全件読む処理なので、
    // ここで 1 回畳むぶんは誤差に収まる。
    //
    // 何を綴りに入れたかは各フィールドの注記が正本。増やすときは
    // **その列を見ている検索がどれか**を確かめること (綴りを足すと当たる語が増える)。
    /// 曲: title / title_kana。
    pub song_search: Vec<TextSearchIndex>,
    /// アイドル (横断検索): name / name_kana **だけ**。
    ///
    /// ピッカー用の `idol_picker_search` とは対象が違う。横断検索は元 SQL から
    /// 名前と読みしか見ておらず、ここに CV 名や別名を混ぜると「はるか」で
    /// 佳村はるか がCVのアイドルまで並ぶ (実際に混ぜて照合テストが落ちた)。
    pub idol_search: Vec<TextSearchIndex>,
    /// アイドル (ピッカー): name / name_kana / name_romaji / aliases + CV 名。
    /// 出演者を選ぶ場面では声優名で探すのが主要な導線なので、あえて広く取る。
    pub idol_picker_search: Vec<TextSearchIndex>,
    /// ライブ: name / name_kana。
    pub event_search: Vec<TextSearchIndex>,
    /// 公演の会場 (生文字列) だけ。ライブ検索が公演ごとに見る唯一の列。
    ///
    /// 公演名を混ぜていないのは、元 SQL のライブ検索が `sh.venue` しか見ないから。
    /// 公演名で引くのは公演ピッカー (`search_shows_with_event_name`) の役目で、
    /// あちらは「公演名 or ライブ名」という別の組み合わせを見る。
    /// 会場マスタ側の綴り (読み・旧名) は `venue_search`。
    pub show_venue_search: Vec<TextSearchIndex>,
    /// 会場: name / name_kana / aliases (改行区切りを 1 行ずつ)。
    pub venue_search: Vec<TextSearchIndex>,
    /// 曲の「どういう曲か」の説明文の索引 (`songs` と同じ並び)。初めて引いたときに作る
    /// ([`crate::domain::song_profile::profile_search`])。
    pub song_profile_search: std::sync::OnceLock<Vec<TextSearchIndex>>,
    /// ユニット: name / name_kana / name_alt。
    ///
    /// ユニットは長らく畳み済み索引を持たず、引く側が行ごとに畳んでいた。
    /// 名前解決 (`domain::entity_resolution`) は 1 語につき 1,539 件を舐めるので、
    /// 他の一覧と同じ規約 (読み込み時に 1 回だけ畳む) に揃える。
    pub unit_search: Vec<TextSearchIndex>,
    /// ブランド: id / name / short_name / 通称 (`brand_label::brand_nicknames`)。
    ///
    /// **略称と通称を入れるのが要点。**「ミリオン」は `short_name`、「デレマス」は通称にしか無く
    /// (`name` は `THE IDOLM@STER MILLION LIVE!`)、正式名だけ見ていると
    /// 人が実際に使う呼び方で 1 件も当たらない。id ("ml") も綴りに入れて、
    /// LLM が語彙表から拾った id をそのまま投げても当たるようにする。
    pub brand_search: Vec<TextSearchIndex>,
    /// 表示する言語の表記に置き換えた名前の、DB の表記。日本語で出しているときは空。
    pub original_names: crate::domain::name_translations::OriginalNames,
    pub venues: Vec<Venue>,
    /// 並びはテーブル出現順 (SQL 時代の fetchAll も ORDER BY なし)。
    pub venue_names: Vec<VenueName>,
    /// 並びはテーブル出現順。
    pub venue_halls: Vec<VenueHall>,
    /// 並びはテーブル出現順。カレンダーの誕生日抽出はクエリ層が
    /// birthday 有無で絞る (SQL 時代も ORDER BY なし + Swift 側ソート)。
    pub staff: Vec<Staff>,
    pub anniversaries: Vec<Anniversary>,
    pub idol_voice_actors: Vec<IdolVoiceActor>,
    /// 衣装の目録。並びはテーブル出現順 (表示順は `costume_order`)。
    pub costumes: Vec<Costume>,
    /// 着用記録。並びはテーブル出現順 (表示順は各逆引き索引)。
    pub costume_wears: Vec<CostumeWear>,
    /// チケット受付。並びはテーブル出現順 (表示順は `ticket_sales_by_event`)。
    pub ticket_sales: Vec<TicketSaleRow>,
    /// 配信のアーカイブ期間。並びは (show 添字, ticket_id)。
    pub show_archives: Vec<ShowArchiveRow>,
    /// サブスク・ストアの記録 (`song_streams`)。並びはテーブル出現順 (曲ごとは `streams_by_song`)。
    pub song_streams: Vec<SongStreamRow>,
    /// アイドルの項目 (idol_facets)。並びは (idol_id, facet, sort_order, id)。表が無い DB では空。
    pub idol_facets: Vec<IdolFacetRow>,
    /// idols と同じ添字。そのアイドルの項目行 (idol_facets 添字群)。
    pub idol_facets_by_idol: Vec<Vec<u32>>,
    /// アイドルの髪型 (idol_hairstyles)。並びは (idol_id, sort_order, id)。表が無い DB では空。
    pub idol_hairstyles: Vec<IdolHairstyleRow>,
    /// idols と同じ添字。そのアイドルの髪型 (idol_hairstyles 添字群)。
    pub idol_hairstyles_by_idol: Vec<Vec<u32>>,
    /// 曲の項目 (song_facets)。並びは (曲の添字, facet, sort_order, id)。表が無い DB では空。
    pub song_facets: Vec<SongFacetRow>,
    /// songs と同じ添字。その曲の項目行 (song_facets 添字群。並びは song_facets と同じ)。
    /// 行を直に読むなら [`crate::domain::song_facets::facets_of_song`]。
    pub facets_by_song: Vec<Vec<u32>>,
    /// Documents 専用表。表が無い DB (Bundle) では空。
    pub event_releases: Vec<EventRelease>,
    /// meta 表 (key → value)。value が NULL の行は載せない
    /// (SQL 時代の getValue も NULL と行なしを区別せず nil を返していた)。
    pub meta: BTreeMap<String, String>,

    /// songs と同じ添字。リンクは idol の sort_order 順に格納済み
    /// (SQL 時代の `ORDER BY i.sort_order` を構築時に前計算)。
    pub artists_by_song: Vec<Vec<SongArtistLink>>,
    /// idols と同じ添字。song_artists の逆引き (role つき)。
    /// release_date 降順 (SQL 時代の fetchIdolSongs `ORDER BY s.release_date DESC`)。
    /// NULL の release_date は末尾 (SQLite の DESC と同じ NULLS LAST)。
    pub songs_by_idol: Vec<Vec<IdolSongLink>>,
    /// songs と同じ添字。setlist_items における披露回数
    /// (= setlist_items_by_song の各長さ。二重集計しないよう構築時に導出)。
    pub performance_counts: Vec<u32>,

    /// events と同じ添字。配下 show の添字を (date ASC, sort_order ASC) で格納
    /// (iOS fetchShows(eventId:) の `.order(date, sort_order)` と同じ)。
    pub shows_by_event: Vec<Vec<u32>>,
    /// shows と同じ添字。セトリ項目の添字を position 昇順で格納。
    pub setlist_items_by_show: Vec<Vec<u32>>,
    /// songs と同じ添字。披露履歴 (fetchSongPerformanceHistory) の表示順:
    /// show.date DESC。SQL では同日内が未規定だったので、同日は
    /// (show.sort_order ASC, position ASC) で決定的にしてある。
    /// **披露に数えない公演 (上映会・配信だけのライブ。`Show::counts_as_performance`) の行は入らない**。
    pub setlist_items_by_song: Vec<Vec<u32>>,
    /// songs と同じ添字。[`Self::setlist_items_by_song`] と同じ並びで、**披露に数えない公演の行も含む**。
    /// 「このライブで歌われた曲」のような、数えるのでなく引き当てる用途だけに使う。
    pub all_setlist_items_by_song: Vec<Vec<u32>>,
    /// setlist_items と同じ添字。その披露がその曲の何回目か (この DB に載っている範囲で
    /// 最古が 1)。時系列は setlist_items_by_song の並びの逆 (同日内は公演の並び・曲順の昇順)。
    /// 「初披露」= 1。曲ページの「N 回目」と公演ページの「初披露」札が同じ数を見る。
    /// 上映会の行は披露でないので 0。
    pub ordinal_by_item: Vec<u32>,
    /// setlist_items と同じ添字。その披露の歌唱メンバー (setlist_performers)。
    /// idol の sort_order 順。
    pub performers_by_item: Vec<Vec<u32>>,
    /// idols と同じ添字。setlist_performers の逆引き (歌った setlist_item 添字群)。
    /// setlist_items_by_song と同じ (show.date DESC) 順 — fetchIdolSongHistory /
    /// fetchIdolPerformedSongs が新しい順で走査するため。
    pub performed_items_by_idol: Vec<Vec<u32>>,

    /// shows と同じ添字。show_cast の出演者リンク。idol の sort_order 順。
    pub cast_by_show: Vec<Vec<ShowCastLink>>,
    /// idols と同じ添字。show_cast の逆引き (出演した show 添字群)。show.date DESC。
    pub cast_shows_by_idol: Vec<Vec<u32>>,
    /// shows と同じ添字。その公演でアイドルを演じた声優以外の人 (show_cast_performers)。
    /// 並びは idol 添字順 (1 公演 1 アイドル 1 行なので探すだけ)。
    pub cast_performers_by_show: Vec<Vec<ShowCastPerformer>>,

    /// units と同じ添字。メンバー idol 添字を sort_order 順で格納。
    pub members_by_unit: Vec<Vec<u32>>,
    /// units と同じ添字。そのユニットで歌うときのアイドルの色 (idol 添字, `#RRGGBB`)。
    /// 色の決まっているメンバーだけ。idol 添字の昇順。
    pub member_colors_by_unit: Vec<Vec<(u32, String)>>,
    /// idols と同じ添字。所属ユニット添字を unit.name 昇順で格納
    /// (iOS fetchIdolUnits の `ORDER BY u.name`。BINARY 照合 = バイト列比較で一致)。
    pub units_by_idol: Vec<Vec<u32>>,
    /// units と同じ添字。songs.unit_id によるユニット持ち曲。release_date 昇順
    /// (iOS fetchUnitSongs の `.order(release_date)`。NULL は先頭 = SQLite ASC と同じ)。
    pub songs_by_unit: Vec<Vec<u32>>,

    /// songs と同じ添字。この曲を親 (parent_song_id) とする派生曲の添字群。
    /// (title_kana, title) 昇順 — fetchVariantSongs の family 表示順
    /// (根が先頭・続いて子が 50 音順) の「子」の部分を前計算したもの。
    pub variants_by_song: Vec<Vec<u32>>,

    /// brands と同じ添字。所属アイドルリンク (idol_brands)。idol の sort_order 順。
    /// is_external の除外・DISTINCT はクエリ層 (fetchIdols(brandId:) 相当) で行う。
    pub idols_by_brand: Vec<Vec<BrandMemberLink>>,
    /// idols と同じ添字。idol_brands の逆引き。brand の sort_order 順。
    pub brands_by_idol: Vec<Vec<IdolBrandLink>>,

    /// idols と同じ添字。CV 履歴 (idol_voice_actors 添字群) を
    /// `IFNULL(valid_from,'') DESC` 順で格納 (fetchVoiceActorHistory の表示順)。
    /// 現任解決 (fetchCurrentVoiceActor) は `current_voice_actor()` で先頭一致を取る。
    pub voice_actors_by_idol: Vec<Vec<u32>>,
    /// CV 名 (完全一致) → 担当アイドル添字群。歴代すべて対象・重複排除済み・
    /// idol の sort_order 順 (fetchIdolsByVoiceActor の `DISTINCT ... ORDER BY sort_order`)。
    pub idols_by_voice_actor_name: HashMap<String, Vec<u32>>,

    /// venues と同じ添字。名称履歴 (venue_names 添字群)。テーブル出現順。
    pub names_by_venue: Vec<Vec<u32>>,
    /// venues と同じ添字。ホール (venue_halls 添字群)。テーブル出現順。
    pub halls_by_venue: Vec<Vec<u32>>,
    /// shows.venue_id → show 添字群。date DESC (showsByVenue の `ORDER BY date DESC`)。
    /// 同日は (sort_order ASC, 添字) で決定的に。
    pub shows_by_venue_id: HashMap<String, Vec<u32>>,
    /// shows.venue (生の会場文字列) → show 添字群。並びは shows_by_venue_id と同じ。
    /// venue_id を持たない過去公演の後方互換 (「ID 一致 または 生文字列一致」の OR) 用。
    pub shows_by_venue_label: HashMap<String, Vec<u32>>,

    /// events と同じ添字。円盤 (event_releases 添字群) を
    /// (release_date ASC, sort_order ASC) で格納 (fetchEventReleases の表示順。
    /// release_date NULL は先頭 = SQLite ASC と同じ)。
    pub releases_by_event: Vec<Vec<u32>>,
    /// events と同じ添字。チケット受付 (ticket_sales 添字群) を
    /// `ticket_sales::sort_sales` と同じ並び (sort_order ASC, starts_at ASC (None 末尾), id ASC) で格納。
    pub ticket_sales_by_event: Vec<Vec<u32>>,
    /// songs と同じ添字。その曲の `song_streams` 添字群 (サービス名の昇順)。
    pub streams_by_song: Vec<Vec<u32>>,

    /// shows と同じ添字。その公演の着用記録 (costume_wears 添字群)。
    /// (sort_order ASC, 添字) — 入力した順 = 本編の進行順に並べられるようにしてある。
    pub wears_by_show: Vec<Vec<u32>>,
    /// setlist_items と同じ添字。その披露の着用記録。並びは wears_by_show と同じ。
    /// `setlist_item` が None の行はここには入らない (公演どまりの記録)。
    pub wears_by_setlist_item: Vec<Vec<u32>>,
    /// costumes と同じ添字。その衣装が着られた記録。show.date DESC
    /// (「最近いつ着たか」を先頭で取れるように)。同日は (sort_order ASC, 添字)。
    pub wears_by_costume: Vec<Vec<u32>>,
    /// 全衣装を (sort_order ASC, 添字) で並べた添字列。
    pub costume_order: Vec<u32>,

    /// 全ブランドを (sort_order ASC, 添字) で並べた添字列 (fetchBrands の表示順)。
    pub brand_order: Vec<u32>,
    /// 全アイドルを (sort_order ASC, 添字) で並べた添字列
    /// (`ORDER BY sort_order` 系クエリ共通の土台。is_external 除外はクエリ層)。
    pub idol_order: Vec<u32>,
    /// 全ユニットを (brand_id ASC, name ASC, 添字) で並べた添字列 (fetchAllUnits の表示順)。
    pub unit_order: Vec<u32>,
    /// 全会場を (sort_order ASC, 添字) で並べた添字列 (fetchVenueDirectory の表示順)。
    pub venue_order: Vec<u32>,
    /// 全記念日を (date ASC, 添字) で並べた添字列 (Timeline milestoneBars の `ORDER BY date`)。
    pub anniversary_order: Vec<u32>,
    /// 全公演を (date ASC, sort_order ASC, 添字) で並べた添字列。
    /// カレンダーの日付範囲抽出 (`WHERE date >= ? AND date <= ? ORDER BY date, sort_order`)
    /// が二分探索で入れる。末尾要素 = 最新公演 (fetchLatestShow 相当)。
    pub shows_in_date_order: Vec<u32>,
    /// 全イベントを (name ASC, 添字) で並べた添字列 (fetchEventNames の `ORDER BY name`)。
    pub events_by_name_order: Vec<u32>,

    pub song_index_by_id: HashMap<String, u32>,
    pub idol_index_by_id: HashMap<String, u32>,
    pub event_index_by_id: HashMap<String, u32>,
    pub show_index_by_id: HashMap<String, u32>,
    /// セトリ行を id で引く索引。行数が多い表なので、id 引きを線形走査にしない。
    pub setlist_item_index_by_id: HashMap<String, u32>,
    pub unit_index_by_id: HashMap<String, u32>,
    pub brand_index_by_id: HashMap<String, u32>,
    pub venue_index_by_id: HashMap<String, u32>,
    pub costume_index_by_id: HashMap<String, u32>,
}

impl Song {
    /// 並べ替え・よみの目次に使う読み。読み仮名が無ければ曲名で代用する (楽曲一覧と同じ規則)。
    pub fn reading(&self) -> &str {
        self.title_kana.as_deref().unwrap_or(&self.title)
    }
}

impl Snapshot {
    /// カバー曲か。
    ///
    /// `song_type` の値で判断する箇所が 4 つあり、それぞれ `!= "cover"` と `== "cover"` を
    /// 手で書いていた。**`song_type` が `None` の曲はカバーではない**という扱いも
    /// 揃えておかないと、「カバーを除く」と「カバーだけ」が補集合にならない。
    pub fn is_cover(song: &Song) -> bool {
        song.song_type.as_deref() == Some("cover")
    }

    pub fn song(&self, id: &str) -> Option<&Song> {
        self.song_index_by_id.get(id).map(|&i| &self.songs[i as usize])
    }

    pub fn idol(&self, id: &str) -> Option<&Idol> {
        self.idol_index_by_id.get(id).map(|&i| &self.idols[i as usize])
    }

    pub fn event(&self, id: &str) -> Option<&Event> {
        self.event_index_by_id.get(id).map(|&i| &self.events[i as usize])
    }

    pub fn show(&self, id: &str) -> Option<&Show> {
        self.show_index_by_id.get(id).map(|&i| &self.shows[i as usize])
    }

    /// ブランドの略称 (「ミリオン」)。正式名は長くて 1 行の手掛かりには向かない。
    ///
    /// `brand_id` が None / 未知なら None。**`snap.brand(id).map(|b| &b.short_name)` を
    /// 呼ぶ側で書かない** — 同じ 2 段が別々の層に散っていた (LLM 向けツールと
    /// 名寄せの hint で 1 本ずつ)。
    pub fn brand_short_name(&self, brand_id: Option<&str>) -> Option<&str> {
        self.brand(brand_id?).map(|b| b.short_name.as_str())
    }

    pub fn unit(&self, id: &str) -> Option<&Unit> {
        self.unit_index_by_id.get(id).map(|&i| &self.units[i as usize])
    }

    pub fn brand(&self, id: &str) -> Option<&Brand> {
        self.brand_index_by_id.get(id).map(|&i| &self.brands[i as usize])
    }

    /// 曲を主ブランドごとに数えるときの並び。ブランドの表示順に、合同曲があれば
    /// [`joint_brand`] を足す (足さないと、内訳の合計が全体の曲数に合わなくなる)。
    /// 並びは …学マス・アイマス他・合同・カバー・外部。
    pub fn song_brands(&self) -> Vec<Brand> {
        let has_joint = self.songs.iter().any(|s| s.brand_id.as_deref() == Some(JOINT_BRAND_ID));
        let mut brands: Vec<Brand> = self
            .brand_order
            .iter()
            .map(|&b| self.brands[b as usize].clone())
            .chain(has_joint.then(joint_brand))
            .collect();
        brands.sort_by_key(|b| b.sort_order);
        brands
    }

    pub fn venue(&self, id: &str) -> Option<&Venue> {
        self.venue_index_by_id.get(id).map(|&i| &self.venues[i as usize])
    }

    pub fn costume(&self, id: &str) -> Option<&Costume> {
        self.costume_index_by_id.get(id).map(|&i| &self.costumes[i as usize])
    }

    /// meta の値。行が無い場合と value NULL は区別しない (SQL 時代の getValue と同じ)。
    pub fn meta_value(&self, key: &str) -> Option<&str> {
        self.meta.get(key).map(String::as_str)
    }

    /// 公演のセトリのうち、出演者が歌った行 ([`SetlistItem::is_sung`]) だけを position 順に返す。
    /// DJ・BGM などの音源再生の行はセトリには並ぶが、曲数・曲順・共起・出題には数えない。
    pub fn sung_items_by_show(&self, show: u32) -> impl Iterator<Item = u32> + '_ {
        self.setlist_items_by_show[show as usize]
            .iter()
            .copied()
            .filter(move |&i| self.setlist_items[i as usize].is_sung())
    }

    /// 歌唱者 (role 指定時はその role のみ) を sort_order 順で返す。
    pub fn song_artists(&self, song_id: &str, role: Option<&str>) -> Vec<&Idol> {
        let Some(&si) = self.song_index_by_id.get(song_id) else { return vec![] };
        self.artists_by_song[si as usize]
            .iter()
            .filter(|l| role.is_none_or(|r| l.role == r))
            .map(|l| &self.idols[l.idol as usize])
            .collect()
    }

    /// その曲を歌うときのアイドルの色。曲がユニットの持ち歌で、そのユニットでの色
    /// (`unit_members.color`) が決まっていればそれ、無ければアイドルのイメージカラー。
    /// どちらも無ければ `None`。
    pub fn idol_color_in_song(&self, song: u32, idol: u32) -> Option<&str> {
        let unit_color = self.songs[song as usize]
            .unit_id
            .as_ref()
            .and_then(|id| self.unit_index_by_id.get(id))
            .and_then(|&ui| {
                self.member_colors_by_unit[ui as usize]
                    .iter()
                    .find(|(i, _)| *i == idol)
                    .map(|(_, c)| c.as_str())
            });
        unit_color
            .or(self.idols[idol as usize].color.as_deref())
            .filter(|c| !c.is_empty())
    }

    /// 派生曲一族の根 (parent_song_id を 1 段遡る)。自分が根ならそのまま。
    ///
    /// fetchVariantSongs と同じく「自分が派生側でも親側でも同じ一族」を引くための入口。
    /// parent_song_id が壊れて未知 id を指す場合は自分を根とみなす (孤児で落ちない)。
    pub fn variant_root(&self, song: u32) -> u32 {
        match &self.songs[song as usize].parent_song_id {
            Some(pid) => self.song_index_by_id.get(pid).copied().unwrap_or(song),
            None => song,
        }
    }

    /// show_cast における cast_role。行が無い (= セトリだけの出演) なら None。
    /// SQL 時代の `COALESCE(..., 'member')` の 'member' 既定はクエリ層で補うこと
    /// (「行が無い」と「member と明記」を区別できる情報を落とさないため)。
    pub fn show_cast_role(&self, show: u32, idol: u32) -> Option<&str> {
        self.cast_by_show[show as usize]
            .iter()
            .find(|l| l.idol == idol)
            .map(|l| l.cast_role.as_str())
    }

    /// 現任 CV (valid_to IS NULL)。交代待ちで後任未定なら None。
    ///
    /// voice_actors_by_idol は `IFNULL(valid_from,'') DESC` で並んでいるので、
    /// 先頭から最初に見つかる現任行が SQL の
    /// `WHERE valid_to IS NULL ORDER BY IFNULL(valid_from,'') DESC LIMIT 1` と一致する。
    pub fn current_voice_actor(&self, idol: u32) -> Option<&IdolVoiceActor> {
        self.voice_actors_by_idol[idol as usize]
            .iter()
            .map(|&i| &self.idol_voice_actors[i as usize])
            .find(|va| va.valid_to.is_none())
    }

    /// `date` (YYYY-MM-DD) の時点で担当していた CV。期間は両端を含み、NULL は開区間
    /// (`valid_from <= date <= valid_to`)。重なっていれば valid_from の新しい方。
    /// 誰も当てはまらなければ None (交代の谷間・履歴の無いアイドル)。
    pub fn voice_actor_on(&self, idol: u32, date: &str) -> Option<&IdolVoiceActor> {
        // voice_actors_by_idol は valid_from 降順なので、先頭一致が「新しい方」。
        self.voice_actors_by_idol[idol as usize]
            .iter()
            .map(|&i| &self.idol_voice_actors[i as usize])
            .find(|va| {
                va.valid_from.as_deref().is_none_or(|from| from <= date)
                    && va.valid_to.as_deref().is_none_or(|to| date <= to)
            })
    }

    /// 公演で声優以外がそのアイドルを演じていれば、その人の名前。
    pub fn cast_performer_name(&self, show: u32, idol: u32) -> Option<&str> {
        self.cast_performers_by_show
            .get(show as usize)?
            .iter()
            .find(|p| p.idol == idol)
            .map(|p| p.name.as_str())
    }
}
