//! スケジュールの月表示: 月のますの印と、その下の「これからの予定」。純粋ロジック。
//!
//! - 予定は日ごとに並べ、予定の無い日は作らない。1 日の中は 公演 → 当落発表 → 締切 → 受付開始 →
//!   アーカイブの終わり → リリース → 記念日 → 誕生日 (マイ予定は端末のカレンダーなので、画面側が最後に足す)。
//! - 同じライブの昼と夜は 1 行、誕生日は 1 日 1 行にまとめる。同じライブの受付は、同じ時刻と種類なら 1 行。
//! - 当落発表は、申込の記録がある受付だけ。記録を 1 件も付けていない人には全部出す。
//! - ますの印: 公演はブランドの色の線 (連日はつなげる、2 本まで)。締切は文字。どちらも無い日の予定は点 1 つ。
//!   受付開始はますに出さない (締切と見分けが付かず、数も多い)。

use std::collections::{BTreeMap, HashSet};

use chrono::{Days, NaiveDate};

use crate::domain::calendar_queries::{calendar_entries, CalendarEntryRecord};
use crate::domain::display_language::{tr, trf};
use crate::domain::jst_day::jst_today;
use crate::domain::live_list::{long_day, venue_label, LiveApplicationMark};
use crate::domain::show_naming::distinguishing_show_name;
use crate::domain::snapshot::Snapshot;
use crate::domain::song_live_board::SongLiveShow;
use crate::domain::ticket_sales::{
    group_name_label, is_urgent, parse_sale_moment, sale_groups, ticket_application_from_raw, ticket_application_label,
};

/// 何を出すか (絞り込みのシート) と、どこからどこまで (日本の日付、両端を含む)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct CalendarAgendaQuery {
    pub start_day: String,
    pub end_day: String,
    pub shows: bool,
    pub releases: bool,
    pub birthdays: bool,
    pub staff_birthdays: bool,
    pub anniversaries: bool,
    pub tickets: bool,
    /// 端末の申込の記録。
    pub applications: Vec<LiveApplicationMark>,
}

#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub enum AgendaTicketKind {
    /// 当落発表。
    Result,
    /// 申込の締切。
    Deadline,
    /// 受付開始。
    Opening,
    /// 配信のアーカイブを見られる最後の日。
    ArchiveEnd,
}

/// 予定の 1 行。曲・アイドル・スタッフ・記念日は id で返し、画面側が引く。
#[derive(uniffi::Enum, Clone, Debug, PartialEq, Eq)]
pub enum CalendarAgendaRow {
    /// 同じライブのその日の公演 (昼と夜は 1 行)。
    Show {
        event_id: String,
        event_name: String,
        /// 題に続ける公演名 (`長野公演 DAY1`)。
        name: Option<String>,
        /// 会場と開演時刻。1 つが 1 行 (`昼公演 12:00　夜公演 17:00`)。
        lines: Vec<String>,
        shows: Vec<SongLiveShow>,
        brand_color: Option<String>,
        /// 合同のライブ (1 つのブランドの色で表せない)。
        is_joint: bool,
    },
    Ticket {
        event_id: String,
        event_name: String,
        kind: AgendaTicketKind,
        /// `2次先行　申込済み`。アーカイブは対象の公演 (`DAY1・DAY2`)。無ければ空。
        detail: String,
        /// 行の右 (`23:59 締切`)。
        due: String,
        is_urgent: bool,
    },
    Release {
        song_ids: Vec<String>,
    },
    Anniversary {
        anniversary_id: String,
    },
    /// その日の誕生日をまとめた 1 行。
    Birthdays {
        idol_ids: Vec<String>,
        staff_ids: Vec<String>,
    },
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct CalendarAgendaDay {
    /// `YYYY-MM-DD`。
    pub date: String,
    pub rows: Vec<CalendarAgendaRow>,
}

/// ますの公演の線 1 本。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct CalendarMarkLine {
    pub brand_color: Option<String>,
    pub is_joint: bool,
    /// 前の日・次の日にも同じライブの公演がある (線をつなげる)。
    pub joins_previous: bool,
    pub joins_next: bool,
}

