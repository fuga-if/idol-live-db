//! 全ページで共有する DTO。
//!
//! 共通規約 (全 DTO に効く):
//! * `#[serde(rename_all = "camelCase")]`
//! * `Option<T>` に `skip_serializing_if` を **付けない**。常にキーを出して TS 側を
//!   `T | null` に固定する (キー欠落と null を区別しなくて済む)。空の `Vec` も出す。
//! * 整数は `i32` / `u32` のみ。`i64` / `u64` を使わないのは、`JSON.parse` が number を
//!   返すのに ts-rs の既定が `bigint` になり、TS 側で無用な変換が要るため。
//!   (実データの最大値は setlist_items 13,762 件・秒数・容量のいずれも i32 に収まる)


/// JSON スキーマの版。TS ローダはこれが一致しない JSON を読んだら即 throw する。
///
/// **上げるときは 3 箇所を同時に直すこと。**片方だけ上げると、古い `web/data` を
/// 読んだまま新しい形として描いてしまう (壊れ方が「一部のフィールドが undefined」に
/// なるので、ビルドは通って画面だけ静かに崩れる):
///
/// 1. ここ (`imas-core/src/web_export/dto/common.rs`)
/// 2. `web/src/lib/data.ts` — JSON 読み込みの唯一の入口。不一致なら throw する
/// 3. `web/scripts/require-data.mjs` — ビルド前に `web/data` の版を確かめる
pub const SCHEMA_VERSION: u32 = 1;

web_dto! {
    /// サイト全体のメタ (`meta.json`)。
    pub struct SiteMeta {
        pub schema_version: u32,
        /// RFC3339 UTC。`--today` から導出する (`YYYY-MM-DDT00:00:00Z`)。
        /// 実時刻を入れないのは、同じ入力で 2 回流したときに出力がバイト一致する
        /// (= 再現性がある) ことをテストで固定したいから。
        pub generated_at: String,
        /// JST の「今日」。upcoming / past の分割はすべてこの 1 個から決まる。
        /// Astro もブラウザも `Date` を触らない。
        pub today_jst: String,
        /// 画面に置く基準日 (`2026年10月31日(土)`)。フッタの「データ基準日」。
        pub today_display: String,
        pub data_version: Option<String>,
        pub content_hash: Option<String>,
        pub app: AppLinks,
        /// セトリの歌唱者をどの名前で出すかの選択肢 (順・保存値・文言)。
        ///
        /// **アプリと同じ 1 本** (`domain::event_detail_queries::performer_name_options`)。
        /// 出面が独自にラベルを持つと、アプリの設定画面と文言がズレる。
        pub performer_name_options: Vec<PerformerNameOptionDto>,
        /// セトリの詳しさ (シンプル / 普通 / 詳細) の選択肢。**アプリと同じ 1 本**
        /// (`domain::screen_composition::setlist_display_modes`)。順は情報が少ない順。
        pub setlist_display_options: Vec<SetlistDisplayOptionDto>,
        /// サイト共通ナビの並び (ヘッダとフッタが同じ 1 本を描く)。
        ///
        /// **お題 (`/polls/`) は焼き込んだ集計が空だと書き出されない**ので、
        /// 出す/出さないを知っているのは JSON を作る側だけ。TS に手書きの一覧を
        /// 持たせると、その条件を知らないままリンク切れを出す。
        pub primary_nav: Vec<NavLink>,
        /// 一覧以外の入口 (検索・このサイトについて)。フッタが描く。
        /// 全ページのクロームに載るリンクはすべて `meta.json` にある = 到達性の起点。
        pub utility_nav: Vec<NavLink>,
        /// フッタの断り書き (非公式表記・載せていないもの)。文面は `content::footer_notes`。
        pub footer_notes: Vec<String>,
        /// 歌詞掲載の許諾表示 (`JASRAC 許諾番号 …`)。出面で歌詞を出すときだけ入り、
        /// フッタが許諾マークの隣に描く (掲示が許諾の条件)。
        pub lyrics_license_notice: Option<String>,
        /// 歌詞の中の言葉で曲を探す API (検索ページの「歌詞」が押されたときだけ叩く)。
        /// 出面で歌詞を出すときだけ入る。TS は URL を組まず、ここに来たものを使う。
        pub lyrics_search_url: Option<String>,
        /// ブラウザが自分以外に通信してよい origin (CSP の connect-src)。ビルドが `_headers` を
        /// 組むときに使う。歌詞を出す間だけ歌詞 API の origin が入り、閉じている間は空。
        pub connect_origins: Vec<String>,
        /// サイト名。ヘッダ・フッタ・OGP の site_name・「アプリで開く」が同じ 1 本を描く。
        pub site_name: String,
        /// 見つからないページ (`404.html`)。routes.json に載らない唯一のページなので、
        /// 全ページが読むメタに同居させる (文面と入口の並びは Rust が決める)。
        pub not_found: super::index::NotFoundPage,
    }
}

