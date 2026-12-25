//! Pデスク (アプリのプロデュースタブ)。いちばん上の「次のライブ」の札の下に、日ごとの見出しで
//! 新しい順に並べるフィードの規則。
//!
//! 並べるもの:
//! - 公式ニュース (imas-live-api `GET /desk` の `news`。題・ブランド・日時・URL だけ、押すと公式サイト)
//! - 予定 (参加予定・お気に入りのライブの公演、締切の近いチケット、担当の誕生日。端末のマスタから)
//! (ブログは出さない。2026-12-06 オーナー判断: ブログはブログサイトの側で探す。`PDeskRequest::notes` は残してあるが、両 OS とも空で渡す。)
//! - アプリの更新 (`GET /desk` の `updates` = 新しく入った曲・公演のセトリ・歌詞の公開、開催中のお題、
//!   自分の投稿の公開 / Good)
//!
//! 決めること: 何を出すか (窓の幅)・各行の言葉・自分に関係あるもの (参加した公演・担当) を日の中で
//! 先に出す・日ごとの見出し (今日 / 昨日 / 日付)・種類の切り替え。両 OS はここが返した行を描くだけ。
//!
//! 時刻はすべて JST で日を切る ([`crate::domain::jst_day`])。これからの予定 (公演・締切) は
//! 「今日」の見出しに入れ、近い順に並べる。

use std::collections::HashSet;
#[cfg(test)]
use std::collections::HashMap;

use chrono::{DateTime, Datelike, Duration, NaiveDate};

use crate::domain::date_display::weekday_of;
use crate::domain::display_language::{tr, trf};
use crate::domain::jst_day::{jst, jst_today};
use crate::domain::relative_time::relative_time;
use crate::domain::ticket_sales::{TicketSaleDeadline, TicketSaleDeadlineKind};
use crate::domain::user_avatar::user_avatar_monogram;

/// 種類の切り替え。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum PDeskFilter {
    All,
    News,
    Video,
    Schedule,
    Notes,
    App,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PDeskFilterOption {
    pub filter: PDeskFilter,
    pub label: String,
}

/// 行の種類 (読み上げ・計測の鍵に使う)。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum PDeskKind {
    News,
    /// 公式 YouTube の新着。
    Video,
    /// 公式スケジュール (配信・ラジオ・ゲーム・グッズ・コラボ。今日と明日に始まるもの)。
    Schedule,
    Live,
    Ticket,
    Birthday,
    Note,
    Setlist,
    Songs,
    Lyrics,
    /// 投票の依頼 (受付中でまだ投票していないお題)。
    Poll,
    /// 投票したお題の結果。
    PollResult,
    MyLyrics,
    MyGood,
}

impl PDeskKind {
    fn filter(self) -> PDeskFilter {
        match self {
            PDeskKind::News => PDeskFilter::News,
            PDeskKind::Video => PDeskFilter::Video,
            PDeskKind::Schedule => PDeskFilter::Schedule,
            PDeskKind::Live | PDeskKind::Ticket | PDeskKind::Birthday => PDeskFilter::Schedule,
            PDeskKind::Note => PDeskFilter::Notes,
            _ => PDeskFilter::App,
        }
    }
}

/// 記号 (各 OS が自分の記号に読み替える)。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum PDeskSymbol {
    Radio,
    Stream,
    Game,
    Goods,
    Calendar,
    Setlist,
    Lyrics,
    Ticket,
    Poll,
    Live,
    Good,
}

/// 行の頭。
#[derive(uniffi::Enum, Clone, Debug, PartialEq, Eq)]
pub enum PDeskLeading {
    /// 公式ニュースの札 (墨の四角に NEWS)。
    News,
    /// アイドル (写真か判子。各 OS の `ImasAvatar`)。
    Idol { idol_id: String },
    /// ジャケ (無ければブランドの色の面 + 曲名)。
    Artwork { url: Option<String>, color: Option<String>, title: String },
    /// 書き手 (画像、無ければ頭文字の判子)。
    Person { avatar_url: Option<String>, monogram: String },
    Symbol { symbol: PDeskSymbol },
}

