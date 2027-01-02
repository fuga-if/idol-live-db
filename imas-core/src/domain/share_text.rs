//! SNS へ出す共有文言と共有 URL の組み立て規則。純粋ロジック。
//!
//! 原本は iOS `Views/Share/SocialShare.swift` + `Services/DeeplinkBuilder.swift` と、
//! そこから各画面に散っていた文面 (`SetlistView.shareText` / `QuizResultView.shareText` /
//! `IntroGameResultView.shareText` / `EventDetailView` の ShareLink)、および
//! Android `ui/share/SocialShare.kt` ほか同名の文字列連結。
//!
//! **なぜコアに寄せるか**: 共有文は「アプリの外に出る唯一の成果物」なので、
//! 2 実装に置いたまま片方だけ直すと、同じ操作なのに OS で違う文が飛ぶ。実際に
//! iOS/Android で `pt` 前の空白・イントロドンの文型・イベント共有の URL 有無が
//! すでに食い違っていた (モジュール末尾の「iOS/Android の食い違い」参照)。
//!
//! **移していないもの**: 共有シート/インテントの起動、画像カードの描画。ここは
//! 「何という文字列を渡すか」だけを決める。
//!
//! ## OS 依存を持ち込まない箇所
//!
//! - 締切の「M月d日」は端末ローカル暦で出す文言なので、時刻は epoch ミリ秒、
//!   タイムゾーンは **その瞬間の UTC オフセット秒** を引数で受け取る
//!   (iOS `DateFormatter` / Android `SimpleDateFormat` はどちらも既定 TZ を使う。
//!   ラッパが `TimeZone.current.secondsFromGMT(for:)` 相当を渡す)。
//! - 乱数・現在時刻は一切参照しない。「開催中か」の判定も呼び出し側の結果を受け取る。

use std::borrow::Cow;

use unicode_normalization::char::is_combining_mark;
use unicode_normalization::{is_nfc_quick, IsNormalized, UnicodeNormalization};

use crate::domain::community_limits::poll_scope_brand_selectable;
use crate::domain::display_language::trf;
use crate::domain::poll_v2::BrandShortName;
use crate::domain::quiz_generation::QuizGrade;

/// Universal Links を受ける imas-live-api worker のベース URL。
const UNIVERSAL_LINK_BASE: &str = "https://imas-live-api.tokata3011.workers.dev";

/// Web 出面 (静的サイト) の正規ホスト。Web エクスポータの `SITE_ORIGIN` もここを指す。
pub const WEB_ORIGIN: &str = "https://idollivedb.fugaapp.site";

/// アプリ共通のハッシュタグ。文面ごとに書き分けると片方だけ変わるので 1 か所に置く。
pub const HASHTAG: &str = "#アイドルライブDB";
/// みんなの投票 (お題) のシェアに付けるタグ。HASHTAG と並べて 2 つ、本文から空行 1 つ空けて付ける。
pub const POLL_HASHTAG: &str = "#imas_みんなの投票";

/// セトリ共有文に載せる曲数の上限。これを超えた分は「ほか N 曲」に畳む。
/// SNS の文字数制限に当たると本文ごと切られ、末尾の URL まで消えるため。
const SETLIST_SHARE_SONG_LIMIT: usize = 20;

// ---------------------------------------------------------------------------
// percent-encoding (原本の URL 生成が経由していた 2 種類のエスケープ)
// ---------------------------------------------------------------------------

/// 1 バイトを `%XX` (大文字 16 進) にする。
fn push_percent(out: &mut String, byte: u8) {
    const HEX: &[u8; 16] = b"0123456789ABCDEF";
    out.push('%');
    out.push(HEX[(byte >> 4) as usize] as char);
    out.push(HEX[(byte & 0x0F) as usize] as char);
}

/// `pos` から始まる `%XX` が正しい 16 進 2 桁か。
fn is_valid_percent_triplet(bytes: &[u8], pos: usize) -> bool {
    bytes
        .get(pos + 1)
        .zip(bytes.get(pos + 2))
        .is_some_and(|(a, b)| a.is_ascii_hexdigit() && b.is_ascii_hexdigit())
}

/// 可視 ASCII のうちパスに置けない文字。現行 Swift ツールチェインで実測した集合
/// (空白と制御文字は [`path_byte_needs_encoding`] の範囲判定で先に落ちるので含めない)。
/// `#` `?` は区切りとして解釈されるだけで absoluteString には素のまま残るので入れない。
const PATH_MUST_ENCODE: &[u8] = b"\"<>[\\]^`{|}";

/// そのバイトがパスに素で置けないか (制御文字・空白・非 ASCII を含む)。
fn path_byte_needs_encoding(b: u8) -> bool {
    // 0x21..0x7F = 空白と制御文字を除いた ASCII 可視文字。
    !(0x21..0x7F).contains(&b) || PATH_MUST_ENCODE.contains(&b)
}

/// 「percent-encoding なしでそのまま通せるパス文字列」か。
/// 置けない文字が無く、かつ `%` が全て正しい `%XX` になっていること。
fn is_path_already_valid(s: &str) -> bool {
    let bytes = s.as_bytes();
    bytes.iter().enumerate().all(|(i, &b)| {
        if b == b'%' {
            is_valid_percent_triplet(bytes, i)
        } else {
            !path_byte_needs_encoding(b)
        }
    })
}

/// `URL(string:)` がパスに施す正規化。
///
/// 原本の `DeeplinkBuilder.eventURL` 等は `URL(string: base + "/app/…/" + id)` を通しており、
/// **iOS 17 以降の RFC 3986 パーサはパスに置けない文字を percent-encode してから受け付ける**。
/// ID には日本語や `×` を含むものが実データで 682 件あり (`sh_765pro_..._ふたごぼしのつばさ_1` 等)、
/// 素の連結だけでは共有 URL のバイト列が実機と変わってしまうのでここで同じ正規化をする。
///
/// **エスケープは「全部か・無しか」**: 1 文字でも置けない文字があると、パーサは既にある
/// `%XX` ごと encode し直す (`%` → `%25`)。実測:
/// `a%40b` → `a%40b` / `a%40b×` → `a%2540b%C3%97`。
/// そのため `@` と非 ASCII の両方を持つ ID (`sh_the_idolm@ster_..._発売記念イベント_1` 等) では
/// `@` が `%2540` になる。原本の挙動なのでそのまま再現する。
fn encode_url_path(s: &str) -> String {
    if is_path_already_valid(s) {
        return s.to_string();
    }
    let mut out = String::with_capacity(s.len());
    for &b in s.as_bytes() {
        // ここに来た時点で既存の `%` も encode 対象 (上のコメント参照)。
        if b == b'%' || path_byte_needs_encoding(b) {
            push_percent(&mut out, b);
        } else {
            out.push(b as char);
        }
    }
    out
}

/// `URLComponents.queryItems` がクエリ値に施す percent-encoding。
///
/// `CharacterSet.urlQueryAllowed` から `&` と `=` を除いた集合をそのまま通す
/// (実測: `!$'()*+,-./:;?@` と英数字・`_~` は素通り、空白・`"#%&<>[\]^\`{|}` は encode)。
/// **`+` を残す**のがポイントで、これを encode すると X 側の受け取りが変わる。
fn encode_query_value(s: &str) -> String {
    const EXTRA_ALLOWED: &[u8] = b"!$'()*+,-./:;?@_~";
    let mut out = String::with_capacity(s.len());
    for b in s.as_bytes() {
        if b.is_ascii_alphanumeric() || EXTRA_ALLOWED.contains(b) {
            out.push(*b as char);
        } else {
            push_percent(&mut out, *b);
        }
    }
    out
}

// ---------------------------------------------------------------------------
// 共有 URL (Universal Links)
// ---------------------------------------------------------------------------

/// ID を URL パスに埋める前のエスケープ。
///
/// `@` は RFC 3986 上パスに置けるので素通しされるが、**SNS やメッセージアプリの
/// リンク検出が `@` をメールアドレスの境界と誤認してそこで URL を切る**。
/// `sh_the_idolm@ster_…` が `sh_the_idolm` で切られ 404 になっていた実害があるため
/// 明示的に `%40` にする (受け側は percent-decode するので元の ID に戻る)。
fn escaped_id(id: &str) -> String {
    encode_url_path(&id.replace('@', "%40"))
}

/// ライブへの共有 URL = 公開サイトのライブのページ (`{WEB_ORIGIN}/events/{key}/`)。
///
/// 2026-12-19 までは API ドメインの着地ページ (`{UNIVERSAL_LINK_BASE}/app/events/{id}`) を
/// 指していたが、あれは App Store への誘導しか無く、開いた人に中身が見えなかった。
/// パスは出面の書き出しと同じ規約 ([`crate::domain::web_path`]。`@` などは `encodeURIComponent` と
/// 同じく `%40` にするので、SNS のリンク検出で切れない)。
pub fn event_url(id: &str) -> String {
    web_detail_url("events", id)
}

/// 公演への共有 URL = 公開サイトの公演のページ (`{WEB_ORIGIN}/shows/{key}/`)。[`event_url`] と同じ理由。
pub fn show_url(id: &str) -> String {
    web_detail_url("shows", id)
}

fn web_detail_url(collection: &str, id: &str) -> String {
    use crate::domain::web_path::{detail_path, path_key, reserved_for};
    let key = path_key(id, reserved_for(collection), collection);
    format!("{WEB_ORIGIN}{}", detail_path(collection, &key))
}

/// お題の一覧ページで、1 つのお題の節を指す断片の接頭辞。
/// Web の節の `id` (`poll-{id}`) と同じ形にして、ブラウザでそのお題まで飛ばす。
const POLL_FRAGMENT_PREFIX: &str = "poll-";

/// お題の共有 URL の問い合わせの名前 (`/polls/?poll={id}`)。
const POLL_QUERY_KEY: &str = "poll";

/// みんなの投票のお題への共有 URL。
///
/// **`{WEB_ORIGIN}/polls/?poll={id}#poll-{id}`**。2 つの形を 1 本に重ねている:
/// - `#poll-{id}` は公開サイトのお題一覧の、そのお題の節。アプリの入った端末では、この形で
///   Universal Links / App Links がお題の画面を開く ([`poll_id_from_url`]。apple-app-site-association は
///   `/polls/` と断片 `poll-*` で受ける)。断片だけでは X などのカードが一覧の共通の画像になる
///   (断片はサーバに届かない) ので、
/// - `?poll={id}` を足す。サーバ (web/worker) はこの形をお題ごとのページ (`/polls/{id}/`) へ回し、
///   カードにはそのお題の共有画像が出る (2026-12-22)。
///
/// 旧来の API ドメインの着地ページ (`/app/polls/{id}`) は App Store への誘導しか無く、
/// 開いた人に中身が見えなかった。
pub fn poll_url(id: &str) -> String {
    let id = escaped_id(id);
    format!("{WEB_ORIGIN}/polls/?{POLL_QUERY_KEY}={id}#{POLL_FRAGMENT_PREFIX}{id}")
}

/// お題の共有画像 (投稿に付ける縦長) の URL (`{WEB_ORIGIN}/polls/{id}/share.png`)。
///
/// 公開サイトの Worker が今の票で描く (web/worker/poll-og.ts)。アプリは「その他でシェア」で
/// これを読み、本文と一緒に共有シートへ渡す (X では画像付きの投稿になる)。読めなければ本文だけ。
pub fn poll_share_image_url(id: &str) -> String {
    format!("{WEB_ORIGIN}/polls/{}/share.png", escaped_id(id))
}

