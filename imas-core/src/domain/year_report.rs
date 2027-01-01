//! 今年の P 活動報告 (1 年の参加の記録を、年末にめくって見せる物語と、SNS に貼る画像) の集計。
//!
//! 2026-11 ユーザー「全部すすめて」(P名刺の続き、見本 = P 活動報告のモック)。
//! めくるページは ① 参加した公演 ② はじめて回収した曲 ③ 初披露を生で見た曲 ④ 久しぶりに歌われた曲
//! ⑤ 行った会場 ⑥ 使った金額、最後に ⑦ シェアする画像を選ぶページ。1 年の記録を省かず全部並べる「〈年〉 年のぜんぶ」([`YearDetailSection`]) は別の画面。
//! 2026-12: 数だけのページと画像をやめ、曲名と公演を出す形にした (ユーザー「中身が書かれないとわからない」)。
//! 投稿する画像の先頭は、1 年を 1 枚にまとめた「〈年〉 年のぜんぶ」([`YearOverview`])。
//! 「いちばん会えたアイドル」「いちばん聴いた曲」はやめた (公演が少ない人は同じ回数の人や曲が何十も並ぶ)。
//! 来年の現場は入れない。数えるのは参加マークの付いた公演 (show 単位・event 単位) のうち、回収と同じく
//! リアルライブの公演だけ ([`crate::domain::collection_gap::is_real_live`])。
//!
//! - 現地 / 配信: 形態に「現地」が付いていれば現地、付いていなければ配信 (配信・LV)。形態を持たない古い
//!   マークは現地 ([`crate::domain::attendance::attendance_types`])。
//!   同じ公演に公演の印と催しの印 (古い「ライブ全体に参加」) の両方があれば、公演の印だけを見る。
//! - 曲の一覧 (はじめて回収した曲・初披露・久しぶりに歌われた曲): 現地の公演だけで数える。現地の公演が
//!   無い年は配信・LV の公演で数え、題を「はじめて配信で聴いた曲」に変える。混ぜない
//!   (2026-12-26 ユーザー)。数え方は [`crate::domain::year_report_songs`]。
//! - 参加した公演で歌われた曲: 配信・LV も含めた、その年の公演で披露された回数の順。
//! - 現地の公演で歌ったアイドル: 歌唱メンバーに入っていた現地の公演の数 (外部ゲストは入れない)。
//!   現地の公演が無い年は空になり、「ぜんぶ」の節を出さない。
//! - 遠征: 現地の公演の会場の都道府県と会場。灯す順は初めて行った順。
//! - 使った金額: 収支を付けている人だけ。その年の全費目の合計と費目ごと。
//! - 折った UO: その年に参加した公演の行に記録したウルトラオレンジの本数。
//! - 交換した P名刺: その年に会った記録 (公演の日、公演が無ければ受け取った日) の数と、公演ごと。
//!   同じ人を同じ機会に読み直した記録は 1 枚に畳む。公演の無い受け取りは 1 行にまとめる。
//! - 今日より後の公演 (参加予定の印) は数えない。
//!
//! 順位は同数でも 1 つずつ進める (画像の行番号として読む)。画像の一覧は件数で切るが、「ほか N 件」は
//! 書かない (全部は「ぜんぶ」の画面で見る)。

use std::collections::{HashMap, HashSet};

use crate::domain::attendance::{attendance_types, LOCAL_ATTENDANCE};
use crate::domain::card_meetings::CardMeetingRecord;
use crate::domain::collection_gap::is_real_live;
use crate::domain::display_language::{tr, trf};
use crate::domain::event_list_queries::AttendanceMarkRecord;
use crate::domain::event_naming::event_short_name;
use crate::domain::glowsticks::{glowstick_counts, GlowstickMark};
use crate::domain::idol_facets::PREFECTURES;
use crate::domain::jst_day::jst;
use crate::domain::ledger::{expense_categories, format_yen, ExpenseCategory, ExpenseEntry};
use crate::domain::name_translations::{display_name, NameKind};
use crate::domain::share_text::{HASHTAG, WEB_ORIGIN};
use crate::domain::show_naming::{day_token, show_title, shows_group_title};
use crate::domain::snapshot::{idol_short_name, Snapshot};
use crate::domain::song_family::SongFamilies;
use crate::domain::year_report_image::{overview_layout, pick_order, YearOverviewLayout};
use crate::domain::year_report_songs::{
    collected_rows, comeback_rows, debut_rows, song_groups, year_songs, YearReportCollectedGroup,
    YearReportCollectedSong, YearReportComeback,
};

/// 画像の「折った UO」の行の数。
pub const YEAR_CARD_ROWS: usize = 5;
/// 画像「久しぶりに歌われた曲」の行の数。
pub const YEAR_COMEBACK_ROWS: usize = 9;
/// 一度に投稿できる画像の数 (X の 1 ポストの上限)。
pub const YEAR_SHARE_MAX_CARDS: u32 = 4;

/// 公演に紐づかない名刺の受け取りの行の名前。
const CARDS_WITHOUT_SHOW: &str = "公演の外で受け取った名刺";

/// 会場の行に並べるライブ名の間 (名前の中の空白と見分けられる幅)。
const VENUE_SHOW_GAP: &str = "\u{3000}";

/// 折った UO の色のキー ([`crate::domain::glowsticks`] のウルトラオレンジ)。
const UO_KEY: &str = "orange";

/// 報告を組む材料 (端末が参加マーク・担当・帳簿・サイリウム・名刺を射影して渡す)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct YearReportInput {
    pub year: u16,
    /// 今日 (`YYYY-MM-DD`、JST)。これより後の公演 (参加予定の印) は数えない。
    pub today: String,
    /// 画像の右上に出す名前 (P名刺の名前)。空なら出さない。
    pub name: String,
    /// show 単位の参加マーク (形態つき)。
    pub show_marks: Vec<AttendanceMarkRecord>,
    /// event 単位の参加マーク (配下の公演すべてに効く)。
    pub event_marks: Vec<AttendanceMarkRecord>,
    /// 担当 (「担当」の札と、画像に入りきらないときに先に選ぶ曲)。
    pub oshi_idol_ids: Vec<String>,
    /// 収支を付けているか (付けていなければ使った金額を出さない)。
    pub uses_ledger: bool,
    /// 帳簿ぜんぶ (その年の分だけ数える)。
    pub expenses: Vec<ExpenseEntry>,
    /// サイリウムの記録ぜんぶ (その年に参加した公演の行だけ数える)。
    pub glowstick_marks: Vec<GlowstickMark>,
    /// 受け取った名刺の会った記録ぜんぶ (その年の分だけ数える)。
    pub card_meetings: Vec<CardMeetingRecord>,
}

/// ① 参加した公演の 1 行。同じライブの公演 (DAY1・DAY2) は 1 行にまとめる
/// (規則は [`show_rows`])。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct YearReportShowRow {
    pub event_id: String,
    /// 行にまとめた公演 (古い順)。
    pub show_ids: Vec<String>,
    /// 最初の公演の日 (YYYY-MM-DD)。
    pub date: String,
    /// 半券・画像・「ぜんぶ」の日付 (「4/25」「4/25–26」「4/30–5/1」)。
    pub date_label: String,
    /// ライブ名 (先頭の「THE IDOLM@STER 」を省く) + 見分け (「DAY1・DAY2」「3 公演」)。
    pub title: String,
    /// 会場 (公演で違えば最初の公演の会場)。
    pub venue: Option<String>,
    /// 公演のブランド (行の色の棒)。
    pub brand_id: Option<String>,
    /// 「配信」(全部配信・LV)・「一部配信」。全部現地なら無し。
    pub stream_label: Option<String>,
}

/// ③ 行った都道府県 1 つ。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct YearReportPrefecture {
    /// JIS の都道府県コード (1 = 北海道 … 47 = 沖縄)。地図の升の位置。
    pub code: u8,
    /// 都道府県名 (「埼玉県」)。
    pub name: String,
    /// その都道府県での現地の公演の数。
    pub count: u32,
}

/// 参加した公演で歌われた曲の 1 行 (多い順)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct YearReportSong {
    pub rank: u32,
    pub song_id: String,
    pub title: String,
    pub brand_id: Option<String>,
    pub count: u32,
    /// 「3 回」。
    pub count_label: String,
}

/// 現地の公演で歌ったアイドルの 1 行 (多い順)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct YearReportIdol {
    pub rank: u32,
    pub idol_id: String,
    pub name: String,
    /// 判子に書く短い名前 (写真の無いとき)。
    pub short_name: String,
    /// メンバーカラー (写真の無いときの判子の色)。
    pub color: Option<String>,
    pub brand_id: Option<String>,
    /// 担当か。
    pub is_oshi: bool,
    /// 歌唱メンバーに入っていた現地の公演の数 (同数は曲の数 → アイドルの並び順)。
    pub count: u32,
    /// 「3 公演」。
    pub count_label: String,
}

/// 使った金額の費目 1 つ。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct YearReportExpense {
    pub category: ExpenseCategory,
    /// 「チケット代」。
    pub label: String,
    pub amount: i64,
    /// 「¥187,400」。
    pub amount_label: String,
}

/// 行った会場の 1 行。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct YearReportVenue {
    pub rank: u32,
    pub name: String,
    pub prefecture: Option<String>,
    /// 行の頭に出す短い都道府県名 (「神奈川」)。会場に都道府県が無ければ無し。
    pub prefecture_label: Option<String>,
    pub count: u32,
    /// 「6公演」。
    pub count_label: String,
    /// その会場で見たライブの短い名前 (見た順、重複なし。1 行に並べた形)。
    pub shows_label: String,
}

/// UO を折った曲の 1 行。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct YearReportGlowstickSong {
    pub rank: u32,
    pub song_id: String,
    pub title: String,
    pub brand_id: Option<String>,
    /// 折った UO の本数。
    pub count: u32,
}

/// 名刺を交換した公演の 1 行。公演に紐づかない受け取りは `show_id` が空の 1 行にまとまる。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct YearReportCardShow {
    pub rank: u32,
    pub show_id: String,
    pub title: String,
    pub brand_id: Option<String>,
    pub count: u32,
}

/// めくるページ。材料の無いページは入れない (遠征の無い年に地図を出さない)。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq)]
pub enum YearReportPage {
    Shows,
    /// はじめて回収した曲 (公演ごとの曲名)。1 曲も無い年は無し。
    Collected,
    /// 初披露を生で見た曲 (公演ごとの曲名)。1 曲も無い年は無し。
    Debuts,
    /// 久しぶりに歌われた曲。1 曲も無い年は無し。
    Comebacks,
    /// 行った会場 (都道府県の地図と会場の一覧)。
    Travel,
    /// 使った金額 (合計と費目別)。収支を付けていない人・0 円の年は無し。
    Money,
    /// 最後のページ: シェアする画像を選ぶ。
    Share,
}

/// SNS に貼る画像の種類。並びが画面の並びで、先頭 (ぜんぶ) だけを最初から選んでおく。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum YearShareCardKind {
    /// 「〈年〉 年のぜんぶ」。1 年を 1 枚にまとめる ([`YearOverview`])。
    Overview,
    Collected,
    Debuts,
    /// 間隔の長い順に [`YEAR_COMEBACK_ROWS`] 曲。
    Comebacks,
    Travel,
    Glowsticks,
    /// 使った金額。人に見せたくない人もいるので最後に置く。
    Money,
}

