//! 運営が X に手で出す「お題の画像」の FFI 面。ロジックは domain::daily_poll_post。
//!
//! 画像を描く・シェアするのは OS 側。ここを通るのは「どのお題を、どの言葉を大きくして並べるか」と
//! 投稿の文だけ。画面を開いたとき・お題を外したときに 1 回ずつ呼ぶ。

use crate::domain::daily_poll_post::{self, DailyPollInput, DailyPollPost};

/// 受付中のお題 (全件) から、画像ごとの行と投稿の文を組む。`removed` は運営が外したお題の ID。
#[uniffi::export]
pub fn daily_poll_post(polls: Vec<DailyPollInput>, removed: Vec<String>, now_ms: i64) -> DailyPollPost {
    daily_poll_post::daily_poll_post(&polls, &removed, now_ms)
}
