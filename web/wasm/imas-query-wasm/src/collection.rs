//! 自分の回収率と未回収の一覧 (`/collection/`) をブラウザから呼ぶ口。
//!
//! **規則はここに無い。** 数え方は `imas_core::domain::collection_dashboard`、参加マークの読み方・
//! 画像の割り付け・リンクの本体は `imas_core::domain::collection_share`。アプリと同じ関数を呼び、
//! JSON の出し入れだけをする。

use crate::{to_json, Query};
use imas_core::domain::collection_dashboard::{self as dashboard, CollectionScope, UncollectedSongRecord};
use imas_core::domain::collection_share as share;
use imas_core::domain::event_list_queries::AttendanceMarkRecord;
use imas_core::domain::song_credit_label::song_credit_label;
use imas_core::domain::web_path::{detail_path, path_key, reserved_for};
use serde::{Deserialize, Serialize};
use wasm_bindgen::prelude::*;

/// ページが手元の写しから詰める、自分の記録。
#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct MarksInput {
    /// 公演の参加マーク (id, 形態の保存値)。
    shows: Vec<(String, Option<String>)>,
    /// ライブの参加マーク。
    events: Vec<(String, Option<String>)>,
    /// 担当。
    picks: Vec<String>,
    include_stream: bool,
}

impl MarksInput {
    fn read(json: &str) -> Result<Self, JsValue> {
        serde_json::from_str(json).map_err(|e| JsValue::from_str(&format!("記録を読めない: {e}")))
    }

    fn collected(self, q: &Query) -> (Vec<String>, Vec<String>) {
        let marks = |v: Vec<(String, Option<String>)>| {
            v.into_iter().map(|(entity_id, attendance_type)| AttendanceMarkRecord { entity_id, attendance_type }).collect()
        };
        let ids = share::collected_song_ids_from_marks(&q.snap, marks(self.shows), marks(self.events), self.include_stream);
        (ids, self.picks)
    }
}

/// `all` / `myPick` / ブランドの id。
fn scope_of(scope: &str, picks: Vec<String>) -> CollectionScope {
    match scope {
        "all" => CollectionScope::All,
        "myPick" => CollectionScope::MyPick { idol_ids: picks },
        brand => CollectionScope::Brand { brand_id: brand.to_string() },
    }
}

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct BarView {
    /// ブランドの id・アイドルの id。
    id: String,
    name: String,
    color: Option<String>,
    theme_key: String,
    collected: u32,
    total: u32,
    /// 棒の長さ (千分率)。
    permille: u32,
}

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct CountsView {
    collected: u32,
    total: u32,
    performed_collected: u32,
    performed_total: u32,
}

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct DashboardView {
    counts: CountsView,
    brands: Vec<BarView>,
    /// 担当のオリ曲 (担当 1 人ずつ)。
    picks: Vec<BarView>,
}

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct SongView {
    title: String,
    singer: String,
    path: String,
    theme_key: String,
    artwork_url: Option<String>,
    count: u32,
    frequency_label: String,
}

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct ListView {
    counts: CountsView,
    performed: Vec<SongView>,
    unperformed: Vec<SongView>,
}

fn permille(collected: u32, total: u32) -> u32 {
    if total == 0 { 0 } else { (u64::from(collected) * 1000 / u64::from(total)) as u32 }
}

fn song_view(r: UncollectedSongRecord) -> SongView {
    SongView {
        singer: song_credit_label(r.song.unit_name.as_deref(), r.song.singer_label.as_deref(), ""),
        path: detail_path("songs", &path_key(&r.song.id, reserved_for("songs"), "songs")),
        theme_key: r.song.brand_id.map_or_else(|| "neutral".into(), |b| format!("brand:{b}")),
        title: r.song.title,
        artwork_url: r.song.artwork_url,
        count: r.play_count,
        frequency_label: r.frequency_label,
    }
}

#[wasm_bindgen]
impl Query {
    /// 自分の回収率 (全体・ブランド別・担当 1 人ずつ)。
    pub fn collection_dashboard_json(&self, marks_json: &str) -> Result<String, JsValue> {
        let (ids, picks) = MarksInput::read(marks_json)?.collected(self);
        // 「聴けるかも」は出さないので、日付と件数は使われない。
        let d = dashboard::collection_dashboard(&self.snap, &ids, &picks, "", 0);
        let brands = d
            .brand_progress
            .into_iter()
            .filter(|b| b.total > 0)
            .map(|b| BarView {
                theme_key: format!("brand:{}", b.brand_id),
                permille: permille(b.collected, b.total),
                id: b.brand_id,
                name: b.short_name,
                color: b.color,
                collected: b.collected,
                total: b.total,
            })
            .collect();
        let picks = d
            .pick_progress
            .into_iter()
            .filter_map(|p| {
                let idol = &self.snap.idols[*self.snap.idol_index_by_id.get(&p.idol_id)? as usize];
                Some(BarView {
                    theme_key: format!("idol:{}", p.idol_id),
                    permille: permille(p.collected, p.total),
                    name: idol.name.clone(),
                    color: idol.color.clone(),
                    id: p.idol_id,
                    collected: p.collected,
                    total: p.total,
                })
            })
            .collect();
        to_json(&DashboardView {
            counts: CountsView {
                collected: d.overall_collected,
                total: d.overall_total,
                performed_collected: d.overall_performed_collected,
                performed_total: d.overall_performed_total,
            },
            brands,
            picks,
        })
    }

    /// 範囲 1 つ分の未回収の一覧。
    pub fn collection_list_json(&self, marks_json: &str, scope: &str) -> Result<String, JsValue> {
        let (ids, picks) = MarksInput::read(marks_json)?.collected(self);
        let l = dashboard::uncollected_songs(&self.snap, &ids, &scope_of(scope, picks));
        to_json(&ListView {
            counts: CountsView {
                collected: l.collected,
                total: l.total,
                performed_collected: l.performed_collected,
                performed_total: l.performed_total,
            },
            performed: l.performed.into_iter().map(song_view).collect(),
            unperformed: l.unperformed.into_iter().map(song_view).collect(),
        })
    }

    /// リンクを作る要求 (`POST /me/collection-shares`) の本体。
    pub fn collection_share_create_json(&self, marks_json: &str, scope: &str, show_name: bool) -> Result<String, JsValue> {
        let (ids, picks) = MarksInput::read(marks_json)?.collected(self);
        let scope = scope_of(scope, picks);
        let l = dashboard::uncollected_songs(&self.snap, &ids, &scope);
        Ok(share::share_create_json(&scope, &l, show_name))
    }
}

/// 画像の曲名の幅を測る文字の大きさ (大きい方・小さい方)。
#[wasm_bindgen]
pub fn collection_share_fonts_json() -> Result<String, JsValue> {
    to_json(&share::share_fonts())
}

/// 一覧の画像の割り付け。
#[wasm_bindgen]
pub fn collection_share_layout_json(normal: &[f64], tight: &[f64]) -> Result<String, JsValue> {
    to_json(&share::share_layout(normal, tight))
}
