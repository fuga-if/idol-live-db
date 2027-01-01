//! 再生画面の真ん中の切り替えの FFI 口。規則は domain::player_page。

use crate::domain::player_page::{self as d, PlayerPage};

/// 画面を開いたとき・曲が替わったとき・歌詞が届いたときに出すもの。
#[uniffi::export]
pub fn player_page_for_song(
    has_lyrics: bool,
    is_preview: bool,
    current: Option<PlayerPage>,
    chose_jacket: bool,
) -> PlayerPage {
    d::page_for_song(has_lyrics, is_preview, current, chose_jacket)
}

/// 切り替えを押したとき (選んでいるものをもう一度押したらジャケット)。
#[uniffi::export]
pub fn player_page_after_tap(current: PlayerPage, tapped: PlayerPage) -> PlayerPage {
    d::page_after_tap(current, tapped)
}
