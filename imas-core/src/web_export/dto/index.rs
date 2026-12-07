//! 一覧ページ / トップ / About / ルート台帳の DTO (`index/*.json`, `routes.json`)。
//!
//! 一覧の「切替」(ブランド別・年別・誕生月別・都道府県別) は、すべて **別ページ**として
//! 出す。クライアント状態を持たせないというユーザー指示の直接の帰結で、切替 UI は
//! [`super::common::NavLink`] のリンク集になる。

use super::common::{AppLinks, AppOpen, DateBadge, EmptyText, FilterAxis, NavLink, Ref, SeoBlock, StatTile, TagBadge};
use super::event::ShowSummary;
use crate::domain::idol_list_filtering::IdolQuery;
use crate::domain::list_facets::SortOption;
use crate::domain::song_list_queries::SongQuery;

// ---------------------------------------------------------------------------
// ライブ一覧
// ---------------------------------------------------------------------------

web_dto! {
    /// ライブ一覧ページ。`/events/` `/events/upcoming/` `/events/past/`
    /// `/events/past/<year>/` `/events/brand/<brandId>/` が同じ型を使う。
    pub struct EventListPage {
        pub schema_version: u32,
        pub path: String,
        pub title: String,
        pub kind: EventListKind,
        /// `event_grouping::group_events_by_year` の結果をそのまま写したもの。
        pub groups: Vec<YearGroup>,
        /// 入口 (`/events/`) だけ: 開催済みのいちばん新しい年の束と、その見出し
        /// (「開催済み (2026年)」)。`groups` (今後の予定) の下に置く。年の一覧では None。
        pub recent_past: Option<YearGroup>,
        pub recent_past_title: Option<String>,
        /// このページの続き (入口では「開催済みをすべて見る」、年の一覧では 1 つ前の年)。
        /// 一覧が途中で切れていることをページの末尾で言うための 1 本。
        pub next: Option<NavLink>,
        /// 今後 / 開催済み / カレンダー の切替 (帯)。
        pub scope: FilterAxis,
        /// 畳んだメニューにする軸: ブランド、開催済みの側では年も。
        pub filters: Vec<FilterAxis>,
        pub total: u32,
        /// 1 件も無いときの案内 (今後の一覧と、それ以外で言い方が違う)。
        pub empty: Option<EmptyText>,
        pub seo: SeoBlock,
    }
}

web_dto! {
    /// どの切り口の一覧か。
    #[derive(Copy, Eq)]
    pub enum EventListKind {
        /// `/events/` (入口)。
        Index,
        Upcoming,
        /// `/events/past/` (年の一覧)。
        Past,
        /// `/events/past/<year>/`。
        PastYear,
        Brand,
    }
}

web_dto! {
    /// 年ごとのまとまり。
    #[derive(Eq)]
    pub struct YearGroup {
        pub year: String,
        pub events: Vec<EventListItem>,
        /// `events` を月で区切った区間 (並び順どおり)。各区間の件数を足すと `events` の数。
        pub months: Vec<MonthSpan>,
    }
}

web_dto! {
    /// 年の束の中の 1 か月ぶん (`events` の先頭から `count` 件ずつ)。
    #[derive(Eq)]
    pub struct MonthSpan {
        /// 柱に大きく置く数 (`"9"`)。月が読めない区間では空。
        pub number: String,
        /// 数に添える字 (`"月"`)。月が読めない区間では `"日程未定"`。
        pub unit: String,
        pub count: u32,
    }
}

web_dto! {
    /// ライブ一覧の 1 行。
    ///
    /// 日付・ブランド・会場・公演数を**別々の項目**で持つ。行はそれぞれを別の位置
    /// (日付ブロック / 色付きの札 / 文字 / 数) に置くので、1 本に繋いだ副題は持たない。
    /// 何を出す・何を落とすの判断はすべてここまでで済んでいて、受け手は置くだけ。
    #[derive(Eq)]
    pub struct EventListItem {
        #[serde(rename = "ref")]
        pub reference: Ref,
        /// 行の左端に置く日付ブロック (初日)。日付が無いライブでは `None`。
        pub date_badge: Option<DateBadge>,
        /// 期間の終端 (`〜 9/13 (日)`)。**1 日で終わるライブでは `None`**
        /// (初日と同じ日を 2 度出さない。判断は `date_display::range_end`)。
        pub end_display: Option<String>,
        /// 行に出すブランドの札。**ブランド別一覧では `None`** (全行同じ札を並べても
        /// 見分けに効かない)。
        pub brand_mark: Option<Ref>,
        /// 会場をまとめた 1 行 (多いときは畳む)。
        pub venue_display: Option<String>,
        /// 公演数 (`2 公演`)。**1 公演なら `None`** (数えるまでもないものに数を付けない)。
        pub show_count_display: Option<String>,
        /// 種別 (`live` / `festival` / …)。
        pub kind: String,
        /// 行に出す種別チップ。**既定の種別 (ライブ) には付かない** — ほぼ全行に同じ札が並んでも
        /// 見分けにならず、フェス・リリースイベントのような例外だけを言えばよい。
        /// 判断は `content::kind_chip` 1 箇所。
        pub kind_label: Option<String>,
    }
}

