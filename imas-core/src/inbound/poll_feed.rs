//! お題の一覧の 4 つの並びの FFI 面。規則は domain::poll_feed。

use crate::domain::poll_feed::{self, PollFeed, PollFeedOption};
use crate::domain::poll_result_card::PollCardTarget;

/// 開催中の一覧の切り替え (並べる順)。
#[uniffi::export]
pub fn poll_feed_options() -> Vec<PollFeedOption> {
    poll_feed::poll_feed_options()
}

/// 開いたときの並び。
#[uniffi::export]
pub fn poll_feed_default() -> PollFeed {
    poll_feed::poll_feed_default()
}

/// 今日のうち (次の朝 4 時まで、日本時間) に締め切るか。
#[uniffi::export]
pub fn poll_ends_today(ends_at_ms: i64, now_ms: i64) -> bool {
    poll_feed::poll_ends_today(ends_at_ms, now_ms)
}

/// 「本日締切」の行の札 (「14:40 締切」「明日 14:40 締切」「12/27 14:40 締切」)。
#[uniffi::export]
pub fn poll_deadline_badge(ends_at_ms: i64, now_ms: i64) -> String {
    poll_feed::poll_deadline_badge(ends_at_ms, now_ms)
}

/// 結果を公式の X に投稿したお題の札 (「X投稿 12/28」)。運営にだけ出す。
#[uniffi::export]
pub fn poll_x_posted_badge(posted_at_ms: i64) -> String {
    poll_feed::poll_x_posted_badge(posted_at_ms)
}

/// 結果を公式の X に投稿した日時 (「12/28 14:25」)。
#[uniffi::export]
pub fn poll_x_posted_time(posted_at_ms: i64) -> String {
    poll_feed::poll_x_posted_time(posted_at_ms)
}

/// 急上昇の行に添える「2日で14人」。0 人・値が無いときは None。
#[uniffi::export]
pub fn poll_recent_voters_label(recent_voters: Option<u32>) -> Option<String> {
    poll_feed::poll_recent_voters_label(recent_voters)
}

/// 順位を伏せたお題の左に重ねる絵の id (3 つまで)。`keys` は選べる候補で、票の入った候補ではない。
#[uniffi::export]
pub fn poll_face_ids(poll_id: String, target: PollCardTarget, keys: Vec<String>) -> Vec<String> {
    poll_feed::poll_face_ids(&poll_id, target, &keys)
}
