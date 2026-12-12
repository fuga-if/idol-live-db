//! ノートを書く画面 (Web の `/notes/write/`) のための薄いラッパ。
//!
//! 規則はアプリの書く画面と同じ `imas_core::domain::notes` にある。ここは JSON の出し入れだけ。

use imas_core::domain::notes::{self, NoteEmbedName, NoteLyricRange, NoteLyricSourceLine, NoteSetlistSong, NoteSong};
use serde::{Deserialize, Serialize};
use wasm_bindgen::prelude::*;

fn err(e: impl std::fmt::Display) -> JsValue {
    JsValue::from_str(&e.to_string())
}

#[derive(Deserialize)]
struct Name {
    kind: String,
    id: String,
    name: String,
}

/// Markdown → 書く画面の JSON。`names_json` は `[{kind,id,name}]` (差し込みの表示名)、
/// `songs_json` は本文の 1 曲の差し込みの公演のセトリ (`[{showId,position,section,title,sub}]`、曲のカードにする)、
/// `cards_json` は本文の曲の差し込みの中身 (`[{songId,title,sub,artworkUrl,appleMusicId}]`、曲のカードにする)。
#[wasm_bindgen]
pub fn note_editor_json(markdown: &str, names_json: &str, songs_json: &str, cards_json: &str) -> Result<String, JsValue> {
    let names: Vec<Name> = serde_json::from_str(names_json).map_err(err)?;
    let names: Vec<NoteEmbedName> =
        names.into_iter().map(|n| NoteEmbedName { kind: n.kind, id: n.id, name: n.name }).collect();
    let songs: Vec<NoteSetlistSong> = serde_json::from_str(songs_json).unwrap_or_default();
    let cards: Vec<NoteSong> = serde_json::from_str(cards_json).unwrap_or_default();
    Ok(notes::note_editor_json(markdown, &names, &songs, &cards))
}

/// 本文の曲の差し込みの曲 id (`["s1", …]`)。読み込む前に曲のカードの中身を引く。
#[wasm_bindgen]
pub fn note_embedded_song_ids_json(markdown: &str) -> String {
    serde_json::to_string(&notes::note_embedded_song_ids(markdown)).unwrap_or_else(|_| "[]".into())
}

/// 曲を 1 つ差し込むときのブロック JSON (曲のカード)。`song_json` は `{songId,title,sub,artworkUrl,appleMusicId}`。
#[wasm_bindgen]
pub fn note_song_block_json(song_json: &str) -> Result<String, JsValue> {
    let song: NoteSong = serde_json::from_str(song_json).map_err(err)?;
    Ok(notes::note_song_block_json(&song))
}

/// 本文の 1 曲だけのセトリの差し込みの公演 id (`["show_1", …]`)。読み込む前にセトリを引く。
#[wasm_bindgen]
pub fn note_setlist_song_shows_json(markdown: &str) -> String {
    serde_json::to_string(&notes::note_setlist_song_shows(markdown)).unwrap_or_else(|_| "[]".into())
}

/// 曲を選ぶ画面の並び (`[{title, songs:[…]}]`)。
#[wasm_bindgen]
pub fn note_setlist_pick_sections_json(songs_json: &str) -> String {
    let songs: Vec<NoteSetlistSong> = serde_json::from_str(songs_json).unwrap_or_default();
    serde_json::to_string(&notes::note_setlist_pick_sections(&songs)).unwrap_or_else(|_| "[]".into())
}

/// 選んだ曲を書く画面に入れる JSON (1 曲 1 つの差し込みの配列)。
#[wasm_bindgen]
pub fn note_setlist_song_blocks_json(songs_json: &str, positions: Vec<u32>, show_name: &str) -> String {
    let songs: Vec<NoteSetlistSong> = serde_json::from_str(songs_json).unwrap_or_default();
    notes::note_setlist_song_blocks_json(&songs, &positions, show_name)
}

/// 書く画面の JSON → 保存する Markdown。
#[wasm_bindgen]
pub fn note_markdown_from_editor_json(json: &str) -> String {
    notes::note_markdown_from_editor_json(json)
}

