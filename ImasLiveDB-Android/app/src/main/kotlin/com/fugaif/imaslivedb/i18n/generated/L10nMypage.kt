// 生成物: i18n/catalog/mypage.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/mypage.json の文言。L10n.Mypage から引く (iOS の L10n.Mypage と同じ名前)。 */
object L10nMypage {
    /** クレジット — マイページ */
    val aboutCredits: DisplayText get() = DisplayText.Res(R.string.mypage_about_credits)
    /** プライバシーポリシー — マイページ */
    val aboutPrivacy: DisplayText get() = DisplayText.Res(R.string.mypage_about_privacy)
    /** アプリ情報 — マイページ */
    val aboutSection: DisplayText get() = DisplayText.Res(R.string.mypage_about_section)
    /** サポート — マイページ */
    val aboutSupport: DisplayText get() = DisplayText.Res(R.string.mypage_about_support)
    /** 利用規約 — マイページ */
    val aboutTerms: DisplayText get() = DisplayText.Res(R.string.mypage_about_terms)
    /** アプリバージョン — マイページ */
    val aboutVersion: DisplayText get() = DisplayText.Res(R.string.mypage_about_version)
    /** バージョン {version} (Build {build}) — 設定の頭のアプリの版 — 引数: version (string), build (string) */
    fun aboutVersionBuild(version: String, build: String): DisplayText = DisplayText.Res(R.string.mypage_about_version_build, listOf(version, build))
    /** バージョン {version} — 設定の頭のアプリの版 — 引数: version (string) */
    fun aboutVersionName(version: String): DisplayText = DisplayText.Res(R.string.mypage_about_version_name, listOf(version))
    /** ログアウト — マイページ */
    val accountLogout: DisplayText get() = DisplayText.Res(R.string.mypage_account_logout)
    /** ログアウトしますか？ — マイページ */
    val accountLogoutConfirm: DisplayText get() = DisplayText.Res(R.string.mypage_account_logout_confirm)
    /** ログイン — アカウントの行の見出し。右に「Apple」か「Google」 */
    val accountMethod: DisplayText get() = DisplayText.Res(R.string.mypage_account_method)
    /** ユーザー — 表示名が無いとき */
    val accountNoName: DisplayText get() = DisplayText.Res(R.string.mypage_account_no_name)
    /** Googleでログイン — ログインのボタン */
    val accountSignInGoogle: DisplayText get() = DisplayText.Res(R.string.mypage_account_sign_in_google)
    /** 投票 (お題) にはログインが必要です — ログインしていないときの案内 */
    val accountSignInVoteNote: DisplayText get() = DisplayText.Res(R.string.mypage_account_sign_in_vote_note)
    /** ログイン中 — マイページ */
    val accountSignedIn: DisplayText get() = DisplayText.Res(R.string.mypage_account_signed_in)
    /** ログインしていません — マイページ */
    val accountSignedOut: DisplayText get() = DisplayText.Res(R.string.mypage_account_signed_out)
    /** ログインすると編集・投票ができます — 横メニューの頭。ログインしていないとき */
    val accountSignedOutNoteVote: DisplayText get() = DisplayText.Res(R.string.mypage_account_signed_out_note_vote)
    /** アカウント — マイページ */
    val accountTitle: DisplayText get() = DisplayText.Res(R.string.mypage_account_title)
    /** すべて — 絞り込みなし */
    val all: DisplayText get() = DisplayText.Res(R.string.mypage_all)
    /** Apple Music にサインイン — 設定の Apple Music の欄。押すとブラウザでサインインする */
    val appleMusicSignIn: DisplayText get() = DisplayText.Res(R.string.mypage_apple_music_sign_in)
    /** サインインするまで、曲は試聴 (30 秒) で鳴ります — 設定の Apple Music の欄の説明 */
    val appleMusicSignInNote: DisplayText get() = DisplayText.Res(R.string.mypage_apple_music_sign_in_note)
    /** サインイン済み — 設定の Apple Music の欄。サインインできている */
    val appleMusicSignedIn: DisplayText get() = DisplayText.Res(R.string.mypage_apple_music_signed_in)
    /** 曲をフル尺で鳴らし、歌詞を追いかけられます — 設定の Apple Music の欄の説明 */
    val appleMusicSignedInNote: DisplayText get() = DisplayText.Res(R.string.mypage_apple_music_signed_in_note)
    /** ブラウザでサインインしています — 設定の Apple Music の欄。ブラウザでのサインインを待っている */
    val appleMusicSigningIn: DisplayText get() = DisplayText.Res(R.string.mypage_apple_music_signing_in)
    /** 終えてアプリに戻ると使えるようになります。押すともう一度開きます — 設定の Apple Music の欄の説明 */
    val appleMusicSigningInNote: DisplayText get() = DisplayText.Res(R.string.mypage_apple_music_signing_in_note)
    /** この端末では使えません — 設定の Apple Music の欄 */
    val appleMusicUnavailable: DisplayText get() = DisplayText.Res(R.string.mypage_apple_music_unavailable)
    /** 曲は試聴で鳴ります。歌詞はそのまま読めます — 設定の Apple Music の欄の説明 */
    val appleMusicUnavailableNote: DisplayText get() = DisplayText.Res(R.string.mypage_apple_music_unavailable_note)
    /** 現地参加のライブがありません — マイページ */
    val attendedEmptyLive: DisplayText get() = DisplayText.Res(R.string.mypage_attended_empty_live)
    /** ライブビューイング参加のライブがありません — マイページ */
    val attendedEmptyLiveViewing: DisplayText get() = DisplayText.Res(R.string.mypage_attended_empty_live_viewing)
    /** 配信参加のライブがありません — マイページ */
    val attendedEmptyStream: DisplayText get() = DisplayText.Res(R.string.mypage_attended_empty_stream)
    /** 参加したライブ — マイページ */
    val attendedTitle: DisplayText get() = DisplayText.Res(R.string.mypage_attended_title)
    /** 引き継ぎコード — マイページ */
    val backupCode: DisplayText get() = DisplayText.Res(R.string.mypage_backup_code)
    /** 長押しでコピー・24時間有効・1回のみ使用可能です — 発行した引き継ぎコードの下の説明 */
    val backupCodeNote: DisplayText get() = DisplayText.Res(R.string.mypage_backup_code_note)
    /** 引き継ぎコードを発行する — マイページ */
    val backupCreateCode: DisplayText get() = DisplayText.Res(R.string.mypage_backup_create_code)
    /** 発行中... — マイページ */
    val backupCreatingCode: DisplayText get() = DisplayText.Res(R.string.mypage_backup_creating_code)
    /** 書き出し中... — ファイルに保存している間 */
    val backupExporting: DisplayText get() = DisplayText.Res(R.string.mypage_backup_exporting)
    /** 読み込みに失敗しました — バックアップの取り込みに失敗したときの本文 */
    val backupImportFailed: DisplayText get() = DisplayText.Res(R.string.mypage_backup_import_failed)
    /** 発行に失敗しました — 引き継ぎコードを発行できなかったときの見出しと本文 */
    val backupIssueFailed: DisplayText get() = DisplayText.Res(R.string.mypage_backup_issue_failed)
    /** 機種変更やアプリの再インストール時に、お気に入り・担当・投票履歴を引き継げます — 設定のバックアップの説明 */
    val backupNoteShort: DisplayText get() = DisplayText.Res(R.string.mypage_backup_note_short)
    /** ファイルを読み込めませんでした — バックアップのファイルを読めなかった */
    val backupReadFailed: DisplayText get() = DisplayText.Res(R.string.mypage_backup_read_failed)
    /** 引き継ぎコードで復元する — 引き継ぎコードで復元するボタン */
    val backupRestoreCode: DisplayText get() = DisplayText.Res(R.string.mypage_backup_restore_code)
    /** 復元時に端末IDも引き継ぐ (上級者向け・通常はオフ) — 復元のときのスイッチ */
    val backupRestoreDeviceIdOff: DisplayText get() = DisplayText.Res(R.string.mypage_backup_restore_device_id_off)
    /** 復元が完了しました — 復元が終わったときの見出し */
    val backupRestoreDone: DisplayText get() = DisplayText.Res(R.string.mypage_backup_restore_done)
    /** 復元に失敗しました — マイページ */
    val backupRestoreFailed: DisplayText get() = DisplayText.Res(R.string.mypage_backup_restore_failed)
    /** ファイルから復元する — マイページ */
    val backupRestoreFile: DisplayText get() = DisplayText.Res(R.string.mypage_backup_restore_file)
    /** 復元中... — 引き継ぎコードで復元している間のボタン */
    val backupRestoring: DisplayText get() = DisplayText.Res(R.string.mypage_backup_restoring)
    /** ファイルに保存する — マイページ */
    val backupSaveFile: DisplayText get() = DisplayText.Res(R.string.mypage_backup_save_file)
    /** バックアップ — マイページ */
    val backupTitle: DisplayText get() = DisplayText.Res(R.string.mypage_backup_title)
    /** 書き出しに失敗しました — バックアップをファイルに書き出せなかった */
    val backupWriteFailed: DisplayText get() = DisplayText.Res(R.string.mypage_backup_write_failed)
    /** {count} 件 — マイページ — 引数: count (int) */
    fun bannerCount(count: Int): DisplayText = DisplayText.Res(R.string.mypage_banner_count, listOf(count))
    /** 読み込む — マイページ */
    val bannerLoad: DisplayText get() = DisplayText.Res(R.string.mypage_banner_load)
    /** {time} に読み込み — バナーの最後の読み込み。time は「12/21 9:12」 — 引数: time (string) */
    fun bannerLoadedAt(time: String): DisplayText = DisplayText.Res(R.string.mypage_banner_loaded_at, listOf(time))
    /** 読み込み中… — マイページ */
    val bannerLoading: DisplayText get() = DisplayText.Res(R.string.mypage_banner_loading)
    /** アプリを開いたとき、1 日 1 回この URL が読み直され、新しいライブの分が足されます。画像はこの端末にだけ保存されます。 — マイページ */
    val bannerNote: DisplayText get() = DisplayText.Res(R.string.mypage_banner_note)
    /** ライブのバナーを読み込む — マイページ */
    val bannerOpen: DisplayText get() = DisplayText.Res(R.string.mypage_banner_open)
    /** ライブのバナー — マイページ */
    val bannerTitle: DisplayText get() = DisplayText.Res(R.string.mypage_banner_title)
    /** 担当は丸、メインは二重丸で P名刺の画像 (SNS に貼る画像) の担当ブランドに付きます。メインはいくつでも選べます。 — マイページ */
    val brandRolesNote: DisplayText get() = DisplayText.Res(R.string.mypage_brand_roles_note)
    /** 担当アイドルと参加した公演から組んだ見立てです。動かすと決まります。担当は丸、メインは二重丸で P名刺の画像 (SNS に貼る画像) の担当ブランドに付きます。メインはいくつでも選べます。 — まだ自分で決めていないとき。後半は brand_roles.note と同じ */
    val brandRolesNoteEstimated: DisplayText get() = DisplayText.Res(R.string.mypage_brand_roles_note_estimated)
    /** 担当しているブランドを選んでください。P名刺の画像 (SNS に貼る画像) の担当ブランドの丸になります。あとから設定で直せます。 — 初回の担当ブランド選びの説明 (Android) */
    val brandRolesPromptSettings: DisplayText get() = DisplayText.Res(R.string.mypage_brand_roles_prompt_settings)
    /** 担当ブランド — マイページ */
    val brandRolesTitle: DisplayText get() = DisplayText.Res(R.string.mypage_brand_roles_title)
    /** 担当と参加の記録を 1 枚にして、会場で交換する — P名刺への入口の説明 */
    val cardEntryNote: DisplayText get() = DisplayText.Res(R.string.mypage_card_entry_note)
    /** 配信参加も回収に含める — マイページ */
    val collectionIncludeStream: DisplayText get() = DisplayText.Res(R.string.mypage_collection_include_stream)
    /** 回収はリアルライブ (ライブ/フェス) の現地参加のみが対象です。配信でしか観られない方は、配信参加も回収に含められます。 — 設定の披露回収の説明 */
    val collectionNoteSpaced: DisplayText get() = DisplayText.Res(R.string.mypage_collection_note_spaced)
    /** 披露回収 — ライブで生で聴いた曲の記録 */
    val collectionTitle: DisplayText get() = DisplayText.Res(R.string.mypage_collection_title)
    /** 内訳 — マイページ */
    val contributionsBreakdown: DisplayText get() = DisplayText.Res(R.string.mypage_contributions_breakdown)
    /** 1 回の編集がいくつもの種類にまたがるときは、それぞれに数えます。 — マイページ */
    val contributionsBreakdownNote: DisplayText get() = DisplayText.Res(R.string.mypage_contributions_breakdown_note)
    /** 届いた Good — マイページ */
    val contributionsGoods: DisplayText get() = DisplayText.Res(R.string.mypage_contributions_goods)
    /** 先週の反響 — マイページ */
    val contributionsLastWeek: DisplayText get() = DisplayText.Res(R.string.mypage_contributions_last_week)
    /** あなたが入れたセトリの公演ページを見た人の数です。公演ごとに 1 人 1 回で数え、いくつも見た人はその数だけ数えます (のべ人数)。 — マイページ */
    val contributionsLastWeekNote: DisplayText get() = DisplayText.Res(R.string.mypage_contributions_last_week_note)
    /** ここ好き {number} — 歌詞の好きな行に付く印の数 — 引数: number (int) */
    fun contributionsLineLikes(number: Int): DisplayText = DisplayText.Res(R.string.mypage_contributions_line_likes, listOf(number))
    /** 公開された歌詞 — マイページ */
    val contributionsLyrics: DisplayText get() = DisplayText.Res(R.string.mypage_contributions_lyrics)
    /** あなたの投稿で公開された歌詞と、いまの「ここ好き」の数です。 — マイページ */
    val contributionsLyricsNote: DisplayText get() = DisplayText.Res(R.string.mypage_contributions_lyrics_note)
    /** マイ投稿 — 画面の題 */
    val contributionsTitle: DisplayText get() = DisplayText.Res(R.string.mypage_contributions_title)
    /** コミュニティへの投稿累計 — 数字の見出し */
    val contributionsTotal: DisplayText get() = DisplayText.Res(R.string.mypage_contributions_total)
    /** アプリから入れた編集の件数です。取り消された編集も数えます。 — マイページ */
    val contributionsTotalNote: DisplayText get() = DisplayText.Res(R.string.mypage_contributions_total_note)
    /** 見られた公演 — マイページ */
    val contributionsViewedShows: DisplayText get() = DisplayText.Res(R.string.mypage_contributions_viewed_shows)
    /** セトリを見た人 (のべ) — マイページ */
    val contributionsViewers: DisplayText get() = DisplayText.Res(R.string.mypage_contributions_viewers)
    /** ※各情報源のデータは独自に集計・整形して利用しています — 設定のクレジット */
    val creditDataNote: DisplayText get() = DisplayText.Res(R.string.mypage_credit_data_note)
    /** アイドルのプロフィール(CV/カラー等) — 設定のクレジット。後ろにデータ元の名前が付く */
    val creditSourceProfile: DisplayText get() = DisplayText.Res(R.string.mypage_credit_source_profile)
    /** 本アプリは株式会社バンダイナムコエンターテインメント様とは一切関係のない非公式ファンメイドアプリです。 — 設定のクレジット */
    val creditUnofficial: DisplayText get() = DisplayText.Res(R.string.mypage_credit_unofficial)
    /** スキーマバージョン — 設定のデータの欄 */
    val dataSchemaVersion: DisplayText get() = DisplayText.Res(R.string.mypage_data_schema_version)
    /** データ — 設定の見出し */
    val dataTitle: DisplayText get() = DisplayText.Res(R.string.mypage_data_title)
    /** 不明 — データの版が分からないとき */
    val dataUnknown: DisplayText get() = DisplayText.Res(R.string.mypage_data_unknown)
    /** データバージョン — 設定のデータの欄 */
    val dataVersion: DisplayText get() = DisplayText.Res(R.string.mypage_data_version)
    /** 削除する — マイページ */
    val deleteAccountConfirm: DisplayText get() = DisplayText.Res(R.string.mypage_delete_account_confirm)
    /** 削除に失敗しました — マイページ */
    val deleteAccountFailed: DisplayText get() = DisplayText.Res(R.string.mypage_delete_account_failed)
    /** サーバー上のあなたの編集・Good・投票・ユーザー情報がすべて削除され、サインアウトされます。この操作は取り消せません。 — アカウントの削除の確認 */
    val deleteAccountMessageVote: DisplayText get() = DisplayText.Res(R.string.mypage_delete_account_message_vote)
    /** アカウントを削除 — マイページ */
    val deleteAccountOpen: DisplayText get() = DisplayText.Res(R.string.mypage_delete_account_open)
    /** 削除中... — アカウントを削除している間 */
    val deleteAccountRunning: DisplayText get() = DisplayText.Res(R.string.mypage_delete_account_running)
    /** アカウントを削除しますか? — マイページ */
    val deleteAccountTitle: DisplayText get() = DisplayText.Res(R.string.mypage_delete_account_title)
    /** 開発 — 設定の開発者の欄の項目名。右に開発者の名前 */
    val developerLabel: DisplayText get() = DisplayText.Res(R.string.mypage_developer_label)
    /** 非公式のファンメイドアプリです。データの誤りや要望は GitHub Issue からお知らせください。 — 設定の開発者の説明 */
    val developerNote: DisplayText get() = DisplayText.Res(R.string.mypage_developer_note)
    /** 取り消す — 編集を元に戻すボタン */
    val editsRevertConfirm: DisplayText get() = DisplayText.Res(R.string.mypage_edits_revert_confirm)
    /** 別のユーザーがこの後に編集したため取り消せませんでした。 — マイページ */
    val editsRevertConflict: DisplayText get() = DisplayText.Res(R.string.mypage_edits_revert_conflict)
    /** 「{name}」を編集前の状態に戻します。この操作も履歴に記録されます。 — name は編集の内容 — 引数: name (string) */
    fun editsRevertMessage(name: String): DisplayText = DisplayText.Res(R.string.mypage_edits_revert_message, listOf(name))
    /** この編集を取り消しますか？ — マイページ */
    val editsRevertTitle: DisplayText get() = DisplayText.Res(R.string.mypage_edits_revert_title)
    /** 差戻し済み — 取り消した編集の札 */
    val editsReverted: DisplayText get() = DisplayText.Res(R.string.mypage_edits_reverted)
    /** ライブ — お気に入りの切り替え */
    val favoritesEvents: DisplayText get() = DisplayText.Res(R.string.mypage_favorites_events)
    /** アイドル — お気に入りの切り替え */
    val favoritesIdols: DisplayText get() = DisplayText.Res(R.string.mypage_favorites_idols)
    /** お気に入りのライブがありません — マイページ */
    val favoritesNoEvents: DisplayText get() = DisplayText.Res(R.string.mypage_favorites_no_events)
    /** お気に入りのアイドルがいません — マイページ */
    val favoritesNoIdols: DisplayText get() = DisplayText.Res(R.string.mypage_favorites_no_idols)
    /** お気に入りの曲がありません — マイページ */
    val favoritesNoSongs: DisplayText get() = DisplayText.Res(R.string.mypage_favorites_no_songs)
    /** 曲 — お気に入りの切り替え */
    val favoritesSongs: DisplayText get() = DisplayText.Res(R.string.mypage_favorites_songs)
    /** お気に入り — 画面の題 */
    val favoritesTitle: DisplayText get() = DisplayText.Res(R.string.mypage_favorites_title)
    /** 使い方 — マイページ */
    val howToTitle: DisplayText get() = DisplayText.Res(R.string.mypage_how_to_title)
    /** インポート — マイページ */
    val imageImportAction: DisplayText get() = DisplayText.Res(R.string.mypage_image_import_action)
    /** カスタム画像をすべて削除 — 取り込んだ画像を消す確認の見出し (Android は行の名前にも使う) */
    val imageImportClearAll: DisplayText get() = DisplayText.Res(R.string.mypage_image_import_clear_all)
    /** 取り込んだアイドル・ユニット・ブランドの画像とライブのバナーをすべて消します。元に戻せません。 — 取り込んだ画像を消す確認 */
    val imageImportClearAllMessage: DisplayText get() = DisplayText.Res(R.string.mypage_image_import_clear_all_message)
    /** 失敗内訳 ({count} 件) — マイページ — 引数: count (count) */
    fun imageImportFailures(count: Int): DisplayText = DisplayText.Plural(R.plurals.mypage_image_import_failures, count, listOf(count))
    /** {target}画像をインポート — target は アイドル / ブランド / ユニット — 引数: target (string) */
    fun imageImportImportTarget(target: String): DisplayText = DisplayText.Res(R.string.mypage_image_import_import_target, listOf(target))
    /** {target}画像の一括インポート — target は アイドル / ブランド / ユニット — 引数: target (string) */
    fun imageImportImportTargetTitle(target: String): DisplayText = DisplayText.Res(R.string.mypage_image_import_import_target_title, listOf(target))
    /** ほか {count} 件 — 失敗の内訳の、出し切れなかった件数 — 引数: count (int) */
    fun imageImportMoreFailures(count: Int): DisplayText = DisplayText.Res(R.string.mypage_image_import_more_failures, listOf(count))
    /** キャラクター画像 — 設定の見出し */
    val imageImportSection: DisplayText get() = DisplayText.Res(R.string.mypage_image_import_section)
    /** 「名前 → 画像URL」の JSON を指定すると、アイコン画像をまとめて取り込めます。画像はこの端末の中だけに保存され、サーバーには送信されません。 — 設定の画像の取り込みの説明 */
    val imageImportSectionNote: DisplayText get() = DisplayText.Res(R.string.mypage_image_import_section_note)
    /** ブランド — 画像の一括取り込みの対象。import_target の {target} に入る */
    val imageImportTargetBrand: DisplayText get() = DisplayText.Res(R.string.mypage_image_import_target_brand)
    /** アイドル — 画像の一括取り込みの対象。import_target の {target} に入る */
    val imageImportTargetIdol: DisplayText get() = DisplayText.Res(R.string.mypage_image_import_target_idol)
    /** ユニット — 画像の一括取り込みの対象。import_target の {target} に入る */
    val imageImportTargetUnit: DisplayText get() = DisplayText.Res(R.string.mypage_image_import_target_unit)
    /** 型紙 — 画像の一括取り込みの行の右のボタン。名前だけ埋めた JSON を書き出す */
    val imageImportTemplate: DisplayText get() = DisplayText.Res(R.string.mypage_image_import_template)
    /** JSON の URL — URL の入力欄の名前 */
    val imageImportUrl: DisplayText get() = DisplayText.Res(R.string.mypage_image_import_url)
    /** {{ "名前": "画像URL" }} 形式の JSON を置いた URL を入力してください。 — 画像の一括取り込みの URL の入力の説明 (Android) */
    val imageImportUrlMessage: DisplayText get() = DisplayText.Res(R.string.mypage_image_import_url_message)
    /** お知らせはありません — マイページ */
    val inboxEmpty: DisplayText get() = DisplayText.Res(R.string.mypage_inbox_empty)
    /** すべて既読 — マイページ */
    val inboxMarkAllRead: DisplayText get() = DisplayText.Res(R.string.mypage_inbox_mark_all_read)
    /** ウィジェットの使い方を見る — お知らせの詳細から、ウィジェットの使い方へ */
    val inboxOpenWidgetHowTo: DisplayText get() = DisplayText.Res(R.string.mypage_inbox_open_widget_how_to)
    /** お知らせ — マイページ */
    val inboxTitle: DisplayText get() = DisplayText.Res(R.string.mypage_inbox_title)
    /** {count}件 — 一覧の件数 — 引数: count (int) */
    fun itemCount(count: Int): DisplayText = DisplayText.Res(R.string.mypage_item_count, listOf(count))
    /** {language}に戻す — 切り替えた直後の帯のボタン。切り替える前の言語で書く — 引数: language (string) */
    fun languageBack(language: String): DisplayText = DisplayText.Res(R.string.mypage_language_back, listOf(language))
    /** {language}にしました — 切り替えた直後の帯。language は画面の言語で書いた言語名 — 引数: language (string) */
    fun languageChanged(language: String): DisplayText = DisplayText.Res(R.string.mypage_language_changed, listOf(language))
    /** 端末の設定に合わせる — 表示言語の選択肢 */
    val languageDevice: DisplayText get() = DisplayText.Res(R.string.mypage_language_device)
    /** いまは{language} — 端末の設定に合わせたときの言語。language は画面の言語で書いた言語名 — 引数: language (string) */
    fun languageDeviceNow(language: String): DisplayText = DisplayText.Res(R.string.mypage_language_device_now, listOf(language))
    /** 端末の設定 — 設定の行の右に出す値 (端末の設定に合わせているとき) */
    val languageDeviceShort: DisplayText get() = DisplayText.Res(R.string.mypage_language_device_short)
    /** 許可を求める確認など、端末が出す文は、端末の言語のままです。 — 言語の選択肢の下の注記 */
    val languageNote: DisplayText get() = DisplayText.Res(R.string.mypage_language_note)
    /** 言語 — 設定の行と画面の見出し。行では右に英語で Language と添える */
    val languageTitle: DisplayText get() = DisplayText.Res(R.string.mypage_language_title)
    /** 読み込み中... — マイページ */
    val loading: DisplayText get() = DisplayText.Res(R.string.mypage_loading)
    /** 下から順に積み上がります。段を減らすと、その段の曲は 1 つ下に移ります (記録は消えません)。どのラベルも 4 文字以内にしておくと一覧で切れません。 — 設定の習熟度の説明 */
    val masteryNoteLabels: DisplayText get() = DisplayText.Res(R.string.mypage_mastery_note_labels)
    /** 段階を減らしますか？ — 習熟度の段を減らす確認 */
    val masteryShrinkTitle: DisplayText get() = DisplayText.Res(R.string.mypage_mastery_shrink_title)
    /** 習熟度 — マイページ */
    val masteryTitle: DisplayText get() = DisplayText.Res(R.string.mypage_mastery_title)
    /** 自分 — 自分のアカウントの画面の題 */
    val me: DisplayText get() = DisplayText.Res(R.string.mypage_me)
    /** メニュー — 左上の自分のアイコンの読み上げ (押すと横メニュー) */
    val menuA11y: DisplayText get() = DisplayText.Res(R.string.mypage_menu_a11y)
    /** 参加 {count} — 横メニューの記録の右に出す参加ライブの数 — 引数: count (int) */
    fun menuAttendedCount(count: Int): DisplayText = DisplayText.Res(R.string.mypage_menu_attended_count, listOf(count))
    /** P名刺 — プロデューサーの名刺 */
    val menuCard: DisplayText get() = DisplayText.Res(R.string.mypage_menu_card)
    /** ブログ — マイページ */
    val menuNotes: DisplayText get() = DisplayText.Res(R.string.mypage_menu_notes)
    /** 遊ぶ — クイズ・ガチャなど */
    val menuPlay: DisplayText get() = DisplayText.Res(R.string.mypage_menu_play)
    /** お題 — 投票のお題の画面 */
    val menuPolls: DisplayText get() = DisplayText.Res(R.string.mypage_menu_polls)
    /** 記録 — 横メニューの項目。参加したライブなどの一覧 */
    val menuRecords: DisplayText get() = DisplayText.Res(R.string.mypage_menu_records)
    /** しらべる — 横メニューの項目。年表・統計・用語など */
    val menuResearch: DisplayText get() = DisplayText.Res(R.string.mypage_menu_research)
    /** 通知を許可する — マイページ */
    val notificationAllow: DisplayText get() = DisplayText.Res(R.string.mypage_notification_allow)
    /** 担当アイドルの誕生日 — マイページ */
    val notificationBirthday: DisplayText get() = DisplayText.Res(R.string.mypage_notification_birthday)
    /** 担当マークしたアイドルの誕生日に 9:00 にお知らせします。 — 通知チャンネルの説明 (端末の設定に出る) */
    val notificationBirthdayDetail: DisplayText get() = DisplayText.Res(R.string.mypage_notification_birthday_detail)
    /** 通知が拒否されています。システムの通知設定から許可してください。 — 通知を許可していないとき */
    val notificationDeniedSystem: DisplayText get() = DisplayText.Res(R.string.mypage_notification_denied_system)
    /** ライブ1週間前 — マイページ */
    val notificationLiveWeek: DisplayText get() = DisplayText.Res(R.string.mypage_notification_live_week)
    /** お気に入り/参加マークしたライブの初日 1 週間前に 10:00 にお知らせします。 — 通知チャンネルの説明 (端末の設定に出る) */
    val notificationLiveWeekDetail: DisplayText get() = DisplayText.Res(R.string.mypage_notification_live_week_detail)
    /** 月曜が近いことを知らせる (日曜 20:00) — マイページ */
    val notificationMonday: DisplayText get() = DisplayText.Res(R.string.mypage_notification_monday)
    /** 月曜が近いよ — 通知チャンネルの名前 (端末の設定に出る) */
    val notificationMondayChannel: DisplayText get() = DisplayText.Res(R.string.mypage_notification_monday_channel)
    /** 日曜 20:00 に月曜が近いことをお知らせします。 — 通知チャンネルの説明 (端末の設定に出る) */
    val notificationMondayDetail: DisplayText get() = DisplayText.Res(R.string.mypage_notification_monday_detail)
    /** お気に入りまたは参加マークしたイベントにライブ前・チケット通知を送ります。 — マイページ */
    val notificationNote: DisplayText get() = DisplayText.Res(R.string.mypage_notification_note)
    /** システムの通知設定を開く — 端末の設定を開く行 */
    val notificationOpenSystem: DisplayText get() = DisplayText.Res(R.string.mypage_notification_open_system)
    /** チケット締切・当落通知 — マイページ */
    val notificationTicket: DisplayText get() = DisplayText.Res(R.string.mypage_notification_ticket)
    /** チケット締切・当落 — 通知チャンネルの名前 (端末の設定に出る) */
    val notificationTicketChannel: DisplayText get() = DisplayText.Res(R.string.mypage_notification_ticket_channel)
    /** チケット申込締切の前日 18:00 と、当落発表日の 9:00 にお知らせします。 — 通知チャンネルの説明 (端末の設定に出る) */
    val notificationTicketDetail: DisplayText get() = DisplayText.Res(R.string.mypage_notification_ticket_detail)
    /** 通知 — マイページ */
    val notificationTitle: DisplayText get() = DisplayText.Res(R.string.mypage_notification_title)
    /** アイドル詳細の「担当」マークを付けると、ここに並びます — 担当アイドルがいないとき */
    val oshiEmptyMessageMark: DisplayText get() = DisplayText.Res(R.string.mypage_oshi_empty_message_mark)
    /** 担当アイドルがいません — マイページ */
    val oshiEmptyTitle: DisplayText get() = DisplayText.Res(R.string.mypage_oshi_empty_title)
    /** 担当アイドル — 画面の題・横メニューの項目 */
    val oshiTitle: DisplayText get() = DisplayText.Res(R.string.mypage_oshi_title)
    /** {count}人 — マイページ — 引数: count (int) */
    fun peopleCount(count: Int): DisplayText = DisplayText.Res(R.string.mypage_people_count, listOf(count))
    /** 公演ページに名前を載せる — マイページ */
    val privacyCredit: DisplayText get() = DisplayText.Res(R.string.mypage_privacy_credit)
    /** セトリを入れた公演の末尾に出ます — マイページ */
    val privacyCreditNote: DisplayText get() = DisplayText.Res(R.string.mypage_privacy_credit_note)
    /** 設定を変更できませんでした — マイページ */
    val privacyFailed: DisplayText get() = DisplayText.Res(R.string.mypage_privacy_failed)
    /** 公開の設定 — マイページ */
    val privacyTitle: DisplayText get() = DisplayText.Res(R.string.mypage_privacy_title)
    /** 投票に添える属性 — 年代などの答えた属性 */
    val privacyVoter: DisplayText get() = DisplayText.Res(R.string.mypage_privacy_voter)
    /** 答えた属性をすべての票に添えます — マイページ */
    val privacyVoterNote: DisplayText get() = DisplayText.Res(R.string.mypage_privacy_voter_note)
    /** 書き手のページを見る — マイページ */
    val privacyWriterPage: DisplayText get() = DisplayText.Res(R.string.mypage_privacy_writer_page)
    /** ほかの人から見えるブログの一覧 — マイページ */
    val privacyWriterPageNote: DisplayText get() = DisplayText.Res(R.string.mypage_privacy_writer_page_note)
    /** プロフィール画像を変える — マイページ */
    val profileChangeImageA11y: DisplayText get() = DisplayText.Res(R.string.mypage_profile_change_image_a11y)
    /** プロフィールを編集 — マイページ */
    val profileEdit: DisplayText get() = DisplayText.Res(R.string.mypage_profile_edit)
    /** 画像・表示名・書き手の ID — マイページ */
    val profileEditNote: DisplayText get() = DisplayText.Res(R.string.mypage_profile_edit_note)
    /** 書き手の ID — ブログを書く人の @ID */
    val profileHandle: DisplayText get() = DisplayText.Res(R.string.mypage_profile_handle)
    /** ブログの書き手のページの住所になります — マイページ */
    val profileHandleNote: DisplayText get() = DisplayText.Res(R.string.mypage_profile_handle_note)
    /** 表示名 — マイページ */
    val profileName: DisplayText get() = DisplayText.Res(R.string.mypage_profile_name)
    /** 表示名の保存に失敗 — マイページ */
    val profileNameFailed: DisplayText get() = DisplayText.Res(R.string.mypage_profile_name_failed)
    /** ブログ・お題・公演ページのクレジットに出る名前です ({max} 文字まで) — マイページ — 引数: max (int) */
    fun profileNameNote(max: Int): DisplayText = DisplayText.Res(R.string.mypage_profile_name_note, listOf(max))
    /** 表示名の保存に失敗しました — 表示名を保存できなかったときの本文 */
    val profileNameSaveFailed: DisplayText get() = DisplayText.Res(R.string.mypage_profile_name_save_failed)
    /** 設定 — マイページ */
    val settings: DisplayText get() = DisplayText.Res(R.string.mypage_settings)
    /** ライブ一覧をバナーで並べる — マイページ */
    val settingsBannerCards: DisplayText get() = DisplayText.Res(R.string.mypage_settings_banner_cards)
    /** バナーを読み込んだライブだけ、バナー付きのカードで出ます — マイページ */
    val settingsBannerCardsNote: DisplayText get() = DisplayText.Res(R.string.mypage_settings_banner_cards_note)
    /** デフォルトブランド — マイページ */
    val settingsDefaultBrand: DisplayText get() = DisplayText.Res(R.string.mypage_settings_default_brand)
    /** 表示 — 設定の見出し (文字サイズなど) */
    val settingsDisplay: DisplayText get() = DisplayText.Res(R.string.mypage_settings_display)
    /** フィルタ設定 — 設定の見出し */
    val settingsFilter: DisplayText get() = DisplayText.Res(R.string.mypage_settings_filter)
    /** セトリの歌唱者 — アイドル名と声優名のどちらで出すか */
    val settingsPerformerName: DisplayText get() = DisplayText.Res(R.string.mypage_settings_performer_name)
    /** ライブ名を省略表示 — マイページ */
    val settingsShortEventName: DisplayText get() = DisplayText.Res(R.string.mypage_settings_short_event_name)
    /** {count}公演 — マイページ — 引数: count (int) */
    fun showCount(count: Int): DisplayText = DisplayText.Res(R.string.mypage_show_count, listOf(count))
    /** {count}曲 — マイページ — 引数: count (int) */
    fun songCount(count: Int): DisplayText = DisplayText.Res(R.string.mypage_song_count, listOf(count))
    /** Spotify アカウント — マイページ */
    val spotifyAccount: DisplayText get() = DisplayText.Res(R.string.mypage_spotify_account)
    /** 32 文字の英数字 — マイページ */
    val spotifyClientIdPrompt: DisplayText get() = DisplayText.Res(R.string.mypage_spotify_client_id_prompt)
    /** Spotify と連携 — マイページ */
    val spotifyConnect: DisplayText get() = DisplayText.Res(R.string.mypage_spotify_connect)
    /** 自分の Spotify アプリの Client ID で使います — マイページ */
    val spotifyConnectNote: DisplayText get() = DisplayText.Res(R.string.mypage_spotify_connect_note)
    /** 連携中 — マイページ */
    val spotifyConnected: DisplayText get() = DisplayText.Res(R.string.mypage_spotify_connected)
    /** Spotify でフル尺で鳴らし、書き出せます — マイページ */
    val spotifyConnectedNote: DisplayText get() = DisplayText.Res(R.string.mypage_spotify_connected_note)
    /** Spotify のアプリを作る — Spotify の開発者画面で作るアプリ */
    val spotifyCreateApp: DisplayText get() = DisplayText.Res(R.string.mypage_spotify_create_app)
    /** 連携を解除 — マイページ */
    val spotifyDisconnect: DisplayText get() = DisplayText.Res(R.string.mypage_spotify_disconnect)
    /** 解除する — マイページ */
    val spotifyDisconnectConfirm: DisplayText get() = DisplayText.Res(R.string.mypage_spotify_disconnect_confirm)
    /** Client ID も消して解除する — マイページ */
    val spotifyDisconnectForget: DisplayText get() = DisplayText.Res(R.string.mypage_spotify_disconnect_forget)
    /** Spotify 側の許可も外すときは、Spotify のアカウント設定の「アプリ」から外します。 — マイページ */
    val spotifyDisconnectNote: DisplayText get() = DisplayText.Res(R.string.mypage_spotify_disconnect_note)
    /** Spotify との連携を解除しますか？ — マイページ */
    val spotifyDisconnectTitle: DisplayText get() = DisplayText.Res(R.string.mypage_spotify_disconnect_title)
    /** 自分のプレイリストを Spotify に書き出せます。 — マイページ */
    val spotifyFeatureExport: DisplayText get() = DisplayText.Res(R.string.mypage_spotify_feature_export)
    /** 曲の画面のメニューから、その曲を Spotify で開けます。 — Spotify との連携でできること */
    val spotifyFeatureOpenMenu: DisplayText get() = DisplayText.Res(R.string.mypage_spotify_feature_open_menu)
    /** 曲を Spotify でフル尺で鳴らし、歌詞を追いかけられます (Spotify Premium が要ります)。 — マイページ */
    val spotifyFeaturePlay: DisplayText get() = DisplayText.Res(R.string.mypage_spotify_feature_play)
    /** 公演のメニューから、セトリを Spotify のプレイリストにできます。 — Spotify との連携でできること */
    val spotifyFeatureSetlistMenu: DisplayText get() = DisplayText.Res(R.string.mypage_spotify_feature_setlist_menu)
    /** できること — マイページ */
    val spotifyFeatures: DisplayText get() = DisplayText.Res(R.string.mypage_spotify_features)
    /** フル再生 — マイページ */
    val spotifyFullPlayback: DisplayText get() = DisplayText.Res(R.string.mypage_spotify_full_playback)
    /** Spotify で鳴らすときは、音は Spotify アプリから出ます。鳴らす前に一度 Spotify アプリを開いておいてください。 — マイページ */
    val spotifyFullPlaybackNote: DisplayText get() = DisplayText.Res(R.string.mypage_spotify_full_playback_note)
    /** フル尺で鳴らす — Apple Music か Spotify を選ぶ行 */
    val spotifyFullPlaybackService: DisplayText get() = DisplayText.Res(R.string.mypage_spotify_full_playback_service)
    /** 図つきの手順を見る — マイページ */
    val spotifyHowTo: DisplayText get() = DisplayText.Res(R.string.mypage_spotify_how_to)
    /** Spotify の画面のどこを押すかを絵で案内します — マイページ */
    val spotifyHowToNote: DisplayText get() = DisplayText.Res(R.string.mypage_spotify_how_to_note)
    /** アプリを作る画面を開く — マイページ */
    val spotifyOpenCreateApp: DisplayText get() = DisplayText.Res(R.string.mypage_spotify_open_create_app)
    /** Spotify にログイン — マイページ */
    val spotifySignIn: DisplayText get() = DisplayText.Res(R.string.mypage_spotify_sign_in)
    /** もう一度ログイン — マイページ */
    val spotifySignInAgain: DisplayText get() = DisplayText.Res(R.string.mypage_spotify_sign_in_again)
    /** 曲を鳴らす許可を足すためです。Client ID はそのまま使います。 — マイページ */
    val spotifySignInAgainNote: DisplayText get() = DisplayText.Res(R.string.mypage_spotify_sign_in_again_note)
    /** Spotify で鳴らすには、もう一度ログインが要ります — マイページ */
    val spotifySignInAgainTitle: DisplayText get() = DisplayText.Res(R.string.mypage_spotify_sign_in_again_title)
    /** Spotify にログインできませんでした — マイページ */
    val spotifySignInFailed: DisplayText get() = DisplayText.Res(R.string.mypage_spotify_sign_in_failed)
    /** うまくいかないとき — マイページ */
    val spotifyTrouble: DisplayText get() = DisplayText.Res(R.string.mypage_spotify_trouble)
    /** イベント数 — マイページ */
    val statsEvents: DisplayText get() = DisplayText.Res(R.string.mypage_stats_events)
    /** アイドル数 — マイページ */
    val statsIdols: DisplayText get() = DisplayText.Res(R.string.mypage_stats_idols)
    /** 公演数 — マイページ */
    val statsShows: DisplayText get() = DisplayText.Res(R.string.mypage_stats_shows)
    /** 楽曲数 — マイページ */
    val statsSongs: DisplayText get() = DisplayText.Res(R.string.mypage_stats_songs)
    /** データ統計 — マイページ */
    val statsTitle: DisplayText get() = DisplayText.Res(R.string.mypage_stats_title)
    /** やめる — 確認で何もせず閉じるボタン */
    val stop: DisplayText get() = DisplayText.Res(R.string.mypage_stop)
    /** 完了 ({count}件) — データ同期の状態。count は取り込んだ件数 — 引数: count (int) */
    fun syncDone(count: Int): DisplayText = DisplayText.Res(R.string.mypage_sync_done, listOf(count))
    /** 全データ同期 — マイページ */
    val syncFull: DisplayText get() = DisplayText.Res(R.string.mypage_sync_full)
    /** 差分更新 — マイページ */
    val syncIncremental: DisplayText get() = DisplayText.Res(R.string.mypage_sync_incremental)
    /** 同期中 ({step}/{total}) {name} — データ同期の状態。name は同期しているデータの種類 — 引数: step (int), total (int), name (string) */
    fun syncRunning(step: Int, total: Int, name: String): DisplayText = DisplayText.Res(R.string.mypage_sync_running, listOf(step, total, name))
    /** 大 — 文字サイズの段 */
    val textSizeL: DisplayText get() = DisplayText.Res(R.string.mypage_text_size_l)
    /** 中 — 文字サイズの段 */
    val textSizeM: DisplayText get() = DisplayText.Res(R.string.mypage_text_size_m)
    /** OS のフォントサイズ設定に掛け合わせた倍率です。 — 文字サイズの説明 */
    val textSizeNote: DisplayText get() = DisplayText.Res(R.string.mypage_text_size_note)
    /** プレビュー — 選んだ文字サイズの見え方 */
    val textSizePreview: DisplayText get() = DisplayText.Res(R.string.mypage_text_size_preview)
    /** 小 — 文字サイズの段 */
    val textSizeS: DisplayText get() = DisplayText.Res(R.string.mypage_text_size_s)
    /** ストレイライト ・ 全員 — 文字サイズの見本。ストレイライトはユニット名なのでそのまま */
    val textSizeSample: DisplayText get() = DisplayText.Res(R.string.mypage_text_size_sample)
    /** 文字サイズ — マイページ */
    val textSizeTitle: DisplayText get() = DisplayText.Res(R.string.mypage_text_size_title)
    /** 特大 — 文字サイズの段 */
    val textSizeXl: DisplayText get() = DisplayText.Res(R.string.mypage_text_size_xl)
    /** 極小 — 文字サイズの段 */
    val textSizeXs: DisplayText get() = DisplayText.Res(R.string.mypage_text_size_xs)
    /** アイドル詳細で担当 (推し) に設定すると、ここで色を選べます。 — 設定のテーマ。担当がいないとき */
    val themeNoOshiSpaced: DisplayText get() = DisplayText.Res(R.string.mypage_theme_no_oshi_spaced)
    /** ON にすると、選んだ担当のイメージカラーがアプリ全体のアクセントカラーになります。 — 設定のテーマの説明 */
    val themeNoteSpaced: DisplayText get() = DisplayText.Res(R.string.mypage_theme_note_spaced)
    /** テーマにする担当 — マイページ */
    val themePick: DisplayText get() = DisplayText.Res(R.string.mypage_theme_pick)
    /** テーマ — マイページ */
    val themeTitle: DisplayText get() = DisplayText.Res(R.string.mypage_theme_title)
    /** 担当の色をテーマに使う — マイページ */
    val themeUseOshi: DisplayText get() = DisplayText.Res(R.string.mypage_theme_use_oshi)
    /** 件 — 前に数が付く */
    val unitItems: DisplayText get() = DisplayText.Res(R.string.mypage_unit_items)
    /** 人 — 前に数が付く */
    val unitPeople: DisplayText get() = DisplayText.Res(R.string.mypage_unit_people)
    /** 公演 — 公演の数の単位。前に数が付く */
    val unitShows: DisplayText get() = DisplayText.Res(R.string.mypage_unit_shows)
}
