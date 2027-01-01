//! ライブの一覧 (本日開催 / 今後の予定 / 開催済み) の規則。純粋ロジック。
//!
//! # 日程のまとまり (レグ)
//!
//! 1 つのライブ (event) の中に、会場ごとに離れた日程が入っていることがある
//! (長野 12/26–27 と幕張 1/23–24 が 1 件、など)。一覧はライブではなく**レグ**を 1 行にする。
//! 分けるのは、公演日が 1 日以上空き、**かつ会場が違う**とき。会場が同じなら空いていても
//! 1 行のまま (週末ごとの公演を細切れにしない)。会場がひとつでも分からないライブ・
//! 日付が年や月だけの公演を含むライブは分けない。
//!
//! # 3 つの区分
//!
//! 「今日」は [`crate::domain::jst_day::live_day_key`] (日本時間の朝 5 時で切り替わる日)。
//!
//! - 本日開催: 今日の公演があるレグ。
//! - 今後の予定: まだ終わっておらず、今日の公演がないレグ (公演のない中日もここ)。
//! - 開催済み: 最終日が今日より前のレグ。
//!
//! どのレグも必ずどれか 1 つに入る。

use chrono::{Datelike, NaiveDate, NaiveDateTime};
use std::collections::{HashMap, HashSet};

use crate::domain::date_display::{range_end, range_with_weekday, row_date, weekday_of, RowDate};
use crate::domain::display_language::{tr, trf};
use crate::domain::event_detail_queries::ONLINE_VENUE_MODE;
use crate::domain::event_grouping::{event_is_upcoming, year_key};
use crate::domain::jst_day::live_day_key;
use crate::domain::show_naming::{day_token, distinguishing_show_name};
use crate::domain::show_page::{seen_kind, SeenKind};
use crate::domain::snapshot::{Snapshot, TicketSaleRow};
use crate::domain::ticket_sales::{
    effective_deadline, is_urgent, lower_bound, month_day, now_naive, parse_sale_moment, sale_groups, stage_of_row,
    ticket_application_from_raw, ticket_application_label, upper_bound, Moment, SaleGroup, TicketApplication,
    TicketSaleStage,
};

// =============================================================================
// レグ
// =============================================================================

/// 会場ごとの日程 1 つ。公演は日付順の添字。
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct EventLeg {
    pub event: u32,
    /// ライブの中で何番目のレグか (0 始まり)。
    pub index: u32,
    pub shows: Vec<u32>,
    /// 分かれたライブだけに付くレグの名前 (`長野公演`、無ければ会場名)。
    pub name: Option<String>,
}

/// レグの区分。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum LiveTab {
    Today,
    Upcoming,
    Past,
}

fn full_date(raw: &str) -> Option<NaiveDate> {
    NaiveDate::parse_from_str(raw, "%Y-%m-%d").ok()
}

/// レグを分けるときに見る会場。分からない公演・配信だけの公演は `None`。
/// `by_id` なら会場の id で比べる (ホール名だけ違う書き方に振り回されない)。
fn leg_venue(snap: &Snapshot, show: u32, by_id: bool) -> Option<&str> {
    let s = &snap.shows[show as usize];
    if s.venue_mode.as_deref() == Some(ONLINE_VENUE_MODE) {
        return None;
    }
    let venue = if by_id { s.venue_id.as_deref() } else { s.venue.as_deref() };
    venue.map(str::trim).filter(|v| !v.is_empty())
}

/// 1 つのライブをレグに分ける。公演の無いライブも、公演 0 件のレグ 1 つとして返す。
pub fn event_legs(snap: &Snapshot, event: u32) -> Vec<EventLeg> {
    let shows = &snap.shows_by_event[event as usize];
    let whole = || vec![EventLeg { event, index: 0, shows: shows.clone(), name: None }];
    let by_id = shows.iter().all(|&s| snap.shows[s as usize].venue_id.is_some());
    let mut keyed: Vec<(NaiveDate, &str)> = Vec::with_capacity(shows.len());
    for &s in shows {
        match (full_date(&snap.shows[s as usize].date), leg_venue(snap, s, by_id)) {
            (Some(date), Some(venue)) => keyed.push((date, venue)),
            _ => return whole(),
        }
    }
    let mut groups: Vec<Vec<u32>> = Vec::new();
    for (i, &s) in shows.iter().enumerate() {
        let splits = i > 0 && {
            let (prev, now) = (keyed[i - 1], keyed[i]);
            (now.0 - prev.0).num_days() >= 2 && now.1 != prev.1
        };
        if i == 0 || splits {
            groups.push(Vec::new());
        }
        groups.last_mut().expect("直前に足した").push(s);
    }
    if groups.len() <= 1 {
        return whole();
    }
    let event_name = &snap.events[event as usize].name;
    let mut names: Vec<Option<String>> = groups.iter().map(|g| common_show_head(snap, event_name, g)).collect();
    // 同じ名前のレグが 2 つ出るなら、見分けにならないので全部を会場名にする。
    let distinct: HashSet<&String> = names.iter().flatten().collect();
    if distinct.len() != groups.len() {
        names = vec![None; groups.len()];
    }
    groups
        .into_iter()
        .zip(names)
        .enumerate()
        .map(|(i, (shows, name))| {
            let name = name.or_else(|| venue_label(snap, &shows));
            EventLeg { event, index: i as u32, shows, name }
        })
        .collect()
}

/// 日・昼夜だけを表す語か (レグの名前には使わない)。
fn is_day_word(word: &str) -> bool {
    day_token(word).is_some() || matches!(word, "昼公演" | "夜公演" | "昼の部" | "夜の部")
}

