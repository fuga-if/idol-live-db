//! 曲の「披露履歴」のライブの並び。純粋ロジック。
//!
//! - 上: 元の歌唱者が**全員**出演者に入っている、これからの公演。出演のデータだけで言えることなので、
//!   「歌うかも」とは書かない。歌唱者が 9 人以上の曲では出さない (全員がそろう公演がほとんど無い)。
//! - 下: 披露した公演。**同じレグの公演を 1 行**にまとめ、年の見出しごとに新しい順。
//!   披露の回数 (「披露 29 回」) はセトリの行数のままで、行の数とは違ってよい。

use std::collections::HashMap;

use crate::domain::date_display::{row_date, RowDate};
use crate::domain::display_language::{tr, trf};
use crate::domain::event_grouping::{event_is_upcoming, year_key};
use crate::domain::jst_day::live_day_key;
use crate::domain::live_list::{
    event_legs, event_row_status, long_day, place_label, seen_label, show_label, EventLeg, LiveMarks, LiveRowStatus,
    MarkIndex,
};
use crate::domain::snapshot::Snapshot;

/// 「全員が出る公演」を出す、元の歌唱者の人数の上限。
const MAX_SINGERS: usize = 8;

/// 行にまとめた公演 1 つ (公演を選ぶシートの 1 行)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct SongLiveShow {
    pub show_id: String,
    /// `DAY1`。見分けの無い公演は日付。
    pub label: String,
    /// `12月26日（土）`。
    pub date_line: String,
}

/// ライブの 1 行 (レグ 1 つのうち、当てはまる公演)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct SongLiveRow {
    /// 画面の行の id (`<event_id>#<レグの番号>`)。
    pub id: String,
    pub event_id: String,
    pub event_name: String,
    pub brand_id: Option<String>,
    /// 合同のライブ (1 つのブランドの色で表せない)。
    pub is_joint: bool,
    /// 分かれたライブだけ。題は「ライブ名 + これ」。
    pub leg_name: Option<String>,
    /// 日付順。1 つなら押してそのまま公演へ、2 つ以上なら選んでもらう。
    pub shows: Vec<SongLiveShow>,
    pub date: RowDate,
    /// `DAY1・DAY2・東京体育館`。
    pub place: Option<String>,
    /// これからの公演だけ。
    pub status: Option<LiveRowStatus>,
    /// 見た公演 (`DAY2`)。披露した公演だけ。
    pub seen: Option<String>,
    /// この曲の初披露が入っている行。
    pub is_first: bool,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct SongLiveYear {
    /// `2026`。
    pub year: String,
    pub rows: Vec<SongLiveRow>,
}

/// 曲の「披露履歴」の、ライブの並び。
#[derive(uniffi::Record, Clone, Debug, Default, PartialEq, Eq)]
pub struct SongLiveBoard {
    /// `浅倉透が出るライブ` / `4人そろって出るライブ`。`upcoming` が空なら `None`。
    pub upcoming_heading: Option<String>,
    /// 近い順。
    pub upcoming: Vec<SongLiveRow>,
    /// 新しい順。
    pub years: Vec<SongLiveYear>,
}

/// 曲の披露履歴のライブの並び。知らない曲は空。
pub fn song_live_board(snap: &Snapshot, song_id: &str, marks: &LiveMarks, now_epoch_seconds: i64) -> SongLiveBoard {
    let Some(&song) = snap.song_index_by_id.get(song_id) else { return SongLiveBoard::default() };
    let marks = MarkIndex::new(marks);
    let live_day = live_day_key(now_epoch_seconds);
    let singers: Vec<u32> =
        snap.artists_by_song[song as usize].iter().filter(|a| a.role == "original").map(|a| a.idol).collect();
    let upcoming: Vec<SongLiveRow> = by_leg(snap, &upcoming_shows_with_all(snap, &singers, &live_day))
        .into_iter()
        .map(|(leg, shows)| upcoming_row(snap, &leg, &shows, &marks, now_epoch_seconds))
        .collect();
    SongLiveBoard {
        upcoming_heading: (!upcoming.is_empty()).then(|| heading(&singers, snap)),
        upcoming,
        years: performed_years(snap, song, &marks),
    }
}

