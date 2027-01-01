//! アイドル一覧の絞り込み・並べ替えと、並び順メタ情報。
//!
//! iOS `IdolListFiltering.swift` (filterIdols / sortIdols / IdolSortOrder) の一次実装。
//! DB にも UI にも依存しない純粋ロジック (マーク集合・キャスト名は呼び出し側が
//! UserMarkService 等から解決済みで渡す) なので単体テスト可能。
//!
//! FFI 境界はエンティティ全体を渡さず、判定に要るフィールドの射影 ([`IdolListEntry`])
//! を渡して「採用/整列した index の列」を返す形にしている (1 ユーザー操作 = 1 FFI 呼び出し。
//! 呼び出し側は自国の配列を index で引き直す)。並び順ごとの既定方向・ラベル等の
//! メタ情報も、ケースごとの FFI 呼び出しループにならないよう [`sort_order_table`] で
//! 一括して返す。

use crate::domain::display_language::{tr, trf};
use crate::domain::search_slang;
use crate::domain::text_search_index::FoldedNeedle;
use std::cmp::Ordering;
use std::collections::{HashMap, HashSet};

/// アイドル一覧の並び順の種別。
///
/// 名前を iOS の `IdolSortOrder` に揃えていないのは意図的: 生成バインディングが
/// アプリと同一モジュールに入るため、既存 Swift enum (rawValue が `@AppStorage` の
/// 保存値・UI の CaseIterable 列挙として残る) と衝突する。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum IdolSortKind {
    /// 公式順 (sort_order)。ブランド別セクションのまま = 既定。
    Official,
    NameKana,
    Age,
    Height,
    Weight,
    Birthday,
    Debut,
}

/// 全種別 (メタ表の列挙用)。iOS の `CaseIterable.allCases` と同順。
pub const ALL_SORT_KINDS: [IdolSortKind; 7] = [
    IdolSortKind::Official,
    IdolSortKind::NameKana,
    IdolSortKind::Age,
    IdolSortKind::Height,
    IdolSortKind::Weight,
    IdolSortKind::Birthday,
    IdolSortKind::Debut,
];

/// 並び順 1 種のメタ情報。UI が表示・既定値に使う静的な知識。
#[derive(uniffi::Record, Clone, Debug)]
pub struct IdolSortOrderMeta {
    pub kind: IdolSortKind,
    /// 並び順そのものの表示名 (例: "五十音順")。iOS では enum rawValue として
    /// Swift 側にも重複して残る (`@AppStorage` の保存値なので Swift の顔から消せない)。
    pub display_name: String,
    /// 未指定時の並び方向。数値系は「大きい順」の方が知りたい形 (背が高い順・年上順)。
    pub default_ascending: bool,
    /// ブランド別セクションを維持するか。
    ///
    /// 公式順以外を選ぶと **ブランドの区切りを外した通し並び** になる。
    /// 「誰がいちばん背が高いか」はブランドを跨いで初めて意味を持つ指標で、
    /// ブランド別セクションの中で身長順にしても知りたいことが分からないため。
    pub keeps_brand_grouping: bool,
    /// 昇順の言い回し。並び順で変える: 「年齢を昇順」より「年下から」の方が読んで分かる。
    pub ascending_label: String,
    /// 降順の言い回し。
    pub descending_label: String,
}

/// メタ表を全種別ぶん返す。並びは [`ALL_SORT_KINDS`] (= iOS の allCases) と同順。
pub fn sort_order_table() -> Vec<IdolSortOrderMeta> {
    ALL_SORT_KINDS.iter().map(|&kind| meta(kind)).collect()
}

fn meta(kind: IdolSortKind) -> IdolSortOrderMeta {
    // (表示名, 昇順ラベル, 降順ラベル)。文言は iOS / Android で共有する一次定義。
    let (display, asc_label, desc_label) = match kind {
        IdolSortKind::Official => ("公式順", "公式順", "逆順"),
        IdolSortKind::NameKana => ("五十音順", "あ→ん", "ん→あ"),
        IdolSortKind::Age => ("年齢", "年下から", "年上から"),
        IdolSortKind::Height => ("身長", "低い順", "高い順"),
        IdolSortKind::Weight => ("体重", "軽い順", "重い順"),
        IdolSortKind::Birthday => ("誕生日", "1月から", "12月から"),
        IdolSortKind::Debut => ("デビュー日", "古い順", "新しい順"),
    };
    IdolSortOrderMeta {
        kind,
        display_name: tr(display).to_string(),
        default_ascending: default_ascending(kind),
        keeps_brand_grouping: kind == IdolSortKind::Official,
        ascending_label: tr(asc_label).to_string(),
        descending_label: tr(desc_label).to_string(),
    }
}

/// 未指定時の並び方向。数値系 (年齢・身長・体重) だけ降順。
impl IdolSortKind {
    /// URL・保存値に使う鍵。**序数を使わない** (並べ替えた瞬間に別物になる)。
    pub fn key(self) -> &'static str {
        match self {
            Self::Official => "official",
            Self::NameKana => "kana",
            Self::Age => "age",
            Self::Height => "height",
            Self::Weight => "weight",
            Self::Birthday => "birthday",
            Self::Debut => "debut",
        }
    }

    /// 鍵からの復元。未知の鍵は既定 (公式順)。
    pub fn from_key(key: &str) -> Self {
        ALL_SORT_KINDS.iter().copied().find(|k| k.key() == key).unwrap_or(Self::Official)
    }
}

fn default_ascending(kind: IdolSortKind) -> bool {
    !matches!(kind, IdolSortKind::Age | IdolSortKind::Height | IdolSortKind::Weight)
}

