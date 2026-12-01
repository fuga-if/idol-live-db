//! お題のカテゴリの FFI 面。規則は domain::poll_category。

use crate::domain::poll_category::{self, PollCategoryOption};
use crate::domain::poll_result_card::PollCardTarget;

/// その種類のお題で選べるカテゴリ (作る画面・一覧の絞り込みの並び)。
#[uniffi::export]
pub fn poll_category_options(target: PollCardTarget) -> Vec<PollCategoryOption> {
    poll_category::poll_category_options(target)
}

/// API の category からカテゴリ。種類に合わない・知らない・無い値は None (未分類)。
#[uniffi::export]
pub fn poll_category(target: PollCardTarget, wire: Option<String>) -> Option<PollCategoryOption> {
    poll_category::poll_category(target, wire.as_deref())
}

/// 一覧の行の印字にカテゴリの名前を添える (「SONG · 季節・時間」)。
#[uniffi::export]
pub fn poll_row_imprint_with_category(row_imprint: String, target: PollCardTarget, wire: Option<String>) -> String {
    poll_category::poll_row_imprint_with_category(&row_imprint, target, wire.as_deref())
}
