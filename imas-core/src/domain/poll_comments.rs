//! お題のコメント (公開コメント)。決めたことは docs/POLL-COMMENTS.md、API は
//! imas-live-api/src/routes/poll_comments.ts。
//!
//! ここに置くもの (iOS / Android で同じにしたい判断と言葉):
//! - API の口 (メソッド・パス・本文) と応答の読み方
//! - 断られたときの出し分け (禁止語の位置・言い回し・✓ を押せるか)
//! - 字数 (書記素で 140)・行数 (4) の数え方。サーバーの `cleanBody` と同じ整え方で数える
//! - 区画と一覧の行 (自分のコメントを先頭に・通報したものは消す・隠したものは畳む)
//! - 書く入口の言葉 (投票していない・新しいアカウント・締切から 30 日・運営が隠した)
//!
//! 端末にだけ覚える「非表示」の保存は各 OS (UserDefaults / SharedPreferences)。判断はここ。

use std::collections::HashSet;

use serde::Deserialize;
use unicode_segmentation::UnicodeSegmentation;

use crate::domain::display_language::{tr, trf};
use crate::domain::relative_time::relative_time;

/// 1 件の字数の上限 (書記素)。サーバーの MAX_COMMENT_CHARS と同じ。
pub const POLL_COMMENT_MAX_CHARS: u32 = 140;
/// 1 件の行数の上限。サーバーの MAX_COMMENT_LINES と同じ。
pub const POLL_COMMENT_MAX_LINES: u32 = 4;
/// お題の詳細に出す件数。
pub const POLL_COMMENT_PREVIEW_COUNT: u32 = 3;
/// 一覧を 1 回に読む件数。
pub const POLL_COMMENT_PAGE_SIZE: u32 = 20;

/// 数の決まり (画面と一覧の読み方が使う)。
#[derive(uniffi::Record, Clone, Copy, Debug, PartialEq, Eq)]
pub struct PollCommentLimits {
    pub max_chars: u32,
    pub max_lines: u32,
    pub preview_count: u32,
    pub page_size: u32,
}

pub fn poll_comment_limits() -> PollCommentLimits {
    PollCommentLimits {
        max_chars: POLL_COMMENT_MAX_CHARS,
        max_lines: POLL_COMMENT_MAX_LINES,
        preview_count: POLL_COMMENT_PREVIEW_COUNT,
        page_size: POLL_COMMENT_PAGE_SIZE,
    }
}

// ---------------------------------------------------------------------------
// 型
// ---------------------------------------------------------------------------

#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum PollCommentStatus {
    /// 公開。
    Published,
    /// 注意語で止まり、本人にだけ見える (運営が通すと公開)。
    Pending,
    /// 通報が多い・運営が隠した。
    Hidden,
}

impl PollCommentStatus {
    fn from_wire(s: &str) -> Self {
        match s {
            "published" => Self::Published,
            "pending" => Self::Pending,
            // 知らない値は畳んでおく (中身をそのまま出さない)。
            _ => Self::Hidden,
        }
    }
}

/// コメント 1 件。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollComment {
    pub id: String,
    pub body: String,
    /// 投票先。順位を伏せるお題の開催中は None (札を出さず、帯は墨)。
    pub entity_id: Option<String>,
    pub author_name: String,
    /// 書き手の公開 id (「この人のコメントを全部隠す」の鍵)。
    pub author_public_id: Option<String>,
    pub like_count: u32,
    pub status: PollCommentStatus,
    /// 書いた時刻 (epoch 秒)。
    pub created_at: i64,
    pub edited: bool,
}

/// `GET /polls/:id/comments` の応答。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollCommentPage {
    pub comments: Vec<PollComment>,
    /// 公開中の件数 (隠したものは数えない)。
    pub total: u32,
    pub next_offset: Option<u32>,
}

/// `GET /polls/:id/comments/top` の 1 投票先ぶん。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollCommentEntityGroup {
    pub entity_id: String,
    /// その投票先の公開中の件数。
    pub total: u32,
    /// ♥ の多い順に数件 (公開中だけ)。
    pub comments: Vec<PollComment>,
}

/// `GET /polls/:id/comments/top` の応答。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollCommentTop {
    /// 順位を伏せるお題の開催中 (投票先を出せないので、行の下には置かない)。
    pub hidden: bool,
    pub groups: Vec<PollCommentEntityGroup>,
}

/// 書けるか。サーバーの `canWrite`。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq)]
pub enum PollCommentGate {
    Ok,
    NotVoted,
    NewAccount,
    Closed,
    Removed,
}

impl PollCommentGate {
    fn from_wire(s: &str) -> Option<Self> {
        Some(match s {
            "ok" => Self::Ok,
            "not_voted" => Self::NotVoted,
            "new_account" => Self::NewAccount,
            "closed" => Self::Closed,
            "removed" => Self::Removed,
            _ => return None,
        })
    }
}

/// `GET /polls/:id/comments/me` の応答。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollCommentMine {
    pub comment: Option<PollComment>,
    pub liked_ids: Vec<String>,
    /// 通報・Bad したもの (Bad も入る)。
    pub reported_ids: Vec<String>,
    /// Bad ボタンで付けたもの (畳んで「取り消す」を出す)。`reported_ids` にも入っている。
    pub bad_ids: Vec<String>,
    pub voted_entity_ids: Vec<String>,
    pub gate: PollCommentGate,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollCommentLikeResult {
    pub liked: bool,
    pub like_count: u32,
}

#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum PollCommentSort {
    /// ♥ の多い順 (既定)。
    Popular,
    /// 新しい順。
    Latest,
}

impl PollCommentSort {
    pub fn wire(self) -> &'static str {
        match self {
            Self::Popular => "popular",
            Self::Latest => "latest",
        }
    }
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollCommentSortOption {
    pub sort: PollCommentSort,
    pub label: String,
}

pub fn poll_comment_sort_options() -> Vec<PollCommentSortOption> {
    vec![
        PollCommentSortOption { sort: PollCommentSort::Popular, label: tr("♥の多い順").into() },
        PollCommentSortOption { sort: PollCommentSort::Latest, label: tr("新しい順").into() },
    ]
}

/// 通報の理由。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollCommentReportReason {
    /// API の値 (rivalry / abuse / spoiler / spam / other)。
    pub wire: String,
    pub label: String,
}

pub fn poll_comment_report_reasons() -> Vec<PollCommentReportReason> {
    [
        ("rivalry", "ほかの推し・ファンを下げている"),
        ("abuse", "悪口・個人への攻撃"),
        ("spoiler", "ネタバレ・未発表の情報"),
        ("spam", "宣伝・スパム"),
        ("other", "そのほか"),
    ]
    .into_iter()
    .map(|(wire, label)| PollCommentReportReason { wire: wire.into(), label: tr(label).into() })
    .collect()
}

/// 画面に出す決まった言葉。iOS と Android で同じ言葉にするため 1 か所に置く。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollCommentTexts {
    pub section_title: String,
    pub section_imprint: String,
    /// 書くシートの題。
    pub compose_title: String,
    /// 書くシートの投票先の札の後ろ (「[札] に投票した人として書きます」)。
    pub compose_as_voter: String,
    /// 投票先を選ぶときの見出し。
    pub compose_choose_entity: String,
    pub compose_placeholder: String,
    /// 書くシートの下の一行。
    pub compose_rule: String,
    pub report_title: String,
    /// 通報シートの言葉のボタン。
    pub report_button: String,
    pub report_rule: String,
    /// 自分の確認中のコメントの札。
    pub pending_badge: String,
    /// 自分のコメントが隠されたときの札。
    pub hidden_badge: String,
    pub reported_collapsed: String,
    pub reveal_action: String,
    pub hidden_by_me_collapsed: String,
    pub restore_action: String,
    pub swipe_hide: String,
    pub swipe_report: String,
    pub swipe_edit: String,
    pub swipe_delete: String,
    /// 非表示の選び方。
    pub hide_this: String,
    pub hide_author: String,
    pub delete_confirm_title: String,
    pub delete_confirm_message: String,
    pub empty_title: String,
    pub empty_message: String,
    /// Web でログインしていない人への誘い (書く・♥・通報はログインしてから)。
    pub web_open_in_app: String,
    /// 投票した行の真下の、閉じた欄の入口 (行の真下なので名前は書かない)。
    pub inline_entry: String,
    /// コメントの Bad ボタンの字と、読み上げの言葉。
    pub bad_label: String,
    pub bad_action_label: String,
    pub bad_selected_label: String,
    /// Bad を付けて畳んだコメントと、その操作。
    pub bad_by_me_collapsed: String,
    pub bad_undo_action: String,
}

