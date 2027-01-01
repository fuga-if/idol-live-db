//! 歌詞の区切りと、歌う人の名前を出す行の FFI 口。規則は domain::lyric_sections。

use crate::domain::lyric_sections::{self as d, LyricPartNameCue, LyricPartRow, LyricRepeatStep, LyricSection};

/// 区切りの並び (`kinds` は各行の種別、`starts` は各行の開始 ms)。
#[uniffi::export]
pub fn lyric_sections(kinds: Vec<String>, starts: Vec<Option<i64>>, duration_ms: i64) -> Vec<LyricSection> {
    d::lyric_sections(&kinds, &starts, duration_ms)
}

/// いま鳴っている所の区切り (`sections` の添字)。
#[uniffi::export]
pub fn lyric_section_at(sections: Vec<LyricSection>, starts: Vec<Option<i64>>, position_ms: i64) -> Option<u32> {
    d::section_at(&sections, &starts, position_ms)
}

/// くり返し中に再生位置を読んだとき、そのまま流すか・戻すか・外すか。
#[uniffi::export]
pub fn lyric_repeat_step(section: LyricSection, position_ms: i64) -> LyricRepeatStep {
    d::repeat_step(&section, position_ms)
}

/// 行ごとの、歌う人の名前の出し方。
#[uniffi::export]
pub fn lyric_part_name_cues(rows: Vec<LyricPartRow>, original_ids: Vec<String>) -> Vec<LyricPartNameCue> {
    d::part_name_cues(&rows, &original_ids)
}
