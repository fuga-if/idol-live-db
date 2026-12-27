//! P 活動報告の画像の割り付け: 「〈年〉年のぜんぶ」と「はじめて回収した曲」。
//!
//! どちらも 540×675 の画布に、公演と曲名を入るだけ並べる。曲名の幅は端末の書体で決まるので、
//! 幅だけ端末が測って渡し、どの曲を何行目に置くかはここで決める (iOS と Android で同じ画像にする)。
//! 位置はすべて画布の座標で、文字は基線の高さ。
//!
//! 「ぜんぶ」の公演の行は減らさない。公演が多い年は 2 列にし、それでも多ければ行を詰め、
//! 久しぶりの曲 → 初披露の順に場所を譲る。

/// 中身の左右の端。
const LEFT: f64 = 28.0;
const RIGHT: f64 = 512.0;
/// 公演の一覧の上の端。
const ROWS_TOP: f64 = 106.0;
/// 一番下の曲名の基線 (下の帯の上)。
const LAST_BASELINE: f64 = 621.0;
/// 一覧の下から次の見出しの基線まで。
const HEADING_GAP: f64 = 30.0;
/// 見出しの基線から最初の行の基線まで。
const FIRST_LINE: f64 = 25.0;
/// 久しぶりの曲の行の高さ。
pub const COMEBACK_LINE: f64 = 22.0;
/// 曲名の前のブランドの色の印と、次の曲までの間。
const SONG_MARK: f64 = 9.0;
const SONG_GAP: f64 = 9.0;

/// 「ぜんぶ」の割り付けのうち、公演の数だけで決まる所。
#[derive(uniffi::Record, Clone, Debug, PartialEq)]
pub struct YearOverviewLayout {
    /// 公演の列の数 (1 か 2)。2 列のときは左の列を上から埋める。
    pub columns: u32,
    /// 1 列に入る行の数。
    pub rows_per_column: u32,
    pub row_height: f64,
    pub row_font: f64,
    /// 公演の名前の下に会場を出すか (公演が少ない年だけ)。
    pub shows_venue: bool,
    /// 公演の名前の横に DAY を出すか (2 列のときは出さない)。
    pub shows_day: bool,
    /// 初披露の曲名の大きさと行の高さ。
    pub song_font: f64,
    pub song_line_height: f64,
}

/// 曲名を流し込んだ 1 行。
#[derive(uniffi::Record, Clone, Debug, PartialEq)]
pub struct YearSongLine {
    /// 基線。
    pub y: f64,
    /// 並べる曲 (一覧の添字)。
    pub songs: Vec<u32>,
}

/// 「ぜんぶ」の曲の節の割り付け。出さない節は無し。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Default)]
pub struct YearOverviewSections {
    /// 初披露の見出しの基線。
    pub debut_y: Option<f64>,
    pub debut_lines: Vec<YearSongLine>,
    /// 久しぶりの曲の見出しの基線。行は 25 下から 22 ごと。
    pub comeback_y: Option<f64>,
    /// はじめて回収した曲の見出しの基線 (場所が余ったときだけ)。
    pub collected_y: Option<f64>,
    pub collected_lines: Vec<YearSongLine>,
}

/// 「はじめて回収した曲」の画像の割り付け。
#[derive(uniffi::Record, Clone, Debug, PartialEq)]
pub struct YearCollectedLayout {
    pub font: f64,
    pub groups: Vec<YearCollectedGroupLayout>,
}

/// 「はじめて回収した曲」の画像の、ライブ 1 つ分。
#[derive(uniffi::Record, Clone, Debug, PartialEq)]
pub struct YearCollectedGroupLayout {
    /// ライブの名前の基線。
    pub heading_y: f64,
    pub lines: Vec<YearSongLine>,
}

/// 久しぶりの曲を `n` 曲出すのに要る高さ (前の節の最後の基線から)。
fn comeback_height(n: usize) -> f64 {
    if n == 0 {
        0.0
    } else {
        HEADING_GAP + n as f64 * COMEBACK_LINE
    }
}

