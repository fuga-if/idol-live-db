//! お題の通報の FFI 面。規則は domain::poll_reports (決めたことは docs/POLL-REPORTS.md)。

use crate::domain::poll_reports::{self, PollModerationInput, PollModerationView, PollReportReason, PollReportTexts};

#[uniffi::export]
pub fn poll_report_reasons() -> Vec<PollReportReason> {
    poll_reports::poll_report_reasons()
}

#[uniffi::export]
pub fn poll_report_texts() -> PollReportTexts {
    poll_reports::poll_report_texts()
}

/// 詳細の通報の印・隠したお題の帯・運営の「戻す」 (1 回の描画で 1 回呼ぶ)。
#[uniffi::export]
pub fn poll_moderation_view(input: PollModerationInput) -> PollModerationView {
    poll_reports::poll_moderation_view(&input)
}

/// 一覧に出すか (自分が通報したお題は外す)。
#[uniffi::export]
pub fn poll_list_shows(reported_by_me: bool) -> bool {
    poll_reports::poll_list_shows(reported_by_me)
}

/// `POST /polls/:id/report` の本文。
#[uniffi::export]
pub fn poll_report_body_json(reason: String) -> String {
    poll_reports::poll_report_body_json(&reason)
}
