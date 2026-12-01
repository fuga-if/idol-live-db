//! ファンアート (描いた本人が作者登録して投稿する絵) の、アプリ側の規則。
//!
//! サーバは `imas-live-api/src/routes/fanart.ts`。上限の数はサーバと同じにしてある
//! (サーバが最後の砦。ここは送る前に分かることを先に知らせるため)。
//!
//! - **画像はアプリで描き直してから送る** ([`image_plan`])。位置情報などのメタデータを落とし、
//!   本体は長辺 2048px、一覧用の縮小画像は長辺 640px。短辺が 320px に届かない絵と、
//!   縦横の比が 4 倍を超える絵は受け付けない (サーバも同じ)。
//! - **見た目の指紋 (dHash)** は縮小画像を 9×8 の灰色に縮めた画素から作る ([`dhash`])。
//!   各行で左の画素が右より明るければ 1。行の順・左から順に詰めた 64 ビットを 16 桁の hex。
//!   サーバは別の人の絵とこの値を見比べて、ほぼ同じなら確認待ちにする (無断転載の見分け)。
//!   縮める処理だけは OS の画像の部品で行い、画素から先はここ。
//! - **元の投稿の URL** は pixiv の作品・X の投稿・Bluesky の投稿だけ ([`normalize_source_url`])。
//!   共有ボタンで写した URL に付く `?s=20` などは落とし、twitter.com は x.com に揃える。
//! - **一覧の石垣** ([`board_layout`]) は、縦横比を保ったまま列の短い方へ順に積む。
//!   続きを読み足しても前の絵の位置は動かない (前から順に決めるので)。見ない作者の絵はここで外す。
//! - 文言 (注意・状態・通報の理由) もここに置く (両 OS で同じ言い方にするため)。

/// 題の上限 (文字数)。
pub const TITLE_MAX: u32 = 40;
/// ひとことの上限 (文字数)。
pub const CAPTION_MAX: u32 = 200;
/// 作者名の上限 (文字数)。
pub const ARTIST_NAME_MAX: u32 = 20;
/// 1 枚に付けられるアイドルの数。
pub const MAX_IDOLS: u32 = 10;
/// 1 枚に付けられる曲の数。
pub const MAX_SONGS: u32 = 5;
/// 1 枚に付けられる公演の数。
pub const MAX_SHOWS: u32 = 5;

/// 本体の長辺 (これより大きい絵は縮める)。
pub const FULL_LONG_SIDE: u32 = 2048;
/// 本体の短辺の下限 (これより小さい絵は受け付けない)。
pub const FULL_MIN_SHORT_SIDE: u32 = 320;
/// 縮小画像の長辺。
pub const THUMB_LONG_SIDE: u32 = 640;
/// 長辺 ÷ 短辺 の上限。
pub const MAX_ASPECT: f64 = 4.0;
/// 本体の JPEG の上限 (バイト)。
pub const FULL_MAX_BYTES: u32 = 5 * 1024 * 1024;
/// 縮小画像の JPEG の上限 (バイト)。
pub const THUMB_MAX_BYTES: u32 = 512 * 1024;
/// JPEG の画質。上から順に試し、上限に収まった最初のものを使う。
pub const JPEG_QUALITIES: [f32; 6] = [0.9, 0.82, 0.74, 0.66, 0.58, 0.5];

/// dHash に縮める大きさ (横)。
pub const DHASH_WIDTH: u32 = 9;
/// dHash に縮める大きさ (縦)。
pub const DHASH_HEIGHT: u32 = 8;

// ---------------------------------------------------------------------------
// 画像
// ---------------------------------------------------------------------------

/// 受け付けない絵の理由。
#[derive(uniffi::Enum, Clone, Debug, PartialEq, Eq)]
pub enum FanartImageProblem {
    /// 短辺が足りない。
    TooSmall { min_side: u32 },
    /// 細長すぎる。
    TooNarrow,
}

/// 選んだ絵をどの大きさに描き直すか。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct FanartImagePlan {
    pub full_width: u32,
    pub full_height: u32,
    pub thumb_width: u32,
    pub thumb_height: u32,
    /// 受け付けないときの理由 (大きさは 0)。
    pub problem: Option<FanartImageProblem>,
}