/// 押したときの行き先。
#[derive(uniffi::Enum, Clone, Debug, PartialEq, Eq)]
pub enum PDeskLink {
    Url { url: String },
    Show { show_id: String },
    Event { event_id: String },
    Idol { idol_id: String },
    Song { song_id: String },
    Songs { song_ids: Vec<String>, title: String },
    Note { note_id: String },
    Poll { poll_id: String },
    MyContributions,
    /// 投票の記録 (自分が投票したお題の一覧)。
    MyVotes,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PDeskItem {
    /// 一覧の中で一意 (種類 + 元の id)。
    pub id: String,
    pub kind: PDeskKind,
    pub leading: PDeskLeading,
    /// 種類の行の頭の短い棒の色 (ブランド・実体の色)。無ければ墨。
    pub accent_color: Option<String>,
    /// 種類の行 (`公式ニュース · SideM · 2時間前`)。
    pub kicker: String,
    pub title: String,
    pub detail: Option<String>,
    pub link: PDeskLink,
    /// 自分に関係あるもの (参加した公演・担当・自分の投稿)。日の中で先に出す。
    pub is_mine: bool,
    /// まだ読んでいない (未読の点を出す)。投票の依頼も、見たら既読 (投票を促すのは「まだ投票していません」の文で、未読の数では縛らない)。
    pub is_unread: bool,
    /// 画面にしばらく見えていたら既読にしてよいか。今はすべての行が true (見たら未読の数が必ず 0 まで減る)。
    /// 2026-12-11 まで投票の依頼だけ false で、投票しない依頼がタブの印に残り続けた。
    pub marks_read_on_view: bool,
    /// この行の上に「ここまで読んだ」の線を引く (前に Pデスクを見たときより古い最初の行)。
    pub marker_above: bool,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PDeskDay {
    /// `今日` / `昨日` / `12月1日`。
    pub title: String,
    /// `12/3` (今日・昨日) / `(月)`。
    pub sub: String,
    pub items: Vec<PDeskItem>,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PDesk {
    pub filters: Vec<PDeskFilterOption>,
    pub days: Vec<PDeskDay>,
    /// 何も無いときの 1 行 (`days` が空のときだけ)。
    pub empty_message: Option<String>,
    /// 「もっと前を見る」で読み直す日数。これ以上は無いとき `None`。
    pub more_days: Option<u32>,
    /// 未読の数 (切り替えに関係なく全部。タブの印)。
    pub unread_count: u32,
}

/// ブログ 1 件 (アプリが `/me/following-notes` か `/notes?sort=popular` から読んだもの)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PDeskNoteInput {
    pub id: String,
    pub title: String,
    pub author_name: String,
    pub author_avatar_url: Option<String>,
    pub like_count: u32,
    /// API の `publishedAt` そのまま (`2026-12-05 03:00:00` = UTC、または RFC 3339)。
    pub published_at: String,
    /// フォロー中の書き手のブログか (違えば人気のブログ)。
    pub following: bool,
}

/// 人ごとの材料 (端末の印・手応え)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq, Default)]
pub struct PDeskPersonal {
    pub pick_idol_ids: Vec<String>,
    /// 参加 (予定を含む) の印の付いた公演。
    pub attended_show_ids: Vec<String>,
    /// 参加 / お気に入りの印の付いたライブ (公演はぜんぶ予定に入れる)。
    pub planned_event_ids: Vec<String>,
    /// いちばん上の札に出している公演 (フィードには重ねない)。
    pub pinned_show_id: Option<String>,
    /// 投票したお題 (端末の記録)。
    pub voted_poll_ids: Vec<String>,
    /// 自分が投稿した歌詞の新しい公開の数 / 自分の編集への新しい Good の数 (手応え)。
    pub new_my_lyrics: u32,
    pub new_my_goods: u32,
    /// 既読にした行の id ([`PDeskItem::id`])。
    pub read_ids: Vec<String>,
    /// 「すべて既読」を押した時刻 (epoch ミリ秒)。これより前に届いた行は既読。
    pub read_before_ms: i64,
    /// この画面を開く前に最後に見た時刻 (epoch ミリ秒)。「ここまで読んだ」の線の位置。
    pub seen_before_ms: Option<i64>,
    /// `GET /me/poll-results` の応答 (自分が投票して締め切られたお題と投票先の順位)。
    /// あればお題の結果の行はこれから作る。`None` (未ログイン・読めない) なら `voted_poll_ids` と
    /// `GET /desk` の締め切ったお題から作る (受付中のお題が多いと `/desk` には入らない)。
    #[uniffi(default = None)]
    pub poll_results_json: Option<String>,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PDeskRequest {
    pub now_epoch_seconds: i64,
    pub filter: PDeskFilter,
    /// 何日ぶん読んだか (`GET /desk?days=`)。
    pub days: u32,
    /// `GET /desk` の応答 (読めなければ `None` — 端末のものだけで並べる)。
    pub desk_json: Option<String>,
    pub notes: Vec<PDeskNoteInput>,
    pub personal: PDeskPersonal,
    /// 出すブランド (空 = すべて)。ブランドの分からない行 (ブログ・動画・自分の投稿の手応え) は常に出す。
    pub brand_ids: Vec<String>,
}

/// ブランドの絞り込みの 1 つ (並べないブランドを除いた、ブランドの並び順)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PDeskBrandOption {
    pub id: String,
    /// 短い名前 (「シャイニーカラーズ」)。
    pub label: String,
    pub color: Option<String>,
}

/// 絞り込みの既定: 設定の担当ブランド (担当・メイン)。決めていなければ空 (= すべて)。
pub fn default_brand_ids(brand_roles_json: &str, options: &[PDeskBrandOption]) -> Vec<String> {
    use crate::domain::brand_role::{brand_role_of, BrandRole};
    options
        .iter()
        .filter(|b| matches!(brand_role_of(brand_roles_json, &b.id), Some(BrandRole::Oshi | BrandRole::Main)))
        .map(|b| b.id.clone())
        .collect()
}

/// 行のブランド (分からなければ空 = 絞り込みに関わらず出す)。
fn item_brands(lookup: &dyn DeskLookup, desk: &DeskResponse, item: &PDeskItem) -> Vec<String> {
    let song_brands = |ids: &[String]| -> Vec<String> {
        ids.iter().filter_map(|id| lookup.song(id).and_then(|s| s.brand_id)).collect()
    };
    match (&item.kind, &item.link) {
        (PDeskKind::News, _) => {
            let id = item.id.trim_start_matches("news:");
            desk.news
                .iter()
                .find(|n| n.id == id)
                .map(|n| n.brands.iter().filter_map(|c| official_news_brand_id(c)).map(String::from).collect())
                .unwrap_or_default()
        }
        (PDeskKind::Schedule, _) => {
            let id = item.id.trim_start_matches("schedule:");
            desk.schedule
                .iter()
                .find(|n| n.id == id)
                .map(|n| n.brands.iter().filter_map(|c| official_news_brand_id(c)).map(String::from).collect())
                .unwrap_or_default()
        }
        // 結果の行 (`/me/poll-results` から作ったもの) は作るときにブランドで絞ってある。
        (PDeskKind::Poll | PDeskKind::PollResult, PDeskLink::Poll { poll_id }) => {
            let Some(p) = desk.polls.iter().find(|p| &p.id == poll_id) else { return vec![] };
            let mut b = p.scope_brand_ids.clone();
            if let (Some("idol"), Some(id)) = (p.subject_type.as_deref(), p.subject_id.as_deref()) {
                b.extend(lookup.idol(id).and_then(|i| i.brand_id));
            }
            b
        }
        (_, PDeskLink::Show { show_id }) => lookup.show(show_id).and_then(|s| s.brand_id).into_iter().collect(),
        (_, PDeskLink::Event { event_id }) => {
            lookup.shows_of_event(event_id).into_iter().next().and_then(|s| s.brand_id).into_iter().collect()
        }
        (_, PDeskLink::Idol { idol_id }) => lookup.idol(idol_id).and_then(|i| i.brand_id).into_iter().collect(),
        (_, PDeskLink::Song { song_id }) => song_brands(std::slice::from_ref(song_id)),
        (_, PDeskLink::Songs { song_ids, .. }) => song_brands(song_ids),
        _ => vec![],
    }
}

/// 最初に読む日数と、「もっと前を見る」の段。
pub const P_DESK_FIRST_DAYS: u32 = 14;
const MORE_DAYS: [u32; 2] = [30, 60];
/// 締切を出す先 (今日を含めて 4 日)。
const TICKET_WINDOW_DAYS: i64 = 3;
/// 予定の公演を出す先 (7 日)。
const LIVE_WINDOW_DAYS: i64 = 7;
/// 誕生日を残す長さ (今日を含めて 7 日)。
const BIRTHDAY_BACK_DAYS: i64 = 6;
/// 画面にこれだけ見えていたら既読にする (秒)。流し読みで既読になり、素通りでは既読にならない長さ。
pub const P_DESK_READ_AFTER_SECONDS: f64 = 1.5;
/// 覚えておく既読の id の数 (API の routes/desk.ts と同じ)。
pub const P_DESK_READ_IDS_MAX: usize = 1000;

/// 既読の id に足す (順は古いものから、重複は足さない、上限を超えたら古いものから落とす)。
pub fn merge_read_ids(mut read_ids: Vec<String>, add: &[String]) -> Vec<String> {
    let mut seen: HashSet<String> = read_ids.iter().cloned().collect();
    for id in add {
        if seen.insert(id.clone()) {
            read_ids.push(id.clone());
        }
    }
    let over = read_ids.len().saturating_sub(P_DESK_READ_IDS_MAX);
    read_ids.drain(..over);
    read_ids
}

/// 初めて開いたときの「すべて既読」の時刻: 今日 (JST) の 0 時。いきなり 2 週間ぶんを未読にしない。
pub fn first_read_before_ms(now_epoch_seconds: i64) -> i64 {
    crate::domain::jst_day::jst_midnight_epoch_seconds(&jst_today(now_epoch_seconds)).unwrap_or(now_epoch_seconds) * 1000
}

/// 一度に届ける投票の依頼の数。
const POLL_REQUESTS_SHOWN: usize = 5;
/// 1 日に 1 件ずつ並べるお題の結果の数。これを超えたら、ここから 1 件減らして残りを「ほか N件」の 1 行にまとめる
/// (1 日に 10 件以上の結果が出る人がいる。2026-12-21 fuga「この形で作って」)。
const POLL_RESULTS_PER_DAY: usize = 3;
/// 詳細に並べる曲名の数。
const TITLES_SHOWN: usize = 3;

// ---------------------------------------------------------------------------
// マスタを引く口 (本番は Snapshot、テストは手で組む)
// ---------------------------------------------------------------------------

pub struct DeskBrand {
    pub short_name: String,
    pub color: Option<String>,
}

pub struct DeskSong {
    pub title: String,
    pub brand_id: Option<String>,
    pub artwork_url: Option<String>,
}

pub struct DeskShow {
    pub id: String,
    pub name: String,
    pub date: String,
    pub venue: Option<String>,
    pub event_id: String,
    pub event_name: String,
    pub brand_id: Option<String>,
}

pub struct DeskIdol {
    pub id: String,
    pub name: String,
    pub brand_id: Option<String>,
    pub color: Option<String>,
    /// `--MM-dd` / `yyyy-MM-dd`。
    pub birthday: Option<String>,
}

pub trait DeskLookup {
    fn brand(&self, id: &str) -> Option<DeskBrand>;
    fn song(&self, id: &str) -> Option<DeskSong>;
    fn show(&self, id: &str) -> Option<DeskShow>;
    fn idol(&self, id: &str) -> Option<DeskIdol>;
    /// そのライブの公演 (日付順)。
    fn shows_of_event(&self, event_id: &str) -> Vec<DeskShow>;
    /// 全ライブ横断の締切・当落 (近い順)。
    fn ticket_deadlines(&self, now_epoch_seconds: i64) -> Vec<TicketSaleDeadline>;
}

// ---------------------------------------------------------------------------
// GET /desk の応答
// ---------------------------------------------------------------------------

#[derive(serde::Deserialize, Default)]
#[serde(default)]
struct DeskResponse {
    news: Vec<NewsJson>,
    schedule: Vec<ScheduleJson>,
    videos: Vec<VideoJson>,
    updates: Vec<UpdateJson>,
    polls: Vec<PollJson>,
}

#[derive(serde::Deserialize, Default)]
#[serde(default, rename_all = "camelCase")]
struct NewsJson {
    id: String,
    title: String,
    brands: Vec<String>,
    url: String,
    published_at: i64,
}

#[derive(serde::Deserialize, Default)]
#[serde(default, rename_all = "camelCase")]
struct ScheduleJson {
    id: String,
    title: String,
    kinds: Vec<String>,
    brands: Vec<String>,
    url: String,
    starts_at: i64,
    ends_at: i64,
}

/// 公式スケジュールの小分類の言葉と記号。ライブ・イベント (`EVENT`) はアプリのライブの情報と重なるので出さない (`None`)。
fn schedule_kind(kinds: &[String]) -> Option<(Vec<&'static str>, PDeskSymbol)> {
    if kinds.iter().any(|k| k == "EVENT" || k == "LIVE-EVENT") {
        return None;
    }
    let mut labels = Vec::new();
    let mut symbol = None;
    for k in kinds {
        let (label, sym) = match k.as_str() {
            "RADIO" => (tr("ラジオ"), PDeskSymbol::Radio),
            "LIVESTREAM" => (tr("生配信"), PDeskSymbol::Stream),
            "GAME" => (tr("ゲーム"), PDeskSymbol::Game),
            "GOODS" => (tr("グッズ"), PDeskSymbol::Goods),
            "COLLABO-CAMP" => (tr("コラボ・キャンペーン"), PDeskSymbol::Calendar),
            "ANIME" => (tr("アニメ"), PDeskSymbol::Stream),
            "CD" => (tr("ミュージック"), PDeskSymbol::Calendar),
            _ => continue,
        };
        labels.push(label);
        symbol.get_or_insert(sym);
    }
    Some((labels, symbol.unwrap_or(PDeskSymbol::Calendar)))
}

/// いつの言い方 (`今日 21:00〜` / `明日` / `12/8〜3/7`)。
fn schedule_when(starts_at: i64, ends_at: i64, today: NaiveDate) -> String {
    let at = |ms: i64| DateTime::from_timestamp_millis(ms).map(|t| t.with_timezone(&jst()).naive_local());
    let (Some(s), Some(e)) = (at(starts_at), at(ends_at)) else { return String::new() };
    let day = |d: NaiveDate| match (d - today).num_days() {
        0 => tr("今日").to_string(),
        1 => tr("明日").to_string(),
        _ => md(d),
    };
    if e.date() > s.date() + Duration::days(1) {
        return trf("{from}〜{to}", &[("from", &md(s.date())), ("to", &md(e.date()))]);
    }
    let all_day = s.time() == chrono::NaiveTime::MIN && ends_at - starts_at >= 86_400_000 - 60_000;
    if all_day {
        day(s.date())
    } else {
        trf("{day} {time}〜", &[("day", &day(s.date())), ("time", &s.format("%H:%M"))])
    }
}

#[derive(serde::Deserialize, Default)]
#[serde(default, rename_all = "camelCase")]
struct VideoJson {
    id: String,
    title: String,
    channel: String,
    url: String,
    thumbnail: Option<String>,
    published_at: i64,
}

#[derive(serde::Deserialize, Default)]
#[serde(default, rename_all = "camelCase")]
struct UpdateJson {
    kind: String,
    subject_id: String,
    ids: Vec<String>,
    at: i64,
}

/// `GET /me/poll-results` の応答。
#[derive(serde::Deserialize, Default)]
#[serde(default)]
struct PollResultsResponse {
    polls: Vec<PollResultJson>,
}

#[derive(serde::Deserialize, Default)]
#[serde(default, rename_all = "camelCase")]
struct PollResultJson {
    id: String,
    title: String,
    ends_at: i64,
    hide_interim: bool,
    target_type: String,
    subject_type: Option<String>,
    subject_id: Option<String>,
    scope_brand_ids: Vec<String>,
    /// 順位の高い順。
    picks: Vec<PollPickJson>,
}

#[derive(serde::Deserialize, Default)]
#[serde(default, rename_all = "camelCase")]
struct PollPickJson {
    entity_id: String,
    rank: u32,
    tied: bool,
}

/// 結果の行の下の行。投票先の名前は曲・アイドル・公演のときだけ引ける。
fn poll_result_detail(lookup: &dyn DeskLookup, poll: &PollResultJson) -> Option<String> {
    if poll.hide_interim {
        // 途中の票を伏せていたお題は、行で順位を見せない (開いて見る)。
        return Some("伏せていた順位が出ました".into());
    }
    let mut picks: Vec<&PollPickJson> = poll.picks.iter().filter(|p| p.rank > 0).collect();
    picks.sort_by_key(|p| p.rank);
    let best = picks.first()?;
    let name = match poll.target_type.as_str() {
        "song" => lookup.song(&best.entity_id).map(|s| s.title),
        "idol" => lookup.idol(&best.entity_id).map(|i| i.name),
        "show" => lookup.show(&best.entity_id).map(|s| s.name),
        _ => None,
    }
    .filter(|n| !n.is_empty());
    let rank = if best.tied { format!("同率 {}位", best.rank) } else { format!("{}位", best.rank) };
    Some(match (name, picks.len()) {
        (Some(n), 1) if best.rank == 1 => format!("投票した「{n}」が {rank}"),
        (Some(n), 1) => format!("投票した「{n}」は {rank}"),
        (Some(n), k) => {
            let unit = match poll.target_type.as_str() {
                "idol" => "人",
                "song" => "曲",
                _ => "つ",
            };
            format!("投票した{k}{unit}のうち「{n}」が {rank}")
        }
        (None, 1) => format!("投票先は {rank}"),
        (None, _) => format!("投票先のうち最高は {rank}"),
    })
}

#[derive(serde::Deserialize, Default)]
#[serde(default, rename_all = "camelCase")]
struct PollJson {
    id: String,
    title: String,
    created_at: i64,
    ends_at: i64,
    /// 途中の票を伏せるお題の受付中は null。
    total_votes: Option<i64>,
    subject_type: Option<String>,
    subject_id: Option<String>,
    scope_brand_ids: Vec<String>,
}

/// 公式ポータルのブランドの code → アプリの brand_id。`OTHER` と知らない code は `None`。
pub fn official_news_brand_id(code: &str) -> Option<&'static str> {
    match code.trim().to_ascii_uppercase().as_str() {
        "IDOLMASTER" => Some("765as"),
        "CINDERELLAGIRLS" => Some("cg"),
        "MILLIONLIVE" => Some("ml"),
        "SIDEM" => Some("sidem"),
        "SHINYCOLORS" => Some("sc"),
        "GAKUEN" => Some("gakuen"),
        _ => None,
    }
}

// ---------------------------------------------------------------------------
// 組み立て
// ---------------------------------------------------------------------------

struct Entry {
    item: PDeskItem,
    /// JST の日 (yyyy-MM-dd)。これからの予定は今日。
    day: String,
    /// 日の中の並び: 自分のもの → `order` の小さい順 → これからの予定 (近い順) → 新しい順。
    upcoming_at: Option<i64>,
    at_ms: i64,
    /// 日の中で決めた並び (お題の結果の行)。ほかの行は 0。
    order: u32,
}

fn day_of_ms(ms: i64) -> String {
    DateTime::from_timestamp_millis(ms)
        .map(|t| t.with_timezone(&jst()).format("%Y-%m-%d").to_string())
        .unwrap_or_default()
}

/// D1 の `datetime('now')` (`yyyy-MM-dd HH:MM:SS`、UTC) か RFC 3339 → epoch ミリ秒。
fn sql_time_ms(v: &str) -> Option<i64> {
    let v = v.trim();
    if let Ok(t) = DateTime::parse_from_rfc3339(v) {
        return Some(t.timestamp_millis());
    }
    chrono::NaiveDateTime::parse_from_str(v, "%Y-%m-%d %H:%M:%S").ok().map(|t| t.and_utc().timestamp_millis())
}

fn parse_day(day: &str) -> Option<NaiveDate> {
    NaiveDate::parse_from_str(day, "%Y-%m-%d").ok()
}

fn md(d: NaiveDate) -> String {
    format!("{}/{}", d.month(), d.day())
}

fn md_ja(d: NaiveDate) -> String {
    trf("{m}月{d}日", &[("m", &d.month()), ("d", &d.day())])
}

/// これからの日までの言い方 (`今日` / `明日` / `あと N 日`)。
fn until_label(day: NaiveDate, today: NaiveDate) -> String {
    match (day - today).num_days() {
        d if d <= 0 => tr("今日").to_string(),
        1 => tr("明日").to_string(),
        d => trf("あと {d} 日", &[("d", &d)]),
    }
}

fn join_titles(titles: &[String]) -> String {
    let shown = titles.iter().take(TITLES_SHOWN).cloned().collect::<Vec<_>>().join(tr("、"));
    if titles.len() > TITLES_SHOWN { trf("{titles} ほか", &[("titles", &shown)]) } else { shown }
}

pub fn filter_options() -> Vec<PDeskFilterOption> {
    [
        (PDeskFilter::All, tr("すべて")),
        (PDeskFilter::News, tr("ニュース")),
        (PDeskFilter::Video, tr("動画")),
        (PDeskFilter::Schedule, tr("予定")),
        (PDeskFilter::App, tr("アプリ")),
    ]
    .into_iter()
    .map(|(filter, label)| PDeskFilterOption { filter, label: label.to_string() })
    .collect()
}

fn empty_message(filter: PDeskFilter) -> &'static str {
    match filter {
        PDeskFilter::All => tr("まだ何も届いていません"),
        PDeskFilter::News => tr("この期間の公式ニュースはありません"),
        PDeskFilter::Video => tr("この期間の公式動画はありません"),
        PDeskFilter::Schedule => tr("近い予定はありません。ライブに参加の印やお気に入りを付けると、ここに出ます"),
        PDeskFilter::Notes => tr("ブログはまだありません"),
        PDeskFilter::App => tr("この期間のアプリの更新はありません"),
    }
}

