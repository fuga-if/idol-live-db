//! 歌詞の区切り (「1番」「サビ」などの `marker` の行から次の区切りまで) と、歌う人の名前を出す行。
//!
//! 再生画面の「くり返す」は区切り 1 つをくり返す。始まりか終わりの時刻が分からない区切りでは出さない
//! (どこへ戻るかを当て推量で決めない)。

use std::collections::BTreeSet;

use crate::domain::lyric_sync::active_line;

/// 最後の区切りは曲の終わりの少し手前で戻す (終わりまで待つと、次の曲へ移ってしまう)。
const LAST_SECTION_LEAD_MS: i64 = 400;
/// 終わりをこれだけ過ぎた所にいたら、利用者が先へ移ったとみなす (再生位置は 0.15 秒ごとに読む)。
const OVERRUN_MS: i64 = 1500;
/// 始まりよりこれだけ前までは、戻した直後の位置のずれとみなす。
const UNDERRUN_MS: i64 = 500;

/// 区切り 1 つ。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct LyricSection {
    /// 区切りの名前の行の添字。
    pub marker: u32,
    /// 区切りの最後の行の次の添字。
    pub end: u32,
    /// くり返すときに戻る位置。終わりも分かるときだけ入る。
    pub repeat_start_ms: Option<i64>,
    /// くり返すときの終わり。
    pub repeat_end_ms: Option<i64>,
    /// 曲の最後の区切り。
    pub is_last: bool,
}

/// 区切りの並び。区切りが 1 つも無い歌詞は空。最初の区切りより前の行はどれにも入らない。
///
/// 始まりは区切りの中で最初に時刻がある行、終わりは次の区切りの始まり (最後は曲の終わり)。
pub fn lyric_sections(kinds: &[String], starts: &[Option<i64>], duration_ms: i64) -> Vec<LyricSection> {
    let markers: Vec<usize> = (0..kinds.len()).filter(|&i| kinds[i] == "marker").collect();
    let begin = |n: usize| {
        let to = markers.get(n + 1).copied().unwrap_or(kinds.len());
        (markers[n]..to).find_map(|i| starts.get(i).copied().flatten())
    };
    (0..markers.len())
        .map(|n| {
            let is_last = n + 1 == markers.len();
            let end = if is_last { (duration_ms > 0).then_some(duration_ms) } else { begin(n + 1) };
            let range = begin(n).zip(end).filter(|(a, b)| a < b);
            LyricSection {
                marker: markers[n] as u32,
                end: markers.get(n + 1).copied().unwrap_or(kinds.len()) as u32,
                repeat_start_ms: range.map(|r| r.0),
                repeat_end_ms: range.map(|r| r.1),
                is_last,
            }
        })
        .collect()
}

/// いま鳴っている所の区切り (`sections` の添字)。今の行がどの区切りに入っているかで決める。
pub fn section_at(sections: &[LyricSection], starts: &[Option<i64>], position_ms: i64) -> Option<u32> {
    let line = active_line(starts, position_ms)?;
    sections.iter().position(|s| (s.marker..s.end).contains(&line)).map(|i| i as u32)
}

/// くり返し中に再生位置を読んだとき、どうするか。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq)]
pub enum LyricRepeatStep {
    /// そのまま流す。
    Play,
    /// 区切りの始まりへ戻す。
    Back,
    /// 利用者が区切りの外へ移った。くり返しを外す。
    Leave,
}

pub fn repeat_step(section: &LyricSection, position_ms: i64) -> LyricRepeatStep {
    let (Some(start), Some(end)) = (section.repeat_start_ms, section.repeat_end_ms) else {
        return LyricRepeatStep::Leave;
    };
    let turn = if section.is_last { (end - LAST_SECTION_LEAD_MS).max(start) } else { end };
    if position_ms < start - UNDERRUN_MS || position_ms >= end + OVERRUN_MS {
        LyricRepeatStep::Leave
    } else if position_ms >= turn {
        LyricRepeatStep::Back
    } else {
        LyricRepeatStep::Play
    }
}

/// 名前を出すか決めるための 1 行。
#[derive(uniffi::Record, Clone, Debug, Default, PartialEq, Eq)]
pub struct LyricPartRow {
    /// `lyric` / `marker` / `blank`。
    pub kind: String,
    pub singers: Vec<String>,
    /// 行の途中で歌う人が替わる。
    pub has_breaks: bool,
}

/// 行の上に出す、歌う人の名前。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq)]
pub enum LyricPartNameCue {
    Hidden,
    /// 歌う人の名前を並べる。
    Names,
    /// 原唱者の全員。「全員」と出す。
    Everyone,
}

