import SwiftUI

/// セトリタブの「一覧／歌唱表」の切り替え。
enum ShowPageSetlistView: String, CaseIterable, Hashable {
    case list
    case matrix

    var label: String {
        switch self {
        case .list: String(localized: L10n.Events.setlistViewList)
        case .matrix: String(localized: L10n.Events.setlistViewMatrix)
        }
    }
}