/// SNS に貼る画像 1 枚の見出しと大きな数。材料のある画像だけ並ぶ。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct YearShareCard {
    pub kind: YearShareCardKind,
    /// 見出し (「参加した公演」)。
    pub title: String,
    /// 大きな数 (「19」「423,920」)。
    pub value: String,
    /// 数の後ろの単位 (「公演」「円」)。
    pub unit: String,
}

/// 画像「〈年〉 年のぜんぶ」の数 1 つ (「現地 45 公演」)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct YearOverviewFigure {
    /// 数の前の言葉 (「現地」)。無いものもある (「12 会場」)。
    pub label: Option<String>,
    pub value: String,
    pub unit: String,
}

/// 画像「〈年〉 年のぜんぶ」の公演の 1 行。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct YearOverviewRow {
    pub date_label: String,
    /// 短いライブ名 (作品名を落とす。数字だけで始まるなら「ミリオン 14thLIVE」とブランドを添える)。
    pub title: String,
    /// 「DAY1」「DAY1・2」「3 公演」。
    pub day_label: Option<String>,
    pub venue: Option<String>,
    pub brand_id: Option<String>,
    /// 「配信」・「一部配信」。
    pub stream_label: Option<String>,
}

/// 画像「〈年〉 年のぜんぶ」の曲 1 つ。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct YearOverviewSong {
    pub title: String,
    pub brand_id: Option<String>,
    /// 「16 年 1 か月ぶり」(久しぶりに歌われた曲だけ)。
    pub note: Option<String>,
}

/// 画像「〈年〉 年のぜんぶ」の中身。割り付けは [`crate::domain::year_report_image`]。
#[derive(uniffi::Record, Clone, Debug, PartialEq)]
pub struct YearOverview {
    pub figures: Vec<YearOverviewFigure>,
    /// 参加した公演 (省かない)。
    pub rows: Vec<YearOverviewRow>,
    pub layout: YearOverviewLayout,
    /// 「初披露を生で見た曲」。
    pub debut_title: String,
    /// 見た順 (全部。画像に入る分は [`YearOverview::debut_order`] の頭から選ぶ)。
    pub debuts: Vec<YearOverviewSong>,
    pub debut_order: Vec<u32>,
    /// 「久しぶりに歌われた曲」。
    pub comeback_title: String,
    /// 間隔の長い順。画像に出す数だけ。
    pub comebacks: Vec<YearOverviewSong>,
    /// はじめて回収した曲のうち、上の 2 つに出していない曲 (場所が余ったときに並べる)。
    pub collected: Vec<YearOverviewSong>,
    /// 曲の数の単位 (「曲」)。
    pub song_unit: String,
}

/// 「ぜんぶ」の画面の節の種類。並びが画面の並び。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum YearDetailKind {
    Shows,
    Songs,
    Idols,
    Money,
    Venues,
    Glowsticks,
    Cards,
    Collected,
}

/// 「ぜんぶ」の画面の節の見出し (中身は報告の一覧を省かずに出す)。材料のある節だけ並ぶ。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct YearDetailSection {
    pub kind: YearDetailKind,
    pub title: String,
    pub value: String,
    pub unit: String,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq)]
pub struct YearReport {
    pub year: u16,
    /// 参加した公演が 1 つも無い (報告を出さない)。
    pub is_empty: bool,
    pub pages: Vec<YearReportPage>,
    /// 画像の上の印字 (「P 活動報告 · 2026」)。
    pub imprint: String,
    /// 画像の右上の名前。名刺に名前が無ければ無し。
    pub name: Option<String>,
    /// 画像の上の帯の色: その年に参加した公演のブランド (ブランドの並び順、重複なし)。
    pub brand_ids: Vec<String>,

    /// ① 参加した公演の行 (同じライブはまとめる。古い順)。
    pub show_rows: Vec<YearReportShowRow>,
    /// 公演の数 (行の数ではない)。
    pub show_count: u32,
    pub local_count: u32,
    pub stream_count: u32,
    /// ① の題 (「2026 年に参加した公演」)。
    pub shows_title: String,
    /// ① の数の横 (「公演 · 現地 17 · 配信 6」)。
    pub shows_caption: String,
    /// ⑤ 初めて行った順。
    pub prefectures: Vec<YearReportPrefecture>,
    pub venue_count: u32,
    /// ⑤ の題 (「5 都府県、14 会場へ」)。
    pub travel_title: String,
    /// 行った会場 (多い順、同数は初めて行った順)。
    pub venues: Vec<YearReportVenue>,

    /// 参加した公演で歌われた曲 (全曲。配信・LV も含む)。
    pub songs: Vec<YearReportSong>,
    /// 現地の公演で歌ったアイドル (全員。現地の公演が無い年は空)。
    pub idols: Vec<YearReportIdol>,

    /// 「はじめて回収した曲」(配信だけの年は「はじめて配信で聴いた曲」)。
    pub collected_title: String,
    /// 題の下の 1 行 (「現地の公演で歌われた分だけ」)。配信だけの年は無し。
    pub collected_note: Option<String>,
    /// はじめて回収した原曲 (回収した順)。
    pub collected_songs: Vec<YearReportCollectedSong>,
    pub collected_song_count: u32,
    /// 同じ曲を、回収したライブごとに (古い順)。
    pub collected_groups: Vec<YearReportCollectedGroup>,

    /// 初披露を見た曲を、見たライブごとに (古い順)。題は [`YearOverview::debut_title`]。
    pub debut_groups: Vec<YearReportCollectedGroup>,
    pub debut_count: u32,
    /// 久しぶりに歌われた曲 (間隔の長い順、全部)。題は [`YearOverview::comeback_title`]。
    pub comebacks: Vec<YearReportComeback>,
    /// 画像の行 ([`YEAR_COMEBACK_ROWS`] まで)。
    pub comeback_card_songs: Vec<YearReportComeback>,

    /// 使った金額 (円)。収支を付けていなければ無し。
    pub expense_total: Option<i64>,
    /// 使った金額のページの大きな数 (「48,000」、単位の円は別)。0 円・収支なしなら無し。
    pub expense_total_label: Option<String>,
    /// 費目ごと (多い順、0 円の費目は入れない)。
    pub expenses: Vec<YearReportExpense>,

    /// 折った UO の本数。
    pub glowstick_total: u32,
    /// UO を折った曲 (多い順)。
    pub glowstick_songs: Vec<YearReportGlowstickSong>,
    /// 画像の行 ([`YEAR_CARD_ROWS`] まで)。
    pub glowstick_card_songs: Vec<YearReportGlowstickSong>,

    /// その年に交換した P名刺の数 (会った記録の数)。
    pub exchanged_card_count: u32,
    /// 名刺を交換した公演 (多い順)。
    pub card_shows: Vec<YearReportCardShow>,
    /// 画像「〈年〉 年のぜんぶ」の中身。
    pub overview: YearOverview,
    /// SNS に貼る画像 (材料のあるものだけ、並べる順)。
    pub share_cards: Vec<YearShareCard>,
    /// 一度に選べる画像の数。
    pub share_max_cards: u32,
    /// 画像の下に入れるハッシュタグ (「#P活動報告2026」)。
    pub hashtag: String,
    /// 投稿の本文 (「#P活動報告2026 #アイドルライブDB」とアプリへのリンク)。
    pub share_text: String,
    /// 「ぜんぶ」の画面の題 (「2026 年のぜんぶ」)。
    pub detail_title: String,
    /// 「ぜんぶ」の画面の節 (材料のあるものだけ、並べる順)。
    pub detail_sections: Vec<YearDetailSection>,
}

/// 行の題で省くライブ名の頭。
const TITLE_PREFIXES: [&str; 2] = ["THE IDOLM@STER ", "THE IDOLM＠STER "];

/// 題から先頭の「THE IDOLM@STER 」を省く (残りが空なら省かない)。
fn short_title(title: &str) -> String {
    TITLE_PREFIXES
        .iter()
        .find_map(|p| title.strip_prefix(p))
        .map(str::trim_start)
        .filter(|rest| !rest.is_empty())
        .unwrap_or(title)
        .to_string()
}

/// 「4/25」「4/25–26」「4/30–5/1」(同じ年の 2 つの日付)。
fn date_range_label(first: &str, last: &str) -> String {
    let (m1, d1) = parse_month_day(first).unwrap_or((1, 1));
    let (m2, d2) = parse_month_day(last).unwrap_or((m1, d1));
    match (m1 == m2, d1 == d2) {
        (true, true) => format!("{m1}/{d1}"),
        (true, false) => format!("{m1}/{d1}–{d2}"),
        _ => format!("{m1}/{d1}–{m2}/{d2}"),
    }
}

/// 参加した公演 (古い順) を、同じライブごとに 1 行にまとめる。行は最初の公演の日の順。
///
/// - 日付: 最初と最後の公演の日の範囲。
/// - 題: 1 公演ならその公演の呼び名。2 公演以上ならライブ名 + 公演名の DAY を「・」で並べる。
///   DAY の無い公演や同じ DAY が重なる (昼・夜) なら公演の数 (「3 公演」)。
/// - 会場: 同じならそれ、違えば最初の公演の会場。
/// - 札: 全部配信なら「配信」、一部だけなら「一部配信」。
fn show_rows(
    snap: &Snapshot,
    year_shows: &[u32],
    is_local: &dyn Fn(u32) -> bool,
) -> Vec<YearReportShowRow> {
    let mut groups: Vec<(u32, Vec<u32>)> = Vec::new();
    for &show in year_shows {
        let event = snap.shows[show as usize].event;
        match groups.iter_mut().find(|(e, _)| *e == event) {
            Some((_, shows)) => shows.push(show),
            None => groups.push((event, vec![show])),
        }
    }
    groups
        .into_iter()
        .map(|(event, shows)| {
            let e = &snap.events[event as usize];
            let first = &snap.shows[shows[0] as usize];
            let last = &snap.shows[shows[shows.len() - 1] as usize];
            let named: Vec<(&str, &str)> = shows
                .iter()
                .map(|&s| (snap.shows[s as usize].name.as_str(), snap.shows[s as usize].date.as_str()))
                .collect();
            let title = shows_group_title(&e.name, &named);
            let local = shows.iter().filter(|&&s| is_local(s)).count();
            YearReportShowRow {
                event_id: e.id.clone(),
                show_ids: shows
                    .iter()
                    .map(|&s| snap.shows[s as usize].id.clone())
                    .collect(),
                date: first.date.clone(),
                date_label: date_range_label(&first.date, &last.date),
                title: short_title(&title),
                venue: first.venue.clone(),
                brand_id: show_brand(snap, shows[0]),
                stream_label: match local {
                    0 => Some(tr("配信").to_string()),
                    n if n < shows.len() => Some(tr("一部配信").to_string()),
                    _ => None,
                },
            }
        })
        .collect()
}