/// アイドル 1 人の射影。絞り込み (id・ブランド・属性・検索対象の名前群) と
/// 並べ替え (公式順・数値キー・文字列キー) の判定に必要なフィールドだけを持つ。
#[derive(uniffi::Record, Clone, Debug)]
pub struct IdolListEntry {
    pub idol_id: String,
    pub brand_id: String,
    pub name: String,
    /// 読みがな。無ければ 50 音並び・検索とも `name` で代用する。
    pub name_kana: Option<String>,
    /// 愛称 (表示名と別に持つアイドルがいる)。検索対象。
    pub nickname: Option<String>,
    /// 別名 (フルネーム・旧名・ステージ名) のカンマ区切り生値。分割はこちらで行う。
    /// 表示名を短くしたアイドル (レトラ = サラ・レトラ・オリヴェイラ・ウタガワ) が
    /// フルネームで検索できなくなるのを防ぐため検索対象に含める。
    pub aliases: Option<String>,
    /// ブランド内の属性 (cute/cool/passion 等)。
    pub attribute: Option<String>,
    /// 属性をさらに分けたサブ属性 (`pretty` 等。[`crate::domain::idol_attributes`])。
    #[uniffi(default = None)]
    pub sub_attribute: Option<String>,
    /// 公式順。同値時の安定化にも使う。`sort_order` が NULL のアイドルは `i64::MAX`
    /// (末尾。Q-07) を入れる。
    pub sort_order: i64,
    pub age: Option<i64>,
    pub height: Option<f64>,
    pub weight: Option<f64>,
    /// 誕生日 `"--MM-DD"` (年なし)。文字列比較がそのまま月日順になる。
    pub birthday: Option<String>,
    /// 実装(初登場)日 `"yyyy-MM-dd"`。文字列比較がそのまま日付順になる。
    pub debut_date: Option<String>,
}

/// 一覧の絞り込み条件を、**出面 (JSON) で運ぶための形**。
///
/// `IdolListFilterCriteria` のうち、ログインもユーザーデータも持たない出面で
/// 意味のある軸だけ + 並べ替え。`SongQuery` と同じ流儀で、
/// **Rust ↔ wasm ↔ TS の唯一の定義**にする。
#[derive(serde::Serialize, serde::Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(rename_all = "camelCase", default)]
#[cfg_attr(
    feature = "web-export",
    derive(ts_rs::TS),
    ts(export, export_to = "../../web/src/lib/schema/")
)]
pub struct IdolQuery {
    /// 空 = 全ブランド。
    pub brand_ids: Vec<String>,
    /// ブランド内の属性 (cute/cool/passion 等)。
    pub attribute: Option<String>,
    /// 属性をさらに分けたサブ属性 (`pretty` 等)。
    pub sub_attribute: Option<String>,
    /// 誕生月 (1..=12)。
    pub birth_month: Option<u32>,
    /// 名前 / かな / 別名 / 愛称の部分一致。CV 名は見ない ([`Self::voice_actor`])。
    pub search_text: String,
    /// CV (声優) 名の部分一致。名前の検索とは別の軸で、両方あれば AND。
    pub voice_actor: String,
    /// `IdolSortKind::key()` の値。未知の鍵は既定 (公式順) に倒れる。
    pub sort: String,
    /// 省略時はその並びの既定方向。
    pub ascending: Option<bool>,
}

impl IdolQuery {
    /// 絞り込み条件へ。CV 名は照合に使うので呼び出し側が解決して渡す。
    pub fn to_criteria(&self, cast_names: HashMap<String, String>) -> IdolListFilterCriteria {
        IdolListFilterCriteria {
            selected_brand_ids: self.brand_ids.clone(),
            selected_attribute: self.attribute.clone(),
            selected_sub_attribute: self.sub_attribute.clone(),
            search_text: self.search_text.clone(),
            voice_actor_text: self.voice_actor.clone(),
            birth_month: self.birth_month,
            cast_names,
            ..IdolListFilterCriteria::default()
        }
    }

    /// 並べ替え軸。
    pub fn sort_kind(&self) -> IdolSortKind {
        IdolSortKind::from_key(&self.sort)
    }
}

/// スナップショットから一覧の行を組む。
///
/// **出面もアプリもここを通る。** 行の射影 (どの列を検索対象にするか等) を
/// 呼び出し側が組み直すと、Web だけ別名で引けない、といった食い違いが出る。
/// 並びは `idol_list` と同じ公式順で、外部アイドル (`is_external`) は入らない。
pub fn idol_list_entries(snap: &crate::domain::snapshot::Snapshot) -> Vec<IdolListEntry> {
    crate::domain::idol_queries::idol_list(snap, None)
        .into_iter()
        .map(|r| IdolListEntry {
            idol_id: r.id,
            brand_id: r.brand_id.unwrap_or_default(),
            name: r.name,
            name_kana: r.name_kana,
            nickname: r.nickname,
            aliases: r.aliases,
            attribute: r.attribute,
            sub_attribute: r.sub_attribute,
            // NULL は末尾 (Q-07)。コアの他の公式順と同じキー。
            sort_order: r.sort_order.unwrap_or(i64::MAX),
            age: r.age,
            height: r.height,
            weight: r.weight,
            birthday: r.birthday,
            debut_date: r.debut_date,
        })
        .collect()
}

