//! 楽曲の検索クエリ (`SongSearchQuery`) と、その評価。
//!
//! 一覧の絞り込みは長らく 2 段に割れていた: スナップショットで絞る `SongListFilter`
//! (`song_list_indexes`) と、マーク・タグなど端末の集合で絞る `filter_song_list`。
//! 条件を 1 つ足すたびに「どちらに足すか」「両 OS のどちらの段で掛けるか」を決め直す
//! 必要があり、文から組んだ条件 (`song_sentence`) を通す口も無かった。
//! ここは**クエリ 1 つから index 列を返す**唯一の入口にする。
//!
//! 端末にしか無い集合 (回収・お気に入り・タグ・コールガイド・歌詞の当たり) は
//! [`SongSearchContext`] で受け取る。集合の解決 (通信・端末の記録) は OS の仕事のまま。
//!
//! ## 旧い JSON
//!
//! Web の土台 (`query_base`) と URL の条件は旧い形 (`SongQuery`) で出回っている。
//! [`SongSearchQuery::from_json`] はどちらの形も読む (旧い形は [`SongSearchQuery::from_legacy`]
//! で読み替える)。

use crate::domain::name_translations::{display_name, NameKind};
use crate::domain::display_join::non_empty;
use crate::domain::display_language::{tr, trf};
use crate::domain::event_list_queries::show_indexes_at_venue;
use crate::domain::event_naming::event_short_name;
use crate::domain::snapshot::{split_csv, Snapshot};
use crate::domain::song_facet_search::{
    facet_chip, range_label, role_names, singer_count, FacetProbe, RangeUnit, SongFacetCondition, TopicProbe,
};
use crate::domain::song_topics::{self, SongTagVotes, TaggedSongs};
use crate::domain::song_profile;
use crate::domain::song_tempo::tempo_overlaps;
use crate::domain::song_list_queries::{
    collected_counts_by_song, family_performance_counts, is_hidden_variant, SongListSort, SongQuery,
};
use crate::domain::text_search_index::FoldedNeedle;
use std::cmp::Ordering;
use std::collections::{HashMap, HashSet};

// ---------------------------------------------------------------------------
// クエリの形
// ---------------------------------------------------------------------------

/// 曲タイプ。`songs.song_type` の語彙と 1:1。
#[derive(uniffi::Enum, serde::Serialize, serde::Deserialize, Clone, Copy, Debug, PartialEq, Eq, Hash)]
#[serde(rename_all = "snake_case")]
#[cfg_attr(feature = "web-export", derive(ts_rs::TS), ts(export, export_to = "../../web/src/lib/schema/"))]
pub enum SongTypeFilter {
    Solo,
    Unit,
    All,
    Cover,
    TieIn,
}

impl SongTypeFilter {
    pub const ALL: [SongTypeFilter; 5] = [Self::Solo, Self::Unit, Self::All, Self::Cover, Self::TieIn];

    /// `songs.song_type` の値。
    pub fn key(self) -> &'static str {
        match self {
            Self::Solo => "solo",
            Self::Unit => "unit",
            Self::All => "all",
            Self::Cover => "cover",
            Self::TieIn => "tie_in",
        }
    }

    pub fn label(self) -> &'static str {
        match self {
            Self::Solo => tr("ソロ"),
            Self::Unit => tr("ユニット"),
            Self::All => tr("全体曲"),
            Self::Cover => tr("カバー"),
            Self::TieIn => tr("タイアップ"),
        }
    }

    pub fn from_key(key: &str) -> Option<Self> {
        Self::ALL.into_iter().find(|t| t.key() == key)
    }
}

/// 歌唱の範囲。`Original` は持ち歌 (role='original')、`Any` はライブで歌っただけも含む。
#[derive(uniffi::Enum, serde::Serialize, serde::Deserialize, Clone, Copy, Debug, PartialEq, Eq, Hash, Default)]
#[serde(rename_all = "snake_case")]
#[cfg_attr(feature = "web-export", derive(ts_rs::TS), ts(export, export_to = "../../web/src/lib/schema/"))]
pub enum SingerRole {
    #[default]
    Original,
    Any,
}

/// 作家の役割。`Any` は作詞・作曲・編曲のどれか。
#[derive(uniffi::Enum, serde::Serialize, serde::Deserialize, Clone, Copy, Debug, PartialEq, Eq, Hash, Default)]
#[serde(rename_all = "snake_case")]
#[cfg_attr(feature = "web-export", derive(ts_rs::TS), ts(export, export_to = "../../web/src/lib/schema/"))]
pub enum CreatorRole {
    Lyricist,
    Composer,
    Arranger,
    #[default]
    Any,
}

impl CreatorRole {
    pub fn label(self) -> &'static str {
        match self {
            Self::Lyricist => "作詞",
            Self::Composer => "作曲",
            Self::Arranger => "編曲",
            Self::Any => "作家",
        }
    }
}

/// サブスクの配信状態。
#[derive(uniffi::Enum, serde::Serialize, serde::Deserialize, Clone, Copy, Debug, PartialEq, Eq, Hash, Default)]
#[serde(rename_all = "snake_case")]
#[cfg_attr(feature = "web-export", derive(ts_rs::TS), ts(export, export_to = "../../web/src/lib/schema/"))]
pub enum StreamingState {
    #[default]
    Any,
    Available,
    Unreleased,
}

impl StreamingState {
    pub fn label(self) -> &'static str {
        match self {
            Self::Any => tr("すべて"),
            Self::Available => tr("配信中"),
            Self::Unreleased => tr("未解禁"),
        }
    }
}

/// 配信サービス。
#[derive(uniffi::Enum, serde::Serialize, serde::Deserialize, Clone, Copy, Debug, PartialEq, Eq, Hash)]
#[serde(rename_all = "snake_case")]
#[cfg_attr(feature = "web-export", derive(ts_rs::TS), ts(export, export_to = "../../web/src/lib/schema/"))]
pub enum StreamingService {
    AppleMusic,
    Spotify,
    YoutubeMusic,
    AmazonMusic,
    LineMusic,
}

impl StreamingService {
    pub const ALL: [StreamingService; 5] =
        [Self::AppleMusic, Self::Spotify, Self::YoutubeMusic, Self::AmazonMusic, Self::LineMusic];

    pub fn label(self) -> &'static str {
        match self {
            Self::AppleMusic => "Apple Music",
            Self::Spotify => "Spotify",
            Self::YoutubeMusic => "YouTube Music",
            Self::AmazonMusic => "Amazon Music",
            Self::LineMusic => "LINE MUSIC",
        }
    }

    pub fn key(self) -> &'static str {
        match self {
            Self::AppleMusic => "apple_music",
            Self::Spotify => "spotify",
            Self::YoutubeMusic => "youtube_music",
            Self::AmazonMusic => "amazon_music",
            Self::LineMusic => "line_music",
        }
    }
}

/// 日付の幅。`YYYY` / `YYYY-MM` / `YYYY-MM-DD` のどれでもよい。
/// `to` は前方一致も含む (`to: "2025"` は 2025 年中を含む)。片方だけでもよい。
#[derive(uniffi::Record, serde::Serialize, serde::Deserialize, Clone, Debug, PartialEq, Eq, Default)]
#[serde(rename_all = "camelCase", default)]
#[cfg_attr(feature = "web-export", derive(ts_rs::TS), ts(export, export_to = "../../web/src/lib/schema/"))]
pub struct DateRange {
    pub from: Option<String>,
    pub to: Option<String>,
}

impl DateRange {
    /// 1 年ぶん。
    pub fn year(year: i32) -> Self {
        Self { from: Some(year.to_string()), to: Some(year.to_string()) }
    }

    /// 日付がこの幅に入るか。空の日付は入らない。
    pub fn contains(&self, date: &str) -> bool {
        if date.is_empty() {
            return false;
        }
        let from_ok = self.from.as_deref().is_none_or(|b| date >= b || date.starts_with(b));
        let to_ok = self.to.as_deref().is_none_or(|b| date <= b || date.starts_with(b));
        from_ok && to_ok
    }

    /// 札の文言 (`2025` / `2020〜2023` / `2020〜` / `〜2023`)。年だけの幅は年だけを出す。
    pub fn label(&self) -> String {
        let f = self.from.as_deref().map(display_date);
        let t = self.to.as_deref().map(display_date);
        match (f, t) {
            (Some(a), Some(b)) if a == b => a,
            (Some(a), Some(b)) => trf("{from}〜{to}", &[("from", &a), ("to", &b)]),
            (Some(a), None) => trf("{from}〜", &[("from", &a)]),
            (None, Some(b)) => trf("〜{to}", &[("to", &b)]),
            (None, None) => String::new(),
        }
    }

    fn is_empty(&self) -> bool {
        self.from.is_none() && self.to.is_none()
    }
}

