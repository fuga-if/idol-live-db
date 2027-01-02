//! 楽曲の検索 (検索欄の文・札・絞り込みシート・CD とライブの選び方) をブラウザから呼ぶ口。
//!
//! **規則はここに無い。** 文の読み方・札・当たり方・並び・CD とライブの選び方の中身と文言は
//! すべて `imas-core` (`song_search` / `song_sentence` / `cd_series_picker` / `live_picker` /
//! `entity_resolution`) が決める。ここは呼んで、`uniffi::Record` (serde の無い型) を
//! serde 付きの写しに詰め替えて JSON で返すだけ (`CardView` と同じ流儀)。

use crate::{to_json, Query};
use imas_core::domain::cd_series_picker::{self, CdPickerGroup, CdPickerRow, CdPickerRowKind, CdPickerSection};
use imas_core::domain::entity_resolution::{resolve, EntityKind};
use imas_core::domain::live_picker::{self, LivePickerSection};
use imas_core::domain::song_search::{
    self, SearchChip, SongSearchContext, SongSearchQuery, SongTypeFilter, StreamingService, StreamingState,
};
use imas_core::domain::song_sentence;
use imas_core::domain::{event_list_queries, idol_queries, list_facets};
use serde::Serialize;
use wasm_bindgen::prelude::*;

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct ChipView {
    key: String,
    kind: String,
    name: String,
    detail: Option<String>,
    from_text: bool,
}

impl From<SearchChip> for ChipView {
    fn from(c: SearchChip) -> Self {
        Self { key: c.key, kind: c.kind, name: c.name, detail: c.detail, from_text: c.from_text }
    }
}

#[derive(Serialize)]
struct SpanView {
    start: u32,
    end: u32,
}

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct SearchView {
    query: SongSearchQuery,
    chips: Vec<ChipView>,
    /// 検索欄の中で色を付ける範囲 (UTF-16 の位置。JS の文字位置にそのまま使える)。
    highlights: Vec<SpanView>,
    unmatched_words: Vec<String>,
    needs_ai: bool,
}

#[derive(Serialize)]
struct RowView {
    id: String,
    /// 行に添える一言 (`3 回` / `初披露 2025.03.30 …`)。
    note: Option<String>,
    /// `note` が「N 回」のときの回数。
    count: Option<u32>,
}

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct CdRowView {
    /// `series` / `cd` / `singles` / `sungBy` (押したときの行き先)。
    kind: &'static str,
    value: String,
    title: String,
    subtitle: String,
}

#[derive(Serialize)]
struct CdSectionView {
    title: String,
    count: Option<u32>,
    rows: Vec<CdRowView>,
}

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct CdGroupView {
    title: String,
    all_label: String,
    all_series_group: Option<String>,
    all_cd_series: Vec<String>,
    order_label: String,
    rows: Vec<CdRowView>,
}

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct LiveRowView {
    event_id: String,
    date: String,
    name: String,
    venue: String,
    /// 行の色 (`data-theme`)。ライブのブランドのテーマキー。
    theme_key: String,
}

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct LiveSectionView {
    title: String,
    count_label: String,
    rows: Vec<LiveRowView>,
}

#[derive(Serialize)]
struct KeyLabel {
    key: String,
    label: String,
}

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct SortView {
    key: String,
    label: String,
    default_ascending: bool,
}

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct SheetOptions {
    song_types: Vec<KeyLabel>,
    streaming_states: Vec<KeyLabel>,
    services: Vec<KeyLabel>,
    /// ブランドの札 (一覧に実際に居るブランド。名前は短い名前)。
    brands: Vec<KeyLabel>,
    sorts: Vec<SortView>,
}

#[derive(Serialize)]
struct NameHit {
    id: String,
    name: String,
    hint: String,
}

fn row_kind(kind: CdPickerRowKind) -> &'static str {
    match kind {
        CdPickerRowKind::Series => "series",
        CdPickerRowKind::Cd => "cd",
        CdPickerRowKind::Singles => "singles",
        CdPickerRowKind::SungBy => "sungBy",
    }
}

fn parse_row_kind(kind: &str) -> Option<CdPickerRowKind> {
    Some(match kind {
        "series" => CdPickerRowKind::Series,
        "cd" => CdPickerRowKind::Cd,
        "singles" => CdPickerRowKind::Singles,
        "sungBy" => CdPickerRowKind::SungBy,
        _ => return None,
    })
}