web_dto! {
    /// 歌唱者の表示モード 1 つぶん。
    #[derive(Eq)]
    pub struct PerformerNameOptionDto {
        /// localStorage に残す値。iOS/Android の保存値と同じ文字列。
        pub raw: String,
        pub label: String,
        /// 既定のモードか (`PerformerNameMode::default_mode`)。1 つだけが真。
        /// サーバが描く HTML はこのモードで出ていて、閲覧者の選択が無ければこれに戻る。
        pub is_default: bool,
    }
}

web_dto! {
    /// セトリの詳しさ 1 つぶん。
    #[derive(Eq)]
    pub struct SetlistDisplayOptionDto {
        /// localStorage に残す値。iOS/Android の保存値と同じ文字列。
        pub raw: String,
        pub label: String,
        /// 既定のモードか (`SetlistDisplayMode::default_mode`)。1 つだけが真。
        pub is_default: bool,
    }
}

web_dto! {
    /// 一覧・節が空のときの案内。**中身が空のときだけ入る** (中身があれば `None`)。
    ///
    /// 空かどうかも文言も JSON を作る側が決める。受け手は「あれば案内を出す」だけ。
    #[derive(Eq)]
    pub struct EmptyText {
        pub title: String,
        pub body: Option<String>,
    }
}

web_dto! {
    /// 詳細ページのタブ 1 つ (アプリの `ImasTabs`、DESIGN_SYSTEM §2.2)。
    /// どのタブを何の順で出すか、中身が無いとき出さないかは `domain::detail_tabs` が決める。
    /// 出面は `key` を `#tab-<key>` と節の入れ物の id に、`label` を札の語に使う。
    #[derive(Eq)]
    pub struct DetailTab {
        pub key: String,
        pub label: String,
    }
}

impl From<crate::domain::detail_tabs::DetailTab> for DetailTab {
    fn from(t: crate::domain::detail_tabs::DetailTab) -> Self {
        DetailTab { key: t.key.to_string(), label: t.label.to_string() }
    }
}

/// `domain::detail_tabs` の結果を DTO に詰め替える。
pub fn detail_tabs(tabs: Vec<crate::domain::detail_tabs::DetailTab>) -> Vec<DetailTab> {
    tabs.into_iter().map(Into::into).collect()
}

web_dto! {
    /// 途中にリンクを 1 つ挟んだ 1 文 (`この曲は <派生元> の派生曲です。`)。
    /// 文の前後は Rust が持ち、受け手はリンクを挟んで並べるだけ。
    #[derive(Eq)]
    pub struct LinkedNote {
        pub before: String,
        pub link: Ref,
        pub after: String,
    }
}

web_dto! {
    /// 各コレクションの件数。トップの統計タイルと `/about/` が使う。
    #[derive(Copy, Eq)]
    pub struct Counts {
        pub events: u32,
        pub shows: u32,
        pub songs: u32,
        pub idols: u32,
        pub units: u32,
        pub venues: u32,
        pub brands: u32,
        pub setlist_items: u32,
    }
}

web_dto! {
    /// アプリ / 外部サイトへのリンク集。値の正はこの 1 箇所だけ。
    #[derive(Eq)]
    pub struct AppLinks {
        pub app_store_url: String,
        /// Google Play は 2026-09-04 時点で 404 のため `None`。出面にリンクを出さない。
        pub play_store_url: Option<String>,
        /// 公式 X アカウント。
        ///
        /// `Option` のままにしてあるのは、**リンクを出すかどうかの判断をデータ側に置く**ため。
        /// TS は「あればリンクを出す」だけを書けばよく、アカウントを畳んだり移したりしても
        /// 出面のコードを触らずに済む (Google Play を `None` にしてあるのと同じ扱い)。
        pub x_url: Option<String>,
        pub privacy_url: String,
        pub support_url: String,
        pub terms_url: String,
        pub repository_url: String,
        /// Safari のスマートバナー (`apple-itunes-app`) に渡す App Store のアプリ ID。
        pub apple_app_id: String,
    }
}