/// アプリでお題を開くカスタムスキームの URL の頭。
const POLL_APP_URL_PREFIX: &str = "imaslivedb://polls/";

/// アプリでお題を直接開く URL (`imaslivedb://polls/{id}`)。
///
/// 共有には使わない (アプリが無い端末では何も開かない)。公開サイトのお題の節に置く
/// 「アプリから投票する」の行き先で、共有 URL ([`poll_url`]) をアプリでなくブラウザで
/// 開いてしまった人 (X 等のアプリ内ブラウザで Universal Links / App Links が発火しない) の救済。
/// 同じサイト内の https リンクではアプリが開かないので、スキームにする。
/// ライブ・公演ページの「アプリで開く」(`imaslivedb://events/…`) と同じ扱い。
pub fn poll_app_url(id: &str) -> String {
    format!("{POLL_APP_URL_PREFIX}{}", escaped_id(id))
}

/// 共有 URL からお題の id を取り出す。[`poll_url`] / [`poll_app_url`] の逆。
///
/// 公開サイトの形 (`{WEB_ORIGIN}/polls/#poll-{id}`)、API の着地ページの形
/// (`{UNIVERSAL_LINK_BASE}/app/polls/{id}`、旧い共有 URL もこれ)、
/// アプリのスキーム (`imaslivedb://polls/{id}`、公開サイト・着地ページの「アプリで…」) を受ける。
/// どれでもなければ `None`。公開サイトの形は `?` の付いたもの (`/polls/?poll=…#poll-…`、`/polls/?s=x#poll-…`) も受ける。
pub fn poll_id_from_url(url: &str) -> Option<String> {
    let id = if let Some(rest) = url.strip_prefix(WEB_ORIGIN) {
        let (path, fragment) = rest.split_once('#')?;
        let path = path.split('?').next().unwrap_or(path);
        if path != "/polls/" && path != "/polls" {
            return None;
        }
        fragment.strip_prefix(POLL_FRAGMENT_PREFIX)?
    } else if let Some(rest) = url.strip_prefix(POLL_APP_URL_PREFIX) {
        rest.split(['?', '#']).next().unwrap_or(rest).trim_end_matches('/')
    } else {
        let rest = url.strip_prefix(UNIVERSAL_LINK_BASE)?.strip_prefix("/app/polls/")?;
        rest.split(['?', '#']).next().unwrap_or(rest).trim_end_matches('/')
    };
    let decoded = percent_decode(id)?;
    (!decoded.is_empty() && !decoded.contains('/')).then_some(decoded)
}

// ---------------------------------------------------------------------------
// 歌詞の一部への共有リンク (公開サイトの曲ページ)
// ---------------------------------------------------------------------------

/// 歌詞の範囲を指す断片の接頭辞。公開サイトの曲ページ (`SongLyrics.astro` の
/// `fragmentOf` / `parseFragment`) と同じ形。
const LYRIC_FRAGMENT_PREFIX: &str = "lyric-";

/// 歌詞の範囲の端。`line` は歌詞 API (`/songs/{id}/lyrics`) が返す `lines` の
/// **0 始まりの添字** (空行・区切りの行も数える)。`offset` は行内の位置
/// (元本文の Unicode スカラー単位)。`None` は「行の頭 (始点) / 行の終わり (終点)」=
/// 行ごと。
#[derive(uniffi::Record, Clone, Copy, Debug, PartialEq, Eq)]
pub struct LyricShareEnd {
    pub line: u32,
    pub offset: Option<u32>,
}

/// 公開サイトの曲ページの URL (`{WEB_ORIGIN}/songs/{key}/`)。
///
/// パスは出面の書き出しと同じ規約 ([`crate::domain::web_path`]: 危険な id だけ
/// フォールバック名、`encodeURIComponent` と同じエスケープ) で組む。
/// [`event_url`] などの `escaped_id` (Universal Links の互換用) とは別物。
pub fn song_page_url(song_id: &str) -> String {
    use crate::domain::web_path::{detail_path, path_key, reserved_for};
    let key = path_key(song_id, reserved_for("songs"), "songs");
    format!("{WEB_ORIGIN}{}", detail_path("songs", &key))
}

/// 歌詞の一部への共有リンク。公開サイトの曲ページで、その範囲を塗って開く。
///
/// 断片の形は公開サイトと完全に同じ (番号は `lines` の添字 + 1):
/// - 行ごと (両端とも `offset` が `None`): 1 行なら `#lyric-12`、複数行なら `#lyric-12-14`。
/// - 行内の位置つき (両端とも `offset` あり): `#lyric-12.3-14.8`。
///   片端だけ位置があるときは行ごとに倒す (無い側の終点の位置は行の長さが要り、
///   ここは本文を受け取らないので決められない)。
///
/// 端は前後どちらから渡してもよい (後ろの端を先に選んだ場合は入れ替える)。
///
/// **本文は受け取らない。** 共有に乗るのは URL だけ (歌詞は許諾の条件で外に出さない)。
/// `/songs/` は Universal Links / App Links の対象外なので、受け取った人のブラウザで開く。
pub fn lyric_share_url(song_id: &str, from: LyricShareEnd, to: LyricShareEnd) -> String {
    let key = |e: &LyricShareEnd| (e.line, e.offset.unwrap_or(0));
    let (from, to) = if key(&to) < key(&from) { (to, from) } else { (from, to) };
    let a = from.line + 1;
    let b = to.line + 1;
    let fragment = match (from.offset, to.offset) {
        (Some(fo), Some(to_off)) => format!("{a}.{fo}-{b}.{to_off}"),
        _ if a == b => format!("{a}"),
        _ => format!("{a}-{b}"),
    };
    format!("{}#{LYRIC_FRAGMENT_PREFIX}{fragment}", song_page_url(song_id))
}

/// 選んだ行を人に見せるときの言い方 (「12行目」「12〜14行目」)。
///
/// 番号は **見える行で数える** (公開サイトの `shownNo` と同じ考え): 本文の無い行
/// (空行・区切りだけの行) は数えない。URL の番号 ([`lyric_share_url`]) はデータの
/// 添字のまま (共有済みのリンクを壊さない) なので、見せる番号とは別に決める。
/// `line_texts` は `lines` の本文を添字の順に並べたもの。範囲外の添字は末尾に寄せる。
pub fn lyric_share_lines_label(line_texts: &[String], from_line: u32, to_line: u32) -> String {
    let (lo, hi) = if to_line < from_line { (to_line, from_line) } else { (from_line, to_line) };
    let shown_no = |line: u32| -> usize {
        let n = line_texts
            .iter()
            .take(line as usize + 1)
            .filter(|t| !t.trim().is_empty())
            .count();
        n.max(1)
    };
    let (a, b) = (shown_no(lo), shown_no(hi));
    if a == b {
        trf("{n}行目", &[("n", &a)])
    } else {
        trf("{from}〜{to}行目", &[("from", &a), ("to", &b)])
    }
}

/// `%XX` を戻す。不正な並び・UTF-8 にならない結果は `None`。
fn percent_decode(s: &str) -> Option<String> {
    let bytes = s.as_bytes();
    let mut out = Vec::with_capacity(bytes.len());
    let mut i = 0;
    while i < bytes.len() {
        if bytes[i] == b'%' {
            let hex = s.get(i + 1..i + 3)?;
            out.push(u8::from_str_radix(hex, 16).ok()?);
            i += 3;
        } else {
            out.push(bytes[i]);
            i += 1;
        }
    }
    String::from_utf8(out).ok()
}

// ---------------------------------------------------------------------------
// 共有ペイロード (本文 + 着地先 URL)
// ---------------------------------------------------------------------------

/// 共有する一言と着地先 URL。
///
/// X の intent は本文と URL を **別パラメータ**で受けるとリンクカードが出るので、
/// 連結済みの 1 本の文字列ではなく分けて持つ。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct SharePayload {
    pub message: String,
    /// 着地先。URL を持たない共有 (ゲーム結果など) は `None`。
    pub url: Option<String>,
}

impl SharePayload {
    /// 標準シェアシート用のプレーンテキスト (本文 + 改行 + URL)。
    pub fn plain_text(&self) -> String {
        match &self.url {
            Some(url) => share_text(&self.message, url),
            None => self.message.clone(),
        }
    }

    /// X (Twitter) の投稿画面 URL。X アプリ未インストールでもブラウザの投稿画面に着地する。
    pub fn x_post_url(&self) -> String {
        let mut out = format!(
            "https://x.com/intent/post?text={}",
            encode_query_value(&self.message)
        );
        if let Some(url) = &self.url {
            out.push_str("&url=");
            out.push_str(&encode_query_value(url));
        }
        out
    }

    /// X アプリの投稿画面を直接開く URL (`twitter://post`)。
    ///
    /// `x.com/intent/post` は X アプリが入っていてもアプリ内ブラウザ側に着地することがあり、
    /// 公式アカウントでログイン済みのアプリから投稿できない。アプリが無いときだけ呼び出し側が
    /// `x_post_url` (ブラウザ) へ落とす。この口は本文と URL を分けて渡せないので 1 本にまとめる。
    /// `+` を空白に読むので、非予約文字 (英数と `-._~`) 以外はすべて % にする。
    pub fn x_app_post_url(&self) -> String {
        let mut out = String::from("twitter://post?message=");
        for b in self.plain_text().as_bytes() {
            if b.is_ascii_alphanumeric() || b"-._~".contains(b) {
                out.push(*b as char);
            } else {
                push_percent(&mut out, *b);
            }
        }
        out
    }
}

/// 「本文 + 改行 + URL」。イベント/公演/投票のどの共有でも同じ形にそろえる。
pub fn share_text(name: &str, url: &str) -> String {
    format!("{name}\n{url}")
}

/// イベント詳細のシェア文 (イベント名 + Universal Link)。
pub fn event_share_text(event_id: &str, event_name: &str) -> String {
    share_text(event_name, &event_url(event_id))
}

// ---------------------------------------------------------------------------
// 投票系の文面
// ---------------------------------------------------------------------------

/// 「A」「B」「C」形式。0 件は空文字 (呼び出し側が共有導線ごと隠す前提)。
pub fn quoted_names(names: &[String]) -> String {
    names.iter().map(|n| format!("「{n}」")).collect()
}

/// セトリ予想の投票シェア。
pub fn prediction_votes_payload(
    show_id: &str,
    show_name: &str,
    song_titles: &[String],
) -> SharePayload {
    SharePayload {
        message: format!(
            "{show_name} のセトリ予想で{}に投票しました！ {HASHTAG}",
            quoted_names(song_titles)
        ),
        url: Some(show_url(show_id)),
    }
}

/// お題の文の頭 (「アイマスのお題「〇〇」」「メタモルフォーゼ（アイマス）のお題「〇〇」」)。
///
/// X の検索に出るのは本文に書いた言葉だけで、画像の中の字とアカウント名は出ない (2027-01-02 に実際に検索して
/// 確かめた)。そのため「アイマス」と主役の名前を本文に入れる。題や主役の名前にもう入っている言葉はくり返さない。
fn poll_subject_phrase(title: &str, subject_name: Option<&str>) -> String {
    const SERIES: [&str; 4] = ["アイマス", "アイドルマスター", "M@STER", "M@S"];
    let subject = subject_name.map(str::trim).filter(|s| !s.is_empty());
    let names_series = |s: &str| SERIES.iter().any(|w| s.contains(w));
    let has_series = names_series(title) || subject.is_some_and(names_series);
    match subject.filter(|s| !title.contains(s)) {
        Some(s) if has_series => format!("{s}のお題「{title}」"),
        Some(s) => format!("{s}（アイマス）のお題「{title}」"),
        None if has_series => format!("お題「{title}」"),
        None => format!("アイマスのお題「{title}」"),
    }
}

