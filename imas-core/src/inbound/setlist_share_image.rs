//! セトリの共有画像 (FFI 面)。組み立ては [`crate::domain::setlist_share_image`]。

use super::snapshot_store::{SnapshotError, SnapshotStore};
use crate::domain::event_detail_queries::PerformerNameMode;
use crate::domain::setlist_share_image::{setlist_share_image, SetlistShareImageRecord};

#[uniffi::export]
impl SnapshotStore {
    /// 公演のセトリを画像にする中身 (横長 2 段組のセトリと、歌唱メンバー表)。
    /// 未知の show_id は `None`。
    ///
    /// 名義・全員・オリメン・何回目・いつぶり・歌唱者の色 (ユニットの持ち歌ならユニットでの色) と、
    /// 白地・黒地で読める文字色まで、ここで決まる。画面は並べて描くだけにする。
    /// `venue` は画面が解決した会場名 (当時名)。`None` なら公演の会場文字列。
    pub fn show_setlist_share_image(
        &self,
        show_id: String,
        mode: PerformerNameMode,
        venue: Option<String>,
    ) -> Result<Option<SetlistShareImageRecord>, SnapshotError> {
        let snap = self.current()?;
        Ok(setlist_share_image(&snap, &show_id, mode, venue.as_deref()))
    }
}
