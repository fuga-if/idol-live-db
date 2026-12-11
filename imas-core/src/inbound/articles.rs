//! 記事 (用語辞典) の FFI 面。規則は domain::articles (読み方は imas-article)。

use crate::domain::articles::{
    self, Article, ArticleBlockView, ArticleDraft, ArticleHistoryPage, ArticleIndexEntry, ArticleIndexInput, ArticleIndexView,
    ArticleDiffLine, ArticleLinks, ArticleOp, ArticleRequest, ArticleSaveOutcome,
};

/// 本文を描く形にする (決して失敗しない)。
#[uniffi::export]
pub fn article_blocks(markdown: String) -> Vec<ArticleBlockView> {
    articles::article_blocks(&markdown)
}

/// 書き始めるときの見出しのひな形。
#[uniffi::export]
pub fn article_template(target_type: String) -> String {
    articles::article_template(&target_type)
}

#[uniffi::export]
pub fn article_initial_ai_notice() -> String {
    articles::article_initial_ai_notice()
}

/// まだ記事が無いときの見出し。
#[uniffi::export]
pub fn article_empty_title(target_type: String) -> String {
    articles::article_empty_title(&target_type)
}

/// API へ送る 1 回ぶん。
#[uniffi::export]
pub fn article_request(op: ArticleOp) -> ArticleRequest {
    articles::article_request(&op)
}

#[uniffi::export]
pub fn article_from_json(json: String) -> Option<Article> {
    articles::article_from_json(&json)
}

#[uniffi::export]
pub fn article_history_from_json(json: String) -> Option<ArticleHistoryPage> {
    articles::article_history_from_json(&json)
}

#[uniffi::export]
pub fn article_revision_markdown_from_json(json: String) -> Option<String> {
    articles::article_revision_markdown_from_json(&json)
}

#[uniffi::export]
pub fn article_links_from_json(json: String) -> Option<ArticleLinks> {
    articles::article_links_from_json(&json)
}

#[uniffi::export]
pub fn article_index_from_json(json: String) -> Option<Vec<ArticleIndexEntry>> {
    articles::article_index_from_json(&json)
}

#[uniffi::export]
pub fn article_wanted_from_json(json: String) -> Option<Vec<String>> {
    articles::article_wanted_from_json(&json)
}

#[uniffi::export]
pub fn article_draft_from_json(json: String) -> Option<ArticleDraft> {
    articles::article_draft_from_json(&json)
}

/// 保存・戻しの応答 (HTTP の番号と本文) を結果にする。
#[uniffi::export]
pub fn article_save_outcome(status: u16, response_json: String) -> ArticleSaveOutcome {
    articles::article_save_outcome(status, &response_json)
}

/// 索引を五十音の行で区切って並べる。
#[uniffi::export]
pub fn article_index(entries: Vec<ArticleIndexInput>) -> ArticleIndexView {
    articles::article_index(entries)
}

/// 本文を見たまま編集の画面に渡す JSON にする。
#[uniffi::export]
pub fn article_editor_json(markdown: String) -> String {
    articles::article_editor_json(&markdown)
}

/// 見たまま編集の画面の JSON を、保存する Markdown にする。
#[uniffi::export]
pub fn article_markdown_from_editor_json(json: String) -> String {
    articles::article_markdown_from_editor_json(&json)
}

/// 前の版から今の版への違い (まとまりごと)。
#[uniffi::export]
pub fn article_diff(old_markdown: String, new_markdown: String) -> Vec<ArticleDiffLine> {
    articles::article_diff(&old_markdown, &new_markdown)
}

/// 言葉のページの id (言葉をそろえた形)。ページにできない言葉は None。
#[uniffi::export]
pub fn article_term_id(word: String) -> Option<String> {
    articles::article_term_id(&word)
}
