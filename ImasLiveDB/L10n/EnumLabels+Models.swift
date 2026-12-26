import Foundation

// rawValue を保存している enum と、Domain (Foundation だけの純粋な層) の型の、画面に出す名前。
// rawValue と Domain 側の文字列は変えない。画面にはこちらを使う。

extension SongCollectFilter {
    var displayName: String {
        switch self {
        case .all: String(localized: L10n.Songs.filterAll)
        case .collected: String(localized: L10n.Models.collectFilterCollected)
        case .uncollected: String(localized: L10n.Models.collectFilterUncollected)
        }
    }
}

extension SongSortOrder {
    var displayName: String {
        switch self {
        case .titleKana: String(localized: L10n.Idols.sortKana)
        case .releaseDate: String(localized: L10n.Models.songSortReleaseDate)
        case .performanceCount: String(localized: L10n.Models.songSortPerformances)
        case .collectedCount: String(localized: L10n.Models.songSortCollectedCount)
        case .collectedRate: String(localized: L10n.Models.songSortCollectedRate)
        }
    }
}

extension TimelineLane {
    var displayName: String {
        switch self {
        case .milestone: String(localized: L10n.Models.timelineLaneMilestone)
        case .live: String(localized: L10n.Models.timelineLaneLive)
        case .music: String(localized: L10n.Models.timelineLaneMusic)
        case .other: String(localized: L10n.Models.timelineLaneOther)
        }
    }
}

extension InputLimits {
    /// 「N / 上限文字」の数え。単位の付かない画面は今までどおり `counter(_:_:separator:unit:)` に空の単位を渡す。
    static func displayCounter(_ field: InputField, _ text: String) -> String {
        String(localized: L10n.Models.inputCounter(
            length: Int(inputLength(field: field, text: text)), max: Self.max(field)))
    }
}
