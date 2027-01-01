//! みんなの投票 v2 の規則 (docs/POLLS-V2.md §2・§4 が契約)。
//!
//! - お題の種類の名前・助数詞・印字 ([`poll_target_meta`])。
//! - 候補の id の作り方と読み方 (ペア `a|b`・披露 `show|song`)。サーバは形だけ確かめる。
//! - 主役の種類と見出し (「花海咲季のお題」)。
//! - 投票者の属性 (端末に保存する形・POST に添える形・P歴の区切り・年代の見直し)。
//! - 締切後の区分 (男女・年代・P歴・担当) の見せ方と、候補のブランド別。
//! - ユニットの顔 (集合 / 縞) の大きさの線と並べ方。

use std::collections::{BTreeMap, HashMap};

use serde::{Deserialize, Serialize};

use crate::domain::display_language::{tr, trf};
use crate::domain::jst_day::JST_OFFSET_SECONDS;
use crate::domain::poll_result_card::{competition_ranks, PollCardTarget};

// ---------------------------------------------------------------------------
// お題の種類
// ---------------------------------------------------------------------------

/// お題の種類の言葉。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollTargetMeta {
    /// 「曲」「ペア」… (作る画面の選択・札)。
    pub label: String,
    /// 助数詞 (「38曲」「24組」)。
    pub count_unit: String,
    /// 英字の印字 (`SONG` / `PAIR` / `SETLIST`)。
    pub imprint: String,
    /// API の target_type。
    pub wire: String,
}

/// 作る画面に並べる順。
pub const POLL_TARGETS_IN_ORDER: [PollCardTarget; 7] = [
    PollCardTarget::Song,
    PollCardTarget::Idol,
    PollCardTarget::Unit,
    PollCardTarget::Pair,
    PollCardTarget::Event,
    PollCardTarget::Show,
    PollCardTarget::Performance,
];

/// 作る画面の募集期間の選択肢 (日) と既定。サーバは 1〜30 日に丸め、送らなければ 14 日。
pub const POLL_DAY_OPTIONS: [u32; 3] = [7, 14, 30];
pub const POLL_DEFAULT_DAYS: u32 = 14;
/// 指定候補の上限 (サーバの scope_entity_ids の maxLen)。
pub const POLL_MANUAL_MAX: u32 = 500;

pub fn poll_target_meta(target: PollCardTarget) -> PollTargetMeta {
    let (label, count_unit, imprint, wire) = match target {
        PollCardTarget::Song => (tr("曲"), tr("曲"), "SONG", "song"),
        PollCardTarget::Idol => (tr("アイドル"), tr("人"), "IDOL", "idol"),
        PollCardTarget::Unit => (tr("ユニット"), tr("組"), "UNIT", "unit"),
        PollCardTarget::Pair => (tr("ペア"), tr("組"), "PAIR", "pair"),
        PollCardTarget::Event => (tr("ライブ"), tr("本"), "LIVE", "event"),
        PollCardTarget::Show => (tr("公演"), tr("公演"), "SHOW", "show"),
        PollCardTarget::Performance => (tr("披露"), tr("件"), "SETLIST", "performance"),
    };
    PollTargetMeta {
        label: label.into(),
        count_unit: count_unit.into(),
        imprint: imprint.into(),
        wire: wire.into(),
    }
}

pub fn poll_target_from_wire(wire: &str) -> Option<PollCardTarget> {
    POLL_TARGETS_IN_ORDER.into_iter().find(|t| poll_target_meta(*t).wire == wire)
}

// ---------------------------------------------------------------------------
// 候補の id
// ---------------------------------------------------------------------------

const KEY_SEP: char = '|';

/// ペアの id。2 人の id を文字列の小さい順に `|` でつなぐ。同じ人・空・`|` を含む id は None。
pub fn poll_pair_key(a: &str, b: &str) -> Option<String> {
    if a.is_empty() || b.is_empty() || a == b || a.contains(KEY_SEP) || b.contains(KEY_SEP) {
        return None;
    }
    let (lo, hi) = if a < b { (a, b) } else { (b, a) };
    Some(format!("{lo}{KEY_SEP}{hi}"))
}

/// ペアの id から 2 人の id (小さい順)。形が違えば空。
pub fn poll_pair_members(key: &str) -> Vec<String> {
    let parts: Vec<&str> = key.split(KEY_SEP).collect();
    match parts.as_slice() {
        [a, b] if !a.is_empty() && !b.is_empty() && a < b => vec![a.to_string(), b.to_string()],
        _ => Vec::new(),
    }
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PerformanceKeyParts {
    pub show_id: String,
    pub song_id: String,
}

/// 披露の id (`show_id|song_id`)。
pub fn poll_performance_key(show_id: &str, song_id: &str) -> String {
    format!("{show_id}{KEY_SEP}{song_id}")
}

pub fn poll_performance_parts(key: &str) -> Option<PerformanceKeyParts> {
    let parts: Vec<&str> = key.split(KEY_SEP).collect();
    match parts.as_slice() {
        [show, song] if !show.is_empty() && !song.is_empty() => {
            Some(PerformanceKeyParts { show_id: show.to_string(), song_id: song.to_string() })
        }
        _ => None,
    }
}

// ---------------------------------------------------------------------------
// 主役
// ---------------------------------------------------------------------------

#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum PollSubjectKind {
    Idol,
    Unit,
    Song,
    Event,
    Show,
}

impl PollSubjectKind {
    pub fn wire(self) -> &'static str {
        match self {
            PollSubjectKind::Idol => "idol",
            PollSubjectKind::Unit => "unit",
            PollSubjectKind::Song => "song",
            PollSubjectKind::Event => "event",
            PollSubjectKind::Show => "show",
        }
    }
}

pub fn poll_subject_from_wire(wire: &str) -> Option<PollSubjectKind> {
    [
        PollSubjectKind::Idol,
        PollSubjectKind::Unit,
        PollSubjectKind::Song,
        PollSubjectKind::Event,
        PollSubjectKind::Show,
    ]
    .into_iter()
    .find(|k| k.wire() == wire)
}

/// `/polls/subjects` の keys に入れる 1 つ (`idol:ID`)。
pub fn poll_subject_query_key(kind: PollSubjectKind, id: &str) -> String {
    format!("{}:{id}", kind.wire())
}

/// 主役つきお題の見出し (「花海咲季のお題」)。
pub fn poll_subject_heading(name: &str) -> String {
    trf("{name}のお題", &[("name", &name)])
}

/// 一覧の行の題の上の印字 (「SONG · 花海咲季のお題」/ 主役なし「SONG」)。
pub fn poll_row_imprint(target: PollCardTarget, subject_name: Option<&str>) -> String {
    let imprint = poll_target_meta(target).imprint;
    match subject_name.filter(|n| !n.is_empty()) {
        Some(name) => format!("{imprint} · {}", poll_subject_heading(name)),
        None => imprint,
    }
}

// ---------------------------------------------------------------------------
// 投票者の属性
// ---------------------------------------------------------------------------

#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub enum VoterGender {
    #[serde(rename = "male")]
    Male,
    #[serde(rename = "female")]
    Female,
}

#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub enum AgeBand {
    #[serde(rename = "10s")]
    Teens,
    #[serde(rename = "20s")]
    Twenties,
    #[serde(rename = "30s")]
    Thirties,
    #[serde(rename = "40s")]
    Forties,
    #[serde(rename = "50s+")]
    FiftiesPlus,
}

const AGE_BANDS: [AgeBand; 5] =
    [AgeBand::Teens, AgeBand::Twenties, AgeBand::Thirties, AgeBand::Forties, AgeBand::FiftiesPlus];

