// 生成物: i18n/catalog/errors.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/errors.json の文言。L10n.Errors から引く (iOS の L10n.Errors と同じ名前)。 */
object L10nErrors {
    /** この操作は制限されています。 — 運営に投稿を止められている人が送ろうとしたとき */
    val apiBanned: DisplayText get() = DisplayText.Res(R.string.errors_api_banned)
    /** 見つかりませんでした — サーバの通信の失敗 */
    val apiNotFound: DisplayText get() = DisplayText.Res(R.string.errors_api_not_found)
    /** 1日の上限に達しました。明日また試してください — サーバの通信の失敗 */
    val apiRateLimited: DisplayText get() = DisplayText.Res(R.string.errors_api_rate_limited)
    /** 通信エラー — サーバにつながらなかった */
    val apiTransport: DisplayText get() = DisplayText.Res(R.string.errors_api_transport)
    /** 添えた画像が見つかりませんでした。画像を添えて、もう一度頼んでください — チャットに頼んだ操作の失敗 */
    val assistantAttachmentMissing: DisplayText get() = DisplayText.Res(R.string.errors_assistant_attachment_missing)
    /** 参加の種類が分かりません — チャットに頼んだ操作の失敗 */
    val assistantAttendanceType: DisplayText get() = DisplayText.Res(R.string.errors_assistant_attendance_type)
    /** カレンダーアプリが見つかりませんでした — チャットで頼んだ操作の失敗 */
    val assistantCalendarApp: DisplayText get() = DisplayText.Res(R.string.errors_assistant_calendar_app)
    /** 素材の背景を切り抜けませんでした。切り抜かずに置くか、別の画像で試してください — チャットに頼んだ P名刺の直しの失敗 */
    val assistantCutout: DisplayText get() = DisplayText.Res(R.string.errors_assistant_cutout)
    /** 開く先が見つかりませんでした — チャットに頼んだ操作の失敗 */
    val assistantDestinationMissing: DisplayText get() = DisplayText.Res(R.string.errors_assistant_destination_missing)
    /** 名刺の絵が描かれていませんでした。もう一度「名刺の絵を描いて」と頼んでください — チャットに頼んだ P名刺の直しの失敗 */
    val assistantNoCardArt: DisplayText get() = DisplayText.Res(R.string.errors_assistant_no_card_art)
    /** メモを書けない対象です — チャットに頼んだ操作の失敗 */
    val assistantNoteTarget: DisplayText get() = DisplayText.Res(R.string.errors_assistant_note_target)
    /** この通知は設定できません — チャットで頼んだ操作の失敗 */
    val assistantNotification: DisplayText get() = DisplayText.Res(R.string.errors_assistant_notification)
    /** 続けて流すには Apple Music の契約か Spotify の連携が要ります — チャットに頼んだ操作の失敗 */
    val assistantPlayback: DisplayText get() = DisplayText.Res(R.string.errors_assistant_playback)
    /** 公演が見つかりませんでした — チャットに頼んだ操作の失敗 */
    val assistantShowMissing: DisplayText get() = DisplayText.Res(R.string.errors_assistant_show_missing)
    /** 素材の画像を読み込めませんでした — チャットに頼んだ P名刺の直しの失敗 */
    val assistantStickerImage: DisplayText get() = DisplayText.Res(R.string.errors_assistant_sticker_image)
    /** 素材はこれ以上置けません — チャットに頼んだ P名刺の直しの失敗 */
    val assistantStickerLimit: DisplayText get() = DisplayText.Res(R.string.errors_assistant_sticker_limit)
    /** X のアイコンを取れませんでした — チャットに頼んだ操作の失敗 */
    val assistantXIcon: DisplayText get() = DisplayText.Res(R.string.errors_assistant_x_icon)
    /** 壊れたファイルです — バックアップの読み込みの失敗 */
    val backupBroken: DisplayText get() = DisplayText.Res(R.string.errors_backup_broken)
    /** 新しいバージョンのアプリで作成されたファイルです — バックアップの読み込みの失敗 */
    val backupNewerApp: DisplayText get() = DisplayText.Res(R.string.errors_backup_newer_app)
    /** データが破損しているか改ざんされている可能性があります — バックアップの読み込みの失敗 */
    val backupTampered: DisplayText get() = DisplayText.Res(R.string.errors_backup_tampered)
    /** JSON の形式が正しくありません — ライブのバナーの取り込みの失敗 */
    val bannerBadJson: DisplayText get() = DisplayText.Res(R.string.errors_banner_bad_json)
    /** URL が正しくありません — ライブのバナーの取り込みの失敗 */
    val bannerBadUrl: DisplayText get() = DisplayText.Res(R.string.errors_banner_bad_url)
    /** 読み込めませんでした ({reason}) — ライブのバナーの取り込みの失敗。reason は OS のエラー文 — 引数: reason (string) */
    fun bannerFailed(reason: String): DisplayText = DisplayText.Res(R.string.errors_banner_failed, listOf(reason))
    /** 名刺の写真を切り抜けませんでした — P名刺の画像の保存の失敗 */
    val cardCrop: DisplayText get() = DisplayText.Res(R.string.errors_card_crop)
    /** 自作の名刺の画像を書き出せませんでした — P名刺の画像の保存の失敗 */
    val cardFaceImage: DisplayText get() = DisplayText.Res(R.string.errors_card_face_image)
    /** 担当の画像を書き出せませんでした — P名刺の画像の保存の失敗 */
    val cardOshiImage: DisplayText get() = DisplayText.Res(R.string.errors_card_oshi_image)
    /** 名刺の写真を書き出せませんでした — P名刺の画像の保存の失敗 */
    val cardPhoto: DisplayText get() = DisplayText.Res(R.string.errors_card_photo)
    /** ブラウザを開けませんでした — ChatGPT 連携の失敗 */
    val chatgptBrowser: DisplayText get() = DisplayText.Res(R.string.errors_chatgpt_browser)
    /** 歌詞とコールを読み取れませんでした。字がはっきり写った画像で試してください — コール表の画像の失敗 */
    val chatgptCallSheet: DisplayText get() = DisplayText.Res(R.string.errors_chatgpt_call_sheet)
    /** アイドルライブDB — ChatGPT 連携のあとブラウザに一瞬出るページの題 (アプリ名) */
    val chatgptCallbackAppName: DisplayText get() = DisplayText.Res(R.string.errors_chatgpt_callback_app_name)
    /** ChatGPT との連携を受け取りました — ChatGPT 連携のあとブラウザに一瞬出るページ */
    val chatgptCallbackDone: DisplayText get() = DisplayText.Res(R.string.errors_chatgpt_callback_done)
    /** 連携は完了しませんでした — ChatGPT 連携のあとブラウザに一瞬出るページ */
    val chatgptCallbackFailed: DisplayText get() = DisplayText.Res(R.string.errors_chatgpt_callback_failed)
    /** アプリに戻ります。この画面は閉じて大丈夫です。 — ChatGPT 連携のあとブラウザに一瞬出るページ */
    val chatgptCallbackReturn: DisplayText get() = DisplayText.Res(R.string.errors_chatgpt_callback_return)
    /** うまく組めませんでした — 予習 DJ の失敗 */
    val chatgptDjFailed: DisplayText get() = DisplayText.Res(R.string.errors_chatgpt_dj_failed)
    /** ChatGPT とのやりとりに失敗しました — ChatGPT とのやりとりの失敗 */
    val chatgptExchange: DisplayText get() = DisplayText.Res(R.string.errors_chatgpt_exchange)
    /** 画像を読み込めませんでした — コール表の画像の失敗 */
    val chatgptImage: DisplayText get() = DisplayText.Res(R.string.errors_chatgpt_image)
    /** 画像を読み込めませんでした。別の画像で試してください — チャットに添えた画像の失敗 */
    val chatgptImageRetry: DisplayText get() = DisplayText.Res(R.string.errors_chatgpt_image_retry)
    /** 127.0.0.1 で待ち受けできませんでした: {detail} — ChatGPT 連携のログインの戻り先を開けなかった — 引数: detail (string) */
    fun chatgptListen(detail: String): DisplayText = DisplayText.Res(R.string.errors_chatgpt_listen, listOf(detail))
    /** 待ち受けを止めました — ChatGPT 連携のログインの途中でやめた */
    val chatgptListenCancelled: DisplayText get() = DisplayText.Res(R.string.errors_chatgpt_listen_cancelled)
    /** この ChatGPT アカウントで使えるモデルがありません — ChatGPT 連携の失敗 */
    val chatgptNoModel: DisplayText get() = DisplayText.Res(R.string.errors_chatgpt_no_model)
    /** ChatGPT にログインしていません — ChatGPT 連携の失敗 */
    val chatgptNotSignedIn: DisplayText get() = DisplayText.Res(R.string.errors_chatgpt_not_signed_in)
    /** この長さの文は探せません — 「文で探す」の失敗 */
    val chatgptSearchLength: DisplayText get() = DisplayText.Res(R.string.errors_chatgpt_search_length)
    /** 会話が長くなりました。新しい会話を始めてください — チャットの失敗 */
    val chatgptTooLong: DisplayText get() = DisplayText.Res(R.string.errors_chatgpt_too_long)
    /** 設定を保存できませんでした (HTTP {status}) — セトリに名前を載せるかの設定の失敗。status は HTTP の番号 — 引数: status (int) */
    fun creditSaveFailed(status: Int): DisplayText = DisplayText.Res(R.string.errors_credit_save_failed, listOf(status))
    /** いまは受け付けていません — Discord 連携を止めているとき */
    val discordClosed: DisplayText get() = DisplayText.Res(R.string.errors_discord_closed)
    /** Discordのページを開けませんでした。時間をおいて再試行してください。 — Discord 連携の失敗 */
    val discordOpenFailed: DisplayText get() = DisplayText.Res(R.string.errors_discord_open_failed)
    /** 保存に失敗しました ({status}) — 編集を送れなかった理由。status は HTTP の番号 — 引数: status (int) */
    fun editSaveFailed(status: Int): DisplayText = DisplayText.Res(R.string.errors_edit_save_failed, listOf(status))
    /** 通信に失敗しました: {reason} — 編集を送れなかった理由。reason は OS のエラー文 — 引数: reason (string) */
    fun editTransport(reason: String): DisplayText = DisplayText.Res(R.string.errors_edit_transport, listOf(reason))
    /** エラー: {reason} — reason は OS・同期のエラー文 — 引数: reason (string) */
    fun generic(reason: String): DisplayText = DisplayText.Res(R.string.errors_generic, listOf(reason))
    /** JSONの形式が正しくありません — 画像の一括取り込みの失敗 */
    val imageImportBadJson: DisplayText get() = DisplayText.Res(R.string.errors_image_import_bad_json)
    /** 無効なURLです — 画像の一括取り込みの失敗 */
    val imageImportBadUrl: DisplayText get() = DisplayText.Res(R.string.errors_image_import_bad_url)
    /** 画像デコード失敗 — 取り込めなかった 1 件の理由 */
    val imageImportDecodeFailed: DisplayText get() = DisplayText.Res(R.string.errors_image_import_decode_failed)
    /** 取得失敗 — 画像の一括取り込みで 1 件ずつの失敗 */
    val imageImportDownloadFailed: DisplayText get() = DisplayText.Res(R.string.errors_image_import_download_failed)
    /** {kind} ID が見つからない — 取り込めなかった 1 件の理由。kind は ブランド・ユニット・アイドル — 引数: kind (string) */
    fun imageImportIdMissing(kind: String): DisplayText = DisplayText.Res(R.string.errors_image_import_id_missing, listOf(kind))
    /** URL が不正 — 取り込めなかった 1 件の理由 */
    val imageImportItemBadUrl: DisplayText get() = DisplayText.Res(R.string.errors_image_import_item_bad_url)
    /** 名前の解決に失敗しました — 画像の一括取り込みの失敗。JSON の名前をアイドルなどに結び付けられなかった */
    val imageImportResolveFailed: DisplayText get() = DisplayText.Res(R.string.errors_image_import_resolve_failed)
    /** Like するにはログインが必要です — セトリの曲への Like の失敗 */
    val likeSignIn: DisplayText get() = DisplayText.Res(R.string.errors_like_sign_in)
    /** {action}に失敗しました。変更は保存されていません。もう一度お試しください。 — action は「参加の記録」「マイタグの追加」など名詞の形の操作名 — 引数: action (string) */
    fun localWriteMessage(action: String): DisplayText = DisplayText.Res(R.string.errors_local_write_message, listOf(action))
    /** 保存できませんでした — 端末への書き込みの失敗の知らせの題 */
    val localWriteTitle: DisplayText get() = DisplayText.Res(R.string.errors_local_write_title)
    /** 行を直せませんでした — 歌詞・コールガイドの失敗 */
    val lyricsEditLine: DisplayText get() = DisplayText.Res(R.string.errors_lyrics_edit_line)
    /** ここ好きを送れませんでした — 歌詞・コールガイドの失敗 */
    val lyricsLike: DisplayText get() = DisplayText.Res(R.string.errors_lyrics_like)
    /** 歌詞を読み込めませんでした — 歌詞・コールガイドの失敗 */
    val lyricsLoadFailed: DisplayText get() = DisplayText.Res(R.string.errors_lyrics_load_failed)
    /** 歌詞を読み込めませんでした ({status}) — 歌詞・コールガイドの失敗。status は HTTP の番号 — 引数: status (int) */
    fun lyricsLoadFailedStatus(status: Int): DisplayText = DisplayText.Res(R.string.errors_lyrics_load_failed_status, listOf(status))
    /** 通信できませんでした — 歌詞・コールガイドの失敗 */
    val lyricsOffline: DisplayText get() = DisplayText.Res(R.string.errors_lyrics_offline)
    /** パート分けを保存できませんでした — 歌詞・コールガイドの失敗 */
    val lyricsParts: DisplayText get() = DisplayText.Res(R.string.errors_lyrics_parts)
    /** 公開状態を変えられませんでした — 歌詞・コールガイドの失敗 */
    val lyricsPublish: DisplayText get() = DisplayText.Res(R.string.errors_lyrics_publish)
    /** 報告を送れませんでした — 歌詞・コールガイドの失敗 */
    val lyricsReport: DisplayText get() = DisplayText.Res(R.string.errors_lyrics_report)
    /** 前の版に戻せませんでした — 歌詞・コールガイドの失敗 */
    val lyricsRestore: DisplayText get() = DisplayText.Res(R.string.errors_lyrics_restore)
    /** 行の区切りを変えられませんでした — 歌詞・コールガイドの失敗 */
    val lyricsStructure: DisplayText get() = DisplayText.Res(R.string.errors_lyrics_structure)
    /** 歌詞を送信できませんでした — 歌詞・コールガイドの失敗 */
    val lyricsSubmit: DisplayText get() = DisplayText.Res(R.string.errors_lyrics_submit)
    /** タイミングを保存できませんでした — 歌詞・コールガイドの失敗 */
    val lyricsTiming: DisplayText get() = DisplayText.Res(R.string.errors_lyrics_timing)
    /** 通信できませんでした。 — プレイリストを公開できなかった理由 */
    val playlistOffline: DisplayText get() = DisplayText.Res(R.string.errors_playlist_offline)
    /** 今日の上限に達しました。しばらくしてからお試しください。 — プレイリストを公開できなかった理由 */
    val playlistRateLimited: DisplayText get() = DisplayText.Res(R.string.errors_playlist_rate_limited)
    /** ログインが必要です。 — プレイリストを公開できなかった理由 */
    val playlistUnauthorized: DisplayText get() = DisplayText.Res(R.string.errors_playlist_unauthorized)
    /** お題の作成にはサインインが必要です — お題を作れなかった理由 */
    val pollUnauthorized: DisplayText get() = DisplayText.Res(R.string.errors_poll_unauthorized)
    /** サーバーからの応答が不正です — セトリ予想の投票の失敗 */
    val predictionInvalidResponse: DisplayText get() = DisplayText.Res(R.string.errors_prediction_invalid_response)
    /** 通信に失敗しました。電波の良いところでもう一度お試しください — セトリ予想の投票の失敗 */
    val predictionOffline: DisplayText get() = DisplayText.Res(R.string.errors_prediction_offline)
    /** 投票の制限に達しました。明日またお試しください — セトリ予想の投票の失敗 */
    val predictionRateLimited: DisplayText get() = DisplayText.Res(R.string.errors_prediction_rate_limited)
    /** サーバーエラー (HTTP {status}) — セトリ予想の投票の失敗。status は HTTP の番号 — 引数: status (int) */
    fun predictionServerStatus(status: Int): DisplayText = DisplayText.Res(R.string.errors_prediction_server_status, listOf(status))
    /** 1公演につき投票できるのは{count}曲までです — セトリ予想の投票の失敗 — 引数: count (count) */
    fun predictionVoteLimit(count: Int): DisplayText = DisplayText.Plural(R.plurals.errors_prediction_vote_limit, count, listOf(count))
    /** この端末ではサインイン情報を保存できません — サインインの失敗 (端末の保存先を開けない) */
    val signInStorage: DisplayText get() = DisplayText.Res(R.string.errors_sign_in_storage)
    /** DB がまだ無い — 端末のデータベースを読めなかった理由 (詳細に出る) */
    val snapshotNoDatabase: DisplayText get() = DisplayText.Res(R.string.errors_snapshot_no_database)
    /** マスタデータを読み込めませんでした — 端末のデータベースを読めなかったとき */
    val snapshotUnavailable: DisplayText get() = DisplayText.Res(R.string.errors_snapshot_unavailable)
    /** 同期に失敗しました — データの同期の失敗 */
    val syncFailed: DisplayText get() = DisplayText.Res(R.string.errors_sync_failed)
    /** 初期データの読み込みに失敗しました。アプリを再起動しても直らない場合は再インストールをお試しください。\n(詳細: {reason}) — 最初のデータの読み込みの失敗。reason は OS のエラー文 — 引数: reason (string) */
    fun syncSeedFailed(reason: String): DisplayText = DisplayText.Res(R.string.errors_sync_seed_failed, listOf(reason))
    /** データが不正です — 引き継ぎコードの失敗 */
    val transferBadRequest: DisplayText get() = DisplayText.Res(R.string.errors_transfer_bad_request)
    /** 通信に失敗しました — 引き継ぎコードの失敗 */
    val transferFailed: DisplayText get() = DisplayText.Res(R.string.errors_transfer_failed)
    /** 通信に失敗しました (HTTP {status}) — 引き継ぎコードの失敗。status は HTTP の番号 — 引数: status (int) */
    fun transferFailedStatus(status: Int): DisplayText = DisplayText.Res(R.string.errors_transfer_failed_status, listOf(status))
    /** コードが無効か期限切れです — 引き継ぎコードの失敗 */
    val transferNotFound: DisplayText get() = DisplayText.Res(R.string.errors_transfer_not_found)
    /** しばらく待ってから再試行してください — 引き継ぎコードの失敗 */
    val transferRateLimited: DisplayText get() = DisplayText.Res(R.string.errors_transfer_rate_limited)
    /** ログインが必要です — 引き継ぎコードの失敗 */
    val transferUnauthorized: DisplayText get() = DisplayText.Res(R.string.errors_transfer_unauthorized)
}