fn heading(singers: &[u32], snap: &Snapshot) -> String {
    match singers {
        [only] => trf("{name}が出るライブ", &[("name", &snap.idols[*only as usize].name)]),
        _ => trf("{n}人そろって出るライブ", &[("n", &singers.len())]),
    }
}

/// `idols` が全員出演者に入っている、これからの公演 (今日を含む)。日付順。
pub fn upcoming_shows_with_all(snap: &Snapshot, idols: &[u32], live_day: &str) -> Vec<u32> {
    if idols.is_empty() || idols.len() > MAX_SINGERS {
        return Vec::new();
    }
    let mut shows: Vec<u32> = (0..snap.shows.len() as u32)
        .filter(|&s| {
            let show = &snap.shows[s as usize];
            let cast = &snap.cast_by_show[s as usize];
            event_is_upcoming(Some(&show.date), None, live_day)
                && show.counts_as_performance()
                && idols.iter().all(|i| cast.iter().any(|c| c.idol == *i))
        })
        .collect();
    shows.sort_by(|&a, &b| sort_key(snap, a).cmp(&sort_key(snap, b)));
    shows
}

pub(crate) fn sort_key(snap: &Snapshot, show: u32) -> (&str, i64, u32) {
    let s = &snap.shows[show as usize];
    (s.date.as_str(), s.sort_order, show)
}

/// 公演をレグごとにまとめる。まとまりの並びは `shows` に最初に出てきた順、中は日付順。
pub(crate) fn by_leg(snap: &Snapshot, shows: &[u32]) -> Vec<(EventLeg, Vec<u32>)> {
    let mut legs: HashMap<u32, Vec<EventLeg>> = HashMap::new();
    let mut out: Vec<(EventLeg, Vec<u32>)> = Vec::new();
    for &show in shows {
        let event = snap.shows[show as usize].event;
        let Some(leg) = legs.entry(event).or_insert_with(|| event_legs(snap, event)).iter().find(|l| l.shows.contains(&show))
        else {
            continue;
        };
        match out.iter_mut().find(|(l, _)| l.event == event && l.index == leg.index) {
            Some((_, list)) => {
                // 同じ公演で 2 回歌っても 1 つ。
                if !list.contains(&show) {
                    list.push(show);
                }
            }
            None => out.push((leg.clone(), vec![show])),
        }
    }
    for (_, list) in &mut out {
        list.sort_by(|&a, &b| sort_key(snap, a).cmp(&sort_key(snap, b)));
    }
    out
}

pub(crate) fn live_row(snap: &Snapshot, leg: &EventLeg, shows: &[u32]) -> SongLiveRow {
    let event = &snap.events[leg.event as usize];
    let date = |s: u32| snap.shows[s as usize].date.as_str();
    let labels: Vec<Option<String>> = shows.iter().map(|&s| show_label(snap, leg, s)).collect();
    let mut place: Vec<String> = labels.iter().flatten().cloned().collect();
    place.extend(place_label(snap, leg, shows));
    SongLiveRow {
        id: format!("{}#{}", event.id, leg.index),
        event_id: event.id.clone(),
        event_name: event.name.clone(),
        brand_id: event.brand_id.clone(),
        is_joint: event.joint_brand_ids.as_deref().is_some_and(|ids| !ids.trim().is_empty()),
        leg_name: leg.name.clone(),
        date: row_date(shows.first().map(|&s| date(s)), shows.last().map(|&s| date(s))),
        place: (!place.is_empty()).then(|| place.join(tr("・"))),
        shows: shows
            .iter()
            .zip(labels)
            .map(|(&s, label)| SongLiveShow {
                show_id: snap.shows[s as usize].id.clone(),
                label: label.unwrap_or_else(|| long_day(date(s))),
                date_line: long_day(date(s)),
            })
            .collect(),
        status: None,
        seen: None,
        is_first: false,
    }
}