/// 件数の幅 (両端を含む)。
#[derive(uniffi::Record, serde::Serialize, serde::Deserialize, Clone, Debug, PartialEq, Eq, Default)]
#[serde(rename_all = "camelCase", default)]
#[cfg_attr(feature = "web-export", derive(ts_rs::TS), ts(export, export_to = "../../web/src/lib/schema/"))]
pub struct CountRange {
    pub min: Option<u32>,
    pub max: Option<u32>,
}

/// 歌唱の条件。`id` はアイドルかユニットの id。
#[derive(uniffi::Record, serde::Serialize, serde::Deserialize, Clone, Debug, PartialEq, Eq)]
#[serde(rename_all = "camelCase")]
#[cfg_attr(feature = "web-export", derive(ts_rs::TS), ts(export, export_to = "../../web/src/lib/schema/"))]
pub struct SingerCondition {
    pub id: String,
    #[serde(default)]
    pub role: SingerRole,
}

/// 作家の条件。曲の作詞作曲欄は自由文字列なので id ではなく名前 (部分一致・読み・別表記も当てる)。
#[derive(uniffi::Record, serde::Serialize, serde::Deserialize, Clone, Debug, PartialEq, Eq)]
#[serde(rename_all = "camelCase")]
#[cfg_attr(feature = "web-export", derive(ts_rs::TS), ts(export, export_to = "../../web/src/lib/schema/"))]
pub struct CreatorCondition {
    pub name: String,
    #[serde(default)]
    pub role: CreatorRole,
}

/// サブスクの条件。**評価はまだしない** (サービスごとの配信の表ができてからつなぐ)。
#[derive(uniffi::Record, serde::Serialize, serde::Deserialize, Clone, Debug, PartialEq, Eq, Default)]
#[serde(rename_all = "camelCase", default)]
#[cfg_attr(feature = "web-export", derive(ts_rs::TS), ts(export, export_to = "../../web/src/lib/schema/"))]
pub struct StreamingCondition {
    pub state: StreamingState,
    pub services: Vec<StreamingService>,
}

/// 披露の条件。**同じ 1 回の披露 (セトリの 1 行) で全部を満たす**ものがあれば当たる。
///
/// 「千早が武道館で歌った曲」(千早が歌い、かつそれが武道館だった披露がある) と
/// 「千早の曲で、武道館で歌われたことがある曲」(別々の披露でよい) を区別するため、
/// 条件を曲の側で別々に見ずに、披露 1 回ずつに全部を当てる。
#[derive(uniffi::Record, serde::Serialize, serde::Deserialize, Clone, Debug, PartialEq, Eq, Default)]
#[serde(rename_all = "camelCase", default)]
#[cfg_attr(feature = "web-export", derive(ts_rs::TS), ts(export, export_to = "../../web/src/lib/schema/"))]
pub struct PerformedCondition {
    /// ライブ (event) の id。複数はどれか。
    pub lives: Vec<String>,
    /// 会場名。読み・旧名でも当てる (`show_indexes_at_venue`)。複数はどれか。
    pub venues: Vec<String>,
    /// 歌ったアイドルの id。**全員がその披露の歌唱メンバー**であること。
    pub by: Vec<String>,
    pub when: Option<DateRange>,
    /// 合同ライブ (複数ブランドのライブ) での披露か。
    pub joint: bool,
    /// その曲の初披露か。
    pub first_time: bool,
}

impl PerformedCondition {
    pub fn is_empty(&self) -> bool {
        self.lives.is_empty()
            && self.venues.is_empty()
            && self.by.is_empty()
            && self.when.as_ref().is_none_or(DateRange::is_empty)
            && !self.joint
            && !self.first_time
    }
}

/// その人の記録 (端末の集合は [`SongSearchContext`] で受ける)。
#[derive(uniffi::Record, serde::Serialize, serde::Deserialize, Clone, Debug, PartialEq, Eq, Default)]
#[serde(rename_all = "camelCase", default)]
#[cfg_attr(feature = "web-export", derive(ts_rs::TS), ts(export, export_to = "../../web/src/lib/schema/"))]
pub struct MineCondition {
    /// `Some(true)` = 回収済みだけ、`Some(false)` = まだ回収していないものだけ。
    pub collected: Option<bool>,
    pub favorite: bool,
    pub note: bool,
    pub my_pick: bool,
    /// コミュニティタグの id (複数は全部)。
    pub tags: Vec<String>,
}

/// 付いている情報 (サーバ・端末の集合は [`SongSearchContext`] で受ける)。
#[derive(uniffi::Record, serde::Serialize, serde::Deserialize, Clone, Debug, PartialEq, Eq, Default)]
#[serde(rename_all = "camelCase", default)]
#[cfg_attr(feature = "web-export", derive(ts_rs::TS), ts(export, export_to = "../../web/src/lib/schema/"))]
pub struct HasCondition {
    pub call_guide: bool,
    pub lyric_timing: bool,
    pub parts: bool,
    pub lyrics: bool,
}

/// 既定で隠すものの扱い。
#[derive(uniffi::Record, serde::Serialize, serde::Deserialize, Clone, Debug, PartialEq, Eq)]
#[serde(rename_all = "camelCase", default)]
#[cfg_attr(feature = "web-export", derive(ts_rs::TS), ts(export, export_to = "../../web/src/lib/schema/"))]
pub struct HiddenCondition {
    /// リミックス・別バージョン (parent_song_id あり) も出すか。
    pub include_remixes: bool,
    /// ブランド未選択時に brand_id='other' (歌枠カバー等) も出すか。
    pub include_other_brand: bool,
    /// ライブ履歴にしか無い曲 (カタログの情報が無い) を隠すか。
    pub exclude_live_only: bool,
    /// KAMISABI 収録曲だけにするか。
    pub kamisabi_only: bool,
}

impl Default for HiddenCondition {
    /// 一覧を組むときの既定 (ライブ履歴だけの曲は隠す)。
    fn default() -> Self {
        Self { include_remixes: false, include_other_brand: false, exclude_live_only: true, kamisabi_only: false }
    }
}

/// 並び。`key` が空なら条件に合わせて決める ([`effective_sort`])。
#[derive(uniffi::Record, serde::Serialize, serde::Deserialize, Clone, Debug, PartialEq, Eq, Default)]
#[serde(rename_all = "camelCase", default)]
#[cfg_attr(feature = "web-export", derive(ts_rs::TS), ts(export, export_to = "../../web/src/lib/schema/"))]
pub struct SortCondition {
    /// [`SongSearchSort::key`] の値。空 = おまかせ。
    pub key: String,
    /// 省略時はその並びの既定方向。
    pub ascending: Option<bool>,
}

/// 楽曲の検索クエリ。一覧の検索欄・絞り込みシート・文から組んだ条件・Web の URL が全部これ。
///
/// 同じ欄の中の複数指定: `words` `creators` `performed` は全部 (AND)、
/// `brands` `song_types` `singers` `cd_series` `series_groups` はどれか (OR)。
/// 欄どうしは全部 (AND)。
#[derive(uniffi::Record, serde::Serialize, serde::Deserialize, Clone, Debug, PartialEq, Eq, Default)]
#[serde(rename_all = "camelCase", default)]
#[cfg_attr(feature = "web-export", derive(ts_rs::TS), ts(export, export_to = "../../web/src/lib/schema/"))]
pub struct SongSearchQuery {
    /// 曲名 (と読み) の語。
    pub words: Vec<String>,
    pub brands: Vec<String>,
    pub song_types: Vec<SongTypeFilter>,
    pub singers: Vec<SingerCondition>,
    pub creators: Vec<CreatorCondition>,
    /// CD (cd_series の値そのもの)。
    pub cd_series: Vec<String>,
    /// シリーズ (series_group の値そのもの)。
    pub series_groups: Vec<String>,
    pub released: Option<DateRange>,
    pub streaming: StreamingCondition,
    pub performed: Vec<PerformedCondition>,
    pub performed_count: Option<CountRange>,
    /// 歌詞の検索語。当たりはサーバが返す ([`SongSearchContext::lyrics_hit_ids`])。
    pub lyrics: Option<String>,
    pub mine: MineCondition,
    pub has: HasCondition,
    pub hidden: HiddenCondition,
    pub sort: SortCondition,
    /// ほかで選ばれた曲 (「ChatGPTに聞く」の答えを楽曲一覧に戻すとき)。無ければ絞らない。
    #[uniffi(default = None)]
    pub picked: Option<PickedSongs>,
    /// 曲の項目 (周年・アニメ・収録ゲームなど)。当てかたは [`crate::domain::song_facet_search`]。
    #[uniffi(default = [])]
    pub facets: Vec<SongFacetCondition>,
    /// テンポ (BPM)。途中で変わる曲は、どれか 1 つでも入れば当たる。
    #[uniffi(default = None)]
    pub bpm: Option<CountRange>,
    /// もともと歌っている人数。
    #[uniffi(default = None)]
    pub singer_count: Option<CountRange>,
}

