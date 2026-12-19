//! 視聴済み・円盤の所有 (自分の記録)。
//!
//! - **視聴済み** (`watched`): 公演 (show) に付ける。アーカイブ配信・円盤・レンタル…手段は問わず
//!   「あとから見た」の印。参加 (`attended`) とは別の印で、**回収・参加ライブの数には数えない**
//!   (回収は現地で聴いた曲の記録なので、映像で見たものを混ぜると意味が変わる)。
//! - **円盤の所有** (`owned` を event に): そのライブの映像円盤 (BD/DVD) を持っている印。
//!   円盤 1 タイトル単位 (`release` に付ける `owned`) は円盤の表に行が入って初めて出せるが、
//!   その表は今どの経路からも埋まらないので、ライブ単位で持つ。
//!
//! どちらもアカウント同期 (`mark_sync`) にそのまま乗る (kind・entity_type を素通しで運ぶため)。

use super::event_grouping::char_prefix;

/// 視聴済みの kind。entity_type は [`WATCHED_ENTITY_TYPE`]。
pub const WATCHED_KIND: &str = "watched";
/// 視聴済みを付ける実体 (公演)。アーカイブは日ごとに分かれるので公演単位。
pub const WATCHED_ENTITY_TYPE: &str = "show";
/// 円盤の所有の kind (カード所持・円盤 1 タイトルと同じ語)。entity_type は [`DISC_OWNED_ENTITY_TYPE`]。
pub const DISC_OWNED_KIND: &str = "owned";
/// 円盤の所有を付ける実体 (ライブ)。
pub const DISC_OWNED_ENTITY_TYPE: &str = "event";

/// 視聴済み・円盤の印を出すか。
///
/// まだ始まっていないライブで「見た」「円盤を持っている」は起こらないので出さない。
/// `show_dates` はその公演 (ライブなら全公演) の日付 (`YYYY-MM-DD`、空文字は不明)。
/// どれか 1 公演でも今日以前なら出す。日付が 1 つも分からなければ (古いデータ) 出す。
pub fn viewing_marks_offered(show_dates: &[String], today: &str) -> bool {
    let known: Vec<&String> = show_dates.iter().filter(|d| !d.is_empty()).collect();
    if known.is_empty() {
        return true;
    }
    known.iter().any(|d| d.as_str() <= char_prefix(today, d.chars().count()))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn dates(v: &[&str]) -> Vec<String> {
        v.iter().map(|s| s.to_string()).collect()
    }

    #[test]
    fn past_show_offers_marks() {
        assert!(viewing_marks_offered(&dates(&["2026-01-01"]), "2026-12-14"));
    }

    #[test]
    fn today_show_offers_marks() {
        assert!(viewing_marks_offered(&dates(&["2026-12-14"]), "2026-12-14"));
    }

    #[test]
    fn future_show_hides_marks() {
        assert!(!viewing_marks_offered(&dates(&["2027-02-01", "2027-02-02"]), "2026-12-14"));
    }

    #[test]
    fn event_with_one_past_day_offers_marks() {
        assert!(viewing_marks_offered(&dates(&["2026-12-13", "2026-12-15"]), "2026-12-14"));
    }

    #[test]
    fn unknown_dates_offer_marks() {
        assert!(viewing_marks_offered(&dates(&["", ""]), "2026-12-14"));
        assert!(viewing_marks_offered(&[], "2026-12-14"));
    }

    #[test]
    fn month_only_date_compares_by_prefix() {
        assert!(viewing_marks_offered(&dates(&["2026-12"]), "2026-12-14"));
        assert!(!viewing_marks_offered(&dates(&["2027-01"]), "2026-12-14"));
    }
}