/// 公演ごとの参加形態。公演の印があればそれだけを見て、無い公演にだけ催しの印を効かせる。
///
/// 催しの印は「ライブ全体に参加」と付けていた頃の物で、形態を持たないものが多い (= 現地)。両方を
/// 合わせると、後から DAY ごとに「配信」と付け直した公演まで現地に数えてしまう。
fn attended_types(
    snap: &Snapshot,
    show_marks: &[AttendanceMarkRecord],
    event_marks: &[AttendanceMarkRecord],
) -> HashMap<u32, HashSet<String>> {
    let mut out: HashMap<u32, HashSet<String>> = HashMap::new();
    for m in show_marks {
        if let Some(&show) = snap.show_index_by_id.get(&m.entity_id) {
            out.entry(show)
                .or_default()
                .extend(attendance_types(m.attendance_type.as_deref()));
        }
    }
    let marked: HashSet<u32> = out.keys().copied().collect();
    for m in event_marks {
        if let Some(&e) = snap.event_index_by_id.get(&m.entity_id) {
            for &show in snap.shows_by_event[e as usize].iter().filter(|s| !marked.contains(s)) {
                out.entry(show)
                    .or_default()
                    .extend(attendance_types(m.attendance_type.as_deref()));
            }
        }
    }
    out.retain(|&show, _| is_real_live(snap, show));
    out
}

/// 画像と曲の一覧に出す短いライブ名。作品名を落とした残りが数字や「LIVE」で始まると、どのブランドの
/// 何回目か読めない (「14thLIVE」) ので、ブランドの短い名前を添える (「ミリオン 14thLIVE」)。
fn overview_title(snap: &Snapshot, event: u32) -> String {
    let e = &snap.events[event as usize];
    let short = event_short_name(&e.name);
    let bare = short != e.name
        && (short.starts_with(|c: char| c.is_ascii_digit()) || short.starts_with("LIVE"));
    match e.brand_id.as_deref().filter(|_| bare).and_then(|id| brand_prefix(snap, id)) {
        Some(brand) => format!("{brand} {short}"),
        None => short.to_string(),
    }
}

/// ライブ名の頭に添えるブランドの名前。
fn brand_prefix(snap: &Snapshot, brand_id: &str) -> Option<String> {
    match brand_id {
        "sc" => Some(tr("シャニマス").to_string()),
        "ml" | "cg" | "sidem" | "gakuen" => {
            snap.brands.iter().find(|b| b.id == brand_id).map(|b| b.short_name.clone())
        }
        _ => None,
    }
}

/// 「DAY1」「DAY1・2」。DAY で言えなければ公演の数 (「3 公演」)。1 公演で DAY が無ければ無し。
fn day_label(snap: &Snapshot, shows: &[u32]) -> Option<String> {
    let days: Vec<String> =
        shows.iter().filter_map(|&s| day_token(&snap.shows[s as usize].name)).collect();
    let distinct: HashSet<&String> = days.iter().collect();
    if days.len() == shows.len() && distinct.len() == days.len() {
        let numbers: Vec<&str> = days.iter().map(|d| d.trim_start_matches("DAY")).collect();
        return Some(format!("DAY{}", numbers.join(tr("・"))));
    }
    (shows.len() > 1).then(|| trf("{n} 公演", &[("n", &shows.len())]))
}

/// 会場の行を作る材料。
struct VenueRow {
    name: String,
    prefecture: Option<String>,
    count: u32,
    /// その会場で見たライブ (見た順、重複なし)。
    events: Vec<u32>,
}

/// 「東京都」「大阪府」「埼玉県」→「東京」「大阪」「埼玉」。「北海道」「京都」のように、そのままで
/// 都道府県の名前になっている物は削らない。
fn prefecture_stem(name: &str) -> &str {
    let t = name.trim();
    if PREFECTURES.iter().any(|(p, _)| *p == t) {
        return t;
    }
    t.strip_suffix('都')
        .or_else(|| t.strip_suffix('府'))
        .or_else(|| t.strip_suffix('県'))
        .unwrap_or(t)
}

/// 「東京都」「大阪府」「埼玉県」「北海道」→ JIS コード。スナップショットの会場は表示言語に
/// 置き換わっているので (「도쿄」「Tokyo」)、その表記でも引く。
fn prefecture_code(name: &str) -> Option<u8> {
    let stem = prefecture_stem(name);
    PREFECTURES
        .iter()
        .position(|(p, _)| *p == stem || display_name(NameKind::Venue, p) == stem)
        .map(|i| (i + 1) as u8)
}

fn parse_month_day(date: &str) -> Option<(u8, u8)> {
    let month = date.get(5..7)?.parse().ok()?;
    let day = date.get(8..10)?.parse().ok()?;
    Some((month, day))
}

/// 公演の披露 (setlist_items の添字)。
/// 音源再生の行 (DJ・BGM) は聴いた披露に数えない。
fn items_of(snap: &Snapshot, show: u32) -> impl Iterator<Item = u32> + '_ {
    snap.sung_items_by_show(show)
}

fn show_brand(snap: &Snapshot, show: u32) -> Option<String> {
    let event = snap.shows[show as usize].event as usize;
    snap.events[event].brand_id.clone()
}

/// 会った記録の日 (`YYYY-MM-DD`)。公演があれば公演の日、無ければ受け取った日時の JST の日。
fn meeting_day(m: &CardMeetingRecord) -> Option<String> {
    if let Some(date) = m.show_date.as_deref().filter(|d| d.len() >= 10) {
        return Some(date[..10].to_string());
    }
    chrono::DateTime::parse_from_rfc3339(&m.met_at)
        .ok()
        .map(|t| t.with_timezone(&jst()).format("%Y-%m-%d").to_string())
        .or_else(|| m.met_at.get(..10).map(str::to_string))
}

/// 多い順に並べ、順位を 1 つずつ振る (同数は `tie` の順)。
fn ranked<T>(
    mut rows: Vec<T>,
    count: impl Fn(&T) -> u32,
    tie: impl Fn(&T, &T) -> std::cmp::Ordering,
) -> Vec<T> {
    rows.sort_by(|a, b| count(b).cmp(&count(a)).then_with(|| tie(a, b)));
    rows
}

