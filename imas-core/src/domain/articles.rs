//! 記事 (用語辞典) の規則。読み物の描き方・API の呼び方・応答の読み方・索引の並べ方。
//!
//! 本文は imas-article の絞った Markdown (`Syntax::GLOSSARY`)。読み方はあちらにだけあり、
//! ここは画面が描く形 ([`ArticleBlockView`]) に移すだけ。iOS / Android はこれを描くだけで、
//! 本文を自分で読まない (書き方の解釈が端末ごとに割れないように)。
//!
//! API は imas-live-api の routes/articles.ts (書き込みは登録ユーザーだけ・Wiki と同じ自治)。

use serde::Deserialize;

use crate::domain::display_language::{tr, trf};
use crate::domain::kana_row::{kana_row_label, kana_sort_key};

/// 記事を持てる対象の種類 (API の target_type)。
pub const ARTICLE_TARGET_TYPES: [&str; 8] = ["song_tag", "idol_tag", "unit_tag", "song", "idol", "unit", "event", "term"];

/// 版の一覧の 1 回ぶんの件数。
pub const ARTICLE_HISTORY_PAGE: u32 = 30;

// ---------------------------------------------------------------------------
// 描く形
// ---------------------------------------------------------------------------

/// 段落の中の 1 区切り。リンクなら行き先 (種類と id) を持つ。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct ArticleRunView {
    pub text: String,
    pub link_kind: Option<String>,
    pub link_id: Option<String>,
}

#[derive(uniffi::Enum, Clone, Debug, PartialEq, Eq)]
pub enum ArticleBlockView {
    Heading { text: String },
    Paragraph { runs: Vec<ArticleRunView> },
    /// 箇条書き。名前を `List` にしないのは、Kotlin の生成コードで `List<…>` の型と取り違えるため。
    Bullets { items: Vec<Vec<ArticleRunView>> },
}

fn runs(inlines: &[imas_article::Inline]) -> Vec<ArticleRunView> {
    inlines
        .iter()
        .map(|i| match i {
            imas_article::Inline::Text(t) | imas_article::Inline::Strong(t) => {
                ArticleRunView { text: t.clone(), link_kind: None, link_id: None }
            }
            imas_article::Inline::Link { text, kind, id } => {
                ArticleRunView { text: text.clone(), link_kind: Some(kind.clone()), link_id: Some(id.clone()) }
            }
        })
        .collect()
}

/// 本文を描く形にする。決して失敗しない (分からない書き方は文字のまま)。
pub fn article_blocks(markdown: &str) -> Vec<ArticleBlockView> {
    imas_article::parse(markdown, imas_article::Syntax::GLOSSARY)
        .blocks
        .iter()
        .filter_map(|b| match b {
            imas_article::Block::Heading(t) => Some(ArticleBlockView::Heading { text: t.clone() }),
            imas_article::Block::Paragraph(i) | imas_article::Block::Quote(i) => {
                Some(ArticleBlockView::Paragraph { runs: runs(i) })
            }
            imas_article::Block::List(items) => {
                Some(ArticleBlockView::Bullets { items: items.iter().map(|i| runs(i)).collect() })
            }
            // 大見出し・寄せはノートだけ (用語辞典の読み方は作らない)。
            imas_article::Block::Rule
            | imas_article::Block::Embed(_)
            | imas_article::Block::LargeHeading(_)
            | imas_article::Block::Aligned { .. } => None,
        })
        .collect()
}

/// 書き始めるときの見出しのひな形 (2026-12-01 fuga 確定)。消しても足してもよい。
pub fn article_template(target_type: &str) -> String {
    let headings: &[&str] = match target_type {
        "song_tag" | "idol_tag" | "unit_tag" => &["概要", "由来", "使われ方", "付ける目安", "余談"],
        "term" => &["概要", "由来", "使われ方", "余談"],
        "song" => &["概要", "曲の背景", "ライブでの見どころ", "余談"],
        "idol" => &["概要", "人物像", "関係の深いアイドル", "余談"],
        "unit" => &["概要", "ユニットの成り立ち", "見どころ", "余談"],
        "event" => &["概要", "見どころ", "余談"],
        _ => &["概要"],
    };
    let mut s = headings.iter().map(|h| format!("## {h}\n\n")).collect::<String>();
    s.truncate(s.trim_end().len());
    s.push('\n');
    s
}

/// 言葉のページの id (言葉をそろえた形)。ページにできない言葉 (空・40 字超・改行や [ ] 入り) は None。
pub fn article_term_id(word: &str) -> Option<String> {
    imas_article::term_id(word)
}