/// アイドル一覧の絞り込みに必要な、解決済みの条件・集合。
///
/// FFI (uniffi::Record) 越しに渡すため集合は `Vec` で受け、内部で `HashSet` 化する。
/// iOS 既存 struct `IdolFilterContext` との名前衝突を避けて Criteria と呼ぶ。
#[derive(uniffi::Record, Clone, Debug, Default)]
pub struct IdolListFilterCriteria {
    /// 選択ブランド (空 = 全ブランド)。
    pub selected_brand_ids: Vec<String>,
    /// ブランド内の属性 (cute/cool/passion 等)。None = 属性絞り込みなし。
    pub selected_attribute: Option<String>,
    /// 属性をさらに分けたサブ属性 (`pretty` 等)。None = サブ属性で絞らない。
    /// 属性と一緒に使う前提だが、サブ属性だけでも絞れる (サブ属性の値は属性をまたいで一意)。
    #[uniffi(default = None)]
    pub selected_sub_attribute: Option<String>,
    pub require_my_pick: bool,
    pub my_pick_ids: Vec<String>,
    pub require_favorite: bool,
    pub favorite_ids: Vec<String>,
    pub require_note: bool,
    pub note_ids: Vec<String>,
    /// 名前/かな/別名/愛称の部分一致検索 (空 = 検索なし)。
    ///
    /// **CV 名はここでは見ない** ([`Self::voice_actor_text`] が別軸)。混ぜていた頃は
    /// 名前で探したつもりの一覧に CV 名で当たった別人が混ざり、どちらで当たったのかが
    /// 一覧から読み取れなかった。
    pub search_text: String,
    /// CV (声優) 名の部分一致検索 (空 = 検索なし)。`search_text` と両方あれば AND。
    #[uniffi(default = "")]
    pub voice_actor_text: String,
    /// idol_id → キャスト(声優)名。`voice_actor_text` の照合先。
    pub cast_names: HashMap<String, String>,
    /// 誕生月 (1..=12)。None = 誕生月で絞らない。
    ///
    /// `#[uniffi(default = None)]` を付けてあるので、既存の Swift/Kotlin 呼び出しは
    /// 引数を足さなくてもそのまま通る (軸を 1 本足すたびに 3 面の呼び出しを
    /// 直さなくて済む)。
    #[uniffi(default = None)]
    pub birth_month: Option<u32>,
}

/// ブランド/属性/マイマーク/テキスト検索の絞り込みを適用し、採用した index 列を返す。
///
/// index は `entries` の添字で、入力順を保持する (並べ替えは [`sort_idol_list`] が担う)。
/// マーク系条件は AND (すべて満たすものだけ残す)。
pub fn filter_idol_list(entries: &[IdolListEntry], criteria: &IdolListFilterCriteria) -> Vec<u32> {
    let axes = NonTextAxes::new(criteria);
    // 検索語は 1 回だけ畳んで全行で使い回す (行ごとに畳み込まない)。
    // iOS 原本は query を trim しない (空白込みで一致を見る) のでここでも trim しない。
    let name = NameNeedle::new(&criteria.search_text);
    let voice_actor = needle_of(&criteria.voice_actor_text);
    entries
        .iter()
        .enumerate()
        .filter(|(_, e)| {
            axes.passes(e)
                && name.as_ref().is_none_or(|q| matches_name(e, q))
                && voice_actor.as_ref().is_none_or(|q| matches_voice_actor(e, &criteria.cast_names, q))
        })
        .map(|(i, _)| i as u32)
        .collect()
}

/// 検索欄 1 本を「名前で探す / CV 名で探す」で切り替える画面のための、切替先ごとの件数。
#[derive(uniffi::Record, Clone, Copy, Debug, PartialEq, Eq)]
pub struct IdolSearchTargetCounts {
    /// `text` を名前 (かな・別名・愛称含む) として引いたときの件数。
    pub name: u32,
    /// `text` を CV 名として引いたときの件数。
    pub voice_actor: u32,
}

/// `text` を名前として / CV 名として引いたとき、それぞれ何人残るか。
///
/// 検索以外の軸 (ブランド・属性・マーク・誕生月) は `criteria` のとおり効かせ、
/// `criteria` 自身の検索語 (`search_text` / `voice_actor_text`) は無視する。
/// 切替に件数を添えておけば、CV 名を打って「名前」側で 0 件になった人が
/// 切替の存在に気づける (空の一覧だけ見せると、分けたことで引けなくなったように見える)。
pub fn idol_search_target_counts(
    entries: &[IdolListEntry],
    criteria: &IdolListFilterCriteria,
    text: &str,
) -> IdolSearchTargetCounts {
    let axes = NonTextAxes::new(criteria);
    let (Some(needle), Some(name_needle)) = (needle_of(text), NameNeedle::new(text)) else {
        let all = entries.iter().filter(|e| axes.passes(e)).count() as u32;
        return IdolSearchTargetCounts { name: all, voice_actor: all };
    };
    let (mut name, mut voice_actor) = (0, 0);
    for e in entries.iter().filter(|e| axes.passes(e)) {
        name += matches_name(e, &name_needle) as u32;
        voice_actor += matches_voice_actor(e, &criteria.cast_names, &needle) as u32;
    }
    IdolSearchTargetCounts { name, voice_actor }
}

/// 検索語以外の軸 (ブランド / 属性 / マーク / 誕生月)。集合は 1 回だけ組んで使い回す。
struct NonTextAxes<'a> {
    criteria: &'a IdolListFilterCriteria,
    brands: HashSet<&'a str>,
    my_picks: HashSet<&'a str>,
    favorites: HashSet<&'a str>,
    notes: HashSet<&'a str>,
}

impl<'a> NonTextAxes<'a> {
    fn new(criteria: &'a IdolListFilterCriteria) -> Self {
        let set = |ids: &'a [String]| ids.iter().map(String::as_str).collect();
        Self {
            criteria,
            brands: set(&criteria.selected_brand_ids),
            my_picks: set(&criteria.my_pick_ids),
            favorites: set(&criteria.favorite_ids),
            notes: set(&criteria.note_ids),
        }
    }

    fn passes(&self, e: &IdolListEntry) -> bool {
        let c = self.criteria;
        let id = e.idol_id.as_str();
        (self.brands.is_empty() || self.brands.contains(e.brand_id.as_str()))
            && c.selected_attribute.as_deref().is_none_or(|attr| e.attribute.as_deref() == Some(attr))
            && c.selected_sub_attribute.as_deref().is_none_or(|sub_attribute| e.sub_attribute.as_deref() == Some(sub_attribute))
            && (!c.require_my_pick || self.my_picks.contains(id))
            && (!c.require_favorite || self.favorites.contains(id))
            && (!c.require_note || self.notes.contains(id))
            && c.birth_month.is_none_or(|m| birthday_in_month(e, m))
    }
}

