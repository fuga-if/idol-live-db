//! 称号ガチャ (Pポイントで引き、曲・アイドル・ユニット・ライブの称号が当たる) のアプリ側の規則。
//!
//! 引く・当たりを決める・演出 (合図の色・寄る色・プチュン) を決めるのはサーバー
//! (`imas-live-api/src/routes/gacha.ts`)。ここはその結果を **どう見せるか** だけを決める:
//!
//! - 当たる候補の数 (サーバーの `pickCards` と同じ絞り方を手元のマスタで数える)
//! - 値段のボタン (すべて 20pt・ブランドを選ぶ 30pt・はじめの 1 回は 0pt)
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
    pub fn parse(s: &str) -> Option<Self> {
        match s {
            "song" => Some(Self::Song),
            "idol" => Some(Self::Idol),
            "unit" => Some(Self::Unit),
            "event" => Some(Self::Event),
            _ => None,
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
fn is_original_title(title: &str) -> bool {
    !(title.contains("Ver.") || title.contains("Remix") || title.contains("REM@STER"))
}

/// アイドルの id の頭 (`ml_xxx` → `ml`)。サーバーは id の頭でブランドを見る。
fn idol_brand_prefix(id: &str) -> &str {
    id.split_once('_').map(|(head, _)| head).unwrap_or("")
}

/// 当たる候補を数える。`brand` は None なら「すべて」。
///
/// サーバーの `pickCards` と同じ絞り方 (曲は Ver.・Remix・REM@STER を除く、アイドルは選べるブランドの
/// id の頭のもの、ユニットは曲のあるもの、ライブは「〜出演部分」を除く)。
pub fn pool_count(snap: &Snapshot, brand: Option<&str>) -> GachaPoolCount {
    let brand = brand.filter(|b| !b.is_empty());
    let brand_ok = |b: Option<&str>| match brand {
        Some(want) => b == Some(want),
        None => true,
    };
    let songs = snap
        .songs
        .iter()
        .filter(|s| is_original_title(&s.title) && brand_ok(s.brand_id.as_deref()))
        .count() as u32;
    let idols = snap
        .idols
        .iter()
        .filter(|i| {
            let head = idol_brand_prefix(&i.id);
            GACHA_BRANDS.contains(&head) && brand.is_none_or(|b| head == b)
        })
        .count() as u32;
    let units = snap
        .units
        .iter()
        .enumerate()
        .filter(|(ui, u)| {
            snap.songs_by_unit.get(*ui).is_some_and(|s| !s.is_empty()) && brand_ok(Some(u.brand_id.as_str()))
        })
        .count() as u32;
    let events = snap
        .events
        .iter()
        .filter(|e| !e.name.contains("出演部分") && brand_ok(e.brand_id.as_deref()))
        .count() as u32;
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
    /// 「1回引く」「10回引く」
    pub title: String,
    /// 「20pt」。はじめの 1 回は「0pt」。
    pub price_label: String,
    /// 添え書き (10 回の「SR以上が1つ入る」)。
    pub note: Option<String>,
    pub price: u32,
    /// 持っている pt で引けるか。
    pub affordable: bool,
}

/// 引く値段。はじめの 1 回 (単発) は 0pt。
pub fn draw_price(cost: GachaCost, brand_selected: bool, count: u32, first_draw_free: bool) -> u32 {
    if first_draw_free && count == 1 {
        return 0;
    }
    count * if brand_selected { cost.brand } else { cost.all }
}

/// 1 回引く・10 回引くのボタン。
pub fn draw_buttons(cost: GachaCost, brand_selected: bool, first_draw_free: bool, balance: u32) -> Vec<GachaDrawButton> {
    [1u32, 10]
        .into_iter()
        .map(|count| {
            let price = draw_price(cost, brand_selected, count, first_draw_free);
            GachaDrawButton {
                count,
                title: trf("{count}回引く", &[("count", &count)]),
                price_label: format!("{price}pt"),
                note: (count == 10).then(|| tr("SR以上が1つ入る").to_string()),
                price,
                affordable: balance >= price,
            }
        })
        .collect()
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
    pub rate: String,
}

/// 値段と出る割合シートの中身。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GachaRatesSheet {
    pub rarities: Vec<GachaRateRow>,
    pub kinds: Vec<GachaKindRateRow>,
    pub footnote: String,
}

/// 値段と出る割合 (サーバーの `RARITY_PER_MILLE` / `KIND_WEIGHTS` と同じ値)。
pub fn rates_sheet() -> GachaRatesSheet {
    let r = |rarity, note: &str, rate: &str| GachaRateRow { rarity, note: note.into(), rate: rate.into() };
    let k = |label: &str, rate: &str| GachaKindRateRow { label: label.into(), rate: rate.into() };
    GachaRatesSheet {
        rarities: vec![
            r(GachaRarity::N, tr("紙"), "50%"),
            r(GachaRarity::R, tr("銀の箔"), "30%"),
            r(GachaRarity::Sr, tr("金の箔"), "15%"),
            r(GachaRarity::Ssr, tr("ホロの箔"), "4.5%"),
            r(GachaRarity::Ur, tr("黒い紙に金の箔"), "0.5%"),
        ],
        kinds: vec![k(tr("曲"), "60%"), k(tr("アイドル"), "20%"), k(tr("ユニット"), "10%"), k(tr("公演"), "10%")],
        footnote: tr("10回引くとSR以上が1つ入る。").into(),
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

/// 結果の札の右肩 (2 枚目以降なら「2枚目」)。
pub fn dup_badge(count: u32) -> Option<String> {
    (count > 1).then(|| trf("{n}枚目", &[("n", &count)]))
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
    fn price_first_draw_is_free_only_for_single() {
        let c = GachaCost::default();
        assert_eq!(draw_price(c, false, 1, true), 0);
        assert_eq!(draw_price(c, false, 10, true), 200);
        assert_eq!(draw_price(c, true, 1, false), 30);
        assert_eq!(draw_price(c, true, 10, false), 300);
        let b = draw_buttons(c, false, false, 199);
        assert_eq!(b[0].price_label, "20pt");
        assert!(b[0].affordable);
        assert_eq!(b[1].price_label, "200pt");
        assert!(!b[1].affordable);
        assert_eq!(b[1].note.as_deref(), Some("SR以上が1つ入る"));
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
