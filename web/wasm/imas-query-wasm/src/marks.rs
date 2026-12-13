//! 自分の記録 (参加・お気に入り・メモ・座席…) を Web で付け外しするための薄いラッパ。
//!
//! 規則はアプリと同じ `imas_core::domain::{attendance, vocabulary, mark_sync}`。ここは JSON の出し入れだけ。

use imas_core::domain::{attendance, mark_sync, vocabulary};
use serde::Serialize;
use wasm_bindgen::prelude::*;

#[derive(Serialize)]
struct Option_ {
    value: &'static str,
    label: &'static str,
}

/// 参加の形態の選択肢 (`[{value,label}]`、語彙の順。アプリの「この公演への参加」と同じ 3 つ)。
#[wasm_bindgen]
pub fn mark_attendance_options_json() -> String {
    let v: Vec<Option_> = vocabulary::ATTENDANCE_TYPES.iter().map(|t| Option_ { value: t.value, label: t.short_label }).collect();
    serde_json::to_string(&v).unwrap_or_else(|_| "[]".into())
}

/// 参加の行の text_value → 付いている形態 (`["live", …]`)。NULL・空は現地。
#[wasm_bindgen]
pub fn mark_attendance_types_json(text_value: Option<String>) -> String {
    serde_json::to_string(&attendance::attendance_types(text_value.as_deref())).unwrap_or_else(|_| "[]".into())
}

/// 1 つの形態を付ける / 外したあとの text_value。`undefined` なら参加ごと外す。
#[wasm_bindgen]
pub fn mark_attendance_set_type(current: Option<String>, attended: bool, attendance_type: &str, on: bool) -> Option<String> {
    attendance::attendance_set_type(current.as_deref(), attended, attendance_type, on)
}

/// 送るときの時刻の形 (ミリ秒 3 桁の UTC)。
#[wasm_bindgen]
pub fn mark_sync_wire_time(updated_at: &str) -> String {
    mark_sync::wire_time(updated_at)
}

/// 画面で付け外ししたときの updated_at (今。ただし前の値より必ず後)。`now_ms` は JS の Date.now()
/// (wasm の中では時計を読まない)。
#[wasm_bindgen]
pub fn mark_sync_stamp(previous: Option<String>, now_ms: f64) -> String {
    mark_sync::stamp(previous.as_deref(), now_ms as i64)
}

/// 視聴済み・円盤の印を出すか (`show_dates_json` は `["YYYY-MM-DD", …]`、`today` は JST の今日)。
/// 始まっていないライブには出さない。規則はアプリと同じ `imas_core::domain::viewing_marks`。
#[wasm_bindgen]
pub fn mark_viewing_offered(show_dates_json: &str, today: &str) -> bool {
    let dates: Vec<String> = serde_json::from_str(show_dates_json).unwrap_or_default();
    imas_core::domain::viewing_marks::viewing_marks_offered(&dates, today)
}
