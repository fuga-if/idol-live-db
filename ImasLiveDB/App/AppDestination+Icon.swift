import SwiftUI

/// 行き先のアイコン。並び・見出しはコア (`appNavigationSections`) が持ち、
/// SF Symbols の名前 (Android は Material の別物になる) と、表示する名前 (言語ごとに訳す) を OS 側で引く。
extension AppDestination {
    var systemImage: String {
        switch self {
        case .schedule: return "calendar"
        case .events: return "music.mic"
        case .songs: return "music.note.list"
        case .idols: return "person.3"
        case .produce: return "star.fill"
        case .stats: return "chart.bar.xaxis"
        case .timeline: return "calendar.day.timeline.left"
        case .polls: return "chart.bar.doc.horizontal"
        case .callGuide: return "hands.clap.fill"
        case .communityActivity: return "person.2.fill"
        case .tagActivity: return "flame.fill"
        case .games: return "gamecontroller.fill"
        case .chat: return "bubble.left.and.text.bubble.right"
        }
    }

    /// 表示する名前。日本語はコアの文言と同じ (CoreLabelParityTests が見る)。
    var label: String { String(localized: labelResource) }

    var labelResource: LocalizedStringResource {
        switch self {
        case .schedule: L10n.Nav.destinationSchedule
        case .events: L10n.Nav.destinationEvents
        case .songs: L10n.Nav.destinationSongs
        case .idols: L10n.Nav.destinationIdols
        case .produce: L10n.Nav.destinationProduce
        case .stats: L10n.Nav.destinationStats
        case .timeline: L10n.Nav.destinationTimeline
        case .polls: L10n.Nav.destinationPolls
        case .callGuide: L10n.Nav.destinationCallGuide
        case .communityActivity: L10n.Nav.destinationCommunityActivity
        case .tagActivity: L10n.Nav.destinationTagActivity
        case .games: L10n.Nav.destinationGames
        case .chat: L10n.Nav.destinationChat
        }
    }

    var analyticsKey: String { AppDestination.analyticsKeys[self] ?? "" }

    // 名前を引くだけなので、出せる行き先をぜんぶ (歌詞あり・連携あり) で引く。
    private static let items = tabBarChoices(lyricsAvailable: true, chatConnected: true)
    private static let analyticsKeys = Dictionary(uniqueKeysWithValues: items.map { ($0.destination, $0.analyticsKey) })
}