// ---------------------------------------------------------------------------
// 楽曲一覧
// ---------------------------------------------------------------------------

web_dto! {
    /// 楽曲一覧ページ。`/songs/` `/songs/brand/<brandId>/` `/songs/all/`。
    pub struct SongListPage {
        pub schema_version: u32,
        pub path: String,
        pub title: String,
        pub kind: SongListKind,
        pub brand: Option<Ref>,
        pub items: Vec<SongListItem>,
        /// 行を `ref` だけまで削った一覧か (`/songs/all/`)。
        ///
        /// **行から何を落としたかを決めるのは Rust の 1 箇所**なので、受け手は
        /// 行を走査して列の有無を推測しない (走査すると「たまたま全行 null」と
        /// 「そもそも載せていない」が混ざり、同じ種類のページで表の形が変わる)。
        pub rows_are_light: bool,
        /// この一覧を組んだときの絞り込み条件。ブラウザの wasm が
        /// これを土台に条件を足して `song_list_indexes` を回す。
        ///
        /// 土台を Rust が出すのは、ページの中身と絞り込みの出発点を同じ 1 箇所で
        /// 決めるため。JS 側で「/songs/ なら既定フィルタ」と書き直すと二重定義になる。
        /// 行を `ref` だけに削った一覧 (`/songs/all/`) には無い。
        pub query_base: Option<SongQuery>,
        /// ページが値を決めている軸の鍵 (ブランド別の一覧の `brandIds`)。島はこの軸を出さない
        /// (切り替えは畳んだメニューのリンク = 別のページ)。鍵は島の `FieldSpec.key` と同じ。
        pub fixed_axes: Vec<String>,
        /// ページの行が並んでいる順 (件数の行の右の札 `ImasListSummary`)。島はこの鍵から始まり、
        /// 並びを変えたら札の語と矢印を差し替える。語は島の選択肢 (`sorts`) と同じもの。
        pub page_sort: SortOption,
        pub kana_sections: Vec<KanaSection>,
        /// 畳んだメニューにする軸 (ブランド)。
        pub filters: Vec<FilterAxis>,
        /// 既定フィルタから外れた曲も含む全件ハブ (`/songs/all/`) への案内。
        ///
        /// `/songs/` にだけ入る。これが無いと、一覧規則で外れた曲 (派生曲・ライブ限定曲・
        /// `other` ブランド) の詳細ページが `/` からどこからも辿れなくなる。
        pub all_songs_link: Option<NavLink>,
        /// タグから探す入口 (`/tags/`)。`/songs/` にだけ、タグの付いた曲が 1 曲でもあるときに入る
        /// (タグ一覧はそのときだけ作る)。
        pub tags_link: Option<NavLink>,
        pub total: u32,
        /// 1 曲も無いときの案内。
        pub empty: Option<EmptyText>,
        pub seo: SeoBlock,
    }
}

web_dto! {
    /// 楽曲一覧の切り口。
    #[derive(Copy, Eq)]
    pub enum SongListKind {
        /// 既定フィルタを通した一覧 (`/songs/`)。
        Index,
        Brand,
        /// 既定フィルタから外れた曲も含む全件ハブ (`/songs/all/`)。
        /// 詳細ページを孤立させないためだけの 1 枚で、`noindex,follow` にする。
        All,
    }
}