impl AgeBand {
    fn wire(self) -> &'static str {
        match self {
            AgeBand::Teens => "10s",
            AgeBand::Twenties => "20s",
            AgeBand::Thirties => "30s",
            AgeBand::Forties => "40s",
            AgeBand::FiftiesPlus => "50s+",
        }
    }
    fn label(self) -> &'static str {
        match self {
            AgeBand::Teens => tr("10代"),
            AgeBand::Twenties => tr("20代"),
            AgeBand::Thirties => tr("30代"),
            AgeBand::Forties => tr("40代"),
            AgeBand::FiftiesPlus => tr("50代以上"),
        }
    }
}

impl VoterGender {
    fn wire(self) -> &'static str {
        match self {
            VoterGender::Male => "male",
            VoterGender::Female => "female",
        }
    }
}

/// 投票に添える属性。アカウント (サーバの users 行) に保存し、端末には写しを持つ。
/// どれも None / false が「答えない」。
#[derive(uniffi::Record, Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct VoterAttributes {
    #[serde(default)]
    pub gender: Option<VoterGender>,
    #[serde(default)]
    pub age: Option<AgeBand>,
    /// P になった年 (西暦)。
    #[serde(default)]
    pub career_start_year: Option<u32>,
    /// 担当ブランド (メイン) を添えるか。
    #[serde(default)]
    pub share_brands: bool,
    /// はじめての投票で 1 度だけ聞くシートを出したか (出したら以後は聞かない)。
    #[serde(default)]
    pub prompted: bool,
}

pub fn voter_attributes_to_json(attrs: &VoterAttributes) -> String {
    serde_json::to_string(attrs).unwrap_or_default()
}

/// 保存の形から戻す。空・壊れていれば既定 (全部答えない)。
pub fn voter_attributes_from_json(json: &str) -> VoterAttributes {
    serde_json::from_str(json).unwrap_or_default()
}

/// P歴の区切り。`current_year - start` が 0 / 1〜2 / 3〜4 / 5〜9 / 10〜。
fn career_band_wire(start_year: u32, current_year: u32) -> Option<&'static str> {
    if start_year > current_year {
        return None;
    }
    Some(match current_year - start_year {
        0 => "lt1",
        1..=2 => "1-3",
        3..=4 => "3-5",
        5..=9 => "5-10",
        _ => "10+",
    })
}

const CAREER_BANDS: [&str; 5] = ["lt1", "1-3", "3-5", "5-10", "10+"];

fn career_label(wire: &str) -> Option<&'static str> {
    Some(match wire {
        "lt1" => tr("P歴 1年未満"),
        "1-3" => tr("P歴 1〜3年"),
        "3-5" => tr("P歴 3〜5年"),
        "5-10" => tr("P歴 5〜10年"),
        "10+" => tr("P歴 10年以上"),
        _ => return None,
    })
}

/// 担当ブランドを添えるときに送る数の上限 (サーバの上限と同じ)。
const MAX_BRANDS: usize = 16;

/// POST /polls/:id/votes の `attrs` (JSON)。何も答えていなければ None。
pub fn voter_attrs_payload(attrs: &VoterAttributes, main_brand_ids: &[String], current_year: u32) -> Option<String> {
    let mut map = serde_json::Map::new();
    if let Some(g) = attrs.gender {
        map.insert("gender".into(), g.wire().into());
    }
    if let Some(a) = attrs.age {
        map.insert("age".into(), a.wire().into());
    }
    if let Some(band) = attrs.career_start_year.and_then(|y| career_band_wire(y, current_year)) {
        map.insert("career".into(), band.into());
    }
    if attrs.share_brands {
        let brands: Vec<serde_json::Value> = main_brand_ids
            .iter()
            .filter(|b| !b.is_empty() && b.chars().count() <= 32)
            .take(MAX_BRANDS)
            .map(|b| b.clone().into())
            .collect();
        if !brands.is_empty() {
            map.insert("brands".into(), brands.into());
        }
    }
    (!map.is_empty()).then(|| serde_json::Value::Object(map).to_string())
}

/// 保存の形の属性に 1 つでも答えがあるか (バックアップに載せる・取り込むの判定)。
pub fn voter_attributes_answered(json: &str) -> bool {
    let a = voter_attributes_from_json(json);
    a.gender.is_some() || a.age.is_some() || a.career_start_year.is_some() || a.share_brands
}

/// 聞くシートを閉じたあと・設定で動かしたあとに保存する値。どちらで閉じても聞いたことにする。
/// `record` が false (「あとで」) なら入力は捨てて、保存済みの値のまま。
pub fn voter_attributes_settled(saved: &VoterAttributes, draft: &VoterAttributes, record: bool) -> VoterAttributes {
    let mut next = if record { draft.clone() } else { saved.clone() };
    next.prompted = true;
    next
}

/// アカウントの保存先 (PUT /users/me/voter-attributes) に送る本文。
pub fn voter_attributes_account_body(attrs: &VoterAttributes) -> String {
    serde_json::json!({ "voter_attributes": attrs }).to_string()
}

/// アカウントの応答 (`{"voter_attributes": {...} | null}`) から属性を読む。まだ保存していなければ None。
pub fn voter_attributes_from_account(body: &str) -> Option<VoterAttributes> {
    let v: serde_json::Value = serde_json::from_str(body).ok()?;
    let attrs = v.get("voter_attributes").filter(|a| a.is_object())?;
    serde_json::from_value(attrs.clone()).ok()
}

/// アカウントから読んだあとの手順。
#[derive(uniffi::Enum, Clone, Debug, PartialEq, Eq)]
pub enum VoterAttributesAccountSync {
    /// アカウントの値を使う (端末に古い値があっても捨てる)。
    Adopt { attrs: VoterAttributes },
    /// アカウントに無く、端末に前の版で保存した値がある → アカウントへ移す。
    UploadLegacy { attrs: VoterAttributes },
    /// どちらにも無い (はじめての投票で聞く)。
    Empty,
}