pub fn build_p_desk(lookup: &dyn DeskLookup, req: &PDeskRequest) -> PDesk {
    let now_ms = req.now_epoch_seconds * 1000;
    let today_s = jst_today(req.now_epoch_seconds);
    let today = parse_day(&today_s).unwrap_or_default();
    let p = &req.personal;
    let attended: HashSet<&str> = p.attended_show_ids.iter().map(String::as_str).collect();
    let planned: HashSet<&str> = p.planned_event_ids.iter().map(String::as_str).collect();
    let voted: HashSet<&str> = p.voted_poll_ids.iter().map(String::as_str).collect();
    let picks: Vec<DeskIdol> = p.pick_idol_ids.iter().filter_map(|id| lookup.idol(id)).collect();
    let pick_brands: HashSet<String> = picks.iter().filter_map(|i| i.brand_id.clone()).collect();
    let brand_color = |id: Option<&str>| id.and_then(|b| lookup.brand(b)).and_then(|b| b.color);

    let desk: DeskResponse = req
        .desk_json
        .as_deref()
        .and_then(|j| serde_json::from_str(j).ok())
        .unwrap_or_default();
    let mut entries: Vec<Entry> = Vec::new();
    let mut push = |item: PDeskItem, at_ms: i64, upcoming_day: Option<NaiveDate>| {
        let (day, upcoming_at) = match upcoming_day {
            Some(d) if d >= today => (today_s.clone(), Some(at_ms)),
            _ => (day_of_ms(at_ms), None),
        };
        entries.push(Entry { item, day, upcoming_at, at_ms, order: 0 });
    };

    // ---- 公式ニュース ----
    for n in &desk.news {
        if n.id.is_empty() || n.title.is_empty() || !n.url.starts_with("https://") {
            continue;
        }
        let brand_ids: Vec<&str> = n.brands.iter().filter_map(|c| official_news_brand_id(c)).collect();
        let names: Vec<String> = brand_ids.iter().filter_map(|b| lookup.brand(b)).map(|b| b.short_name).collect();
        let mut kicker = vec![tr("公式ニュース").to_string()];
        if !names.is_empty() {
            kicker.push(names.join(tr("・")));
        }
        kicker.push(relative_time(n.published_at, now_ms));
        push(
            PDeskItem {
                id: format!("news:{}", n.id),
                kind: PDeskKind::News,
                leading: PDeskLeading::News,
                accent_color: brand_color(brand_ids.first().copied()),
                kicker: kicker.join(" · "),
                title: n.title.clone(),
                detail: Some(tr("公式サイトで開く").into()),
                link: PDeskLink::Url { url: n.url.clone() },
                is_mine: false,
                is_unread: false,
                marks_read_on_view: true,
                marker_above: false,
            },
            n.published_at,
            None,
        );
    }

    // ---- 公式スケジュール (今日と明日に始まるもの。今日の見出しの下に、始まりの早い順) ----
    for sc in &desk.schedule {
        if sc.id.is_empty() || sc.title.is_empty() || !sc.url.starts_with("https://idolmaster-official.jp/") {
            continue;
        }
        let Some(start_day) = parse_day(&day_of_ms(sc.starts_at)) else { continue };
        if !(0..=1).contains(&(start_day - today).num_days()) {
            continue;
        }
        let Some((labels, symbol)) = schedule_kind(&sc.kinds) else { continue };
        let brand_ids: Vec<&str> = sc.brands.iter().filter_map(|c| official_news_brand_id(c)).collect();
        let names: Vec<String> = brand_ids.iter().filter_map(|b| lookup.brand(b)).map(|b| b.short_name).collect();
        let mut kicker = vec![tr("公式スケジュール").to_string()];
        // 全ブランドに出るもの (IM@S RADIO など) は名前を並べない。
        if !names.is_empty() && names.len() <= 2 {
            kicker.push(names.join(tr("・")));
        }
        kicker.push(schedule_when(sc.starts_at, sc.ends_at, today));
        push(
            PDeskItem {
                id: format!("schedule:{}", sc.id),
                kind: PDeskKind::Schedule,
                leading: PDeskLeading::Symbol { symbol },
                accent_color: if brand_ids.len() == 1 { brand_color(brand_ids.first().copied()) } else { None },
                kicker: kicker.join(" · "),
                title: sc.title.clone(),
                detail: (!labels.is_empty()).then(|| labels.join("・")),
                link: PDeskLink::Url { url: sc.url.clone() },
                is_mine: brand_ids.iter().any(|b| pick_brands.contains(*b)) && brand_ids.len() <= 2,
                is_unread: false,
                marks_read_on_view: true,
                marker_above: false,
            },
            sc.starts_at,
            Some(start_day),
        );
    }

    // ---- 公式 YouTube の新着 ----
    for v in &desk.videos {
        if v.id.is_empty() || v.title.is_empty() || !v.url.starts_with("https://www.youtube.com/") {
            continue;
        }
        let mut kicker = vec![tr("公式動画").to_string()];
        if !v.channel.is_empty() {
            kicker.push(v.channel.clone());
        }
        kicker.push(relative_time(v.published_at, now_ms));
        push(
            PDeskItem {
                id: format!("video:{}", v.id),
                kind: PDeskKind::Video,
                leading: PDeskLeading::Artwork {
                    url: v.thumbnail.clone().filter(|u| u.starts_with("https://")),
                    color: None,
                    title: v.title.clone(),
                },
                accent_color: None,
                kicker: kicker.join(" · "),
                title: v.title.clone(),
                detail: Some(tr("YouTube で開く").into()),
                link: PDeskLink::Url { url: v.url.clone() },
                is_mine: false,
                is_unread: false,
                marks_read_on_view: true,
                marker_above: false,
            },
            v.published_at,
            None,
        );
    }

    // ---- アプリの更新 ----
    for u in &desk.updates {
        match u.kind.as_str() {
            "setlist" => {
                let Some(show) = lookup.show(&u.subject_id) else { continue };
                if u.ids.is_empty() {
                    continue;
                }
                let mine = attended.contains(show.id.as_str()) || planned.contains(show.event_id.as_str());
                let place = if show.name.is_empty() || show.name == show.event_name {
                    show.event_name.clone()
                } else {
                    format!("{} {}", show.event_name, show.name)
                };
                let detail = trf(
                    if mine { tr("{place} · {n} 曲。あなたが参加した公演です") } else { tr("{place} · {n} 曲") },
                    &[("place", &place), ("n", &u.ids.len())],
                );
                push(
                    PDeskItem {
                        id: format!("setlist:{}:{}:{}", show.id, day_of_ms(u.at), u.ids.len()),
                        kind: PDeskKind::Setlist,
                        leading: PDeskLeading::Symbol { symbol: PDeskSymbol::Setlist },
                        accent_color: brand_color(show.brand_id.as_deref()),
                        kicker: tr("アプリの更新 · セトリ").into(),
                        title: tr("セトリが入りました").into(),
                        detail: Some(detail),
                        link: PDeskLink::Show { show_id: show.id.clone() },
                        is_mine: mine,
                        is_unread: false,
                        marks_read_on_view: true,
                        marker_above: false,
                    },
                    u.at,
                    None,
                );
            }
            "songs" | "lyrics" => {
                let songs: Vec<(String, DeskSong)> =
                    u.ids.iter().filter_map(|id| lookup.song(id).map(|s| (id.clone(), s))).collect();
                let Some((first_id, first)) = songs.first() else { continue };
                let titles: Vec<String> = songs.iter().map(|(_, s)| s.title.clone()).collect();
                let ids: Vec<String> = songs.iter().map(|(id, _)| id.clone()).collect();
                let is_songs = u.kind == "songs";
                let mine = is_songs && songs.iter().any(|(_, s)| s.brand_id.as_ref().is_some_and(|b| pick_brands.contains(b)));
                let link = if ids.len() == 1 {
                    PDeskLink::Song { song_id: first_id.clone() }
                } else {
                    PDeskLink::Songs {
                        song_ids: ids.clone(),
                        title: if is_songs { tr("新しく入った曲").into() } else { tr("歌詞が公開された曲").into() },
                    }
                };
                let color = brand_color(first.brand_id.as_deref());
                push(
                    PDeskItem {
                        id: format!("{}:{}:{}", u.kind, day_of_ms(u.at), ids.len()),
                        kind: if is_songs { PDeskKind::Songs } else { PDeskKind::Lyrics },
                        leading: if is_songs {
                            PDeskLeading::Artwork { url: first.artwork_url.clone(), color: color.clone(), title: first.title.clone() }
                        } else {
                            PDeskLeading::Symbol { symbol: PDeskSymbol::Lyrics }
                        },
                        accent_color: color,
                        kicker: if is_songs { tr("アプリの更新 · 楽曲").into() } else { tr("アプリの更新 · 歌詞").into() },
                        title: if is_songs {
                            trf("新曲を {n} 曲登録しました", &[("n", &ids.len())])
                        } else {
                            trf("歌詞が {n} 曲公開されました", &[("n", &ids.len())])
                        },
                        detail: Some(join_titles(&titles)),
                        link,
                        is_mine: mine,
                        is_unread: false,
                        marks_read_on_view: true,
                        marker_above: false,
                    },
                    u.at,
                    None,
                );
            }
            _ => {}
        }
    }

    // ---- お題: 投票の依頼 (受付中でまだ投票していないもの) と、投票したお題の結果 ----
    let poll_results: Option<PollResultsResponse> =
        p.poll_results_json.as_deref().and_then(|j| serde_json::from_str(j).ok());
    let mut requests: Vec<(bool, i64, PDeskItem)> = Vec::new();
    for poll in &desk.polls {
        if poll.id.is_empty() || poll.title.is_empty() {
            continue;
        }
        let has_voted = voted.contains(poll.id.as_str());
        let votes = poll.total_votes.filter(|n| *n > 0).map(|n| trf("{n} 票", &[("n", &n)]));
        if poll.ends_at <= now_ms {
            // 締め切った: 投票したお題だけ、締切の日に「結果が出ました」。
            // `/me/poll-results` を読めたときは、結果の行はそちらから作る (下)。
            if !has_voted || poll_results.is_some() {
                continue;
            }
            push(
                PDeskItem {
                    id: format!("poll_result:{}", poll.id),
                    kind: PDeskKind::PollResult,
                    leading: PDeskLeading::Symbol { symbol: PDeskSymbol::Poll },
                    accent_color: None,
                    kicker: tr("お題の結果").into(),
                    title: trf("「{title}」の結果が出ました", &[("title", &poll.title)]),
                    detail: votes,
                    link: PDeskLink::Poll { poll_id: poll.id.clone() },
                    is_mine: true,
                    is_unread: false,
                    marks_read_on_view: true,
                    marker_above: false,
                },
                poll.ends_at,
                None,
            );
            continue;
        }
        if has_voted {
            continue;
        }
        let mine = match (poll.subject_type.as_deref(), poll.subject_id.as_deref()) {
            (Some("idol"), Some(id)) => p.pick_idol_ids.iter().any(|x| x == id),
            (Some("show"), Some(id)) => attended.contains(id),
            (Some("event"), Some(id)) => planned.contains(id),
            _ => false,
        } || poll.scope_brand_ids.iter().any(|b| pick_brands.contains(b));
        let left = (poll.ends_at - now_ms) / 1000;
        let remain = if left >= 86_400 {
            trf("あと {n} 日", &[("n", &(left / 86_400))])
        } else if left >= 3_600 {
            trf("あと {n} 時間", &[("n", &(left / 3_600))])
        } else {
            tr("まもなく締切").into()
        };
        let detail = match votes {
            Some(v) => trf("{v} · まだ投票していません", &[("v", &v)]),
            None => tr("まだ投票していません").into(),
        };
        requests.push((
            mine,
            poll.ends_at,
            PDeskItem {
                id: format!("poll:{}", poll.id),
                kind: PDeskKind::Poll,
                leading: PDeskLeading::Symbol { symbol: PDeskSymbol::Poll },
                accent_color: None,
                kicker: trf("投票の依頼 · {remain}", &[("remain", &remain)]),
                title: poll.title.clone(),
                detail: Some(detail),
                link: PDeskLink::Poll { poll_id: poll.id.clone() },
                is_mine: mine,
                is_unread: false,
                marks_read_on_view: true,
                marker_above: false,
            },
        ));
    }
    // 届く依頼は 担当・参加したものが先、あとは締切の近い順に、多すぎないところまで。
    requests.sort_by(|a, b| b.0.cmp(&a.0).then(a.1.cmp(&b.1)));
    for (_, ends_at, item) in requests.into_iter().take(POLL_REQUESTS_SHOWN) {
        push(item, ends_at, Some(today));
    }

    // ---- お題の結果 (`/me/poll-results`): 締切の日ごとに、自分に関係あるもの → 順位の高いもの → 新しいものの順に
    //      POLL_RESULTS_PER_DAY 件まで。多い日は残りを「ほか N件」の 1 行にまとめて投票の記録へ。
    let mut result_entries: Vec<Entry> = Vec::new();
    if let Some(results) = &poll_results {
        let wanted: HashSet<&str> = req.brand_ids.iter().map(String::as_str).collect();
        let mut by_day: std::collections::BTreeMap<String, Vec<(bool, u32, &PollResultJson)>> = Default::default();
        for poll in &results.polls {
            if poll.id.is_empty() || poll.title.is_empty() || poll.picks.is_empty() || poll.ends_at > now_ms {
                continue;
            }
            let idol_brand = match (poll.subject_type.as_deref(), poll.subject_id.as_deref()) {
                (Some("idol"), Some(id)) => lookup.idol(id).and_then(|i| i.brand_id),
                _ => None,
            };
            if !wanted.is_empty() {
                let brands: Vec<&str> = poll.scope_brand_ids.iter().map(String::as_str).chain(idol_brand.as_deref()).collect();
                if !brands.is_empty() && !brands.iter().any(|b| wanted.contains(b)) {
                    continue;
                }
            }
            let mine = match (poll.subject_type.as_deref(), poll.subject_id.as_deref()) {
                (Some("idol"), Some(id)) => p.pick_idol_ids.iter().any(|x| x == id),
                (Some("show"), Some(id)) => attended.contains(id),
                (Some("event"), Some(id)) => planned.contains(id),
                _ => false,
            } || poll.scope_brand_ids.iter().any(|b| pick_brands.contains(b));
            // 伏せていたお題は順位を出さないので、並びでは順位を見ない (最後に回さない)。
            let best = if poll.hide_interim { 1 } else { poll.picks.iter().map(|x| x.rank).filter(|r| *r > 0).min().unwrap_or(u32::MAX) };
            by_day.entry(day_of_ms(poll.ends_at)).or_default().push((mine, best, poll));
        }
        for (day, mut list) in by_day {
            list.sort_by(|a, b| b.0.cmp(&a.0).then(a.1.cmp(&b.1)).then(b.2.ends_at.cmp(&a.2.ends_at)).then(a.2.id.cmp(&b.2.id)));
            let shown = if list.len() > POLL_RESULTS_PER_DAY { POLL_RESULTS_PER_DAY - 1 } else { list.len() };
            for (i, (_, _, poll)) in list.iter().take(shown).enumerate() {
                result_entries.push(Entry {
                    item: PDeskItem {
                        id: format!("poll_result:{}", poll.id),
                        kind: PDeskKind::PollResult,
                        leading: PDeskLeading::Symbol { symbol: PDeskSymbol::Poll },
                        accent_color: None,
                        kicker: "お題の結果".into(),
                        title: poll.title.clone(),
                        detail: poll_result_detail(lookup, poll),
                        link: PDeskLink::Poll { poll_id: poll.id.clone() },
                        is_mine: true,
                        is_unread: false,
                        marks_read_on_view: true,
                        marker_above: false,
                    },
                    day: day.clone(),
                    upcoming_at: None,
                    at_ms: poll.ends_at,
                    order: i as u32 + 1,
                });
            }
            let rest = &list[shown..];
            if !rest.is_empty() {
                result_entries.push(Entry {
                    item: PDeskItem {
                        id: format!("poll_results_more:{}:{}", day, rest.len()),
                        kind: PDeskKind::PollResult,
                        leading: PDeskLeading::Symbol { symbol: PDeskSymbol::Poll },
                        accent_color: None,
                        kicker: "お題の結果".into(),
                        title: format!("ほか {}件のお題も締め切られました", rest.len()),
                        detail: Some("投票の記録で見る".into()),
                        link: PDeskLink::MyVotes,
                        is_mine: true,
                        is_unread: false,
                        marks_read_on_view: true,
                        marker_above: false,
                    },
                    day: day.clone(),
                    upcoming_at: None,
                    at_ms: rest.iter().map(|x| x.2.ends_at).max().unwrap_or(0),
                    order: shown as u32 + 1,
                });
            }
        }
    }

    // ---- ブログ ----
    for note in &req.notes {
        let mut detail = note.author_name.clone();
        if note.like_count > 0 {
            detail.push_str(&trf(" · いいね {n}", &[("n", &note.like_count)]));
        }
        push(
            PDeskItem {
                id: format!("note:{}", note.id),
                kind: PDeskKind::Note,
                leading: PDeskLeading::Person {
                    avatar_url: note.author_avatar_url.clone(),
                    monogram: user_avatar_monogram(&note.author_name),
                },
                accent_color: None,
                kicker: if note.following { tr("フォロー中のブログ").into() } else { tr("人気のブログ").into() },
                title: note.title.clone(),
                detail: Some(detail),
                link: PDeskLink::Note { note_id: note.id.clone() },
                is_mine: false,
                is_unread: false,
                marks_read_on_view: true,
                marker_above: false,
            },
            sql_time_ms(&note.published_at).unwrap_or(0),
            None,
        );
    }

    // ---- 自分の投稿の手応え (今) ----
    if p.new_my_lyrics > 0 {
        push(
            PDeskItem {
                id: format!("my_lyrics:{}", p.new_my_lyrics),
                kind: PDeskKind::MyLyrics,
                leading: PDeskLeading::Symbol { symbol: PDeskSymbol::Lyrics },
                accent_color: None,
                kicker: tr("あなたの投稿").into(),
                title: trf("あなたが投稿した歌詞が {n} 曲公開されました", &[("n", &p.new_my_lyrics)]),
                detail: None,
                link: PDeskLink::MyContributions,
                is_mine: true,
                is_unread: false,
                marks_read_on_view: true,
                marker_above: false,
            },
            now_ms,
            None,
        );
    }
    if p.new_my_goods > 0 {
        push(
            PDeskItem {
                id: format!("my_goods:{}", p.new_my_goods),
                kind: PDeskKind::MyGood,
                leading: PDeskLeading::Symbol { symbol: PDeskSymbol::Good },
                accent_color: None,
                kicker: tr("あなたの投稿").into(),
                title: trf("あなたの編集に Good が {count} 件届きました", &[("count", &p.new_my_goods)]),
                detail: None,
                link: PDeskLink::MyContributions,
                is_mine: true,
                is_unread: false,
                marks_read_on_view: true,
                marker_above: false,
            },
            now_ms,
            None,
        );
    }

    // ---- 予定の公演 (参加・お気に入り、7 日先まで。上の札の公演は除く) ----
    let mut seen_shows: HashSet<String> = HashSet::new();
    let mut shows: Vec<DeskShow> = Vec::new();
    for ev in &p.planned_event_ids {
        shows.extend(lookup.shows_of_event(ev));
    }
    shows.extend(p.attended_show_ids.iter().filter_map(|id| lookup.show(id)));
    for show in shows {
        if !seen_shows.insert(show.id.clone()) || p.pinned_show_id.as_deref() == Some(show.id.as_str()) {
            continue;
        }
        let Some(d) = parse_day(&show.date) else { continue };
        let ahead = (d - today).num_days();
        if !(0..=LIVE_WINDOW_DAYS).contains(&ahead) {
            continue;
        }
        let planned_here = attended.contains(show.id.as_str());
        let mut detail = vec![format!("{}({})", md_ja(d), weekday_of(d))];
        if !show.name.is_empty() && show.name != show.event_name {
            detail.push(show.name.clone());
        }
        if let Some(v) = show.venue.as_ref().filter(|v| !v.is_empty()) {
            detail.push(v.clone());
        }
        let label = if planned_here || planned.contains(show.event_id.as_str()) { tr("予定") } else { tr("お気に入り") };
        push(
            PDeskItem {
                id: format!("live:{}", show.id),
                kind: PDeskKind::Live,
                leading: PDeskLeading::Symbol { symbol: PDeskSymbol::Live },
                accent_color: brand_color(show.brand_id.as_deref()),
                kicker: format!("{label} · {}", until_label(d, today)),
                title: show.event_name.clone(),
                detail: Some(detail.join(" · ")),
                link: PDeskLink::Show { show_id: show.id.clone() },
                is_mine: true,
                is_unread: false,
                marks_read_on_view: true,
                marker_above: false,
            },
            // 同じ日の公演は日付の 0 時で揃える (近い順)。
            d.and_hms_opt(0, 0, 0).map(|t| t.and_utc().timestamp_millis()).unwrap_or(now_ms),
            Some(d),
        );
    }

    // ---- 締切の近いチケット (参加・お気に入りのライブか、担当のブランドのライブ) ----
    for t in lookup.ticket_deadlines(req.now_epoch_seconds) {
        let Some(d) = parse_day(&t.deadline_day) else { continue };
        let ahead = (d - today).num_days();
        if !(0..=TICKET_WINDOW_DAYS).contains(&ahead) {
            continue;
        }
        let event_brand_id = lookup.shows_of_event(&t.event_id).into_iter().next().and_then(|s| s.brand_id);
        let relevant = planned.contains(t.event_id.as_str())
            || event_brand_id.as_ref().is_some_and(|b| pick_brands.contains(b));
        if !relevant {
            continue;
        }
        let time = t.deadline_time.as_deref().map(|h| format!(" {h}")).unwrap_or_default();
        let (title, kicker) = match t.kind {
            TicketSaleDeadlineKind::Deadline => (
                trf("{name}の受付が {date}{time} まで", &[("name", &t.sale_name), ("date", &md(d)), ("time", &time)]),
                trf("チケット · {when}", &[("when", &if ahead == 0 { tr("今日まで").to_string() } else if ahead == 1 { tr("明日まで").to_string() } else { trf("あと {d} 日", &[("d", &ahead)]) })]),
            ),
            TicketSaleDeadlineKind::AwaitingResult => (
                trf("{name}の当落発表 {date}{time}", &[("name", &t.sale_name), ("date", &md(d)), ("time", &time)]),
                trf("チケット · {when}", &[("when", &until_label(d, today))]),
            ),
        };
        push(
            PDeskItem {
                id: format!("ticket:{}", t.sale_id),
                kind: PDeskKind::Ticket,
                leading: PDeskLeading::Symbol { symbol: PDeskSymbol::Ticket },
                accent_color: t.brand_color.clone(),
                kicker,
                title,
                detail: Some(t.event_name.clone()),
                link: PDeskLink::Event { event_id: t.event_id.clone() },
                is_mine: true,
                is_unread: false,
                marks_read_on_view: true,
                marker_above: false,
            },
            d.and_hms_opt(23, 59, 0).map(|x| x.and_utc().timestamp_millis()).unwrap_or(now_ms),
            Some(d),
        );
    }

    // ---- 担当の誕生日 (今日から 6 日前まで) ----
    for idol in &picks {
        let Some(bd) = idol.birthday.as_deref() else { continue };
        let mmdd = bd.rsplit('-').take(2).collect::<Vec<_>>();
        let (Some(dd), Some(mm)) = (mmdd.first().and_then(|s| s.parse::<u32>().ok()), mmdd.get(1).and_then(|s| s.parse::<u32>().ok())) else {
            continue;
        };
        for back in 0..=BIRTHDAY_BACK_DAYS {
            let d = today - Duration::days(back);
            if d.month() != mm || d.day() != dd {
                continue;
            }
            let title = if back == 0 {
                trf("今日は{name}の誕生日です", &[("name", &idol.name)])
            } else {
                trf("{date}は{name}の誕生日でした", &[("date", &md_ja(d)), ("name", &idol.name)])
            };
            let at = if back == 0 {
                now_ms
            } else {
                d.and_hms_opt(0, 0, 0).map(|t| t.and_utc().timestamp_millis() - 9 * 3_600_000).unwrap_or(now_ms)
            };
            push(
                PDeskItem {
                    id: format!("birthday:{}:{}", idol.id, d),
                    kind: PDeskKind::Birthday,
                    leading: PDeskLeading::Idol { idol_id: idol.id.clone() },
                    accent_color: idol.color.clone().or_else(|| brand_color(idol.brand_id.as_deref())),
                    kicker: tr("担当の誕生日").into(),
                    title,
                    detail: None,
                    link: PDeskLink::Idol { idol_id: idol.id.clone() },
                    is_mine: true,
                    is_unread: false,
                    marks_read_on_view: true,
                    marker_above: false,
                },
                at,
                None,
            );
        }
    }

    entries.extend(result_entries);

    // ---- ブランドの絞り込み (分からない行は残す) ----
    if !req.brand_ids.is_empty() {
        let wanted: HashSet<&str> = req.brand_ids.iter().map(String::as_str).collect();
        entries.retain(|e| {
            let b = item_brands(lookup, &desk, &e.item);
            b.is_empty() || b.iter().any(|x| wanted.contains(x.as_str()))
        });
    }

    // ---- 既読 ----
    let read: HashSet<&str> = p.read_ids.iter().map(String::as_str).collect();
    for e in entries.iter_mut() {
        e.item.is_unread = !read.contains(e.item.id.as_str()) && (e.upcoming_at.is_some() || e.at_ms > p.read_before_ms);
    }
    let unread_count = {
        let mut ids: HashSet<&str> = HashSet::new();
        for e in entries.iter().filter(|e| e.item.is_unread && e.day <= today_s) {
            ids.insert(e.item.id.as_str());
        }
        ids.len() as u32
    };

    // ---- 絞って日ごとに束ねる ----
    let mut entries: Vec<Entry> = entries
        .into_iter()
        .filter(|e| req.filter == PDeskFilter::All || e.item.kind.filter() == req.filter)
        .filter(|e| e.day <= today_s)
        .collect();
    entries.sort_by(|a, b| {
        b.day
            .cmp(&a.day)
            .then(b.item.is_mine.cmp(&a.item.is_mine))
            .then(a.order.cmp(&b.order))
            .then(b.upcoming_at.is_some().cmp(&a.upcoming_at.is_some()))
            .then(a.upcoming_at.cmp(&b.upcoming_at))
            .then(b.at_ms.cmp(&a.at_ms))
            .then(a.item.id.cmp(&b.item.id))
    });
    // 「ここまで読んだ」: 前に見たときより古い最初の行 (それより上に新しい行があるときだけ)。
    if let Some(seen_at) = p.seen_before_ms {
        if let Some(i) = entries.iter().position(|e| e.upcoming_at.is_none() && e.at_ms <= seen_at) {
            if i > 0 {
                entries[i].item.marker_above = true;
            }
        }
    }
    let yesterday = today - Duration::days(1);
    let mut days: Vec<PDeskDay> = Vec::new();
    let mut last_day: Option<String> = None;
    let mut seen: HashSet<String> = HashSet::new();
    for e in entries {
        if !seen.insert(e.item.id.clone()) {
            continue;
        }
        if last_day.as_deref() != Some(e.day.as_str()) {
            let d = parse_day(&e.day).unwrap_or(today);
            let title = if d == today {
                tr("今日").to_string()
            } else if d == yesterday {
                tr("昨日").to_string()
            } else {
                md_ja(d)
            };
            let sub = if d == today || d == yesterday { md(d) } else { format!("({})", weekday_of(d)) };
            days.push(PDeskDay { title, sub, items: vec![] });
            last_day = Some(e.day.clone());
        }
        let day = days.last_mut().expect("直前に足した");
        let mut item = e.item;
        // 日の先頭の行には線を引かない。日の見出しが既に区切りになっていて、面の上端に線だけが
        // 浮いて見えた (2026-12-13)。既読は行の沈んだ地と薄い文字で伝わる。
        if day.items.is_empty() {
            item.marker_above = false;
        }
        day.items.push(item);
    }
    let more_days = MORE_DAYS.iter().copied().find(|d| *d > req.days);
    PDesk {
        filters: filter_options(),
        empty_message: days.is_empty().then(|| empty_message(req.filter).to_string()),
        days,
        more_days,
        unread_count,
    }
}

