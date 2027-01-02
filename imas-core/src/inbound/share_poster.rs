//! 結果のシェア画像の色と折り方の FFI 面。ロジックは domain::share_poster。

use crate::domain::share_poster::{self, SharePosterColors, SharePosterText};

/// 1 位の色から、画像の地・添え字・絵の無い枠の色を作る。色が無ければ灰。
#[uniffi::export]
pub fn share_poster_colors(seed: Option<String>) -> SharePosterColors {
    share_poster::share_poster_colors(seed.as_deref())
}

/// 名前・題・コメントの、折ってよい所。
#[uniffi::export]
pub fn share_poster_text(text: String) -> SharePosterText {
    share_poster::share_poster_text(&text)
}