/// ほかで選ばれた曲の集まり。札には `label` を出す。
#[derive(uniffi::Record, serde::Serialize, serde::Deserialize, Clone, Debug, PartialEq, Eq, Default)]
#[serde(rename_all = "camelCase", default)]
#[cfg_attr(feature = "web-export", derive(ts_rs::TS), ts(export, export_to = "../../web/src/lib/schema/"))]
pub struct PickedSongs {
    /// 札に出す名前 (ChatGPT がどう読み取ったかの 1 行)。
    pub label: String,
    /// 曲 id。並びは選んだ側の順 (並びをおまかせにしているときはこの順で出す)。
    pub song_ids: Vec<String>,
}

impl SongSearchQuery {
    /// JSON を読む。新しい形でも旧い形 (`SongQuery`) でもよい。
    ///
    /// 旧い形の名前の条件 (アイドル名など) は名前を引き直すので、スナップショットが要る。
    pub fn from_json(snap: &Snapshot, json: &str) -> Result<Self, String> {
        let value: serde_json::Value = serde_json::from_str(json).map_err(|e| e.to_string())?;
        if is_legacy_shape(&value) {
            let legacy: SongQuery = serde_json::from_value(value).map_err(|e| e.to_string())?;
            return Ok(Self::from_legacy(snap, &legacy));
        }
        serde_json::from_value(value).map_err(|e| e.to_string())
    }

    /// 旧い形を読み替える。
    ///
    /// - `title` → `words`、`songType` → `song_types`、`seriesGroup` → `series_groups`
    /// - `idolIds` → `singers` (持ち歌)。`idolName` は名前に当たったアイドル全員の持ち歌
    /// - `songwriter` → `creators` (役割を問わない)
    /// - `cdSeries` (部分一致だった) → 当たった CD 全部
    /// - `liveName` (部分一致だった) → 名前に当たったライブのどれかでの披露
    pub fn from_legacy(snap: &Snapshot, q: &SongQuery) -> Self {
        let mut out = Self {
            words: non_empty(&q.title).map(|t| vec![t.to_string()]).unwrap_or_default(),
            brands: q.brand_ids.clone(),
            song_types: q.song_type.as_deref().and_then(SongTypeFilter::from_key).into_iter().collect(),
            series_groups: non_empty(&q.series_group).map(|g| vec![g.to_string()]).unwrap_or_default(),
            hidden: HiddenCondition {
                include_remixes: q.include_remixes,
                include_other_brand: q.include_other_brand,
                exclude_live_only: q.exclude_live_only,
                kamisabi_only: q.kamisabi_only,
            },
            sort: SortCondition { key: q.sort.clone(), ascending: q.ascending },
            ..Self::default()
        };
        if !q.idol_ids.is_empty() {
            out.singers = q
                .idol_ids
                .iter()
                .map(|id| SingerCondition { id: id.clone(), role: SingerRole::Original })
                .collect();
        } else if let Some(name) = non_empty(&q.idol_name) {
            let needle = FoldedNeedle::new(name);
            out.singers = snap
                .idols
                .iter()
                .filter(|i| needle.matches(&i.name) || needle.matches_opt(i.name_kana.as_deref()))
                .map(|i| SingerCondition { id: i.id.clone(), role: SingerRole::Original })
                .collect();
            if out.singers.is_empty() {
                out.singers.push(SingerCondition { id: String::new(), role: SingerRole::Original });
            }
        }
        if let Some(name) = non_empty(&q.songwriter) {
            out.creators.push(CreatorCondition { name: name.to_string(), role: CreatorRole::Any });
        }
        if let Some(cd) = non_empty(&q.cd_series) {
            let needle = FoldedNeedle::new(cd);
            let mut seen = HashSet::new();
            out.cd_series = snap
                .songs
                .iter()
                .filter_map(|s| non_empty(&s.cd_series))
                .filter(|c| needle.matches(c) && seen.insert(*c))
                .map(str::to_string)
                .collect();
            if out.cd_series.is_empty() {
                out.cd_series.push(cd.to_string());
            }
        }
        if let Some(live) = non_empty(&q.live_name) {
            let needle = FoldedNeedle::new(live);
            let lives: Vec<String> =
                snap
                    .events
                    .iter()
                    .filter(|e| {
                        needle.matches(&e.name) || needle.matches_opt(snap.original_names.get(NameKind::Event, &e.id))
                    })
                    .map(|e| e.id.clone())
                    .collect();
            out.performed.push(PerformedCondition {
                // 1 件も当たらなければ、当たらない id を置いて 0 件にする (条件が消えて全件に戻らないように)。
                lives: if lives.is_empty() { vec![String::new()] } else { lives },
                ..PerformedCondition::default()
            });
        }
        out
    }

    /// 2 つのクエリを合わせる (絞り込みシートの条件 + 検索欄の文から組んだ条件)。
    ///
    /// 並べるものは足し、どれか 1 つのもの (`released` など) は `add` が指定していれば `add`。
    /// `hidden` は `base` のまま (検索欄の文では変えない)。
    pub fn merged(&self, add: &SongSearchQuery) -> SongSearchQuery {
        fn extend<T: Clone + PartialEq>(base: &[T], add: &[T]) -> Vec<T> {
            let mut out = base.to_vec();
            for v in add {
                if !out.contains(v) {
                    out.push(v.clone());
                }
            }
            out
        }
        SongSearchQuery {
            words: extend(&self.words, &add.words),
            brands: extend(&self.brands, &add.brands),
            song_types: extend(&self.song_types, &add.song_types),
            singers: extend(&self.singers, &add.singers),
            creators: extend(&self.creators, &add.creators),
            cd_series: extend(&self.cd_series, &add.cd_series),
            series_groups: extend(&self.series_groups, &add.series_groups),
            released: add.released.clone().or_else(|| self.released.clone()),
            streaming: StreamingCondition {
                state: if add.streaming.state != StreamingState::Any { add.streaming.state } else { self.streaming.state },
                services: extend(&self.streaming.services, &add.streaming.services),
            },
            performed: extend(&self.performed, &add.performed),
            performed_count: add.performed_count.clone().or_else(|| self.performed_count.clone()),
            lyrics: add.lyrics.clone().or_else(|| self.lyrics.clone()),
            mine: MineCondition {
                collected: add.mine.collected.or(self.mine.collected),
                favorite: self.mine.favorite || add.mine.favorite,
                note: self.mine.note || add.mine.note,
                my_pick: self.mine.my_pick || add.mine.my_pick,
                tags: extend(&self.mine.tags, &add.mine.tags),
            },
            has: HasCondition {
                call_guide: self.has.call_guide || add.has.call_guide,
                lyric_timing: self.has.lyric_timing || add.has.lyric_timing,
                parts: self.has.parts || add.has.parts,
                lyrics: self.has.lyrics || add.has.lyrics,
            },
            hidden: self.hidden.clone(),
            sort: if add.sort.key.is_empty() { self.sort.clone() } else { add.sort.clone() },
            picked: add.picked.clone().or_else(|| self.picked.clone()),
            facets: extend(&self.facets, &add.facets),
            bpm: add.bpm.clone().or_else(|| self.bpm.clone()),
            singer_count: add.singer_count.clone().or_else(|| self.singer_count.clone()),
        }
    }

    /// 端末の記録 (マーク・タグ) を見る条件があるか。あるなら一覧を開くたびに読み直す。
    pub fn uses_user_marks(&self) -> bool {
        self.mine.collected.is_some()
            || self.mine.favorite
            || self.mine.note
            || self.mine.my_pick
            || !self.mine.tags.is_empty()
            || matches!(SongSearchSort::from_key(&self.sort.key), Some(s) if s.requires_user_marks())
    }
}

/// 旧い形の JSON か。旧い形にしか無い鍵が 1 つでもあれば旧い形とみなす。
fn is_legacy_shape(value: &serde_json::Value) -> bool {
    const LEGACY_KEYS: [&str; 13] = [
        "brandIds", "title", "idolName", "idolIds", "songwriter", "cdSeries", "seriesGroup",
        "liveName", "songType", "includeRemixes", "includeOtherBrand", "excludeLiveOnly", "kamisabiOnly",
    ];
    let Some(obj) = value.as_object() else { return false };
    // `cdSeries` は新しい形にもある (配列)。旧い形では文字列。
    if let Some(v) = obj.get("cdSeries") {
        return v.is_string() || v.is_null() && obj.keys().any(|k| LEGACY_KEYS.contains(&k.as_str()) && k != "cdSeries");
    }
    // `sort` は旧い形では文字列、新しい形ではオブジェクト。
    if obj.get("sort").is_some_and(serde_json::Value::is_string) {
        return true;
    }
    obj.keys().any(|k| LEGACY_KEYS.contains(&k.as_str()) && k != "cdSeries")
}

// ---------------------------------------------------------------------------
// 端末の集合
// ---------------------------------------------------------------------------