/// みんなの投票 (お題) への投票シェア。`subject_name` はお題の主役の名前。
pub fn poll_votes_payload(
    poll_id: &str,
    poll_title: &str,
    entity_names: &[String],
    subject_name: Option<&str>,
) -> SharePayload {
    let phrase = poll_subject_phrase(poll_title, subject_name);
    SharePayload {
        message: format!(
            "{phrase}で{}に投票しました！\n\n{POLL_HASHTAG} {HASHTAG}",
            quoted_names(entity_names)
        ),
        url: Some(poll_url(poll_id)),
    }
}

/// 結果の文に載せる 1 行 (順位と名前)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollShareRank {
    /// 同票は同じ順位。
    pub rank: u32,
    pub name: String,
}

/// 結果の画像に添える文。
#[derive(Clone, Debug, Default)]
pub struct PollResultTextInput<'a> {
    pub title: &'a str,
    /// お題を立てた人の説明文。
    pub description: Option<&'a str>,
    /// ブランド限定のお題の注釈 ([`poll_scope_note`])。
    pub scope_note: Option<&'a str>,
    /// お題の主役の名前。
    pub subject_name: Option<&'a str>,
    /// 1〜3 位 (順位の順)。
    pub ranks: &'a [PollShareRank],
    /// 締切前か。締切前は「結果」と言わない。
    pub is_active: bool,
}

/// 結果の文に名前を並べる同じ順位の数。これより多い順位は載せない (名前の列だけで文が埋まるため)。
const POLL_RANK_NAMES: usize = 4;

/// 「1位 A」「2位 B・C」。同じ順位は 1 行にまとめる。
fn poll_rank_lines(ranks: &[PollShareRank]) -> Vec<String> {
    let mut groups: Vec<(u32, Vec<&str>)> = Vec::new();
    for r in ranks.iter().filter(|r| (1..=3).contains(&r.rank)) {
        match groups.last_mut() {
            Some((rank, names)) if *rank == r.rank => names.push(&r.name),
            _ => groups.push((r.rank, vec![&r.name])),
        }
    }
    groups
        .iter()
        .take_while(|(_, names)| names.len() <= POLL_RANK_NAMES && names.iter().all(|n| !n.trim().is_empty()))
        .map(|(rank, names)| format!("{rank}位 {}", names.join("・")))
        .collect()
}

/// 結果の画像に添える文 (「アイマスのお題「〇〇」の結果」、1〜3 位の名前、説明文、タグ)。
/// 順位は画像にも刷ってあるが、名前で検索した人に出るように本文にも書く。票数は書かない (2027-01-02)。
/// タグも本文に無いと X で検索・タグ一覧に出ないので必ず付ける。
///
/// ブランド限定のお題は `scope_note` ([`poll_scope_note`] の「シャイニーカラーズ限定」「学マス以外」) を渡すと
/// 「お題「〇〇」の結果（シャイニーカラーズ限定）」と後ろに注釈が付く。
///
/// `description` はお題を立てた人の説明文。あれば題の下に「投稿者より：…」と添える。
///
/// X の 1 投稿に収まらないときは、説明文、3 位、2 位の順に削る。主役の名前まで入れると題だけで
/// 収まらないときは、主役の名前を外す。
pub fn poll_result_share_text(input: &PollResultTextInput) -> String {
    let result = if input.is_active { "途中経過" } else { "結果" };
    let head = |subject: Option<&str>| {
        format!("{}の{result}{}", poll_subject_phrase(input.title, subject), scope_suffix(input.scope_note))
    };
    let mut first = head(input.subject_name);
    if x_weight(&poll_message(&first, None, false)) > X_POST_WEIGHT {
        first = head(None);
    }
    let mut lines = poll_rank_lines(input.ranks);
    loop {
        let block = if lines.is_empty() { first.clone() } else { format!("{first}\n\n{}", lines.join("\n")) };
        if lines.is_empty() || x_weight(&poll_message(&block, None, false)) <= X_POST_WEIGHT {
            return poll_message(&block, input.description, false);
        }
        lines.pop();
    }
}

/// X の 1 投稿の長さの上限 (重み)。全角は 2、半角は 1 と数える。
const X_POST_WEIGHT: usize = 280;
/// X は URL を長さによらず 23 と数える。前の改行 1 つと合わせて 24。
const X_URL_LINE_WEIGHT: usize = 24;
/// 説明文の頭に付ける言葉。無いと、シェアした人自身の言葉に読める。
const POLL_DESCRIPTION_LEAD: &str = "投稿者より：";
/// 切った説明文に残す長さの下限 (全角 8 字)。これより短くなるなら説明文ごと落とす。
const POLL_DESCRIPTION_MIN_WEIGHT: usize = 16;

/// X の数え方での文字列の長さ。
pub(crate) fn x_weight(text: &str) -> usize {
    text.chars().map(x_char_weight).sum()
}

fn x_char_weight(c: char) -> usize {
    match c as u32 {
        0..=0x10FF | 0x2000..=0x200D | 0x2010..=0x201F | 0x2032..=0x2037 => 1,
        _ => 2,
    }
}

/// お題のシェアの本文。`head` (「お題「…」の結果」など)、説明文、タグの行を空行で分ける。
///
/// 説明文は X の 1 投稿に収まるところで「…」と切る。改行は残し、空行と行の前後の空白は詰める
/// (本文の区切りの空行と紛れるため)。空の説明文は無いものとして扱う。
fn poll_message(head: &str, description: Option<&str>, has_url: bool) -> String {
    let tags = format!("{POLL_HASHTAG} {HASHTAG}");
    let plain = format!("{head}\n\n{tags}");
    let lines: Vec<&str> =
        description.unwrap_or_default().lines().map(str::trim).filter(|l| !l.is_empty()).collect();
    if lines.is_empty() {
        return plain;
    }
    let body = lines.join("\n");
    let used = x_weight(&plain)
        + x_weight(POLL_DESCRIPTION_LEAD)
        + "\n\n".len()
        + if has_url { X_URL_LINE_WEIGHT } else { 0 };
    let room = X_POST_WEIGHT.saturating_sub(used);
    let body = if x_weight(&body) <= room {
        body
    } else {
        if room < POLL_DESCRIPTION_MIN_WEIGHT {
            return plain;
        }
        let limit = room - x_char_weight('…');
        let mut weight = 0;
        let cut: String = body
            .chars()
            .take_while(|c| {
                weight += x_char_weight(*c);
                weight <= limit
            })
            .collect();
        format!("{}…", cut.trim_end())
    };
    format!("{head}\n\n{POLL_DESCRIPTION_LEAD}{body}\n\n{tags}")
}

/// ブランド限定のお題の注釈の中身。文 (日本語のまま) と画像 (表示言語) で言い回しだけ変える。
#[derive(Clone, Debug, PartialEq, Eq)]
pub(crate) enum PollScope {
    /// 「シャイニーカラーズ・SideM限定」。
    Only(String),
    /// 「学マス以外」。
    Except(String),
}

/// ブランド限定のお題の候補ブランドを、短く言えるほうで表す。
///
/// 選べるブランドの大半を選んだお題 (8 つのうち 7 つなど) は、選んだ名前を並べると題より長くなる。
/// 外したブランドのほうが少なければ「〇〇以外」、そうでなければ「〇〇限定」。
/// 限定でない (空)・全部のブランドを選んだお題と、題にブランドの名前が全部入っている「限定」は `None`
/// (「学マスで一番好きな曲（学マス限定）」と同じ言葉を並べない)。`brands` は全ブランド (「その他」は中で除く)。
pub(crate) fn poll_scope(title: &str, scope_brand_ids: &[String], brands: &[BrandShortName]) -> Option<PollScope> {
    let mut scope: Vec<&str> = Vec::new();
    for id in scope_brand_ids.iter().map(|id| id.trim()) {
        if !id.is_empty() && !scope.contains(&id) {
            scope.push(id);
        }
    }
    if scope.is_empty() {
        return None;
    }
    let selectable: Vec<&BrandShortName> =
        brands.iter().filter(|b| poll_scope_brand_selectable(&b.brand_id)).collect();
    let left_out: Vec<&str> = selectable
        .iter()
        .filter(|b| !scope.contains(&b.brand_id.as_str()))
        .map(|b| b.short_name.as_str())
        .collect();
    if !selectable.is_empty() && left_out.is_empty() {
        return None;
    }
    if !left_out.is_empty() && left_out.len() < scope.len() {
        return Some(PollScope::Except(left_out.join("・")));
    }
    // 名前の引けないブランドは id のまま。
    let names: Vec<&str> = scope
        .iter()
        .map(|id| brands.iter().find(|b| b.brand_id == *id).map_or(*id, |b| b.short_name.as_str()))
        .collect();
    (!names.iter().all(|name| title.contains(name))).then(|| PollScope::Only(names.join("・")))
}

/// シェアの文に付けるブランド限定の注釈 (「シャイニーカラーズ限定」「学マス以外」)。付けないお題は `None`。
pub fn poll_scope_note(title: &str, scope_brand_ids: &[String], brands: &[BrandShortName]) -> Option<String> {
    poll_scope(title, scope_brand_ids, brands).map(|scope| match scope {
        PollScope::Only(names) => format!("{names}限定"),
        PollScope::Except(names) => format!("{names}以外"),
    })
}

/// 文の後ろに付ける形 (「（学マス以外）」)。注釈が無ければ空。
fn scope_suffix(scope_note: Option<&str>) -> String {
    scope_note.filter(|note| !note.is_empty()).map(|note| format!("（{note}）")).unwrap_or_default()
}

/// お題そのもののシェア。
///
/// 開催中はまだ投票していない人への誘い (投票受付中と締切)。
/// **終了済みはもう投票できないので誘わず、結果が出たことを伝える。**
/// 締切は開催中のときだけ載せる。`ends_at_epoch_ms` が `None` なら締切節は落ちる。
/// `scope_note` はブランド限定のお題の注釈 ([`poll_scope_note`]) で、終了済みの文面の後ろにだけ付く
/// (誘いの文面は変えない)。`description` はお題を立てた人の説明文で、題の下に「投稿者より：…」と添える。
/// `subject_name` はお題の主役の名前。
#[allow(clippy::too_many_arguments)]
pub fn poll_invite_payload(
    poll_id: &str,
    title: &str,
    description: Option<&str>,
    ends_at_epoch_ms: Option<i64>,
    is_active: bool,
    tz_offset_seconds: i32,
    scope_note: Option<&str>,
    subject_name: Option<&str>,
) -> SharePayload {
    let phrase = poll_subject_phrase(title, subject_name);
    let head = if is_active {
        let deadline = ends_at_epoch_ms
            .map(|ms| format!("{}まで", month_day(ms, tz_offset_seconds)))
            .unwrap_or_default();
        format!("{phrase}、{deadline}投票受付中")
    } else {
        // 結果の知らせは結果の画像の本文とそろえて、ブランド限定なら後ろに注釈を付ける。
        format!("{phrase}の結果が出ました！{}", scope_suffix(scope_note))
    };
    SharePayload {
        message: poll_message(&head, description, true),
        url: Some(poll_url(poll_id)),
    }
}

