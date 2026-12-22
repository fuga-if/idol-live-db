//! お題のひとことの FFI 面。規則は domain::poll_comments (決めたことは docs/POLL-COMMENTS.md)。

use crate::domain::poll_comments::{
    self, PollComment, PollCommentDraftView, PollCommentInlineInput, PollCommentInlineView, PollCommentTop, PollCommentLikeResult, PollCommentLimits, PollCommentMine, PollCommentOp, PollCommentPage,
    PollCommentRejection, PollCommentReportReason, PollCommentRequest, PollCommentSectionInput, PollCommentSectionView,
    PollCommentSortOption, PollCommentTexts,
};

/// API へ送る 1 回ぶん (メソッド・パス・問い合わせ・本文)。
#[uniffi::export]
pub fn poll_comment_request(op: PollCommentOp) -> PollCommentRequest {
    poll_comments::poll_comment_request(&op)
}

#[uniffi::export]
pub fn poll_comment_page_from_json(json: String) -> Option<PollCommentPage> {
    poll_comments::poll_comment_page_from_json(&json)
}

#[uniffi::export]
pub fn poll_comment_top_from_json(json: String) -> Option<PollCommentTop> {
    poll_comments::poll_comment_top_from_json(&json)
}

/// ランキングの行の下に置く 1 件と「ほかN件」(投票先ごと)。
#[uniffi::export]
pub fn poll_comment_inline(input: PollCommentInlineInput) -> PollCommentInlineView {
    poll_comments::poll_comment_inline(&input)
}

/// 投票した行の真下に、書く欄を開いてよいか。
#[uniffi::export]
pub fn poll_comment_can_compose_inline(mine: Option<PollCommentMine>) -> bool {
    poll_comments::poll_comment_can_compose_inline(mine.as_ref())
}

/// 投票先で絞った一覧の題。
#[uniffi::export]
pub fn poll_comment_entity_list_title(name: String, total: u32) -> String {
    poll_comments::poll_comment_entity_list_title(&name, total)
}

#[uniffi::export]
pub fn poll_comment_mine_from_json(json: String) -> Option<PollCommentMine> {
    poll_comments::poll_comment_mine_from_json(&json)
}

#[uniffi::export]
pub fn poll_comment_written_from_json(json: String) -> Option<PollComment> {
    poll_comments::poll_comment_written_from_json(&json)
}

#[uniffi::export]
pub fn poll_comment_like_from_json(json: String) -> Option<PollCommentLikeResult> {
    poll_comments::poll_comment_like_from_json(&json)
}

/// 断られた応答 (HTTP の番号と本文) を、出す言葉と下線の手がかりにする。
#[uniffi::export]
pub fn poll_comment_rejection(status: u16, response_json: String, sent_body: String) -> PollCommentRejection {
    poll_comments::poll_comment_rejection(status, &response_json, &sent_body)
}

/// 書いている本文の字数・✓ を押せるか・下線と言葉。
#[uniffi::export]
pub fn poll_comment_draft(body: String, rejection: Option<PollCommentRejection>) -> PollCommentDraftView {
    poll_comments::poll_comment_draft(&body, rejection.as_ref())
}

/// 詳細の区画・一覧の行と書く入口 (1 回の描画で 1 回呼ぶ)。
#[uniffi::export]
pub fn poll_comment_section(input: PollCommentSectionInput) -> PollCommentSectionView {
    poll_comments::poll_comment_section(&input)
}

#[uniffi::export]
pub fn poll_comment_default_entity(mine: PollCommentMine) -> Option<String> {
    poll_comments::poll_comment_default_entity(&mine)
}

#[uniffi::export]
pub fn poll_comment_sort_options() -> Vec<PollCommentSortOption> {
    poll_comments::poll_comment_sort_options()
}

#[uniffi::export]
pub fn poll_comment_report_reasons() -> Vec<PollCommentReportReason> {
    poll_comments::poll_comment_report_reasons()
}

#[uniffi::export]
pub fn poll_comment_texts() -> PollCommentTexts {
    poll_comments::poll_comment_texts()
}

#[uniffi::export]
pub fn poll_comment_limits() -> PollCommentLimits {
    poll_comments::poll_comment_limits()
}
