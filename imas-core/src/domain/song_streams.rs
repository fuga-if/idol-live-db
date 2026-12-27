//! 曲がサブスクで聴けるか (`song_streams`)。曲の詳細の「サブスク」の行と、曲の絞り込みの
//! 「サブスク」の条件はここだけを見る。
//!
//! # 行の意味
//!
//! `song_streams` は 1 曲 1 サービス 1 行。**行が無いのは未確認**で、「無い」とは言わない。
//!
//! - サブスク (`apple_music` / `spotify` / `youtube_music` / `amazon_music` / `line_music`):
//!   `available = 1` で聴ける、`0` で無い。
//! - `itunes`: `available = 1` で**買える**。サブスクには数えない
//!   (Apple Music に無くても iTunes Store で買える曲がある)。
//!
//! # 状態
//!
//! - **聴ける**: サブスクの行のどれかが 1。
//! - **未解禁**: サブスクの行があって、そのすべてが 0。
//! - **未確認**: サブスクの行が 1 つも無い。画面は何も言わず、絞り込みはどちらにも入れない。
//!
//! 配信開始日 (`songs.streaming_date`) は songs に残る。曲の詳細は日付があれば日付を出す
//! ([`crate::domain::song_dates`])。

use crate::domain::display_language::tr;
use crate::domain::snapshot::Snapshot;

/// サブスクとして数えるサービス。`itunes` は入らない。
pub const SUBSCRIPTION_SERVICES: &[&str] =
    &["apple_music", "spotify", "youtube_music", "amazon_music", "line_music"];

/// iTunes Store (買える) のサービス名。
pub const ITUNES_SERVICE: &str = "itunes";

/// 曲の詳細の「サブスク」の行の見出し。
pub const SUBSCRIPTION_LABEL: &str = "サブスク";
/// 聴けるが配信開始日が分からない曲。
pub const STREAMING_NOW_LABEL: &str = "配信中";
/// 確かめたサブスクのどれにも無い曲。
pub const NOT_STREAMING_LABEL: &str = "未解禁";
/// iTunes Store で買える曲の、購入の行の文言。
pub const ITUNES_PURCHASE_LABEL: &str = "iTunes Store で買う";

/// 曲のサブスクの状態。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq)]
pub enum SubscriptionStatus {
    /// どれかのサブスクで聴ける。
    Streaming,
    /// 確かめたサブスクのすべてに無い。
    NotStreaming,
    /// サブスクの記録が無い。
    Unknown,
}

/// 曲の詳細に出すリンク (今は iTunes Store の購入だけ)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct SongStreamLink {
    /// `itunes` など (`song_streams.service`)。
    pub service: String,
    /// 行の文言 (`iTunes Store で買う`)。
    pub label: String,
    pub url: String,
}

fn is_subscription(service: &str) -> bool {
    SUBSCRIPTION_SERVICES.contains(&service)
}

/// 曲 (songs の添字) のサブスクの状態。`service` を渡せばそのサービスだけで見る
/// (`itunes` を渡すと「買えるか」で答える)。
pub fn subscription_status_of(snap: &Snapshot, song: u32, service: Option<&str>) -> SubscriptionStatus {
    let rows = snap
        .streams_by_song
        .get(song as usize)
        .map(Vec::as_slice)
        .unwrap_or(&[])
        .iter()
        .map(|&i| &snap.song_streams[i as usize])
        .filter(|r| match service {
            Some(s) => r.service == s,
            None => is_subscription(&r.service),
        });
    let mut seen = false;
    for r in rows {
        if r.available {
            return SubscriptionStatus::Streaming;
        }
        seen = true;
    }
    if seen { SubscriptionStatus::NotStreaming } else { SubscriptionStatus::Unknown }
}

/// 曲 id のサブスクの状態 (サービスを問わない)。知らない曲は未確認。
pub fn subscription_status(snap: &Snapshot, song_id: &str) -> SubscriptionStatus {
    match snap.song_index_by_id.get(song_id) {
        Some(&si) => subscription_status_of(snap, si, None),
        None => SubscriptionStatus::Unknown,
    }
}

/// iTunes Store の曲のページ。iOS は iTunes Store で開く。
pub fn itunes_song_url(service_id: &str) -> String {
    format!("https://music.apple.com/jp/song/{service_id}")
}

/// 曲の詳細に出すリンク。**未解禁で iTunes Store で買える曲**だけに購入の行を出す
/// (聴ける曲・未確認の曲には出さない)。
pub fn song_stream_links(snap: &Snapshot, song_id: &str) -> Vec<SongStreamLink> {
    let Some(&si) = snap.song_index_by_id.get(song_id) else { return Vec::new() };
    if subscription_status_of(snap, si, None) != SubscriptionStatus::NotStreaming {
        return Vec::new();
    }
    snap.streams_by_song[si as usize]
        .iter()
        .map(|&i| &snap.song_streams[i as usize])
        .filter(|r| r.service == ITUNES_SERVICE && r.available)
        .filter_map(|r| {
            let id = r.service_id.as_deref().filter(|v| !v.is_empty())?;
            Some(SongStreamLink {
                service: ITUNES_SERVICE.to_string(),
                label: tr(ITUNES_PURCHASE_LABEL).to_string(),
                url: itunes_song_url(id),
            })
        })
        .take(1)
        .collect()
}

#[cfg(test)]
pub(crate) mod tests {
    use super::*;
    use crate::domain::snapshot::{SongStreamRow, Song};
    use crate::domain::snapshot_build::{build, RawTables};