/// クエリの評価に要る、端末・サーバの集合。どれも呼び出し側が解決して渡す。
///
/// `Option` の集合は **`None` = その条件で絞らない**。取得に失敗したときは `None` を渡すこと
/// (空の `Vec` は「該当 0 件」)。オフラインで理由の分からない空一覧を出さないための区別
/// (`SongListFilterCriteria` と同じ規約)。
#[derive(uniffi::Record, Clone, Debug, Default)]
pub struct SongSearchContext {
    /// 回収済み (現地で聴いた) song_id。
    pub collected_ids: Vec<String>,
    pub favorite_ids: Vec<String>,
    pub note_ids: Vec<String>,
    /// 担当アイドルが歌唱に関わる song_id。
    pub my_pick_song_ids: Vec<String>,
    /// タグ絞り込みの song_id (選んだタグ全部の積)。
    pub tag_song_ids: Option<Vec<String>>,
    /// song_id → そのタグの票数 (タグを 1 つだけ選んだとき)。
    pub tag_vote_counts: HashMap<String, i64>,
    pub call_guide_song_ids: Option<Vec<String>>,
    pub lyric_timing_song_ids: Option<Vec<String>>,
    pub part_song_ids: Option<Vec<String>>,
    /// 歌詞が公開されている曲。
    pub lyrics_song_ids: Option<Vec<String>>,
    /// 歌詞の検索語 (`SongSearchQuery::lyrics`) に当たった曲。
    pub lyrics_hit_ids: Option<Vec<String>>,
    /// 回収数・回収率の並びに使う、参加した公演・ライブ。
    pub attended_show_ids: Vec<String>,
    pub attended_event_ids: Vec<String>,
    /// 雰囲気・ジャンル・季節や題材の条件に要るタグ (`song_topics::needed_tag_ids`) が付いた曲と人数。
    /// 何人からを当たりにするかはコアが決めるので、付いた曲は全部渡す。
    #[uniffi(default = None)]
    pub tag_votes: Option<Vec<SongTagVotes>>,
}

// ---------------------------------------------------------------------------
// 並び
// ---------------------------------------------------------------------------

/// 並びの軸。`SongListSort` に初披露を足したもの。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq)]
pub enum SongSearchSort {
    TitleKana,
    ReleaseDate,
    PerformanceCount,
    CollectedCount,
    CollectedRate,
    /// 初披露の日。初披露の条件があれば、その条件に合った初披露の日。
    FirstPerformance,
}

impl SongSearchSort {
    pub const ALL: [SongSearchSort; 6] = [
        Self::ReleaseDate,
        Self::TitleKana,
        Self::PerformanceCount,
        Self::FirstPerformance,
        Self::CollectedCount,
        Self::CollectedRate,
    ];

    pub fn key(self) -> &'static str {
        match self {
            Self::FirstPerformance => "first_performance",
            other => other.list_sort().expect("初披露以外は SongListSort にある").key(),
        }
    }

    pub fn label(self) -> &'static str {
        match self {
            Self::ReleaseDate => tr("リリース順"),
            Self::FirstPerformance => tr("初披露の新しい順"),
            other => other.list_sort().expect("初披露以外は SongListSort にある").label(),
        }
    }

    pub fn default_ascending(self) -> bool {
        matches!(self, Self::TitleKana)
    }

    pub fn requires_user_marks(self) -> bool {
        matches!(self, Self::CollectedCount | Self::CollectedRate)
    }

    pub fn from_key(key: &str) -> Option<Self> {
        Self::ALL.into_iter().find(|s| s.key() == key)
    }

    fn list_sort(self) -> Option<SongListSort> {
        Some(match self {
            Self::TitleKana => SongListSort::TitleKana,
            Self::ReleaseDate => SongListSort::ReleaseDate,
            Self::PerformanceCount => SongListSort::PerformanceCount,
            Self::CollectedCount => SongListSort::CollectedCount,
            Self::CollectedRate => SongListSort::CollectedRate,
            Self::FirstPerformance => return None,
        })
    }
}

/// 実際に使う並び。おまかせ (`key` が空・知らない鍵) のときは条件に合わせる:
/// 初披露を訊いていれば初披露の新しい順、披露を訊いていれば披露回数順、ほかはリリース順。
pub fn effective_sort(q: &SongSearchQuery) -> (SongSearchSort, bool) {
    let sort = SongSearchSort::from_key(&q.sort.key).unwrap_or_else(|| {
        if q.performed.iter().any(|p| p.first_time) {
            SongSearchSort::FirstPerformance
        } else if q.performed.iter().any(|p| !p.is_empty()) {
            SongSearchSort::PerformanceCount
        } else {
            SongSearchSort::ReleaseDate
        }
    });
    (sort, q.sort.ascending.unwrap_or(sort.default_ascending()))
}

// ---------------------------------------------------------------------------
// 評価
// ---------------------------------------------------------------------------

/// 評価の答え 1 行ぶん。
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct SongSearchHit {
    pub song: u32,
    /// 行に添える一言 (`3 回` / `初披露 2025.03.30 HOTCHPOTCH FESTIV@L!! 2`)。
    pub note: Option<String>,
    /// 一言が回数のときの回数 (行の末尾に数字で出す画面のため)。
    pub count: Option<u32>,
    /// 語の一部だけが当たった「近い曲」(語が全部当たる曲が 1 曲も無いときだけ、下に出す)。
    pub near: bool,
}

/// 披露の条件を、スナップショットの添字に引き直したもの。
struct PerformedProbe {
    events: Option<HashSet<u32>>,
    shows: Option<HashSet<u32>>,
    by: Vec<u32>,
    when: Option<DateRange>,
    joint: bool,
    first_time: bool,
}

impl PerformedProbe {
    fn new(snap: &Snapshot, c: &PerformedCondition) -> Self {
        let events = (!c.lives.is_empty()).then(|| {
            c.lives.iter().filter_map(|id| snap.event_index_by_id.get(id).copied()).collect()
        });
        let shows = (!c.venues.is_empty())
            .then(|| c.venues.iter().flat_map(|v| show_indexes_at_venue(snap, v)).collect());
        // 知らない id は「誰も満たさない」に倒す (条件が黙って消えて全件に戻らないように)。
        let by = c.by.iter().map(|id| snap.idol_index_by_id.get(id).copied().unwrap_or(u32::MAX)).collect();
        Self {
            events,
            shows,
            by,
            when: c.when.clone().filter(|w| !w.is_empty()),
            joint: c.joint,
            first_time: c.first_time,
        }
    }

    /// セトリの 1 行がこの条件を全部満たすか。
    fn accepts(&self, snap: &Snapshot, item: u32) -> bool {
        let row = &snap.setlist_items[item as usize];
        let show = &snap.shows[row.show as usize];
        if self.first_time && snap.ordinal_by_item[item as usize] != 1 {
            return false;
        }
        if self.events.as_ref().is_some_and(|e| !e.contains(&show.event)) {
            return false;
        }
        if self.shows.as_ref().is_some_and(|s| !s.contains(&row.show)) {
            return false;
        }
        if self.when.as_ref().is_some_and(|w| !w.contains(&show.date)) {
            return false;
        }
        if self.joint && split_csv(snap.events[show.event as usize].joint_brand_ids.as_deref()).next().is_none() {
            return false;
        }
        let performers = &snap.performers_by_item[item as usize];
        self.by.iter().all(|i| performers.contains(i))
    }

    /// 見る披露。**数える公演 (上映会・配信だけのライブを除く) だけ**。
    /// 「歌った」「披露」は観客の前で歌ったことを言うので、披露回数と同じ世界で数える。
    /// ただしライブを名前で指したとき (`lives`) は、配信だけのライブでも引き当てたいので全部見る。
    fn items<'a>(&self, snap: &'a Snapshot, song: usize) -> &'a [u32] {
        if self.events.is_some() {
            &snap.all_setlist_items_by_song[song]
        } else {
            &snap.setlist_items_by_song[song]
        }
    }
}

