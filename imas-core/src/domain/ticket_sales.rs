//! チケット受付 (`ticket_sales`) の規則。純粋ロジック。
//!
//! # なぜ events の 3 列 (`ticket_open_date` / `ticket_deadline` / `ticket_lottery_date`) から
//! この表に切り出したか
//!
//! 1 つのライブに受付が複数あることが普通にある (先行抽選 → 一般先着 → リセール、等)。
//! イベント 1 行に日付 3 つでは 1 件しか持てず、複数受付のライブでは後発の受付が
//! 先発を上書きしてしまっていた。**受付は 1 件 1 行**にし、イベントとは 1 対多にする。
//!
//! # ここに置く判断
//!
//! - 日時の解釈: `YYYY-MM-DD` (その日の 00:00〜23:59 として扱う) と
//!   `YYYY-MM-DD HH:MM` (分刻みの厳密な時刻) のどちらも受ける。
//! - 段階の判定 (upcoming / open / awaiting_result / ended)。
//! - 並び順・「注目受付」(一番近い・一番大事なもの 1 件) の選び方。
//! - 編集フォームの入力検査と、その文言 (Swift/Kotlin に文言を二重管理させない)。
//!
//! 「今」は常に `now_epoch_seconds` で受け取り、[`crate::domain::jst_day`] と同じく
//! JST (UTC+9 固定) に直してから比べる。呼ぶたびに計算するのは、キャッシュすると
//! 日をまたいだときに段階が古いまま残るため。

use chrono::{DateTime, Datelike, NaiveDate, NaiveDateTime};
use std::collections::HashSet;

use crate::domain::display_language::{tr, trf};
use crate::domain::jst_day::jst;
use crate::domain::show_naming::distinguishing_show_name;
use crate::domain::snapshot::{Event, Snapshot};

// ---------------------------------------------------------------------------
// 型
// ---------------------------------------------------------------------------

/// 受付の種別 (`ticket_sales.kind`)。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq, Hash, serde::Serialize, serde::Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum TicketSaleKind {
    /// 抽選。
    Lottery,
    /// 先着。
    FirstCome,
    /// リセール (公式の譲渡・再販売)。
    Resale,
    /// 当日券。
    SameDay,
}

/// 受付の段階。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum TicketSaleStage {
    /// 受付開始より前。
    Upcoming,
    /// 受付中 (開始 〜 締切)。
    Open,
    /// 締切は過ぎたが、当落発表がまだ (または今日)。
    AwaitingResult,
    /// 終了 (発表済み、または発表の予定が無いまま締切を過ぎた)。
    Ended,
}

/// 検査・文言で使うフィールドの識別。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum TicketSaleField {
    Name,
    StartsAt,
    EndsAt,
    ResultAt,
    Url,
    SourceUrl,
    ShowIds,
}

/// 画面用の 1 件の射影。段階・表示文字列はここで決め切って渡す
/// (Swift/Kotlin は組み立てず、そのまま出すだけにする)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct TicketSale {
    pub id: String,
    pub event_id: String,
    pub event_name: String,
    /// 空 = 全公演対象。
    pub show_ids: Vec<String>,
    /// 対象公演の短い名 (`DAY1` 等)。全公演対象、または対象公演がマスタに見つからない場合は空。
    pub show_labels: Vec<String>,
    pub kind: TicketSaleKind,
    pub kind_label: String,
    pub name: String,
    pub starts_at: Option<String>,
    pub ends_at: Option<String>,
    pub result_at: Option<String>,
    pub url: Option<String>,
    pub note: Option<String>,
    pub source_url: String,
    pub sort_order: i64,
    pub stage: TicketSaleStage,
    pub stage_label: String,
    /// `"4/1 (水) 12:00 〜 4/12 (日) 23:59"`。日程が 1 つも無ければ `None`。
    pub period_label: Option<String>,
    /// `"4/15 (水)"`。`result_at` が無ければ `None`。
    pub result_label: Option<String>,
}

/// [`TicketSaleDeadline`] が指す日付の意味 (M3)。ウィジェットの見出し「チケット締切」に
/// 当落発表が混ざって出ないよう、種別を持たせて両 OS が出し分けられるようにする。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum TicketSaleDeadlineKind {
    /// 申込締切 (受付中の受付の `ends_at`。無ければ H1 の暗黙の締切)。
    Deadline,
    /// 当落発表 (結果待ちの受付の `result_at`)。
    AwaitingResult,
}

/// 自分の申込の記録 (端末ローカル。`user_marks` の entity_type = `ticket_sale`、kind = `application`、
/// text_value にこの保存値)。マスタではなく本人の記録なので、受付の行とは別に持つ。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum TicketApplication {
    /// 申し込んだ (先着・当日券では「買えた」)。
    Applied,
    /// 当選。
    Won,
    /// 落選。
    Lost,
}

/// ライブ一覧の「受付中」の 1 行。受付の射影に、締切までの残りの文字列を添える。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct OpenTicketSale {
    /// まとめた受付の先頭 (段階・期間・リンクの代表)。
    pub sale: TicketSale,
    /// まとめた受付の id (席種だけ違う受付は 1 行にまとめる。[`sale_groups`])。
    pub sale_ids: Vec<String>,
    /// 行に出す受付名 (1 件なら受付名、まとめたら `"会員先行 (2 種)"`)。
    pub name_label: String,
    /// ライブのブランド色 (行頭の帯)。
    pub brand_color: Option<String>,
    /// `"10/12 (月) 23:59 締切"`。締切が実・暗黙とも無ければ `None`。
    pub deadline_label: Option<String>,
    /// `"今日まで"` / `"明日まで"` / `"あと 8 日"`。締切が無ければ `None`。
    pub remaining_label: Option<String>,
    /// 副題に足す公演日 (`公演は12月26日・27日`)。
    pub show_days_label: Option<String>,
    /// 行の右に出す期限 (`明日まで` / `あと 2 日` / `12月30日まで`)。
    pub due_label: Option<String>,
    /// 締切が近い (朱で出す)。
    pub is_urgent: bool,
    /// 当落発表の日 (`1月15日`)。申し込んだ受付の行の右に、締切の代わりに出す。
    pub result_day_label: Option<String>,
}

/// チケットの画面の 1 行 (受付前・結果待ち)。受付の射影に、次の日付と残りの文字列を添える。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct TicketBoardSale {
    /// まとめた受付の先頭。
    pub sale: TicketSale,
    /// まとめた受付の id ([`sale_groups`])。
    pub sale_ids: Vec<String>,
    /// 行に出す受付名。
    pub name_label: String,
    /// ライブのブランド色 (行頭の帯)。
    pub brand_color: Option<String>,
    /// 次の日付 (`"10/12 (月) 12:00 受付開始"` / `"10/20 (火) 当落発表"`)。
    pub date_label: String,
    /// `"今日"` / `"明日"` / `"あと 8 日"`。
    pub remaining_label: String,
}

/// チケットの画面 (カレンダーから開く)。受付の期間はカレンダーに帯で引かず、ここにまとめる。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct TicketBoard {
    /// 受付中 (締切の近い順。[`open_sales`] と同じ)。
    pub open: Vec<OpenTicketSale>,
    /// これから受付が始まるもの (開始の近い順)。
    pub upcoming: Vec<TicketBoardSale>,
    /// 締切を過ぎて当落発表を待っているもの (発表の近い順)。
    pub awaiting: Vec<TicketBoardSale>,
    /// いま見られる配信のアーカイブ (終わりの近い順)。
    pub archives: Vec<crate::domain::stream_archives::OpenArchive>,
}

/// ウィジェット・通知の「締切一覧」用の 1 行。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct TicketSaleDeadline {
    pub sale_id: String,
    pub sale_name: String,
    pub event_id: String,
    pub event_name: String,
    pub brand_color: Option<String>,
    /// この日付が締切か当落発表か (M3)。ウィジェットの見出し・アイコンを出し分ける材料。
    pub kind: TicketSaleDeadlineKind,
    /// `kind` の日本語表記 (`"申込締切"` / `"当落発表"`)。
    pub kind_label: String,
    /// ウィジェットにそのまま出す表示文字列 (`"{event_name} ({sale_name})"`、M2/M3 と同じ組み方)。
    pub label: String,
    /// `YYYY-MM-DD`。
    pub deadline_day: String,
    /// `HH:MM`。時刻の指定が無い日付だけの締切は `None`。
    pub deadline_time: Option<String>,
}

fn deadline_kind_label(kind: TicketSaleDeadlineKind) -> &'static str {
    match kind {
        TicketSaleDeadlineKind::Deadline => tr("申込締切"),
        TicketSaleDeadlineKind::AwaitingResult => tr("当落発表"),
    }
}

/// 編集フォーム → 検査の材料。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct TicketSaleDraft {
    pub event_id: String,
    /// 空 = 全公演対象。
    pub show_ids: Vec<String>,
    pub kind: TicketSaleKind,
    pub name: String,
    pub starts_at: Option<String>,
    pub ends_at: Option<String>,
    pub result_at: Option<String>,
    pub url: Option<String>,
    pub note: Option<String>,
    pub source_url: String,
    pub sort_order: i64,
}

/// 入力検査で見つかる問題。1 回の検査で複数出うる。
#[derive(uniffi::Enum, Clone, Debug, PartialEq, Eq)]
pub enum TicketSaleIssue {
    Missing { field: TicketSaleField },
    BadMoment { field: TicketSaleField },
    NotHttp { field: TicketSaleField },
    EndsBeforeStarts,
    ResultBeforeEnds,
    UnknownShow { show_id: String },
    /// 受付開始・申込締切・当落発表のいずれも入力されていない。
    NoDates,
}

// ---------------------------------------------------------------------------
// 生値の変換
// ---------------------------------------------------------------------------

/// 受付種別の保存値 (`lottery` / `first_come` / `resale` / `same_day`)。
pub fn ticket_sale_kind_raw(kind: TicketSaleKind) -> String {
    ticket_sale_kind_raw_str(kind).to_string()
}

fn ticket_sale_kind_raw_str(kind: TicketSaleKind) -> &'static str {
    match kind {
        TicketSaleKind::Lottery => "lottery",
        TicketSaleKind::FirstCome => "first_come",
        TicketSaleKind::Resale => "resale",
        TicketSaleKind::SameDay => "same_day",
    }
}

/// 保存値 → 種別。知らない値は `None` (捏造しない。ローダはこれで落として件数だけ記録する)。
pub fn ticket_sale_kind_from_raw(raw: &str) -> Option<TicketSaleKind> {
    match raw {
        "lottery" => Some(TicketSaleKind::Lottery),
        "first_come" => Some(TicketSaleKind::FirstCome),
        "resale" => Some(TicketSaleKind::Resale),
        "same_day" => Some(TicketSaleKind::SameDay),
        _ => None,
    }
}