    pub(crate) fn stream(song: u32, service: &str, id: Option<&str>, available: bool) -> SongStreamRow {
        SongStreamRow {
            song,
            service: service.into(),
            service_id: id.map(Into::into),
            available,
            checked_at: "2026-12-20".into(),
        }
    }

    fn snap(streams: Vec<SongStreamRow>) -> Snapshot {
        let mut raw: RawTables = serde_json::from_str(
            r#"{"songs":[],"idols":[],"events":[],"units":[],"brands":[],"creators":[],"venues":[],
                "staff":[],"anniversaries":[],"meta":{},"shows":[],"setlist_items":[],"venue_names":[],
                "venue_halls":[],"idol_voice_actors":[],"event_releases":[],"costumes":[],"costume_wears":[],
                "song_artists":[],"setlist_performers":[],"show_cast":[],"show_cast_performers":[],
                "unit_members":[],"unit_member_colors":[],"idol_brands":[]}"#,
        )
        .expect("空の表");
        raw.songs = vec![Song { id: "s".into(), title: "曲".into(), ..Song::default() }];
        raw.song_streams = streams;
        build(raw)
    }

    #[test]
    fn 行が無ければ未確認() {
        assert_eq!(subscription_status(&snap(vec![]), "s"), SubscriptionStatus::Unknown);
        assert_eq!(subscription_status(&snap(vec![]), "nope"), SubscriptionStatus::Unknown);
        // iTunes だけの行はサブスクの確認にならない。
        let s = snap(vec![stream(0, "itunes", Some("1"), true)]);
        assert_eq!(subscription_status(&s, "s"), SubscriptionStatus::Unknown);
        assert!(song_stream_links(&s, "s").is_empty());
    }

    #[test]
    fn どれかで聴ければ聴ける() {
        let s = snap(vec![stream(0, "apple_music", Some("1"), false), stream(0, "spotify", None, true)]);
        assert_eq!(subscription_status(&s, "s"), SubscriptionStatus::Streaming);
        assert_eq!(subscription_status_of(&s, 0, Some("apple_music")), SubscriptionStatus::NotStreaming);
        assert_eq!(subscription_status_of(&s, 0, Some("line_music")), SubscriptionStatus::Unknown);
    }

    #[test]
    fn 確かめたサブスクがすべて無ければ未解禁で買える行を出す() {
        let s = snap(vec![
            stream(0, "apple_music", Some("1472670045"), false),
            stream(0, "itunes", Some("1472670045"), true),
        ]);
        assert_eq!(subscription_status(&s, "s"), SubscriptionStatus::NotStreaming);
        assert_eq!(
            song_stream_links(&s, "s"),
            vec![SongStreamLink {
                service: "itunes".into(),
                label: "iTunes Store で買う".into(),
                url: "https://music.apple.com/jp/song/1472670045".into(),
            }]
        );
        // 聴ける曲には購入の行を出さない。
        let on = snap(vec![stream(0, "apple_music", Some("1"), true), stream(0, "itunes", Some("1"), true)]);
        assert!(song_stream_links(&on, "s").is_empty());
    }

    /// 絞り込みの 3 択。未確認の曲は「聴ける」にも「未解禁」にも入らない。
    #[test]
    fn 絞り込みの3択で未確認はどちらにも入らない() {
        use crate::domain::song_list_queries::{filter_song_indexes, SongListFilter, SubscriptionFilter};
        // 3 曲: 聴ける / 未解禁 / 未確認。
        let mut raw_songs = Vec::new();
        for id in ["on", "off", "unknown"] {
            raw_songs.push(Song { id: id.into(), title: id.into(), ..Song::default() });
        }
        let mut raw: RawTables = serde_json::from_str(
            r#"{"songs":[],"idols":[],"events":[],"units":[],"brands":[],"creators":[],"venues":[],
                "staff":[],"anniversaries":[],"meta":{},"shows":[],"setlist_items":[],"venue_names":[],
                "venue_halls":[],"idol_voice_actors":[],"event_releases":[],"costumes":[],"costume_wears":[],
                "song_artists":[],"setlist_performers":[],"show_cast":[],"show_cast_performers":[],
                "unit_members":[],"unit_member_colors":[],"idol_brands":[]}"#,
        )
        .unwrap();
        raw.songs = raw_songs;
        raw.song_streams = vec![
            stream(0, "apple_music", Some("1"), true),
            stream(1, "apple_music", Some("2"), false),
            stream(1, "itunes", Some("2"), true),
        ];
        let s = build(raw);
        let ids = |sub: Option<SubscriptionFilter>, service: Option<&str>| -> Vec<String> {
            let f = SongListFilter {
                include_remixes: true,
                include_other_brand: true,
                subscription: sub,
                service: service.map(Into::into),
                ..SongListFilter::default()
            };
            filter_song_indexes(&s, &f).into_iter().map(|i| s.songs[i as usize].id.clone()).collect()
        };
        assert_eq!(ids(None, None), ["on", "off", "unknown"]);
        assert_eq!(ids(Some(SubscriptionFilter::All), None), ["on", "off", "unknown"]);
        assert_eq!(ids(Some(SubscriptionFilter::Streaming), None), ["on"]);
        assert_eq!(ids(Some(SubscriptionFilter::NotStreaming), None), ["off"]);
        // サービスを指定すると、そのサービスの行だけで見る (iTunes は買えるか)。
        assert_eq!(ids(Some(SubscriptionFilter::Streaming), Some("itunes")), ["off"]);
        assert!(ids(Some(SubscriptionFilter::Streaming), Some("spotify")).is_empty());
    }
}
