import Foundation
import GRDB

struct UnitMember: Codable, FetchableRecord, PersistableRecord, Sendable {
    static let databaseTableName = "unit_members"

    var unitId: String
    var idolId: String
    /// そのユニットで歌うときの色 (`#RRGGBB`)。nil ならイメージカラー。
    var color: String?

    enum CodingKeys: String, CodingKey {
        case unitId = "unit_id"
        case idolId = "idol_id"
        case color
    }

    // MARK: - Associations

    static let unit = belongsTo(Unit.self)
    static let idol = belongsTo(Idol.self)
}