/// 空の検索語は「絞らない」。
fn needle_of(text: &str) -> Option<FoldedNeedle> {
    (!text.is_empty()).then(|| FoldedNeedle::new(text))
}

/// 誕生日がその月か。`birthday` は `"--MM-DD"` (年なし) なので前方一致で判定する。
/// `idol_queries::idols_by_birth_month` と同じ規則。
fn birthday_in_month(entry: &IdolListEntry, month: u32) -> bool {
    entry.birthday.as_deref().is_some_and(|b| b.starts_with(&format!("--{month:02}-")))
}

/// 名前で探す検索語。敬称を付けて打っても (「楓さん」) 名前で当たるように、落とした綴りも持つ。
struct NameNeedle {
    typed: FoldedNeedle,
    bare: Option<FoldedNeedle>,
}

impl NameNeedle {
    fn new(text: &str) -> Option<Self> {
        Some(Self { typed: needle_of(text)?, bare: search_slang::without_honorific(text).map(FoldedNeedle::new) })
    }
}

/// 検索語が名前/かな/別名/愛称・呼び方 ([`search_slang`]) のどれかに部分一致するか。
///
/// 当たり方は横断検索・一覧の索引と同じ `FoldedNeedle` (大文字小文字と ひらがな↔カタカナを
/// 畳む。Q-06)。以前の `str::to_lowercase` の部分一致の上位集合なので、当たる件数は増えうる。
fn matches_name(entry: &IdolListEntry, name: &NameNeedle) -> bool {
    std::iter::once(&name.typed).chain(&name.bare).any(|needle| {
        needle.matches(&entry.name)
            || needle.matches_opt(entry.name_kana.as_deref())
            || alias_list(entry.aliases.as_deref()).any(|alias| needle.matches(alias))
            || needle.matches_opt(entry.nickname.as_deref())
            || search_slang::idol_slang(&entry.name).iter().any(|slang| needle.matches(slang))
    })
}

/// 検索語が現任 CV 名に部分一致するか。当たり方は [`matches_name`] と同じ。
fn matches_voice_actor(entry: &IdolListEntry, cast_names: &HashMap<String, String>, needle: &FoldedNeedle) -> bool {
    needle.matches_opt(cast_names.get(&entry.idol_id).map(String::as_str))
}

/// 別名カンマ区切りの分割規則 (iOS `Idol.aliasList` と同一): 前後空白 trim・空要素除外。
fn alias_list(aliases: Option<&str>) -> impl Iterator<Item = &str> {
    aliases
        .unwrap_or("")
        .split(',')
        .map(str::trim)
        .filter(|s| !s.is_empty())
}

/// 指定の並び順で整列した index 列を返す。`ascending` が None なら既定方向。
///
/// 固定する不変条件 (iOS `IdolListSortingTests` と共有):
/// - 値が無いアイドル (年齢・身長 未設定の外部ゲスト等) は **並び方向に関わらず必ず末尾**。
///   昇順で先頭に空欄が並ぶと「若い順」を見に来た人の視界を潰すため。
/// - 同値は公式順 (sort_order) で安定させる (再描画で順序が入れ替わらない)。
pub fn sort_idol_list(
    entries: &[IdolListEntry],
    kind: IdolSortKind,
    ascending: Option<bool>,
) -> Vec<u32> {
    let asc = ascending.unwrap_or_else(|| default_ascending(kind));
    let mut indices: Vec<u32> = (0..entries.len() as u32).collect();

    if kind == IdolSortKind::Official {
        indices.sort_by(|&l, &r| {
            let ord = entries[l as usize].sort_order.cmp(&entries[r as usize].sort_order);
            if asc { ord } else { ord.reverse() }
        });
        return indices;
    }

    indices.sort_by(|&l, &r| compare_entries(&entries[l as usize], &entries[r as usize], kind, asc));
    indices
}

/// 並べ替えた一覧の 1 行: 元の添字と、並び順に合わせて行に添える値。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct IdolListSortedRow {
    /// 渡された `entries` の添字。呼び出し側は自分の配列をこれで引き直す。
    pub index: u32,
    /// 行に併記する値 ([`metric_label`])。`None` なら何も添えない。
    pub metric_label: Option<String>,
}

/// [`sort_idol_list`] に、行に添える値を付けたもの。並べ替えと添え物を 1 回で返す
/// (添え物を行ごとに FFI で引くと、一覧の行数だけ境界を越える)。
pub fn sort_idol_list_rows(
    entries: &[IdolListEntry],
    kind: IdolSortKind,
    ascending: Option<bool>,
) -> Vec<IdolListSortedRow> {
    sort_idol_list(entries, kind, ascending)
        .into_iter()
        .map(|index| IdolListSortedRow {
            index,
            metric_label: metric_label(&entries[index as usize], kind),
        })
        .collect()
}

/// 並び順に合わせて一覧の行に添える値 (`17歳` / `158cm` / `4月3日`)。公式順と五十音は無し。
///
/// 身長・体重は整数に切り捨てる (行の添え物は桁を揃える。プロフィール欄は小数を残す —
/// [`crate::domain::idol_queries::height_display`])。誕生日はプロフィール欄と同じ書式。
pub fn metric_label(entry: &IdolListEntry, kind: IdolSortKind) -> Option<String> {
    match kind {
        IdolSortKind::Official | IdolSortKind::NameKana => None,
        IdolSortKind::Age => entry.age.map(|age| trf("{age}歳", &[("age", &age)])),
        IdolSortKind::Height => entry.height.map(|h| format!("{}cm", h as i64)),
        IdolSortKind::Weight => entry.weight.map(|w| format!("{}kg", w as i64)),
        IdolSortKind::Birthday => {
            crate::domain::idol_queries::birthday_display(entry.birthday.as_deref())
        }
        IdolSortKind::Debut => entry.debut_date.clone(),
    }
}