/// 今の版が AI の最初の版のままのとき、記事の頭に出す案内。
pub fn article_initial_ai_notice() -> String {
    tr("この記事は AI が書いた最初の版のままです。間違いや足りないところがあれば、編集して直してください。").into()
}

/// まだ記事が無いときの見出し (「この曲の記事はまだありません」)。対象の種類で呼び方を変える。
pub fn article_empty_title(target_type: &str) -> String {
    let what = match target_type {
        "song" => tr("この曲"),
        "idol" => tr("このアイドル"),
        "unit" => tr("このユニット"),
        "event" => tr("このライブ"),
        "song_tag" | "idol_tag" | "unit_tag" => tr("このタグ"),
        _ => tr("この言葉"),
    };
    trf("{what}の記事はまだありません", &[("what", &what)])
}

/// 版の一覧に出す書き手の名前。
pub fn article_editor_label(editor_name: Option<String>, is_ai: bool) -> String {
    if is_ai {
        return tr("最初の記事（AI）").into();
    }
    match editor_name {
        Some(n) if !n.trim().is_empty() => n,
        _ => tr("名前のない人").into(),
    }
}

/// 版の一覧に出す字数の増減 (「+12 字」「−3 字」「±0」)。
pub fn article_char_delta_label(delta: i64) -> String {
    match delta {
        0 => "±0".into(),
        d if d > 0 => trf("+{d} 字", &[("d", &d)]),
        d => trf("−{n} 字", &[("n", &-d)]),
    }
}

// ---------------------------------------------------------------------------
// API の呼び方
// ---------------------------------------------------------------------------

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct ArticleTarget {
    pub target_type: String,
    pub target_id: String,
}

#[derive(uniffi::Enum, Clone, Debug, PartialEq, Eq)]
pub enum ArticleOp {
    Get { target: ArticleTarget },
    History { target: ArticleTarget, before: Option<u64> },
    Revision { target: ArticleTarget, revision_id: u64 },
    Links { target: ArticleTarget },
    Save { target: ArticleTarget, markdown: String, summary: Option<String>, base_revision_id: Option<u64> },
    Revert { target: ArticleTarget, revision_id: u64, base_revision_id: Option<u64> },
    Index { target_type: String },
    Wanted { target_type: String },
    DraftGet { target: ArticleTarget },
    DraftPut { target: ArticleTarget, markdown: String, base_revision_id: Option<u64> },
    DraftDelete { target: ArticleTarget },
    MyDrafts,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct ArticleQuery {
    pub name: String,
    pub value: String,
}

/// API へ送る 1 回ぶん。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct ArticleRequest {
    pub method: String,
    pub path: String,
    pub query: Vec<ArticleQuery>,
    pub json_body: Option<String>,
    /// サインインの印を付けて送るか。
    pub authorized: bool,
}

fn seg(s: &str) -> String {
    let mut out = String::new();
    for b in s.bytes() {
        if b.is_ascii_alphanumeric() || b == b'-' || b == b'_' || b == b'.' {
            out.push(b as char);
        } else {
            out.push_str(&format!("%{b:02X}"));
        }
    }
    out
}

fn base(t: &ArticleTarget) -> String {
    format!("/articles/{}/{}", seg(&t.target_type), seg(&t.target_id))
}

pub fn article_request(op: &ArticleOp) -> ArticleRequest {
    let req = |method: &str, path: String, json_body: Option<serde_json::Value>, authorized: bool| ArticleRequest {
        method: method.into(),
        path,
        query: vec![],
        json_body: json_body.map(|v| v.to_string()),
        authorized,
    };
    let q = |name: &str, value: String| ArticleQuery { name: name.into(), value };
    match op {
        ArticleOp::Get { target } => req("GET", base(target), None, false),
        ArticleOp::History { target, before } => ArticleRequest {
            query: before.map(|b| vec![q("before", b.to_string())]).unwrap_or_default(),
            ..req("GET", format!("{}/history", base(target)), None, false)
        },
        ArticleOp::Revision { target, revision_id } => {
            req("GET", format!("{}/revisions/{revision_id}", base(target)), None, false)
        }
        ArticleOp::Links { target } => req("GET", format!("{}/links", base(target)), None, false),
        ArticleOp::Save { target, markdown, summary, base_revision_id } => req(
            "PUT",
            base(target),
            Some(serde_json::json!({ "markdown": markdown, "summary": summary, "baseRevisionId": base_revision_id })),
            true,
        ),
        ArticleOp::Revert { target, revision_id, base_revision_id } => req(
            "POST",
            format!("{}/revert", base(target)),
            Some(serde_json::json!({ "revisionId": revision_id, "baseRevisionId": base_revision_id })),
            true,
        ),
        ArticleOp::Index { target_type } => ArticleRequest {
            query: vec![q("type", target_type.clone())],
            ..req("GET", "/articles".into(), None, false)
        },
        ArticleOp::Wanted { target_type } => ArticleRequest {
            query: vec![q("type", target_type.clone())],
            ..req("GET", "/articles/wanted".into(), None, false)
        },
        ArticleOp::DraftGet { target } => req("GET", format!("{}/draft", base(target)), None, true),
        ArticleOp::DraftPut { target, markdown, base_revision_id } => req(
            "PUT",
            format!("{}/draft", base(target)),
            Some(serde_json::json!({ "markdown": markdown, "baseRevisionId": base_revision_id })),
            true,
        ),
        ArticleOp::DraftDelete { target } => req("DELETE", format!("{}/draft", base(target)), None, true),
        ArticleOp::MyDrafts => req("GET", "/me/article-drafts".into(), None, true),
    }
}