/// クエリ 1 つから、当たった曲を並び順どおりに返す。
pub fn song_search(snap: &Snapshot, q: &SongSearchQuery, ctx: &SongSearchContext) -> Vec<SongSearchHit> {
    let set = |v: &[String]| -> HashSet<String> { v.iter().cloned().collect() };
    let opt_set = |v: &Option<Vec<String>>| -> Option<HashSet<String>> { v.as_ref().map(|v| set(v)) };

    let brands: HashSet<&str> = q.brands.iter().map(String::as_str).collect();
    let types: HashSet<&str> = q.song_types.iter().map(|t| t.key()).collect();
    let words: Vec<FoldedNeedle> =
        q.words.iter().filter(|w| !w.trim().is_empty()).map(|w| FoldedNeedle::new(w)).collect();
    let creators: Vec<(FoldedNeedle, CreatorRole, Vec<FoldedNeedle>)> = q
        .creators
        .iter()
        .map(|c| {
            let needle = FoldedNeedle::new(&c.name);
            // クレジット欄は自由文字列で読みが書かれていない。読み・別表記で当たった作家の
            // 表記に置き換えてもう一度欄を見る (`filter_song_indexes` と同じ 2 段構え)。
            let spelled: Vec<FoldedNeedle> = snap
                .creator_spellings
                .iter()
                .enumerate()
                .filter(|(_, sp)| sp.iter().any(|s| needle.matches(s)))
                .map(|(i, _)| FoldedNeedle::new(&snap.creators[i].name))
                .collect();
            (needle, c.role, spelled)
        })
        .collect();
    let cd_series: HashSet<&str> = q.cd_series.iter().map(String::as_str).collect();
    let series_groups: HashSet<&str> = q.series_groups.iter().map(String::as_str).collect();
    let performed: Vec<PerformedProbe> =
        q.performed.iter().filter(|p| !p.is_empty()).map(|p| PerformedProbe::new(snap, p)).collect();
    let singer_idols: Vec<(Option<u32>, Option<&str>, SingerRole)> = q
        .singers
        .iter()
        .map(|s| {
            let idol = snap.idol_index_by_id.get(&s.id).copied();
            let unit = (idol.is_none() && snap.unit_index_by_id.contains_key(&s.id)).then_some(s.id.as_str());
            (idol, unit, s.role)
        })
        .collect();

    let collected = set(&ctx.collected_ids);
    let favorites = set(&ctx.favorite_ids);
    let notes = set(&ctx.note_ids);
    let my_picks = set(&ctx.my_pick_song_ids);
    let tags = if q.mine.tags.is_empty() { None } else { opt_set(&ctx.tag_song_ids) };
    let call_guide = if q.has.call_guide { opt_set(&ctx.call_guide_song_ids) } else { None };
    let lyric_timing = if q.has.lyric_timing { opt_set(&ctx.lyric_timing_song_ids) } else { None };
    let parts = if q.has.parts { opt_set(&ctx.part_song_ids) } else { None };
    let has_lyrics = if q.has.lyrics { opt_set(&ctx.lyrics_song_ids) } else { None };
    let lyrics_hits =
        if q.lyrics.as_deref().is_some_and(|l| !l.trim().is_empty()) { opt_set(&ctx.lyrics_hit_ids) } else { None };

    let family_counts = family_performance_counts(snap);
    // 曲ごとの「条件に合った披露」(行の一言と並びに使う)。
    let mut matched: HashMap<u32, Vec<u32>> = HashMap::new();

    // 語は曲名から探し、曲名に無ければ曲の説明文 (ブランド・シリーズ・CD・ユニット・歌った人・
    // 初出のメモ) から探す。語ごとに (曲名で全部当たったか, 曲名か説明文で当たった語の数)。
    let profile = if words.is_empty() { &[][..] } else { song_profile::profile_search(snap) };
    let mut word_hits: HashMap<u32, (bool, usize)> = HashMap::new();

    let facets = FacetProbe::new(&q.facets);
    let tagged = TaggedSongs::new(ctx.tag_votes.as_deref());
    let topics = facets.topics(snap, tagged.as_ref());
    // 「夏」「青春」だけを打ったときの、曲名の語が値の言い方でもあるもの。
    let topic_words: Vec<Option<TopicProbe>> = q
        .words
        .iter()
        .filter(|w| !w.trim().is_empty())
        .map(|w| {
            let (facet, value) = song_topics::topic_of_word(w)?;
            Some(TopicProbe::new(snap, &SongFacetCondition::new(facet, value), tagged.as_ref()))
        })
        .collect();

    let picked: Option<HashMap<&str, usize>> =
        q.picked.as_ref().map(|p| p.song_ids.iter().enumerate().map(|(n, id)| (id.as_str(), n)).collect());

    let mut hits: Vec<u32> = Vec::new();
    for (i, s) in snap.songs.iter().enumerate() {
        let id = s.id.as_str();
        if q.hidden.kamisabi_only && !s.has_kamisabi_card {
            continue;
        }
        if picked.as_ref().is_some_and(|p| !p.contains_key(s.id.as_str())) {
            continue;
        }
        // 曲名で探しているときは別バージョンも出す。名前で探した人は
        // 「GO MY WAY!! (REM@STER-A)」も同じ曲として探している (一覧を眺めるときだけ隠す)。
        // 項目で探しているときも、その版だけの項目 (「M@STER VERSION がアニメで流れた」) があれば出す。
        if !q.hidden.include_remixes && words.is_empty() && facets.is_empty() && is_hidden_variant(s) {
            continue;
        }
        if !facets.accepts(snap, i as u32)
            || topics.iter().any(|t| t.is_known() && !t.matches(snap, i as u32, tagged.as_ref()))
        {
            continue;
        }
        if q.bpm.as_ref().is_some_and(|r| !tempo_overlaps(s.bpm.as_deref(), r.min, r.max)) {
            continue;
        }
        if let Some(range) = &q.singer_count {
            let n = singer_count(snap, i as u32);
            if n == 0 || range.min.is_some_and(|m| n < m) || range.max.is_some_and(|m| n > m) {
                continue;
            }
        }
        if !brands.is_empty() {
            if !s.belongs_to_any_brand(&brands) {
                continue;
            }
        } else if !q.hidden.include_other_brand && facets.is_empty() && s.brand_id.as_deref() == Some("other") {
            // 項目で当たったカバーは出す (「松田聖子のカバー」「デレステの曲」)。
            continue;
        }
        // 項目で当たった曲は、カタログの情報が無くても出す (ライブで歌われたカバーの「原曲の歌手」など)。
        if q.hidden.exclude_live_only && facets.is_empty() {
            let has_meta = [&s.apple_music_id, &s.release_date, &s.cd_title, &s.cd_series, &s.composer, &s.lyricist, &s.arranger]
                .iter()
                .any(|v| non_empty(v).is_some());
            if !has_meta && snap.artists_by_song[i].is_empty() {
                continue;
            }
        }
        if !types.is_empty() && !s.song_type.as_deref().is_some_and(|t| types.contains(t)) {
            continue;
        }
        if !words.is_empty() {
            // 役目の名前 (「校歌」) は曲名と同じに扱う。曲名に「校歌」と付く別の曲があっても隠れない。
            let roles: Vec<FoldedNeedle> = role_names(snap, i as u32).map(FoldedNeedle::new).collect();
            let in_title = |(w, topic): (&FoldedNeedle, &Option<TopicProbe>)| {
                snap.song_search[i].matches(w.as_bytes())
                    || roles.iter().any(|r| r.as_bytes() == w.as_bytes())
                    || topic.as_ref().is_some_and(|t| t.matches(snap, i as u32, tagged.as_ref()))
            };
            let pairs = || words.iter().zip(&topic_words);
            let n = pairs().filter(|p| in_title(*p) || profile[i].matches(p.0.as_bytes())).count();
            if n == 0 {
                continue;
            }
            word_hits.insert(i as u32, (pairs().all(in_title), n));
        }
        if !singer_idols.is_empty() {
            let ok = singer_idols.iter().any(|(idol, unit, role)| {
                if let Some(idol) = idol {
                    snap.artists_by_song[i]
                        .iter()
                        .any(|l| l.idol == *idol && (*role == SingerRole::Any || l.role == "original"))
                } else if let Some(unit) = unit {
                    s.unit_id.as_deref() == Some(*unit)
                } else {
                    false
                }
            });
            if !ok {
                continue;
            }
        }
        if !creators.iter().all(|(needle, role, spelled)| {
            let fields: Vec<Option<&str>> = match role {
                CreatorRole::Lyricist => vec![s.lyricist.as_deref()],
                CreatorRole::Composer => vec![s.composer.as_deref()],
                CreatorRole::Arranger => vec![s.arranger.as_deref()],
                CreatorRole::Any => vec![s.lyricist.as_deref(), s.composer.as_deref(), s.arranger.as_deref()],
            };
            fields.iter().any(|f| needle.matches_opt(*f) || spelled.iter().any(|n| n.matches_opt(*f)))
        }) {
            continue;
        }
        if !cd_series.is_empty() && !s.cd_series.as_deref().is_some_and(|c| cd_series.contains(c)) {
            continue;
        }
        if !series_groups.is_empty() && !s.series_group.as_deref().is_some_and(|g| series_groups.contains(g)) {
            continue;
        }
        if let Some(range) = &q.released {
            if !range.is_empty() && !s.release_date.as_deref().is_some_and(|d| range.contains(d)) {
                continue;
            }
        }
        if let Some(range) = &q.performed_count {
            let n = family_counts[i];
            if range.min.is_some_and(|m| n < m) || range.max.is_some_and(|m| n > m) {
                continue;
            }
        }
        if !performed.is_empty() {
            let mut all: Vec<u32> = Vec::new();
            let mut ok = true;
            for probe in &performed {
                let found: Vec<u32> =
                    probe.items(snap, i).iter().copied().filter(|&t| probe.accepts(snap, t)).collect();
                if found.is_empty() {
                    ok = false;
                    break;
                }
                all.extend(found);
            }
            if !ok {
                continue;
            }
            all.sort_unstable();
            all.dedup();
            matched.insert(i as u32, all);
        }
        if lyrics_hits.as_ref().is_some_and(|h| !h.contains(id)) {
            continue;
        }
        match q.mine.collected {
            Some(true) if !collected.contains(id) => continue,
            Some(false) if collected.contains(id) => continue,
            _ => {}
        }
        if (q.mine.favorite && !favorites.contains(id))
            || (q.mine.note && !notes.contains(id))
            || (q.mine.my_pick && !my_picks.contains(id))
        {
            continue;
        }
        if [&tags, &call_guide, &lyric_timing, &parts, &has_lyrics].iter().any(|s| s.as_ref().is_some_and(|s| !s.contains(id))) {
            continue;
        }
        hits.push(i as u32);
    }

    // 曲名で全部当たる曲があればそれだけ。無ければ説明文も入れて全部当たる曲。それも無ければ
    // 一部だけ当たる曲を「近い曲」として、当たった語の多い順に出す。
    let mut near = false;
    if !words.is_empty() {
        let title: Vec<u32> = hits.iter().copied().filter(|i| word_hits[i].0).collect();
        let full: Vec<u32> = hits.iter().copied().filter(|i| word_hits[i].1 == words.len()).collect();
        if !title.is_empty() {
            hits = title;
        } else if !full.is_empty() {
            hits = full;
        } else {
            near = true;
        }
    }

    let (sort, asc) = effective_sort(q);
    let first_dates = |song: u32| -> Option<String> {
        // 条件に合った初披露があればその日、無ければその曲の初披露の日。
        let items: Vec<u32> = match matched.get(&song) {
            Some(m) if q.performed.iter().any(|p| p.first_time) => m.clone(),
            _ => snap.setlist_items_by_song[song as usize]
                .iter()
                .copied()
                .filter(|&t| snap.ordinal_by_item[t as usize] == 1)
                .collect(),
        };
        items.iter().map(|&t| snap.shows[snap.setlist_items[t as usize].show as usize].date.clone()).min()
    };
    let count_of = |song: u32| -> u32 {
        match matched.get(&song) {
            Some(m) => distinct_shows(snap, m),
            None => family_counts[song as usize],
        }
    };

    let kana = |l: u32, r: u32| {
        let (a, b) = (&snap.songs[l as usize], &snap.songs[r as usize]);
        a.title_kana.cmp(&b.title_kana).then_with(|| a.title.cmp(&b.title)).then(l.cmp(&r))
    };
    let dir = |o: Ordering| if asc { o } else { o.reverse() };
    let rank_by_votes = q.mine.tags.len() == 1 && q.sort.key.is_empty() && !ctx.tag_vote_counts.is_empty();
    if rank_by_votes {
        let votes = |i: u32| ctx.tag_vote_counts.get(&snap.songs[i as usize].id).copied().unwrap_or(0);
        hits.sort_by(|&l, &r| votes(r).cmp(&votes(l)).then_with(|| kana(l, r)));
    } else {
        match sort {
            SongSearchSort::TitleKana => hits.sort_by(|&l, &r| {
                let (a, b) = (&snap.songs[l as usize], &snap.songs[r as usize]);
                dir(a.title_kana.cmp(&b.title_kana).then_with(|| a.title.cmp(&b.title))).then(l.cmp(&r))
            }),
            SongSearchSort::ReleaseDate => hits.sort_by(|&l, &r| {
                let (a, b) = (&snap.songs[l as usize], &snap.songs[r as usize]);
                dir(a.release_date.cmp(&b.release_date)).then_with(|| a.title_kana.cmp(&b.title_kana)).then(l.cmp(&r))
            }),
            SongSearchSort::PerformanceCount => {
                let counts: HashMap<u32, u32> = hits.iter().map(|&i| (i, count_of(i))).collect();
                hits.sort_by(|&l, &r| dir(counts[&l].cmp(&counts[&r])).then_with(|| kana(l, r)));
            }
            SongSearchSort::FirstPerformance => {
                let dates: HashMap<u32, Option<String>> = hits.iter().map(|&i| (i, first_dates(i))).collect();
                // 初披露の無い曲は向きによらず最後。
                hits.sort_by(|&l, &r| match (&dates[&l], &dates[&r]) {
                    (Some(a), Some(b)) => dir(a.cmp(b)).then_with(|| kana(l, r)),
                    (Some(_), None) => Ordering::Less,
                    (None, Some(_)) => Ordering::Greater,
                    (None, None) => kana(l, r),
                });
            }
            SongSearchSort::CollectedCount | SongSearchSort::CollectedRate => {
                let attended = collected_counts_by_song(snap, &ctx.attended_show_ids, &ctx.attended_event_ids, false);
                if sort == SongSearchSort::CollectedCount {
                    hits.sort_by(|&l, &r| dir(attended[l as usize].cmp(&attended[r as usize])).then_with(|| kana(l, r)));
                } else {
                    let rate = |i: u32| {
                        let total = family_counts[i as usize];
                        if total > 0 { f64::from(attended[i as usize]) / f64::from(total) } else { 0.0 }
                    };
                    hits.sort_by(|&l, &r| {
                        let o = rate(l).partial_cmp(&rate(r)).expect("回収率は有限値のみ");
                        dir(o.then_with(|| attended[l as usize].cmp(&attended[r as usize]))).then_with(|| kana(l, r))
                    });
                }
            }
        }
    }

    if let Some(p) = picked.as_ref().filter(|_| q.sort.key.is_empty()) {
        // 選んだ側の順のまま (ChatGPT が「当てはまりの強い順」に並べている)。
        hits.sort_by_key(|&i| p[snap.songs[i as usize].id.as_str()]);
    }
    if near {
        // 並びは保ったまま、当たった語の多い順に (安定な並べ替え)。
        hits.sort_by_key(|i| std::cmp::Reverse(word_hits[i].1));
    }

    let first_time_asked = q.performed.iter().any(|p| p.first_time);
    hits.into_iter()
        .map(|song| {
            let (note, count) = if first_time_asked {
                (matched.get(&song).and_then(|m| first_time_note(snap, m)), None)
            } else if matched.contains_key(&song) || sort == SongSearchSort::PerformanceCount {
                let n = count_of(song);
                (Some(trf("{n} 回", &[("n", &n)])), Some(n))
            } else {
                (None, None)
            };
            SongSearchHit { song, note, count, near }
        })
        .collect()
}