/// 送るときの上限と画質の段 (と入力の上限)。
#[derive(uniffi::Record, Clone, Debug, PartialEq)]
pub struct FanartUploadLimits {
    pub full_max_bytes: u32,
    pub thumb_max_bytes: u32,
    /// 上から順に試す JPEG の画質 (0〜1)。
    pub jpeg_qualities: Vec<f32>,
    pub dhash_width: u32,
    pub dhash_height: u32,
    /// 題・ひとこと・作者名の上限 (文字数。入力欄の数の表示に使う)。
    pub title_max: u32,
    pub caption_max: u32,
    pub artist_name_max: u32,
}

pub fn upload_limits() -> FanartUploadLimits {
    FanartUploadLimits {
        full_max_bytes: FULL_MAX_BYTES,
        thumb_max_bytes: THUMB_MAX_BYTES,
        jpeg_qualities: JPEG_QUALITIES.to_vec(),
        dhash_width: DHASH_WIDTH,
        dhash_height: DHASH_HEIGHT,
        title_max: TITLE_MAX,
        caption_max: CAPTION_MAX,
        artist_name_max: ARTIST_NAME_MAX,
    }
}

fn scaled(width: u32, height: u32, long_side: u32) -> (u32, u32) {
    let long = width.max(height);
    if long <= long_side {
        return (width, height);
    }
    let r = long_side as f64 / long as f64;
    let w = ((width as f64 * r).round() as u32).max(1);
    let h = ((height as f64 * r).round() as u32).max(1);
    (w, h)
}

/// 元の絵の大きさ (画素) から、本体と縮小画像の大きさを決める。
pub fn image_plan(width: u32, height: u32) -> FanartImagePlan {
    let reject = |p| FanartImagePlan { full_width: 0, full_height: 0, thumb_width: 0, thumb_height: 0, problem: Some(p) };
    let short = width.min(height);
    let long = width.max(height);
    if short < FULL_MIN_SHORT_SIDE {
        return reject(FanartImageProblem::TooSmall { min_side: FULL_MIN_SHORT_SIDE });
    }
    if long as f64 / short as f64 > MAX_ASPECT {
        return reject(FanartImageProblem::TooNarrow);
    }
    let (fw, fh) = scaled(width, height, FULL_LONG_SIDE);
    let (tw, th) = scaled(width, height, THUMB_LONG_SIDE);
    FanartImagePlan { full_width: fw, full_height: fh, thumb_width: tw, thumb_height: th, problem: None }
}

pub fn image_problem_message(problem: &FanartImageProblem) -> String {
    match problem {
        FanartImageProblem::TooSmall { min_side } => {
            format!("絵が小さすぎます。短い方の辺が {min_side} ピクセル以上の画像を選んでください。")
        }
        FanartImageProblem::TooNarrow => "細長すぎる画像は投稿できません。縦と横の比が 4 倍までの画像を選んでください。".into(),
    }
}

/// 9×8 の灰色の画素 (行ごと・左から、0〜255) から dHash を作る。数が合わなければ None。
pub fn dhash(gray: &[u8]) -> Option<String> {
    let (w, h) = (DHASH_WIDTH as usize, DHASH_HEIGHT as usize);
    if gray.len() != w * h {
        return None;
    }
    let mut bits: u64 = 0;
    for y in 0..h {
        for x in 0..w - 1 {
            let left = gray[y * w + x];
            let right = gray[y * w + x + 1];
            bits = (bits << 1) | u64::from(left > right);
        }
    }
    Some(format!("{bits:016x}"))
}

// ---------------------------------------------------------------------------
// URL
// ---------------------------------------------------------------------------

/// 前後の空白を落とし、スキームが無ければ https を足して、ホスト (小文字) とパスの片に分ける。
/// クエリとフラグメントは捨てる。
fn split_url(raw: &str) -> Option<(String, Vec<String>)> {
    let t = raw.trim();
    if t.is_empty() {
        return None;
    }
    let rest = if let Some(r) = t.strip_prefix("https://") {
        r
    } else if let Some(r) = t.strip_prefix("http://") {
        r
    } else if t.contains("://") {
        return None;
    } else {
        t
    };
    let rest = rest.split(['?', '#']).next().unwrap_or("");
    let mut parts = rest.split('/');
    let host = parts.next()?.to_ascii_lowercase();
    if host.is_empty() {
        return None;
    }
    let segs: Vec<String> = parts.filter(|s| !s.is_empty()).map(str::to_string).collect();
    Some((host, segs))
}

