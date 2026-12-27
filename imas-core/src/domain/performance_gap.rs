//! 「いつぶりの披露か」— セトリ 1 行に添える、その曲の希少さ。
//!
//! ファンが一番ざわつくのは「10 年ぶり」「初披露」で、それは曲の属性ではなく
//! **その披露の属性**。同じ曲でも 2016 年の公演では「2 年ぶり」、2026 年の公演では
//! 「3 年 10 か月ぶり」になる。
//!
//! # その公演時点で数える (これが肝)
//!
//! 「今から数えていちばん新しい披露」を出すと、過去のセトリを開いたときに嘘になる。
//! 2016 年の公演を開いて「2022 年にもやりました」と出てはいけない。ここが扱うのは
//! **その披露より前の履歴だけ**で、[`performance_gap`] は必ずその行の時点から見る。
//!
//! # 絞れる余地
//!
//! [`performance_gap_filtered`] は「数に入れる披露」を述語で受ける。
//! 「オケマスを除けば 10 年ぶり」のような軸 (`events.event_type` で絞る) を
//! 足すときは、この述語に条件を渡すだけで通算回数も間隔も一緒に付いてくる。
//! 絞ったら通算回数も絞った世界のものになる — 片方だけ元の世界の数を出すと、
//! 「3 回目なのに初披露」のような行ができる。

use crate::domain::display_language::{tr, trf};
use crate::domain::event_detail_queries::{show_performer, ShowPerformer};
use crate::domain::snapshot::Snapshot;
use crate::domain::song_detail_queries::{performance_ordinal_label, FIRST_PERFORMANCE_LABEL};
use std::collections::HashSet;

/// その披露の「何回目か」と「いつぶりか」。`Default` は披露でない行 (回数を持たない) 用。
#[derive(Debug, Clone, PartialEq, Eq, Default)]
pub struct PerformanceGap {
    /// 通算何回目か (1 = 初披露)。数える対象は [`performance_gap_filtered`] の述語次第。
    pub ordinal: u32,
    /// `初披露` / `4 回目`。
    pub ordinal_label: String,
    pub is_first: bool,
    /// **その披露の直前**の披露の日 (`YYYY-MM-DD`)。初披露なら `None`。
    pub previous_date: Option<String>,
    /// 前回からの間隔 (か月)。初披露なら `None`。同日 (昼夜公演) は `Some(0)`。
    pub months_since: Option<u32>,
    /// 行に出す札 (`3 年 10 か月ぶり` / `1 日ぶり`)。**間隔が短くても出す** (直近の披露も
    /// 知りたい)。同日 (昼夜公演) と初披露では `None` (初披露は `ordinal_label` が言う)。
    pub since_label: Option<String>,
    /// 前の披露が**リリイベ (ミニライブ) だけ**で、この披露がリリイベ以外の公演での初めての披露。
    /// 通算は 2 回目以降なので `is_first` は偽のまま。画面は `初披露` の印に
    /// [`OUTSIDE_RELEASE_EVENTS_NOTE`] を小さく添え、回数と間隔はそのまま出す。
    /// この披露自体がリリイベの公演なら常に偽 (リリイベの公演では今までどおり)。
    pub is_first_outside_release_events: bool,
}

/// リリイベでしか歌っていなかった曲を、リリイベ以外で初めて歌った行の `初披露` に添える言葉。
pub const OUTSIDE_RELEASE_EVENTS_NOTE: &str = "（リリイベ以外）";

/// 親イベントの区分がリリイベ (`events.kind = 'release_event'`) の公演か。
pub fn is_release_event_show(snap: &Snapshot, show: u32) -> bool {
    snap.events[snap.shows[show as usize].event as usize].kind == "release_event"
}

/// `YYYY-MM-DD` 2 つの間の満か月。日付として読めない入力は `None`。
///
/// 「満」で数える — 2022-11-13 → 2026-09-19 は 46 か月 (3 年 10 か月) で、
/// 日が 13 → 19 と進んでいるので切り下げない。2022-11-13 → 2026-09-05 なら 45 か月。
pub fn months_between(from: &str, to: &str) -> Option<u32> {
    let (fy, fm, fd) = parse_ymd(from)?;
    let (ty, tm, td) = parse_ymd(to)?;
    let months = (ty - fy) * 12 + (tm - fm) - i32::from(td < fd);
    u32::try_from(months).ok()
}