fn ticket_sale_stage_raw(stage: TicketSaleStage) -> &'static str {
    match stage {
        TicketSaleStage::Upcoming => "upcoming",
        TicketSaleStage::Open => "open",
        TicketSaleStage::AwaitingResult => "awaiting_result",
        TicketSaleStage::Ended => "ended",
    }
}

fn kind_label(kind: TicketSaleKind) -> String {
    let raw = ticket_sale_kind_raw_str(kind);
    crate::domain::vocabulary::TICKET_SALE_KINDS
        .iter()
        .find(|t| t.value == raw)
        .map(|t| tr(t.label).to_string())
        .unwrap_or_default()
}

fn stage_label(stage: TicketSaleStage) -> String {
    let raw = ticket_sale_stage_raw(stage);
    crate::domain::vocabulary::TICKET_SALE_STAGES
        .iter()
        .find(|t| t.value == raw)
        .map(|t| tr(t.label).to_string())
        .unwrap_or_default()
}

// ---------------------------------------------------------------------------
// 日時の解釈
// ---------------------------------------------------------------------------

/// `YYYY-MM-DD` または `YYYY-MM-DD HH:MM` を解釈する。前後の空白は許すが、
/// それ以外の形は `None` (捏造しない)。
pub fn parse_sale_moment(raw: &str) -> Option<(NaiveDate, Option<(u32, u32)>)> {
    let raw = raw.trim();
    if raw.is_empty() {
        return None;
    }
    match raw.split_once(' ') {
        Some((d, t)) => {
            let date = NaiveDate::parse_from_str(d, "%Y-%m-%d").ok()?;
            let (h, m) = t.split_once(':')?;
            let h: u32 = h.parse().ok()?;
            let m: u32 = m.parse().ok()?;
            if h > 23 || m > 59 {
                return None;
            }
            Some((date, Some((h, m))))
        }
        None => {
            let date = NaiveDate::parse_from_str(raw, "%Y-%m-%d").ok()?;
            Some((date, None))
        }
    }
}

pub(crate) type Moment = (NaiveDate, Option<(u32, u32)>);

/// 開始側の既定時刻: 日付だけなら 00:00。
pub(crate) fn lower_bound(m: Moment) -> NaiveDateTime {
    let (h, mi) = m.1.unwrap_or((0, 0));
    m.0.and_hms_opt(h, mi, 0).expect("時刻は parse_sale_moment で検査済み")
}

/// 終端側の既定時刻: 日付だけなら 23:59 (その日いっぱいは有効)。
pub(crate) fn upper_bound(m: Moment) -> NaiveDateTime {
    let (h, mi) = m.1.unwrap_or((23, 59));
    m.0.and_hms_opt(h, mi, 59).expect("時刻は parse_sale_moment で検査済み")
}

/// epoch 秒 → JST の素の日時 (タイムゾーン情報を持たない比較用)。
pub(crate) fn now_naive(now_epoch_seconds: i64) -> NaiveDateTime {
    let utc = DateTime::from_timestamp(now_epoch_seconds, 0).unwrap_or(DateTime::UNIX_EPOCH);
    utc.with_timezone(&jst()).naive_local()
}

/// 段階の判定。
///
/// - 受付開始 (`starts_at`) より前 → [`TicketSaleStage::Upcoming`]。
/// - 開始から締切 (`ends_at`。無ければ `implicit_deadline`) まで (両端含む) →
///   [`TicketSaleStage::Open`]。
/// - 締切の後で `result_at` が今より後 (未到来、または当日) → [`TicketSaleStage::AwaitingResult`]。
/// - それ以外 → [`TicketSaleStage::Ended`]。
/// - `ends_at` (と `implicit_deadline`) も `result_at` も無ければ、開始済みの受付は締切無しの
///   [`TicketSaleStage::Open`] として扱う (情報が無いことを終了扱いにしない)。
/// - 開始も締切 (実・暗黙とも) も無く当落発表だけがある受付は、当落日より前を
///   [`TicketSaleStage::Upcoming`] として扱う (発表日が来るまで「結果待ち」を名乗らない)。
///
/// `implicit_deadline` は `ends_at` が無いときに使う暗黙の締切 (対象公演の最終日)。
/// [`sale_stage_with_implicit_deadline`] が計算して渡す。時刻の指定は無い
/// (その日の 23:59 として扱われる。[`upper_bound`])。
pub fn sale_stage(
    now_epoch_seconds: i64,
    starts_at: Option<&str>,
    ends_at: Option<&str>,
    result_at: Option<&str>,
    implicit_deadline: Option<NaiveDate>,
) -> TicketSaleStage {
    let now = now_naive(now_epoch_seconds);
    let start = starts_at.and_then(parse_sale_moment);
    let end = ends_at.and_then(parse_sale_moment).or_else(|| implicit_deadline.map(|d| (d, None)));
    let result = result_at.and_then(parse_sale_moment);

    match start {
        Some(s) => {
            if now < lower_bound(s) {
                return TicketSaleStage::Upcoming;
            }
        }
        // 開始も (実・暗黙の) 締切も無く、当落発表だけが決まっている受付: 当落日より前は
        // 「受付前」として扱う (受付が始まってすらいないのに「結果待ち」と言わない)。
        None if end.is_none() => {
            if let Some(r) = result {
                if now < lower_bound(r) {
                    return TicketSaleStage::Upcoming;
                }
            }
        }
        None => {}
    }
    match end {
        Some(e) => {
            if now <= upper_bound(e) {
                return TicketSaleStage::Open;
            }
        }
        None if result.is_none() => return TicketSaleStage::Open,
        None => {}
    }
    match result {
        Some(r) if now < upper_bound(r) => TicketSaleStage::AwaitingResult,
        _ => TicketSaleStage::Ended,
    }
}

/// `ends_at` が無いときに使う暗黙の締切 (H1): 対象公演 (`show_ids` が空なら全公演) の
/// 最終日。対象公演がマスタに 1 件も見つからなければ `None` (これまでどおり締切無しの
/// [`TicketSaleStage::Open`] に倒れる)。
fn implicit_deadline_date(snap: &Snapshot, event_index: u32, show_ids: &[String]) -> Option<NaiveDate> {
    let dates: Box<dyn Iterator<Item = &str>> = if show_ids.is_empty() {
        Box::new(snap.shows_by_event[event_index as usize].iter().map(|&si| snap.shows[si as usize].date.as_str()))
    } else {
        Box::new(show_ids.iter().filter_map(|id| snap.show(id)).map(|s| s.date.as_str()))
    };
    dates.filter_map(|d| NaiveDate::parse_from_str(d, "%Y-%m-%d").ok()).max()
}

/// [`sale_stage`] に H1 の暗黙の締切を添えて呼ぶ。
fn sale_stage_with_implicit_deadline(
    snap: &Snapshot,
    event_index: u32,
    show_ids: &[String],
    now_epoch_seconds: i64,
    starts_at: Option<&str>,
    ends_at: Option<&str>,
    result_at: Option<&str>,
) -> TicketSaleStage {
    let implicit = if ends_at.is_none() { implicit_deadline_date(snap, event_index, show_ids) } else { None };
    sale_stage(now_epoch_seconds, starts_at, ends_at, result_at, implicit)
}

/// 受付 1 行の段階 (締切の無い受付は対象公演の日で締まる)。
pub(crate) fn stage_of_row(
    snap: &Snapshot,
    row: &crate::domain::snapshot::TicketSaleRow,
    now_epoch_seconds: i64,
) -> TicketSaleStage {
    sale_stage_with_implicit_deadline(
        snap,
        row.event,
        &row.show_ids,
        now_epoch_seconds,
        row.starts_at.as_deref(),
        row.ends_at.as_deref(),
        row.result_at.as_deref(),
    )
}

/// `ends_at` を実効の締切として解釈する。値があればそれを、無ければ (H1)
/// [`implicit_deadline_date`] (対象公演の最終日) を日付だけの締切として使う。
/// 段階判定・注目受付・通知・ウィジェットが揃ってこれを使い、暗黙の締切の意味を統一する。
pub fn effective_deadline(
    snap: &Snapshot,
    event_index: u32,
    show_ids: &[String],
    ends_at: Option<&str>,
) -> Option<Moment> {
    match ends_at.and_then(parse_sale_moment) {
        Some(m) => Some(m),
        None => implicit_deadline_date(snap, event_index, show_ids).map(|d| (d, None)),
    }
}

/// 自由記述の日時を正規化する (`"2026/4/12 23:59"` → `"2026-04-12 23:59"`)。
/// 実在しない日付・壊れた時刻は `None`。編集フォームの入力補助用。
pub fn normalize_moment(input: &str) -> Option<String> {
    let input = input.trim();
    if input.is_empty() {
        return None;
    }
    let (date_part, time_part) = match input.split_once(' ') {
        Some((d, t)) => (d, Some(t)),
        None => (input, None),
    };
    let date = normalize_date_part(date_part)?;
    match time_part {
        Some(t) => Some(format!("{date} {}", normalize_time_part(t)?)),
        None => Some(date),
    }
}

fn normalize_date_part(s: &str) -> Option<String> {
    let sep = if s.contains('/') {
        '/'
    } else if s.contains('-') {
        '-'
    } else {
        return None;
    };
    let mut it = s.split(sep);
    let y: i32 = it.next()?.parse().ok()?;
    let m: u32 = it.next()?.parse().ok()?;
    let d: u32 = it.next()?.parse().ok()?;
    if it.next().is_some() {
        return None;
    }
    NaiveDate::from_ymd_opt(y, m, d)?;
    Some(format!("{y:04}-{m:02}-{d:02}"))
}

fn normalize_time_part(s: &str) -> Option<String> {
    let mut it = s.split(':');
    let h: u32 = it.next()?.parse().ok()?;
    let mi: u32 = it.next()?.parse().ok()?;
    if it.next().is_some() {
        return None;
    }
    if h > 23 || mi > 59 {
        return None;
    }
    Some(format!("{h:02}:{mi:02}"))
}

// ---------------------------------------------------------------------------
// 表示文字列
// ---------------------------------------------------------------------------

fn moment_label_from_raw(raw: &str) -> String {
    match parse_sale_moment(raw) {
        Some((date, time)) => moment_label(date, time),
        // 検査を経ていない (CloudKit 取り込みは寛容にする方針) 壊れた値は原文のまま出す。
        None => raw.to_string(),
    }
}

pub(crate) fn moment_label(date: NaiveDate, time: Option<(u32, u32)>) -> String {
    let day = crate::domain::date_display::short_with_weekday(&date.format("%Y-%m-%d").to_string());
    match time {
        Some((h, m)) => format!("{day} {h:02}:{m:02}"),
        None => day,
    }
}

/// 席種だけ違う受付の束。同じライブで種別・受付開始・締切・当落発表・対象公演がすべて同じ受付は
/// 「同じ受付の席違い」(SP 席 / S 席、ティーン割…) とみなし、一覧・カレンダー・通知で 1 つに
/// まとめる。イベント詳細の受付一覧は席種ごとの値段やリンクを見る場所なのでまとめない。
pub(crate) struct SaleGroup {
    /// `ticket_sales` の添字 (`ticket_sales_by_event` の並び)。
    pub members: Vec<u32>,
    pub name_label: String,
}

