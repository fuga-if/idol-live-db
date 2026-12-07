//! お題のカテゴリ (2026-12-02)。作るときに必ず 1 つ選び、一覧で絞る・結果を棚に分けるのに使う。
//!
//! アイドル系 (曲以外の人の種類: idol / unit / pair) と曲系 (song / performance / event / show) で別の組。
//! どちらもいちばん下に「その他」(値は組ごとに別: idol_other / song_other。2026-12-07 fuga)。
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

const IDOL: [(&str, &str, &str, &str); 8] = [
    ("looks", "見た目", "LOOKS", "顔・髪型・似合う服や景色"),
    ("character", "性格・雰囲気", "CHARACTER", "面倒見がいい・儚い・〇〇っぽい"),
    ("relation", "関係・シチュ", "RELATION", "姉にしたい・隣の席・P との関係"),
    ("together", "一緒にしたいこと", "TOGETHER", "行きたい場所・過ごしたい日・季節の行事"),
    ("talent", "歌・ダンス・才能", "TALENT", "歌声・ダンス・演技・歌ってほしい曲"),
    ("oshi", "担当・定番", "OSHI", "担当・きっかけ・実装してほしい"),
    ("neta", "ネタ", "NETA", "〇〇しそう・大喜利"),
    ("idol_other", "その他", "OTHER", "どれにも当てはまらないお題"),
];

const SONG: [(&str, &str, &str, &str); 8] = [
    ("season", "季節・時間", "SEASON", "夏・雨の日・夜に聴きたい"),
    ("mood", "気分・シーン", "MOOD", "ドライブ・疲れたとき・筋トレ中"),
    ("feel", "雰囲気・恋・涙", "FEEL", "泣ける・恋愛ソング・幻想的"),
    ("craft", "曲のつくり・歌詞", "CRAFT", "イントロ・Cメロ・歌詞・セリフ"),
    ("live", "ライブ・コール", "LIVE", "コール・UO・タオル・予習"),
    ("cover", "カバー・合同", "COVER", "他ブランドで聴きたい・歌ってほしい"),
    ("favorite", "人気・思い出", "FAVORITE", "好きな曲・きっかけ・人気投票"),
    ("song_other", "その他", "OTHER", "どれにも当てはまらないお題"),
];

fn table(target: PollCardTarget) -> &'static [(&'static str, &'static str, &'static str, &'static str); 8] {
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
    let wire = wire?;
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
    fn every_target_has_eight_unique_categories() {
        for t in POLL_TARGETS_IN_ORDER {
            let opts = poll_category_options(t);
            assert_eq!(opts.len(), 8);
            let mut wires: Vec<_> = opts.iter().map(|o| o.wire.clone()).collect();
            wires.sort();
            wires.dedup();
            assert_eq!(wires.len(), 8);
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
        assert_eq!(poll_category(PollCardTarget::Pair, Some("relation")).unwrap().label, "関係・シチュ");
        assert_eq!(poll_category(PollCardTarget::Performance, Some("live")).unwrap().imprint, "LIVE");
        assert!(poll_category(PollCardTarget::Idol, Some("season")).is_none());
        assert!(poll_category(PollCardTarget::Song, Some("nope")).is_none());
        assert!(poll_category(PollCardTarget::Song, None).is_none());
    }

    #[test]
    fn other_is_last_in_both_sets() {
        assert_eq!(poll_category_options(PollCardTarget::Idol).last().unwrap().wire, "idol_other");
        assert_eq!(poll_category_options(PollCardTarget::Song).last().unwrap().wire, "song_other");
        assert!(poll_category(PollCardTarget::Song, Some("idol_other")).is_none());
    }

    #[test]
    fn row_imprint_appends_category_label() {
        assert_eq!(poll_row_imprint_with_category("SONG", PollCardTarget::Song, Some("season")), "SONG · 季節・時間");
        assert_eq!(poll_row_imprint_with_category("IDOL", PollCardTarget::Idol, None), "IDOL");
    }
}
