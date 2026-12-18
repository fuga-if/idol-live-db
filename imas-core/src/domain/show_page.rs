//! 公演の画面 (公演とセトリを 1 つにまとめた画面) の規則。純粋ロジック。
//!
//! - **頭の名前**: ライブ名を「ツアー名・公演名・添え書き」に分ける ([`show_page_title`])。
//!   ツアーの 1 公演 (`… LIVE TOUR -標- Kアリーナ横浜公演 (FINAL)`) は、ツアー名をパンくずへ、
//!   公演名を大見出しへ、括弧の添え書きを会場の行へ回す。
//! - **見た記録**: 参加 (`attended`) と視聴済み (`watched`) を 1 つの「見た記録」として読む
//!   ([`seen_kind`])。保存の形はまだ 2 つのままで、ここは**読み方と書き先**だけを決める
//!   (行を書き換える移行はしない)。
//! - **歌唱者の 1 行**: ユニット名とメンバー、全員は人数 ([`performer_line`])。
//! - **日の切り替え・サイリウムの合計** の言葉。
//!
//! 画面の語をここに置くのは、iOS と Android で同じ言葉を出すため。

use crate::domain::attendance::{attendance_types, LOCAL_ATTENDANCE};
use crate::domain::date_display::date_parts;
use crate::domain::setlist_lineup::FULL_CAST_LABEL;

// =============================================================================
// 頭の名前
// =============================================================================

/// 頭に出す名前の 3 つの部品。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct ShowPageTitle {
    /// パンくずの 2 段目 (ツアー名)。ツアーの 1 公演でなければ `None`。
    pub tour: Option<String>,
    /// 大見出し。ツアーの 1 公演なら公演名 (`Kアリーナ横浜公演`)、そうでなければライブ名の全体。
    pub title: String,
    /// 会場の行の頭に添える言葉 (`FINAL`)。無ければ `None`。
    pub qualifier: Option<String>,
}

/// 公演名とみなす語尾。
const LEG_SUFFIX: &str = "公演";
/// ツアー名として残す最短の長さ (これより短い頭は分けない)。
const MIN_TOUR_CHARS: usize = 4;

/// 末尾の括弧書きを外す。`("… 横浜公演", Some("FINAL"))`。括弧が無ければそのまま。
fn split_trailing_paren(name: &str) -> (&str, Option<&str>) {
    let trimmed = name.trim_end();
    for (open, close) in [('(', ')'), ('（', '）')] {
        if let Some(body) = trimmed.strip_suffix(close) {
            if let Some(at) = body.rfind(open) {
                let inner = body[at + open.len_utf8()..].trim();
                if !inner.is_empty() && !inner.contains(close) {
                    return (body[..at].trim_end(), Some(inner));
                }
            }
        }
    }
    (trimmed, None)
}

/// ライブ名を「ツアー名・公演名・添え書き」に分ける。
///
/// 分けるのは、名前の最後の語が `…公演` で終わるときだけ (`… 福岡公演`・`… 第2回公演`)。
/// 末尾の括弧が公演名そのもののとき (`…～(大阪公演)`) は、括弧の中を公演名にする。
/// どちらでもなければ分けず、ライブ名の全体を大見出しにする。
pub fn show_page_title(event_name: &str) -> ShowPageTitle {
    let whole = || ShowPageTitle { tour: None, title: event_name.trim().to_string(), qualifier: None };
    let (body, paren) = split_trailing_paren(event_name);

    // 「…～(大阪公演)」: 括弧の中が公演名。
    if let Some(inner) = paren {
        if inner.ends_with(LEG_SUFFIX) && body.chars().count() >= MIN_TOUR_CHARS {
            return ShowPageTitle { tour: Some(body.to_string()), title: inner.to_string(), qualifier: None };
        }
    }

    let Some(at) = body.rfind(|c: char| c == ' ' || c == '\u{3000}') else {
        return whole();
    };
    let head = body[..at].trim_end();
    let tail = body[at..].trim();
    if !tail.ends_with(LEG_SUFFIX) || tail.chars().count() <= LEG_SUFFIX.chars().count() || head.chars().count() < MIN_TOUR_CHARS {
        return whole();
    }
    ShowPageTitle {
        tour: Some(head.to_string()),
        title: tail.to_string(),
        qualifier: paren.map(str::to_string),
    }
}