fn all_digits(s: &str, max: usize) -> bool {
    !s.is_empty() && s.len() <= max && s.bytes().all(|b| b.is_ascii_digit())
}

fn is_x_handle(s: &str) -> bool {
    !s.is_empty() && s.len() <= 15 && s.bytes().all(|b| b.is_ascii_alphanumeric() || b == b'_')
}

fn is_x_host(host: &str) -> bool {
    matches!(host, "x.com" | "www.x.com" | "mobile.x.com" | "twitter.com" | "www.twitter.com" | "mobile.twitter.com")
}

fn is_pixiv_host(host: &str) -> bool {
    matches!(host, "pixiv.net" | "www.pixiv.net")
}

/// 元の投稿の URL を揃える。空なら `Ok(None)`、受け付けない形なら `Err(())`。
pub fn normalize_source_url(raw: &str) -> Result<Option<String>, ()> {
    if raw.trim().is_empty() {
        return Ok(None);
    }
    let (host, segs) = split_url(raw).ok_or(())?;
    let s: Vec<&str> = segs.iter().map(String::as_str).collect();
    if is_pixiv_host(&host) {
        let s = if s.first() == Some(&"en") { &s[1..] } else { &s[..] };
        if s.len() == 2 && s[0] == "artworks" && all_digits(s[1], 12) {
            return Ok(Some(format!("https://www.pixiv.net/artworks/{}", s[1])));
        }
        return Err(());
    }
    if is_x_host(&host) {
        // /<id>/status/<数字> (後ろの /photo/1 などは落とす)
        if s.len() >= 3 && is_x_handle(s[0]) && s[1] == "status" && all_digits(s[2], 25) {
            return Ok(Some(format!("https://x.com/{}/status/{}", s[0], s[2])));
        }
        return Err(());
    }
    if host == "bsky.app" {
        let ok_handle = |h: &str| !h.is_empty() && h.len() <= 100 && h.bytes().all(|b| b.is_ascii_alphanumeric() || b == b'.' || b == b':' || b == b'-');
        let ok_key = |k: &str| !k.is_empty() && k.len() <= 20 && k.bytes().all(|b| b.is_ascii_alphanumeric());
        if s.len() == 4 && s[0] == "profile" && ok_handle(s[1]) && s[2] == "post" && ok_key(s[3]) {
            return Ok(Some(format!("https://bsky.app/profile/{}/post/{}", s[1], s[3])));
        }
        return Err(());
    }
    Err(())
}

/// 作者の pixiv の URL を揃える (`https://www.pixiv.net/users/数字`)。
pub fn normalize_pixiv_user_url(raw: &str) -> Result<Option<String>, ()> {
    let t = raw.trim();
    if t.is_empty() {
        return Ok(None);
    }
    let (host, segs) = split_url(t).ok_or(())?;
    if !is_pixiv_host(&host) {
        return Err(());
    }
    let s: Vec<&str> = segs.iter().map(String::as_str).collect();
    let s = if s.first() == Some(&"en") { &s[1..] } else { &s[..] };
    if s.len() == 2 && s[0] == "users" && all_digits(s[1], 12) {
        return Ok(Some(format!("https://www.pixiv.net/users/{}", s[1])));
    }
    Err(())
}

/// 作者の X の URL を揃える (`https://x.com/ID`)。`@ID` や ID だけでもよい。
pub fn normalize_x_user_url(raw: &str) -> Result<Option<String>, ()> {
    let t = raw.trim();
    if t.is_empty() {
        return Ok(None);
    }
    let bare = t.strip_prefix('@').unwrap_or(t);
    if is_x_handle(bare) {
        return Ok(Some(format!("https://x.com/{bare}")));
    }
    let (host, segs) = split_url(t).ok_or(())?;
    if is_x_host(&host) && segs.len() == 1 && is_x_handle(&segs[0]) {
        return Ok(Some(format!("https://x.com/{}", segs[0])));
    }
    Err(())
}

// ---------------------------------------------------------------------------
// 投稿の入力
// ---------------------------------------------------------------------------

