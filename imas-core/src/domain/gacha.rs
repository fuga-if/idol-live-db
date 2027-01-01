//! 称号ガチャ (Pポイントで引き、曲・アイドル・ユニット・ライブの称号が当たる) のアプリ側の規則。
//!
//! 引く・当たりを決める・演出 (合図の色・寄る色・プチュン) を決めるのはサーバー
//! (`imas-live-api/src/routes/gacha.ts`)。ここはその結果を **どう見せるか** だけを決める:
//!
//! - 当たる候補の数 (サーバーの `pickCards` と同じ絞り方を手元のマスタで数える)
//! - 値段のボタン (ALL 20pt・ブランドを選ぶ 30pt・ALL の 10 連は 1 日 1 回 無料)
//! - 値段と出る割合・ポイントがつくことの表
//! - 演出の時間割と光の色は [`crate::domain::gacha_show`]
//! - 集めた称号の並べ方
//!
//! 2026-12-18 fuga「Pポイント的なもの作って…楽曲ガチャとかで称号手に入る」。
//! 見た目の正本はキャンバス「Pポイントと楽曲ガチャ」。文言はそこから写している。

use crate::domain::display_language::{tr, trf};
use crate::domain::snapshot::Snapshot;

/// 選べるブランド (ブランドの印を並べる順)。サーバーの `GACHA_BRANDS` と同じ集合。
pub const GACHA_BRANDS: [&str; 8] = ["765as", "cg", "ml", "sidem", "sc", "gakuen", "876", "961"];

/// ALL にも入れないブランド (カバー曲や、アイマス以外のフェス)。サーバーの `EXCLUDED_BRAND` と同じ。
pub const GACHA_EXCLUDED_BRAND: &str = "other";

/// 1 日にたまるポイントの上限の既定値 (サーバーの `DAILY_CAP`)。表示はサーバーの値を優先する。
pub const GACHA_DAILY_CAP: u32 = 100;

/// レア度。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub enum GachaRarity {
    N,
    R,
    Sr,
    Ssr,
    Ur,
}

impl GachaRarity {
    pub const ALL: [GachaRarity; 5] = [GachaRarity::N, GachaRarity::R, GachaRarity::Sr, GachaRarity::Ssr, GachaRarity::Ur];

    pub fn parse(s: &str) -> Option<Self> {
        match s {
            "N" => Some(Self::N),
            "R" => Some(Self::R),
            "SR" => Some(Self::Sr),
            "SSR" => Some(Self::Ssr),
            "UR" => Some(Self::Ur),
            _ => None,
        }
    }

    pub fn label(self) -> &'static str {
        match self {
            Self::N => "N",
            Self::R => "R",
            Self::Sr => "SR",
            Self::Ssr => "SSR",
            Self::Ur => "UR",
        }
    }

    /// 開演の合図・寄るときの色の段階。
    pub fn stage(self) -> GachaStage {
        match self {
            Self::N | Self::R => GachaStage::White,
            Self::Sr => GachaStage::Gold,
            Self::Ssr | Self::Ur => GachaStage::Rainbow,
        }
    }
}

/// 合図・寄るときの色 (サーバーの `Stage`)。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub enum GachaStage {
    White,
    Gold,
    Rainbow,
}

impl GachaStage {
    pub fn parse(s: &str) -> Option<Self> {
        match s {
            "white" => Some(Self::White),
            "gold" => Some(Self::Gold),
            "rainbow" => Some(Self::Rainbow),
            _ => None,
        }
    }
}

/// 称号の種類。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum GachaItemKind {
    Song,
    Idol,
    Unit,
    Event,
}

impl GachaItemKind {
    /// 画面に並べる順。
    pub const ALL: [GachaItemKind; 4] = [Self::Song, Self::Idol, Self::Unit, Self::Event];