/// 公演の行の数から割り付けを決める。返す 2 つ目は、久しぶりの曲を出す数。
pub(crate) fn overview_layout(
    rows: usize,
    has_debuts: bool,
    comebacks: usize,
) -> (YearOverviewLayout, usize) {
    let layout = |columns: usize, per: usize, row_height, row_font, shows_venue, song: (f64, f64)| {
        YearOverviewLayout {
            columns: columns as u32,
            rows_per_column: per as u32,
            row_height,
            row_font,
            shows_venue,
            shows_day: columns == 1,
            song_font: song.0,
            song_line_height: song.1,
        }
    };
    match rows {
        0..=5 => return (layout(1, rows, 52.0, 18.0, true, (15.0, 25.0)), comebacks.min(5)),
        6..=12 => return (layout(1, rows, 24.5, 14.5, false, (13.0, 21.0)), comebacks.min(3)),
        _ => {}
    }
    const FULL: f64 = 23.5;
    const TIGHT: f64 = 17.0;
    let per = rows.div_ceil(2);
    let fit = |debuts: bool, comebacks: usize| {
        let songs = if debuts { HEADING_GAP + FIRST_LINE } else { 0.0 };
        let room = LAST_BASELINE - ROWS_TOP - songs - comeback_height(comebacks);
        (room / per as f64).min(FULL)
    };
    let comebacks = comebacks.min(3);
    let (height, comebacks) = [(has_debuts, comebacks), (has_debuts, 0), (false, 0)]
        .into_iter()
        .map(|(d, c)| (fit(d, c), c))
        .find(|(h, _)| *h >= TIGHT)
        .unwrap_or((fit(false, 0), 0));
    (layout(2, per, height, 12.5 * height / FULL, false, (13.0, 21.0)), comebacks)
}

/// 幅 `width` に左から詰め、`max_lines` 行までに入った添字を行ごとに返す。
fn flow(items: &[(u32, f64)], width: f64, gap: f64, max_lines: usize) -> Vec<Vec<u32>> {
    let mut lines: Vec<Vec<u32>> = Vec::new();
    let mut x = 0.0;
    for &(index, w) in items {
        let w = w.min(width);
        let same_line = !lines.is_empty() && x + w <= width + 0.5;
        if !same_line {
            if lines.len() == max_lines {
                break;
            }
            lines.push(Vec::new());
            x = 0.0;
        }
        if let Some(line) = lines.last_mut() {
            line.push(index);
        }
        x += w + gap;
    }
    lines
}

/// `order` の頭から選べるだけ選び、選んだ曲を元の並びで流し込む。
fn pick_and_flow(widths: &[f64], order: &[u32], width: f64, max_lines: usize) -> Vec<Vec<u32>> {
    if max_lines == 0 {
        return Vec::new();
    }
    let lay = |n: usize| {
        let mut picked: Vec<u32> = order[..n].to_vec();
        picked.sort_unstable();
        let items: Vec<(u32, f64)> =
            picked.iter().map(|&i| (i, widths[i as usize] + SONG_MARK)).collect();
        flow(&items, width, SONG_GAP, max_lines)
    };
    // 入る数の上限 (隙間なく詰めた長さ) から 1 曲ずつ減らす。
    let room = max_lines as f64 * (width + SONG_MARK + SONG_GAP);
    let mut used = 0.0;
    let mut n = order
        .iter()
        .take_while(|&&i| {
            used += widths[i as usize].min(width) + SONG_MARK + SONG_GAP;
            used <= room
        })
        .count()
        .max(1)
        .min(order.len());
    while n > 0 {
        let lines = lay(n);
        if lines.iter().map(Vec::len).sum::<usize>() == n {
            return lines;
        }
        n -= 1;
    }
    Vec::new()
}

