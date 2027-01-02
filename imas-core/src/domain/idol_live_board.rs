//! アイドルの「ライブ」タブの並び。純粋ロジック。
//!
//! - 次の出演: 今日以降でいちばん近い公演 1 つ (画面は紙のチケットで出す)。
//! - そのあとの出演: 次の出演を除いた、これからの公演。同じレグは 1 行、近い順。
//! - 出演したライブ: 終わった公演。同じレグは 1 行、年の見出しごとに新しい順。
//!
//! 出演は「出演者に入っている」か「セトリで歌っている」(`idol_queries::idol_shows` と同じ集め方)。

use crate::domain::display_language::tr;
use crate::domain::event_grouping::{event_is_upcoming, year_key};
use crate::domain::idol_queries::idol_show_indexes;
use crate::domain::jst_day::live_day_key;
use crate::domain::live_list::{seen_label, EventLeg, LiveMarks, MarkIndex};
use crate::domain::snapshot::Snapshot;
use crate::domain::song_live_board::{by_leg, live_row, sort_key, upcoming_row, SongLiveRow};

/// 出演の役の札。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq)]
pub enum IdolCastRole {
    Lead,
    Guest,
}

/// ライブの 1 行と、その中での役。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct IdolLiveRow {
    pub live: SongLiveRow,
    pub role: Option<IdolCastRole>,
    /// 役が一部の公演だけのとき、その公演 (`DAY2`)。全部なら `None`。
    pub role_shows: Option<String>,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct IdolLiveYear {
    /// `2026`。
    pub year: String,
    pub rows: Vec<IdolLiveRow>,
}

#[derive(uniffi::Record, Clone, Debug, Default, PartialEq, Eq)]
pub struct IdolLiveBoard {
    /// 次の出演の公演。
    pub next_show_id: Option<String>,
    /// 近い順。
    pub upcoming: Vec<IdolLiveRow>,
    /// 新しい順。
    pub years: Vec<IdolLiveYear>,
    /// 終わった公演の数 (見出しの横に出す。行の数とは違う)。
    pub past_count: u32,
}

/// アイドルの「ライブ」タブの並び。知らないアイドルは空。
pub fn idol_live_board(snap: &Snapshot, idol_id: &str, marks: &LiveMarks, now_epoch_seconds: i64) -> IdolLiveBoard {
    let Some(&idol) = snap.idol_index_by_id.get(idol_id) else { return IdolLiveBoard::default() };
    let marks = MarkIndex::new(marks);
    let live_day = live_day_key(now_epoch_seconds);
    let (mut future, past): (Vec<u32>, Vec<u32>) = idol_show_indexes(snap, idol)
        .into_iter()
        .partition(|&s| event_is_upcoming(Some(&snap.shows[s as usize].date), None, &live_day));
    future.sort_by(|&a, &b| sort_key(snap, a).cmp(&sort_key(snap, b)));
    let after = future.get(1..).unwrap_or_default();
    IdolLiveBoard {
        next_show_id: future.first().map(|&s| snap.shows[s as usize].id.clone()),
        upcoming: by_leg(snap, after)
            .into_iter()
            .map(|(leg, shows)| {
                with_role(snap, idol, &leg, &shows, upcoming_row(snap, &leg, &shows, &marks, now_epoch_seconds))
            })
            .collect(),
        past_count: past.len() as u32,
        years: past_years(snap, idol, &past, &marks),
    }
}

fn past_years(snap: &Snapshot, idol: u32, past: &[u32], marks: &MarkIndex) -> Vec<IdolLiveYear> {
    let mut years: Vec<IdolLiveYear> = Vec::new();
    for (leg, shows) in by_leg(snap, past) {
        let seen: Vec<u32> =
            shows.iter().copied().filter(|&s| marks.seen(&snap.shows[s as usize].id).is_some()).collect();
        let live = SongLiveRow { seen: seen_label(snap, &leg, &seen), ..live_row(snap, &leg, &shows) };
        let row = with_role(snap, idol, &leg, &shows, live);
        let date = shows.last().map(|&s| snap.shows[s as usize].date.as_str());
        let year = year_key(date).unwrap_or_else(|| tr("日程未定").to_string());
        match years.last_mut() {
            Some(y) if y.year == year => y.rows.push(row),
            _ => years.push(IdolLiveYear { year, rows: vec![row] }),
        }
    }
    years
}