fn cd_row(r: CdPickerRow) -> CdRowView {
    CdRowView { kind: row_kind(r.kind), value: r.value, title: r.title, subtitle: r.subtitle }
}

fn cd_sections(sections: Vec<CdPickerSection>) -> Vec<CdSectionView> {
    sections
        .into_iter()
        .map(|s| CdSectionView { title: s.title, count: s.count, rows: s.rows.into_iter().map(cd_row).collect() })
        .collect()
}

fn cd_group(g: CdPickerGroup) -> CdGroupView {
    CdGroupView {
        title: g.title,
        all_label: g.all_label,
        all_series_group: g.all_series_group,
        all_cd_series: g.all_cd_series,
        order_label: g.order_label,
        rows: g.rows.into_iter().map(cd_row).collect(),
    }
}

fn read_list(json: &str) -> Result<Vec<String>, JsValue> {
    if json.trim().is_empty() {
        return Ok(Vec::new());
    }
    serde_json::from_str(json).map_err(|e| JsValue::from_str(&format!("一覧を読めない: {e}")))
}

impl Query {
    /// 条件の JSON (新しい形でも旧い形でもよい) を読む。
    pub(crate) fn search_query(&self, json: &str) -> Result<SongSearchQuery, JsValue> {
        SongSearchQuery::from_json(&self.snap, json).map_err(|e| JsValue::from_str(&format!("条件を読めない: {e}")))
    }
}

#[wasm_bindgen]
impl Query {

    /// 条件の JSON を新しい形 (`SongSearchQuery`) に直して返す。旧い形 (`queryBase`・旧い URL の鍵) の
    /// 読み替えはコアの `SongSearchQuery::from_json`。
    pub fn normalize_query(&self, query_json: &str) -> Result<String, JsValue> {
        to_json(&self.search_query(query_json)?)
    }

    /// 検索欄の文・外した札・絞り込みシートの条件から、一覧を引くクエリと札・色付けの範囲を組む
    /// (コアの `song_search_view`。Web は端末の AI を持たないので AI の答えは渡さない)。
    ///
    /// - `dismissed_json`: 外した札 (文から拾ったもの) の鍵の配列
    /// - `sheet_json`: 絞り込みシートの条件 (`SongSearchQuery`。旧い形も可)
    /// - `today`: `YYYY-MM-DD` (「去年」「今年」の基準)
    pub fn song_search_view(
        &self,
        text: &str,
        dismissed_json: &str,
        sheet_json: &str,
        today: &str,
    ) -> Result<String, JsValue> {
        let dismissed = read_list(dismissed_json)?;
        let sheet = self.search_query(sheet_json)?;
        let v = song_sentence::song_search_view(&self.snap, text, &dismissed, &sheet, None, today);
        to_json(&SearchView {
            query: v.query,
            chips: v.chips.into_iter().map(ChipView::from).collect(),
            highlights: v.highlights.into_iter().map(|h| SpanView { start: h.start, end: h.end }).collect(),
            unmatched_words: v.unmatched_words,
            needs_ai: v.needs_ai,
        })
    }

    /// 条件に合う曲を並び順どおりに、行に添える一言つきで (`[{id, note}]`)。
    pub fn song_rows(&self, query_json: &str) -> Result<String, JsValue> {
        let q = self.search_query(query_json)?;
        let rows: Vec<RowView> = song_search::song_search(&self.snap, &q, &SongSearchContext::default())
            .into_iter()
            .map(|h| RowView { id: self.snap.songs[h.song as usize].id.clone(), note: h.note, count: h.count })
            .collect();
        to_json(&rows)
    }

    /// 絞り込みシートの条件から札の鍵 1 つを外す (コアの `remove_chip`)。返すのは新しい形の条件。
    pub fn remove_chip(&self, sheet_json: &str, key: &str) -> Result<String, JsValue> {
        let q = self.search_query(sheet_json)?;
        to_json(&song_search::remove_chip(&q, key))
    }