/// 数値キー (年齢・身長・体重)。None = 値なし → 末尾送りの判定に使う。
fn numeric_key(entry: &IdolListEntry, kind: IdolSortKind) -> Option<f64> {
    match kind {
        IdolSortKind::Age => entry.age.map(|a| a as f64),
        IdolSortKind::Height => entry.height,
        IdolSortKind::Weight => entry.weight,
        _ => None,
    }
}

/// 文字列キー (五十音・誕生日・デビュー日)。空文字は「値なし」に倒す
/// (iOS 原本の `!l.isEmpty` ガードと `hasValue` の空文字判定を一本化)。
fn string_key(entry: &IdolListEntry, kind: IdolSortKind) -> Option<&str> {
    let key = match kind {
        // 読みがな未設定は表示名で代用 (空の読みがなは代用しない = 値なし扱い。iOS と同じ)。
        IdolSortKind::NameKana => Some(entry.name_kana.as_deref().unwrap_or(&entry.name)),
        IdolSortKind::Birthday => entry.birthday.as_deref(),
        IdolSortKind::Debut => entry.debut_date.as_deref(),
        _ => None,
    };
    key.filter(|s| !s.is_empty())
}

/// 公式順以外の比較。値あり同士はキー比較 (同値は公式順)、片方だけ値なしなら
/// 値ありを常に前へ、両方値なしなら公式順。
fn compare_entries(l: &IdolListEntry, r: &IdolListEntry, kind: IdolSortKind, asc: bool) -> Ordering {
    let official_tie = || l.sort_order.cmp(&r.sort_order);

    if let (Some(lk), Some(rk)) = (numeric_key(l, kind), numeric_key(r, kind)) {
        // total_cmp で全順序を保証する (NaN が紛れても比較器の契約を壊さない)。
        let ord = lk.total_cmp(&rk);
        if ord != Ordering::Equal {
            return if asc { ord } else { ord.reverse() };
        }
        return official_tie();
    }
    if let (Some(lk), Some(rk)) = (string_key(l, kind), string_key(r, kind)) {
        // コードポイント順。DB の読みがなは NFC のひらがな、誕生日/デビュー日は
        // ゼロ埋めの ISO 形式なので、これがそのまま 50 音順・日付順になる。
        let ord = lk.cmp(rk);
        if ord != Ordering::Equal {
            return if asc { ord } else { ord.reverse() };
        }
        return official_tie();
    }

    // 片方だけ値なし → 値ありを常に前に (並び方向に関わらず)。
    let l_has = numeric_key(l, kind).is_some() || string_key(l, kind).is_some();
    let r_has = numeric_key(r, kind).is_some() || string_key(r, kind).is_some();
    if l_has != r_has {
        return if l_has { Ordering::Less } else { Ordering::Greater };
    }
    official_tie()
}

#[cfg(test)]
mod tests {
    use super::*;

    /// 全フィールド既定値の射影 (iOS テストの `makeIdol` 相当)。
    fn entry(id: &str) -> IdolListEntry {
        IdolListEntry {
            idol_id: id.to_string(),
            brand_id: "cg".to_string(),
            name: id.to_string(),
            name_kana: None,
            nickname: None,
            aliases: None,
            attribute: None,
            sub_attribute: None,
            sort_order: 0,
            age: None,
            height: None,
            weight: None,
            birthday: None,
            debut_date: None,
        }
    }

    /// 検索は横断検索と同じ畳み込み (Q-06): 以前の小文字化の部分一致で当たるものは今も
    /// 当たり (上位集合)、加えて ひらがな↔カタカナの表記違いでも当たる。
    #[test]
    fn search_folds_kana_like_the_global_search() {
        let mut haruka = entry("天海春香");
        haruka.name_kana = Some("あまみはるか".into());
        let mut miki = entry("Miki");
        miki.nickname = Some("ミキミキ".into());
        let entries = [haruka, miki];
        let hits = |q: &str| {
            let criteria = IdolListFilterCriteria { search_text: q.into(), ..Default::default() };
            filter_idol_list(&entries, &criteria)
        };
        assert_eq!(hits("はるか"), vec![0], "以前から当たる語");
        assert_eq!(hits("MIKI"), vec![1], "以前から当たる語 (大文字小文字)");
        assert_eq!(hits("ハルカ"), vec![0], "カタカナでも、ひらがなの読みに当たる");
        assert_eq!(hits("みきみき"), vec![1], "ひらがなでも、カタカナの愛称に当たる");
    }

    fn vec_of(ids: &[&str]) -> Vec<String> {
        ids.iter().map(|s| s.to_string()).collect()
    }

    /// index 列を idol_id 列へ引き直す (iOS テストの `.map(\.id)` 相当)。
    fn picked_ids(entries: &[IdolListEntry], indices: &[u32]) -> Vec<String> {
        indices.iter().map(|&i| entries[i as usize].idol_id.clone()).collect()
    }

    fn sorted_ids(entries: &[IdolListEntry], kind: IdolSortKind, asc: Option<bool>) -> Vec<String> {
        picked_ids(entries, &sort_idol_list(entries, kind, asc))
    }

    // ---- 行に添える値 (iOS `metricLabel(for:)` / Android `metricLabel` の移設) ----