/// 役の札を添える。主演が 1 公演でもあれば主演、無ければゲスト。一部の公演だけならその公演も。
fn with_role(snap: &Snapshot, idol: u32, leg: &EventLeg, shows: &[u32], live: SongLiveRow) -> IdolLiveRow {
    let having = |name: &str| -> Vec<u32> {
        shows.iter().copied().filter(|&s| snap.show_cast_role(s, idol) == Some(name)).collect()
    };
    let (role, on) = match (having("lead"), having("guest")) {
        (lead, _) if !lead.is_empty() => (IdolCastRole::Lead, lead),
        (_, guest) if !guest.is_empty() => (IdolCastRole::Guest, guest),
        _ => return IdolLiveRow { live, role: None, role_shows: None },
    };
    let role_shows = (on.len() < shows.len()).then(|| seen_label(snap, leg, &on)).flatten();
    IdolLiveRow { live, role: Some(role), role_shows }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::domain::live_list::fixture::*;
    use crate::domain::snapshot::ShowCastLink;

    fn add_idol(snap: &mut Snapshot, id: &str) -> u32 {
        let index = snap.cast_shows_by_idol.len() as u32;
        snap.idol_index_by_id.insert(id.into(), index);
        snap.cast_shows_by_idol.push(vec![]);
        snap.performed_items_by_idol.push(vec![]);
        index
    }

    /// 2025 年 1 公演、2026 年 4 月に 2 日 (DAY2 だけゲスト)、2027 年 3 月に 2 日と 4 月に 1 日。
    fn snap() -> Snapshot {
        let mut snap = snapshot(
            vec![
                event("old", "はじめのライブ"),
                event("ev", "ツアー"),
                event("next", "春のライブ"),
                event("far", "夏のライブ"),
            ],
            vec![
                show("o", 0, "はじめのライブ", "2025-05-01", "", "A会館"),
                show("t1", 1, "DAY1", "2026-04-25", "", "東京体育館"),
                show("t2", 1, "DAY2", "2026-04-26", "", "東京体育館"),
                show("n1", 2, "DAY1", "2027-03-27", "", "仙台"),
                show("n2", 2, "DAY2", "2027-03-28", "", "仙台"),
                show("f", 3, "夏のライブ", "2027-07-01", "", "大阪"),
            ],
            &[],
            vec![],
        );
        let id = add_idol(&mut snap, "toru");
        for show in 0..snap.shows.len() {
            let role = if show == 2 { "guest" } else { "member" };
            snap.cast_by_show[show] = vec![ShowCastLink { idol: id, cast_role: role.into() }];
            snap.cast_shows_by_idol[id as usize].push(show as u32);
        }
        snap
    }

    fn rows(rows: &[IdolLiveRow]) -> Vec<(&str, Option<&str>, usize)> {
        rows.iter().map(|r| (r.live.event_id.as_str(), r.live.place.as_deref(), r.live.shows.len())).collect()
    }

    #[test]
    fn 次の出演を除いて_これからと終わった公演に分ける() {
        let board = idol_live_board(&snap(), "toru", &LiveMarks::default(), at("2026-12-29 12:00"));
        assert_eq!(board.next_show_id.as_deref(), Some("n1"));
        // 次の出演と同じ会場の 2 日目は、残りとして出す。
        assert_eq!(rows(&board.upcoming), vec![("next", Some("DAY2・仙台"), 1), ("far", Some("大阪"), 1)]);
        let years: Vec<(&str, Vec<_>)> = board.years.iter().map(|y| (y.year.as_str(), rows(&y.rows))).collect();
        assert_eq!(
            years,
            vec![("2026", vec![("ev", Some("DAY1・DAY2・東京体育館"), 2)]), ("2025", vec![("old", Some("A会館"), 1)]),]
        );
        assert_eq!(board.past_count, 3);
    }

    #[test]
    fn 当日の公演は_朝5時まで次の出演に残る() {
        let next = |now: &str| idol_live_board(&snap(), "toru", &LiveMarks::default(), at(now)).next_show_id;
        assert_eq!(next("2027-03-28 04:59").as_deref(), Some("n1"));
        assert_eq!(next("2027-03-28 05:00").as_deref(), Some("n2"));
    }

    #[test]
    fn 一部の公演だけの役は_その公演を添える() {
        let board = idol_live_board(&snap(), "toru", &LiveMarks::default(), at("2026-12-29 12:00"));
        let tokyo = &board.years[0].rows[0];
        assert_eq!((tokyo.role, tokyo.role_shows.as_deref()), (Some(IdolCastRole::Guest), Some("DAY2")));
        assert_eq!((board.upcoming[0].role, board.upcoming[0].role_shows.as_deref()), (None, None));
    }

    #[test]
    fn 知らないアイドルは空() {
        assert_eq!(idol_live_board(&snap(), "zzz", &LiveMarks::default(), 0), IdolLiveBoard::default());
    }
}