/// 公演名の共通の頭 (`長野公演 DAY1 昼公演` と `長野公演 DAY2 夜公演` → `長野公演`)。語の単位で比べる。
fn common_show_head(snap: &Snapshot, event_name: &str, shows: &[u32]) -> Option<String> {
    let words = |s: u32| -> Vec<&str> {
        distinguishing_show_name(event_name, &snap.shows[s as usize].name).unwrap_or("").split_whitespace().collect()
    };
    let first = words(*shows.first()?);
    let len = shows[1..]
        .iter()
        .fold(first.len(), |n, &s| first.iter().zip(words(s)).take(n).take_while(|(a, b)| **a == *b).count());
    let head: Vec<&str> = first[..len].iter().copied().take_while(|w| !is_day_word(w)).collect();
    (!head.is_empty()).then(|| head.join(" "))
}

/// 会場の行。レグの中に会場が 2 つ以上あれば `・` で並べる。
pub(crate) fn venue_label(snap: &Snapshot, shows: &[u32]) -> Option<String> {
    let mut names: Vec<&str> = Vec::new();
    for &s in shows {
        if let Some(v) = snap.shows[s as usize].venue.as_deref().map(str::trim).filter(|v| !v.is_empty()) {
            if !names.contains(&v) {
                names.push(v);
            }
        }
    }
    (!names.is_empty()).then(|| names.join(tr("・")))
}

/// 行の会場。レグの名前を会場名にしたときは、題に出ているので繰り返さない。
pub(crate) fn place_label(snap: &Snapshot, leg: &EventLeg, shows: &[u32]) -> Option<String> {
    venue_label(snap, shows).filter(|v| leg.name.as_deref() != Some(v))
}

/// レグの区分。`live_day` は [`live_day_key`]。
///
/// 終わったかどうかの判断は [`event_is_upcoming`] (年別の一覧と同じ規則) に任せる。
pub fn leg_tab(dates: &[&str], live_day: &str) -> LiveTab {
    if dates.contains(&live_day) {
        LiveTab::Today
    } else if event_is_upcoming(dates.first().copied(), dates.last().copied(), live_day) {
        LiveTab::Upcoming
    } else {
        LiveTab::Past
    }
}

pub(crate) fn leg_dates<'a>(snap: &'a Snapshot, leg: &EventLeg) -> Vec<&'a str> {
    leg.shows.iter().map(|&s| snap.shows[s as usize].date.as_str()).collect()
}

/// 公演の短い名 (`DAY1`・`DAY1 昼公演`)。レグの名前と重なる頭は落とす。見分けの無い公演は `None`。
pub(crate) fn show_label(snap: &Snapshot, leg: &EventLeg, show: u32) -> Option<String> {
    let event_name = &snap.events[leg.event as usize].name;
    let name = distinguishing_show_name(event_name, &snap.shows[show as usize].name)?;
    let name = leg.name.as_deref().and_then(|l| name.strip_prefix(l)).unwrap_or(name).trim();
    (!name.is_empty()).then(|| name.to_string())
}

// =============================================================================
// 端末の印
// =============================================================================

/// 参加の印 1 つ (公演)。`text` は `user_marks.text_value`。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct LiveAttendanceMark {
    pub show_id: String,
    pub text: Option<String>,
}

/// 申込の記録 1 つ。`raw` は `user_marks.text_value`。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct LiveApplicationMark {
    pub sale_id: String,
    pub raw: String,
}

/// ライブの一覧が使う端末の印。
#[derive(uniffi::Record, Clone, Debug, Default, PartialEq, Eq)]
pub struct LiveMarks {
    pub attended: Vec<LiveAttendanceMark>,
    /// 視聴済みの公演。
    pub watched: Vec<String>,
    pub applications: Vec<LiveApplicationMark>,
}

/// 引きやすい形にした印。
pub(crate) struct MarkIndex<'a> {
    attended: HashMap<&'a str, &'a str>,
    watched: HashSet<&'a str>,
    applications: HashMap<&'a str, TicketApplication>,
}

impl<'a> MarkIndex<'a> {
    pub fn new(marks: &'a LiveMarks) -> Self {
        Self {
            attended: marks.attended.iter().map(|m| (m.show_id.as_str(), m.text.as_deref().unwrap_or(""))).collect(),
            watched: marks.watched.iter().map(String::as_str).collect(),
            applications: marks
                .applications
                .iter()
                .filter_map(|a| Some((a.sale_id.as_str(), ticket_application_from_raw(Some(&a.raw))?)))
                .collect(),
        }
    }

    /// 参加の印があるか (これからの公演では「参加予定」)。
    pub fn is_attended(&self, show_id: &str) -> bool {
        self.attended.contains_key(show_id)
    }

    pub fn seen(&self, show_id: &str) -> Option<SeenKind> {
        seen_kind(self.attended.get(show_id).copied(), self.watched.contains(show_id))
    }
}

// =============================================================================
// 行
// =============================================================================

/// 行の下の状態の 1 行。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct LiveRowStatus {
    /// `参加予定` / `一般発売2次　26日 23:00まで`。
    pub text: String,
    /// 締切まで 3 日以内 (朱で出す)。
    pub is_urgent: bool,
}

/// 一覧の 1 行 (レグ 1 つ)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct LiveListRow {
    /// 画面の行の id (`<event_id>#<レグの番号>`)。
    pub id: String,
    pub event_id: String,
    pub show_ids: Vec<String>,
    /// 分かれたライブだけ。題は「ライブ名 + これ」。
    pub leg_name: Option<String>,
    pub date: RowDate,
    /// 期間を曜日つきで 1 本に (`2026-12-26 (土) 〜 2026-12-27 (日)`)。バナーのカードの題の下。
    pub period: Option<String>,
    pub venue: Option<String>,
    /// 今後の予定だけ。
    pub status: Option<LiveRowStatus>,
    /// 見た公演 (`DAY1・2`、公演が 1 つのレグは `見た`)。開催済みだけ。
    pub seen: Option<String>,
    /// 見た公演のますの下 (`4/25〜26　DAY1`)。
    pub seen_caption: String,
}

