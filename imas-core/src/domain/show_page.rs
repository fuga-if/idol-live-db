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
use crate::domain::collection_gap::CollectionGap;
use crate::domain::display_language::{current, tr, trf, DisplayLanguage};
use crate::domain::performance_gap::{PerformanceGap, OUTSIDE_RELEASE_EVENTS_NOTE};
use crate::domain::song_detail_queries::FIRST_PERFORMANCE_LABEL;
use crate::domain::screen_composition::{
    RowNoteTone, SetlistRowNoteRecord, COLLECTION_AXIS, PERFORMANCE_AXIS, UNCOLLECTED_NOTE,
};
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
        .join(tr("・"))
}

/// 日の切り替えに添える日付 (`11/7（土）`)。読めない日付は原文、空なら空。
pub fn show_page_day_date(date: &str) -> String {
    let parts = date_parts(date);
    match (parts.month_day.is_empty(), parts.weekday) {
        (true, _) => date.to_string(),
        (false, Some(w)) => trf("{md}（{w}）", &[("md", &parts.month_day), ("w", &w)]),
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
    let item = |tab, label: &'static str| ShowPageTabItem { tab, label: tr(label).to_string() };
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
        (tr("このライブを見る予定ですか？"), tr("会場で見る"), tr("配信・LVで見る"))
    } else {
        (tr("このライブを見ましたか？"), tr("会場で見た"), tr("配信・LVで見た"))
    };
    SeenTexts {
        question: question.to_string(),
        venue: venue.to_string(),
        remote: remote.to_string(),
        seat_title: venue.to_string(),
        seat_label: tr("座席").to_string(),
        seat_help: tr("わからなければ空けておけます。あとから入れられます。").to_string(),
        record_action: tr("記録する").to_string(),
        change_action: tr("変更").to_string(),
        cancel_action: tr("キャンセル").to_string(),
        clear_action: tr("記録を取り消す").to_string(),
        edit_seat_action: tr("座席を直す").to_string(),
        switch_to_venue_action: trf("「{name}」に変える", &[("name", &venue)]),
        switch_to_remote_action: trf("「{name}」に変える", &[("name", &remote)]),
    }
}

/// 記録の下の回収の 1 行 (`この公演で 30曲を回収しました（初めて聞いた曲 19曲）`)。
/// 回収が 0 曲なら `None`。
pub fn seen_collection_line(collected_songs: u32, first_collected_songs: u32) -> Option<String> {
    if collected_songs == 0 {
        return None;
    }
    Some(if first_collected_songs > 0 {
        trf(
            "この公演で {n}曲を回収しました（初めて聞いた曲 {first}曲）",
            &[("n", &collected_songs), ("first", &first_collected_songs)],
        )
    } else {
        trf("この公演で {n}曲を回収しました", &[("n", &collected_songs)])
    })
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
            trf("{label}（{names}）", &[("label", &label), ("names", &performer_names.join(tr("・")))])
        } else {
            trf("{label}（{count}人）", &[("label", &label), ("count", &count)])
        };
    }
    // 全員で歌う行は、曲が名義 (`初星学園`) を持っていても「全員」と人数で言う
    // (これまでの行が「全員」の札を出していたのと同じ条件)。
    if is_full_cast && count > 0 {
        return trf("{label}（{count}人）", &[("label", &tr(FULL_CAST_LABEL)), ("count", &count)]);
    }
    label.to_string()
}

// =============================================================================
// 折ったサイリウム
// =============================================================================

/// 見出しの右の合計 (`合計 12本・7曲`)。1 本も無ければ `None`。
pub fn glowstick_total_line(total: u32, song_count: u32) -> Option<String> {
    (total > 0).then(|| trf("合計 {total}本・{songs}曲", &[("total", &total), ("songs", &song_count)]))
}

// =============================================================================
// 詳細表示の行 (案A) と、1 曲ずつ振り返る画面
// =============================================================================

/// 詳細表示の行で「久しぶり」を言い始める間隔 (満か月)。これより短い間隔は行に書かない
/// (1 曲ずつ振り返る画面では間隔をいつでも出す)。
pub const ROW_LONG_GAP_MONTHS: u32 = 6;