/// 月のます 1 つの印。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct CalendarDayMark {
    pub date: String,
    /// 上から 2 本まで。続いているライブは前の日と同じ段に置くので、上の段だけ空くことがある。
    pub lines: Vec<Option<CalendarMarkLine>>,
    pub has_deadline: bool,
    /// 公演も締切も無い日の、ほかの予定。
    pub has_other: bool,
    /// その日の予定の行の数 (読み上げ用)。
    pub count: u32,
}

/// 線の段の数。
const LINES: usize = 2;

/// 予定のある日だけを、日付順に。
pub fn calendar_agenda(snap: &Snapshot, query: &CalendarAgendaQuery, now_epoch_seconds: i64) -> Vec<CalendarAgendaDay> {
    let today = jst_today(now_epoch_seconds);
    // 1 日の中の並び: 種類の順、同じ種類は時刻の早い順 (時刻の無いものは最後)。
    let mut days: BTreeMap<String, Vec<((u8, u32), CalendarAgendaRow)>> = BTreeMap::new();
    let mut birthdays: BTreeMap<String, (Vec<String>, Vec<String>)> = BTreeMap::new();
    let mut shows: Vec<(String, u32, Vec<u32>)> = Vec::new();
    let mut push = |date: &str, key: (u8, u32), row| days.entry(date.to_string()).or_default().push((key, row));

    for entry in calendar_entries(snap, &query.start_day, &query.end_day) {
        match entry {
            CalendarEntryRecord::Show { show_id, date, .. } if query.shows => {
                let Some(&show) = snap.show_index_by_id.get(&show_id) else { continue };
                let event = snap.shows[show as usize].event;
                match shows.iter_mut().find(|(d, e, _)| *d == date && *e == event) {
                    Some((_, _, list)) => list.push(show),
                    None => shows.push((date, event, vec![show])),
                }
            }
            CalendarEntryRecord::ArchiveEnd { event_id, event_name, date, show_labels, .. } if query.tickets => {
                let row = CalendarAgendaRow::Ticket {
                    event_id,
                    event_name,
                    kind: AgendaTicketKind::ArchiveEnd,
                    detail: show_labels.join(tr("・")),
                    due: tr("アーカイブ終了").to_string(),
                    is_urgent: false,
                };
                push(&date, (4, 0), row);
            }
            CalendarEntryRecord::Release { date, song_ids } if query.releases => {
                push(&date, (5, 0), CalendarAgendaRow::Release { song_ids });
            }
            CalendarEntryRecord::Anniversary { anniversary_id, occurs_on } if query.anniversaries => {
                push(&occurs_on, (6, 0), CalendarAgendaRow::Anniversary { anniversary_id });
            }
            CalendarEntryRecord::Birthday { idol_id, occurs_on } if query.birthdays => {
                birthdays.entry(occurs_on).or_default().0.push(idol_id);
            }
            CalendarEntryRecord::StaffBirthday { staff_id, occurs_on } if query.staff_birthdays => {
                birthdays.entry(occurs_on).or_default().1.push(staff_id);
            }
            _ => {}
        }
    }
    for (date, event, list) in shows {
        let start = list.iter().filter_map(|&s| minutes(snap.shows[s as usize].start_time.as_deref())).min();
        push(&date, (0, start.unwrap_or(u32::MAX)), show_row(snap, event, &list));
    }
    if query.tickets {
        for (date, kind, time, row) in ticket_rows(snap, query, &today) {
            push(&date, (1 + kind as u8, time), row);
        }
    }
    for (date, (idol_ids, staff_ids)) in birthdays {
        push(&date, (7, 0), CalendarAgendaRow::Birthdays { idol_ids, staff_ids });
    }
    days.into_iter()
        .map(|(date, mut rows)| {
            rows.sort_by_key(|(key, _)| *key);
            CalendarAgendaDay { date, rows: rows.into_iter().map(|(_, row)| row).collect() }
        })
        .collect()
}