/// 年の見出し 1 つと、その行。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct LiveYearGroup {
    /// `2026` / `日程未定`。
    pub year: String,
    pub rows: Vec<LiveListRow>,
}

/// 次の参加予定 (紙のチケット 1 枚)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct NextPlannedShow {
    pub event_id: String,
    pub show_id: String,
    pub leg_name: Option<String>,
    /// `3月22日（月） 13:00`。
    pub date_line: String,
    pub venue: Option<String>,
    /// あと何日。日付が決まっていなければ `None`。
    pub days_left: Option<u32>,
}

/// 日程が決まっていない行の見出し。
const UNKNOWN_YEAR: &str = "日程未定";

/// 年の見出しごとに束ねる。`newest_first` は開催済み。「日程未定」は常に末尾。
fn year_groups(mut rows: Vec<(Option<String>, LiveListRow)>, newest_first: bool) -> Vec<LiveYearGroup> {
    rows.sort_by(|(a, _), (b, _)| match (a, b) {
        (None, None) => std::cmp::Ordering::Equal,
        (None, _) => std::cmp::Ordering::Greater,
        (_, None) => std::cmp::Ordering::Less,
        (Some(a), Some(b)) => if newest_first { b.cmp(a) } else { a.cmp(b) },
    });
    let mut groups: Vec<LiveYearGroup> = Vec::new();
    for (date, row) in rows {
        let year = year_key(date.as_deref()).unwrap_or_else(|| tr(UNKNOWN_YEAR).to_string());
        match groups.last_mut() {
            Some(g) if g.year == year => g.rows.push(row),
            _ => groups.push(LiveYearGroup { year, rows: vec![row] }),
        }
    }
    groups
}

/// 見た公演の短い書き方。DAY の番号がそろっていれば `DAY1・2` に畳む。
pub(crate) fn seen_label(snap: &Snapshot, leg: &EventLeg, seen: &[u32]) -> Option<String> {
    if seen.is_empty() {
        return None;
    }
    if leg.shows.len() == 1 {
        return Some(tr("見た").to_string());
    }
    let labels: Vec<Option<String>> = seen.iter().map(|&s| show_label(snap, leg, s)).collect();
    if labels.iter().all(Option::is_none) {
        return Some(tr("見た").to_string());
    }
    // 公演名がちょうど DAY の番号だけのときに畳む (昼夜などの違いを落とさない)。
    let numbers: Option<Vec<String>> = labels
        .iter()
        .map(|l| {
            let l = l.as_deref()?;
            let token = day_token(l)?;
            (l.replace(' ', "").to_ascii_uppercase() == token).then(|| token["DAY".len()..].to_string())
        })
        .collect();
    Some(match numbers {
        Some(n) => format!("DAY{}", n.join(tr("・"))),
        None => seen
            .iter()
            .zip(labels)
            .map(|(&s, l)| l.unwrap_or_else(|| row_date(Some(&snap.shows[s as usize].date), None).main))
            .collect::<Vec<_>>()
            .join(tr("・")),
    })
}

fn list_row(snap: &Snapshot, leg: &EventLeg, tab: LiveTab, marks: &MarkIndex, now: i64, live_day: &str) -> (Option<String>, LiveListRow) {
    let dates = leg_dates(snap, leg);
    // 今後の予定では、公演のない中日に「次の公演日」を出す。
    let shown_first = match tab {
        LiveTab::Upcoming => dates.iter().copied().find(|d| event_is_upcoming(Some(d), None, live_day)),
        _ => None,
    }
    .or(dates.first().copied());
    let last = dates.last().copied();
    let date = row_date(shown_first, last);
    let event = &snap.events[leg.event as usize];
    let seen: Vec<u32> =
        leg.shows.iter().copied().filter(|&s| marks.seen(&snap.shows[s as usize].id).is_some()).collect();
    let seen = if tab == LiveTab::Past { seen_label(snap, leg, &seen) } else { None };
    let day = if range_end(shown_first, last).is_some() { format!("{}{}", date.main, date.sub) } else { date.main.clone() };
    let caption = match seen.as_deref() {
        Some(label) if label != tr("見た") => format!("{day}\u{3000}{label}"),
        _ => day,
    };
    let row = LiveListRow {
        id: format!("{}#{}", event.id, leg.index),
        event_id: event.id.clone(),
        show_ids: leg.shows.iter().map(|&s| snap.shows[s as usize].id.clone()).collect(),
        leg_name: leg.name.clone(),
        date,
        period: range_with_weekday(dates.first().copied(), last),
        venue: place_label(snap, leg, &leg.shows),
        status: if tab == LiveTab::Upcoming { event_row_status(snap, leg, marks, now, live_day) } else { None },
        seen,
        seen_caption: caption,
    };
    (shown_first.filter(|d| d.chars().count() >= 4).map(str::to_string), row)
}

/// 3 つのタブに分けた一覧。本日開催の中身は [`crate::domain::today_live_board`]。
pub(crate) struct SplitLegs {
    pub today: Vec<EventLeg>,
    pub upcoming: Vec<EventLeg>,
    pub past: Vec<EventLeg>,
}

