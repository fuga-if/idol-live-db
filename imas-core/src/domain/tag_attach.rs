//! タグ詳細から逆向きに付ける (このタグを曲・アイドル・ユニットに付ける) ときの規則。
//!
//! 付ける通信 (POST <entity>/:id/tags) は選んだ対象ごとに 1 回ずつ送る。その結果を
//! 「付けた・もう付けてあった・失敗した」に分けて数え、終わったあとに出す 1 行と、
//! 画面のランキングを読み直さずに自分の票を足し引きした並びをここで決める。
//! (タグ詳細の応答はエッジと端末で数分キャッシュされるので、読み直すと付けたものが出てこない。)

use crate::domain::display_language::{tr, trf};

/// タグを付ける対象の種類。数え方 (曲・人・組) を決める。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq)]
pub enum TagTargetKind {
    Song,
    Idol,
    Unit,
}

impl TagTargetKind {
    /// 数えるときの助数詞。タグ詳細のランキングの見出しと同じ (曲・人・組)。
    pub fn counter(self) -> &'static str {
        match self {
            TagTargetKind::Song => tr("曲"),
            TagTargetKind::Idol => tr("人"),
            TagTargetKind::Unit => tr("組"),
        }
    }

    /// 「選んだ〇〇」の〇〇。
    fn noun(self) -> &'static str {
        match self {
            TagTargetKind::Song => tr("曲"),
            TagTargetKind::Idol => tr("アイドル"),
            TagTargetKind::Unit => tr("ユニット"),
        }
    }
}

/// ランキングの 1 行 (対象の ID と票数)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct TagVote {
    pub target_id: String,
    pub vote_count: u32,
}

/// まとめて付け終わったあとの知らせ。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct TagAttachSummary {
    /// 画面の下の帯 (または警告) に出す 1 行。
    pub message: String,
    /// 「元に戻す」を出すか (この操作で付けたものが 1 つ以上あるとき)。
    pub undoable: bool,
    /// 1 つも付けられず、失敗があったとき (帯ではなく警告で知らせる)。
    pub is_error: bool,
}

/// 付けた結果の数から知らせの 1 行を作る。
///
/// - `attached`: この操作で新しく付いた (自分の票が増えた) 数
/// - `already`: 前から自分が付けていた (票が増えなかった) 数
/// - `failed`: 通信の失敗・混雑 (429) などで付けられなかった数
pub fn attach_summary(kind: TagTargetKind, attached: u32, already: u32, failed: u32) -> TagAttachSummary {
    let c = kind.counter();
    if attached == 0 {
        if failed > 0 {
            return TagAttachSummary {
                message: tr("付けられませんでした。通信を確かめて、少し待ってからもう一度お試しください").into(),
                undoable: false,
                is_error: true,
            };
        }
        return TagAttachSummary {
            message: trf("選んだ{target}にはもう付けてあります", &[("target", &kind.noun())]),
            undoable: false,
            is_error: false,
        };
    }
    let mut message = trf("{n}{unit}に付けました", &[("n", &attached), ("unit", &c)]);
    if already > 0 {
        message.push_str(&trf("・{n}{unit}は付け済み", &[("n", &already), ("unit", &c)]));
    }
    if failed > 0 {
        message.push_str(&trf("・{n}{unit}は失敗", &[("n", &failed), ("unit", &c)]));
    }
    TagAttachSummary { message, undoable: true, is_error: false }
}

/// 「元に戻す」のあとの 1 行。`failed` は外せなかった数。
pub fn detach_summary(kind: TagTargetKind, detached: u32, failed: u32) -> TagAttachSummary {
    let c = kind.counter();
    if failed == 0 {
        return TagAttachSummary { message: trf("{n}{unit}から外しました", &[("n", &detached), ("unit", &c)]), undoable: false, is_error: false };
    }
    TagAttachSummary {
        message: trf("{n}{unit}は外せませんでした。少し待ってから、その{target}の画面で外してください", &[("n", &failed), ("unit", &c), ("target", &kind.noun())]),
        undoable: false,
        is_error: true,
    }
}