/// 披露の行の中の、異なる公演の数 (同じ公演で 2 回歌っても 1 回)。
fn distinct_shows(snap: &Snapshot, items: &[u32]) -> u32 {
    items.iter().map(|&t| snap.setlist_items[t as usize].show).collect::<HashSet<_>>().len() as u32
}

/// `初披露 2025.03.30 HOTCHPOTCH FESTIV@L!! 2`。いちばん古い 1 回を出す。
fn first_time_note(snap: &Snapshot, items: &[u32]) -> Option<String> {
    let show = items
        .iter()
        .map(|&t| &snap.shows[snap.setlist_items[t as usize].show as usize])
        .min_by(|a, b| a.date.cmp(&b.date).then(a.sort_order.cmp(&b.sort_order)))?;
    let event = &snap.events[show.event as usize];
    Some(trf(
        "初披露 {date} {event}",
        &[("date", &display_date(&show.date)), ("event", &event_short_name(&event.name))],
    ))
}

/// `2025-03-30` → `2025.03.30`。
pub(crate) fn display_date(date: &str) -> String {
    date.replace('-', ".")
}

// ---------------------------------------------------------------------------
// 札 (検索欄の下に並べる、条件 1 つぶんの表示)
// ---------------------------------------------------------------------------

/// 札 1 枚。`key` で外す ([`remove_chip`])。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct SearchChip {
    /// 外すときに渡す鍵。
    pub key: String,
    /// 種類の小さな字 (`歌唱` `会場` `年`)。空なら出さない (`初披露`)。
    pub kind: String,
    pub name: String,
    /// 名前の後ろに添える小さな字 (`見つからない`)。
    pub detail: Option<String>,
    /// 検索欄の文から拾ったものか (外すと文の中のその語を拾わなくなる)。
    pub from_text: bool,
}

impl SearchChip {
    /// `kind` は日本語で渡す (ここで表示言語にする)。`name` は呼び出し側が表示言語にしておく。
    pub(crate) fn new(key: impl Into<String>, kind: &'static str, name: impl Into<String>) -> Self {
        Self { key: key.into(), kind: tr(kind).to_string(), name: name.into(), detail: None, from_text: false }
    }
}

/// アイドル・ユニットの表示名。知らない id は id のまま。
pub(crate) fn singer_name(snap: &Snapshot, id: &str) -> String {
    if let Some(i) = snap.idol(id) {
        return i.name.clone();
    }
    if let Some(u) = snap.unit(id) {
        return u.name.clone();
    }
    id.to_string()
}

fn event_name(snap: &Snapshot, id: &str) -> String {
    snap.event(id).map_or_else(|| id.to_string(), |e| event_short_name(&e.name).to_string())
}

