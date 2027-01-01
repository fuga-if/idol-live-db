// 生成物: i18n/catalog/errors.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/errors.json の文言 (表 Errors)
    enum Errors {
        /// 重複しています — サーバの通信の失敗 (同じものがもうある)
        static var apiConflict: LocalizedStringResource {
            LocalizedStringResource("errors.api.conflict", defaultValue: "重複しています", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// レスポンス形式エラー — サーバの答えを読めなかった
        static var apiDecoding: LocalizedStringResource {
            LocalizedStringResource("errors.api.decoding", defaultValue: "レスポンス形式エラー", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 見つかりませんでした — サーバの通信の失敗
        static var apiNotFound: LocalizedStringResource {
            LocalizedStringResource("errors.api.not_found", defaultValue: "見つかりませんでした", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 1日の上限に達しました。明日また試してください — サーバの通信の失敗
        static var apiRateLimited: LocalizedStringResource {
            LocalizedStringResource("errors.api.rate_limited", defaultValue: "1日の上限に達しました。明日また試してください", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// サーバーエラー — 詳しい理由が無いとき
        static var apiServer: LocalizedStringResource {
            LocalizedStringResource("errors.api.server", defaultValue: "サーバーエラー", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// サーバーエラー ({status}): {detail} — status は HTTP の番号、detail はサーバの文 — 引数: status (int), detail (string)
        static func apiServerDetail(status: Int, detail: String) -> LocalizedStringResource {
            LocalizedStringResource("errors.api.server_detail", defaultValue: "サーバーエラー (\(String(status))): \(detail)", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// サーバーエラー ({status}) — status は HTTP の番号 — 引数: status (int)
        static func apiServerStatus(status: Int) -> LocalizedStringResource {
            LocalizedStringResource("errors.api.server_status", defaultValue: "サーバーエラー (\(String(status)))", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 通信エラー — サーバにつながらなかった
        static var apiTransport: LocalizedStringResource {
            LocalizedStringResource("errors.api.transport", defaultValue: "通信エラー", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 認証エラー — サーバの通信の失敗 (ログインが切れている)
        static var apiUnauthorized: LocalizedStringResource {
            LocalizedStringResource("errors.api.unauthorized", defaultValue: "認証エラー", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 添えた画像が見つかりませんでした。画像を添えて、もう一度頼んでください — チャットに頼んだ操作の失敗
        static var assistantAttachmentMissing: LocalizedStringResource {
            LocalizedStringResource("errors.assistant.attachment_missing", defaultValue: "添えた画像が見つかりませんでした。画像を添えて、もう一度頼んでください", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参加の種類が分かりません — チャットに頼んだ操作の失敗
        static var assistantAttendanceType: LocalizedStringResource {
            LocalizedStringResource("errors.assistant.attendance_type", defaultValue: "参加の種類が分かりません", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// カレンダーへの追加が許可されていません。設定アプリで許可してください — チャットに頼んだ操作の失敗
        static var assistantCalendarDenied: LocalizedStringResource {
            LocalizedStringResource("errors.assistant.calendar_denied", defaultValue: "カレンダーへの追加が許可されていません。設定アプリで許可してください", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 素材の背景を切り抜けませんでした。切り抜かずに置くか、別の画像で試してください — チャットに頼んだ P名刺の直しの失敗
        static var assistantCutout: LocalizedStringResource {
            LocalizedStringResource("errors.assistant.cutout", defaultValue: "素材の背景を切り抜けませんでした。切り抜かずに置くか、別の画像で試してください", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 開く先が見つかりませんでした — チャットに頼んだ操作の失敗
        static var assistantDestinationMissing: LocalizedStringResource {
            LocalizedStringResource("errors.assistant.destination_missing", defaultValue: "開く先が見つかりませんでした", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺の絵が描かれていませんでした。もう一度「名刺の絵を描いて」と頼んでください — チャットに頼んだ P名刺の直しの失敗
        static var assistantNoCardArt: LocalizedStringResource {
            LocalizedStringResource("errors.assistant.no_card_art", defaultValue: "名刺の絵が描かれていませんでした。もう一度「名刺の絵を描いて」と頼んでください", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// メモを書けない対象です — チャットに頼んだ操作の失敗
        static var assistantNoteTarget: LocalizedStringResource {
            LocalizedStringResource("errors.assistant.note_target", defaultValue: "メモを書けない対象です", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 続けて流すには Apple Music の契約か Spotify の連携が要ります — チャットに頼んだ操作の失敗
        static var assistantPlayback: LocalizedStringResource {
            LocalizedStringResource("errors.assistant.playback", defaultValue: "続けて流すには Apple Music の契約か Spotify の連携が要ります", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演が見つかりませんでした — チャットに頼んだ操作の失敗
        static var assistantShowMissing: LocalizedStringResource {
            LocalizedStringResource("errors.assistant.show_missing", defaultValue: "公演が見つかりませんでした", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 素材の画像を読み込めませんでした — チャットに頼んだ P名刺の直しの失敗
        static var assistantStickerImage: LocalizedStringResource {
            LocalizedStringResource("errors.assistant.sticker_image", defaultValue: "素材の画像を読み込めませんでした", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 素材はこれ以上置けません — チャットに頼んだ P名刺の直しの失敗
        static var assistantStickerLimit: LocalizedStringResource {
            LocalizedStringResource("errors.assistant.sticker_limit", defaultValue: "素材はこれ以上置けません", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグを付けられませんでした (同じ名前のタグがあるかもしれません) — チャットに頼んだ操作の失敗
        static var assistantTag: LocalizedStringResource {
            LocalizedStringResource("errors.assistant.tag", defaultValue: "タグを付けられませんでした (同じ名前のタグがあるかもしれません)", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// X のアイコンを取れませんでした — チャットに頼んだ操作の失敗
        static var assistantXIcon: LocalizedStringResource {
            LocalizedStringResource("errors.assistant.x_icon", defaultValue: "X のアイコンを取れませんでした", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// データが破損しています — バックアップの読み込みの失敗
        static var backupChecksum: LocalizedStringResource {
            LocalizedStringResource("errors.backup.checksum", defaultValue: "データが破損しています", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ファイルの形式が正しくありません — バックアップの読み込みの失敗
        static var backupMalformed: LocalizedStringResource {
            LocalizedStringResource("errors.backup.malformed", defaultValue: "ファイルの形式が正しくありません", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 対応していないバックアップ形式です (schemaVersion: {version}) — バックアップの読み込みの失敗 — 引数: version (int)
        static func backupSchemaVersion(version: Int) -> LocalizedStringResource {
            LocalizedStringResource("errors.backup.schema_version", defaultValue: "対応していないバックアップ形式です (schemaVersion: \(String(version)))", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// JSON の形式が正しくありません — ライブのバナーの取り込みの失敗
        static var bannerBadJson: LocalizedStringResource {
            LocalizedStringResource("errors.banner.bad_json", defaultValue: "JSON の形式が正しくありません", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// URL が正しくありません — ライブのバナーの取り込みの失敗
        static var bannerBadUrl: LocalizedStringResource {
            LocalizedStringResource("errors.banner.bad_url", defaultValue: "URL が正しくありません", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読み込めませんでした ({reason}) — ライブのバナーの取り込みの失敗。reason は OS のエラー文 — 引数: reason (string)
        static func bannerFailed(reason: String) -> LocalizedStringResource {
            LocalizedStringResource("errors.banner.failed", defaultValue: "読み込めませんでした (\(reason))", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読み込めませんでした (HTTP {status}) — ライブのバナーの取り込みの失敗 — 引数: status (int)
        static func bannerHttp(status: Int) -> LocalizedStringResource {
            LocalizedStringResource("errors.banner.http", defaultValue: "読み込めませんでした (HTTP \(String(status)))", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 日付の解析に失敗しました: {date} — 公演をカレンダーに足せなかった — 引数: date (string)
        static func calendarInvalidDate(date: String) -> LocalizedStringResource {
            LocalizedStringResource("errors.calendar.invalid_date", defaultValue: "日付の解析に失敗しました: \(date)", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// デフォルトカレンダーが見つかりませんでした。設定でカレンダーへのアクセスを許可してください。 — 公演をカレンダーに足せなかった
        static var calendarNoDefault: LocalizedStringResource {
            LocalizedStringResource("errors.calendar.no_default", defaultValue: "デフォルトカレンダーが見つかりませんでした。設定でカレンダーへのアクセスを許可してください。", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ブラウザを開けませんでした — ChatGPT 連携の失敗
        static var chatgptBrowser: LocalizedStringResource {
            LocalizedStringResource("errors.chatgpt.browser", defaultValue: "ブラウザを開けませんでした", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞とコールを読み取れませんでした。字がはっきり写った画像で試してください — コール表の画像の失敗
        static var chatgptCallSheet: LocalizedStringResource {
            LocalizedStringResource("errors.chatgpt.call_sheet", defaultValue: "歌詞とコールを読み取れませんでした。字がはっきり写った画像で試してください", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドルライブDB — ChatGPT 連携のあとブラウザに一瞬出るページの題 (アプリ名)
        static var chatgptCallbackAppName: LocalizedStringResource {
            LocalizedStringResource("errors.chatgpt.callback.app_name", defaultValue: "アイドルライブDB", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ChatGPT との連携を受け取りました — ChatGPT 連携のあとブラウザに一瞬出るページ
        static var chatgptCallbackDone: LocalizedStringResource {
            LocalizedStringResource("errors.chatgpt.callback.done", defaultValue: "ChatGPT との連携を受け取りました", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 連携は完了しませんでした — ChatGPT 連携のあとブラウザに一瞬出るページ
        static var chatgptCallbackFailed: LocalizedStringResource {
            LocalizedStringResource("errors.chatgpt.callback.failed", defaultValue: "連携は完了しませんでした", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アプリに戻ります。この画面は閉じて大丈夫です。 — ChatGPT 連携のあとブラウザに一瞬出るページ
        static var chatgptCallbackReturn: LocalizedStringResource {
            LocalizedStringResource("errors.chatgpt.callback.return", defaultValue: "アプリに戻ります。この画面は閉じて大丈夫です。", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ChatGPT とつなげませんでした — ChatGPT 連携の失敗
        static var chatgptConnect: LocalizedStringResource {
            LocalizedStringResource("errors.chatgpt.connect", defaultValue: "ChatGPT とつなげませんでした", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// うまく組めませんでした — 予習 DJ の失敗
        static var chatgptDjFailed: LocalizedStringResource {
            LocalizedStringResource("errors.chatgpt.dj_failed", defaultValue: "うまく組めませんでした", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この公演の流れは組めません — 予習 DJ の失敗
        static var chatgptDjUnavailable: LocalizedStringResource {
            LocalizedStringResource("errors.chatgpt.dj_unavailable", defaultValue: "この公演の流れは組めません", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ChatGPT とのやりとりに失敗しました — ChatGPT とのやりとりの失敗
        static var chatgptExchange: LocalizedStringResource {
            LocalizedStringResource("errors.chatgpt.exchange", defaultValue: "ChatGPT とのやりとりに失敗しました", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像を読み込めませんでした — コール表の画像の失敗
        static var chatgptImage: LocalizedStringResource {
            LocalizedStringResource("errors.chatgpt.image", defaultValue: "画像を読み込めませんでした", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像を読み込めませんでした。別の画像で試してください — チャットに添えた画像の失敗
        static var chatgptImageRetry: LocalizedStringResource {
            LocalizedStringResource("errors.chatgpt.image_retry", defaultValue: "画像を読み込めませんでした。別の画像で試してください", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 127.0.0.1 で待ち受けできませんでした: {detail} — ChatGPT 連携のログインの戻り先を開けなかった — 引数: detail (string)
        static func chatgptListen(detail: String) -> LocalizedStringResource {
            LocalizedStringResource("errors.chatgpt.listen", defaultValue: "127.0.0.1 で待ち受けできませんでした: \(detail)", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 待ち受けを止めました — ChatGPT 連携のログインの途中でやめた
        static var chatgptListenCancelled: LocalizedStringResource {
            LocalizedStringResource("errors.chatgpt.listen_cancelled", defaultValue: "待ち受けを止めました", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この ChatGPT アカウントで使えるモデルがありません — ChatGPT 連携の失敗
        static var chatgptNoModel: LocalizedStringResource {
            LocalizedStringResource("errors.chatgpt.no_model", defaultValue: "この ChatGPT アカウントで使えるモデルがありません", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ChatGPT にログインしていません — ChatGPT 連携の失敗
        static var chatgptNotSignedIn: LocalizedStringResource {
            LocalizedStringResource("errors.chatgpt.not_signed_in", defaultValue: "ChatGPT にログインしていません", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 乱数を作れませんでした — ChatGPT 連携の失敗
        static var chatgptRandom: LocalizedStringResource {
            LocalizedStringResource("errors.chatgpt.random", defaultValue: "乱数を作れませんでした", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この長さの文は探せません — 「文で探す」の失敗
        static var chatgptSearchLength: LocalizedStringResource {
            LocalizedStringResource("errors.chatgpt.search_length", defaultValue: "この長さの文は探せません", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 会話が長くなりました。新しい会話を始めてください — チャットの失敗
        static var chatgptTooLong: LocalizedStringResource {
            LocalizedStringResource("errors.chatgpt.too_long", defaultValue: "会話が長くなりました。新しい会話を始めてください", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// いまは受け付けていません — Discord 連携を止めているとき
        static var discordClosed: LocalizedStringResource {
            LocalizedStringResource("errors.discord.closed", defaultValue: "いまは受け付けていません", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Discordのページを開けませんでした。時間をおいて再試行してください。 — Discord 連携の失敗
        static var discordOpenFailed: LocalizedStringResource {
            LocalizedStringResource("errors.discord.open_failed", defaultValue: "Discordのページを開けませんでした。時間をおいて再試行してください。", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// エラー: {reason} — reason は OS・同期のエラー文 — 引数: reason (string)
        static func generic(reason: String) -> LocalizedStringResource {
            LocalizedStringResource("errors.generic", defaultValue: "エラー: \(reason)", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// JSONの形式が正しくありません — 画像の一括取り込みの失敗
        static var imageImportBadJson: LocalizedStringResource {
            LocalizedStringResource("errors.image_import.bad_json", defaultValue: "JSONの形式が正しくありません", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 無効なURLです — 画像の一括取り込みの失敗
        static var imageImportBadUrl: LocalizedStringResource {
            LocalizedStringResource("errors.image_import.bad_url", defaultValue: "無効なURLです", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 削除エラー: {reason} — カスタム画像の全削除の失敗。reason は OS のエラー文 — 引数: reason (string)
        static func imageImportClearFailed(reason: String) -> LocalizedStringResource {
            LocalizedStringResource("errors.image_import.clear_failed", defaultValue: "削除エラー: \(reason)", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像デコード失敗 — 取り込めなかった 1 件の理由
        static var imageImportDecodeFailed: LocalizedStringResource {
            LocalizedStringResource("errors.image_import.decode_failed", defaultValue: "画像デコード失敗", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {kind} ID が見つからない — 取り込めなかった 1 件の理由。kind は ブランド・ユニット・アイドル — 引数: kind (string)
        static func imageImportIdMissing(kind: String) -> LocalizedStringResource {
            LocalizedStringResource("errors.image_import.id_missing", defaultValue: "\(kind) ID が見つからない", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// URL が不正 — 取り込めなかった 1 件の理由
        static var imageImportItemBadUrl: LocalizedStringResource {
            LocalizedStringResource("errors.image_import.item_bad_url", defaultValue: "URL が不正", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Like するには Apple Sign In が必要です — セトリの曲への Like の失敗
        static var likeUnauthorized: LocalizedStringResource {
            LocalizedStringResource("errors.like.unauthorized", defaultValue: "Like するには Apple Sign In が必要です", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {action}に失敗しました。変更は保存されていません。もう一度お試しください。 — action は「参加の記録」「マイタグの追加」など名詞の形の操作名 — 引数: action (string)
        static func localWriteMessage(action: String) -> LocalizedStringResource {
            LocalizedStringResource("errors.local_write.message", defaultValue: "\(action)に失敗しました。変更は保存されていません。もう一度お試しください。", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 保存できませんでした — 端末への書き込みの失敗の知らせの題
        static var localWriteTitle: LocalizedStringResource {
            LocalizedStringResource("errors.local_write.title", defaultValue: "保存できませんでした", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// サーバーからの応答が不正です — セトリ予想の投票の失敗
        static var predictionInvalidResponse: LocalizedStringResource {
            LocalizedStringResource("errors.prediction.invalid_response", defaultValue: "サーバーからの応答が不正です", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 対象が見つかりませんでした — セトリ予想の投票の失敗
        static var predictionNotFound: LocalizedStringResource {
            LocalizedStringResource("errors.prediction.not_found", defaultValue: "対象が見つかりませんでした", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 投票の制限に達しました。明日またお試しください — セトリ予想の投票の失敗
        static var predictionRateLimited: LocalizedStringResource {
            LocalizedStringResource("errors.prediction.rate_limited", defaultValue: "投票の制限に達しました。明日またお試しください", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// サーバーエラー: {detail} — セトリ予想の投票の失敗 — 引数: detail (string)
        static func predictionServer(detail: String) -> LocalizedStringResource {
            LocalizedStringResource("errors.prediction.server", defaultValue: "サーバーエラー: \(detail)", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 1曲につき予想できるのは8人までです — 歌う人の予想の失敗
        static var predictionTooManyPerformers: LocalizedStringResource {
            LocalizedStringResource("errors.prediction.too_many_performers", defaultValue: "1曲につき予想できるのは8人までです", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 投票にはApple Sign Inが必要です — セトリ予想の投票の失敗
        static var predictionUnauthorized: LocalizedStringResource {
            LocalizedStringResource("errors.prediction.unauthorized", defaultValue: "投票にはApple Sign Inが必要です", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 1公演につき投票できるのは{count}曲までです — セトリ予想の投票の失敗 — 引数: count (count)
        static func predictionVoteLimit(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("errors.prediction.vote_limit", defaultValue: "1公演につき投票できるのは\(count)曲までです", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 最新のデータ更新を取り込めませんでした。これまでのデータのまま使えます (次に起動したときにもう一度試します)。\n(詳細: {reason}) — 起動のときの知らせの本文 — 引数: reason (string)
        static func reseedMessage(reason: String) -> LocalizedStringResource {
            LocalizedStringResource("errors.reseed.message", defaultValue: "最新のデータ更新を取り込めませんでした。これまでのデータのまま使えます (次に起動したときにもう一度試します)。\n(詳細: \(reason))", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// iCloud状態の確認に失敗: {reason} — データの同期の失敗。reason は OS のエラー文 — 引数: reason (string)
        static func syncIcloudStatus(reason: String) -> LocalizedStringResource {
            LocalizedStringResource("errors.sync.icloud_status", defaultValue: "iCloud状態の確認に失敗: \(reason)", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// iCloudアカウントが利用できません — データの同期の失敗
        static var syncIcloudUnavailable: LocalizedStringResource {
            LocalizedStringResource("errors.sync.icloud_unavailable", defaultValue: "iCloudアカウントが利用できません", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 同期日時の保存に失敗: {reason} — データの同期の失敗。reason は OS のエラー文 — 引数: reason (string)
        static func syncSaveDate(reason: String) -> LocalizedStringResource {
            LocalizedStringResource("errors.sync.save_date", defaultValue: "同期日時の保存に失敗: \(reason)", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// スキーマ設定が必要です: CloudKit Dashboard で {type} の modifiedAt を QUERYABLE + SORTABLE に設定してください — データの同期の失敗 (開発者向け)。type は CloudKit のレコードの型 — 引数: type (string)
        static func syncSchema(type: String) -> LocalizedStringResource {
            LocalizedStringResource("errors.sync.schema", defaultValue: "スキーマ設定が必要です: CloudKit Dashboard で \(type) の modifiedAt を QUERYABLE + SORTABLE に設定してください", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name}の同期に失敗: {reason} — データの同期の失敗。name はコアが返す種類の名前、reason は OS のエラー文 — 引数: name (core), reason (string)
        static func syncStepFailed(name: String, reason: String) -> LocalizedStringResource {
            LocalizedStringResource("errors.sync.step_failed", defaultValue: "\(name)の同期に失敗: \(reason)", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 通信エラーが発生しました — 引き継ぎコードの失敗
        static var transferNetwork: LocalizedStringResource {
            LocalizedStringResource("errors.transfer.network", defaultValue: "通信エラーが発生しました", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コードが無効か期限切れです — 引き継ぎコードの失敗
        static var transferNotFound: LocalizedStringResource {
            LocalizedStringResource("errors.transfer.not_found", defaultValue: "コードが無効か期限切れです", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ログインが必要です — 引き継ぎコードの失敗
        static var transferUnauthorized: LocalizedStringResource {
            LocalizedStringResource("errors.transfer.unauthorized", defaultValue: "ログインが必要です", table: "Errors", locale: L10n.locale, bundle: L10n.bundle)
        }
    }
}
