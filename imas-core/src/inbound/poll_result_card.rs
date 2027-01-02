//! みんなの投票の結果画像の FFI 面。ロジックは domain::poll_result_card。

use crate::domain::poll_result_card::{
    self, PollResultCard, PollResultCardInput, PollShareCommentInput, PollShareCommentPick, PollShareComments, PollShareSet, PollShareSetInput, PollVoteCard, PollVoteCardInput,
};

/// 結果画像に載せる中身 (見出し・順位・表彰台と下の行)。画像を作る時点で 1 回呼ぶ。
#[uniffi::export]
pub fn poll_result_card(input: PollResultCardInput) -> PollResultCard {
    poll_result_card::poll_result_card(&input)
}

/// 票の多い順の票数から順位を付ける (同票は同順位: 1, 2, 2, 4)。
#[uniffi::export]
pub fn poll_competition_ranks(votes: Vec<u32>) -> Vec<u32> {
    poll_result_card::competition_ranks(&votes)
}

/// 「私の投票」の画像に載せる中身 (見出し・自分の票といまの順位・誘いの帯)。
#[uniffi::export]
pub fn poll_vote_card(input: PollVoteCardInput) -> PollVoteCard {
    poll_result_card::poll_vote_card(&input)
}

/// 結果のシェアに並べる画像の組 (全体 + ブランド別) と、開いたときの ✓。
#[uniffi::export]
pub fn poll_share_set(input: PollShareSetInput) -> PollShareSet {
    poll_result_card::poll_share_set(&input)
}

/// シェアのボタンの文言 (選んだ枚数で変わる)。
#[uniffi::export]
pub fn poll_share_button_label(selected_count: u32) -> String {
    poll_result_card::poll_share_button_label(selected_count)
}

/// 選んだ枚数への添え書き (X の 1 ポストに載る数を超えたときだけ)。
#[uniffi::export]
pub fn poll_share_note(selected_count: u32) -> Option<String> {
    poll_result_card::poll_share_note(selected_count)
}

/// 結果のシェアの、コメントだけの画像に載せるコメント (♥ の多い順に 5 件まで)。`total` はサーバーの数える総数。
#[uniffi::export]
pub fn poll_share_comments(input: PollShareCommentInput, total: u32) -> Option<PollShareComments> {
    poll_result_card::poll_share_comments(&input, total)
}

/// 結果のシェアで全体の画像に載せるコメント (♥ の多い上位 1 件)。載せられるものが無ければ None。
#[uniffi::export]
pub fn poll_share_comment(input: PollShareCommentInput) -> Option<PollShareCommentPick> {
    poll_result_card::poll_share_comment(&input)
}