/// `17:00` → 0 時からの分。
fn minutes(time: Option<&str>) -> Option<u32> {
    let (h, m) = time?.trim().split_once(':')?;
    Some(h.parse::<u32>().ok()? * 60 + m.parse::<u32>().ok()?)
}

/// 同じライブのその日の公演を 1 行にする。公演名の共通の頭 (語の単位) は題に続け、残りは時刻に添える。
fn show_row(snap: &Snapshot, event: u32, shows: &[u32]) -> CalendarAgendaRow {
    let e = &snap.events[event as usize];
    let names: Vec<Vec<&str>> = shows
        .iter()
        .map(|&s| {
            let name = distinguishing_show_name(&e.name, &snap.shows[s as usize].name);
            name.unwrap_or("").split_whitespace().collect()
        })
        .collect();
    let common = names[1..]
        .iter()
        .fold(names[0].len(), |n, other| names[0].iter().zip(other).take(n).take_while(|(a, b)| a == b).count());
    let mut times: Vec<String> = Vec::new();
    for (&s, name) in shows.iter().zip(&names) {
        let rest = name[common..].join(" ");
        let time = snap.shows[s as usize].start_time.as_deref().map(str::trim).filter(|t| !t.is_empty());
        let text = match (rest.is_empty(), time) {
            (true, None) => continue,
            (true, Some(t)) => trf("{t} 開演", &[("t", &t)]),
            (false, None) => rest,
            (false, Some(t)) => format!("{rest} {t}"),
        };
        times.push(text);
    }
    // `昼公演 12:00` のように短いものは 1 行に並べる。公演ごとに題があるときは 1 つずつ。
    let short = times.iter().all(|t| t.chars().count() <= 12);
    let mut lines: Vec<String> = venue_label(snap, shows).into_iter().collect();
    if short && times.len() > 1 {
        lines.push(times.join("　"));
    } else {
        lines.extend(times);
    }
    CalendarAgendaRow::Show {
        event_id: e.id.clone(),
        event_name: e.name.clone(),
        name: (common > 0).then(|| names[0][..common].join(" ")),
        lines,
        shows: shows
            .iter()
            .zip(&names)
            .map(|(&s, name)| {
                let show = &snap.shows[s as usize];
                let date_line = long_day(&show.date);
                let label = if name.is_empty() { date_line.clone() } else { name.join(" ") };
                SongLiveShow { show_id: show.id.clone(), label, date_line }
            })
            .collect(),
        brand_color: e.brand_id.as_deref().and_then(|b| snap.brand(b)).and_then(|b| b.color.clone()),
        is_joint: e.joint_brand_ids.as_deref().is_some_and(|ids| !ids.trim().is_empty()),
    }
}