/// アカウントの値 (`account`) と、前の版が端末に保存した値 (`legacy_json`) から手順を決める。
/// 端末の値は、何か答えたか一度でも聞いたときだけ移す。
pub fn voter_attributes_account_sync(account: Option<VoterAttributes>, legacy_json: &str) -> VoterAttributesAccountSync {
    if let Some(attrs) = account {
        return VoterAttributesAccountSync::Adopt { attrs };
    }
    let legacy = voter_attributes_from_json(legacy_json);
    if legacy.prompted || voter_attributes_answered(legacy_json) {
        VoterAttributesAccountSync::UploadLegacy { attrs: legacy }
    } else {
        VoterAttributesAccountSync::Empty
    }
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct VoterGenderOption {
    pub label: String,
    pub value: Option<VoterGender>,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct AgeBandOption {
    pub label: String,
    pub value: Option<AgeBand>,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct CareerYearOption {
    pub label: String,
    pub value: Option<u32>,
}

const UNANSWERED: &str = "答えない";

pub fn voter_gender_options() -> Vec<VoterGenderOption> {
    vec![
        VoterGenderOption { label: tr("男性").into(), value: Some(VoterGender::Male) },
        VoterGenderOption { label: tr("女性").into(), value: Some(VoterGender::Female) },
        VoterGenderOption { label: tr(UNANSWERED).into(), value: None },
    ]
}

pub fn age_band_options() -> Vec<AgeBandOption> {
    AGE_BANDS
        .iter()
        .map(|a| AgeBandOption { label: a.label().into(), value: Some(*a) })
        .chain(std::iter::once(AgeBandOption { label: tr(UNANSWERED).into(), value: None }))
        .collect()
}

/// P になった年の選択肢 (今年から 2005 年まで新しい順、最後に答えない)。
pub const FIRST_CAREER_YEAR: u32 = 2005;

pub fn career_year_options(current_year: u32) -> Vec<CareerYearOption> {
    (FIRST_CAREER_YEAR..=current_year.max(FIRST_CAREER_YEAR))
        .rev()
        .map(|y| CareerYearOption { label: trf("{y}年", &[("y", &y)]), value: Some(y) })
        .chain(std::iter::once(CareerYearOption { label: tr(UNANSWERED).into(), value: None }))
        .collect()
}

/// はじめての投票で 1 度だけ聞くシートの言葉 (アプリの VoterAttributesPromptSheet / VoterAttributesFields と同じ)。
/// Web からは担当が見えないので、Web のシートは「担当ブランドを添える」を出さない (`footer` もそれに触れない)。
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct VoterAttributesPromptTexts {
    pub title: String,
    pub section: String,
    pub footer: String,
    pub gender: String,
    pub age: String,
    pub career: String,
    /// 入力を捨てて投票を続ける (聞いたことにする)。
    pub later: String,
    /// 入力を保存して投票を続ける。
    pub record: String,
}

pub fn voter_attributes_prompt_texts() -> VoterAttributesPromptTexts {
    VoterAttributesPromptTexts {
        title: tr("投票に添える属性").into(),
        section: tr("あなたについて").into(),
        footer: tr("アカウントに保存して、これからの投票すべてに添えます。アプリの設定のアカウントからいつでも変えられます。どれも答えなくても投票できます。締切のあとに「女性P の 1 位」「P歴 10 年以上の 1 位」のように分けた結果が出ます。10 人に満たない区分は出しません。")
            .into(),
        gender: tr("性別").into(),
        age: tr("年代").into(),
        career: tr("Pになった年").into(),
        later: tr("あとで").into(),
        record: tr("記録する").into(),
    }
}

/// はじめての投票で聞くシートを出すか。アカウントにまだ保存が無い (`None`) か、保存はあるが聞いていない。
pub fn voter_attributes_needs_prompt(account: Option<&VoterAttributes>) -> bool {
    account.is_none_or(|a| !a.prompted)
}

/// 設定の行の値の文言 (「女性」「20代」「2018年」「答えない」)。
pub fn voter_gender_label(g: Option<VoterGender>) -> String {
    match g {
        Some(VoterGender::Male) => tr("男性").into(),
        Some(VoterGender::Female) => tr("女性").into(),
        None => tr(UNANSWERED).into(),
    }
}

pub fn age_band_label(a: Option<AgeBand>) -> String {
    a.map(|a| a.label().to_string()).unwrap_or_else(|| tr(UNANSWERED).into())
}

pub fn career_year_label(y: Option<u32>) -> String {
    y.map(|y| trf("{y}年", &[("y", &y)])).unwrap_or_else(|| tr(UNANSWERED).into())
}

// ---------------------------------------------------------------------------
// 締切後の区分
// ---------------------------------------------------------------------------

/// 区分を出す投票者数の下限 (サーバの線と同じ)。
pub const SEGMENT_MIN_VOTERS: u32 = 10;
/// 1 区分に並べる上限。
const SEGMENT_ROWS: usize = 10;
const HIDDEN_NOTE: &str = "人数が少ないので出しません";

#[derive(Deserialize)]
struct SegEntryWire {
    entity_id: String,
    vote_count: u32,
}

#[derive(Deserialize)]
struct SegWire {
    segment: String,
    /// 伏せた区分は null (人数から差し引きで割り出されないよう、サーバが出さない)。
    #[serde(default)]
    voters: Option<u32>,
    #[serde(default)]
    hidden: bool,
    #[serde(default)]
    entries: Vec<SegEntryWire>,
}

#[derive(Deserialize)]
struct AxisWire {
    axis: String,
    #[serde(default)]
    segments: Vec<SegWire>,
}

#[derive(Deserialize)]
struct SegmentsWire {
    #[serde(default)]
    total_voters: u32,
    #[serde(default)]
    answered_voters: u32,
    #[serde(default)]
    axes: Vec<AxisWire>,
}

/// 全体のランキングの 1 行 (票の多い順で渡す)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollSegmentEntryInput {
    pub entity_id: String,
    pub vote_count: u32,
}

/// ブランドの短い名前 (「シャニ」)。担当の区分の名前 (「シャニP」) に使う。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct BrandShortName {
    pub brand_id: String,
    pub short_name: String,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollSegmentRow {
    pub rank: u32,
    pub entity_id: String,
    pub vote_count: u32,
    /// 全体と順位が違うときの添え書き (「全体では 5 位」)。全体に無い・同じなら None。
    pub overall_note: Option<String>,
}

/// 区分 1 つ (男性P・20代…)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollSegmentSection {
    pub key: String,
    pub title: String,
    /// 「88 人」。
    pub voters_label: String,
    /// 伏せたときの文言。伏せていなければ None。
    pub hidden_note: Option<String>,
    pub rows: Vec<PollSegmentRow>,
}

#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq)]
pub enum PollSegmentAxis {
    Gender,
    Age,
    Career,
    Brand,
}

/// 切り口のタブ 1 つ。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollSegmentTab {
    pub axis: PollSegmentAxis,
    /// タブの名前 (男女 / 年代 / P歴 / 担当)。
    pub label: String,
    /// 担当タブは「各担当の 1 位」を 1 行ずつ (true)。ほかは区分ごとの上位。
    pub winners_only: bool,
    pub sections: Vec<PollSegmentSection>,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollSegmentView {
    pub total_voters: u32,
    pub answered_voters: u32,
    /// タブの下の注 (「答えない 61 人は全体にだけ入ります」)。答えない人がいなければ None。
    pub unanswered_note: Option<String>,
    /// 区分が 1 つも無い軸はタブを出さない。
    pub tabs: Vec<PollSegmentTab>,
}

fn axis_of(wire: &str) -> Option<(PollSegmentAxis, &'static str)> {
    Some(match wire {
        "gender" => (PollSegmentAxis::Gender, tr("男女")),
        "age" => (PollSegmentAxis::Age, tr("年代")),
        "career" => (PollSegmentAxis::Career, tr("P歴")),
        "brand" => (PollSegmentAxis::Brand, tr("担当")),
        _ => return None,
    })
}

fn segment_title(axis: PollSegmentAxis, key: &str, brands: &HashMap<&str, &str>) -> Option<String> {
    match axis {
        PollSegmentAxis::Gender => match key {
            "male" => Some(tr("男性P").into()),
            "female" => Some(tr("女性P").into()),
            _ => None,
        },
        PollSegmentAxis::Age => AGE_BANDS.iter().find(|a| a.wire() == key).map(|a| a.label().to_string()),
        PollSegmentAxis::Career => career_label(key).map(str::to_string),
        PollSegmentAxis::Brand => Some(format!("{}P", brands.get(key).copied().unwrap_or(key))),
    }
}

fn segment_order(axis: PollSegmentAxis, key: &str) -> usize {
    match axis {
        PollSegmentAxis::Gender => ["male", "female"].iter().position(|k| *k == key).unwrap_or(99),
        PollSegmentAxis::Age => AGE_BANDS.iter().position(|a| a.wire() == key).unwrap_or(99),
        PollSegmentAxis::Career => CAREER_BANDS.iter().position(|k| *k == key).unwrap_or(99),
        PollSegmentAxis::Brand => 0, // サーバの並び (投票者の多い順) のまま
    }
}

/// サーバの `/polls/:id/segments` 応答 (JSON) と全体のランキングから、切り口のタブを組む。
/// 応答が読めなければ None。
pub fn poll_segment_view(
    segments_json: &str,
    overall: &[PollSegmentEntryInput],
    brand_names: &[BrandShortName],
) -> Option<PollSegmentView> {
    let wire: SegmentsWire = serde_json::from_str(segments_json).ok()?;
    let brands: HashMap<&str, &str> =
        brand_names.iter().map(|b| (b.brand_id.as_str(), b.short_name.as_str())).collect();
    let overall_votes: Vec<u32> = overall.iter().map(|e| e.vote_count).collect();
    let overall_ranks = competition_ranks(&overall_votes);
    let overall_rank: HashMap<&str, u32> =
        overall.iter().zip(overall_ranks).map(|(e, r)| (e.entity_id.as_str(), r)).collect();

    let mut tabs = Vec::new();
    for axis_wire in &wire.axes {
        let Some((axis, label)) = axis_of(&axis_wire.axis) else { continue };
        let winners_only = axis == PollSegmentAxis::Brand;
        let mut segs: Vec<&SegWire> = axis_wire
            .segments
            .iter()
            .filter(|s| segment_title(axis, &s.segment, &brands).is_some())
            .collect();
        segs.sort_by_key(|s| segment_order(axis, &s.segment));
        let sections: Vec<PollSegmentSection> = segs
            .into_iter()
            .map(|s| {
                let hidden = s.hidden || s.voters.is_none_or(|v| v < SEGMENT_MIN_VOTERS);
                let rows = if hidden {
                    Vec::new()
                } else {
                    let votes: Vec<u32> = s.entries.iter().map(|e| e.vote_count).collect();
                    let ranks = competition_ranks(&votes);
                    let limit = if winners_only { 1 } else { SEGMENT_ROWS };
                    s.entries
                        .iter()
                        .zip(ranks)
                        .take(limit)
                        .map(|(e, rank)| {
                            let overall_note = overall_rank
                                .get(e.entity_id.as_str())
                                .filter(|r| **r != rank)
                                .map(|r| trf("全体では {r} 位", &[("r", &r)]));
                            PollSegmentRow {
                                rank,
                                entity_id: e.entity_id.clone(),
                                vote_count: e.vote_count,
                                overall_note,
                            }
                        })
                        .collect()
                };
                PollSegmentSection {
                    key: s.segment.clone(),
                    title: segment_title(axis, &s.segment, &brands).unwrap_or_default(),
                    // 伏せた区分は人数も出さない。
                    voters_label: s.voters.filter(|_| !hidden).map(|v| trf("{v} 人", &[("v", &v)])).unwrap_or_default(),
                    hidden_note: hidden.then(|| tr(HIDDEN_NOTE).to_string()),
                    rows,
                }
            })
            .collect();
        if !sections.is_empty() {
            tabs.push(PollSegmentTab { axis, label: label.into(), winners_only, sections });
        }
    }

    let unanswered = wire.total_voters.saturating_sub(wire.answered_voters);
    Some(PollSegmentView {
        total_voters: wire.total_voters,
        answered_voters: wire.answered_voters,
        unanswered_note: (unanswered > 0).then(|| trf("答えない {unanswered} 人は全体にだけ入ります", &[("unanswered", &unanswered)])),
        tabs,
    })
}

// ---------------------------------------------------------------------------
// 候補のブランド別
// ---------------------------------------------------------------------------

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollBrandEntryInput {
    pub entity_id: String,
    pub vote_count: u32,
    /// 候補のブランド (分からなければ空)。
    pub brand_id: String,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollBrandSection {
    pub brand_id: String,
    pub rows: Vec<PollSegmentRow>,
}

/// 候補をブランドごとに分けて並べる (ブランドの並びは `brand_order`、そこに無いブランドは後ろ)。
/// 票の無い候補・ブランドの分からない候補は除く。各ブランドは 1 位から 10 件まで。
pub fn poll_brand_breakdown(entries: &[PollBrandEntryInput], brand_order: &[String]) -> Vec<PollBrandSection> {
    let order: HashMap<&str, usize> = brand_order.iter().enumerate().map(|(i, b)| (b.as_str(), i)).collect();
    let overall_votes: Vec<u32> = entries.iter().map(|e| e.vote_count).collect();
    let overall_ranks = competition_ranks(&overall_votes);
    let mut groups: BTreeMap<(usize, String), Vec<(&PollBrandEntryInput, u32)>> = BTreeMap::new();
    for (e, overall) in entries.iter().zip(overall_ranks) {
        if e.vote_count == 0 || e.brand_id.is_empty() {
            continue;
        }
        let pos = order.get(e.brand_id.as_str()).copied().unwrap_or(usize::MAX);
        groups.entry((pos, e.brand_id.clone())).or_default().push((e, overall));
    }
    groups
        .into_iter()
        .map(|((_, brand_id), mut rows)| {
            rows.sort_by(|a, b| b.0.vote_count.cmp(&a.0.vote_count));
            let votes: Vec<u32> = rows.iter().map(|r| r.0.vote_count).collect();
            let ranks = competition_ranks(&votes);
            PollBrandSection {
                brand_id,
                rows: rows
                    .into_iter()
                    .zip(ranks)
                    .take(SEGMENT_ROWS)
                    .map(|((e, overall), rank)| PollSegmentRow {
                        rank,
                        entity_id: e.entity_id.clone(),
                        vote_count: e.vote_count,
                        overall_note: (overall != rank).then(|| trf("全体では {overall} 位", &[("overall", &overall)])),
                    })
                    .collect(),
            }
        })
        .collect()
}

// ---------------------------------------------------------------------------
// ユニットの顔
// ---------------------------------------------------------------------------

/// 集合 (判子を寄せる) に切り替える大きさ (pt)。
pub const UNIT_GATHER_MIN_SIZE: f64 = 48.0;

#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq)]
pub enum UnitEmblemStyle {
    Gather,
    Stripe,
}

pub fn unit_emblem_style(size_pt: f64) -> UnitEmblemStyle {
    if size_pt >= UNIT_GATHER_MIN_SIZE {
        UnitEmblemStyle::Gather
    } else {
        UnitEmblemStyle::Stripe
    }
}

/// 判子 1 つの置き場所 (円の中の比。x, y は中心、d は直径。どれも 0〜1)。
#[derive(uniffi::Record, Clone, Copy, Debug, PartialEq)]
pub struct UnitGatherSlot {
    pub x: f64,
    pub y: f64,
    pub d: f64,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq)]
pub struct UnitGatherLayout {
    /// メンバーの並び順に当てる置き場所。
    pub slots: Vec<UnitGatherSlot>,
    /// 載せきれない人数 (「+N」の札)。0 なら札なし。札は最後の置き場所に置く。
    pub overflow: u32,
}

const GATHER_MAX: usize = 6;

/// 2〜6 人の並べ方。7 人以上は先頭 5 人と「+N」(6 つめの置き場所)。
pub fn unit_gather_layout(member_count: u32) -> UnitGatherLayout {
    let n = member_count as usize;
    let s = |x: f64, y: f64, d: f64| UnitGatherSlot { x, y, d };
    let slots_for = |k: usize| -> Vec<UnitGatherSlot> {
        match k {
            0 => vec![],
            1 => vec![s(0.5, 0.5, 0.62)],
            2 => vec![s(0.33, 0.5, 0.42), s(0.67, 0.5, 0.42)],
            3 => vec![s(0.5, 0.3, 0.38), s(0.3, 0.66, 0.38), s(0.7, 0.66, 0.38)],
            4 => vec![s(0.34, 0.34, 0.36), s(0.66, 0.34, 0.36), s(0.34, 0.68, 0.36), s(0.66, 0.68, 0.36)],
            5 => vec![
                s(0.5, 0.23, 0.3),
                s(0.23, 0.47, 0.3),
                s(0.77, 0.47, 0.3),
                s(0.35, 0.77, 0.3),
                s(0.65, 0.77, 0.3),
            ],
            _ => vec![
                s(0.33, 0.24, 0.28),
                s(0.67, 0.24, 0.28),
                s(0.2, 0.5, 0.28),
                s(0.8, 0.5, 0.28),
                s(0.33, 0.76, 0.28),
                s(0.67, 0.76, 0.28),
            ],
        }
    };
    if n <= GATHER_MAX {
        UnitGatherLayout { slots: slots_for(n), overflow: 0 }
    } else {
        UnitGatherLayout { slots: slots_for(GATHER_MAX), overflow: (n - (GATHER_MAX - 1)) as u32 }
    }
}

const STRIPE_MAX: usize = 8;

/// 縞の色 (メンバーの並び順のまま、色の無い人は飛ばし、8 本まで)。
pub fn unit_stripe_colors(member_colors: &[Option<String>]) -> Vec<String> {
    member_colors
        .iter()
        .filter_map(|c| c.as_ref().map(|c| c.trim()).filter(|c| !c.is_empty()).map(str::to_string))
        .take(STRIPE_MAX)
        .collect()
}

// ---------------------------------------------------------------------------
// 投票券の帯
// ---------------------------------------------------------------------------

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollVoteTray {
    /// 券の枚数 (上限)。
    pub total: u32,
    /// 使った枚数 (上限で止める)。
    pub used: u32,
    /// 「残り 2 票」/ 使い切ったら「投票済み」。
    pub remaining_label: String,
    /// 「＋ 候補を足す」を出すか (残りがあり、指定候補のお題でない)。
    pub can_add_candidate: bool,
}

pub fn poll_vote_tray(my_vote_count: u32, is_manual_scope: bool) -> PollVoteTray {
    let total = crate::domain::community_limits::VOTE_LIMIT_PER_TARGET;
    let used = my_vote_count.min(total);
    let remaining = total - used;
    PollVoteTray {
        total,
        used,
        remaining_label: if remaining == 0 { tr("投票済み").into() } else { trf("残り {remaining} 票", &[("remaining", &remaining)]) },
        can_add_candidate: remaining > 0 && !is_manual_scope,
    }
}

// ---------------------------------------------------------------------------
// 票数と順位の見せ方 (いつでも / 投票したあと / 締切のあと)
// ---------------------------------------------------------------------------

/// 作る画面で選ぶ、票数と順位の見せ方の 1 つ。`hide_interim` と `reveal_on_vote` はそのまま API に送る。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollVisibilityOption {
    pub label: String,
    /// 選んだときに下に出す 1 行。
    pub note: String,
    pub hide_interim: bool,
    /// 投票した人にだけ見せる (true なら `hide_interim` も true。古いアプリには伏せるお題として見える)。
    pub reveal_on_vote: bool,
}

