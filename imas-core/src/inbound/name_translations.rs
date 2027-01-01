//! 名前の訳と原文 (FFI 面)。規則は [`crate::domain::name_translations`]。

use crate::domain::name_translations::{self, NameKind, NameParts};
use crate::inbound::snapshot_store::{SnapshotError, SnapshotStore};

/// DB から直に読んだ名前を、表示言語の表記にする。並びは `names` と同じ。
#[uniffi::export]
pub fn display_names(kind: NameKind, names: Vec<String>) -> Vec<String> {
    names.iter().map(|n| name_translations::display_name(kind, n)).collect()
}

/// DB から直に読んだ歌唱者の表記 (`songs.singer_label`) を、表示言語の表記にする。
#[uniffi::export]
pub fn display_singer_labels(labels: Vec<String>) -> Vec<String> {
    labels.iter().map(|l| name_translations::display_singers(l)).collect()
}

/// DB から直に読んだアイドルの名前。日本語で出すときや訳の無い名前は `None`。
#[uniffi::export]
pub fn idol_name_parts(names: Vec<String>) -> Vec<Option<NameParts>> {
    names.iter().map(|n| name_translations::idol_name_parts(n)).collect()
}

/// 名前を直す画面のための原文 (DB の表記)。置き換えていなければ `None`。
#[uniffi::export]
impl SnapshotStore {
    pub fn original_name(&self, kind: NameKind, id: String) -> Result<Option<String>, SnapshotError> {
        Ok(self.current()?.original_names.get(kind, &id).map(str::to_string))
    }

    /// 曲の `unit_name` の原文。
    pub fn original_song_unit_name(&self, song_id: String) -> Result<Option<String>, SnapshotError> {
        Ok(self.current()?.original_names.song_unit(&song_id).map(str::to_string))
    }

    /// 曲の `singer_label` の原文。
    pub fn original_song_singer_label(&self, song_id: String) -> Result<Option<String>, SnapshotError> {
        Ok(self.current()?.original_names.song_singers(&song_id).map(str::to_string))
    }

    /// セトリの行の `unit_name` の原文。
    pub fn original_setlist_unit_name(&self, item_id: String) -> Result<Option<String>, SnapshotError> {
        Ok(self.current()?.original_names.item_unit(&item_id).map(str::to_string))
    }

    /// 公演の会場欄の原文。
    pub fn original_show_venue(&self, show_id: String) -> Result<Option<String>, SnapshotError> {
        Ok(self.current()?.original_names.show_venue(&show_id).map(str::to_string))
    }
}
