//! 絵の代わりに札へ置く短い文字。
//!
//! 「何文字まで入るか」は出面の枠の都合なので `web_export` に置く。
//! 名前そのものの規則 (`Idol::short_name` 等) は domain。

/// ブランドの判子の字。アプリの判子と同じ字 (`domain::brand_label::brand_stamp_text`)。
///
/// 短い名前をそのまま入れていた頃は「シャイニーカラーズ」が 6 字で切れて
/// 「シャイニーカ」になった。判子の字はブランドごとに決めてあるのでそれを使う。
pub fn brand_glyph(brand_id: &str, short_name: &str) -> String {
    crate::domain::brand_label::brand_stamp_text(brand_id, short_name)
}
