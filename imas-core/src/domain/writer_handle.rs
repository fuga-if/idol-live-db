//! 書き手の @ID (ノートの書き手のページ `/notes/@<ID>/`)。
//!
//! 正はサーバ (`imas-live-api/src/routes/handles.ts`)。ここは画面が両 OS で同じ振る舞いをするための
//! 規則だけを持つ: 打った文字をどう @ID の形にそろえるか、サーバに聞く前に分かる誤り、
//! サーバの答え (使えるか・保存の失敗) を何と言うか、次に変えられる日の書き方。
//!
//! - 形: 英小文字・数字・_ の 3〜20 字。数字と _ だけ・_ で始まる/終わるものは使えない (サーバと同じ)。
//! - 予約語 (運営・公式を名乗れるもの・サイトの道) はサーバだけが持つ。ここに写すと片方だけ増える。
//! - 決めたあと 1 回目の変更は待たずにでき、以後 30 日に 1 回。手放した @ID は 30 日、新しい方へつながる。

use chrono::{DateTime, Datelike, Timelike};

use super::date_display;
use super::jst_day::{jst, jst_today};
use super::share_text::WEB_ORIGIN;

use crate::domain::display_language::{tr, trf};

pub const HANDLE_MIN_CHARS: u32 = 3;
pub const HANDLE_MAX_CHARS: u32 = 20;
/// 変えてから次に変えられるまでの日数 (手放した @ID がつながる日数も同じ)。
pub const HANDLE_COOLDOWN_DAYS: u32 = 30;

/// 入力中の @ID の状態。上から順に、サーバに聞かずに分かるもの → サーバの答え。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq)]
pub enum HandleCheck {
    /// まだ何も打っていない。
    Empty,
    /// 3 字に足りない。
    TooShort,
    /// 数字と _ だけ、または _ で始まる・終わる。
    Shape,
    /// サーバに確かめている最中 (打ち終わるのを待っている間も含む)。
    Checking,
    /// 運営・公式を名乗れるもの、サイトの道と混ざるもの。
    Reserved,
    /// ほかの人が使っている (手放されて 30 日伏せている最中も含む)。
    Taken,
    /// 今の自分の @ID と同じ。
    Current,
    /// 使える。
    Available,
    /// 確かめられなかった (通信の失敗)。保存はできる (保存時にサーバが確かめる)。
    Unknown,
}

/// [`HandleCheck`] を入力欄の下に出す 1 行。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct HandleCheckNote {
    pub text: String,
    /// 誤りとして出すか (danger の色)。
    pub is_problem: bool,
    /// 使えると分かったか (確定の色)。
    pub is_ok: bool,
    /// この状態で確定ボタンを押せるか。
    pub can_submit: bool,
}

/// 「次に変えられる日」の 1 行。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct HandleChangeNote {
    /// 今変えられるか。
    pub can_change_now: bool,
    pub text: String,
}

fn fold_char(c: char) -> Option<char> {
    // 日本語入力のまま打った全角の英数字と＿は半角へ (IME を切り替えずに打てるように)。
    let c = match c {
        'Ａ'..='Ｚ' | 'ａ'..='ｚ' | '０'..='９' => char::from_u32(c as u32 - 0xFEE0)?,
        '＿' => '_',
        _ => c,
    };
    let c = c.to_ascii_lowercase();
    (c.is_ascii_lowercase() || c.is_ascii_digit() || c == '_').then_some(c)
}

/// 打った文字を @ID の形にそろえる。入力が変わるたびに通す。
/// 先頭の @ と空白を落とし、大文字・全角は小文字の半角へ、使えない文字は捨て、20 字で切る。
pub fn clamp_input(raw: &str) -> String {
    raw.trim()
        .trim_start_matches(['@', '＠'])
        .chars()
        .filter_map(fold_char)
        .take(HANDLE_MAX_CHARS as usize)
        .collect()
}

/// サーバに聞かずに分かる状態。サーバに聞くべき形なら `None`。
pub fn local_check(handle: &str) -> Option<HandleCheck> {
    let n = handle.chars().count() as u32;
    if n == 0 {
        return Some(HandleCheck::Empty);
    }
    if n < HANDLE_MIN_CHARS {
        return Some(HandleCheck::TooShort);
    }
    let only_digits_or_underscore = handle.chars().all(|c| c.is_ascii_digit() || c == '_');
    if only_digits_or_underscore || handle.starts_with('_') || handle.ends_with('_') {
        return Some(HandleCheck::Shape);
    }
    None
}