/// 受付の行 (当落発表・締切・受付開始)。同じライブで種類と日時が同じものは 1 行にまとめる。
fn ticket_rows(
    snap: &Snapshot,
    query: &CalendarAgendaQuery,
    today: &str,
) -> Vec<(String, AgendaTicketKind, u32, CalendarAgendaRow)> {
    let application = |sale_id: &str| {
        query.applications.iter().find(|a| a.sale_id == sale_id).and_then(|a| ticket_application_from_raw(Some(&a.raw)))
    };
    let mut out = Vec::new();
    for (ei, event) in snap.events.iter().enumerate() {
        // (日付, 種類, 時刻) → (受付の名前, 申込の状態)。
        type Key = (String, AgendaTicketKind, Option<(u32, u32)>);
        let mut merged: BTreeMap<Key, (Vec<String>, Option<String>)> = BTreeMap::new();
        for group in sale_groups(snap, ei as u32) {
            let sale = &snap.ticket_sales[group.members[0] as usize];
            let applied = group
                .members
                .iter()
                .find_map(|&m| application(&snap.ticket_sales[m as usize].id))
                .map(|a| ticket_application_label(sale.kind, a));
            let points = [
                (&sale.result_at, AgendaTicketKind::Result),
                (&sale.ends_at, AgendaTicketKind::Deadline),
                (&sale.starts_at, AgendaTicketKind::Opening),
            ];
            for (raw, kind) in points {
                let Some((day, time)) = raw.as_deref().and_then(parse_sale_moment) else { continue };
                let date = day.format("%Y-%m-%d").to_string();
                if date < query.start_day || date > query.end_day {
                    continue;
                }
                // 申込を記録している人には、申し込んだ受付の当落だけを出す。
                if kind == AgendaTicketKind::Result && !query.applications.is_empty() && applied.is_none() {
                    continue;
                }
                let slot = merged.entry((date, kind, time)).or_default();
                slot.0.push(group.name_label.clone());
                if slot.1.is_none() {
                    slot.1 = applied.clone();
                }
            }
        }
        for ((date, kind, time), (names, applied)) in merged {
            let names: Vec<&str> = names.iter().map(String::as_str).collect();
            let mut detail = vec![group_name_label(&names)];
            detail.extend(applied);
            let word = match kind {
                AgendaTicketKind::Result => tr("当落発表"),
                AgendaTicketKind::Deadline => tr("締切"),
                AgendaTicketKind::Opening => tr("受付開始"),
                AgendaTicketKind::ArchiveEnd => tr("アーカイブ終了"),
            };
            let row = CalendarAgendaRow::Ticket {
                event_id: event.id.clone(),
                event_name: event.name.clone(),
                kind,
                detail: detail.join("　"),
                due: time.map_or_else(|| word.to_string(), |(h, m)| format!("{h}:{m:02} {word}")),
                is_urgent: kind == AgendaTicketKind::Deadline && near(&date, today),
            };
            out.push((date, kind, time.map_or(u32::MAX, |(h, m)| h * 60 + m), row));
        }
    }
    out
}

fn near(date: &str, today: &str) -> bool {
    match (day(date), day(today)) {
        (Some(d), Some(t)) => d >= t && is_urgent(d, t),
        _ => false,
    }
}

fn day(s: &str) -> Option<NaiveDate> {
    NaiveDate::parse_from_str(s, "%Y-%m-%d").ok()
}

