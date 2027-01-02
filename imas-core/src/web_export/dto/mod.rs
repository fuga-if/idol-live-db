//! Web 出面に配る JSON の serde 構造体。
//!
//! ここが **Rust ↔ TypeScript の唯一の境界**。`cargo test --features web-export` が
//! `web/src/lib/schema/*.ts` を再生成し、CI が `git diff --exit-code` で
//! ドリフトを落とす (型を 2 箇所に書かないための仕掛け)。
//!
//! 型は「そのまま描ける形」まで作り込む。TS 側で href を組んだり、日付を比べたり、
//! 色を計算したりしなくて済むようにしておくのが、この層の目的。

/// DTO の宣言。**derive と serde / ts-rs の属性はここ 1 箇所で決まる。**
///
/// 型ごとに手で書いていたときは、`#[ts(export)]` を 1 つ付け忘れても誰も気付かなかった
/// (生成物が出ないだけで、Rust も TS もビルドが通る)。マクロを通せば付け忘れようが無い。
///
/// 追加の derive (`Eq` / `Copy` など) は普通の属性として書き足せる:
///
/// ```ignore
/// web_dto! {
///     /// 件数。
///     #[derive(Copy, Eq)]
///     pub struct Counts { pub events: u32 }
/// }
/// ```
#[macro_export]
macro_rules! web_dto {
    ($(#[$meta:meta])* pub struct $name:ident $body:tt) => {
        $(#[$meta])*
        #[derive(Debug, Clone, PartialEq, serde::Serialize, serde::Deserialize, ts_rs::TS)]
        #[serde(rename_all = "camelCase")]
        #[ts(export, export_to = "../../web/src/lib/schema/")]
        pub struct $name $body
    };
    ($(#[$meta:meta])* pub enum $name:ident $body:tt) => {
        $(#[$meta])*
        #[derive(Debug, Clone, PartialEq, serde::Serialize, serde::Deserialize, ts_rs::TS)]
        #[serde(rename_all = "camelCase")]
        #[ts(export, export_to = "../../web/src/lib/schema/")]
        pub enum $name $body
    };
}

pub mod brand;
pub mod calendar;
pub mod calls;
pub mod common;
pub mod event;
pub mod idol;
pub mod index;
pub mod poll_pick;
pub mod producer_card;
pub mod search;
pub mod show;
pub mod song;
pub mod timeline;
pub mod unit;
pub mod venue;

pub use brand::BrandPage;
pub use calendar::{
    CalendarDay, CalendarDayGroup, CalendarItem, CalendarItemKind, CalendarPage, CalendarWeek,
};
pub use calls::{CallGuideEditRow, CallGuidePage, CallGuideSongRow};
pub use common::{filter_axes, nonzero_tiles};
pub use common::{
    mark_current, AppLinks, AppOpen, CallGuideClap, CallGuideEmphasis, CallGuideVocabulary, Counts,
    Crumb, DateBadge, EmptyText, FilterAxis, LinkedNote, LyricPartCastMember, LyricsBlock, NavLink, PenlightSetDto,
    PerformerNameOptionDto, Ref, RefKind, Robots, SeoBlock, SetlistDisplayOptionDto, SiteMeta,
    SongCommunity, StatTile, TagBadge, TagChipDto, ThemePair, ThemeTable, ThemeTokens,
    SCHEMA_VERSION,
};
pub use event::{
    EventCast, EventCastMember, EventCastShow, EventPage, ReleaseInfo, ShowSummary, TicketInfo,
    TicketSaleItem,
};
pub use idol::{
    IdolPage, IdolPerformedRow, IdolShowRow, IdolSongRow, IdolSongSection, ProfileRow,
    VoiceActorRow,
};
pub use index::{
    AboutLink, AboutPage, AboutSection, BrandListItem, BrandListPage, Countdown, EventListItem,
    EventListKind, EventListPage, GlossaryItem, GlossaryPage, GlossarySection, HomePage, HomePolls, IdolColumn, IdolListItem, IdolListKind, IdolListPage,
    KanaSection, MonthSpan, NotFoundPage, RankRow,
    RankingPage, RouteEntry, RouteKind, RoutesFile, SiteEntry, SongListItem, SongListKind,
    SongListPage, TagListItem, TagListPage, TagPage, TagSongRow, UnitListItem, UnitListPage,
    VenueListItem, VenueListPage, WebArticle, WebArticleBlock, WebArticleBlockKind, WebArticleRun, WordPage, YearBar,
    YearGroup,
};
pub use poll_pick::{PollCreateBrand, PollCreateCategory, PollCreateForm, PollCreateTarget, PollIdolMark, PollIdolMarks, PollPickBrand, PollPickBrands, PollPickIndex, PollPickLiveShow, PollPickLives, PollPickPerformances, PollPickRow, PollPickSetlists, PollWebTexts};
pub use producer_card::CardCatalog;
pub use search::{
    FoldCase, FoldParity, SearchManifest, SearchPage, SearchRow, SearchShard, SearchShardMeta,
};
pub use show::{
    CastKind, ForecastRow, LineupNote, MissingOriginals, PerformerRef, SetlistCostume, SetlistNote,
    SetlistNoteGroup, SetlistNoteTone, SetlistRow, SetlistSection, ShowCostume, ShowForecast,
    ShowPage, SiblingNav,
};
pub use song::{CoOccurRow, CreditGroup, PerformanceRow, SingerRow, SongPage};
pub use timeline::{
    TimelineChartDto, TimelineLaneBand, TimelineLegend, TimelineLiveDot, TimelineLiveRow,
    TimelineMilestoneMark, TimelineMilestoneRow, TimelinePage, TimelineReleaseBar,
    TimelineYearTick,
};
pub use unit::UnitPage;
pub use venue::{HallRow, VenueNameRow, VenuePage};