// ---------------------------------------------------------------------------
// Snapshot を引く口
// ---------------------------------------------------------------------------

/// 絞り込みに並べるブランド (担当ブランドの設定と同じ並び・同じ除外)。
pub fn brand_options(snap: &crate::domain::snapshot::Snapshot) -> Vec<PDeskBrandOption> {
    use crate::domain::brand_role::{listed_brands, BrandRoleBrand};
    let all: Vec<BrandRoleBrand> = snap
        .brands
        .iter()
        .map(|b| BrandRoleBrand { id: b.id.clone(), label: b.short_name.clone(), color: b.color.clone(), sort_order: b.sort_order })
        .collect();
    listed_brands(&all)
        .into_iter()
        .map(|b| PDeskBrandOption { id: b.id.clone(), label: b.label.clone(), color: b.color.clone() })
        .collect()
}

impl DeskLookup for crate::domain::snapshot::Snapshot {
    fn brand(&self, id: &str) -> Option<DeskBrand> {
        crate::domain::snapshot::Snapshot::brand(self, id).map(|b| DeskBrand { short_name: b.short_name.clone(), color: b.color.clone() })
    }

    fn song(&self, id: &str) -> Option<DeskSong> {
        crate::domain::snapshot::Snapshot::song(self, id).map(|s| DeskSong {
            title: s.title.clone(),
            brand_id: s.brand_id.clone(),
            artwork_url: s.artwork_url.clone(),
        })
    }

