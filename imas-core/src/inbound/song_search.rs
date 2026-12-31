//! 楽曲の検索 (クエリ・文・CD とライブの選び方・ライブ一覧の検索) の FFI 面。
//! ロジックは domain::song_search / song_sentence / cd_series_picker / live_picker。

use super::snapshot_store::{SnapshotError, SnapshotStore};
use crate::domain::cd_series_picker::{self, CdPickerGroup, CdPickerRowKind, CdPickerSection};
use crate::domain::event_list_queries::event_ids_matching_search;
use crate::domain::live_picker::{self, LivePickerSection};
use crate::domain::song_search::{
    self, effective_sort, SongSearchContext, SongSearchQuery, SongSearchSortOption,
};
use crate::domain::song_topics;
use crate::domain::song_sentence::{self, SongSearchAiShape, SongSearchView};

/// 一覧の 1 行。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct SongSearchRow {
    pub song_id: String,
    /// 行に添える一言 (`3 回` / `初披露 2025.03.30 …`)。
    pub note: Option<String>,
    /// 一言が回数のときの回数 (行の末尾に数字で出すとき)。
    pub count: Option<u32>,
    /// 語の一部だけが当たった「近い曲」(この行から下に「近い曲」の見出しを出す)。
    pub near: bool,
}

/// 一覧を引いた答え。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct SongSearchResult {
    pub rows: Vec<SongSearchRow>,
    /// 実際に使った並び (おまかせのときは条件から決めたもの)。
    pub sort_key: String,
    pub sort_label: String,
    pub ascending: bool,
}

#[uniffi::export]
impl SnapshotStore {
    /// クエリ 1 つから、当たった曲を並び順どおりに返す。
    pub fn song_search(
        &self,
        query: SongSearchQuery,
        context: SongSearchContext,
    ) -> Result<SongSearchResult, SnapshotError> {
        let snap = self.current()?;
        let (sort, ascending) = effective_sort(&query);
        let rows = song_search::song_search(&snap, &query, &context)
            .into_iter()
            .map(|h| SongSearchRow {
                song_id: snap.songs[h.song as usize].id.clone(),
                note: h.note,
                count: h.count,
                near: h.near,
            })
            .collect();
        Ok(SongSearchResult {
            rows,
            sort_key: sort.key().to_string(),
            sort_label: sort.label().to_string(),
            ascending,
        })
    }

    /// 検索欄の文・外した札・絞り込みシートの条件・端末の AI の答えから、一覧を引くクエリと札を組む。
    /// `today` は `YYYY-MM-DD` (「去年」「今年」の基準)。
    pub fn song_search_view(
        &self,
        text: String,
        dismissed: Vec<String>,
        sheet: SongSearchQuery,
        ai: Option<SongSearchAiShape>,
        today: String,
    ) -> Result<SongSearchView, SnapshotError> {
        let snap = self.current()?;
        Ok(song_sentence::song_search_view(&snap, &text, &dismissed, &sheet, ai.as_ref(), &today))
    }

    /// 打っている途中の語の候補 (検索欄の下に出す行)。
    pub fn song_search_suggest(
        &self,
        text: String,
        today: String,
    ) -> Result<Vec<song_sentence::SongSearchSuggestion>, SnapshotError> {
        let snap = self.current()?;
        Ok(song_sentence::song_search_suggest(&snap, &text, &today))
    }

    /// 端末の AI に渡す文 (拾えなかった語ごとに名前の候補を添える)。
    pub fn song_search_ai_prompt(&self, text: String, dismissed: Vec<String>, today: String) -> Result<String, SnapshotError> {
        let snap = self.current()?;
        Ok(song_sentence::song_search_ai_prompt(&snap, &text, &dismissed, &today))
    }

    /// 検索欄の文だけ (絞り込みシート・スコープの条件を外した) で何曲当たるか。
    /// 絞り込みのせいで 0 曲になったとき「外すと N 曲」と出すため。
    pub fn song_search_count_text_only(
        &self,
        text: String,
        dismissed: Vec<String>,
        context: SongSearchContext,
        today: String,
    ) -> Result<u32, SnapshotError> {
        let snap = self.current()?;
        let read = song_sentence::parse_song_sentence(&snap, &text, &dismissed, &today);
        Ok(song_search::song_search(&snap, &read.query, &context).len() as u32)
    }

    /// 絞り込みシートの条件を札にする (検索欄の文が無いときの札)。
    pub fn song_search_chips(&self, query: SongSearchQuery) -> Result<Vec<song_search::SearchChip>, SnapshotError> {
        let snap = self.current()?;
        Ok(song_search::query_chips(&snap, &query))
    }