fn parse_ymd(date: &str) -> Option<(i32, i32, i32)> {
    let mut parts = date.split('-');
    let y = parts.next()?.parse().ok()?;
    let m = parts.next()?.parse().ok()?;
    let d = parts.next()?.parse().ok()?;
    parts.next().is_none().then_some((y, m, d))
}

/// 間隔の言い回し。**言い方はここ 1 箇所**で、画面ごとに「ぶり」を組み立てない。
///
/// - 12 か月以上 … `1 年ぶり` / `3 年 10 か月ぶり`
/// - 6 か月 … `半年ぶり` (日本語でこの長さだけ数えずに言う)
/// - 1〜11 か月 … `7 か月ぶり`
/// - 0 か月 (同月・同日) … `None` — 「0 か月ぶり」は言わない
pub fn interval_label(months: u32) -> Option<String> {
    match months {
        0 => None,
        6 => Some(tr("半年ぶり").to_string()),
        1..=11 => Some(trf("{months} か月ぶり", &[("months", &months)])),
        _ => Some(match (months / 12, months % 12) {
            (years, 0) => trf("{years} 年ぶり", &[("years", &years)]),
            (years, rest) => trf("{years} 年 {rest} か月ぶり", &[("years", &years), ("rest", &rest)]),
        }),
    }
}

/// `YYYY-MM-DD` 2 つの間の日数。日付として読めない入力と逆順は `None`。
fn days_between(from: &str, to: &str) -> Option<u32> {
    let (fy, fm, fd) = parse_ymd(from)?;
    let (ty, tm, td) = parse_ymd(to)?;
    u32::try_from(days_from_civil(ty, tm, td) - days_from_civil(fy, fm, fd)).ok()
}

/// 1970-01-01 からの日数 (先発グレゴリオ暦)。
fn days_from_civil(y: i32, m: i32, d: i32) -> i64 {
    let y = i64::from(if m <= 2 { y - 1 } else { y });
    let era = y.div_euclid(400);
    let yoe = y - era * 400;
    let m = i64::from(m);
    let doy = (153 * (if m > 2 { m - 3 } else { m + 9 }) + 2) / 5 + i64::from(d) - 1;
    let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
    era * 146_097 + doe - 719_468
}

/// 行に出す「いつぶり」の札。前回の日 → 今回の日で決める。
///
/// 1 か月以上は [`interval_label`] (`3 年 10 か月ぶり`)、1 か月未満は日数 (`1 日ぶり`)。
/// 同日 (昼夜公演) は `None` — 「0 日ぶり」とは言わない。
pub fn since_label(previous_date: &str, date: &str) -> Option<String> {
    match months_between(previous_date, date) {
        Some(months) if months > 0 => interval_label(months),
        _ => match days_between(previous_date, date)? {
            0 => None,
            days => Some(trf("{days} 日ぶり", &[("days", &days)])),
        },
    }
}

/// その披露 (`setlist_items` の添字) の、その時点から見た回数と間隔。
pub fn performance_gap(snap: &Snapshot, item: u32) -> PerformanceGap {
    performance_gap_filtered(snap, item, |_, _| true)
}

/// 数に入れる披露を選べる版。`include` が `false` を返した披露は、回数にも
/// 間隔にも入らない (自分自身は常に入る — 自分を外したら答えが無い)。
pub fn performance_gap_filtered(
    snap: &Snapshot,
    item: u32,
    include: impl Fn(&Snapshot, u32) -> bool,
) -> PerformanceGap {
    let song = snap.setlist_items[item as usize].song;
    let mut history: Vec<u32> = snap.setlist_items_by_song[song as usize]
        .iter()
        .copied()
        .filter(|&i| i == item || include(snap, i))
        .collect();
    // 保存されている並びは履歴表示用 (日付 DESC・同日は昇順)。数えるには古い順に直す。
    history.sort_by_key(|&i| chronological_key(snap, i));

    let position = history.iter().position(|&i| i == item).unwrap_or(0);
    let previous = position.checked_sub(1).map(|p| history[p]);
    let previous_date =
        previous.map(|i| snap.shows[snap.setlist_items[i as usize].show as usize].date.clone());
    let date = &snap.shows[snap.setlist_items[item as usize].show as usize].date;
    let months_since =
        previous_date.as_deref().map(|prev| months_between(prev, date).unwrap_or(0));
    let label = previous_date.as_deref().and_then(|prev| since_label(prev, date));
    let ordinal = position as u32 + 1;
    let show_of = |i: u32| snap.setlist_items[i as usize].show;
    let is_first_outside_release_events = ordinal > 1
        && !is_release_event_show(snap, show_of(item))
        && history[..position].iter().all(|&i| is_release_event_show(snap, show_of(i)));
    PerformanceGap {
        ordinal,
        ordinal_label: performance_ordinal_label(ordinal),
        is_first: ordinal == 1,
        previous_date,
        months_since,
        since_label: label,
        is_first_outside_release_events,
    }
}

