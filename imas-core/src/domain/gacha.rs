//! 称号ガチャ (Pポイントで引き、曲・アイドル・ユニット・ライブの称号が当たる) のアプリ側の規則。
//!
//! 引く・当たりを決める・演出 (合図の色・寄る色・プチュン・UR の小ネタ) を決めるのはサーバー
//! (`imas-live-api/src/routes/gacha.ts`)。ここはその結果を **どう見せるか** だけを決める:
//!
//! - 当たる候補の数 (サーバーの `pickCards` と同じ絞り方を手元のマスタで数える)
//! - 値段のボタン (すべて 20pt・ブランドを選ぶ 30pt・はじめの 1 回は 0pt)
//! - 値段と出る割合・ポイントがつくことの表
//! - 演出の時間割 (タップしてから何 ms に何を出すか) と光の柱の色
//! - めくるときの昇格 (from があれば 1 つ下で見せてから上げる)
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

    /// 1 つ下のレア度 (N の下は無い)。
    pub fn below(self) -> Option<Self> {
        match self {
            Self::N => None,
            Self::R => Some(Self::N),
            Self::Sr => Some(Self::R),
            Self::Ssr => Some(Self::Sr),
            Self::Ur => Some(Self::Ssr),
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

    /// 光の柱の色。白 N・青 R・金 SR・虹 SSR。UR は虹 (1 本ずつ違う色) で描く。
    pub fn pillar(self) -> GachaPillarColor {
        match self {
            Self::N => GachaPillarColor::White,
            Self::R => GachaPillarColor::Blue,
            Self::Sr => GachaPillarColor::Gold,
            Self::Ssr => GachaPillarColor::Rainbow,
            Self::Ur => GachaPillarColor::UltraRainbow,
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

/// 光の柱の色。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum GachaPillarColor {
    White,
    Blue,
    Gold,
    Rainbow,
    /// UR。虹の柱を 1 本ずつ違う色で。
    UltraRainbow,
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

/// UR のブランドの小ネタ (サーバーの `effect.urBrand`)。SideM はまだ無い。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum GachaUrEgg {
    /// ミリオン: 開演ブザーが鳴りながら赤い幕が上がる。
    Million,
    /// シンデレラ: 吊りモニターに針の時計。12 時で重なって鐘 12 回 → ガラスの靴が片方光る。
    Cinderella,
    /// 学マス: 暗いままチャイムの音だけ (絵は変えない)。
    Gakuen,
    /// 765AS: 客席のペンライトが端から 13 人のイメージカラーに変わる。
    As765,
    /// シャイニーカラーズ: モニターの下から白い羽が舞い上がり、青空に抜ける。
    ShinyColors,
}

impl GachaUrEgg {
    pub fn parse(brand: &str) -> Option<Self> {
        match brand {
            "ml" => Some(Self::Million),
            "cg" => Some(Self::Cinderella),
            "gakuen" => Some(Self::Gakuen),
            "765as" => Some(Self::As765),
            "sc" => Some(Self::ShinyColors),
            _ => None,
        }
    }
}

/// 765AS の小ネタで客席のペンライトが変わる 13 人の色 (端から順)。亜美・真美は 1 色。
pub const AS765_COLORS: [&str; 12] = [
    "#E22B30", // 春香
    "#2743D2", // 千早
    "#D3DDE9", // 雪歩
    "#F39939", // やよい
    "#01A860", // 律子
    "#9238BE", // あずさ
    "#FD99E1", // 伊織
    "#515558", // 真
    "#FFE43F", // 亜美・真美
    "#B4E04B", // 美希
    "#01ADB9", // 響
    "#A6126A", // 貴音
];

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
    pub puchun: bool,
    pub ur_brand: Option<String>,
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

/// 演出の 1 区切り。
#[derive(uniffi::Enum, Clone, Debug, PartialEq, Eq)]
pub enum GachaEffectStepKind {
    /// ステージに寄る (1〜3 回目)。色は `stage`。
    Closeup { index: u32, stage: GachaStage },
    /// プチュン (黒い画面に白い横線)。
    Puchun,
    /// UR のブランドの小ネタ。
    Egg { egg: GachaUrEgg },
    /// 当たりの色 (いちばん上のレア度の色。UR は虹のペンライト)。
    Hit { stage: GachaStage, is_ur: bool },
    /// アイドルが当たった: モニターにシルエット・ペンライトがその子の色・曲がソロ曲に。
    Spotlight { color: String, preview_song_id: Option<String> },
    /// 床から光の柱が立つ。ここで止まってめくるのを待つ。
    Pillars,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GachaEffectStep {
    pub kind: GachaEffectStepKind,
    /// タップで開演してからの ms。
    pub start_ms: u32,
    pub duration_ms: u32,
}

/// 光の柱 1 本。`from` があれば `from` の色で立ってから上 (`to`) に変わる。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GachaPillar {
    pub from: Option<GachaPillarColor>,
    pub to: GachaPillarColor,
}

/// 演出の全体。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GachaEffectPlan {
    /// 「タップで開演」の文字の色 (合図)。
    pub cue: GachaStage,
    /// タップの前に会場を回る長さ。
    pub tour_ms: u32,
    pub steps: Vec<GachaEffectStep>,
    /// 光の柱 (引いた順)。単発も 10 回のときと同じ幅で 1 本。
    pub pillars: Vec<GachaPillar>,
    /// 光の柱が立ち終わるまでの ms (ここからめくれる)。
    pub total_ms: u32,
}

/// タップの前に会場を回る長さ。
pub const TOUR_MS: u32 = 1000;
const CLOSEUP_MS: u32 = 850;
const PUCHUN_MS: u32 = 400;
const EGG_MS: u32 = 1700;
const HIT_MS: u32 = 600;
const SPOTLIGHT_MS: u32 = 1400;
const PILLARS_MS: u32 = 900;

fn top_item(items: &[GachaItemInput]) -> Option<(GachaRarity, &GachaItemInput)> {
    // 同じレア度なら先に引いたもの。
    items
        .iter()
        .filter_map(|i| GachaRarity::parse(&i.rarity).map(|r| (r, i)))
        .fold(None, |best: Option<(GachaRarity, &GachaItemInput)>, (r, i)| match best {
            Some((br, _)) if br >= r => best,
            _ => Some((r, i)),
        })
}

/// 演出の時間割。サーバーの effect に従い、結果より上の色は出さない (effect がそうなっている)。
///
/// UR のときはプチュンのあとに小ネタの 1.7 秒を足す (キャンバス「URの小ネタ」の流れ:
/// 1.9s 2回目まで金 → 2.7s プチュン → 2.7〜4.4s 小ネタ → 4.4s 虹 → 5.0s 光の柱)。
pub fn effect_plan(effect: &GachaEffectInput, items: &[GachaItemInput]) -> GachaEffectPlan {
    let stage_at = |i: usize| effect.closeups.get(i).and_then(|s| GachaStage::parse(s));
    let top = top_item(items);
    let top_rarity = top.map(|(r, _)| r).unwrap_or(GachaRarity::N);
    let top_stage = top_rarity.stage();
    let cue = GachaStage::parse(&effect.cue).unwrap_or(GachaStage::White).min(top_stage);
    let c1 = stage_at(0).unwrap_or(cue).min(top_stage);
    let c2 = stage_at(1).unwrap_or(c1).max(c1).min(top_stage);
    let c3 = stage_at(2).unwrap_or(top_stage).max(c2).min(top_stage);
    let is_ur = top_rarity == GachaRarity::Ur;
    // UR はサーバーが必ずプチュンを付ける。手元でも UR なら付けて見せる。
    let puchun = effect.puchun || is_ur;
    let egg = if is_ur { effect.ur_brand.as_deref().and_then(GachaUrEgg::parse) } else { None };

    let mut steps = Vec::new();
    let mut t = 0u32;
    let mut push = |steps: &mut Vec<GachaEffectStep>, kind, dur: u32, t: &mut u32| {
        steps.push(GachaEffectStep { kind, start_ms: *t, duration_ms: dur });
        *t += dur;
    };
    push(&mut steps, GachaEffectStepKind::Closeup { index: 1, stage: c1 }, CLOSEUP_MS, &mut t);
    push(&mut steps, GachaEffectStepKind::Closeup { index: 2, stage: c2 }, CLOSEUP_MS, &mut t);
    if puchun {
        // 3 回目に寄る途中で切れる (2 回目までの色のまま終わりそうに見せる)。
        match egg {
            Some(egg) => push(&mut steps, GachaEffectStepKind::Egg { egg }, EGG_MS, &mut t),
            None => push(&mut steps, GachaEffectStepKind::Puchun, PUCHUN_MS, &mut t),
        }
        push(&mut steps, GachaEffectStepKind::Hit { stage: c3, is_ur }, HIT_MS, &mut t);
    } else {
        // 3 回目に寄ったところが当たりの色 (ここで上がるのが昇格)。
        push(&mut steps, GachaEffectStepKind::Closeup { index: 3, stage: c3 }, CLOSEUP_MS, &mut t);
    }
    if let Some((_, item)) = top.filter(|(_, i)| GachaItemKind::parse(&i.kind) == Some(GachaItemKind::Idol)) {
        let color = item.color.clone().filter(|c| !c.is_empty()).unwrap_or_else(|| "#FFFFFF".into());
        push(
            &mut steps,
            GachaEffectStepKind::Spotlight { color, preview_song_id: item.preview_song_id.clone() },
            SPOTLIGHT_MS,
            &mut t,
        );
    }
    push(&mut steps, GachaEffectStepKind::Pillars, PILLARS_MS, &mut t);

    let pillars = items
        .iter()
        .map(|i| {
            let to = GachaRarity::parse(&i.rarity).unwrap_or(GachaRarity::N);
            let from = i
                .from
                .as_deref()
                .and_then(GachaRarity::parse)
                .filter(|f| *f < to)
                .map(|f| f.pillar());
            GachaPillar { from, to: to.pillar() }
        })
        .collect();
    GachaEffectPlan { cue, tour_ms: TOUR_MS, steps, pillars, total_ms: t }
}

/// めくるときに見せるレア度の順 (from があれば 1 つ下で見せてから上げる)。
pub fn reveal_sequence(rarity: &str, from: Option<&str>) -> Vec<GachaRarity> {
    let to = GachaRarity::parse(rarity).unwrap_or(GachaRarity::N);
    match from.and_then(GachaRarity::parse).filter(|f| *f < to) {
        Some(f) => vec![f, to],
        None => vec![to],
    }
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

    fn item(kind: &str, rarity: &str, from: Option<&str>) -> GachaItemInput {
        GachaItemInput {
            kind: kind.into(),
            id: "x".into(),
            rarity: rarity.into(),
            from: from.map(Into::into),
            color: Some("#6495CF".into()),
            preview_song_id: None,
        }
    }

    fn effect(cue: &str, c: [&str; 3], puchun: bool, ur: Option<&str>) -> GachaEffectInput {
        GachaEffectInput {
            cue: cue.into(),
            closeups: c.iter().map(|s| s.to_string()).collect(),
            puchun,
            ur_brand: ur.map(Into::into),
        }
    }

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
    fn plan_without_puchun_ends_on_third_closeup() {
        let p = effect_plan(&effect("white", ["white", "gold", "gold"], false, None), &[item("song", "SR", None)]);
        assert_eq!(p.cue, GachaStage::White);
        let kinds: Vec<_> = p.steps.iter().map(|s| &s.kind).collect();
        assert!(matches!(kinds[2], GachaEffectStepKind::Closeup { index: 3, stage: GachaStage::Gold }));
        assert!(matches!(kinds.last(), Some(GachaEffectStepKind::Pillars)));
        assert_eq!(p.pillars, vec![GachaPillar { from: None, to: GachaPillarColor::Gold }]);
    }

    #[test]
    fn plan_never_shows_color_above_result() {
        // サーバーが誤って虹を返しても、結果が R なら白で止める。
        let p = effect_plan(&effect("rainbow", ["rainbow", "rainbow", "rainbow"], false, None), &[item("song", "R", None)]);
        assert_eq!(p.cue, GachaStage::White);
        assert!(p.steps.iter().all(|s| !matches!(s.kind, GachaEffectStepKind::Closeup { stage: GachaStage::Rainbow, .. })));
    }

    #[test]
    fn ur_adds_egg_then_rainbow() {
        let p = effect_plan(&effect("gold", ["gold", "gold", "rainbow"], true, Some("ml")), &[item("song", "UR", None)]);
        let egg = p.steps.iter().find(|s| matches!(s.kind, GachaEffectStepKind::Egg { .. })).unwrap();
        assert_eq!(egg.kind, GachaEffectStepKind::Egg { egg: GachaUrEgg::Million });
        assert_eq!(egg.start_ms, 1700);
        assert_eq!(egg.duration_ms, 1700);
        let hit = p.steps.iter().find(|s| matches!(s.kind, GachaEffectStepKind::Hit { .. })).unwrap();
        assert_eq!(hit.kind, GachaEffectStepKind::Hit { stage: GachaStage::Rainbow, is_ur: true });
        assert_eq!(hit.start_ms, 3400);
        // SideM (null) はプチュンのあとそのまま虹。
        let p = effect_plan(&effect("gold", ["gold", "gold", "rainbow"], true, None), &[item("song", "UR", None)]);
        assert!(p.steps.iter().any(|s| s.kind == GachaEffectStepKind::Puchun));
    }

    #[test]
    fn idol_on_top_gets_spotlight_and_pillar_promotes() {
        let items = vec![item("song", "N", None), item("idol", "SSR", Some("SR"))];
        let p = effect_plan(&effect("white", ["white", "gold", "rainbow"], false, None), &items);
        assert!(p.steps.iter().any(|s| matches!(&s.kind, GachaEffectStepKind::Spotlight { color, .. } if color == "#6495CF")));
        assert_eq!(p.pillars[1], GachaPillar { from: Some(GachaPillarColor::Gold), to: GachaPillarColor::Rainbow });
        assert_eq!(reveal_sequence("SSR", Some("SR")), vec![GachaRarity::Sr, GachaRarity::Ssr]);
        assert_eq!(reveal_sequence("SR", Some("SSR")), vec![GachaRarity::Sr]);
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
