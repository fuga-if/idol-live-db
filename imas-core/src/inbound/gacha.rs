//! 称号ガチャの FFI 面。ロジックは domain::gacha。
//!
//! | 画面 | 呼ぶもの |
//! |---|---|
//! | ガチャ画面のブランドの印 | [`gacha_brand_ids`] |
//! | 当たる候補 | [`SnapshotStore::gacha_pool_count`] |
//! | 1回引く・10回引く | [`gacha_draw_buttons`] / 足りないとき [`gacha_not_enough_text`] |
//! | 値段と出る割合シート | [`gacha_rates_sheet`] |
//! | ポイントがつくことシート | [`gacha_points_sheet`] |
//! | 演出 | [`gacha_effect_plan`] / UR 765AS の客席 [`gacha_as765_colors`] |
//! | めくる | [`gacha_reveal_sequence`] |
//! | 1 回・10 回の結果の札 | [`SnapshotStore::gacha_item_detail`] / [`gacha_dup_badge`] / [`gacha_kind_tag`] |
//! | 称号の一覧 | [`gacha_title_groups`] |

use crate::domain::gacha::{
    self as g, GachaCost, GachaDrawButton, GachaEffectInput, GachaEffectPlan, GachaItemInput, GachaPointRuleInput,
    GachaPointsSheet, GachaPoolCount, GachaRarity, GachaRatesSheet, GachaTitleGroup, GachaTitleInput, GachaWornInput,
};
use crate::inbound::snapshot_store::{SnapshotError, SnapshotStore};

#[uniffi::export]
impl SnapshotStore {
    /// 当たる候補の数。`brand` None は「すべて」。
    pub fn gacha_pool_count(&self, brand: Option<String>) -> Result<GachaPoolCount, SnapshotError> {
        Ok(g::pool_count(&*self.current()?, brand.as_deref()))
    }

    /// 結果の札の 2 行目 (「ミリオン・出演 115公演」)。`kind` はサーバーの文字列のまま。
    pub fn gacha_item_detail(&self, kind: String, id: String) -> Result<Option<String>, SnapshotError> {
        let Some(kind) = g::GachaItemKind::parse(&kind) else { return Ok(None) };
        Ok(g::item_detail(&*self.current()?, kind, &id))
    }
}

/// ブランドの印を並べる順 (「すべて」は含まない)。
#[uniffi::export]
pub fn gacha_brand_ids() -> Vec<String> {
    g::GACHA_BRANDS.iter().map(|s| s.to_string()).collect()
}

/// 1 回引く・10 回引くのボタン。
#[uniffi::export]
pub fn gacha_draw_buttons(cost: GachaCost, brand_selected: bool, first_draw_free: bool, balance: u32) -> Vec<GachaDrawButton> {
    g::draw_buttons(cost, brand_selected, first_draw_free, balance)
}

/// 値段の既定値 (サーバーの値がまだ読めていないとき)。
#[uniffi::export]
pub fn gacha_default_cost() -> GachaCost {
    GachaCost::default()
}

/// ポイントが足りないときの一言。
#[uniffi::export]
pub fn gacha_not_enough_text(balance: u32, price: u32) -> String {
    g::not_enough_text(balance, price)
}

#[uniffi::export]
pub fn gacha_rates_sheet() -> GachaRatesSheet {
    g::rates_sheet()
}

/// ポイントがつくこと。`daily_cap` はサーバーの値 (無ければ 0 を渡すと既定の 100)。
#[uniffi::export]
pub fn gacha_points_sheet(rules: Vec<GachaPointRuleInput>, daily_cap: u32) -> GachaPointsSheet {
    g::points_sheet(&rules, if daily_cap == 0 { g::GACHA_DAILY_CAP } else { daily_cap })
}

#[uniffi::export]
pub fn gacha_effect_plan(effect: GachaEffectInput, items: Vec<GachaItemInput>) -> GachaEffectPlan {
    g::effect_plan(&effect, &items)
}

/// 765AS の UR の小ネタで客席のペンライトが変わる色 (端から順)。
#[uniffi::export]
pub fn gacha_as765_colors() -> Vec<String> {
    g::AS765_COLORS.iter().map(|s| s.to_string()).collect()
}

#[uniffi::export]
pub fn gacha_reveal_sequence(rarity: String, from: Option<String>) -> Vec<GachaRarity> {
    g::reveal_sequence(&rarity, from.as_deref())
}

/// レア度の文字列 (`"SR"`) を読む。知らないものは None。
#[uniffi::export]
pub fn gacha_parse_rarity(rarity: String) -> Option<GachaRarity> {
    GachaRarity::parse(&rarity)
}

/// レア度の表記 (`GachaRarity::Sr` → `"SR"`)。
#[uniffi::export]
pub fn gacha_rarity_label(rarity: GachaRarity) -> String {
    rarity.label().into()
}

/// 札の英字の小見出し (`"event"` → `"LIVE"`)。
#[uniffi::export]
pub fn gacha_kind_tag(kind: String) -> String {
    g::GachaItemKind::parse(&kind).map(|k| k.tag().to_string()).unwrap_or_default()
}

/// 結果の札の右肩 (2 枚目以降なら「2枚目」)。
#[uniffi::export]
pub fn gacha_dup_badge(count: u32) -> Option<String> {
    g::dup_badge(count)
}

#[uniffi::export]
pub fn gacha_title_groups(titles: Vec<GachaTitleInput>, worn: Option<GachaWornInput>) -> Vec<GachaTitleGroup> {
    g::title_groups(&titles, worn.as_ref())
}