web_dto! {
    /// 他ページへのリンク 1 個。
    ///
    /// **web はこれ以上の情報から href を組み立てない。** [`Self::path`] をそのまま
    /// `href` に入れる。エンコードのコードを TS に書かせないための型。
    #[derive(Eq)]
    pub struct Ref {
        pub kind: RefKind,
        /// 生の id (アプリ連携・deeplink 用)。**href の材料にしない。**
        pub id: String,
        pub name: String,
        /// 補助表記 (公演なら日付、曲ならユニット名 等)。
        pub sub: Option<String>,
        /// 先頭・末尾スラッシュ付きの完成形 URL (percent-encode 済み)。
        pub path: String,
        /// `themes.css` のセレクタキー (`idol:<id>` / `brand:<id>` / `neutral`)。
        /// HTML は `data-theme` 属性にこれを 1 個置くだけでよい。
        pub theme_key: String,
        /// ジャケ画像 (Apple Music CDN)。曲以外は常に `None`。
        /// **これがサイト唯一の外部画像**で、版権物はこれ以外に載せない。
        pub artwork_url: Option<String>,
    }
}

web_dto! {
    /// [`Ref`] が指す先の種別。
    #[derive(Copy, Eq)]
    pub enum RefKind {
        Event,
        Show,
        Song,
        Idol,
        Unit,
        Venue,
        Brand,
    }
}

impl RefKind {
    /// URL の第 1 セグメント (`/songs/…` の `songs`)。
    pub fn collection(self) -> &'static str {
        match self {
            Self::Event => "events",
            Self::Show => "shows",
            Self::Song => "songs",
            Self::Idol => "idols",
            Self::Unit => "units",
            Self::Venue => "venues",
            Self::Brand => "brands",
        }
    }
}

web_dto! {
    /// 「アプリで開く」導線。
    ///
    /// Web は閲覧専用なので、状態を持つ操作 (参加記録・投票・タグ・歌詞・コール) は
    /// すべてここからアプリへ送る。
    #[derive(Eq)]
    pub struct AppOpen {
        /// 導線の見出し (`アプリ「アイドルライブDB」`)。
        pub title: String,
        pub app_store_url: String,
        /// Google Play のページ。
        pub play_store_url: Option<String>,
        /// `imaslivedb://events/<id>` 等。**event / show にしか無い**
        /// (`DeeplinkRouter` が受けるのは events / shows / polls の 3 種だけ)。
        pub deeplink: Option<String>,
        /// 「参加記録・投票・歌詞・タグはアプリで」等の固定文。
        pub note: String,
    }
}

web_dto! {
    /// 検索エンジンへの指示。
    ///
    /// `other` ブランド (ラブライブ等、他フランチャイズの合同ライブ楽曲) 配下は
    /// [`Self::NoindexFollow`] にする。非公式ファンサイトが他フランチャイズ名で
    /// 検索流入を取りにいかないための判断で、**判断は Rust 側で済ませ**、Astro は
    /// `<meta name="robots">` と sitemap の filter に写すだけにする。
    #[derive(Copy, Eq)]
    pub enum Robots {
        #[serde(rename = "index,follow")]
        IndexFollow,
        #[serde(rename = "noindex,follow")]
        NoindexFollow,
    }
}

web_dto! {
    /// `<head>` に入れるものと、パンくず。
    pub struct SeoBlock {
        pub title: String,
        pub description: String,
        /// 絶対 URL。
        pub canonical: String,
        /// OGP 画像の絶対 URL。
        pub og_image: String,
        pub robots: Robots,
        /// `<script type="application/ld+json">` にそのまま流し込む値。
        /// 構造の判断 (どの型を出すか) は Rust 側で済ませてある。
        ///
        /// TS 型を手で指定しているのは、ts-rs の `serde-json-impl` に任せると
        /// `JsonValue` が `<CARGO_MANIFEST_DIR>/bindings/` に落ち、生成された `.ts` が
        /// `web/` の外を `import` しに行くため (Astro の tsconfig の外に出る)。
        /// JSON-LD の最上位は必ずオブジェクトなので、この 1 行で十分。
        #[ts(type = "Record<string, unknown>")]
        pub json_ld: serde_json::Value,
        pub breadcrumbs: Vec<Crumb>,
    }
}