/// ライブ 1 つぶんの受付を束にする。並びは各束の先頭の出現順 (= `ticket_sales_by_event`)。
pub(crate) fn sale_groups(snap: &Snapshot, event_index: u32) -> Vec<SaleGroup> {
    let mut groups: Vec<(Vec<u32>, Vec<&str>)> = Vec::new();
    let key = |si: u32| {
        let r = &snap.ticket_sales[si as usize];
        (r.kind, r.starts_at.as_deref(), r.ends_at.as_deref(), r.result_at.as_deref(), &r.show_ids)
    };
    for &si in &snap.ticket_sales_by_event[event_index as usize] {
        match groups.iter_mut().find(|(members, _)| key(members[0]) == key(si)) {
            Some((members, names)) => {
                members.push(si);
                names.push(&snap.ticket_sales[si as usize].name);
            }
            None => groups.push((vec![si], vec![&snap.ticket_sales[si as usize].name])),
        }
    }
    groups
        .into_iter()
        .map(|(members, names)| SaleGroup { members, name_label: group_name_label(&names) })
        .collect()
}

/// 束の受付名。1 件ならそのまま。複数なら名前の共通の頭 (区切りの括弧・空白は落とす) に
/// 件数を添える (`"アソビストアプレミアム会員先行 (2 種)"`)。共通の頭が無ければ名前を並べる。
pub(crate) fn group_name_label(names: &[&str]) -> String {
    if names.len() <= 1 {
        return names.first().map(|n| n.to_string()).unwrap_or_default();
    }
    let first: Vec<char> = names[0].chars().collect();
    let common = names[1..].iter().fold(first.len(), |len, n| {
        first.iter().zip(n.chars()).take(len).take_while(|(a, b)| **a == *b).count()
    });
    let prefix: String = first[..common].iter().collect();
    let prefix = prefix.trim_end_matches(|c: char| c.is_whitespace() || "(（【[「・/／-".contains(c));
    if prefix.chars().count() >= 2 {
        trf("{name} ({n} 種)", &[("name", &prefix), ("n", &names.len())])
    } else {
        names.join(tr("・"))
    }
}

/// カレンダーの受付の帯・点に出す表示文字列 (M2)。iOS/Android/Web で組み方がばらけて
/// ライブ名が抜け落ちる事故があったので、コアで決め切って渡す (Web の
/// `"{event_name} ({sale_name})"` を正とする)。
pub fn calendar_sale_label(event_name: &str, sale_name: &str) -> String {
    format!("{event_name} ({sale_name})")
}

fn period_label(starts_at: Option<&str>, ends_at: Option<&str>) -> Option<String> {
    match (starts_at, ends_at) {
        (Some(s), Some(e)) => Some(trf(
            "{from} 〜 {to}",
            &[("from", &moment_label_from_raw(s)), ("to", &moment_label_from_raw(e))],
        )),
        (Some(s), None) => Some(trf("{from} 〜", &[("from", &moment_label_from_raw(s))])),
        (None, Some(e)) => Some(trf("〜 {to}", &[("to", &moment_label_from_raw(e))])),
        (None, None) => None,
    }
}

// ---------------------------------------------------------------------------
// 並び・注目受付
// ---------------------------------------------------------------------------

/// `sort_order` → `starts_at` (無いものは最後) → `id` の順に並べ替える。
pub fn sort_sales(mut sales: Vec<TicketSale>) -> Vec<TicketSale> {
    sales.sort_by(|a, b| sort_key(a).cmp(&sort_key(b)));
    sales
}

fn sort_key(sale: &TicketSale) -> (i64, bool, NaiveDateTime, &str) {
    let (missing, at) = moment_sort_key(sale.starts_at.as_deref(), lower_bound);
    (sale.sort_order, missing, at, sale.id.as_str())
}

/// 日付だけの値は開始なら 00:00 ([`lower_bound`])、締切・当落なら 23:59 ([`upper_bound`])
/// として並び替える (L1: 生文字列/0 分の比較をやめ、段階判定と同じ意味の実時刻で揃える)。
/// 値が無ければ最後 (`(true, _)` は常に `(false, _)` より大きい)。
fn moment_sort_key(raw: Option<&str>, bound: fn(Moment) -> NaiveDateTime) -> (bool, NaiveDateTime) {
    match raw.and_then(parse_sale_moment) {
        Some(m) => (false, bound(m)),
        None => (true, far_future()),
    }
}

fn far_future() -> NaiveDateTime {
    NaiveDate::from_ymd_opt(9999, 12, 31).expect("有効な日付").and_hms_opt(23, 59, 59).expect("有効な時刻")
}

/// イベント配下の受付一覧 (並び済み)。
pub fn sales_for_event(snap: &Snapshot, event_id: &str, now_epoch_seconds: i64) -> Vec<TicketSale> {
    let Some(&ei) = snap.event_index_by_id.get(event_id) else { return Vec::new() };
    let event = &snap.events[ei as usize];
    // `ticket_sales_by_event` は snapshot_build が既に sort_sales と同じ規約で並べているので、
    // ここで並べ直す必要は無い (二重にソートしない)。
    snap.ticket_sales_by_event[ei as usize]
        .iter()
        .map(|&si| to_ticket_sale(snap, event, ei, &snap.ticket_sales[si as usize], now_epoch_seconds))
        .collect()
}

/// 「一番近い・一番大事な受付」1 件。
///
/// 優先順:
/// 1. 受付中のうち、締切が最も近いもの。
/// 2. 無ければ結果待ちのうち、当落 (発表) が最も近いもの。
/// 3. 無ければ受付前のうち、開始が最も近いもの。
/// 4. どれも無ければ `None`。
pub fn spotlight(snap: &Snapshot, event_id: &str, now_epoch_seconds: i64) -> Option<TicketSale> {
    pick_spotlight(&sales_for_event(snap, event_id, now_epoch_seconds))
}

fn pick_spotlight(sales: &[TicketSale]) -> Option<TicketSale> {
    let mut open: Vec<&TicketSale> =
        sales.iter().filter(|s| s.stage == TicketSaleStage::Open).collect();
    // 締切 (無ければ実質いつまでも受付中なので最後) は「上限 (23:59)」で比べる。
    open.sort_by_key(|s| moment_sort_key(s.ends_at.as_deref(), upper_bound));
    if let Some(&s) = open.first() {
        return Some(s.clone());
    }

    let mut awaiting: Vec<&TicketSale> =
        sales.iter().filter(|s| s.stage == TicketSaleStage::AwaitingResult).collect();
    awaiting.sort_by_key(|s| moment_sort_key(s.result_at.as_deref(), upper_bound));
    if let Some(&s) = awaiting.first() {
        return Some(s.clone());
    }

    let mut upcoming: Vec<&TicketSale> =
        sales.iter().filter(|s| s.stage == TicketSaleStage::Upcoming).collect();
    upcoming.sort_by_key(|s| moment_sort_key(s.starts_at.as_deref(), lower_bound));
    upcoming.first().map(|&s| s.clone())
}

/// 全イベント横断の「締切一覧」(ウィジェット・通知の材料)。
///
/// 対象は**まだ動きが要る受付**だけ: 受付中は締切、結果待ちは当落発表。
/// 受付前・終了は出さない (受付前は「まだやることが無い」、終了は「もう関係ない」)。
/// 近い順、上限 `limit` 件。
pub fn deadlines(snap: &Snapshot, now_epoch_seconds: i64, limit: u32) -> Vec<TicketSaleDeadline> {
    struct Row {
        at: NaiveDateTime,
        record: TicketSaleDeadline,
    }
    let mut rows: Vec<Row> = Vec::new();
    for (ei, event) in snap.events.iter().enumerate() {
        for group in sale_groups(snap, ei as u32) {
            let row = &snap.ticket_sales[group.members[0] as usize];
            let stage = sale_stage_with_implicit_deadline(
                snap,
                ei as u32,
                &row.show_ids,
                now_epoch_seconds,
                row.starts_at.as_deref(),
                row.ends_at.as_deref(),
                row.result_at.as_deref(),
            );
            // Open は締切 (ends_at が無ければ H1 の暗黙の締切)、結果待ちは当落発表。
            // どちらも「上限 (23:59)」の意味で比較する ([`upper_bound`]、M4/L1 と同じ規約)。
            // M3: どちらの日付かを `kind` として持たせる (見出し「チケット締切」に当落が
            // 混ざらないよう、両 OS が種別で出し分けられるようにする)。
            let (moment, kind) = match stage {
                TicketSaleStage::Open => (
                    effective_deadline(snap, ei as u32, &row.show_ids, row.ends_at.as_deref()),
                    TicketSaleDeadlineKind::Deadline,
                ),
                TicketSaleStage::AwaitingResult => (
                    row.result_at.as_deref().and_then(parse_sale_moment),
                    TicketSaleDeadlineKind::AwaitingResult,
                ),
                TicketSaleStage::Upcoming | TicketSaleStage::Ended => (None, TicketSaleDeadlineKind::Deadline),
            };
            let Some((date, time)) = moment else { continue };
            let brand_color = event.brand_id.as_deref().and_then(|b| snap.brand(b)).and_then(|b| b.color.clone());
            let day = date.format("%Y-%m-%d").to_string();
            rows.push(Row {
                at: upper_bound((date, time)),
                record: TicketSaleDeadline {
                    sale_id: row.id.clone(),
                    sale_name: group.name_label.clone(),
                    event_id: event.id.clone(),
                    event_name: event.name.clone(),
                    brand_color,
                    kind,
                    kind_label: deadline_kind_label(kind).to_string(),
                    label: calendar_sale_label(&event.name, &group.name_label),
                    deadline_day: day,
                    deadline_time: time.map(|(h, m)| format!("{h:02}:{m:02}")),
                },
            });
        }
    }
    rows.sort_by(|a, b| (a.at, a.record.sale_id.as_str()).cmp(&(b.at, b.record.sale_id.as_str())));
    rows.into_iter().take(limit as usize).map(|r| r.record).collect()
}

/// 締切まで何日以内を「近い」(朱) とするか。
const URGENT_DAYS: i64 = 3;

/// 締切が近いか。
pub(crate) fn is_urgent(until: NaiveDate, today: NaiveDate) -> bool {
    (until - today).num_days() <= URGENT_DAYS
}

/// 行の右の期限。近ければ残り (`あと 2 日`)、先なら日付 (`12月30日まで`)。
pub(crate) fn due_label(until: NaiveDate, today: NaiveDate) -> String {
    if is_urgent(until, today) {
        remaining_label(until, today)
    } else {
        trf("{at}まで", &[("at", &month_day(until))])
    }
}