/// ライブの並び (`event_ids`) をレグに分け、区分ごとに集める。知らない id は飛ばす。
pub(crate) fn split_legs(snap: &Snapshot, event_ids: &[String], live_day: &str) -> SplitLegs {
    let mut out = SplitLegs { today: vec![], upcoming: vec![], past: vec![] };
    for id in event_ids {
        let Some(&event) = snap.event_index_by_id.get(id) else { continue };
        for leg in event_legs(snap, event) {
            match leg_tab(&leg_dates(snap, &leg), live_day) {
                LiveTab::Today => out.today.push(leg),
                LiveTab::Upcoming => out.upcoming.push(leg),
                LiveTab::Past => out.past.push(leg),
            }
        }
    }
    out
}

pub(crate) fn upcoming_groups(snap: &Snapshot, legs: &[EventLeg], marks: &MarkIndex, now: i64) -> Vec<LiveYearGroup> {
    let live_day = live_day_key(now);
    year_groups(legs.iter().map(|l| list_row(snap, l, LiveTab::Upcoming, marks, now, &live_day)).collect(), false)
}

pub(crate) fn past_groups(snap: &Snapshot, legs: &[EventLeg], marks: &MarkIndex, now: i64) -> Vec<LiveYearGroup> {
    let live_day = live_day_key(now);
    year_groups(legs.iter().map(|l| list_row(snap, l, LiveTab::Past, marks, now, &live_day)).collect(), true)
}

/// 参加予定のうち、いちばん近い公演。
pub(crate) fn next_planned(snap: &Snapshot, legs: &[EventLeg], marks: &MarkIndex, now: i64) -> Option<NextPlannedShow> {
    let live_day = live_day_key(now);
    let (leg, show) = legs
        .iter()
        .flat_map(|l| l.shows.iter().map(move |&s| (l, s)))
        .filter(|&(_, s)| {
            let show = &snap.shows[s as usize];
            event_is_upcoming(Some(&show.date), None, &live_day) && marks.is_attended(&show.id)
        })
        .min_by_key(|&(_, s)| {
            let show = &snap.shows[s as usize];
            // 年や月だけの公演は、その期間の終わりにあるものとして後ろへ送る。
            (format!("{:~<10}", show.date), show.start_time.clone().unwrap_or_default(), show.sort_order)
        })?;
    let s = &snap.shows[show as usize];
    let days_left = full_date(&s.date)
        .zip(full_date(&live_day))
        .and_then(|(d, t)| u32::try_from((d - t).num_days()).ok());
    Some(NextPlannedShow {
        event_id: snap.events[leg.event as usize].id.clone(),
        show_id: s.id.clone(),
        leg_name: leg.name.clone(),
        date_line: show_date_line(&s.date, s.start_time.as_deref()),
        venue: s.venue.clone().filter(|v| !v.trim().is_empty()),
        days_left,
    })
}

/// `3月22日（月）`。読めない日付は行の日付欄と同じ書き方。
pub(crate) fn long_day(date: &str) -> String {
    match full_date(date) {
        Some(d) => trf("{md}（{w}）", &[("md", &month_day(d)), ("w", &weekday_of(d))]),
        None => row_date(Some(date), None).main,
    }
}

fn show_date_line(date: &str, start: Option<&str>) -> String {
    match start.map(str::trim).filter(|t| !t.is_empty()) {
        Some(t) => format!("{} {t}", long_day(date)),
        None => long_day(date),
    }
}

// =============================================================================
// 状態の 1 行
// =============================================================================

/// 配信の受付か (名前で見る。受付の表に形態の列は無い)。
pub(crate) fn is_stream_sale(name: &str) -> bool {
    name.contains("配信") || name.contains(tr("配信")) || name.contains("視聴チケット")
}

/// 受付がこのレグのものか (`show_ids` が空なら全部のレグ)。
pub(crate) fn sale_in_leg(snap: &Snapshot, leg: &EventLeg, row: &TicketSaleRow) -> bool {
    row.show_ids.is_empty() || leg.shows.iter().any(|&s| row.show_ids.contains(&snap.shows[s as usize].id))
}

/// 受付の名前から、行の題と重なる公演名の括弧 (`一般発売2次(長野公演)`) を落とす。
pub(crate) fn sale_name_in_leg(name: &str) -> &str {
    let trimmed = name.trim();
    let Some(body) = trimmed.strip_suffix([')', '）']) else { return trimmed };
    let Some(open) = body.rfind(['(', '（']) else { return trimmed };
    let inner = body[open..].trim_start_matches(['(', '（']);
    if (inner.ends_with("公演") || inner.ends_with(tr("公演"))) && !body[..open].trim().is_empty() { body[..open].trim_end() } else { trimmed }
}

/// `今日 12:00` / `明日 23:59` / `26日 23:00` / `1月3日`。時刻は 3 日以内のときだけ添える。
fn near_moment(m: Moment, today: NaiveDate) -> String {
    let days = (m.0 - today).num_days();
    let day = match days {
        0 => tr("今日").to_string(),
        1 => tr("明日").to_string(),
        // 英語の訳は数だけで、1 つで置くと日付に読めないので、同じ月でも月から書く。
        _ if (m.0.year(), m.0.month()) == (today.year(), today.month()) && tr("{d}日") != "{d}" => {
            trf("{d}日", &[("d", &m.0.day())])
        }
        _ => month_day(m.0),
    };
    match m.1 {
        Some((h, mi)) if is_urgent(m.0, today) => format!("{day} {h:02}:{mi:02}"),
        _ => day,
    }
}

