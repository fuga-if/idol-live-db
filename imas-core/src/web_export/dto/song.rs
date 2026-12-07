//! 楽曲 (song) 詳細ページの DTO。

use super::common::{AppOpen, DateBadge, DetailTab, EmptyText, LinkedNote, Ref, SeoBlock, StatTile};
use super::idol::ProfileRow;
use super::common::{LyricsBlock, SongCommunity};

web_dto! {
    /// `/songs/<id>/` の中身。
    ///
    /// **ページは全曲ぶん作る** (派生曲・`other` ブランドを含む)。共有リンクや検索から
    /// 到達できるべきだから。一覧に載せるかどうかだけが `SongListFilter` の判断。
    pub struct SongPage {
        pub schema_version: u32,
        pub id: String,
        pub path: String,
        pub title: String,
        pub title_kana: Option<String>,
        pub theme_key: String,
        pub brand: Option<Ref>,
        /// 合同曲で一緒に参加しているブランド (`brand` 以外)。無ければ空。
        pub joint_brands: Vec<Ref>,
        /// 合同曲の札 (`content::SONG_COLLAB_LABEL`)。合同曲でなければ `None`。
        pub collab_label: Option<String>,
        /// KAMISABI の収録札 (`content::SONG_KAMISABI_LABEL`)。収録でなければ `None`。
        pub kamisabi_label: Option<String>,
        /// 曲の補足 (自由文、例: 「ミリシタ 1 周年記念楽曲」)。無ければ `None`。
        pub note: Option<String>,
        /// コミュニティ集計 (タグ・お気に入り・ペンライト)。焼き込み。
        pub community: SongCommunity,
        /// 「みんなの記録」の節を出すか (タグ・お気に入り・ペンライトのどれかがある)。
        pub has_community: bool,
        /// 歌詞・コールガイドの出し方。**出すかどうかを決めるのは Rust。**
        pub lyrics: LyricsBlock,
        /// 曲種別の表示名 (`全体曲` / `ソロ曲` …)。語彙に無い値なら `None`。
        pub song_type_label: Option<String>,
        pub release_date: Option<String>,
        /// `credit_names::split_credits` 済み。
        pub credits: Vec<CreditGroup>,
        /// Apple Music CDN。サイト唯一の外部画像。
        pub artwork_url: Option<String>,
        pub apple_music_url: Option<String>,
        pub original_artists: Vec<Ref>,
        pub other_artists: Vec<Ref>,
        pub unit: Option<Ref>,
        /// `songs.unit_name` (マスタに無いユニット表記)。
        pub unit_label: Option<String>,
        /// 派生曲の親を言う 1 文 (`この曲は <親> の派生曲です。`)。派生曲でなければ `None`。
        pub parent_note: Option<LinkedNote>,
        /// この曲の派生 (リミックス・ソロver 等)。
        pub variants: Vec<Ref>,
        pub performance_count: u32,
        /// 数の帯 (披露回数 / 原唱者 / 派生曲)。ページ内の該当の節へ飛ぶ。
        pub stat_tiles: Vec<StatTile>,
        /// date 降順。
        pub performance_history: Vec<PerformanceRow>,
        /// 披露の記録が 1 件も無いときの案内。
        pub history_empty: Option<EmptyText>,
        pub frequent_singers: Vec<SingerRow>,
        pub co_occurring: Vec<CoOccurRow>,
        pub related: Vec<Ref>,
        /// 「基本情報」の行 (リリース・収録・シリーズ・再生時間・JASRAC 作品コード)。
        ///
        /// アイドルの `profile_rows` と同じ形。**どの項目をどの順で出すか / 値が無い行を
        /// 落とすか**の判断はここで済ませてあるので、web は上から並べるだけでよい。
        pub fact_rows: Vec<ProfileRow>,
        /// タブ (情報・歌唱 / 歌詞 / 披露履歴 / コミュニティ)。`domain::detail_tabs::song_detail_tabs`。
        pub tabs: Vec<DetailTab>,
        pub app: AppOpen,
        /// その対象の記事 (用語辞典)。まだ書かれていなければ `None`。
        pub article: Option<super::index::WebArticle>,
        pub seo: SeoBlock,
    }
}

web_dto! {
    /// 作詞 / 作曲 / 編曲 の 1 区分。
    #[derive(Eq)]
    pub struct CreditGroup {
        /// 「作詞」「作曲」「編曲」。
        pub role: String,
        /// 1 行で出すときの表記。`credit_names::split_credits` で分けた名前を `" / "` で
        /// 繋いだもので、分割規則が拾えなかった表記は元の自由文字列がそのまま入る。
        /// **TS 側で join しない**ための項目 (区切り文字の判断もコアが持つ)。
        pub display: String,
    }
}

web_dto! {
    /// 披露履歴の 1 行。
    #[derive(Eq)]
    pub struct PerformanceRow {
        pub show: Ref,
        pub event: Ref,
        pub date: String,
        /// 行の左端に置く日付ブロック。
        pub date_badge: DateBadge,
        pub venue: Option<String>,
        /// その公演で何曲目に披露されたか (1 始まり)。0 は不明。
        pub number: u32,
        /// 1 行で出すときの場所表記 (公演名と会場を `" ・ "` で繋いだもの)。
        pub place_display: String,
        /// この披露の歌唱メンバー (3 人まで並べて残りは「ほか N 人」)。無ければ None。
        pub performers_display: Option<String>,
        /// 「初披露」または「N 回目」(この DB に載っている範囲で、最古から数えて)。
        pub ordinal_label: String,
    }
}

web_dto! {
    /// 「よく歌う人」の 1 行。
    #[derive(Eq)]
    pub struct SingerRow {
        pub idol: Ref,
        /// この人が歌った回数。
        pub times: u32,
        /// 分母 (この曲の披露回数)。
        pub total: u32,
    }
}

web_dto! {
    /// 「よく一緒に披露される曲」の 1 行。
    #[derive(Eq)]
    pub struct CoOccurRow {
        pub song: Ref,
        /// 同じ公演に並んだ回数。
        pub together: u32,
    }
}