web_dto! {
    /// 楽曲一覧の 1 行。
    #[derive(Eq)]
    pub struct SongListItem {
        #[serde(rename = "ref")]
        pub reference: Ref,
        pub release_date: Option<String>,
        /// 画面に置く初出の日付 (`2018年4月25日(水)`、今年なら年なし)。ISO を画面に出さないための
        /// 表示用の 1 本 (`date_display::label_ja`)。`release_date` は `<time datetime>` 用に残す。
        pub release_display: Option<String>,
        pub unit_label: Option<String>,
        /// 原唱者を 1 行に畳んだもの (`join_capped` で「先頭 4 名 ほか N 名」に丸めた形)。
        ///
        /// `subtitle` にも畳み込まれているが、行の 2 行目はユニットと分けて出すので
        /// 独立して持つ。**丸め方を決めるのはここ (Rust) の 1 箇所**で、
        /// 受け手が名前の配列から組み立て直すことはしない。
        pub artists_label: Option<String>,
        /// 曲種別 (「ソロ曲」「ユニット曲」「全体曲」…)。語は `content::song_type_label`。
        pub song_type_label: Option<String>,
        /// 合同曲の札 (`content::SONG_COLLAB_LABEL`)。合同曲でなければ `None`。
        /// ブランド別の一覧にはそのブランドの曲に混じって出るので、行で見分けられるようにする。
        pub collab_label: Option<String>,
        /// KAMISABI の収録札 (`content::SONG_KAMISABI_LABEL`)。収録でなければ `None`。
        pub kamisabi_label: Option<String>,
        /// 「作曲 <作曲者>」。語は `content::composer_credit`。行の 3 行目 (幅があるときだけ)。
        pub composer_credit: Option<String>,
        /// 「収録 <CD 名>」。語は `content::cd_credit`。同上。
        pub cd_credit: Option<String>,
        /// 披露回数。
        ///
        /// `/songs/all/` (全件ハブ) では **`None`**。あちらは 3,153 行を 1 枚に並べる
        /// 到達性のためのページなので、行に付ける情報を `ref` だけまで削ってある。
        /// `0` ではなく `None` にしてあるのは、「0 回披露」と「載せていない」を
        /// 取り違えないようにするため。
        pub performance_count: Option<u32>,
        /// 行の副題 (ユニット名・原唱者・リリース日)。空なら `None`。
        pub subtitle: Option<String>,
    }
}

web_dto! {
    /// タグ一覧ページ。`/tags/`。曲に付いたコミュニティのタグを、付いている曲の多い順に並べる。
    ///
    /// **読むだけ。** タグ付けはログインが要るのでアプリへ誘導する。集計は `db/community.sql`
    /// を焼き込んだもので、閲覧のたびに D1 は読まない。
    pub struct TagListPage {
        pub schema_version: u32,
        pub path: String,
        pub title: String,
        /// 見出しの下の説明。
        pub lede: String,
        pub items: Vec<TagListItem>,
        pub total: u32,
        pub seo: SeoBlock,
    }
}

web_dto! {
    /// タグ一覧の 1 行。
    #[derive(Eq)]
    pub struct TagListItem {
        pub badge: TagBadge,
        /// そのタグの曲一覧 (`/tags/<tagId>/`)。
        pub path: String,
        pub description: Option<String>,
        /// 運営が用意したタグに付く札 (`content::TAG_OFFICIAL_LABEL`)。
        pub official_label: Option<String>,
        /// 付いている曲の数。
        pub song_count: u32,
    }
}

web_dto! {
    /// タグ 1 つの曲一覧。`/tags/<tagId>/`。付けた人の多い順。
    pub struct TagPage {
        pub schema_version: u32,
        pub path: String,
        pub title: String,
        pub badge: TagBadge,
        /// タグ自身の説明 (付けた人が書いたもの)。無ければ `None`。
        pub description: Option<String>,
        /// 見出しの下の説明 (並び順の断り)。
        pub lede: String,
        /// そのタグの記事 (用語辞典)。まだ書かれていなければ `None`。
        pub article: Option<WebArticle>,
        pub items: Vec<TagSongRow>,
        pub total: u32,
        /// タグ一覧 (`/tags/`) へ戻る導線。
        pub all_tags_link: NavLink,
        pub seo: SeoBlock,
    }
}

web_dto! {
    /// タグの付いた曲 1 行。
    #[derive(Eq)]
    pub struct TagSongRow {
        #[serde(rename = "ref")]
        pub reference: Ref,
        /// 行の副題 (ユニット名・原唱者・リリース日)。楽曲一覧の行と同じ畳み方。
        pub subtitle: Option<String>,
        /// 何人が付けたか。
        pub votes: u32,
        /// 1 始まりの順位 (同数でも別の順位を振る = 表示の通し番号)。
        pub rank: u32,
    }
}

web_dto! {
    /// かな目次の 1 区画。
    #[derive(Eq)]
    pub struct KanaSection {
        /// 「あ」「か」…「英数」「その他」。
        pub label: String,
        /// `items` の何番目から始まるか。
        pub start_index: u32,
    }
}

// ---------------------------------------------------------------------------
// アイドル / ユニット / 会場 / ブランド 一覧
// ---------------------------------------------------------------------------

