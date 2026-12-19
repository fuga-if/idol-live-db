//! 視聴済み・円盤の所有の FFI 面。規則は [`crate::domain::viewing_marks`]。

use super::snapshot_store::{SnapshotError, SnapshotStore};
use crate::domain::event_list_queries as queries;
use crate::domain::viewing_marks as domain;
use crate::domain::event_list_queries::EventWithDateRecord;

/// 視聴済みの `user_marks` の kind。
#[uniffi::export]
pub fn watched_mark_kind() -> String {
    domain::WATCHED_KIND.into()
}

/// 視聴済みを付ける entity_type (公演)。
#[uniffi::export]
pub fn watched_mark_entity_type() -> String {
    domain::WATCHED_ENTITY_TYPE.into()
}

/// 円盤の所有の kind。
#[uniffi::export]
pub fn disc_owned_mark_kind() -> String {
    domain::DISC_OWNED_KIND.into()
}

/// 円盤の所有を付ける entity_type (ライブ)。
#[uniffi::export]
pub fn disc_owned_mark_entity_type() -> String {
    domain::DISC_OWNED_ENTITY_TYPE.into()
}

/// 視聴済み・円盤の印を出すか (どれか 1 公演でも今日以前・日付不明なら出す)。
#[uniffi::export]
pub fn viewing_marks_offered(show_dates: Vec<String>, today: String) -> bool {
    domain::viewing_marks_offered(&show_dates, &today)
}

#[uniffi::export]
impl SnapshotStore {
    /// 印の付いたライブの一覧 (公演日の新しい順)。視聴済み (公演の印) と円盤 (ライブの印) の一覧に使う。
    /// 並べ方・公演の印からライブへの展開は参加ライブの一覧と同じ。
    pub fn marked_events_with_date(
        &self,
        event_ids: Vec<String>,
        show_ids: Vec<String>,
    ) -> Result<Vec<EventWithDateRecord>, SnapshotError> {
        let snap = self.current()?;
        Ok(queries::attended_events_with_date(&snap, &event_ids, &show_ids))
    }
}