/// その行は披露か。上映会や配信だけのライブの行と、DJ・BGM などの音源再生の行は
/// 披露でないので、回数も間隔も持たない
/// ([`crate::domain::snapshot::Show::counts_as_performance`] / [`crate::domain::snapshot::SetlistItem::is_sung`])。**披露でない行に
/// [`performance_gap`] を当てないこと** — 履歴に居ないので「初披露」に化ける。
pub fn is_performance(snap: &Snapshot, item: u32) -> bool {
    let row = &snap.setlist_items[item as usize];
    snap.shows[row.show as usize].counts_as_performance() && row.is_sung()
}

/// 原唱者 (オリメン) 1 人ぶんの、その曲を歌うのが何回目か。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct OriginalSingerOrdinal {
    /// 表示用の短い名 ([`crate::domain::snapshot::Idol::short_name`])。
    pub name: String,
    /// この披露がその人にとって何回目か (1 = 初めて歌った)。その公演の時点から数える。
    pub ordinal: u32,
}

/// 原唱者のうち、この披露で歌った人の回数。
///
/// 曲の通算回数 ([`PerformanceGap::ordinal`]) は**誰が歌っても**増える
/// (他ブランドのカバー、別ユニットの歌唱)。「オリメンとしては何回目か」は
/// それとは別の問いなので、歌った原唱者ごとに数える。
#[derive(Debug, Clone, PartialEq, Eq, Default)]
pub struct OriginalSingers {
    /// その曲の原唱者の人数 (この披露で歌ったかを問わない)。
    pub original_count: usize,
    /// この披露で歌った原唱者 (原唱者の並び順)。歌った原唱者がいなければ空。
    pub sung: Vec<OriginalSingerOrdinal>,
    /// 原唱者全員の短い名 (原唱者の並び順。この披露で歌ったかを問わない)。
    pub original_names: Vec<String>,
    /// この披露で歌った、原唱者でない人の数。いれば「誰がオリメンか」は顔ぶれから読めない。
    pub others_count: usize,
    /// 原唱者でない歌唱者のうち、この披露で**初めてその曲を歌った人**の短い名 (歌唱者の並び順)。
    /// 新メンバーが既存曲を受け継いだ・カバーで初めて歌った、の類。
    pub first_time_others: Vec<String>,
}

/// 歌唱者 1 人ぶんの、オリメンか・初めて歌ったか。セトリ行の歌唱者の並び順で返す。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct RowSinger {
    /// スナップショットの idol 添字。
    pub idol: u32,
    pub is_original: bool,
    /// この披露がその人にとって何回目か (1 = 初めて歌った)。
    pub ordinal: u32,
}

/// その曲の原唱者 (重複を除いた原唱者の並び)。
fn original_idols(snap: &Snapshot, song: u32) -> Vec<u32> {
    let mut seen = HashSet::new();
    snap.artists_by_song[song as usize]
        .iter()
        .filter(|l| l.role == "original")
        .map(|l| l.idol)
        .filter(|&idol| seen.insert(idol))
        .collect()
}

/// その人がその披露の時点までにその曲を歌った回数 (その披露を含む)。
fn singer_ordinal(snap: &Snapshot, item: u32, idol: u32) -> u32 {
    let row = &snap.setlist_items[item as usize];
    let key = chronological_key(snap, item);
    snap.setlist_items_by_song[row.song as usize]
        .iter()
        .filter(|&&i| {
            chronological_key(snap, i) <= key && snap.performers_by_item[i as usize].contains(&idol)
        })
        .count() as u32
}