/// 作る画面の「票数と順位が見えるのは」の欄。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollVisibilityForm {
    pub title: String,
    pub options: Vec<PollVisibilityOption>,
    /// はじめに選ばれているもの (`options` の添字)。
    pub default_index: u32,
}

pub fn poll_visibility_form() -> PollVisibilityForm {
    let option = |label: &str, note: &str, hide_interim: bool, reveal_on_vote: bool| PollVisibilityOption {
        label: label.into(),
        note: note.into(),
        hide_interim,
        reveal_on_vote,
    };
    PollVisibilityForm {
        title: tr("票数と順位が見えるのは").into(),
        options: vec![
            option(tr("いつでも"), tr("途中の票数と順位が、誰にでも見えます。"), false, false),
            option(tr("投票したあと"), tr("途中の票数と順位が、投票した人にだけ見えます。"), true, true),
            option(tr("締切のあと"), tr("締切まで、票数と順位は誰にも見えません。"), true, false),
        ],
        default_index: 1,
    }
}

/// 途中の票数と順位を伏せるお題の、開催中の札と注。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollInterimNotice {
    /// お題の頭の札。
    pub chip: String,
    /// 札の記号を「伏せている」(目に斜線) にするか。false は「見えている」(目)。
    pub is_hidden: bool,
    /// 候補の下の 1 行。票数が見えているあいだは None。
    pub list_note: Option<String>,
}