    /// 「曲」「アイドル」「ユニット」「公演」
    pub fn label(self) -> &'static str {
        match self {
            Self::Song => tr("曲"),
            Self::Idol => tr("アイドル"),
            Self::Unit => tr("ユニット"),
            Self::Event => tr("公演"),
        }
    }

    pub fn parse(s: &str) -> Option<Self> {
        match s {
            "song" => Some(Self::Song),
            "idol" => Some(Self::Idol),
            "unit" => Some(Self::Unit),
            "event" => Some(Self::Event),
            _ => None,
        }
    }

    /// サーバーの文字列。
    pub fn id(self) -> &'static str {
        match self {
            Self::Song => "song",
            Self::Idol => "idol",
            Self::Unit => "unit",
            Self::Event => "event",
        }
    }

    /// 札の英字の小見出し (キャンバスの SONG / IDOL / UNIT / LIVE)。
    pub fn tag(self) -> &'static str {
        match self {
            Self::Song => "SONG",
            Self::Idol => "IDOL",
            Self::Unit => "UNIT",
            Self::Event => "LIVE",
        }
    }
}

// ---------------------------------------------------------------------------
// 当たる候補の数
// ---------------------------------------------------------------------------

/// 当たる候補の数。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GachaPoolCount {
    pub songs: u32,
    pub idols: u32,
    pub units: u32,
    pub events: u32,
    pub total: u32,
}

/// 曲として出るもの (サーバーの `ORIGINAL_SONG`: Ver.・Remix・REM@STER を除く)。
///
/// サーバーは SQLite の `LIKE` で除くので、英字の大文字と小文字を区別しない (「-MR remix-」「〜 ver.」も出ない)。
/// ここで区別すると、出ない曲が「出る称号」と分母に入り、コンプリートできなくなる。
pub(crate) fn is_original_title(title: &str) -> bool {
    let title = title.to_ascii_lowercase();
    !["ver.", "remix", "rem@ster"].iter().any(|word| title.contains(word))
}

/// アイドルの id の頭 (`ml_xxx` → `ml`)。サーバーは id の頭でブランドを見る。
pub(crate) fn idol_brand_prefix(id: &str) -> &str {
    id.split_once('_').map(|(head, _)| head).unwrap_or("")
}

/// 当たる候補を数える。`brand` は None なら ALL。絞り方は [`crate::domain::gacha_collection`]。
pub fn pool_count(snap: &Snapshot, brand: Option<&str>) -> GachaPoolCount {
    let n = |kind| crate::domain::gacha_collection::pool_indexes(snap, brand, kind).len() as u32;
    let (songs, idols, units, events) =
        (n(GachaItemKind::Song), n(GachaItemKind::Idol), n(GachaItemKind::Unit), n(GachaItemKind::Event));
    GachaPoolCount { songs, idols, units, events, total: songs + idols + units + events }
}

/// 結果の札の 2 行目 (「ミリオン・出演 115公演」など)。手元のマスタに無ければ None。
pub fn item_detail(snap: &Snapshot, kind: GachaItemKind, id: &str) -> Option<String> {
    let brand_name = |b: Option<&str>| {
        b.and_then(|b| snap.brand_index_by_id.get(b)).map(|&i| snap.brands[i as usize].short_name.clone())
    };
    let join = |a: Option<String>, b: Option<String>| -> Option<String> {
        match (a, b) {
            (Some(a), Some(b)) => Some(format!("{a}・{b}")),
            (Some(a), None) => Some(a),
            (None, Some(b)) => Some(b),
            (None, None) => None,
        }
    };
    match kind {
        GachaItemKind::Song => {
            let s = &snap.songs[*snap.song_index_by_id.get(id)? as usize];
            let singer = s.singer_label.clone().or_else(|| s.unit_name.clone()).filter(|x| !x.is_empty());
            join(brand_name(s.brand_id.as_deref()), singer)
        }
        GachaItemKind::Idol => {
            let ii = *snap.idol_index_by_id.get(id)? as usize;
            let i = &snap.idols[ii];
            let shows = snap.cast_shows_by_idol.get(ii).map(|v| v.len()).unwrap_or(0);
            let shows = (shows > 0).then(|| trf("出演 {n}公演", &[("n", &shows)]));
            join(brand_name(i.brand_id.as_deref()), shows)
        }
        GachaItemKind::Unit => {
            let ui = *snap.unit_index_by_id.get(id)? as usize;
            let u = &snap.units[ui];
            let songs = snap.songs_by_unit.get(ui).map(|v| v.len()).unwrap_or(0);
            let songs = (songs > 0).then(|| trf("{n}曲", &[("n", &songs)]));
            join(brand_name(Some(u.brand_id.as_str())), songs)
        }
        GachaItemKind::Event => {
            let ei = *snap.event_index_by_id.get(id)? as usize;
            let e = &snap.events[ei];
            let shows = snap.shows_by_event.get(ei).map(|v| v.len()).unwrap_or(0);
            let shows = (shows > 0).then(|| trf("{n}公演", &[("n", &shows)]));
            join(brand_name(e.brand_id.as_deref()), shows)
        }
    }
}