web_dto! {
    /// アイドル一覧ページ。`/idols/` `/idols/brand/<brandId>/` `/idols/birth-month/<m>/`。
    pub struct IdolListPage {
        pub schema_version: u32,
        pub path: String,
        pub title: String,
        pub kind: IdolListKind,
        pub brand: Option<Ref>,
        pub items: Vec<IdolListItem>,
        /// 表の見出し (名前の列の次から)。全行が空になる列は出さない。
        pub columns: Vec<IdolColumn>,
        /// 名前の列。他の列と同じ器にしてあるので、見出しの出し方を分岐させずに済む。
        pub name_column: IdolColumn,
        /// ページの行が並んでいる順 (件数の行の右の札 `ImasListSummary`)。島はこの鍵から始まり、
        /// 並びを変えたら札の語と矢印を差し替える。語は島の選択肢 (`sorts`) と同じもの。
        pub page_sort: SortOption,

        /// 畳んだメニューにする軸 (ブランド・誕生月)。
        pub filters: Vec<FilterAxis>,
        pub total: u32,
        /// 島の絞り込みの土台。ブラウザの wasm がこれに入力された軸を足して
        /// `filter_idol_list` / `sort_idol_list` を回す。
        ///
        /// **ブランドと誕生月は入れない。** この一覧の行は `idol_queries::idol_list` /
        /// `idols_by_birth_month` が組んでいて (2 つ目のブランドのアイドルも載る)、島の条件
        /// (主ブランドだけで当たる) で絞り直すと行が消える。島が絞る母集団はページの行で、
        /// 土台は「ページの行を必ず含む」条件であればよい。
        pub query_base: IdolQuery,
        /// ページが値を決めている軸の鍵 (`brandIds` / `birthMonth`)。島はこの軸を出さない。
        pub fixed_axes: Vec<String>,
        /// 1 人も居ないときの案内。
        pub empty: Option<EmptyText>,
        pub seo: SeoBlock,
    }
}

web_dto! {
    /// お題の一覧 (`/polls/`)。
    ///
    /// **読むだけ。** 投票はログインが要るのでアプリへ誘導する。
    /// 中身は D1 の集計を焼き込んだもので、閲覧時に D1 は読まない。
    pub struct PollListPage {
        pub schema_version: u32,
        pub path: String,
        pub title: String,
        /// 見出しの下の説明。
        pub lede: String,
        pub polls: Vec<PollSummaryDto>,
        pub total: u32,
        /// 「アプリで開く」導線 (投票はアプリでしかできない)。
        pub app: AppOpen,
        /// 共有 URL で開いたお題がこのページにまだ無い (立てた直後で、出面の作り直し前) ときの知らせ。
        pub missing_poll_note: String,
        /// その知らせに置く、アプリでお題を開く行き先の頭 (`imaslivedb://polls/`)。id は画面が足す。
        pub missing_poll_app_url_prefix: String,
        /// その行き先の語。
        pub missing_poll_app_label: String,
        pub seo: SeoBlock,
    }
}

web_dto! {
    /// お題 1 件と、その時点の得票。
    pub struct PollSummaryDto {
        pub id: String,
        pub title: String,
        pub description: Option<String>,
        /// 何を選ぶお題か (「曲」「アイドル」)。語は Rust が決める。
        pub target_label: String,
        /// 締切 (`YYYY-MM-DD`)。無期限なら None。
        pub ends_on: Option<String>,
        /// 締切の日付に添える語 (締切前は「締切」、過ぎたら「終了」)。無期限なら `None`。
        pub ends_label: Option<String>,
        /// 画面に置く締切 (`10月6日(火)`、今年でなければ年付き)。ISO は `ends_on` (`<time>` 用) に残す。
        pub ends_display: Option<String>,
        /// 締切前 (無期限のお題も開いたまま)。
        pub is_open: bool,
        pub total_votes: u32,
        /// 上位の得票。同数は entity id 順で安定させる。
        pub entries: Vec<PollEntryDto>,
        /// アプリでこのお題を開く URL (`imaslivedb://polls/{id}`)。
        pub app_url: String,
        /// その導線の語 (締切前は「アプリから投票する」、過ぎたら「アプリから見る」)。
        pub app_label: String,
    }
}

web_dto! {
    /// お題の得票 1 行。
    pub struct PollEntryDto {
        #[serde(rename = "ref")]
        pub reference: Ref,
        pub votes: u32,
        /// 1 始まりの順位 (同数でも別の順位を振る = 表示の通し番号)。
        pub rank: u32,
    }
}

// ---------------------------------------------------------------------------
// ランキング
// ---------------------------------------------------------------------------

web_dto! {
    /// ランキング (`/ranking/` と `/ranking/brand/<brandId>/`)。
    ///
    /// アプリの「調べる」のうち、個人の記録に依らない集計だけ。数え方は
    /// `domain::stats_queries` (アプリと同じ関数) で、Web 側で数え直さない。
    pub struct RankingPage {
        pub schema_version: u32,
        pub path: String,
        pub title: String,
        pub lede: String,
        /// すべて / ブランドごと の切替。
        pub scope: FilterAxis,
        /// よく披露される曲。
        pub songs: Vec<RankRow>,
        /// 出演公演が多いアイドル。
        pub idols: Vec<RankRow>,
        /// ブランド別の楽曲数。ブランドのページでは空 (1 本だけの棒は何も言わない)。
        pub brand_songs: Vec<RankRow>,
        /// 年ごとの公演数 (古い年から)。
        pub years: Vec<YearBar>,
        /// 年の棒に添える注記 (今年以降は予定を含む)。
        pub years_note: Option<String>,
        pub seo: SeoBlock,
    }
}