/// クエリを札にする。並びは検索欄の下に並べる順 (誰が → どこで → いつ → どんな曲)。
///
/// ブランド・並び・隠すものの扱いは札にしない (それぞれ専用の操作が画面にある)。
pub fn query_chips(snap: &Snapshot, q: &SongSearchQuery) -> Vec<SearchChip> {
    let mut out = Vec::new();
    if let Some(p) = &q.picked {
        out.push(SearchChip::new("picked", "ChatGPT", p.label.clone()));
    }
    for s in &q.singers {
        out.push(SearchChip::new(format!("singer:{}", s.id), "歌唱", singer_name(snap, &s.id)));
    }
    for (n, p) in q.performed.iter().enumerate() {
        for id in &p.by {
            out.push(SearchChip::new(format!("performed:{n}:by:{id}"), "歌唱", singer_name(snap, id)));
        }
        for v in &p.venues {
            out.push(SearchChip::new(format!("performed:{n}:venue:{v}"), "会場", v.clone()));
        }
        for id in &p.lives {
            out.push(SearchChip::new(format!("performed:{n}:live:{id}"), "ライブ", event_name(snap, id)));
        }
        if let Some(w) = p.when.as_ref().filter(|w| !w.is_empty()) {
            out.push(SearchChip::new(format!("performed:{n}:when"), "年", w.label()));
        }
        if p.joint {
            out.push(SearchChip::new(format!("performed:{n}:joint"), "ライブ", tr("合同")));
        }
        if p.first_time {
            out.push(SearchChip::new(format!("performed:{n}:first_time"), "", tr("初披露")));
        }
    }
    for c in &q.creators {
        out.push(SearchChip::new(format!("creator:{}:{}", creator_role_key(c.role), c.name), c.role.label(), display_name(NameKind::Creator, &c.name)));
    }
    for cd in &q.cd_series {
        out.push(SearchChip::new(format!("cd:{cd}"), "CD", crate::domain::cd_series_picker::cd_display_name(cd)));
    }
    for g in &q.series_groups {
        out.push(SearchChip::new(format!("series:{g}"), "シリーズ", g.clone()));
    }
    if let Some(r) = q.released.as_ref().filter(|r| !r.is_empty()) {
        out.push(SearchChip::new("released", "リリース", r.label()));
    }
    for t in &q.song_types {
        out.push(SearchChip::new(format!("type:{}", t.key()), "曲タイプ", t.label()));
    }
    for c in &q.facets {
        let (kind, name) = facet_chip(c);
        out.push(SearchChip::new(format!("facet:{}:{}", c.facet, c.value), kind, name));
    }
    if let Some(r) = &q.singer_count {
        out.push(SearchChip::new("singer_count", "歌唱人数", range_label(r, RangeUnit::People)));
    }
    if let Some(r) = &q.bpm {
        out.push(SearchChip::new("bpm", "BPM", range_label(r, RangeUnit::Plain)));
    }
    if q.streaming.state != StreamingState::Any {
        out.push(SearchChip::new("streaming", "サブスク", q.streaming.state.label()));
    }
    for s in &q.streaming.services {
        out.push(SearchChip::new(format!("service:{}", s.key()), "サービス", s.label()));
    }
    if let Some(r) = &q.performed_count {
        let label = match (r.min, r.max) {
            (Some(0), Some(0)) => tr("なし").to_string(),
            (Some(a), Some(b)) if a == b => trf("{n} 回", &[("n", &a)]),
            (Some(a), Some(b)) => trf("{min}〜{max} 回", &[("min", &a), ("max", &b)]),
            (Some(a), None) => trf("{n} 回以上", &[("n", &a)]),
            (None, Some(b)) => trf("{n} 回以下", &[("n", &b)]),
            (None, None) => String::new(),
        };
        if !label.is_empty() {
            out.push(SearchChip::new("performed_count", "披露", label));
        }
    }
    if let Some(l) = q.lyrics.as_deref().filter(|l| !l.trim().is_empty()) {
        out.push(SearchChip::new("lyrics", "歌詞", l));
    }
    match q.mine.collected {
        Some(true) => out.push(SearchChip::new("mine:collected", "マイマーク", tr("回収済み"))),
        Some(false) => out.push(SearchChip::new("mine:collected", "マイマーク", tr("未回収"))),
        None => {}
    }
    if q.mine.favorite {
        out.push(SearchChip::new("mine:favorite", "マイマーク", tr("お気に入り")));
    }
    if q.mine.note {
        out.push(SearchChip::new("mine:note", "マイマーク", tr("メモあり")));
    }
    if q.mine.my_pick {
        out.push(SearchChip::new("mine:my_pick", "マイマーク", tr("担当")));
    }
    for t in &q.mine.tags {
        out.push(SearchChip::new(format!("tag:{t}"), "タグ", t.clone()));
    }
    for (key, on, label) in [
        ("has:call_guide", q.has.call_guide, tr("コールガイド")),
        ("has:lyric_timing", q.has.lyric_timing, tr("歌詞タイミング")),
        ("has:parts", q.has.parts, tr("パート分け")),
        ("has:lyrics", q.has.lyrics, tr("歌詞")),
    ] {
        if on {
            out.push(SearchChip::new(key, "あり", label));
        }
    }
    if q.hidden.kamisabi_only {
        out.push(SearchChip::new("kamisabi", "", tr("KAMISABI 収録")));
    }
    out
}

fn creator_role_key(role: CreatorRole) -> &'static str {
    match role {
        CreatorRole::Lyricist => "lyricist",
        CreatorRole::Composer => "composer",
        CreatorRole::Arranger => "arranger",
        CreatorRole::Any => "any",
    }
}

/// 札の鍵で条件を外す。知らない鍵なら何もしない。
pub fn remove_chip(q: &SongSearchQuery, key: &str) -> SongSearchQuery {
    let mut q = q.clone();
    let rest = |p: &str| key.strip_prefix(p).map(str::to_string);
    if key == "picked" {
        q.picked = None;
    } else if let Some(id) = rest("singer:") {
        q.singers.retain(|s| s.id != id);
    } else if let Some(tail) = rest("performed:") {
        let mut parts = tail.splitn(3, ':');
        let n: usize = parts.next().and_then(|n| n.parse().ok()).unwrap_or(usize::MAX);
        let field = parts.next().unwrap_or("");
        let value = parts.next().unwrap_or("");
        if let Some(p) = q.performed.get_mut(n) {
            match field {
                "by" => p.by.retain(|v| v != value),
                "venue" => p.venues.retain(|v| v != value),
                "live" => p.lives.retain(|v| v != value),
                "when" => p.when = None,
                "joint" => p.joint = false,
                "first_time" => p.first_time = false,
                _ => {}
            }
            if p.is_empty() {
                q.performed.remove(n);
            }
        }
    } else if let Some(tail) = rest("creator:") {
        let (role, name) = tail.split_once(':').unwrap_or(("", ""));
        q.creators.retain(|c| !(creator_role_key(c.role) == role && c.name == name));
    } else if let Some(cd) = rest("cd:") {
        q.cd_series.retain(|c| *c != cd);
    } else if let Some(g) = rest("series:") {
        q.series_groups.retain(|c| *c != g);
    } else if let Some(t) = rest("type:") {
        q.song_types.retain(|c| c.key() != t);
    } else if let Some(tail) = rest("facet:") {
        let (facet, value) = tail.split_once(':').unwrap_or((tail.as_str(), ""));
        q.facets.retain(|c| !(c.facet == facet && c.value == value));
    } else if let Some(s) = rest("service:") {
        q.streaming.services.retain(|c| c.key() != s);
    } else if let Some(t) = rest("tag:") {
        q.mine.tags.retain(|c| *c != t);
    } else {
        match key {
            "released" => q.released = None,
            "streaming" => q.streaming.state = StreamingState::Any,
            "performed_count" => q.performed_count = None,
            "bpm" => q.bpm = None,
            "singer_count" => q.singer_count = None,
            "lyrics" => q.lyrics = None,
            "mine:collected" => q.mine.collected = None,
            "mine:favorite" => q.mine.favorite = false,
            "mine:note" => q.mine.note = false,
            "mine:my_pick" => q.mine.my_pick = false,
            "has:call_guide" => q.has.call_guide = false,
            "has:lyric_timing" => q.has.lyric_timing = false,
            "has:parts" => q.has.parts = false,
            "has:lyrics" => q.has.lyrics = false,
            "kamisabi" => q.hidden.kamisabi_only = false,
            _ => {}
        }
    }
    q
}

/// 並べ替えの選択肢 1 つ。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct SongSearchSortOption {
    pub key: String,
    pub label: String,
    pub default_ascending: bool,
}

