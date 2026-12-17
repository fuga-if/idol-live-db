//! 自分の記録をアカウントで同期する FFI 面。規則は domain::mark_sync。
//! 通信 (POST /me/marks/sync) と DB への書き込み、送った印・読んだ位置の保存は各 OS に残る。
//!
//! 1 回の同期:
//! 1. `mark_sync_rows_to_push(端末の全行, 印)` → 送る行
//! 2. `mark_sync_request_json(送る行, 前回の cursor, None)` を POST
//! 3. `mark_sync_parse_response` → `mark_sync_rows_to_apply(端末の全行, 受けた行)` の行だけ書く
//! 4. `next` があれば同じ since と page=next で 2 へ。無ければ cursor と印を保存

use crate::domain::backup_summary::BackupUserMarkRecord;
use crate::domain::mark_sync as domain;

#[uniffi::export]
pub fn mark_sync_rows_to_push(rows: Vec<BackupUserMarkRecord>, watermark: Option<String>) -> domain::MarkPushPlan {
    domain::rows_to_push(&rows, watermark.as_deref(), chrono::Utc::now().timestamp_millis())
}

#[uniffi::export]
pub fn mark_sync_rows_to_apply(local: Vec<BackupUserMarkRecord>, remote: Vec<BackupUserMarkRecord>) -> Vec<u32> {
    domain::rows_to_apply(&local, &remote)
}

#[uniffi::export]
pub fn mark_sync_request_json(changes: Vec<BackupUserMarkRecord>, since: Option<i64>, page: Option<String>) -> String {
    domain::request_json(&changes, since, page.as_deref())
}

#[uniffi::export]
pub fn mark_sync_parse_response(json: String) -> Option<domain::MarkSyncResponse> {
    domain::parse_response(&json)
}

/// 送るときの時刻の形 (ミリ秒 3 桁の UTC)。端末で付けた時刻をそのまま Web に出すとき等。
#[uniffi::export]
pub fn mark_sync_wire_time(updated_at: String) -> String {
    domain::wire_time(&updated_at)
}

/// 画面で記録を付け外ししたときの updated_at (今。ただし前の値より必ず後、ミリ秒 3 桁の UTC)。
#[uniffi::export]
pub fn mark_sync_stamp(previous: Option<String>) -> String {
    domain::stamp(previous.as_deref(), chrono::Utc::now().timestamp_millis())
}

/// Android の user_marks.kind (`pick`・`memo`) → 送るときの kind (iOS 表記)。規則は backup_summary と同じ。
#[uniffi::export]
pub fn mark_sync_kind_to_canonical(android_kind: String) -> String {
    crate::domain::backup_summary::backup_kind_to_canonical(&android_kind)
}

/// 受けた kind (iOS 表記) → Android の user_marks.kind。
#[uniffi::export]
pub fn mark_sync_kind_to_android(canonical_kind: String) -> String {
    crate::domain::backup_summary::backup_kind_to_android(&canonical_kind)
}