/// epoch ミリ秒を端末ローカル暦の `"M月d日"` にする (ゼロ埋めなし)。
///
/// タイムゾーンは呼び出し側が渡した固定オフセットで解決する。夏時間は
/// 「その瞬間のオフセット」を渡してもらう前提なので、ここでは扱わない。
pub(crate) fn month_day(epoch_ms: i64, tz_offset_seconds: i32) -> String {
    local_month_day(epoch_ms, tz_offset_seconds).map(|(m, d)| format!("{m}月{d}日")).unwrap_or_default()
}

/// [`month_day`] を表示言語で (画像に刷る日付)。投稿文は日本語で組むので [`month_day`] のまま。
pub(crate) fn month_day_label(epoch_ms: i64, tz_offset_seconds: i32) -> String {
    local_month_day(epoch_ms, tz_offset_seconds)
        .map(|(m, d)| trf("{m}月{d}日", &[("m", &m), ("d", &d)]))
        .unwrap_or_default()
}

fn local_month_day(epoch_ms: i64, tz_offset_seconds: i32) -> Option<(u32, u32)> {
    use chrono::{DateTime, Datelike, FixedOffset};
    // 表現不能な epoch でだけ None。サーバ由来の締切では到達しない。
    let utc = DateTime::from_timestamp_millis(epoch_ms).unwrap_or(DateTime::UNIX_EPOCH);
    let offset = FixedOffset::east_opt(tz_offset_seconds)?;
    let local = utc.with_timezone(&offset);
    Some((local.month(), local.day()))
}

// ---------------------------------------------------------------------------
// セトリのシェア文
// ---------------------------------------------------------------------------

/// セトリ共有文の材料。会場の表示名解決 (会場ディレクトリ) は呼び出し側で済ませて渡す。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct SetlistShareInput {
    pub show_id: String,
    pub show_name: String,
    /// 親イベント名。取れていなければ `None`。
    pub event_name: Option<String>,
    /// 公演日 (`"yyyy-MM-dd"`)。原本では非 Optional なので、空でも 1 要素として並ぶ。
    pub date: String,
    /// 会場の表示名 (ディレクトリ解決済み → 生の会場名の順のフォールバック結果)。
    pub venue: Option<String>,
    /// セトリの曲名 (演奏順)。
    pub song_titles: Vec<String>,
}

/// NFC 済みならそのまま借用し、そうでなければ NFC 化して所有する。
/// クイックチェックで確定できない `Maybe` は正規化側に倒す
/// (`domain::quiz_generation::canonical` / `domain::intro_quiz_choices::nfc_key` と同じ流儀)。
fn nfc(s: &str) -> Cow<'_, str> {
    match is_nfc_quick(s.chars()) {
        IsNormalized::Yes => Cow::Borrowed(s),
        IsNormalized::No | IsNormalized::Maybe => Cow::Owned(s.nfc().collect()),
    }
}

/// NFC 後もなお直前の文字にぶら下がり、単独では書記素クラスタを始められない文字か。
///
/// 結合文字 (`is_combining_mark` = General_Category が Mark。異体字セレクタもここに入る) に
/// 加えて、UAX #29 が Extend 扱いする ZWJ と絵文字修飾子を見る。どれも「前の文字があれば
/// 必ずそれに continue する」ものだけなので、この判定で落ちるのは **本当に途中で切れている
/// 一致だけ**。逆に Swift が真と答える一致を落とすことはない。
fn is_cluster_extender(c: char) -> bool {
    is_combining_mark(c)
        || c == '\u{200D}' // ZWJ: 絵文字の連結 (👨\u{200D}👩\u{200D}👦 で 1 クラスタ)
        || ('\u{1F3FB}'..='\u{1F3FF}').contains(&c) // 肌の色の絵文字修飾子
}

/// `byte_index` の文字が直前のクラスタの続きか (末尾なら false)。
fn extends_previous_cluster(s: &str, byte_index: usize) -> bool {
    s[byte_index..]
        .chars()
        .next()
        .is_some_and(is_cluster_extender)
}

/// Swift `String.contains(_: StringProtocol)` の判定。
///
/// 素の `str::contains` ではないのは、Swift が次の 3 つを同時に満たすため
/// (いずれも macOS Swift 6.3 / Foundation で実測):
///
/// 1. **空文字は「含まない」**。`"abc".contains("")` も `"".contains("")` も false
///    (`range(of:)` が nil)。Rust の `str::contains("")` は true なので、そのままだと
///    イベント名が空のときだけ結果が反転する。
/// 2. **正準等価で一致する**。`"がっこう"(U+304C).contains("か\u{3099}っこう")` は true。
///    NFC/NFD をまたいで一致するので、バイト同値で比べると取りこぼす。実データにも NFD は
///    実在し (`events.name` の「まりなす7周年記念ライブ」は末尾が `フ` + U+3099)、
///    取りこぼすと **イベント名が公演名に既に入っているのに重ねてしまい**、
///    「イベント名 イベント名 DAY1」という共有文が飛ぶ。
///    ただし **互換等価ではない** (`"①".contains("1")` は false)。だから NFKC ではなく NFC。
/// 3. **書記素クラスタの途中では一致しない**。`"か\u{0301}".contains("か")` は false、
///    `"👨\u{200D}👩\u{200D}👦".contains("👨")` も false。NFC で合成しきれない列が残るので、
///    正規化だけでは足りず境界判定が要る。
///
/// 再現しないのは UAX #29 の残り (地域表示記号の 2 つ組など)。セグメンテーションの依存を
/// 増やさずに済む範囲で止めてある。公演名・イベント名でそこを踏むには、NFC 後も分解された
/// ままの列をイベント名が途中から切り出す必要があり、実データの命名では起こらない。
fn swift_contains(haystack: &str, needle: &str) -> bool {
    if needle.is_empty() {
        return false;
    }
    let haystack = nfc(haystack);
    let needle = nfc(needle);
    haystack
        .match_indices(needle.as_ref())
        .any(|(start, matched)| {
            // 先頭が結合文字なら、その手前に文字がある限りクラスタの途中から切っている。
            (start == 0 || !extends_previous_cluster(&haystack, start))
                && !extends_previous_cluster(&haystack, start + matched.len())
        })
}

/// シェア文に使う公演の表示名。イベント名が取れていれば「イベント名 公演名」、
/// 公演名が既にイベント名を含む場合は重複させない。
fn setlist_share_name(input: &SetlistShareInput) -> String {
    match &input.event_name {
        Some(event_name) if !swift_contains(&input.show_name, event_name) => {
            format!("{event_name} {}", input.show_name)
        }
        _ => input.show_name.clone(),
    }
}

/// セトリ画面のシェア文。**セトリ本文まで載せる**。
///
/// 「公演名 + URL」だけだと、セトリ画面から共有したのに中身が何も入らず、
/// 受け取った側はリンクを踏まないと何のライブか分からなかった。
/// 曲数が多いと SNS の文字数制限に当たるので [`SETLIST_SHARE_SONG_LIMIT`] 曲までにして
/// 残りは「ほか N 曲」と畳む (全部見たい人向けに URL は必ず末尾に残す)。
pub fn setlist_share_text(input: &SetlistShareInput) -> String {
    let mut lines = vec![setlist_share_name(input)];

    // 原本の `[show.date, venue].compactMap { $0 }`: date は非 Optional なので空でも 1 要素。
    let mut sub: Vec<&str> = vec![input.date.as_str()];
    if let Some(venue) = &input.venue {
        sub.push(venue.as_str());
    }
    let sub = sub.join(" ・ ");
    if !sub.is_empty() {
        lines.push(sub);
    }

    if !input.song_titles.is_empty() {
        lines.push(String::new());
        for (index, title) in input
            .song_titles
            .iter()
            .take(SETLIST_SHARE_SONG_LIMIT)
            .enumerate()
        {
            lines.push(format!("{:02}. {title}", index + 1));
        }
        if input.song_titles.len() > SETLIST_SHARE_SONG_LIMIT {
            lines.push(format!(
                "ほか {} 曲",
                input.song_titles.len() - SETLIST_SHARE_SONG_LIMIT
            ));
        }
    }

    lines.push(String::new());
    lines.push(show_url(&input.show_id));
    lines.join("\n")
}

// ---------------------------------------------------------------------------
// ゲーム結果のシェア文
// ---------------------------------------------------------------------------

/// リング内とシェア文言に出すグレードの 1 文字。
fn grade_label(grade: QuizGrade) -> &'static str {
    match grade {
        QuizGrade::S => "S",
        QuizGrade::A => "A",
        QuizGrade::B => "B",
        QuizGrade::C => "C",
        QuizGrade::D => "D",
    }
}

/// クイズ結果のシェア文。`game_display_name` は `GameKind.displayName` (「ソロ曲クイズ」等)。
pub fn quiz_result_share_text(
    game_display_name: &str,
    points: u32,
    max_points: u32,
    grade: QuizGrade,
    correct: u32,
    questions: u32,
) -> String {
    format!(
        "{game_display_name}で {points}/{max_points}pt・グレード{}（正解 {correct}/{questions}）でした！ {HASHTAG}",
        grade_label(grade)
    )
}

/// ソートメーカー結果の共有文に載せる順位の上限。
const SORT_MAKER_SHARE_LIMIT: usize = 10;

/// ソートメーカー結果のシェア文。
///
/// `title` は「好きな曲ソート」等、`scope_label` は対象の説明 (「シャイニーカラーズ 128曲」)。
/// `ranked` は (順位, 名前) を上位から。同順位はそのまま同じ数字で並べる。
/// 11 位以降は載せない (SNS の文字数で末尾のハッシュタグが切られないように)。
pub fn sort_maker_share_text(title: &str, scope_label: &str, ranked: &[(u32, String)]) -> String {
    let mut out = format!("{title}の結果");
    if !scope_label.is_empty() {
        out.push_str(&format!("（{scope_label}）"));
    }
    out.push('\n');
    for (rank, name) in ranked.iter().take(SORT_MAKER_SHARE_LIMIT) {
        out.push_str(&format!("{rank}位 {name}\n"));
    }
    out.push_str(HASHTAG);
    out
}

/// ティアー表の共有文で 1 段に載せる名前の上限。超えた分は「ほかN件」。
const TIER_LIST_SHARE_NAMES_PER_TIER: usize = 5;

/// ティアー表のシェア文。`tiers` は (段名, その段の名前列) を上から。空の段は書かない。
pub fn tier_list_share_text(title: &str, scope_label: &str, tiers: &[(String, Vec<String>)]) -> String {
    let mut out = format!("{title}");
    if !scope_label.is_empty() {
        out.push_str(&format!("（{scope_label}）"));
    }
    out.push('\n');
    for (label, names) in tiers {
        if names.is_empty() {
            continue;
        }
        let shown: Vec<&str> = names.iter().take(TIER_LIST_SHARE_NAMES_PER_TIER).map(String::as_str).collect();
        out.push_str(&format!("{label}: {}", shown.join("、")));
        if names.len() > shown.len() {
            out.push_str(&format!(" ほか{}件", names.len() - shown.len()));
        }
        out.push('\n');
    }
    out.push_str(HASHTAG);
    out
}

