import Foundation

/// 楽曲の検索 (検索欄の文 → 条件と札、条件 → 一覧、CD とライブの選び方) のポート。
///
/// 規則は全部コア (`imas-core` の `song_search` / `song_sentence` / `cd_series_picker` /
/// `live_picker`)。ここは呼び口と、一覧の行 (`SongWithArtists`) の組み立てだけ。
protocol SongSearchReading: Sendable {
    /// 検索欄の文・外した札・絞り込みシートの条件・端末の AI の答えから、一覧を引く条件と札を組む。
    func view(text: String, dismissed: [String], sheet: SongSearchQuery, ai: SongSearchAiShape?) async throws -> SongSearchView
    /// 打っている途中の語の候補。
    func suggest(text: String) async throws -> [SongSearchSuggestion]
    /// 端末の AI に渡す文 (拾えなかった語ごとに名前の候補を添える)。
    func aiPrompt(text: String, dismissed: [String]) async throws -> String
    /// 検索欄の文だけで何曲当たるか (絞り込みのせいで 0 曲になったときに「外すと N 曲」と出す)。
    func countTextOnly(text: String, dismissed: [String], context: SongSearchContext) async throws -> Int
    /// 条件 1 つから一覧を引く (並びもコア)。
    func search(query: SongSearchQuery, context: SongSearchContext) async throws -> SongSearchListing
    /// 条件を引くのに要るみんなのタグの id (雰囲気・ジャンル・季節や題材の条件があるとき)。
    func neededTags(query: SongSearchQuery) -> [String]
    /// 「CDシリーズで絞る」の一覧。
    func cdPicker(brandIds: [String], query: String) async throws -> [CdPickerSection]
    /// 「CDシリーズで絞る」のシリーズの中。
    func cdPickerGroup(brandIds: [String], kind: CdPickerRowKind, value: String) async throws -> CdPickerGroup
    /// 「ライブで絞る」の一覧。
    func livePicker(brandIds: [String], query: String) async throws -> [LivePickerSection]
    /// ライブ一覧の検索欄に当たったライブ (名前・読み・会場・ブランドの略称・年。空白区切りは全部)。
    func eventIdsMatchingSearch(text: String) async throws -> Set<String>
}

/// 一覧を引いた答え。
struct SongSearchListing: Sendable {
    var songs: [SongWithArtists]
    /// song_id → 行に添える一言 (「3 回」「初披露 2025.03.30 …」)。
    var notes: [String: String]
    /// song_id → 行の末尾に出す回数 (一言が回数のとき)。
    var counts: [String: Int]
    /// 最初の「近い曲」(語の一部だけが当たった曲) の song_id。この行の手前に見出しを出す。
    var firstNearId: String? = nil
    /// 実際に使った並び (おまかせのときは条件から決めたもの)。
    var sortKey: String
    var sortLabel: String
    var ascending: Bool
}
