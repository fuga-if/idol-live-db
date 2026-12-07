//! お題のカテゴリ (2026-12-02)。作るときに必ず 1 つ選び、一覧で絞る・結果を棚に分けるのに使う。
//!
//! アイドル系 (曲以外の人の種類: idol / unit / pair) と曲系 (song / performance / event / show) で別の組。
//! 2026-12-07 に作り直した (fuga「納得感のあるくくりに」)。アイドルは 見た目・中身・できること・自分の体験・
//! 公式へのお願い・ネタ、曲は 名曲・場面・雰囲気・つくり・ライブ・歌ってほしい で重ならないように分け、
//! どちらもいちばん下に「その他」(値は組ごとに別: idol_other / song_other)。やめた値は [`RETIRED`] で読み替える。
//! 値 (`wire`) は API の `polls.category` と同じ (imas-live-api migrations/0058_poll_category.sql)。
//! ここが並びと名前の正本。サーバは値を確かめるだけ。

use crate::domain::poll_result_card::PollCardTarget;

/// カテゴリ 1 つの言葉。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollCategoryOption {
    /// API の値 (`looks` …)。
    pub wire: String,
    /// 画面の名前 (「見た目」…)。
    pub label: String,
    /// 英字の印字 (`LOOKS` …)。
    pub imprint: String,
    /// 作る画面の選択肢の下に添える例 (「顔がいい・似合う服」…)。
    pub hint: String,
}

const IDOL: [(&str, &str, &str, &str); 7] = [
    ("looks", "ビジュアル", "VISUAL", "顔・髪型・服・似合う景色や季節"),
    ("character", "内面", "INNER", "性格・〇〇っぽい・姉にしたい・一緒に行きたい"),
    ("talent", "パフォーマンス", "PERFORM", "歌ってほしい曲・歌声・ダンス・演技"),
    ("oshi", "思い出・きっかけ", "STORY", "はじめての担当・知ったきっかけ・衝撃を受けた"),
    ("wish", "実装・出演", "WISH", "ゲームへの実装・ボイス・ライブや番組への出演"),
    ("neta", "大喜利", "NETA", "〇〇しそう・もしも〇〇なら"),
    ("idol_other", "その他", "OTHER", "どれにも当てはまらないお題"),
];

const SONG: [(&str, &str, &str, &str); 7] = [
    ("favorite", "名曲・思い出", "FAVORITE", "隠れた名曲・ハマったきっかけ・新規におすすめ"),
    ("mood", "聴きたい場面", "SCENE", "夏・夜・雨の日・ドライブ・疲れたとき"),
    ("feel", "雰囲気", "FEEL", "泣ける・恋の歌・幻想的"),
    ("craft", "曲のつくり", "CRAFT", "歌詞・イントロ・タイトル・楽器"),
    ("live", "ライブ", "LIVE", "コール・UO・予習・やりそうな曲"),
    ("cover", "カバー・合同", "COVER", "他ブランドのカバー・合同ライブ・ゲームへの追加"),
    ("song_other", "その他", "OTHER", "どれにも当てはまらないお題"),
];

/// やめた値 → いまの値 (2026-12-07 の作り直し)。古いアプリが作るお題はやめた値で届くので、
/// サーバ (imas-live-api routes/polls.ts の RETIRED_POLL_CATEGORIES) も同じ表で読み替えて保存する。
/// 関係・シチュ / 一緒に は「その子がどんな人か」を聞くので内面へ、季節・時間 は聴きたい場面へ。
pub const RETIRED: [(&str, &str); 3] = [("relation", "character"), ("together", "character"), ("season", "mood")];

/// やめた値ならいまの値に読み替える。それ以外はそのまま。
pub fn current_wire(wire: &str) -> &str {
    RETIRED.iter().find(|(old, _)| *old == wire).map(|(_, new)| *new).unwrap_or(wire)
}

fn table(target: PollCardTarget) -> &'static [(&'static str, &'static str, &'static str, &'static str); 7] {
    match target {
        PollCardTarget::Idol | PollCardTarget::Unit | PollCardTarget::Pair => &IDOL,
        PollCardTarget::Song | PollCardTarget::Event | PollCardTarget::Show | PollCardTarget::Performance => &SONG,
    }
}

