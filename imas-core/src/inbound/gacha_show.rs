//! 称号ガチャの演出の FFI 面。ロジックは domain::gacha_show。
//!
//! 画面は [`GachaShowScript`] を 1 つ作り、描くたびに今の時刻の光を引く。

use crate::domain::gacha::{GachaEffectInput, GachaItemInput};
use crate::domain::gacha_show::{self as g, GachaBoardShot, GachaClipInfo, GachaLight, GachaShowPlan, GachaTapAction};

/// 演出 1 回分の台本。
#[derive(uniffi::Object)]
pub struct GachaShowScript(g::Show);

#[uniffi::export]
impl GachaShowScript {
    #[uniffi::constructor]
    pub fn new(effect: GachaEffectInput, items: Vec<GachaItemInput>) -> Self {
        Self(g::Show::new(&effect, &items))
    }

    pub fn plan(&self) -> GachaShowPlan {
        self.0.plan()
    }

    /// タップの前 (画面を開いてからの ms)。
    pub fn waiting_light(&self, ms: u32) -> GachaLight {
        self.0.waiting_light(ms)
    }

    /// 開演してからの ms。
    pub fn venue_light(&self, ms: u32) -> GachaLight {
        self.0.venue_light(ms)
    }

    /// `index` 枚目が出てからの ms。`clock_ms` は明かりの揺れ用の通しの時刻。
    pub fn card_light(&self, index: u32, ms: u32, clock_ms: u32) -> GachaLight {
        self.0.card_light(index, ms, clock_ms)
    }

    /// リザルトを出してからの ms。
    pub fn result_light(&self, ms: u32, clock_ms: u32) -> GachaLight {
        self.0.result_light(ms, clock_ms)
    }

    /// 1 枚ずつの場面でモニターに出す札。
    pub fn card_board(&self, index: u32, ms: u32) -> GachaBoardShot {
        self.0.card_board(index, ms)
    }

    /// リザルトでモニターに出す札。`from` は直前まで出ていた札。
    pub fn result_board(&self, from: Option<u32>, ms: u32) -> GachaBoardShot {
        self.0.result_board(from, ms)
    }

    pub fn card_tap(&self, index: u32, ms: u32) -> GachaTapAction {
        self.0.card_tap(index, ms)
    }
}

/// 会場の動画の決まり。
#[uniffi::export]
pub fn gacha_clip_infos() -> Vec<GachaClipInfo> {
    g::clip_infos()
}

/// 演出で鳴らす音のファイル名 (拡張子なし)。
#[uniffi::export]
pub fn gacha_sound_names() -> Vec<String> {
    g::sound_names()
}