/// イントロドンのゲームモード (シェア文の分岐に必要な分だけ)。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq)]
pub enum IntroDonShareMode {
    /// 固定問数。
    Normal,
    /// 制限時間内に連続出題。
    Rush,
    /// 全曲出し切るまで。タイムと正答率を競う。
    AllSongs,
    /// 1 台 2 人の分割対戦。
    Party,
}

/// イントロドン結果のシェア材料。
#[derive(uniffi::Record, Clone, Debug, PartialEq)]
pub struct IntroDonShareInput {
    pub mode: IntroDonShareMode,
    /// 正解数。
    pub score: i32,
    /// 実際に回答した問題数 (スキップ含む)。正答率の母数。
    pub answered: i32,
    /// 最大連続正解数。2 以上のときだけ文末に足す。
    pub best_combo: i32,
    /// 全曲チャレンジの経過秒。
    pub elapsed_seconds: f64,
    /// ラッシュの制限秒。
    pub rush_time_limit_seconds: f64,
}

/// 経過秒を `"m:ss"` にする。Swift `Int(t.rounded())` と同じ「0 から遠い側へ丸める」。
fn time_string(seconds: f64) -> String {
    let s = seconds.round() as i64;
    format!("{}:{:02}", s / 60, s % 60)
}

/// イントロドン結果のシェア文 (本家アプリの宣伝も兼ねてハッシュタグ 2 本)。
pub fn intro_don_share_text(input: &IntroDonShareInput) -> String {
    let percentage = if input.answered > 0 {
        input.score * 100 / input.answered
    } else {
        0
    };
    let base = match input.mode {
        IntroDonShareMode::AllSongs => format!(
            "🎵イントロドン 全曲チャレンジ {}・正答率{percentage}% ({}/{})",
            time_string(input.elapsed_seconds),
            input.score,
            input.answered
        ),
        IntroDonShareMode::Rush => format!(
            "🎵イントロドン・ラッシュ {}秒で {}問正解！(正答率{percentage}%)",
            input.rush_time_limit_seconds as i64, input.score
        ),
        IntroDonShareMode::Party => "🎵イントロドン パーティ対戦であそんだよ！".to_string(),
        IntroDonShareMode::Normal => format!(
            "🎵イントロドンで {}/{} 正解！(正答率{percentage}%)",
            input.score, input.answered
        ),
    };
    let combo = if input.best_combo >= 2 {
        format!(" 最大{}連続🔥", input.best_combo)
    } else {
        String::new()
    };
    format!("{base}{combo}\n#イントロドン #アイマス")
}

// ---------------------------------------------------------------------------
// iOS/Android の食い違い (iOS を正として統一した分の記録)
//
// 1. クイズ結果: Android だけ `pt` の前に空白があった (`8/10 pt`)。iOS の `8/10pt` に統一。
// 2. イントロドン: Android は全モードを `🎵イントロドン(モード名)で n/m 正解！` の 1 文型に
//    まとめており、ラッシュ・パーティの専用文がなかった。iOS の 4 分岐に統一。
// 3. イントロドンの経過秒: Android は切り捨て (`elapsedMs / 1000`)、iOS は四捨五入
//    (`t.rounded()`)。iOS に統一。
// 4. お題の締切: Android だけ `Long.MAX_VALUE` を「締切なし」とみなす分岐があった。
//    iOS にその概念はないので落とした (サーバは常に実時刻を返す)。
// 5. イベント共有: Android は「イベント名 + 副題」で URL を載せていなかった。
//    iOS の「イベント名 + Universal Link」に統一 ([`event_share_text`])。
// 6. セトリ共有: Android には導線自体が無かった。iOS の文面 ([`setlist_share_text`]) が正。
// 7. セトリ予想の投票シェア: Android には文面が無かった。iOS の
//    [`prediction_votes_payload`] が正。
// 8. X 投稿 URL のエスケープ: Android の `Uri.encode` は `$+,/:;?@` まで percent-encode し、
//    iOS の `URLComponents` は残す。デコード後は同じ値なので着地は変わらないが、
//    バイト列は iOS 側にそろえた。
// 9. 共有 URL の ID: Android は `Uri.encode(id)` で全体を encode、iOS は `@` だけ置換して
//    `URL(string:)` の正規化に任せる。実データの ID に現れる文字
//    (英数字・`_`・`-`・`~`・`@`・非 ASCII) では両者の出力は一致する。
// ---------------------------------------------------------------------------

#[cfg(test)]
mod tests {
    use super::*;

    // -- 歌詞の一部への共有リンク --

    fn end(line: u32) -> LyricShareEnd {
        LyricShareEnd { line, offset: None }
    }

    #[test]
    fn lyric_share_url_whole_lines_match_web_fragment() {
        let base = "https://idollivedb.fugaapp.site/songs/song_abc/";
        assert_eq!(lyric_share_url("song_abc", end(11), end(11)), format!("{base}#lyric-12"));
        assert_eq!(lyric_share_url("song_abc", end(11), end(13)), format!("{base}#lyric-12-14"));
        // 後ろの端を先に選んでも同じ URL。
        assert_eq!(lyric_share_url("song_abc", end(13), end(11)), format!("{base}#lyric-12-14"));
        assert_eq!(lyric_share_url("song_abc", end(0), end(0)), format!("{base}#lyric-1"));
    }

    #[test]
    fn lyric_share_url_with_offsets() {
        let from = LyricShareEnd { line: 11, offset: Some(3) };
        let to = LyricShareEnd { line: 13, offset: Some(8) };
        assert_eq!(
            lyric_share_url("song_abc", from, to),
            "https://idollivedb.fugaapp.site/songs/song_abc/#lyric-12.3-14.8"
        );
        // 同じ行の中で逆向き。
        let a = LyricShareEnd { line: 4, offset: Some(9) };
        let b = LyricShareEnd { line: 4, offset: Some(2) };
        assert!(lyric_share_url("s", a, b).ends_with("#lyric-5.2-5.9"));
        // 片端だけ位置があるときは行ごと。
        let half = LyricShareEnd { line: 4, offset: Some(2) };
        assert!(lyric_share_url("s", half, end(6)).ends_with("#lyric-5-7"));
    }

    #[test]
    fn song_page_url_uses_web_export_path_rule() {
        // `@` などは encodeURIComponent と同じ (`escaped_id` の `%2540` にはしない)。
        assert_eq!(
            song_page_url("song_the_idolm@ster"),
            "https://idollivedb.fugaapp.site/songs/song_the_idolm%40ster/"
        );
        assert_eq!(song_page_url("曲"), "https://idollivedb.fugaapp.site/songs/%E6%9B%B2/");
        // 予約語はフォールバック名 (出面のページの置き場と同じ)。
        assert_ne!(song_page_url("all"), "https://idollivedb.fugaapp.site/songs/all/");
    }

    #[test]
    fn lyric_share_lines_label_counts_shown_lines() {
        let texts: Vec<String> = ["一行目", "", "サビ", "二行目", "  ", "三行目"]
            .iter()
            .map(|s| s.to_string())
            .collect();
        assert_eq!(lyric_share_lines_label(&texts, 0, 0), "1行目");
        // 空行 (添字 1・4) は数えない。
        assert_eq!(lyric_share_lines_label(&texts, 3, 5), "3〜4行目");
        assert_eq!(lyric_share_lines_label(&texts, 5, 3), "3〜4行目");
        // 範囲外は末尾に寄る。
        assert_eq!(lyric_share_lines_label(&texts, 5, 99), "4行目");
        // 先頭が空行でも 0 にはしない。
        assert_eq!(lyric_share_lines_label(&texts[1..].to_vec(), 0, 0), "1行目");
    }

    fn names(v: &[&str]) -> Vec<String> {
        v.iter().map(|s| s.to_string()).collect()
    }

    // -- 共有 URL ------------------------------------------------------------

    /// 公演・ライブの共有 URL は公開サイトのページ。`@` は `%40` (SNS のリンク検出で切れない)。
    #[test]
    fn show_and_event_urls_are_web_pages() {
        assert_eq!(
            show_url("sh_shiny_the_first_refrac7ions_still_blue_1"),
            "https://idollivedb.fugaapp.site/shows/sh_shiny_the_first_refrac7ions_still_blue_1/"
        );
        let at = show_url("sh_the_idolm@ster_shiny_colors_8th_live_ito_yume_1");
        assert!(at.starts_with("https://idollivedb.fugaapp.site/shows/"), "{at}");
        assert!(!at.contains('@'), "{at}");
        let ev = event_url("ev_the_idolm@ster_shiny_colors_8th_live_ito_yume");
        assert!(ev.starts_with("https://idollivedb.fugaapp.site/events/") && ev.ends_with('/'), "{ev}");
        assert!(!ev.contains('@'), "{ev}");
        // 非 ASCII の id も、出面の書き出しと同じパスになる。
        let id = "sh_the_idolm@ster_shiny_colors_song_for_prism_karma_naraku_発売記念イベント_1";
        use crate::domain::web_path::{detail_path, path_key, reserved_for};
        assert_eq!(show_url(id), format!("{WEB_ORIGIN}{}", detail_path("shows", &path_key(id, reserved_for("shows"), "shows"))));
    }

    /// 空白・不正な `%`・絵文字は encode される (Swift `URL(string:)` の実測値)。
    #[test]
    fn invalid_path_bytes_are_encoded_like_swift() {
        assert_eq!(escaped_id("sh a b"), "sh%20a%20b");
        assert_eq!(escaped_id("sh_%zz"), "sh_%25zz");
        assert_eq!(escaped_id("sh_%4"), "sh_%254");
        assert_eq!(escaped_id("a🔥b"), "a%F0%9F%94%A5b");
        // 置けない文字が 1 つも無ければ、既にある triplet は二重 encode しない。
        assert_eq!(escaped_id("a%40b"), "a%40b");
    }

    /// `escaped_id` (お題の URL が使う): `@` と非 ASCII を両方持つ ID では、`@`→`%40` の後で
    /// `URL(string:)` が **`%` ごと encode し直す**ため `%2540` になる。公演の URL は公開サイトの
    /// パス規約 (`web_path`) なので `%40` のまま (下の 1 つ目の比較)。
    #[test]
    fn at_sign_gets_double_encoded_when_id_also_has_non_ascii() {
        assert_eq!(
            show_url("sh_the_idolm@ster_shiny_colors_song_for_prism_karma_naraku_発売記念イベント_1"),
            "https://idollivedb.fugaapp.site/shows/sh_the_idolm%40ster_shiny_colors_song_for_prism_karma_naraku_%E7%99%BA%E5%A3%B2%E8%A8%98%E5%BF%B5%E3%82%A4%E3%83%99%E3%83%B3%E3%83%88_1/"
        );
        // Swift 実測の最小形。
        assert_eq!(escaped_id("a@b×"), "a%2540b%C3%97");
        assert_eq!(escaped_id("a@b"), "a%40b");
    }

    // -- ペイロード ----------------------------------------------------------

    #[test]
    fn plain_text_joins_message_and_url_with_newline() {
        let p = SharePayload {
            message: "アイマスのお題「ベストソング」、投票受付中\n\n#imas_みんなの投票 #アイドルライブDB".into(),
            url: Some(poll_url("p1")),
        };
        assert_eq!(
            p.plain_text(),
            "アイマスのお題「ベストソング」、投票受付中\n\n#imas_みんなの投票 #アイドルライブDB\nhttps://idollivedb.fugaapp.site/polls/?poll=p1#poll-p1"
        );
    }