/// `12月30日`。
pub(crate) fn month_day(date: NaiveDate) -> String {
    trf("{m}月{d}日", &[("m", &date.month()), ("d", &date.day())])
}

/// 期限までの残りの札 (`"今日まで"` / `"明日まで"` / `"あと N 日"`)。暦日で数える。
/// 受付の締切とアーカイブの終わり ([`crate::domain::stream_archives`]) で同じ言い方にする。
pub(crate) fn remaining_label(until: NaiveDate, today: NaiveDate) -> String {
    match (until - today).num_days() {
        d if d <= 0 => tr("今日まで").to_string(),
        1 => tr("明日まで").to_string(),
        d => trf("あと {d} 日", &[("d", &d)]),
    }
}

/// 全ライブ横断の「いま受付中」の受付 (ライブ一覧の頭に出す)。締切の近い順、締切の無いものは最後。
///
/// 締切は [`effective_deadline`] (無ければ対象公演の最終日) の意味で揃える。
pub fn open_sales(snap: &Snapshot, now_epoch_seconds: i64) -> Vec<OpenTicketSale> {
    let today = now_naive(now_epoch_seconds).date();
    let mut rows: Vec<((bool, NaiveDateTime), OpenTicketSale)> = Vec::new();
    for (ei, event) in snap.events.iter().enumerate() {
        for group in sale_groups(snap, ei as u32) {
            let row = &snap.ticket_sales[group.members[0] as usize];
            let sale = to_ticket_sale(snap, event, ei as u32, row, now_epoch_seconds);
            if sale.stage != TicketSaleStage::Open {
                continue;
            }
            let deadline = effective_deadline(snap, ei as u32, &row.show_ids, row.ends_at.as_deref());
            let key = deadline.map_or((true, far_future()), |m| (false, upper_bound(m)));
            let remaining_label = deadline.map(|(date, _)| remaining_label(date, today));
            let brand_color = event.brand_id.as_deref().and_then(|b| snap.brand(b)).and_then(|b| b.color.clone());
            rows.push((
                key,
                OpenTicketSale {
                    sale_ids: group.members.iter().map(|&m| snap.ticket_sales[m as usize].id.clone()).collect(),
                    name_label: group.name_label,
                    deadline_label: deadline.map(|(d, t)| trf("{at} 締切", &[("at", &moment_label(d, t))])),
                    remaining_label,
                    brand_color,
                    due_label: deadline.map(|(d, _)| due_label(d, today)),
                    is_urgent: deadline.is_some_and(|(d, _)| is_urgent(d, today)),
                    show_days_label: crate::domain::live_list::sale_show_days_label(snap, &event.id, &row.show_ids),
                    result_day_label: row
                        .result_at
                        .as_deref()
                        .and_then(parse_sale_moment)
                        .map(|(d, _)| month_day(d)),
                    sale,
                },
            ));
        }
    }
    rows.sort_by(|a, b| (a.0, a.1.sale.event_name.as_str(), a.1.sale.id.as_str()).cmp(&(b.0, b.1.sale.event_name.as_str(), b.1.sale.id.as_str())));
    rows.into_iter().map(|(_, r)| r).collect()
}

/// 次の日付までの残りの札 (`"今日"` / `"明日"` / `"あと N 日"`)。始まり・発表のように
/// 「その日に起きる」ものに使う (締切・終わりの「〜まで」とは言い方を分ける)。
fn days_until_label(at: NaiveDate, today: NaiveDate) -> String {
    match (at - today).num_days() {
        d if d <= 0 => tr("今日").to_string(),
        1 => tr("明日").to_string(),
        d => trf("あと {d} 日", &[("d", &d)]),
    }
}

/// チケットの画面の中身。受付中・受付前・結果待ち・見られるアーカイブの 4 つ。
/// 段階の判定は [`sale_stage`] (受付ごとの暗黙の締切込み) と同じ。
pub fn ticket_board(snap: &Snapshot, now_epoch_seconds: i64) -> TicketBoard {
    let today = now_naive(now_epoch_seconds).date();
    let mut upcoming: Vec<(NaiveDateTime, TicketBoardSale)> = Vec::new();
    let mut awaiting: Vec<(NaiveDateTime, TicketBoardSale)> = Vec::new();
    for (ei, event) in snap.events.iter().enumerate() {
        for group in sale_groups(snap, ei as u32) {
            let row = &snap.ticket_sales[group.members[0] as usize];
            let sale = to_ticket_sale(snap, event, ei as u32, row, now_epoch_seconds);
            let (list, moment, suffix, bound): (_, _, _, fn(Moment) -> NaiveDateTime) = match sale.stage {
                TicketSaleStage::Upcoming => {
                    // 開始の無い受付前 (当落だけ決まっている) は当落発表の日を出す。
                    match row.starts_at.as_deref().and_then(parse_sale_moment) {
                        Some(m) => (&mut upcoming, m, tr("受付開始"), lower_bound as fn(Moment) -> NaiveDateTime),
                        None => match row.result_at.as_deref().and_then(parse_sale_moment) {
                            Some(m) => (&mut upcoming, m, tr("当落発表"), upper_bound as fn(Moment) -> NaiveDateTime),
                            None => continue,
                        },
                    }
                }
                TicketSaleStage::AwaitingResult => match row.result_at.as_deref().and_then(parse_sale_moment) {
                    Some(m) => (&mut awaiting, m, tr("当落発表"), upper_bound as fn(Moment) -> NaiveDateTime),
                    None => continue,
                },
                TicketSaleStage::Open | TicketSaleStage::Ended => continue,
            };
            let brand_color = event.brand_id.as_deref().and_then(|b| snap.brand(b)).and_then(|b| b.color.clone());
            list.push((
                bound(moment),
                TicketBoardSale {
                    sale_ids: group.members.iter().map(|&m| snap.ticket_sales[m as usize].id.clone()).collect(),
                    name_label: group.name_label,
                    brand_color,
                    date_label: format!("{} {suffix}", moment_label(moment.0, moment.1)),
                    remaining_label: days_until_label(moment.0, today),
                    sale,
                },
            ));
        }
    }
    let finish = |mut rows: Vec<(NaiveDateTime, TicketBoardSale)>| {
        rows.sort_by(|a, b| (a.0, a.1.sale.event_name.as_str(), a.1.sale.id.as_str()).cmp(&(b.0, b.1.sale.event_name.as_str(), b.1.sale.id.as_str())));
        rows.into_iter().map(|(_, r)| r).collect()
    };
    TicketBoard {
        open: open_sales(snap, now_epoch_seconds),
        upcoming: finish(upcoming),
        awaiting: finish(awaiting),
        archives: crate::domain::stream_archives::open_archives(snap, now_epoch_seconds),
    }
}

// ---------------------------------------------------------------------------
// 申込の記録
// ---------------------------------------------------------------------------

pub fn ticket_application_raw(a: TicketApplication) -> String {
    match a {
        TicketApplication::Applied => "applied",
        TicketApplication::Won => "won",
        TicketApplication::Lost => "lost",
    }
    .to_string()
}

/// 保存値 → 記録。知らない値・空は `None` (記録なし扱い。捏造しない)。
pub fn ticket_application_from_raw(raw: Option<&str>) -> Option<TicketApplication> {
    match raw.map(str::trim)? {
        "applied" => Some(TicketApplication::Applied),
        "won" => Some(TicketApplication::Won),
        "lost" => Some(TicketApplication::Lost),
        _ => None,
    }
}

/// 抽選がある受付か (当選・落選を付ける意味があるか)。先着・当日券は申し込めた = 買えた。
pub(crate) fn has_draw(kind: TicketSaleKind) -> bool {
    matches!(kind, TicketSaleKind::Lottery | TicketSaleKind::Resale)
}

/// 記録の表示文字列。先着・当日券の「申込済み」は「購入済み」と言う。
pub fn ticket_application_label(kind: TicketSaleKind, a: TicketApplication) -> String {
    match a {
        TicketApplication::Applied if has_draw(kind) => tr("申込済み"),
        TicketApplication::Applied => tr("購入済み"),
        TicketApplication::Won => tr("当選"),
        TicketApplication::Lost => tr("落選"),
    }
    .to_string()
}

/// いま選べる記録。「申込済み」はいつでも。当選・落選は抽選のある受付だけで、当落発表の日
/// (その日の 00:00) から。当落の日が未登録なら締切を過ぎてから (結果待ち・終了の段階)。
pub fn ticket_application_choices(
    kind: TicketSaleKind,
    stage: TicketSaleStage,
    result_at: Option<&str>,
    now_epoch_seconds: i64,
) -> Vec<TicketApplication> {
    let mut choices = vec![TicketApplication::Applied];
    if !has_draw(kind) {
        return choices;
    }
    let result_reached = match result_at.and_then(parse_sale_moment) {
        Some(r) => now_naive(now_epoch_seconds) >= r.0.and_hms_opt(0, 0, 0).expect("有効な時刻"),
        None => matches!(stage, TicketSaleStage::AwaitingResult | TicketSaleStage::Ended),
    };
    if result_reached {
        choices.extend([TicketApplication::Won, TicketApplication::Lost]);
    }
    choices
}

fn to_ticket_sale(
    snap: &Snapshot,
    event: &Event,
    event_index: u32,
    row: &crate::domain::snapshot::TicketSaleRow,
    now_epoch_seconds: i64,
) -> TicketSale {
    let stage = sale_stage_with_implicit_deadline(
        snap,
        event_index,
        &row.show_ids,
        now_epoch_seconds,
        row.starts_at.as_deref(),
        row.ends_at.as_deref(),
        row.result_at.as_deref(),
    );
    let show_labels: Vec<String> = row
        .show_ids
        .iter()
        .filter_map(|id| snap.show(id))
        .map(|show| distinguishing_show_name(&event.name, &show.name).unwrap_or(&show.name).to_string())
        .collect();
    TicketSale {
        id: row.id.clone(),
        event_id: event.id.clone(),
        event_name: event.name.clone(),
        show_ids: row.show_ids.clone(),
        show_labels,
        kind: row.kind,
        kind_label: kind_label(row.kind),
        name: row.name.clone(),
        starts_at: row.starts_at.clone(),
        ends_at: row.ends_at.clone(),
        result_at: row.result_at.clone(),
        url: row.url.clone(),
        note: row.note.clone(),
        source_url: row.source_url.clone(),
        sort_order: row.sort_order,
        stage,
        stage_label: stage_label(stage),
        period_label: period_label(row.starts_at.as_deref(), row.ends_at.as_deref()),
        result_label: row.result_at.as_deref().map(moment_label_from_raw),
    }
}

// ---------------------------------------------------------------------------
// 入力検査
// ---------------------------------------------------------------------------

fn is_http(s: &str) -> bool {
    s.starts_with("http://") || s.starts_with("https://")
}

fn trimmed_or_none(raw: Option<&str>) -> Option<&str> {
    raw.map(str::trim).filter(|s| !s.is_empty())
}

