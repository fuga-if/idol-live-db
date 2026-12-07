import Foundation
import GRDB

struct Brand: Codable, FetchableRecord, PersistableRecord, Identifiable, Sendable {
    static let databaseTableName = "brands"

    var id: String
    var name: String
    var shortName: String
    var color: String?
    var sortOrder: Int
    var iconUrl: String?

    enum CodingKeys: String, CodingKey {
        case id, name
        case shortName = "short_name"
        case color
        case sortOrder = "sort_order"
        case iconUrl = "icon_url"
    }
}

// MARK: - Icon Text

extension Brand {
    /// 判子の中に出す字 (「765」「デレ」「シャニ」等)。
    /// 公式ロゴは版権 NG なので、ブランドカラー背景にこの字を載せる。規則はコア。
    var iconText: String { brandStampText(brandId: id, shortName: shortName) }
}