    /// 絞り込みシートの札 (シートの条件だけを札にしたもの。「名前で選ぶ」の行の値に使う)。
    pub fn query_chips(&self, sheet_json: &str) -> Result<String, JsValue> {
        let q = self.search_query(sheet_json)?;
        let chips: Vec<ChipView> = song_search::query_chips(&self.snap, &q).into_iter().map(ChipView::from).collect();
        to_json(&chips)
    }

    /// 絞り込みシートの選択肢 (曲タイプ・サブスク・サービス・ブランド・並べ替え)。
    /// Web はマーク (回収) を持たないので、回収の並びは出さない。
    pub fn song_search_options(&self) -> Result<String, JsValue> {
        let present = list_facets::song_facets(&self.snap, &self.idol_entries).brands;
        let records = idol_queries::song_brand_records(&self.snap);
        let brands = present
            .into_iter()
            .map(|b| {
                let label = records
                    .iter()
                    .find(|r| r.id == b.value)
                    .map(|r| r.short_name.clone())
                    .filter(|s| !s.is_empty())
                    .unwrap_or(b.label);
                KeyLabel { key: b.value, label }
            })
            .collect();
        to_json(&SheetOptions {
            song_types: SongTypeFilter::ALL
                .into_iter()
                .map(|t| KeyLabel { key: t.key().to_string(), label: t.label().to_string() })
                .collect(),
            streaming_states: [StreamingState::Any, StreamingState::Available, StreamingState::Unreleased]
                .into_iter()
                .map(|s| KeyLabel {
                    key: serde_json::to_value(s).ok().and_then(|v| v.as_str().map(str::to_string)).unwrap_or_default(),
                    label: s.label().to_string(),
                })
                .collect(),
            services: StreamingService::ALL
                .into_iter()
                .map(|s| KeyLabel { key: s.key().to_string(), label: s.label().to_string() })
                .collect(),
            brands,
            sorts: song_search::sort_options(false)
                .into_iter()
                .map(|o| SortView { key: o.key, label: o.label, default_ascending: o.default_ascending })
                .collect(),
        })
    }

    /// 実際に使う並び (`effective_sort`)。おまかせのときに条件から決まる並びを札に出すため。
    /// 返すのは `{key, ascending}`。
    pub fn effective_sort(&self, query_json: &str) -> Result<String, JsValue> {
        let q = self.search_query(query_json)?;
        let (sort, ascending) = song_search::effective_sort(&q);
        to_json(&serde_json::json!({ "key": sort.key(), "ascending": ascending }))
    }

    /// 「CDシリーズで絞る」の一覧 (コアの `cd_picker`)。`brand_ids_json` は選んだブランドの id の配列。
    pub fn cd_picker(&self, brand_ids_json: &str, query: &str) -> Result<String, JsValue> {
        let brands = read_list(brand_ids_json)?;
        to_json(&cd_sections(cd_series_picker::cd_picker(&self.snap, &brands, query)))
    }

    /// シリーズ・配信のシングル・あるアイドルの CD の中 (コアの `cd_picker_group`)。
    /// `kind` は行の `kind` (`series` / `singles` / `sungBy`)。
    pub fn cd_picker_group(&self, brand_ids_json: &str, kind: &str, value: &str) -> Result<String, JsValue> {
        let brands = read_list(brand_ids_json)?;
        let kind = parse_row_kind(kind).ok_or_else(|| JsValue::from_str(&format!("知らない行の種類: {kind}")))?;
        to_json(&cd_group(cd_series_picker::cd_picker_group(&self.snap, &brands, kind, value)))
    }

    /// 「ライブで絞る」の一覧 (コアの `live_picker`。年ごとの見出しで新しい順)。
    pub fn live_picker(&self, brand_ids_json: &str, query: &str) -> Result<String, JsValue> {
        let brands = read_list(brand_ids_json)?;
        let sections: Vec<LiveSectionView> = live_picker::live_picker(&self.snap, &brands, query)
            .into_iter()
            .map(|s: LivePickerSection| LiveSectionView {
                title: s.title,
                count_label: s.count_label,
                rows: s
                    .rows
                    .into_iter()
                    .map(|r| {
                        let brand = self.snap.event(&r.event_id).and_then(|e| e.brand_id.clone());
                        LiveRowView {
                            theme_key: brand_theme_key(&self.snap, brand.as_deref()),
                            event_id: r.event_id,
                            date: r.date,
                            name: r.name,
                            venue: r.venue,
                        }
                    })
                    .collect(),
            })
            .collect();
        to_json(&sections)
    }