web_dto! {
    /// ランキングの 1 行。棒の長さは 1 位 (ブランド別は最大値) に対する千分率。
    pub struct RankRow {
        /// 1 始まりの通し番号。順位を振らない表 (ブランド別) では None。
        pub rank: Option<u32>,
        #[serde(rename = "ref")]
        pub reference: Ref,
        pub value: u32,
        /// 数の単位 (「回」「公演」「曲」)。
        pub unit: String,
        pub share_permille: u32,
    }
}

web_dto! {
    /// 年ごとの公演数の棒 1 本。
    pub struct YearBar {
        /// `2026`。
        pub year: String,
        /// 棒の下に置く短い年 (`26`)。
        pub short: String,
        pub value: u32,
        /// 最大の年に対する千分率。
        pub share_permille: u32,
        /// 今年か、それより先の年 (予定を含む)。
        pub is_planned: bool,
    }
}

web_dto! {
    /// アイドル一覧の切り口。
    #[derive(Copy, Eq)]
    pub enum IdolListKind {
        Index,
        Brand,
        BirthMonth,
    }
}

web_dto! {
    /// アイドル一覧の表の列 1 つ (名前の列の次から)。
    #[derive(Eq)]
    pub struct IdolColumn {
        pub label: String,
        /// 数の列 (右に寄せ、等幅で出す)。
        pub numeric: bool,
        /// この列で並べ替えられるときの鍵 (`IdolSortKind::key`)。
        /// `None` の列は押しても何も起きないので、見出しをボタンにしない。
        pub sort_key: Option<String>,
    }
}

web_dto! {
    /// アイドル一覧の 1 行。
    #[derive(Eq)]
    pub struct IdolListItem {
        #[serde(rename = "ref")]
        pub reference: Ref,
        /// 名前の下に添える読み。
        pub name_kana: Option<String>,
        /// [`IdolListPage::columns`] と**同じ並び**の値。無い列は `None`。
        /// 並びを受け手に組ませない (見出しと値がずれると別の列の下に値が出る)。
        pub cells: Vec<Option<String>>,
    }
}

web_dto! {
    /// ユニット一覧ページ。`/units/` `/units/brand/<brandId>/`。
    pub struct UnitListPage {
        pub schema_version: u32,
        pub path: String,
        pub title: String,
        pub brand: Option<Ref>,
        pub items: Vec<UnitListItem>,
        /// 楽曲一覧と同じ、よみの目次。`items` はよみ順に並んでいる。
        pub kana_sections: Vec<KanaSection>,
        /// 畳んだメニューにする軸 (ブランド)。
        pub filters: Vec<FilterAxis>,
        pub total: u32,
        /// 1 件も無いときの案内。
        pub empty: Option<EmptyText>,
        pub seo: SeoBlock,
    }
}

web_dto! {
    /// ユニット一覧の 1 行。
    #[derive(Eq)]
    pub struct UnitListItem {
        #[serde(rename = "ref")]
        pub reference: Ref,
        pub brand: Option<Ref>,
        /// 例外にだけ付く札 (「公演限定」)。常設が 9 割なので、常設に札を付けても見分けにならない。
        pub note: Option<String>,
        pub member_count: u32,
        pub song_count: u32,
    }
}

web_dto! {
    /// 会場一覧ページ。`/venues/` `/venues/pref/<prefecture>/`。
    pub struct VenueListPage {
        pub schema_version: u32,
        pub path: String,
        pub title: String,
        /// 都道府県別のときだけ入る。空欄の会場は `未分類` に集める。
        pub prefecture: Option<String>,
        pub items: Vec<VenueListItem>,
        /// 畳んだメニューにする軸 (都道府県)。
        pub filters: Vec<FilterAxis>,
        pub total: u32,
        /// 1 件も無いときの案内。
        pub empty: Option<EmptyText>,
        pub seo: SeoBlock,
    }
}

web_dto! {
    /// 会場一覧の 1 行。
    #[derive(Eq)]
    pub struct VenueListItem {
        #[serde(rename = "ref")]
        pub reference: Ref,
        pub prefecture: Option<String>,
        /// 「千葉県 千葉市美浜区」。
        pub location_display: Option<String>,
        pub capacity: Option<i32>,
        pub show_count: u32,
    }
}

web_dto! {
    /// ブランド一覧ページ (`/brands/`)。
    pub struct BrandListPage {
        pub schema_version: u32,
        pub path: String,
        pub title: String,
        pub items: Vec<BrandListItem>,
        pub seo: SeoBlock,
    }
}