web_dto! {
    /// パンくずの 1 要素。
    #[derive(Eq)]
    pub struct Crumb {
        pub name: String,
        pub path: String,
    }
}

web_dto! {
    /// 件数タイル 1 枚。
    ///
    /// どの件数を、どの順で、どのラベルとグリフで出すかは**そのページの意味の判断**なので
    /// Rust が決める。`Counts` を素で配って .astro が表を組むと、同じ表が画面ごとに
    /// コピーされ、実際にトップ 6 件・About 7 件・ブランド 4 件で中身が食い違っていた。
    #[derive(Eq)]
    pub struct StatTile {
        /// 見出しの記号 (`♪` `▤` `♬` …)。版権物を持たないので記号で見分ける。
        pub glyph: String,
        pub value: u32,
        pub label: String,
        /// 一覧への入口。押せないタイルは `None`。
        pub href: Option<String>,
    }
}

impl StatTile {
    pub fn new(glyph: &str, value: u32, label: &str) -> Self {
        Self { glyph: glyph.to_string(), value, label: label.to_string(), href: None }
    }

    pub fn with_href(mut self, href: impl Into<String>) -> Self {
        self.href = Some(href.into());
        self
    }
}

web_dto! {
    /// 一覧の頭の切替 1 軸 (ブランド・年・誕生月・都道府県・月…)。
    ///
    /// `label` は軸の名で、畳んだメニューの札に「軸 いまの値」と出る語。値は `links`
    /// (現在地は `NavLink.current`)。どの軸をどの名で、どの順に出すかは Rust が決め、
    /// Astro は並べるだけ。
    #[derive(Eq)]
    pub struct FilterAxis {
        pub label: String,
        pub links: Vec<NavLink>,
        /// 同じ軸を島 (絞り込みバー) も持っているときの、その軸の鍵。
        ///
        /// 島が動く環境では**同じ軸が 2 つ並んでしまう**ので、島が起動したら
        /// こちらを隠す。JS が無い環境ではこのリンクだけが残る (畳んだメニューが
        /// 唯一の切替になる)。HTML には残るので、リンクとしての到達性も落ちない。
        pub island_key: Option<String>,
    }
}

impl FilterAxis {
    pub fn new(label: &str, links: Vec<NavLink>) -> Self {
        Self { label: label.to_string(), links, island_key: None }
    }

    /// 島の同じ軸 (`FieldSpec.key`) と対にする。
    pub fn also_in_island(mut self, key: &str) -> Self {
        self.island_key = Some(key.to_string());
        self
    }
}

/// 値の無い軸 (その一覧を作っていない) は並べない。
pub fn filter_axes(axes: impl IntoIterator<Item = FilterAxis>) -> Vec<FilterAxis> {
    axes.into_iter().filter(|a| !a.links.is_empty()).collect()
}

/// 数の帯にする。**0 は「まだ無い」で情報ではない**ので落とす
/// (開催前は曲数が全部 0 で、並べても何も言わない)。
pub fn nonzero_tiles(tiles: impl IntoIterator<Item = StatTile>) -> Vec<StatTile> {
    tiles.into_iter().filter(|t| t.value > 0).collect()
}

web_dto! {
    /// 一覧ページ間の切替リンク (ブランド別など)。
    ///
    /// クライアント状態を持たせないため、切替は必ず「別ページへのリンク」になる。
    #[derive(Eq)]
    pub struct NavLink {
        pub label: String,
        pub path: String,
        /// いま見ているページか (`aria-current="page"` を付ける材料)。
        pub current: bool,
        /// ブランド切替のときだけ入る。行にブランド色を当てるのに使う。
        pub theme_key: Option<String>,
        /// 件数を出せるときだけ入る。
        pub count: Option<u32>,
    }
}

