import SwiftUI

// MARK: - CalendarEntryBar

/// 1 イベントの色帯。ブランド色背景 + 省スペーステキスト。
/// 週の表の終日レーンで使う (月のますは線と文字だけ)。
struct CalendarEntryBar: View {
    let entry: CalendarEntry
    var height: CGFloat = 11
    @Environment(\.colorScheme) private var scheme

    private var label: String {
        switch entry {
        case .show(let row): return row.eventName
        case .release(_, let songs):
            return songs.first.map { $0.title } ?? String(localized: L10n.Calendar.filterRelease)
        case .birthday(let idol, _):
            return idol.name
        case .staffBirthday(let staff, _):
            return staff.name
        case .anniversary(let ann, _):
            // 帯は狭いので「ラベル」だけ。N周年は日詳細で見せる。
            return ann.label
        case .personal(let event):
            return event.title
        case .ticket(let row):
            return "\(row.kind.label)・\(row.eventName)"
        }
    }

    var body: some View {
        ImasDayBar(text: label, fill: entry.accentColor(scheme: scheme), ink: entry.accentInk(scheme: scheme), height: height)
    }
}
