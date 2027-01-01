//! 曲送りとプレイリストの並びの FFI 口。規則は domain::play_queue。

use crate::domain::play_queue::{self as d, PlayQueueOrder};

/// 「前の曲」で鳴らす曲の添字。今の曲の頭出しなら `index` のまま。
#[uniffi::export]
pub fn play_queue_previous_index(index: u32, position_ms: i64) -> u32 {
    d::previous_index(index, position_ms)
}

/// 「次の曲」の添字。最後の曲なら `None`。
#[uniffi::export]
pub fn play_queue_next_index(index: u32, len: u32) -> Option<u32> {
    d::next_index(index, len)
}

/// プレイリストに曲を足した後の並び (既にある曲は足さない)。
#[uniffi::export]
pub fn playlist_append_songs(existing: Vec<String>, adding: Vec<String>) -> Vec<String> {
    d::append_songs(&existing, &adding)
}

/// 曲を 1 つ動かした後の並び。
#[uniffi::export]
pub fn playlist_move_song(ids: Vec<String>, from: u32, to: u32) -> Vec<String> {
    d::move_song(&ids, from, to)
}

/// 再生の並びの `from` の曲を `to` の位置へ動かした後の並び。今の曲は動かせない (`None`)。
#[uniffi::export]
pub fn play_queue_move(len: u32, current: Option<u32>, from: u32, to: u32) -> Option<PlayQueueOrder> {
    d::reorder(len, current, from, to)
}

/// 再生の並びから `at` の曲を外した後の並び。今の曲は外せない (`None`)。
#[uniffi::export]
pub fn play_queue_remove(len: u32, current: Option<u32>, at: u32) -> Option<PlayQueueOrder> {
    d::remove(len, current, at)
}

/// 曲が替わったとき、その曲が並びの何番目か (同じ曲が 2 回あれば、今の位置に近い方)。
#[uniffi::export]
pub fn play_queue_locate(ids: Vec<String>, current: Option<u32>, song_id: String) -> Option<u32> {
    d::locate(&ids, current, &song_id)
}