impl NavLink {
    /// 押せる切替リンク 1 本。`current` は後から [`mark_current`] でまとめて立てる。
    ///
    /// 上部バーの現在地はここでは決めない: ページのパンくず (`seo.breadcrumbs`) に
    /// このリンクの `path` が含まれていれば現在地 (所属の判断はパンくず 1 箇所)。
    pub fn new(label: &str, path: impl Into<String>) -> Self {
        Self { label: label.to_string(), path: path.into(), current: false, theme_key: None, count: None }
    }

    pub fn with_count(mut self, count: u32) -> Self {
        self.count = Some(count);
        self
    }

    pub fn with_theme(mut self, theme_key: String) -> Self {
        self.theme_key = Some(theme_key);
        self
    }
}

impl Ref {
    /// 補助表記を落とした形。並ぶ全員が同じブランドの場所 (ブランド詳細・ユニット詳細) で、
    /// ブランド名を 1 枚ごとに繰り返さないために使う。**判断は JSON を作る側で済ませ**、
    /// 受け手に「このページでは副題を出すな」という文脈を持たせない。
    pub fn without_sub(mut self) -> Self {
        self.sub = None;
        self
    }
}

/// いま見ているページに当たるリンクへ `current` を立てる。
///
/// 各リンクを作るときに `path == current` を書くと、切替リンクを組む場所すべてに
/// 同じ比較が散る (実データでは 5 種類の一覧が同じことをしていた)。組み終わってから
/// 1 回で立てる。
pub fn mark_current(links: &mut [NavLink], current: &str) {
    for link in links {
        link.current = link.path == current;
    }
}

web_dto! {
    /// 日付ブロック 1 つぶん (行の左端に置く「月日を大きく、曜日と年を小さく」の部品)。
    ///
    /// 文字列を切る・曜日を求める判断を受け手に持たせないための型。値の決め方は
    /// `domain::date_display::date_parts` にあり、ここは詰め替えるだけ。
    /// 部分日付 (`"2024-08"`) では `month_day` が `"8月"` で `weekday` が無い、
    /// 解釈できない文字列では `month_day` に原文がそのまま入る (捏造しない)。
    #[derive(Eq)]
    pub struct DateBadge {
        /// `"2026-09-19"`。そのまま `<time datetime>` に入れる。
        pub iso: String,
        /// `"2026"`。読めなければ空。
        pub year: String,
        /// `"9/19"`。
        pub month_day: String,
        /// `"土"`。日まで揃った実在の日付にだけ入る。
        pub weekday: Option<String>,
        /// 読み上げ用の 1 本 (`"2026年9月19日 土曜日"`)。見た目の 3 分割は耳では
        /// 「9/19 土 2026」と聞こえるので、支援技術にはこちらを渡す。
        pub spoken: String,
        /// 半券の日付欄 (`NOV` / `07` / `SAT`)。アプリの `ImasStubRow` と同じ分け方
        /// (`date_display::ticket_stub`)。年月だけ・年だけの日付もここで畳んである。
        pub stub: TicketStub,
    }
}

web_dto! {
    /// 半券の日付欄の 3 段。月の略号と曜日の英字はコアが決め、出面は置くだけ。
    #[derive(Eq)]
    pub struct TicketStub {
        /// 上段 (`NOV`)。年月だけの日付では年、年だけなら空。
        pub top: String,
        /// 中段の大きな数字 (`07`)。
        pub big: String,
        /// 下段 (`SAT`)。曜日が決まらなければ空。
        pub bottom: String,
        /// 下段の色分け (土曜は青・日曜は赤)。
        pub weekday_kind: StubWeekday,
    }
}

web_dto! {
    /// 半券の曜日の色分け。
    #[derive(Copy, Eq)]
    pub enum StubWeekday {
        Weekday,
        Saturday,
        Sunday,
        Unknown,
    }
}

impl DateBadge {
    /// `yyyy-MM-dd` (部分日付も可) から作る。
    pub fn from_ymd(date: &str) -> Self {
        use crate::domain::date_display::{self, WeekdayKind};
        let parts = date_display::date_parts(date);
        let stub = date_display::ticket_stub(date);
        Self {
            iso: date.to_string(),
            year: parts.year,
            month_day: parts.month_day,
            weekday: parts.weekday.map(str::to_string),
            spoken: date_display::spoken(date),
            stub: TicketStub {
                top: stub.top,
                big: stub.big,
                bottom: stub.bottom,
                weekday_kind: match stub.weekday_kind {
                    WeekdayKind::Weekday => StubWeekday::Weekday,
                    WeekdayKind::Saturday => StubWeekday::Saturday,
                    WeekdayKind::Sunday => StubWeekday::Sunday,
                    WeekdayKind::Unknown => StubWeekday::Unknown,
                },
            },
        }
    }
}