fn parse_moment_field(
    raw: Option<&str>,
    field: TicketSaleField,
    issues: &mut Vec<TicketSaleIssue>,
) -> Option<Moment> {
    let raw = trimmed_or_none(raw)?;
    match parse_sale_moment(raw) {
        Some(m) => Some(m),
        None => {
            issues.push(TicketSaleIssue::BadMoment { field });
            None
        }
    }
}

/// 編集フォームの入力検査。通れば空の `Vec`。
///
/// `event_show_ids` はその受付が属するイベントの公演 id 一覧 (検査の材料。
/// [`crate::domain::event_detail_queries::shows_by_event`] 等で引いたものを渡す)。
pub fn validate_draft(draft: &TicketSaleDraft, event_show_ids: &[String]) -> Vec<TicketSaleIssue> {
    let mut issues = Vec::new();

    if draft.name.trim().is_empty() {
        issues.push(TicketSaleIssue::Missing { field: TicketSaleField::Name });
    }

    let source_url = draft.source_url.trim();
    if source_url.is_empty() {
        issues.push(TicketSaleIssue::Missing { field: TicketSaleField::SourceUrl });
    } else if !is_http(source_url) {
        issues.push(TicketSaleIssue::NotHttp { field: TicketSaleField::SourceUrl });
    }

    if let Some(url) = trimmed_or_none(draft.url.as_deref()) {
        if !is_http(url) {
            issues.push(TicketSaleIssue::NotHttp { field: TicketSaleField::Url });
        }
    }

    let start = parse_moment_field(draft.starts_at.as_deref(), TicketSaleField::StartsAt, &mut issues);
    let end = parse_moment_field(draft.ends_at.as_deref(), TicketSaleField::EndsAt, &mut issues);
    let result = parse_moment_field(draft.result_at.as_deref(), TicketSaleField::ResultAt, &mut issues);

    if trimmed_or_none(draft.starts_at.as_deref()).is_none()
        && trimmed_or_none(draft.ends_at.as_deref()).is_none()
        && trimmed_or_none(draft.result_at.as_deref()).is_none()
    {
        issues.push(TicketSaleIssue::NoDates);
    }

    // M4: 前後比較は段階判定と同じ意味で揃える — 開始は下限 (00:00)、締切・当落は上限
    // (23:59)。日付だけの締切 (23:59 扱い) は、同日の時刻付き開始より前にはならない。
    if let (Some(s), Some(e)) = (start, end) {
        if upper_bound(e) < lower_bound(s) {
            issues.push(TicketSaleIssue::EndsBeforeStarts);
        }
    }
    if let (Some(e), Some(r)) = (end, result) {
        if upper_bound(r) < upper_bound(e) {
            issues.push(TicketSaleIssue::ResultBeforeEnds);
        }
    }

    let known: HashSet<&str> = event_show_ids.iter().map(String::as_str).collect();
    for show_id in &draft.show_ids {
        if !known.contains(show_id.as_str()) {
            issues.push(TicketSaleIssue::UnknownShow { show_id: show_id.clone() });
        }
    }

    issues
}

fn field_label(field: TicketSaleField) -> &'static str {
    match field {
        TicketSaleField::Name => tr("名前"),
        TicketSaleField::StartsAt => tr("受付開始"),
        TicketSaleField::EndsAt => tr("申込締切"),
        TicketSaleField::ResultAt => tr("当落発表"),
        TicketSaleField::Url => tr("申込リンク"),
        TicketSaleField::SourceUrl => tr("出典URL"),
        TicketSaleField::ShowIds => tr("対象公演"),
    }
}