    fn show(&self, id: &str) -> Option<DeskShow> {
        let show = crate::domain::snapshot::Snapshot::show(self, id)?;
        let event = self.events.get(show.event as usize)?;
        Some(DeskShow {
            id: show.id.clone(),
            name: show.name.clone(),
            date: show.date.clone(),
            venue: show.venue.clone(),
            event_id: event.id.clone(),
            event_name: event.name.clone(),
            brand_id: event.brand_id.clone(),
        })
    }

    fn idol(&self, id: &str) -> Option<DeskIdol> {
        crate::domain::snapshot::Snapshot::idol(self, id).map(|i| DeskIdol {
            id: i.id.clone(),
            name: i.name.clone(),
            brand_id: i.brand_id.clone(),
            color: i.color.clone(),
            birthday: i.birthday.clone(),
        })
    }

    fn shows_of_event(&self, event_id: &str) -> Vec<DeskShow> {
        let Some(ei) = self.events.iter().position(|e| e.id == event_id) else { return vec![] };
        let mut shows: Vec<DeskShow> = self
            .shows
            .iter()
            .filter(|s| s.event as usize == ei)
            .filter_map(|s| DeskLookup::show(self, &s.id))
            .collect();
        shows.sort_by(|a, b| a.date.cmp(&b.date));
        shows
    }