    #[test]
    fn metric_labels_follow_the_sort_kind() {
        let mut e = entry("a");
        e.age = Some(17);
        e.height = Some(158.9);
        e.weight = Some(45.5);
        e.birthday = Some("--04-03".into());
        e.debut_date = Some("2013-09-13".into());
        let label = |kind| metric_label(&e, kind);
        assert_eq!(label(IdolSortKind::Official), None);
        assert_eq!(label(IdolSortKind::NameKana), None);
        assert_eq!(label(IdolSortKind::Age).as_deref(), Some("17歳"));
        assert_eq!(label(IdolSortKind::Height).as_deref(), Some("158cm"), "切り捨て");
        assert_eq!(label(IdolSortKind::Weight).as_deref(), Some("45kg"));
        assert_eq!(label(IdolSortKind::Birthday).as_deref(), Some("4月3日"), "前置ゼロを落とす");
        assert_eq!(label(IdolSortKind::Debut).as_deref(), Some("2013-09-13"));
        assert_eq!(metric_label(&entry("b"), IdolSortKind::Age), None, "値なしは添えない");
    }

    #[test]
    fn sorted_rows_carry_the_same_order_and_their_labels() {
        let mut a = entry("a");
        a.age = Some(20);
        let mut b = entry("b");
        b.age = Some(15);
        let c = entry("c");
        let entries = vec![a, b, c];
        let rows = sort_idol_list_rows(&entries, IdolSortKind::Age, Some(true));
        let indices: Vec<u32> = rows.iter().map(|r| r.index).collect();
        assert_eq!(indices, sort_idol_list(&entries, IdolSortKind::Age, Some(true)));
        let labels: Vec<Option<&str>> = rows.iter().map(|r| r.metric_label.as_deref()).collect();
        assert_eq!(labels, [Some("15歳"), Some("20歳"), None]);
    }

    // ---- 絞り込み (iOS IdolListFilteringTests の移植) ----

    #[test]
    fn attribute_filter() {
        let mut a = entry("a");
        a.attribute = Some("cute".to_string());
        let mut b = entry("b");
        b.attribute = Some("cool".to_string());
        // 属性未設定は属性絞り込みで残らない (== 比較なので None は不一致)。
        let c = entry("c");
        let idols = [a, b, c];
        let ctx = IdolListFilterCriteria {
            selected_attribute: Some("cool".to_string()),
            ..Default::default()
        };
        assert_eq!(picked_ids(&idols, &filter_idol_list(&idols, &ctx)), vec_of(&["b"]));
    }

    #[test]
    fn sub_attribute_filter_narrows_within_the_attribute() {
        let mut a = entry("a");
        a.attribute = Some("princess".to_string());
        a.sub_attribute = Some("pretty".to_string());
        let mut b = entry("b");
        b.attribute = Some("princess".to_string());
        b.sub_attribute = Some("girly".to_string());
        let mut c = entry("c");
        c.attribute = Some("princess".to_string());
        let idols = [a, b, c];
        let ctx = IdolListFilterCriteria {
            selected_attribute: Some("princess".to_string()),
            selected_sub_attribute: Some("girly".to_string()),
            ..Default::default()
        };
        assert_eq!(picked_ids(&idols, &filter_idol_list(&idols, &ctx)), vec_of(&["b"]));
        let ctx = IdolListFilterCriteria { selected_attribute: Some("princess".to_string()), ..Default::default() };
        assert_eq!(filter_idol_list(&idols, &ctx).len(), 3);
    }

    #[test]
    fn mark_filters_are_and_conditions() {
        let idols = [entry("a"), entry("b"), entry("c")];
        let ctx = IdolListFilterCriteria {
            require_favorite: true,
            favorite_ids: vec_of(&["a", "b"]),
            require_my_pick: true,
            my_pick_ids: vec_of(&["b", "c"]),
            ..Default::default()
        };
        // AND: fav={a,b} と pick={b,c} の積 → b のみ
        assert_eq!(picked_ids(&idols, &filter_idol_list(&idols, &ctx)), vec_of(&["b"]));
    }

    /// 名前の検索は CV 名を見ない。CV 名の検索はアイドル名を見ない。
    #[test]
    fn name_and_voice_actor_are_separate_axes() {
        let mut haruka = entry("haruka");
        haruka.name = "天海春香".to_string();
        haruka.name_kana = Some("あまみはるか".to_string());
        let mut chihaya = entry("chihaya");
        chihaya.name = "如月千早".to_string();
        let idols = [haruka, chihaya];
        let cast_names = HashMap::from([
            ("haruka".to_string(), "中村繪里子".to_string()),
            // 名前の語と同じ綴りを CV 側にだけ持たせる
            ("chihaya".to_string(), "はるか某".to_string()),
        ]);
        let hits = |name: &str, va: &str| {
            let ctx = IdolListFilterCriteria {
                search_text: name.into(),
                voice_actor_text: va.into(),
                cast_names: cast_names.clone(),
                ..Default::default()
            };
            picked_ids(&idols, &filter_idol_list(&idols, &ctx))
        };
        assert_eq!(hits("はるか", ""), vec_of(&["haruka"]), "名前の検索に CV の一致が混ざらない");
        assert_eq!(hits("", "はるか"), vec_of(&["chihaya"]), "CV の検索にアイドル名の一致が混ざらない");
        assert_eq!(hits("中村", ""), Vec::<String>::new(), "CV 名は名前の検索では引けない");
        assert_eq!(hits("天海", "中村"), vec_of(&["haruka"]), "両方あれば AND");
        assert_eq!(hits("天海", "はるか"), Vec::<String>::new(), "両方あれば AND (食い違えば 0)");
    }

