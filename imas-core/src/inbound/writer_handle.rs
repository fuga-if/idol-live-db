//! 書き手の @ID の FFI 面。規則は [`crate::domain::writer_handle`]。

use crate::domain::writer_handle::{self as domain, HandleChangeNote, HandleCheck, HandleCheckNote};

/// 打った文字を @ID の形にそろえる (小文字・半角・使えない文字を捨てる・20 字まで)。入力が変わるたびに通す。
#[uniffi::export]
pub fn writer_handle_clamp_input(raw: String) -> String {
    domain::clamp_input(&raw)
}

/// サーバに聞かずに分かる状態 (空・短い・形)。サーバに聞くべき形なら None。
#[uniffi::export]
pub fn writer_handle_local_check(handle: String) -> Option<HandleCheck> {
    domain::local_check(&handle)
}

/// `GET /handles/:handle` の答えを状態にする。`current` は今の自分の @ID。
#[uniffi::export]
pub fn writer_handle_check_from_server(
    handle: String,
    current: Option<String>,
    available: bool,
    reason: Option<String>,
) -> HandleCheck {
    domain::check_from_server(&handle, current.as_deref(), available, reason.as_deref())
}

/// 入力欄の下に出す 1 行と、確定ボタンを押せるか。
#[uniffi::export]
pub fn writer_handle_check_note(check: HandleCheck, handle: String) -> HandleCheckNote {
    domain::check_note(check, &handle)
}

/// 書き手のページの URL。
#[uniffi::export]
pub fn writer_handle_page_url(handle: String) -> String {
    domain::page_url(&handle)
}

/// 「次に変えられるのは…」の 1 行。`changeable_at` はサーバの ISO 8601 (null = 今変えられる)。
#[uniffi::export]
pub fn writer_handle_change_note(changeable_at: Option<String>, now_epoch_seconds: i64) -> HandleChangeNote {
    domain::change_note(changeable_at.as_deref(), now_epoch_seconds)
}

/// 変える画面の補足 (前の @ID がどうなるか・次の変更まで)。
#[uniffi::export]
pub fn writer_handle_change_caution() -> String {
    domain::change_caution()
}

/// `PUT /users/me/handle` が失敗したときの 1 行。
#[uniffi::export]
pub fn writer_handle_save_error(
    status: u16,
    reason: Option<String>,
    changeable_at: Option<String>,
    now_epoch_seconds: i64,
) -> String {
    domain::save_error(status, reason.as_deref(), changeable_at.as_deref(), now_epoch_seconds)
}

/// ログイン直後に @ID を決める画面を出すか。
#[uniffi::export]
pub fn writer_handle_needs_setup(handle: Option<String>) -> bool {
    domain::needs_setup(handle.as_deref())
}