/// これからの公演の 1 行。状態は、当てはまる公演だけで見る (同じレグの別の日の参加予定を拾わない)。
pub(crate) fn upcoming_row(snap: &Snapshot, leg: &EventLeg, shows: &[u32], marks: &MarkIndex, now: i64) -> SongLiveRow {
    let part = EventLeg { shows: shows.to_vec(), ..leg.clone() };
    let status = event_row_status(snap, &part, marks, now, &live_day_key(now));
    SongLiveRow { status, ..live_row(snap, leg, shows) }
}

fn performed_years(snap: &Snapshot, song: u32, marks: &MarkIndex) -> Vec<SongLiveYear> {
    // 新しい順。
    let items = &snap.setlist_items_by_song[song as usize];
    let shows: Vec<u32> = items.iter().map(|&i| snap.setlist_items[i as usize].show).collect();
    let first = shows.last().copied();
    let mut years: Vec<SongLiveYear> = Vec::new();
    for (leg, shows) in by_leg(snap, &shows) {
        let seen: Vec<u32> =
            shows.iter().copied().filter(|&s| marks.seen(&snap.shows[s as usize].id).is_some()).collect();
        let row = SongLiveRow {
            seen: seen_label(snap, &leg, &seen),
            is_first: first.is_some_and(|f| shows.contains(&f)),
            ..live_row(snap, &leg, &shows)
        };
        let date = shows.last().map(|&s| snap.shows[s as usize].date.as_str());
        let year = year_key(date).unwrap_or_else(|| tr("日程未定").to_string());
        match years.last_mut() {
            Some(y) if y.year == year => y.rows.push(row),
            _ => years.push(SongLiveYear { year, rows: vec![row] }),
        }
    }
    years
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::domain::live_list::fixture::*;
    use crate::domain::live_list::LiveAttendanceMark;
    use crate::domain::snapshot::{ShowCastLink, SongArtistLink};

    /// 東京 2 日と、会場も日も離れた大阪 1 日。曲 `song` は東京の両日 (DAY2 は 2 回) と大阪で歌った。
    fn performed() -> Snapshot {
        snapshot(
            vec![event("old", "はじめのライブ"), event("ev", "ツアー")],
            vec![
                show("o", 0, "はじめのライブ", "2025-05-01", "", "A会館"),
                show("t1", 1, "東京公演 DAY1", "2026-04-25", "", "東京体育館"),
                show("t2", 1, "東京公演 DAY2", "2026-04-26", "", "東京体育館"),
                show("n1", 1, "大阪公演 DAY1", "2026-06-06", "", "大阪城ホール"),
            ],
            &[(0, &["song"]), (1, &["song", "x"]), (2, &["song", "x", "song"]), (3, &["song"])],
            vec![],
        )
    }

    fn with_cast(mut snap: Snapshot, singers: &[u32], cast: &[(usize, &[u32])]) -> Snapshot {
        let song = snap.song_index_by_id["song"] as usize;
        snap.artists_by_song[song] =
            singers.iter().map(|&idol| SongArtistLink { idol, role: "original".into() }).collect();
        for (show, idols) in cast {
            snap.cast_by_show[*show] =
                idols.iter().map(|&idol| ShowCastLink { idol, cast_role: "member".into() }).collect();
        }
        snap
    }

    #[test]
    fn 同じレグの公演を1行にまとめ_年ごとに新しい順に並べる() {
        let marks = LiveMarks {
            attended: vec![LiveAttendanceMark { show_id: "t2".into(), text: Some("live".into()) }],
            ..Default::default()
        };
        let board = song_live_board(&performed(), "song", &marks, at("2026-12-29 12:00"));
        let rows: Vec<(&str, Option<&str>, Option<&str>, Option<&str>, bool)> = board
            .years
            .iter()
            .flat_map(|y| y.rows.iter().map(move |r| {
                (y.year.as_str(), r.leg_name.as_deref(), r.place.as_deref(), r.seen.as_deref(), r.is_first)
            }))
            .collect();
        assert_eq!(
            rows,
            vec![
                ("2026", Some("大阪公演"), Some("DAY1・大阪城ホール"), None, false),
                ("2026", Some("東京公演"), Some("DAY1・DAY2・東京体育館"), Some("DAY2"), false),
                ("2025", None, Some("A会館"), None, true),
            ]
        );
        let tokyo = &board.years[0].rows[1];
        assert_eq!((tokyo.date.main.as_str(), tokyo.date.sub.as_str()), ("4/25", "〜26"));
        let picks: Vec<(&str, &str)> = tokyo.shows.iter().map(|s| (s.show_id.as_str(), s.label.as_str())).collect();
        assert_eq!(picks, vec![("t1", "DAY1"), ("t2", "DAY2")]);
        assert_eq!((board.upcoming_heading, board.upcoming.len()), (None, 0));
    }

    fn future(singers: &[u32], cast: &[(usize, &[u32])]) -> SongLiveBoard {
        let snap = snapshot(
            vec![event("ev", "ツアー")],
            vec![
                show("a", 0, "DAY1", "2027-03-27", "", "仙台"),
                show("b", 0, "DAY2", "2027-03-28", "", "仙台"),
                show("past", 0, "DAY0", "2026-03-26", "", "仙台"),
            ],
            &[(2, &["song"])],
            vec![],
        );
        song_live_board(&with_cast(snap, singers, cast), "song", &LiveMarks::default(), at("2026-12-29 12:00"))
    }

    #[test]
    fn 元の歌唱者が全員出る_これからの公演だけを出す() {
        let board = future(&[0, 1], &[(0, &[0, 1, 2]), (1, &[0, 2]), (2, &[0, 1])]);
        assert_eq!(board.upcoming_heading.as_deref(), Some("2人そろって出るライブ"));
        let rows: Vec<(Option<&str>, usize)> =
            board.upcoming.iter().map(|r| (r.place.as_deref(), r.shows.len())).collect();
        assert_eq!(rows, vec![(Some("DAY1・仙台"), 1)]);
        // 両日そろうなら 1 行に 2 公演。
        let both = future(&[0, 1], &[(0, &[0, 1]), (1, &[1, 0])]);
        assert_eq!((both.upcoming.len(), both.upcoming[0].shows.len()), (1, 2));
        // 1 人でも欠ければ出さない。見出しも出さない。
        let none = future(&[0, 1], &[(0, &[0]), (1, &[1])]);
        assert_eq!((none.upcoming_heading, none.upcoming.len()), (None, 0));
    }

    #[test]
    fn 歌唱者が分からない曲と_9人以上の曲では出さない() {
        let many: Vec<u32> = (0..9).collect();
        assert!(future(&[], &[(0, &[0])]).upcoming.is_empty());
        assert!(future(&many, &[(0, &many)]).upcoming.is_empty());
        assert_eq!(future(&many[..8], &[(0, &many)]).upcoming.len(), 1);
    }

    #[test]
    fn 参加予定は_当てはまる公演の印だけで見る() {
        let snap = snapshot(
            vec![event("ev", "ツアー")],
            vec![show("a", 0, "DAY1", "2027-03-27", "", "仙台"), show("b", 0, "DAY2", "2027-03-28", "", "仙台")],
            &[(0, &["song"])],
            vec![],
        );
        let snap = with_cast(snap, &[0, 1], &[(0, &[0, 1])]);
        let status = |id: &str| {
            let marks = LiveMarks {
                attended: vec![LiveAttendanceMark { show_id: id.into(), text: None }],
                ..Default::default()
            };
            song_live_board(&snap, "song", &marks, at("2026-12-29 12:00")).upcoming[0].status.clone().map(|s| s.text)
        };
        assert_eq!(status("a").as_deref(), Some("参加予定"));
        assert_eq!(status("b"), None);
    }

    #[test]
    fn 知らない曲は空() {
        assert_eq!(song_live_board(&performed(), "zzz", &LiveMarks::default(), 0), SongLiveBoard::default());
    }
}