    #[test]
    fn target_counts_apply_other_axes_and_ignore_criteria_text() {
        let mut a = entry("a");
        a.name = "天海春香".to_string();
        a.brand_id = "765as".to_string();
        let mut b = entry("b");
        b.name = "島村卯月".to_string();
        let mut c = entry("c");
        c.name = "渋谷凛".to_string();
        let idols = [a, b, c];
        let mut ctx = IdolListFilterCriteria {
            // 件数は `text` で数える。条件側の検索語は効かない。
            search_text: "関係ない語".to_string(),
            voice_actor_text: "関係ない語".to_string(),
            cast_names: HashMap::from([
                ("a".to_string(), "中村繪里子".to_string()),
                ("b".to_string(), "大橋彩香".to_string()),
                ("c".to_string(), "福原綾香".to_string()),
            ]),
            ..Default::default()
        };
        let counts = |ctx: &IdolListFilterCriteria, t: &str| idol_search_target_counts(&idols, ctx, t);
        assert_eq!(counts(&ctx, "天海"), IdolSearchTargetCounts { name: 1, voice_actor: 0 });
        assert_eq!(counts(&ctx, "香"), IdolSearchTargetCounts { name: 1, voice_actor: 2 });
        assert_eq!(counts(&ctx, ""), IdolSearchTargetCounts { name: 3, voice_actor: 3 });

        ctx.selected_brand_ids = vec!["cg".to_string()];
        assert_eq!(counts(&ctx, "香"), IdolSearchTargetCounts { name: 0, voice_actor: 2 });
        assert_eq!(counts(&ctx, "中村"), IdolSearchTargetCounts { name: 0, voice_actor: 0 }, "ブランドで外れた人は数えない");
    }

    /// 表示名を短くしたアイドルを、別名 (フルネーム) でも引けること。
    /// レトラは表示名を「レトラ」に縮め、「サラ・レトラ・オリヴェイラ・ウタガワ」を
    /// aliases に退避した。検索が name しか見ていないとフルネームで辿れなくなる。
    #[test]
    fn search_matches_alias() {
        let mut retla = entry("retla");
        retla.name = "レトラ".to_string();
        retla.name_kana = Some("れとら".to_string());
        retla.aliases =
            Some("サラ・レトラ・オリヴェイラ・ウタガワ,さら・れとら・おりゔぇいら・うたがわ".to_string());
        let mut other = entry("other");
        other.name = "渋谷凛".to_string();
        let idols = [retla, other];

        let mut ctx = IdolListFilterCriteria::default();

        ctx.search_text = "オリヴェイラ".to_string();
        assert_eq!(
            picked_ids(&idols, &filter_idol_list(&idols, &ctx)),
            vec_of(&["retla"]),
            "別名の一部で引けること"
        );

        ctx.search_text = "おりゔぇいら".to_string();
        assert_eq!(
            picked_ids(&idols, &filter_idol_list(&idols, &ctx)),
            vec_of(&["retla"]),
            "別名のよみでも引けること"
        );

        ctx.search_text = "レトラ".to_string();
        assert_eq!(
            picked_ids(&idols, &filter_idol_list(&idols, &ctx)),
            vec_of(&["retla"]),
            "表示名でも従来どおり引けること"
        );
    }

    /// 人が呼ぶときの通称と、敬称を付けた打ち方でも引ける。
    #[test]
    fn search_matches_slang_and_honorifics() {
        let mut rin = entry("rin");
        rin.name = "渋谷凛".to_string();
        let mut kaede = entry("kaede");
        kaede.name = "高垣楓".to_string();
        let idols = [rin, kaede];
        let mut ctx = IdolListFilterCriteria::default();
        for (text, id) in [("しぶりん", "rin"), ("楓さん", "kaede"), ("凛ちゃん", "rin")] {
            ctx.search_text = text.to_string();
            assert_eq!(picked_ids(&idols, &filter_idol_list(&idols, &ctx)), vec_of(&[id]), "{text}");
        }
    }

    /// 別名分割は前後空白 trim・空要素除外 (iOS `Idol.aliasList` と同じ規則)。
    #[test]
    fn alias_split_trims_and_drops_empties() {
        let items: Vec<&str> = alias_list(Some(" ロコ , , 伴田路子 ,")).collect();
        assert_eq!(items, vec!["ロコ", "伴田路子"]);
        assert_eq!(alias_list(None).count(), 0);
        assert_eq!(alias_list(Some("")).count(), 0);
    }

    // ---- 並べ替え (iOS IdolListSortingTests の移植) ----

    #[test]
    fn age_missing_values_go_last_regardless_of_direction() {
        let none1 = entry("none1");
        let mut young = entry("young");
        young.age = Some(12);
        let none2 = entry("none2");
        let mut old = entry("old");
        old.age = Some(30);
        let idols = [none1, young, none2, old];

        let desc = sorted_ids(&idols, IdolSortKind::Age, Some(false));
        assert_eq!(&desc[..2], &vec_of(&["old", "young"])[..]);
        let mut tail: Vec<_> = desc[2..].to_vec();
        tail.sort();
        assert_eq!(tail, vec_of(&["none1", "none2"]));

        let asc = sorted_ids(&idols, IdolSortKind::Age, Some(true));
        assert_eq!(&asc[..2], &vec_of(&["young", "old"])[..], "昇順でも値なしが先頭に来てはいけない");
        let mut tail: Vec<_> = asc[2..].to_vec();
        tail.sort();
        assert_eq!(tail, vec_of(&["none1", "none2"]));
    }

    #[test]
    fn height_defaults_to_tallest_first() {
        let mut s = entry("s");
        s.height = Some(140.0);
        let mut t = entry("t");
        t.height = Some(191.0);
        let mut m = entry("m");
        m.height = Some(158.0);
        let idols = [s, t, m];
        assert_eq!(sorted_ids(&idols, IdolSortKind::Height, None), vec_of(&["t", "m", "s"]));
    }

    #[test]
    fn weight_ascending_is_lightest_first() {
        let mut h = entry("h");
        h.weight = Some(52.0);
        let mut l = entry("l");
        l.weight = Some(30.0);
        let mut m = entry("m");
        m.weight = Some(41.0);
        let idols = [h, l, m];
        assert_eq!(sorted_ids(&idols, IdolSortKind::Weight, Some(true)), vec_of(&["l", "m", "h"]));
    }