/// 今後の予定の行に出す状態の 1 行。
///
/// 優先順は 参加予定 → 申込済み → 締切のいちばん近い受付 → これから始まるいちばん近い受付。
/// 配信チケットは、ほかの受付が無いときだけ出す。
pub(crate) fn event_row_status(snap: &Snapshot, leg: &EventLeg, marks: &MarkIndex, now: i64, live_day: &str) -> Option<LiveRowStatus> {
    let calm = |text: String| Some(LiveRowStatus { text, is_urgent: false });
    let planned = leg.shows.iter().any(|&s| {
        let show = &snap.shows[s as usize];
        event_is_upcoming(Some(&show.date), None, live_day) && marks.is_attended(&show.id)
    });
    if planned {
        return calm(tr("参加予定").to_string());
    }

    let groups: Vec<SaleGroup> = sale_groups(snap, leg.event)
        .into_iter()
        .filter(|g| sale_in_leg(snap, leg, &snap.ticket_sales[g.members[0] as usize]))
        .collect();
    // 当選・購入済みを先に、落選は「申し込んだ」とは出さない。
    let applied = groups
        .iter()
        .flat_map(|g| &g.members)
        .filter_map(|&m| {
            let row = &snap.ticket_sales[m as usize];
            let a = *marks.applications.get(row.id.as_str())?;
            (a != TicketApplication::Lost).then_some((a != TicketApplication::Won, row, a))
        })
        .min_by_key(|(not_won, row, _)| (*not_won, row.id.clone()));
    if let Some((_, row, a)) = applied {
        return calm(ticket_application_label(row.kind, a));
    }

    let today = now_naive(now).date();
    let mut open: Vec<(NaiveDateTime, Moment, &SaleGroup)> = Vec::new();
    let mut coming: Vec<(NaiveDateTime, Moment, &SaleGroup)> = Vec::new();
    for g in &groups {
        let row = &snap.ticket_sales[g.members[0] as usize];
        match stage_of_row(snap, row, now) {
            TicketSaleStage::Open => {
                if let Some(m) = effective_deadline(snap, leg.event, &row.show_ids, row.ends_at.as_deref()) {
                    open.push((upper_bound(m), m, g));
                }
            }
            TicketSaleStage::Upcoming => {
                if let Some(m) = row.starts_at.as_deref().and_then(parse_sale_moment) {
                    coming.push((lower_bound(m), m, g));
                }
            }
            TicketSaleStage::AwaitingResult | TicketSaleStage::Ended => {}
        }
    }
    let nearest = |list: &[(NaiveDateTime, Moment, &SaleGroup)], stream: bool| {
        list.iter()
            .filter(|(_, _, g)| is_stream_sale(&g.name_label) == stream)
            .min_by(|a, b| (a.0, &a.2.name_label).cmp(&(b.0, &b.2.name_label)))
            .map(|(_, m, g)| (*m, g.name_label.clone()))
    };
    for stream in [false, true] {
        let name = |label: &str| if stream { tr("配信チケット").to_string() } else { sale_name_in_leg(label).to_string() };
        if let Some((m, label)) = nearest(&open, stream) {
            return Some(LiveRowStatus {
                text: format!("{}\u{3000}{}", name(&label), trf("{at}まで", &[("at", &near_moment(m, today))])),
                is_urgent: is_urgent(m.0, today),
            });
        }
        if let Some((m, label)) = nearest(&coming, stream) {
            return calm(format!("{}\u{3000}{}", name(&label), trf("{at}から", &[("at", &near_moment(m, today))])));
        }
    }
    None
}

/// 受付の副題に足す公演日 (`公演は12月26日・27日`)。5 日以上あれば始めと終わりだけ。
pub fn sale_show_days_label(snap: &Snapshot, event_id: &str, show_ids: &[String]) -> Option<String> {
    let event = *snap.event_index_by_id.get(event_id)?;
    let mut days: Vec<NaiveDate> = snap.shows_by_event[event as usize]
        .iter()
        .map(|&s| &snap.shows[s as usize])
        .filter(|s| show_ids.is_empty() || show_ids.contains(&s.id))
        .filter_map(|s| full_date(&s.date))
        .collect();
    days.dedup();
    let first = *days.first()?;
    let mut month = (first.year(), first.month());
    let mut text = month_day(first);
    let day = |d: NaiveDate, month: (i32, u32)| {
        if (d.year(), d.month()) == month { trf("{d}日", &[("d", &d.day())]) } else { month_day(d) }
    };
    if days.len() > 4 {
        text = trf("{from}〜{to}", &[("from", &text), ("to", &day(*days.last()?, month))]);
        return Some(trf("公演は{days}", &[("days", &text)]));
    }
    for &d in &days[1..] {
        text.push_str(tr("・"));
        text.push_str(&day(d, month));
        month = (d.year(), d.month());
    }
    Some(trf("公演は{days}", &[("days", &text)]))
}

/// 検索の語に当たったライブを探しに来たとき、最初に開くタブ。いちばん多く当たったタブ
/// (同じ数なら 本日開催 → 今後の予定 → 開催済み)。
pub fn landing_tab(today: u32, upcoming: u32, past: u32) -> LiveTab {
    let most = today.max(upcoming).max(past);
    if today > 0 && today == most {
        LiveTab::Today
    } else if upcoming == most {
        LiveTab::Upcoming
    } else {
        LiveTab::Past
    }
}

#[cfg(test)]
pub(crate) mod fixture {
    //! レグと本日開催のテストで使う小さなデータ。
    use crate::domain::snapshot::{Event, SetlistItem, Show, Snapshot, Song, TicketSaleRow};
    use crate::domain::snapshot_build::{build, RawTables};
    use crate::domain::ticket_sales::TicketSaleKind;

    /// JST の日時 → epoch 秒。
    pub fn at(s: &str) -> i64 {
        chrono::NaiveDateTime::parse_from_str(s, "%Y-%m-%d %H:%M").unwrap().and_utc().timestamp() - 9 * 3600
    }