/// 回数・間隔の言葉を、公演の画面の書き方に詰める (`4 回目` → `4回目`、`7 か月ぶり` → `7か月ぶり`)。
/// 名前の入る言葉 (`希水しおで初披露`) には使わない — 名前の中の空白まで消える。
/// 分かち書きの言語では詰めない。
fn tight(label: &str) -> String {
    match current() {
        DisplayLanguage::Japanese => label.replace(' ', ""),
        DisplayLanguage::Korean => label.to_string(),
    }
}

/// 詳細表示の行 (案A) の 3 行目に並べる印。出すものが無ければ空 (行は 2 行のまま)。
///
/// ```text
/// 初披露  初回収
/// 初回収  7か月ぶり
/// ```
///
/// - `初披露` と新しい演者での初披露 (`debut_labels`) … いちばん珍しいので強く出す
/// - `初回収` … 見た記録のある公演で初めて聞いた曲。強く出す
/// - `7か月ぶり` … 前の披露から [`ROW_LONG_GAP_MONTHS`] か月以上空いたときだけ
///
/// 回数 (`19回目`)・半年未満の間隔・`未回収` は行に書かない — 1 曲ずつ振り返る画面
/// ([`song_recap`]) にある。
/// `is_performance` は披露の行か (上映会・音源再生は偽)、`counts_collection` は自分の回収を
/// 言う行か (回収の対象の催しで、参加記録を 1 件でも付けている)。
pub fn song_row_marks(
    is_performance: bool,
    counts_collection: bool,
    performance: &PerformanceGap,
    mine: &CollectionGap,
    debut_labels: &[String],
) -> Vec<SetlistRowNoteRecord> {
    if !is_performance {
        return Vec::new();
    }
    let note = |text: &str, tone| SetlistRowNoteRecord { text: text.to_string(), tone };
    let mut marks = Vec::new();
    if performance.is_first {
        marks.push(note(&tight(&performance.ordinal_label), RowNoteTone::Debut));
    } else if performance.is_first_outside_release_events {
        // リリイベでしか歌っていなかった曲。`初披露` の印のまま、小さく `（リリイベ以外）` を添える。
        marks.push(note(tr(FIRST_PERFORMANCE_LABEL), RowNoteTone::Debut));
        marks.push(note(tr(OUTSIDE_RELEASE_EVENTS_NOTE), RowNoteTone::Detail));
    }
    marks.extend(debut_labels.iter().map(|label| note(label, RowNoteTone::Debut)));
    if counts_collection && mine.attended && mine.is_first {
        if let Some(label) = &mine.ordinal_label {
            marks.push(note(&tight(label), RowNoteTone::Mine));
        }
    }
    if !performance.is_first && performance.months_since.unwrap_or(0) >= ROW_LONG_GAP_MONTHS {
        if let Some(since) = &performance.since_label {
            marks.push(note(&tight(since), RowNoteTone::Detail));
        }
    }
    marks
}

/// 1 曲ずつ振り返る画面の「披露」「回収」の 1 行。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct SongRecapLine {
    /// 左の軸の名前 (`披露` / `回収`)。
    pub label: String,
    /// `19回目` / `初披露` / `初回収` / `未回収`。
    pub value: String,
    /// 値をどれだけ強く出すか (初披露・初回収は強く、未回収は沈める)。
    pub tone: RowNoteTone,
    /// `前回から1か月ぶり`。初めてのときと同じ日のときは `None`。
    pub since: Option<String>,
}

fn since_from_previous(since_label: Option<&str>) -> Option<String> {
    since_label.map(|since| trf("前回から{since}", &[("since", &tight(since))]))
}

