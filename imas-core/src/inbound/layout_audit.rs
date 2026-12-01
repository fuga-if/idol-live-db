//! 画面の崩れの検知の FFI 面。規則は domain::layout_audit。

use crate::domain::layout_audit::{LayoutAuditInput, LayoutViolation};

/// 部品が報告した面の位置から、崩れ (くっつき・重なり・はみ出し・格子の取り残しと段のずれ) を返す。
#[uniffi::export]
pub fn audit_layout(input: LayoutAuditInput) -> Vec<LayoutViolation> {
    crate::domain::layout_audit::audit_layout(&input)
}