/// 曲の並びの順を、画像に入りきらないときに選ぶ順にする。
///
/// 25 曲までは見た順。それより多い年は、担当の曲を 6 曲まで先に選び、残りはライブごとに 1 曲ずつ、
/// 1 年に散らして選ぶ (頭から詰めると年の初めのライブの曲だけになる)。`songs` は (ライブ, 担当の曲か)。
pub(crate) fn pick_order(songs: &[(u32, bool)]) -> Vec<u32> {
    const ALL: usize = 25;
    const OSHI: usize = 6;
    const STRIDE: usize = 3;
    if songs.len() <= ALL {
        return (0..songs.len() as u32).collect();
    }
    let mut order: Vec<u32> =
        (0..songs.len() as u32).filter(|&i| songs[i as usize].1).take(OSHI).collect();
    let mut by_event: Vec<(u32, Vec<u32>)> = Vec::new();
    for (i, &(event, _)) in songs.iter().enumerate() {
        let i = i as u32;
        if order.contains(&i) {
            continue;
        }
        match by_event.iter_mut().find(|(e, _)| *e == event) {
            Some((_, list)) => list.push(i),
            None => by_event.push((event, vec![i])),
        }
    }
    let spread: Vec<usize> =
        (0..STRIDE).flat_map(|s| (s..by_event.len()).step_by(STRIDE)).collect();
    let mut turn = 0;
    while order.len() < songs.len() {
        order.extend(spread.iter().filter_map(|&e| by_event[e].1.get(turn)));
        turn += 1;
    }
    order
}

/// 「ぜんぶ」の曲の節を割り付ける。
///
/// - `debut_widths`: 初披露の曲名の幅 ([`YearOverviewLayout::song_font`] の太字で測る)。
/// - `debut_order`: 選ぶ順 ([`pick_order`])。
/// - `comebacks`: 出す久しぶりの曲の数。
/// - `collected_widths`: はじめて回収した曲の幅 (13 の太字で測る)。初披露・久しぶりに出した曲は入れない。
pub fn year_overview_sections(
    layout: &YearOverviewLayout,
    debut_widths: &[f64],
    debut_order: &[u32],
    comebacks: u32,
    collected_widths: &[f64],
) -> YearOverviewSections {
    let width = RIGHT - LEFT;
    let comebacks = comebacks as usize;
    let mut out = YearOverviewSections::default();
    let mut y = ROWS_TOP + f64::from(layout.rows_per_column) * layout.row_height + HEADING_GAP;
    let lines_from = |first: f64, last: f64, step: f64| {
        if last + 0.01 < first {
            0
        } else {
            ((last - first + 0.01) / step) as usize + 1
        }
    };
    let place = |lines: Vec<Vec<u32>>, first: f64, step: f64| -> Vec<YearSongLine> {
        lines
            .into_iter()
            .enumerate()
            .map(|(i, songs)| YearSongLine { y: first + i as f64 * step, songs })
            .collect()
    };

    let first = y + FIRST_LINE;
    let step = layout.song_line_height;
    let room = lines_from(first, LAST_BASELINE - comeback_height(comebacks), step);
    let debuts = pick_and_flow(debut_widths, debut_order, width, room);
    if !debuts.is_empty() {
        out.debut_y = Some(y);
        y = first + (debuts.len() - 1) as f64 * step + 34.0;
        out.debut_lines = place(debuts, first, step);
    }
    if comebacks > 0 {
        out.comeback_y = Some(y);
        y += FIRST_LINE + comebacks as f64 * COMEBACK_LINE;
    }
    // 残りに 3 行以上入るときだけ、はじめて回収した曲で埋める。
    if y + 60.0 < 640.0 && !collected_widths.is_empty() {
        let heading = y + 9.0;
        let first = heading + 23.0;
        let order: Vec<u32> = (0..collected_widths.len() as u32).collect();
        let lines =
            pick_and_flow(collected_widths, &order, width, lines_from(first, LAST_BASELINE + 5.0, 21.0));
        if !lines.is_empty() {
            out.collected_y = Some(heading);
            out.collected_lines = place(lines, first, 21.0);
        }
    }
    out
}