// ---------------------------------------------------------------------------
// 値段・表
// ---------------------------------------------------------------------------

/// 1 回の値段 (サーバーの `cost`)。
#[derive(uniffi::Record, Clone, Copy, Debug, PartialEq, Eq)]
pub struct GachaCost {
    pub all: u32,
    pub brand: u32,
}

impl Default for GachaCost {
    fn default() -> Self {
        Self { all: 20, brand: 30 }
    }
}

/// 引くボタン 1 つ分。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GachaDrawButton {
    pub count: u32,
    /// 「1回引く」「10連引く」
    pub title: String,
    /// 「20pt」。無料のときは「今日は無料」。
    pub price_label: String,
    pub price: u32,
    /// 持っている pt で引けるか。
    pub affordable: bool,
}

/// 引く値段。ALL の 10 連は 1 日 1 回 無料 (`daily_free` は今日まだ使っていないか)。
pub fn draw_price(cost: GachaCost, brand_selected: bool, count: u32, daily_free: bool) -> u32 {
    if daily_free && count == 10 && !brand_selected {
        return 0;
    }
    count * if brand_selected { cost.brand } else { cost.all }
}

/// 1 回引く・10 連引くのボタン。
pub fn draw_buttons(cost: GachaCost, brand_selected: bool, daily_free: bool, balance: u32) -> Vec<GachaDrawButton> {
    [1u32, 10]
        .into_iter()
        .map(|count| {
            let price = draw_price(cost, brand_selected, count, daily_free);
            GachaDrawButton {
                count,
                title: if count == 10 { tr("10連引く").into() } else { trf("{count}回引く", &[("count", &count)]) },
                price_label: if price == 0 { tr("今日は無料").into() } else { format!("{price}pt") },
                price,
                affordable: balance >= price,
            }
        })
        .collect()
}

/// 引くボタンの上の一言。`complete` は、そのガチャの称号をひと通り集めたか。
pub fn draw_note(complete: bool) -> String {
    if complete {
        tr("10連で SR以上が1つ入る").into()
    } else {
        tr("10連で SR以上が1つ、持っていない称号が3つ入る").into()
    }
}

/// 足りないときの一言。
pub fn not_enough_text(balance: u32, price: u32) -> String {
    trf("あと{n}pt たまったら引ける", &[("n", &price.saturating_sub(balance))])
}

/// 値段と出る割合の 1 行。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GachaRateRow {
    pub rarity: GachaRarity,
    /// 箔の名前 (「紙」「銀の箔」…)。
    pub note: String,
    /// 「50%」
    pub rate: String,
}

/// 出るものの 1 行 (曲 60% など)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GachaKindRateRow {
    pub label: String,
    /// 「1つあたり 0.13%」。候補の数が分からないときは None。
    pub each: Option<String>,
    pub rate: String,
}

/// 値段と出る割合シートの中身。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GachaRatesSheet {
    /// 値段の下の一言 (毎日の無料)。
    pub price_note: String,
    /// UR から。
    pub rarities: Vec<GachaRateRow>,
    pub rarity_note: String,
    pub kinds: Vec<GachaKindRateRow>,
    /// もう一度出たら。
    pub repeats: Vec<String>,
}

/// 1 つあたりの割合。小さいものは桁を増やす (0.13%・0.025%)。
fn each_rate(percent: u32, n: u32) -> String {
    let v = f64::from(percent) / f64::from(n);
    if v >= 0.1 {
        format!("{v:.2}%")
    } else {
        format!("{v:.3}%")
    }
}

