import Foundation

/// 画面に実際に出ている言語。`Locale.current` ではなく、カタログの `i18n.language_tag` を解決して得る。
///
/// 未対応言語の端末でフォールバック中でも、実際に引かれた表の言語になる。
/// 出荷ゲート (XCSTRINGS_LANGUAGES_TO_COMPILE) で外した言語も自動で反映される。
/// Android の `DisplayLocale` と同じ規則。
struct DisplayLocale: Sendable, Equatable {
    /// "ja" / "ko"。カタログの i18n.language_tag の値そのもの。
    let languageTag: String
    /// 日付・数値の書式に使うロケール。言語と文字体系は languageTag、地域などは端末設定。
    let formattingLocale: Locale

    /// 呼ぶたびに表を引く (キャッシュしない。LocalizedStringResource と同じく作った時点の言語で固まるため)。
    static var current: DisplayLocale {
        let tag = String(localized: L10n.I18n.languageTag)
        return DisplayLocale(languageTag: tag, formattingLocale: AppLanguageChoice.locale(for: tag))
    }

    /// `choice` を選んだときに出る言語。nil は端末の設定のまま (アプリが対応しない言語の端末では基準言語)。
    static func languageTag(choosing choice: String?) -> String {
        var resource = L10n.I18n.languageTag
        resource.locale = choice.map { AppLanguageChoice.locale(for: $0) } ?? .current
        return String(localized: resource)
    }
}

extension Date {
    /// 画面の言語で日付・時刻を書く。`formatted(_:)` は端末の言語で書くので、画面に出す日付には使わない。
    func displayFormatted(_ style: Date.FormatStyle) -> String {
        formatted(style.locale(DisplayLocale.current.formattingLocale))
    }

    func displayFormatted(date: Date.FormatStyle.DateStyle, time: Date.FormatStyle.TimeStyle) -> String {
        displayFormatted(Date.FormatStyle(date: date, time: time))
    }
}

extension DisplayLocale {
    /// 日曜始まりの曜日の 1 文字 (「日」「일」)。
    var weekdaySymbols: [String] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = formattingLocale
        return calendar.veryShortStandaloneWeekdaySymbols
    }

    /// 日曜始まりの曜日の短い形 (「日」「일」「Sun」)。
    var shortWeekdaySymbols: [String] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = formattingLocale
        return calendar.shortStandaloneWeekdaySymbols
    }
}
