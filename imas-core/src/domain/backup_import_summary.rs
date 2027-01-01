//! バックアップ復元 (引き継ぎコード / ファイル) の結果をユーザー向け文面にする。
//!
//! 復元は「担当・お気に入り・マイタグ・投票履歴」という**クラウドに無い端末ローカル唯一
//! データ**を戻す操作で、何がどれだけ入ったかを黙っていると成功したのか分からない。
//! 一方で 0 件の項目まで並べるとノイズになるので、**入ったものだけ**を足していく。
//!
//! 行の並びは固定 (基本行 → マイタグ → スキップ → 端末ID)。同じ入力からは常に
//! 同じ文面が出る決定的な純関数なので、アラート表示のスナップショット的な検証が
//! しやすい。

use crate::domain::display_language::{tr, trf};

/// 復元結果の文面を組み立てる。
///
/// - `added_marks`: 追加された担当/お気に入り/メモ/参加済みの件数。
/// - `added_votes`: 追加された投票履歴の件数。
/// - `added_personal_tags`: 追加されたマイタグの件数 (0 なら文面に出さない)。
/// - `added_expenses`: 追加された収支の件数 (0 なら文面に出さない)。
/// - `added_playlists`: 追加されたプレイリストの件数 (0 なら文面に出さない)。
/// - `skipped_marks`: 形式不正で取り込めなかった件数 (0 なら出さない)。
/// - `device_id_restored`: 端末 ID まで復元したか。
///
/// 件数を i64 で受けるのは Swift の `Int` / Kotlin の `Int` をロス無く受けるため
/// (実データは非負だが、境界で変換エラーを起こさないことを優先する)。
pub fn backup_import_summary(added_marks: i64, added_votes: i64, added_personal_tags: i64, added_expenses: i64, added_playlists: i64, skipped_marks: i64, device_id_restored: bool, ) -> String {
    // 担当/お気に入りと投票履歴は復元の主目的なので 0 件でも必ず出す
    // (「0 件だった」ことにも意味がある: 全部重複していた等)。
    let mut message = trf("担当/お気に入り等を {marks} 件、投票履歴を {votes} 件 追加しました。", &[("marks", &added_marks), ("votes", &added_votes)]);
    if added_personal_tags > 0 {
        message.push('\n');
        message.push_str(&trf("マイタグを {n} 件 追加しました。", &[("n", &added_personal_tags)]));
    }
    if added_expenses > 0 {
        message.push('\n');
        message.push_str(&trf("収支を {n} 件 追加しました。", &[("n", &added_expenses)]));
    }
    if added_playlists > 0 {
        message.push('\n');
        message.push_str(&trf("プレイリストを {n} 件 追加しました。", &[("n", &added_playlists)]));
    }
    if skipped_marks > 0 {
        message.push('\n');
        message.push_str(&trf("({n} 件は形式不正のためスキップされました)", &[("n", &skipped_marks)]));
    }
    if device_id_restored {
        message.push('\n');
        message.push_str(tr("端末IDも復元しました。"));
    }
    message
}

#[cfg(test)]
mod tests {
    use super::*;

    /// 収支が入ったときだけ行が増える (0 件では出さない)。
    #[test]
    fn expenses_line_appears_only_when_positive() {
        assert_eq!(
            backup_import_summary(1, 0, 0, 4, 0, 0, false),
            "担当/お気に入り等を 1 件、投票履歴を 0 件 追加しました。\n収支を 4 件 追加しました。"
        );
        assert!(!backup_import_summary(1, 0, 0, 0, 0, 0, false).contains("収支"));
    }

    /// 0 件の項目は文面に出さない (ノイズを増やさない)。
    /// iOS `MyPageRulesTests.testSummaryOmitsZeroSections` の移植。
    #[test]
    fn omits_zero_sections_with_nonzero_base() {
        assert_eq!(
            backup_import_summary(3, 2, 0, 0, 0, 0, false),
            "担当/お気に入り等を 3 件、投票履歴を 2 件 追加しました。"
        );
    }

    /// 全条件が揃ったとき、行の並びが「基本 → マイタグ → スキップ → 端末ID」で
    /// 安定していること (同じ入力からは常に同じ文面)。
    #[test]
    fn full_message_keeps_stable_line_order() {
        let expected = "担当/お気に入り等を 12 件、投票履歴を 34 件 追加しました。\n\
                        マイタグを 5 件 追加しました。\n\
                        (6 件は形式不正のためスキップされました)\n\
                        端末IDも復元しました。";
        assert_eq!(backup_import_summary(12, 34, 5, 0, 0, 6, true), expected);
        // 決定性: 同値入力の再呼び出しで文面が揺れない。
        assert_eq!(
            backup_import_summary(12, 34, 5, 0, 0, 6, true),
            backup_import_summary(12, 34, 5, 0, 0, 6, true)
        );
    }
}