/// 会場の行 (`FINAL・Kアリーナ横浜`)。添え書き・会場・(公演が 1 つだけのときの) 日付を `・` でつなぐ。
pub fn show_page_venue_line(qualifier: Option<&str>, venue: Option<&str>, single_date: Option<&str>) -> String {
    [qualifier, venue, single_date]
        .into_iter()
        .flatten()
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .collect::<Vec<_>>()
        .join("・")
}

/// 日の切り替えに添える日付 (`11/7（土）`)。読めない日付は原文、空なら空。
pub fn show_page_day_date(date: &str) -> String {
    let parts = date_parts(date);
    match (parts.month_day.is_empty(), parts.weekday) {
        (true, _) => date.to_string(),
        (false, Some(w)) => format!("{}（{w}）", parts.month_day),
        (false, None) => parts.month_day,
    }
}

/// ライブから開いたとき、最初に出す日 (`dates` への添字)。
///
/// 今日以降の最初の公演。全部終わっていれば最初の公演 (DAY1 から読む)。公演が無ければ `None`。
pub fn show_page_default_show_index(dates: &[String], today: &str) -> Option<u32> {
    if dates.is_empty() {
        return None;
    }
    let upcoming = dates.iter().position(|d| !d.is_empty() && d.as_str() >= today);
    Some(upcoming.unwrap_or(0) as u32)
}

// =============================================================================
// タブ
// =============================================================================

/// 公演の画面のタブ。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum ShowPageTab {
    Setlist,
    /// 予想 (これからの公演だけ)。
    Prediction,
    Cast,
    Info,
    Report,
}

/// タブ 1 つ (並びと言葉)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct ShowPageTabItem {
    pub tab: ShowPageTab,
    pub label: String,
}

/// 出すタブ (並び順)。セットリスト / 出演 / 公演情報 / 参加レポ の 4 つが基本で、
/// これからの公演だけ「予想」をセットリストの次に足す (今までどおり)。
/// これからの公演でセトリがまだ無いときは、セットリストを出さず予想から始める。
pub fn show_page_tabs(is_upcoming: bool, has_setlist: bool) -> Vec<ShowPageTabItem> {
    let item = |tab, label: &str| ShowPageTabItem { tab, label: label.to_string() };
    let mut tabs = Vec::new();
    if has_setlist || !is_upcoming {
        tabs.push(item(ShowPageTab::Setlist, "セットリスト"));
    }
    if is_upcoming {
        tabs.push(item(ShowPageTab::Prediction, "予想"));
    }
    tabs.push(item(ShowPageTab::Cast, "出演"));
    tabs.push(item(ShowPageTab::Info, "公演情報"));
    tabs.push(item(ShowPageTab::Report, "参加レポ"));
    tabs
}

// =============================================================================
// 見た記録
// =============================================================================

/// 見た記録の種類。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq)]
pub enum SeenKind {
    /// 会場で見た (参加の形態に現地がある)。
    Venue,
    /// 配信・LV で見た (参加の形態が配信 / LV だけ、または視聴済み)。
    Remote,
}

/// 参加と視聴済みから、見た記録を 1 つに読む。
///
/// - `attendance_text`: 参加マークの `text_value`。**参加していなければ `None`**、
///   形態を持たない古い参加は空文字 (現地として読む。[`attendance_types`] と同じ約束)。
/// - `watched`: 視聴済みが付いているか。
///
/// 現地が 1 つでもあれば会場、無ければ配信・LV。どちらも無ければ `None`。
pub fn seen_kind(attendance_text: Option<&str>, watched: bool) -> Option<SeenKind> {
    if let Some(text) = attendance_text {
        if attendance_types(Some(text)).iter().any(|t| t == LOCAL_ATTENDANCE) {
            return Some(SeenKind::Venue);
        }
        return Some(SeenKind::Remote);
    }
    watched.then_some(SeenKind::Remote)
}

/// 「配信・LVで見た」を付けるときに書く参加の形態。
///
/// 保存の形は今の参加マークのまま (形態を 1 つにまとめる移行はまだしていない)。
/// LV だけがあった公演は LV、それ以外は配信。
pub fn seen_remote_attendance_type(has_streaming: Option<bool>, has_live_viewing: Option<bool>) -> String {
    if has_live_viewing == Some(true) && has_streaming != Some(true) {
        "live_viewing".to_string()
    } else {
        "stream".to_string()
    }
}

