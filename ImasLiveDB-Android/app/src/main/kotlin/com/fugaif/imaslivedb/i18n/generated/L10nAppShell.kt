// 生成物: i18n/catalog/app_shell.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/app_shell.json の文言。L10n.AppShell から引く (iOS の L10n.AppShell と同じ名前)。 */
object L10nAppShell {
    /** アイドルライブDB — 設定の頭に出すアプリの名前 */
    val appName: DisplayText get() = DisplayText.Res(R.string.app_shell_app_name)
    /** 詳細: {detail} — 起動できなかったときの画面。detail は OS のエラー文 — 引数: detail (string) */
    fun bootFailedDetail(detail: String): DisplayText = DisplayText.Res(R.string.app_shell_boot_failed_detail, listOf(detail))
    /** 端末に保存しているデータを開く途中で問題が起きました。データは消えていません。もう一度試しても開けないときは、アプリを最新版に更新してください。 — 起動できなかったときの画面の説明 */
    val bootFailedMessage: DisplayText get() = DisplayText.Res(R.string.app_shell_boot_failed_message)
    /** もう一度試す — 起動できなかったときの画面のボタン */
    val bootFailedRetry: DisplayText get() = DisplayText.Res(R.string.app_shell_boot_failed_retry)
    /** データを開けませんでした — 起動できなかったときの画面 */
    val bootFailedTitle: DisplayText get() = DisplayText.Res(R.string.app_shell_boot_failed_title)
    /** {message}\n(詳細: {detail}) — 起動時にデータを読み込めなかったときの説明。detail は OS のエラー文 — 引数: message (string), detail (string) */
    fun bootLoadFailed(message: String, detail: String): DisplayText = DisplayText.Res(R.string.app_shell_boot_load_failed, listOf(message, detail))
    /** 不明 — 起動時の失敗の詳細が分からないとき */
    val bootUnknown: DisplayText get() = DisplayText.Res(R.string.app_shell_boot_unknown)
    /** P名刺のファイルではないか、壊れています。もう一度送ってもらってください。 — 受け取った P名刺のファイルの知らせ */
    val cardFileMessage: DisplayText get() = DisplayText.Res(R.string.app_shell_card_file_message)
    /** 名刺ファイルを開けませんでした — 受け取った P名刺のファイルの知らせ */
    val cardFileTitle: DisplayText get() = DisplayText.Res(R.string.app_shell_card_file_title)
    /** このバージョンは使えなくなりました。Google Play で最新版に更新してください。端末に保存しているデータは、更新しても消えません。 — アプリの更新が必要な画面 (Android) */
    val forceUpdateMessagePlay: DisplayText get() = DisplayText.Res(R.string.app_shell_force_update_message_play)
    /** Google Play を開く — アプリの更新が必要な画面のボタン (Android) */
    val forceUpdateOpenPlay: DisplayText get() = DisplayText.Res(R.string.app_shell_force_update_open_play)
    /** アプリの更新が必要です — 古い版で開いたときの画面 */
    val forceUpdateTitle: DisplayText get() = DisplayText.Res(R.string.app_shell_force_update_title)
    /** 読み込みに失敗しました — 共有リンクからの起動の知らせ */
    val linkFailedTitle: DisplayText get() = DisplayText.Res(R.string.app_shell_link_failed_title)
    /** データの取得に失敗しました — 初回のデータ取得の失敗の題 */
    val syncFailedTitle: DisplayText get() = DisplayText.Res(R.string.app_shell_sync_failed_title)
    /** データを準備中… — 初回のデータ取得を待つ画面 */
    val syncPreparing: DisplayText get() = DisplayText.Res(R.string.app_shell_sync_preparing)
    /** {name} を取得中… ({step}/{total}) — 初回のデータ取得の進み。name はコアが返す種類の名前 — 引数: name (core), step (int), total (int) */
    fun syncProgress(name: String, step: Int, total: Int): DisplayText = DisplayText.Res(R.string.app_shell_sync_progress, listOf(name, step, total))
    /** {name}をタブバーに追加 — 設定のタブバーの画面の行の読み上げ。name は画面の名前 — 引数: name (core) */
    fun tabBarAddA11y(name: String): DisplayText = DisplayText.Res(R.string.app_shell_tab_bar_add_a11y, listOf(name))
    /** 追加できる画面 — 設定のタブバーの画面の見出し */
    val tabBarAddable: DisplayText get() = DisplayText.Res(R.string.app_shell_tab_bar_addable)
    /** プロデュースは外せません (設定と、タブから外した画面の入口があるため)。外した画面はプロデュースの「そのほか」から開けます。 — 設定のタブバーの説明 (Android) */
    val tabBarFooterProduce: DisplayText get() = DisplayText.Res(R.string.app_shell_tab_bar_footer_produce)
    /** タブバーは {max} つまでです。追加するには先にどれかを外してください。 — 設定のタブバーの画面 — 引数: max (int) */
    fun tabBarFull(max: Int): DisplayText = DisplayText.Res(R.string.app_shell_tab_bar_full, listOf(max))
    /** {name}を左へ — タブバーの並べ替えの読み上げ — 引数: name (string) */
    fun tabBarMoveLeftA11y(name: String): DisplayText = DisplayText.Res(R.string.app_shell_tab_bar_move_left_a11y, listOf(name))
    /** {name}を右へ — タブバーの並べ替えの読み上げ — 引数: name (string) */
    fun tabBarMoveRightA11y(name: String): DisplayText = DisplayText.Res(R.string.app_shell_tab_bar_move_right_a11y, listOf(name))
    /** {name}をタブバーから外す — タブバーから外すボタンの読み上げ — 引数: name (string) */
    fun tabBarRemoveA11y(name: String): DisplayText = DisplayText.Res(R.string.app_shell_tab_bar_remove_a11y, listOf(name))
    /** 最初の並びに戻す — 設定のタブバーの画面 */
    val tabBarReset: DisplayText get() = DisplayText.Res(R.string.app_shell_tab_bar_reset)
    /** タブバー — 設定のタブバーの画面 */
    val tabBarTitle: DisplayText get() = DisplayText.Res(R.string.app_shell_tab_bar_title)
    /** 更新 — 新しい版の知らせのボタン */
    val updateAction: DisplayText get() = DisplayText.Res(R.string.app_shell_update_action)
    /** 後で — 新しい版の知らせのボタン */
    val updateLater: DisplayText get() = DisplayText.Res(R.string.app_shell_update_later)
    /** 新しいバージョンが Google Play で公開されています。 — 新しい版の案内の本文 */
    val updateMessagePlay: DisplayText get() = DisplayText.Res(R.string.app_shell_update_message_play)
    /** 新しいバージョンがあります — 新しい版の知らせ */
    val updateTitle: DisplayText get() = DisplayText.Res(R.string.app_shell_update_title)
}