    pub fn event(id: &str, name: &str) -> Event {
        Event {
            id: id.into(), brand_id: None, name: name.into(), name_kana: None, event_type: "live".into(),
            is_streaming: false, is_solo: true, kind: "live".into(), ticket_url: None, joint_brand_ids: None,
            has_streaming: None, has_live_viewing: None,
        }
    }

    /// `venue` が空なら会場なし、`start` が空なら開演時刻なし。
    pub fn show(id: &str, event: u32, name: &str, date: &str, start: &str, venue: &str) -> Show {
        let some = |v: &str| (!v.is_empty()).then(|| v.to_string());
        Show {
            id: id.into(), event, name: name.into(), date: date.into(), venue: some(venue), venue_city: None,
            start_time: some(start), sort_order: 0, performer_type: None, venue_id: some(venue), hall: None,
            stream_platform: None, venue_mode: None, has_streaming: None, has_live_viewing: None,
        }
    }

    pub fn sale(id: &str, name: &str, starts: &str, ends: &str, show_ids: &[&str]) -> TicketSaleRow {
        TicketSaleRow {
            id: id.into(), event: 0, show_ids: show_ids.iter().map(|s| s.to_string()).collect(),
            kind: TicketSaleKind::FirstCome, name: name.into(), starts_at: Some(starts.into()),
            ends_at: Some(ends.into()), result_at: None, url: None, note: None, source_url: String::new(), sort_order: 0,
        }
    }

    /// `setlists` は (公演の添字, 曲の id の並び)。
    pub fn snapshot(events: Vec<Event>, shows: Vec<Show>, setlists: &[(u32, &[&str])], sales: Vec<TicketSaleRow>) -> Snapshot {
        let mut songs: Vec<Song> = Vec::new();
        let mut items: Vec<SetlistItem> = Vec::new();
        for (show, ids) in setlists {
            for (n, id) in ids.iter().enumerate() {
                let song = songs.iter().position(|s| s.id == *id).unwrap_or_else(|| {
                    songs.push(Song { id: id.to_string(), title: id.to_string(), ..blank_song() });
                    songs.len() - 1
                });
                items.push(SetlistItem {
                    id: format!("i{show}_{n}"), show: *show, song: song as u32, position: n as i64 + 1, section: None,
                    notes: None, unit_name: None, kind: None,
                });
            }
        }
        build(RawTables {
            songs, idols: vec![], events, units: vec![], brands: vec![], creators: vec![], venues: vec![], staff: vec![],
            anniversaries: vec![], meta: Default::default(), shows, setlist_items: items, venue_names: vec![],
            venue_halls: vec![], idol_voice_actors: vec![], event_releases: vec![], costumes: vec![],
            costume_wears: vec![], ticket_sales: sales, show_archives: vec![], song_streams: vec![], idol_facets: vec![],
            idol_hairstyles: vec![], song_artists: vec![], setlist_performers: vec![], show_cast: vec![],
            show_cast_performers: vec![], unit_members: vec![], unit_member_colors: vec![], idol_brands: vec![],
            song_facets: vec![],
        })
    }

    fn blank_song() -> Song {
        Song {
            id: String::new(), title: String::new(), is_collab: false, has_kamisabi_card: false,
            title_kana: None, brand_id: None, song_type: None, release_date: None, duration_sec: None, composer: None, lyricist: None, arranger: None, cd_series: None, cd_title: None, artwork_url: None, preview_url: None, apple_music_id: None, apple_music_album_id: None, isrc: None, lyrics_url: None, parent_song_id: None, singer_label: None, unit_name: None, unit_id: None, unit_version_id: None, series_group: None, jasrac_code: None, joint_brand_ids: None, note: None, streaming_date: None, cd_release_date: None, first_appearance_note: None, bpm: None,
        }
    }
}

#[cfg(test)]
mod tests {
    use super::fixture::*;
    use super::*;

    const NAGANO: &str = "ホクト文化ホール";
    const MAKUHARI: &str = "幕張メッセ";

    /// F＠NTASTIC の形: 長野 12/26–27 と幕張 1/23–24 が 1 件のライブ。
    fn fantastic(sales: Vec<TicketSaleRow>) -> Snapshot {
        snapshot(
            vec![event("ev", "F＠NTASTIC BATTLE FES")],
            vec![
                show("n1", 0, "長野公演 DAY1", "2026-12-26", "17:00", NAGANO),
                show("n2", 0, "長野公演 DAY2", "2026-12-27", "17:00", NAGANO),
                show("m1", 0, "幕張公演 DAY1", "2027-01-23", "17:00", MAKUHARI),
                show("m2", 0, "幕張公演 DAY2", "2027-01-24", "17:00", MAKUHARI),
            ],
            &[],
            sales,
        )
    }

    fn names(snap: &Snapshot) -> Vec<Option<String>> {
        event_legs(snap, 0).into_iter().map(|l| l.name).collect()
    }

    fn tabs(snap: &Snapshot, now: &str) -> Vec<LiveTab> {
        let day = live_day_key(at(now));
        event_legs(snap, 0).iter().map(|l| leg_tab(&leg_dates(snap, l), &day)).collect()
    }

    fn status(snap: &Snapshot, leg: usize, marks: &LiveMarks, now: &str) -> Option<(String, bool)> {
        let legs = event_legs(snap, 0);
        event_row_status(snap, &legs[leg], &MarkIndex::new(marks), at(now), &live_day_key(at(now))).map(|s| (s.text, s.is_urgent))
    }

    #[test]
    fn 会場も日も離れていればレグに分ける() {
        assert_eq!(names(&fantastic(vec![])), vec![Some("長野公演".into()), Some("幕張公演".into())]);
    }

