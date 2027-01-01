import Foundation

/// アプリの中で選んだ表示言語。nil は「端末の設定に合わせる」(iOS の設定のアプリごとの言語を含む)。
///
/// App Group に置き、ウィジェット拡張も同じ値を読む (拡張には、アプリの中で選んだ言語が OS から渡らない)。
/// 拡張のプロセスは生き続けることがあるので、値は覚えずに毎回読む。
/// `AppleLanguages` は書き換えない (公開 API ではなく、OS の設定の画面とも食い違う)。
///
/// (アプリ本体とウィジェット拡張の両方に含まれる。Foundation 以外に依存しないこと)
enum AppLanguageChoice {
    static let key = "app_language"
    /// UserDefaults はスレッドから安全に呼べる (Sendable の印が無いだけ)。
    private nonisolated(unsafe) static let defaults = UserDefaults(suiteName: WidgetShared.appGroupId)

    /// ビルドに入っている言語。i18n/config.json の channel を上げると増える。
    static let builtLanguages: Set<String> = Set(Bundle.main.localizations).subtracting(["Base"]).union(["ja"])

    /// 言語のタグ ("ja" / "ko")。次の版で外した言語が残っていたら、選んでいないのと同じに扱う
    /// (訳の無い言語で引くと、OS は端末の言語ではなく英語の表を選ぶ)。
    static var current: String? {
        defaults?.string(forKey: key).flatMap { builtLanguages.contains($0) ? $0 : nil }
    }

    static func set(_ tag: String?) {
        if let tag { defaults?.set(tag, forKey: key) } else { defaults?.removeObject(forKey: key) }
    }

    /// 言語と文字体系だけを `tag` にした、端末の書式のロケール (地域・暦・時刻の 12/24 時間は端末のまま)。
    static func locale(for tag: String, device: Locale = .current) -> Locale {
        let language = Locale.Language.Components(identifier: tag)
        var components = Locale.Components(locale: device)
        // languageComponents ごと差し替えると地域 (region) まで消える。言語と文字体系だけ差し替える
        // (端末の文字体系は残さない。"sr-Latn" の端末で ja にしたとき "ja-Latn" にならないように)
        components.languageComponents.languageCode = language.languageCode
        components.languageComponents.script = language.script
        return Locale(components: components)
    }
}

extension L10n {
    /// 文言を引くロケール。生成アクセサが `LocalizedStringResource` を作るたびに読む。
    static var locale: Locale { localeCache.locale }
    private static let localeCache = ChosenLocaleCache()
}

/// 選んだ言語のロケール。文言 1 つごとに組み立て直さないよう、選択と端末のロケールが同じ間は使い回す。
private final class ChosenLocaleCache: @unchecked Sendable {
    private let lock = NSLock()
    private var tag: String?
    private var device: Locale?
    private var cached: Locale?

    var locale: Locale {
        let device = Locale.current
        guard let tag = AppLanguageChoice.current else { return device }
        return lock.withLock {
            if let cached, self.tag == tag, self.device == device { return cached }
            let locale = AppLanguageChoice.locale(for: tag, device: device)
            self.tag = tag
            self.device = device
            cached = locale
            return locale
        }
    }
}

/// 表示言語ごとに 1 回だけ作る値。コアの文言や組み立て済みの文字列を覚えるときに使う
/// (`static let` に置くと、アプリの中で言語を切り替えても前の言語のまま残る)。
final class PerLanguage<Value>: @unchecked Sendable {
    private let lock = NSRecursiveLock()
    private var cached: (tag: String?, value: Value)?
    private let make: () -> Value

    init(_ make: @escaping @Sendable () -> Value) { self.make = make }

    var value: Value {
        let tag = AppLanguageChoice.current
        return lock.withLock {
            if let cached, cached.tag == tag { return cached.value }
            let value = make()
            cached = (tag, value)
            return value
        }
    }
}
