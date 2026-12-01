//! タグ詳細から逆向きに付けるときの FFI 面。規則は [`crate::domain::tag_attach`]。

use crate::domain::tag_attach::{self as domain, TagAttachSummary, TagTargetKind, TagVote};

/// まとめて付け終わったあとの 1 行と、「元に戻す」を出すか。
#[uniffi::export]
pub fn tag_attach_summary(kind: TagTargetKind, attached: u32, already: u32, failed: u32) -> TagAttachSummary {
    domain::attach_summary(kind, attached, already, failed)
}

/// 「元に戻す」で外し終わったあとの 1 行。
#[uniffi::export]
pub fn tag_detach_summary(kind: TagTargetKind, detached: u32, failed: u32) -> TagAttachSummary {
    domain::detach_summary(kind, detached, failed)
}

/// ランキングに自分の票を足し引きした並び (票数の降順、同点は元の順)。
#[uniffi::export]
pub fn tag_votes_after(votes: Vec<TagVote>, added: Vec<String>, removed: Vec<String>) -> Vec<TagVote> {
    domain::votes_after(votes, added, removed)
}

/// ランキングの見出しの助数詞 (曲・人・組)。
#[uniffi::export]
pub fn tag_target_counter(kind: TagTargetKind) -> String {
    kind.counter().to_string()
}