/// 開催中に伏せるお題でなければ None。`votes_hidden` はサーバが今この人に伏せているか。
pub fn poll_interim_notice(
    hide_interim: bool,
    reveal_on_vote: bool,
    is_active: bool,
    votes_hidden: bool,
) -> Option<PollInterimNotice> {
    if !hide_interim || !is_active {
        return None;
    }
    let (chip, note) = match (reveal_on_vote, votes_hidden) {
        (false, _) => (tr("締切まで順位を伏せる"), tr("締切まで票数と順位は伏せてあります。")),
        (true, true) => (tr("投票すると順位が見える"), tr("票数と順位は、投票した人にだけ見えます。")),
        (true, false) => (tr("順位は投票した人だけ"), ""),
    };
    Some(PollInterimNotice {
        chip: chip.into(),
        is_hidden: votes_hidden || !reveal_on_vote,
        list_note: votes_hidden.then(|| note.to_string()),
    })
}

/// 自分の票の、いまの順位と票数。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollMyStanding {
    pub entity_id: String,
    /// 同じ票数は同じ順位。
    pub rank: u32,
    pub vote_count: u32,
}

/// 自分が入れた候補の順位 (順位の高い順。同じ順位は `entries` の順)。
/// 票数を伏せているあいだと、票の無い候補 (取り消した・消えた) は出さない。
pub fn poll_my_standings(entries: &[PollSegmentEntryInput], mine: &[String], votes_hidden: bool) -> Vec<PollMyStanding> {
    if votes_hidden {
        return Vec::new();
    }
    let mut out: Vec<PollMyStanding> = entries
        .iter()
        .filter(|e| e.vote_count > 0 && mine.contains(&e.entity_id))
        .map(|e| PollMyStanding {
            entity_id: e.entity_id.clone(),
            rank: 1 + entries.iter().filter(|x| x.vote_count > e.vote_count).count() as u32,
            vote_count: e.vote_count,
        })
        .collect();
    out.sort_by_key(|s| s.rank);
    out
}

// ---------------------------------------------------------------------------
// 締切
// ---------------------------------------------------------------------------

/// お題を締め切る時刻 (日本時間)。2026-12-26 に fuga が決めた。
const POLL_CLOSE_HOUR_JST: i64 = 4;

/// `at_ms` 以後で最初の朝 4 時 (日本時間)。ちょうど 4 時ならその時刻。
pub fn poll_close_at_or_after(at_ms: i64) -> i64 {
    const HOUR: i64 = 3_600_000;
    const DAY: i64 = 24 * HOUR;
    // 日本時間の朝 4 時を UTC の 0 時に重ねる。
    let shift = JST_OFFSET_SECONDS as i64 * 1000 - POLL_CLOSE_HOUR_JST * HOUR;
    -(-(at_ms + shift)).div_euclid(DAY) * DAY - shift
}

/// `now_ms` に作るお題の締切。`days` 日後の時刻から、次の朝 4 時まで延ばす (短くはしない)。
/// 決めるのはサーバ (imas-live-api/src/poll_deadline.ts)。これは作る画面の見本用で、同じ計算をする。
pub fn poll_ends_at_ms(days: u32, now_ms: i64) -> i64 {
    poll_close_at_or_after(now_ms + i64::from(days) * 86_400_000)
}

