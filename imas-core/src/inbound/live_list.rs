//! ライブの一覧 (本日開催 / 今後の予定 / 開催済み)
//! と、曲の披露履歴・アイドルの出演のライブの並びの FFI 面。規則は [`crate::domain::live_list`]・
//! [`crate::domain::today_live_board`]・[`crate::domain::song_live_board`]・[`crate::domain::idol_live_board`]。

use super::snapshot_store::{SnapshotError, SnapshotStore};
use crate::domain::date_display::{self, RowDate};
use crate::domain::idol_live_board::{self, IdolLiveBoard};
use crate::domain::live_list::{self as domain, LiveMarks, LiveTab};
use crate::domain::song_live_board::{self, SongLiveBoard};
use crate::domain::today_live_board::{self, LiveListQuery, LiveLists};

#[uniffi::export]
impl SnapshotStore {
    /// 3 つのタブの中身を 1 回で組む。`now_epoch_seconds` は本当の「今」(朝 5 時の切り替えはコアが見る)。
    pub fn live_lists(&self, query: LiveListQuery, now_epoch_seconds: i64) -> Result<LiveLists, SnapshotError> {
        let snap = self.current()?;
        Ok(today_live_board::live_lists(&snap, &query, now_epoch_seconds))
    }

    /// 曲の「披露履歴」のライブの並び (元の歌唱者が全員出るこれからの公演と、披露した公演)。
    pub fn song_live_board(
        &self,
        song_id: String,
        marks: LiveMarks,
        now_epoch_seconds: i64,
    ) -> Result<SongLiveBoard, SnapshotError> {
        let snap = self.current()?;
        Ok(song_live_board::song_live_board(&snap, &song_id, &marks, now_epoch_seconds))
    }

    /// アイドルの「ライブ」タブの並び (次の出演・そのあとの出演・出演したライブ)。
    pub fn idol_live_board(
        &self,
        idol_id: String,
        marks: LiveMarks,
        now_epoch_seconds: i64,
    ) -> Result<IdolLiveBoard, SnapshotError> {
        let snap = self.current()?;
        Ok(idol_live_board::idol_live_board(&snap, &idol_id, &marks, now_epoch_seconds))
    }
}

/// ライブの一覧の「今日」(日本時間の朝 5 時で切り替わる日)。
#[uniffi::export]
pub fn live_day_key(now_epoch_seconds: i64) -> String {
    crate::domain::jst_day::live_day_key(now_epoch_seconds)
}

/// ライブの行の日付欄 (`12/26` / `〜27`)。
#[uniffi::export]
pub fn row_date(first: Option<String>, last: Option<String>) -> RowDate {
    date_display::row_date(first.as_deref(), last.as_deref())
}

/// 検索の語を持って来たとき、最初に開くタブ。
#[uniffi::export]
pub fn landing_live_tab(today: u32, upcoming: u32, past: u32) -> LiveTab {
    domain::landing_tab(today, upcoming, past)
}