/// 「会場で見た」に替えるとき・取り消すときに外す、会場以外の形態は無い。
/// 「配信・LVで見た」に替えるときに外す形態 (現地)。
pub fn seen_venue_attendance_type() -> String {
    LOCAL_ATTENDANCE.to_string()
}

/// 参加レポの頭の言葉。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct SeenTexts {
    /// 「このライブを見ましたか？」
    pub question: String,
    /// 「会場で見た」
    pub venue: String,
    /// 「配信・LVで見た」
    pub remote: String,
    /// 座席を聞くシートの見出し (会場の言葉と同じ)。
    pub seat_title: String,
    pub seat_label: String,
    pub seat_help: String,
    pub record_action: String,
    pub change_action: String,
    pub cancel_action: String,
    /// 「変更」のメニューの「記録を取り消す」。
    pub clear_action: String,
    /// 「変更」のメニューの「座席を直す」。
    pub edit_seat_action: String,
    /// 「変更」のメニューの「「会場で見た」に変える」。
    pub switch_to_venue_action: String,
    /// 「変更」のメニューの「「配信・LVで見た」に変える」。
    pub switch_to_remote_action: String,
}

/// 見た記録の言葉。これからの公演は「見る」(予定) の言い方にする。
pub fn seen_texts(is_upcoming: bool) -> SeenTexts {
    let (question, venue, remote) = if is_upcoming {
        ("このライブを見る予定ですか？", "会場で見る", "配信・LVで見る")
    } else {
        ("このライブを見ましたか？", "会場で見た", "配信・LVで見た")
    };
    SeenTexts {
        question: question.to_string(),
        venue: venue.to_string(),
        remote: remote.to_string(),
        seat_title: venue.to_string(),
        seat_label: "座席".to_string(),
        seat_help: "わからなければ空けておけます。あとから入れられます。".to_string(),
        record_action: "記録する".to_string(),
        change_action: "変更".to_string(),
        cancel_action: "キャンセル".to_string(),
        clear_action: "記録を取り消す".to_string(),
        edit_seat_action: "座席を直す".to_string(),
        switch_to_venue_action: format!("「{venue}」に変える"),
        switch_to_remote_action: format!("「{remote}」に変える"),
    }
}

/// 記録の下の回収の 1 行 (`この公演で 30曲を回収しました（初めて聞いた曲 19曲）`)。
/// 回収が 0 曲なら `None`。
pub fn seen_collection_line(collected_songs: u32, first_collected_songs: u32) -> Option<String> {
    if collected_songs == 0 {
        return None;
    }
    let mut text = format!("この公演で {collected_songs}曲を回収しました");
    if first_collected_songs > 0 {
        text.push_str(&format!("（初めて聞いた曲 {first_collected_songs}曲）"));
    }
    Some(text)
}

// =============================================================================
// セトリの行
// =============================================================================

/// 名前を並べる上限。これを超えるユニットは人数で言う。
const MAX_LISTED_MEMBERS: usize = 6;

/// 歌唱者の 1 行。
///
/// - ユニットの顔ぶれで歌った行 (`unit_names` がある): `ゆめぱしー（倉本千奈・篠澤広）`。
///   メンバーが多ければ `（13人）`。
/// - 出演者全員 (ユニットの顔ぶれでない行): `全員（13人）`。曲の名義があっても全員と言う。
/// - それ以外: 名義そのまま (名前の列挙・個人名を併記した名義)。
///
/// `label` は行の名義 (`SetlistRowMetaRecord.performer_label`)、`performer_names` は披露順の表示名。
pub fn performer_line(label: Option<&str>, unit_names: &[String], is_full_cast: bool, performer_names: &[String]) -> String {
    let label = label.map(str::trim).unwrap_or("");
    let count = performer_names.len();
    if !unit_names.is_empty() && !label.is_empty() && count > 0 {
        return if count <= MAX_LISTED_MEMBERS {
            format!("{label}（{}）", performer_names.join("・"))
        } else {
            format!("{label}（{count}人）")
        };
    }
    // 全員で歌う行は、曲が名義 (`初星学園`) を持っていても「全員」と人数で言う
    // (これまでの行が「全員」の札を出していたのと同じ条件)。
    if is_full_cast && count > 0 {
        return format!("{FULL_CAST_LABEL}（{count}人）");
    }
    label.to_string()
}