/// `GET /handles/:handle` の答えを状態にする。`reason` は `format | reserved | taken`。
pub fn check_from_server(handle: &str, current: Option<&str>, available: bool, reason: Option<&str>) -> HandleCheck {
    if current == Some(handle) {
        return HandleCheck::Current;
    }
    if available {
        return HandleCheck::Available;
    }
    match reason {
        Some("taken") => HandleCheck::Taken,
        Some("reserved") => HandleCheck::Reserved,
        // 形の誤りはここに来る前に local_check で止まる。サーバの方が厳しくなったときの受け口。
        Some("format") => HandleCheck::Shape,
        _ => HandleCheck::Unknown,
    }
}

/// 入力欄の下に出す 1 行。
pub fn check_note(check: HandleCheck, handle: &str) -> HandleCheckNote {
    let note = |text: String, is_problem: bool, is_ok: bool, can_submit: bool| HandleCheckNote {
        text,
        is_problem,
        is_ok,
        can_submit,
    };
    match check {
        HandleCheck::Empty => note(trf("英小文字・数字・_ で {min}〜{max} 字", &[("min", &HANDLE_MIN_CHARS), ("max", &HANDLE_MAX_CHARS)]), false, false, false),
        HandleCheck::TooShort => {
            let rest = HANDLE_MIN_CHARS - handle.chars().count() as u32;
            note(trf("あと {n} 字", &[("n", &rest)]), false, false, false)
        }
        HandleCheck::Shape => note(tr("数字と _ だけの ID、_ で始まる・終わる ID は使えません").into(), true, false, false),
        HandleCheck::Checking => note(tr("確かめています").into(), false, false, false),
        HandleCheck::Reserved => note(tr("この ID は使えません").into(), true, false, false),
        HandleCheck::Taken => note(tr("ほかの人が使っています").into(), true, false, false),
        HandleCheck::Current => note(tr("いまの ID です").into(), false, true, false),
        HandleCheck::Available => note(tr("使えます").into(), false, true, true),
        HandleCheck::Unknown => note(tr("使えるか確かめられませんでした。決めるときにもう一度確かめます").into(), false, false, true),
    }
}

/// 書き手のページの URL (`https://idollivedb.fugaapp.site/notes/@xxx/`)。入力中の見本にも使う。
pub fn page_url(handle: &str) -> String {
    format!("{WEB_ORIGIN}/notes/@{handle}/")
}

fn parse_iso_epoch(iso: &str) -> Option<i64> {
    DateTime::parse_from_rfc3339(iso).ok().map(|d| d.timestamp())
}

/// JST の「12月31日(木) 21:05」。今年でなければ年を付ける。
fn jst_moment_label(epoch: i64, now_epoch_seconds: i64) -> String {
    let Some(utc) = DateTime::from_timestamp(epoch, 0) else { return String::new() };
    let t = utc.with_timezone(&jst());
    let ymd = format!("{:04}-{:02}-{:02}", t.year(), t.month(), t.day());
    let day = date_display::label_ja(&ymd, &jst_today(now_epoch_seconds));
    format!("{day} {:02}:{:02}", t.hour(), t.minute())
}

/// 設定の「@ID を変える」の下に出す 1 行。`changeable_at` はサーバの ISO 8601 (null = 今変えられる)。
pub fn change_note(changeable_at: Option<&str>, now_epoch_seconds: i64) -> HandleChangeNote {
    match changeable_at.and_then(parse_iso_epoch).filter(|t| *t > now_epoch_seconds) {
        Some(t) => HandleChangeNote {
            can_change_now: false,
            text: trf("次に変えられるのは {date} から", &[("date", &jst_moment_label(t, now_epoch_seconds))]),
        },
        None => HandleChangeNote {
            can_change_now: true,
            text: trf("変えると、次に変えられるのは {days} 日後です", &[("days", &HANDLE_COOLDOWN_DAYS)]),
        },
    }
}

/// 変える画面の補足 (前の @ID がどうなるか)。
pub fn change_caution() -> String {
    trf("前の ID のページは {days} 日のあいだ新しい ID のページへつながり、そのあいだは誰も使えません。変えたあと {days} 日は、次の変更ができません。", &[("days", &HANDLE_COOLDOWN_DAYS)])
}

/// `PUT /users/me/handle` が失敗したときの 1 行。
/// `status` は HTTP の状態、`reason` は本文の `reason`、`changeable_at` は 429 の本文の `changeableAt`。
pub fn save_error(status: u16, reason: Option<&str>, changeable_at: Option<&str>, now_epoch_seconds: i64) -> String {
    match status {
        409 => tr("ほかの人が先に使いました。別の ID にしてください").into(),
        400 if reason == Some("reserved") => tr("この ID は使えません").into(),
        400 => tr("英小文字・数字・_ の 3〜20 字にしてください").into(),
        429 => match changeable_at.and_then(parse_iso_epoch) {
            Some(t) => trf("次に変えられるのは {date} からです", &[("date", &jst_moment_label(t, now_epoch_seconds))]),
            None => tr("少し時間をおいてから、もう一度お試しください").into(),
        },
        401 => tr("ログインし直してください").into(),
        403 => tr("この操作はできません").into(),
        _ => tr("保存できませんでした。通信の状態を確かめて、もう一度お試しください").into(),
    }
}

