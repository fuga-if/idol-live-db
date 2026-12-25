import Foundation

// rawValue を端末に保存している (`@AppStorage`) 日本語の enum の、画面に出す名前。
// rawValue は保存値なので変えない。画面にはこちらを使う。

extension IdolSortOrder {
    var displayName: String {
        switch self {
        case .official: String(localized: L10n.Idols.sortOfficial)
        case .nameKana: String(localized: L10n.Idols.sortKana)
        case .age: String(localized: L10n.Idols.sortAge)
        case .height: String(localized: L10n.Idols.sortHeight)
        case .weight: String(localized: L10n.Idols.sortWeight)
        case .birthday: String(localized: L10n.Idols.sortBirthday)
        case .debut: String(localized: L10n.Idols.sortDebut)
        }
    }
}

extension IdolSearchTarget {
    var displayName: String {
        switch self {
        case .name: String(localized: L10n.Idols.targetName)
        case .voiceActor: String(localized: L10n.Idols.targetCv)
        }
    }
}

extension IdolDisplayMode {
    var displayName: String {
        switch self {
        case .idolName: String(localized: L10n.Idols.targetName)
        case .cvName: String(localized: L10n.Idols.targetCv)
        }
    }
}