pub fn year_report(snap: &Snapshot, input: &YearReportInput) -> YearReport {
    let year = input.year;
    let year_prefix = format!("{year:04}-");
    let year_start = format!("{year:04}-01-01");
    let types = attended_types(snap, &input.show_marks, &input.event_marks);
    let is_local = |show: u32| {
        types
            .get(&show)
            .is_some_and(|t| t.contains(LOCAL_ATTENDANCE))
    };
    let by_date = |a: &u32, b: &u32| {
        let (sa, sb) = (&snap.shows[*a as usize], &snap.shows[*b as usize]);
        sa.date
            .cmp(&sb.date)
            .then(sa.sort_order.cmp(&sb.sort_order))
            .then_with(|| sa.id.cmp(&sb.id))
    };

    let mut year_shows: Vec<u32> = types
        .keys()
        .copied()
        .filter(|&s| {
            let date = snap.shows[s as usize].date.as_str();
            date.starts_with(&year_prefix) && date <= input.today.as_str()
        })
        .collect();
    year_shows.sort_by(by_date);
    let year_show_set: HashSet<u32> = year_shows.iter().copied().collect();
    let mut before: Vec<u32> = types
        .keys()
        .copied()
        .filter(|&s| snap.shows[s as usize].date.as_str() < year_start.as_str())
        .collect();
    before.sort_by(by_date);

    // ① 参加した公演
    let show_rows = show_rows(snap, &year_shows, &is_local);
    let show_count = year_shows.len() as u32;
    let local_count = year_shows.iter().filter(|&&s| is_local(s)).count() as u32;
    let stream_count = show_count - local_count;
    let shows_caption = match (local_count, stream_count) {
        (_, 0) => tr("公演 · すべて現地").to_string(),
        (0, _) => tr("公演 · すべて配信").to_string(),
        (l, s) => trf("公演 · 現地 {local} · 配信 {stream}", &[("local", &l), ("stream", &s)]),
    };
    let brand_ids: Vec<String> = {
        let year_brands: Vec<String> = year_shows
            .iter()
            .filter_map(|&s| show_brand(snap, s))
            .collect();
        let seen: HashSet<&str> = year_brands.iter().map(String::as_str).collect();
        let mut brands: Vec<&crate::domain::snapshot::Brand> = snap
            .brands
            .iter()
            .filter(|b| seen.contains(b.id.as_str()))
            .collect();
        brands.sort_by(|a, b| {
            a.sort_order
                .cmp(&b.sort_order)
                .then_with(|| a.id.cmp(&b.id))
        });
        brands.into_iter().map(|b| b.id.clone()).collect()
    };

    // ⑤ 行った会場 (現地だけ)
    let mut prefectures: Vec<YearReportPrefecture> = Vec::new();
    // 会場のキーと行。初めて行った順。
    let mut venue_rows: Vec<(String, VenueRow)> = Vec::new();
    for &show in year_shows.iter().filter(|&&s| is_local(s)) {
        let s = &snap.shows[show as usize];
        let venue = s
            .venue_id
            .as_deref()
            .and_then(|id| snap.venue_index_by_id.get(id))
            .map(|&v| &snap.venues[v as usize]);
        let key = venue.map(|v| v.id.clone()).or_else(|| s.venue.clone());
        if let Some(key) = key {
            let at = venue_rows.iter().position(|(k, _)| *k == key).unwrap_or_else(|| {
                let row = VenueRow {
                    name: venue
                        .map(|v| v.name.clone())
                        .or_else(|| s.venue.clone())
                        .unwrap_or_default(),
                    prefecture: venue
                        .and_then(|v| v.prefecture.as_deref())
                        .map(|p| p.trim().to_string()),
                    count: 0,
                    events: Vec::new(),
                };
                venue_rows.push((key, row));
                venue_rows.len() - 1
            });
            let row = &mut venue_rows[at].1;
            row.count += 1;
            if !row.events.contains(&s.event) {
                row.events.push(s.event);
            }
        }
        if let Some(name) = venue.and_then(|v| v.prefecture.as_deref()) {
            if let Some(code) = prefecture_code(name) {
                match prefectures.iter_mut().find(|p| p.code == code) {
                    Some(p) => p.count += 1,
                    None => prefectures.push(YearReportPrefecture {
                        code,
                        name: name.trim().to_string(),
                        count: 1,
                    }),
                }
            }
        }
    }
    let venue_count = venue_rows.len() as u32;
    let visited_hokkaido = prefectures.iter().any(|p| p.code == 1);
    let travel_title = match prefectures.len() {
        0 if venue_count == 0 => String::new(),
        0 => trf("{n} 会場へ", &[("n", &venue_count)]),
        1 => trf("{pref}の {n} 会場へ", &[("pref", &prefectures[0].name), ("n", &venue_count)]),
        n if visited_hokkaido => {
            trf("{n} 都道府県、{venues} 会場へ", &[("n", &n), ("venues", &venue_count)])
        }
        n => trf("{n} 都府県、{venues} 会場へ", &[("n", &n), ("venues", &venue_count)]),
    };
    // sort_by は安定なので、同数は初めて行った順のまま。
    venue_rows.sort_by_key(|(_, v)| std::cmp::Reverse(v.count));
    let venues: Vec<YearReportVenue> = venue_rows
        .into_iter()
        .enumerate()
        .map(|(i, (_, v))| YearReportVenue {
            rank: i as u32 + 1,
            name: v.name,
            prefecture_label: v.prefecture.as_deref().map(|p| prefecture_stem(p).to_string()),
            prefecture: v.prefecture,
            count: v.count,
            count_label: trf("{n}公演", &[("n", &v.count)]),
            shows_label: v
                .events
                .iter()
                .map(|&e| overview_title(snap, e))
                .collect::<Vec<_>>()
                .join(VENUE_SHOW_GAP),
        })
        .collect();

    // ④ 曲とアイドル
    let oshi: HashSet<u32> = input
        .oshi_idol_ids
        .iter()
        .filter_map(|id| snap.idol_index_by_id.get(id).copied())
        .collect();
    // 曲 → (回数, 初めて聴いた公演の順)。
    let mut song_counts: HashMap<u32, (u32, usize)> = HashMap::new();
    // アイドル → (歌唱メンバーに入っていた現地の公演の数, 曲の数)。配信で見ただけの公演は数えない。
    let mut idol_counts: HashMap<u32, (u32, u32)> = HashMap::new();
    for (order, &show) in year_shows.iter().enumerate() {
        let met_in_person = is_local(show);
        let mut idols_of_show: HashSet<u32> = HashSet::new();
        for item in items_of(snap, show) {
            let song = snap.setlist_items[item as usize].song;
            song_counts.entry(song).or_insert((0, order)).0 += 1;
            let performers = &snap.performers_by_item[item as usize];
            if !met_in_person {
                continue;
            }
            let distinct: HashSet<u32> = performers.iter().copied().collect();
            for idol in distinct {
                if !snap.idols[idol as usize].is_external {
                    idol_counts.entry(idol).or_default().1 += 1;
                    idols_of_show.insert(idol);
                }
            }
        }
        for idol in idols_of_show {
            idol_counts.entry(idol).or_default().0 += 1;
        }
    }
    let songs: Vec<YearReportSong> = ranked(
        song_counts.into_iter().collect::<Vec<_>>(),
        |(_, (n, _))| *n,
        |(sa, (_, oa)), (sb, (_, ob))| {
            oa.cmp(ob)
                .then_with(|| {
                    snap.songs[*sa as usize]
                        .title
                        .cmp(&snap.songs[*sb as usize].title)
                })
                .then(sa.cmp(sb))
        },
    )
    .into_iter()
    .enumerate()
    .map(|(i, (song, (count, _)))| {
        let s = &snap.songs[song as usize];
        YearReportSong {
            rank: i as u32 + 1,
            song_id: s.id.clone(),
            title: s.title.clone(),
            brand_id: s.brand_id.clone(),
            count,
            count_label: trf("{n} 回", &[("n", &count)]),
        }
    })
    .collect();
    let idols: Vec<YearReportIdol> = ranked(
        idol_counts.into_iter().collect::<Vec<_>>(),
        |(_, (shows, _))| *shows,
        |(a, (_, songs_a)), (b, (_, songs_b))| {
            let (ia, ib) = (&snap.idols[*a as usize], &snap.idols[*b as usize]);
            songs_b
                .cmp(songs_a)
                .then_with(|| ia.sort_order
                .unwrap_or(i64::MAX)
                .cmp(&ib.sort_order.unwrap_or(i64::MAX)))
                .then(a.cmp(b))
        },
    )
    .into_iter()
    .enumerate()
    .map(|(i, (idol, (count, _)))| {
        let d = &snap.idols[idol as usize];
        YearReportIdol {
            rank: i as u32 + 1,
            idol_id: d.id.clone(),
            name: d.name.clone(),
            short_name: idol_short_name(&d.name, d.given_name.as_deref(), d.nickname.as_deref())
                .to_string(),
            color: d.color.clone(),
            brand_id: d.brand_id.clone(),
            is_oshi: oshi.contains(&idol),
            count,
            count_label: trf("{n} 公演", &[("n", &count)]),
        }
    })
    .collect();
    // 曲の一覧: 現地の公演だけ。現地の公演が無い年だけ配信・LV の公演で数える。
    let in_person = local_count > 0;
    let song_shows: Vec<u32> =
        year_shows.iter().copied().filter(|&s| !in_person || is_local(s)).collect();
    let earlier: Vec<u32> = before.iter().copied().filter(|&s| !in_person || is_local(s)).collect();
    let year_songs = year_songs(snap, &SongFamilies::new(snap), &song_shows, &earlier, &oshi);
    let collected_songs = collected_rows(snap, &year_songs);
    let collected_song_count = collected_songs.len() as u32;
    // 公演 → 参加した公演の行、行 → 曲の一覧の頭。
    let events: Vec<(u32, Vec<u32>)> = show_rows
        .iter()
        .map(|r| {
            let shows: Vec<u32> =
                r.show_ids.iter().map(|id| snap.show_index_by_id[id]).collect();
            (snap.shows[shows[0] as usize].event, shows)
        })
        .collect();
    let row_of_show: HashMap<u32, usize> = events
        .iter()
        .enumerate()
        .flat_map(|(i, (_, shows))| shows.iter().map(move |&s| (s, i)))
        .collect();
    let heads: Vec<(String, String, String, Option<String>)> = show_rows
        .iter()
        .zip(&events)
        .map(|(r, (event, _))| {
            (
                r.event_id.clone(),
                r.date_label.clone(),
                overview_title(snap, *event),
                r.brand_id.clone(),
            )
        })
        .collect();
    let collected_groups = song_groups(
        year_songs.collected.iter().map(|c| c.show),
        &collected_songs,
        &row_of_show,
        &heads,
    );
    let debut_groups = song_groups(
        year_songs.debuts.iter().map(|d| d.show),
        &debut_rows(snap, &year_songs),
        &row_of_show,
        &heads,
    );
    let debut_count = year_songs.debuts.len() as u32;
    let comebacks = comeback_rows(snap, &year_songs, &|show| {
        let s = &snap.shows[show as usize];
        format!("{} {}", date_range_label(&s.date, &s.date), overview_title(snap, s.event))
    });
    let comeback_card_songs: Vec<YearReportComeback> =
        comebacks.iter().take(YEAR_COMEBACK_ROWS).cloned().collect();
    let collected_title = if in_person {
        tr("はじめて回収した曲")
    } else {
        tr("はじめて配信で聴いた曲")
    };

    // 使った金額 (全費目)
    let (expense_total, expenses) = if input.uses_ledger {
        let mut sums: HashMap<ExpenseCategory, i64> = HashMap::new();
        for e in input
            .expenses
            .iter()
            .filter(|e| e.date.starts_with(&year_prefix))
        {
            *sums.entry(e.category).or_default() += e.amount.max(0);
        }
        let mut lines: Vec<YearReportExpense> = expense_categories()
            .into_iter()
            .filter_map(|c| {
                let amount = sums.get(&c.category).copied().filter(|&a| a > 0)?;
                Some(YearReportExpense {
                    category: c.category,
                    label: c.label,
                    amount,
                    amount_label: format_yen(amount),
                })
            })
            .collect();
        // 安定な並べ替えなので、同額は費目の並び順のまま。
        lines.sort_by_key(|l| std::cmp::Reverse(l.amount));
        (Some(lines.iter().map(|l| l.amount).sum::<i64>()), lines)
    } else {
        (None, Vec::new())
    };

    // 折った UO
    let mut uo_by_song: HashMap<u32, (u32, u32)> = HashMap::new();
    for mark in &input.glowstick_marks {
        let Some(&item) = snap
            .setlist_item_index_by_id
            .get(mark.setlist_item_id.as_str())
        else {
            continue;
        };
        let row = &snap.setlist_items[item as usize];
        if !year_show_set.contains(&row.show) {
            continue;
        }
        let uo: u32 = glowstick_counts(mark.text_value.as_deref())
            .iter()
            .filter(|c| c.kind.key == UO_KEY)
            .map(|c| c.count)
            .sum();
        if uo > 0 {
            let e = uo_by_song.entry(row.song).or_default();
            e.0 += uo;
            e.1 += 1;
        }
    }
    let glowstick_total: u32 = uo_by_song.values().map(|(n, _)| n).sum();
    let glowstick_songs: Vec<YearReportGlowstickSong> = ranked(
        uo_by_song.into_iter().collect::<Vec<_>>(),
        |(_, (n, _))| *n,
        |(sa, (_, pa)), (sb, (_, pb))| {
            pb.cmp(pa)
                .then_with(|| {
                    snap.songs[*sa as usize]
                        .title
                        .cmp(&snap.songs[*sb as usize].title)
                })
                .then(sa.cmp(sb))
        },
    )
    .into_iter()
    .enumerate()
    .map(|(i, (song, (count, _)))| {
        let s = &snap.songs[song as usize];
        YearReportGlowstickSong {
            rank: i as u32 + 1,
            song_id: s.id.clone(),
            title: s.title.clone(),
            brand_id: s.brand_id.clone(),
            count,
        }
    })
    .collect();
    let glowstick_card_songs: Vec<YearReportGlowstickSong> = glowstick_songs
        .iter()
        .take(YEAR_CARD_ROWS)
        .cloned()
        .collect();

    // 交換した P名刺
    // 同じ人の名刺を同じ機会 (公演、公演が無ければ JST の日) に読み直した記録は 1 枚に畳む。
    let mut seen_meetings: HashSet<(String, String)> = HashSet::new();
    let mut per_show: HashMap<u32, u32> = HashMap::new();
    let mut unlinked = 0u32;
    for m in &input.card_meetings {
        let Some(day) = meeting_day(m).filter(|d| d.starts_with(&year_prefix)) else {
            continue;
        };
        let show = m
            .show_id
            .as_deref()
            .and_then(|id| snap.show_index_by_id.get(id))
            .copied();
        let occasion = show.map(|s| format!("show:{s}")).unwrap_or(day);
        if !seen_meetings.insert((m.card_id.clone(), occasion)) {
            continue;
        }
        match show {
            Some(show) => *per_show.entry(show).or_default() += 1,
            None => unlinked += 1,
        }
    }
    let exchanged_card_count = per_show.values().sum::<u32>() + unlinked;
    let mut card_shows: Vec<YearReportCardShow> = ranked(
        per_show.into_iter().collect::<Vec<_>>(),
        |(_, n)| *n,
        |(a, _), (b, _)| by_date(a, b),
    )
    .into_iter()
    .map(|(show, count)| {
        let s = &snap.shows[show as usize];
        YearReportCardShow {
            rank: 0,
            show_id: s.id.clone(),
            title: show_title(snap, &s.id).unwrap_or_else(|| s.name.clone()),
            brand_id: show_brand(snap, show),
            count,
        }
    })
    .collect();
    // 公演に紐づかない受け取り (名刺ファイル・リンク・紙) は 1 行にまとめて数の順に入れる
    // (見出しの枚数と行の合計を揃える)。
    if unlinked > 0 {
        let at = card_shows
            .iter()
            .position(|c| c.count < unlinked)
            .unwrap_or(card_shows.len());
        card_shows.insert(
            at,
            YearReportCardShow {
                rank: 0,
                show_id: String::new(),
                title: tr(CARDS_WITHOUT_SHOW).into(),
                brand_id: None,
                count: unlinked,
            },
        );
    }
    for (i, c) in card_shows.iter_mut().enumerate() {
        c.rank = i as u32 + 1;
    }

    // 画像「〈年〉 年のぜんぶ」
    let (layout, comeback_count) = overview_layout(
        show_rows.len(),
        !year_songs.debuts.is_empty(),
        year_songs.comebacks.len(),
    );
    let overview_song = |root: u32, note: Option<String>| {
        let s = &snap.songs[root as usize];
        YearOverviewSong { title: s.title.clone(), brand_id: s.brand_id.clone(), note }
    };
    let shown_comebacks = &year_songs.comebacks[..comeback_count];
    let named: HashSet<u32> = year_songs
        .debuts
        .iter()
        .map(|d| d.root)
        .chain(shown_comebacks.iter().map(|c| c.root))
        .collect();
    let figure = |label: Option<&str>, value: u32, unit: &str| YearOverviewFigure {
        label: label.map(Into::into),
        value: value.to_string(),
        unit: unit.into(),
    };
    let mut figures = Vec::new();
    if local_count > 0 {
        figures.push(figure(Some(tr("現地")), local_count, tr("公演")));
    }
    if stream_count > 0 {
        figures.push(figure(Some(tr("配信")), stream_count, tr("公演")));
    }
    if venue_count > 0 {
        figures.push(figure(None, venue_count, tr("会場")));
    }
    if collected_song_count > 0 {
        let label = if in_person { tr("はじめて回収") } else { collected_title };
        figures.push(figure(Some(label), collected_song_count, tr("曲")));
    }
    let overview = YearOverview {
        figures,
        rows: show_rows
            .iter()
            .zip(&events)
            .zip(&heads)
            .map(|((r, (_, shows)), head)| YearOverviewRow {
                date_label: r.date_label.clone(),
                title: head.2.clone(),
                day_label: day_label(snap, shows),
                venue: r.venue.clone(),
                brand_id: r.brand_id.clone(),
                stream_label: r.stream_label.clone(),
            })
            .collect(),
        layout,
        debut_title: if in_person {
            tr("初披露を生で見た曲")
        } else {
            tr("初披露を配信で見た曲")
        }
        .into(),
        debut_order: pick_order(
            &year_songs
                .debuts
                .iter()
                .map(|d| (snap.shows[d.show as usize].event, d.is_oshi))
                .collect::<Vec<_>>(),
        ),
        debuts: year_songs.debuts.iter().map(|d| overview_song(d.root, None)).collect(),
        comeback_title: tr("久しぶりに歌われた曲").into(),
        comebacks: shown_comebacks
            .iter()
            .map(|c| overview_song(c.root, Some(c.label.clone())))
            .collect(),
        collected: year_songs
            .collected
            .iter()
            .filter(|c| !named.contains(&c.root))
            .map(|c| overview_song(c.root, None))
            .collect(),
        song_unit: tr("曲").into(),
    };

    // 画像と「ぜんぶ」の見出し
    let is_empty = show_count == 0;
    let region_unit = if visited_hokkaido {
        tr("都道府県")
    } else {
        tr("都府県")
    };
    let money_total = expense_total.filter(|&t| t > 0);
    let yen = |amount: i64| format_yen(amount).trim_start_matches('¥').to_string();
    let card = |kind, title: &str, value: String, unit: &str| YearShareCard {
        kind,
        title: title.into(),
        value,
        unit: unit.into(),
    };
    let detail_title = trf("{year} 年のぜんぶ", &[("year", &year)]);
    let mut share_cards = Vec::new();
    if !is_empty {
        share_cards.push(card(
            YearShareCardKind::Overview,
            &detail_title,
            show_count.to_string(),
            tr("公演"),
        ));
        if collected_song_count > 0 {
            share_cards.push(card(
                YearShareCardKind::Collected,
                collected_title,
                collected_song_count.to_string(),
                tr("曲"),
            ));
        }
        if debut_count > 0 {
            share_cards.push(card(
                YearShareCardKind::Debuts,
                &overview.debut_title,
                debut_count.to_string(),
                tr("曲"),
            ));
        }
        if !comebacks.is_empty() {
            share_cards.push(card(
                YearShareCardKind::Comebacks,
                &overview.comeback_title,
                comebacks.len().to_string(),
                tr("曲"),
            ));
        }
        if !prefectures.is_empty() {
            share_cards.push(card(
                YearShareCardKind::Travel,
                &trf("遠征した{region}", &[("region", &region_unit)]),
                prefectures.len().to_string(),
                region_unit,
            ));
        }
        if glowstick_total > 0 {
            share_cards.push(card(
                YearShareCardKind::Glowsticks,
                tr("折った UO"),
                glowstick_total.to_string(),
                tr("本"),
            ));
        }
        if let Some(total) = money_total {
            share_cards.push(card(
                YearShareCardKind::Money,
                tr("使った金額"),
                yen(total),
                tr("円"),
            ));
        }
    }
    let section = |kind, title: &str, value: String, unit: &str| YearDetailSection {
        kind,
        title: title.into(),
        value,
        unit: unit.into(),
    };
    let mut detail_sections = Vec::new();
    if !is_empty {
        detail_sections.push(section(
            YearDetailKind::Shows,
            tr("参加した公演"),
            show_count.to_string(),
            tr("公演"),
        ));
        if !songs.is_empty() {
            detail_sections.push(section(
                YearDetailKind::Songs,
                tr("参加した公演で歌われた曲"),
                songs.len().to_string(),
                tr("曲"),
            ));
        }
        if !idols.is_empty() {
            detail_sections.push(section(
                YearDetailKind::Idols,
                tr("現地の公演で歌ったアイドル"),
                idols.len().to_string(),
                tr("人"),
            ));
        }
        if let Some(total) = money_total {
            detail_sections.push(section(
                YearDetailKind::Money,
                tr("使った金額"),
                yen(total),
                tr("円"),
            ));
        }
        if !venues.is_empty() {
            detail_sections.push(section(
                YearDetailKind::Venues,
                tr("行った会場"),
                venues.len().to_string(),
                tr("会場"),
            ));
        }
        if glowstick_total > 0 {
            detail_sections.push(section(
                YearDetailKind::Glowsticks,
                tr("折った UO"),
                glowstick_total.to_string(),
                tr("本"),
            ));
        }
        if exchanged_card_count > 0 {
            detail_sections.push(section(
                YearDetailKind::Cards,
                tr("交換した P名刺"),
                exchanged_card_count.to_string(),
                tr("枚"),
            ));
        }
        if collected_song_count > 0 {
            detail_sections.push(section(
                YearDetailKind::Collected,
                collected_title,
                collected_song_count.to_string(),
                tr("曲"),
            ));
        }
    }

    let mut pages = Vec::new();
    if !is_empty {
        pages.push(YearReportPage::Shows);
        if collected_song_count > 0 {
            pages.push(YearReportPage::Collected);
        }
        if debut_count > 0 {
            pages.push(YearReportPage::Debuts);
        }
        if !comebacks.is_empty() {
            pages.push(YearReportPage::Comebacks);
        }
        if venue_count > 0 {
            pages.push(YearReportPage::Travel);
        }
        if money_total.is_some() {
            pages.push(YearReportPage::Money);
        }
        pages.push(YearReportPage::Share);
    }

    let name = input.name.trim();
    let hashtag = format!("#P活動報告{year}");
    YearReport {
        year,
        is_empty,
        pages,
        imprint: trf("P 活動報告 · {year}", &[("year", &year)]),
        name: (!name.is_empty()).then(|| name.to_string()),
        brand_ids,
        show_rows,
        show_count,
        local_count,
        stream_count,
        shows_title: trf("{year} 年に参加した公演", &[("year", &year)]),
        shows_caption,
        prefectures,
        venue_count,
        travel_title,
        venues,
        songs,
        idols,
        collected_title: collected_title.into(),
        collected_note: in_person.then(|| tr("現地の公演で歌われた分だけ").to_string()),
        collected_songs,
        collected_song_count,
        collected_groups,
        debut_groups,
        debut_count,
        comebacks,
        comeback_card_songs,
        expense_total,
        expense_total_label: money_total.map(yen),
        expenses,
        glowstick_total,
        glowstick_songs,
        glowstick_card_songs,
        exchanged_card_count,
        card_shows,
        overview,
        share_cards,
        share_max_cards: YEAR_SHARE_MAX_CARDS,
        share_text: format!("{hashtag} {HASHTAG}\n{WEB_ORIGIN}/"),
        hashtag,
        detail_title,
        detail_sections,
    }
}