    #[test]
    fn 公演名に共通の頭がなければ会場名を使う() {
        let snap = snapshot(
            vec![event("ev", "3rdLIVE & MEETING")],
            vec![
                show("a", 0, "PRODUCER MEETING in NAGOYA", "2027-01-30", "", "愛知県芸術劇場"),
                show("b", 0, "3rdLIVE in NAGOYA", "2027-01-31", "", "愛知県芸術劇場"),
                show("c", 0, "3rdLIVE in TOKYO Day1", "2027-03-21", "", "日本工学院アリーナ"),
            ],
            &[],
            vec![],
        );
        assert_eq!(names(&snap), vec![Some("愛知県芸術劇場".into()), Some("日本工学院アリーナ".into())]);
        // 題に出した会場名は、会場の行で繰り返さない。
        let legs = event_legs(&snap, 0);
        assert_eq!(place_label(&snap, &legs[0], &legs[0].shows), None);
    }

    /// 会場が同じなら、週をまたいでも 1 行。続いた日なら会場が違っても 1 行。
    #[test]
    fn 会場か日のどちらかがつながっていれば分けない() {
        let of = |rows: [(&str, &str); 2]| {
            let shows = rows.iter().enumerate().map(|(i, (d, v))| show(&format!("s{i}"), 0, "公演", d, "", v)).collect();
            event_legs(&snapshot(vec![event("ev", "E")], shows, &[], vec![]), 0).len()
        };
        assert_eq!(of([("2026-05-02", "A"), ("2026-05-09", "A")]), 1);
        assert_eq!(of([("2026-05-02", "A"), ("2026-05-03", "B")]), 1);
        assert_eq!(of([("2026-05-02", "A"), ("2026-05-04", "B")]), 2);
        // 会場が分からない公演・年や月だけの日付があるライブは分けない。
        assert_eq!(of([("2026-05-02", "A"), ("2026-05-09", "")]), 1);
        assert_eq!(of([("2026-05-02", "A"), ("2026-07", "B")]), 1);
    }

    #[test]
    fn 配信だけの公演は会場の違いに数えない() {
        let mut shows = vec![
            show("a", 0, "夜公演", "2025-03-14", "", "オンライン配信"),
            show("b", 0, "昼公演", "2025-03-16", "", "リアルタイム配信"),
        ];
        for s in &mut shows {
            s.venue_mode = Some(ONLINE_VENUE_MODE.into());
        }
        assert_eq!(event_legs(&snapshot(vec![event("ev", "E")], shows, &[], vec![]), 0).len(), 1);
    }

    #[test]
    fn 区分はレグの最終日と朝5時で決まる() {
        use LiveTab::*;
        let snap = fantastic(vec![]);
        assert_eq!(tabs(&snap, "2026-12-26 04:59"), vec![Upcoming, Upcoming]);
        assert_eq!(tabs(&snap, "2026-12-26 23:00"), vec![Today, Upcoming]);
        assert_eq!(tabs(&snap, "2026-12-27 00:30"), vec![Today, Upcoming]);
        // DAY2 の当日は開催済みへ移らない。
        assert_eq!(tabs(&snap, "2026-12-27 12:00"), vec![Today, Upcoming]);
        assert_eq!(tabs(&snap, "2026-12-28 04:59"), vec![Today, Upcoming]);
        // 長野だけが開催済みへ移り、幕張は今後に残る。
        assert_eq!(tabs(&snap, "2026-12-28 05:00"), vec![Past, Upcoming]);
        assert_eq!(tabs(&snap, "2027-01-25 05:00"), vec![Past, Past]);
    }

    /// 公演のない中日は今後の予定。日付欄には次の公演日を出す。
    #[test]
    fn 公演のない中日は次の公演日を出す() {
        let snap = snapshot(
            vec![event("ev", "E")],
            vec![show("a", 0, "DAY1", "2026-05-02", "", "A"), show("b", 0, "DAY2", "2026-05-09", "", "A")],
            &[],
            vec![],
        );
        assert_eq!(tabs(&snap, "2026-05-05 12:00"), vec![LiveTab::Upcoming]);
        let groups = upcoming_groups(&snap, &event_legs(&snap, 0), &MarkIndex::new(&LiveMarks::default()), at("2026-05-05 12:00"));
        assert_eq!((groups[0].rows[0].date.main.as_str(), groups[0].rows[0].date.sub.as_str()), ("5/9", "土"));
    }

    #[test]
    fn 年だけの日付と日付のない公演は今後に残る() {
        assert_eq!(leg_tab(&["2026"], "2026-12-27"), LiveTab::Upcoming);
        assert_eq!(leg_tab(&["2025"], "2026-12-27"), LiveTab::Past);
        assert_eq!(leg_tab(&[], "2026-12-27"), LiveTab::Upcoming);
        let snap = snapshot(vec![event("ev", "E")], vec![], &[], vec![]);
        let groups = upcoming_groups(&snap, &event_legs(&snap, 0), &MarkIndex::new(&LiveMarks::default()), at("2026-12-27 12:00"));
        assert_eq!(groups[0].year, "日程未定");
    }

