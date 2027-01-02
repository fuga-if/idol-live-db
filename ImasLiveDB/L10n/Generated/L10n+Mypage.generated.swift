// 生成物: i18n/catalog/mypage.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/mypage.json の文言 (表 Mypage)
    enum Mypage {
        /// アプリについて — マイページ
        static var aboutApp: LocalizedStringResource {
            LocalizedStringResource("mypage.about.app", defaultValue: "アプリについて", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// クレジット — マイページ
        static var aboutCredits: LocalizedStringResource {
            LocalizedStringResource("mypage.about.credits", defaultValue: "クレジット", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プライバシーポリシー — マイページ
        static var aboutPrivacy: LocalizedStringResource {
            LocalizedStringResource("mypage.about.privacy", defaultValue: "プライバシーポリシー", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アプリ情報 — マイページ
        static var aboutSection: LocalizedStringResource {
            LocalizedStringResource("mypage.about.section", defaultValue: "アプリ情報", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// サポート — マイページ
        static var aboutSupport: LocalizedStringResource {
            LocalizedStringResource("mypage.about.support", defaultValue: "サポート", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 利用規約 — マイページ
        static var aboutTerms: LocalizedStringResource {
            LocalizedStringResource("mypage.about.terms", defaultValue: "利用規約", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 本アプリは非公式のファンメイドアプリです。 — マイページ
        static var aboutUnofficial: LocalizedStringResource {
            LocalizedStringResource("mypage.about.unofficial", defaultValue: "本アプリは非公式のファンメイドアプリです。", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アプリバージョン — マイページ
        static var aboutVersion: LocalizedStringResource {
            LocalizedStringResource("mypage.about.version", defaultValue: "アプリバージョン", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// メールアドレス — マイページ
        static var accountEmail: LocalizedStringResource {
            LocalizedStringResource("mypage.account.email", defaultValue: "メールアドレス", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ログアウト — マイページ
        static var accountLogout: LocalizedStringResource {
            LocalizedStringResource("mypage.account.logout", defaultValue: "ログアウト", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ログアウトしますか？ — マイページ
        static var accountLogoutConfirm: LocalizedStringResource {
            LocalizedStringResource("mypage.account.logout_confirm", defaultValue: "ログアウトしますか？", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ログイン — アカウントの行の見出し。右に「Apple」か「Google」
        static var accountMethod: LocalizedStringResource {
            LocalizedStringResource("mypage.account.method", defaultValue: "ログイン", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ユーザー — 表示名が無いとき
        static var accountNoName: LocalizedStringResource {
            LocalizedStringResource("mypage.account.no_name", defaultValue: "ユーザー", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ログインするとライブ・セトリ・楽曲データの編集や Good ができます — マイページ
        static var accountSignInNote: LocalizedStringResource {
            LocalizedStringResource("mypage.account.sign_in_note", defaultValue: "ログインするとライブ・セトリ・楽曲データの編集や Good ができます", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ログイン中 — マイページ
        static var accountSignedIn: LocalizedStringResource {
            LocalizedStringResource("mypage.account.signed_in", defaultValue: "ログイン中", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ログインしていません — マイページ
        static var accountSignedOut: LocalizedStringResource {
            LocalizedStringResource("mypage.account.signed_out", defaultValue: "ログインしていません", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ログインすると編集・投票・ブログができます — マイページ
        static var accountSignedOutNote: LocalizedStringResource {
            LocalizedStringResource("mypage.account.signed_out_note", defaultValue: "ログインすると編集・投票・ブログができます", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アカウント — マイページ
        static var accountTitle: LocalizedStringResource {
            LocalizedStringResource("mypage.account.title", defaultValue: "アカウント", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ユーザーをモデレーション — 管理者だけに出る
        static var adminModeration: LocalizedStringResource {
            LocalizedStringResource("mypage.admin.moderation", defaultValue: "ユーザーをモデレーション", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 対象ユーザーの ID を入力すると編集履歴の確認・BAN・一括取り消しができます。 — 管理者だけに出る
        static var adminModerationMessage: LocalizedStringResource {
            LocalizedStringResource("mypage.admin.moderation_message", defaultValue: "対象ユーザーの ID を入力すると編集履歴の確認・BAN・一括取り消しができます。", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 対象ユーザー ID を指定して編集履歴の確認・BAN・一括取り消し、 全曲のサブスク再生可否チェック等を行います。 — 管理者だけに出る
        static var adminNote: LocalizedStringResource {
            LocalizedStringResource("mypage.admin.note", defaultValue: "対象ユーザー ID を指定して編集履歴の確認・BAN・一括取り消し、 全曲のサブスク再生可否チェック等を行います。", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 再生可否チェック (Apple Music) — 管理者だけに出る
        static var adminPlayability: LocalizedStringResource {
            LocalizedStringResource("mypage.admin.playability", defaultValue: "再生可否チェック (Apple Music)", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 管理者 — 管理者だけに出る
        static var adminTitle: LocalizedStringResource {
            LocalizedStringResource("mypage.admin.title", defaultValue: "管理者", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ユーザー ID — 管理者だけに出る
        static var adminUserId: LocalizedStringResource {
            LocalizedStringResource("mypage.admin.user_id", defaultValue: "ユーザー ID", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// すべて — 絞り込みなし
        static var all: LocalizedStringResource {
            LocalizedStringResource("mypage.all", defaultValue: "すべて", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Apple Music へのアクセスを許可 — マイページ
        static var appleMusicAllow: LocalizedStringResource {
            LocalizedStringResource("mypage.apple_music.allow", defaultValue: "Apple Music へのアクセスを許可", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 設定アプリで Apple Music を許可 — マイページ
        static var appleMusicAllowInSettings: LocalizedStringResource {
            LocalizedStringResource("mypage.apple_music.allow_in_settings", defaultValue: "設定アプリで Apple Music を許可", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 許可するまで、曲は試聴 (30 秒) で鳴ります — マイページ
        static var appleMusicAllowNote: LocalizedStringResource {
            LocalizedStringResource("mypage.apple_music.allow_note", defaultValue: "許可するまで、曲は試聴 (30 秒) で鳴ります", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Apple Music の契約がありません — マイページ
        static var appleMusicNoPlan: LocalizedStringResource {
            LocalizedStringResource("mypage.apple_music.no_plan", defaultValue: "Apple Music の契約がありません", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 契約するまで、曲は試聴 (30 秒) で鳴ります — マイページ
        static var appleMusicNoPlanNote: LocalizedStringResource {
            LocalizedStringResource("mypage.apple_music.no_plan_note", defaultValue: "契約するまで、曲は試聴 (30 秒) で鳴ります", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// フル尺で鳴らせます — Apple Music の契約があるとき
        static var appleMusicReady: LocalizedStringResource {
            LocalizedStringResource("mypage.apple_music.ready", defaultValue: "フル尺で鳴らせます", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲を鳴らすと歌詞を追いかけられます — マイページ
        static var appleMusicReadyNote: LocalizedStringResource {
            LocalizedStringResource("mypage.apple_music.ready_note", defaultValue: "曲を鳴らすと歌詞を追いかけられます", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 現地参加のライブがありません — マイページ
        static var attendedEmptyLive: LocalizedStringResource {
            LocalizedStringResource("mypage.attended.empty_live", defaultValue: "現地参加のライブがありません", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブビューイング参加のライブがありません — マイページ
        static var attendedEmptyLiveViewing: LocalizedStringResource {
            LocalizedStringResource("mypage.attended.empty_live_viewing", defaultValue: "ライブビューイング参加のライブがありません", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 配信参加のライブがありません — マイページ
        static var attendedEmptyStream: LocalizedStringResource {
            LocalizedStringResource("mypage.attended.empty_stream", defaultValue: "配信参加のライブがありません", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参加したライブ — マイページ
        static var attendedTitle: LocalizedStringResource {
            LocalizedStringResource("mypage.attended.title", defaultValue: "参加したライブ", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 引き継ぎコード — マイページ
        static var backupCode: LocalizedStringResource {
            LocalizedStringResource("mypage.backup.code", defaultValue: "引き継ぎコード", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 24時間有効・1回のみ使用可能です (期限: {time}) — マイページ — 引数: time (string)
        static func backupCodeExpires(time: String) -> LocalizedStringResource {
            LocalizedStringResource("mypage.backup.code_expires", defaultValue: "24時間有効・1回のみ使用可能です (期限: \(time))", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 引き継ぎコードの発行に失敗しました — マイページ
        static var backupCodeFailed: LocalizedStringResource {
            LocalizedStringResource("mypage.backup.code_failed", defaultValue: "引き継ぎコードの発行に失敗しました", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 引き継ぎコードを発行する — マイページ
        static var backupCreateCode: LocalizedStringResource {
            LocalizedStringResource("mypage.backup.create_code", defaultValue: "引き継ぎコードを発行する", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 発行中... — マイページ
        static var backupCreatingCode: LocalizedStringResource {
            LocalizedStringResource("mypage.backup.creating_code", defaultValue: "発行中...", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// バックアップの保存に失敗しました — マイページ
        static var backupExportFailed: LocalizedStringResource {
            LocalizedStringResource("mypage.backup.export_failed", defaultValue: "バックアップの保存に失敗しました", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当/お気に入りはiCloudで自動バックアップされていますが、これは投票履歴・端末IDも含めた手動バックアップです。機種変更やAndroid版への移行、iCloudが使えない場合にご利用ください。同一端末からの復元でない場合は「端末IDも引き継ぐ」はオフのままにしてください。引き継ぎコードの発行・復元にはログインが必要です。ファイル保存はログイン不要です。 — マイページ
        static var backupNote: LocalizedStringResource {
            LocalizedStringResource("mypage.backup.note", defaultValue: "担当/お気に入りはiCloudで自動バックアップされていますが、これは投票履歴・端末IDも含めた手動バックアップです。機種変更やAndroid版への移行、iCloudが使えない場合にご利用ください。同一端末からの復元でない場合は「端末IDも引き継ぐ」はオフのままにしてください。引き継ぎコードの発行・復元にはログインが必要です。ファイル保存はログイン不要です。", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 復元 — マイページ
        static var backupRestore: LocalizedStringResource {
            LocalizedStringResource("mypage.backup.restore", defaultValue: "復元", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 復元時に端末IDも引き継ぐ(上級者向け・通常はOFF) — マイページ
        static var backupRestoreDeviceId: LocalizedStringResource {
            LocalizedStringResource("mypage.backup.restore_device_id", defaultValue: "復元時に端末IDも引き継ぐ(上級者向け・通常はOFF)", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 復元に失敗しました — マイページ
        static var backupRestoreFailed: LocalizedStringResource {
            LocalizedStringResource("mypage.backup.restore_failed", defaultValue: "復元に失敗しました", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ファイルから復元する — マイページ
        static var backupRestoreFile: LocalizedStringResource {
            LocalizedStringResource("mypage.backup.restore_file", defaultValue: "ファイルから復元する", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 復元しました — マイページ
        static var backupRestored: LocalizedStringResource {
            LocalizedStringResource("mypage.backup.restored", defaultValue: "復元しました", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ファイルに保存する — マイページ
        static var backupSaveFile: LocalizedStringResource {
            LocalizedStringResource("mypage.backup.save_file", defaultValue: "ファイルに保存する", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// バックアップファイルを共有 — マイページ
        static var backupShareFile: LocalizedStringResource {
            LocalizedStringResource("mypage.backup.share_file", defaultValue: "バックアップファイルを共有", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// バックアップ — マイページ
        static var backupTitle: LocalizedStringResource {
            LocalizedStringResource("mypage.backup.title", defaultValue: "バックアップ", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count} 件 — マイページ — 引数: count (int)
        static func bannerCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("mypage.banner.count", defaultValue: "\(String(count)) 件", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読み込む — マイページ
        static var bannerLoad: LocalizedStringResource {
            LocalizedStringResource("mypage.banner.load", defaultValue: "読み込む", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {time} に読み込み — バナーの最後の読み込み。time は「12/21 9:12」 — 引数: time (string)
        static func bannerLoadedAt(time: String) -> LocalizedStringResource {
            LocalizedStringResource("mypage.banner.loaded_at", defaultValue: "\(time) に読み込み", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読み込み中… — マイページ
        static var bannerLoading: LocalizedStringResource {
            LocalizedStringResource("mypage.banner.loading", defaultValue: "読み込み中…", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブ ID と画像 URL の JSON ファイルの URL を入力してください。\n形式: {{"ライブID": "画像URL", ...}} — URL を入れるアラートの説明
        static var bannerMessage: LocalizedStringResource {
            LocalizedStringResource("mypage.banner.message", defaultValue: "ライブ ID と画像 URL の JSON ファイルの URL を入力してください。\n形式: {\"ライブID\": \"画像URL\", ...}", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アプリを開いたとき、1 日 1 回この URL が読み直され、新しいライブの分が足されます。画像はこの端末にだけ保存されます。 — マイページ
        static var bannerNote: LocalizedStringResource {
            LocalizedStringResource("mypage.banner.note", defaultValue: "アプリを開いたとき、1 日 1 回この URL が読み直され、新しいライブの分が足されます。画像はこの端末にだけ保存されます。", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブのバナーを読み込む — マイページ
        static var bannerOpen: LocalizedStringResource {
            LocalizedStringResource("mypage.banner.open", defaultValue: "ライブのバナーを読み込む", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブのバナー — マイページ
        static var bannerTitle: LocalizedStringResource {
            LocalizedStringResource("mypage.banner.title", defaultValue: "ライブのバナー", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当は丸、メインは二重丸で P名刺の画像 (SNS に貼る画像) の担当ブランドに付きます。メインはいくつでも選べます。 — マイページ
        static var brandRolesNote: LocalizedStringResource {
            LocalizedStringResource("mypage.brand_roles.note", defaultValue: "担当は丸、メインは二重丸で P名刺の画像 (SNS に貼る画像) の担当ブランドに付きます。メインはいくつでも選べます。", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当アイドルと参加した公演から組んだ見立てです。動かすと決まります。担当は丸、メインは二重丸で P名刺の画像 (SNS に貼る画像) の担当ブランドに付きます。メインはいくつでも選べます。 — まだ自分で決めていないとき。後半は brand_roles.note と同じ
        static var brandRolesNoteEstimated: LocalizedStringResource {
            LocalizedStringResource("mypage.brand_roles.note_estimated", defaultValue: "担当アイドルと参加した公演から組んだ見立てです。動かすと決まります。担当は丸、メインは二重丸で P名刺の画像 (SNS に貼る画像) の担当ブランドに付きます。メインはいくつでも選べます。", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当しているブランドを選んでください。P名刺の画像 (SNS に貼る画像) の担当ブランドの丸になります。あとから設定 (マイページ) で直せます。 — マイページ
        static var brandRolesPrompt: LocalizedStringResource {
            LocalizedStringResource("mypage.brand_roles.prompt", defaultValue: "担当しているブランドを選んでください。P名刺の画像 (SNS に貼る画像) の担当ブランドの丸になります。あとから設定 (マイページ) で直せます。", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当ブランド — マイページ
        static var brandRolesTitle: LocalizedStringResource {
            LocalizedStringResource("mypage.brand_roles.title", defaultValue: "担当ブランド", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 配信参加も回収に含める — マイページ
        static var collectionIncludeStream: LocalizedStringResource {
            LocalizedStringResource("mypage.collection.include_stream", defaultValue: "配信参加も回収に含める", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 回収はリアルライブ(ライブ/フェス)の現地参加のみが対象です。配信でしか観られない方は、配信参加も回収に含められます。 — マイページ
        static var collectionNote: LocalizedStringResource {
            LocalizedStringResource("mypage.collection.note", defaultValue: "回収はリアルライブ(ライブ/フェス)の現地参加のみが対象です。配信でしか観られない方は、配信参加も回収に含められます。", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 披露回収 — ライブで生で聴いた曲の記録
        static var collectionTitle: LocalizedStringResource {
            LocalizedStringResource("mypage.collection.title", defaultValue: "披露回収", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 内訳 — マイページ
        static var contributionsBreakdown: LocalizedStringResource {
            LocalizedStringResource("mypage.contributions.breakdown", defaultValue: "内訳", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 1 回の編集がいくつもの種類にまたがるときは、それぞれに数えます。 — マイページ
        static var contributionsBreakdownNote: LocalizedStringResource {
            LocalizedStringResource("mypage.contributions.breakdown_note", defaultValue: "1 回の編集がいくつもの種類にまたがるときは、それぞれに数えます。", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 届いた Good — マイページ
        static var contributionsGoods: LocalizedStringResource {
            LocalizedStringResource("mypage.contributions.goods", defaultValue: "届いた Good", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 先週の反響 — マイページ
        static var contributionsLastWeek: LocalizedStringResource {
            LocalizedStringResource("mypage.contributions.last_week", defaultValue: "先週の反響", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// あなたが入れたセトリの公演ページを見た人の数です。公演ごとに 1 人 1 回で数え、いくつも見た人はその数だけ数えます (のべ人数)。 — マイページ
        static var contributionsLastWeekNote: LocalizedStringResource {
            LocalizedStringResource("mypage.contributions.last_week_note", defaultValue: "あなたが入れたセトリの公演ページを見た人の数です。公演ごとに 1 人 1 回で数え、いくつも見た人はその数だけ数えます (のべ人数)。", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ここ好き {number} — 歌詞の好きな行に付く印の数 — 引数: number (int)
        static func contributionsLineLikes(number: Int) -> LocalizedStringResource {
            LocalizedStringResource("mypage.contributions.line_likes", defaultValue: "ここ好き \(String(number))", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公開された歌詞 — マイページ
        static var contributionsLyrics: LocalizedStringResource {
            LocalizedStringResource("mypage.contributions.lyrics", defaultValue: "公開された歌詞", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// あなたの投稿で公開された歌詞と、いまの「ここ好き」の数です。 — マイページ
        static var contributionsLyricsNote: LocalizedStringResource {
            LocalizedStringResource("mypage.contributions.lyrics_note", defaultValue: "あなたの投稿で公開された歌詞と、いまの「ここ好き」の数です。", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 自分の編集を確認・取り消す — マイページ
        static var contributionsOpenEdits: LocalizedStringResource {
            LocalizedStringResource("mypage.contributions.open_edits", defaultValue: "自分の編集を確認・取り消す", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブ・楽曲・セトリの編集履歴 — マイページ
        static var contributionsOpenEditsNote: LocalizedStringResource {
            LocalizedStringResource("mypage.contributions.open_edits_note", defaultValue: "ライブ・楽曲・セトリの編集履歴", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// マイ投稿 — 画面の題
        static var contributionsTitle: LocalizedStringResource {
            LocalizedStringResource("mypage.contributions.title", defaultValue: "マイ投稿", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コミュニティへの投稿累計 — 数字の見出し
        static var contributionsTotal: LocalizedStringResource {
            LocalizedStringResource("mypage.contributions.total", defaultValue: "コミュニティへの投稿累計", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アプリから入れた編集の件数です。取り消された編集も数えます。 — マイページ
        static var contributionsTotalNote: LocalizedStringResource {
            LocalizedStringResource("mypage.contributions.total_note", defaultValue: "アプリから入れた編集の件数です。取り消された編集も数えます。", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 見られた公演 — マイページ
        static var contributionsViewedShows: LocalizedStringResource {
            LocalizedStringResource("mypage.contributions.viewed_shows", defaultValue: "見られた公演", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セトリを見た人 (のべ) — マイページ
        static var contributionsViewers: LocalizedStringResource {
            LocalizedStringResource("mypage.contributions.viewers", defaultValue: "セトリを見た人 (のべ)", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 削除する — マイページ
        static var deleteAccountConfirm: LocalizedStringResource {
            LocalizedStringResource("mypage.delete_account.confirm", defaultValue: "削除する", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 削除に失敗しました — マイページ
        static var deleteAccountFailed: LocalizedStringResource {
            LocalizedStringResource("mypage.delete_account.failed", defaultValue: "削除に失敗しました", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// サーバー上のあなたの編集・Good・予想・ユーザー情報がすべて削除され、サインアウトされます。この操作は取り消せません。 — マイページ
        static var deleteAccountMessage: LocalizedStringResource {
            LocalizedStringResource("mypage.delete_account.message", defaultValue: "サーバー上のあなたの編集・Good・予想・ユーザー情報がすべて削除され、サインアウトされます。この操作は取り消せません。", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アカウントを削除 — マイページ
        static var deleteAccountOpen: LocalizedStringResource {
            LocalizedStringResource("mypage.delete_account.open", defaultValue: "アカウントを削除", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アカウントを削除しますか? — マイページ
        static var deleteAccountTitle: LocalizedStringResource {
            LocalizedStringResource("mypage.delete_account.title", defaultValue: "アカウントを削除しますか?", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブ・楽曲・セトリを編集すると、ここに履歴が残り、後から取り消せます。 — マイページ
        static var editsEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("mypage.edits.empty.message", defaultValue: "ライブ・楽曲・セトリを編集すると、ここに履歴が残り、後から取り消せます。", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだ編集がありません — マイページ
        static var editsEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("mypage.edits.empty.title", defaultValue: "まだ編集がありません", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 取り消す — 編集を元に戻すボタン
        static var editsRevertConfirm: LocalizedStringResource {
            LocalizedStringResource("mypage.edits.revert.confirm", defaultValue: "取り消す", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 別のユーザーがこの後に編集したため取り消せませんでした。 — マイページ
        static var editsRevertConflict: LocalizedStringResource {
            LocalizedStringResource("mypage.edits.revert.conflict", defaultValue: "別のユーザーがこの後に編集したため取り消せませんでした。", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 取り消しに失敗しました: {reason} — reason は OS のエラー文 — 引数: reason (string)
        static func editsRevertError(reason: String) -> LocalizedStringResource {
            LocalizedStringResource("mypage.edits.revert.error", defaultValue: "取り消しに失敗しました: \(reason)", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 取り消せませんでした ({reason})。 — マイページ — 引数: reason (string)
        static func editsRevertFailed(reason: String) -> LocalizedStringResource {
            LocalizedStringResource("mypage.edits.revert.failed", defaultValue: "取り消せませんでした (\(reason))。", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{name}」を編集前の状態に戻します。この操作も履歴に記録されます。 — name は編集の内容 — 引数: name (string)
        static func editsRevertMessage(name: String) -> LocalizedStringResource {
            LocalizedStringResource("mypage.edits.revert.message", defaultValue: "「\(name)」を編集前の状態に戻します。この操作も履歴に記録されます。", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この編集を取り消しますか？ — マイページ
        static var editsRevertTitle: LocalizedStringResource {
            LocalizedStringResource("mypage.edits.revert.title", defaultValue: "この編集を取り消しますか？", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 差戻し済み — 取り消した編集の札
        static var editsReverted: LocalizedStringResource {
            LocalizedStringResource("mypage.edits.reverted", defaultValue: "差戻し済み", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 自分の編集 — マイページ
        static var editsTitle: LocalizedStringResource {
            LocalizedStringResource("mypage.edits.title", defaultValue: "自分の編集", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブ — お気に入りの切り替え
        static var favoritesEvents: LocalizedStringResource {
            LocalizedStringResource("mypage.favorites.events", defaultValue: "ライブ", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドル — お気に入りの切り替え
        static var favoritesIdols: LocalizedStringResource {
            LocalizedStringResource("mypage.favorites.idols", defaultValue: "アイドル", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// お気に入りのライブがありません — マイページ
        static var favoritesNoEvents: LocalizedStringResource {
            LocalizedStringResource("mypage.favorites.no_events", defaultValue: "お気に入りのライブがありません", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// お気に入りのアイドルがいません — マイページ
        static var favoritesNoIdols: LocalizedStringResource {
            LocalizedStringResource("mypage.favorites.no_idols", defaultValue: "お気に入りのアイドルがいません", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// お気に入りの曲がありません — マイページ
        static var favoritesNoSongs: LocalizedStringResource {
            LocalizedStringResource("mypage.favorites.no_songs", defaultValue: "お気に入りの曲がありません", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲 — お気に入りの切り替え
        static var favoritesSongs: LocalizedStringResource {
            LocalizedStringResource("mypage.favorites.songs", defaultValue: "曲", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// お気に入り — 画面の題
        static var favoritesTitle: LocalizedStringResource {
            LocalizedStringResource("mypage.favorites.title", defaultValue: "お気に入り", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 使い方を見る — マイページ
        static var howToOpen: LocalizedStringResource {
            LocalizedStringResource("mypage.how_to.open", defaultValue: "使い方を見る", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 使い方 — マイページ
        static var howToTitle: LocalizedStringResource {
            LocalizedStringResource("mypage.how_to.title", defaultValue: "使い方", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// インポート — マイページ
        static var imageImportAction: LocalizedStringResource {
            LocalizedStringResource("mypage.image_import.action", defaultValue: "インポート", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ブランド画像をインポート — マイページ
        static var imageImportBrands: LocalizedStringResource {
            LocalizedStringResource("mypage.image_import.brands", defaultValue: "ブランド画像をインポート", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ブランド名(または short_name / id)と画像URLのJSONファイルのURLを入力してください。\n形式: {{"765AS": "画像URL", ...}} — URL を入れるアラートの説明
        static var imageImportBrandsMessage: LocalizedStringResource {
            LocalizedStringResource("mypage.image_import.brands_message", defaultValue: "ブランド名(または short_name / id)と画像URLのJSONファイルのURLを入力してください。\n形式: {\"765AS\": \"画像URL\", ...}", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ブランド画像インポート — マイページ
        static var imageImportBrandsTitle: LocalizedStringResource {
            LocalizedStringResource("mypage.image_import.brands_title", defaultValue: "ブランド画像インポート", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// カスタム画像を全削除 — マイページ
        static var imageImportClear: LocalizedStringResource {
            LocalizedStringResource("mypage.image_import.clear", defaultValue: "カスタム画像を全削除", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// カスタム画像をすべて削除 — 取り込んだ画像を消す確認の見出し (Android は行の名前にも使う)
        static var imageImportClearAll: LocalizedStringResource {
            LocalizedStringResource("mypage.image_import.clear_all", defaultValue: "カスタム画像をすべて削除", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 取り込んだアイドル・ユニット・ブランドの画像とライブのバナーをすべて消します。元に戻せません。 — 取り込んだ画像を消す確認
        static var imageImportClearAllMessage: LocalizedStringResource {
            LocalizedStringResource("mypage.image_import.clear_all_message", defaultValue: "取り込んだアイドル・ユニット・ブランドの画像とライブのバナーをすべて消します。元に戻せません。", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 失敗内訳 ({count} 件) — マイページ — 引数: count (count)
        static func imageImportFailures(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("mypage.image_import.failures", defaultValue: "失敗内訳 (\(count) 件)", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// キャラクター画像をインポート — マイページ
        static var imageImportIdols: LocalizedStringResource {
            LocalizedStringResource("mypage.image_import.idols", defaultValue: "キャラクター画像をインポート", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドル名と画像URLのJSONファイルのURLを入力してください。\n形式: {{"アイドル名": "画像URL", ...}} — URL を入れるアラートの説明
        static var imageImportIdolsMessage: LocalizedStringResource {
            LocalizedStringResource("mypage.image_import.idols_message", defaultValue: "アイドル名と画像URLのJSONファイルのURLを入力してください。\n形式: {\"アイドル名\": \"画像URL\", ...}", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像一括インポート — マイページ
        static var imageImportIdolsTitle: LocalizedStringResource {
            LocalizedStringResource("mypage.image_import.idols_title", defaultValue: "画像一括インポート", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 型紙 JSON をダウンロード → URL を埋めて GitHub Gist 等にアップ → そのファイル URL をインポートに貼り付け。自分で入れたアイドルの画像は残り、ほかの既存画像は上書きされます。 — マイページ
        static var imageImportNote: LocalizedStringResource {
            LocalizedStringResource("mypage.image_import.note", defaultValue: "型紙 JSON をダウンロード → URL を埋めて GitHub Gist 等にアップ → そのファイル URL をインポートに貼り付け。自分で入れたアイドルの画像は残り、ほかの既存画像は上書きされます。", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 型紙 JSON をダウンロード (ブランド) — マイページ
        static var imageImportTemplateBrands: LocalizedStringResource {
            LocalizedStringResource("mypage.image_import.template_brands", defaultValue: "型紙 JSON をダウンロード (ブランド)", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 型紙 JSON をダウンロード (アイドル) — マイページ
        static var imageImportTemplateIdols: LocalizedStringResource {
            LocalizedStringResource("mypage.image_import.template_idols", defaultValue: "型紙 JSON をダウンロード (アイドル)", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 型紙 JSON をダウンロード (ユニット) — マイページ
        static var imageImportTemplateUnits: LocalizedStringResource {
            LocalizedStringResource("mypage.image_import.template_units", defaultValue: "型紙 JSON をダウンロード (ユニット)", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像インポート — マイページ
        static var imageImportTitle: LocalizedStringResource {
            LocalizedStringResource("mypage.image_import.title", defaultValue: "画像インポート", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ユニット画像をインポート — マイページ
        static var imageImportUnits: LocalizedStringResource {
            LocalizedStringResource("mypage.image_import.units", defaultValue: "ユニット画像をインポート", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ユニット名(または id)と画像URLのJSONファイルのURLを入力してください。\n形式: {{"S.E.M": "画像URL", ...}} — URL を入れるアラートの説明
        static var imageImportUnitsMessage: LocalizedStringResource {
            LocalizedStringResource("mypage.image_import.units_message", defaultValue: "ユニット名(または id)と画像URLのJSONファイルのURLを入力してください。\n形式: {\"S.E.M\": \"画像URL\", ...}", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ユニット画像インポート — マイページ
        static var imageImportUnitsTitle: LocalizedStringResource {
            LocalizedStringResource("mypage.image_import.units_title", defaultValue: "ユニット画像インポート", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// お知らせはありません — マイページ
        static var inboxEmpty: LocalizedStringResource {
            LocalizedStringResource("mypage.inbox.empty", defaultValue: "お知らせはありません", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// すべて既読 — マイページ
        static var inboxMarkAllRead: LocalizedStringResource {
            LocalizedStringResource("mypage.inbox.mark_all_read", defaultValue: "すべて既読", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// お知らせ — マイページ
        static var inboxTitle: LocalizedStringResource {
            LocalizedStringResource("mypage.inbox.title", defaultValue: "お知らせ", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}件 — 一覧の件数 — 引数: count (int)
        static func itemCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("mypage.item_count", defaultValue: "\(String(count))件", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {language}に戻す — 切り替えた直後の帯のボタン。切り替える前の言語で書く — 引数: language (string)
        static func languageBack(language: String) -> LocalizedStringResource {
            LocalizedStringResource("mypage.language.back", defaultValue: "\(language)に戻す", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {language}にしました — 切り替えた直後の帯。language は画面の言語で書いた言語名 — 引数: language (string)
        static func languageChanged(language: String) -> LocalizedStringResource {
            LocalizedStringResource("mypage.language.changed", defaultValue: "\(language)にしました", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 端末の設定に合わせる — 表示言語の選択肢
        static var languageDevice: LocalizedStringResource {
            LocalizedStringResource("mypage.language.device", defaultValue: "端末の設定に合わせる", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// いまは{language} — 端末の設定に合わせたときの言語。language は画面の言語で書いた言語名 — 引数: language (string)
        static func languageDeviceNow(language: String) -> LocalizedStringResource {
            LocalizedStringResource("mypage.language.device_now", defaultValue: "いまは\(language)", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 端末の設定 — 設定の行の右に出す値 (端末の設定に合わせているとき)
        static var languageDeviceShort: LocalizedStringResource {
            LocalizedStringResource("mypage.language.device_short", defaultValue: "端末の設定", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 許可を求める確認など、端末が出す文は、端末の言語のままです。 — 言語の選択肢の下の注記
        static var languageNote: LocalizedStringResource {
            LocalizedStringResource("mypage.language.note", defaultValue: "許可を求める確認など、端末が出す文は、端末の言語のままです。", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 言語 — 設定の行と画面の見出し。行では右に英語で Language と添える
        static var languageTitle: LocalizedStringResource {
            LocalizedStringResource("mypage.language.title", defaultValue: "言語", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読み込みに失敗しました: {reason} — reason は OS のエラー文 — 引数: reason (string)
        static func loadFailed(reason: String) -> LocalizedStringResource {
            LocalizedStringResource("mypage.load_failed", defaultValue: "読み込みに失敗しました: \(reason)", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読み込み中... — マイページ
        static var loading: LocalizedStringResource {
            LocalizedStringResource("mypage.loading", defaultValue: "読み込み中...", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 段の数と名前を変えられます。段を減らすと、その段の曲は 1 つ下に移ります (記録は消えません)。 — マイページ
        static var masteryNote: LocalizedStringResource {
            LocalizedStringResource("mypage.mastery.note", defaultValue: "段の数と名前を変えられます。段を減らすと、その段の曲は 1 つ下に移ります (記録は消えません)。", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 習熟度の段階 — マイページ
        static var masterySteps: LocalizedStringResource {
            LocalizedStringResource("mypage.mastery.steps", defaultValue: "習熟度の段階", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 習熟度 — マイページ
        static var masteryTitle: LocalizedStringResource {
            LocalizedStringResource("mypage.mastery.title", defaultValue: "習熟度", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 自分 — 自分のアカウントの画面の題
        static var me: LocalizedStringResource {
            LocalizedStringResource("mypage.me", defaultValue: "自分", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// メニュー — 左上の自分のアイコンの読み上げ (押すと横メニュー)
        static var menuA11y: LocalizedStringResource {
            LocalizedStringResource("mypage.menu.a11y", defaultValue: "メニュー", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参加 — 後ろに参加した公演の数が付く
        static var menuAttended: LocalizedStringResource {
            LocalizedStringResource("mypage.menu.attended", defaultValue: "参加", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// P名刺 — プロデューサーの名刺
        static var menuCard: LocalizedStringResource {
            LocalizedStringResource("mypage.menu.card", defaultValue: "P名刺", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アカウント — 表示名が無いときに menu.signed_in.a11y に入る
        static var menuNoName: LocalizedStringResource {
            LocalizedStringResource("mypage.menu.no_name", defaultValue: "アカウント", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ブログ — マイページ
        static var menuNotes: LocalizedStringResource {
            LocalizedStringResource("mypage.menu.notes", defaultValue: "ブログ", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 遊ぶ — クイズ・ガチャなど
        static var menuPlay: LocalizedStringResource {
            LocalizedStringResource("mypage.menu.play", defaultValue: "遊ぶ", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// お題 — 投票のお題の画面
        static var menuPolls: LocalizedStringResource {
            LocalizedStringResource("mypage.menu.polls", defaultValue: "お題", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 記録 — 横メニューの項目。参加したライブなどの一覧
        static var menuRecords: LocalizedStringResource {
            LocalizedStringResource("mypage.menu.records", defaultValue: "記録", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// しらべる — 横メニューの項目。年表・統計・用語など
        static var menuResearch: LocalizedStringResource {
            LocalizedStringResource("mypage.menu.research", defaultValue: "しらべる", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// メニュー ({name}) — 左上の自分のアイコンの読み上げ。name は表示名 — 引数: name (string)
        static func menuSignedInA11y(name: String) -> LocalizedStringResource {
            LocalizedStringResource("mypage.menu.signed_in.a11y", defaultValue: "メニュー (\(name))", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 通知を許可する — マイページ
        static var notificationAllow: LocalizedStringResource {
            LocalizedStringResource("mypage.notification.allow", defaultValue: "通知を許可する", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当アイドルの誕生日 — マイページ
        static var notificationBirthday: LocalizedStringResource {
            LocalizedStringResource("mypage.notification.birthday", defaultValue: "担当アイドルの誕生日", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 通知が拒否されています。設定アプリから許可してください。 — マイページ
        static var notificationDenied: LocalizedStringResource {
            LocalizedStringResource("mypage.notification.denied", defaultValue: "通知が拒否されています。設定アプリから許可してください。", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブ1週間前 — マイページ
        static var notificationLiveWeek: LocalizedStringResource {
            LocalizedStringResource("mypage.notification.live_week", defaultValue: "ライブ1週間前", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 月曜が近いことを知らせる (日曜 20:00) — マイページ
        static var notificationMonday: LocalizedStringResource {
            LocalizedStringResource("mypage.notification.monday", defaultValue: "月曜が近いことを知らせる (日曜 20:00)", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// お気に入りまたは参加マークしたイベントにライブ前・チケット通知を送ります。 — マイページ
        static var notificationNote: LocalizedStringResource {
            LocalizedStringResource("mypage.notification.note", defaultValue: "お気に入りまたは参加マークしたイベントにライブ前・チケット通知を送ります。", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// チケット締切・当落通知 — マイページ
        static var notificationTicket: LocalizedStringResource {
            LocalizedStringResource("mypage.notification.ticket", defaultValue: "チケット締切・当落通知", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 通知 — マイページ
        static var notificationTitle: LocalizedStringResource {
            LocalizedStringResource("mypage.notification.title", defaultValue: "通知", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドル詳細の「担当」を付けると、ここに並びます。 — マイページ
        static var oshiEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("mypage.oshi.empty.message", defaultValue: "アイドル詳細の「担当」を付けると、ここに並びます。", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当アイドルがいません — マイページ
        static var oshiEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("mypage.oshi.empty.title", defaultValue: "担当アイドルがいません", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当アイドル — 画面の題・横メニューの項目
        static var oshiTitle: LocalizedStringResource {
            LocalizedStringResource("mypage.oshi.title", defaultValue: "担当アイドル", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}人 — マイページ — 引数: count (int)
        static func peopleCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("mypage.people_count", defaultValue: "\(String(count))人", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演ページに名前を載せる — マイページ
        static var privacyCredit: LocalizedStringResource {
            LocalizedStringResource("mypage.privacy.credit", defaultValue: "公演ページに名前を載せる", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セトリを入れた公演の末尾に出ます — マイページ
        static var privacyCreditNote: LocalizedStringResource {
            LocalizedStringResource("mypage.privacy.credit_note", defaultValue: "セトリを入れた公演の末尾に出ます", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 設定を変更できませんでした — マイページ
        static var privacyFailed: LocalizedStringResource {
            LocalizedStringResource("mypage.privacy.failed", defaultValue: "設定を変更できませんでした", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公開の設定 — マイページ
        static var privacyTitle: LocalizedStringResource {
            LocalizedStringResource("mypage.privacy.title", defaultValue: "公開の設定", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 投票に添える属性 — 年代などの答えた属性
        static var privacyVoter: LocalizedStringResource {
            LocalizedStringResource("mypage.privacy.voter", defaultValue: "投票に添える属性", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 答えた属性をすべての票に添えます — マイページ
        static var privacyVoterNote: LocalizedStringResource {
            LocalizedStringResource("mypage.privacy.voter_note", defaultValue: "答えた属性をすべての票に添えます", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 書き手のページを見る — マイページ
        static var privacyWriterPage: LocalizedStringResource {
            LocalizedStringResource("mypage.privacy.writer_page", defaultValue: "書き手のページを見る", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ほかの人から見えるブログの一覧 — マイページ
        static var privacyWriterPageNote: LocalizedStringResource {
            LocalizedStringResource("mypage.privacy.writer_page_note", defaultValue: "ほかの人から見えるブログの一覧", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プロフィール画像を変える — マイページ
        static var profileChangeImageA11y: LocalizedStringResource {
            LocalizedStringResource("mypage.profile.change_image.a11y", defaultValue: "プロフィール画像を変える", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ID を決める — マイページ
        static var profileChooseHandle: LocalizedStringResource {
            LocalizedStringResource("mypage.profile.choose_handle", defaultValue: "ID を決める", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プロフィールを編集 — マイページ
        static var profileEdit: LocalizedStringResource {
            LocalizedStringResource("mypage.profile.edit", defaultValue: "プロフィールを編集", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像・表示名・書き手の ID — マイページ
        static var profileEditNote: LocalizedStringResource {
            LocalizedStringResource("mypage.profile.edit_note", defaultValue: "画像・表示名・書き手の ID", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 書き手の ID — ブログを書く人の @ID
        static var profileHandle: LocalizedStringResource {
            LocalizedStringResource("mypage.profile.handle", defaultValue: "書き手の ID", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ブログの書き手のページの住所になります — マイページ
        static var profileHandleNote: LocalizedStringResource {
            LocalizedStringResource("mypage.profile.handle_note", defaultValue: "ブログの書き手のページの住所になります", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 表示名 — マイページ
        static var profileName: LocalizedStringResource {
            LocalizedStringResource("mypage.profile.name", defaultValue: "表示名", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 表示名の保存に失敗 — マイページ
        static var profileNameFailed: LocalizedStringResource {
            LocalizedStringResource("mypage.profile.name_failed", defaultValue: "表示名の保存に失敗", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 今日はこれ以上、表示名を変更できません。明日また試してください — マイページ
        static var profileNameLimit: LocalizedStringResource {
            LocalizedStringResource("mypage.profile.name_limit", defaultValue: "今日はこれ以上、表示名を変更できません。明日また試してください", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ブログ・お題・公演ページのクレジットに出る名前です ({max} 文字まで) — マイページ — 引数: max (int)
        static func profileNameNote(max: Int) -> LocalizedStringResource {
            LocalizedStringResource("mypage.profile.name_note", defaultValue: "ブログ・お題・公演ページのクレジットに出る名前です (\(String(max)) 文字まで)", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 設定 — マイページ
        static var settings: LocalizedStringResource {
            LocalizedStringResource("mypage.settings", defaultValue: "設定", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブ一覧をバナーで並べる — マイページ
        static var settingsBannerCards: LocalizedStringResource {
            LocalizedStringResource("mypage.settings.banner_cards", defaultValue: "ライブ一覧をバナーで並べる", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// バナーを読み込んだライブだけ、バナー付きのカードで出ます — マイページ
        static var settingsBannerCardsNote: LocalizedStringResource {
            LocalizedStringResource("mypage.settings.banner_cards_note", defaultValue: "バナーを読み込んだライブだけ、バナー付きのカードで出ます", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// デフォルトブランド — マイページ
        static var settingsDefaultBrand: LocalizedStringResource {
            LocalizedStringResource("mypage.settings.default_brand", defaultValue: "デフォルトブランド", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲一覧にイントロドン導線を表示 — マイページ
        static var settingsIntroQuizBar: LocalizedStringResource {
            LocalizedStringResource("mypage.settings.intro_quiz_bar", defaultValue: "曲一覧にイントロドン導線を表示", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セトリの歌唱者 — アイドル名と声優名のどちらで出すか
        static var settingsPerformerName: LocalizedStringResource {
            LocalizedStringResource("mypage.settings.performer_name", defaultValue: "セトリの歌唱者", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブ名を省略表示 — マイページ
        static var settingsShortEventName: LocalizedStringResource {
            LocalizedStringResource("mypage.settings.short_event_name", defaultValue: "ライブ名を省略表示", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タブバー — マイページ
        static var settingsTabBar: LocalizedStringResource {
            LocalizedStringResource("mypage.settings.tab_bar", defaultValue: "タブバー", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}公演 — マイページ — 引数: count (int)
        static func showCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("mypage.show_count", defaultValue: "\(String(count))公演", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}曲 — マイページ — 引数: count (int)
        static func songCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("mypage.song_count", defaultValue: "\(String(count))曲", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Spotify アカウント — マイページ
        static var spotifyAccount: LocalizedStringResource {
            LocalizedStringResource("mypage.spotify.account", defaultValue: "Spotify アカウント", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 32 文字の英数字 — マイページ
        static var spotifyClientIdPrompt: LocalizedStringResource {
            LocalizedStringResource("mypage.spotify.client_id_prompt", defaultValue: "32 文字の英数字", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Spotify と連携 — マイページ
        static var spotifyConnect: LocalizedStringResource {
            LocalizedStringResource("mypage.spotify.connect", defaultValue: "Spotify と連携", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 自分の Spotify アプリの Client ID で使います — マイページ
        static var spotifyConnectNote: LocalizedStringResource {
            LocalizedStringResource("mypage.spotify.connect_note", defaultValue: "自分の Spotify アプリの Client ID で使います", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 連携中 — マイページ
        static var spotifyConnected: LocalizedStringResource {
            LocalizedStringResource("mypage.spotify.connected", defaultValue: "連携中", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Spotify でフル尺で鳴らし、書き出せます — マイページ
        static var spotifyConnectedNote: LocalizedStringResource {
            LocalizedStringResource("mypage.spotify.connected_note", defaultValue: "Spotify でフル尺で鳴らし、書き出せます", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Spotify のアプリを作る — Spotify の開発者画面で作るアプリ
        static var spotifyCreateApp: LocalizedStringResource {
            LocalizedStringResource("mypage.spotify.create_app", defaultValue: "Spotify のアプリを作る", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 連携を解除 — マイページ
        static var spotifyDisconnect: LocalizedStringResource {
            LocalizedStringResource("mypage.spotify.disconnect", defaultValue: "連携を解除", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 解除する — マイページ
        static var spotifyDisconnectConfirm: LocalizedStringResource {
            LocalizedStringResource("mypage.spotify.disconnect_confirm", defaultValue: "解除する", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Client ID も消して解除する — マイページ
        static var spotifyDisconnectForget: LocalizedStringResource {
            LocalizedStringResource("mypage.spotify.disconnect_forget", defaultValue: "Client ID も消して解除する", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Spotify 側の許可も外すときは、Spotify のアカウント設定の「アプリ」から外します。 — マイページ
        static var spotifyDisconnectNote: LocalizedStringResource {
            LocalizedStringResource("mypage.spotify.disconnect_note", defaultValue: "Spotify 側の許可も外すときは、Spotify のアカウント設定の「アプリ」から外します。", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Spotify との連携を解除しますか？ — マイページ
        static var spotifyDisconnectTitle: LocalizedStringResource {
            LocalizedStringResource("mypage.spotify.disconnect_title", defaultValue: "Spotify との連携を解除しますか？", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 自分のプレイリストを Spotify に書き出せます。 — マイページ
        static var spotifyFeatureExport: LocalizedStringResource {
            LocalizedStringResource("mypage.spotify.feature_export", defaultValue: "自分のプレイリストを Spotify に書き出せます。", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲の画面の「…」から、その曲を Spotify で開けます。 — マイページ
        static var spotifyFeatureOpen: LocalizedStringResource {
            LocalizedStringResource("mypage.spotify.feature_open", defaultValue: "曲の画面の「…」から、その曲を Spotify で開けます。", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲を Spotify でフル尺で鳴らし、歌詞を追いかけられます (Spotify Premium が要ります)。 — マイページ
        static var spotifyFeaturePlay: LocalizedStringResource {
            LocalizedStringResource("mypage.spotify.feature_play", defaultValue: "曲を Spotify でフル尺で鳴らし、歌詞を追いかけられます (Spotify Premium が要ります)。", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セトリの右上の音符から、公演のセトリを Spotify のプレイリストにできます。 — マイページ
        static var spotifyFeatureSetlist: LocalizedStringResource {
            LocalizedStringResource("mypage.spotify.feature_setlist", defaultValue: "セトリの右上の音符から、公演のセトリを Spotify のプレイリストにできます。", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// できること — マイページ
        static var spotifyFeatures: LocalizedStringResource {
            LocalizedStringResource("mypage.spotify.features", defaultValue: "できること", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// フル再生 — マイページ
        static var spotifyFullPlayback: LocalizedStringResource {
            LocalizedStringResource("mypage.spotify.full_playback", defaultValue: "フル再生", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Spotify で鳴らすときは、音は Spotify アプリから出ます。鳴らす前に一度 Spotify アプリを開いておいてください。 — マイページ
        static var spotifyFullPlaybackNote: LocalizedStringResource {
            LocalizedStringResource("mypage.spotify.full_playback_note", defaultValue: "Spotify で鳴らすときは、音は Spotify アプリから出ます。鳴らす前に一度 Spotify アプリを開いておいてください。", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// フル尺で鳴らす — Apple Music か Spotify を選ぶ行
        static var spotifyFullPlaybackService: LocalizedStringResource {
            LocalizedStringResource("mypage.spotify.full_playback_service", defaultValue: "フル尺で鳴らす", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 図つきの手順を見る — マイページ
        static var spotifyHowTo: LocalizedStringResource {
            LocalizedStringResource("mypage.spotify.how_to", defaultValue: "図つきの手順を見る", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Spotify の画面のどこを押すかを絵で案内します — マイページ
        static var spotifyHowToNote: LocalizedStringResource {
            LocalizedStringResource("mypage.spotify.how_to_note", defaultValue: "Spotify の画面のどこを押すかを絵で案内します", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アプリを作る画面を開く — マイページ
        static var spotifyOpenCreateApp: LocalizedStringResource {
            LocalizedStringResource("mypage.spotify.open_create_app", defaultValue: "アプリを作る画面を開く", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Spotify にログイン — マイページ
        static var spotifySignIn: LocalizedStringResource {
            LocalizedStringResource("mypage.spotify.sign_in", defaultValue: "Spotify にログイン", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// もう一度ログイン — マイページ
        static var spotifySignInAgain: LocalizedStringResource {
            LocalizedStringResource("mypage.spotify.sign_in_again", defaultValue: "もう一度ログイン", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲を鳴らす許可を足すためです。Client ID はそのまま使います。 — マイページ
        static var spotifySignInAgainNote: LocalizedStringResource {
            LocalizedStringResource("mypage.spotify.sign_in_again_note", defaultValue: "曲を鳴らす許可を足すためです。Client ID はそのまま使います。", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Spotify で鳴らすには、もう一度ログインが要ります — マイページ
        static var spotifySignInAgainTitle: LocalizedStringResource {
            LocalizedStringResource("mypage.spotify.sign_in_again_title", defaultValue: "Spotify で鳴らすには、もう一度ログインが要ります", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Spotify にログインできませんでした — マイページ
        static var spotifySignInFailed: LocalizedStringResource {
            LocalizedStringResource("mypage.spotify.sign_in_failed", defaultValue: "Spotify にログインできませんでした", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// うまくいかないとき — マイページ
        static var spotifyTrouble: LocalizedStringResource {
            LocalizedStringResource("mypage.spotify.trouble", defaultValue: "うまくいかないとき", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// イベント数 — マイページ
        static var statsEvents: LocalizedStringResource {
            LocalizedStringResource("mypage.stats.events", defaultValue: "イベント数", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドル数 — マイページ
        static var statsIdols: LocalizedStringResource {
            LocalizedStringResource("mypage.stats.idols", defaultValue: "アイドル数", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演数 — マイページ
        static var statsShows: LocalizedStringResource {
            LocalizedStringResource("mypage.stats.shows", defaultValue: "公演数", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 楽曲数 — マイページ
        static var statsSongs: LocalizedStringResource {
            LocalizedStringResource("mypage.stats.songs", defaultValue: "楽曲数", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// データ統計 — マイページ
        static var statsTitle: LocalizedStringResource {
            LocalizedStringResource("mypage.stats.title", defaultValue: "データ統計", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// やめる — 確認で何もせず閉じるボタン
        static var stop: LocalizedStringResource {
            LocalizedStringResource("mypage.stop", defaultValue: "やめる", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全データ同期 — マイページ
        static var syncFull: LocalizedStringResource {
            LocalizedStringResource("mypage.sync.full", defaultValue: "全データ同期", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 差分更新 — マイページ
        static var syncIncremental: LocalizedStringResource {
            LocalizedStringResource("mypage.sync.incremental", defaultValue: "差分更新", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// データ同期 — マイページ
        static var syncTitle: LocalizedStringResource {
            LocalizedStringResource("mypage.sync.title", defaultValue: "データ同期", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 大 — 文字サイズの段
        static var textSizeL: LocalizedStringResource {
            LocalizedStringResource("mypage.text_size.l", defaultValue: "大", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 中 — 文字サイズの段
        static var textSizeM: LocalizedStringResource {
            LocalizedStringResource("mypage.text_size.m", defaultValue: "中", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プレビュー — 選んだ文字サイズの見え方
        static var textSizePreview: LocalizedStringResource {
            LocalizedStringResource("mypage.text_size.preview", defaultValue: "プレビュー", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 小 — 文字サイズの段
        static var textSizeS: LocalizedStringResource {
            LocalizedStringResource("mypage.text_size.s", defaultValue: "小", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ストレイライト ・ 全員 — 文字サイズの見本。ストレイライトはユニット名なのでそのまま
        static var textSizeSample: LocalizedStringResource {
            LocalizedStringResource("mypage.text_size.sample", defaultValue: "ストレイライト ・ 全員", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 文字サイズ — マイページ
        static var textSizeTitle: LocalizedStringResource {
            LocalizedStringResource("mypage.text_size.title", defaultValue: "文字サイズ", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 特大 — 文字サイズの段
        static var textSizeXl: LocalizedStringResource {
            LocalizedStringResource("mypage.text_size.xl", defaultValue: "特大", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 極小 — 文字サイズの段
        static var textSizeXs: LocalizedStringResource {
            LocalizedStringResource("mypage.text_size.xs", defaultValue: "極小", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドル詳細で担当(推し)に設定すると、ここで色を選べます。 — マイページ
        static var themeNoOshi: LocalizedStringResource {
            LocalizedStringResource("mypage.theme.no_oshi", defaultValue: "アイドル詳細で担当(推し)に設定すると、ここで色を選べます。", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ONにすると、選んだ担当のイメージカラーがアプリ全体のアクセントカラーになります。 — マイページ
        static var themeNote: LocalizedStringResource {
            LocalizedStringResource("mypage.theme.note", defaultValue: "ONにすると、選んだ担当のイメージカラーがアプリ全体のアクセントカラーになります。", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// テーマにする担当 — マイページ
        static var themePick: LocalizedStringResource {
            LocalizedStringResource("mypage.theme.pick", defaultValue: "テーマにする担当", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// テーマ — マイページ
        static var themeTitle: LocalizedStringResource {
            LocalizedStringResource("mypage.theme.title", defaultValue: "テーマ", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当の色をテーマに使う — マイページ
        static var themeUseOshi: LocalizedStringResource {
            LocalizedStringResource("mypage.theme.use_oshi", defaultValue: "担当の色をテーマに使う", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 操作が多すぎます。しばらく待ってからお試しください。 — マイページ
        static var tooManyRequests: LocalizedStringResource {
            LocalizedStringResource("mypage.too_many_requests", defaultValue: "操作が多すぎます。しばらく待ってからお試しください。", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 件 — 前に数が付く
        static var unitItems: LocalizedStringResource {
            LocalizedStringResource("mypage.unit.items", defaultValue: "件", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 人 — 前に数が付く
        static var unitPeople: LocalizedStringResource {
            LocalizedStringResource("mypage.unit.people", defaultValue: "人", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演 — 公演の数の単位。前に数が付く
        static var unitShows: LocalizedStringResource {
            LocalizedStringResource("mypage.unit.shows", defaultValue: "公演", table: "Mypage", locale: L10n.locale, bundle: L10n.bundle)
        }
    }
}