/// 本文の差し込み (`web` を除く) を `[{kind,id}]` で。
#[wasm_bindgen]
pub fn note_embeds_json(markdown: &str) -> String {
    #[derive(Serialize)]
    struct R {
        kind: String,
        id: String,
    }
    let out: Vec<R> = notes::note_embeds(markdown).into_iter().map(|e| R { kind: e.kind, id: e.id }).collect();
    serde_json::to_string(&out).unwrap_or_else(|_| "[]".into())
}

/// 差し込みを 1 つ足すときのブロック JSON。
#[wasm_bindgen]
pub fn note_embed_block_json(kind: &str, id: &str, name: &str) -> String {
    notes::note_embed_block_json(kind, id, None, None, name)
}

/// 歌詞 API の `lines` → 引用で選べる行 (本文の行だけ、読める字) の配列 JSON。
#[wasm_bindgen]
pub fn note_lyric_quote_lines(lines_json: &str) -> Result<String, JsValue> {
    #[derive(Deserialize)]
    struct L {
        #[serde(default)]
        kind: String,
        #[serde(default)]
        text: String,
    }
    let lines: Vec<L> = serde_json::from_str(lines_json).map_err(err)?;
    let lines: Vec<NoteLyricSourceLine> =
        lines.into_iter().map(|l| NoteLyricSourceLine { kind: l.kind, text: l.text }).collect();
    serde_json::to_string(&notes::note_lyric_quote_lines(&lines)).map_err(err)
}

/// 行を押したときの選び直し。`from`=0 は何も選んでいない。返すのは `[from, to]` か空配列。
#[wasm_bindgen]
pub fn note_lyric_select(from: u32, to: u32, tapped: u32) -> Vec<u32> {
    let current = (from >= 1).then_some(NoteLyricRange { from, to });
    match notes::note_lyric_select(current, tapped) {
        Some(r) => vec![r.from, r.to],
        None => Vec::new(),
    }
}

/// 歌詞の引用のブロック JSON。`lines_json` は選んだ行 (書く画面で見せるだけ。本文には入らない)。
#[wasm_bindgen]
pub fn note_lyrics_block_json(song_id: &str, from: u32, to: u32, song_title: &str, lines_json: &str) -> Result<String, JsValue> {
    let lines: Vec<String> = serde_json::from_str(lines_json).map_err(err)?;
    Ok(notes::note_lyrics_block_json(song_id, NoteLyricRange { from, to }, song_title, &lines))
}

#[wasm_bindgen]
pub fn note_lyric_max_lines() -> u32 {
    notes::NOTE_LYRIC_MAX_LINES
}

/// 上げる前に縮める長辺 (px) と JPEG の品質 (アプリと同じ)。
#[wasm_bindgen]
pub fn note_image_max_edge() -> u32 {
    notes::NOTE_IMAGE_MAX_EDGE
}

#[wasm_bindgen]
pub fn note_image_jpeg_quality() -> f64 {
    notes::NOTE_IMAGE_JPEG_QUALITY
}

#[wasm_bindgen]
pub fn note_char_count(markdown: &str) -> u32 {
    notes::note_char_count(markdown)
}

#[wasm_bindgen]
pub fn note_publish_problem(title: &str, markdown: &str) -> Option<String> {
    notes::note_publish_problem(title, markdown)
}

#[wasm_bindgen]
pub fn note_rejection_message(status: u16, response_json: &str) -> String {
    notes::note_rejection_message(status, response_json)
}

#[wasm_bindgen]
pub fn note_image_rejection_message(status: u16, response_json: &str) -> String {
    notes::note_image_rejection_message(status, response_json)
}

/// 外のページの URL の確かめ。`{"url": …}` か `{"problem": …}`。
#[wasm_bindgen]
pub fn note_web_url(input: &str) -> String {
    match notes::note_web_url(input) {
        Ok(url) => serde_json::json!({ "url": url }).to_string(),
        Err(p) => serde_json::json!({ "problem": p }).to_string(),
    }
}

