//! 表示言語の設定 (FFI 面)。

use crate::domain::display_language::{self, DisplayLanguage};

/// コアが作る文言の言語。アプリの起動時 (どの画面を出すより前) に 1 回呼ぶ。
#[uniffi::export]
pub fn set_display_language(tag: String) {
    display_language::set_current(DisplayLanguage::from_tag(&tag));
}

/// 日付の文言の `{month}` に入れる月。英語は `Dec`、ほかの言語は数のまま `12`。
#[uniffi::export]
pub fn month_label(month: i32) -> String {
    display_language::month_label(month)
}
