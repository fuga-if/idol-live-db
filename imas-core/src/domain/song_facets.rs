//! 曲の「項目 (ファセット)」の定義と、曲ごとの引き方。
//!
//! ## 何のためにあるか
//!
//! 「ミリシタの周年曲」「アニメの挿入歌」「太鼓の達人に入っている曲」のように、**どういう曲か**の事実を
//! 項目と値の組で持つ。1 値 1 行で表 `song_facets` (CloudKit の `SongFacet`) に入る。
//! アイドルの項目 ([`crate::domain::idol_facets`]) の曲版で、値の型は文字列だけ。
//!
//! - 項目の一覧は [`SONG_FACETS`] が**唯一の正**。`imas-core/song_facets.json` はこれの書き出し
//!   (テストが一致を固定する) で、Python のツール (`apply_data.py`) はそれを読む。
//! - 出どころ (`origin`) は [`SONG_FACET_ORIGINS`] の 2 つ。`official` = 公式で確かめた /
//!   `reference` = ファンサイト・百科事典などの二次情報。
//! - 1 曲の同じ項目に複数の値があってよい (収録ゲーム・タイアップなど)。
//! - `date` はその事実の日 (実装日・放送日・発売日)。`YYYY-MM-DD` / `YYYY-MM` / `YYYY`。
//!
//! 値の書き方の決まりは `data/README.md` の「曲の項目」。

use crate::domain::snapshot::{Snapshot, SongFacetRow};
use serde_json::{json, Value};

/// 定義 JSON (`song_facets.json`) の形の版。
pub const SONG_FACETS_SCHEMA_VERSION: u32 = 1;

/// 曲の項目 1 つの定義。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct SongFacetDef {
    /// 表の `facet` 列の値。
    pub key: &'static str,
    /// 日本語の見出し。
    pub label: &'static str,
}

/// 曲の項目の全部。並びは画面・定義 JSON に出す順。
pub const SONG_FACETS: &[SongFacetDef] = &[
    SongFacetDef { key: "anniversary", label: "周年・記念" },
    SongFacetDef { key: "theme", label: "テーマソング" },
    SongFacetDef { key: "anime", label: "アニメ・映画" },
    SongFacetDef { key: "game", label: "収録ゲーム" },
    SongFacetDef { key: "game_attr", label: "ゲームのタイプ" },
    SongFacetDef { key: "game_event", label: "ゲームのイベント" },
    SongFacetDef { key: "tie_up", label: "コラボ・タイアップ" },
    SongFacetDef { key: "original", label: "原曲" },
    SongFacetDef { key: "radio", label: "ラジオ" },
    SongFacetDef { key: "written_for", label: "書き下ろし" },
    SongFacetDef { key: "project", label: "企画" },
    SongFacetDef { key: "media", label: "舞台・ドラマ・漫画" },
    SongFacetDef { key: "genre", label: "ジャンル" },
    SongFacetDef { key: "subject", label: "季節・題材" },
];

/// 出どころ (`origin`) に書ける値。
pub const SONG_FACET_ORIGINS: &[&str] = &["official", "reference"];

/// 項目キー → 定義。知らないキーは None。
pub fn song_facet_def(key: &str) -> Option<&'static SongFacetDef> {
    SONG_FACETS.iter().find(|d| d.key == key)
}

/// 曲 (songs の添字) の項目の行。並びは (facet, sort_order, id)。項目の無い曲・範囲外の添字では空。
pub fn facets_of_song(snap: &Snapshot, song: u32) -> impl Iterator<Item = &SongFacetRow> + '_ {
    snap.facets_by_song
        .get(song as usize)
        .map(Vec::as_slice)
        .unwrap_or(&[])
        .iter()
        .map(move |&i| &snap.song_facets[i as usize])
}

/// `song_facets` の行 ID の元の文字列。ID は `sf_` + sha1 の先頭 20 桁
/// (`tools/apply_data.py` の `song_facet_row_id` と同じ式)。
pub fn song_facet_row_key(song_id: &str, facet: &str, value: &str) -> String {
    format!("{song_id}|{facet}|{value}")
}