/// ランキングに自分の票を足し引きした並びを返す。
///
/// - `added` は票を +1 (無ければ 1 票で加える)、`removed` は -1 (0 になったら消す)。
/// - 並びは票数の降順。同じ票数のあいだは元の順を保ち、新しく加えたものはその後ろ
///   (サーバの `ORDER BY vote_count DESC` で読み直したときと大きくずれないように)。
pub fn votes_after(votes: Vec<TagVote>, added: Vec<String>, removed: Vec<String>) -> Vec<TagVote> {
    let mut rows = votes;
    for id in added {
        match rows.iter_mut().find(|v| v.target_id == id) {
            Some(v) => v.vote_count += 1,
            None => rows.push(TagVote { target_id: id, vote_count: 1 }),
        }
    }
    for id in removed {
        if let Some(v) = rows.iter_mut().find(|v| v.target_id == id) {
            v.vote_count = v.vote_count.saturating_sub(1);
        }
    }
    rows.retain(|v| v.vote_count > 0);
    // sort_by は安定なので、同じ票数の中は元の順 (新しいものは末尾) のまま。
    rows.sort_by(|a, b| b.vote_count.cmp(&a.vote_count));
    rows
}

#[cfg(test)]
mod tests {
    use super::*;

    fn v(id: &str, n: u32) -> TagVote {
        TagVote { target_id: id.into(), vote_count: n }
    }

    #[test]
    fn summary_counts_each_outcome() {
        let s = attach_summary(TagTargetKind::Song, 3, 0, 0);
        assert_eq!(s.message, "3曲に付けました");
        assert!(s.undoable && !s.is_error);

        let s = attach_summary(TagTargetKind::Idol, 2, 1, 1);
        assert_eq!(s.message, "2人に付けました・1人は付け済み・1人は失敗");
        assert!(s.undoable);

        let s = attach_summary(TagTargetKind::Unit, 1, 0, 0);
        assert_eq!(s.message, "1組に付けました");
    }

    #[test]
    fn summary_without_new_votes() {
        let s = attach_summary(TagTargetKind::Song, 0, 2, 0);
        assert_eq!(s.message, "選んだ曲にはもう付けてあります");
        assert!(!s.undoable && !s.is_error);

        // 付け済みと失敗が混ざったら失敗を知らせる (付け済みだけでは何もしていないので)。
        let s = attach_summary(TagTargetKind::Song, 0, 1, 2);
        assert!(s.is_error && !s.undoable);
    }

    #[test]
    fn detach_summary_reports_leftovers() {
        assert_eq!(detach_summary(TagTargetKind::Song, 2, 0).message, "2曲から外しました");
        let s = detach_summary(TagTargetKind::Idol, 1, 1);
        assert!(s.is_error);
        assert!(s.message.starts_with("1人は外せませんでした"));
    }

    #[test]
    fn votes_add_and_reorder() {
        let rows = votes_after(vec![v("a", 3), v("b", 2), v("c", 2)], vec!["c".into(), "d".into()], vec![]);
        assert_eq!(rows, vec![v("a", 3), v("c", 3), v("b", 2), v("d", 1)]);
    }

    #[test]
    fn votes_new_entries_go_after_ties() {
        let rows = votes_after(vec![v("a", 1)], vec!["z".into()], vec![]);
        assert_eq!(rows, vec![v("a", 1), v("z", 1)]);
    }

    #[test]
    fn votes_remove_drops_zero() {
        let rows = votes_after(vec![v("a", 2), v("b", 1)], vec![], vec!["b".into(), "a".into(), "x".into()]);
        assert_eq!(rows, vec![v("a", 1)]);
    }

    #[test]
    fn undo_restores_order() {
        let before = vec![v("a", 3), v("b", 2), v("c", 2)];
        let added = votes_after(before.clone(), vec!["c".into(), "d".into()], vec![]);
        let undone = votes_after(added, vec![], vec!["c".into(), "d".into()]);
        // c は b の前に来ていたので同点に戻ると前に出たまま。票数は元どおり。
        let mut counts: Vec<_> = undone.iter().map(|v| (v.target_id.clone(), v.vote_count)).collect();
        counts.sort();
        assert_eq!(counts, vec![("a".into(), 3), ("b".into(), 2), ("c".into(), 2)]);
    }
}
