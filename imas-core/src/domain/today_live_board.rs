//! 本日開催のタブの中身。レグ 1 つにつき 1 まとまり。純粋ロジック。
//!
//! 公演の状態は**推定**: 終演時刻のデータは無いので、「開演から 4 時間」「セトリが入った」
//! 「次の公演の開演時刻を過ぎた」のどれかで終わったとみなす。画面に「終演」や
//! 「開演から何分」とは書かない。

use chrono::{Duration, NaiveDate, NaiveDateTime};
use std::collections::HashSet;

use crate::domain::display_language::{tr, trf};
use crate::domain::jst_day::live_day_key;
use crate::domain::live_list::{
    is_stream_sale, long_day, next_planned, parse_day, past_groups, sale_in_leg, sale_name_in_leg, show_label,
    split_legs, upcoming_groups, venue_label, EventLeg, LiveMarks, LiveYearGroup, MarkIndex, NextPlannedShow,
};
use crate::domain::show_page::{seen_texts, show_page_title, SeenKind};
use crate::domain::snapshot::Snapshot;
use crate::domain::stream_archives::{archive_windows, window_show_labels};
use crate::domain::ticket_sales::{
    effective_deadline, lower_bound, month_day, now_naive, sale_groups, stage_of_row, upper_bound, Moment, TicketSaleStage,
};

/// 開演からこの時間がたったら終わったとみなす。
const SHOW_HOURS: i64 = 4;

/// 公演の状態。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum TodayShowState {
    Before,
    Playing,
    Ended,
}

/// まとまりの中身を決める段階 (いちばん近い公演の状態)。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum TodayPhase {
    /// 最初の公演の開演前。
    BeforeFirst,
    /// 開演中。
    Playing,
    /// 公演と公演の間 (DAY1 と DAY2・昼と夜)。
    Between,
    /// 最終公演のあと。
    AfterFinal,
}

/// チケットの右の印字 (`開演まで` / `19` / `時間`)。`value` だけのとき (`明日`・`開演中`) は前後が空。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct TodayStub {
    pub prefix: String,
    pub value: String,
    pub unit: String,
}

/// 公演ごとのチケット 1 枚。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct TodayShowTicket {
    pub show_id: String,
    /// `DAY1`。見分けの無い公演は日付 (`11月7日（土）`)。
    pub title: String,
    /// `11月7日（土）　17:00 開演`。終わった公演は日付と見た記録 (`11月7日（土）　会場で見た`)。
    pub line: String,
    pub state: TodayShowState,
    pub stub: Option<TodayStub>,
}

/// 「DAY1をどこで見ましたか」。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct TodayRecordAsk {
    pub show_id: String,
    pub question: String,
    pub selected: Option<SeenKind>,
}

/// セトリの区画。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct TodaySetlistPanel {
    /// 出すセトリの公演。まだ無いとき (`notice` だけ) は `None`。
    pub show_id: Option<String>,
    /// `セトリ` / `DAY1のセトリ`。
    pub heading: String,
    /// 曲の代わりに出す文。
    pub notice: Option<String>,
    /// 曲名を隠している (「曲名を見る」を出す)。
    pub is_hidden: bool,
}

/// 入れ替わった曲。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct TodaySwappedSongs {
    pub show_id: String,
    /// `DAY2で入れ替わった曲` / `前の公演で歌っていない曲`。
    pub heading: String,
    /// 見出しの右 (`DAY2のセトリ`)。
    pub action: String,
    /// 曲順。
    pub setlist_item_ids: Vec<String>,
}

/// 開演までにできること。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct TodayPreparation {
    /// `開演までに` / `DAY2の開演までに`。
    pub heading: String,
    /// `DAY1のセトリを予想する`。
    pub predict_title: String,
    pub show_id: String,
    /// 会場の地図の行を出すか (最初の公演の前だけ)。
    pub shows_map: bool,
}

/// 配信・チケットの 1 行。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct TodayTicketLine {
    pub id: String,
    pub title: String,
    pub subtitle: Option<String>,
    /// `11月23日 18:00まで`。
    pub due: Option<String>,
}

