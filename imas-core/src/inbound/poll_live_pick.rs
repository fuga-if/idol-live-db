//! 披露のお題をライブから選ぶ FFI 面。規則は domain::poll_live_pick。

use super::snapshot_store::{SnapshotError, SnapshotStore};
use crate::domain::poll_live_pick::{self as pick, PollCandidateToggle, PollLive, PollLiveSong};

/// 指定候補の披露のお題を、公演ごとにまとめて見せるか。
#[uniffi::export]
pub fn poll_groups_by_show(entity_ids: Vec<String>) -> bool {
    pick::poll_groups_by_show(&entity_ids)
}

/// 指定候補で、ライブ・公演・曲を 1 回押したあとの候補。
#[uniffi::export]
pub fn poll_toggle_candidates(selected: Vec<String>, group: Vec<String>) -> PollCandidateToggle {
    pick::poll_toggle_candidates(&selected, &group)
}

/// 指定候補の上限 (サーバと同じ)。
#[uniffi::export]
pub fn poll_manual_max() -> u32 {
    crate::domain::poll_v2::POLL_MANUAL_MAX
}

#[uniffi::export]
impl SnapshotStore {
    /// 披露のお題で選べるライブ (新しい順)。`brand_ids` は曲のブランドの限定。
    pub fn poll_lives(&self, brand_ids: Option<Vec<String>>) -> Result<Vec<PollLive>, SnapshotError> {
        let snap = self.current()?;
        Ok(pick::poll_lives(&snap, brand_ids.as_deref()))
    }

    /// 指定候補の id を、ライブ → 公演にまとめる。
    pub fn poll_candidate_lives(&self, entity_ids: Vec<String>) -> Result<Vec<PollLive>, SnapshotError> {
        let snap = self.current()?;
        Ok(pick::poll_candidate_lives(&snap, &entity_ids))
    }

    /// 候補の曲の行 (セトリの順)。
    pub fn poll_live_songs(&self, entity_ids: Vec<String>) -> Result<Vec<PollLiveSong>, SnapshotError> {
        let snap = self.current()?;
        Ok(pick::poll_live_songs(&snap, &entity_ids))
    }
}