/// お題の状態の札。一覧は朝 4 時で区切った日単位 (`precise = false`: 「残り3日」「明日締切」「本日締切」)、
/// 詳細は分まで (`precise = true`: 「残り 2日5時間」「残り 5時間12分」「残り 12分」)。
/// 締切を過ぎた・サーバが閉じたお題は「終了」。
pub fn poll_status_label(is_active: bool, ends_at_ms: i64, now_ms: i64, precise: bool) -> String {
    let left_ms = ends_at_ms - now_ms;
    if !is_active || left_ms <= 0 {
        return tr("終了").into();
    }
    const MINUTE: i64 = 60_000;
    const HOUR: i64 = 60 * MINUTE;
    const DAY: i64 = 24 * HOUR;
    if !precise {
        // 残り 24 時間を切ったかではなく、締切と同じ朝 4 時 (日本時間) の区切りで数える。
        return match crate::domain::poll_feed::days_until_deadline(ends_at_ms, now_ms) {
            0 => tr("本日締切").into(),
            1 => tr("明日締切").into(),
            days => trf("残り{days}日", &[("days", &days)]),
        };
    }
    // 切り捨てで数える (「残り 1分」の間に締切が来る。切り上げると締切の瞬間まで 1 分が残る)。
    let days = left_ms / DAY;
    let hours = left_ms % DAY / HOUR;
    let minutes = left_ms % HOUR / MINUTE;
    if days > 0 {
        if hours > 0 { trf("残り {days}日{hours}時間", &[("days", &days), ("hours", &hours)]) } else { trf("残り {days}日", &[("days", &days)]) }
    } else if hours > 0 {
        if minutes > 0 { trf("残り {hours}時間{minutes}分", &[("hours", &hours), ("minutes", &minutes)]) } else { trf("残り {hours}時間", &[("hours", &hours)]) }
    } else if minutes > 0 {
        trf("残り {minutes}分", &[("minutes", &minutes)])
    } else {
        tr("まもなく締切").into()
    }
}

/// 締切の日時を掲示板に出す形 (端末の暦)。日付は大きく、時刻は単位の位置に小さく。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollDeadline {
    /// 「12/1」
    pub date: String,
    /// 「21:00」
    pub time: String,
}

