//! お題の Good / Bad の FFI 面。規則は domain::poll_reports (決めたことは docs/POLL-REPORTS.md)。

use crate::domain::poll_reports::{self, PollModerationInput, PollModerationView, PollRating, PollRatingTexts};

#[uniffi::export]
pub fn poll_rating_texts() -> PollRatingTexts {
    poll_reports::poll_rating_texts()
}

/// 詳細の Good / Bad・隠したお題の帯・運営の「戻す」 (1 回の描画で 1 回呼ぶ)。
#[uniffi::export]
pub fn poll_moderation_view(input: PollModerationInput) -> PollModerationView {
    poll_reports::poll_moderation_view(&input)
}

/// ボタンを押したあとの Good / Bad (同じほうで外す・違うほうで付け替える)。
#[uniffi::export]
pub fn poll_rating_after_tap(current: Option<PollRating>, tapped: PollRating) -> Option<PollRating> {
    poll_reports::poll_rating_after_tap(current, tapped)
}

/// 一覧に出すか (自分が Bad を付けたお題は外す)。
#[uniffi::export]
pub fn poll_list_shows(reported_by_me: bool) -> bool {
    poll_reports::poll_list_shows(reported_by_me)
}

/// サーバーの my_rating の値 ("good" / "bad")。付けた直後に手元のお題へ書き戻すため。
#[uniffi::export]
pub fn poll_rating_wire(rating: PollRating) -> String {
    rating.wire().into()
}

/// `PUT /polls/:id/rating` の本文。
#[uniffi::export]
pub fn poll_rating_body_json(rating: Option<PollRating>) -> String {
    poll_reports::poll_rating_body_json(rating)
}