// ---------------------------------------------------------------------------
// 応答の読み方
// ---------------------------------------------------------------------------

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct Article {
    pub target_type: String,
    pub target_id: String,
    pub revision_id: u64,
    pub markdown: String,
    pub preview: Option<String>,
    pub is_initial_ai: bool,
    pub revision_count: u32,
    pub editor_count: u32,
    pub updated_at: String,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct WireArticle {
    target_type: String,
    target_id: String,
    revision_id: Option<u64>,
    markdown: Option<String>,
    preview: Option<String>,
    #[serde(default)]
    is_initial_ai: bool,
    #[serde(default)]
    revision_count: u32,
    #[serde(default)]
    editor_count: u32,
    #[serde(default)]
    updated_at: String,
}

impl WireArticle {
    fn into_article(self) -> Option<Article> {
        Some(Article {
            target_type: self.target_type,
            target_id: self.target_id,
            revision_id: self.revision_id?,
            markdown: self.markdown?,
            preview: self.preview,
            is_initial_ai: self.is_initial_ai,
            revision_count: self.revision_count,
            editor_count: self.editor_count,
            updated_at: self.updated_at,
        })
    }
}

#[derive(Deserialize)]
struct WireArticleEnvelope {
    article: Option<WireArticle>,
}

/// `{ article }` の応答 (GET・保存・戻し・409)。記事が無ければ None。
pub fn article_from_json(json: &str) -> Option<Article> {
    serde_json::from_str::<WireArticleEnvelope>(json).ok()?.article?.into_article()
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct ArticleRevision {
    pub id: u64,
    pub created_at: String,
    /// 出す書き手の名前 ([`article_editor_label`] を通したもの)。
    pub editor_label: String,
    pub is_ai: bool,
    pub summary: Option<String>,
    pub char_count: u32,
    pub char_delta_label: String,
    pub reverted_from: Option<u64>,
    pub hidden: bool,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct ArticleHistoryPage {
    pub revisions: Vec<ArticleRevision>,
    pub next_before: Option<u64>,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct WireRevision {
    id: u64,
    created_at: String,
    editor_name: Option<String>,
    #[serde(default)]
    is_ai: bool,
    summary: Option<String>,
    #[serde(default)]
    char_count: u32,
    #[serde(default)]
    char_delta: i64,
    reverted_from: Option<u64>,
    #[serde(default)]
    hidden: bool,
}

#[derive(Deserialize)]
struct WireHistory {
    revisions: Vec<WireRevision>,
    next: Option<u64>,
}

pub fn article_history_from_json(json: &str) -> Option<ArticleHistoryPage> {
    let w: WireHistory = serde_json::from_str(json).ok()?;
    Some(ArticleHistoryPage {
        revisions: w
            .revisions
            .into_iter()
            .map(|r| ArticleRevision {
                id: r.id,
                created_at: r.created_at,
                editor_label: article_editor_label(r.editor_name, r.is_ai),
                is_ai: r.is_ai,
                summary: r.summary,
                char_count: r.char_count,
                char_delta_label: article_char_delta_label(r.char_delta),
                reverted_from: r.reverted_from,
                hidden: r.hidden,
            })
            .collect(),
        next_before: w.next,
    })
}

/// ある版の本文 (違いを見る用)。
pub fn article_revision_markdown_from_json(json: &str) -> Option<String> {
    #[derive(Deserialize)]
    struct W {
        markdown: String,
    }
    serde_json::from_str::<W>(json).ok().map(|w| w.markdown)
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct ArticleLinkEntry {
    pub target_type: String,
    pub target_id: String,
    pub preview: Option<String>,
    /// 2 ホップ (同じ先へのリンク) のとき、共有している行き先の数。
    pub shared: Option<u32>,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct ArticleLinks {
    pub linked_from: Vec<ArticleLinkEntry>,
    pub related: Vec<ArticleLinkEntry>,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct WireLinkEntry {
    target_type: String,
    target_id: String,
    preview: Option<String>,
    shared: Option<u32>,
}

impl From<WireLinkEntry> for ArticleLinkEntry {
    fn from(w: WireLinkEntry) -> Self {
        ArticleLinkEntry { target_type: w.target_type, target_id: w.target_id, preview: w.preview, shared: w.shared }
    }
}

pub fn article_links_from_json(json: &str) -> Option<ArticleLinks> {
    #[derive(Deserialize)]
    #[serde(rename_all = "camelCase")]
    struct W {
        linked_from: Vec<WireLinkEntry>,
        related: Vec<WireLinkEntry>,
    }
    let w: W = serde_json::from_str(json).ok()?;
    Some(ArticleLinks {
        linked_from: w.linked_from.into_iter().map(Into::into).collect(),
        related: w.related.into_iter().map(Into::into).collect(),
    })
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct ArticleIndexEntry {
    pub target_id: String,
    pub preview: Option<String>,
    pub is_initial_ai: bool,
}

/// `GET /articles?type=` の応答 (記事のある対象)。
pub fn article_index_from_json(json: &str) -> Option<Vec<ArticleIndexEntry>> {
    #[derive(Deserialize)]
    #[serde(rename_all = "camelCase")]
    struct E {
        target_id: String,
        preview: Option<String>,
        #[serde(default)]
        is_initial_ai: bool,
    }
    #[derive(Deserialize)]
    struct W {
        articles: Vec<E>,
    }
    let w: W = serde_json::from_str(json).ok()?;
    Some(
        w.articles
            .into_iter()
            .map(|e| ArticleIndexEntry { target_id: e.target_id, preview: e.preview, is_initial_ai: e.is_initial_ai })
            .collect(),
    )
}

/// `GET /articles/wanted` の応答 (リンクはあるが記事の無い対象の id)。
pub fn article_wanted_from_json(json: &str) -> Option<Vec<String>> {
    #[derive(Deserialize)]
    #[serde(rename_all = "camelCase")]
    struct E {
        target_id: String,
    }
    #[derive(Deserialize)]
    struct W {
        wanted: Vec<E>,
    }
    Some(serde_json::from_str::<W>(json).ok()?.wanted.into_iter().map(|e| e.target_id).collect())
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct ArticleDraft {
    pub markdown: String,
    pub base_revision_id: Option<u64>,
    pub updated_at: String,
}

/// `{ draft }` の応答。下書きが無ければ None。
pub fn article_draft_from_json(json: &str) -> Option<ArticleDraft> {
    #[derive(Deserialize)]
    #[serde(rename_all = "camelCase")]
    struct D {
        markdown: String,
        base_revision_id: Option<u64>,
        updated_at: String,
    }
    #[derive(Deserialize)]
    struct W {
        draft: Option<D>,
    }
    let d = serde_json::from_str::<W>(json).ok()?.draft?;
    Some(ArticleDraft { markdown: d.markdown, base_revision_id: d.base_revision_id, updated_at: d.updated_at })
}

/// 保存・戻しの結果。
#[derive(uniffi::Enum, Clone, Debug, PartialEq, Eq)]
pub enum ArticleSaveOutcome {
    Saved { article: Article },
    /// 先に誰かが書き換えていた。今の版を見せて、見比べて直してもらう (下書きは残る)。
    Conflict { current: Option<Article> },
    /// 断られた。出す言葉。
    Rejected { message: String },
}

pub fn article_save_outcome(status: u16, response_json: &str) -> ArticleSaveOutcome {
    match status {
        200 | 201 => match article_from_json(response_json) {
            Some(article) => ArticleSaveOutcome::Saved { article },
            None => ArticleSaveOutcome::Rejected { message: tr("保存できませんでした。もう一度試してください。").into() },
        },
        409 => ArticleSaveOutcome::Conflict { current: article_from_json(response_json) },
        401 => ArticleSaveOutcome::Rejected { message: tr("書くにはユーザー登録（サインイン）が要ります。").into() },
        403 => ArticleSaveOutcome::Rejected { message: tr("このアカウントでは書き込めません。").into() },
        429 => ArticleSaveOutcome::Rejected { message: tr("今日はもう保存できません。明日また試してください。").into() },
        _ => ArticleSaveOutcome::Rejected { message: article_rejection_message(response_json) },
    }
}

/// 400 の理由 (imas-article の英語の短文と行) を、出す日本語にする。
pub fn article_rejection_message(response_json: &str) -> String {
    #[derive(Deserialize)]
    struct E {
        error: serde_json::Value,
    }
    let raw = serde_json::from_str::<E>(response_json)
        .ok()
        .and_then(|e| match e.error {
            serde_json::Value::String(s) => Some(s),
            serde_json::Value::Object(o) => o.get("message").and_then(|m| m.as_str()).map(str::to_string),
            _ => None,
        })
        .unwrap_or_default();
    let (reason, line) = match raw.rsplit_once(" (line ") {
        Some((r, rest)) => (r.to_string(), rest.trim_end_matches(')').parse::<u32>().ok()),
        None => (raw.clone(), None),
    };
    let ja = match reason.as_str() {
        "body is empty" => tr("本文が空です。"),
        "body is too long" => tr("本文が長すぎます（2 万字まで）。"),
        "body has too many blocks" => tr("段落や見出しが多すぎます。"),
        "only ## headings are allowed" => tr("見出しは「小見出し」だけ使えます。"),
        "heading is empty" => tr("空の小見出しがあります。"),
        "heading is too long" => tr("小見出しが長すぎます（60 字まで）。"),
        "images are not allowed" => tr("画像は載せられません。"),
        "only in-app links are allowed" => tr("リンクはアプリの中のページにだけ張れます。"),
        "link text is empty" => tr("文字の無いリンクがあります。"),
        "link id is invalid" => tr("リンク先の言葉が長すぎるか、使えない文字が入っています。"),
        "body has control characters" => tr("使えない文字が入っています。"),
        "term is invalid" => tr("この言葉はページにできません。"),
        "summary must be 100 characters or less" => tr("変えたところは 100 字までです。"),
        _ => tr("保存できませんでした。もう一度試してください。"),
    };
    match line {
        Some(n) if n > 0 => trf("{n} 行目: {message}", &[("n", &n), ("message", &ja)]),
        _ => ja.to_string(),
    }
}

// ---------------------------------------------------------------------------
// 索引
// ---------------------------------------------------------------------------

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct ArticleIndexInput {
    pub target_id: String,
    /// 見出し語 (タグの名前・言葉)。
    pub name: String,
    /// 記事の頭の文。記事が無ければ None。
    pub preview: Option<String>,
    pub is_initial_ai: bool,
    /// 付いている数 (曲・アイドル・ユニット)。言葉のページは None。
    pub count: Option<u32>,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct ArticleIndexRow {
    pub target_id: String,
    pub name: String,
    /// 下に出す 1 行。記事が無ければ「記事はまだありません」。
    pub subtitle: String,
    pub has_article: bool,
    pub count: Option<u32>,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct ArticleIndexSection {
    /// 行の見出し (あ・か・…・英数・その他)。
    pub label: String,
    pub rows: Vec<ArticleIndexRow>,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct ArticleIndexView {
    pub sections: Vec<ArticleIndexSection>,
    pub total: u32,
    pub with_article: u32,
}

/// 索引を五十音の行で区切って並べる (行の決め方は曲一覧のよみ目次と同じ)。
pub fn article_index(mut entries: Vec<ArticleIndexInput>) -> ArticleIndexView {
    entries.sort_by(|a, b| kana_sort_key(&a.name).cmp(&kana_sort_key(&b.name)).then(a.name.cmp(&b.name)));
    let total = entries.len() as u32;
    let with_article = entries.iter().filter(|e| e.preview.is_some()).count() as u32;
    let mut sections: Vec<ArticleIndexSection> = Vec::new();
    for e in entries {
        let label = kana_row_label(&e.name).to_string();
        let row = ArticleIndexRow {
            target_id: e.target_id,
            name: e.name,
            subtitle: e.preview.clone().unwrap_or_else(|| tr("記事はまだありません").into()),
            has_article: e.preview.is_some(),
            count: e.count,
        };
        match sections.last_mut() {
            Some(s) if s.label == label => s.rows.push(row),
            _ => sections.push(ArticleIndexSection { label, rows: vec![row] }),
        }
    }
    ArticleIndexView { sections, total, with_article }
}

// ---------------------------------------------------------------------------
// 見たまま編集 (WebView) とのやりとり
// ---------------------------------------------------------------------------
//
// 編集画面 (WebView の contenteditable) は Markdown を知らない。段落・小見出し・箇条書きと、
// 文字の区切り (リンクなら行き先) だけを JSON でやりとりし、Markdown との行き来はここでする
// (書き方の規則・書き戻しの形を JS に持たせない)。
//
//   {"blocks":[{"t":"h","text":"概要"},
//              {"t":"p","runs":[{"text":"UO と"},{"text":"コール曲","kind":"song_tag","id":"call"}]},
//              {"t":"ul","items":[[{"text":"項目"}]]}]}

#[derive(serde::Serialize, Deserialize)]
struct EditorRun {
    text: String,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    kind: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    id: Option<String>,
}

#[derive(serde::Serialize, Deserialize)]
#[serde(tag = "t")]
enum EditorBlock {
    #[serde(rename = "h")]
    Heading { text: String },
    #[serde(rename = "p")]
    Paragraph { runs: Vec<EditorRun> },
    #[serde(rename = "ul")]
    List { items: Vec<Vec<EditorRun>> },
}

#[derive(serde::Serialize, Deserialize)]
struct EditorDoc {
    blocks: Vec<EditorBlock>,
}

fn editor_runs(runs: &[ArticleRunView]) -> Vec<EditorRun> {
    runs.iter()
        .map(|r| EditorRun { text: r.text.clone(), kind: r.link_kind.clone(), id: r.link_id.clone() })
        .collect()
}

/// 本文を編集画面に渡す JSON にする。
pub fn article_editor_json(markdown: &str) -> String {
    let blocks = article_blocks(markdown)
        .iter()
        .map(|b| match b {
            ArticleBlockView::Heading { text } => EditorBlock::Heading { text: text.clone() },
            ArticleBlockView::Paragraph { runs } => EditorBlock::Paragraph { runs: editor_runs(runs) },
            ArticleBlockView::Bullets { items } => EditorBlock::List { items: items.iter().map(|i| editor_runs(i)).collect() },
        })
        .collect();
    serde_json::to_string(&EditorDoc { blocks }).unwrap_or_else(|_| r#"{"blocks":[]}"#.into())
}

fn inlines_of(runs: Vec<EditorRun>) -> Vec<imas_article::Inline> {
    let mut out: Vec<imas_article::Inline> = Vec::new();
    for r in runs {
        if r.text.is_empty() {
            continue;
        }
        match (r.kind, r.id) {
            (Some(kind), Some(id)) if !r.text.trim().is_empty() => out.push(imas_article::Inline::Link { text: r.text, kind, id }),
            _ => match out.last_mut() {
                Some(imas_article::Inline::Text(t)) => t.push_str(&r.text),
                _ => out.push(imas_article::Inline::Text(r.text)),
            },
        }
    }
    out
}

fn has_text(inlines: &[imas_article::Inline]) -> bool {
    inlines.iter().any(|i| match i {
        imas_article::Inline::Text(t) | imas_article::Inline::Strong(t) => !t.trim().is_empty(),
        imas_article::Inline::Link { .. } => true,
    })
}

/// 編集画面の JSON を、保存する Markdown にする (空の段落・空の項目は落とす)。
/// 読めない JSON は空文字 (保存で「本文が空です」になる)。
pub fn article_markdown_from_editor_json(json: &str) -> String {
    let Ok(doc) = serde_json::from_str::<EditorDoc>(json) else { return String::new() };
    let mut blocks: Vec<imas_article::Block> = Vec::new();
    for b in doc.blocks {
        match b {
            EditorBlock::Heading { text } => {
                let t = text.split_whitespace().collect::<Vec<_>>().join(" ");
                if !t.is_empty() {
                    blocks.push(imas_article::Block::Heading(t));
                }
            }
            EditorBlock::Paragraph { runs } => {
                let i = inlines_of(runs);
                if has_text(&i) {
                    blocks.push(imas_article::Block::Paragraph(i));
                }
            }
            EditorBlock::List { items } => {
                let items: Vec<_> = items.into_iter().map(inlines_of).filter(|i| has_text(i)).collect();
                if !items.is_empty() {
                    blocks.push(imas_article::Block::List(items));
                }
            }
        }
    }
    if blocks.is_empty() {
        return String::new();
    }
    // 書き戻した形をもう一度読み直してそろえる (段落の頭の `## ` などの扱いを読み方と一致させる)。
    let md = imas_article::Doc { blocks }.to_markdown();
    imas_article::parse(&md, imas_article::Syntax::GLOSSARY).to_markdown()
}

// ---------------------------------------------------------------------------
// 版どうしの違い
// ---------------------------------------------------------------------------

#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq)]
pub enum ArticleDiffKind {
    Same,
    Added,
    Removed,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct ArticleDiffLine {
    pub kind: ArticleDiffKind,
    /// 書式を抜いた 1 まとまり (小見出し・段落・項目)。小見出しは頭に「■ 」。
    pub text: String,
}

fn diff_units(markdown: &str) -> Vec<String> {
    let plain = |runs: &[ArticleRunView]| runs.iter().map(|r| r.text.as_str()).collect::<String>();
    let mut out = Vec::new();
    for b in article_blocks(markdown) {
        match b {
            ArticleBlockView::Heading { text } => out.push(format!("■ {text}")),
            ArticleBlockView::Paragraph { runs } => out.push(plain(&runs)),
            ArticleBlockView::Bullets { items } => out.extend(items.iter().map(|i| format!("・{}", plain(i)))),
        }
    }
    out
}

/// 前の版 (old) から今の版 (new) への違いを、まとまりごとに並べる (最長共通部分列)。
pub fn article_diff(old_markdown: &str, new_markdown: &str) -> Vec<ArticleDiffLine> {
    let a = diff_units(old_markdown);
    let b = diff_units(new_markdown);
    let (n, m) = (a.len(), b.len());
    let mut lcs = vec![vec![0u32; m + 1]; n + 1];
    for i in (0..n).rev() {
        for j in (0..m).rev() {
            lcs[i][j] = if a[i] == b[j] { lcs[i + 1][j + 1] + 1 } else { lcs[i + 1][j].max(lcs[i][j + 1]) };
        }
    }
    let (mut i, mut j) = (0, 0);
    let mut out = Vec::new();
    while i < n || j < m {
        if i < n && j < m && a[i] == b[j] {
            out.push(ArticleDiffLine { kind: ArticleDiffKind::Same, text: a[i].clone() });
            i += 1;
            j += 1;
        } else if j < m && (i == n || lcs[i][j + 1] >= lcs[i + 1][j]) {
            out.push(ArticleDiffLine { kind: ArticleDiffKind::Added, text: b[j].clone() });
            j += 1;
        } else {
            out.push(ArticleDiffLine { kind: ArticleDiffKind::Removed, text: a[i].clone() });
            i += 1;
        }
    }
    out
}

#[cfg(test)]
mod editor_tests {
    use super::*;

    #[test]
    fn editor_round_trip() {
        let md = "## 概要\n\nUO と[コール曲](song_tag:call)\n\n- [[幕間]]\n";
        let json = article_editor_json(md);
        assert_eq!(article_markdown_from_editor_json(&json), md);
    }

    #[test]
    fn editor_json_drops_empties_and_escapes() {
        let json = r###"{"blocks":[{"t":"h","text":"  "},{"t":"p","runs":[{"text":"## 見出しではない [x]"}]},{"t":"p","runs":[]},{"t":"ul","items":[[{"text":""}],[{"text":"A","kind":"term","id":"A"}]]}]}"###;
        assert_eq!(article_markdown_from_editor_json(json), "\\## 見出しではない \\[x\\]\n\n- [[A]]\n");
        assert_eq!(article_markdown_from_editor_json("x"), "");
    }

    #[test]
    fn diff_by_block() {
        let d = article_diff("## 概要\n\n一\n\n二\n", "## 概要\n\n一\n\n三\n");
        assert_eq!(
            d.iter().map(|l| (l.kind, l.text.as_str())).collect::<Vec<_>>(),
            vec![
                (ArticleDiffKind::Same, "■ 概要"),
                (ArticleDiffKind::Same, "一"),
                (ArticleDiffKind::Added, "三"),
                (ArticleDiffKind::Removed, "二"),
            ]
        );
    }
}

#[cfg(test)]
mod empty_title_tests {
    use super::*;

    #[test]
    fn names_the_kind() {
        assert_eq!(article_empty_title("song"), "この曲の記事はまだありません");
        assert_eq!(article_empty_title("event"), "このライブの記事はまだありません");
        assert_eq!(article_empty_title("term"), "この言葉の記事はまだありません");
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn t() -> ArticleTarget {
        ArticleTarget { target_type: "term".into(), target_id: "幕間".into() }
    }

    #[test]
    fn blocks_keep_links_and_drop_note_only_syntax() {
        let b = article_blocks("## 概要\n\nUO と[コール曲](song_tag:call)\n\n- [[幕間]]\n\n---");
        assert_eq!(
            b,
            vec![
                ArticleBlockView::Heading { text: "概要".into() },
                ArticleBlockView::Paragraph {
                    runs: vec![
                        ArticleRunView { text: "UO と".into(), link_kind: None, link_id: None },
                        ArticleRunView { text: "コール曲".into(), link_kind: Some("song_tag".into()), link_id: Some("call".into()) },
                    ]
                },
                ArticleBlockView::Bullets {
                    items: vec![vec![ArticleRunView { text: "幕間".into(), link_kind: Some("term".into()), link_id: Some("幕間".into()) }]]
                },
                ArticleBlockView::Paragraph { runs: vec![ArticleRunView { text: "---".into(), link_kind: None, link_id: None }] },
            ]
        );
    }

    #[test]
    fn template_by_kind() {
        assert_eq!(article_template("song"), "## 概要\n\n## 曲の背景\n\n## ライブでの見どころ\n\n## 余談\n");
        assert!(article_template("song_tag").contains("## 付ける目安"));
    }

    #[test]
    fn requests() {
        let r = article_request(&ArticleOp::Save { target: t(), markdown: "x".into(), summary: None, base_revision_id: Some(3) });
        assert_eq!((r.method.as_str(), r.path.as_str(), r.authorized), ("PUT", "/articles/term/%E5%B9%95%E9%96%93", true));
        assert_eq!(
            serde_json::from_str::<serde_json::Value>(r.json_body.as_deref().unwrap()).unwrap(),
            serde_json::json!({ "markdown": "x", "summary": null, "baseRevisionId": 3 })
        );
        let h = article_request(&ArticleOp::History { target: t(), before: Some(9) });
        assert_eq!(h.query, vec![ArticleQuery { name: "before".into(), value: "9".into() }]);
        assert!(!h.authorized);
        assert_eq!(article_request(&ArticleOp::MyDrafts).path, "/me/article-drafts");
    }

    #[test]
    fn reads_responses() {
        let a = article_from_json(
            r#"{"article":{"targetType":"song_tag","targetId":"uo","revisionId":5,"markdown":"m","preview":"p","isInitialAi":true,"revisionCount":1,"editorCount":1,"updatedAt":"2026-12-01 00:00:00"}}"#,
        )
        .unwrap();
        assert_eq!((a.revision_id, a.is_initial_ai), (5, true));
        assert_eq!(article_from_json(r#"{"article":null}"#), None);
        let h = article_history_from_json(
            r#"{"revisions":[{"id":2,"createdAt":"c","editorName":"Aさん","isAi":false,"summary":null,"charCount":10,"charDelta":-3,"revertedFrom":null,"hidden":false},{"id":1,"createdAt":"c","editorName":null,"isAi":true,"summary":null,"charCount":13,"charDelta":13,"revertedFrom":null,"hidden":false}],"next":null}"#,
        )
        .unwrap();
        assert_eq!(h.revisions[0].editor_label, "Aさん");
        assert_eq!(h.revisions[0].char_delta_label, "−3 字");
        assert_eq!(h.revisions[1].editor_label, "最初の記事（AI）");
        assert_eq!(article_draft_from_json(r#"{"draft":null}"#), None);
    }

    #[test]
    fn save_outcomes() {
        assert!(matches!(article_save_outcome(409, r#"{"error":"conflict","article":null}"#), ArticleSaveOutcome::Conflict { current: None }));
        assert_eq!(
            article_save_outcome(400, r#"{"error":"images are not allowed (line 2)"}"#),
            ArticleSaveOutcome::Rejected { message: "2 行目: 画像は載せられません。".into() }
        );
        assert!(matches!(article_save_outcome(401, "{}"), ArticleSaveOutcome::Rejected { .. }));
    }

    #[test]
    fn index_groups_by_kana_row() {
        let e = |id: &str, name: &str, p: Option<&str>| ArticleIndexInput {
            target_id: id.into(),
            name: name.into(),
            preview: p.map(str::to_string),
            is_initial_ai: false,
            count: None,
        };
        let v = article_index(vec![e("2", "かっこいい", Some("x")), e("1", "アツい", None), e("3", "UO曲", Some("y"))]);
        assert_eq!(v.sections.iter().map(|s| s.label.as_str()).collect::<Vec<_>>(), vec!["あ", "か", "英数"]);
        assert_eq!(v.sections[0].rows[0].subtitle, "記事はまだありません");
        assert_eq!((v.total, v.with_article), (3, 2));
    }
}
