//! ファンアートの FFI 面。規則は [`crate::domain::fanart`]。

use crate::domain::fanart::{
    self as domain, FanartArtistCheck, FanartArtistInput, FanartArtistIssue, FanartBoardLayout, FanartDraftCheck,
    FanartDraftInput, FanartDraftIssue, FanartImagePlan, FanartImageProblem, FanartReportReasonInfo, FanartStatusInfo,
    FanartTileInput, FanartUploadLimits,
};

/// 選んだ絵の大きさから、描き直す大きさ (本体・縮小画像) を決める。受け付けない絵は理由。
#[uniffi::export]
pub fn fanart_image_plan(width: u32, height: u32) -> FanartImagePlan {
    domain::image_plan(width, height)
}

/// 受け付けない絵の理由の文。
#[uniffi::export]
pub fn fanart_image_problem_message(problem: FanartImageProblem) -> String {
    domain::image_problem_message(&problem)
}

/// 送るときの上限 (バイト)・画質の段・指紋の大きさ。
#[uniffi::export]
pub fn fanart_upload_limits() -> FanartUploadLimits {
    domain::upload_limits()
}

/// 9×8 の灰色の画素から見た目の指紋 (16 桁の hex)。数が合わなければ None。
#[uniffi::export]
pub fn fanart_dhash(gray: Vec<u8>) -> Option<String> {
    domain::dhash(&gray)
}

/// 投稿の入力を整えて調べる。
#[uniffi::export]
pub fn fanart_check_draft(input: FanartDraftInput) -> FanartDraftCheck {
    domain::check_draft(&input)
}

/// 投稿の入力の注意の文。
#[uniffi::export]
pub fn fanart_draft_issue_message(issue: FanartDraftIssue) -> String {
    domain::draft_issue_message(&issue)
}

/// 作者登録の入力を整えて調べる。
#[uniffi::export]
pub fn fanart_check_artist(input: FanartArtistInput) -> FanartArtistCheck {
    domain::check_artist(&input)
}

/// 作者登録の注意の文。
#[uniffi::export]
pub fn fanart_artist_issue_message(issue: FanartArtistIssue) -> String {
    domain::artist_issue_message(&issue)
}

/// 一覧の石垣 (列ごとの並び)。見ない作者の絵は外す。
#[uniffi::export]
pub fn fanart_board_layout(tiles: Vec<FanartTileInput>, blocked_artist_ids: Vec<String>, column_count: u32) -> FanartBoardLayout {
    domain::board_layout(&tiles, &blocked_artist_ids, column_count)
}

/// 見ない作者の絵を外して先頭から `limit` 枚 (詳細の段)。
#[uniffi::export]
pub fn fanart_visible_indices(tiles: Vec<FanartTileInput>, blocked_artist_ids: Vec<String>, limit: u32) -> Vec<u32> {
    domain::visible_indices(&tiles, &blocked_artist_ids, limit)
}

/// 自分の投稿の状態の札と説明。
#[uniffi::export]
pub fn fanart_status_info(status: String, hold_reason: Option<String>) -> FanartStatusInfo {
    domain::status_info(&status, hold_reason.as_deref())
}

/// 投稿した直後の文。
#[uniffi::export]
pub fn fanart_posted_message(status: String) -> String {
    domain::posted_message(&status)
}

/// 通報の理由 (並び順どおり)。
#[uniffi::export]
pub fn fanart_report_reasons() -> Vec<FanartReportReasonInfo> {
    domain::report_reasons()
}

/// 公開した時刻 (UTC) を日本の日付 (`2026年11月20日`) に。
#[uniffi::export]
pub fn fanart_display_date(published_at: String) -> Option<String> {
    domain::display_date(&published_at)
}

/// 元の投稿へのボタンの文言 (「pixiv で元の投稿を見る」)。
#[uniffi::export]
pub fn fanart_source_title(url: String) -> String {
    domain::source_title(&url)
}