/// 投稿の入力。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct FanartDraftInput {
    pub idol_count: u32,
    pub song_count: u32,
    pub show_count: u32,
    pub title: String,
    pub caption: String,
    pub source_url: String,
    /// 「自分で描いた絵です。…AI 生成ではありません」
    pub agreed_own_work: bool,
    /// 「成人向け・実在の演者を描いたものではありません」
    pub agreed_content: bool,
}

#[derive(uniffi::Enum, Clone, Debug, PartialEq, Eq)]
pub enum FanartDraftIssue {
    NoIdol,
    TooManyIdols { max: u32 },
    TooManySongs { max: u32 },
    TooManyShows { max: u32 },
    TitleTooLong { max: u32 },
    CaptionTooLong { max: u32 },
    SourceUrlInvalid,
    NotAgreed,
}

/// 整えた値と、送れるか。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct FanartDraftCheck {
    pub title: Option<String>,
    pub caption: Option<String>,
    pub source_url: Option<String>,
    pub issues: Vec<FanartDraftIssue>,
    pub can_submit: bool,
}

fn trimmed(s: &str) -> Option<String> {
    let t = s.trim();
    (!t.is_empty()).then(|| t.to_string())
}

fn char_len(s: &Option<String>) -> u32 {
    s.as_deref().map_or(0, |t| t.chars().count() as u32)
}

pub fn check_draft(input: &FanartDraftInput) -> FanartDraftCheck {
    let mut issues = Vec::new();
    if input.idol_count == 0 {
        issues.push(FanartDraftIssue::NoIdol);
    } else if input.idol_count > MAX_IDOLS {
        issues.push(FanartDraftIssue::TooManyIdols { max: MAX_IDOLS });
    }
    if input.song_count > MAX_SONGS {
        issues.push(FanartDraftIssue::TooManySongs { max: MAX_SONGS });
    }
    if input.show_count > MAX_SHOWS {
        issues.push(FanartDraftIssue::TooManyShows { max: MAX_SHOWS });
    }
    let title = trimmed(&input.title);
    if char_len(&title) > TITLE_MAX {
        issues.push(FanartDraftIssue::TitleTooLong { max: TITLE_MAX });
    }
    // ひとことは改行を残す (前後の空白だけ落とす)。
    let caption = trimmed(&input.caption);
    if char_len(&caption) > CAPTION_MAX {
        issues.push(FanartDraftIssue::CaptionTooLong { max: CAPTION_MAX });
    }
    let source_url = match normalize_source_url(&input.source_url) {
        Ok(u) => u,
        Err(()) => {
            issues.push(FanartDraftIssue::SourceUrlInvalid);
            None
        }
    };
    if !(input.agreed_own_work && input.agreed_content) {
        issues.push(FanartDraftIssue::NotAgreed);
    }
    let can_submit = issues.is_empty();
    FanartDraftCheck { title, caption, source_url, issues, can_submit }
}

pub fn draft_issue_message(issue: &FanartDraftIssue) -> String {
    match issue {
        FanartDraftIssue::NoIdol => "描いたアイドルを 1 人以上選んでください。".into(),
        FanartDraftIssue::TooManyIdols { max } => format!("アイドルは {max} 人までです。"),
        FanartDraftIssue::TooManySongs { max } => format!("曲は {max} 曲までです。"),
        FanartDraftIssue::TooManyShows { max } => format!("公演は {max} つまでです。"),
        FanartDraftIssue::TitleTooLong { max } => format!("題は {max} 字までです。"),
        FanartDraftIssue::CaptionTooLong { max } => format!("ひとことは {max} 字までです。"),
        FanartDraftIssue::SourceUrlInvalid => {
            "元の投稿は pixiv の作品・X の投稿・Bluesky の投稿の URL を入れてください。".into()
        }
        FanartDraftIssue::NotAgreed => "確認の 2 つにチェックを入れてください。".into(),
    }
}

// ---------------------------------------------------------------------------
// 作者登録
// ---------------------------------------------------------------------------

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct FanartArtistInput {
    pub name: String,
    pub pixiv: String,
    pub x: String,
    pub agreed_to_rules: bool,
}