/// その披露の歌唱者 1 人ずつの、オリメンか・何回目か (歌唱者の並び順)。
/// 数える世界は [`performance_gap`] と同じ (上映会は入らない・同日は公演順)。
pub fn row_singers(snap: &Snapshot, item: u32) -> Vec<RowSinger> {
    let row = &snap.setlist_items[item as usize];
    let originals = original_idols(snap, row.song);
    let mut seen = HashSet::new();
    snap.performers_by_item[item as usize]
        .iter()
        .copied()
        .filter(|&idol| seen.insert(idol))
        .map(|idol| RowSinger {
            idol,
            is_original: originals.contains(&idol),
            ordinal: singer_ordinal(snap, item, idol),
        })
        .collect()
}

/// その披露 (`setlist_items` の添字) で歌った原唱者それぞれの、その時点での回数と、
/// 原唱者でない歌唱者のうち初めて歌った人。
/// 数える世界は [`performance_gap`] と同じ (上映会は入らない・同日は公演順)。
pub fn original_singers(snap: &Snapshot, item: u32) -> OriginalSingers {
    let row = &snap.setlist_items[item as usize];
    let originals = original_idols(snap, row.song);
    let singers = row_singers(snap, item);
    let name = |idol: u32| snap.idols[idol as usize].short_name().to_string();
    let sung = originals
        .iter()
        .filter_map(|&idol| singers.iter().find(|s| s.idol == idol))
        .map(|s| OriginalSingerOrdinal { name: name(s.idol), ordinal: s.ordinal })
        .collect();
    let others: Vec<&RowSinger> = singers.iter().filter(|s| !s.is_original).collect();
    OriginalSingers {
        original_count: originals.len(),
        original_names: originals.iter().map(|&idol| name(idol)).collect(),
        sung,
        others_count: others.len(),
        first_time_others: others.iter().filter(|s| s.ordinal <= 1).map(|s| name(s.idol)).collect(),
    }
}

/// その披露で**新しい演者として初めて**その曲を歌った歌唱者 1 人。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct NewPerformerDebut {
    /// スナップショットの idol 添字。
    pub idol: u32,
    /// この披露でそのアイドルを演じた人 ([`show_performer`])。
    pub performer: ShowPerformer,
}

/// その披露で、**演者が変わってから初めて**その曲を歌ったアイドル (歌唱者の並び順)。
///
/// 声優交代のあと後任が初めて歌った (三峰結華の曲を希水しおが初めて歌った)、舞台で俳優が
/// 歌った、の類。「新たな CV での初披露」はファンにとって初披露と同じくらい事件になる。
///
/// 当たるのは、そのアイドルが**この披露より前に**その曲を歌ったことがあり、かつその
/// どれも演者が今回の演者ではないとき。アイドルとして初めて歌う披露は対象外
/// (それは `初歌唱` / `初披露` が言う)。数える世界は [`performance_gap`] と同じ
/// (その公演の時点から・上映会は入らない・同日は公演の並び順)。演者の決め方は
/// [`show_performer`] の 1 か所で、演者の分からない人は対象外。
pub fn new_performer_debuts(snap: &Snapshot, item: u32) -> Vec<NewPerformerDebut> {
    if !is_performance(snap, item) {
        return Vec::new();
    }
    let row = &snap.setlist_items[item as usize];
    let key = chronological_key(snap, item);
    let history = &snap.setlist_items_by_song[row.song as usize];
    let mut seen = HashSet::new();
    snap.performers_by_item[item as usize]
        .iter()
        .copied()
        .filter(|&idol| seen.insert(idol))
        .filter_map(|idol| {
            let performer = show_performer(snap, row.show, idol)?;
            let earlier: Vec<u32> = history
                .iter()
                .copied()
                .filter(|&i| {
                    chronological_key(snap, i) < key
                        && snap.performers_by_item[i as usize].contains(&idol)
                })
                .collect();
            let sang_as_same = earlier.iter().any(|&i| {
                show_performer(snap, snap.setlist_items[i as usize].show, idol)
                    .is_some_and(|p| p.name == performer.name)
            });
            (!earlier.is_empty() && !sang_as_same).then_some(NewPerformerDebut { idol, performer })
        })
        .collect()
}