/// 1 曲ずつ振り返る画面の「披露」「回収」の段。披露でない行 (上映会・音源再生) は空。
///
/// ```text
/// 披露   19回目  前回から1か月ぶり
/// 回収   2回目   前回から5か月ぶり
/// ```
///
/// 回収の段: 見た記録のある公演では何回目か、
/// 無い公演ではまだ一度も聞いていない曲だけ `未回収` (「回収済み」とは言わない)。
pub fn song_recap(
    is_performance: bool,
    counts_collection: bool,
    performance: &PerformanceGap,
    mine: &CollectionGap,
) -> Vec<SongRecapLine> {
    if !is_performance {
        return Vec::new();
    }
    let mut lines = vec![if performance.is_first_outside_release_events {
        // `初披露` を強く出し、回数と間隔は補足に回す (`（リリイベ以外）3回目・前回から5か月ぶり`)。
        let rest = [Some(tight(&performance.ordinal_label)), since_from_previous(performance.since_label.as_deref())]
            .into_iter()
            .flatten()
            .collect::<Vec<_>>()
            .join(tr("・"));
        SongRecapLine {
            label: tr(PERFORMANCE_AXIS).to_string(),
            value: tr(FIRST_PERFORMANCE_LABEL).to_string(),
            tone: RowNoteTone::Debut,
            since: Some(trf("{note}{rest}", &[("note", &tr(OUTSIDE_RELEASE_EVENTS_NOTE)), ("rest", &rest)])),
        }
    } else {
        SongRecapLine {
            label: tr(PERFORMANCE_AXIS).to_string(),
            value: tight(&performance.ordinal_label),
            tone: if performance.is_first { RowNoteTone::Debut } else { RowNoteTone::Value },
            since: if performance.is_first { None } else { since_from_previous(performance.since_label.as_deref()) },
        }
    }];
    if counts_collection {
        if let (true, Some(label)) = (mine.attended, &mine.ordinal_label) {
            lines.push(SongRecapLine {
                label: tr(COLLECTION_AXIS).to_string(),
                value: tight(label),
                tone: if mine.is_first { RowNoteTone::Mine } else { RowNoteTone::Value },
                since: if mine.is_first { None } else { since_from_previous(mine.since_label.as_deref()) },
            });
        } else if !mine.attended && mine.collected_count == 0 {
            lines.push(SongRecapLine {
                label: tr(COLLECTION_AXIS).to_string(),
                value: tr(UNCOLLECTED_NOTE).to_string(),
                tone: RowNoteTone::Missing,
                since: None,
            });
        }
    }
    lines
}

/// 1 曲ずつ振り返る画面の言葉。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct SongPagerTexts {
    /// セトリの最初の見出しの右に置く入口 (`1曲ずつ見る`)。
    pub enter: String,
    /// 左上の戻る (`セトリ`)。
    pub back: String,
    /// 担当が歌った曲の 1 行 (`担当が歌った曲`)。
    pub pick: String,
    /// `試聴`。
    pub preview: String,
    /// `この曲のページへ`。
    pub song_page: String,
    /// `前の曲` / `次の曲`。
    pub previous: String,
    pub next: String,
    /// 折った本数を減らす・消す (長押しのメニュー)。
    pub glowstick_less: String,
    pub glowstick_clear: String,
    /// 色ごとに直す (長押しのメニュー)。
    pub glowstick_edit: String,
}

pub fn song_pager_texts() -> SongPagerTexts {
    SongPagerTexts {
        enter: tr("1曲ずつ見る").to_string(),
        back: tr("セトリ").to_string(),
        pick: tr("担当が歌った曲").to_string(),
        preview: tr("試聴").to_string(),
        song_page: tr("この曲のページへ").to_string(),
        previous: tr("前の曲").to_string(),
        next: tr("次の曲").to_string(),
        glowstick_less: tr("1本減らす").to_string(),
        glowstick_clear: tr("0本に戻す").to_string(),
        glowstick_edit: tr("色ごとに直す").to_string(),
    }
}

/// 1 曲ずつ振り返る画面の上の位置 (`1曲目 / 12曲`)。`index` は 0 始まり。
pub fn song_pager_counter(index: u32, total: u32) -> String {
    trf(
        "{at}曲目 / {total}曲",
        &[("at", &(index.min(total.saturating_sub(1)) + 1)), ("total", &total)],
    )
}