#[derive(uniffi::Enum, Clone, Debug, PartialEq, Eq)]
pub enum FanartArtistIssue {
    NameEmpty,
    NameTooLong { max: u32 },
    PixivInvalid,
    XInvalid,
    NotAgreed,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct FanartArtistCheck {
    pub name: String,
    pub pixiv_url: Option<String>,
    pub x_url: Option<String>,
    pub issues: Vec<FanartArtistIssue>,
    pub can_save: bool,
}

pub fn check_artist(input: &FanartArtistInput) -> FanartArtistCheck {
    let mut issues = Vec::new();
    let name = input.name.trim().to_string();
    if name.is_empty() {
        issues.push(FanartArtistIssue::NameEmpty);
    } else if name.chars().count() as u32 > ARTIST_NAME_MAX {
        issues.push(FanartArtistIssue::NameTooLong { max: ARTIST_NAME_MAX });
    }
    let pixiv_url = normalize_pixiv_user_url(&input.pixiv).unwrap_or_else(|()| {
        issues.push(FanartArtistIssue::PixivInvalid);
        None
    });
    let x_url = normalize_x_user_url(&input.x).unwrap_or_else(|()| {
        issues.push(FanartArtistIssue::XInvalid);
        None
    });
    if !input.agreed_to_rules {
        issues.push(FanartArtistIssue::NotAgreed);
    }
    let can_save = issues.is_empty();
    FanartArtistCheck { name, pixiv_url, x_url, issues, can_save }
}

pub fn artist_issue_message(issue: &FanartArtistIssue) -> String {
    match issue {
        FanartArtistIssue::NameEmpty => "作者名を入れてください。".into(),
        FanartArtistIssue::NameTooLong { max } => format!("作者名は {max} 字までです。"),
        FanartArtistIssue::PixivInvalid => "pixiv はプロフィールの URL (pixiv.net/users/数字) を入れてください。".into(),
        FanartArtistIssue::XInvalid => "X は ID (@なし) かプロフィールの URL を入れてください。".into(),
        FanartArtistIssue::NotAgreed => "投稿のルールへの同意が要ります。".into(),
    }
}

// ---------------------------------------------------------------------------
// 一覧
// ---------------------------------------------------------------------------

/// 一覧に並べる 1 枚 (縮小画像の大きさと作者)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct FanartTileInput {
    pub artist_id: Option<String>,
    pub width: u32,
    pub height: u32,
}

/// 石垣の並び。列ごとに、入力の添字を上から順に。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct FanartBoardLayout {
    pub columns: Vec<Vec<u32>>,
    /// 見ない作者で外した数。
    pub hidden_count: u32,
}

fn is_blocked(tile: &FanartTileInput, blocked: &[String]) -> bool {
    tile.artist_id.as_ref().is_some_and(|a| blocked.iter().any(|b| b == a))
}

/// 縦横比を保って列の短い方へ順に積む (同じ高さなら左)。見ない作者の絵は外す。
pub fn board_layout(tiles: &[FanartTileInput], blocked_artist_ids: &[String], column_count: u32) -> FanartBoardLayout {
    let n = column_count.max(1) as usize;
    let mut columns: Vec<Vec<u32>> = vec![Vec::new(); n];
    let mut heights = vec![0.0f64; n];
    let mut hidden = 0u32;
    for (i, t) in tiles.iter().enumerate() {
        if is_blocked(t, blocked_artist_ids) {
            hidden += 1;
            continue;
        }
        // 大きさの分からない絵は正方形として積む。
        let ratio = if t.width == 0 || t.height == 0 { 1.0 } else { t.height as f64 / t.width as f64 };
        let mut col = 0;
        for c in 1..n {
            if heights[c] + 1e-9 < heights[col] {
                col = c;
            }
        }
        columns[col].push(i as u32);
        heights[col] += ratio;
    }
    FanartBoardLayout { columns, hidden_count: hidden }
}

/// 見ない作者の絵を外して、先頭から `limit` 枚 (詳細の段の 3 枚)。添字を返す。
pub fn visible_indices(tiles: &[FanartTileInput], blocked_artist_ids: &[String], limit: u32) -> Vec<u32> {
    tiles
        .iter()
        .enumerate()
        .filter(|(_, t)| !is_blocked(t, blocked_artist_ids))
        .take(limit as usize)
        .map(|(i, _)| i as u32)
        .collect()
}

// ---------------------------------------------------------------------------
// 状態・通報
// ---------------------------------------------------------------------------

#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq)]
pub enum FanartStatus {
    Pending,
    Published,
    Hidden,
    Rejected,
    Unknown,
}