    #[test]
    fn 見た公演はdayの番号だけなら畳む() {
        let snap = fantastic(vec![]);
        let legs = event_legs(&snap, 0);
        assert_eq!(seen_label(&snap, &legs[0], &[0, 1]).as_deref(), Some("DAY1・2"));
        assert_eq!(seen_label(&snap, &legs[0], &[1]).as_deref(), Some("DAY2"));
        assert_eq!(seen_label(&snap, &legs[0], &[]), None);
        // 昼夜の違いは落とさない。
        let two = snapshot(
            vec![event("ev", "E")],
            vec![show("a", 0, "DAY1 昼公演", "2026-05-02", "", "A"), show("b", 0, "DAY1 夜公演", "2026-05-02", "", "A")],
            &[],
            vec![],
        );
        assert_eq!(seen_label(&two, &event_legs(&two, 0)[0], &[0, 1]).as_deref(), Some("DAY1 昼公演・DAY1 夜公演"));
        let one = snapshot(vec![event("ev", "E")], vec![show("a", 0, "E", "2026-05-02", "", "A")], &[], vec![]);
        assert_eq!(seen_label(&one, &event_legs(&one, 0)[0], &[0]).as_deref(), Some("見た"));
    }

    #[test]
    fn 状態の1行は参加予定から順に選ぶ() {
        let snap = fantastic(vec![
            sale("s1", "一般発売2次(長野公演)", "2026-12-22 18:00", "2026-12-26 23:00", &["n2"]),
            sale("s2", "一般発売(幕張公演)", "2026-12-24 12:00", "2027-01-16 23:59", &["m1", "m2"]),
            sale("s3", "配信チケット(長野公演)", "2026-11-25 12:00", "2026-12-25 18:00", &["n1", "n2"]),
        ]);
        let none = LiveMarks::default();
        let now = "2026-12-24 09:00";
        // 配信の締切のほうが近くても、会場の受付を先に出す。3 日以内は朱。
        assert_eq!(status(&snap, 0, &none, now), Some(("一般発売2次\u{3000}26日 23:00まで".into(), true)));
        // ほかのレグの受付は混ざらない。始まる前は「から」。
        assert_eq!(status(&snap, 1, &none, now), Some(("一般発売\u{3000}今日 12:00から".into(), false)));
        assert_eq!(status(&snap, 1, &none, "2026-12-24 13:00"), Some(("一般発売\u{3000}1月16日まで".into(), false)));

        let mut marks = LiveMarks {
            applications: vec![LiveApplicationMark { sale_id: "s1".into(), raw: "applied".into() }],
            ..Default::default()
        };
        assert_eq!(status(&snap, 0, &marks, now), Some(("購入済み".into(), false)));
        // 落選は申し込んだことにしない。
        marks.applications[0].raw = "lost".into();
        assert!(status(&snap, 0, &marks, now).unwrap().0.starts_with("一般発売2次"));
        marks.attended.push(LiveAttendanceMark { show_id: "n1".into(), text: Some("live".into()) });
        assert_eq!(status(&snap, 0, &marks, now), Some(("参加予定".into(), false)));
        // 終わった DAY1 の印だけでは「参加予定」にしない。
        assert!(status(&snap, 0, &marks, "2026-12-27 12:00").is_none_or(|s| s.0 != "参加予定"));
    }

    #[test]
    fn 配信だけのときは配信チケットと書く() {
        let snap = fantastic(vec![sale("s", "配信チケット (Z-aN)", "2026-12-01 12:00", "2027-01-20 18:00", &[])]);
        assert_eq!(status(&snap, 0, &LiveMarks::default(), "2026-12-24 09:00").unwrap().0, "配信チケット\u{3000}1月20日まで");
    }

    #[test]
    fn 受付の公演日() {
        let snap = fantastic(vec![]);
        let of = |ids: &[&str]| {
            sale_show_days_label(&snap, "ev", &ids.iter().map(|s| s.to_string()).collect::<Vec<_>>()).unwrap()
        };
        assert_eq!(of(&["n1", "n2"]), "公演は12月26日・27日");
        assert_eq!(of(&["m2"]), "公演は1月24日");
        assert_eq!(of(&[]), "公演は12月26日・27日・1月23日・24日");
    }

    #[test]
    fn 次の参加予定はいちばん近い公演() {
        let snap = fantastic(vec![]);
        let marks = LiveMarks {
            attended: ["m1", "m2", "n1"].map(|id| LiveAttendanceMark { show_id: id.into(), text: None }).to_vec(),
            ..Default::default()
        };
        let next = next_planned(&snap, &event_legs(&snap, 0), &MarkIndex::new(&marks), at("2026-12-28 12:00")).unwrap();
        assert_eq!((next.show_id.as_str(), next.leg_name.as_deref(), next.days_left), ("m1", Some("幕張公演"), Some(26)));
        assert_eq!(next.date_line, "1月23日（土） 17:00");
    }

    #[test]
    fn 検索の着地はいちばん多いタブ() {
        assert_eq!(landing_tab(1, 1, 0), LiveTab::Today);
        assert_eq!(landing_tab(0, 1, 1), LiveTab::Upcoming);
        assert_eq!(landing_tab(1, 0, 5), LiveTab::Past);
        assert_eq!(landing_tab(0, 0, 0), LiveTab::Upcoming);
    }

    /// 実データ: どのレグもちょうど 1 つのタブに入り、公演は抜けも重複もしない。
    #[test]
    fn 実データのレグは公演を重複も抜けもなく分ける() {
        let snap = crate::test_support::bundle_snapshot();
        let mut split = 0;
        for event in 0..snap.events.len() as u32 {
            let legs = event_legs(snap, event);
            let joined: Vec<u32> = legs.iter().flat_map(|l| l.shows.clone()).collect();
            assert_eq!(joined, snap.shows_by_event[event as usize]);
            if legs.len() > 1 {
                split += 1;
                let distinct: HashSet<_> = legs.iter().map(|l| l.name.clone()).collect();
                assert!(distinct.len() == legs.len() && !distinct.contains(&None), "レグの名前で見分けられる: {:?}", distinct);
            }
        }
        assert!((1..20).contains(&split), "分かれるライブは少数のはず: {split}");
    }
}
