//! 公演の画面 (公演とセトリを 1 つにまとめた画面) の FFI 面。規則は [`crate::domain::show_page`]。

use crate::domain::show_page::{self as domain, SeenKind, SeenTexts, ShowPageTabItem, ShowPageTitle, SongPagerTexts};

/// ライブ名を「ツアー名・公演名・添え書き」に分ける。
#[uniffi::export]
pub fn show_page_title(event_name: String) -> ShowPageTitle {
    domain::show_page_title(&event_name)
}

/// 会場の行 (`FINAL・Kアリーナ横浜`)。`single_date` は公演が 1 つだけのときの日付の表示。
#[uniffi::export]
pub fn show_page_venue_line(qualifier: Option<String>, venue: Option<String>, single_date: Option<String>) -> String {
    domain::show_page_venue_line(qualifier.as_deref(), venue.as_deref(), single_date.as_deref())
}

/// 日の切り替えに添える日付 (`11/7（土）`)。
#[uniffi::export]
pub fn show_page_day_date(date: String) -> String {
    domain::show_page_day_date(&date)
}

/// ライブから開いたとき、最初に出す日 (`dates` への添字)。
#[uniffi::export]
pub fn show_page_default_show_index(dates: Vec<String>, today: String) -> Option<u32> {
    domain::show_page_default_show_index(&dates, &today)
}

/// 出すタブ (並び順と言葉)。
#[uniffi::export]
pub fn show_page_tabs(is_upcoming: bool, has_setlist: bool) -> Vec<ShowPageTabItem> {
    domain::show_page_tabs(is_upcoming, has_setlist)
}

/// 参加と視聴済みから、見た記録を 1 つに読む。`attendance_text` は参加していなければ `None`。
#[uniffi::export]
pub fn seen_kind(attendance_text: Option<String>, watched: bool) -> Option<SeenKind> {
    domain::seen_kind(attendance_text.as_deref(), watched)
}

/// 「配信・LVで見た」を付けるときに書く参加の形態。
#[uniffi::export]
pub fn seen_remote_attendance_type(has_streaming: Option<bool>, has_live_viewing: Option<bool>) -> String {
    domain::seen_remote_attendance_type(has_streaming, has_live_viewing)
}

/// 「会場で見た」を付けるときに書く参加の形態 (現地)。
#[uniffi::export]
pub fn seen_venue_attendance_type() -> String {
    domain::seen_venue_attendance_type()
}

/// 見た記録の言葉 (これからの公演は予定の言い方)。
#[uniffi::export]
pub fn seen_texts(is_upcoming: bool) -> SeenTexts {
    domain::seen_texts(is_upcoming)
}

/// 記録の下の回収の 1 行。回収が 0 曲なら `None`。
#[uniffi::export]
pub fn seen_collection_line(collected_songs: u32, first_collected_songs: u32) -> Option<String> {
    domain::seen_collection_line(collected_songs, first_collected_songs)
}

/// 公演の画面のセトリの行に出す歌唱者の 1 行。
#[uniffi::export]
pub fn show_page_performer_line(label: Option<String>, unit_names: Vec<String>, is_full_cast: bool, performer_names: Vec<String>) -> String {
    domain::performer_line(label.as_deref(), &unit_names, is_full_cast, &performer_names)
}

/// 折ったサイリウムの見出しの右の合計 (`合計 12本・7曲`)。
#[uniffi::export]
pub fn glowstick_total_line(total: u32, song_count: u32) -> Option<String> {
    domain::glowstick_total_line(total, song_count)
}

/// 1 曲ずつ振り返る画面の言葉。
#[uniffi::export]
pub fn song_pager_texts() -> SongPagerTexts {
    domain::song_pager_texts()
}

/// 1 曲ずつ振り返る画面の上の位置 (`1曲目 / 12曲`)。`index` は 0 始まり。
#[uniffi::export]
pub fn song_pager_counter(index: u32, total: u32) -> String {
    domain::song_pager_counter(index, total)
}

/// 歌った人の上に置くユニット名の行 (`ゆめぱしー・オリメン`)。
#[uniffi::export]
pub fn song_unit_line(unit_names: Vec<String>, is_full_cast: bool, lineup_label: Option<String>) -> Option<String> {
    domain::song_unit_line(&unit_names, is_full_cast, lineup_label.as_deref())
}

/// 押した行から開くときの最初の位置 (行の並びの添字)。
#[uniffi::export]
pub fn song_pager_start_index(item_ids: Vec<String>, tapped_item_id: Option<String>) -> u32 {
    domain::song_pager_start_index(&item_ids, tapped_item_id.as_deref())
}
