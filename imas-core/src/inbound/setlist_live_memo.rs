//! ライブ中のセトリのメモ (FFI 面)。規則は [`crate::domain::setlist_live_memo`]。

use super::snapshot_store::{SnapshotError, SnapshotStore};
use crate::domain::setlist_live_memo::{
    self as memo, LiveMemoCandidates, LiveMemoDraftRow, LiveMemoEntry, LiveMemoRow, LiveMemoSong, LiveMemoTexts, LiveMemoUnit,
};
use crate::domain::show_page::ShowPageTabItem;

/// 画面の文言。
#[uniffi::export]
pub fn live_memo_texts() -> LiveMemoTexts {
    memo::live_memo_texts()
}

/// メモの入口を出すか (運営・セトリ無し・公演の日を迎えた)。
#[uniffi::export]
pub fn live_memo_available(show_date: String, today: String, has_setlist: bool, is_admin: bool) -> bool {
    memo::live_memo_available(&show_date, &today, has_setlist, is_admin)
}

/// 公演の画面のタブ。メモを書けるときは当日でもセットリストのタブを出す。
#[uniffi::export]
pub fn live_memo_show_tabs(is_upcoming: bool, has_setlist: bool, memo_available: bool) -> Vec<ShowPageTabItem> {
    memo::live_memo_show_tabs(is_upcoming, has_setlist, memo_available)
}

#[uniffi::export]
impl SnapshotStore {
    /// メモの行 (曲順と区切りの言葉、決めた歌った人と補足の 1 行)。
    pub fn live_memo_rows(&self, show_id: String, entries: Vec<LiveMemoEntry>) -> Result<Vec<LiveMemoRow>, SnapshotError> {
        let snap = self.current()?;
        Ok(memo::live_memo_rows(&snap, &show_id, &entries))
    }

    /// 歌った人をまとめて選ぶユニット (出演しているユニットが先)。
    pub fn live_memo_units(&self, show_id: String) -> Result<Vec<LiveMemoUnit>, SnapshotError> {
        let snap = self.current()?;
        Ok(memo::live_memo_units(&snap, &show_id))
    }

    /// 次に歌いそうな曲 (前の公演で同じころに歌った曲。メモ済みは除く)。
    pub fn live_memo_candidates(
        &self,
        show_id: String,
        entries: Vec<LiveMemoEntry>,
    ) -> Result<LiveMemoCandidates, SnapshotError> {
        let snap = self.current()?;
        Ok(memo::live_memo_candidates(
            &snap,
            &show_id,
            &entries,
            memo::LIVE_MEMO_CANDIDATE_COUNT,
        ))
    }

    /// 探す対象の曲 (公演のブランドの曲、よく歌われる順)。照合は `TextSearchCatalog` に曲名とよみを渡す。
    pub fn live_memo_song_pool(&self, show_id: String) -> Result<Vec<LiveMemoSong>, SnapshotError> {
        let snap = self.current()?;
        Ok(memo::live_memo_song_pool(&snap, &show_id))
    }

    /// 反映する前の確認の下書き (区切り・section・歌った人の初期値)。
    pub fn live_memo_draft(
        &self,
        show_id: String,
        entries: Vec<LiveMemoEntry>,
    ) -> Result<Vec<LiveMemoDraftRow>, SnapshotError> {
        let snap = self.current()?;
        Ok(memo::live_memo_draft(&snap, &show_id, &entries))
    }

    /// 確認の行の「歌った人」の 1 行 (`全員（13人）` / 名前)。誰もいなければ空文字。
    pub fn live_memo_singers_line(&self, show_id: String, idol_ids: Vec<String>) -> Result<String, SnapshotError> {
        let snap = self.current()?;
        Ok(memo::live_memo_singers_line(&snap, &show_id, &idol_ids))
    }
}