pub fn status_from_raw(raw: &str) -> FanartStatus {
    match raw {
        "pending" => FanartStatus::Pending,
        "published" => FanartStatus::Published,
        "hidden" => FanartStatus::Hidden,
        "rejected" => FanartStatus::Rejected,
        _ => FanartStatus::Unknown,
    }
}

/// 自分の投稿に出す札と説明。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct FanartStatusInfo {
    pub status: FanartStatus,
    /// 札の文言 (確認待ち・公開中・非公開・却下)。
    pub label: String,
    /// 札の下に添える説明 (無ければ None)。
    pub note: Option<String>,
    /// 札を塗る (墨の塗り) か。公開中だけ塗る。
    pub is_live: bool,
}

pub fn status_info(raw_status: &str, hold_reason: Option<&str>) -> FanartStatusInfo {
    let status = status_from_raw(raw_status);
    let (label, note) = match status {
        FanartStatus::Pending => {
            let note = match hold_reason {
                Some("similar") => "よく似た絵がほかにあるため、運営が確認しています。",
                Some("source_mismatch") => "元の投稿のアカウントが作者登録の X と違うため、運営が確認しています。",
                _ => "はじめの 2 枚は、運営が確認してから公開します。",
            };
            ("確認待ち", Some(note.to_string()))
        }
        FanartStatus::Published => ("公開中", None),
        FanartStatus::Hidden => ("非公開", Some("通報を受けて一旦隠しています。運営が確認します。".to_string())),
        FanartStatus::Rejected => ("却下", Some("投稿のルールに合わないため公開しませんでした。".to_string())),
        FanartStatus::Unknown => ("確認中", None),
    };
    FanartStatusInfo { status, label: label.into(), note, is_live: status == FanartStatus::Published }
}

/// 投稿した直後に出す文。
pub fn posted_message(raw_status: &str) -> String {
    match status_from_raw(raw_status) {
        FanartStatus::Published => "公開しました。".into(),
        _ => "投稿しました。運営の確認後に公開されます。".into(),
    }
}