/// 本日開催の 1 まとまり。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct TodayLiveBoard {
    pub id: String,
    pub event_id: String,
    /// パンくずのツアー名。分けられないライブは `None`。
    pub tour: Option<String>,
    /// 公演名 (大見出し)。
    pub title: String,
    pub venue: Option<String>,
    pub show_ids: Vec<String>,
    pub phase: TodayPhase,
    pub tickets: Vec<TodayShowTicket>,
    pub record: Option<TodayRecordAsk>,
    pub setlist: Option<TodaySetlistPanel>,
    /// 出演を出す公演。
    pub cast_show_id: Option<String>,
    pub swapped: Option<TodaySwappedSongs>,
    pub preparation: Option<TodayPreparation>,
    /// 参加レポを書く公演 (最終公演のあと)。
    pub report_show_id: Option<String>,
    /// `配信` / `チケットと配信`。
    pub tickets_heading: String,
    pub ticket_lines: Vec<TodayTicketLine>,
}

/// ライブの一覧の画面ぜんぶ。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct LiveLists {
    /// 3 つのタブが使った「今日」。
    pub live_day: String,
    /// 絞り込みによらず、今日の公演があるか。
    pub has_today: bool,
    pub today: Vec<TodayLiveBoard>,
    pub next_planned: Option<NextPlannedShow>,
    pub upcoming: Vec<LiveYearGroup>,
    pub past: Vec<LiveYearGroup>,
}

/// 一覧の条件。
#[derive(uniffi::Record, Clone, Debug, Default, PartialEq, Eq)]
pub struct LiveListQuery {
    /// 絞り込みを通ったライブ。
    pub event_ids: Vec<String>,
    /// 絞り込む前のライブ。本日開催のタブを出すかはこちらで決める (絞った結果が 0 件でもタブは消さない)。
    pub candidate_event_ids: Vec<String>,
    pub marks: LiveMarks,
    /// 曲名を隠すのを解いた公演。
    pub revealed_show_ids: Vec<String>,
    /// 日時を差し替えて見ているとき (開発用)。その時刻にはまだ入っていないはずのセトリを、無いものとして扱う。
    pub simulates_clock: bool,
}

/// 3 つのタブの中身を 1 回で組む。
pub fn live_lists(snap: &Snapshot, query: &LiveListQuery, now_epoch_seconds: i64) -> LiveLists {
    let live_day = live_day_key(now_epoch_seconds);
    let marks = MarkIndex::new(&query.marks);
    let legs = split_legs(snap, &query.event_ids, &live_day);
    LiveLists {
        has_today: query.candidate_event_ids.iter().any(|id| {
            snap.event_index_by_id
                .get(id)
                .is_some_and(|&e| snap.shows_by_event[e as usize].iter().any(|&s| snap.shows[s as usize].date == live_day))
        }),
        today: today_boards(snap, &legs.today, &marks, query, now_epoch_seconds),
        next_planned: next_planned(snap, &legs.upcoming, &marks, now_epoch_seconds),
        upcoming: upcoming_groups(snap, &legs.upcoming, &marks, now_epoch_seconds),
        past: past_groups(snap, &legs.past, &marks, now_epoch_seconds),
        live_day,
    }
}

// =============================================================================
// 公演の状態
// =============================================================================

/// 状態を決めるのに使う、公演 1 つの時刻とセトリ。
#[derive(Clone, Copy, Debug)]
struct ShowClock {
    date: Option<NaiveDate>,
    start: Option<NaiveDateTime>,
    has_setlist: bool,
}

/// 開演の時刻。`25:00` のような書き方も翌日の 1 時として読む。
fn start_at(date: Option<NaiveDate>, raw: Option<&str>) -> Option<NaiveDateTime> {
    let (h, m) = raw?.trim().split_once(':')?;
    let (h, m): (i64, i64) = (h.parse().ok()?, m.parse().ok()?);
    Some(date?.and_hms_opt(0, 0, 0)? + Duration::hours(h) + Duration::minutes(m))
}

fn show_states(clocks: &[ShowClock], now: NaiveDateTime, live_day: Option<NaiveDate>) -> Vec<TodayShowState> {
    clocks
        .iter()
        .enumerate()
        .map(|(i, c)| {
            let next_started = clocks[i + 1..].iter().any(|n| n.start.is_some_and(|s| s <= now));
            if c.has_setlist || next_started {
                return TodayShowState::Ended;
            }
            match c.start {
                Some(s) if now < s => TodayShowState::Before,
                Some(s) if now < s + Duration::hours(SHOW_HOURS) => TodayShowState::Playing,
                Some(_) => TodayShowState::Ended,
                // 開演時刻が無い公演は、その日が終わるまで開演前。
                None if c.date.zip(live_day).is_some_and(|(d, today)| d < today) => TodayShowState::Ended,
                None => TodayShowState::Before,
            }
        })
        .collect()
}