/// ログイン直後に @ID を決める画面を出すか (サーバが返した @ID が空)。
pub fn needs_setup(handle: Option<&str>) -> bool {
    handle.is_none_or(str::is_empty)
}

#[cfg(test)]
mod tests {
    use super::*;

    const NOW: i64 = 1_796_000_000; // 2026-11-30 頃 (UTC)

    #[test]
    fn clamp_folds_case_width_and_drops_others() {
        assert_eq!(clamp_input("  @Haruka_Amami "), "haruka_amami");
        assert_eq!(clamp_input("ｈａｒｕｋａ＿７６５"), "haruka_765");
        assert_eq!(clamp_input("春香haruka!-."), "haruka");
        assert_eq!(clamp_input("＠abc"), "abc");
        assert_eq!(clamp_input(&"a".repeat(30)).len(), 20);
    }

    #[test]
    fn local_check_matches_server_shape_rules() {
        assert_eq!(local_check(""), Some(HandleCheck::Empty));
        assert_eq!(local_check("ab"), Some(HandleCheck::TooShort));
        assert_eq!(local_check("765"), Some(HandleCheck::Shape));
        assert_eq!(local_check("___"), Some(HandleCheck::Shape));
        assert_eq!(local_check("_abc"), Some(HandleCheck::Shape));
        assert_eq!(local_check("abc_"), Some(HandleCheck::Shape));
        assert_eq!(local_check("p_765"), None);
        assert_eq!(local_check("a_b"), None);
    }

    #[test]
    fn server_answer_maps_to_check() {
        assert_eq!(check_from_server("abc", Some("abc"), true, None), HandleCheck::Current);
        assert_eq!(check_from_server("abc", None, true, None), HandleCheck::Available);
        assert_eq!(check_from_server("abc", None, false, Some("taken")), HandleCheck::Taken);
        assert_eq!(check_from_server("admin1", None, false, Some("reserved")), HandleCheck::Reserved);
        assert_eq!(check_from_server("abc", None, false, None), HandleCheck::Unknown);
    }

    #[test]
    fn only_available_and_unknown_can_submit() {
        for c in [HandleCheck::Empty, HandleCheck::TooShort, HandleCheck::Shape, HandleCheck::Checking,
                  HandleCheck::Reserved, HandleCheck::Taken, HandleCheck::Current] {
            assert!(!check_note(c, "ab").can_submit, "{c:?}");
        }
        assert!(check_note(HandleCheck::Available, "abc").can_submit);
        assert!(check_note(HandleCheck::Unknown, "abc").can_submit);
        assert_eq!(check_note(HandleCheck::TooShort, "a").text, "あと 2 字");
    }

    #[test]
    fn change_note_shows_jst_moment_or_free() {
        assert!(change_note(None, NOW).can_change_now);
        // 過去の日時は今変えられる
        assert!(change_note(Some("2020-01-01T00:00:00.000Z"), NOW).can_change_now);
        // 2026-12-31T12:05:00Z = JST 2026-12-31 21:05 (木)
        let n = change_note(Some("2026-12-31T12:05:00.000Z"), NOW);
        assert!(!n.can_change_now);
        assert_eq!(n.text, "次に変えられるのは 12月31日(木) 21:05 から");
        // 年をまたげば年を付ける (JST で 2027-01-01 08:00)
        let n = change_note(Some("2026-12-31T23:00:00Z"), NOW);
        assert_eq!(n.text, "次に変えられるのは 2027年1月1日(金) 08:00 から");
    }

    #[test]
    fn save_error_by_status() {
        assert!(save_error(409, Some("taken"), None, NOW).contains("先に使いました"));
        assert_eq!(save_error(400, Some("reserved"), None, NOW), "この ID は使えません");
        assert!(save_error(429, None, Some("2026-12-31T12:05:00.000Z"), NOW).contains("12月31日(木) 21:05"));
    }

    #[test]
    fn page_url_and_needs_setup() {
        assert_eq!(page_url("abc"), "https://idollivedb.fugaapp.site/notes/@abc/");
        assert!(needs_setup(None));
        assert!(needs_setup(Some("")));
        assert!(!needs_setup(Some("abc")));
    }
}