/// 検査結果 1 件の文言。Swift/Kotlin に文言を二重管理させないための入口。
pub fn issue_message(issue: TicketSaleIssue) -> String {
    match issue {
        TicketSaleIssue::Missing { field } => trf("{field}を入力してください", &[("field", &field_label(field))]),
        TicketSaleIssue::BadMoment { field } => {
            trf(
                "{field}の形式が正しくありません (YYYY-MM-DD または YYYY-MM-DD HH:MM)",
                &[("field", &field_label(field))],
            )
        }
        TicketSaleIssue::NotHttp { field } => {
            trf(
                "{field}は http:// または https:// で始まる URL にしてください",
                &[("field", &field_label(field))],
            )
        }
        TicketSaleIssue::EndsBeforeStarts => tr("申込締切が受付開始より前になっています").to_string(),
        TicketSaleIssue::ResultBeforeEnds => tr("当落発表が申込締切より前になっています").to_string(),
        TicketSaleIssue::UnknownShow { show_id } => trf("{show} はこのライブの公演ではありません", &[("show", &show_id)]),
        TicketSaleIssue::NoDates => tr("受付開始・申込締切・当落発表のいずれかを入力してください").to_string(),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::domain::snapshot::{Brand, Event, Show, TicketSaleRow};
    use crate::domain::snapshot_build::{build, RawTables};

    /// JST の `y-m-d h:mi` を epoch 秒に (テスト専用。jst_day.rs のテストと同じ組み方)。
    fn epoch(y: i32, m: u32, d: u32, h: u32, mi: u32) -> i64 {
        NaiveDate::from_ymd_opt(y, m, d)
            .unwrap()
            .and_hms_opt(h, mi, 0)
            .unwrap()
            .and_utc()
            .timestamp()
            - 9 * 3600
    }

    // ---- 受付中の一覧 ----

    #[test]
    fn 行の期限は近ければ残りで先なら日付() {
        let d = |s: &str| NaiveDate::parse_from_str(s, "%Y-%m-%d").unwrap();
        let of = |until: &str| (due_label(d(until), d("2026-12-24")), is_urgent(d(until), d("2026-12-24")));
        assert_eq!(of("2026-12-24"), ("今日まで".to_string(), true));
        assert_eq!(of("2026-12-27"), ("あと 3 日".to_string(), true));
        assert_eq!(of("2026-12-30"), ("12月30日まで".to_string(), false));
    }

    #[test]
    fn open_sales_lists_only_open_sales_across_events_nearest_deadline_first() {
        let events = vec![event("e1", "10th LIVE", Some("cg")), event("e2", "11th LIVE", None)];
        let shows = vec![show("sh1", 0, "10th LIVE", "2026-05-10"), show("sh2", 1, "11th LIVE", "2026-06-10")];
        let sales = vec![
            row("a", 0, vec![], TicketSaleKind::Lottery, "先行", Some("2026-04-01"), Some("2026-04-20 23:59"), None, 0),
            row("b", 1, vec![], TicketSaleKind::FirstCome, "一般", Some("2026-04-01"), Some("2026-04-11"), None, 0),
            row("c", 1, vec![], TicketSaleKind::Resale, "リセール", Some("2026-04-01"), None, None, 1),
            row("d", 0, vec![], TicketSaleKind::Lottery, "終わった", Some("2026-03-01"), Some("2026-03-05"), None, 1),
            row("e", 0, vec![], TicketSaleKind::Lottery, "まだ", Some("2026-04-30"), Some("2026-05-01"), None, 2),
        ];
        let snap = test_snapshot(events, shows, sales);
        let open = open_sales(&snap, epoch(2026, 4, 10, 12, 0));
        assert_eq!(open.iter().map(|o| o.sale.id.as_str()).collect::<Vec<_>>(), vec!["b", "a", "c"]);
        assert_eq!(open[0].remaining_label.as_deref(), Some("明日まで"));
        assert_eq!(open[0].deadline_label.as_deref(), Some("4/11 (土) 締切"));
        assert_eq!(open[1].remaining_label.as_deref(), Some("あと 10 日"));
        assert_eq!(open[1].brand_color.as_deref(), Some("#ff69b4"));
        assert_eq!(open[2].remaining_label.as_deref(), Some("あと 61 日"), "締切が無ければ対象公演の最終日");
    }

    #[test]
    fn group_name_label_keeps_common_head_and_counts() {
        assert_eq!(group_name_label(&["一般先着"]), "一般先着");
        assert_eq!(
            group_name_label(&["アソビストアプレミアム会員先行", "アソビストアプレミアム会員先行【ティーン割】"]),
            "アソビストアプレミアム会員先行 (2 種)"
        );
        assert_eq!(
            group_name_label(&["会員先行(SPプロデューサーシート)", "会員先行(プロデューサーシート・全席指定)"]),
            "会員先行 (2 種)"
        );
        assert_eq!(group_name_label(&["S席", "A席"]), "S席・A席", "共通の頭が短すぎれば並べる");
    }

    #[test]
    fn same_period_seat_variants_fold_into_one_open_row() {
        let events = vec![event("e1", "10th LIVE", None)];
        let shows = vec![show("sh1", 0, "10th LIVE", "2026-05-10")];
        let sales = vec![
            row("a", 0, vec![], TicketSaleKind::Lottery, "会員先行", Some("2026-04-01"), Some("2026-04-20"), None, 0),
            row("b", 0, vec![], TicketSaleKind::Lottery, "会員先行【ティーン割】", Some("2026-04-01"), Some("2026-04-20"), None, 1),
            row("c", 0, vec![], TicketSaleKind::Lottery, "一般抽選", Some("2026-04-01"), Some("2026-04-25"), None, 2),
        ];
        let snap = test_snapshot(events, shows, sales);
        let open = open_sales(&snap, epoch(2026, 4, 10, 12, 0));
        assert_eq!(open.len(), 2, "締切の違う受付はまとめない");
        assert_eq!(open[0].sale_ids, vec!["a", "b"]);
        assert_eq!(open[0].name_label, "会員先行 (2 種)");
        assert_eq!(open[1].sale_ids, vec!["c"]);
        assert_eq!(open[1].name_label, "一般抽選");
        let dl = deadlines(&snap, epoch(2026, 4, 10, 12, 0), 10);
        assert_eq!(dl.len(), 2);
        assert_eq!(dl[0].label, "10th LIVE (会員先行 (2 種))");
    }

    #[test]
    fn ticket_board_splits_sales_by_stage_with_next_date() {
        let events = vec![event("e1", "10th LIVE", Some("cg"))];
        let shows = vec![show("sh1", 0, "10th LIVE", "2026-05-10")];
        let sales = vec![
            row("open", 0, vec![], TicketSaleKind::Lottery, "先行", Some("2026-04-01"), Some("2026-04-20"), Some("2026-04-25"), 0),
            row("soon", 0, vec![], TicketSaleKind::FirstCome, "一般", Some("2026-04-11 12:00"), Some("2026-04-30"), None, 1),
            row("later", 0, vec![], TicketSaleKind::Resale, "リセール", Some("2026-04-18"), None, None, 2),
            row("wait", 0, vec![], TicketSaleKind::Lottery, "最速", Some("2026-03-01"), Some("2026-04-05"), Some("2026-04-10"), 3),
            row("done", 0, vec![], TicketSaleKind::Lottery, "済み", Some("2026-03-01"), Some("2026-03-05"), Some("2026-03-08"), 4),
        ];
        let snap = test_snapshot(events, shows, sales);
        let board = ticket_board(&snap, epoch(2026, 4, 10, 12, 0));
        assert_eq!(board.open.iter().map(|o| o.sale.id.as_str()).collect::<Vec<_>>(), vec!["open"]);
        assert_eq!(board.upcoming.iter().map(|o| o.sale.id.as_str()).collect::<Vec<_>>(), vec!["soon", "later"]);
        assert_eq!(board.upcoming[0].date_label, "4/11 (土) 12:00 受付開始");
        assert_eq!(board.upcoming[0].remaining_label, "明日");
        assert_eq!(board.upcoming[1].remaining_label, "あと 8 日");
        assert_eq!(board.awaiting.len(), 1);
        assert_eq!(board.awaiting[0].sale.id, "wait");
        assert_eq!(board.awaiting[0].date_label, "4/10 (金) 当落発表");
        assert_eq!(board.awaiting[0].remaining_label, "今日");
        assert_eq!(board.awaiting[0].brand_color.as_deref(), Some("#ff69b4"));
        assert!(board.archives.is_empty());
    }

    // ---- 申込の記録 ----

    #[test]
    fn application_raw_round_trips_and_unknown_is_none() {
        for a in [TicketApplication::Applied, TicketApplication::Won, TicketApplication::Lost] {
            assert_eq!(ticket_application_from_raw(Some(&ticket_application_raw(a))), Some(a));
        }
        assert_eq!(ticket_application_from_raw(Some("maybe")), None);
        assert_eq!(ticket_application_from_raw(None), None);
    }

    #[test]
    fn won_and_lost_become_choosable_on_the_result_day() {
        use TicketApplication::*;
        let result = Some("2026-04-15 18:00");
        let before = ticket_application_choices(TicketSaleKind::Lottery, TicketSaleStage::AwaitingResult, result, epoch(2026, 4, 14, 23, 0));
        assert_eq!(before, vec![Applied], "発表の前日はまだ申込済みだけ");
        let on_day = ticket_application_choices(TicketSaleKind::Lottery, TicketSaleStage::AwaitingResult, result, epoch(2026, 4, 15, 9, 0));
        assert_eq!(on_day, vec![Applied, Won, Lost], "発表の日は時刻前でも付けられる");
        let no_result_open = ticket_application_choices(TicketSaleKind::Resale, TicketSaleStage::Open, None, 0);
        assert_eq!(no_result_open, vec![Applied]);
        let no_result_ended = ticket_application_choices(TicketSaleKind::Resale, TicketSaleStage::Ended, None, 0);
        assert_eq!(no_result_ended, vec![Applied, Won, Lost], "当落日が無ければ締切後から");
        let first_come = ticket_application_choices(TicketSaleKind::FirstCome, TicketSaleStage::Ended, None, 0);
        assert_eq!(first_come, vec![Applied], "先着に当落は無い");
        assert_eq!(ticket_application_label(TicketSaleKind::FirstCome, Applied), "購入済み");
        assert_eq!(ticket_application_label(TicketSaleKind::Lottery, Applied), "申込済み");
    }

    // ---- 日時の解釈 ----

    #[test]
    fn parses_date_only_and_date_with_time() {
        assert_eq!(parse_sale_moment("2026-04-12"), Some((NaiveDate::from_ymd_opt(2026, 4, 12).unwrap(), None)));
        assert_eq!(
            parse_sale_moment("2026-04-12 23:59"),
            Some((NaiveDate::from_ymd_opt(2026, 4, 12).unwrap(), Some((23, 59))))
        );
        assert_eq!(parse_sale_moment(""), None);
        assert_eq!(parse_sale_moment("2026/04/12"), None, "正規化前のスラッシュ表記は受けない");
        assert_eq!(parse_sale_moment("2026-04-12 24:00"), None, "時刻は 0-23:0-59");
        assert_eq!(parse_sale_moment("2026-04-31"), None, "実在しない日付");
    }

    #[test]
    fn normalizes_free_text_moments() {
        assert_eq!(normalize_moment("2026/4/12 23:59"), Some("2026-04-12 23:59".to_string()));
        assert_eq!(normalize_moment("2026-4-1"), Some("2026-04-01".to_string()));
        assert_eq!(normalize_moment("  2026-04-12  "), Some("2026-04-12".to_string()));
        assert_eq!(normalize_moment(""), None);
        assert_eq!(normalize_moment("2026/13/01"), None, "実在しない月");
        assert_eq!(normalize_moment("2026/4/12 25:00"), None, "実在しない時刻");
        assert_eq!(normalize_moment("未定"), None);
    }

    // ---- 段階の境界 ----

    #[test]
    fn date_only_deadline_stays_open_through_the_end_of_that_day() {
        // 締切 (ends_at) が日付だけなら、その日の 23:59 まで Open。
        let stage = |now| sale_stage(now, Some("2026-04-01"), Some("2026-04-12"), None, None);
        assert_eq!(stage(epoch(2026, 4, 12, 0, 0)), TicketSaleStage::Open, "締切当日の朝はまだ受付中");
        assert_eq!(stage(epoch(2026, 4, 12, 23, 59)), TicketSaleStage::Open, "締切当日の 23:59 もまだ");
        assert_eq!(stage(epoch(2026, 4, 13, 0, 0)), TicketSaleStage::Ended, "翌日になれば終了 (当落予定無し)");
    }

    #[test]
    fn lottery_result_day_is_awaiting_result_and_ends_the_next_day() {
        // 締切を過ぎていて、当落発表 (result_at) が日付だけなら、その日いっぱいは結果待ち。
        let stage = |now| sale_stage(now, Some("2026-04-01"), Some("2026-04-05"), Some("2026-04-15"), None);
        assert_eq!(stage(epoch(2026, 4, 10, 12, 0)), TicketSaleStage::AwaitingResult, "締切後・当落前");
        assert_eq!(stage(epoch(2026, 4, 15, 0, 0)), TicketSaleStage::AwaitingResult, "当落発表の当日はまだ結果待ち");
        assert_eq!(stage(epoch(2026, 4, 15, 23, 59)), TicketSaleStage::AwaitingResult, "当落当日の 23:59 も");
        assert_eq!(stage(epoch(2026, 4, 16, 0, 0)), TicketSaleStage::Ended, "翌日になれば終了");
    }

    #[test]
    fn lottery_without_a_result_date_ends_right_after_the_deadline() {
        // result_at が無い抽選は、締切を過ぎた時点で Ended (いつまでも結果待ちにしない)。
        let stage = |now| sale_stage(now, Some("2026-04-01"), Some("2026-04-05"), None, None);
        assert_eq!(stage(epoch(2026, 4, 5, 23, 59)), TicketSaleStage::Open);
        assert_eq!(stage(epoch(2026, 4, 6, 0, 0)), TicketSaleStage::Ended);
    }

    #[test]
    fn time_of_day_boundaries_are_exact_to_the_minute() {
        // 時刻付きの締切は分刻みの厳密な境界。
        let stage = |now| sale_stage(now, None, Some("2026-04-12 23:59"), None, None);
        assert_eq!(stage(epoch(2026, 4, 12, 23, 59)), TicketSaleStage::Open, "締切の分ちょうどはまだ受付中");
        assert_eq!(stage(epoch(2026, 4, 13, 0, 0)), TicketSaleStage::Ended, "1 分でも過ぎれば終了");

        // 開始も時刻付きなら分刻みで判定。
        let starts = |now| sale_stage(now, Some("2026-04-01 12:00"), Some("2026-04-12"), None, None);
        assert_eq!(starts(epoch(2026, 4, 1, 11, 59)), TicketSaleStage::Upcoming);
        assert_eq!(starts(epoch(2026, 4, 1, 12, 0)), TicketSaleStage::Open, "開始の分ちょうどから受付中");
    }

    #[test]
    fn before_the_start_is_upcoming_regardless_of_other_dates() {
        let stage = sale_stage(epoch(2026, 3, 1, 0, 0), Some("2026-04-01"), Some("2026-04-12"), Some("2026-04-15"), None);
        assert_eq!(stage, TicketSaleStage::Upcoming);
    }

    #[test]
    fn no_dates_at_all_defaults_to_open_rather_than_hiding_as_ended() {
        assert_eq!(sale_stage(epoch(2026, 1, 1, 0, 0), None, None, None, None), TicketSaleStage::Open);
    }

    // ---- H1: ends_at 無し → 対象公演の最終日 23:59 を暗黙の締切に ----

    #[test]
    fn implicit_deadline_from_shows_ends_the_sale_the_day_after_the_last_show() {
        // ends_at が無くても、implicit_deadline (対象公演の最終日) を渡せば
        // その日の 23:59 まで Open、翌日から Ended になる (ends_at が無いことをいつまでも
        // 「受付中」のまま放置しない)。
        let last_show = NaiveDate::from_ymd_opt(2026, 9, 20).unwrap();
        let stage = |now| sale_stage(now, Some("2026-09-15"), None, None, Some(last_show));
        assert_eq!(stage(epoch(2026, 9, 20, 23, 59)), TicketSaleStage::Open, "最終公演当日はまだ受付中");
        assert_eq!(stage(epoch(2026, 9, 21, 0, 0)), TicketSaleStage::Ended, "翌日になれば終了");
    }

    #[test]
    fn explicit_ends_at_wins_over_the_implicit_deadline() {
        // ends_at があれば implicit_deadline は無視する (実データが優先)。
        let last_show = NaiveDate::from_ymd_opt(2026, 9, 20).unwrap();
        let stage = sale_stage(epoch(2026, 9, 25, 0, 0), None, Some("2026-09-30"), None, Some(last_show));
        assert_eq!(stage, TicketSaleStage::Open, "公演は終わっていても ends_at がまだ先なら受付中");
    }

    #[test]
    fn sale_stage_with_implicit_deadline_derives_it_from_the_snapshot() {
        // sale_stage_with_implicit_deadline は「対象公演 (show_ids 空なら全公演) の最終日」を
        // implicit_deadline として自動で引く (H1 の実運用経路)。
        let events = vec![event("e1", "14th LIVE", Some("cg"))];
        let shows = vec![
            show("sh1", 0, "14th LIVE DAY1", "2026-09-19"),
            show("sh2", 0, "14th LIVE DAY2", "2026-09-20"),
        ];
        let snap = test_snapshot(events, shows, vec![]);

        // show_ids 空 = 全公演 → 最終日は DAY2 (9/20)。
        let stage_all = |now| {
            sale_stage_with_implicit_deadline(&snap, 0, &[], now, Some("2026-09-01"), None, None)
        };
        assert_eq!(stage_all(epoch(2026, 9, 20, 23, 59)), TicketSaleStage::Open);
        assert_eq!(stage_all(epoch(2026, 9, 21, 0, 0)), TicketSaleStage::Ended);

        // show_ids が DAY1 だけなら最終日は 9/19。
        let show_ids = vec!["sh1".to_string()];
        let stage_day1 = |now| {
            sale_stage_with_implicit_deadline(&snap, 0, &show_ids, now, Some("2026-09-01"), None, None)
        };
        assert_eq!(stage_day1(epoch(2026, 9, 19, 23, 59)), TicketSaleStage::Open);
        assert_eq!(stage_day1(epoch(2026, 9, 20, 0, 0)), TicketSaleStage::Ended, "DAY1 だけなら DAY2 は関係無い");
    }

    // ---- L2: 当落日だけの受付は当落日より前を Upcoming に ----

    #[test]
    fn result_only_sale_is_upcoming_before_the_result_day_and_awaiting_on_it() {
        // 開始も締切 (実・暗黙とも) も無く、当落発表だけが決まっている受付。
        let stage = |now| sale_stage(now, None, None, Some("2026-04-15"), None);
        assert_eq!(stage(epoch(2026, 4, 14, 23, 59)), TicketSaleStage::Upcoming, "当落日より前はまだ受付前");
        assert_eq!(stage(epoch(2026, 4, 15, 0, 0)), TicketSaleStage::AwaitingResult, "当落日当日から結果待ち");
        assert_eq!(stage(epoch(2026, 4, 15, 23, 59)), TicketSaleStage::AwaitingResult);
        assert_eq!(stage(epoch(2026, 4, 16, 0, 0)), TicketSaleStage::Ended);
    }

    // ---- 並び ----

    fn sale(id: &str, sort_order: i64, starts_at: Option<&str>) -> TicketSale {
        TicketSale {
            id: id.into(),
            event_id: "e1".into(),
            event_name: "イベント".into(),
            show_ids: vec![],
            show_labels: vec![],
            kind: TicketSaleKind::Lottery,
            kind_label: "抽選".into(),
            name: id.into(),
            starts_at: starts_at.map(str::to_string),
            ends_at: None,
            result_at: None,
            url: None,
            note: None,
            source_url: "https://example.com".into(),
            sort_order,
            stage: TicketSaleStage::Open,
            stage_label: "受付中".into(),
            period_label: None,
            result_label: None,
        }
    }

    #[test]
    fn sort_order_wins_then_starts_at_with_none_last_then_id() {
        let sales = vec![
            sale("z", 0, Some("2026-04-02")),
            sale("a", 0, None),
            sale("b", 0, Some("2026-04-01")),
            sale("first", -1, Some("2026-05-01")),
        ];
        let sorted = sort_sales(sales);
        let ids: Vec<&str> = sorted.iter().map(|s| s.id.as_str()).collect();
        assert_eq!(ids, ["first", "b", "z", "a"], "sort_order 最優先、次に starts_at (無いものは最後)");
    }

    // ---- 注目受付 ----

    fn with_stage(mut s: TicketSale, stage: TicketSaleStage, ends_at: Option<&str>, result_at: Option<&str>) -> TicketSale {
        s.stage = stage;
        s.ends_at = ends_at.map(str::to_string);
        s.result_at = result_at.map(str::to_string);
        s
    }

    #[test]
    fn spotlight_prefers_open_then_awaiting_result_then_upcoming() {
        let open_far = with_stage(sale("open_far", 0, None), TicketSaleStage::Open, Some("2026-05-01"), None);
        let open_near = with_stage(sale("open_near", 0, None), TicketSaleStage::Open, Some("2026-04-01"), None);
        let awaiting = with_stage(sale("awaiting", 0, None), TicketSaleStage::AwaitingResult, None, Some("2026-04-10"));
        let upcoming = with_stage(sale("upcoming", 0, Some("2026-06-01")), TicketSaleStage::Upcoming, None, None);

        // Open が 1 件でもあれば、締切が最も近い Open を選ぶ。
        assert_eq!(
            pick_spotlight(&[open_far.clone(), open_near.clone(), awaiting.clone(), upcoming.clone()]).map(|s| s.id),
            Some("open_near".to_string())
        );
        // Open が無ければ AwaitingResult。
        assert_eq!(
            pick_spotlight(&[awaiting.clone(), upcoming.clone()]).map(|s| s.id),
            Some("awaiting".to_string())
        );
        // どちらも無ければ Upcoming。
        assert_eq!(pick_spotlight(&[upcoming.clone()]).map(|s| s.id), Some("upcoming".to_string()));
        // 何も無ければ None (Ended だけの場合を含む)。
        let ended = with_stage(sale("ended", 0, None), TicketSaleStage::Ended, None, None);
        assert_eq!(pick_spotlight(&[ended]), None);
        assert_eq!(pick_spotlight(&[]), None);
    }

    #[test]
    fn spotlight_compares_deadlines_as_real_moments_not_raw_strings_or_zero_minutes() {
        // L1: 日付だけの締切は 23:59 相当のはずなのに、生文字列や「時刻無し=0分」の比較だと
        // 同日の時刻付き締切より先に来てしまう。実際の NaiveDateTime で比べて正す。
        let date_only = with_stage(sale("date_only", 0, None), TicketSaleStage::Open, Some("2026-04-12"), None);
        let with_time = with_stage(sale("with_time", 0, None), TicketSaleStage::Open, Some("2026-04-12 09:00"), None);
        // 09:00 (with_time) は 23:59 (date_only) より先に締め切るので、こちらを選ぶべき。
        assert_eq!(
            pick_spotlight(&[date_only, with_time]).map(|s| s.id),
            Some("with_time".to_string()),
            "同日なら時刻付き (早い方) の締切を優先する"
        );
    }

    // ---- Snapshot を使う関数 (sales_for_event / spotlight / deadlines) ----

    fn event(id: &str, name: &str, brand_id: Option<&str>) -> Event {
        Event {
            id: id.into(),
            brand_id: brand_id.map(str::to_string),
            name: name.into(),
            name_kana: None,
            event_type: "live".into(),
            is_streaming: false,
            is_solo: true,
            kind: "live".into(),
            ticket_url: None,
            joint_brand_ids: None,
            has_streaming: None,
            has_live_viewing: None,
        }
    }

    fn show(id: &str, event: u32, name: &str, date: &str) -> Show {
        Show {
            id: id.into(),
            event,
            name: name.into(),
            date: date.into(),
            venue: None,
            venue_city: None,
            start_time: None,
            sort_order: 0,
            performer_type: None,
            venue_id: None,
            hall: None,
            stream_platform: None,
            venue_mode: None,
            has_streaming: None,
            has_live_viewing: None,
        }
    }

    fn row(
        id: &str,
        event: u32,
        show_ids: Vec<String>,
        kind: TicketSaleKind,
        name: &str,
        starts_at: Option<&str>,
        ends_at: Option<&str>,
        result_at: Option<&str>,
        sort_order: i64,
    ) -> TicketSaleRow {
        TicketSaleRow {
            id: id.into(),
            event,
            show_ids,
            kind,
            name: name.into(),
            starts_at: starts_at.map(str::to_string),
            ends_at: ends_at.map(str::to_string),
            result_at: result_at.map(str::to_string),
            url: None,
            note: None,
            source_url: "https://example.com/info".into(),
            sort_order,
        }
    }

    fn test_snapshot(events: Vec<Event>, shows: Vec<Show>, ticket_sales: Vec<TicketSaleRow>) -> Snapshot {
        build(RawTables {
            songs: vec![],
            idols: vec![],
            events,
            units: vec![],
            brands: vec![Brand {
                id: "cg".into(),
                name: "シンデレラガールズ".into(),
                short_name: "シンデレラ".into(),
                color: Some("#ff69b4".into()),
                sort_order: 0,
                icon_url: None,
            }],
            creators: vec![],
            venues: vec![],
            staff: vec![],
            anniversaries: vec![],
            meta: Default::default(),
            shows,
            setlist_items: vec![],
            venue_names: vec![],
            venue_halls: vec![],
            idol_voice_actors: vec![],
            event_releases: vec![],
            costumes: vec![],
            costume_wears: vec![],
            ticket_sales,
            show_archives: vec![],
            song_streams: Vec::new(),
            idol_facets: vec![],
            idol_hairstyles: vec![],
            song_facets: vec![],
            song_artists: vec![],
            setlist_performers: vec![],
            show_cast: vec![],
            show_cast_performers: vec![],
            unit_members: vec![],
            unit_member_colors: vec![],
            idol_brands: vec![],
        })
    }

    #[test]
    fn sales_for_event_projects_labels_and_ignores_other_events() {
        let events = vec![event("e1", "10th LIVE", Some("cg")), event("e2", "他のライブ", None)];
        let shows = vec![
            show("sh1", 0, "10th LIVE DAY1", "2026-04-20"),
            show("sh2", 0, "10th LIVE DAY2", "2026-04-21"),
        ];
        let sales = vec![
            row("t1", 0, vec!["sh1".into()], TicketSaleKind::Lottery, "先行抽選", Some("2026-03-01"), Some("2026-03-10"), Some("2026-03-15"), 0),
            row("t2", 1, vec![], TicketSaleKind::FirstCome, "他のライブの受付", None, Some("2026-03-05"), None, 0),
        ];
        let snap = test_snapshot(events, shows, sales);
        let now = epoch(2026, 3, 5, 0, 0);
        let result = sales_for_event(&snap, "e1", now);
        assert_eq!(result.len(), 1, "e2 の受付は混ざらない");
        assert_eq!(result[0].id, "t1");
        assert_eq!(result[0].show_labels, vec!["DAY1".to_string()], "対象公演の短い名");
        assert_eq!(result[0].kind_label, "抽選");
        assert_eq!(result[0].stage, TicketSaleStage::Open, "3/5 は開始(3/1)〜締切(3/10) の間");
        assert!(result[0].period_label.as_deref().unwrap().contains("〜"));
        assert_eq!(result[0].result_label.as_deref(), Some("3/15 (日)"));

        // 空イベント / 未知イベントは空。
        assert!(sales_for_event(&snap, "no-such-event", now).is_empty());
    }

    #[test]
    fn sales_for_event_reports_all_shows_label_as_empty_when_unscoped() {
        let events = vec![event("e1", "10th LIVE", Some("cg"))];
        let shows = vec![show("sh1", 0, "10th LIVE DAY1", "2026-04-20")];
        let sales = vec![row("t1", 0, vec![], TicketSaleKind::SameDay, "当日券", None, None, None, 0)];
        let snap = test_snapshot(events, shows, sales);
        let result = sales_for_event(&snap, "e1", epoch(2026, 4, 20, 0, 0));
        assert_eq!(result[0].show_labels, Vec::<String>::new(), "show_ids が空 = 全公演で短い名も空");
    }

    #[test]
    fn spotlight_picks_the_nearest_open_deadline_via_the_snapshot() {
        let events = vec![event("e1", "10th LIVE", Some("cg"))];
        let sales = vec![
            row("far", 0, vec![], TicketSaleKind::FirstCome, "一般先着", Some("2026-03-01"), Some("2026-05-01"), None, 0),
            row("near", 0, vec![], TicketSaleKind::Lottery, "先行抽選", Some("2026-03-01"), Some("2026-04-01"), None, 0),
        ];
        let snap = test_snapshot(events, vec![], sales);
        let spot = spotlight(&snap, "e1", epoch(2026, 3, 15, 0, 0)).expect("Open が 2 件ある");
        assert_eq!(spot.id, "near");
        assert!(spotlight(&snap, "no-such-event", epoch(2026, 3, 15, 0, 0)).is_none());
    }

    #[test]
    fn deadlines_lists_open_and_awaiting_across_events_nearest_first() {
        let events = vec![event("e1", "10th LIVE", Some("cg")), event("e2", "11th LIVE", None)];
        let sales = vec![
            row("t1", 0, vec![], TicketSaleKind::Lottery, "抽選A", Some("2026-03-01"), Some("2026-04-10"), Some("2026-04-20"), 0),
            row("t2", 1, vec![], TicketSaleKind::FirstCome, "先着B", Some("2026-03-01"), Some("2026-04-05 18:00"), None, 0),
            // 受付前 (Upcoming) は締切一覧には出さない。
            row("t3", 1, vec![], TicketSaleKind::Lottery, "抽選C", Some("2026-06-01"), Some("2026-06-10"), None, 0),
        ];
        let snap = test_snapshot(events, vec![], sales);
        let now = epoch(2026, 4, 1, 0, 0);
        let result = deadlines(&snap, now, 10);
        let ids: Vec<&str> = result.iter().map(|d| d.sale_id.as_str()).collect();
        // t1 は結果待ちではなくまだ Open (締切 4/10 > now)。近い順: t2 (4/5) → t1 (4/10)。
        assert_eq!(ids, ["t2", "t1"]);
        assert_eq!(result[0].deadline_time.as_deref(), Some("18:00"));
        assert_eq!(result[1].deadline_time, None);
        assert_eq!(result[0].brand_color, None, "e2 は brand_id 無し");
        assert_eq!(result[1].brand_color.as_deref(), Some("#ff69b4"));

        // 上限。
        assert_eq!(deadlines(&snap, now, 1).len(), 1);
    }

    #[test]
    fn deadlines_uses_the_implicit_deadline_from_shows_when_ends_at_is_missing() {
        // H1: ends_at の無い受付でも、対象公演の最終日を締切としてウィジェットの一覧に出す
        // (実データでは締切が無い受付がライブ終了後もいつまでも受付中と表示されていた)。
        let events = vec![event("e1", "14th LIVE", Some("cg"))];
        let shows = vec![
            show("sh1", 0, "14th LIVE DAY1", "2026-09-19"),
            show("sh2", 0, "14th LIVE DAY2", "2026-09-20"),
        ];
        let sales = vec![row(
            "t1",
            0,
            vec![],
            TicketSaleKind::FirstCome,
            "一般販売2次(先着)",
            Some("2026-09-15"),
            None,
            None,
            0,
        )];
        let snap = test_snapshot(events, shows, sales);

        // 最終公演 (9/20) の間はまだ Open なので締切一覧に出る。
        let before = deadlines(&snap, epoch(2026, 9, 20, 12, 0), 10);
        assert_eq!(before.len(), 1, "最終日 23:59 までは受付中");
        assert_eq!(before[0].deadline_day, "2026-09-20");
        assert_eq!(before[0].deadline_time, None);

        // 最終公演の翌日は Ended なので締切一覧から消える。
        let after = deadlines(&snap, epoch(2026, 9, 21, 0, 0), 10);
        assert!(after.is_empty(), "対象公演が終われば締切一覧に出続けない");
    }

    // ---- 入力検査 ----

    fn draft() -> TicketSaleDraft {
        TicketSaleDraft {
            event_id: "e1".into(),
            show_ids: vec![],
            kind: TicketSaleKind::Lottery,
            name: "先行抽選".into(),
            starts_at: Some("2026-04-01".into()),
            ends_at: Some("2026-04-10".into()),
            result_at: Some("2026-04-15".into()),
            url: Some("https://example.com/apply".into()),
            note: None,
            source_url: "https://example.com/info".into(),
            sort_order: 0,
        }
    }

    #[test]
    fn a_well_formed_draft_has_no_issues() {
        assert_eq!(validate_draft(&draft(), &["sh1".to_string()]), vec![]);
    }

    #[test]
    fn missing_required_fields_are_reported() {
        let mut d = draft();
        d.name = "  ".into();
        d.source_url = "".into();
        let issues = validate_draft(&d, &[]);
        assert!(issues.contains(&TicketSaleIssue::Missing { field: TicketSaleField::Name }));
        assert!(issues.contains(&TicketSaleIssue::Missing { field: TicketSaleField::SourceUrl }));
    }

    #[test]
    fn urls_must_be_http() {
        let mut d = draft();
        d.source_url = "example.com/info".into();
        d.url = Some("ftp://example.com".into());
        let issues = validate_draft(&d, &[]);
        assert!(issues.contains(&TicketSaleIssue::NotHttp { field: TicketSaleField::SourceUrl }));
        assert!(issues.contains(&TicketSaleIssue::NotHttp { field: TicketSaleField::Url }));

        // url は任意項目: 空文字/空白は検査しない。
        d.url = Some("  ".into());
        d.source_url = "https://example.com".into();
        assert!(!validate_draft(&d, &[]).contains(&TicketSaleIssue::NotHttp { field: TicketSaleField::Url }));
    }

    #[test]
    fn malformed_moments_are_reported_per_field() {
        let mut d = draft();
        d.starts_at = Some("2026/04/01".into());
        d.ends_at = Some("来週".into());
        let issues = validate_draft(&d, &[]);
        assert!(issues.contains(&TicketSaleIssue::BadMoment { field: TicketSaleField::StartsAt }));
        assert!(issues.contains(&TicketSaleIssue::BadMoment { field: TicketSaleField::EndsAt }));
    }

    #[test]
    fn no_dates_at_all_is_its_own_issue() {
        let mut d = draft();
        d.starts_at = None;
        d.ends_at = None;
        d.result_at = None;
        assert!(validate_draft(&d, &[]).contains(&TicketSaleIssue::NoDates));
        // 1 つでもあれば NoDates は出ない。
        d.ends_at = Some("2026-04-10".into());
        assert!(!validate_draft(&d, &[]).contains(&TicketSaleIssue::NoDates));
    }

    #[test]
    fn ordering_between_the_three_dates_is_checked() {
        let mut d = draft();
        d.starts_at = Some("2026-04-10".into());
        d.ends_at = Some("2026-04-01".into());
        assert!(validate_draft(&d, &[]).contains(&TicketSaleIssue::EndsBeforeStarts));

        let mut d2 = draft();
        d2.ends_at = Some("2026-04-15".into());
        d2.result_at = Some("2026-04-10".into());
        assert!(validate_draft(&d2, &[]).contains(&TicketSaleIssue::ResultBeforeEnds));

        // 境界 (同時刻) は問題無し。
        let mut d3 = draft();
        d3.starts_at = Some("2026-04-01 12:00".into());
        d3.ends_at = Some("2026-04-01 12:00".into());
        assert!(!validate_draft(&d3, &[]).contains(&TicketSaleIssue::EndsBeforeStarts));
    }

    #[test]
    fn moment_comparisons_use_lower_bound_for_starts_and_upper_bound_for_deadlines_and_results() {
        // M4: 開始は下限 (00:00)、締切・当落は上限 (23:59) で比べる。段階判定 (sale_stage) と
        // 同じ意味にすることで、apply_data.py が通す値をコアの検査も通す。
        let mut d = draft();
        d.starts_at = Some("2026-04-12 18:00".into());
        d.ends_at = Some("2026-04-12".into()); // 日付だけ = 23:59 扱い。18:00 より後なので OK。
        assert!(!validate_draft(&d, &[]).contains(&TicketSaleIssue::EndsBeforeStarts));

        let mut d2 = draft();
        d2.ends_at = Some("2026-04-12 18:00".into());
        d2.result_at = Some("2026-04-12".into()); // 日付だけ = 23:59 扱い。18:00 より後なので OK。
        assert!(!validate_draft(&d2, &[]).contains(&TicketSaleIssue::ResultBeforeEnds));

        // 逆に、締切の時刻が当落発表の日付だけ (23:59) より後ならまだ問題。
        let mut d3 = draft();
        d3.ends_at = Some("2026-04-12".into());
        d3.result_at = Some("2026-04-11 23:00".into());
        assert!(validate_draft(&d3, &[]).contains(&TicketSaleIssue::ResultBeforeEnds));
    }

    #[test]
    fn nonexistent_calendar_moments_are_bad_moment_not_silently_ignored() {
        // M4: 実在しない日時 (2026-02-30, 23:60, 24:00) は BadMoment として検査に引っかかる
        // (正規表現だけの検査 (apply_data.py / Worker) と違い、コアは暦として解釈する)。
        for bad in ["2026-02-30", "2026-04-12 23:60", "2026-04-12 24:00"] {
            let mut d = draft();
            d.starts_at = Some(bad.into());
            assert!(
                validate_draft(&d, &[]).contains(&TicketSaleIssue::BadMoment { field: TicketSaleField::StartsAt }),
                "{bad} は BadMoment になるべき"
            );
        }
    }

    #[test]
    fn unknown_show_ids_are_reported_one_by_one() {
        let mut d = draft();
        d.show_ids = vec!["sh1".into(), "sh_ghost".into()];
        let issues = validate_draft(&d, &["sh1".to_string()]);
        assert_eq!(issues, vec![TicketSaleIssue::UnknownShow { show_id: "sh_ghost".to_string() }]);
    }

    #[test]
    fn issue_messages_are_non_empty_and_mention_the_field() {
        for issue in [
            TicketSaleIssue::Missing { field: TicketSaleField::Name },
            TicketSaleIssue::BadMoment { field: TicketSaleField::EndsAt },
            TicketSaleIssue::NotHttp { field: TicketSaleField::Url },
            TicketSaleIssue::EndsBeforeStarts,
            TicketSaleIssue::ResultBeforeEnds,
            TicketSaleIssue::UnknownShow { show_id: "sh1".to_string() },
            TicketSaleIssue::NoDates,
        ] {
            assert!(!issue_message(issue).is_empty());
        }
    }

    // ---- 生値の変換 ----

    #[test]
    fn kind_raw_round_trips() {
        for kind in [TicketSaleKind::Lottery, TicketSaleKind::FirstCome, TicketSaleKind::Resale, TicketSaleKind::SameDay] {
            let raw = ticket_sale_kind_raw(kind);
            assert_eq!(ticket_sale_kind_from_raw(&raw), Some(kind));
        }
        assert_eq!(ticket_sale_kind_from_raw("unknown"), None, "知らない値は捏造しない");
    }
}