fn phase_of(states: &[TodayShowState]) -> TodayPhase {
    if states.contains(&TodayShowState::Playing) {
        TodayPhase::Playing
    } else if states.iter().all(|s| *s == TodayShowState::Ended) {
        TodayPhase::AfterFinal
    } else if states.contains(&TodayShowState::Ended) {
        TodayPhase::Between
    } else {
        TodayPhase::BeforeFirst
    }
}

/// 開演前のチケットの右。1 時間を切ったら分、24 時間を切ったら時間、それより先は日で書く。
fn countdown_stub(clock: ShowClock, now: NaiveDateTime, live_day: Option<NaiveDate>) -> Option<TodayStub> {
    let word = |value: &str| Some(TodayStub { prefix: String::new(), value: value.into(), unit: String::new() });
    if let Some(start) = clock.start {
        let left = start - now;
        let until = |value: i64, unit: &str| {
            Some(TodayStub { prefix: tr("開演まで").into(), value: value.to_string(), unit: unit.into() })
        };
        if left < Duration::hours(1) {
            return until(left.num_minutes().max(1), tr("分"));
        }
        if left < Duration::hours(24) {
            return until(left.num_hours(), tr("時間"));
        }
    }
    match (clock.date? - live_day?).num_days() {
        d if d <= 0 => None,
        1 => word(tr("明日")),
        d => Some(TodayStub { prefix: tr("あと").into(), value: d.to_string(), unit: tr("日").into() }),
    }
}

// =============================================================================
// 組み立て
// =============================================================================

fn today_boards(snap: &Snapshot, legs: &[EventLeg], marks: &MarkIndex, query: &LiveListQuery, now: i64) -> Vec<TodayLiveBoard> {
    let mut rows: Vec<((bool, bool, Option<NaiveDateTime>), TodayLiveBoard)> = legs
        .iter()
        .map(|leg| {
            let planned = leg.shows.iter().any(|&s| marks.is_attended(&snap.shows[s as usize].id));
            let start = today_start(snap, leg, &live_day_key(now));
            ((!planned, start.is_none(), start), board(snap, leg, marks, query, now))
        })
        .collect();
    // 参加予定のあるもの → 開演の早い順。
    rows.sort_by(|a, b| a.0.cmp(&b.0));
    rows.into_iter().map(|(_, b)| b).collect()
}

/// 今日の公演のうち、いちばん早い開演。
fn today_start(snap: &Snapshot, leg: &EventLeg, live_day: &str) -> Option<NaiveDateTime> {
    leg.shows
        .iter()
        .map(|&s| &snap.shows[s as usize])
        .filter(|s| s.date == live_day)
        .filter_map(|s| start_at(parse_day(&s.date), s.start_time.as_deref()))
        .min()
}

fn parse_day(raw: &str) -> Option<NaiveDate> {
    NaiveDate::parse_from_str(raw, "%Y-%m-%d").ok()
}

/// `DAY1`、見分けの無い公演は日付 (`11月7日`)。文の頭に置く呼び名。
fn spoken_label(snap: &Snapshot, leg: &EventLeg, show: u32) -> String {
    show_label(snap, leg, show).unwrap_or_else(|| {
        let raw = &snap.shows[show as usize].date;
        parse_day(raw).map_or_else(|| long_day(raw), month_day)
    })
}