web_dto! {
    /// ブランド一覧の 1 行。
    #[derive(Eq)]
    pub struct BrandListItem {
        #[serde(rename = "ref")]
        pub reference: Ref,
        pub short_name: Option<String>,
        /// ブランドカードの判子の字 (`765` / `デレ` / `SideM`)。アプリの判子と同じ字。
        ///
        /// **短い名前を機械的に切らない。** `765AS` を 2 文字に切ると `76`、
        /// `シャイニーカラーズ` を 6 文字で切ると `シャイニーカ` になり読めない。
        /// 字はブランドごとに決めてある (`domain::brand_label::brand_stamp_text`)。
        /// 字の判断を TS に持たせないための項目。
        pub glyph: String,
        /// カードの 1 行紹介 (`ライブ 210 ・ 楽曲 600 ・ アイドル 52 ・ ユニット 300`)。
        ///
        /// 素の `Counts` を配ると .astro が組み立て直すことになり、実際にトップと
        /// `/brands/` で項目数が食い違っていた (片方だけユニット数が無かった)。
        pub preview_display: String,
    }
}

// ---------------------------------------------------------------------------
// トップ / About
// ---------------------------------------------------------------------------

web_dto! {
    /// トップページ (`/`)。
    pub struct HomePage {
        pub schema_version: u32,
        pub path: String,
        /// 見出しの上の日付欄 (`2026.09.24 THU`)。
        pub today_display: String,
        /// 次のライブ (今後のライブの先頭) までの残り日数の札。先頭の日付が読めなければ `None`。
        pub next_countdown: Option<Countdown>,
        /// 今後のライブ (直近 8 件)。
        pub upcoming: Vec<EventListItem>,
        /// 今後のライブが 1 件も無いときの案内。
        pub upcoming_empty: Option<EmptyText>,
        /// 最近の公演 (直近 8 件)。
        pub recent_shows: Vec<ShowSummary>,
        /// 最近の公演が 1 件も無いときの案内。
        pub recent_shows_empty: Option<EmptyText>,
        /// 件数タイル (ライブ / 公演 / 楽曲 / アイドル / ユニット / 会場)。各一覧への入口を持つ。
        pub stat_tiles: Vec<StatTile>,
        pub brands: Vec<BrandListItem>,
        pub app: AppLinks,
        /// 「アプリで、もっと」の説明文。アプリにしか無い機能の並びは `content` が 1 箇所で持つ
        /// (歌詞を出面で出す/出さないで変わる)。
        pub app_note: String,
        /// 「最近の公演」の続き先。公演だけの一覧は無いので、開催済みのライブへ送る。
        pub recent_shows_more: NavLink,
        pub seo: SeoBlock,
    }
}

web_dto! {
    /// 残り日数の札 (`あと 2 日` / `今日`)。数字だけを大きく置けるよう 3 つに分ける。
    #[derive(Eq)]
    pub struct Countdown {
        /// 数字の前 (`あと`)。当日は空。
        pub lead: String,
        /// 大きく置く部分 (`2` / `今日`)。
        pub value: String,
        /// 数字の後 (`日`)。当日は空。
        pub unit: String,
        /// 読み上げ用の 1 本 (`あと2日`)。
        pub spoken: String,
    }
}

web_dto! {
    /// About ページ (`/about/`)。
    pub struct AboutPage {
        pub schema_version: u32,
        pub path: String,
        /// 件数タイル (トップの 6 種 + セトリ項目)。押せるリンクは持たない。
        pub stat_tiles: Vec<StatTile>,
        pub data_version: Option<String>,
        pub content_hash: Option<String>,
        pub generated_at: String,
        pub today_jst: String,
        pub app: AppLinks,
        /// 版権・ライセンス・歌詞などの固定文。見出しと本文の対で持つ。
        pub sections: Vec<AboutSection>,
        pub seo: SeoBlock,
    }
}

web_dto! {
    /// About の 1 節。
    #[derive(Eq)]
    pub struct AboutSection {
        pub heading: String,
        /// 段落の列 (1 段落 1 要素)。
        pub paragraphs: Vec<String>,
        pub links: Vec<AboutLink>,
    }
}

web_dto! {
    /// About から外に出るリンク。
    #[derive(Eq)]
    pub struct AboutLink {
        pub label: String,
        pub href: String,
    }
}

web_dto! {
    /// 見つからないページ (`404.html`)。`SiteMeta::not_found` に入る。
    ///
    /// ルート台帳に載らない (sitemap にもリンクにも出ない) ので、ページ単位の JSON を
    /// 持たせずメタに同居させる。
    pub struct NotFoundPage {
        /// ヒーローの上の小さな札 (`404`)。
        pub eyebrow: String,
        pub title: String,
        pub lede: String,
        /// 「ここから探す」入口 (ライブ / 楽曲 / アイドル)。
        pub entries: Vec<SiteEntry>,
        pub seo: SeoBlock,
    }
}