web_dto! {
    /// テーマトークン表 (`themes.json`)。
    ///
    /// 実際に配るのは Rust が書き出す単一の `themes.css` (`[data-theme="idol:xxx"]{…}`) で、
    /// この JSON は **CSS の生成元 + テスト用の突き合わせ材料**として置く。
    /// 出面がインライン style を配らないのは、CSP に `unsafe-inline` を要らなくするため。
    pub struct ThemeTable {
        pub schema_version: u32,
        /// キーは `idol:<idolId>` / `brand:<brandId>` / `neutral`。
        /// `BTreeMap` なのは出力をバイト一致で再現するため (`HashMap` を serde しない)。
        pub themes: std::collections::BTreeMap<String, ThemePair>,
    }
}

web_dto! {
    /// 1 テーマぶんのライト / ダーク。
    #[derive(Eq)]
    pub struct ThemePair {
        pub light: ThemeTokens,
        pub dark: ThemeTokens,
    }
}

web_dto! {
    /// `color_engine::derive(seed, brand, dark)` の結果を hex にしたもの。
    ///
    /// **ブランド id を seed に渡してはいけない** (`first_valid_hex` の doc: `"876"` が
    /// `#887766` として通ってしまう)。渡すのは `brands.color` の値だけ。
    #[derive(Eq)]
    pub struct ThemeTokens {
        pub accent: String,
        pub on_accent: String,
        /// 文字として使ってよいアクセント。`accent` はブランド色そのもので、黄 (ミリオン) や
        /// 水色 (シャイニーカラーズ) は白地で 1.7:1 しか無い。文字に使う場面 (数・札・見出し) は
        /// 必ずこちら (地の色に対して AA を満たすまで寄せてある)。
        pub accent_ink: String,
        pub tint: String,
        pub tint_strong: String,
        pub chip_bg: String,
        pub chip_text: String,
        pub ring: String,
        pub bar: String,
        pub dot: String,
        pub grad_from: String,
        pub grad_to: String,
        pub separator: String,
        pub hero_surface: String,
    }
}

web_dto! {
    /// タグの素性 (名前・色・公式か)。札の見た目はこれだけで決まる。
    /// 曲ページの札 ([`TagChipDto`]) は これに件数と押し先を足したもの。
    #[derive(Eq)]
    pub struct TagBadge {
        pub id: String,
        pub name: String,
        /// `themes.css` のキー (`tag:<id>`)。自分の色を持つタグにだけ入る。
        /// 無ければ `data-theme` を置かず、囲む要素のテーマ (曲・アイドルの色) を継ぐ。
        pub theme_key: Option<String>,
        /// 運営が用意したタグか。
        pub is_official: bool,
    }
}

web_dto! {
    /// コミュニティが付けたタグ 1 件。
    ///
    /// **この出面は読むだけ。** 付ける/外すはログインが要るのでアプリへ誘導する。
    #[derive(Eq)]
    pub struct TagChipDto {
        pub id: String,
        pub name: String,
        /// 何人が付けたか。
        pub count: u32,
        /// `themes.css` のキー (`tag:<id>`)。[`TagBadge::theme_key`] と同じ。
        pub theme_key: Option<String>,
        /// 運営が用意したタグか。
        pub is_official: bool,
        /// そのタグの曲一覧 (`/tags/<tagId>/`)。曲のタグにだけ入る
        /// (アイドル・ユニットのタグに一覧は無いので `None` = 押せない札)。
        pub path: Option<String>,
    }
}

web_dto! {
    /// 曲のコミュニティ集計。ページに出すのはここにあるものだけ。
    #[derive(Eq)]
    pub struct SongCommunity {
        pub tags: Vec<TagChipDto>,
        /// お気に入りに入れている人の数。
        pub favorites: u32,
        /// ペンライトの色セット (得票の多い順)。
        pub penlight: Vec<PenlightSetDto>,
    }
}