/// 「はじめて回収した曲」の画像を割り付ける。全部の曲が入るまで文字を小さくする
/// (下限まで小さくしても入らなければ、入る所まで)。
///
/// - `song_counts`: ライブごとの曲の数。
/// - `unit_widths`: 曲名の幅を文字の大きさで割った値 (ライブの順、曲の順に 1 列)。
pub fn year_collected_layout(song_counts: &[u32], unit_widths: &[f64]) -> YearCollectedLayout {
    const TOP: f64 = 70.0;
    const BOTTOM: f64 = 626.0;
    const MAX_FONT: f64 = 17.0;
    const MIN_FONT: f64 = 3.4;
    let width = RIGHT - LEFT;
    let lay = |font: f64| -> (Vec<YearCollectedGroupLayout>, f64) {
        let step = font * 1.52;
        let mut y = TOP + step * 1.05;
        let mut from = 0;
        let mut out = Vec::new();
        let mut last = TOP;
        for &count in song_counts {
            let count = count as usize;
            let items: Vec<(u32, f64)> = (0..count)
                .map(|i| {
                    let unit = unit_widths.get(from + i).copied().unwrap_or(0.0);
                    (i as u32, (unit + 0.62) * font)
                })
                .collect();
            from += count;
            let lines: Vec<YearSongLine> = flow(&items, width, font * 0.6, usize::MAX)
                .into_iter()
                .enumerate()
                .map(|(i, songs)| YearSongLine { y: y + (i + 1) as f64 * step, songs })
                .collect();
            last = lines.last().map_or(y, |l| l.y);
            out.push(YearCollectedGroupLayout { heading_y: y, lines });
            y = last + step * 1.18;
        }
        (out, last)
    };
    let mut font = MAX_FONT;
    let (mut out, mut last) = lay(font);
    while last > BOTTOM && font > MIN_FONT {
        font = (font - 0.1).max(MIN_FONT);
        (out, last) = lay(font);
    }
    for g in &mut out {
        g.lines.retain(|l| l.y <= BOTTOM);
    }
    out.retain(|g| !g.lines.is_empty());
    YearCollectedLayout { font, groups: out }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn picked(lines: &[YearSongLine]) -> Vec<u32> {
        lines.iter().flat_map(|l| l.songs.clone()).collect()
    }

    #[test]
    fn few_shows_get_venues_and_many_get_two_columns() {
        let (two, comebacks) = overview_layout(2, true, 9);
        assert!(two.shows_venue && two.shows_day && two.columns == 1);
        assert_eq!(comebacks, 5);
        let (twelve, comebacks) = overview_layout(12, true, 9);
        assert!(!twelve.shows_venue && twelve.shows_day);
        assert_eq!(comebacks, 3);
        let (thirty, comebacks) = overview_layout(30, true, 9);
        assert_eq!((thirty.columns, thirty.rows_per_column, comebacks), (2, 15, 3));
        assert_eq!(thirty.row_height, 23.5);
        assert!(!thirty.shows_day);
    }

    /// 公演が何行あっても、一覧も曲の節も下の帯に掛からない。
    #[test]
    fn nothing_runs_past_the_footer() {
        for rows in 1..=120usize {
            for comebacks in [0, 1, 9] {
                let (layout, shown) = overview_layout(rows, true, comebacks);
                let rows_end =
                    ROWS_TOP + f64::from(layout.rows_per_column) * layout.row_height;
                assert!(rows_end <= LAST_BASELINE + 0.01, "{rows}: {rows_end}");
                assert!(
                    layout.columns * layout.rows_per_column >= rows as u32,
                    "{rows} 行がぜんぶ載る"
                );
                let widths = vec![110.0; 200];
                let order: Vec<u32> = (0..200).collect();
                let s = year_overview_sections(&layout, &widths, &order, shown as u32, &widths);
                for l in s.debut_lines.iter().chain(&s.collected_lines) {
                    assert!(l.y <= 628.0, "{rows}: {}", l.y);
                }
                if let Some(y) = s.comeback_y {
                    let end = y + FIRST_LINE + (shown as f64 - 1.0) * COMEBACK_LINE;
                    assert!(end <= 628.0, "{rows}: {end}");
                }
                // 普通の数の年は、初披露の曲名が必ず 1 行は出る。
                if rows <= 42 {
                    assert!(s.debut_y.is_some() && !s.debut_lines.is_empty(), "{rows}");
                }
            }
        }
    }

    #[test]
    fn songs_are_shown_in_order_even_when_picked_out_of_order() {
        // 1 行に 4 曲 (100 + 印 9 + 間 9)。選ぶ順の頭の 4 曲が、元の並びで出る。
        let widths = vec![100.0; 10];
        let lines = pick_and_flow(&widths, &[9, 0, 5, 2, 1], 484.0, 1);
        assert_eq!(lines, vec![vec![0, 2, 5, 9]]);
        assert!(pick_and_flow(&widths, &[0], 484.0, 0).is_empty());
        assert!(pick_and_flow(&[], &[], 484.0, 3).is_empty());
        // 幅を超える曲名も 1 行に 1 曲で出す (端末が末尾を省く)。
        assert_eq!(pick_and_flow(&[900.0, 10.0], &[0, 1], 484.0, 2), vec![vec![0], vec![1]]);
    }

    #[test]
    fn a_long_year_is_picked_from_oshi_and_from_every_show() {
        let few: Vec<(u32, bool)> = (0..25).map(|i| (i, true)).collect();
        assert_eq!(pick_order(&few), (0..25).collect::<Vec<u32>>());
        // 6 つのライブに 10 曲ずつ、担当の曲は最後のライブに 1 曲。
        let many: Vec<(u32, bool)> = (0..60).map(|i| (i / 10, i == 55)).collect();
        let order = pick_order(&many);
        assert_eq!(order[0], 55);
        let first_round: std::collections::HashSet<u32> =
            order[1..7].iter().map(|&i| many[i as usize].0).collect();
        assert_eq!(first_round.len(), 6);
        let mut all = order.clone();
        all.sort_unstable();
        assert_eq!(all, (0..60).collect::<Vec<u32>>());
    }

    #[test]
    fn room_left_over_is_filled_with_collected_songs() {
        let (layout, shown) = overview_layout(2, true, 1);
        let s = year_overview_sections(&layout, &[80.0, 90.0], &[0, 1], shown as u32, &[70.0; 200]);
        assert_eq!(picked(&s.debut_lines), vec![0, 1]);
        assert!(s.comeback_y > s.debut_y);
        assert!(s.collected_y > s.comeback_y);
        assert!(s.collected_lines.len() > 3);
    }

    #[test]
    fn collected_image_shrinks_until_every_song_fits() {
        let few = year_collected_layout(&[8], &[7.0; 8]);
        assert_eq!(few.font, 17.0);
        let many = year_collected_layout(&[14; 15], &vec![7.0; 210]);
        assert!(many.font < 12.0 && many.font >= 6.0, "{}", many.font);
        let count: usize = many.groups.iter().flat_map(|g| &g.lines).map(|l| l.songs.len()).sum();
        assert_eq!(count, 210);
        assert!(many.groups.iter().flat_map(|g| &g.lines).all(|l| l.y <= 626.0));
        // 60 公演で 600 曲回収した年も、年末の公演まで全部入る。
        let year = year_collected_layout(&[15; 40], &vec![7.0; 600]);
        assert_eq!(year.groups.len(), 40);
        let count: usize = year.groups.iter().flat_map(|g| &g.lines).map(|l| l.songs.len()).sum();
        assert_eq!(count, 600);
        assert!(year.font >= 3.4, "{}", year.font);
        // 入りきらない数でも、はみ出さない。
        let over = year_collected_layout(&[20; 60], &vec![7.0; 1200]);
        assert!(over.groups.iter().flat_map(|g| &g.lines).all(|l| l.y <= 626.0));
    }
}