web_dto! {
    /// サイトの一覧への入口 1 枚 (記号・名前・ひとこと・行き先)。
    #[derive(Eq)]
    pub struct SiteEntry {
        pub glyph: String,
        pub title: String,
        pub preview: String,
        pub path: String,
    }
}

// ---------------------------------------------------------------------------
// ルート台帳
// ---------------------------------------------------------------------------

web_dto! {
    /// 全ルートの台帳 (`routes.json`)。sitemap の生成と、到達性テストに使う。
    pub struct RoutesFile {
        pub schema_version: u32,
        pub routes: Vec<RouteEntry>,
        /// `robots` が `noindex,*` のページの完成形 path。
        ///
        /// [`RouteEntry::in_sitemap`] と同じ判断の裏返しだが、こちらは
        /// `astro.config.mjs` の `@astrojs/sitemap` の `filter(url)` から
        /// **ページ JSON を 1 本も開かずに**引けるように、平たい配列で持たせてある。
        /// 判断そのものは Rust 側 ([`super::common::Robots`]) にあり、Astro は写すだけ。
        pub noindex_paths: Vec<String>,
    }
}

web_dto! {
    /// ルート 1 本。
    ///
    /// ## Astro 側での使い分け (ここを取り違えると 404 になる)
    ///
    /// | フィールド | 使い道 |
    /// |---|---|
    /// | [`Self::path`] | `href` にそのまま入れる完成形 URL (percent-encode 済み・末尾スラッシュ付き) |
    /// | [`Self::key`] | `getStaticPaths` の `params` に渡す値 (**Astro が encode する前**の生の値) |
    /// | [`Self::id`] | DB 上の id (詳細ページのみ)。アプリ連携・deeplink 用。**URL の材料にしない** |
    ///
    /// `key` と `id` は通常は同じ文字列だが、危険な文字を含む id では `key` だけが
    /// フォールバック slug に落ちる。`params` に `id` を渡すと、その 2 件だけ
    /// 出力されないページを指すことになる。
    #[derive(Eq)]
    pub struct RouteEntry {
        /// 末尾スラッシュ付きの完成形 URL。
        pub path: String,
        pub kind: RouteKind,
        /// `getStaticPaths` の params に渡す値。
        ///
        /// 詳細ページでは安全化済みのセグメント (= `url::path_key` の出力)、
        /// パラメータを取る一覧ページでは param の生値 (年 `"2016"` / ブランド id `"ml"` /
        /// 月 `"4"` / 都道府県 `"東京都"`)。params を取らないルートは `None`。
        pub key: Option<String>,
        /// DB 上の id (詳細ページのみ)。アプリ連携・deeplink 用で、**URL の材料にしない**。
        /// 一覧ページでは `None`。
        pub id: Option<String>,
        /// このページを描くのに読む JSON の、`web/data/` からの相対パス。
        pub data: String,
        /// sitemap に載せるか (`noindex` は載せない)。
        pub in_sitemap: bool,
    }
}

