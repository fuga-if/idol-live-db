//! 回収率と未回収の一覧のシェア (画像とリンク)。
//!
//! - 画像: 回収率の 1 枚と、未回収の曲名の一覧。一覧は 1 枚に収まらなければ
//!   字を少し小さくして [`MAX_LIST_PAGES`] 枚まで分ける。回収率と合わせて X に 1 回で付けられる 4 枚。
//!   載せるのは披露されたことのある曲だけ (披露の多い順)。入り切らない分はリンク先で見る。
//!   曲名の幅は端末の書体で決まるので、幅だけ端末が測って渡し、どの曲をどこに置くかはここで決める
//!   (iOS・Android・Web で同じ画像にする)。位置は 540×675 の画布の座標で、文字は基線の高さ。
//! - リンク: その時の未回収の一覧をサーバーに置き、URL を知っている人が Web で見る。
//!   送るのは曲の id と披露回数と数だけ。**参加した公演は送らない。**
//! - Web は参加マークから回収済みの曲を引く ([`collected_song_ids_from_marks`])。
//!   数え方は [`crate::domain::collection_dashboard`]。

use crate::domain::collection_dashboard::{CollectionScope, PlayFrequency, UncollectedListRecord};
use crate::domain::collection_gap::{attended_real_live_shows, collection_attended_show_ids};
use crate::domain::event_list_queries::AttendanceMarkRecord;
use crate::domain::snapshot::Snapshot;
use serde::{Deserialize, Serialize};

/// 一覧の画像の枚数の上限 (回収率の 1 枚と合わせて 4 枚)。
pub const MAX_LIST_PAGES: usize = 3;

/// 一覧の左端と幅。
pub const LIST_LEFT: f64 = 28.0;
pub const LIST_WIDTH: f64 = 484.0;
/// 一覧の上の端と、一番下の曲名の基線の下限 (下の帯の上)。
const LIST_TOP: f64 = 126.0;
const LIST_BOTTOM: f64 = 628.0;
/// 1 枚目の見出しの高さ。
const HEADING: f64 = 30.0;

/// 「配信参加も回収に含める」の設定をアカウントで同期するときの、記録の行の鍵。
/// 端末の設定の値を `user_marks` と同じ形の 1 行に写して、記録と一緒に運ぶ。
/// 古い版のアプリは知らない行としてそのまま持つだけで、動きは変わらない。
pub const SETTING_ENTITY_TYPE: &str = "setting";
pub const SETTING_ENTITY_ID: &str = "collection";
pub const SETTING_INCLUDE_STREAM_KIND: &str = "includeStream";

/// 一覧の文字の大きさ。
#[derive(uniffi::Record, Clone, Copy, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct CollectionShareFont {
    pub title: f64,
    /// 曲名の後ろの披露回数。
    pub count: f64,
    pub line_height: f64,
    /// 次の曲までの間。
    pub gap: f64,
}

const NORMAL: CollectionShareFont = CollectionShareFont { title: 13.5, count: 14.0, line_height: 23.0, gap: 13.0 };
const TIGHT: CollectionShareFont = CollectionShareFont { title: 12.0, count: 13.0, line_height: 20.0, gap: 11.0 };

/// 1 曲を置く所。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct CollectionShareItem {
    /// 渡した一覧の添字。
    pub index: u32,
    pub x: f64,
    /// 基線。
    pub y: f64,
    /// 使ってよい幅。これより長い名前は端末が縮める。
    pub width: f64,
}

/// 一覧の画像 1 枚。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct CollectionSharePage {
    /// 「回収できる曲」の見出しの基線 (1 枚目だけ)。
    pub heading_y: Option<f64>,
    pub items: Vec<CollectionShareItem>,
}

/// 一覧の画像の割り付け。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct CollectionShareLayout {
    pub font: CollectionShareFont,
    pub pages: Vec<CollectionSharePage>,
    /// 載った曲の数。全部載らなかったら、見出しに「披露の多い N 曲」と書く。
    pub shown: u32,
}

/// 幅を測る文字の大きさ (大きい方・小さい方の順)。
pub fn share_fonts() -> Vec<CollectionShareFont> {
    vec![NORMAL, TIGHT]
}