    fn ticket_deadlines(&self, now_epoch_seconds: i64) -> Vec<TicketSaleDeadline> {
        crate::domain::ticket_sales::deadlines(self, now_epoch_seconds, 200)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    /// 2026-12-05 12:00 JST。
    const NOW: i64 = 1_796_439_600;

    #[derive(Default)]
    struct Fake {
        songs: HashMap<String, (String, Option<String>)>,
        shows: Vec<(String, String, String, String, String, Option<String>)>,
        idols: Vec<(String, String, Option<String>, Option<String>)>,
        deadlines: Vec<TicketSaleDeadline>,
    }

    impl DeskLookup for Fake {
        fn brand(&self, id: &str) -> Option<DeskBrand> {
            let (name, color) = match id {
                "sidem" => ("SideM", "#0fbe94"),
                "sc" => ("シャイニーカラーズ", "#8dbbff"),
                "cg" => ("シンデレラ", "#2681c8"),
                _ => return None,
            };
            Some(DeskBrand { short_name: name.into(), color: Some(color.into()) })
        }
        fn song(&self, id: &str) -> Option<DeskSong> {
            self.songs.get(id).map(|(t, b)| DeskSong { title: t.clone(), brand_id: b.clone(), artwork_url: None })
        }
        fn show(&self, id: &str) -> Option<DeskShow> {
            self.shows.iter().find(|s| s.0 == id).map(|s| DeskShow {
                id: s.0.clone(),
                name: s.1.clone(),
                date: s.2.clone(),
                venue: None,
                event_id: s.3.clone(),
                event_name: s.4.clone(),
                brand_id: s.5.clone(),
            })
        }
        fn idol(&self, id: &str) -> Option<DeskIdol> {
            self.idols.iter().find(|i| i.0 == id).map(|i| DeskIdol {
                id: i.0.clone(),
                name: i.1.clone(),
                brand_id: i.2.clone(),
                color: None,
                birthday: i.3.clone(),
            })
        }
        fn shows_of_event(&self, event_id: &str) -> Vec<DeskShow> {
            self.shows.iter().filter(|s| s.3 == event_id).filter_map(|s| self.show(&s.0)).collect()
        }
        fn ticket_deadlines(&self, _: i64) -> Vec<TicketSaleDeadline> {
            self.deadlines.clone()
        }
    }

    fn req(json: &str) -> PDeskRequest {
        PDeskRequest {
            now_epoch_seconds: NOW,
            filter: PDeskFilter::All,
            days: P_DESK_FIRST_DAYS,
            desk_json: Some(json.into()),
            notes: vec![],
            personal: PDeskPersonal::default(),
            brand_ids: vec![],
        }
    }

    const HOUR: i64 = 3_600_000;

    #[test]
    fn news_carries_brand_and_relative_time_and_opens_the_official_page() {
        let json = format!(
            r#"{{"news":[{{"id":"01_1","title":"グッズ","brands":["SIDEM","OTHER"],"url":"https://idolmaster-official.jp/news/01_1.html","publishedAt":{}}}]}}"#,
            NOW * 1000 - 2 * HOUR
        );
        let desk = build_p_desk(&Fake::default(), &req(&json));
        assert_eq!(desk.days.len(), 1);
        assert_eq!(desk.days[0].title, "今日");
        assert_eq!(desk.days[0].sub, "12/5");
        let item = &desk.days[0].items[0];
        assert_eq!(item.kicker, "公式ニュース · SideM · 2時間前");
        assert_eq!(item.accent_color.as_deref(), Some("#0fbe94"));
        assert_eq!(item.link, PDeskLink::Url { url: "https://idolmaster-official.jp/news/01_1.html".into() });
    }

    #[test]
    fn official_videos_have_their_own_filter_and_open_youtube() {
        let json = format!(
            r#"{{"videos":[{{"id":"v1","title":"MV","channel":"アイドルマスターチャンネル","url":"https://www.youtube.com/watch?v=v1","thumbnail":"https://i2.ytimg.com/vi/v1/hqdefault.jpg","publishedAt":{}}},
                          {{"id":"bad","title":"x","channel":"c","url":"https://evil.example/v","publishedAt":{}}}]}}"#,
            NOW * 1000 - 3 * HOUR,
            NOW * 1000
        );
        let mut r = req(&json);
        r.filter = PDeskFilter::News;
        assert!(build_p_desk(&Fake::default(), &r).days.is_empty(), "ニュースには混ぜない");
        r.filter = PDeskFilter::Video;
        let desk = build_p_desk(&Fake::default(), &r);
        let items: Vec<&PDeskItem> = desk.days.iter().flat_map(|d| d.items.iter()).collect();
        assert_eq!(items.len(), 1);
        assert_eq!(items[0].kicker, "公式動画 · アイドルマスターチャンネル · 3時間前");
        assert_eq!(items[0].link, PDeskLink::Url { url: "https://www.youtube.com/watch?v=v1".into() });
    }

    #[test]
    fn news_with_a_non_https_url_is_dropped() {
        let json = r#"{"news":[{"id":"01_1","title":"t","brands":[],"url":"javascript:alert(1)","publishedAt":1}]}"#;
        assert!(build_p_desk(&Fake::default(), &req(json)).days.is_empty());
    }

    #[test]
    fn official_brand_codes_map_to_app_brands() {
        assert_eq!(official_news_brand_id("CINDERELLAGIRLS"), Some("cg"));
        assert_eq!(official_news_brand_id("IDOLMASTER"), Some("765as"));
        assert_eq!(official_news_brand_id("GAKUEN"), Some("gakuen"));
        assert_eq!(official_news_brand_id("OTHER"), None);
    }

    #[test]
    fn days_are_grouped_newest_first_with_today_yesterday_and_dates() {
        let at = |h: i64| NOW * 1000 - h * HOUR;
        let json = format!(
            r#"{{"news":[
              {{"id":"a","title":"a","url":"https://x/a","publishedAt":{}}},
              {{"id":"b","title":"b","url":"https://x/b","publishedAt":{}}},
              {{"id":"c","title":"c","url":"https://x/c","publishedAt":{}}}]}}"#,
            at(1),
            at(24),
            at(72)
        );
        let desk = build_p_desk(&Fake::default(), &req(&json));
        let heads: Vec<(String, String)> = desk.days.iter().map(|d| (d.title.clone(), d.sub.clone())).collect();
        assert_eq!(
            heads,
            vec![("今日".into(), "12/5".into()), ("昨日".into(), "12/4".into()), ("12月2日".into(), "(水)".into())]
        );
    }

    #[test]
    fn setlist_for_an_attended_show_comes_first_and_says_so() {
        let mut fake = Fake::default();
        fake.shows.push(("sh1".into(), "DAY2".into(), "2026-11-30".into(), "ev1".into(), "SideM ライブ".into(), Some("sidem".into())));
        let json = format!(
            r#"{{"news":[{{"id":"n","title":"n","url":"https://x/n","publishedAt":{}}}],
                "updates":[{{"kind":"setlist","subjectId":"sh1","ids":["i1","i2"],"at":{}}}]}}"#,
            NOW * 1000 - HOUR,
            NOW * 1000 - 3 * HOUR
        );
        let mut r = req(&json);
        r.personal.attended_show_ids = vec!["sh1".into()];
        let desk = build_p_desk(&fake, &r);
        let first = &desk.days[0].items[0];
        assert_eq!(first.kind, PDeskKind::Setlist);
        assert!(first.is_mine);
        assert_eq!(first.detail.as_deref(), Some("SideM ライブ DAY2 · 2 曲。あなたが参加した公演です"));
        assert_eq!(first.link, PDeskLink::Show { show_id: "sh1".into() });
    }

    #[test]
    fn new_songs_not_yet_synced_are_left_out_and_pick_brand_is_mine() {
        let mut fake = Fake::default();
        fake.songs.insert("s1".into(), ("曲A".into(), Some("sc".into())));
        fake.songs.insert("s2".into(), ("曲B".into(), Some("sc".into())));
        fake.idols.push(("i1".into(), "樋口円香".into(), Some("sc".into()), None));
        let json = format!(r#"{{"updates":[{{"kind":"songs","ids":["s1","s2","unknown"],"at":{}}}]}}"#, NOW * 1000 - HOUR);
        let mut r = req(&json);
        r.personal.pick_idol_ids = vec!["i1".into()];
        let item = &build_p_desk(&fake, &r).days[0].items[0];
        assert_eq!(item.title, "新曲を 2 曲登録しました");
        assert_eq!(item.detail.as_deref(), Some("曲A、曲B"));
        assert!(item.is_mine);
        assert!(matches!(item.link, PDeskLink::Songs { ref song_ids, .. } if song_ids == &["s1".to_string(), "s2".to_string()]));
    }

    #[test]
    fn merge_read_ids_keeps_order_skips_duplicates_and_caps() {
        assert_eq!(merge_read_ids(vec!["a".into()], &["a".into(), "b".into()]), vec!["a".to_string(), "b".to_string()]);
        let many: Vec<String> = (0..1001).map(|i| i.to_string()).collect();
        let merged = merge_read_ids(vec![], &many);
        assert_eq!(merged.len(), 1000);
        assert_eq!(merged[0], "1");
        let api = include_str!("../../../imas-live-api/src/routes/desk.ts");
        assert!(api.contains("READ_IDS_MAX = 1000"), "上限を API と揃える");
    }

    #[test]
    fn brand_filter_keeps_chosen_brands_and_rows_without_a_brand() {
        let json = format!(
            r#"{{"news":[
              {{"id":"sm","title":"s","brands":["SIDEM"],"url":"https://x/s","publishedAt":{t}}},
              {{"id":"cg","title":"c","brands":["CINDERELLAGIRLS"],"url":"https://x/c","publishedAt":{t}}},
              {{"id":"none","title":"n","brands":["OTHER"],"url":"https://x/n","publishedAt":{t}}}],
              "videos":[{{"id":"v","title":"v","channel":"c","url":"https://www.youtube.com/watch?v=v","publishedAt":{t}}}]}}"#,
            t = NOW * 1000 - HOUR
        );
        let mut r = req(&json);
        r.brand_ids = vec!["sidem".into()];
        let desk = build_p_desk(&Fake::default(), &r);
        let mut ids: Vec<String> = desk.days.iter().flat_map(|d| d.items.iter().map(|i| i.id.clone())).collect();
        ids.sort();
        assert_eq!(ids, vec!["news:none", "news:sm", "video:v"]);
        assert_eq!(desk.unread_count, 3, "絞ったものだけを未読に数える");
    }

    #[test]
    fn default_brands_follow_the_brand_role_setting() {
        let opts = vec![
            PDeskBrandOption { id: "sc".into(), label: "シャイニーカラーズ".into(), color: None },
            PDeskBrandOption { id: "ml".into(), label: "ミリオン".into(), color: None },
            PDeskBrandOption { id: "cg".into(), label: "シンデレラ".into(), color: None },
        ];
        assert_eq!(default_brand_ids(r#"{"main":["sc"],"oshi":["ml"]}"#, &opts), vec!["sc".to_string(), "ml".to_string()]);
        assert!(default_brand_ids("", &opts).is_empty());
    }

    #[test]
    fn first_visit_counts_only_today_as_unread() {
        // 2026-12-05 12:00 JST → 2026-12-05 00:00 JST = 2026-12-04 15:00 UTC
        assert_eq!(first_read_before_ms(NOW), 1_796_396_400_000);
    }

    #[test]
    fn official_schedule_shows_today_and_tomorrow_under_today_and_skips_lives() {
        // NOW = 2026-12-05 12:00 JST。今日 21:00 のラジオ、明日終日のゲーム、明後日の配信、今日のライブ。
        let jst_ms = |d: u32, h: u32| chrono::NaiveDate::from_ymd_opt(2026, 12, d).unwrap().and_hms_opt(h, 0, 0).unwrap().and_utc().timestamp_millis() - 9 * HOUR;
        let json = format!(
            r#"{{"schedule":[
              {{"id":"r@1","title":"デレラジ","kinds":["RADIO"],"brands":["CINDERELLAGIRLS"],"url":"https://idolmaster-official.jp/schedule/r.html","startsAt":{},"endsAt":{}}},
              {{"id":"g@1","title":"1コマ更新","kinds":["GAME"],"brands":["SIDEM"],"url":"https://idolmaster-official.jp/schedule/g.html","startsAt":{},"endsAt":{}}},
              {{"id":"far@1","title":"先","kinds":["LIVESTREAM"],"brands":[],"url":"https://idolmaster-official.jp/schedule/f.html","startsAt":{},"endsAt":{}}},
              {{"id":"live@1","title":"ライブ","kinds":["EVENT"],"brands":[],"url":"https://idolmaster-official.jp/schedule/l.html","startsAt":{},"endsAt":{}}},
              {{"id":"camp@1","title":"コラボ","kinds":["COLLABO-CAMP"],"brands":["SHINYCOLORS"],"url":"https://idolmaster-official.jp/schedule/c.html","startsAt":{},"endsAt":{}}}]}}"#,
            jst_ms(5, 21), jst_ms(5, 23),
            jst_ms(6, 0), jst_ms(7, 0) - 1000,
            jst_ms(7, 19), jst_ms(7, 20),
            jst_ms(5, 18), jst_ms(5, 21),
            jst_ms(6, 0), jst_ms(31, 23)
        );
        let mut r = req(&json);
        r.filter = PDeskFilter::Schedule;
        let desk = build_p_desk(&Fake::default(), &r);
        assert_eq!(desk.days.len(), 1);
        assert_eq!(desk.days[0].title, "今日");
        let rows: Vec<(String, String, Option<String>)> =
            desk.days[0].items.iter().map(|i| (i.title.clone(), i.kicker.clone(), i.detail.clone())).collect();
        assert_eq!(
            rows,
            vec![
                ("デレラジ".into(), "公式スケジュール · シンデレラ · 今日 21:00〜".into(), Some("ラジオ".into())),
                // 同じ時刻に始まるものは id の順 (並びが毎回変わらないように)。
                ("コラボ".into(), "公式スケジュール · シャイニーカラーズ · 12/6〜12/31".into(), Some("コラボ・キャンペーン".into())),
                ("1コマ更新".into(), "公式スケジュール · SideM · 明日".into(), Some("ゲーム".into())),
            ]
        );
        r.brand_ids = vec!["sidem".into()];
        let ids: Vec<String> = build_p_desk(&Fake::default(), &r).days.iter().flat_map(|d| d.items.iter().map(|i| i.id.clone())).collect();
        assert_eq!(ids, vec!["schedule:g@1"]);
    }

    #[test]
    fn many_song_titles_are_cut_with_hoka() {
        assert_eq!(join_titles(&["a".into(), "b".into(), "c".into(), "d".into()]), "a、b、c ほか");
    }

    #[test]
    fn birthdays_of_picks_stay_for_a_week() {
        let mut fake = Fake::default();
        fake.idols.push(("i1".into(), "今日の子".into(), None, Some("--12-05".into())));
        fake.idols.push(("i2".into(), "先週の子".into(), None, Some("--12-01".into())));
        fake.idols.push(("i3".into(), "遠い子".into(), None, Some("--11-20".into())));
        let mut r = req("{}");
        r.personal.pick_idol_ids = vec!["i1".into(), "i2".into(), "i3".into()];
        let desk = build_p_desk(&fake, &r);
        let titles: Vec<&str> = desk.days.iter().flat_map(|d| d.items.iter().map(|i| i.title.as_str())).collect();
        assert_eq!(titles, vec!["今日は今日の子の誕生日です", "12月1日は先週の子の誕生日でした"]);
    }

    #[test]
    fn upcoming_lives_go_under_today_soonest_first_and_skip_the_pinned_one() {
        let mut fake = Fake::default();
        for (id, date) in [("pinned", "2026-12-06"), ("far", "2026-12-12"), ("near", "2026-12-07"), ("too_far", "2026-12-20")] {
            fake.shows.push((id.into(), id.into(), date.into(), "ev".into(), "ライブ".into(), None));
        }
        let mut r = req("{}");
        r.personal.planned_event_ids = vec!["ev".into()];
        r.personal.pinned_show_id = Some("pinned".into());
        let desk = build_p_desk(&fake, &r);
        assert_eq!(desk.days.len(), 1);
        let ids: Vec<&str> = desk.days[0].items.iter().map(|i| i.id.as_str()).collect();
        assert_eq!(ids, vec!["live:near", "live:far"]);
        assert_eq!(desk.days[0].items[0].kicker, "予定 · あと 2 日");
    }

    #[test]
    fn ticket_deadlines_only_for_my_lives_or_pick_brands() {
        let mut fake = Fake::default();
        fake.shows.push(("s".into(), "".into(), "2026-12-20".into(), "ev_mine".into(), "マイライブ".into(), None));
        fake.shows.push(("t".into(), "".into(), "2026-12-20".into(), "ev_other".into(), "よそ".into(), None));
        let dl = |id: &str, ev: &str, day: &str| TicketSaleDeadline {
            sale_id: id.into(),
            sale_name: "一般販売".into(),
            event_id: ev.into(),
            event_name: "マイライブ".into(),
            brand_color: None,
            kind: TicketSaleDeadlineKind::Deadline,
            kind_label: "申込締切".into(),
            label: String::new(),
            deadline_day: day.into(),
            deadline_time: Some("23:59".into()),
        };
        fake.deadlines = vec![dl("a", "ev_mine", "2026-12-06"), dl("b", "ev_other", "2026-12-06"), dl("c", "ev_mine", "2026-12-30")];
        let mut r = req("{}");
        r.personal.planned_event_ids = vec!["ev_mine".into()];
        r.filter = PDeskFilter::Schedule;
        let items: Vec<PDeskItem> = build_p_desk(&fake, &r).days.into_iter().flat_map(|d| d.items).filter(|i| i.kind == PDeskKind::Ticket).collect();
        assert_eq!(items.len(), 1);
        assert_eq!(items[0].title, "一般販売の受付が 12/6 23:59 まで");
        assert_eq!(items[0].kicker, "チケット · 明日まで");
    }

    #[test]
    fn filter_keeps_one_kind_and_says_when_empty() {
        let json = format!(r#"{{"news":[{{"id":"n","title":"n","url":"https://x/n","publishedAt":{}}}]}}"#, NOW * 1000);
        let mut r = req(&json);
        r.filter = PDeskFilter::Notes;
        let desk = build_p_desk(&Fake::default(), &r);
        assert!(desk.days.is_empty());
        assert_eq!(desk.empty_message.as_deref(), Some("ブログはまだありません"));
        assert_eq!(desk.filters.iter().map(|f| f.label.as_str()).collect::<Vec<_>>(), vec!["すべて", "ニュース", "動画", "予定", "アプリ"]);
    }

    fn poll_json(id: &str, ends_in_h: i64, extra: &str) -> String {
        format!(
            r#"{{"id":"{id}","title":"お題{id}","createdAt":{},"endsAt":{},"totalVotes":137{extra}}}"#,
            NOW * 1000 - 48 * HOUR,
            NOW * 1000 + ends_in_h * HOUR
        )
    }

    #[test]
    fn unvoted_open_polls_arrive_as_requests_soonest_first_and_read_once_seen() {
        let json = format!(r#"{{"polls":[{},{},{}]}}"#, poll_json("far", 240, ""), poll_json("near", 30, ""), poll_json("voted", 10, ""));
        let mut r = req(&json);
        r.personal.voted_poll_ids = vec!["voted".into()];
        r.personal.read_ids = vec!["poll:near".into()];
        let items: Vec<PDeskItem> = build_p_desk(&Fake::default(), &r).days.into_iter().flat_map(|d| d.items).collect();
        assert_eq!(items.iter().map(|i| i.id.as_str()).collect::<Vec<_>>(), vec!["poll:near", "poll:far"]);
        assert_eq!(items[0].kicker, "投票の依頼 · あと 1 日");
        assert_eq!(items[0].detail.as_deref(), Some("137 票 · まだ投票していません"));
        // 見たら既読 (投票しない依頼がタブの印に残り続けない)。見ていない依頼は未読。
        assert!(!items[0].is_unread && items[0].marks_read_on_view);
        assert!(items[1].is_unread && items[1].marks_read_on_view);
        assert_eq!(build_p_desk(&Fake::default(), &r).unread_count, 1);
    }

    #[test]
    fn every_row_can_be_read_so_seeing_all_brings_the_count_to_zero() {
        let json = format!(
            r#"{{"polls":[{},{}],"news":[{{"id":"n1","title":"お知らせ","brands":[],"url":"https://example.com/n1","publishedAt":{}}}]}}"#,
            poll_json("a", 30, ""),
            poll_json("b", 240, ""),
            NOW * 1000 - HOUR
        );
        let mut r = req(&json);
        let desk = build_p_desk(&Fake::default(), &r);
        assert!(desk.unread_count > 0);
        let items: Vec<PDeskItem> = desk.days.into_iter().flat_map(|d| d.items).collect();
        assert!(items.iter().all(|i| i.marks_read_on_view), "既読にできない行があると印が 0 にならない");
        // 見えた行を全部既読にしたら 0。
        r.personal.read_ids = items.iter().map(|i| i.id.clone()).collect();
        assert_eq!(build_p_desk(&Fake::default(), &r).unread_count, 0);
    }

    #[test]
    fn requests_about_my_picks_come_first() {
        let mut fake = Fake::default();
        fake.idols.push(("i1".into(), "担当".into(), Some("sc".into()), None));
        let json = format!(
            r#"{{"polls":[{},{}]}}"#,
            poll_json("other", 10, ""),
            poll_json("mine", 200, r#","subjectType":"idol","subjectId":"i1""#)
        );
        let mut r = req(&json);
        r.personal.pick_idol_ids = vec!["i1".into()];
        let items: Vec<PDeskItem> = build_p_desk(&fake, &r).days.into_iter().flat_map(|d| d.items).filter(|i| i.kind == PDeskKind::Poll).collect();
        assert_eq!(items[0].id, "poll:mine");
        assert!(items[0].is_mine);
    }

    #[test]
    fn only_voted_polls_report_results_on_their_end_day() {
        let json = format!(r#"{{"polls":[{},{}]}}"#, poll_json("done", -26, ""), poll_json("skipped", -26, ""));
        let mut r = req(&json);
        r.personal.voted_poll_ids = vec!["done".into()];
        let desk = build_p_desk(&Fake::default(), &r);
        assert_eq!(desk.days.len(), 1);
        assert_eq!(desk.days[0].title, "昨日");
        assert_eq!(desk.days[0].items[0].title, "「お題done」の結果が出ました");
        assert_eq!(desk.days[0].items[0].kind, PDeskKind::PollResult);
    }

    /// `/me/poll-results` のお題 1 件。picks は (entity_id, rank, tied)。
    fn result_json(id: &str, ended_h_ago: i64, target: &str, hide: bool, picks: &[(&str, u32, bool)], extra: &str) -> String {
        let picks: Vec<String> = picks
            .iter()
            .map(|(e, r, t)| format!(r#"{{"entityId":"{e}","rank":{r},"tied":{t}}}"#))
            .collect();
        format!(
            r#"{{"id":"{id}","title":"お題{id}","endsAt":{},"hideInterim":{hide},"targetType":"{target}","picks":[{}]{extra}}}"#,
            NOW * 1000 - ended_h_ago * HOUR,
            picks.join(",")
        )
    }

    fn results_req(polls: &[String]) -> PDeskRequest {
        let mut r = req("{}");
        r.personal.poll_results_json = Some(format!(r#"{{"polls":[{}]}}"#, polls.join(",")));
        r
    }

    fn results_lookup() -> Fake {
        let mut f = Fake::default();
        f.songs.insert("s1".into(), ("月のテンペスト".into(), Some("cg".into())));
        f.idols.push(("i1".into(), "天海春香".into(), Some("as".into()), None));
        f
    }

    #[test]
    fn poll_results_say_where_my_vote_placed() {
        let r = results_req(&[
            result_json("one", 1, "song", false, &[("s1", 2, false)], ""),
            result_json("win", 2, "song", false, &[("s1", 1, false)], ""),
            result_json("tie", 3, "song", false, &[("s1", 5, true)], ""),
        ]);
        let desk = build_p_desk(&results_lookup(), &r);
        let items = &desk.days[0].items;
        let rows: Vec<(&str, &str, Option<&str>)> =
            items.iter().map(|i| (i.kicker.as_str(), i.title.as_str(), i.detail.as_deref())).collect();
        assert_eq!(
            rows,
            vec![
                ("お題の結果", "お題win", Some("投票した「月のテンペスト」が 1位")),
                ("お題の結果", "お題one", Some("投票した「月のテンペスト」は 2位")),
                ("お題の結果", "お題tie", Some("投票した「月のテンペスト」は 同率 5位")),
            ]
        );
        assert!(items.iter().all(|i| i.kind == PDeskKind::PollResult && i.is_mine && i.is_unread));
        assert_eq!(items[0].link, PDeskLink::Poll { poll_id: "win".into() });
        assert_eq!(items[0].id, "poll_result:win");
    }

    #[test]
    fn poll_results_with_several_picks_unknown_names_and_hidden_ranks() {
        let r = results_req(&[
            result_json("many", 1, "idol", false, &[("i1", 1, false), ("ix", 4, false), ("iy", 9, false)], ""),
            result_json("unit", 2, "unit", false, &[("u1", 4, false)], ""),
            result_json("hidden", 3, "song", true, &[("s1", 1, false)], ""),
        ]);
        let desk = build_p_desk(&results_lookup(), &r);
        let details: Vec<(&str, Option<&str>)> = desk.days[0].items.iter().map(|i| (i.title.as_str(), i.detail.as_deref())).collect();
        assert_eq!(
            details,
            vec![
                ("お題many", Some("投票した3人のうち「天海春香」が 1位")),
                ("お題hidden", Some("伏せていた順位が出ました")),
                ("お題unit", Some("投票先は 4位")),
            ]
        );
    }

    #[test]
    fn many_poll_results_on_one_day_fold_into_one_row_to_my_votes() {
        let polls: Vec<String> = (1..=6)
            .map(|i| result_json(&format!("p{i}"), i, "song", false, &[("s1", i as u32, false)], ""))
            .collect();
        let desk = build_p_desk(&results_lookup(), &results_req(&polls));
        let items = &desk.days[0].items;
        assert_eq!(items.iter().map(|i| i.id.as_str()).collect::<Vec<_>>(), vec!["poll_result:p1", "poll_result:p2", "poll_results_more:2026-12-05:4"]);
        assert_eq!(items[2].title, "ほか 4件のお題も締め切られました");
        assert_eq!(items[2].detail.as_deref(), Some("投票の記録で見る"));
        assert_eq!(items[2].link, PDeskLink::MyVotes);
        // ちょうど 3 件ならまとめない。
        let desk = build_p_desk(&results_lookup(), &results_req(&polls[..3]));
        assert_eq!(desk.days[0].items.len(), 3);
        assert!(desk.days[0].items.iter().all(|i| i.link != PDeskLink::MyVotes));
    }

    #[test]
    fn poll_results_about_my_pick_idol_come_first_and_brand_filter_applies() {
        let mut r = results_req(&[
            result_json("top", 1, "song", false, &[("s1", 1, false)], ""),
            result_json("mine", 2, "song", false, &[("s1", 8, false)], r#","subjectType":"idol","subjectId":"i1""#),
            result_json("other_brand", 3, "song", false, &[("s1", 2, false)], r#","scopeBrandIds":["sidem"]"#),
        ]);
        r.personal.pick_idol_ids = vec!["i1".into()];
        let ids = |d: &PDesk| d.days[0].items.iter().map(|i| i.id.clone()).collect::<Vec<_>>();
        assert_eq!(ids(&build_p_desk(&results_lookup(), &r)), vec!["poll_result:mine", "poll_result:top", "poll_result:other_brand"]);
        r.brand_ids = vec!["as".into()];
        assert_eq!(ids(&build_p_desk(&results_lookup(), &r)), vec!["poll_result:mine", "poll_result:top"]);
    }

    #[test]
    fn server_poll_results_replace_the_device_log() {
        // /desk に締め切ったお題があっても、/me/poll-results を読めたらそちらだけで作る (同じお題を 2 行にしない)。
        let json = format!(r#"{{"polls":[{}]}}"#, poll_json("done", -2, ""));
        let mut r = req(&json);
        r.personal.voted_poll_ids = vec!["done".into()];
        r.personal.poll_results_json = Some(format!(r#"{{"polls":[{}]}}"#, result_json("done", 2, "song", false, &[("s1", 3, false)], "")));
        let desk = build_p_desk(&results_lookup(), &r);
        let items: Vec<&PDeskItem> = desk.days.iter().flat_map(|d| d.items.iter()).collect();
        assert_eq!(items.len(), 1);
        assert_eq!(items[0].title, "お題done");
        assert_eq!(items[0].detail.as_deref(), Some("投票した「月のテンペスト」は 3位"));
    }

    #[test]
    fn read_ids_and_read_all_time_make_rows_read_and_count_the_rest() {
        let at = |h: i64| NOW * 1000 - h * HOUR;
        let json = format!(
            r#"{{"news":[
              {{"id":"a","title":"a","url":"https://x/a","publishedAt":{}}},
              {{"id":"b","title":"b","url":"https://x/b","publishedAt":{}}},
              {{"id":"c","title":"c","url":"https://x/c","publishedAt":{}}}]}}"#,
            at(1),
            at(2),
            at(30)
        );
        let mut r = req(&json);
        r.personal.read_ids = vec!["news:b".into()];
        r.personal.read_before_ms = at(10);
        let desk = build_p_desk(&Fake::default(), &r);
        let unread: Vec<(String, bool)> = desk.days.iter().flat_map(|d| d.items.iter().map(|i| (i.id.clone(), i.is_unread))).collect();
        assert_eq!(unread, vec![("news:a".into(), true), ("news:b".into(), false), ("news:c".into(), false)]);
        assert_eq!(desk.unread_count, 1);
        // 切り替えても未読の数は全部のもの。
        r.filter = PDeskFilter::Notes;
        assert_eq!(build_p_desk(&Fake::default(), &r).unread_count, 1);
    }

    #[test]
    fn read_marker_sits_above_the_first_row_older_than_the_last_visit() {
        let at = |h: i64| NOW * 1000 - h * HOUR;
        let json = format!(
            r#"{{"news":[
              {{"id":"new","title":"n","url":"https://x/n","publishedAt":{}}},
              {{"id":"old1","title":"o","url":"https://x/o","publishedAt":{}}},
              {{"id":"old2","title":"o","url":"https://x/p","publishedAt":{}}}]}}"#,
            at(1),
            at(5),
            at(6)
        );
        let mut r = req(&json);
        r.personal.seen_before_ms = Some(at(3));
        let marks: Vec<bool> = build_p_desk(&Fake::default(), &r).days.iter().flat_map(|d| d.items.iter().map(|i| i.marker_above)).collect();
        assert_eq!(marks, vec![false, true, false]);
        // 新しいものが無ければ線は引かない。
        r.personal.seen_before_ms = Some(at(0));
        let desk = build_p_desk(&Fake::default(), &r);
        assert!(desk.days.iter().flat_map(|d| d.items.iter()).all(|i| !i.marker_above));
    }

    #[test]
    fn read_marker_is_not_drawn_on_the_first_row_of_a_day() {
        let at = |h: i64| NOW * 1000 - h * HOUR;
        let json = format!(
            r#"{{"news":[
              {{"id":"today","title":"n","url":"https://x/n","publishedAt":{}}},
              {{"id":"older","title":"o","url":"https://x/o","publishedAt":{}}}]}}"#,
            at(1),
            at(48)
        );
        let mut r = req(&json);
        r.personal.seen_before_ms = Some(at(3));
        let desk = build_p_desk(&Fake::default(), &r);
        assert_eq!(desk.days.len(), 2);
        assert!(desk.days.iter().flat_map(|d| d.items.iter()).all(|i| !i.marker_above));
    }

    #[test]
    fn updated_bundles_get_a_new_id_so_they_come_back_unread() {
        let mut fake = Fake::default();
        fake.songs.insert("s1".into(), ("曲A".into(), None));
        fake.songs.insert("s2".into(), ("曲B".into(), None));
        let one = format!(r#"{{"updates":[{{"kind":"songs","ids":["s1"],"at":{}}}]}}"#, NOW * 1000 - HOUR);
        let two = format!(r#"{{"updates":[{{"kind":"songs","ids":["s1","s2"],"at":{}}}]}}"#, NOW * 1000 - HOUR);
        let id1 = build_p_desk(&fake, &req(&one)).days[0].items[0].id.clone();
        let id2 = build_p_desk(&fake, &req(&two)).days[0].items[0].id.clone();
        assert_ne!(id1, id2);
    }

    #[test]
    fn notes_say_following_or_popular() {
        let mut r = req("{}");
        r.notes = vec![PDeskNoteInput {
            id: "n1".into(),
            title: "感想".into(),
            author_name: "しおりP".into(),
            author_avatar_url: None,
            like_count: 12,
            // 2026-12-05 02:00 UTC = 11:00 JST (今日)。
            published_at: "2026-12-05 02:00:00".into(),
            following: false,
        }];
        let item = &build_p_desk(&Fake::default(), &r).days[0].items[0];
        assert_eq!(item.kicker, "人気のブログ");
        assert_eq!(item.detail.as_deref(), Some("しおりP · いいね 12"));
        assert_eq!(item.leading, PDeskLeading::Person { avatar_url: None, monogram: "し".into() });
    }

    #[test]
    fn note_times_read_both_sql_and_iso() {
        assert_eq!(sql_time_ms("2026-12-05 02:00:00"), Some(1_796_436_000_000));
        assert_eq!(sql_time_ms("2026-12-05T02:00:00Z"), Some(1_796_436_000_000));
        assert_eq!(sql_time_ms("きのう"), None);
    }

    #[test]
    fn unreadable_desk_json_still_shows_local_things() {
        let mut fake = Fake::default();
        fake.idols.push(("i1".into(), "今日の子".into(), None, Some("2000-12-05".into())));
        let mut r = req("not json");
        r.personal.pick_idol_ids = vec!["i1".into()];
        assert_eq!(build_p_desk(&fake, &r).days[0].items.len(), 1);
    }

    #[test]
    fn more_days_steps_up_to_sixty() {
        let mut r = req("{}");
        assert_eq!(build_p_desk(&Fake::default(), &r).more_days, Some(30));
        r.days = 30;
        assert_eq!(build_p_desk(&Fake::default(), &r).more_days, Some(60));
        r.days = 60;
        assert_eq!(build_p_desk(&Fake::default(), &r).more_days, None);
    }

    /// API (imas-live-api routes/desk.ts) の鍵の綴り。変えたら両方を直す。
    #[test]
    fn api_response_keys() {
        let api = include_str!("../../../imas-live-api/src/routes/desk.ts");
        for key in ["publishedAt", "subjectId", "createdAt", "endsAt", "totalVotes", "scopeBrandIds", "thumbnail", "startsAt", "schedule:", "\"/desk\""] {
            assert!(api.contains(key), "routes/desk.ts に {key} が無い");
        }
    }
}