fn board(snap: &Snapshot, leg: &EventLeg, marks: &MarkIndex, query: &LiveListQuery, now: i64) -> TodayLiveBoard {
    let live_day = parse_day(&live_day_key(now));
    let clock_now = now_naive(now);
    let clocks: Vec<ShowClock> = leg
        .shows
        .iter()
        .map(|&s| {
            let show = &snap.shows[s as usize];
            let date = parse_day(&show.date);
            let start = start_at(date, show.start_time.as_deref());
            let registered = !snap.setlist_items_by_show[s as usize].is_empty();
            // 差し替えた時刻では、終わっていない公演のセトリはまだ入っていないことにする。
            let known_by_now = !query.simulates_clock
                || start
                    .or(date.and_then(|d| d.and_hms_opt(17, 0, 0)))
                    .is_some_and(|s| s + Duration::hours(SHOW_HOURS) <= clock_now);
            ShowClock { date, start, has_setlist: registered && known_by_now }
        })
        .collect();
    let states = show_states(&clocks, clock_now, live_day);
    let phase = phase_of(&states);
    let id_of = |i: usize| snap.shows[leg.shows[i] as usize].id.clone();
    let single = leg.shows.len() == 1;
    // 文に入れる公演の呼び名 (「DAY1のセトリ」)。1 公演だけのレグでは入れない。
    let show_name = |i: usize| (!single).then(|| spoken_label(snap, leg, leg.shows[i]));
    let last_ended = states.iter().rposition(|s| *s == TodayShowState::Ended);
    let focus = states
        .iter()
        .position(|s| *s == TodayShowState::Playing)
        .or_else(|| states.iter().position(|s| *s == TodayShowState::Before));

    let tickets = (0..leg.shows.len())
        .map(|i| ticket(snap, leg, i, states[i], clocks[i], marks, clock_now, live_day))
        .collect();

    let record = last_ended.map(|i| TodayRecordAsk {
        show_id: id_of(i),
        question: match show_name(i) {
            Some(show) => trf("{show}をどこで見ましたか", &[("show", &show)]),
            None => tr("どこで見ましたか").into(),
        },
        selected: marks.seen(&id_of(i)),
    });

    let not_yet = |heading: String| TodaySetlistPanel {
        show_id: None,
        heading,
        notice: Some(tr("公演が終わって登録されると、ここに出ます。").into()),
        is_hidden: false,
    };
    let setlist = match (phase, last_ended) {
        (TodayPhase::Playing, _) => Some(not_yet(tr("セトリ").into())),
        (TodayPhase::Between, Some(i)) => {
            let heading = match show_name(i) {
                Some(show) => trf("{show}のセトリ", &[("show", &show)]),
                None => tr("セトリ").into(),
            };
            if !clocks[i].has_setlist {
                Some(not_yet(heading))
            } else {
                // 後の公演に参加の印があり、まだ終わっていなければ曲名を隠す。
                let waiting = (i + 1..leg.shows.len())
                    .find(|&j| states[j] != TodayShowState::Ended && marks.is_attended(&id_of(j)));
                let hidden_for = waiting.filter(|_| !query.revealed_show_ids.contains(&id_of(i)));
                Some(TodaySetlistPanel {
                    show_id: Some(id_of(i)),
                    heading,
                    notice: hidden_for.map(|j| {
                        trf(
                            "{show}に参加予定なので、曲名を隠しています。",
                            &[("show", &spoken_label(snap, leg, leg.shows[j]))],
                        )
                    }),
                    is_hidden: hidden_for.is_some(),
                })
            }
        }
        _ => None,
    };

    let preparation = match (phase, focus) {
        (TodayPhase::BeforeFirst | TodayPhase::Between, Some(i)) => Some(TodayPreparation {
            heading: match show_name(i).filter(|_| phase == TodayPhase::Between) {
                Some(show) => trf("{show}の開演までに", &[("show", &show)]),
                None => tr("開演までに").into(),
            },
            predict_title: match show_name(i) {
                Some(show) => trf("{show}のセトリを予想する", &[("show", &show)]),
                None => tr("セトリを予想する").into(),
            },
            show_id: id_of(i),
            shows_map: phase == TodayPhase::BeforeFirst,
        }),
        _ => None,
    };

    let event = &snap.events[leg.event as usize];
    let name = show_page_title(&event.name);
    let (tour, title) = match &leg.name {
        Some(leg_name) => (Some(event.name.clone()), leg_name.clone()),
        None => (name.tour, name.title),
    };
    let (tickets_heading, ticket_lines) = ticket_lines(snap, leg, now);
    TodayLiveBoard {
        id: format!("{}#{}", event.id, leg.index),
        event_id: event.id.clone(),
        tour,
        title,
        venue: venue_label(snap, &leg.shows),
        show_ids: (0..leg.shows.len()).map(id_of).collect(),
        phase,
        tickets,
        record,
        setlist,
        cast_show_id: focus.filter(|_| matches!(phase, TodayPhase::BeforeFirst | TodayPhase::Playing)).map(id_of),
        swapped: if phase == TodayPhase::AfterFinal { swapped_songs(snap, leg, &clocks) } else { None },
        preparation,
        report_show_id: last_ended.filter(|_| phase == TodayPhase::AfterFinal).map(id_of),
        tickets_heading,
        ticket_lines,
    }
}