/// 参加した公演のある年 (新しい順)。過去の年の報告を開く入口に使う。
pub fn year_report_years(
    snap: &Snapshot,
    show_marks: &[AttendanceMarkRecord],
    event_marks: &[AttendanceMarkRecord],
    today: &str,
) -> Vec<u16> {
    let this_year: u16 = today.get(0..4).and_then(|y| y.parse().ok()).unwrap_or(0);
    let mut years: Vec<u16> = attended_types(snap, show_marks, event_marks)
        .keys()
        .filter(|&&s| snap.shows[s as usize].date.as_str() <= today)
        .filter_map(|&s| snap.shows[s as usize].date.get(0..4)?.parse().ok())
        .filter(|&y| y <= this_year)
        .collect();
    years.sort_unstable_by(|a, b| b.cmp(a));
    years.dedup();
    years
}

/// P名刺の画面とスケジュールに「今年の P 活動報告」を出す年。12 月は今年、1 月は去年 (年が明けても
/// しばらく開けるように)。ほかの月は出さない (過去の年は [`year_report_years`] から開く)。
pub fn year_report_offer_year(today: &str) -> Option<u16> {
    let year: u16 = today.get(0..4)?.parse().ok()?;
    let month: u8 = today.get(5..7)?.parse().ok()?;
    match month {
        12 => Some(year),
        1 => year.checked_sub(1),
        _ => None,
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::domain::ledger::ExpenseCategory;
    use crate::test_support::bundle_snapshot;

    fn mark(id: &str, t: Option<&str>) -> AttendanceMarkRecord {
        AttendanceMarkRecord {
            entity_id: id.into(),
            attendance_type: t.map(Into::into),
        }
    }

    fn input(year: u16, show_marks: Vec<AttendanceMarkRecord>) -> YearReportInput {
        YearReportInput {
            year,
            today: "9999-12-31".into(),
            name: "ふがP".into(),
            show_marks,
            event_marks: vec![],
            oshi_idol_ids: vec![],
            uses_ledger: false,
            expenses: vec![],
            glowstick_marks: vec![],
            card_meetings: vec![],
        }
    }

    /// 同じ年のリアルライブで、会場に都道府県があり、セトリのある公演を n 個 (古い順)。
    fn shows_in_a_year(n: usize) -> (u16, Vec<String>) {
        let snap = bundle_snapshot();
        let mut by_year: HashMap<String, Vec<u32>> = HashMap::new();
        for (i, s) in snap.shows.iter().enumerate() {
            let i = i as u32;
            let has_pref = s
                .venue_id
                .as_deref()
                .and_then(|id| snap.venue_index_by_id.get(id))
                .and_then(|&v| snap.venues[v as usize].prefecture.as_deref())
                .and_then(prefecture_code)
                .is_some();
            if is_real_live(&snap, i)
                && has_pref
                && !snap.setlist_items_by_show[i as usize].is_empty()
            {
                by_year.entry(s.date[0..4].to_string()).or_default().push(i);
            }
        }
        let (year, mut shows) = by_year
            .into_iter()
            .filter(|(_, v)| v.len() >= n)
            .max_by_key(|(y, _)| y.clone())
            .unwrap();
        shows.sort_by_key(|&s| snap.shows[s as usize].date.clone());
        (
            year.parse().unwrap(),
            shows
                .into_iter()
                .take(n)
                .map(|s| snap.shows[s as usize].id.clone())
                .collect(),
        )
    }

    #[test]
    fn prefecture_names_map_to_jis_codes() {
        assert_eq!(prefecture_code("北海道"), Some(1));
        assert_eq!(prefecture_code("東京都"), Some(13));
        assert_eq!(prefecture_code("京都府"), Some(26));
        assert_eq!(prefecture_code("大阪府"), Some(27));
        assert_eq!(prefecture_code("埼玉県"), Some(11));
        assert_eq!(prefecture_code("沖縄県"), Some(47));
        assert_eq!(prefecture_code("ソウル"), None);
    }

    #[test]
    fn counts_local_and_stream_and_pages() {
        let snap = bundle_snapshot();
        let (year, ids) = shows_in_a_year(3);
        let marks = vec![
            mark(&ids[0], None),
            mark(&ids[1], Some("live,stream")),
            mark(&ids[2], Some("stream")),
        ];
        let r = year_report(&snap, &input(year, marks));
        assert!(!r.is_empty);
        assert_eq!((r.show_count, r.local_count, r.stream_count), (3, 2, 1));
        assert_eq!(r.shows_caption, "公演 · 現地 2 · 配信 1");
        let mut listed: Vec<String> = r
            .show_rows
            .iter()
            .flat_map(|row| row.show_ids.clone())
            .collect();
        listed.sort();
        let mut expected = ids.clone();
        expected.sort();
        assert_eq!(listed, expected);
        // 配信だけの公演の会場は遠征に入れない。
        assert!(r.venue_count >= 1 && r.venue_count <= 2);
        assert!(!r.prefectures.is_empty());
        assert_eq!(r.pages.first(), Some(&YearReportPage::Shows));
        assert_eq!(r.pages.last(), Some(&YearReportPage::Share));
        assert!(r.pages.contains(&YearReportPage::Travel));
        assert_eq!(r.name.as_deref(), Some("ふがP"));
        assert_eq!(r.imprint, format!("P 活動報告 · {year}"));
        // 使った金額は収支を付けている人だけ。
        assert_eq!(r.expense_total, None);
        assert!(!r.pages.contains(&YearReportPage::Money));
        assert!(!r
            .share_cards
            .iter()
            .any(|c| c.kind == YearShareCardKind::Money));
        assert!(r.collected_song_count > 0);
        assert!(r.pages.contains(&YearReportPage::Collected));
        assert_eq!(
            r.share_cards.first().map(|c| c.kind),
            Some(YearShareCardKind::Overview)
        );
        assert_eq!(r.share_cards[0].value, "3");
        assert_eq!(r.detail_title, format!("{year} 年のぜんぶ"));
        assert!(r
            .share_text
            .starts_with(&format!("#P活動報告{year} #アイドルライブDB")));
    }

    #[test]
    fn other_years_and_stream_only_years() {
        let snap = bundle_snapshot();
        let (year, ids) = shows_in_a_year(1);
        assert!(year_report(&snap, &input(year + 1, vec![mark(&ids[0], None)])).is_empty);
        let r = year_report(&snap, &input(year, vec![mark(&ids[0], Some("stream"))]));
        assert_eq!(r.shows_caption, "公演 · すべて配信");
        assert!(!r.pages.contains(&YearReportPage::Travel));
        // 現地の公演が無い年は、配信で聴いた曲を配信の題で出す (回収とは呼ばない)。
        assert!(r.collected_song_count > 0);
        assert_eq!(r.collected_title, "はじめて配信で聴いた曲");
        assert_eq!(r.collected_note, None);
        assert_eq!(r.overview.debut_title, "初披露を配信で見た曲");
        let labels: Vec<_> = r.overview.figures.iter().map(|f| f.label.as_deref()).collect();
        assert_eq!(labels, vec![Some("配信"), Some("はじめて配信で聴いた曲")]);
        assert!(!r.share_cards.iter().any(|c| c.title.contains("回収")));
        assert!(!r.detail_sections.iter().any(|c| c.title.contains("回収")));
    }

    /// 曲の一覧は、配信の公演を足しても現地の公演だけの年と同じになる。
    #[test]
    fn stream_shows_do_not_mix_into_the_song_lists() {
        let snap = bundle_snapshot();
        let (year, ids) = shows_in_a_year(6);
        let local_only = year_report(
            &snap,
            &input(year, ids[..3].iter().map(|id| mark(id, None)).collect()),
        );
        let mixed = year_report(
            &snap,
            &input(
                year,
                ids.iter()
                    .enumerate()
                    .map(|(i, id)| mark(id, (i >= 3).then_some("stream")))
                    .collect(),
            ),
        );
        assert_eq!((mixed.local_count, mixed.stream_count), (3, 3));
        assert_eq!(mixed.collected_songs, local_only.collected_songs);
        assert_eq!(mixed.collected_title, "はじめて回収した曲");
        assert_eq!(mixed.collected_note.as_deref(), Some("現地の公演で歌われた分だけ"));
        assert_eq!(mixed.overview.debuts, local_only.overview.debuts);
        assert_eq!(mixed.overview.debut_title, "初披露を生で見た曲");
        // 参加した公演の行には配信も出る。
        let shows: usize = mixed.show_rows.iter().map(|r| r.show_ids.len()).sum();
        assert_eq!(shows, 6);
        assert!(mixed.overview.rows.iter().any(|r| r.stream_label.is_some()));
    }

    /// 催しの古い印 (形態なし = 現地) が残っていても、公演に付けた「配信」を現地に数えない。
    #[test]
    fn a_show_mark_wins_over_the_mark_of_its_event() {
        let snap = bundle_snapshot();
        let (year, _, ids) = two_day_event();
        let event = snap.shows[snap.show_index_by_id[&ids[0]] as usize].event;
        let event_id = snap.events[event as usize].id.clone();
        let r = year_report(
            &snap,
            &YearReportInput {
                event_marks: vec![mark(&event_id, None)],
                ..input(year, vec![mark(&ids[0], Some("stream")), mark(&ids[1], Some("stream"))])
            },
        );
        assert_eq!((r.local_count, r.stream_count), (0, 2));
        // 公演の印が無い DAY には、催しの印が効く。
        let r = year_report(
            &snap,
            &YearReportInput {
                event_marks: vec![mark(&event_id, None)],
                ..input(year, vec![mark(&ids[0], Some("stream"))])
            },
        );
        assert_eq!((r.local_count, r.stream_count), (1, 1));
    }

    /// 前の年までに現地で聴いた曲は「はじめて」に入らない。配信で聴いただけの曲は入る。
    #[test]
    fn songs_collected_in_earlier_years_are_left_out() {
        let snap = bundle_snapshot();
        let (year, ids) = shows_in_a_year(1);
        let show = snap.show_index_by_id[&ids[0]];
        let songs: HashSet<u32> = snap
            .sung_items_by_show(show)
            .map(|i| snap.setlist_items[i as usize].song)
            .collect();
        // 前の年に、この公演の曲を歌った公演を探す。
        let earlier = (0..snap.shows.len() as u32)
            .find(|&s| {
                snap.shows[s as usize].date.as_str() < format!("{year}-01-01").as_str()
                    && is_real_live(&snap, s)
                    && snap
                        .sung_items_by_show(s)
                        .any(|i| songs.contains(&snap.setlist_items[i as usize].song))
            })
            .map(|s| snap.shows[s as usize].id.clone())
            .expect("前の年にも歌われた曲がある");
        let count = |t: Option<&str>| {
            let marks = vec![mark(&ids[0], None), mark(&earlier, t)];
            year_report(&snap, &input(year, marks)).collected_song_count
        };
        let alone = year_report(&snap, &input(year, vec![mark(&ids[0], None)]));
        assert!(count(None) < alone.collected_song_count);
        assert_eq!(count(Some("stream")), alone.collected_song_count);
    }

    /// 初披露と「◯年ぶり」は、その公演より前の披露だけから決まる。
    #[test]
    fn debuts_and_comebacks_match_the_setlist() {
        let snap = bundle_snapshot();
        let families = SongFamilies::new(&snap);
        let (year, ids) = shows_in_a_year(12);
        let marks = ids.iter().map(|id| mark(id, None)).collect();
        let r = year_report(&snap, &input(year, marks));
        let date_of = |item: u32| {
            snap.shows[snap.setlist_items[item as usize].show as usize].date.as_str()
        };
        let mut debut_titles: Vec<&str> = Vec::new();
        for id in &ids {
            let show = snap.show_index_by_id[id];
            let date = snap.shows[show as usize].date.as_str();
            for item in snap.sung_items_by_show(show) {
                let root = families.root_of[snap.setlist_items[item as usize].song as usize];
                let earlier = families
                    .counted_members(root)
                    .into_iter()
                    .flat_map(|s| snap.setlist_items_by_song[s as usize].iter().copied())
                    .any(|i| date_of(i) < date);
                let title = snap.songs[root as usize].title.as_str();
                if !earlier {
                    debut_titles.push(title);
                }
            }
        }
        for d in &r.overview.debuts {
            assert!(debut_titles.contains(&d.title.as_str()), "{}", d.title);
        }
        // 曲が 1 つも漏れず、同じ曲が 2 度出ない。
        let shown: HashSet<&str> = r.overview.debuts.iter().map(|d| d.title.as_str()).collect();
        assert!(debut_titles.iter().all(|t| shown.contains(t)));
        assert!(r.overview.comebacks.iter().all(|c| c.note.is_some()));
        assert!(r.overview.comebacks.len() <= 5);
    }

    /// 回収した曲のページは、画像の数と同じ曲を、ライブごとに過不足なく並べる。
    #[test]
    fn collected_groups_hold_every_song_once() {
        let snap = bundle_snapshot();
        let (year, ids) = shows_in_a_year(8);
        let r = year_report(&snap, &input(year, ids.iter().map(|id| mark(id, None)).collect()));
        let grouped: Vec<_> = r.collected_groups.iter().flat_map(|g| g.songs.clone()).collect();
        assert_eq!(grouped.len() as u32, r.collected_song_count);
        let ids: HashSet<&str> = grouped.iter().map(|s| s.song_id.as_str()).collect();
        assert_eq!(ids.len(), grouped.len());
        for g in &r.collected_groups {
            assert!(!g.songs.is_empty());
            let mut listed: Vec<u32> = g.jackets.iter().flat_map(|j| j.songs.clone()).collect();
            listed.sort_unstable();
            assert_eq!(listed, (0..g.songs.len() as u32).collect::<Vec<_>>());
            assert_eq!(g.count_label, format!("{} 曲", g.songs.len()));
        }
    }

    /// 初披露・久しぶり・会場のページは、画像「ぜんぶ」と同じ曲と、同じ公演の数を出す。
    #[test]
    fn debut_comeback_and_venue_pages_hold_everything() {
        let snap = bundle_snapshot();
        let (year, ids) = shows_in_a_year(12);
        let r = year_report(&snap, &input(year, ids.iter().map(|id| mark(id, None)).collect()));
        let titles: Vec<&str> =
            r.debut_groups.iter().flat_map(|g| &g.songs).map(|s| s.title.as_str()).collect();
        assert_eq!(titles.len() as u32, r.debut_count);
        assert_eq!(titles.len(), r.overview.debuts.len());
        assert!(r.overview.debuts.iter().all(|d| titles.contains(&d.title.as_str())));

        assert!(r.comeback_card_songs.len() <= YEAR_COMEBACK_ROWS);
        assert_eq!(r.comeback_card_songs[..], r.comebacks[..r.comeback_card_songs.len()]);
        for (c, o) in r.comebacks.iter().zip(&r.overview.comebacks) {
            assert_eq!((c.title.as_str(), Some(c.since_label.as_str())), (o.title.as_str(), o.note.as_deref()));
        }
        for c in &r.comebacks {
            assert!(c.previous_label.starts_with("前は ") && !c.previous_label.contains(" 0 "), "{c:?}");
            assert!(c.show_label.contains('/'), "{c:?}");
        }
        assert_eq!(r.pages.contains(&YearReportPage::Debuts), r.debut_count > 0);
        assert_eq!(r.pages.contains(&YearReportPage::Comebacks), !r.comebacks.is_empty());

        assert_eq!(r.venues.len() as u32, r.venue_count);
        assert!(r.venues.iter().map(|v| v.count).sum::<u32>() <= r.local_count);
        for v in &r.venues {
            assert!(!v.shows_label.is_empty(), "{v:?}");
            assert_eq!(v.count_label, format!("{}公演", v.count));
            assert!(!v.prefecture_label.as_deref().unwrap_or("").ends_with('県'), "{v:?}");
        }
    }

    #[test]
    fn prefecture_names_lose_only_the_suffix() {
        for (full, short) in
            [("東京都", "東京"), ("大阪府", "大阪"), ("埼玉県", "埼玉"), ("北海道", "北海道"), ("京都府", "京都"), ("京都", "京都")]
        {
            assert_eq!(prefecture_stem(full), short);
        }
    }

    /// 会場の都道府県は表示言語に置き換わっている。地図の升はどの言語でも灯る。
    #[test]
    fn prefectures_are_found_in_every_display_language() {
        assert_eq!(prefecture_code("京都"), Some(26));
        assert_eq!(prefecture_code("大阪府"), Some(27));
        assert_eq!(prefecture_code("ソウル"), None);
        crate::domain::display_language::tests::in_korean(|| {
            assert_eq!(prefecture_code("도쿄"), Some(13));
            assert_eq!(prefecture_code("홋카이도"), Some(1));
        });
    }

    /// 画像の公演の行: 作品名を落とし、数字だけで始まる名前にはブランドを添える。
    #[test]
    fn overview_rows_name_the_brand_when_the_title_is_bare() {
        let snap = bundle_snapshot();
        let title = |part: &str| {
            let event = snap.events.iter().position(|e| e.name.contains(part));
            overview_title(&snap, event.unwrap_or_else(|| panic!("{part}")) as u32)
        };
        assert!(title("MILLION LIVE! 11thLIVE").starts_with("ミリオン 11thLIVE"));
        assert!(!title("ふたごぼしのつばさ").starts_with("THE IDOLM@STER"));
        let (year, _, ids) = two_day_event();
        let row = |marks| year_report(&snap, &input(year, marks)).overview.rows[0].clone();
        let both = row(vec![mark(&ids[0], None), mark(&ids[1], None)]);
        assert_eq!(both.day_label.as_deref(), Some("DAY1・2"));
        assert_eq!(row(vec![mark(&ids[1], None)]).day_label.as_deref(), Some("DAY2"));
    }

    #[test]
    fn money_counts_every_category_of_the_year() {
        let snap = bundle_snapshot();
        let (year, ids) = shows_in_a_year(1);
        let e = |date: String, category, amount| ExpenseEntry {
            id: format!("{date}{amount}"),
            date,
            category,
            amount,
            show_id: None,
            event_id: None,
            show_label: None,
            note: None,
        };
        let r = year_report(
            &snap,
            &YearReportInput {
                uses_ledger: true,
                expenses: vec![
                    e(format!("{year}-03-01"), ExpenseCategory::Transport, 12_000),
                    e(format!("{year}-03-02"), ExpenseCategory::Transport, 3_000),
                    e(format!("{year}-03-01"), ExpenseCategory::Lodging, 8_000),
                    e(format!("{year}-03-01"), ExpenseCategory::Goods, 25_000),
                    e(
                        format!("{}-03-01", year - 1),
                        ExpenseCategory::Transport,
                        9_000,
                    ),
                ],
                ..input(year, vec![mark(&ids[0], None)])
            },
        );
        assert_eq!(r.expense_total, Some(48_000));
        assert_eq!(r.expense_total_label.as_deref(), Some("48,000"));
        assert!(r.pages.contains(&YearReportPage::Money));
        assert_eq!(
            r.expenses
                .iter()
                .map(|l| (l.label.as_str(), l.amount_label.as_str()))
                .collect::<Vec<_>>(),
            vec![
                ("グッズ代", "¥25,000"),
                ("交通費", "¥15,000"),
                ("宿代", "¥8,000")
            ]
        );
        let money = r
            .share_cards
            .iter()
            .find(|c| c.kind == YearShareCardKind::Money)
            .unwrap();
        assert_eq!(
            (money.value.as_str(), money.unit.as_str()),
            ("48,000", "円")
        );
        // 帳簿を付けていても、その年に 1 円も無ければ出さない。
        let none = year_report(
            &snap,
            &YearReportInput {
                uses_ledger: true,
                ..input(year, vec![mark(&ids[0], None)])
            },
        );
        assert!(!none
            .share_cards
            .iter()
            .any(|c| c.kind == YearShareCardKind::Money));
    }

    #[test]
    fn songs_and_idols_are_ranked_one_by_one() {
        let snap = bundle_snapshot();
        let (year, ids) = shows_in_a_year(4);
        let r = year_report(
            &snap,
            &input(year, ids.iter().map(|id| mark(id, None)).collect()),
        );
        assert_eq!(
            r.songs.iter().map(|s| s.rank).collect::<Vec<_>>(),
            (1..=r.songs.len() as u32).collect::<Vec<_>>()
        );
        assert!(r.songs.windows(2).all(|w| w[0].count >= w[1].count));
        assert!(r.songs.iter().all(|s| s.count_label == format!("{} 回", s.count)));
        assert!(!r.idols.is_empty());
        assert!(r.idols.windows(2).all(|w| w[0].count >= w[1].count));
        assert!(r
            .idols
            .iter()
            .all(|i| !snap.idols[snap.idol_index_by_id[&i.idol_id] as usize].is_external));
        // アイドルの数 = 歌唱メンバーに入っていた公演の数 (曲の数ではない)。
        let shows_of = |idol_id: &str| {
            let idol = snap.idol_index_by_id[idol_id];
            ids.iter()
                .filter(|id| {
                    snap.sung_items_by_show(snap.show_index_by_id[*id])
                        .any(|item| snap.performers_by_item[item as usize].contains(&idol))
                })
                .count() as u32
        };
        for i in &r.idols {
            assert_eq!(i.count, shows_of(&i.idol_id), "{}", i.name);
            assert!(i.count as usize <= ids.len());
        }
        let top = &r.idols[0];
        // 担当にすると札が付く。
        let with_oshi = year_report(
            &snap,
            &YearReportInput {
                oshi_idol_ids: vec![top.idol_id.clone()],
                ..input(year, ids.iter().map(|id| mark(id, None)).collect())
            },
        );
        assert!(with_oshi.idols[0].is_oshi);
        assert_eq!(top.count_label, format!("{} 公演", top.count));
    }

    /// アイドルの数は現地だけ。配信・LV で見た公演の歌唱メンバーは順位にも回数にも入らない。
    #[test]
    fn idols_are_counted_only_at_local_shows() {
        let snap = bundle_snapshot();
        let (year, ids) = shows_in_a_year(4);
        let marks = vec![
            mark(&ids[0], None),
            mark(&ids[1], Some("live,stream")),
            mark(&ids[2], Some("stream")),
            mark(&ids[3], Some("live_viewing")),
        ];
        let r = year_report(&snap, &input(year, marks));
        let local_only = year_report(
            &snap,
            &input(year, vec![mark(&ids[0], None), mark(&ids[1], None)]),
        );
        assert_eq!((r.local_count, r.stream_count), (2, 2));
        assert!(!r.idols.is_empty());
        assert_eq!(r.idols, local_only.idols);
        // 「ぜんぶ」の数も同じ順位から出る。
        let section = |r: &YearReport| {
            r.detail_sections
                .iter()
                .find(|s| s.kind == YearDetailKind::Idols)
                .cloned()
        };
        assert!(section(&r).is_some());
        assert_eq!(section(&r), section(&local_only));
        // 参加した公演で歌われた曲は配信の公演も数える。
        assert!(r.songs.len() >= local_only.songs.len());
    }

    /// 現地の公演が無い年: アイドルの節は出さず、ほかのページは空にならない。
    #[test]
    fn stream_only_year_has_no_idol_section_but_keeps_the_rest() {
        let snap = bundle_snapshot();
        let (year, ids) = shows_in_a_year(2);
        let r = year_report(
            &snap,
            &input(year, ids.iter().map(|id| mark(id, Some("stream"))).collect()),
        );
        assert!(!r.is_empty);
        assert!(r.idols.is_empty());
        assert!(!r.detail_sections.iter().any(|s| s.kind == YearDetailKind::Idols));
        assert!(r.share_cards.iter().any(|c| c.kind == YearShareCardKind::Overview));
        assert!(!r.songs.is_empty());
        assert!(r.detail_sections.iter().any(|s| s.kind == YearDetailKind::Songs));
        assert_eq!(r.pages.first(), Some(&YearReportPage::Shows));
        assert_eq!(r.pages.last(), Some(&YearReportPage::Share));
        assert!(r.share_cards.iter().all(|c| c.value != "0"));
        assert!(r.detail_sections.iter().all(|s| s.value != "0"));
    }

    #[test]
    fn collected_songs_fold_variants_into_their_original() {
        let snap = bundle_snapshot();
        let families = SongFamilies::new(&snap);
        let (year, ids) = shows_in_a_year(4);
        let r = year_report(
            &snap,
            &input(year, ids.iter().map(|id| mark(id, None)).collect()),
        );
        // 回収は原曲 (ブランドのある根) だけで、重なりなし。
        let mut seen = HashSet::new();
        for s in &r.collected_songs {
            let song = snap.song_index_by_id[&s.song_id];
            assert!(families.is_root(song), "{} は原曲でない", s.title);
            assert!(snap.songs[song as usize].brand_id.is_some());
            assert!(seen.insert(s.song_id.clone()));
        }
        let expected: HashSet<u32> = ids
            .iter()
            .flat_map(|id| snap.sung_items_by_show(snap.show_index_by_id[id]))
            .map(|item| families.root_of[snap.setlist_items[item as usize].song as usize])
            .filter(|&root| snap.songs[root as usize].brand_id.is_some())
            .collect();
        assert_eq!(r.collected_song_count, expected.len() as u32);
        // 前の年に回収した曲は「はじめて」に入らない: 2 公演目からの年として数え直すと減るか同じ。
        let later = year_report(
            &snap,
            &YearReportInput {
                show_marks: ids.iter().map(|id| mark(id, None)).collect(),
                ..input(year + 1, vec![])
            },
        );
        assert_eq!(later.collected_song_count, 0);
    }

    #[test]
    fn glowsticks_count_only_uo_of_the_years_shows() {
        let snap = bundle_snapshot();
        let (year, ids) = shows_in_a_year(2);
        let show = snap.show_index_by_id[&ids[0]];
        let items: Vec<u32> = snap.sung_items_by_show(show).take(3).collect();
        assert!(items.len() >= 2);
        let item_id = |i: u32| snap.setlist_items[i as usize].id.clone();
        let marks = vec![
            GlowstickMark {
                setlist_item_id: item_id(items[0]),
                text_value: Some("orange:3,white:2".into()),
            },
            GlowstickMark {
                setlist_item_id: item_id(items[1]),
                text_value: Some("orange:5".into()),
            },
            GlowstickMark {
                setlist_item_id: "知らない行".into(),
                text_value: Some("orange:9".into()),
            },
        ];
        let r = year_report(
            &snap,
            &YearReportInput {
                glowstick_marks: marks.clone(),
                ..input(year, vec![mark(&ids[0], None)])
            },
        );
        assert_eq!(r.glowstick_total, 8);
        assert_eq!(r.glowstick_songs.first().map(|s| s.count), Some(5));
        let uo = r
            .share_cards
            .iter()
            .find(|c| c.kind == YearShareCardKind::Glowsticks)
            .unwrap();
        assert_eq!(
            (uo.title.as_str(), uo.value.as_str(), uo.unit.as_str()),
            ("折った UO", "8", "本")
        );
        // その公演に参加していなければ数えない。
        let other = year_report(
            &snap,
            &YearReportInput {
                glowstick_marks: marks,
                ..input(year, vec![mark(&ids[1], None)])
            },
        );
        assert_eq!(other.glowstick_total, 0);
        assert!(!other
            .share_cards
            .iter()
            .any(|c| c.kind == YearShareCardKind::Glowsticks));
    }

    #[test]
    fn exchanged_cards_count_meetings_of_the_year_by_show() {
        let snap = bundle_snapshot();
        let (year, ids) = shows_in_a_year(2);
        let meeting = |id: &str, show: Option<&str>, met_at: &str| CardMeetingRecord {
            id: id.into(),
            card_id: format!("c{id}"),
            show_id: show.map(Into::into),
            show_date: show.map(|s| snap.shows[snap.show_index_by_id[s] as usize].date.clone()),
            via: None,
            met_at: met_at.into(),
            payload: None,
        };
        let r = year_report(
            &snap,
            &YearReportInput {
                card_meetings: vec![
                    meeting("1", Some(&ids[0]), "2000-01-01T00:00:00Z"),
                    meeting("2", Some(&ids[1]), "2000-01-01T00:00:00Z"),
                    meeting("3", Some(&ids[1]), "2000-01-01T00:00:00Z"),
                    // 公演の無い記録は受け取った日 (JST) で数える: UTC の大みそか 15 時は JST の元日。
                    meeting("4", None, &format!("{}-12-31T15:00:00Z", year - 1)),
                    meeting("5", None, &format!("{year}-12-31T15:00:00Z")),
                ],
                ..input(year, vec![mark(&ids[0], None)])
            },
        );
        assert_eq!(r.exchanged_card_count, 4);
        assert_eq!(
            r.card_shows
                .iter()
                .map(|c| (c.rank, c.show_id.as_str(), c.count))
                .collect::<Vec<_>>(),
            vec![(1, ids[1].as_str(), 2), (2, ids[0].as_str(), 1), (3, "", 1)]
        );
        // 公演の無い受け取りは 1 行にまとめ、行の合計を見出しの枚数に揃える。
        assert_eq!(
            r.card_shows.iter().map(|c| c.count).sum::<u32>(),
            r.exchanged_card_count
        );
        assert!(r
            .detail_sections
            .iter()
            .any(|c| c.kind == YearDetailKind::Cards && c.value == "4"));
    }

    #[test]
    fn the_same_card_read_twice_at_one_show_counts_once() {
        let snap = bundle_snapshot();
        let (year, ids) = shows_in_a_year(1);
        let date = snap.shows[snap.show_index_by_id[&ids[0]] as usize]
            .date
            .clone();
        let meeting = |id: &str, card: &str| CardMeetingRecord {
            id: id.into(),
            card_id: card.into(),
            show_id: Some(ids[0].clone()),
            show_date: Some(date.clone()),
            via: None,
            met_at: format!("{date}T10:00:00Z"),
            payload: None,
        };
        let r = year_report(
            &snap,
            &YearReportInput {
                card_meetings: vec![meeting("1", "a"), meeting("2", "a"), meeting("3", "b")],
                ..input(year, vec![mark(&ids[0], None)])
            },
        );
        assert_eq!(r.exchanged_card_count, 2);
    }

    #[test]
    fn shows_after_today_are_not_counted() {
        let snap = bundle_snapshot();
        let (year, ids) = shows_in_a_year(3);
        let marks: Vec<_> = ids.iter().map(|id| mark(id, None)).collect();
        // 1 公演目の日を「今日」にすると、それより後の公演 (参加予定) は入らない。
        let today = snap.shows[snap.show_index_by_id[&ids[0]] as usize]
            .date
            .clone();
        let r = year_report(
            &snap,
            &YearReportInput {
                today: today.clone(),
                ..input(year, marks)
            },
        );
        assert!(r.show_rows.iter().all(|s| s.date <= today));
        assert!(r.show_rows.iter().any(|s| s.show_ids.contains(&ids[0])));
        let later = ids
            .iter()
            .filter(|id| snap.shows[snap.show_index_by_id[*id] as usize].date > today)
            .count();
        assert_eq!(r.show_count as usize, ids.len() - later);
    }

    #[test]
    fn share_cards_and_sections_follow_the_fixed_order() {
        let snap = bundle_snapshot();
        let (year, ids) = shows_in_a_year(4);
        let r = year_report(
            &snap,
            &input(year, ids.iter().map(|id| mark(id, None)).collect()),
        );
        let order = [
            YearShareCardKind::Overview,
            YearShareCardKind::Collected,
            YearShareCardKind::Debuts,
            YearShareCardKind::Comebacks,
            YearShareCardKind::Travel,
            YearShareCardKind::Glowsticks,
            YearShareCardKind::Money,
        ];
        let pos: Vec<usize> = r
            .share_cards
            .iter()
            .map(|c| order.iter().position(|k| *k == c.kind).unwrap())
            .collect();
        assert!(pos.windows(2).all(|w| w[0] < w[1]));
        assert_eq!(r.share_max_cards, 4);
        // 見出しに読点つなぎの文は使わない。
        assert!(r
            .share_cards
            .iter()
            .all(|c| !c.title.contains('、') && !c.title.ends_with('。')));
        let travel = r
            .share_cards
            .iter()
            .find(|c| c.kind == YearShareCardKind::Travel)
            .unwrap();
        assert_eq!(travel.value, r.prefectures.len().to_string());
        assert_eq!(
            r.detail_sections.first().map(|d| d.kind),
            Some(YearDetailKind::Shows)
        );
        assert!(!r.brand_ids.is_empty());
        // 空の年は画像も節も無い。
        let empty = year_report(&snap, &input(year + 1, vec![mark(&ids[0], None)]));
        assert!(empty.share_cards.is_empty() && empty.detail_sections.is_empty());
    }

    #[test]
    fn offer_year_is_december_and_january() {
        assert_eq!(year_report_offer_year("2026-12-01"), Some(2026));
        assert_eq!(year_report_offer_year("2027-01-20"), Some(2026));
        assert_eq!(year_report_offer_year("2026-11-30"), None);
        assert_eq!(year_report_offer_year("壊れた"), None);
    }

    #[test]
    fn years_are_newest_first_and_not_in_the_future() {
        let snap = bundle_snapshot();
        let (year, ids) = shows_in_a_year(1);
        let marks = vec![mark(&ids[0], None)];
        assert_eq!(
            year_report_years(&snap, &marks, &[], &format!("{year}-12-31")),
            vec![year]
        );
        assert!(year_report_years(&snap, &marks, &[], &format!("{}-12-31", year - 1)).is_empty());
    }

    #[test]
    fn row_labels_dates_days_and_prefix() {
        assert_eq!(date_range_label("2026-04-25", "2026-04-25"), "4/25");
        assert_eq!(date_range_label("2026-04-25", "2026-04-26"), "4/25–26");
        assert_eq!(date_range_label("2026-04-30", "2026-05-01"), "4/30–5/1");
        assert_eq!(
            short_title("THE IDOLM@STER SHINY COLORS 8th LIVE"),
            "SHINY COLORS 8th LIVE"
        );
        assert_eq!(short_title("THE IDOLM@STER"), "THE IDOLM@STER");
        assert_eq!(short_title("学園アイドルマスター"), "学園アイドルマスター");
    }

    /// 同じライブの DAY1・DAY2 (日付の違う 2 公演、名前に DAY を持つ) を探す。
    fn two_day_event() -> (u16, String, Vec<String>) {
        let snap = bundle_snapshot();
        let mut by_event: HashMap<u32, Vec<u32>> = HashMap::new();
        for (i, s) in snap.shows.iter().enumerate() {
            by_event.entry(s.event).or_default().push(i as u32);
        }
        let mut found: Vec<(String, u32, Vec<u32>)> = by_event
            .into_iter()
            .filter_map(|(e, mut shows)| {
                shows.sort_by_key(|&s| snap.shows[s as usize].date.clone());
                let names: Vec<Option<String>> = shows
                    .iter()
                    .map(|&s| crate::domain::show_naming::day_token(&snap.shows[s as usize].name))
                    .collect();
                let ok = shows.len() == 2
                    && names == vec![Some("DAY1".to_string()), Some("DAY2".to_string())]
                    && snap.shows[shows[0] as usize].date[..7]
                        == snap.shows[shows[1] as usize].date[..7]
                    && snap.shows[shows[0] as usize].date != snap.shows[shows[1] as usize].date;
                ok.then(|| (snap.shows[shows[0] as usize].date.clone(), e, shows))
            })
            .collect();
        found.sort();
        let (date, event, shows) = found.pop().expect("DAY1/DAY2 のライブがある");
        (
            date[..4].parse().unwrap(),
            snap.events[event as usize].name.clone(),
            shows
                .iter()
                .map(|&s| snap.shows[s as usize].id.clone())
                .collect(),
        )
    }

    #[test]
    fn days_of_one_event_become_one_row() {
        let snap = bundle_snapshot();
        let (year, event_name, ids) = two_day_event();
        let r = year_report(
            &snap,
            &input(year, vec![mark(&ids[0], None), mark(&ids[1], None)]),
        );
        assert_eq!(r.show_count, 2);
        assert_eq!(r.show_rows.len(), 1);
        let row = &r.show_rows[0];
        assert_eq!(row.show_ids, ids);
        assert_eq!(row.title, format!("{} DAY1・DAY2", short_title(&event_name)));
        assert!(!row.title.starts_with("THE IDOLM@STER "));
        assert!(row.date_label.contains('–'), "{}", row.date_label);
        assert!(!row.date_label.chars().any(|c| c.is_ascii_alphabetic()));
        assert_eq!(row.stream_label, None);
    }

    #[test]
    fn stream_label_is_all_or_part() {
        let snap = bundle_snapshot();
        let (year, _, ids) = two_day_event();
        let row = |marks| year_report(&snap, &input(year, marks)).show_rows[0].clone();
        assert_eq!(
            row(vec![mark(&ids[0], Some("stream")), mark(&ids[1], Some("stream"))]).stream_label,
            Some("配信".to_string())
        );
        assert_eq!(
            row(vec![mark(&ids[0], None), mark(&ids[1], Some("stream"))]).stream_label,
            Some("一部配信".to_string())
        );
        // 1 公演だけならまとめず、その公演の日付 1 つ。
        let single = row(vec![mark(&ids[1], None)]);
        assert_eq!(single.show_ids, vec![ids[1].clone()]);
        assert!(!single.date_label.contains('–'));
    }
}
