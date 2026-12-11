//! 自分のプロフィール画像の FFI 面。規則は domain::user_avatar (通信の契約は imas-live-api routes/avatars.ts)。

use crate::domain::user_avatar::{self, UserAvatarCropRect, UserAvatarPan, UserAvatarTexts};

/// 画像が無いときの判子に書く 1 字。
#[uniffi::export]
pub fn user_avatar_monogram(display_name: String) -> String {
    user_avatar::user_avatar_monogram(&display_name)
}

/// 拡大率とずれを、枠に空きを作らない範囲に収める。
#[uniffi::export]
pub fn user_avatar_clamp_pan(image_w: f64, image_h: f64, viewport: f64, pan: UserAvatarPan) -> UserAvatarPan {
    user_avatar::user_avatar_clamp_pan(image_w, image_h, viewport, pan)
}

/// 枠に見えている正方形を、元の画像の px に直す。
#[uniffi::export]
pub fn user_avatar_crop_rect(image_w: f64, image_h: f64, viewport: f64, pan: UserAvatarPan) -> UserAvatarCropRect {
    user_avatar::user_avatar_crop_rect(image_w, image_h, viewport, pan)
}

/// 決まった言葉。
#[uniffi::export]
pub fn user_avatar_texts() -> UserAvatarTexts {
    user_avatar::user_avatar_texts()
}

/// 変更・削除が断られたときの 1 行。
#[uniffi::export]
pub fn user_avatar_rejection_message(status: u16, response_json: String) -> String {
    user_avatar::user_avatar_rejection_message(status, &response_json)
}

/// 上げる正方形の一辺 (px)。
#[uniffi::export]
pub fn user_avatar_edge() -> u32 {
    user_avatar::USER_AVATAR_EDGE
}

/// 縮めた JPEG の品質。
#[uniffi::export]
pub fn user_avatar_jpeg_quality() -> f64 {
    user_avatar::USER_AVATAR_JPEG_QUALITY
}

/// 切り抜きで拡大できる上限。
#[uniffi::export]
pub fn user_avatar_max_zoom() -> f64 {
    user_avatar::USER_AVATAR_MAX_ZOOM
}

/// 出してよいプロフィール画像の URL か (自前で上げたものと Google ログインの写真)。
#[uniffi::export]
pub fn user_avatar_accepts_url(url: String) -> bool {
    user_avatar::user_avatar_accepts_url(&url)
}

/// 「画像を外す」の確かめの文 (上げた画像か Google の写真かで外したあとが違う)。
#[uniffi::export]
pub fn user_avatar_remove_confirm(current_url: String) -> String {
    user_avatar::user_avatar_remove_confirm(&current_url)
}

/// 表示名がメールアドレスの形か (表示名としては出さない)。
#[uniffi::export]
pub fn user_display_name_is_email(name: String) -> bool {
    user_avatar::user_display_name_is_email(&name)
}

/// 自分の頭に出す名前 (空・メールの形なら「@ID」か「プロデューサー」)。
#[uniffi::export]
pub fn user_display_name_shown(name: Option<String>, handle: Option<String>) -> String {
    user_avatar::user_display_name_shown(name.as_deref(), handle.as_deref())
}
