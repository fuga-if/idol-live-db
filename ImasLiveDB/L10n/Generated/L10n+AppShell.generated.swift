// 生成物: i18n/catalog/app_shell.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/app_shell.json の文言 (表 AppShell)
    enum AppShell {
        /// 詳細: {detail} — 起動できなかったときの画面。detail は OS のエラー文 — 引数: detail (string)
        static func bootFailedDetail(detail: String) -> LocalizedStringResource {
            LocalizedStringResource("app_shell.boot.failed.detail", defaultValue: "詳細: \(detail)", table: "AppShell", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 端末に保存しているデータを開く途中で問題が起きました。データは消えていません。もう一度試しても開けないときは、アプリを最新版に更新してください。 — 起動できなかったときの画面の説明
        static var bootFailedMessage: LocalizedStringResource {
            LocalizedStringResource("app_shell.boot.failed.message", defaultValue: "端末に保存しているデータを開く途中で問題が起きました。データは消えていません。もう一度試しても開けないときは、アプリを最新版に更新してください。", table: "AppShell", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// もう一度試す — 起動できなかったときの画面のボタン
        static var bootFailedRetry: LocalizedStringResource {
            LocalizedStringResource("app_shell.boot.failed.retry", defaultValue: "もう一度試す", table: "AppShell", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// データを開けませんでした — 起動できなかったときの画面
        static var bootFailedTitle: LocalizedStringResource {
            LocalizedStringResource("app_shell.boot.failed.title", defaultValue: "データを開けませんでした", table: "AppShell", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// データを準備しています — 起動に時間がかかっているとき
        static var bootPreparing: LocalizedStringResource {
            LocalizedStringResource("app_shell.boot.preparing", defaultValue: "データを準備しています", table: "AppShell", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// P名刺のファイルではないか、壊れています。もう一度送ってもらってください。 — 受け取った P名刺のファイルの知らせ
        static var cardFileMessage: LocalizedStringResource {
            LocalizedStringResource("app_shell.card_file.message", defaultValue: "P名刺のファイルではないか、壊れています。もう一度送ってもらってください。", table: "AppShell", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺ファイルを開けませんでした — 受け取った P名刺のファイルの知らせ
        static var cardFileTitle: LocalizedStringResource {
            LocalizedStringResource("app_shell.card_file.title", defaultValue: "名刺ファイルを開けませんでした", table: "AppShell", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// このバージョンは使えなくなりました。App Store で最新版に更新してください。端末に保存しているデータは、更新しても消えません。 — 古い版で開いたときの画面の説明
        static var forceUpdateMessage: LocalizedStringResource {
            LocalizedStringResource("app_shell.force_update.message", defaultValue: "このバージョンは使えなくなりました。App Store で最新版に更新してください。端末に保存しているデータは、更新しても消えません。", table: "AppShell", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// App Store を開く — 古い版で開いたときの画面のボタン
        static var forceUpdateOpenStore: LocalizedStringResource {
            LocalizedStringResource("app_shell.force_update.open_store", defaultValue: "App Store を開く", table: "AppShell", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アプリの更新が必要です — 古い版で開いたときの画面
        static var forceUpdateTitle: LocalizedStringResource {
            LocalizedStringResource("app_shell.force_update.title", defaultValue: "アプリの更新が必要です", table: "AppShell", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// リンク先の読み込み中にエラーが発生しました。もう一度お試しください。 — 共有リンクからの起動の知らせ
        static var linkFailedMessage: LocalizedStringResource {
            LocalizedStringResource("app_shell.link_failed.message", defaultValue: "リンク先の読み込み中にエラーが発生しました。もう一度お試しください。", table: "AppShell", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読み込みに失敗しました — 共有リンクからの起動の知らせ
        static var linkFailedTitle: LocalizedStringResource {
            LocalizedStringResource("app_shell.link_failed.title", defaultValue: "読み込みに失敗しました", table: "AppShell", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// このイベント・公演はまだ同期されていない可能性があります。しばらくしてからもう一度お試しください。 — 共有リンクからの起動の知らせ
        static var linkMissingMessage: LocalizedStringResource {
            LocalizedStringResource("app_shell.link_missing.message", defaultValue: "このイベント・公演はまだ同期されていない可能性があります。しばらくしてからもう一度お試しください。", table: "AppShell", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// リンク先が見つかりません — 共有リンクからの起動の知らせ
        static var linkMissingTitle: LocalizedStringResource {
            LocalizedStringResource("app_shell.link_missing.title", defaultValue: "リンク先が見つかりません", table: "AppShell", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// データ更新に失敗しました — 起動のときの知らせの題 (本文は errors.reseed.message)
        static var reseedFailedTitle: LocalizedStringResource {
            LocalizedStringResource("app_shell.reseed_failed.title", defaultValue: "データ更新に失敗しました", table: "AppShell", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 追加 — 設定のタブバーの画面の行の右
        static var tabBarAdd: LocalizedStringResource {
            LocalizedStringResource("app_shell.tab_bar.add", defaultValue: "追加", table: "AppShell", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name}をタブバーに追加 — 設定のタブバーの画面の行の読み上げ。name は画面の名前 — 引数: name (core)
        static func tabBarAddA11y(name: String) -> LocalizedStringResource {
            LocalizedStringResource("app_shell.tab_bar.add.a11y", defaultValue: "\(name)をタブバーに追加", table: "AppShell", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 追加できる画面 — 設定のタブバーの画面の見出し
        static var tabBarAddable: LocalizedStringResource {
            LocalizedStringResource("app_shell.tab_bar.addable", defaultValue: "追加できる画面", table: "AppShell", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Pデスクは外せません (タブから外した画面の入口があるため)。外した画面は Pデスクの「そのほか」から開けます。 — 設定のタブバーの画面
        static var tabBarFooter: LocalizedStringResource {
            LocalizedStringResource("app_shell.tab_bar.footer", defaultValue: "Pデスクは外せません (タブから外した画面の入口があるため)。外した画面は Pデスクの「そのほか」から開けます。", table: "AppShell", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タブバーは {max} つまでです。追加するには先にどれかを外してください。 — 設定のタブバーの画面 — 引数: max (int)
        static func tabBarFull(max: Int) -> LocalizedStringResource {
            LocalizedStringResource("app_shell.tab_bar.full", defaultValue: "タブバーは \(String(max)) つまでです。追加するには先にどれかを外してください。", table: "AppShell", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 最初の並びに戻す — 設定のタブバーの画面
        static var tabBarReset: LocalizedStringResource {
            LocalizedStringResource("app_shell.tab_bar.reset", defaultValue: "最初の並びに戻す", table: "AppShell", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タブバー — 設定のタブバーの画面
        static var tabBarTitle: LocalizedStringResource {
            LocalizedStringResource("app_shell.tab_bar.title", defaultValue: "タブバー", table: "AppShell", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 更新 — 新しい版の知らせのボタン
        static var updateAction: LocalizedStringResource {
            LocalizedStringResource("app_shell.update.action", defaultValue: "更新", table: "AppShell", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 後で — 新しい版の知らせのボタン
        static var updateLater: LocalizedStringResource {
            LocalizedStringResource("app_shell.update.later", defaultValue: "後で", table: "AppShell", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// バージョン {version} が App Store で公開されています。 — 新しい版の知らせ — 引数: version (string)
        static func updateMessage(version: String) -> LocalizedStringResource {
            LocalizedStringResource("app_shell.update.message", defaultValue: "バージョン \(version) が App Store で公開されています。", table: "AppShell", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 新しいバージョンがあります — 新しい版の知らせ
        static var updateTitle: LocalizedStringResource {
            LocalizedStringResource("app_shell.update.title", defaultValue: "新しいバージョンがあります", table: "AppShell", locale: L10n.locale, bundle: L10n.bundle)
        }
    }
}