fn flow(widths: &[f64], font: CollectionShareFont, max_pages: usize) -> CollectionShareLayout {
    let mut pages: Vec<CollectionSharePage> = Vec::new();
    let mut shown = 0;
    let mut x = 0.0;
    let mut y = f64::INFINITY;
    for (index, &w) in widths.iter().enumerate() {
        let w = w.clamp(0.0, LIST_WIDTH);
        if pages.is_empty() || x + w > LIST_WIDTH + 0.5 {
            x = 0.0;
            y += font.line_height;
            if y > LIST_BOTTOM {
                if pages.len() == max_pages {
                    break;
                }
                let first = pages.is_empty();
                pages.push(CollectionSharePage {
                    heading_y: first.then_some(LIST_TOP + 18.0),
                    items: Vec::new(),
                });
                y = LIST_TOP + if first { HEADING } else { 0.0 } + font.line_height * 0.7;
            }
        }
        if let Some(page) = pages.last_mut() {
            page.items.push(CollectionShareItem { index: index as u32, x: LIST_LEFT + x, y, width: w });
        }
        x += w + font.gap;
        shown += 1;
    }
    CollectionShareLayout { font, pages, shown }
}

/// 曲名の一覧を画像に割り付ける。`normal`・`tight` は [`share_fonts`] の順の大きさで測った、
/// 曲名と披露回数を合わせた幅 (同じ曲の並び)。1 枚に収まるなら大きい字、収まらなければ小さい字で 3 枚まで。
pub fn share_layout(normal: &[f64], tight: &[f64]) -> CollectionShareLayout {
    let one = flow(normal, NORMAL, 1);
    if one.shown as usize == normal.len() {
        return one;
    }
    flow(tight, TIGHT, MAX_LIST_PAGES)
}

/// 参加マークから、回収済みの曲 (参加したリアルライブで歌われた曲) の id を引く。songs の順、重複なし。
/// アプリが端末の DB から SQL で引く集合 (`fetchAutoCollectedSongIds`) と同じ。
pub fn collected_song_ids_from_marks(
    snap: &Snapshot,
    show_marks: Vec<AttendanceMarkRecord>,
    event_marks: Vec<AttendanceMarkRecord>,
    include_stream: bool,
) -> Vec<String> {
    let shows = collection_attended_show_ids(show_marks, include_stream);
    let events = collection_attended_show_ids(event_marks, include_stream);
    let attended = attended_real_live_shows(snap, &shows, &events, true);
    snap.setlist_items_by_song
        .iter()
        .enumerate()
        .filter(|(_, items)| items.iter().any(|&i| attended.contains(&snap.setlist_items[i as usize].show)))
        .map(|(song, _)| snap.songs[song].id.clone())
        .collect()
}

// ---------------------------------------------------------------------------
// リンク (POST /me/collection-shares)。JSON は camelCase。
// ---------------------------------------------------------------------------

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct WireScope<'a> {
    kind: &'static str,
    #[serde(skip_serializing_if = "Option::is_none")]
    brand_id: Option<&'a str>,
}

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct WireCreate<'a> {
    scope: WireScope<'a>,
    show_name: bool,
    collected: u32,
    total: u32,
    performed_collected: u32,
    performed_total: u32,
    /// (曲 id, 披露回数, 頻度の鍵)。
    performed: Vec<(&'a str, u32, &'static str)>,
    unperformed: Vec<&'a str>,
}

fn frequency_key(f: PlayFrequency) -> &'static str {
    match f {
        PlayFrequency::Staple => "staple",
        PlayFrequency::Sometimes => "sometimes",
        PlayFrequency::Rare => "rare",
        PlayFrequency::Never => "never",
    }
}

/// リンクを作る要求の本体。担当の範囲でも、だれが担当かは送らない。
pub fn share_create_json(scope: &CollectionScope, list: &UncollectedListRecord, show_name: bool) -> String {
    let scope = match scope {
        CollectionScope::All => WireScope { kind: "all", brand_id: None },
        CollectionScope::Brand { brand_id } => WireScope { kind: "brand", brand_id: Some(brand_id) },
        CollectionScope::MyPick { .. } => WireScope { kind: "myPick", brand_id: None },
    };
    let body = WireCreate {
        scope,
        show_name,
        collected: list.collected,
        total: list.total,
        performed_collected: list.performed_collected,
        performed_total: list.performed_total,
        performed: list
            .performed
            .iter()
            .map(|r| (r.song.id.as_str(), r.play_count, frequency_key(r.frequency)))
            .collect(),
        unperformed: list.unperformed.iter().map(|r| r.song.id.as_str()).collect(),
    };
    serde_json::to_string(&body).unwrap_or_else(|_| "{}".into())
}

/// 置いてあるリンク 1 つ。
#[derive(uniffi::Record, Deserialize, Clone, Debug, PartialEq, Eq)]
#[serde(rename_all = "camelCase")]
pub struct CollectionShareLink {
    pub id: String,
    pub url: String,
    /// `all` / `brand` / `myPick`。
    pub scope_kind: String,
    #[serde(default)]
    pub brand_id: Option<String>,
    /// 未回収の曲の数。
    pub uncollected: u32,
    pub show_name: bool,
    /// 作った日 (JST、`YYYY-MM-DD`)。
    pub date: String,
}