pub fn poll_comment_texts() -> PollCommentTexts {
    PollCommentTexts {
        section_title: tr("コメント").into(),
        section_imprint: "COMMENTS".into(),
        compose_title: tr("コメント").into(),
        compose_as_voter: tr("に投票した人として書きます").into(),
        compose_choose_entity: tr("どの投票先について書くか").into(),
        compose_placeholder: tr("推しのいいところを書いてください").into(),
        compose_rule: tr("推しのいいところを書く場所です。ほかの推しとの比べ合い・返信・URLは載りません。").into(),
        report_title: tr("通報する").into(),
        report_button: tr("通報する").into(),
        report_rule: tr("通報が多く集まったコメントは自動で隠し、運営が確認します。通報した人の名前は相手に伝わりません。")
            .into(),
        pending_badge: tr("確認中（自分にだけ見えています）").into(),
        hidden_badge: tr("隠されています（運営が確認します）").into(),
        reported_collapsed: tr("Bad が集まったため隠しています").into(),
        reveal_action: tr("表示").into(),
        hidden_by_me_collapsed: tr("非表示にしたコメント").into(),
        restore_action: tr("戻す").into(),
        swipe_hide: tr("非表示").into(),
        swipe_report: tr("通報").into(),
        swipe_edit: tr("直す").into(),
        swipe_delete: tr("消す").into(),
        hide_this: tr("このコメントを隠す").into(),
        hide_author: tr("この人のコメントを全部隠す").into(),
        delete_confirm_title: tr("コメントを消しますか？").into(),
        delete_confirm_message: tr("消したあとも、また書けます。").into(),
        empty_title: tr("まだコメントがありません").into(),
        empty_message: tr("投票した人が、投票先のいいところを書けます。").into(),
        web_open_in_app: tr("ログインすると、投票したお題にコメントを書けます").into(),
        inline_entry: tr("入れた理由をコメント").into(),
        bad_label: "Bad".into(),
        bad_action_label: tr("このコメントに Bad").into(),
        bad_selected_label: tr("Bad を取り消す").into(),
        bad_by_me_collapsed: tr("Bad を付けたコメント").into(),
        bad_undo_action: tr("取り消す").into(),
    }
}

// ---------------------------------------------------------------------------
// API の口
// ---------------------------------------------------------------------------

/// API へ送る 1 回ぶん。パスは API のベースからの相対、問い合わせは別に持つ。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollCommentRequest {
    pub method: String,
    pub path: String,
    pub query: Vec<PollCommentQuery>,
    /// 本文 (JSON)。無ければ None。
    pub json_body: Option<String>,
    /// サインインの印を付けて送るか。
    pub authorized: bool,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollCommentQuery {
    pub name: String,
    pub value: String,
}

#[derive(uniffi::Enum, Clone, Debug, PartialEq, Eq)]
pub enum PollCommentOp {
    /// 一覧。`entity_id` を渡すとその投票先のコメントだけ (「ほか2件」から開く一覧)。
    List { poll_id: String, sort: PollCommentSort, offset: u32, limit: u32, entity_id: Option<String> },
    /// 投票先ごとの ♥ の多い数件と件数 (ランキングの行の下に置く分)。
    Top { poll_id: String },
    Mine { poll_id: String },
    /// 書く・書き直す。投票先が 1 つなら entity_id は None でよい (サーバーが埋める)。
    Write { poll_id: String, entity_id: Option<String>, body: String },
    Withdraw { poll_id: String },
    Like { comment_id: String, on: bool },
    Report { comment_id: String, reason: String },
    /// Bad を付ける (理由 bad の通報)・取り消す。
    Bad { comment_id: String, on: bool },
}