    /// 名前から候補を引く (コアの `entity_resolution::resolve`)。「名前で選ぶ」の画面の検索欄に使う。
    /// `kind` は `singer` (アイドル・ユニット) / `creator` / `venue`。
    pub fn name_candidates(&self, kind: &str, query: &str, limit: u32) -> Result<String, JsValue> {
        let kinds: &[EntityKind] = match kind {
            "singer" => &[EntityKind::Idol, EntityKind::Unit],
            "creator" => &[EntityKind::Creator],
            "venue" => &[EntityKind::Venue],
            _ => return Err(JsValue::from_str(&format!("知らない名前の種類: {kind}"))),
        };
        let hits: Vec<NameHit> = resolve(&self.snap, query, kinds, limit)
            .into_iter()
            .map(|h| NameHit { id: h.id, name: h.name, hint: h.hint })
            .collect();
        to_json(&hits)
    }

    /// ライブの検索 (名前・読み・会場・ブランドの略称・年。空白区切りは AND)。
    /// コアの `event_ids_matching_search`。
    pub fn event_ids_matching_search(&self, text: &str) -> Vec<String> {
        event_list_queries::event_ids_matching_search(&self.snap, text)
    }
}

/// ブランドのテーマキー (`themes.css` の `data-theme`)。Web の書き出し
/// (`imas_core::web_export::theme::brand_key` / `EmitContext::brand_theme`) と同じ形。
/// あちらは `web-export` feature の中にあって wasm に載らないので、形だけ写す。
fn brand_theme_key(snap: &imas_core::domain::snapshot::Snapshot, brand_id: Option<&str>) -> String {
    match brand_id {
        Some(b) if snap.brands.iter().any(|x| x.id == b) => format!("brand:{b}"),
        _ => "neutral".to_string(),
    }
}

#[cfg(test)]
mod tests {
    use crate::Query;
    use serde_json::Value;
    use std::sync::OnceLock;