/// 作ったときの応答を読む。
pub fn parse_share_link(json: &str) -> Option<CollectionShareLink> {
    serde_json::from_str(json).ok()
}

/// 自分のリンクの一覧 (`{"shares":[…]}`) を読む。
pub fn parse_share_links(json: &str) -> Option<Vec<CollectionShareLink>> {
    #[derive(Deserialize)]
    struct R {
        shares: Vec<CollectionShareLink>,
    }
    serde_json::from_str::<R>(json).ok().map(|r| r.shares)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::domain::collection_dashboard::uncollected_songs;
    use crate::domain::collection_gap::is_real_live;
    use crate::test_support::bundle_snapshot;

    fn mark(id: &str, t: Option<&str>) -> AttendanceMarkRecord {
        AttendanceMarkRecord { entity_id: id.into(), attendance_type: t.map(Into::into) }
    }

    #[test]
    fn short_list_is_one_page_in_large_type() {
        let w = vec![100.0; 40];
        let l = share_layout(&w, &w);
        assert_eq!((l.font, l.pages.len(), l.shown), (NORMAL, 1, 40));
        assert!(l.pages[0].heading_y.is_some());
    }

    #[test]
    fn long_list_splits_up_to_three_pages_in_order() {
        let w = vec![100.0; 1600];
        let l = share_layout(&w, &w);
        assert_eq!((l.font, l.pages.len()), (TIGHT, 3));
        assert!(l.shown < 1600);
        let order: Vec<u32> = l.pages.iter().flat_map(|p| p.items.iter().map(|i| i.index)).collect();
        assert_eq!(order, (0..l.shown).collect::<Vec<_>>());
        assert!(l.pages[1].heading_y.is_none());
        for i in l.pages.iter().flat_map(|p| &p.items) {
            assert!(i.x + i.width <= LIST_LEFT + LIST_WIDTH + 0.5 && i.y <= LIST_BOTTOM);
        }
    }

    #[test]
    fn over_wide_title_is_clamped_and_empty_list_has_no_page() {
        let l = share_layout(&[900.0, 10.0], &[900.0, 10.0]);
        assert_eq!(l.pages[0].items[0].width, LIST_WIDTH);
        assert!(l.pages[0].items[1].y > l.pages[0].items[0].y);
        assert!(share_layout(&[], &[]).pages.is_empty());
    }

    #[test]
    fn marks_resolve_to_sung_songs_of_attended_real_lives() {
        let snap = bundle_snapshot();
        let show = (0..snap.shows.len() as u32)
            .find(|&s| is_real_live(&snap, s) && snap.sung_items_by_show(s).count() > 10)
            .unwrap();
        let id = snap.shows[show as usize].id.clone();
        let mut want: Vec<String> = snap
            .sung_items_by_show(show)
            .map(|i| snap.songs[snap.setlist_items[i as usize].song as usize].id.clone())
            .collect();
        want.sort();
        want.dedup();
        let get = |t: Option<&str>, stream| {
            let mut v = collected_song_ids_from_marks(&snap, vec![mark(&id, t)], vec![], stream);
            v.sort();
            v
        };
        assert_eq!(get(None, false), want);
        // 配信の参加は、設定で含めたときだけ数える。
        assert!(get(Some("stream"), false).is_empty());
        assert_eq!(get(Some("stream"), true), want);
    }

    #[test]
    fn create_json_has_songs_but_no_shows_or_picks() {
        let snap = bundle_snapshot();
        let idol = snap.idols[0].id.clone();
        let scope = CollectionScope::MyPick { idol_ids: vec![idol.clone()] };
        let list = uncollected_songs(&snap, &[], &scope);
        let json = share_create_json(&scope, &list, false);
        let v: serde_json::Value = serde_json::from_str(&json).unwrap();
        assert_eq!(v["scope"], serde_json::json!({ "kind": "myPick" }));
        assert_eq!(v["performed"].as_array().unwrap().len(), list.performed.len());
        assert_eq!(v["showName"], false);
        let mut keys: Vec<&str> = v.as_object().unwrap().keys().map(String::as_str).collect();
        keys.sort();
        assert_eq!(
            keys,
            ["collected", "performed", "performedCollected", "performedTotal", "scope", "showName", "total", "unperformed"]
        );
    }

    #[test]
    fn parses_links() {
        let one = r#"{"id":"abc","url":"https://x/collection/abc/","scopeKind":"brand","brandId":"ml","uncollected":3,"showName":true,"date":"2026-12-30"}"#;
        assert_eq!(parse_share_link(one).unwrap().brand_id.as_deref(), Some("ml"));
        assert_eq!(parse_share_links(&format!(r#"{{"shares":[{one}]}}"#)).unwrap().len(), 1);
        assert!(parse_share_link("{}").is_none());
    }
}
