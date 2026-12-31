import Foundation
import GRDB

/// 曲の項目 1 値 (`song_facets`。周年・テーマソング・アニメ・収録ゲーム・タイアップ…)。**マスタ**で、同期で降ってくる。
///
/// 項目の定義 (キーと見出し) も、検索での使い方も共有コア (`imas-core` `domain/song_facets.rs`) が決める。
/// この型は GRDB へ保存するだけの器。
struct SongFacetRecord: Codable, FetchableRecord, PersistableRecord, Identifiable, Hashable, Sendable {
    static let databaseTableName = "song_facets"

    var id: String
    var songId: String
    var facet: String
    var value: String
    /// その事実の日 (`YYYY-MM-DD` / `YYYY-MM` / `YYYY`)。分からなければ nil。
    var date: String?
    /// `official` (公式で確かめた) / `reference` (二次情報)。
    var origin: String
    var sourceUrl: String?
    var sourceNote: String?
    var sortOrder: Int64

    enum CodingKeys: String, CodingKey {
        case id, facet, value, date, origin
        case songId = "song_id"
        case sourceUrl = "source_url"
        case sourceNote = "source_note"
        case sortOrder = "sort_order"
    }
}
