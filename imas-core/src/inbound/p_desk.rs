//! Pデスクの FFI 面。規則は domain::p_desk (材料の API は imas-live-api routes/desk.ts)。

use super::snapshot_store::{SnapshotError, SnapshotStore};
use crate::domain::p_desk::{self, PDesk, PDeskFilterOption, PDeskRequest};

#[uniffi::export]
impl SnapshotStore {
    /// Pデスクの中身 (日ごとの見出しで新しい順。端末のマスタで曲・公演・担当を引く)。
    pub fn p_desk(&self, request: PDeskRequest) -> Result<PDesk, SnapshotError> {
        let snap = self.current()?;
        Ok(p_desk::build_p_desk(&*snap, &request))
    }
}

/// 最初に読む日数 (`GET /desk?days=`)。
#[uniffi::export]
pub fn p_desk_first_days() -> u32 {
    p_desk::P_DESK_FIRST_DAYS
}

/// 種類の切り替え (すべて・ニュース・予定・ノート・アプリ)。読み込みの前に出す用。
#[uniffi::export]
pub fn p_desk_filter_options() -> Vec<PDeskFilterOption> {
    p_desk::filter_options()
}