/// `tz_offset_seconds` は締切の瞬間の端末のオフセット (夏時間はここでは扱わない)。
pub fn poll_deadline(ends_at_ms: i64, tz_offset_seconds: i32) -> PollDeadline {
    use chrono::{DateTime, Datelike, FixedOffset, Timelike};
    let utc = DateTime::from_timestamp_millis(ends_at_ms).unwrap_or(DateTime::UNIX_EPOCH);
    let offset = FixedOffset::east_opt(tz_offset_seconds).unwrap_or(FixedOffset::east_opt(0).expect("0 は有効"));
    let local = utc.with_timezone(&offset);
    PollDeadline {
        date: format!("{}/{}", local.month(), local.day()),
        time: format!("{}:{:02}", local.hour(), local.minute()),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn target_meta_round_trips_wire() {
        for t in POLL_TARGETS_IN_ORDER {
            assert_eq!(poll_target_from_wire(&poll_target_meta(t).wire), Some(t));
        }
        assert_eq!(poll_target_from_wire("nope"), None);
        assert_eq!(poll_target_meta(PollCardTarget::Performance).imprint, "SETLIST");
        assert_eq!(poll_target_meta(PollCardTarget::Pair).count_unit, "組");
    }

    #[test]
    fn pair_key_is_order_free_and_rejects_same_or_sep() {
        assert_eq!(poll_pair_key("b", "a").as_deref(), Some("a|b"));
        assert_eq!(poll_pair_key("a", "b"), poll_pair_key("b", "a"));
        assert_eq!(poll_pair_key("a", "a"), None);
        assert_eq!(poll_pair_key("", "a"), None);
        assert_eq!(poll_pair_key("a|x", "b"), None);
        assert_eq!(poll_pair_members("a|b"), vec!["a", "b"]);
        assert!(poll_pair_members("b|a").is_empty());
        assert!(poll_pair_members("a|b|c").is_empty());
        assert!(poll_pair_members("ab").is_empty());
    }

    #[test]
    fn performance_key_round_trips() {
        let k = poll_performance_key("sh_1", "song_x");
        assert_eq!(k, "sh_1|song_x");
        assert_eq!(
            poll_performance_parts(&k),
            Some(PerformanceKeyParts { show_id: "sh_1".into(), song_id: "song_x".into() })
        );
        assert_eq!(poll_performance_parts("x"), None);
        assert_eq!(poll_performance_parts("|y"), None);
    }

    #[test]
    fn subject_heading_and_imprint() {
        assert_eq!(poll_subject_heading("花海咲季"), "花海咲季のお題");
        assert_eq!(poll_row_imprint(PollCardTarget::Song, Some("花海咲季")), "SONG · 花海咲季のお題");
        assert_eq!(poll_row_imprint(PollCardTarget::Pair, None), "PAIR");
        assert_eq!(poll_subject_from_wire("show"), Some(PollSubjectKind::Show));
        assert_eq!(poll_subject_query_key(PollSubjectKind::Idol, "x"), "idol:x");
    }

    #[test]
    fn payload_includes_only_answered() {
        let none = VoterAttributes::default();
        assert_eq!(voter_attrs_payload(&none, &["283".into()], 2026), None);
        let attrs = VoterAttributes {
            gender: Some(VoterGender::Female),
            age: Some(AgeBand::Twenties),
            career_start_year: Some(2018),
            share_brands: true,
            ..Default::default()
        };
        let json: serde_json::Value =
            serde_json::from_str(&voter_attrs_payload(&attrs, &["283".into(), "gakumas".into()], 2026).unwrap())
                .unwrap();
        assert_eq!(json["gender"], "female");
        assert_eq!(json["age"], "20s");
        assert_eq!(json["career"], "5-10");
        assert_eq!(json["brands"], serde_json::json!(["283", "gakumas"]));
        // ブランドを添えない設定なら brands は出ない
        let no_brand = VoterAttributes { share_brands: false, ..attrs };
        let json: serde_json::Value =
            serde_json::from_str(&voter_attrs_payload(&no_brand, &["283".into()], 2026).unwrap()).unwrap();
        assert!(json.get("brands").is_none());
    }

    #[test]
    fn career_bands_follow_the_contract() {
        assert_eq!(career_band_wire(2026, 2026), Some("lt1"));
        assert_eq!(career_band_wire(2025, 2026), Some("1-3"));
        assert_eq!(career_band_wire(2024, 2026), Some("1-3"));
        assert_eq!(career_band_wire(2023, 2026), Some("3-5"));
        assert_eq!(career_band_wire(2021, 2026), Some("5-10"));
        assert_eq!(career_band_wire(2016, 2026), Some("10+"));
        assert_eq!(career_band_wire(2027, 2026), None);
    }

    #[test]
    fn attributes_json_round_trip_and_garbage_is_default() {
        let attrs = VoterAttributes {
            gender: Some(VoterGender::Male),
            age: Some(AgeBand::FiftiesPlus),
            career_start_year: Some(2005),
            share_brands: true,
            prompted: true,
        };
        assert_eq!(voter_attributes_from_json(&voter_attributes_to_json(&attrs)), attrs);
        assert_eq!(voter_attributes_from_json(""), VoterAttributes::default());
        assert_eq!(voter_attributes_from_json("{"), VoterAttributes::default());
    }

    #[test]
    fn old_device_json_with_age_confirmed_still_reads() {
        let a = voter_attributes_from_json(r#"{"age":"20s","age_confirmed_epoch":100,"prompted":true}"#);
        assert_eq!(a.age, Some(AgeBand::Twenties));
        assert!(a.prompted);
    }

    #[test]
    fn needs_prompt_until_asked_once() {
        assert!(voter_attributes_needs_prompt(None), "アカウントにまだ無い");
        assert!(voter_attributes_needs_prompt(Some(&VoterAttributes::default())), "保存はあるが聞いていない");
        let asked = VoterAttributes { prompted: true, ..Default::default() };
        assert!(!voter_attributes_needs_prompt(Some(&asked)), "一度聞いたら (あとでも) 聞かない");
        let t = voter_attributes_prompt_texts();
        assert!(!t.footer.contains("担当"), "Web のシートは担当に触れない");
    }

    #[test]
    fn settled_marks_prompted_and_later_drops_input() {
        let none = VoterAttributes::default();
        let draft = VoterAttributes { age: Some(AgeBand::Teens), ..Default::default() };
        let later = voter_attributes_settled(&none, &draft, false);
        assert!(later.prompted);
        assert_eq!(later.age, None);
        let recorded = voter_attributes_settled(&none, &draft, true);
        assert!(recorded.prompted);
        assert_eq!(recorded.age, Some(AgeBand::Teens));
    }

    #[test]
    fn account_body_round_trip() {
        let attrs = VoterAttributes {
            gender: Some(VoterGender::Female),
            career_start_year: Some(2018),
            prompted: true,
            ..Default::default()
        };
        let body = voter_attributes_account_body(&attrs);
        let v: serde_json::Value = serde_json::from_str(&body).unwrap();
        assert_eq!(v["voter_attributes"]["gender"], "female");
        assert_eq!(v["voter_attributes"]["career_start_year"], 2018);
        assert_eq!(voter_attributes_from_account(&body), Some(attrs));
        assert_eq!(voter_attributes_from_account(r#"{"voter_attributes":null}"#), None);
        assert_eq!(voter_attributes_from_account("garbage"), None);
    }

    #[test]
    fn account_sync_prefers_account_then_moves_legacy() {
        let saved = VoterAttributes { age: Some(AgeBand::Thirties), prompted: true, ..Default::default() };
        let legacy = r#"{"gender":"male","prompted":true}"#;
        assert_eq!(
            voter_attributes_account_sync(Some(saved.clone()), legacy),
            VoterAttributesAccountSync::Adopt { attrs: saved }
        );
        assert_eq!(
            voter_attributes_account_sync(None, legacy),
            VoterAttributesAccountSync::UploadLegacy { attrs: voter_attributes_from_json(legacy) }
        );
        // 「あとで」だけ押した端末も、聞いたことを移す。
        assert!(matches!(
            voter_attributes_account_sync(None, r#"{"prompted":true}"#),
            VoterAttributesAccountSync::UploadLegacy { .. }
        ));
        assert_eq!(voter_attributes_account_sync(None, ""), VoterAttributesAccountSync::Empty);
    }

    #[test]
    fn options_end_with_unanswered() {
        assert_eq!(voter_gender_options().last().unwrap().value, None);
        assert_eq!(age_band_options().len(), 6);
        let years = career_year_options(2026);
        assert_eq!(years.first().unwrap().value, Some(2026));
        assert_eq!(years[years.len() - 2].value, Some(2005));
        assert_eq!(years.last().unwrap().label, "答えない");
    }

    fn overall() -> Vec<PollSegmentEntryInput> {
        [("a", 50), ("b", 40), ("c", 30), ("d", 20)]
            .iter()
            .map(|(id, v)| PollSegmentEntryInput { entity_id: id.to_string(), vote_count: *v })
            .collect()
    }

    #[test]
    fn segment_view_orders_hides_and_notes_overall_rank() {
        let json = r#"{"total_voters":212,"answered_voters":151,"axes":[
          {"axis":"gender","segments":[
            {"segment":"female","voters":63,"hidden":false,"entries":[{"entity_id":"b","vote_count":38},{"entity_id":"a","vote_count":30}]},
            {"segment":"male","voters":88,"hidden":false,"entries":[{"entity_id":"a","vote_count":41}]}]},
          {"axis":"brand","segments":[
            {"segment":"283","voters":40,"hidden":false,"entries":[{"entity_id":"c","vote_count":20},{"entity_id":"a","vote_count":3}]},
            {"segment":"315","voters":null,"hidden":true,"entries":[]}]},
          {"axis":"age","segments":[]}
        ]}"#;
        let names = vec![BrandShortName { brand_id: "283".into(), short_name: "シャニ".into() }];
        let v = poll_segment_view(json, &overall(), &names).unwrap();
        assert_eq!(v.unanswered_note.as_deref(), Some("答えない 61 人は全体にだけ入ります"));
        // 区分の無い軸 (age) はタブを出さない
        assert_eq!(v.tabs.iter().map(|t| t.label.as_str()).collect::<Vec<_>>(), vec!["男女", "担当"]);
        let gender = &v.tabs[0];
        assert_eq!(gender.sections.iter().map(|s| s.title.as_str()).collect::<Vec<_>>(), vec!["男性P", "女性P"]);
        let female = &gender.sections[1];
        assert_eq!(female.rows[0].overall_note.as_deref(), Some("全体では 2 位"));
        assert_eq!(female.rows[1].overall_note.as_deref(), Some("全体では 1 位"));
        assert_eq!(gender.sections[0].rows[0].overall_note, None);
        let brand = &v.tabs[1];
        assert!(brand.winners_only);
        assert_eq!(brand.sections[0].title, "シャニP");
        assert_eq!(brand.sections[0].rows.len(), 1);
        assert_eq!(brand.sections[1].title, "315P");
        assert_eq!(brand.sections[1].hidden_note.as_deref(), Some("人数が少ないので出しません"));
        assert_eq!(brand.sections[1].voters_label, "");
        assert!(brand.sections[1].rows.is_empty());
    }

    #[test]
    fn segment_view_hides_small_segments_even_if_server_did_not() {
        let json = r#"{"total_voters":5,"answered_voters":5,"axes":[{"axis":"gender","segments":[
            {"segment":"male","voters":5,"entries":[{"entity_id":"a","vote_count":5}]}]}]}"#;
        let v = poll_segment_view(json, &overall(), &[]).unwrap();
        assert!(v.tabs[0].sections[0].rows.is_empty());
        assert!(v.unanswered_note.is_none());
        assert!(poll_segment_view("not json", &[], &[]).is_none());
    }

    #[test]
    fn brand_breakdown_groups_in_brand_order() {
        let e = |id: &str, v: u32, b: &str| PollBrandEntryInput { entity_id: id.into(), vote_count: v, brand_id: b.into() };
        let entries = vec![e("x", 9, "283"), e("y", 7, "765"), e("z", 5, "283"), e("w", 0, "283"), e("q", 3, "")];
        let out = poll_brand_breakdown(&entries, &["765".into(), "283".into()]);
        assert_eq!(out.iter().map(|s| s.brand_id.as_str()).collect::<Vec<_>>(), vec!["765", "283"]);
        assert_eq!(out[1].rows.iter().map(|r| r.entity_id.as_str()).collect::<Vec<_>>(), vec!["x", "z"]);
        assert_eq!(out[1].rows[1].overall_note.as_deref(), Some("全体では 3 位"));
        assert_eq!(out[0].rows[0].overall_note.as_deref(), Some("全体では 2 位"));
    }

    #[test]
    fn emblem_style_and_layout() {
        assert_eq!(unit_emblem_style(48.0), UnitEmblemStyle::Gather);
        assert_eq!(unit_emblem_style(47.9), UnitEmblemStyle::Stripe);
        for n in 0..=6 {
            let l = unit_gather_layout(n);
            assert_eq!(l.slots.len(), n as usize);
            assert_eq!(l.overflow, 0);
        }
        let big = unit_gather_layout(13);
        assert_eq!(big.slots.len(), 6);
        assert_eq!(big.overflow, 8); // 先頭 5 人 + 「+8」
        for l in (1..=7).map(unit_gather_layout) {
            for s in l.slots {
                assert!(s.x - s.d / 2.0 >= 0.0 && s.x + s.d / 2.0 <= 1.0);
                assert!(s.y - s.d / 2.0 >= 0.0 && s.y + s.d / 2.0 <= 1.0);
            }
        }
    }

    #[test]
    fn stripe_colors_skip_missing_and_cap() {
        let colors: Vec<Option<String>> =
            (0..10).map(|i| if i == 1 { None } else { Some(format!("#00000{i}")) }).collect();
        let out = unit_stripe_colors(&colors);
        assert_eq!(out.len(), 8);
        assert_eq!(out[1], "#000002");
    }

    #[test]
    fn vote_tray_labels() {
        assert_eq!(poll_vote_tray(1, false).remaining_label, "残り 2 票");
        assert!(poll_vote_tray(1, false).can_add_candidate);
        assert!(!poll_vote_tray(1, true).can_add_candidate);
        let full = poll_vote_tray(5, false);
        assert_eq!(full.used, 3);
        assert_eq!(full.remaining_label, "投票済み");
        assert!(!full.can_add_candidate);
    }

    /// 同じ組を imas-live-api の test/poll_deadline.node.test.ts も見ている。
    #[test]
    fn polls_close_at_four_in_the_morning() {
        let ms = |t: &str| chrono::DateTime::parse_from_rfc3339(t).unwrap().timestamp_millis();
        for (now, days, ends) in [
            ("2026-12-26T12:01:12+09:00", 7, "2027-01-03T04:00:00+09:00"),
            ("2026-12-27T01:30:00+09:00", 7, "2027-01-03T04:00:00+09:00"),
            ("2026-12-26T04:00:00+09:00", 7, "2027-01-02T04:00:00+09:00"),
            ("2026-12-26T04:00:00.001+09:00", 7, "2027-01-03T04:00:00+09:00"),
            ("2026-12-26T23:59:59+09:00", 1, "2026-12-28T04:00:00+09:00"),
        ] {
            assert_eq!(poll_ends_at_ms(days, ms(now)), ms(ends), "{now} + {days}日");
        }
        // 作った直後の一覧の札は、選んだ日数のとおりに出る。
        let now = ms("2026-12-26T12:01:12+09:00");
        assert_eq!(poll_status_label(true, poll_ends_at_ms(7, now), now, false), "残り7日");
    }

    #[test]
    fn visibility_form_offers_three_and_starts_from_after_vote() {
        let f = poll_visibility_form();
        let flags: Vec<(bool, bool)> = f.options.iter().map(|o| (o.hide_interim, o.reveal_on_vote)).collect();
        assert_eq!(flags, [(false, false), (true, true), (true, false)]);
        assert_eq!(f.options[f.default_index as usize].label, "投票したあと");
        // 投票した人にだけ見せるお題は、この形を知らない読み手には必ず伏せるお題に見える。
        assert!(f.options.iter().all(|o| !o.reveal_on_vote || o.hide_interim));
    }

    #[test]
    fn interim_notice_follows_who_can_see() {
        assert_eq!(poll_interim_notice(false, false, true, false), None);
        assert_eq!(poll_interim_notice(true, true, false, false), None, "締切後は札を出さない");
        let closed = poll_interim_notice(true, false, true, true).unwrap();
        assert_eq!(closed.chip, "締切まで順位を伏せる");
        assert!(closed.is_hidden);
        assert_eq!(closed.list_note.as_deref(), Some("締切まで票数と順位は伏せてあります。"));
        let before = poll_interim_notice(true, true, true, true).unwrap();
        assert_eq!(before.chip, "投票すると順位が見える");
        assert!(before.is_hidden);
        assert_eq!(before.list_note.as_deref(), Some("票数と順位は、投票した人にだけ見えます。"));
        let after = poll_interim_notice(true, true, true, false).unwrap();
        assert_eq!(after.chip, "順位は投票した人だけ");
        assert!(!after.is_hidden);
        assert_eq!(after.list_note, None);
    }

    #[test]
    fn my_standings_share_ranks_and_stay_empty_while_hidden() {
        let e = |id: &str, n: u32| PollSegmentEntryInput { entity_id: id.into(), vote_count: n };
        let entries = [e("a", 9), e("b", 5), e("c", 5), e("d", 1), e("z", 0)];
        let mine: Vec<String> = ["d", "c", "z", "gone"].iter().map(|s| s.to_string()).collect();
        let got = poll_my_standings(&entries, &mine, false);
        assert_eq!(
            got.iter().map(|s| (s.entity_id.as_str(), s.rank, s.vote_count)).collect::<Vec<_>>(),
            [("c", 2, 5), ("d", 4, 1)]
        );
        assert!(poll_my_standings(&entries, &mine, true).is_empty());
    }

    #[test]
    fn status_label_counts_down_to_minutes_when_precise() {
        let now = 1_000_000_000_000;
        let m = 60_000;
        let at = |mins: i64| poll_status_label(true, now + mins * m, now, true);
        assert_eq!(at(2 * 1440 + 5 * 60 + 30), "残り 2日5時間");
        assert_eq!(at(1440), "残り 1日");
        assert_eq!(at(5 * 60 + 12), "残り 5時間12分");
        assert_eq!(at(3 * 60), "残り 3時間");
        assert_eq!(at(12), "残り 12分");
        assert_eq!(poll_status_label(true, now + 30_000, now, true), "まもなく締切");
        assert_eq!(poll_status_label(true, now, now, true), "終了");
        assert_eq!(poll_status_label(false, now + 60 * m, now, true), "終了");
    }

    #[test]
    fn status_label_is_daily_in_lists() {
        let now = 1_798_167_600_000; // 2026-12-25 12:00 JST
        let h = 3_600_000;
        // 翌朝 4 時の締切までが本日。残り 24 時間を切っていても、4 時を過ぎれば明日。
        assert_eq!(poll_status_label(true, now + 11 * h, now, false), "本日締切");
        assert_eq!(poll_status_label(true, now + 16 * h, now, false), "本日締切");
        assert_eq!(poll_status_label(true, now + 16 * h + 1, now, false), "明日締切");
        assert_eq!(poll_status_label(true, now + 40 * h, now, false), "明日締切");
        assert_eq!(poll_status_label(true, now + 64 * h, now, false), "残り2日");
        // 0 時を過ぎても 4 時までは、同じ朝 4 時の締切が本日のまま。
        assert_eq!(poll_status_label(true, now + 16 * h, now + 14 * h, false), "本日締切");
        assert_eq!(poll_status_label(true, now - 1, now, false), "終了");
    }

    #[test]
    fn labels_follow_the_display_language() {
        crate::domain::display_language::tests::in_korean(|| {
            let now = 1_000_000_000_000;
            let m = 60_000;
            assert_eq!(poll_status_label(true, now + (5 * 60 + 12) * m, now, true), "5시간 12분 남음");
            assert_eq!(poll_status_label(false, now, now, true), "종료");
            let meta = poll_target_meta(PollCardTarget::Idol);
            assert_eq!((meta.label.as_str(), meta.count_unit.as_str(), meta.wire.as_str()), ("아이돌", "명", "idol"));
        });
    }

    #[test]
    fn deadline_follows_device_offset() {
        // 2026-12-01T12:00:00Z は JST で 12/1 21:00、UTC-10 で 12/1 2:00。
        let ms = 1_796_126_400_000;
        assert_eq!(poll_deadline(ms, 9 * 3600), PollDeadline { date: "12/1".into(), time: "21:00".into() });
        assert_eq!(poll_deadline(ms, -10 * 3600), PollDeadline { date: "12/1".into(), time: "2:00".into() });
    }
}
