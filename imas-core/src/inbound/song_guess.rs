//! 曲当ての FFI 面。ロジックは domain::song_guess。
//!
//! | 画面の操作 | 呼ぶもの |
//! |---|---|
//! | 出題設定 (ブランドを選ぶ) | [`SnapshotStore::song_guess_pool_estimate`] |
//! | 「スタート」「新しい問題」 | [`SnapshotStore::song_guess_start`] (正解と 0 曲目) |
//! | 回答欄に打つ | [`SnapshotStore::song_guess_candidates`] |
//! | 候補を選ぶ | [`SnapshotStore::song_guess_judge`] |
//! | 真剣モードの時間切れ | [`SnapshotStore::song_guess_timeout_pick`] → `song_guess_judge` |
//! | 終わったか | [`song_guess_is_over`] |
//! | 結果画面 | [`song_guess_result`] / [`song_guess_share_text`] |

use crate::domain::prng::SplitMix64;
use crate::domain::quiz_generation::QuizSessionResult;
use crate::domain::song_guess::{
    self as sg, SongGuessCandidate, SongGuessGame, SongGuessMode, SongGuessPoolEstimate, SongGuessRow,
};
use crate::inbound::snapshot_store::{SnapshotError, SnapshotStore};

#[uniffi::export]
impl SnapshotStore {
    /// 正解に選べる曲数。`brand_ids` 空 = 全ブランド。
    pub fn song_guess_pool_estimate(&self, brand_ids: Vec<String>) -> Result<SongGuessPoolEstimate, SnapshotError> {
        Ok(sg::pool_estimate(&*self.current()?, &brand_ids))
    }

    /// 1 ゲームを始める。候補が足りなければ `None`。
    pub fn song_guess_start(&self, brand_ids: Vec<String>, seed: u64) -> Result<Option<SongGuessGame>, SnapshotError> {
        Ok(sg::start(&*self.current()?, &brand_ids, &mut SplitMix64(seed)))
    }

    /// 回答欄の候補 (もう答えた曲は除く)。
    pub fn song_guess_candidates(
        &self,
        query: String,
        exclude_song_ids: Vec<String>,
    ) -> Result<Vec<SongGuessCandidate>, SnapshotError> {
        Ok(sg::candidates(&*self.current()?, &query, &exclude_song_ids))
    }

    /// 回答した曲の判定。知らない曲なら `None`。
    pub fn song_guess_judge(
        &self,
        answer_song_id: String,
        guess_song_id: String,
    ) -> Result<Option<SongGuessRow>, SnapshotError> {
        Ok(sg::judge(&*self.current()?, &answer_song_id, &guess_song_id))
    }

    /// まだ答えの候補として残っている曲の数 (推理メモの「残り N 曲」)。`guessed_song_ids` は 0 曲目を含む全回答。
    pub fn song_guess_remaining_count(
        &self,
        brand_ids: Vec<String>,
        answer_song_id: String,
        guessed_song_ids: Vec<String>,
    ) -> Result<u32, SnapshotError> {
        Ok(sg::remaining_count(&*self.current()?, &brand_ids, &answer_song_id, &guessed_song_ids))
    }

    /// 時間切れで答えたことにする曲。
    pub fn song_guess_timeout_pick(
        &self,
        answer_song_id: String,
        exclude_song_ids: Vec<String>,
        seed: u64,
    ) -> Result<Option<String>, SnapshotError> {
        Ok(sg::timeout_pick(&*self.current()?, &answer_song_id, &exclude_song_ids, &mut SplitMix64(seed)))
    }
}

/// 答えられる回数 (`None` = 無制限)。
#[uniffi::export]
pub fn song_guess_max_guesses(mode: SongGuessMode) -> Option<u32> {
    mode.max_guesses()
}

/// 1 回の持ち時間 (秒、`None` = 無制限)。
#[uniffi::export]
pub fn song_guess_time_limit_secs(mode: SongGuessMode) -> Option<u32> {
    mode.time_limit_secs()
}

/// 当てた / 回数を使い切ったか。
#[uniffi::export]
pub fn song_guess_is_over(mode: SongGuessMode, solved: bool, guesses_used: u32) -> bool {
    sg::song_guess_is_over(mode, solved, guesses_used)
}

/// 1 ゲームの結果 (`game_progress_apply_result` にそのまま渡せる形)。
#[uniffi::export]
pub fn song_guess_result(solved: bool, guesses_used: u32) -> QuizSessionResult {
    sg::song_guess_result(solved, guesses_used)
}

/// 推理メモ (これまでの回答から分かったこと)。回答を足すたびに呼ぶ。
#[uniffi::export]
pub fn song_guess_notes(rows: Vec<SongGuessRow>) -> Vec<sg::SongGuessNote> {
    sg::song_guess_notes(&rows)
}

/// シェア文 (正解の曲名は入れない)。
#[uniffi::export]
pub fn song_guess_share_text(mode: SongGuessMode, rows: Vec<SongGuessRow>, solved: bool) -> String {
    sg::song_guess_share_text(mode, &rows, solved)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::test_support::bundle_store;

    #[test]
    fn store_plays_a_round() {
        let store = bundle_store();
        assert!(store.song_guess_pool_estimate(vec![]).unwrap().is_sufficient);
        let game = store.song_guess_start(vec![], 1).unwrap().unwrap();
        let row = store.song_guess_judge(game.answer_song_id.clone(), game.answer_song_id.clone()).unwrap().unwrap();
        assert!(row.is_correct);
        assert!(song_guess_is_over(SongGuessMode::Standard, row.is_correct, 1));
    }
}