impl SongCommunity {
    /// タグ・お気に入り・ペンライトのどれも無いか (「みんなの記録」を出さない)。
    pub fn is_empty(&self) -> bool {
        self.tags.is_empty() && self.favorites == 0 && self.penlight.is_empty()
    }
}

web_dto! {
    /// ペンライトの色セット 1 件。
    #[derive(Eq)]
    pub struct PenlightSetDto {
        /// 色セットの鍵 (アプリ側が色に解決する)。
        pub key: String,
        pub count: u32,
    }
}

web_dto! {
    /// 歌詞とコールガイドの出し方。
    ///
    /// **本文はここに入らない。** 歌詞は D1 にしかなく、1 リクエスト 1 曲で
    /// 取りに行く形でしか配れない (まとめて取れないことが許諾の条件)。
    /// ここが持つのは「出すか」「どこへ取りに行くか」「何を掲示するか」だけ。
    #[derive(Eq)]
    pub struct LyricsBlock {
        /// この出面で歌詞を出すか。false ならボタンも取得先も出ない。
        pub available: bool,
        /// 出さないときの状態の札 (`JASRAC 許諾待ち`)。出しているときは `None`。
        pub status_label: Option<String>,
        /// 出さないときの案内文 (アプリへ誘導する)。
        pub note: String,
        /// 出すときに添える説明 (許諾番号つき)。
        pub license_note: Option<String>,
        /// 歌詞 1 曲の取得先 (絶対 URL)。**1 曲ぶんだけ返る。**
        pub source_url: Option<String>,
    
        /// 取りに行くボタンの文言 (`歌詞とコールガイドを読む`)。出さないときは `None`。
        pub read_label: Option<String>,
        /// コールガイドの語彙 (記号・札・凡例の語)。出すときだけ。
        pub call_guide: Option<CallGuideVocabulary>,
        /// パート分け (歌い分け) を描く原唱者 (並びが縞の順)。行が持つのは id だけなので、
        /// 色と名前はここから引く。ソロ曲 (`parts_applicable` が偽) と歌詞を出さないときは空。
        pub part_cast: Vec<LyricPartCastMember>,
        /// 歌詞の一部を URL で共有したとき、その範囲を塗る色のテーマキー
        /// (`content::lyrics_share_theme`)。ソロ曲は歌うアイドル、ほかはブランド。
        pub share_theme_key: String,
}
}

web_dto! {
    /// パート分けを描く原唱者 1 人。字の色は `theme_key` (`themes.css` の `idol:<id>`、ユニットごとに
    /// 色が変わる曲ではそのユニットでの `member:<unit>:<idol>`) の `--accent`、
    /// 行の下に添える名前は `name` (短縮名。アプリの `shortName` と同じ規則)。
    #[derive(Eq)]
    pub struct LyricPartCastMember {
        pub id: String,
        pub name: String,
        pub theme_key: String,
    }
}

web_dto! {
    /// 手拍子の指示 1 種。行頭に `symbol`、凡例に `label` を出す。
    #[derive(Eq)]
    pub struct CallGuideClap {
        /// Worker が返す `clap` の値 (`back_beat` / `four_on_floor` / `ppph` / `none`)。
        pub kind: String,
        pub symbol: String,
        pub label: String,
    }
}

web_dto! {
    /// コールの強調度 1 種。凡例の語。色は出面の CSS が `kind` で引く。
    #[derive(Eq)]
    pub struct CallGuideEmphasis {
        /// Worker が返す `emphasis` の値 (`normal` / `optional` / `performer_request`)。
        pub kind: String,
        pub label: String,
    }
}

web_dto! {
    /// コールガイドの語彙。手拍子の記号・強調度の名前は アプリ (`Models/Lyrics.swift`) と同じ語を
    /// Rust が配り、出面はアンカーの位置とこの語彙を突き合わせて置くだけ。
    ///
    /// 出面はコールを**位置で示す** (同時 = 語の真下 / 追っかけ = 語の後ろ) ので、
    /// アプリの ↳ ①② » の印や「同時」札は持たない。
    #[derive(Eq)]
    pub struct CallGuideVocabulary {
        pub claps: Vec<CallGuideClap>,
        pub emphases: Vec<CallGuideEmphasis>,
        /// 歌詞が直されてアンカーがズレたコールの印 (`ズレ`)。
        pub stale_label: String,
}
}