/// 値段と出る割合 (サーバーの `RARITY_PER_MILLE` / `KIND_WEIGHTS` と同じ値)。
///
/// `pool` はそのガチャの候補の数。候補が無い種類は出ないので行を出さず、その分は曲に足す
/// (サーバーも、足りない種類を曲で埋める)。
pub fn rates_sheet(pool: Option<&GachaPoolCount>) -> GachaRatesSheet {
    let r = |rarity, note: &str, rate: &str| GachaRateRow { rarity, note: note.into(), rate: rate.into() };
    let all = [
        (tr("曲"), 60u32, pool.map(|p| p.songs)),
        (tr("アイドル"), 20, pool.map(|p| p.idols)),
        (tr("ユニット"), 10, pool.map(|p| p.units)),
        (tr("公演"), 10, pool.map(|p| p.events)),
    ];
    let missing: u32 = all.iter().skip(1).filter(|k| k.2 == Some(0)).map(|k| k.1).sum();
    let kinds = all
        .iter()
        .enumerate()
        .filter(|(_, k)| k.2 != Some(0))
        .map(|(i, &(label, weight, n))| {
            let rate = if i == 0 { weight + missing } else { weight };
            GachaKindRateRow {
                label: label.into(),
                each: n.map(|n| trf("1つあたり {rate}", &[("rate", &each_rate(rate, n))])),
                rate: format!("{rate}%"),
            }
        })
        .collect();
    GachaRatesSheet {
        price_note: tr("ALLの10連は毎日1回無料。0時に戻る。").into(),
        rarities: vec![
            r(GachaRarity::Ur, tr("黒い紙に金の箔"), "0.5%"),
            r(GachaRarity::Ssr, tr("ホロの箔"), "4.5%"),
            r(GachaRarity::Sr, tr("金の箔"), "15%"),
            r(GachaRarity::R, tr("銀の箔"), "30%"),
            r(GachaRarity::N, tr("紙"), "50%"),
        ],
        rarity_note: tr("10連で SR以上が1つ、持っていない称号が3つ入る。").into(),
        kinds,
        repeats: vec![tr("レア度が1つ上がる").into(), tr("URなら、好きなSSRを1つ選べる").into()],
    }
}

/// サーバーの `rules[]` の 1 つ。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GachaPointRuleInput {
    pub kind: String,
    pub points: u32,
}

/// ポイントがつくことの 1 行。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GachaPointRow {
    pub label: String,
    pub points: u32,
}

/// ポイントがつくことシートの中身。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GachaPointsSheet {
    pub rows: Vec<GachaPointRow>,
    pub footnote: String,
}

/// 種類の名前と並び (キャンバスの順)。知らない種類は出さない。
const POINT_LABELS: [(&str, &str); 9] = [
    ("vote", "お題に投票"),
    ("rate", "お題に Good / Bad"),
    ("good_received", "自分のお題に Good が付く"),
    ("comment", "お題にコメント"),
    ("prediction", "セトリ予想"),
    ("attended", "参加記録"),
    ("edit", "編集が反映される"),
    ("poll_create", "お題を作る"),
    ("note", "ブログを公開"),
];

/// ポイントがつくこと。`rules` が空 (まだ読めていない) ならキャンバスの値で出す。
pub fn points_sheet(rules: &[GachaPointRuleInput], daily_cap: u32) -> GachaPointsSheet {
    const FALLBACK: [u32; 9] = [2, 3, 3, 3, 3, 5, 5, 10, 20];
    let rows = POINT_LABELS
        .iter()
        .enumerate()
        .filter_map(|(i, (kind, label))| {
            let points = if rules.is_empty() {
                Some(FALLBACK[i])
            } else {
                rules.iter().find(|r| r.kind == *kind).map(|r| r.points)
            }?;
            Some(GachaPointRow { label: tr(label).into(), points })
        })
        .collect();
    GachaPointsSheet {
        rows,
        footnote: trf("同じお題・同じ公演でつくのは1回だけ。1日{max}ptまで。", &[("max", &daily_cap)]),
    }
}

// ---------------------------------------------------------------------------
// 演出
// ---------------------------------------------------------------------------

/// サーバーの `effect` をそのまま受ける形 (文字列のまま渡してよい)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GachaEffectInput {
    pub cue: String,
    pub closeups: Vec<String>,
    /// 受けるだけで使わない。プチュンを出すかは、いちばん上のレア度で決める (gacha_show)。
    pub puchun: bool,
}

/// 当たった 1 枚 (演出と結果に要る分だけ)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GachaItemInput {
    pub kind: String,
    pub id: String,
    pub rarity: String,
    pub from: Option<String>,
    pub color: Option<String>,
    pub preview_song_id: Option<String>,
}