// =============================================================================
// 折ったサイリウム
// =============================================================================

/// 見出しの右の合計 (`合計 12本・7曲`)。1 本も無ければ `None`。
pub fn glowstick_total_line(total: u32, song_count: u32) -> Option<String> {
    (total > 0).then(|| format!("合計 {total}本・{song_count}曲"))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn names(v: &[&str]) -> Vec<String> {
        v.iter().map(|s| s.to_string()).collect()
    }

    #[test]
    fn tour_leg_splits_into_tour_title_and_qualifier() {
        let t = show_page_title("学園アイドルマスター LIVE TOUR -標- Kアリーナ横浜公演 (FINAL)");
        assert_eq!(t.tour.as_deref(), Some("学園アイドルマスター LIVE TOUR -標-"));
        assert_eq!(t.title, "Kアリーナ横浜公演");
        assert_eq!(t.qualifier.as_deref(), Some("FINAL"));

        let t = show_page_title("学園アイドルマスター LIVE TOUR -標- 福岡公演");
        assert_eq!(t.tour.as_deref(), Some("学園アイドルマスター LIVE TOUR -標-"));
        assert_eq!(t.title, "福岡公演");
        assert_eq!(t.qualifier, None);
    }

    #[test]
    fn tour_name_keeps_inner_words_ending_with_the_suffix() {
        let t = show_page_title("学園アイドルマスター DEBUT LIVE 初 TOUR -初心公演- 広島クラブクアトロ公演");
        assert_eq!(t.tour.as_deref(), Some("学園アイドルマスター DEBUT LIVE 初 TOUR -初心公演-"));
        assert_eq!(t.title, "広島クラブクアトロ公演");
    }

    #[test]
    fn full_width_space_and_paren_leg() {
        let t = show_page_title("315 Production presents F＠NTASTIC BATTLE FES ～Who goes first～　幕張公演");
        assert_eq!(t.title, "幕張公演");
        let t = show_page_title("THE IDOLM@STER SideM 10th ANNIVERSARY MEETING ～P@SSION SUNDAE!!!～(大阪公演)");
        assert_eq!(t.tour.as_deref(), Some("THE IDOLM@STER SideM 10th ANNIVERSARY MEETING ～P@SSION SUNDAE!!!～"));
        assert_eq!(t.title, "大阪公演");
        assert_eq!(t.qualifier, None);
    }

    #[test]
    fn names_without_a_leg_stay_whole() {
        for name in [
            "THE IDOLM@STER CINDERELLA GIRLS 15th ANNIVERSARY PARTY!!!! ~ for your ONE ~",
            "MOIW2023",
            "A Night in Fantasia 2009（エミネンス交響楽団によるオーケストラコンサート）",
            "公演",
            "追加 公演",
        ] {
            let t = show_page_title(name);
            assert_eq!(t.tour, None, "{name}");
            assert_eq!(t.title, name);
            assert_eq!(t.qualifier, None);
        }
    }

    #[test]
    fn venue_line_joins_what_exists() {
        assert_eq!(show_page_venue_line(Some("FINAL"), Some("Kアリーナ横浜"), None), "FINAL・Kアリーナ横浜");
        assert_eq!(show_page_venue_line(None, Some("日本武道館"), Some("11/7（土）")), "日本武道館・11/7（土）");
        assert_eq!(show_page_venue_line(None, None, None), "");
    }

    #[test]
    fn day_date_uses_full_width_parens() {
        assert_eq!(show_page_day_date("2026-11-07"), "11/7（土）");
        assert_eq!(show_page_day_date("2026-08"), "8月");
        assert_eq!(show_page_day_date(""), "");
    }

    #[test]
    fn default_show_is_the_next_one_or_the_first() {
        let d = |v: &[&str]| v.iter().map(|s| s.to_string()).collect::<Vec<_>>();
        assert_eq!(show_page_default_show_index(&d(&["2026-11-07", "2026-11-08"]), "2026-11-08"), Some(1));
        assert_eq!(show_page_default_show_index(&d(&["2026-11-07", "2026-11-08"]), "2026-12-18"), Some(0));
        assert_eq!(show_page_default_show_index(&d(&["2027-01-01"]), "2026-12-18"), Some(0));
        assert_eq!(show_page_default_show_index(&[], "2026-12-18"), None);
    }

    #[test]
    fn tabs_are_four_and_prediction_only_for_upcoming() {
        let labels = |up, has| show_page_tabs(up, has).into_iter().map(|t| t.label).collect::<Vec<_>>();
        assert_eq!(labels(false, true), ["セットリスト", "出演", "公演情報", "参加レポ"]);
        assert_eq!(labels(false, false), ["セットリスト", "出演", "公演情報", "参加レポ"]);
        assert_eq!(labels(true, false), ["予想", "出演", "公演情報", "参加レポ"]);
        assert_eq!(labels(true, true), ["セットリスト", "予想", "出演", "公演情報", "参加レポ"]);
    }

    #[test]
    fn seen_kind_reads_attendance_then_watched() {
        assert_eq!(seen_kind(None, false), None);
        assert_eq!(seen_kind(None, true), Some(SeenKind::Remote));
        // 形態の無い古い参加は現地。
        assert_eq!(seen_kind(Some(""), false), Some(SeenKind::Venue));
        assert_eq!(seen_kind(Some("live"), true), Some(SeenKind::Venue));
        assert_eq!(seen_kind(Some("live,stream"), false), Some(SeenKind::Venue));
        assert_eq!(seen_kind(Some("stream"), false), Some(SeenKind::Remote));
        assert_eq!(seen_kind(Some("live_viewing"), false), Some(SeenKind::Remote));
    }

    #[test]
    fn remote_writes_live_viewing_only_when_it_was_the_only_form() {
        assert_eq!(seen_remote_attendance_type(None, None), "stream");
        assert_eq!(seen_remote_attendance_type(Some(true), Some(true)), "stream");
        assert_eq!(seen_remote_attendance_type(Some(false), Some(true)), "live_viewing");
        assert_eq!(seen_remote_attendance_type(None, Some(true)), "live_viewing");
    }

    #[test]
    fn seen_texts_switch_tense_for_upcoming_shows() {
        assert_eq!(seen_texts(false).question, "このライブを見ましたか？");
        assert_eq!(seen_texts(false).venue, "会場で見た");
        assert_eq!(seen_texts(false).remote, "配信・LVで見た");
        assert_eq!(seen_texts(true).venue, "会場で見る");
        assert_eq!(seen_texts(false).switch_to_remote_action, "「配信・LVで見た」に変える");
    }

    #[test]
    fn collection_line_matches_the_sheet() {
        assert_eq!(seen_collection_line(30, 19).as_deref(), Some("この公演で 30曲を回収しました（初めて聞いた曲 19曲）"));
        assert_eq!(seen_collection_line(30, 0).as_deref(), Some("この公演で 30曲を回収しました"));
        assert_eq!(seen_collection_line(0, 0), None);
    }

    #[test]
    fn performer_line_shows_unit_members_and_full_cast_count() {
        assert_eq!(
            performer_line(Some("ゆめぱしー"), &names(&["ゆめぱしー"]), false, &names(&["倉本千奈", "篠澤広"])),
            "ゆめぱしー（倉本千奈・篠澤広）"
        );
        let thirteen: Vec<String> = (0..13).map(|i| format!("p{i}")).collect();
        assert_eq!(performer_line(Some("全員"), &[], true, &thirteen), "全員（13人）");
        assert_eq!(performer_line(Some("初星学園"), &[], true, &thirteen), "全員（13人）");
        assert_eq!(performer_line(Some("大きなユニット"), &names(&["大きなユニット"]), false, &thirteen), "大きなユニット（13人）");
        // ユニット曲を一部のメンバーで歌った行 (チップにしない行) は名義のまま。
        assert_eq!(performer_line(Some("藤田ことね・倉本千奈"), &[], false, &names(&["藤田ことね", "倉本千奈"])), "藤田ことね・倉本千奈");
        assert_eq!(performer_line(None, &[], false, &[]), "");
    }

    #[test]
    fn glowstick_total_line_hides_zero() {
        assert_eq!(glowstick_total_line(12, 7).as_deref(), Some("合計 12本・7曲"));
        assert_eq!(glowstick_total_line(0, 0), None);
    }
}
