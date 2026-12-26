//! 折ったサイリウムの本数の FFI 面。規則は [`crate::domain::glowsticks`]。
//!
//! `user_marks` の glowsticks 行の `text_value` の読み書きはここを通す
//! (区切り・並び・上限を各 OS に書かない)。集計は記録ぜんぶを 1 回で渡す。

use super::snapshot_store::{SnapshotError, SnapshotStore};
use crate::domain::glowsticks::{self as domain, GlowstickCount, GlowstickKind, GlowstickMark, GlowstickShowSummary, GlowstickStats};

/// 種類の一覧 (画面に並べる順)。
#[uniffi::export]
pub fn glowstick_kinds() -> Vec<GlowstickKind> {
    domain::glowstick_kinds()
}

/// 行を引いてひと手間で足す色のキー。
#[uniffi::export]
pub fn glowstick_quick_kind() -> String {
    domain::GLOWSTICK_QUICK_KIND.into()
}

/// 1 色・1 行の上限。
#[uniffi::export]
pub fn glowstick_max_per_kind() -> u32 {
    domain::GLOWSTICK_MAX_PER_KIND
}

/// `user_marks` の (entity_type, kind)。
#[uniffi::export]
pub fn glowstick_mark_entity_type() -> String {
    domain::GLOWSTICK_ENTITY_TYPE.into()
}

#[uniffi::export]
pub fn glowstick_mark_kind() -> String {
    domain::GLOWSTICK_MARK_KIND.into()
}

/// 見出しの語 (「折ったサイリウム」)。
#[uniffi::export]
pub fn glowstick_heading() -> String {
    crate::domain::display_language::tr(domain::GLOWSTICK_HEADING).into()
}

/// `text_value` → 色ごとの本数 (定義の順・0 本は含めない)。
#[uniffi::export]
pub fn glowstick_counts(text_value: Option<String>) -> Vec<GlowstickCount> {
    domain::glowstick_counts(text_value.as_deref())
}

/// 1 色を `delta` 本動かしたあとの `text_value`。`None` ならマークごと外す。
#[uniffi::export]
pub fn glowstick_add(current: Option<String>, kind: String, delta: i32) -> Option<String> {
    domain::glowstick_add(current.as_deref(), &kind, delta)
}

/// 1 色を `count` 本にしたあとの `text_value`。`None` ならマークごと外す。
#[uniffi::export]
pub fn glowstick_set(current: Option<String>, kind: String, count: u32) -> Option<String> {
    domain::glowstick_set(current.as_deref(), &kind, count)
}

/// 「UO 2・UW 1」。
#[uniffi::export]
pub fn glowstick_label(counts: Vec<GlowstickCount>) -> String {
    domain::glowstick_label(&counts)
}

/// 読み上げの文。
#[uniffi::export]
pub fn glowstick_accessibility_label(counts: Vec<GlowstickCount>) -> String {
    domain::glowstick_accessibility_label(&counts)
}

#[uniffi::export]
impl SnapshotStore {
    /// その公演で折った本数 (公演の頭)。記録が無ければ `None`。
    pub fn glowstick_show_summary(
        &self,
        show_id: String,
        marks: Vec<GlowstickMark>,
    ) -> Result<Option<GlowstickShowSummary>, SnapshotError> {
        let snap = self.current()?;
        Ok(domain::glowstick_show_summary(&snap, &show_id, &marks))
    }

    /// これまでに折った本数の統計。記録が無ければ `None`。
    pub fn glowstick_stats(&self, marks: Vec<GlowstickMark>, top_limit: u32) -> Result<Option<GlowstickStats>, SnapshotError> {
        let snap = self.current()?;
        Ok(domain::glowstick_stats(&snap, &marks, top_limit))
    }
}