fn seg(s: &str) -> String {
    // パスの 1 区切り。英数字と -_. 以外は %XX にする。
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

pub fn poll_comment_request(op: &PollCommentOp) -> PollCommentRequest {
    let req = |method: &str, path: String, json_body: Option<String>, authorized: bool| PollCommentRequest {
        method: method.into(),
        path,
        query: vec![],
        json_body,
        authorized,
    };
    match op {
        PollCommentOp::List { poll_id, sort, offset, limit, entity_id } => PollCommentRequest {
            // 既定の値 (先頭・既定の件数) は付けない。サーバーが書いたあとに捨てるエッジキャッシュの鍵
            // (`?sort=popular` / `?sort=latest`) と同じ URL にするため。
            query: {
                let mut q = vec![PollCommentQuery { name: "sort".into(), value: sort.wire().into() }];
                if *offset > 0 {
                    q.push(PollCommentQuery { name: "offset".into(), value: offset.to_string() });
                }
                let limit = (*limit).clamp(1, 50);
                if limit != POLL_COMMENT_PAGE_SIZE {
                    q.push(PollCommentQuery { name: "limit".into(), value: limit.to_string() });
                }
                if let Some(e) = entity_id.as_deref().filter(|e| !e.is_empty()) {
                    q.push(PollCommentQuery { name: "entityId".into(), value: e.into() });
                }
                q
            },
            ..req("GET", format!("/polls/{}/comments", seg(poll_id)), None, false)
        },
        PollCommentOp::Top { poll_id } => req("GET", format!("/polls/{}/comments/top", seg(poll_id)), None, false),
        PollCommentOp::Mine { poll_id } => req("GET", format!("/polls/{}/comments/me", seg(poll_id)), None, true),
        PollCommentOp::Write { poll_id, entity_id, body } => {
            let mut map = serde_json::Map::new();
            if let Some(e) = entity_id {
                map.insert("entityId".into(), e.clone().into());
            }
            map.insert("body".into(), clean_body(body).into());
            req(
                "PUT",
                format!("/polls/{}/comment", seg(poll_id)),
                Some(serde_json::Value::Object(map).to_string()),
                true,
            )
        }
        PollCommentOp::Withdraw { poll_id } => req("DELETE", format!("/polls/{}/comment", seg(poll_id)), None, true),
        PollCommentOp::Like { comment_id, on } => req(
            if *on { "PUT" } else { "DELETE" },
            format!("/poll-comments/{}/like", seg(comment_id)),
            None,
            true,
        ),
        PollCommentOp::Bad { comment_id, on } => req(
            if *on { "POST" } else { "DELETE" },
            format!("/poll-comments/{}/report", seg(comment_id)),
            (*on).then(|| serde_json::json!({ "reason": "bad" }).to_string()),
            true,
        ),
        PollCommentOp::Report { comment_id, reason } => req(
            "POST",
            format!("/poll-comments/{}/report", seg(comment_id)),
            Some(serde_json::json!({ "reason": reason }).to_string()),
            true,
        ),
    }
}

// ---------------------------------------------------------------------------
// 応答を読む
// ---------------------------------------------------------------------------

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct WireAuthor {
    name: Option<String>,
    public_id: Option<String>,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct WireComment {
    id: String,
    body: String,
    entity_id: Option<String>,
    author: Option<WireAuthor>,
    #[serde(default)]
    like_count: i64,
    status: String,
    #[serde(default)]
    created_at: i64,
    #[serde(default)]
    edited: bool,
}

impl From<WireComment> for PollComment {
    fn from(w: WireComment) -> Self {
        let author = w.author.unwrap_or(WireAuthor { name: None, public_id: None });
        PollComment {
            id: w.id,
            body: w.body,
            entity_id: w.entity_id.filter(|s| !s.is_empty()),
            author_name: author.name.filter(|s| !s.trim().is_empty()).unwrap_or_else(|| tr("名無しのP").into()),
            author_public_id: author.public_id.filter(|s| !s.is_empty()),
            like_count: w.like_count.clamp(0, u32::MAX as i64) as u32,
            status: PollCommentStatus::from_wire(&w.status),
            created_at: w.created_at,
            edited: w.edited,
        }
    }
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct WirePage {
    comments: Vec<WireComment>,
    #[serde(default)]
    total: i64,
    next_offset: Option<i64>,
}

pub fn poll_comment_page_from_json(json: &str) -> Option<PollCommentPage> {
    let w: WirePage = serde_json::from_str(json).ok()?;
    Some(PollCommentPage {
        comments: w.comments.into_iter().map(Into::into).collect(),
        total: w.total.clamp(0, u32::MAX as i64) as u32,
        next_offset: w.next_offset.filter(|n| *n >= 0).map(|n| n as u32),
    })
}

pub fn poll_comment_top_from_json(json: &str) -> Option<PollCommentTop> {
    #[derive(Deserialize)]
    #[serde(rename_all = "camelCase")]
    struct WireGroup {
        entity_id: String,
        #[serde(default)]
        total: i64,
        #[serde(default)]
        comments: Vec<WireComment>,
    }
    #[derive(Deserialize)]
    struct W {
        #[serde(default)]
        hidden: bool,
        #[serde(default)]
        groups: Vec<WireGroup>,
    }
    let w: W = serde_json::from_str(json).ok()?;
    Some(PollCommentTop {
        hidden: w.hidden,
        groups: w
            .groups
            .into_iter()
            .filter(|g| !g.entity_id.is_empty())
            .map(|g| PollCommentEntityGroup {
                entity_id: g.entity_id,
                total: g.total.clamp(0, u32::MAX as i64) as u32,
                comments: g.comments.into_iter().map(Into::into).collect(),
            })
            .collect(),
    })
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct WireMine {
    comment: Option<WireComment>,
    #[serde(default)]
    liked_ids: Vec<String>,
    #[serde(default)]
    reported_ids: Vec<String>,
    #[serde(default)]
    bad_ids: Vec<String>,
    #[serde(default)]
    voted_entity_ids: Vec<String>,
    can_write: String,
}

pub fn poll_comment_mine_from_json(json: &str) -> Option<PollCommentMine> {
    let w: WireMine = serde_json::from_str(json).ok()?;
    Some(PollCommentMine {
        comment: w.comment.map(Into::into),
        liked_ids: w.liked_ids,
        reported_ids: w.reported_ids,
        bad_ids: w.bad_ids,
        voted_entity_ids: w.voted_entity_ids,
        // 知らない理由は「書けない」側に倒す (締切と同じ扱い)。
        gate: PollCommentGate::from_wire(&w.can_write).unwrap_or(PollCommentGate::Closed),
    })
}

/// `PUT /polls/:id/comment` の応答 (`{ comment }`)。
pub fn poll_comment_written_from_json(json: &str) -> Option<PollComment> {
    #[derive(Deserialize)]
    struct W {
        comment: Option<WireComment>,
    }
    serde_json::from_str::<W>(json).ok()?.comment.map(Into::into)
}

pub fn poll_comment_like_from_json(json: &str) -> Option<PollCommentLikeResult> {
    #[derive(Deserialize)]
    #[serde(rename_all = "camelCase")]
    struct W {
        liked: bool,
        like_count: i64,
    }
    let w: W = serde_json::from_str(json).ok()?;
    Some(PollCommentLikeResult { liked: w.liked, like_count: w.like_count.clamp(0, u32::MAX as i64) as u32 })
}

// ---------------------------------------------------------------------------
// 本文の整え方と数え方 (サーバーの cleanBody と同じ)
// ---------------------------------------------------------------------------

/// サーバーと同じ整え方: 改行を揃え、行ごとに空白を 1 つに詰めて両端を落とし、
/// 空行の連続を 1 つに、頭と尻の空行を落とす。
pub fn clean_body(raw: &str) -> String {
    let normalized = raw.replace("\r\n", "\n").replace('\r', "\n");
    let mut kept: Vec<String> = Vec::new();
    for line in normalized.split('\n') {
        let mut squeezed = String::new();
        let mut in_space = false;
        for c in line.chars() {
            if c == ' ' || c == '\t' || c == '\u{3000}' {
                if !in_space {
                    squeezed.push(' ');
                }
                in_space = true;
            } else {
                squeezed.push(c);
                in_space = false;
            }
        }
        let l = squeezed.trim().to_string();
        if !l.is_empty() || kept.last().is_some_and(|last| !last.is_empty()) {
            kept.push(l);
        }
    }
    while kept.last().is_some_and(|l| l.is_empty()) {
        kept.pop();
    }
    kept.join("\n")
}

/// 字数 (書記素)。整えたあとの本文で数える。
pub fn poll_comment_char_count(body: &str) -> u32 {
    clean_body(body).graphemes(true).count() as u32
}

fn line_count(cleaned: &str) -> u32 {
    if cleaned.is_empty() {
        0
    } else {
        cleaned.split('\n').count() as u32
    }
}

// ---------------------------------------------------------------------------
// 断られたとき
// ---------------------------------------------------------------------------

#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq)]
pub enum PollCommentRejectKind {
    /// 禁止語。`word` がその語 (書いた字のまま)。
    NgWord,
    /// URL。
    Link,
    /// メール・電話番号。
    Contact,
    /// 続けて書いた (30 秒)。
    Cooldown,
    /// 1 日の上限。
    DailyLimit,
    TooLong,
    TooManyLines,
    Empty,
    /// 投票していない・新しいアカウント・締切・運営が隠した。
    Blocked,
    /// サインインが切れた。
    SignedOut,
    Other,
}

/// サーバーに断られた中身と、そのときに送った本文。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollCommentRejection {
    pub kind: PollCommentRejectKind,
    pub word: Option<String>,
    pub gate: Option<PollCommentGate>,
    /// 欄の下に出す言葉。
    pub message: String,
    /// 断られたときの本文 (書いたまま)。直すまで ✓ を押せないかの判断に使う。
    pub sent_body: String,
    pub retry_after: Option<u32>,
}

/// 断られた応答 (HTTP の番号と本文) を読む。
pub fn poll_comment_rejection(status: u16, response_json: &str, sent_body: &str) -> PollCommentRejection {
    #[derive(Deserialize, Default)]
    #[serde(rename_all = "camelCase")]
    struct W {
        code: Option<String>,
        word: Option<String>,
        retry_after: Option<i64>,
        error: Option<String>,
    }
    let w: W = serde_json::from_str(response_json).unwrap_or_default();
    let code = w.code.as_deref().unwrap_or("");
    let word = w.word.filter(|s| !s.is_empty());
    let gate = PollCommentGate::from_wire(code).filter(|g| *g != PollCommentGate::Ok);
    let kind = match (status, code) {
        (_, "ng_word") => PollCommentRejectKind::NgWord,
        (_, "link") => PollCommentRejectKind::Link,
        (_, "contact") => PollCommentRejectKind::Contact,
        (_, "cooldown") => PollCommentRejectKind::Cooldown,
        (_, "too_long") => PollCommentRejectKind::TooLong,
        (_, "too_many_lines") => PollCommentRejectKind::TooManyLines,
        (_, "empty") => PollCommentRejectKind::Empty,
        _ if gate.is_some() => PollCommentRejectKind::Blocked,
        (401, _) => PollCommentRejectKind::SignedOut,
        (429, _) if w.error.as_deref() == Some("rate_limit_exceeded") => PollCommentRejectKind::DailyLimit,
        (429, _) => PollCommentRejectKind::Cooldown,
        _ => PollCommentRejectKind::Other,
    };
    let word_or = |fallback: &'static str| word.as_deref().unwrap_or(fallback).to_string();
    let message = match kind {
        PollCommentRejectKind::NgWord => {
            trf("「{word}」は使えません。ほかの曲やファンを下げる言葉は載せられません。", &[("word", &word_or(tr("この言葉")))])
        }
        PollCommentRejectKind::Link => {
            trf("「{word}」は使えません。ほかのサイトへのリンクは載せられません。", &[("word", &word_or("URL"))])
        }
        PollCommentRejectKind::Contact => {
            trf("「{word}」は使えません。連絡先は載せられません。", &[("word", &word_or(tr("連絡先")))])
        }
        PollCommentRejectKind::Cooldown => tr("少し待ってから送ってください").into(),
        PollCommentRejectKind::DailyLimit => tr("今日はこれ以上書けません。明日また書いてください").into(),
        PollCommentRejectKind::TooLong => trf("{n}字までです", &[("n", &POLL_COMMENT_MAX_CHARS)]),
        PollCommentRejectKind::TooManyLines => trf("{n}行までです", &[("n", &POLL_COMMENT_MAX_LINES)]),
        PollCommentRejectKind::Empty => tr("コメントを書いてください").into(),
        PollCommentRejectKind::Blocked => gate_message(gate.unwrap_or(PollCommentGate::Closed)),
        PollCommentRejectKind::SignedOut => tr("サインインし直してから送ってください").into(),
        PollCommentRejectKind::Other => tr("送れませんでした。時間をおいてもう一度送ってください").into(),
    };
    PollCommentRejection {
        kind,
        word,
        gate,
        message,
        sent_body: sent_body.to_string(),
        retry_after: w.retry_after.filter(|n| *n > 0).map(|n| n as u32),
    }
}

fn gate_message(gate: PollCommentGate) -> String {
    match gate {
        PollCommentGate::Ok => String::new(),
        PollCommentGate::NotVoted => tr("投票するとコメントを書けます").into(),
        PollCommentGate::NewAccount => tr("アカウントを作ってから24時間たつと書けます").into(),
        PollCommentGate::Closed => tr("締切から30日たったので、新しいコメントは書けません").into(),
        PollCommentGate::Removed => tr("このお題のあなたのコメントは運営が隠したため、書けません").into(),
    }
}

// ---------------------------------------------------------------------------
// 書くシート
// ---------------------------------------------------------------------------

/// 本文の中の範囲。Unicode スカラーの位置 (Swift の unicodeScalars・Kotlin の codePoint)。
#[derive(uniffi::Record, Clone, Copy, Debug, PartialEq, Eq)]
pub struct PollCommentRange {
    pub start: u32,
    pub end: u32,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollCommentDraftView {
    pub count: u32,
    pub limit: u32,
    /// 「22/140」。
    pub counter_label: String,
    pub over_limit: bool,
    pub too_many_lines: bool,
    pub can_send: bool,
    /// 朱の下線を引く範囲。
    pub highlights: Vec<PollCommentRange>,
    /// 欄の下に出す言葉 (朱)。
    pub message: Option<String>,
}

/// 書いている本文から、字数・✓ を押せるか・下線と言葉を決める。
///
/// 禁止語・URL・連絡先で断られたあとは、その語を本文から消すまで (同じ本文のままでも) ✓ を押せない。
/// 続けて書いた・そのほかの断りは、本文が同じ間だけ言葉を残し、✓ は押せる。
pub fn poll_comment_draft(body: &str, rejection: Option<&PollCommentRejection>) -> PollCommentDraftView {
    let cleaned = clean_body(body);
    let count = cleaned.graphemes(true).count() as u32;
    let lines = line_count(&cleaned);
    let over_limit = count > POLL_COMMENT_MAX_CHARS;
    let too_many_lines = lines > POLL_COMMENT_MAX_LINES;
    let mut highlights = Vec::new();
    let mut message = None;
    let mut blocked = false;
    if let Some(r) = rejection {
        let unchanged = clean_body(&r.sent_body) == cleaned;
        match r.kind {
            PollCommentRejectKind::NgWord => {
                if let Some(w) = &r.word {
                    highlights = find_all(body, w);
                }
                if !highlights.is_empty() || unchanged {
                    blocked = true;
                    message = Some(r.message.clone());
                }
            }
            PollCommentRejectKind::Link | PollCommentRejectKind::Contact => {
                // 下線は目安 (サーバーと同じ形を探す)。止めるのは本文が断られたときのままの間だけ
                // (目安が外れて、直したのに押せないことを起こさない)。
                highlights = find_contacts(body, r.kind);
                if !highlights.is_empty() || unchanged {
                    message = Some(r.message.clone());
                }
                blocked = unchanged;
            }
            PollCommentRejectKind::Blocked => {
                blocked = true;
                message = Some(r.message.clone());
            }
            _ => {
                if unchanged {
                    message = Some(r.message.clone());
                }
            }
        }
    }
    if message.is_none() && too_many_lines {
        message = Some(trf("{n}行までです", &[("n", &POLL_COMMENT_MAX_LINES)]));
    }
    PollCommentDraftView {
        count,
        limit: POLL_COMMENT_MAX_CHARS,
        counter_label: format!("{count}/{POLL_COMMENT_MAX_CHARS}"),
        over_limit,
        too_many_lines,
        can_send: !cleaned.is_empty() && !over_limit && !too_many_lines && !blocked,
        highlights,
        message,
    }
}

/// バイト位置 → スカラーの位置。
fn scalar_index(s: &str, byte: usize) -> u32 {
    s[..byte].chars().count() as u32
}

/// 語の出てくる所を全部 (大文字小文字は区別しない)。
fn find_all(body: &str, word: &str) -> Vec<PollCommentRange> {
    if word.is_empty() {
        return vec![];
    }
    let lower_body: Vec<char> = body.chars().flat_map(char::to_lowercase).collect();
    let lower_word: Vec<char> = word.chars().flat_map(char::to_lowercase).collect();
    // 小文字にして字数が変わる字 (İ など) を含むときは、そのままの字で探す。
    let (hay, needle): (Vec<char>, Vec<char>) =
        if lower_body.len() == body.chars().count() && lower_word.len() == word.chars().count() {
            (lower_body, lower_word)
        } else {
            (body.chars().collect(), word.chars().collect())
        };
    let mut out = Vec::new();
    let mut i = 0;
    while i + needle.len() <= hay.len() {
        if hay[i..i + needle.len()] == needle[..] {
            out.push(PollCommentRange { start: i as u32, end: (i + needle.len()) as u32 });
            i += needle.len();
        } else {
            i += 1;
        }
    }
    out
}

/// 全角の英数・記号を半角に寄せる (1 字は 1 字のまま。位置を保つため)。サーバーは NFKC で揃えてから見る。
fn narrow(c: char) -> char {
    match c as u32 {
        0xFF01..=0xFF5E => char::from_u32(c as u32 - 0xFEE0).unwrap_or(c),
        0x3000 => ' ',
        _ => c,
    }
}

/// サーバー (ng_words.ts) が URL とみなす末尾。
const URL_TLDS: [&str; 12] = ["com", "net", "jp", "org", "io", "me", "ly", "be", "co", "app", "xyz", "info"];

fn is_url_char(c: char) -> bool {
    c.is_ascii_alphanumeric() || "-._~:/?#[]@!$&'()*+,;=%".contains(c)
}

/// URL・メール・電話番号らしい所 (下線を引く場所の目安。止めるかの判断はサーバー)。
/// 形はサーバーの URL_RE / MAIL_RE / PHONE_RE と同じにしてある。位置は Unicode スカラー。
fn find_contacts(body: &str, kind: PollCommentRejectKind) -> Vec<PollCommentRange> {
    let cs: Vec<char> = body.chars().map(narrow).collect();
    let lower: Vec<char> = cs.iter().map(|c| c.to_ascii_lowercase()).collect();
    let range = |a: usize, b: usize| PollCommentRange { start: a as u32, end: b as u32 };
    let mut out = Vec::new();
    match kind {
        PollCommentRejectKind::Link => {
            // 英数と記号の続く塊ごとに、http(s):// ・ www. ・ 「名前.末尾」を探す。
            let mut i = 0;
            while i < cs.len() {
                if !is_url_char(cs[i]) {
                    i += 1;
                    continue;
                }
                let start = i;
                while i < cs.len() && is_url_char(cs[i]) {
                    i += 1;
                }
                let run: String = lower[start..i].iter().collect();
                let hit = run.contains("http://")
                    || run.contains("https://")
                    || run.contains("www.")
                    || run.split(|c: char| !(c.is_ascii_alphanumeric() || c == '-' || c == '.')).any(|part| {
                        let mut labels = part.split('.');
                        labels.next().is_some_and(|l| !l.is_empty())
                            && part.split('.').skip(1).any(|t| URL_TLDS.contains(&t))
                    });
                if hit {
                    out.push(range(start, i));
                }
            }
        }
        _ => {
            // メール: 名前@ドメイン.英字2字以上
            for (at, c) in lower.iter().enumerate() {
                if *c != '@' {
                    continue;
                }
                let mut a = at;
                while a > 0 && (lower[a - 1].is_ascii_alphanumeric() || "._%+-".contains(lower[a - 1])) {
                    a -= 1;
                }
                let mut b = at + 1;
                while b < lower.len() && (lower[b].is_ascii_alphanumeric() || ".-".contains(lower[b])) {
                    b += 1;
                }
                let domain: String = lower[at + 1..b].iter().collect();
                let domain = domain.trim_end_matches(['.', '-']);
                let ok = a < at
                    && domain
                        .rsplit_once('.')
                        .is_some_and(|(head, tld)| !head.is_empty() && tld.len() >= 2 && tld.chars().all(|c| c.is_ascii_alphabetic()));
                if ok {
                    out.push(range(a, at + 1 + domain.chars().count()));
                }
            }
            // 電話番号: 数字 10〜11 個 (間に空白かハイフンを 1 つまで)
            let mut i = 0;
            while i < cs.len() {
                if !cs[i].is_ascii_digit() {
                    i += 1;
                    continue;
                }
                let start = i;
                let mut digits = 0;
                let mut end = i;
                let mut j = i;
                while j < cs.len() && digits < 11 {
                    if cs[j].is_ascii_digit() {
                        digits += 1;
                        j += 1;
                        end = j;
                    } else if (cs[j] == ' ' || cs[j] == '-') && j + 1 < cs.len() && cs[j + 1].is_ascii_digit() {
                        j += 1;
                    } else {
                        break;
                    }
                }
                if digits >= 10 {
                    out.push(range(start, end));
                    i = end;
                } else {
                    i = j.max(i + 1);
                }
            }
            out.sort_by_key(|r| r.start);
        }
    }
    out
}

// ---------------------------------------------------------------------------
// 区画と一覧
// ---------------------------------------------------------------------------

/// 端末にだけ覚えている非表示。
#[derive(uniffi::Record, Clone, Debug, Default, PartialEq, Eq)]
pub struct PollCommentLocalHides {
    pub comment_ids: Vec<String>,
    pub author_public_ids: Vec<String>,
}

#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq)]
pub enum PollCommentRowKind {
    /// 中身を出す。
    Comment,
    /// 通報が多いため畳んだ (押すと開く)。
    Reported,
    /// 自分で非表示にした (「戻す」で戻る)。
    HiddenByMe,
    /// 自分が Bad を付けた (「取り消す」で Bad を外す)。
    BadByMe,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollCommentRow {
    pub comment: PollComment,
    pub kind: PollCommentRowKind,
    pub is_mine: bool,
    pub liked: bool,
    /// ♥ を押せるか (公開中・自分のでない・サインイン済み)。
    pub can_like: bool,
    /// 「2時間前」。直したものは「2時間前・編集済み」。
    pub time_label: String,
    /// 名前の横の札 (自分の確認中・隠された)。
    pub badge: Option<String>,
    /// 畳んだときの言葉と操作。
    pub collapsed_text: Option<String>,
    pub collapsed_action: Option<String>,
    /// 書き手ごと隠したものか (「戻す」で書き手の非表示を外す)。
    pub hidden_by_author: bool,
    /// 引いて出す操作。
    pub can_hide: bool,
    pub can_report: bool,
    pub can_edit: bool,
    /// Bad を押せるか (ほかの人の公開中のコメント・サインイン済み)。畳んだ Bad の「取り消す」でも true。
    pub can_bad: bool,
    /// 自分が Bad を付けているか。
    pub bad: bool,
}

#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq)]
pub enum PollCommentEntryKind {
    /// 書ける。
    Write,
    /// 自分のを直す。
    Edit,
    /// サインインへ。
    SignIn,
    /// 書けない (理由を出すだけ)。
    Disabled,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollCommentEntry {
    pub kind: PollCommentEntryKind,
    pub text: String,
}

/// 投票先の id と名前 (端末のマスタで引いたもの)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollCommentEntityName {
    pub entity_id: String,
    pub name: String,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollCommentSectionInput {
    pub comments: Vec<PollComment>,
    pub total: u32,
    pub has_more: bool,
    pub mine: Option<PollCommentMine>,
    pub hides: PollCommentLocalHides,
    /// 押して開いた畳み (通報で隠したもの)。
    pub revealed_ids: Vec<String>,
    pub signed_in: bool,
    pub now_ms: i64,
    /// 自分の投票先の名前 (書く入口の言葉に使う)。
    pub voted_names: Vec<PollCommentEntityName>,
    /// 詳細の区画なら件数を絞る。一覧なら None。
    pub limit: Option<u32>,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollCommentSectionView {
    pub rows: Vec<PollCommentRow>,
    /// 見出しの件数 (公開中の件数)。
    pub count_label: String,
    /// 「24件すべて見る」。区画に収まりきらないときだけ。
    pub see_all: Option<String>,
    pub entry: PollCommentEntry,
    /// 何も無いとき。
    pub is_empty: bool,
}

/// 行を作るのに要る、自分の分と端末の非表示。区画・一覧と行の下で同じ判断にする。
struct RowCtx<'a> {
    /// 通報したもの (Bad は除く)。画面から消す。
    reported: HashSet<&'a str>,
    /// Bad を付けたもの。畳んで「取り消す」を出す。
    bad: HashSet<&'a str>,
    liked: HashSet<&'a str>,
    hidden_ids: HashSet<&'a str>,
    hidden_authors: HashSet<&'a str>,
    revealed: HashSet<&'a str>,
    signed_in: bool,
    has_mine: bool,
    now_ms: i64,
}

impl<'a> RowCtx<'a> {
    fn new(mine: Option<&'a PollCommentMine>, hides: &'a PollCommentLocalHides, revealed: &'a [String], signed_in: bool, now_ms: i64) -> Self {
        RowCtx {
            reported: mine
                .map(|m| m.reported_ids.iter().filter(|id| !m.bad_ids.contains(id)).map(String::as_str).collect())
                .unwrap_or_default(),
            bad: mine.map(|m| m.bad_ids.iter().map(String::as_str).collect()).unwrap_or_default(),
            liked: mine.map(|m| m.liked_ids.iter().map(String::as_str).collect()).unwrap_or_default(),
            hidden_ids: hides.comment_ids.iter().map(String::as_str).collect(),
            hidden_authors: hides.author_public_ids.iter().map(String::as_str).collect(),
            revealed: revealed.iter().map(String::as_str).collect(),
            signed_in,
            has_mine: mine.is_some(),
            now_ms,
        }
    }

    fn row(&self, c: &PollComment, is_mine: bool) -> PollCommentRow {
        let by_author = c.author_public_id.as_deref().is_some_and(|a| self.hidden_authors.contains(a));
        let by_me = !is_mine && (self.hidden_ids.contains(c.id.as_str()) || by_author);
        let bad = !is_mine && self.bad.contains(c.id.as_str());
        let kind = if bad {
            PollCommentRowKind::BadByMe
        } else if by_me {
            PollCommentRowKind::HiddenByMe
        } else if !is_mine && c.status == PollCommentStatus::Hidden && !self.revealed.contains(c.id.as_str()) {
            PollCommentRowKind::Reported
        } else {
            PollCommentRowKind::Comment
        };
        let texts_collapsed = match kind {
            PollCommentRowKind::Comment => (None, None),
            PollCommentRowKind::Reported => (Some(tr("Bad が集まったため隠しています").to_string()), Some(tr("表示").to_string())),
            PollCommentRowKind::HiddenByMe => (Some(tr("非表示にしたコメント").to_string()), Some(tr("戻す").to_string())),
            PollCommentRowKind::BadByMe => (Some(tr("Bad を付けたコメント").to_string()), Some(tr("取り消す").to_string())),
        };
        let badge = match (is_mine, c.status) {
            (true, PollCommentStatus::Pending) => Some(tr("確認中（自分にだけ見えています）").to_string()),
            (true, PollCommentStatus::Hidden) => Some(tr("隠されています（運営が確認します）").to_string()),
            _ => None,
        };
        let mut time_label = relative_time(c.created_at.saturating_mul(1000), self.now_ms);
        if c.edited {
            time_label.push_str(tr("・編集済み"));
        }
        let published = c.status == PollCommentStatus::Published;
        PollCommentRow {
            comment: c.clone(),
            kind,
            is_mine,
            liked: self.liked.contains(c.id.as_str()),
            can_like: published && !is_mine && self.signed_in && self.has_mine && kind == PollCommentRowKind::Comment,
            time_label,
            badge,
            collapsed_text: texts_collapsed.0,
            collapsed_action: texts_collapsed.1,
            hidden_by_author: kind == PollCommentRowKind::HiddenByMe && by_author,
            can_hide: !is_mine && kind == PollCommentRowKind::Comment,
            can_report: !is_mine && self.signed_in && kind != PollCommentRowKind::HiddenByMe,
            // 運営に隠されたものは本人も直せない。
            can_edit: is_mine && c.status != PollCommentStatus::Hidden,
            can_bad: !is_mine
                && self.signed_in
                && self.has_mine
                && (kind == PollCommentRowKind::BadByMe || (published && kind == PollCommentRowKind::Comment)),
            bad,
        }
    }
}

pub fn poll_comment_section(input: &PollCommentSectionInput) -> PollCommentSectionView {
    let mine = input.mine.as_ref();
    let ctx = RowCtx::new(mine, &input.hides, &input.revealed_ids, input.signed_in, input.now_ms);
    let reported = &ctx.reported;
    let my_comment = mine.and_then(|m| m.comment.as_ref());
    let my_id = my_comment.map(|c| c.id.as_str());
    let row = |c: &PollComment, is_mine: bool| ctx.row(c, is_mine);

    let mut rows: Vec<PollCommentRow> = Vec::new();
    if let Some(c) = my_comment {
        rows.push(row(c, true));
    }
    let mut others = 0u32;
    for c in &input.comments {
        if Some(c.id.as_str()) == my_id || reported.contains(c.id.as_str()) {
            continue;
        }
        if let Some(limit) = input.limit {
            if rows.len() as u32 >= limit {
                break;
            }
        }
        others += 1;
        rows.push(row(c, false));
    }

    let entry = entry_for(input, my_comment);
    let available = input
        .comments
        .iter()
        .filter(|c| Some(c.id.as_str()) != my_id && !reported.contains(c.id.as_str()))
        .count() as u32;
    let see_all = (input.limit.is_some() && (input.has_more || others < available))
        .then(|| trf("{count}件のコメントをすべて見る", &[("count", &input.total)]));
    PollCommentSectionView {
        is_empty: rows.is_empty(),
        rows,
        count_label: input.total.to_string(),
        see_all,
        entry,
    }
}

fn entry_for(input: &PollCommentSectionInput, my_comment: Option<&PollComment>) -> PollCommentEntry {
    let disabled = |text: String| PollCommentEntry { kind: PollCommentEntryKind::Disabled, text };
    if !input.signed_in {
        return PollCommentEntry { kind: PollCommentEntryKind::SignIn, text: tr("サインインするとコメントを書けます").into() };
    }
    let Some(mine) = input.mine.as_ref() else {
        // サインインしているのに自分の分を読めなかった (通信の失敗)。
        return disabled(tr("コメントの状態を読み込めませんでした。引っぱって読み直してください").into());
    };
    if let Some(c) = my_comment {
        if c.status != PollCommentStatus::Hidden && mine.gate != PollCommentGate::Closed {
            return PollCommentEntry { kind: PollCommentEntryKind::Edit, text: tr("自分のコメントを直す").into() };
        }
    }
    match mine.gate {
        PollCommentGate::Ok => {
            let names: Vec<&str> = mine
                .voted_entity_ids
                .iter()
                .filter_map(|id| input.voted_names.iter().find(|n| &n.entity_id == id).map(|n| n.name.as_str()))
                .collect();
            let text = match names.as_slice() {
                [one] if mine.voted_entity_ids.len() == 1 => trf("{name} に入れた理由をコメント", &[("name", &one)]),
                _ => tr("投票した理由をコメント").into(),
            };
            PollCommentEntry { kind: PollCommentEntryKind::Write, text }
        }
        gate => disabled(gate_message(gate)),
    }
}

// ---------------------------------------------------------------------------
// ランキングの行の下 (投票先ごとに 1 件)
// ---------------------------------------------------------------------------

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollCommentInlineInput {
    pub top: PollCommentTop,
    pub mine: Option<PollCommentMine>,
    pub hides: PollCommentLocalHides,
    pub signed_in: bool,
    pub now_ms: i64,
}

/// 1 つの投票先の行の下に置くもの。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollCommentInline {
    pub entity_id: String,
    /// 行の下に出す 1 件 (自分のがあれば自分の、無ければ ♥ の多いもの)。
    pub row: Option<PollCommentRow>,
    /// 「ほか2件」。押すとその投票先だけの一覧を開く。
    pub more: Option<String>,
    /// その投票先の公開中の件数 (一覧の題に使う)。
    pub total: u32,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollCommentInlineView {
    /// 行の下に置くか。順位を伏せるお題の開催中は false で、今までどおり詳細の下にまとめる。
    pub enabled: bool,
    pub items: Vec<PollCommentInline>,
}

/// 投票先ごとに、ランキングの行の下に置く 1 件と「ほかN件」を決める。
///
/// - 自分のコメントは自分の投票先の下に出す (確認中・隠されたものも本人には札付きで出す)。
/// - ほかの人のものは ♥ の多い順で、通報したもの・端末で非表示にしたものは飛ばして次を出す。
///   (行の下では畳まない。畳んだ行は一覧で今までどおり出す)
pub fn poll_comment_inline(input: &PollCommentInlineInput) -> PollCommentInlineView {
    let mine = input.mine.as_ref();
    let ctx = RowCtx::new(mine, &input.hides, &[], input.signed_in, input.now_ms);
    let my_comment = mine.and_then(|m| m.comment.as_ref());
    let my_id = my_comment.map(|c| c.id.as_str());
    let my_entity = my_comment.and_then(|c| c.entity_id.as_deref());
    if input.top.hidden {
        // 順位を伏せるお題の開催中。ほかの人のコメントは区画にまとめ、自分のだけを自分の投票先の下に出す。
        let items = match (my_comment, my_entity) {
            (Some(c), Some(e)) => vec![PollCommentInline { entity_id: e.to_string(), row: Some(ctx.row(c, true)), more: None, total: 0 }],
            _ => vec![],
        };
        return PollCommentInlineView { enabled: false, items };
    }

    let mut items: Vec<PollCommentInline> = Vec::new();
    for g in &input.top.groups {
        let shown = if my_entity == Some(g.entity_id.as_str()) {
            my_comment.map(|c| ctx.row(c, true))
        } else {
            g.comments
                .iter()
                .filter(|c| Some(c.id.as_str()) != my_id && !ctx.reported.contains(c.id.as_str()))
                .map(|c| ctx.row(c, false))
                // Bad を付けたものは畳んだまま出す (「取り消す」で戻せるように)。
                .find(|r| matches!(r.kind, PollCommentRowKind::Comment | PollCommentRowKind::BadByMe))
        };
        // 公開中の件数から、出した 1 件 (公開中なら件数に入っている) を引く。
        let counted = shown.as_ref().is_some_and(|r| r.comment.status == PollCommentStatus::Published);
        let rest = g.total.saturating_sub(u32::from(counted));
        let more = match (&shown, rest) {
            (_, 0) => None,
            (Some(_), n) => Some(trf("ほか{n}件", &[("n", &n)])),
            (None, n) => Some(trf("{n}件のコメント", &[("n", &n)])),
        };
        items.push(PollCommentInline { entity_id: g.entity_id.clone(), row: shown, more, total: g.total });
    }
    // 自分のコメントがまだ件数に入っていない (確認中など) ときも、自分の投票先の下に出す。
    if let (Some(c), Some(e)) = (my_comment, my_entity) {
        if !items.iter().any(|i| i.entity_id == e) {
            items.push(PollCommentInline { entity_id: e.to_string(), row: Some(ctx.row(c, true)), more: None, total: 0 });
        }
    }
    PollCommentInlineView { enabled: true, items }
}

/// 投票した行の真下に、書く欄を開いてよいか。もう書いてある・書けない (新しいアカウント・締切・運営が隠した) ときは出さない。
/// 投票した直後は自分の分を読み直す前なので、「投票していない」でも出す (送るときにサーバーが確かめる)。
pub fn poll_comment_can_compose_inline(mine: Option<&PollCommentMine>) -> bool {
    mine.is_some_and(|m| m.comment.is_none() && matches!(m.gate, PollCommentGate::Ok | PollCommentGate::NotVoted))
}

/// 投票先で絞った一覧の題 (「天海春香 · コメント 3」)。
pub fn poll_comment_entity_list_title(name: &str, total: u32) -> String {
    trf("{name} · コメント {total}", &[("name", &name), ("total", &total)])
}

/// 書くシートで、どの投票先について書くかの初期値。直すときは今の投票先 (まだ投票していれば)。
pub fn poll_comment_default_entity(mine: &PollCommentMine) -> Option<String> {
    if let Some(e) = mine.comment.as_ref().and_then(|c| c.entity_id.clone()) {
        if mine.voted_entity_ids.contains(&e) {
            return Some(e);
        }
    }
    mine.voted_entity_ids.first().cloned()
}

#[cfg(test)]
mod tests {
    use super::*;

    const NOW_MS: i64 = 1_790_000_000_000;

    fn comment(id: &str, likes: u32, status: PollCommentStatus) -> PollComment {
        PollComment {
            id: id.into(),
            body: format!("{id} の本文"),
            entity_id: Some(format!("song-{id}")),
            author_name: format!("{id}P"),
            author_public_id: Some(format!("pub-{id}")),
            like_count: likes,
            status,
            created_at: NOW_MS / 1000 - 7200,
            edited: false,
        }
    }

    fn mine(comment: Option<PollComment>, gate: PollCommentGate) -> PollCommentMine {
        PollCommentMine {
            comment,
            liked_ids: vec![],
            reported_ids: vec![],
            bad_ids: vec![],
            voted_entity_ids: vec!["song-x".into()],
            gate,
        }
    }

    fn input(comments: Vec<PollComment>, mine: Option<PollCommentMine>) -> PollCommentSectionInput {
        PollCommentSectionInput {
            total: comments.len() as u32,
            comments,
            has_more: false,
            mine,
            hides: PollCommentLocalHides::default(),
            revealed_ids: vec![],
            signed_in: true,
            now_ms: NOW_MS,
            voted_names: vec![PollCommentEntityName { entity_id: "song-x".into(), name: "M@STERPIECE".into() }],
            limit: None,
        }
    }

    // ---- 数え方

    #[test]
    fn counts_graphemes_not_code_points() {
        // 家族の絵文字 (ZWJ でつないだ 7 スカラー) は 1 字。
        assert_eq!(poll_comment_char_count("👨‍👩‍👧‍👦"), 1);
        // 濁点を合成文字で書いても 1 字。
        assert_eq!(poll_comment_char_count("か\u{3099}"), 1);
        assert_eq!(poll_comment_char_count("秋の夜"), 3);
    }

    #[test]
    fn cleans_like_the_server() {
        assert_eq!(clean_body("  あ　　い  \r\n\r\n\r\nう\n\n"), "あ い\n\nう");
        assert_eq!(clean_body("\n\nあ"), "あ");
        assert_eq!(clean_body("   "), "");
    }

    #[test]
    fn draft_limits_and_counter() {
        let d = poll_comment_draft("秋はこれ", None);
        assert_eq!(d.counter_label, "4/140");
        assert!(d.can_send);
        let long = "あ".repeat(141);
        let d = poll_comment_draft(&long, None);
        assert!(d.over_limit && !d.can_send);
        // 140 ちょうどは送れる。絵文字は 1 字で数える。
        let d = poll_comment_draft(&"👍🏽".repeat(140), None);
        assert!(d.can_send, "{d:?}");
        let d = poll_comment_draft("1\n2\n3\n4\n5", None);
        assert!(d.too_many_lines && !d.can_send);
        assert_eq!(d.message.as_deref(), Some("4行までです"));
        assert!(!poll_comment_draft("  \n ", None).can_send);
    }

    // ---- 断られたとき

    #[test]
    fn ng_word_is_underlined_until_removed() {
        let body = "秋はこれ一択。ほかの曲はにわか向け";
        let r = poll_comment_rejection(422, r#"{"error":"x","code":"ng_word","word":"にわか"}"#, body);
        assert_eq!(r.kind, PollCommentRejectKind::NgWord);
        assert_eq!(r.message, "「にわか」は使えません。ほかの曲やファンを下げる言葉は載せられません。");
        let d = poll_comment_draft(body, Some(&r));
        assert!(!d.can_send);
        assert_eq!(d.highlights, vec![PollCommentRange { start: 12, end: 15 }]);
        assert_eq!(d.message.as_deref(), Some(r.message.as_str()));
        // ほかの所を直しても、語が残っていれば押せない。
        let d = poll_comment_draft("秋はこれ。ほかの曲はにわか向け", Some(&r));
        assert!(!d.can_send && d.highlights.len() == 1);
        // 語を消せば押せる。言葉も消える。
        let d = poll_comment_draft("秋はこれ一択。", Some(&r));
        assert!(d.can_send && d.message.is_none() && d.highlights.is_empty());
    }

    #[test]
    fn highlight_positions_are_unicode_scalars() {
        // 絵文字 (2 スカラー) の後ろでも位置がずれない。
        let r = poll_comment_rejection(422, r#"{"code":"ng_word","word":"キモい"}"#, "");
        let d = poll_comment_draft("👍🏽キモい", Some(&r));
        assert_eq!(d.highlights, vec![PollCommentRange { start: 2, end: 5 }]);
    }

    #[test]
    fn link_and_contact() {
        let body = "見て https://example.com ね";
        let r = poll_comment_rejection(422, r#"{"code":"link","word":"URL"}"#, body);
        assert_eq!(r.kind, PollCommentRejectKind::Link);
        assert_eq!(r.message, "「URL」は使えません。ほかのサイトへのリンクは載せられません。");
        let d = poll_comment_draft(body, Some(&r));
        assert!(!d.can_send);
        assert_eq!(d.highlights, vec![PollCommentRange { start: 3, end: 22 }]);
        assert!(poll_comment_draft("見てね", Some(&r)).can_send);

        let r = poll_comment_rejection(422, r#"{"code":"contact","word":"電話番号"}"#, "090-1234-5678");
        assert_eq!(r.message, "「電話番号」は使えません。連絡先は載せられません。");
        assert_eq!(poll_comment_draft("090-1234-5678", Some(&r)).highlights.len(), 1);

        // M@STER は連絡先ではない。番号を消せば送れる。
        let body = "IDOLM@STER最高 090 1234 5678";
        let r = poll_comment_rejection(422, r#"{"code":"contact","word":"電話番号"}"#, body);
        let d = poll_comment_draft(body, Some(&r));
        assert_eq!(d.highlights, vec![PollCommentRange { start: 13, end: 26 }]);
        assert!(!d.can_send);
        let d = poll_comment_draft("IDOLM@STER最高", Some(&r));
        assert!(d.can_send && d.highlights.is_empty() && d.message.is_none());
        // メールと、サーバーが見る末尾の URL。全角でも当たる。
        let r = poll_comment_rejection(422, r#"{"code":"contact","word":"メールアドレス"}"#, "");
        assert_eq!(poll_comment_draft("連絡は ａｂｃ＠ｅｘａｍｐｌｅ．ｃｏｍ へ", Some(&r)).highlights, vec![PollCommentRange { start: 4, end: 19 }]);
        let r = poll_comment_rejection(422, r#"{"code":"link","word":"URL"}"#, "");
        assert_eq!(poll_comment_draft("詳しくはfoo.netで", Some(&r)).highlights, vec![PollCommentRange { start: 4, end: 11 }]);
    }

    #[test]
    fn cooldown_keeps_send_enabled() {
        let r = poll_comment_rejection(429, r#"{"code":"cooldown","retryAfter":12}"#, "いい曲");
        assert_eq!(r.kind, PollCommentRejectKind::Cooldown);
        assert_eq!(r.retry_after, Some(12));
        let d = poll_comment_draft("いい曲", Some(&r));
        assert!(d.can_send);
        assert_eq!(d.message.as_deref(), Some("少し待ってから送ってください"));
        assert!(poll_comment_draft("いい曲です", Some(&r)).message.is_none());
        // 1 日の上限は別の言葉。
        let r = poll_comment_rejection(429, r#"{"error":"rate_limit_exceeded","limit":20}"#, "x");
        assert_eq!(r.kind, PollCommentRejectKind::DailyLimit);
    }

    #[test]
    fn blockers_and_other_errors() {
        let r = poll_comment_rejection(409, r#"{"code":"new_account"}"#, "x");
        assert_eq!(r.kind, PollCommentRejectKind::Blocked);
        assert_eq!(r.gate, Some(PollCommentGate::NewAccount));
        assert!(!poll_comment_draft("x", Some(&r)).can_send);
        assert_eq!(poll_comment_rejection(401, "", "x").kind, PollCommentRejectKind::SignedOut);
        assert_eq!(poll_comment_rejection(500, "not json", "x").kind, PollCommentRejectKind::Other);
    }

    // ---- 応答

    #[test]
    fn reads_page_and_mine() {
        let page = poll_comment_page_from_json(
            r#"{"comments":[{"id":"a1","body":"いい","entityId":null,"author":{"name":"","publicId":"p1"},
                "likeCount":3,"status":"hidden","createdAt":1790000000,"edited":true}],"total":5,"nextOffset":20}"#,
        )
        .unwrap();
        let c = &page.comments[0];
        assert_eq!(c.entity_id, None);
        assert_eq!(c.author_name, "名無しのP");
        assert_eq!(c.status, PollCommentStatus::Hidden);
        assert_eq!((page.total, page.next_offset), (5, Some(20)));

        let m = poll_comment_mine_from_json(
            r#"{"comment":null,"likedIds":["a"],"reportedIds":[],"votedEntityIds":["s1","s2"],"canWrite":"ok"}"#,
        )
        .unwrap();
        assert_eq!(m.gate, PollCommentGate::Ok);
        assert_eq!(poll_comment_default_entity(&m).as_deref(), Some("s1"));
        let m = poll_comment_mine_from_json(r#"{"comment":null,"canWrite":"what"}"#).unwrap();
        assert_eq!(m.gate, PollCommentGate::Closed, "知らない理由は書けない側");
        assert_eq!(
            poll_comment_like_from_json(r#"{"liked":true,"likeCount":4}"#),
            Some(PollCommentLikeResult { liked: true, like_count: 4 })
        );
    }

    #[test]
    fn requests() {
        let r = poll_comment_request(&PollCommentOp::List {
            poll_id: "p 1".into(),
            sort: PollCommentSort::Latest,
            offset: 20,
            limit: 999,
            entity_id: None,
        });
        assert_eq!((r.method.as_str(), r.path.as_str(), r.authorized), ("GET", "/polls/p%201/comments", false));
        assert_eq!(r.query[0].value, "latest");
        assert_eq!(r.query[1].value, "20");
        assert_eq!(r.query[2].value, "50");
        // 先頭・既定の件数は付けない (サーバーが捨てるキャッシュの鍵と同じ URL)。
        let r = poll_comment_request(&PollCommentOp::List {
            poll_id: "p1".into(),
            sort: PollCommentSort::Popular,
            offset: 0,
            limit: POLL_COMMENT_PAGE_SIZE,
            entity_id: None,
        });
        assert_eq!(r.query.len(), 1);
        let r = poll_comment_request(&PollCommentOp::List {
            poll_id: "p1".into(),
            sort: PollCommentSort::Popular,
            offset: 0,
            limit: POLL_COMMENT_PAGE_SIZE,
            entity_id: Some("i 1".into()),
        });
        assert_eq!((r.query[1].name.as_str(), r.query[1].value.as_str()), ("entityId", "i 1"));
        let r = poll_comment_request(&PollCommentOp::Top { poll_id: "p1".into() });
        assert_eq!((r.method.as_str(), r.path.as_str(), r.authorized), ("GET", "/polls/p1/comments/top", false));
        let r = poll_comment_request(&PollCommentOp::Write {
            poll_id: "p1".into(),
            entity_id: Some("s1".into()),
            body: " いい曲 \n\n\n".into(),
        });
        assert_eq!(r.method, "PUT");
        let v: serde_json::Value = serde_json::from_str(r.json_body.as_deref().unwrap()).unwrap();
        assert_eq!(v["body"], "いい曲");
        assert_eq!(v["entityId"], "s1");
        let r = poll_comment_request(&PollCommentOp::Like { comment_id: "c1".into(), on: false });
        assert_eq!((r.method.as_str(), r.path.as_str()), ("DELETE", "/poll-comments/c1/like"));
        let r = poll_comment_request(&PollCommentOp::Report { comment_id: "c1".into(), reason: "rivalry".into() });
        assert_eq!(r.json_body.as_deref(), Some(r#"{"reason":"rivalry"}"#));
    }

    // ---- 行の下

    fn group(entity: &str, total: u32, comments: Vec<PollComment>) -> PollCommentEntityGroup {
        PollCommentEntityGroup { entity_id: entity.into(), total, comments }
    }

    fn on(mut c: PollComment, entity: &str) -> PollComment {
        c.entity_id = Some(entity.into());
        c
    }

    fn inline_input(groups: Vec<PollCommentEntityGroup>, mine: Option<PollCommentMine>) -> PollCommentInlineInput {
        PollCommentInlineInput {
            top: PollCommentTop { hidden: false, groups },
            mine,
            hides: PollCommentLocalHides::default(),
            signed_in: true,
            now_ms: NOW_MS,
        }
    }

    #[test]
    fn inline_shows_top_comment_and_rest_count() {
        let a = on(comment("a", 9, PollCommentStatus::Published), "i_haruka");
        let b = on(comment("b", 3, PollCommentStatus::Published), "i_haruka");
        let c = on(comment("c", 1, PollCommentStatus::Published), "i_chihaya");
        let v = poll_comment_inline(&inline_input(
            vec![group("i_haruka", 3, vec![a, b]), group("i_chihaya", 1, vec![c])],
            None,
        ));
        assert!(v.enabled);
        assert_eq!(v.items[0].row.as_ref().unwrap().comment.id, "a");
        assert_eq!(v.items[0].more.as_deref(), Some("ほか2件"));
        assert_eq!(v.items[1].row.as_ref().unwrap().comment.id, "c");
        assert_eq!(v.items[1].more, None);
    }

    #[test]
    fn inline_puts_mine_under_my_entity_first() {
        let a = on(comment("a", 9, PollCommentStatus::Published), "i_haruka");
        let me = on(comment("me", 0, PollCommentStatus::Published), "i_haruka");
        let mut m = mine(Some(me.clone()), PollCommentGate::Ok);
        m.voted_entity_ids = vec!["i_haruka".into()];
        let v = poll_comment_inline(&inline_input(vec![group("i_haruka", 2, vec![a, me])], Some(m)));
        let r = v.items[0].row.as_ref().unwrap();
        assert!(r.is_mine);
        assert_eq!(r.comment.id, "me");
        assert_eq!(v.items[0].more.as_deref(), Some("ほか1件"));
    }

    #[test]
    fn inline_shows_my_pending_comment_even_without_group() {
        let me = on(comment("me", 0, PollCommentStatus::Pending), "i_rin");
        let v = poll_comment_inline(&inline_input(vec![], Some(mine(Some(me), PollCommentGate::Ok))));
        assert_eq!(v.items.len(), 1);
        assert_eq!(v.items[0].entity_id, "i_rin");
        assert_eq!(v.items[0].row.as_ref().unwrap().badge.as_deref(), Some("確認中（自分にだけ見えています）"));
        assert_eq!(v.items[0].more, None);
    }

    #[test]
    fn inline_skips_reported_and_hidden_by_me() {
        let a = on(comment("a", 9, PollCommentStatus::Published), "i_haruka");
        let b = on(comment("b", 5, PollCommentStatus::Published), "i_haruka");
        let c = on(comment("c", 1, PollCommentStatus::Published), "i_haruka");
        let mut m = mine(None, PollCommentGate::Ok);
        m.reported_ids = vec!["a".into()];
        let mut input = inline_input(vec![group("i_haruka", 3, vec![a, b.clone(), c])], Some(m));
        input.hides.author_public_ids = vec![b.author_public_id.clone().unwrap()];
        let v = poll_comment_inline(&input);
        assert_eq!(v.items[0].row.as_ref().unwrap().comment.id, "c");
        assert_eq!(v.items[0].more.as_deref(), Some("ほか2件"));
        // 全部隠したら、件数だけ出して一覧へ。
        input.hides.comment_ids = vec!["c".into()];
        let v = poll_comment_inline(&input);
        assert_eq!(v.items[0].row, None);
        assert_eq!(v.items[0].more.as_deref(), Some("3件のコメント"));
    }

    #[test]
    fn bad_folds_the_comment_and_can_be_undone() {
        let a = on(comment("a", 9, PollCommentStatus::Published), "i_haruka");
        let b = on(comment("b", 3, PollCommentStatus::Published), "i_haruka");
        let mut m = mine(None, PollCommentGate::Ok);
        m.reported_ids = vec!["a".into(), "b".into()];
        m.bad_ids = vec!["a".into()];
        let v = poll_comment_inline(&inline_input(vec![group("i_haruka", 2, vec![a.clone(), b])], Some(m.clone())));
        let r = v.items[0].row.as_ref().unwrap();
        assert_eq!((r.comment.id.as_str(), r.kind), ("a", PollCommentRowKind::BadByMe));
        assert_eq!(r.collapsed_text.as_deref(), Some("Bad を付けたコメント"));
        assert!(r.can_bad && r.bad && !r.can_like);
        // Bad を付けていない公開中のものは押せる。自分のには出さない。
        m.bad_ids.clear();
        m.reported_ids.clear();
        let v = poll_comment_inline(&inline_input(vec![group("i_haruka", 1, vec![a])], Some(m)));
        let r = v.items[0].row.as_ref().unwrap();
        assert!(r.can_bad && !r.bad && r.kind == PollCommentRowKind::Comment);
        let r = poll_comment_request(&PollCommentOp::Bad { comment_id: "c1".into(), on: true });
        assert_eq!((r.method.as_str(), r.json_body.as_deref()), ("POST", Some(r#"{"reason":"bad"}"#)));
        let r = poll_comment_request(&PollCommentOp::Bad { comment_id: "c1".into(), on: false });
        assert_eq!((r.method.as_str(), r.path.as_str(), r.json_body), ("DELETE", "/poll-comments/c1/report", None));
        let m = poll_comment_mine_from_json(r#"{"comment":null,"reportedIds":["x"],"badIds":["x"],"canWrite":"ok"}"#).unwrap();
        assert_eq!(m.bad_ids, vec!["x".to_string()]);
    }

    #[test]
    fn compose_inline_only_when_nothing_written_and_allowed() {
        assert!(!poll_comment_can_compose_inline(None));
        assert!(poll_comment_can_compose_inline(Some(&mine(None, PollCommentGate::Ok))));
        assert!(poll_comment_can_compose_inline(Some(&mine(None, PollCommentGate::NotVoted))), "投票した直後");
        assert!(!poll_comment_can_compose_inline(Some(&mine(None, PollCommentGate::NewAccount))));
        let written = comment("me", 0, PollCommentStatus::Pending);
        assert!(!poll_comment_can_compose_inline(Some(&mine(Some(written), PollCommentGate::Ok))));
    }

    #[test]
    fn hidden_poll_puts_only_mine_under_my_row() {
        let me = on(comment("me", 0, PollCommentStatus::Published), "i_rin");
        let mut input = inline_input(vec![], Some(mine(Some(me), PollCommentGate::Ok)));
        input.top.hidden = true;
        let v = poll_comment_inline(&input);
        assert!(!v.enabled);
        assert_eq!(v.items.len(), 1);
        assert_eq!(v.items[0].entity_id, "i_rin");
    }

    #[test]
    fn inline_is_off_while_entities_are_hidden() {
        let mut input = inline_input(vec![], None);
        input.top.hidden = true;
        assert_eq!(poll_comment_inline(&input), PollCommentInlineView { enabled: false, items: vec![] });
        let top = poll_comment_top_from_json(
            r#"{"hidden":false,"groups":[{"entityId":"i1","total":2,"comments":[{"id":"c1","body":"x","entityId":"i1","author":{"name":"P","publicId":"p1"},"likeCount":3,"status":"published","createdAt":1,"edited":false}]}]}"#,
        )
        .unwrap();
        assert_eq!(top.groups[0].total, 2);
        assert_eq!(top.groups[0].comments[0].like_count, 3);
        assert_eq!(poll_comment_entity_list_title("天海春香", 3), "天海春香 · コメント 3");
    }

    // ---- 区画

    #[test]
    fn mine_first_then_three_and_see_all() {
        let comments: Vec<_> = (0..5).map(|i| comment(&format!("c{i}"), 10 - i, PollCommentStatus::Published)).collect();
        let mut my = comment("me", 0, PollCommentStatus::Pending);
        my.author_name = "わたし".into();
        let mut inp = input(comments, Some(mine(Some(my), PollCommentGate::Ok)));
        inp.limit = Some(3);
        inp.total = 24;
        let v = poll_comment_section(&inp);
        assert_eq!(v.rows.iter().map(|r| r.comment.id.as_str()).collect::<Vec<_>>(), ["me", "c0", "c1"]);
        assert_eq!(v.rows[0].badge.as_deref(), Some("確認中（自分にだけ見えています）"));
        assert!(v.rows[0].can_edit && !v.rows[0].can_like && !v.rows[0].can_report);
        assert_eq!(v.see_all.as_deref(), Some("24件のコメントをすべて見る"));
        assert_eq!(v.count_label, "24");
        assert_eq!(v.entry.kind, PollCommentEntryKind::Edit);
        assert_eq!(v.rows[1].time_label, "2時間前");
    }

    #[test]
    fn no_see_all_when_everything_fits() {
        let comments: Vec<_> = (0..2).map(|i| comment(&format!("c{i}"), 1, PollCommentStatus::Published)).collect();
        let mut inp = input(comments, Some(mine(None, PollCommentGate::Ok)));
        inp.limit = Some(3);
        let v = poll_comment_section(&inp);
        assert_eq!(v.rows.len(), 2);
        assert_eq!(v.see_all, None);
        assert_eq!(v.entry.text, "M@STERPIECE に入れた理由をコメント");
    }

    #[test]
    fn reported_by_me_disappears_and_hidden_ones_fold() {
        let comments = vec![
            comment("a", 3, PollCommentStatus::Published),
            comment("b", 2, PollCommentStatus::Hidden),
            comment("c", 1, PollCommentStatus::Published),
            comment("d", 0, PollCommentStatus::Published),
        ];
        let mut m = mine(None, PollCommentGate::Ok);
        m.reported_ids = vec!["a".into()];
        m.liked_ids = vec!["c".into()];
        let mut inp = input(comments, Some(m));
        inp.hides = PollCommentLocalHides { comment_ids: vec![], author_public_ids: vec!["pub-d".into()] };
        let v = poll_comment_section(&inp);
        let kinds: Vec<_> = v.rows.iter().map(|r| (r.comment.id.as_str(), r.kind)).collect();
        assert_eq!(
            kinds,
            [
                ("b", PollCommentRowKind::Reported),
                ("c", PollCommentRowKind::Comment),
                ("d", PollCommentRowKind::HiddenByMe)
            ]
        );
        assert_eq!(v.rows[0].collapsed_text.as_deref(), Some("Bad が集まったため隠しています"));
        assert!(v.rows[1].liked && v.rows[1].can_like && v.rows[1].can_hide);
        assert!(v.rows[2].hidden_by_author);
        assert_eq!(v.rows[2].collapsed_action.as_deref(), Some("戻す"));

        // 押して開くと中身が出る (♥ は押せない)。
        inp.revealed_ids = vec!["b".into()];
        let v = poll_comment_section(&inp);
        assert_eq!(v.rows[0].kind, PollCommentRowKind::Comment);
        assert!(!v.rows[0].can_like);
    }

    #[test]
    fn entry_texts_by_gate() {
        let text = |gate, signed_in| {
            let mut inp = input(vec![], Some(mine(None, gate)));
            inp.signed_in = signed_in;
            poll_comment_section(&inp).entry
        };
        assert_eq!(text(PollCommentGate::Ok, false).kind, PollCommentEntryKind::SignIn);
        assert_eq!(text(PollCommentGate::NotVoted, true).text, "投票するとコメントを書けます");
        assert_eq!(text(PollCommentGate::NewAccount, true).kind, PollCommentEntryKind::Disabled);
        assert_eq!(text(PollCommentGate::Closed, true).text, "締切から30日たったので、新しいコメントは書けません");
        assert_eq!(text(PollCommentGate::Removed, true).text, "このお題のあなたのコメントは運営が隠したため、書けません");
        let mut m = mine(None, PollCommentGate::Ok);
        m.voted_entity_ids = vec!["song-x".into(), "song-y".into()];
        let v = poll_comment_section(&input(vec![], Some(m)));
        assert_eq!(v.entry.text, "投票した理由をコメント");
        assert!(v.is_empty);
    }

    #[test]
    fn hidden_own_comment_cannot_be_edited() {
        let my = comment("me", 0, PollCommentStatus::Hidden);
        let v = poll_comment_section(&input(vec![], Some(mine(Some(my), PollCommentGate::Removed))));
        assert_eq!(v.rows[0].kind, PollCommentRowKind::Comment, "自分のは畳まない");
        assert_eq!(v.rows[0].badge.as_deref(), Some("隠されています（運営が確認します）"));
        assert!(!v.rows[0].can_edit);
        assert_eq!(v.entry.kind, PollCommentEntryKind::Disabled);
    }

    #[test]
    fn texts_and_reasons() {
        assert_eq!(poll_comment_report_reasons().len(), 5);
        assert_eq!(poll_comment_report_reasons()[0].wire, "rivalry");
        assert!(poll_comment_texts().compose_rule.contains("URL"));
        assert_eq!(poll_comment_sort_options()[0].sort, PollCommentSort::Popular);
    }
}