web_dto! {
    /// ルートの種別。
    ///
    /// **粒度は「Astro のルートファイル 1 本」に揃えてある。** `/events/past/[year]/` と
    /// `/events/brand/[brandId]/` を同じ `eventList` にまとめてしまうと、`getStaticPaths` が
    /// params の集合を取り出すのに `path` を文字列で刻むことになり、URL の組み立て規則が
    /// TypeScript 側に生えてしまう。1 種別 = 1 ルートファイルにしておけば
    ///
    /// ```ts
    /// routes().routes
    ///   .filter(r => r.kind === "eventListPastYear")
    ///   .map(r => ({ params: { year: r.key! }, props: { data: r.data } }))
    /// ```
    ///
    /// で済み、TS 側には規則が 1 つも残らない。
    #[derive(Copy, Eq)]
    pub enum RouteKind {
        /// `/`
        Home,
        /// `/about/`
        About,
        /// `/search/`
        Search,

        /// `/events/`
        EventListIndex,
        /// `/events/upcoming/`
        EventListUpcoming,
        /// `/events/past/`
        EventListPast,
        /// `/events/past/[year]/` — `key` = 年 (`"2016"`)
        EventListPastYear,
        /// `/events/brand/[brandId]/` — `key` = ブランド id
        EventListBrand,

        /// `/songs/`
        SongListIndex,
        /// `/songs/brand/[brandId]/` — `key` = ブランド id
        SongListBrand,
        /// `/songs/all/`
        SongListAll,
        /// `/tags/` — 曲に付いたタグの一覧
        TagListIndex,
        /// `/tags/[tagId]/` — `key` = タグ id
        Tag,
        /// `/glossary/` — 用語辞典の索引 (記事のある曲タグと言葉)
        GlossaryIndex,
        /// `/words/[wordId]/` — `key` = 言葉 (term id)
        Word,
        /// `/calendar/` — 今月のカレンダー (正規 URL は月のページ)
        CalendarIndex,
        /// `/calendar/[month]/` — `key` = `YYYY-MM`
        CalendarMonth,

        /// `/idols/`
        IdolListIndex,
        /// `/idols/brand/[brandId]/` — `key` = ブランド id
        IdolListBrand,
        /// `/idols/birth-month/[month]/` — `key` = 月 (`"4"`)
        IdolListBirthMonth,

        /// `/units/`
        UnitListIndex,
        /// `/units/brand/[brandId]/` — `key` = ブランド id
        UnitListBrand,

        /// `/venues/`
        VenueListIndex,
        /// `/venues/pref/[prefecture]/` — `key` = 都道府県名 (空欄の会場は `未分類`)
        VenueListPref,

        /// `/brands/`
        BrandList,
        /// `/polls/`
        PollList,
        /// `/ranking/`
        Ranking,
        /// `/ranking/brand/[brandId]/` — `key` = ブランド id
        RankingBrand,
        /// `/timeline/`
        Timeline,
        /// `/timeline/brand/[brandId]/` — `key` = ブランド id
        TimelineBrand,
        /// `/calls/` — コールガイドの進捗
        CallGuide,

        /// `/events/[id]/`
        Event,
        /// `/shows/[id]/`
        Show,
        /// `/songs/[id]/`
        Song,
        /// `/idols/[id]/`
        Idol,
        /// `/units/[id]/`
        Unit,
        /// `/venues/[id]/`
        Venue,
        /// `/brands/[id]/`
        Brand,
    }
}

web_dto! {
    /// 記事 (用語辞典) の本文。書くのはアプリ (ログインが要る) で、Web は読むだけ。
    ///
    /// 本文の読み方 (小見出し・段落・箇条書き・リンク) はコアの `article_blocks` が決め、
    /// リンクの行き先は Web にページがあるものだけ `href` を持つ (無ければ文字だけ)。
    pub struct WebArticle {
        /// 区画の見出し。
        pub title: String,
        /// 見出し語の種類 (「曲のタグ」「言葉」)。記事の頭の題の下に添える。
        pub kind_label: String,
        /// AI が書いた最初の版のままなら、その断り。
        pub notice: Option<String>,
        pub blocks: Vec<WebArticleBlock>,
        /// 版の数・書き手の人数と、書き足すのはアプリからという案内。
        pub footnote: String,
        /// 用語辞典の索引 (`/glossary/`) への導線。
        pub glossary_link: NavLink,
    }
}

web_dto! {
    /// 記事の 1 まとまり。小見出しと段落は `runs`、箇条書きは `items` (1 項目 = runs の列)。
    pub struct WebArticleBlock {
        pub kind: WebArticleBlockKind,
        pub runs: Vec<WebArticleRun>,
        pub items: Vec<Vec<WebArticleRun>>,
    }
}

web_dto! {
    /// 記事のまとまりの種類。
    #[derive(Copy, Eq)]
    pub enum WebArticleBlockKind {
        Heading,
        Paragraph,
        List,
    }
}

web_dto! {
    /// 記事の文の一続き。リンクなら `href` (Web のページの道)。
    #[derive(Eq)]
    pub struct WebArticleRun {
        pub text: String,
        pub href: Option<String>,
    }
}

web_dto! {
    /// 言葉のページ。`/words/<wordId>/`。タグでない言葉の記事 (アプリで `[[言葉]]` と書いて作る)。
    pub struct WordPage {
        pub schema_version: u32,
        pub path: String,
        /// 見出し語。
        pub title: String,
        pub article: WebArticle,
        pub seo: SeoBlock,
    }
}

web_dto! {
    /// 用語辞典の索引。`/glossary/`。記事のある曲タグと言葉を五十音の行で区切って並べる。
    pub struct GlossaryPage {
        pub schema_version: u32,
        pub path: String,
        pub title: String,
        pub lede: String,
        pub sections: Vec<GlossarySection>,
        pub total: u32,
        pub seo: SeoBlock,
    }
}

web_dto! {
    /// 索引の五十音の 1 行 (あ・か…)。
    pub struct GlossarySection {
        pub label: String,
        pub items: Vec<GlossaryItem>,
    }
}

web_dto! {
    /// 索引の 1 語。
    #[derive(Eq)]
    pub struct GlossaryItem {
        pub name: String,
        pub path: String,
        /// 種類の札。曲のタグ (索引のほとんど) は付けず、タグでない言葉だけ「言葉」。
        pub kind_label: Option<String>,
        /// 記事の頭の文。
        pub preview: Option<String>,
    }
}