/// いちばんの当たりが何枚目か。同じレア度なら先に引いたもの。
pub fn top_item_index(items: &[GachaItemInput]) -> usize {
    let rank = |i: &GachaItemInput| GachaRarity::parse(&i.rarity).unwrap_or(GachaRarity::N);
    (0..items.len()).rev().max_by_key(|&i| rank(&items[i])).unwrap_or(0)
}

// ---------------------------------------------------------------------------
// 集めた称号
// ---------------------------------------------------------------------------

/// サーバーの `titles[]` の 1 つ。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GachaTitleInput {
    pub kind: String,
    pub id: String,
    pub rarity: String,
    pub title: String,
    pub color: Option<String>,
    pub count: u32,
}

/// 付けている称号 (サーバーの `worn`)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GachaWornInput {
    pub kind: String,
    pub id: String,
    pub rarity: String,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GachaTitleRow {
    pub kind: GachaItemKind,
    pub id: String,
    pub rarity: GachaRarity,
    pub title: String,
    /// 「SONG」「IDOL」「UNIT」「LIVE」
    pub kind_tag: String,
    pub color: Option<String>,
    /// 2 枚以上なら「×3」。
    pub dup_label: Option<String>,
    pub is_worn: bool,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GachaTitleGroup {
    pub rarity: GachaRarity,
    pub rows: Vec<GachaTitleRow>,
}

/// 称号をレア度ごと (UR から) にまとめる。空のレア度は出さない。並びは受け取った順 (サーバーは新しい順)。
pub fn title_groups(titles: &[GachaTitleInput], worn: Option<&GachaWornInput>) -> Vec<GachaTitleGroup> {
    GachaRarity::ALL
        .iter()
        .rev()
        .filter_map(|&rarity| {
            let rows: Vec<GachaTitleRow> = titles
                .iter()
                .filter(|t| GachaRarity::parse(&t.rarity) == Some(rarity))
                .filter_map(|t| {
                    let kind = GachaItemKind::parse(&t.kind)?;
                    Some(GachaTitleRow {
                        kind,
                        id: t.id.clone(),
                        rarity,
                        title: t.title.clone(),
                        kind_tag: kind.tag().into(),
                        color: t.color.clone().filter(|c| !c.is_empty()),
                        dup_label: (t.count > 1).then(|| format!("×{}", t.count)),
                        is_worn: worn.is_some_and(|w| w.kind == t.kind && w.id == t.id && w.rarity == t.rarity),
                    })
                })
                .collect();
            (!rows.is_empty()).then_some(GachaTitleGroup { rarity, rows })
        })
        .collect()
}

/// 結果の札の右肩。もう一度出て上がったら「R→SR」、もう一度出た UR は「SSRを選べる」。
/// `promoted_from` が無い前の応答では、2 枚目以降なら「2枚目」。
pub fn repeat_badge(rarity: &str, promoted_from: Option<&str>, has_pick: bool, count: u32) -> Option<String> {
    if has_pick {
        return Some(tr("SSRを選べる").into());
    }
    match (promoted_from.and_then(GachaRarity::parse), GachaRarity::parse(rarity)) {
        (Some(from), Some(to)) if from < to => Some(format!("{}→{}", from.label(), to.label())),
        _ => (count > 1).then(|| trf("{n}枚目", &[("n", &count)])),
    }
}

/// 持っている称号の数 (同じものを何枚引いても 1 つ)。
pub fn title_count(titles: &[GachaTitleInput]) -> u32 {
    titles.len() as u32
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::test_support::bundle_snapshot;

    #[test]
    fn only_the_daily_ten_of_all_is_free() {
        let c = GachaCost::default();
        assert_eq!(draw_price(c, false, 10, true), 0);
        assert_eq!(draw_price(c, false, 1, true), 20);
        assert_eq!(draw_price(c, false, 10, false), 200);
        assert_eq!(draw_price(c, true, 10, true), 300);
        assert_eq!(draw_price(c, true, 1, false), 30);
        let b = draw_buttons(c, false, true, 0);
        assert_eq!((b[0].title.as_str(), b[0].price_label.as_str(), b[0].affordable), ("1回引く", "20pt", false));
        assert_eq!((b[1].title.as_str(), b[1].price_label.as_str(), b[1].affordable), ("10連引く", "今日は無料", true));
    }

    #[test]
    fn versions_and_remixes_are_left_out_in_any_case() {
        for t in ["曲 (最上静香 Ver.)", "Thank You! -MR remix-", "FO(U)R(REMIX-A)", "グッドサイン (エンジェルスターズ ver.)", "曲 (REM@STER-A)", "曲 (Rem@ster)"] {
            assert!(!is_original_title(t), "{t}");
        }
        for t in ["Thank You!", "グッドサイン", "VERY!!", "Never say never", "THE IDOLM@STER"] {
            assert!(is_original_title(t), "{t}");
        }
    }

    #[test]
    fn rates_show_each_and_skip_missing_kinds() {
        let pool = GachaPoolCount { songs: 459, idols: 39, units: 72, events: 127, total: 697 };
        let s = rates_sheet(Some(&pool));
        assert_eq!(s.rarities[0].rarity, GachaRarity::Ur);
        assert_eq!(s.kinds[0].each.as_deref(), Some("1つあたり 0.13%"));
        assert_eq!(s.kinds[3].each.as_deref(), Some("1つあたり 0.079%"));
        let s = rates_sheet(Some(&GachaPoolCount { songs: 19, idols: 1, units: 0, events: 2, total: 22 }));
        assert_eq!(s.kinds.iter().map(|k| k.rate.as_str()).collect::<Vec<_>>(), vec!["70%", "20%", "10%"]);
        assert_eq!(rates_sheet(None).kinds[0].each, None);
    }

    #[test]
    fn badge_tells_what_the_repeat_did() {
        assert_eq!(repeat_badge("SR", Some("R"), false, 2).as_deref(), Some("R→SR"));
        assert_eq!(repeat_badge("UR", None, true, 3).as_deref(), Some("SSRを選べる"));
        assert_eq!(repeat_badge("N", None, false, 1), None);
        assert_eq!(repeat_badge("N", None, false, 2).as_deref(), Some("2枚目"));
    }

    #[test]
    fn top_item_is_the_first_of_the_highest() {
        let items: Vec<_> = ["N", "SR", "SSR", "SSR", "R"]
            .iter()
            .map(|r| GachaItemInput { kind: "song".into(), id: "x".into(), rarity: r.to_string(), from: None, color: None, preview_song_id: None })
            .collect();
        assert_eq!(top_item_index(&items), 2);
        assert_eq!(top_item_index(&[]), 0);
    }

    #[test]
    fn titles_group_from_ur_and_mark_worn() {
        let t = |rarity: &str, title: &str, count| GachaTitleInput {
            kind: "song".into(),
            id: title.into(),
            rarity: rarity.into(),
            title: title.into(),
            color: None,
            count,
        };
        let titles = vec![t("N", "蒼い鳥", 3), t("SR", "Thank You!", 1), t("N", "Naraku", 1)];
        let worn = GachaWornInput { kind: "song".into(), id: "Thank You!".into(), rarity: "SR".into() };
        let g = title_groups(&titles, Some(&worn));
        assert_eq!(g.iter().map(|g| g.rarity).collect::<Vec<_>>(), vec![GachaRarity::Sr, GachaRarity::N]);
        assert!(g[0].rows[0].is_worn);
        assert_eq!(g[1].rows[0].dup_label.as_deref(), Some("×3"));
    }

    #[test]
    fn points_sheet_follows_server_values() {
        let s = points_sheet(&[GachaPointRuleInput { kind: "vote".into(), points: 4 }], 100);
        assert_eq!(s.rows, vec![GachaPointRow { label: "お題に投票".into(), points: 4 }]);
        assert_eq!(points_sheet(&[], 100).rows.len(), 9);
        assert!(s.footnote.ends_with("1日100ptまで。"));
    }

    #[test]
    fn pool_counts_brand_subset() {
        let snap = bundle_snapshot();
        let all = pool_count(snap, None);
        let ml = pool_count(snap, Some("ml"));
        assert!(all.total > ml.total && ml.total > 0);
        assert!(ml.songs > 0 && ml.idols > 0);
        assert_eq!(all.total, all.songs + all.idols + all.units + all.events);
    }
}