/// 定義の JSON。`imas-core/song_facets.json` に書き出してあるものと同じ (テストが固定)。
pub fn song_facet_definitions_json() -> Value {
    json!({
        "schema_version": SONG_FACETS_SCHEMA_VERSION,
        "_note": "曲の項目の定義の唯一の正は imas-core/src/domain/song_facets.rs。このファイルはその書き出し (cargo test が一致を固定。更新は UPDATE_FACETS_JSON=1 cargo test song_facets)。",
        "origins": SONG_FACET_ORIGINS,
        "facets": SONG_FACETS.iter().map(|d| json!({"key": d.key, "label": d.label})).collect::<Vec<_>>(),
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::domain::snapshot::Song;
    use crate::domain::snapshot_build::{build, RawTables};
    use crate::test_support::bundle_snapshot;

    #[test]
    fn 定義の_json_は_song_facets_json_と一致する() {
        let path = std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("song_facets.json");
        let text = serde_json::to_string_pretty(&song_facet_definitions_json()).unwrap() + "\n";
        if std::env::var("UPDATE_FACETS_JSON").is_ok() {
            std::fs::write(&path, &text).unwrap();
        }
        let on_disk = std::fs::read_to_string(&path)
            .expect("imas-core/song_facets.json が無い (UPDATE_FACETS_JSON=1 cargo test song_facets)");
        assert!(on_disk == text, "song_facets.json が定義とずれている。UPDATE_FACETS_JSON=1 cargo test song_facets で書き直す");
    }

    #[test]
    fn 項目のキーは重ならず_見出しがある() {
        let keys: std::collections::BTreeSet<&str> = SONG_FACETS.iter().map(|d| d.key).collect();
        assert_eq!(keys.len(), SONG_FACETS.len());
        assert!(SONG_FACETS.iter().all(|d| !d.label.is_empty()));
        assert_eq!(song_facet_def("anniversary").unwrap().label, "周年・記念");
        assert!(song_facet_def("nope").is_none());
    }

    fn row(id: &str, song: u32, facet: &str, value: &str, sort_order: i64) -> SongFacetRow {
        SongFacetRow {
            id: id.into(),
            song,
            facet: facet.into(),
            value: value.into(),
            origin: "official".into(),
            sort_order,
            ..SongFacetRow::default()
        }
    }

    fn raw(rows: Vec<SongFacetRow>) -> RawTables {
        // 表を持たない古い tables.json と同じ形 (song_facets の欄が無い) から起こす。
        let mut raw: RawTables = serde_json::from_value(json!({
            "songs": [], "idols": [], "events": [], "units": [], "brands": [], "creators": [], "venues": [],
            "staff": [], "anniversaries": [], "meta": {}, "shows": [], "setlist_items": [], "venue_names": [],
            "venue_halls": [], "idol_voice_actors": [], "event_releases": [], "costumes": [], "costume_wears": [],
            "song_artists": [], "setlist_performers": [], "show_cast": [], "unit_members": [], "idol_brands": []
        }))
        .expect("song_facets の無い生テーブルも読める");
        assert!(raw.song_facets.is_empty());
        let song = |id: &str| Song { id: id.into(), title: id.into(), ..Song::default() };
        raw.songs = vec![song("a"), song("b"), song("c")];
        raw.song_facets = rows;
        raw
    }

    #[test]
    fn 曲の添字から_項目の行を決まった並びで引ける() {
        let snap = build(raw(vec![
            row("sf_4", 1, "game", "ミリシタ", 1),
            row("sf_3", 1, "game", "太鼓の達人", 0),
            row("sf_2", 1, "anniversary", "ミリシタ 1周年", 0),
            row("sf_1", 0, "theme", "ミリシタ テーマソング", 0),
        ]));
        let values = |si: u32| -> Vec<String> { facets_of_song(&snap, si).map(|r| r.value.clone()).collect() };
        assert_eq!(values(0), ["ミリシタ テーマソング"]);
        assert_eq!(values(1), ["ミリシタ 1周年", "太鼓の達人", "ミリシタ"]);
        assert!(values(2).is_empty());
        assert!(values(99).is_empty(), "範囲外の添字で落ちない");
    }

    /// ブラウザに配る行 (id・出どころ・出典を落としたもの) は、落とした欄を書かず、読み戻せる。
    #[test]
    fn 欄を落とした行は小さく書かれ_読み戻せる() {
        let slim = SongFacetRow { song: 3, facet: "game".into(), value: "ミリシタ".into(), ..SongFacetRow::default() };
        let text = serde_json::to_string(&slim).unwrap();
        assert_eq!(text, r#"{"song":3,"facet":"game","value":"ミリシタ"}"#);
        assert_eq!(serde_json::from_str::<SongFacetRow>(&text).unwrap(), slim);
    }

    /// 同梱データの項目と出どころは、どれも定義にある。
    #[test]
    fn 同梱データは定義に沿っている() {
        for r in &bundle_snapshot().song_facets {
            assert!(song_facet_def(&r.facet).is_some(), "定義に無い項目: {} ({})", r.facet, r.id);
            assert!(SONG_FACET_ORIGINS.contains(&r.origin.as_str()), "origin が不正: {} ({})", r.origin, r.id);
            assert!(!r.value.is_empty(), "値が空: {}", r.id);
        }
    }

    #[test]
    fn 行の_id_の元は曲と項目と値() {
        assert_eq!(song_facet_row_key("ml_union", "anniversary", "ミリシタ 1周年"), "ml_union|anniversary|ミリシタ 1周年");
    }
}