fn option((wire, label, imprint, hint): (&str, &str, &str, &str)) -> PollCategoryOption {
    PollCategoryOption { wire: wire.into(), label: label.into(), imprint: imprint.into(), hint: hint.into() }
}

/// その種類のお題で選べるカテゴリ (作る画面と一覧の絞り込みの並び)。
pub fn poll_category_options(target: PollCardTarget) -> Vec<PollCategoryOption> {
    table(target).iter().copied().map(option).collect()
}

/// API の値からカテゴリ。種類に合わない値・知らない値・None は None (「未分類」)。
pub fn poll_category(target: PollCardTarget, wire: Option<&str>) -> Option<PollCategoryOption> {
    let wire = current_wire(wire?);
    table(target).iter().copied().find(|c| c.0 == wire).map(option)
}

/// 一覧の行の印字にカテゴリを添える (「SONG · 季節・時間」)。未分類なら元のまま。
pub fn poll_row_imprint_with_category(row_imprint: &str, target: PollCardTarget, wire: Option<&str>) -> String {
    match poll_category(target, wire) {
        Some(c) => format!("{row_imprint} · {}", c.label),
        None => row_imprint.to_string(),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::domain::poll_v2::POLL_TARGETS_IN_ORDER;

    #[test]
    fn every_target_has_seven_unique_categories() {
        for t in POLL_TARGETS_IN_ORDER {
            let opts = poll_category_options(t);
            assert_eq!(opts.len(), 7);
            let mut wires: Vec<_> = opts.iter().map(|o| o.wire.clone()).collect();
            wires.sort();
            wires.dedup();
            assert_eq!(wires.len(), 7);
        }
    }

    #[test]
    fn idol_and_song_sets_do_not_share_values() {
        let idol: Vec<_> = poll_category_options(PollCardTarget::Idol).into_iter().map(|o| o.wire).collect();
        for o in poll_category_options(PollCardTarget::Song) {
            assert!(!idol.contains(&o.wire), "{}", o.wire);
        }
    }

    #[test]
    fn category_must_match_target() {
        assert_eq!(poll_category(PollCardTarget::Pair, Some("neta")).unwrap().label, "大喜利");
        assert_eq!(poll_category(PollCardTarget::Performance, Some("live")).unwrap().imprint, "LIVE");
        assert!(poll_category(PollCardTarget::Idol, Some("mood")).is_none());
        assert!(poll_category(PollCardTarget::Song, Some("nope")).is_none());
        assert!(poll_category(PollCardTarget::Song, None).is_none());
    }

    #[test]
    fn retired_values_read_as_current_ones() {
        assert_eq!(poll_category(PollCardTarget::Idol, Some("relation")).unwrap().wire, "character");
        assert_eq!(poll_category(PollCardTarget::Unit, Some("together")).unwrap().label, "内面");
        assert_eq!(poll_category(PollCardTarget::Song, Some("season")).unwrap().label, "聴きたい場面");
        // 読み替えた先も種類に合わなければ未分類。
        assert!(poll_category(PollCardTarget::Song, Some("relation")).is_none());
        for (old, _) in RETIRED {
            for t in crate::domain::poll_v2::POLL_TARGETS_IN_ORDER {
                assert!(poll_category_options(t).iter().all(|o| o.wire != old), "{old}");
            }
        }
    }

    #[test]
    fn other_is_last_in_both_sets() {
        assert_eq!(poll_category_options(PollCardTarget::Idol).last().unwrap().wire, "idol_other");
        assert_eq!(poll_category_options(PollCardTarget::Song).last().unwrap().wire, "song_other");
        assert!(poll_category(PollCardTarget::Song, Some("idol_other")).is_none());
    }

    #[test]
    fn row_imprint_appends_category_label() {
        assert_eq!(poll_row_imprint_with_category("SONG", PollCardTarget::Song, Some("craft")), "SONG · 曲のつくり");
        assert_eq!(poll_row_imprint_with_category("IDOL", PollCardTarget::Idol, None), "IDOL");
    }
}