    #[test]
    fn plain_text_without_url_is_message_only() {
        let p = SharePayload {
            message: "結果だけ".into(),
            url: None,
        };
        assert_eq!(p.plain_text(), "結果だけ");
    }

    /// Swift `URLComponents` の実測出力と 1 バイト一致すること
    /// (`xcrun swift` で `URLQueryItem` を通した結果をそのまま期待値にしている)。
    #[test]
    fn x_post_url_matches_swift_urlcomponents_encoding() {
        let p = SharePayload {
            message: "アイマスのお題「ベストソング」、9月1日まで投票受付中\n\n#imas_みんなの投票 #アイドルライブDB".into(),
            url: Some("https://imas-live-api.tokata3011.workers.dev/app/polls/p%401".into()),
        };
        assert_eq!(
            p.x_post_url(),
            "https://x.com/intent/post?text=%E3%82%A2%E3%82%A4%E3%83%9E%E3%82%B9%E3%81%AE%E3%81%8A%E9%A1%8C%E3%80%8C%E3%83%99%E3%82%B9%E3%83%88%E3%82%BD%E3%83%B3%E3%82%B0%E3%80%8D%E3%80%819%E6%9C%881%E6%97%A5%E3%81%BE%E3%81%A7%E6%8A%95%E7%A5%A8%E5%8F%97%E4%BB%98%E4%B8%AD%0A%0A%23imas_%E3%81%BF%E3%82%93%E3%81%AA%E3%81%AE%E6%8A%95%E7%A5%A8%20%23%E3%82%A2%E3%82%A4%E3%83%89%E3%83%AB%E3%83%A9%E3%82%A4%E3%83%96DB&url=https://imas-live-api.tokata3011.workers.dev/app/polls/p%25401"
        );
    }

    /// 記号の扱い (Swift 実測): `&` `=` `#` `%` 空白は encode、`+` `/` `?` `:` `@` は素通し。
    /// 曲名には実際に `Q&A` `#HE4DSHOT` `100%` が存在する。
    #[test]
    fn x_app_post_url_encodes_everything_but_unreserved() {
        let p = SharePayload {
            message: "a+b&c お題".into(),
            url: Some("https://x.test/p?1".into()),
        };
        assert_eq!(
            p.x_app_post_url(),
            "twitter://post?message=a%2Bb%26c%20%E3%81%8A%E9%A1%8C%0Ahttps%3A%2F%2Fx.test%2Fp%3F1"
        );
    }

    #[test]
    fn poll_result_share_text_wraps_title() {
        assert_eq!(result_text("ベストソング", None, None), "アイマスのお題「ベストソング」の結果\n\n#imas_みんなの投票 #アイドルライブDB");
    }

    #[test]
    fn x_post_url_symbol_handling_matches_swift() {
        let p = SharePayload {
            message: "a+b&c=d/e?f:g@h#i j".into(),
            url: None,
        };
        assert_eq!(
            p.x_post_url(),
            "https://x.com/intent/post?text=a+b%26c%3Dd/e?f:g@h%23i%20j"
        );

        let p2 = SharePayload {
            message: "!'()*~-._".into(),
            url: None,
        };
        assert_eq!(p2.x_post_url(), "https://x.com/intent/post?text=!'()*~-._");

        let p3 = SharePayload {
            message: "M@STERPIECE 100% ~Rock'n'Roll~".into(),
            url: None,
        };
        assert_eq!(
            p3.x_post_url(),
            "https://x.com/intent/post?text=M@STERPIECE%20100%25%20~Rock'n'Roll~"
        );
    }

    #[test]
    fn event_share_text_is_name_then_link() {
        assert_eq!(
            event_share_text(
                "ev_the_idolm@ster_shiny_colors_8th_live_ito_yume",
                "THE IDOLM@STER SHINY COLORS 8th LIVE iと夢"
            ),
            "THE IDOLM@STER SHINY COLORS 8th LIVE iと夢\nhttps://idollivedb.fugaapp.site/events/ev_the_idolm%40ster_shiny_colors_8th_live_ito_yume/"
        );
    }

    fn result_text(title: &str, description: Option<&str>, scope_note: Option<&str>) -> String {
        poll_result_share_text(&PollResultTextInput { title, description, scope_note, ..Default::default() })
    }

    // -- 投票系の文面 --------------------------------------------------------

    #[test]
    fn poll_votes_message_matches_original() {
        let p = poll_votes_payload("p1", "一番好きな夏曲", &names(&["Q&A", "LOVE & PEACH"]), None);
        assert_eq!(
            p.message,
            "アイマスのお題「一番好きな夏曲」で「Q&A」「LOVE & PEACH」に投票しました！\n\n#imas_みんなの投票 #アイドルライブDB"
        );
        assert_eq!(p.url.as_deref(), Some("https://idollivedb.fugaapp.site/polls/?poll=p1#poll-p1"));
    }

    #[test]
    fn prediction_votes_message_matches_original() {
        let p = prediction_votes_payload(
            "sh_the_idolm@ster_million_live_13thlive_1",
            "THE IDOLM@STER MILLION LIVE! 13thLIVE DAY1 (高山紗代子主演)",
            &names(&["BRAND NEW FIELD", "∞ Possibilities"]),
        );
        assert_eq!(
            p.message,
            "THE IDOLM@STER MILLION LIVE! 13thLIVE DAY1 (高山紗代子主演) のセトリ予想で「BRAND NEW FIELD」「∞ Possibilities」に投票しました！ #アイドルライブDB"
        );
        assert_eq!(
            p.url.as_deref(),
            Some("https://idollivedb.fugaapp.site/shows/sh_the_idolm%40ster_million_live_13thlive_1/")
        );
    }

    /// 開催中なら締切を挟む。JST (+9h) で 2025-09-01 00:00 = epoch 1756652400000。
    /// Swift `DateFormatter(dateFormat: "M月d日", locale: ja_JP)` の実測値と一致。
    #[test]
    fn poll_invite_includes_deadline_while_active() {
        let p = poll_invite_payload("p1", "ベストソング", None, Some(1_756_652_400_000), true, 9 * 3600, None, None);
        assert_eq!(
            p.message,
            "アイマスのお題「ベストソング」、9月1日まで投票受付中\n\n#imas_みんなの投票 #アイドルライブDB"
        );
    }

    /// 終了済み (`is_active == false`) は誘わず、結果が出たことを伝える (締切も載せない)。
    #[test]
    fn poll_invite_tells_result_when_finished() {
        let p = poll_invite_payload("p1", "ベストソング", None, Some(1_756_652_400_000), false, 9 * 3600, None, None);
        assert_eq!(p.message, "アイマスのお題「ベストソング」の結果が出ました！\n\n#imas_みんなの投票 #アイドルライブDB");
        assert_eq!(p.url.as_deref(), Some("https://idollivedb.fugaapp.site/polls/?poll=p1#poll-p1"));
    }

    /// 立てた人の説明文は題の下に添える。誰の言葉か分かるように「投稿者より：」を付ける。
    #[test]
    fn poll_texts_carry_the_description() {
        assert_eq!(
            result_text("勉強を応援してくれる曲といえば？", Some("試験が近いので作業用BGMにします"), None),
            "アイマスのお題「勉強を応援してくれる曲といえば？」の結果\n\n投稿者より：試験が近いので作業用BGMにします\n\n#imas_みんなの投票 #アイドルライブDB"
        );
        let p = poll_invite_payload("p1", "ベストソング", Some(" 1行目 \n\n2行目\n"), None, true, 9 * 3600, None, None);
        assert_eq!(
            p.message,
            "アイマスのお題「ベストソング」、投票受付中\n\n投稿者より：1行目\n2行目\n\n#imas_みんなの投票 #アイドルライブDB"
        );
        // 空の説明文は無いのと同じ。
        assert_eq!(result_text("ベストソング", Some(" \n "), None), result_text("ベストソング", None, None));
    }

    /// 長い説明文は X の 1 投稿 (重み 280) に収まるところで切る。リンクの分も数える。
    #[test]
    fn poll_description_is_cut_to_fit_one_post() {
        let long = "あ".repeat(300);
        let result = result_text("ベストソング", Some(&long), None);
        assert!(result.contains("あ…\n\n#imas"));
        assert!((279..=280).contains(&x_weight(&result)), "{}", x_weight(&result));

        let invite = poll_invite_payload("p1", "ベストソング", Some(&long), Some(1_756_652_400_000), true, 9 * 3600, None, None);
        let weight = x_weight(&invite.message) + X_URL_LINE_WEIGHT;
        assert!((279..=280).contains(&weight), "{weight}");

        // 題だけでいっぱいなら説明文ごと落とす。
        let title = "題".repeat(120);
        assert_eq!(result_text(&title, Some(&long), None), result_text(&title, None, None));
    }

    /// 選べる 8 ブランドと、選べない「その他」。
    fn all_brands() -> Vec<BrandShortName> {
        [
            ("765as", "765AS"),
            ("961", "961"),
            ("876", "876"),
            ("cg", "シンデレラ"),
            ("ml", "ミリオン"),
            ("sidem", "SideM"),
            ("sc", "シャイニーカラーズ"),
            ("gakuen", "学マス"),
            ("other", "Other"),
        ]
        .iter()
        .map(|(id, name)| BrandShortName { brand_id: id.to_string(), short_name: name.to_string() })
        .collect()
    }

    fn note(title: &str, ids: &[&str]) -> Option<String> {
        let ids: Vec<String> = ids.iter().map(|id| id.to_string()).collect();
        poll_scope_note(title, &ids, &all_brands())
    }

    /// 選んだブランドと外したブランドの、少ないほうで言う。同じ数なら選んだほう。
    #[test]
    fn poll_scope_note_uses_the_shorter_side() {
        assert_eq!(note("夏の曲", &["sc"]).as_deref(), Some("シャイニーカラーズ限定"));
        assert_eq!(note("夏の曲", &["sc", " ", "sidem", "sc"]).as_deref(), Some("シャイニーカラーズ・SideM限定"));
        assert_eq!(note("夏の曲", &["765as", "961", "876", "cg"]).as_deref(), Some("765AS・961・876・シンデレラ限定"));
        assert_eq!(note("夏の曲", &["765as", "876", "961", "cg", "ml"]).as_deref(), Some("SideM・シャイニーカラーズ・学マス以外"));
        assert_eq!(note("夏の曲", &["765as", "876", "961", "cg", "ml", "sc", "sidem"]).as_deref(), Some("学マス以外"));
        // 限定でない・全部選んだお題には付けない。
        assert_eq!(note("夏の曲", &[]), None);
        assert_eq!(note("夏の曲", &["765as", "876", "961", "cg", "ml", "sc", "sidem", "gakuen"]), None);
        // ブランドの一覧がまだ読めていなければ id のまま。
        assert_eq!(poll_scope_note("夏の曲", &["sc".to_string()], &[]).as_deref(), Some("sc限定"));
    }