    /// 実データの生テーブルから組んだ `Query` (配る経路と同じく JSON を通す)。
    fn query() -> &'static Query {
        static Q: OnceLock<Query> = OnceLock::new();
        Q.get_or_init(|| {
            let db = format!("{}/../../../ImasLiveDB/Resources/master.sqlite", env!("CARGO_MANIFEST_DIR"));
            let raw = imas_core::outbound::sqlite_loader::load_raw_tables(&db).expect("生テーブル");
            Query::new(&serde_json::to_string(&raw).unwrap()).expect("組める")
        })
    }

    fn json(s: &str) -> Value {
        serde_json::from_str(s).unwrap()
    }

    const TODAY: &str = "2026-12-20";

    fn view(text: &str) -> Value {
        json(&query().song_search_view(text, "[]", "{}", TODAY).unwrap())
    }

    fn count(v: &Value) -> usize {
        json(&query().song_rows(&v["query"].to_string()).unwrap()).as_array().unwrap().len()
    }

    #[test]
    fn sentence_reads_names_and_counts_match_the_core() {
        let v = view("千早が武道館で歌った曲");
        let chips: Vec<String> =
            v["chips"].as_array().unwrap().iter().map(|c| format!("{} {}", c["kind"].as_str().unwrap(), c["name"].as_str().unwrap())).collect();
        assert!(chips.contains(&"歌唱 如月千早".to_string()), "{chips:?}");
        assert!(chips.iter().any(|c| c.starts_with("会場 ")), "{chips:?}");
        assert!(v["chips"][0]["fromText"].as_bool().unwrap());
        assert_eq!(count(&v), 40);
        // 色付けの範囲は UTF-16 の位置。
        assert_eq!(v["highlights"][0], serde_json::json!({ "start": 0, "end": 2 }));

        assert_eq!(count(&view("去年の合同ライブで初披露された曲")), 7);
        assert_eq!(count(&view("GO MY WAY！！")), 7);
        assert_eq!(count(&view("お願い!シンデレラ")), 6);
    }

    #[test]
    fn dismissed_chip_is_not_read_again() {
        let v = view("千早が武道館で歌った曲");
        let key = v["chips"][0]["key"].as_str().unwrap().to_string();
        let again = json(&query().song_search_view("千早が武道館で歌った曲", &format!("[{key:?}]"), "{}", TODAY).unwrap());
        assert!(again["chips"].as_array().unwrap().iter().all(|c| c["key"] != key.as_str()));
    }

    #[test]
    fn sheet_chips_can_be_removed() {
        let sheet = r#"{"songTypes":["solo"],"singers":[{"id":"765as_如月千早","role":"original"}]}"#;
        let v = json(&query().song_search_view("", "[]", sheet, TODAY).unwrap());
        let keys: Vec<&str> = v["chips"].as_array().unwrap().iter().map(|c| c["key"].as_str().unwrap()).collect();
        assert!(keys.contains(&"type:solo"), "{keys:?}");
        let removed = json(&query().remove_chip(sheet, "type:solo").unwrap());
        assert_eq!(removed["songTypes"], serde_json::json!([]));
        assert_eq!(removed["singers"][0]["id"], "765as_如月千早");
    }

    #[test]
    fn legacy_query_still_reads() {
        // ページの queryBase・旧い URL の鍵 (title / idolIds / cdSeries …)。
        let legacy = r#"{"brandIds":["ml"],"songType":"solo","title":null,"sort":"release","ascending":null}"#;
        let n = query().normalize_query(legacy).unwrap();
        let v = json(&n);
        assert_eq!(v["brands"], serde_json::json!(["ml"]));
        assert_eq!(v["songTypes"], serde_json::json!(["solo"]));
        assert_eq!(query().song_ids(legacy).unwrap(), query().song_ids(&n).unwrap());
    }

    #[test]
    fn pickers_come_from_the_core() {
        let cd = json(&query().cd_picker(r#"["ml"]"#, "").unwrap());
        assert_eq!(cd[0]["title"], "シリーズ");
        assert_eq!(cd[0]["rows"][0]["kind"], "series");
        let series = cd[0]["rows"][0]["value"].as_str().unwrap();
        let group = json(&query().cd_picker_group(r#"["ml"]"#, "series", series).unwrap());
        assert!(group["allLabel"].as_str().unwrap().starts_with("このシリーズ全部"));
        assert_eq!(group["orderLabel"], "新しい順");

        let idol = json(&query().cd_picker("[]", "律子").unwrap());
        let sung_by = idol.as_array().unwrap().iter().flat_map(|s| s["rows"].as_array().unwrap()).find(|r| r["kind"] == "sungBy");
        let sung_by = sung_by.expect("律子 は 1 人に決まるので「が歌っているCD」の行が出る");
        let inner = json(&query().cd_picker_group("[]", "sungBy", sung_by["value"].as_str().unwrap()).unwrap());
        assert!(!inner["rows"].as_array().unwrap().is_empty());

        let lives = json(&query().live_picker("[]", "").unwrap());
        assert!(lives[0]["title"].as_str().unwrap().ends_with('年'));
        assert!(lives[0]["countLabel"].as_str().unwrap().ends_with(" ライブ"));
        assert!(lives[0]["rows"][0]["themeKey"].as_str().unwrap().starts_with("brand:"));
    }

    #[test]
    fn options_and_names() {
        let o = json(&query().song_search_options().unwrap());
        assert_eq!(o["songTypes"][0], serde_json::json!({ "key": "solo", "label": "ソロ" }));
        assert_eq!(o["streamingStates"][1], serde_json::json!({ "key": "available", "label": "配信中" }));
        assert_eq!(o["services"].as_array().unwrap().len(), 5);
        assert!(o["sorts"].as_array().unwrap().iter().all(|s| s["key"] != "collected"));
        assert!(o["brands"].as_array().unwrap().iter().any(|b| b["key"] == "ml"));

        let hits = json(&query().name_candidates("singer", "千早", 5).unwrap());
        assert_eq!(hits[0]["name"], "如月千早");
        let venues = json(&query().name_candidates("venue", "武道館", 5).unwrap());
        assert!(venues[0]["name"].as_str().unwrap().contains("武道館"));
        assert_eq!(query().event_ids_matching_search("日本武道館").len(), 19);
        // ミリオン 10th の 4 本 + 2027 年の予定 1 本 (コアの live_picker のテストと同じ)。
        assert_eq!(query().event_ids_matching_search("ミリ 10th").len(), 5);
    }
}