/// 新しい演者での初披露の札 (`希水しおで初披露`)。**言い方はここ 1 箇所。**
pub fn new_performer_debut_label(performer_name: &str) -> String {
    trf("{name}で{first}", &[("name", &performer_name), ("first", &tr(FIRST_PERFORMANCE_LABEL))])
}

/// 古い順に並べるキー。同じ日の昼夜は `shows.sort_order` → セトリ内の `position` の順。
pub(crate) fn chronological_key(snap: &Snapshot, item: u32) -> (&str, i64, i64, u32) {
    let row = &snap.setlist_items[item as usize];
    let show = &snap.shows[row.show as usize];
    (show.date.as_str(), show.sort_order, row.position, item)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::test_support::bundle_snapshot;

    // ---- 満か月 ----

    /// 依頼の実例。14thLIVE の『初恋 〜一章 片想いの桜〜』の前回は 2022 年の
    /// オーケストラ公演で、そこからちょうど 3 年 10 か月。
    #[test]
    fn counts_whole_months() {
        assert_eq!(months_between("2022-11-13", "2026-09-19"), Some(46));
        // 日が届かない月は切り下げる。
        assert_eq!(months_between("2022-11-13", "2026-09-05"), Some(45));
        assert_eq!(months_between("2026-09-19", "2026-09-19"), Some(0));
        assert_eq!(months_between("2014-10-05", "2016-04-30"), Some(18));
    }

    /// 日付として読めないもの (部分日付・空) は捏造しない。
    #[test]
    fn unparsable_dates_have_no_distance() {
        assert_eq!(months_between("2024", "2026-09-19"), None);
        assert_eq!(months_between("", "2026-09-19"), None);
        assert_eq!(months_between("2024-08", "2026-09-19"), None);
        // 逆順 (未来 → 過去) は負なので答えない。
        assert_eq!(months_between("2026-09-19", "2022-11-13"), None);
    }

    // ---- 言い回し ----

    #[test]
    fn spells_out_the_interval() {
        assert_eq!(interval_label(46).as_deref(), Some("3 年 10 か月ぶり"));
        assert_eq!(interval_label(12).as_deref(), Some("1 年ぶり"));
        assert_eq!(interval_label(120).as_deref(), Some("10 年ぶり"));
        assert_eq!(interval_label(6).as_deref(), Some("半年ぶり"));
        assert_eq!(interval_label(7).as_deref(), Some("7 か月ぶり"));
        assert_eq!(interval_label(1).as_deref(), Some("1 か月ぶり"));
        assert_eq!(interval_label(0), None, "「0 か月ぶり」とは言わない");
    }

    /// 直近の披露にも札を出す。1 か月未満は日数で言い、同日だけは言わない。
    #[test]
    fn recent_performances_get_a_badge_too() {
        assert_eq!(since_label("2025-09-27", "2026-08-27").as_deref(), Some("11 か月ぶり"));
        assert_eq!(since_label("2026-09-01", "2026-09-27").as_deref(), Some("26 日ぶり"));
        assert_eq!(since_label("2026-08-31", "2026-09-27").as_deref(), Some("27 日ぶり"));
        assert_eq!(since_label("2024-02-28", "2024-03-01").as_deref(), Some("2 日ぶり"));
        assert_eq!(since_label("2026-09-26", "2026-09-27").as_deref(), Some("1 日ぶり"));
        assert_eq!(since_label("2026-09-27", "2026-09-27"), None, "同日は言わない");
    }

    // ---- 実データ ----

    fn item_of(snap: &Snapshot, song_id: &str, date: &str) -> u32 {
        let si = snap.song_index_by_id[song_id];
        snap.setlist_items_by_song[si as usize]
            .iter()
            .copied()
            .find(|&i| snap.shows[snap.setlist_items[i as usize].show as usize].date == date)
            .unwrap_or_else(|| panic!("{song_id} の {date} の披露"))
    }

    /// リリイベ (CANVAS 05〜08 発売記念、2024-01-21 の 2 回) でしか歌っていなかった曲を、
    /// 2024-03-03 のライブで初めて歌った。通算は 3 回目のまま、「リリイベ以外の初披露」が立つ。
    #[test]
    fn first_outside_release_events_after_mini_lives_only() {
        let snap = bundle_snapshot();
        let song = "sc_imitation_ghost";
        let at_live = performance_gap(snap, item_of(snap, song, "2024-03-03"));
        assert_eq!(at_live.ordinal, 3);
        assert!(!at_live.is_first);
        assert!(at_live.is_first_outside_release_events);
        // リリイベの公演そのものでは今までどおり (1 回目は初披露、2 回目は何も立たない)。
        let at_release = performance_gap(snap, item_of(snap, song, "2024-01-21"));
        assert!(at_release.is_first && !at_release.is_first_outside_release_events);
        // その次のライブは、もうリリイベ以外で歌ったことがあるので立たない。
        let next = performance_gap(snap, item_of(snap, song, "2024-04-20"));
        assert!(!next.is_first_outside_release_events);
    }

    /// 最初の披露がリリイベ以外なら、後でリリイベを挟んでも立たない。
    #[test]
    fn plain_debut_never_marks_outside_release_events() {
        let snap = bundle_snapshot();
        let n = (0..snap.setlist_items.len() as u32)
            .filter(|&i| is_performance(snap, i))
            .filter(|&i| performance_gap(snap, i).is_first_outside_release_events)
            .inspect(|&i| {
                assert!(!is_release_event_show(snap, snap.setlist_items[i as usize].show));
            })
            .count();
        eprintln!("リリイベ以外の初披露: {n} 行");
        assert!(n > 0);
    }

    /// **過去のセトリを開いても、その時点から数える。** これが崩れると
    /// 2016 年の公演に「2022 年以来」と出る。
    #[test]
    fn a_past_setlist_looks_only_at_its_own_past() {
        let snap = bundle_snapshot();
        let song = "765as_初恋_一章_片想いの桜";
        // 4 回の披露: 2014-10-05 / 2016-04-30 / 2022-11-13 / 2026-09-19。
        let first = performance_gap(snap, item_of(snap, song, "2014-10-05"));
        assert_eq!(first.ordinal, 1);
        assert!(first.is_first);
        assert_eq!(first.ordinal_label, "初披露");
        assert_eq!(first.previous_date, None);
        assert_eq!(first.since_label, None);

        let second = performance_gap(snap, item_of(snap, song, "2016-04-30"));
        assert_eq!(second.ordinal, 2);
        assert_eq!(second.previous_date.as_deref(), Some("2014-10-05"));
        assert_eq!(second.since_label.as_deref(), Some("1 年 6 か月ぶり"));

        let third = performance_gap(snap, item_of(snap, song, "2022-11-13"));
        assert_eq!(third.ordinal, 3);
        assert_eq!(third.previous_date.as_deref(), Some("2016-04-30"));
        assert_eq!(third.since_label.as_deref(), Some("6 年 6 か月ぶり"));

        let fourth = performance_gap(snap, item_of(snap, song, "2026-09-19"));
        assert_eq!(fourth.ordinal, 4);
        assert_eq!(fourth.ordinal_label, "4 回目");
        assert_eq!(fourth.previous_date.as_deref(), Some("2022-11-13"));
        assert_eq!(fourth.since_label.as_deref(), Some("3 年 10 か月ぶり"));
    }

    /// 回数はスナップショット構築時の `ordinal_by_item` と同じ答えになる
    /// (曲ページの「N 回目」とセトリの札が違う数を出さない)。
    #[test]
    fn ordinals_agree_with_the_snapshot() {
        let snap = bundle_snapshot();
        let mut checked = 0usize;
        for item in (0..snap.setlist_items.len() as u32).step_by(37) {
            if !is_performance(snap, item) {
                continue;
            }
            assert_eq!(
                performance_gap(snap, item).ordinal,
                snap.ordinal_by_item[item as usize],
                "item {} の回数",
                snap.setlist_items[item as usize].id
            );
            checked += 1;
        }
        assert!(checked > 300, "標本が少なすぎる: {checked}");
    }

    /// 絞ると、回数も間隔も**絞った世界のもの**になる (「オケマスを除けば」の軸の足場)。
    #[test]
    fn a_filter_moves_the_count_and_the_interval_together() {
        let snap = bundle_snapshot();
        let song = "765as_初恋_一章_片想いの桜";
        let latest = item_of(snap, song, "2026-09-19");
        // 2022 年の 1 回を数に入れないと、前回は 2016 年・通算 3 回目になる。
        let gap = performance_gap_filtered(snap, latest, |s, i| {
            s.shows[s.setlist_items[i as usize].show as usize].date != "2022-11-13"
        });
        assert_eq!(gap.ordinal, 3);
        assert_eq!(gap.ordinal_label, "3 回目");
        assert_eq!(gap.previous_date.as_deref(), Some("2016-04-30"));
        assert_eq!(gap.since_label.as_deref(), Some("10 年 4 か月ぶり"));

        // 全部外しても自分だけは残る = 初披露。
        let alone = performance_gap_filtered(snap, latest, |_, _| false);
        assert_eq!(alone.ordinal, 1);
        assert!(alone.is_first);
    }

    /// **上映会 (MV 上映会) は披露に数えない。** 初星文化祭 後夜祭は MV を流しただけで、
    /// 数えると『Unhappy Light』が「7 回目」になっていた。セトリには並ぶ。
    #[test]
    fn a_screening_is_not_a_performance() {
        let snap = bundle_snapshot();
        let show = snap.show_index_by_id["sh_L1250"];
        let items = &snap.setlist_items_by_show[show as usize];
        assert!(!items.is_empty(), "上映会のセトリ自体は残る");
        for &item in items {
            assert!(!is_performance(snap, item));
            assert_eq!(snap.ordinal_by_item[item as usize], 0, "上映会の行は何回目も持たない");
            let song = snap.setlist_items[item as usize].song;
            let history = &snap.setlist_items_by_song[song as usize];
            assert!(!history.contains(&item), "曲の披露履歴に入らない");
            assert_eq!(snap.performance_counts[song as usize] as usize, history.len());
            // 残った披露は 1 から欠けずに数えられている。
            let mut ordinals: Vec<u32> =
                history.iter().map(|&i| snap.ordinal_by_item[i as usize]).collect();
            ordinals.sort_unstable();
            assert_eq!(ordinals, (1..=history.len() as u32).collect::<Vec<_>>());
        }
    }

    /// **会場の舞台が無い配信だけのライブは披露に数えない。** 上水流宇宙の
    /// BIRTHDAY ONLINE LIVE 2025 (ASOBI STAGE 配信・LV 会場あり) で歌った
    /// 『ミラーボール・ラブ』が通算 11 回目になっていた。
    #[test]
    fn an_online_only_live_is_not_a_performance() {
        let snap = bundle_snapshot();
        let show = snap.show_index_by_id["sh_L1153"];
        assert_eq!(snap.shows[show as usize].venue_mode.as_deref(), Some("online"));
        for &item in &snap.setlist_items_by_show[show as usize] {
            assert!(!is_performance(snap, item));
            assert_eq!(snap.ordinal_by_item[item as usize], 0);
        }
        // 次の (会場のある) 披露は、配信の 1 回を数えずに 11 回目。
        let next = item_of(snap, "cg_ミラーボールラブ", "2026-07-24");
        assert_eq!(performance_gap(snap, next).ordinal, 11);
        assert_eq!(performance_gap(snap, next).previous_date.as_deref(), Some("2025-04-11"));
        // 名前で引く用途 (このライブで歌われた曲) には残る。
        let song = snap.song_index_by_id["cg_ミラーボールラブ"];
        assert!(snap.all_setlist_items_by_song[song as usize]
            .iter()
            .any(|&i| snap.setlist_items[i as usize].show == show));
    }

    /// 通算回数はカバーでも増えるが、オリメンの回数は本人が歌った披露だけで数える。
    /// 『ミラーボール・ラブ』は 2026 年の YAKUDOU で通算 11 回目だが、そこにオリメンは
    /// いない。2021 年に比奈が歌ったのは比奈にとって 3 回目。
    #[test]
    fn originals_count_only_their_own_singing() {
        let snap = bundle_snapshot();
        let song = "cg_ミラーボールラブ";

        let cover = item_of(snap, song, "2026-07-24");
        let singers = original_singers(snap, cover);
        assert_eq!(singers.original_count, 5);
        assert!(singers.sung.is_empty(), "オリメンが歌っていない行には何も言わない");

        let hina = original_singers(snap, item_of(snap, song, "2021-12-26"));
        assert_eq!(
            hina.sung,
            vec![OriginalSingerOrdinal { name: "比奈".to_string(), ordinal: 3 }]
        );
    }

    /// 同じ日の昼夜公演は「0 か月」= 札を出さない (「同日ぶり」とは言わない)。
    #[test]
    fn same_day_shows_get_no_badge() {
        let snap = bundle_snapshot();
        let same_day = (0..snap.setlist_items.len() as u32)
            .map(|i| (i, performance_gap(snap, i)))
            .find(|(i, g)| {
                g.previous_date.as_deref()
                    == Some(&snap.shows[snap.setlist_items[*i as usize].show as usize].date)
            });
        let (_, gap) = same_day.expect("同日 2 公演で同じ曲を歌った例がある");
        assert_eq!(gap.months_since, Some(0));
        assert_eq!(gap.since_label, None);
        assert!(!gap.is_first);
    }
}