/// 月のますの印。予定の無い日は作らない。
pub fn calendar_day_marks(
    snap: &Snapshot,
    query: &CalendarAgendaQuery,
    now_epoch_seconds: i64,
) -> Vec<CalendarDayMark> {
    let days = calendar_agenda(snap, query, now_epoch_seconds);
    let shows_on: HashSet<(&str, u32)> = snap.shows.iter().map(|s| (s.date.as_str(), s.event)).collect();
    let has_show = |event: u32, date: Option<NaiveDate>| {
        date.is_some_and(|d| shows_on.contains(&(d.format("%Y-%m-%d").to_string().as_str(), event)))
    };
    // 前の日の段 (続いているライブを同じ段に置く)。
    let mut previous: (String, [Option<u32>; LINES]) = (String::new(), [None; LINES]);
    let mut out = Vec::new();
    for agenda in &days {
        let date = day(&agenda.date);
        let mut events: Vec<(u32, CalendarMarkLine)> = Vec::new();
        for row in &agenda.rows {
            let CalendarAgendaRow::Show { event_id, brand_color, is_joint, .. } = row else { continue };
            let Some(&event) = snap.event_index_by_id.get(event_id) else { continue };
            if events.iter().all(|(e, _)| *e != event) {
                let line = CalendarMarkLine {
                    brand_color: brand_color.clone(),
                    is_joint: *is_joint,
                    joins_previous: has_show(event, date.and_then(|d| d.checked_sub_days(Days::new(1)))),
                    joins_next: has_show(event, date.and_then(|d| d.checked_add_days(Days::new(1)))),
                };
                events.push((event, line));
            }
        }
        let yesterday = date.and_then(|d| d.pred_opt()).map(|d| d.format("%Y-%m-%d").to_string());
        let kept = if yesterday.as_deref() == Some(previous.0.as_str()) { previous.1 } else { [None; LINES] };
        let mut slots: [Option<(u32, CalendarMarkLine)>; LINES] = Default::default();
        for (slot, event) in kept.iter().enumerate() {
            if let Some(at) = event.and_then(|e| events.iter().position(|(x, _)| *x == e)) {
                slots[slot] = Some(events.remove(at));
            }
        }
        for entry in events {
            if let Some(free) = slots.iter_mut().find(|s| s.is_none()) {
                *free = Some(entry);
            }
        }
        previous = (agenda.date.clone(), [slots[0].as_ref().map(|s| s.0), slots[1].as_ref().map(|s| s.0)]);
        let mut lines: Vec<Option<CalendarMarkLine>> = slots.into_iter().map(|s| s.map(|(_, line)| line)).collect();
        while lines.last().is_some_and(Option::is_none) {
            lines.pop();
        }
        let is = |want: AgendaTicketKind| move |row: &CalendarAgendaRow| matches!(row, CalendarAgendaRow::Ticket { kind, .. } if *kind == want);
        let has_deadline = agenda.rows.iter().any(is(AgendaTicketKind::Deadline));
        let has_other = lines.is_empty() && !has_deadline && !agenda.rows.iter().all(is(AgendaTicketKind::Opening));
        out.push(CalendarDayMark {
            date: agenda.date.clone(),
            lines,
            has_deadline,
            has_other,
            count: agenda.rows.len() as u32,
        });
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::domain::live_list::fixture::*;

    fn query(start: &str, end: &str) -> CalendarAgendaQuery {
        CalendarAgendaQuery {
            start_day: start.into(),
            end_day: end.into(),
            shows: true,
            releases: true,
            birthdays: true,
            staff_birthdays: true,
            anniversaries: true,
            tickets: true,
            applications: vec![],
        }
    }

    /// `ev` は 12/26〜27、`other` は 12/27〜28。受付は `ev` に 3 つ (うち 2 つは同じ締切)。
    fn snap() -> Snapshot {
        let mut lottery = sale("l", "2次先行", "2026-12-01 12:00", "2026-12-20 23:59", &[]);
        lottery.result_at = Some("2026-12-26 13:00".into());
        let mut other = sale("m", "会員先行", "2026-12-01 12:00", "2026-12-20 23:59", &[]);
        other.result_at = Some("2026-12-25 15:00".into());
        snapshot(
            vec![event("ev", "ツアー"), event("other", "ほかのライブ")],
            vec![
                show("a", 0, "DAY1", "2026-12-26", "17:00", "仙台"),
                show("b", 0, "DAY2", "2026-12-27", "", "仙台"),
                show("c", 1, "DAY1", "2026-12-27", "", "横浜"),
                show("d", 1, "DAY2", "2026-12-28", "", "横浜"),
            ],
            &[],
            vec![lottery, other, sale("g", "一般発売", "2026-12-26 10:00", "2026-12-27 23:00", &[])],
        )
    }

    fn now() -> i64 {
        at("2026-12-24 12:00")
    }

    fn kinds(day: &CalendarAgendaDay) -> Vec<String> {
        day.rows
            .iter()
            .map(|r| match r {
                CalendarAgendaRow::Show { name, lines, .. } => {
                    format!("{} | {}", name.as_deref().unwrap_or(""), lines.join(" / "))
                }
                CalendarAgendaRow::Ticket { detail, due, .. } => format!("{detail} | {due}"),
                _ => "other".into(),
            })
            .collect()
    }

    #[test]
    fn 日の中は_公演_当落_締切_受付開始の順に並べる() {
        let days = calendar_agenda(&snap(), &query("2026-12-20", "2026-12-31"), now());
        let dates: Vec<&str> = days.iter().map(|d| d.date.as_str()).collect();
        assert_eq!(dates, vec!["2026-12-20", "2026-12-25", "2026-12-26", "2026-12-27", "2026-12-28"]);
        assert_eq!(
            kinds(&days[2]),
            vec!["DAY1 | 仙台 / 17:00 開演", "2次先行 | 13:00 当落発表", "一般発売 | 10:00 受付開始"]
        );
        assert_eq!(kinds(&days[3]), vec!["DAY2 | 仙台", "DAY1 | 横浜", "一般発売 | 23:00 締切"]);
        // 種類と日時が同じ受付は 1 行。
        assert_eq!(days[0].rows.len(), 1);
    }

    #[test]
    fn 同じ日の昼と夜は1行にする() {
        let snap = snapshot(
            vec![event("ev", "フェス"), event("solo", "リバイバル")],
            vec![
                show("a", 0, "長野公演 DAY1 昼公演", "2026-12-26", "12:00", "ホクト"),
                show("b", 0, "長野公演 DAY1 夜公演", "2026-12-26", "17:00", "ホクト"),
                show("c", 1, "はんげつであえたら 友藍の回", "2026-12-26", "11:00", "オリックス"),
                show("d", 1, "もういっかい 夕方のおもちゃ箱", "2026-12-26", "15:30", "オリックス"),
            ],
            &[],
            vec![],
        );
        let days = calendar_agenda(&snap, &query("2026-12-26", "2026-12-26"), now());
        assert_eq!(
            kinds(&days[0]),
            vec![
                " | オリックス / はんげつであえたら 友藍の回 11:00 / もういっかい 夕方のおもちゃ箱 15:30",
                "長野公演 DAY1 | ホクト / 昼公演 12:00　夜公演 17:00",
            ]
        );
        let CalendarAgendaRow::Show { shows, .. } = &days[0].rows[1] else { panic!() };
        assert_eq!(
            shows.iter().map(|s| s.label.as_str()).collect::<Vec<_>>(),
            vec!["長野公演 DAY1 昼公演", "長野公演 DAY1 夜公演"]
        );
    }

    #[test]
    fn 申込を記録したら_当落はその受付だけにする() {
        let mut q = query("2026-12-25", "2026-12-26");
        q.applications = vec![LiveApplicationMark { sale_id: "l".into(), raw: "applied".into() }];
        let days = calendar_agenda(&snap(), &q, now());
        assert_eq!(days.len(), 1, "会員先行の当落 (12/25) は出さない");
        assert!(kinds(&days[0])[1].starts_with("2次先行　"));
    }

    #[test]
    fn 締切の強調は_今日から近いものだけ() {
        let urgent = |now: &str| {
            calendar_agenda(&snap(), &query("2026-12-27", "2026-12-27"), at(now))[0]
                .rows
                .iter()
                .any(|r| matches!(r, CalendarAgendaRow::Ticket { is_urgent: true, .. }))
        };
        assert!(urgent("2026-12-26 12:00"));
        assert!(!urgent("2026-11-01 12:00"));
        assert!(!urgent("2026-12-28 12:00"));
    }

    #[test]
    fn ますの線は_連日をつなげて同じ段に置く() {
        let marks = calendar_day_marks(&snap(), &query("2026-12-20", "2026-12-31"), now());
        let mark = |date: &str| marks.iter().find(|m| m.date == date).unwrap();
        let joins = |date: &str| -> Vec<Option<(bool, bool)>> {
            mark(date).lines.iter().map(|l| l.as_ref().map(|l| (l.joins_previous, l.joins_next))).collect()
        };
        assert_eq!(joins("2026-12-26"), vec![Some((false, true))]);
        assert_eq!(joins("2026-12-27"), vec![Some((true, false)), Some((false, true))]);
        // 続いているライブは下の段のまま。
        assert_eq!(joins("2026-12-28"), vec![None, Some((true, false))]);
        assert!(mark("2026-12-20").has_deadline && mark("2026-12-27").has_deadline);
        // 当落だけの日は点。受付開始だけの日は印なし (12/26 は公演の線があるので点も出ない)。
        assert!(mark("2026-12-25").has_other && !mark("2026-12-26").has_other);
    }

    #[test]
    fn 選んでいない種類は出さない() {
        let q = CalendarAgendaQuery { shows: false, tickets: false, ..query("2026-12-01", "2026-12-31") };
        assert!(calendar_agenda(&snap(), &q, now()).is_empty());
        assert!(calendar_day_marks(&snap(), &q, now()).is_empty());
    }
}