/// 種類 `[{wire,label,hint}]`。
#[wasm_bindgen]
pub fn note_kinds_json() -> String {
    let out: Vec<_> = notes::note_kinds()
        .into_iter()
        .map(|k| serde_json::json!({ "wire": k.wire, "label": k.label, "hint": k.hint }))
        .collect();
    serde_json::Value::Array(out).to_string()
}

/// 選んだ公演 `[{id,eventId,eventName,showName,date}]` の呼び名と、付ける順の id。
/// `{"label": "ライブ名 DAY1・DAY2", "showIds": [...]}`。読めなければ空。
#[wasm_bindgen]
pub fn note_shows_json(selected_json: &str) -> String {
    let selected: Vec<notes::NoteShowCandidate> = serde_json::from_str(selected_json).unwrap_or_default();
    serde_json::json!({
        "label": notes::note_shows_label(&selected),
        "showIds": notes::note_show_ids_ordered(&selected),
    })
    .to_string()
}

/// 参戦レポ・セトリの差し込みに選べる公演か (開催済みで、歌った行のあるセトリがある)。
#[wasm_bindgen]
pub fn note_show_reportable(date: &str, today: &str, sung_count: u32) -> bool {
    notes::note_show_reportable(date, today, sung_count)
}

/// 1 本に付けられる公演の数。
#[wasm_bindgen]
pub fn note_max_shows() -> u32 {
    notes::NOTE_MAX_SHOWS
}

/// 画像の差し込みの決まった言葉。
#[wasm_bindgen]
pub fn note_image_texts_json() -> String {
    let t = notes::note_image_texts();
    serde_json::json!({
        "menuLabel": t.menu_label, "uploading": t.uploading, "failedTitle": t.failed_title,
        "guideline": t.guideline, "webPromptHint": t.web_prompt_hint,
    })
    .to_string()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn shows_label() {
        let j = note_shows_json(r#"[{"id":"b2","eventId":"B","eventName":"LIVE","showName":"DAY2","date":"2026-05-03"},{"id":"b1","eventId":"B","eventName":"LIVE","showName":"DAY1","date":"2026-05-02"}]"#);
        assert_eq!(j, r#"{"label":"LIVE DAY1・DAY2","showIds":["b1","b2"]}"#);
        assert_eq!(note_shows_json("x"), r#"{"label":"","showIds":[]}"#);
    }

    #[test]
    fn round_trip_and_select() {
        let json = note_editor_json("本文\n\n::song[s1]", r#"[{"kind":"song","id":"s1","name":"曲名"}]"#, "[]", "[]").unwrap();
        assert!(json.contains("曲名"));
        assert_eq!(note_markdown_from_editor_json(&json), "本文\n\n::song[s1]\n");
        assert_eq!(note_lyric_select(0, 0, 3), vec![3, 3]);
        assert_eq!(note_lyric_select(3, 3, 3), Vec::<u32>::new());
        assert!(note_web_url("ftp://x").contains("problem"));
    }

    #[test]
    fn setlist_songs_round_trip_as_json() {
        let songs = r#"[{"showId":"sh1","position":2,"section":"A","title":"曲","sub":"人"},{"showId":"sh1","position":1,"section":"A","title":"一","sub":""}]"#;
        let secs = note_setlist_pick_sections_json(songs);
        assert!(secs.starts_with(r#"[{"title":"A","songs":[{"showId":"sh1","position":1"#), "{secs}");
        let blocks = note_setlist_song_blocks_json(songs, vec![2], "LIVE");
        assert!(blocks.contains(r#""song":{"no":2,"title":"曲","sub":"人"}"#), "{blocks}");
        let md = "::setlist[sh1]{from=2 to=2}";
        assert_eq!(note_setlist_song_shows_json(md), r#"["sh1"]"#);
        assert!(note_editor_json(md, "[]", songs, "[]").unwrap().contains(r#""song""#));
    }
}