    /// 題にブランドの名前がもう入っている「限定」は付けない。「以外」は題に名前があっても要る。
    #[test]
    fn poll_scope_note_skips_brands_already_in_title() {
        assert_eq!(note("学マスで一番好きな曲", &["gakuen"]), None);
        assert_eq!(note("学マスで一番好きな曲", &["gakuen", "sc"]).as_deref(), Some("学マス・シャイニーカラーズ限定"));
        assert_eq!(
            note("SideMの属性分けだとフィジカルなアイドルは？", &["765as", "876", "961", "cg", "gakuen", "ml", "sc"]).as_deref(),
            Some("SideM以外")
        );
    }

    /// 結果の文は後ろに注釈が付く。
    #[test]
    fn poll_result_text_puts_scope_note_after_title() {
        assert_eq!(
            result_text("夏に聴きたい曲", None, Some("学マス以外")),
            "アイマスのお題「夏に聴きたい曲」の結果（学マス以外）\n\n#imas_みんなの投票 #アイドルライブDB"
        );
    }

    fn ranks(rows: &[(u32, &str)]) -> Vec<PollShareRank> {
        rows.iter().map(|(rank, name)| PollShareRank { rank: *rank, name: name.to_string() }).collect()
    }

    /// 結果の文に 1〜3 位の名前と主役が入る。同じ順位は 1 行にまとめ、4 位からは載せない。
    #[test]
    fn poll_result_text_lists_the_top_three_names() {
        let text = |title: &str, subject: Option<&str>, rows: &[(u32, &str)], is_active: bool| {
            poll_result_share_text(&PollResultTextInput { title, subject_name: subject, ranks: &ranks(rows), is_active, ..Default::default() })
        };
        assert_eq!(
            text("カバーして欲しいアイドル", Some("メタモルフォーゼ"), &[(1, "桜守歌織"), (2, "高垣楓"), (3, "水嶋咲"), (4, "音無小鳥")], false),
            "メタモルフォーゼ（アイマス）のお題「カバーして欲しいアイドル」の結果\n\n1位 桜守歌織\n2位 高垣楓\n3位 水嶋咲\n\n#imas_みんなの投票 #アイドルライブDB"
        );
        assert!(text("推し", None, &[(1, "A"), (2, "B"), (2, "C")], false).contains("\n\n1位 A\n2位 B・C\n\n#"));
        // 同じ順位が多すぎるときは、その順位から下を載せない。
        let many = [(1, "A"), (2, "B"), (2, "C"), (2, "D"), (2, "E"), (2, "F")];
        assert!(text("推し", None, &many, false).contains("\n\n1位 A\n\n#"));
        // 開催中は「結果」と言わない。
        assert!(text("推し", None, &[(1, "A")], true).starts_with("アイマスのお題「推し」の途中経過\n\n1位 A"));
    }

    /// 「アイマス」と主役の名前は、題に入っていればくり返さない。
    #[test]
    fn poll_subject_phrase_does_not_repeat_words_in_the_title() {
        let phrase = poll_subject_phrase;
        assert_eq!(phrase("アイマスを知らない人に布教するならどの曲？", None), "お題「アイマスを知らない人に布教するならどの曲？」");
        assert_eq!(phrase("月村手毬にカバーして欲しい曲は？", Some("月村手毬")), "アイマスのお題「月村手毬にカバーして欲しい曲は？」");
        assert_eq!(phrase("良かった曲", Some("THE IDOLM@STER 765 MILLIONSTARS LIVE")), "THE IDOLM@STER 765 MILLIONSTARS LIVEのお題「良かった曲」");
        assert_eq!(phrase("良かった曲", Some(" ")), "アイマスのお題「良かった曲」");
    }

    /// 長いお題でも X の 1 投稿に収まる。説明文、3 位、2 位の順に削り、題は残す。
    #[test]
    fn poll_result_text_drops_lower_ranks_before_the_title() {
        let title = "あ".repeat(80);
        let name = "い".repeat(20);
        let rows = ranks(&[(1, &name), (2, &name), (3, &name)]);
        let subject = "う".repeat(40);
        let text = poll_result_share_text(&PollResultTextInput {
            title: &title,
            description: Some("説明"),
            subject_name: Some(&subject),
            ranks: &rows,
            ..Default::default()
        });
        assert!(x_weight(&text) <= X_POST_WEIGHT, "{}", x_weight(&text));
        assert!(text.contains(&title) && text.contains("1位") && !text.contains("3位") && !text.contains('う'));
    }

    /// 終了済みの知らせは注釈が付き、開催中の誘いは今のまま。
    #[test]
    fn poll_invite_has_scope_note_only_when_finished() {
        let scope = Some("シャイニーカラーズ限定");
        let done = poll_invite_payload("p1", "ベストソング", None, Some(1_756_652_400_000), false, 9 * 3600, scope, None);
        assert_eq!(
            done.message,
            "アイマスのお題「ベストソング」の結果が出ました！（シャイニーカラーズ限定）\n\n#imas_みんなの投票 #アイドルライブDB"
        );
        let open = poll_invite_payload("p1", "ベストソング", None, None, true, 9 * 3600, scope, None);
        assert_eq!(open.message, "アイマスのお題「ベストソング」、投票受付中\n\n#imas_みんなの投票 #アイドルライブDB");
    }

    /// 開催中で締切が未知 (一覧で詳細未取得) なら締切節だけ落ちる。
    #[test]
    fn poll_invite_without_deadline_while_active() {
        let q = poll_invite_payload("p1", "ベストソング", None, None, true, 9 * 3600, None, None);
        assert_eq!(q.message, "アイマスのお題「ベストソング」、投票受付中\n\n#imas_みんなの投票 #アイドルライブDB");
    }

    #[test]
    fn poll_share_image_url_points_at_the_worker() {
        assert_eq!(poll_share_image_url("p1"), "https://idollivedb.fugaapp.site/polls/p1/share.png");
        assert_eq!(poll_share_image_url("p@1"), "https://idollivedb.fugaapp.site/polls/p%401/share.png");
    }

    /// 共有 URL と id の往復。旧い形 (断片だけ・API ドメイン) も読む。
    #[test]
    fn poll_url_round_trips_and_reads_legacy_form() {
        let id = "27384517-a77f-4d30-b654-84d08b79e105";
        assert_eq!(
            poll_url(id),
            "https://idollivedb.fugaapp.site/polls/?poll=27384517-a77f-4d30-b654-84d08b79e105#poll-27384517-a77f-4d30-b654-84d08b79e105"
        );
        assert_eq!(poll_id_from_url(&poll_url(id)).as_deref(), Some(id));
        assert_eq!(
            poll_id_from_url("https://idollivedb.fugaapp.site/polls/#poll-27384517-a77f-4d30-b654-84d08b79e105").as_deref(),
            Some(id)
        );
        assert_eq!(poll_id_from_url(&poll_url("p@1")).as_deref(), Some("p@1"));
        assert_eq!(
            poll_id_from_url(&format!("https://imas-live-api.tokata3011.workers.dev/app/polls/{id}"))
                .as_deref(),
            Some(id)
        );
        assert_eq!(poll_id_from_url("https://idollivedb.fugaapp.site/polls/"), None);
        assert_eq!(poll_id_from_url("https://idollivedb.fugaapp.site/polls/#poll-"), None);
        assert_eq!(poll_id_from_url("https://idollivedb.fugaapp.site/p/#poll-x"), None);
        assert_eq!(poll_id_from_url("https://example.com/polls/#poll-x"), None);
        // 公開サイトの「アプリから投票する」・着地ページのスキーム・問い合わせ付きの公開サイトの形。
        assert_eq!(poll_id_from_url(&poll_app_url("p@1")).as_deref(), Some("p@1"));
        assert_eq!(poll_app_url("p@1"), "imaslivedb://polls/p%401");
        assert_eq!(poll_id_from_url("imaslivedb://polls/p1/").as_deref(), Some("p1"));
        assert_eq!(poll_id_from_url("imaslivedb://polls/"), None);
        assert_eq!(
            poll_id_from_url("https://idollivedb.fugaapp.site/polls/?s=09#poll-p1").as_deref(),
            Some("p1")
        );
        assert_eq!(poll_id_from_url("https://idollivedb.fugaapp.site/pollsx/#poll-p1"), None);
    }

    /// 日付は端末 TZ で解決する。同じ瞬間でも JST では 1/1、UTC では 12/31。
    #[test]
    fn deadline_month_day_follows_device_offset() {
        // 2026-01-01 00:00:00 JST = 2025-12-31 15:00:00 UTC
        assert_eq!(month_day(1_767_193_200_000, 9 * 3600), "1月1日");
        assert_eq!(month_day(1_767_193_200_000, 0), "12月31日");
        // ゼロ埋めしない (Swift の "M月d日")。
        assert_eq!(month_day(1_756_652_400_000, 9 * 3600), "9月1日");
    }

    // -- セトリ --------------------------------------------------------------

    fn setlist_input(titles: Vec<String>) -> SetlistShareInput {
        SetlistShareInput {
            show_id: "sh_L1115".into(),
            show_name: "DAY2".into(),
            event_name: Some(
                "THE IDOLM@STER SideM 10th ANNIVERSARY ST@GE ～P@SSION-ING!!!～".into(),
            ),
            date: "2025-07-13".into(),
            venue: Some("神奈川・Kアリーナ横浜".into()),
            song_titles: titles,
        }
    }

    /// master.sqlite の実公演 (sh_L1115 / 70 曲) を 3 曲に縮めた形。
    #[test]
    fn setlist_share_text_matches_original_layout() {
        let text = setlist_share_text(&setlist_input(names(&[
            "BRAND NEW FIELD",
            "∞ Possibilities",
            "バーニン・クールで輝いて",
        ])));
        assert_eq!(
            text,
            "THE IDOLM@STER SideM 10th ANNIVERSARY ST@GE ～P@SSION-ING!!!～ DAY2\n\
             2025-07-13 ・ 神奈川・Kアリーナ横浜\n\
             \n\
             01. BRAND NEW FIELD\n\
             02. ∞ Possibilities\n\
             03. バーニン・クールで輝いて\n\
             \n\
             https://idollivedb.fugaapp.site/shows/sh_L1115/"
        );
    }

    /// 実データ最長の 70 曲。20 曲で切って「ほか 50 曲」に畳み、URL は必ず残す。
    #[test]
    fn setlist_share_text_folds_past_twenty_songs() {
        let titles: Vec<String> = (1..=70).map(|i| format!("曲{i}")).collect();
        let text = setlist_share_text(&setlist_input(titles));
        let lines: Vec<&str> = text.split('\n').collect();
        assert_eq!(lines[3], "01. 曲1");
        assert_eq!(lines[22], "20. 曲20");
        assert_eq!(lines[23], "ほか 50 曲");
        assert_eq!(lines[24], "");
        assert_eq!(
            lines[25],
            "https://idollivedb.fugaapp.site/shows/sh_L1115/"
        );
        assert_eq!(lines.len(), 26);
        // ちょうど 20 曲なら畳まない。
        let exact: Vec<String> = (1..=20).map(|i| format!("曲{i}")).collect();
        assert!(!setlist_share_text(&setlist_input(exact)).contains("ほか"));
    }

    /// 公演名がイベント名を含むなら重ねない。
    #[test]
    fn setlist_share_name_avoids_duplicating_event_name() {
        let mut input = setlist_input(vec![]);
        input.show_name = "THE IDOLM@STER MILLION LIVE! 13thLIVE DAY1".into();
        input.event_name = Some("THE IDOLM@STER MILLION LIVE! 13thLIVE".into());
        assert_eq!(setlist_share_name(&input), input.show_name);
    }