#[allow(clippy::too_many_arguments)]
fn ticket(
    snap: &Snapshot,
    leg: &EventLeg,
    i: usize,
    state: TodayShowState,
    clock: ShowClock,
    marks: &MarkIndex,
    now: NaiveDateTime,
    live_day: Option<NaiveDate>,
) -> TodayShowTicket {
    let show = &snap.shows[leg.shows[i] as usize];
    let day = long_day(&show.date);
    let label = show_label(snap, leg, leg.shows[i]);
    let detail = match state {
        TodayShowState::Ended => marks.seen(&show.id).map(|kind| {
            let texts = seen_texts(false);
            if kind == SeenKind::Venue { texts.venue } else { texts.remote }
        }),
        _ => show.start_time.as_deref().map(str::trim).filter(|t| !t.is_empty()).map(|t| trf("{t} 開演", &[("t", &t)])),
    };
    // 見分けの無い公演は日付が題になるので、下の行に日付を重ねない。
    let line = match (&label, detail) {
        (Some(_), Some(d)) => format!("{day}\u{3000}{d}"),
        (Some(_), None) => day.clone(),
        (None, d) => d.unwrap_or_default(),
    };
    TodayShowTicket {
        show_id: show.id.clone(),
        title: label.unwrap_or(day),
        line,
        state,
        stub: match state {
            TodayShowState::Before => countdown_stub(clock, now, live_day),
            TodayShowState::Playing => {
                Some(TodayStub { prefix: String::new(), value: tr("開演中").into(), unit: String::new() })
            }
            TodayShowState::Ended => None,
        },
    }
}

/// 最終公演のセトリのうち、同じレグの前の公演で歌われていない曲 (曲順)。
/// 前の公演のセトリが 1 つでも未登録なら出さない。0 曲でも出さない。
fn swapped_songs(snap: &Snapshot, leg: &EventLeg, clocks: &[ShowClock]) -> Option<TodaySwappedSongs> {
    let (&last, earlier) = leg.shows.split_last()?;
    if earlier.is_empty() || !clocks.iter().all(|c| c.has_setlist) {
        return None;
    }
    let sung: HashSet<u32> = earlier
        .iter()
        .flat_map(|&s| snap.sung_items_by_show(s))
        .map(|i| snap.setlist_items[i as usize].song)
        .collect();
    let ids: Vec<String> = snap
        .sung_items_by_show(last)
        .map(|i| &snap.setlist_items[i as usize])
        .filter(|item| !sung.contains(&item.song))
        .map(|item| item.id.clone())
        .collect();
    if ids.is_empty() {
        return None;
    }
    let label = spoken_label(snap, leg, last);
    Some(TodaySwappedSongs {
        show_id: snap.shows[last as usize].id.clone(),
        heading: if leg.shows.len() > 2 {
            tr("前の公演で歌っていない曲").into()
        } else {
            trf("{show}で入れ替わった曲", &[("show", &label)])
        },
        action: trf("{show}のセトリ", &[("show", &label)]),
        setlist_item_ids: ids,
    })
}

/// `11月23日 18:00`。その日いっぱい (23:59) なら時刻を書かない。
fn day_time(m: Moment) -> String {
    let day = month_day(m.0);
    match m.1 {
        Some((23, 59)) | None => day,
        Some((h, mi)) => format!("{day} {h:02}:{mi:02}"),
    }
}

