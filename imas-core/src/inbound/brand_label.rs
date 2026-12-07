//! ブランドの判子の字と通称の FFI 面。ロジックは domain::brand_label。

use crate::domain::brand_label as label;

/// 判子の中に出す字 (「デレ」「シャニ」等)。短い名前が長くても枠に入る字数にする。
#[uniffi::export]
pub fn brand_stamp_text(brand_id: String, short_name: String) -> String {
    label::brand_stamp_text(&brand_id, &short_name)
}

/// 画面には出さない通称 (「デレマス」「シャニマス」等)。照合にだけ使う。
#[uniffi::export]
pub fn brand_nicknames(brand_id: String) -> Vec<String> {
    label::brand_nicknames(&brand_id).iter().map(|s| s.to_string()).collect()
}