/// 1 曲ずつ振り返る画面の、歌った人の上に置くユニット名の行 (`ゆめぱしー・オリメン`)。
/// ユニット名もオリメンの札も無ければ `None` (行ごと出さない)。全員で歌う行は
/// 歌った人の側が `全員（N人）` になるので、ここには札だけ出す。
pub fn song_unit_line(unit_names: &[String], is_full_cast: bool, lineup_label: Option<&str>) -> Option<String> {
    let mut parts: Vec<&str> = Vec::new();
    if !is_full_cast {
        parts.extend(unit_names.iter().map(String::as_str).filter(|name| !name.is_empty()));
    }
    parts.extend(lineup_label.filter(|label| !label.is_empty()));
    (!parts.is_empty()).then(|| parts.join(tr("・")))
}

/// 1 曲ずつ振り返る画面を、押した行から開けるか。披露でない行 (上映会・音源再生) も
/// 曲としてめくれるので、いまは常に開ける。開く位置は行の並びの添字そのまま。
pub fn song_pager_start_index(item_ids: &[String], tapped_item_id: Option<&str>) -> u32 {
    tapped_item_id
        .and_then(|id| item_ids.iter().position(|item| item == id))
        .unwrap_or(0) as u32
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

    fn perf(ordinal: u32, months: Option<u32>) -> PerformanceGap {
        PerformanceGap {
            ordinal,
            ordinal_label: if ordinal == 1 { "初披露".to_string() } else { format!("{ordinal} 回目") },
            is_first: ordinal == 1,
            previous_date: None,
            months_since: months,
            since_label: months.and_then(crate::domain::performance_gap::interval_label),
            is_first_outside_release_events: false,
        }
    }

    fn mine(attended: bool, ordinal: u32, collected: u32, months: Option<u32>) -> CollectionGap {
        CollectionGap {
            attended,
            ordinal,
            ordinal_label: attended.then(|| crate::domain::collection_gap::collection_ordinal_label(ordinal)),
            is_first: attended && ordinal == 1,
            previous_date: None,
            months_since: months,
            since_label: months.and_then(crate::domain::performance_gap::interval_label),
            collected_count: collected,
        }
    }

    fn texts(marks: &[SetlistRowNoteRecord]) -> Vec<&str> {
        marks.iter().map(|m| m.text.as_str()).collect()
    }

    #[test]
    fn 詳細の行の印は初披露と初回収と長い間隔だけ() {
        // 初披露で初回収。
        let marks = song_row_marks(true, true, &perf(1, None), &mine(true, 1, 1, None), &[]);
        assert_eq!(texts(&marks), ["初披露", "初回収"]);
        assert_eq!(marks[0].tone, RowNoteTone::Debut);
        assert_eq!(marks[1].tone, RowNoteTone::Mine);
        // 7 か月ぶりは言う。5 か月ぶりは言わない。回数は行に書かない。
        assert_eq!(texts(&song_row_marks(true, true, &perf(2, Some(7)), &mine(true, 1, 1, None), &[])), ["初回収", "7か月ぶり"]);
        assert_eq!(texts(&song_row_marks(true, true, &perf(6, Some(5)), &mine(true, 1, 1, None), &[])), ["初回収"]);
        assert!(song_row_marks(true, true, &perf(19, Some(1)), &mine(true, 2, 2, Some(5)), &[]).is_empty());
        assert_eq!(texts(&song_row_marks(true, true, &perf(3, Some(6)), &mine(true, 2, 2, None), &[])), ["半年ぶり"]);
        assert_eq!(texts(&song_row_marks(true, true, &perf(3, Some(46)), &mine(true, 2, 2, None), &[])), ["3年10か月ぶり"]);
    }

    #[test]
    fn 詳細の行の印は見ていない公演の回収を言わない() {
        // 未回収は行に出さない (1 曲ずつ振り返る画面の回収の段にある)。
        assert!(song_row_marks(true, true, &perf(4, Some(1)), &mine(false, 0, 0, None), &[]).is_empty());
        assert!(song_row_marks(true, true, &perf(4, Some(1)), &mine(false, 0, 2, None), &[]).is_empty());
        // 参加記録を付けていない人・回収の対象でない催しでは自分の事実を言わない。
        assert!(song_row_marks(true, false, &perf(4, Some(1)), &mine(false, 0, 0, None), &[]).is_empty());
        // 披露でない行 (上映会・音源再生) は何も言わない。
        assert!(song_row_marks(false, true, &perf(1, None), &mine(true, 1, 1, None), &[]).is_empty());
        // 新しい演者での初披露は名前の空白を残す。
        let debut = ["Machico Tomita で初披露".to_string()];
        assert_eq!(texts(&song_row_marks(true, false, &perf(4, Some(1)), &mine(false, 0, 0, None), &debut)), ["Machico Tomita で初披露"]);
    }

    #[test]
    fn 振り返りの段は回数と前回からの間隔() {
        let lines = song_recap(true, true, &perf(19, Some(1)), &mine(true, 2, 2, Some(5)));
        assert_eq!(lines.len(), 2);
        assert_eq!((lines[0].label.as_str(), lines[0].value.as_str(), lines[0].since.as_deref()), ("披露", "19回目", Some("前回から1か月ぶり")));
        assert_eq!((lines[1].label.as_str(), lines[1].value.as_str(), lines[1].since.as_deref()), ("回収", "2回目", Some("前回から5か月ぶり")));
        assert_eq!(lines[0].tone, RowNoteTone::Value);

        let first = song_recap(true, true, &perf(1, None), &mine(true, 1, 1, None));
        assert_eq!((first[0].value.as_str(), first[0].tone, first[0].since.as_deref()), ("初披露", RowNoteTone::Debut, None));
        assert_eq!((first[1].value.as_str(), first[1].tone, first[1].since.as_deref()), ("初回収", RowNoteTone::Mine, None));

        // 見ていない公演: まだ聞いていない曲だけ未回収。聞いたことのある曲は回収の段を出さない。
        let unseen = song_recap(true, true, &perf(4, Some(2)), &mine(false, 0, 0, None));
        assert_eq!((unseen[1].value.as_str(), unseen[1].tone), ("未回収", RowNoteTone::Missing));
        assert_eq!(song_recap(true, true, &perf(4, Some(2)), &mine(false, 0, 3, None)).len(), 1);
        assert_eq!(song_recap(true, false, &perf(4, Some(2)), &mine(false, 0, 0, None)).len(), 1);
        assert!(song_recap(false, true, &perf(1, None), &mine(true, 1, 1, None)).is_empty());
    }

    #[test]
    fn リリイベ以外の初披露は初披露の印に添える() {
        let mut p = perf(3, Some(5));
        p.is_first_outside_release_events = true;
        let marks = song_row_marks(true, false, &p, &mine(false, 0, 0, None), &[]);
        assert_eq!(texts(&marks), ["初披露", "（リリイベ以外）"]);
        assert_eq!(marks.iter().map(|m| m.tone).collect::<Vec<_>>(), [RowNoteTone::Debut, RowNoteTone::Detail]);
        let recap = song_recap(true, false, &p, &mine(false, 0, 0, None));
        assert_eq!(
            (recap[0].value.as_str(), recap[0].tone, recap[0].since.as_deref()),
            ("初披露", RowNoteTone::Debut, Some("（リリイベ以外）3回目・前回から5か月ぶり"))
        );
    }

    #[test]
    fn めくる画面の位置とユニット名の行() {
        assert_eq!(song_pager_counter(0, 12), "1曲目 / 12曲");
        assert_eq!(song_pager_counter(11, 12), "12曲目 / 12曲");
        assert_eq!(song_pager_counter(40, 12), "12曲目 / 12曲");
        let units = ["ゆめぱしー".to_string()];
        assert_eq!(song_unit_line(&units, false, Some("オリメン")).as_deref(), Some("ゆめぱしー・オリメン"));
        assert_eq!(song_unit_line(&units, false, None).as_deref(), Some("ゆめぱしー"));
        assert_eq!(song_unit_line(&[], false, Some("オリメン 4/5")).as_deref(), Some("オリメン 4/5"));
        assert_eq!(song_unit_line(&units, true, None), None);
        assert_eq!(song_unit_line(&[], false, None), None);
        let ids = ["a".to_string(), "b".to_string(), "c".to_string()];
        assert_eq!(song_pager_start_index(&ids, Some("c")), 2);
        assert_eq!(song_pager_start_index(&ids, Some("zz")), 0);
        assert_eq!(song_pager_start_index(&ids, None), 0);
    }
}
