import SwiftUI
import WidgetKit

/// 設定の「言語」。選んだ言語に、起動し直さずにアプリ全体を切り替える。
///
/// 画面の文言は `L10n.locale` がその場で変わるが、作り終えたものは自分で作り直す必要がある:
/// 曲・アイドルの名前 (スナップショットを読むときに言語が決まる)、タブの中の画面、
/// 予約済みの通知、ウィジェット。
@MainActor
@Observable
final class AppLanguage {
    static let shared = AppLanguage()

    /// 選んだ言語。nil は端末の設定に合わせる。
    private(set) var choice: String? = AppLanguageChoice.current
    /// 名前まで新しい言語で読み直せた回数。タブと横メニューはこれを id にして作り直す。
    private(set) var generation = 0

    private init() {}

    /// いま画面に出す言語。`choice` を読むので、画面はこれを通すと切り替えに追従する。
    var displayLocale: DisplayLocale {
        _ = choice
        return .current
    }

    /// 選べる言語 (ビルドに入っている言語)。i18n/config.json の channel を上げると増える。
    static let options: [String] = {
        let order = ["ja", "ko", "en", "zh-Hans"]
        let built = Set(Bundle.main.localizations).subtracting(["Base"]).union(["ja"])
        return order.filter(built.contains) + built.subtracting(order).sorted()
    }()

    func choose(_ tag: String?) {
        guard tag != choice else { return }
        let shown = DisplayLocale.languageTag(choosing: tag)
        // コアを先に変える。逆にすると、間に作られたコアの文言が新しい言語の分として覚えられてしまう。
        setDisplayLanguage(tag: shown)
        AppLanguageChoice.set(tag)
        choice = tag
        AppAnalytics.tap("language.\(tag ?? "device")")
        Task { await rebuild() }
    }

    private func rebuild() async {
        // 名前を読み直してから作り直す (先に作り直すと、画面が前の言語の名前を読む)。
        await AppContainer.shared.coreSnapshot.reload()
        await VoiceActorDirectory.shared.load(force: true)
        await ArticleNameBook.shared.forget()
        await NowPlayingModel.shared.reload()
        generation += 1
        WidgetCenter.shared.reloadAllTimelines()
        guard !ProcessInfo.processInfo.isRunningTests else { return }
        await NotificationService.shared.rescheduleAll(database: .shared)
        await WidgetImageBridge.sync(database: .shared)
        await MyRecordsModel.shared.loadLocal()
        await PDeskModel.shared.load()
    }
}

extension DisplayLocale {
    /// 言語の名前を、その言語で (「日本語」「한국어」「English」)。何語の表示中でも同じ字になる。
    static func nativeName(of tag: String) -> String {
        name(of: tag, in: Locale(identifier: tag))
    }

    /// 言語の名前を、画面の言語で (「韓国語」「일본어」)。
    static func displayName(of tag: String) -> String {
        name(of: tag, in: current.formattingLocale)
    }

    private static func name(of tag: String, in locale: Locale) -> String {
        locale.localizedString(forIdentifier: tag) ?? tag
    }
}
