import Foundation
import GRDB

/// 曲がサブスク・ストアで聴ける (買える) かの記録 1 行 (`song_streams`)。**マスタ**で、同期で降ってくる。
///
/// 行が無いのは未確認。曲の詳細の「サブスク」の行と購入リンク、曲の絞り込みは
/// コア (`imas-core` `domain/song_streams.rs`) が決める。この型は GRDB へ保存するだけの器。
struct SongStreamRecord: Codable, FetchableRecord, PersistableRecord, Hashable, Sendable {
    static let databaseTableName = "song_streams"

    var songId: String
    /// `apple_music` / `itunes` / `spotify` / `youtube_music` / `amazon_music` / `line_music`。
    var service: String
    var serviceId: String?
    /// 1 = 聴ける (`itunes` は買える) / 0 = 無い。
    var available: Bool
    /// 確かめた日 (`YYYY-MM-DD`)。
    var checkedAt: String

    enum CodingKeys: String, CodingKey {
        case service, available
        case songId = "song_id"
        case serviceId = "service_id"
        case checkedAt = "checked_at"
    }
}