    /// JSON (新しい形でも旧い `SongQuery` の形でも) からクエリを読む。読めなければ既定。
    pub fn song_search_query_from_json(&self, json: String) -> Result<SongSearchQuery, SnapshotError> {
        let snap = self.current()?;
        Ok(SongSearchQuery::from_json(&snap, &json).unwrap_or_default())
    }

    /// 「CDシリーズで絞る」の一覧。
    pub fn cd_picker(&self, brand_ids: Vec<String>, query: String) -> Result<Vec<CdPickerSection>, SnapshotError> {
        let snap = self.current()?;
        Ok(cd_series_picker::cd_picker(&snap, &brand_ids, &query))
    }

    /// 「CDシリーズで絞る」のシリーズの中 (配信のシングル・あるアイドルの CD も)。
    pub fn cd_picker_group(
        &self,
        brand_ids: Vec<String>,
        kind: CdPickerRowKind,
        value: String,
    ) -> Result<CdPickerGroup, SnapshotError> {
        let snap = self.current()?;
        Ok(cd_series_picker::cd_picker_group(&snap, &brand_ids, kind, &value))
    }

    /// 「ライブで絞る」の一覧 (年ごと・新しい順)。
    pub fn live_picker(&self, brand_ids: Vec<String>, query: String) -> Result<Vec<LivePickerSection>, SnapshotError> {
        let snap = self.current()?;
        Ok(live_picker::live_picker(&snap, &brand_ids, &query))
    }

    /// ライブ一覧の検索欄に当たったライブの id (`EventFilterCriteria::search_event_ids` に渡す)。
    pub fn event_ids_matching_search(&self, text: String) -> Result<Vec<String>, SnapshotError> {
        let snap = self.current()?;
        Ok(event_ids_matching_search(&snap, &text))
    }
}

/// 既定のクエリ (一覧を開いたときの条件)。
/// 検索欄の例の文 (プレースホルダで入れ替えて見せ、押せばその文で探す)。
#[uniffi::export]
pub fn song_search_examples() -> Vec<String> {
    song_sentence::song_search_examples()
}

#[uniffi::export]
pub fn song_search_default_query() -> SongSearchQuery {
    SongSearchQuery::default()
}

/// 札の鍵で条件を外す。
#[uniffi::export]
pub fn song_search_remove_chip(query: SongSearchQuery, key: String) -> SongSearchQuery {
    song_search::remove_chip(&query, &key)
}

/// 2 つのクエリを合わせる (`add` が後から足したもの)。
#[uniffi::export]
pub fn song_search_merge(base: SongSearchQuery, add: SongSearchQuery) -> SongSearchQuery {
    base.merged(&add)
}

/// 並べ替えの選択肢。
#[uniffi::export]
pub fn song_search_sort_options(with_user_marks: bool) -> Vec<SongSearchSortOption> {
    song_search::sort_options(with_user_marks)
}

/// クエリを JSON にする (保存・Web の URL 用)。
#[uniffi::export]
pub fn song_search_query_to_json(query: SongSearchQuery) -> String {
    serde_json::to_string(&query).unwrap_or_else(|_| "{}".to_string())
}

/// クエリを引くのに要るタグの id。空でなければ、そのタグが付いた曲を引いて `SongSearchContext::tag_votes` に入れる。
#[uniffi::export]
pub fn song_search_needed_tags(query: SongSearchQuery) -> Vec<String> {
    song_topics::needed_tag_ids(&query)
}

/// 端末の記録 (マーク) を見る条件があるか。あれば一覧を開くたびに読み直す。
#[uniffi::export]
pub fn song_search_uses_user_marks(query: SongSearchQuery) -> bool {
    query.uses_user_marks()
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::test_support::bundle_store;

    #[test]
    fn ffi_surface_smoke() {
        let store = bundle_store();
        let view = store
            .song_search_view("千早が武道館で歌った曲".into(), vec![], song_search_default_query(), None, "2026-12-20".into())
            .unwrap();
        let result = store.song_search(view.query.clone(), SongSearchContext::default()).unwrap();
        assert_eq!(result.rows.len(), 40);
        assert_eq!(result.sort_key, "performance");
        let removed = song_search_remove_chip(view.query, "performed:0:venue:日本武道館".into());
        assert!(removed.performed[0].venues.is_empty());
        assert!(!store.cd_picker(vec![], String::new()).unwrap().is_empty());
        assert!(!store.live_picker(vec![], String::new()).unwrap().is_empty());
        assert_eq!(store.event_ids_matching_search("日本武道館".into()).unwrap().len(), 19);
        let json = song_search_query_to_json(song_search_default_query());
        assert_eq!(store.song_search_query_from_json(json).unwrap(), song_search_default_query());
    }
}