#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq)]
pub enum FanartReportReason {
    Copied,
    Traced,
    Ai,
    Adult,
    RealPerson,
    Other,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct FanartReportReasonInfo {
    pub reason: FanartReportReason,
    /// サーバに送る値。
    pub key: String,
    pub label: String,
}

pub fn report_reasons() -> Vec<FanartReportReasonInfo> {
    use FanartReportReason::*;
    [
        (Copied, "copied", "無断転載 (描いた本人ではない)"),
        (Traced, "traced", "公式の画像のトレース・加工"),
        (Ai, "ai", "AI で作った絵"),
        (Adult, "adult", "成人向け・性的な内容"),
        (RealPerson, "real_person", "実在の人物を描いている"),
        (Other, "other", "その他"),
    ]
    .into_iter()
    .map(|(reason, key, label)| FanartReportReasonInfo { reason, key: key.into(), label: label.into() })
    .collect()
}

/// 元の投稿へのボタンの文言 (どこの投稿か)。読めない URL は「元の投稿を見る」。
pub fn source_title(url: &str) -> String {
    let site = split_url(url).map(|(host, _)| host).and_then(|host| {
        if is_pixiv_host(&host) {
            Some("pixiv")
        } else if is_x_host(&host) {
            Some("X")
        } else if host == "bsky.app" {
            Some("Bluesky")
        } else {
            None
        }
    });
    match site {
        Some(site) => format!("{site} で元の投稿を見る"),
        None => "元の投稿を見る".into(),
    }
}

/// 公開した時刻 (サーバの `YYYY-MM-DD HH:MM:SS`、UTC) を日本の日付 (`2026年11月20日`) に。読めなければ None。
pub fn display_date(utc: &str) -> Option<String> {
    use chrono::{Datelike, Duration, NaiveDateTime};
    let t = NaiveDateTime::parse_from_str(utc.trim(), "%Y-%m-%d %H:%M:%S").ok()? + Duration::hours(9);
    Some(format!("{}年{}月{}日", t.year(), t.month(), t.day()))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn plan_scales_large_images_and_keeps_small_ones() {
        let p = image_plan(4000, 3000);
        assert_eq!((p.full_width, p.full_height), (2048, 1536));
        assert_eq!((p.thumb_width, p.thumb_height), (640, 480));
        assert!(p.problem.is_none());

        let p = image_plan(600, 800);
        assert_eq!((p.full_width, p.full_height), (600, 800));
        assert_eq!((p.thumb_width, p.thumb_height), (480, 640));
    }

    #[test]
    fn plan_rejects_small_and_narrow() {
        assert_eq!(image_plan(300, 900).problem, Some(FanartImageProblem::TooSmall { min_side: 320 }));
        assert_eq!(image_plan(400, 2000).problem, Some(FanartImageProblem::TooNarrow));
        assert!(image_plan(400, 1600).problem.is_none());
    }

    #[test]
    fn plan_thumb_short_side_stays_above_server_minimum() {
        // 4 倍ちょうどでも縮小画像の短辺は 160 (サーバの下限 80 を超える)。
        let p = image_plan(320, 1280);
        assert_eq!((p.thumb_width, p.thumb_height), (160, 640));
    }

    #[test]
    fn dhash_reads_rows_left_to_right() {
        // 全部同じ明るさ → 0
        assert_eq!(dhash(&[10; 72]).as_deref(), Some("0000000000000000"));
        // 右へ暗くなる (左 > 右) → 全部 1
        let row: Vec<u8> = (0..9).map(|x| 200 - x * 10).collect();
        let img: Vec<u8> = row.iter().cycle().take(72).copied().collect();
        assert_eq!(dhash(&img).as_deref(), Some("ffffffffffffffff"));
        // 1 行目の最初の比較だけ 1 → 最上位ビット
        let mut img = vec![0u8; 72];
        img[0] = 9;
        assert_eq!(dhash(&img).as_deref(), Some("8000000000000000"));
        assert_eq!(dhash(&[0; 71]), None);
    }

    #[test]
    fn source_urls_are_normalized() {
        assert_eq!(normalize_source_url(""), Ok(None));
        assert_eq!(
            normalize_source_url(" https://twitter.com/fuga_99/status/1234567890?s=20&t=abc "),
            Ok(Some("https://x.com/fuga_99/status/1234567890".into()))
        );
        assert_eq!(
            normalize_source_url("x.com/fuga/status/1/photo/1"),
            Ok(Some("https://x.com/fuga/status/1".into()))
        );
        assert_eq!(
            normalize_source_url("https://pixiv.net/en/artworks/123456#manga"),
            Ok(Some("https://www.pixiv.net/artworks/123456".into()))
        );
        assert_eq!(
            normalize_source_url("https://bsky.app/profile/fuga.bsky.social/post/3kabc123"),
            Ok(Some("https://bsky.app/profile/fuga.bsky.social/post/3kabc123".into()))
        );
        assert_eq!(normalize_source_url("https://www.pixiv.net/users/1"), Err(()));
        assert_eq!(normalize_source_url("https://example.com/a"), Err(()));
        assert_eq!(normalize_source_url("ftp://x.com/a/status/1"), Err(()));
    }

    #[test]
    fn artist_links_are_normalized() {
        assert_eq!(normalize_x_user_url("@fuga_99"), Ok(Some("https://x.com/fuga_99".into())));
        assert_eq!(normalize_x_user_url("https://twitter.com/fuga/"), Ok(Some("https://x.com/fuga".into())));
        assert_eq!(normalize_x_user_url("https://x.com/fuga/status/1"), Err(()));
        assert_eq!(
            normalize_pixiv_user_url("pixiv.net/users/42?lang=ja"),
            Ok(Some("https://www.pixiv.net/users/42".into()))
        );
        assert_eq!(normalize_pixiv_user_url("https://www.pixiv.net/artworks/42"), Err(()));
    }

    fn draft() -> FanartDraftInput {
        FanartDraftInput {
            idol_count: 1,
            song_count: 0,
            show_count: 0,
            title: " 春の絵 ".into(),
            caption: "".into(),
            source_url: "".into(),
            agreed_own_work: true,
            agreed_content: true,
        }
    }

    #[test]
    fn draft_needs_idol_agreement_and_limits() {
        let c = check_draft(&draft());
        assert!(c.can_submit);
        assert_eq!(c.title.as_deref(), Some("春の絵"));
        assert_eq!(c.caption, None);

        let c = check_draft(&FanartDraftInput { idol_count: 0, agreed_content: false, ..draft() });
        assert_eq!(c.issues, vec![FanartDraftIssue::NoIdol, FanartDraftIssue::NotAgreed]);
        assert!(!c.can_submit);

        let c = check_draft(&FanartDraftInput { title: "あ".repeat(41), song_count: 6, source_url: "nope".into(), ..draft() });
        assert_eq!(
            c.issues,
            vec![
                FanartDraftIssue::TooManySongs { max: 5 },
                FanartDraftIssue::TitleTooLong { max: 40 },
                FanartDraftIssue::SourceUrlInvalid
            ]
        );
        // 40 字ちょうどは通る (サロゲートペアも 1 字)。
        assert!(check_draft(&FanartDraftInput { title: "𠮷".repeat(40), ..draft() }).can_submit);
    }

    #[test]
    fn artist_check_normalizes_links() {
        let c = check_artist(&FanartArtistInput { name: " はるかぜ ".into(), pixiv: "".into(), x: "@harukaze".into(), agreed_to_rules: true });
        assert!(c.can_save);
        assert_eq!(c.name, "はるかぜ");
        assert_eq!(c.x_url.as_deref(), Some("https://x.com/harukaze"));
        let c = check_artist(&FanartArtistInput { name: "".into(), pixiv: "abc".into(), x: "".into(), agreed_to_rules: false });
        assert_eq!(
            c.issues,
            vec![FanartArtistIssue::NameEmpty, FanartArtistIssue::PixivInvalid, FanartArtistIssue::NotAgreed]
        );
    }

    fn tile(artist: &str, w: u32, h: u32) -> FanartTileInput {
        FanartTileInput { artist_id: Some(artist.into()), width: w, height: h }
    }

    #[test]
    fn board_stacks_into_shortest_column_and_skips_blocked() {
        let tiles = vec![tile("a", 100, 200), tile("b", 100, 100), tile("c", 100, 100), tile("x", 100, 100), tile("d", 100, 50)];
        let l = board_layout(&tiles, &["x".into()], 2);
        // 0 → 左 (2.0)、1 → 右 (1.0)、2 → 右 (2.0)、3 は外す、4 → 左右同じなので左
        assert_eq!(l.columns, vec![vec![0, 4], vec![1, 2]]);
        assert_eq!(l.hidden_count, 1);
        // 読み足しても前の位置は変わらない
        let l2 = board_layout(&tiles[..3], &[], 2);
        assert_eq!(l2.columns, vec![vec![0], vec![1, 2]]);
    }

    #[test]
    fn visible_indices_skip_blocked_and_cap() {
        let tiles = vec![tile("x", 1, 1), tile("a", 1, 1), tile("b", 1, 1), tile("c", 1, 1), tile("d", 1, 1)];
        assert_eq!(visible_indices(&tiles, &["x".into()], 3), vec![1, 2, 3]);
    }

    #[test]
    fn status_info_explains_hold_reasons() {
        let i = status_info("pending", Some("similar"));
        assert_eq!(i.label, "確認待ち");
        assert!(i.note.unwrap().contains("よく似た絵"));
        assert!(status_info("published", None).is_live);
        assert_eq!(status_info("weird", None).status, FanartStatus::Unknown);
        assert_eq!(posted_message("pending"), "投稿しました。運営の確認後に公開されます。");
    }

    #[test]
    fn source_title_names_the_site() {
        assert_eq!(source_title("https://www.pixiv.net/artworks/1"), "pixiv で元の投稿を見る");
        assert_eq!(source_title("https://x.com/a/status/1"), "X で元の投稿を見る");
        assert_eq!(source_title("https://bsky.app/profile/a/post/b"), "Bluesky で元の投稿を見る");
        assert_eq!(source_title("https://example.com"), "元の投稿を見る");
    }

    #[test]
    fn display_date_is_japan_time() {
        assert_eq!(display_date("2026-11-19 15:30:00").as_deref(), Some("2026年11月20日"));
        assert_eq!(display_date("2026-11-19 14:59:59").as_deref(), Some("2026年11月19日"));
        assert_eq!(display_date("nope"), None);
    }

    #[test]
    fn report_reason_keys_match_server() {
        let keys: Vec<String> = report_reasons().into_iter().map(|r| r.key).collect();
        assert_eq!(keys, vec!["copied", "traced", "ai", "adult", "real_person", "other"]);
    }
}