/// 並べ替えの選択肢。`with_user_marks` が偽 (Web) なら回収の並びを出さない。
pub fn sort_options(with_user_marks: bool) -> Vec<SongSearchSortOption> {
    SongSearchSort::ALL
        .into_iter()
        .filter(|s| with_user_marks || !s.requires_user_marks())
        .map(|s| SongSearchSortOption {
            key: s.key().to_string(),
            label: s.label().to_string(),
            default_ascending: s.default_ascending(),
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::domain::song_list_queries::{song_list_indexes, SongListFilter};
    use crate::test_support::bundle_snapshot;

    fn titles(q: &SongSearchQuery) -> Vec<String> {
        song_search(bundle_snapshot(), q, &SongSearchContext::default())
            .into_iter()
            .map(|h| bundle_snapshot().songs[h.song as usize].title.clone())
            .collect()
    }

    #[test]
    fn picked_songs_keep_their_order_and_become_a_chip() {
        let snap = bundle_snapshot();
        let mut ids: Vec<String> = snap.songs.iter().filter(|s| s.title.contains("GO MY WAY")).take(3).map(|s| s.id.clone()).collect();
        ids.reverse();
        let q = SongSearchQuery {
            picked: Some(PickedSongs { label: "爽やかな曲".into(), song_ids: ids.clone() }),
            hidden: HiddenCondition { include_remixes: true, exclude_live_only: false, ..HiddenCondition::default() },
            ..SongSearchQuery::default()
        };
        let got: Vec<String> = song_search(snap, &q, &SongSearchContext::default()).iter().map(|h| snap.songs[h.song as usize].id.clone()).collect();
        assert_eq!(got, ids);
        let chips = query_chips(snap, &q);
        assert_eq!((chips[0].kind.as_str(), chips[0].name.as_str()), ("ChatGPT", "爽やかな曲"));
        assert!(remove_chip(&q, &chips[0].key).picked.is_none());
    }

    #[test]
    fn words_not_in_titles_search_what_the_song_is_and_fall_back_to_near_songs() {
        let snap = bundle_snapshot();
        let title = |h: &SongSearchHit| snap.songs[h.song as usize].title.clone();
        // 曲名に無い語は説明文 (CD 名・初出のメモ) から。
        let hits = song_search(snap, &words("Team1st"), &SongSearchContext::default());
        assert!(hits.iter().any(|h| title(h) == "Star Impression"));
        assert!(hits.iter().all(|h| !h.near));
        // 曲名に当たる語は曲名だけ (同じ CD の別の曲は出さない)。
        assert_eq!(song_search(snap, &words("GO MY WAY！！"), &SongSearchContext::default()).len(), 7);
        // 語が全部当たる曲が無ければ、一部当たる曲を「近い曲」として当たった数の多い順に。
        let q = SongSearchQuery { words: vec!["Team1st".into(), "ふわふわしたやつ".into()], ..SongSearchQuery::default() };
        let hits = song_search(snap, &q, &SongSearchContext::default());
        assert!(!hits.is_empty() && hits.iter().all(|h| h.near));
        assert!(hits.iter().any(|h| title(h) == "Star Impression"));
    }

    fn words(w: &str) -> SongSearchQuery {
        SongSearchQuery { words: vec![w.to_string()], ..SongSearchQuery::default() }
    }

    #[test]
    fn fullwidth_and_symbols_in_titles() {
        let got = titles(&words("GO MY WAY！！"));
        assert_eq!(got.len(), 7, "{got:?}");
        let got = titles(&words("お願い!シンデレラ"));
        assert_eq!(got.len(), 6, "{got:?}");
    }

    #[test]
    fn default_sort_is_release_newest_first() {
        let snap = bundle_snapshot();
        let hits = song_search(snap, &words("GO MY WAY"), &SongSearchContext::default());
        let dates: Vec<_> = hits.iter().map(|h| snap.songs[h.song as usize].release_date.clone()).collect();
        assert!(dates.windows(2).all(|w| w[0] >= w[1]), "{dates:?}");
    }

    /// 旧い形の条件 (`SongListFilter`) と同じ曲を返す (並べ替えも同じ軸で)。
    #[test]
    fn legacy_filters_give_the_same_songs() {
        let snap = bundle_snapshot();
        let cases = [
            SongQuery { idol_ids: vec!["765as_天海春香".into()], ..SongQuery::default() },
            SongQuery { brand_ids: vec!["ml".into()], song_type: Some("solo".into()), ..SongQuery::default() },
            SongQuery { songwriter: Some("からすやさぼう".into()), ..SongQuery::default() },
            SongQuery { series_group: Some("LIVE THE@TER HARMONY".into()), ..SongQuery::default() },
            SongQuery { live_name: Some("感謝祭".into()), include_other_brand: true, ..SongQuery::default() },
            SongQuery { idol_name: Some("春香".into()), ..SongQuery::default() },
            SongQuery { kamisabi_only: true, ..SongQuery::default() },
        ];
        for (n, legacy) in cases.iter().enumerate() {
            let old: Vec<u32> = song_list_indexes(snap, &legacy.to_filter(), SongListSort::TitleKana, None, &[], &[]);
            let mut q = SongSearchQuery::from_legacy(snap, legacy);
            q.sort = SortCondition { key: "kana".into(), ascending: None };
            let new: Vec<u32> = song_search(snap, &q, &SongSearchContext::default()).into_iter().map(|h| h.song).collect();
            assert!(!old.is_empty(), "case {n}");
            assert_eq!(new, old, "case {n}: {legacy:?}");
        }
        let _ = SongListFilter::default();
    }

    #[test]
    fn reads_both_json_shapes() {
        let snap = bundle_snapshot();
        let legacy = r#"{"brandIds":["ml"],"title":"dreaming","sort":"kana"}"#;
        let q = SongSearchQuery::from_json(snap, legacy).unwrap();
        assert_eq!(q.words, vec!["dreaming".to_string()]);
        assert_eq!(q.brands, vec!["ml".to_string()]);
        assert_eq!(q.sort.key, "kana");
        let modern = r#"{"words":["dreaming"],"singers":[{"id":"ml_春日未来","role":"any"}],"cdSeries":["X"],"sort":{"key":"release"}}"#;
        let q = SongSearchQuery::from_json(snap, modern).unwrap();
        assert_eq!(q.singers[0].role, SingerRole::Any);
        assert_eq!(q.cd_series, vec!["X".to_string()]);
        assert!(q.hidden.exclude_live_only, "省いた欄は既定");
        let round = serde_json::to_string(&q).unwrap();
        assert_eq!(SongSearchQuery::from_json(snap, &round).unwrap(), q);
        // 旧い形の cdSeries (文字列) も読める。
        let q = SongSearchQuery::from_json(snap, r#"{"cdSeries":"STARLIGHT MASTER 30"}"#).unwrap();
        assert!(!q.cd_series.is_empty());
    }

    #[test]
    fn performed_must_be_one_and_the_same_performance() {
        let snap = bundle_snapshot();
        let chihaya_at_budokan = SongSearchQuery {
            performed: vec![PerformedCondition {
                venues: vec!["日本武道館".into()],
                by: vec!["765as_如月千早".into()],
                ..PerformedCondition::default()
            }],
            ..SongSearchQuery::default()
        };
        let a = song_search(snap, &chihaya_at_budokan, &SongSearchContext::default());
        // 千早の持ち歌で、武道館で (誰かに) 歌われたことがある曲。
        let separate = SongSearchQuery {
            singers: vec![SingerCondition { id: "765as_如月千早".into(), role: SingerRole::Original }],
            performed: vec![PerformedCondition { venues: vec!["日本武道館".into()], ..PerformedCondition::default() }],
            ..SongSearchQuery::default()
        };
        let b = song_search(snap, &separate, &SongSearchContext::default());
        assert!(!a.is_empty() && !b.is_empty());
        assert_ne!(
            a.iter().map(|h| h.song).collect::<HashSet<_>>(),
            b.iter().map(|h| h.song).collect::<HashSet<_>>()
        );
        // 披露回数順 (おまかせ) で、行に回数が出る。
        assert!(a[0].note.as_deref().is_some_and(|n| n.ends_with(" 回")), "{:?}", a[0]);
    }

    #[test]
    fn chips_round_trip() {
        let snap = bundle_snapshot();
        let q = SongSearchQuery {
            singers: vec![SingerCondition { id: "765as_如月千早".into(), role: SingerRole::Original }],
            performed: vec![PerformedCondition {
                venues: vec!["日本武道館".into()],
                when: Some(DateRange::year(2025)),
                first_time: true,
                ..PerformedCondition::default()
            }],
            song_types: vec![SongTypeFilter::Solo],
            mine: MineCondition { collected: Some(false), ..MineCondition::default() },
            ..SongSearchQuery::default()
        };
        let chips = query_chips(snap, &q);
        let labels: Vec<String> = chips.iter().map(|c| format!("{} {}", c.kind, c.name)).collect();
        assert_eq!(labels, ["歌唱 如月千早", "会場 日本武道館", "年 2025", " 初披露", "曲タイプ ソロ", "マイマーク 未回収"]);
        let mut cleared = q.clone();
        for c in &chips {
            cleared = remove_chip(&cleared, &c.key);
        }
        assert_eq!(cleared, SongSearchQuery::default());
    }
}