#[cfg(test)]
mod new_performer_debut_tests {
    use super::*;
    use crate::domain::event_detail_queries::PerformerKind;
    use crate::test_support::bundle_snapshot;

    fn item_in(snap: &Snapshot, show_id: &str, song_id: &str) -> u32 {
        let show = snap.show_index_by_id[show_id];
        snap.setlist_items_by_show[show as usize]
            .iter()
            .copied()
            .find(|&i| snap.songs[snap.setlist_items[i as usize].song as usize].id == song_id)
            .unwrap_or_else(|| panic!("{show_id} に {song_id} がある"))
    }

    fn debuts(show_id: &str, song_id: &str) -> Vec<(String, String, PerformerKind)> {
        let snap = bundle_snapshot();
        new_performer_debuts(snap, item_in(snap, show_id, song_id))
            .into_iter()
            .map(|d| (snap.idols[d.idol as usize].name.clone(), d.performer.name, d.performer.kind))
            .collect()
    }

    /// 2022-10-22 (シャニマス 4th DAY1)。成海瑠奈で 8 回歌ってきた曲を、希水しおが初めて歌った。
    #[test]
    fn 声優交代の後任が初めて歌った披露() {
        assert_eq!(
            debuts("sh_L0791", "sc_バベルシティグレイス"),
            vec![("三峰結華".to_string(), "希水しお".to_string(), PerformerKind::Voice)]
        );
        assert_eq!(new_performer_debut_label("希水しお"), "希水しおで初披露");
    }