    /// Swift の `contains("")` は false。原本はそこで「イベント名 + 空白 + 公演名」を選ぶので、
    /// 空イベント名では先頭に空白が 1 個残る。見た目は不格好だが原本の挙動なので保つ。
    #[test]
    fn setlist_share_name_with_empty_event_keeps_swift_leading_space() {
        let mut input = setlist_input(vec![]);
        input.event_name = Some(String::new());
        assert_eq!(setlist_share_name(&input), " DAY2");
    }

    // -- Swift の contains 互換 (正準等価 + 書記素クラスタ境界) ----------------
    //
    // 期待値はすべて macOS Swift 6.3 / Foundation の `String.contains` の実測値。

    /// 正準等価で一致する。`events.name` に NFD が実在する
    /// (「まりなす7周年記念ライブ」の末尾が `フ` + U+3099) ので、バイト同値で比べると
    /// 「公演名に既にイベント名が入っている」のを見落とす。
    #[test]
    fn swift_contains_matches_across_nfc_and_nfd() {
        let nfc_event = "まりなす7周年記念ライブ";
        let nfd_event = "まりなす7周年記念ライフ\u{3099}";
        let nfc_show = format!("{nfc_event} DAY1");
        let nfd_show = format!("{nfd_event} DAY1");
        // 素の str::contains ではどちらの向きも取りこぼす (これが元の不具合)。
        assert!(!nfc_show.contains(nfd_event) && !nfd_show.contains(nfc_event));

        assert!(swift_contains(&nfc_show, nfd_event));
        assert!(swift_contains(&nfd_show, nfc_event));

        // 単一文字の合成 (「が」= か + 濁点) も同じ。
        assert!(swift_contains("がっこう", "か\u{3099}っこう"));
        assert!(swift_contains("か\u{3099}っこう", "がっこう"));

        // 正準単一分解 (Ω U+2126 → Ω U+03A9) とハングルの合成も正準等価。
        assert!(swift_contains("\u{2126}", "\u{03A9}"));
        assert!(swift_contains("\u{1100}\u{1161}\u{11A8}", "\u{AC01}"));
    }

    /// 一致するのは正準等価まで。互換等価 (NFKC) では一致しないので、正規化は NFC で止める。
    #[test]
    fn swift_contains_is_not_compatibility_equivalence() {
        assert!(!swift_contains("\u{2460}", "1")); // ① は 1 を含まない
        assert!(!swift_contains("ｱｲﾏｽ", "アイマス")); // 半角カナ ≠ 全角カナ
    }

    /// 書記素クラスタの途中では一致しない。NFC で合成しきれない列が残るため、
    /// 正規化だけでは足りず境界判定が要る。
    #[test]
    fn swift_contains_does_not_match_mid_cluster() {
        // 合成形のない結合列: 「か + アキュート」は「か」を含まない。
        assert!(!swift_contains("か\u{0301}", "か"));
        // 逆向き (クラスタの途中から始まる一致) も取らない。
        assert!(!swift_contains("か\u{0301}あ", "\u{0301}あ"));
        // 合成済みなら分解した部品も含まない。
        assert!(!swift_contains("\u{00E9}", "e"));
        assert!(!swift_contains("がっこう", "\u{3099}"));
        assert!(!swift_contains("か\u{3099}っこう", "\u{3099}"));
        assert!(!swift_contains("ラブ", "ラフ"));
        // ZWJ で連結した絵文字も 1 クラスタ。
        assert!(!swift_contains(
            "\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F466}",
            "\u{1F468}"
        ));
        // 結合列の先頭だけを切り出さない (異体字セレクタ)。
        assert!(!swift_contains("\u{2764}\u{FE0F}DAY1", "\u{2764}"));

        // 境界で切れていなければ従来どおり一致する (境界判定が一致を殺していないことの確認)。
        assert!(swift_contains("か\u{0301}あ", "か\u{0301}"));
        assert!(swift_contains("\u{2764}\u{FE0F}DAY1", "\u{2764}\u{FE0F}"));
        assert!(swift_contains("がっこう", "がっこ"));
    }

    /// Swift は空文字を「含まない」と答える (haystack が空でも同じ)。
    #[test]
    fn swift_contains_treats_empty_needle_as_absent() {
        assert!(!swift_contains("abc", ""));
        assert!(!swift_contains("", ""));
        assert!(!swift_contains("", "a"));
    }

    /// 上の正準等価が効いていないと、NFD のイベント名だけ
    /// 「イベント名 イベント名 DAY1」と二重に出る共有文になる。
    #[test]
    fn setlist_share_name_avoids_duplicating_nfd_event_name() {
        let mut input = setlist_input(vec![]);
        input.show_name = "まりなす7周年記念ライブ DAY1".into();
        input.event_name = Some("まりなす7周年記念ライフ\u{3099}".into());
        assert_eq!(setlist_share_name(&input), "まりなす7周年記念ライブ DAY1");

        // 公演名側が NFD で、イベント名が NFC でも同じ。
        input.show_name = "まりなす7周年記念ライフ\u{3099} DAY1".into();
        input.event_name = Some("まりなす7周年記念ライブ".into());
        assert_eq!(
            setlist_share_name(&input),
            "まりなす7周年記念ライフ\u{3099} DAY1"
        );
    }

    /// 会場が未解決なら副題は日付だけ。日付が空なら副題行ごと落ちる。
    #[test]
    fn setlist_subtitle_handles_missing_venue_and_date() {
        let mut input = setlist_input(vec![]);
        input.venue = None;
        assert!(setlist_share_text(&input).contains("\n2025-07-13\n"));

        input.date = String::new();
        let text = setlist_share_text(&input);
        assert_eq!(
            text,
            "THE IDOLM@STER SideM 10th ANNIVERSARY ST@GE ～P@SSION-ING!!!～ DAY2\n\
             \n\
             https://idollivedb.fugaapp.site/shows/sh_L1115/"
        );
    }

    /// 日付が空でも会場があれば「空 ・ 会場」で 1 行出る (原本の `compactMap` の挙動:
    /// date は非 Optional なので空文字でも 1 要素として並ぶ)。
    #[test]
    fn setlist_subtitle_keeps_empty_date_slot_like_swift() {
        let mut input = setlist_input(vec![]);
        input.date = String::new();
        assert!(setlist_share_text(&input).contains("\n ・ 神奈川・Kアリーナ横浜\n"));
    }

    // -- ゲーム結果 ----------------------------------------------------------

    #[test]
    fn quiz_result_text_matches_original() {
        assert_eq!(
            quiz_result_share_text("ソロ曲クイズ", 8, 10, QuizGrade::A, 8, 10),
            "ソロ曲クイズで 8/10pt・グレードA（正解 8/10）でした！ #アイドルライブDB"
        );
        assert_eq!(
            quiz_result_share_text("アイドル当てクイズ", 0, 10, QuizGrade::D, 0, 10),
            "アイドル当てクイズで 0/10pt・グレードD（正解 0/10）でした！ #アイドルライブDB"
        );
        assert_eq!(
            quiz_result_share_text("カラーマッチ", 100, 100, QuizGrade::S, 10, 10),
            "カラーマッチで 100/100pt・グレードS（正解 10/10）でした！ #アイドルライブDB"
        );
    }

    fn intro_input(mode: IntroDonShareMode) -> IntroDonShareInput {
        IntroDonShareInput {
            mode,
            score: 8,
            answered: 10,
            best_combo: 0,
            elapsed_seconds: 0.0,
            rush_time_limit_seconds: 60.0,
        }
    }

    #[test]
    fn intro_don_rush_text_uses_time_limit_and_score_only() {
        let mut input = intro_input(IntroDonShareMode::Rush);
        input.rush_time_limit_seconds = 90.0;
        assert_eq!(
            intro_don_share_text(&input),
            "🎵イントロドン・ラッシュ 90秒で 8問正解！(正答率80%)\n#イントロドン #アイマス"
        );
    }

    #[test]
    fn intro_don_party_text_has_no_score() {
        assert_eq!(
            intro_don_share_text(&intro_input(IntroDonShareMode::Party)),
            "🎵イントロドン パーティ対戦であそんだよ！\n#イントロドン #アイマス"
        );
    }

    #[test]
    fn intro_don_all_songs_text_includes_time() {
        let mut input = intro_input(IntroDonShareMode::AllSongs);
        input.score = 253;
        input.answered = 300;
        input.elapsed_seconds = 1265.4;
        assert_eq!(
            intro_don_share_text(&input),
            "🎵イントロドン 全曲チャレンジ 21:05・正答率84% (253/300)\n#イントロドン #アイマス"
        );
    }

    /// 連続正解は 2 以上のときだけ足す (1 は「連続」ではない)。
    #[test]
    fn intro_don_combo_suffix_threshold() {
        let mut input = intro_input(IntroDonShareMode::Normal);
        input.best_combo = 1;
        assert!(!intro_don_share_text(&input).contains("連続"));
        input.best_combo = 2;
        assert!(intro_don_share_text(&input).contains(" 最大2連続🔥\n"));
    }

    /// 未回答は 0 除算せず正答率 0%。
    #[test]
    fn intro_don_zero_answered_is_zero_percent() {
        let mut input = intro_input(IntroDonShareMode::Normal);
        input.score = 0;
        input.answered = 0;
        assert_eq!(
            intro_don_share_text(&input),
            "🎵イントロドンで 0/0 正解！(正答率0%)\n#イントロドン #アイマス"
        );
    }

    /// Swift `Int(t.rounded())` と同じ丸め (0.5 は 0 から遠い側)。
    #[test]
    fn time_string_rounds_like_swift() {
        assert_eq!(time_string(0.0), "0:00");
        assert_eq!(time_string(59.4), "0:59");
        assert_eq!(time_string(59.5), "1:00");
        assert_eq!(time_string(125.6), "2:06");
        assert_eq!(time_string(3599.5), "60:00");
    }

    #[test]
    fn sort_maker_share_text_lists_top_ten_with_ties() {
        let ranked: Vec<(u32, String)> =
            (1..=12).map(|i| (if i == 2 { 1 } else { i }, format!("曲{i}"))).collect();
        let text = sort_maker_share_text("好きな曲ソート", "シャイニーカラーズ 12曲", &ranked);
        assert!(text.starts_with("好きな曲ソートの結果（シャイニーカラーズ 12曲）\n1位 曲1\n1位 曲2\n3位 曲3\n"));
        assert!(text.contains("10位 曲10\n"));
        assert!(!text.contains("曲11"));
        assert!(text.ends_with(HASHTAG));
        assert_eq!(sort_maker_share_text("t", "", &[]), format!("tの結果\n{HASHTAG}"));
    }

    #[test]
    fn tier_list_share_text_skips_empty_tiers_and_folds_long_ones() {
        let many: Vec<String> = (1..=7).map(|i| format!("曲{i}")).collect();
        let tiers = vec![
            ("S".to_string(), vec!["曲A".to_string()]),
            ("A".to_string(), vec![]),
            ("B".to_string(), many),
        ];
        let text = tier_list_share_text("好きな曲ティアー表", "シャイニーカラーズ", &tiers);
        assert_eq!(
            text,
            format!("好きな曲ティアー表（シャイニーカラーズ）\nS: 曲A\nB: 曲1、曲2、曲3、曲4、曲5 ほか2件\n{HASHTAG}")
        );
    }
}