/// 行ごとの名前の出し方。前の行と歌う人が替わったときと、区切りの直後だけ出す (毎行くり返さない)。
///
/// 途中で替わる行は必ず出し、その次の行も出す (誰で終わったかを読み手に覚えさせない)。
/// 空行は読み飛ばす。歌う人の入っていない行を挟んだら出し直す。
pub fn part_name_cues(rows: &[LyricPartRow], original_ids: &[String]) -> Vec<LyricPartNameCue> {
    let everyone: BTreeSet<&str> = original_ids.iter().map(String::as_str).collect();
    let mut previous: Option<BTreeSet<&str>> = None;
    rows.iter()
        .map(|row| {
            if row.kind == "blank" {
                return LyricPartNameCue::Hidden;
            }
            let singers: BTreeSet<&str> = row.singers.iter().map(String::as_str).collect();
            if row.kind == "marker" || (singers.is_empty() && !row.has_breaks) {
                previous = None;
                return LyricPartNameCue::Hidden;
            }
            if row.has_breaks {
                previous = None;
                return LyricPartNameCue::Names;
            }
            let same = previous.as_ref() == Some(&singers);
            let cue = if same {
                LyricPartNameCue::Hidden
            } else if everyone.len() > 1 && singers == everyone {
                LyricPartNameCue::Everyone
            } else {
                LyricPartNameCue::Names
            };
            previous = Some(singers);
            cue
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    fn kinds(s: &str) -> Vec<String> {
        s.chars().map(|c| match c { 'm' => "marker", 'b' => "blank", _ => "lyric" }.to_string()).collect()
    }

    fn ranges(sections: &[LyricSection]) -> Vec<(u32, u32, Option<i64>, Option<i64>)> {
        sections.iter().map(|s| (s.marker, s.end, s.repeat_start_ms, s.repeat_end_ms)).collect()
    }

    #[test]
    fn 区切りは次の区切りの始まりまで_最後は曲の終わりまで() {
        let starts = [Some(0), None, Some(1000), Some(4000), None, None, Some(9000)];
        let sections = lyric_sections(&kinds("lmllbml"), &starts, 20_000);
        assert_eq!(ranges(&sections), vec![(1, 5, Some(1000), Some(9000)), (5, 7, Some(9000), Some(20_000))]);
        // 最初の区切りより前は、どの区切りでもない。
        assert_eq!(section_at(&sections, &starts, 500), None);
        assert_eq!(section_at(&sections, &starts, 4500), Some(0));
        assert_eq!(section_at(&sections, &starts, 9000), Some(1));
    }

    #[test]
    fn 時刻が欠けた区切りは_くり返せない() {
        // 2 つ目の区切りに時刻が無い: 1 つ目は終わりが、2 つ目は始まりが分からない。
        let starts = [None, Some(1000), None, None, None, Some(9000)];
        let sections = lyric_sections(&kinds("mlmlml"), &starts, 20_000);
        assert_eq!(
            ranges(&sections),
            vec![(0, 2, None, None), (2, 4, None, None), (4, 6, Some(9000), Some(20_000))]
        );
        // 曲の長さが分からなければ最後もくり返せない。
        assert_eq!(lyric_sections(&kinds("ml"), &[None, Some(5)], 0)[0].repeat_start_ms, None);
        // 時刻が前後している。
        assert_eq!(lyric_sections(&kinds("mlml"), &[None, Some(900), None, Some(100)], 2000)[0].repeat_start_ms, None);
    }

    #[test]
    fn 区切りが1つも無い歌詞は空() {
        assert!(lyric_sections(&kinds("lbl"), &[Some(1), None, Some(2)], 1000).is_empty());
        assert!(lyric_sections(&[], &[], 1000).is_empty());
    }

    #[test]
    fn くり返しは終わりで戻し_外へ移ったら外す() {
        let starts = [None, Some(10_000), None, Some(30_000)];
        let sections = lyric_sections(&kinds("mlml"), &starts, 60_000);
        let step = |n: usize, ms: i64| repeat_step(&sections[n], ms);
        assert_eq!(step(0, 9_600), LyricRepeatStep::Play);
        assert_eq!(step(0, 29_999), LyricRepeatStep::Play);
        assert_eq!(step(0, 30_000), LyricRepeatStep::Back);
        assert_eq!(step(0, 31_499), LyricRepeatStep::Back);
        assert_eq!(step(0, 31_500), LyricRepeatStep::Leave);
        assert_eq!(step(0, 9_000), LyricRepeatStep::Leave);
        // 最後の区切りは曲が終わる前に戻す。
        assert_eq!(step(1, 59_599), LyricRepeatStep::Play);
        assert_eq!(step(1, 59_600), LyricRepeatStep::Back);
    }

    fn row(kind: &str, singers: &[&str], has_breaks: bool) -> LyricPartRow {
        LyricPartRow { kind: kind.into(), singers: singers.iter().map(|s| s.to_string()).collect(), has_breaks }
    }

    #[test]
    fn 名前は替わったときと_区切りの直後と_途中で替わる行だけ() {
        use LyricPartNameCue::*;
        let rows = [
            row("lyric", &["a"], false),
            row("lyric", &["a"], false),
            row("blank", &[], false),
            row("lyric", &["a"], false),
            row("marker", &[], false),
            row("lyric", &["a"], false),
            row("lyric", &["a", "b"], false),
            row("lyric", &["b", "a"], false),
            row("lyric", &["a", "b", "c"], false),
            row("lyric", &["a"], true),
            row("lyric", &["a"], false),
            row("lyric", &[], false),
            row("lyric", &["a"], false),
        ];
        let originals: Vec<String> = ["c", "a", "b"].map(String::from).to_vec();
        assert_eq!(
            part_name_cues(&rows, &originals),
            vec![
                Names, Hidden, Hidden, Hidden, Hidden, Names, Names, Hidden, Everyone, Names, Names, Hidden, Names
            ]
        );
    }
}