    /// 読みがな未設定は表示名で代用する。空文字の読みがなは代用せず末尾送り
    /// (iOS の `nameKana ?? name` + 空文字ガードと同じ振る舞い)。
    #[test]
    fn name_kana_falls_back_to_name_and_empty_goes_last() {
        let mut no_kana = entry("no_kana");
        no_kana.name = "あいうえお".to_string(); // name 代用で先頭に来るはず
        let mut empty_kana = entry("empty_kana");
        empty_kana.name_kana = Some(String::new());
        let mut normal = entry("normal");
        normal.name_kana = Some("かきくけこ".to_string());
        let idols = [empty_kana, normal, no_kana];
        assert_eq!(
            sorted_ids(&idols, IdolSortKind::NameKana, None),
            vec_of(&["no_kana", "normal", "empty_kana"])
        );
    }

    #[test]
    fn birthday_ascending_starts_from_january() {
        let mut dec = entry("dec");
        dec.birthday = Some("--12-01".to_string());
        let mut jan = entry("jan");
        jan.birthday = Some("--01-03".to_string());
        let mut jul = entry("jul");
        jul.birthday = Some("--07-17".to_string());
        let idols = [dec, jan, jul];
        assert_eq!(sorted_ids(&idols, IdolSortKind::Birthday, None), vec_of(&["jan", "jul", "dec"]));
    }

    #[test]
    fn debut_descending_is_newest_first() {
        let mut old = entry("old");
        old.debut_date = Some("2011-11-28".to_string());
        let mut new = entry("new");
        new.debut_date = Some("2019-01-10".to_string());
        let mut mid = entry("mid");
        mid.debut_date = Some("2014-02-19".to_string());
        let idols = [old, new, mid];
        assert_eq!(
            sorted_ids(&idols, IdolSortKind::Debut, Some(false)),
            vec_of(&["new", "mid", "old"])
        );
    }

    #[test]
    fn birthday_missing_values_go_last() {
        let none = entry("none");
        let mut jan = entry("jan");
        jan.birthday = Some("--01-03".to_string());
        let idols = [none, jan];
        assert_eq!(sorted_ids(&idols, IdolSortKind::Birthday, None), vec_of(&["jan", "none"]));
    }

    #[test]
    fn ties_fall_back_to_official_order() {
        let mut third = entry("third");
        third.sort_order = 30;
        third.age = Some(17);
        let mut first = entry("first");
        first.sort_order = 10;
        first.age = Some(17);
        let mut second = entry("second");
        second.sort_order = 20;
        second.age = Some(17);
        let idols = [third, first, second];
        // 全員同い年 → 公式順で安定させる (再描画で入れ替わらない)
        assert_eq!(
            sorted_ids(&idols, IdolSortKind::Age, None),
            vec_of(&["first", "second", "third"])
        );
    }

    #[test]
    fn official_order_uses_sort_order() {
        let mut b = entry("b");
        b.sort_order = 2;
        let mut a = entry("a");
        a.sort_order = 1;
        let mut c = entry("c");
        c.sort_order = 3;
        let idols = [b, a, c];
        assert_eq!(sorted_ids(&idols, IdolSortKind::Official, None), vec_of(&["a", "b", "c"]));
        // 逆順 (descendingLabel「逆順」) も公式順キーで反転するだけ。
        assert_eq!(
            sorted_ids(&idols, IdolSortKind::Official, Some(false)),
            vec_of(&["c", "b", "a"])
        );
    }

    // ---- メタ表 ----

    /// メタ表は全種別を 1 回ずつ・宣言順に含む (Swift 側はこの表から辞書を組む契約)。
    #[test]
    fn table_covers_every_kind_once_in_declaration_order() {
        let kinds: Vec<IdolSortKind> = sort_order_table().iter().map(|m| m.kind).collect();
        assert_eq!(kinds, ALL_SORT_KINDS.to_vec());
    }

    /// ラベル文言は iOS 原本 (`IdolSortOrder` の rawValue / ascendingLabel / descendingLabel)
    /// と一字一句同じであること。UI 文言の一次定義がこの表になる。
    #[test]
    fn labels_match_ios_wording() {
        let expected = [
            ("公式順", "公式順", "逆順"),
            ("五十音順", "あ→ん", "ん→あ"),
            ("年齢", "年下から", "年上から"),
            ("身長", "低い順", "高い順"),
            ("体重", "軽い順", "重い順"),
            ("誕生日", "1月から", "12月から"),
            ("デビュー日", "古い順", "新しい順"),
        ];
        for (meta, (display, asc, desc)) in sort_order_table().iter().zip(expected) {
            assert_eq!(meta.display_name, display);
            assert_eq!(meta.ascending_label, asc);
            assert_eq!(meta.descending_label, desc);
        }
    }

    #[test]
    fn 誕生月で絞れる() {
        let mut a = entry("a");
        a.birthday = Some("--03-15".to_string());
        let mut b = entry("b");
        b.birthday = Some("--12-01".to_string());
        let mut c = entry("c");
        c.birthday = None;
        let entries = vec![a, b, c];

        let of = |m: Option<u32>| {
            filter_idol_list(
                &entries,
                &IdolListFilterCriteria { birth_month: m, ..Default::default() },
            )
        };
        assert_eq!(of(Some(3)), vec![0]);
        assert_eq!(of(Some(12)), vec![1]);
        // 誕生日が無い人はどの月にも入らない。
        assert_eq!(of(Some(1)), Vec::<u32>::new());
        // 指定なしは全員。
        assert_eq!(of(None), vec![0, 1, 2]);
    }

    #[test]
    fn 並べ替えの鍵は往復する() {
        for kind in ALL_SORT_KINDS {
            assert_eq!(IdolSortKind::from_key(kind.key()), kind, "{}", kind.key());
        }
        // 未知の鍵は公式順。
        assert_eq!(IdolSortKind::from_key("知らない"), IdolSortKind::Official);
    }
}