/// 受付中のチケットと、見られる・これから見られるアーカイブ。
fn ticket_lines(snap: &Snapshot, leg: &EventLeg, now: i64) -> (String, Vec<TodayTicketLine>) {
    let clock_now = now_naive(now);
    let mut only_stream = true;
    let mut sales: Vec<(bool, NaiveDateTime, TodayTicketLine)> = Vec::new();
    for g in sale_groups(snap, leg.event) {
        let row = &snap.ticket_sales[g.members[0] as usize];
        if !sale_in_leg(snap, leg, row) || stage_of_row(snap, row, now) != TicketSaleStage::Open {
            continue;
        }
        let stream = is_stream_sale(&g.name_label);
        only_stream &= stream;
        let deadline = effective_deadline(snap, leg.event, &row.show_ids, row.ends_at.as_deref());
        let labels: Vec<String> = leg
            .shows
            .iter()
            .filter(|&&s| row.show_ids.contains(&snap.shows[s as usize].id))
            .filter_map(|&s| show_label(snap, leg, s))
            .collect();
        sales.push((
            stream,
            deadline.map_or(NaiveDateTime::MAX, upper_bound),
            TodayTicketLine {
                id: row.id.clone(),
                title: sale_name_in_leg(&g.name_label).to_string(),
                subtitle: (!labels.is_empty() && labels.len() < leg.shows.len()).then(|| labels.join(tr("・"))),
                due: deadline.map(|m| trf("{at}まで", &[("at", &day_time(m))])),
            },
        ));
    }
    sales.sort_by(|a, b| (a.0, a.1, &a.2.id).cmp(&(b.0, b.1, &b.2.id)));
    let mut lines: Vec<TodayTicketLine> = sales.into_iter().map(|(_, _, l)| l).collect();
    for (n, w) in archive_windows(snap).into_iter().enumerate() {
        if w.event != leg.event || !w.shows.iter().any(|s| leg.shows.contains(s)) || upper_bound(w.end) < clock_now {
            continue;
        }
        let labels = window_show_labels(snap, &w);
        lines.push(TodayTicketLine {
            id: format!("archive{n}"),
            title: tr("アーカイブ").into(),
            subtitle: if clock_now < lower_bound(w.start) {
                Some(trf("{at}から", &[("at", &day_time(w.start))]))
            } else {
                (!labels.is_empty()).then(|| labels.join(tr("・")))
            },
            due: Some(trf("{at}まで", &[("at", &day_time(w.end))])),
        });
    }
    (if only_stream { tr("配信").into() } else { tr("チケットと配信").into() }, lines)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::domain::live_list::fixture::*;
    use crate::domain::live_list::LiveAttendanceMark;

    /// 学マス K アリーナ FINAL の形: 2 日とも 17:00 開演。
    fn arena(setlists: &[(u32, &[&str])]) -> Snapshot {
        snapshot(
            vec![event("ev", "学園アイドルマスター LIVE TOUR -標- Kアリーナ横浜公演 (FINAL)")],
            vec![
                show("d1", 0, "DAY1", "2026-11-07", "17:00", "Kアリーナ横浜"),
                show("d2", 0, "DAY2", "2026-11-08", "17:00", "Kアリーナ横浜"),
            ],
            setlists,
            vec![],
        )
    }

    fn query(attended: &[&str]) -> LiveListQuery {
        LiveListQuery {
            event_ids: vec!["ev".into()],
            marks: LiveMarks {
                attended: attended.iter().map(|id| LiveAttendanceMark { show_id: id.to_string(), text: Some("live".into()) }).collect(),
                ..Default::default()
            },
            ..Default::default()
        }
    }

    fn only(snap: &Snapshot, q: &LiveListQuery, now: &str) -> TodayLiveBoard {
        let mut lists = live_lists(snap, q, at(now));
        assert_eq!(lists.today.len(), 1, "本日開催は 1 件: {now}");
        lists.today.remove(0)
    }

    fn stubs(b: &TodayLiveBoard) -> Vec<Option<String>> {
        b.tickets.iter().map(|t| t.stub.as_ref().map(|s| format!("{}{}{}", s.prefix, s.value, s.unit))).collect()
    }

    use TodayShowState::*;
    fn states(b: &TodayLiveBoard) -> Vec<TodayShowState> {
        b.tickets.iter().map(|t| t.state).collect()
    }

    #[test]
    fn 開演前から翌朝5時まで() {
        let snap = arena(&[]);
        let q = query(&[]);
        let b = only(&snap, &q, "2026-11-07 14:00");
        assert_eq!((b.title.as_str(), b.phase), ("Kアリーナ横浜公演", TodayPhase::BeforeFirst));
        assert_eq!(stubs(&b), vec![Some("開演まで3時間".into()), Some("明日".into())]);
        assert_eq!(b.tickets[0].line, "11月7日（土）\u{3000}17:00 開演");
        let prep = b.preparation.unwrap();
        assert_eq!((prep.heading.as_str(), prep.predict_title.as_str(), prep.shows_map), ("開演までに", "DAY1のセトリを予想する", true));
        assert_eq!((b.cast_show_id.as_deref(), b.record, b.setlist), (Some("d1"), None, None));

        assert_eq!(stubs(&only(&snap, &q, "2026-11-07 16:01"))[0].as_deref(), Some("開演まで59分"));
        assert_eq!(stubs(&only(&snap, &q, "2026-11-07 16:00"))[0].as_deref(), Some("開演まで1時間"));

        let b = only(&snap, &q, "2026-11-07 18:30");
        assert_eq!((b.phase, states(&b)), (TodayPhase::Playing, vec![Playing, Before]));
        assert_eq!(b.setlist.unwrap().notice.as_deref(), Some("公演が終わって登録されると、ここに出ます。"));
        assert!(b.preparation.is_none());

        // DAY1 の 23 時・DAY2 の 0 時半・4 時 59 分は、DAY1 のあと。
        for now in ["2026-11-07 23:00", "2026-11-08 00:30", "2026-11-08 04:59"] {
            let b = only(&snap, &q, now);
            assert_eq!((b.phase, states(&b)), (TodayPhase::Between, vec![Ended, Before]), "{now}");
            assert_eq!(b.record.unwrap().question, "DAY1をどこで見ましたか");
        }
        assert_eq!(stubs(&only(&snap, &q, "2026-11-07 22:00"))[1].as_deref(), Some("開演まで19時間"));
        // 5 時を過ぎても同じライブ (DAY2 の日)。
        assert_eq!(only(&snap, &q, "2026-11-08 05:00").phase, TodayPhase::Between);
        assert_eq!(only(&snap, &q, "2026-11-08 22:00").phase, TodayPhase::AfterFinal);
        assert!(live_lists(&snap, &q, at("2026-11-09 05:00")).today.is_empty());
    }

    #[test]
    fn 後の公演に参加予定なら曲名を隠す() {
        let snap = arena(&[(0, &["a", "b"])]);
        let now = "2026-11-07 22:00";
        let panel = only(&snap, &query(&["d1", "d2"]), now).setlist.unwrap();
        assert_eq!((panel.heading.as_str(), panel.is_hidden), ("DAY1のセトリ", true));
        assert_eq!(panel.notice.as_deref(), Some("DAY2に参加予定なので、曲名を隠しています。"));
        // 押して開いた公演・DAY1 だけの人には隠さない。
        let mut revealed = query(&["d2"]);
        revealed.revealed_show_ids = vec!["d1".into()];
        assert!(!only(&snap, &revealed, now).setlist.unwrap().is_hidden);
        assert!(!only(&snap, &query(&["d1"]), now).setlist.unwrap().is_hidden);
        // セトリがまだ無ければ、隠す文ではなく登録待ちの文。
        let panel = only(&arena(&[]), &query(&["d2"]), now).setlist.unwrap();
        assert_eq!((panel.is_hidden, panel.show_id), (false, None));
        assert!(panel.notice.unwrap().contains("登録されると"));
    }

    #[test]
    fn 入れ替わった曲は最終公演の曲順で出す() {
        let now = "2026-11-08 22:00";
        let q = query(&[]);
        let b = only(&arena(&[(0, &["a", "b", "c"]), (1, &["x", "a", "y"])]), &q, now);
        let swapped = b.swapped.unwrap();
        assert_eq!((swapped.heading.as_str(), swapped.setlist_item_ids), ("DAY2で入れ替わった曲", vec!["i1_0".to_string(), "i1_2".into()]));
        assert_eq!(b.report_show_id.as_deref(), Some("d2"));
        // 前の公演にセトリが無い・入れ替えが 0 曲なら出さない。
        assert!(only(&arena(&[(1, &["x"])]), &q, now).swapped.is_none());
        assert!(only(&arena(&[(0, &["a"]), (1, &["a"])]), &q, now).swapped.is_none());
    }

    #[test]
    fn 昼夜2回と4公演() {
        let snap = snapshot(
            vec![event("ev", "BATTLE FES")],
            vec![
                show("a", 0, "DAY1 昼公演", "2026-12-26", "12:00", "V"),
                show("b", 0, "DAY1 夜公演", "2026-12-26", "17:00", "V"),
                show("c", 0, "DAY2 昼公演", "2026-12-27", "12:00", "V"),
                show("d", 0, "DAY2 夜公演", "2026-12-27", "17:00", "V"),
            ],
            &[(0, &["a"]), (1, &["b"]), (2, &["c"]), (3, &["d"])],
            vec![],
        );
        let mut q = query(&[]);
        q.simulates_clock = true;
        let b = only(&snap, &q, "2026-12-26 16:30");
        assert_eq!((b.phase, states(&b)), (TodayPhase::Between, vec![Ended, Before, Before, Before]));
        assert_eq!(b.preparation.unwrap().heading, "DAY1 夜公演の開演までに");
        // 昼が 4 時間に満たなくても、夜の開演で昼は終わり。
        assert_eq!(states(&only(&snap, &q, "2026-12-26 17:00")), vec![Ended, Playing, Before, Before]);
        assert_eq!(only(&snap, &q, "2026-12-27 23:00").swapped.unwrap().heading, "前の公演で歌っていない曲");
    }

    #[test]
    fn 開演時刻が無い公演はセトリが入るまで開演前() {
        let of = |setlists: &[(u32, &[&str])]| {
            snapshot(vec![event("ev", "E")], vec![show("s", 0, "E", "2026-08-06", "", "")], setlists, vec![])
        };
        let b = only(&of(&[]), &query(&[]), "2026-08-06 23:00");
        assert_eq!((states(&b), stubs(&b)), (vec![Before], vec![None]));
        assert_eq!((b.tickets[0].title.as_str(), b.tickets[0].line.as_str()), ("8月6日（木）", ""));
        assert_eq!(b.preparation.unwrap().predict_title, "セトリを予想する");
        let b = only(&of(&[(0, &["a"])]), &query(&["s"]), "2026-08-06 23:00");
        assert_eq!(b.phase, TodayPhase::AfterFinal);
        let record = b.record.unwrap();
        assert_eq!((record.question.as_str(), record.selected), ("どこで見ましたか", Some(SeenKind::Venue)));
        assert_eq!(b.tickets[0].line, "会場で見た");
    }

    /// 差し替えた時刻では、まだ終わっていない公演のセトリを無いものとして扱う。
    #[test]
    fn 日時を差し替えたときは未来のセトリを見ない() {
        let snap = arena(&[(0, &["a"]), (1, &["b"])]);
        let mut q = query(&[]);
        assert_eq!(only(&snap, &q, "2026-11-07 14:00").phase, TodayPhase::AfterFinal);
        q.simulates_clock = true;
        assert_eq!(only(&snap, &q, "2026-11-07 14:00").phase, TodayPhase::BeforeFirst);
        assert_eq!(only(&snap, &q, "2026-11-07 22:00").phase, TodayPhase::Between);
        assert_eq!(only(&snap, &q, "2026-11-08 22:00").phase, TodayPhase::AfterFinal);
    }

    /// 絞り込みで 0 件になっても、今日の公演があればタブは残す。
    #[test]
    fn 絞り込んでもタブは消さない() {
        let q = LiveListQuery { candidate_event_ids: vec!["ev".into()], ..Default::default() };
        let lists = live_lists(&arena(&[]), &q, at("2026-11-07 14:00"));
        assert!(lists.has_today && lists.today.is_empty());
        assert!(!live_lists(&arena(&[]), &q, at("2026-11-06 14:00")).has_today);
    }

    #[test]
    fn 参加予定のあるものを先に_次に開演の早い順() {
        let snap = snapshot(
            vec![event("late", "L"), event("early", "E"), event("mine", "M")],
            vec![
                show("l", 0, "L", "2026-09-12", "18:00", "A"),
                show("e", 1, "E", "2026-09-12", "13:00", "B"),
                show("m", 2, "M", "2026-09-12", "", "C"),
            ],
            &[],
            vec![],
        );
        let mut q = query(&["m"]);
        q.event_ids = vec!["late".into(), "early".into(), "mine".into()];
        let ids: Vec<String> = live_lists(&snap, &q, at("2026-09-12 10:00")).today.into_iter().map(|b| b.event_id).collect();
        assert_eq!(ids, vec!["mine", "early", "late"]);
    }

    /// 実データの K アリーナ: 配信の受付とアーカイブが並び、DAY2 で入れ替わった曲が出る。
    #[test]
    fn 実データのkアリーナ() {
        let snap = crate::test_support::bundle_snapshot();
        let Some(event) = snap.events.iter().find(|e| e.name.contains("-標- Kアリーナ横浜公演")) else { return };
        let q = LiveListQuery { event_ids: vec![event.id.clone()], simulates_clock: true, ..Default::default() };
        let b = only(snap, &q, "2026-11-07 14:00");
        assert_eq!(b.tickets_heading, "配信");
        let lines: Vec<(&str, Option<&str>)> = b.ticket_lines.iter().map(|l| (l.title.as_str(), l.due.as_deref())).collect();
        assert_eq!(lines, vec![("配信チケット", Some("11月23日 18:00まで")), ("アーカイブ", Some("11月23日まで"))]);
        assert_eq!(b.ticket_lines[1].subtitle.as_deref(), Some("11月9日 18:00から"));
        assert_eq!(only(snap, &q, "2026-11-08 22:00").swapped.unwrap().setlist_item_ids.len(), 18);
    }
}