    /// 翌日の DAY2 は希水しおの 2 回目なので対象外。
    #[test]
    fn 同じ演者の2回目は対象外() {
        assert!(debuts("sh_L0792", "sc_バベルシティグレイス").is_empty());
    }

    /// アイドルとして初めて歌う披露は「新しい演者での初披露」ではない (初歌唱・初披露が言う)。
    #[test]
    fn 初めて歌うアイドルは対象外() {
        // 2018-08-12 の初披露。三峰結華もここが初めて。
        assert!(debuts("sh_L0507", "sc_バベルシティグレイス").is_empty());
        // 舞台の天道輝も、それまで歌ったことの無い曲は対象外。
        assert!(debuts("sh_L0755", "sidem_sunrise_dreamer").is_empty());
    }

    /// 舞台で俳優が歌った。同じ規則で数え、舞台の 2 公演目は同じ俳優の 2 回目。
    #[test]
    fn 舞台の俳優も同じ規則で数える() {
        let first = debuts("sh_L0755", "sidem_drive_a_live");
        assert!(
            first.contains(&("天道輝".to_string(), "加藤良輔".to_string(), PerformerKind::Stage)),
            "{first:?}"
        );
        let second = debuts("sh_L0756", "sidem_drive_a_live");
        assert!(second.iter().all(|(idol, _, _)| idol != "天道輝"), "{second:?}");
    }

    /// 実データで何行当たるか (報告用。件数そのものは固定しない)。
    #[test]
    fn 実データの件数() {
        let snap = bundle_snapshot();
        let (mut voice, mut stage) = (0, 0);
        for item in 0..snap.setlist_items.len() as u32 {
            for d in new_performer_debuts(snap, item) {
                match d.performer.kind {
                    PerformerKind::Voice => voice += 1,
                    PerformerKind::Stage => stage += 1,
                }
            }
        }
        eprintln!("新しい演者での初披露: 声優 {voice} 件 / 舞台 {stage} 件");
        assert!(voice > 0 && stage > 0);
    }
}
