//! 称号ガチャの FFI 面。ロジックは domain::gacha。
//!
//! | 画面 | 呼ぶもの |
//! |---|---|
//! | ガチャ画面のブランドの印 | [`gacha_brand_ids`] |
//! | 横に並ぶ券 (中身・コンプリートまでの残り) | [`SnapshotStore::gacha_tickets`] |
//! | 出る称号 | [`SnapshotStore::gacha_contents`] |
//! | 好きなSSRを選ぶ | [`SnapshotStore::gacha_pick_sheet`] |
//! | 開いたときの帯 | [`gacha_shows_entry_band`] |
//! | 1回引く・10連引く | [`gacha_draw_buttons`] / [`gacha_draw_note`] / 足りないとき [`gacha_not_enough_text`] |
//! | 値段と出る割合シート | [`gacha_rates_sheet`] |
//! | ポイントがつくことシート | [`gacha_points_sheet`] |
//! | 演出・1 枚ずつ・リザルトの光 | [`crate::inbound::gacha_show::GachaShowScript`] |
//! | 1 回・10 回の結果の札 | [`SnapshotStore::gacha_item_detail`] / [`gacha_repeat_badge`] / [`gacha_kind_tag`] |
//! | 集めた称号・付ける称号を選ぶ | [`SnapshotStore::gacha_title_shelf`] |

use crate::domain::gacha::{
    self as g, GachaCost, GachaDrawButton, GachaPointRuleInput,
    GachaPointsSheet, GachaPoolCount, GachaRarity, GachaRatesSheet, GachaTitleInput,
};
use crate::domain::gacha_collection::{self as gc, GachaEntry, GachaOwnedFilter, GachaPickSheet, GachaTicket};
use crate::domain::gacha_titles::{self as gt, GachaTitleQuery, GachaTitleShelf};
use crate::inbound::snapshot_store::{SnapshotError, SnapshotStore};

#[uniffi::export]
impl SnapshotStore {
    /// 横に並ぶ券 (ALL → 楽曲 → 各ブランド)。`seed` は絵を選ぶ種 (日付を渡すと、日ごとに変わる)。
    pub fn gacha_tickets(&self, titles: Vec<GachaTitleInput>, seed: u32) -> Result<Vec<GachaTicket>, SnapshotError> {
        Ok(gc::tickets(&*self.current()?, &titles, seed))
    }

    /// 出る称号の一覧 (1 種類ぶん)。`brand` None は ALL。`within` は楽曲の券の中で絞り込むブランド。
    pub fn gacha_contents(
        &self,
        brand: Option<String>,
        kind: g::GachaItemKind,
        within: Option<String>,
        filter: GachaOwnedFilter,
        titles: Vec<GachaTitleInput>,
    ) -> Result<Vec<GachaEntry>, SnapshotError> {
        Ok(gc::contents(&*self.current()?, brand.as_deref(), kind, within.as_deref(), filter, &titles))
    }

    /// 「好きなSSRを選ぶ」の候補。`brand` は引いたガチャ (None は ALL)。
    pub fn gacha_pick_sheet(&self, brand: Option<String>, titles: Vec<GachaTitleInput>) -> Result<GachaPickSheet, SnapshotError> {
        Ok(gc::pick_sheet(&*self.current()?, brand.as_deref(), &titles))
    }

    /// 集めた称号 (種類・ブランド・並べ方・検索)。
    pub fn gacha_title_shelf(&self, titles: Vec<GachaTitleInput>, query: GachaTitleQuery) -> Result<GachaTitleShelf, SnapshotError> {
        Ok(gt::title_shelf(&*self.current()?, &titles, &query))
    }

    /// 当たる候補の数。`brand` None は ALL。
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

/// 楽曲のガチャを表す `brand` の値。
#[uniffi::export]
pub fn gacha_songs_id() -> String {
    g::GACHA_SONGS.into()
}

/// 1 回引く・10 連引くのボタン。`brand` は None なら ALL。`daily_free` は ALL の 10 連の無料を今日まだ使っていないか。
#[uniffi::export]
pub fn gacha_draw_buttons(cost: GachaCost, brand: Option<String>, daily_free: bool, balance: u32) -> Vec<GachaDrawButton> {
    g::draw_buttons(cost, brand.as_deref(), daily_free, balance)
}

/// 引くボタンの上の一言。`brand` は None なら ALL。
#[uniffi::export]
pub fn gacha_draw_note(brand: Option<String>, complete: bool) -> String {
    g::draw_note(brand.as_deref(), complete)
}

/// アプリを開いたときの帯を見せるか。日付は日本時間 (`2026-12-27`)。
#[uniffi::export]
pub fn gacha_shows_entry_band(daily_free: bool, today: String, closed_day: Option<String>) -> bool {
    gc::shows_entry_band(daily_free, &today, closed_day.as_deref())
}

/// 種類の文字列 (`"song"`) を読む。知らないものは None。
#[uniffi::export]
pub fn gacha_parse_kind(kind: String) -> Option<g::GachaItemKind> {
    g::GachaItemKind::parse(&kind)
}

/// サーバーに渡す種類の文字列 (`GachaItemKind::Song` → `"song"`)。
#[uniffi::export]
pub fn gacha_kind_id(kind: g::GachaItemKind) -> String {
    kind.id().into()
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

/// 値段と出る割合。`pool` はそのガチャの候補の数 (1 つあたりの割合に使う)。
#[uniffi::export]
pub fn gacha_rates_sheet(pool: Option<GachaPoolCount>) -> GachaRatesSheet {
    g::rates_sheet(pool.as_ref())
}

/// ポイントがつくこと。`daily_cap` はサーバーの値 (無ければ 0 を渡すと既定の 100)。
#[uniffi::export]
pub fn gacha_points_sheet(rules: Vec<GachaPointRuleInput>, daily_cap: u32) -> GachaPointsSheet {
    g::points_sheet(&rules, if daily_cap == 0 { g::GACHA_DAILY_CAP } else { daily_cap })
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

/// 種類の名前 (「曲」「アイドル」「ユニット」「公演」)。
#[uniffi::export]
pub fn gacha_kind_label(kind: g::GachaItemKind) -> String {
    kind.label().into()
}

/// 札の英字の小見出し (`"event"` → `"LIVE"`)。
#[uniffi::export]
pub fn gacha_kind_tag(kind: String) -> String {
    g::GachaItemKind::parse(&kind).map(|k| k.tag().to_string()).unwrap_or_default()
}

/// 結果の札の右肩 (「R→SR」「SSRを選べる」)。
#[uniffi::export]
pub fn gacha_repeat_badge(rarity: String, promoted_from: Option<String>, has_pick: bool, count: u32) -> Option<String> {
    g::repeat_badge(&rarity, promoted_from.as_deref(), has_pick, count)
}

