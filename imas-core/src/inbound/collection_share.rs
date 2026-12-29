//! 回収率と未回収の一覧のシェアの FFI 面。規則は [`crate::domain::collection_share`]。
//! 文字の幅の測定・描画・通信は各 OS に残る。

use crate::domain::backup_summary::BackupUserMarkRecord;
use super::snapshot_store::{SnapshotError, SnapshotStore};
use crate::domain::collection_dashboard::{uncollected_songs, CollectionScope};
use crate::domain::collection_share as domain;

/// 一覧の曲名の幅を測る文字の大きさ (大きい方・小さい方の順)。
#[uniffi::export]
pub fn collection_share_fonts() -> Vec<domain::CollectionShareFont> {
    domain::share_fonts()
}

/// 一覧の画像の割り付け。引数は `collection_share_fonts` の順の大きさで測った幅。
#[uniffi::export]
pub fn collection_share_layout(normal: Vec<f64>, tight: Vec<f64>) -> domain::CollectionShareLayout {
    domain::share_layout(&normal, &tight)
}

#[uniffi::export]
impl SnapshotStore {
    /// リンクを作る要求 (`POST /me/collection-shares`) の本体。引数は `uncollected_songs` と同じ集合と範囲。
    pub fn collection_share_create_json(
        &self,
        collected_song_ids: Vec<String>,
        scope: CollectionScope,
        show_name: bool,
    ) -> Result<String, SnapshotError> {
        let snap = self.current()?;
        let list = uncollected_songs(&snap, &collected_song_ids, &scope);
        Ok(domain::share_create_json(&scope, &list, show_name))
    }
}

#[uniffi::export]
pub fn collection_share_parse_link(json: String) -> Option<domain::CollectionShareLink> {
    domain::parse_share_link(&json)
}

#[uniffi::export]
pub fn collection_share_parse_links(json: String) -> Option<Vec<domain::CollectionShareLink>> {
    domain::parse_share_links(&json)
}

/// 「配信参加も回収に含める」を記録の行に写したもの (時刻は前の行より必ず後)。
#[uniffi::export]
pub fn collection_include_stream_mark(on: bool, previous_updated_at: Option<String>) -> BackupUserMarkRecord {
    BackupUserMarkRecord {
        entity_type: domain::SETTING_ENTITY_TYPE.into(),
        entity_id: domain::SETTING_ENTITY_ID.into(),
        kind: domain::SETTING_INCLUDE_STREAM_KIND.into(),
        bool_value: on,
        text_value: None,
        updated_at: super::mark_sync::mark_sync_stamp(previous_updated_at),
    }
}
