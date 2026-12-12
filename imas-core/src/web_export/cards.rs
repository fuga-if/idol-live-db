//! ノートの差し込み (`::song[id]` など) を描くための札の文書。
//!
//! 公開データ API の D1 (`docs` 表、kind = `card`、id = `<種類>:<id>`) に置き、ノートの記事ページを
//! その場で組む Worker が読む。札に要るもの (名前・ブランドの色・Web の URL・セトリ) だけを持つ。
//! URL は Web の詳細ページと同じ規則 ([`path_key`]) で作るので、記事からそのまま飛べる。

use crate::domain::snapshot::Snapshot;
use crate::web_export::theme;
use crate::web_export::url::{detail_path, path_key, reserved_for};
use serde_json::{json, Value};

fn path(collection: &str, id: &str) -> String {
    detail_path(collection, &path_key(id, reserved_for(collection), collection))
}

fn brand(snap: &Snapshot, brand_id: Option<&str>) -> (Option<String>, Option<String>) {
    let b = brand_id.and_then(|id| snap.brand_index_by_id.get(id)).map(|&i| &snap.brands[i as usize]);
    (b.map(|b| b.short_name.clone()), b.and_then(|b| b.color.clone()))
}

/// Web の `themes.css` のキー (`data-theme`)。詳細ページと同じ決め方 (emit/context.rs の brand_theme)。
fn brand_theme(snap: &Snapshot, brand_id: Option<&str>) -> String {
    match brand_id {
        Some(b) if snap.brand_index_by_id.contains_key(b) => theme::brand_key(b),
        _ => theme::NEUTRAL_KEY.to_string(),
    }
}

/// 札の文書を (id, 中身) で全部返す。id は `<種類>:<id>`。
pub fn card_documents(snap: &Snapshot) -> Vec<(String, Value)> {
    let mut out = Vec::new();
    for song in &snap.songs {
        let (brand_name, brand_color) = brand(snap, song.brand_id.as_deref());
        out.push((
            format!("song:{}", song.id),
            json!({
                "kind": "song",
                "id": song.id,
                "title": song.title,
                "brand": brand_name,
                "color": brand_color,
                "releaseDate": song.release_date,
                "artworkUrl": song.artwork_url,
                "themeKey": brand_theme(snap, song.brand_id.as_deref()),
                // 歌った人 (表示用のラベル。無ければユニット名)。
                "singer": song.singer_label.clone().or_else(|| song.unit_name.clone()),
                // 大きい曲の差し込みの添え書き (作詞・作曲)。書く画面のカードと同じ規則。
                "detail": crate::domain::notes::note_song_detail(song.lyricist.as_deref(), song.composer.as_deref()),
                // 試聴は Apple Music 公式の埋め込みプレイヤーに任せる (音源の URL は配らない)。
                "appleMusicId": song.apple_music_id.as_deref().filter(|id| id.chars().all(|c| c.is_ascii_digit())),
                "path": path("songs", &song.id),
            }),
        ));
    }
    for idol in &snap.idols {
        let (brand_name, brand_color) = brand(snap, idol.brand_id.as_deref());
        out.push((
            format!("idol:{}", idol.id),
            json!({
                "kind": "idol",
                "id": idol.id,
                "title": idol.name,
                "brand": brand_name,
                "color": idol.color.clone().or(brand_color),
                "themeKey": theme::idol_key(&idol.id),
                "path": path("idols", &idol.id),
            }),
        ));
    }
    for unit in &snap.units {
        let (brand_name, brand_color) = brand(snap, Some(&unit.brand_id));
        out.push((
            format!("unit:{}", unit.id),
            json!({
                "kind": "unit",
                "id": unit.id,
                "title": unit.name,
                "brand": brand_name,
                "color": brand_color,
                "themeKey": brand_theme(snap, Some(&unit.brand_id)),
                "path": path("units", &unit.id),
            }),
        ));
    }
    for event in &snap.events {
        let (brand_name, brand_color) = brand(snap, event.brand_id.as_deref());
        out.push((
            format!("event:{}", event.id),
            json!({
                "kind": "event",
                "id": event.id,
                "title": event.name,
                "brand": brand_name,
                "color": brand_color,
                "themeKey": brand_theme(snap, event.brand_id.as_deref()),
                "path": path("events", &event.id),
            }),
        ));
    }
    for (si, show) in snap.shows.iter().enumerate() {
        let event = &snap.events[show.event as usize];
        let (brand_name, brand_color) = brand(snap, event.brand_id.as_deref());
        // 曲順は歌った行だけで数える (DJ・BGM の行は飛ばす)。Web の公演ページと同じ数え方。
        // `sub` はブログの曲のカードの 2 行目 (名義か歌った人。ノートの規則 note_setlist_songs と同じ行の順)。
        let subs: Vec<String> =
            crate::domain::notes::note_setlist_songs(snap, &show.id).into_iter().map(|s| s.sub).collect();
        let setlist: Vec<Value> = snap
            .sung_items_by_show(si as u32)
            .enumerate()
            .map(|(n, ii)| {
                let item = &snap.setlist_items[ii as usize];
                let song = &snap.songs[item.song as usize];
                let (_, song_color) = brand(snap, song.brand_id.as_deref());
                json!({
                    "no": n + 1,
                    "section": item.section,
                    "sub": subs.get(n).cloned().unwrap_or_default(),
                    "songId": song.id,
                    "title": song.title,
                    "color": song_color,
                    "themeKey": brand_theme(snap, song.brand_id.as_deref()),
                    "artworkUrl": song.artwork_url,
                    // ブログのセトリの 1 曲の「試聴」に使う (数字だけ。曲の札と同じ)。
                    "appleMusicId": song.apple_music_id.as_deref().filter(|id| id.chars().all(|c| c.is_ascii_digit())),
                    "path": path("songs", &song.id),
                })
            })
            .collect();
        out.push((
            format!("show:{}", show.id),
            json!({
                "kind": "show",
                "id": show.id,
                "title": show.name,
                "eventName": event.name,
                // 「DAY1」(無ければ null)。同じライブの公演をまとめたノートの見出し (「ライブ名 DAY1・DAY2」) に使う。
                "day": crate::domain::show_naming::day_token(&show.name),
                "date": show.date,
                "venue": show.venue,
                "brand": brand_name,
                "color": brand_color,
                "themeKey": brand_theme(snap, event.brand_id.as_deref()),
                "path": path("shows", &show.id),
                "setlist": setlist,
            }),
        ));
    }
    out
}
