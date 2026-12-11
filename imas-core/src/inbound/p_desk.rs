//! Pデスクの FFI 面。規則は domain::p_desk (材料の API は imas-live-api routes/desk.ts)。

use super::snapshot_store::{SnapshotError, SnapshotStore};
use crate::domain::p_desk::{self, PDesk, PDeskBrandOption, PDeskFilterOption, PDeskRequest};

#[uniffi::export]
impl SnapshotStore {
    /// Pデスクの中身 (日ごとの見出しで新しい順。端末のマスタで曲・公演・担当を引く)。
    pub fn p_desk(&self, request: PDeskRequest) -> Result<PDesk, SnapshotError> {
        let snap = self.current()?;
        Ok(p_desk::build_p_desk(&*snap, &request))
    }

    /// ブランドの絞り込みに並べるブランド。
    pub fn p_desk_brand_options(&self) -> Result<Vec<PDeskBrandOption>, SnapshotError> {
        let snap = self.current()?;
        Ok(p_desk::brand_options(&snap))
    }
}

/// 絞り込みの既定 (設定の担当ブランド。決めていなければ空 = すべて)。
#[uniffi::export]
pub fn p_desk_default_brand_ids(brand_roles_json: String, options: Vec<PDeskBrandOption>) -> Vec<String> {
    p_desk::default_brand_ids(&brand_roles_json, &options)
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

/// 画面にこれだけ見えていたら既読にする (秒)。
#[uniffi::export]
pub fn p_desk_read_after_seconds() -> f64 {
    p_desk::P_DESK_READ_AFTER_SECONDS
}

/// 既読の id に足す (重複は足さない・上限を超えたら古いものから落とす。API と同じ合わせ方)。
#[uniffi::export]
pub fn p_desk_merge_read_ids(read_ids: Vec<String>, add: Vec<String>) -> Vec<String> {
    p_desk::merge_read_ids(read_ids, &add)
}

/// 初めて開いたときの「すべて既読」の時刻 (今日 JST の 0 時、epoch ミリ秒)。今日の分だけを未読にする。
#[uniffi::export]
pub fn p_desk_first_read_before_ms(now_epoch_seconds: i64) -> i64 {
    p_desk::first_read_before_ms(now_epoch_seconds)
}
