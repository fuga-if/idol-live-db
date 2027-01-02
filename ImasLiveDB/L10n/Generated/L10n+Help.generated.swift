// 生成物: i18n/catalog/help.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/help.json の文言 (表 Help)
    enum Help {
        /// アプリ情報 — 見出し
        static var aboutAppInfo: LocalizedStringResource {
            LocalizedStringResource("help.about.app_info", defaultValue: "アプリ情報", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// MPMessagePack (Spotify iOS SDK に同梱) — ライブラリの名前
        static var aboutBundledLibrary: LocalizedStringResource {
            LocalizedStringResource("help.about.bundled_library", defaultValue: "MPMessagePack (Spotify iOS SDK に同梱)", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {font} (P名刺の書体) — 書体の名前 — 引数: font (string)
        static func aboutCardFont(font: String) -> LocalizedStringResource {
            LocalizedStringResource("help.about.card_font", defaultValue: "\(font) (P名刺の書体)", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// データ提供 — 見出し
        static var aboutData: LocalizedStringResource {
            LocalizedStringResource("help.about.data", defaultValue: "データ提供", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 各情報源のデータはそのままの複製ではなく、独自の集計・整形を加えて利用しています。 — 使い方の説明
        static var aboutDataFooter: LocalizedStringResource {
            LocalizedStringResource("help.about.data_footer", defaultValue: "各情報源のデータはそのままの複製ではなく、独自の集計・整形を加えて利用しています。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 開発者 — 見出し・行
        static var aboutDeveloper: LocalizedStringResource {
            LocalizedStringResource("help.about.developer", defaultValue: "開発者", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 開発をサポートする — リンク (Ko-fi)
        static var aboutDonate: LocalizedStringResource {
            LocalizedStringResource("help.about.donate", defaultValue: "開発をサポートする", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// サーバー代などに使います。寄付は任意です。 — 使い方の説明
        static var aboutDonateFooter: LocalizedStringResource {
            LocalizedStringResource("help.about.donate_footer", defaultValue: "サーバー代などに使います。寄付は任意です。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当・お気に入り・メモは iCloud に自動バックアップされ、再インストールや機種変更でも復元されます (同じ Apple ID でのサインインが必要)。\n\n本アプリはアイドルマスターシリーズの非公式ファンメイドアプリです。バンダイナムコエンターテインメント等の権利者とは一切関係ありません。 — アプリ情報の説明 (バックアップと、非公式であることの断り)
        static var aboutFooter: LocalizedStringResource {
            LocalizedStringResource("help.about.footer", defaultValue: "担当・お気に入り・メモは iCloud に自動バックアップされ、再インストールや機種変更でも復元されます (同じ Apple ID でのサインインが必要)。\n\n本アプリはアイドルマスターシリーズの非公式ファンメイドアプリです。バンダイナムコエンターテインメント等の権利者とは一切関係ありません。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// GitHub プロフィール — リンク
        static var aboutGithub: LocalizedStringResource {
            LocalizedStringResource("help.about.github", defaultValue: "GitHub プロフィール", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライセンス情報 — 見出し
        static var aboutLicense: LocalizedStringResource {
            LocalizedStringResource("help.about.license", defaultValue: "ライセンス情報", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プライバシーポリシー — リンク
        static var aboutPrivacy: LocalizedStringResource {
            LocalizedStringResource("help.about.privacy", defaultValue: "プライバシーポリシー", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アプリを評価する — リンク (App Store)
        static var aboutRate: LocalizedStringResource {
            LocalizedStringResource("help.about.rate", defaultValue: "アプリを評価する", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {font} (お題の結果の画像の書体) — 書体の名前 — 引数: font (string)
        static func aboutShareFont(font: String) -> LocalizedStringResource {
            LocalizedStringResource("help.about.share_font", defaultValue: "\(font) (お題の結果の画像の書体)", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドルのイメージカラー — 情報源の説明
        static var aboutSourceColor: LocalizedStringResource {
            LocalizedStringResource("help.about.source_color", defaultValue: "アイドルのイメージカラー", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドルのプロフィール (CV・カラー等) — 情報源の説明
        static var aboutSourceProfile: LocalizedStringResource {
            LocalizedStringResource("help.about.source_profile", defaultValue: "アイドルのプロフィール (CV・カラー等)", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 楽曲・ライブセトリのデータ参照元 — 情報源の説明
        static var aboutSourceSetlist: LocalizedStringResource {
            LocalizedStringResource("help.about.source_setlist", defaultValue: "楽曲・ライブセトリのデータ参照元", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 楽曲・ライブ等のデータ参照元 — 情報源の説明
        static var aboutSourceSongLive: LocalizedStringResource {
            LocalizedStringResource("help.about.source_song_live", defaultValue: "楽曲・ライブ等のデータ参照元", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 利用規約 — リンク
        static var aboutTerms: LocalizedStringResource {
            LocalizedStringResource("help.about.terms", defaultValue: "利用規約", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アプリについて — 画面の題
        static var aboutTitle: LocalizedStringResource {
            LocalizedStringResource("help.about.title", defaultValue: "アプリについて", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 非公式ファンメイドアプリ — アプリの名前の下
        static var aboutUnofficial: LocalizedStringResource {
            LocalizedStringResource("help.about.unofficial", defaultValue: "非公式ファンメイドアプリ", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// マイページ → アカウントを削除 で、サーバー上の編集履歴とユーザー情報をすべて削除します。 — 使い方の説明
        static var accountDeleteDetail: LocalizedStringResource {
            LocalizedStringResource("help.account.delete.detail", defaultValue: "マイページ → アカウントを削除 で、サーバー上の編集履歴とユーザー情報をすべて削除します。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アカウント削除も可能 — できることの題
        static var accountDeleteLabel: LocalizedStringResource {
            LocalizedStringResource("help.account.delete.label", defaultValue: "アカウント削除も可能", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 閲覧機能には不要。データを編集したい時だけログインしてください。 — 使い方の説明
        static var accountSignInDetail: LocalizedStringResource {
            LocalizedStringResource("help.account.sign_in.detail", defaultValue: "閲覧機能には不要。データを編集したい時だけログインしてください。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Sign in with Apple は編集用 — できることの題
        static var accountSignInLabel: LocalizedStringResource {
            LocalizedStringResource("help.account.sign_in.label", defaultValue: "Sign in with Apple は編集用", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// CloudKit で常に最新のデータ、 Sign in with Apple で編集に参加。 — 分類の説明
        static var accountSummary: LocalizedStringResource {
            LocalizedStringResource("help.account.summary", defaultValue: "CloudKit で常に最新のデータ、 Sign in with Apple で編集に参加。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 新しいライブやセトリは CloudKit から差分配信されます。アプリ更新を待たずに最新化されます。 — 使い方の説明
        static var accountSyncDetail: LocalizedStringResource {
            LocalizedStringResource("help.account.sync.detail", defaultValue: "新しいライブやセトリは CloudKit から差分配信されます。アプリ更新を待たずに最新化されます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// マスタデータは CloudKit で自動同期 — できることの題
        static var accountSyncLabel: LocalizedStringResource {
            LocalizedStringResource("help.account.sync.label", defaultValue: "マスタデータは CloudKit で自動同期", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 同期とアカウント — 分類の題
        static var accountTitle: LocalizedStringResource {
            LocalizedStringResource("help.account.title", defaultValue: "同期とアカウント", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// それぞれ別色で表示。タップで詳細にジャンプ。 — 使い方の説明
        static var calendarColorDetail: LocalizedStringResource {
            LocalizedStringResource("help.calendar.color.detail", defaultValue: "それぞれ別色で表示。タップで詳細にジャンプ。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブ・リリース・誕生日を色分け — できることの題
        static var calendarColorLabel: LocalizedStringResource {
            LocalizedStringResource("help.calendar.color.label", defaultValue: "ライブ・リリース・誕生日を色分け", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 月単位で全アイマスイベントを俯瞰。 — 使い方の説明
        static var calendarOpenDetail: LocalizedStringResource {
            LocalizedStringResource("help.calendar.open.detail", defaultValue: "月単位で全アイマスイベントを俯瞰。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プロデュースタブ → カレンダー — できることの題
        static var calendarOpenLabel: LocalizedStringResource {
            LocalizedStringResource("help.calendar.open.label", defaultValue: "プロデュースタブ → カレンダー", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブ・CD リリース・アイドル誕生日を月別に表示。 — 分類の説明
        static var calendarSummary: LocalizedStringResource {
            LocalizedStringResource("help.calendar.summary", defaultValue: "ライブ・CD リリース・アイドル誕生日を月別に表示。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 編集した数と「良かった」をもらった数で貢献度が積み上がり、マイページに称号バッジとして表示されます。 — 使い方の説明
        static var editContributionDetail: LocalizedStringResource {
            LocalizedStringResource("help.edit.contribution.detail", defaultValue: "編集した数と「良かった」をもらった数で貢献度が積み上がり、マイページに称号バッジとして表示されます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 貢献が積み上がる — できることの題
        static var editContributionLabel: LocalizedStringResource {
            LocalizedStringResource("help.edit.contribution.label", defaultValue: "貢献が積み上がる", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 承認待ちはありません。ログインユーザーがセトリ・新曲・新イベント・参考動画などを直接追加・修正でき、CloudKit 経由ですぐ全員の端末に届きます。Wikipedia のような共同編集スタイルです。 — 使い方の説明
        static var editDirectDetail: LocalizedStringResource {
            LocalizedStringResource("help.edit.direct.detail", defaultValue: "承認待ちはありません。ログインユーザーがセトリ・新曲・新イベント・参考動画などを直接追加・修正でき、CloudKit 経由ですぐ全員の端末に届きます。Wikipedia のような共同編集スタイルです。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 直接編集して、すぐ反映 — できることの題
        static var editDirectLabel: LocalizedStringResource {
            LocalizedStringResource("help.edit.direct.label", defaultValue: "直接編集して、すぐ反映", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 誰がいつ何を変えたかが変更前後つきで記録されます。各データの編集履歴や、プロデュースタブの「最近の編集」フィードからたどれます。 — 使い方の説明
        static var editHistoryDetail: LocalizedStringResource {
            LocalizedStringResource("help.edit.history.detail", defaultValue: "誰がいつ何を変えたかが変更前後つきで記録されます。各データの編集履歴や、プロデュースタブの「最近の編集」フィードからたどれます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// すべての編集に履歴が残る — できることの題
        static var editHistoryLabel: LocalizedStringResource {
            LocalizedStringResource("help.edit.history.label", defaultValue: "すべての編集に履歴が残る", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 自分の編集はいつでも取り消せます。誤りや荒らしはワンタップで元に戻され、悪質な場合はアカウントが利用停止になります。安心して編集してください。 — 使い方の説明
        static var editRevertDetail: LocalizedStringResource {
            LocalizedStringResource("help.edit.revert.detail", defaultValue: "自分の編集はいつでも取り消せます。誤りや荒らしはワンタップで元に戻され、悪質な場合はアカウントが利用停止になります。安心して編集してください。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 間違いはすぐ戻せる — できることの題
        static var editRevertLabel: LocalizedStringResource {
            LocalizedStringResource("help.edit.revert.label", defaultValue: "間違いはすぐ戻せる", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 閲覧はログイン不要。編集に参加したい時だけマイページからログインしてください。各画面の「+」や鉛筆アイコンから編集できます。 — 使い方の説明
        static var editSignInDetail: LocalizedStringResource {
            LocalizedStringResource("help.edit.sign_in.detail", defaultValue: "閲覧はログイン不要。編集に参加したい時だけマイページからログインしてください。各画面の「+」や鉛筆アイコンから編集できます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 編集には Sign in with Apple — できることの題
        static var editSignInLabel: LocalizedStringResource {
            LocalizedStringResource("help.edit.sign_in.label", defaultValue: "編集には Sign in with Apple", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ログインすればセトリ・楽曲・ライブ情報を直接編集でき、その場で全員に反映されます。 — 分類の説明
        static var editSummary: LocalizedStringResource {
            LocalizedStringResource("help.edit.summary", defaultValue: "ログインすればセトリ・楽曲・ライブ情報を直接編集でき、その場で全員に反映されます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 他の人の編集に「良かった」を付けられます。人気・感謝の指標で、付けた数・もらった数がマイページに表示されます。 — 使い方の説明
        static var editThanksDetail: LocalizedStringResource {
            LocalizedStringResource("help.edit.thanks.detail", defaultValue: "他の人の編集に「良かった」を付けられます。人気・感謝の指標で、付けた数・もらった数がマイページに表示されます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「良かった」で感謝を伝える — できることの題
        static var editThanksLabel: LocalizedStringResource {
            LocalizedStringResource("help.edit.thanks.label", defaultValue: "「良かった」で感謝を伝える", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// みんなで編集 — 分類の題
        static var editTitle: LocalizedStringResource {
            LocalizedStringResource("help.edit.title", defaultValue: "みんなで編集", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Apple Music サブスク加入者はカタログのフル再生、未加入でも 30 秒プレビューで遊べます。 — 使い方の説明
        static var gameIntroDetail: LocalizedStringResource {
            LocalizedStringResource("help.game.intro.detail", defaultValue: "Apple Music サブスク加入者はカタログのフル再生、未加入でも 30 秒プレビューで遊べます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// イントロドンは未加入でもプレビューで遊べる — できることの題
        static var gameIntroLabel: LocalizedStringResource {
            LocalizedStringResource("help.game.intro.label", defaultValue: "イントロドンは未加入でもプレビューで遊べる", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドル当て・ソロ曲クイズ・歌詞クイズ・セトリ当て・イントロドン・メンバーカラー合わせがあります。 — クイズの名前は games の題と同じ
        static var gameKindsDetail: LocalizedStringResource {
            LocalizedStringResource("help.game.kinds.detail", defaultValue: "アイドル当て・ソロ曲クイズ・歌詞クイズ・セトリ当て・イントロドン・メンバーカラー合わせがあります。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 6 種類のクイズ — できることの題
        static var gameKindsLabel: LocalizedStringResource {
            LocalizedStringResource("help.game.kinds.label", defaultValue: "6 種類のクイズ", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 出題するブランドや難易度を選べます。イントロドンは再生秒数で難易度を調整できます。 — 使い方の説明
        static var gameLevelDetail: LocalizedStringResource {
            LocalizedStringResource("help.game.level.detail", defaultValue: "出題するブランドや難易度を選べます。イントロドンは再生秒数で難易度を調整できます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ブランド・難易度を選択 — できることの題
        static var gameLevelLabel: LocalizedStringResource {
            LocalizedStringResource("help.game.level.label", defaultValue: "ブランド・難易度を選択", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞の一節から曲名を当てる「曲名当て」と、次に来る行を選ぶ「続きはどれ」の 2 通りで遊べます。 — 使い方の説明
        static var gameLyricsDetail: LocalizedStringResource {
            LocalizedStringResource("help.game.lyrics.detail", defaultValue: "歌詞の一節から曲名を当てる「曲名当て」と、次に来る行を選ぶ「続きはどれ」の 2 通りで遊べます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞クイズ — できることの題
        static var gameLyricsLabel: LocalizedStringResource {
            LocalizedStringResource("help.game.lyrics.label", defaultValue: "歌詞クイズ", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 遊ぶほどポイントが貯まります。途中でやめても「つづきから」で再開できます。結果は画像にしてシェアできます。 — 使い方の説明
        static var gamePointsDetail: LocalizedStringResource {
            LocalizedStringResource("help.game.points.detail", defaultValue: "遊ぶほどポイントが貯まります。途中でやめても「つづきから」で再開できます。結果は画像にしてシェアできます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 累計ポイントと「つづきから」 — できることの題
        static var gamePointsLabel: LocalizedStringResource {
            LocalizedStringResource("help.game.points.label", defaultValue: "累計ポイントと「つづきから」", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 実際の公演のセトリの空欄に入る曲を 4 択で当てます。 — 使い方の説明
        static var gameSetlistDetail: LocalizedStringResource {
            LocalizedStringResource("help.game.setlist.detail", defaultValue: "実際の公演のセトリの空欄に入る曲を 4 択で当てます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セトリ当て — できることの題
        static var gameSetlistLabel: LocalizedStringResource {
            LocalizedStringResource("help.game.setlist.label", defaultValue: "セトリ当て", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プロデュースタブの「クイズ・ゲーム」で 6 種類のクイズが遊べます。 — 分類の説明
        static var gameSummary: LocalizedStringResource {
            LocalizedStringResource("help.game.summary", defaultValue: "プロデュースタブの「クイズ・ゲーム」で 6 種類のクイズが遊べます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// イントロドンでは、マイクで曲名を読み上げると自動で回答できます。 — 使い方の説明
        static var gameVoiceDetail: LocalizedStringResource {
            LocalizedStringResource("help.game.voice.detail", defaultValue: "イントロドンでは、マイクで曲名を読み上げると自動で回答できます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 音声入力で回答可能 — できることの題
        static var gameVoiceLabel: LocalizedStringResource {
            LocalizedStringResource("help.game.voice.label", defaultValue: "音声入力で回答可能", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ロコ ↔ 伴田路子 のような別名表記も内部で同一アイドルとして紐づいています。 — アイドル名は原表記のまま
        static var idolAliasDetail: LocalizedStringResource {
            LocalizedStringResource("help.idol.alias.detail", defaultValue: "ロコ ↔ 伴田路子 のような別名表記も内部で同一アイドルとして紐づいています。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 別名 (aliases) も検索対象 — できることの題
        static var idolAliasLabel: LocalizedStringResource {
            LocalizedStringResource("help.idol.alias.label", defaultValue: "別名 (aliases) も検索対象", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// キュート/クール/パッション (CG)、 Fairy/Angel/Princess (ML)、 1年/3年 (学マス) などブランドごとの属性で絞れます。 — 使い方の説明
        static var idolAttributeDetail: LocalizedStringResource {
            LocalizedStringResource("help.idol.attribute.detail", defaultValue: "キュート/クール/パッション (CG)、 Fairy/Angel/Princess (ML)、 1年/3年 (学マス) などブランドごとの属性で絞れます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 属性で絞り込み — できることの題
        static var idolAttributeLabel: LocalizedStringResource {
            LocalizedStringResource("help.idol.attribute.label", defaultValue: "属性で絞り込み", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 上部の切り替えボタンで、密な一覧 (リスト) と画像中心のグリッドを切り替えられます。 — 使い方の説明
        static var idolLayoutDetail: LocalizedStringResource {
            LocalizedStringResource("help.idol.layout.detail", defaultValue: "上部の切り替えボタンで、密な一覧 (リスト) と画像中心のグリッドを切り替えられます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// リスト / グリッド 切り替え — できることの題
        static var idolLayoutLabel: LocalizedStringResource {
            LocalizedStringResource("help.idol.layout.label", defaultValue: "リスト / グリッド 切り替え", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 絞り込みパネルから「CV名で表示」に切り替えると、 声優名で一覧化されます。 — 使い方の説明
        static var idolNameDetail: LocalizedStringResource {
            LocalizedStringResource("help.idol.name.detail", defaultValue: "絞り込みパネルから「CV名で表示」に切り替えると、 声優名で一覧化されます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドル名 ↔ CV 名 で表示切替 — できることの題
        static var idolNameLabel: LocalizedStringResource {
            LocalizedStringResource("help.idol.name.label", defaultValue: "アイドル名 ↔ CV 名 で表示切替", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドルをタップすると、担当曲・出演ライブ・誕生日・カラーが見られます。担当曲はソロ・ユニット・全体曲・カバーの小タブで切り替えられます。 — 使い方の説明
        static var idolShowDetail: LocalizedStringResource {
            LocalizedStringResource("help.idol.show.detail", defaultValue: "アイドルをタップすると、担当曲・出演ライブ・誕生日・カラーが見られます。担当曲はソロ・ユニット・全体曲・カバーの小タブで切り替えられます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドル詳細で担当曲・出演ライブを確認 — できることの題
        static var idolShowLabel: LocalizedStringResource {
            LocalizedStringResource("help.idol.show.label", defaultValue: "アイドル詳細で担当曲・出演ライブを確認", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全ブランドのアイドルを名前・CV名・属性で横断検索できます。 — 分類の説明
        static var idolSummary: LocalizedStringResource {
            LocalizedStringResource("help.idol.summary", defaultValue: "全ブランドのアイドルを名前・CV名・属性で横断検索できます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドル・CVを探す — 分類の題
        static var idolTitle: LocalizedStringResource {
            LocalizedStringResource("help.idol.title", defaultValue: "アイドル・CVを探す", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 型紙には別名表記も含まれているので、 ロコ でも 伴田路子 でも好きな表記の URL を書けます。 — アイドル名は原表記のまま
        static var imageAliasDetail: LocalizedStringResource {
            LocalizedStringResource("help.image.alias.detail", defaultValue: "型紙には別名表記も含まれているので、 ロコ でも 伴田路子 でも好きな表記の URL を書けます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// JSON で {{アイドル名: 画像URL}} の形式を渡せば、まとめてダウンロード+保存できます。キャラクター画像とライブのバナーの URL は、はじめから欄に入っています。 — 使い方の説明
        static var imageOpenDetail: LocalizedStringResource {
            LocalizedStringResource("help.image.open.detail", defaultValue: "JSON で {アイドル名: 画像URL} の形式を渡せば、まとめてダウンロード+保存できます。キャラクター画像とライブのバナーの URL は、はじめから欄に入っています。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// マイページ → 画像インポート — できることの題
        static var imageOpenLabel: LocalizedStringResource {
            LocalizedStringResource("help.image.open.label", defaultValue: "マイページ → 画像インポート", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 失敗したり差し替えたい時は「カスタム画像を全削除」でリセットできます。 — 使い方の説明
        static var imageResetDetail: LocalizedStringResource {
            LocalizedStringResource("help.image.reset.detail", defaultValue: "失敗したり差し替えたい時は「カスタム画像を全削除」でリセットできます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全画像リセット可能 — できることの題
        static var imageResetLabel: LocalizedStringResource {
            LocalizedStringResource("help.image.reset.label", defaultValue: "全画像リセット可能", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドル・ブランドのアイコン画像を一括取り込み。 — 分類の説明
        static var imageSummary: LocalizedStringResource {
            LocalizedStringResource("help.image.summary", defaultValue: "アイドル・ブランドのアイコン画像を一括取り込み。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アプリ内から型紙 (全アイドル/全ブランド名がキーになった JSON) を書き出せます。それに画像URLを書き足すだけ。 — 使い方の説明
        static var imageTemplateDetail: LocalizedStringResource {
            LocalizedStringResource("help.image.template.detail", defaultValue: "アプリ内から型紙 (全アイドル/全ブランド名がキーになった JSON) を書き出せます。それに画像URLを書き足すだけ。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 型紙 JSON をダウンロード — できることの題
        static var imageTemplateLabel: LocalizedStringResource {
            LocalizedStringResource("help.image.template.label", defaultValue: "型紙 JSON をダウンロード", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像インポート — 分類の題
        static var imageTitle: LocalizedStringResource {
            LocalizedStringResource("help.image.title", defaultValue: "画像インポート", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 支出を公演に紐づけると、「この遠征でいくら使ったか」と 1 公演あたりの額が分かります。課金や通販は紐づけずに同じ帳簿へ入れられます。 — 使い方の説明
        static var ledgerLinkDetail: LocalizedStringResource {
            LocalizedStringResource("help.ledger.link.detail", defaultValue: "支出を公演に紐づけると、「この遠征でいくら使ったか」と 1 公演あたりの額が分かります。課金や通販は紐づけずに同じ帳簿へ入れられます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演に紐づける — できることの題
        static var ledgerLinkLabel: LocalizedStringResource {
            LocalizedStringResource("help.ledger.link.label", defaultValue: "公演に紐づける", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 収支は端末の中に保存します。引き継ぎコードを発行したときと、ChatGPTに収支を聞いたときだけ、端末の外に送ります。 — 使い方の説明
        static var ledgerLocalDetail: LocalizedStringResource {
            LocalizedStringResource("help.ledger.local.detail", defaultValue: "収支は端末の中に保存します。引き継ぎコードを発行したときと、ChatGPTに収支を聞いたときだけ、端末の外に送ります。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 端末の中に保存 — できることの題
        static var ledgerLocalLabel: LocalizedStringResource {
            LocalizedStringResource("help.ledger.local.label", defaultValue: "端末の中に保存", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 日付と金額と費目 (チケット・交通・宿・グッズ・課金 など) で記録します。月別・年別の合計と費目ごとの内訳が出ます。 — 使い方の説明
        static var ledgerOpenDetail: LocalizedStringResource {
            LocalizedStringResource("help.ledger.open.detail", defaultValue: "日付と金額と費目 (チケット・交通・宿・グッズ・課金 など) で記録します。月別・年別の合計と費目ごとの内訳が出ます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プロデュースタブの「収支」から — できることの題
        static var ledgerOpenLabel: LocalizedStringResource {
            LocalizedStringResource("help.ledger.open.label", defaultValue: "プロデュースタブの「収支」から", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// チケット代・交通費・グッズ代など、アイマスに使ったお金を記録できます。 — 分類の説明
        static var ledgerSummary: LocalizedStringResource {
            LocalizedStringResource("help.ledger.summary", defaultValue: "チケット代・交通費・グッズ代など、アイマスに使ったお金を記録できます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参加を付けたとき、チケット価格が分かっている公演ならその額で記録するかを確認します。過去の参加から、まだ記録していないチケット代をまとめて取り込むこともできます。 — 使い方の説明
        static var ledgerTicketDetail: LocalizedStringResource {
            LocalizedStringResource("help.ledger.ticket.detail", defaultValue: "参加を付けたとき、チケット価格が分かっている公演ならその額で記録するかを確認します。過去の参加から、まだ記録していないチケット代をまとめて取り込むこともできます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// チケット代を自動で聞く — できることの題
        static var ledgerTicketLabel: LocalizedStringResource {
            LocalizedStringResource("help.ledger.ticket.label", defaultValue: "チケット代を自動で聞く", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 収支（家計簿） — 分類の題。収支も家計簿も 가계부
        static var ledgerTitle: LocalizedStringResource {
            LocalizedStringResource("help.ledger.title", defaultValue: "収支（家計簿）", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演の行を左にスワイプすると、その場で参加 (現地 / 配信 / LV) を登録できます。現地で見て配信のアーカイブも買った公演のように、形態は複数付けられます (チケット代も形態ごとに記録できます)。詳細画面からも付けられ、マイページの参加カウントに加算されます。 — 使い方の説明
        static var liveAttendDetail: LocalizedStringResource {
            LocalizedStringResource("help.live.attend.detail", defaultValue: "公演の行を左にスワイプすると、その場で参加 (現地 / 配信 / LV) を登録できます。現地で見て配信のアーカイブも買った公演のように、形態は複数付けられます (チケット代も形態ごとに記録できます)。詳細画面からも付けられ、マイページの参加カウントに加算されます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参加したライブを記録 — できることの題
        static var liveAttendLabel: LocalizedStringResource {
            LocalizedStringResource("help.live.attend.label", defaultValue: "参加したライブを記録", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 右上の絞り込みボタンから、765AS / シンデレラ / ミリオン / SideM / シャニ / 学マス / ヴイアラ など特定ブランドだけに絞れます。 — 使い方の説明
        static var liveBrandDetail: LocalizedStringResource {
            LocalizedStringResource("help.live.brand.detail", defaultValue: "右上の絞り込みボタンから、765AS / シンデレラ / ミリオン / SideM / シャニ / 学マス / ヴイアラ など特定ブランドだけに絞れます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ブランドでフィルタ — できることの題
        static var liveBrandLabel: LocalizedStringResource {
            LocalizedStringResource("help.live.brand.label", defaultValue: "ブランドでフィルタ", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// イベント詳細の「情報」タブに、そのイベントで着た衣装がまとまっています。衣装を開くと、ほかのイベントも含めてその衣装を着た公演と曲をたどれます。 — 使い方の説明
        static var liveCostumeDetail: LocalizedStringResource {
            LocalizedStringResource("help.live.costume.detail", defaultValue: "イベント詳細の「情報」タブに、そのイベントで着た衣装がまとまっています。衣装を開くと、ほかのイベントも含めてその衣装を着た公演と曲をたどれます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 衣装と着用公演 — できることの題
        static var liveCostumeLabel: LocalizedStringResource {
            LocalizedStringResource("help.live.costume.label", defaultValue: "衣装と着用公演", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 周年ライブ・オーケストラ・他社イベント・リリースイベント・バースデーライブなどの種別が付いています。絞り込みで種別ごとに外すこともできます。 — 使い方の説明
        static var liveKindDetail: LocalizedStringResource {
            LocalizedStringResource("help.live.kind.detail", defaultValue: "周年ライブ・オーケストラ・他社イベント・リリースイベント・バースデーライブなどの種別が付いています。絞り込みで種別ごとに外すこともできます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブの種別で見分ける — できることの題
        static var liveKindLabel: LocalizedStringResource {
            LocalizedStringResource("help.live.kind.label", defaultValue: "ライブの種別で見分ける", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 開催前の公演では、みんなの予想に加えて、過去のセトリから推定した「機械予測」が出ます。気になる曲はそのまま自分の予想に入れられます。 — 使い方の説明
        static var livePredictionDetail: LocalizedStringResource {
            LocalizedStringResource("help.live.prediction.detail", defaultValue: "開催前の公演では、みんなの予想に加えて、過去のセトリから推定した「機械予測」が出ます。気になる曲はそのまま自分の予想に入れられます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 開催前のセトリ予想 — できることの題
        static var livePredictionLabel: LocalizedStringResource {
            LocalizedStringResource("help.live.prediction.label", defaultValue: "開催前のセトリ予想", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブをタップすると、公演日ごとのセトリ、出演アイドル、参考動画、チケット情報まで確認できます。 — 使い方の説明
        static var liveShowDetail: LocalizedStringResource {
            LocalizedStringResource("help.live.show.detail", defaultValue: "ライブをタップすると、公演日ごとのセトリ、出演アイドル、参考動画、チケット情報まで確認できます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 詳細でセトリ・出演者・チケット情報を確認 — できることの題
        static var liveShowLabel: LocalizedStringResource {
            LocalizedStringResource("help.live.show.label", defaultValue: "詳細でセトリ・出演者・チケット情報を確認", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全ブランドのライブ・公演・セットリストを年別に閲覧できます。 — 分類の説明
        static var liveSummary: LocalizedStringResource {
            LocalizedStringResource("help.live.summary", defaultValue: "全ブランドのライブ・公演・セットリストを年別に閲覧できます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブを探す — 分類の題
        static var liveTitle: LocalizedStringResource {
            LocalizedStringResource("help.live.title", defaultValue: "ライブを探す", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演を年ごとに分け、新しい順に並べています。 — 使い方の説明
        static var liveYearsDetail: LocalizedStringResource {
            LocalizedStringResource("help.live.years.detail", defaultValue: "公演を年ごとに分け、新しい順に並べています。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 年別リストで時系列に追える — できることの題
        static var liveYearsLabel: LocalizedStringResource {
            LocalizedStringResource("help.live.years.label", defaultValue: "年別リストで時系列に追える", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞の行ごとにコールや手拍子を書き込めます。ライブ前の予習にどうぞ。ログインすれば誰でも書けます。 — 使い方の説明
        static var lyricsCallDetail: LocalizedStringResource {
            LocalizedStringResource("help.lyrics.call.detail", defaultValue: "歌詞の行ごとにコールや手拍子を書き込めます。ライブ前の予習にどうぞ。ログインすれば誰でも書けます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プロデュースタブの「コールガイド」で、コールが入っている曲・最近書かれた曲・まだ書かれていない曲を 1 画面で見られます。楽曲一覧も「コールガイドがある曲のみ」で絞れます。 — 使い方の説明
        static var lyricsDashboardDetail: LocalizedStringResource {
            LocalizedStringResource("help.lyrics.dashboard.detail", defaultValue: "プロデュースタブの「コールガイド」で、コールが入っている曲・最近書かれた曲・まだ書かれていない曲を 1 画面で見られます。楽曲一覧も「コールガイドがある曲のみ」で絞れます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コールガイドのまとめ — できることの題
        static var lyricsDashboardLabel: LocalizedStringResource {
            LocalizedStringResource("help.lyrics.dashboard.label", defaultValue: "コールガイドのまとめ", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 掲載している曲は、曲詳細の歌詞タブで読めます。 — 使い方の説明
        static var lyricsReadDetail: LocalizedStringResource {
            LocalizedStringResource("help.lyrics.read.detail", defaultValue: "掲載している曲は、曲詳細の歌詞タブで読めます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲詳細で歌詞を読む — できることの題
        static var lyricsReadLabel: LocalizedStringResource {
            LocalizedStringResource("help.lyrics.read.label", defaultValue: "曲詳細で歌詞を読む", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 楽曲タブの検索で「歌詞で探す」を選ぶと、歌詞の中の言葉から曲を探せます。 — 使い方の説明
        static var lyricsSearchDetail: LocalizedStringResource {
            LocalizedStringResource("help.lyrics.search.detail", defaultValue: "楽曲タブの検索で「歌詞で探す」を選ぶと、歌詞の中の言葉から曲を探せます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞で曲を探す — できることの題
        static var lyricsSearchLabel: LocalizedStringResource {
            LocalizedStringResource("help.lyrics.search.label", defaultValue: "歌詞で曲を探す", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// JASRAC・NexTone の許諾を受けて歌詞を掲載しています。コールは歌詞の行に書き込めます。 — 分類の説明
        static var lyricsSummary: LocalizedStringResource {
            LocalizedStringResource("help.lyrics.summary", defaultValue: "JASRAC・NexTone の許諾を受けて歌詞を掲載しています。コールは歌詞の行に書き込めます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞とコールガイド — 分類の題
        static var lyricsTitle: LocalizedStringResource {
            LocalizedStringResource("help.lyrics.title", defaultValue: "歌詞とコールガイド", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブ詳細から「参加した」を付けると、マイページに参加履歴が積み上がります。 — 使い方の説明
        static var markAttendedDetail: LocalizedStringResource {
            LocalizedStringResource("help.mark.attended.detail", defaultValue: "ライブ詳細から「参加した」を付けると、マイページに参加履歴が積み上がります。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参加ライブ — できることの題
        static var markAttendedLabel: LocalizedStringResource {
            LocalizedStringResource("help.mark.attended.label", defaultValue: "参加ライブ", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲詳細から「回収済」を付けると、自分のコレクション管理ができます。楽曲一覧で「回収済のみ」表示も可能。 — 使い方の説明
        static var markCollectedDetail: LocalizedStringResource {
            LocalizedStringResource("help.mark.collected.detail", defaultValue: "曲詳細から「回収済」を付けると、自分のコレクション管理ができます。楽曲一覧で「回収済のみ」表示も可能。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 回収済 (持ってる) 楽曲 — できることの題
        static var markCollectedLabel: LocalizedStringResource {
            LocalizedStringResource("help.mark.collected.label", defaultValue: "回収済 (持ってる) 楽曲", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ローカル保存されるので、ログインなしで使えます。 CloudKit 同期にも対応 (端末間で同期可能)。 — 使い方の説明
        static var markLocalDetail: LocalizedStringResource {
            LocalizedStringResource("help.mark.local.detail", defaultValue: "ローカル保存されるので、ログインなしで使えます。 CloudKit 同期にも対応 (端末間で同期可能)。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// マイマークは端末に保存 — できることの題
        static var markLocalLabel: LocalizedStringResource {
            LocalizedStringResource("help.mark.local.label", defaultValue: "マイマークは端末に保存", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドル詳細から「担当」を付けると、マイページに集約されて確認できます。 — 使い方の説明
        static var markPickDetail: LocalizedStringResource {
            LocalizedStringResource("help.mark.pick.detail", defaultValue: "アイドル詳細から「担当」を付けると、マイページに集約されて確認できます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当アイドル — できることの題
        static var markPickLabel: LocalizedStringResource {
            LocalizedStringResource("help.mark.pick.label", defaultValue: "担当アイドル", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当アイドル・回収済楽曲・参加ライブを記録できます。 — 分類の説明
        static var markSummary: LocalizedStringResource {
            LocalizedStringResource("help.mark.summary", defaultValue: "担当アイドル・回収済楽曲・参加ライブを記録できます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// マイマーク（記録） — 分類の題
        static var markTitle: LocalizedStringResource {
            LocalizedStringResource("help.mark.title", defaultValue: "マイマーク（記録）", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// マイページの設定で、段の数 (2〜4 段) と呼び名を変えられます。呼び名を変えても、付けた記録はそのまま残ります。 — 使い方の説明
        static var masteryLevelsDetail: LocalizedStringResource {
            LocalizedStringResource("help.mastery.levels.detail", defaultValue: "マイページの設定で、段の数 (2〜4 段) と呼び名を変えられます。呼び名を変えても、付けた記録はそのまま残ります。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 段階は自分で決める — できることの題
        static var masteryLevelsLabel: LocalizedStringResource {
            LocalizedStringResource("help.mastery.levels.label", defaultValue: "段階は自分で決める", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// シリーズ・ユニット・年代ごとに曲がまとまっていて、あと何曲覚えればいいかが分かります。 — 使い方の説明
        static var masteryOpenDetail: LocalizedStringResource {
            LocalizedStringResource("help.mastery.open.detail", defaultValue: "シリーズ・ユニット・年代ごとに曲がまとまっていて、あと何曲覚えればいいかが分かります。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プロデュースタブの「習熟度」から — できることの題
        static var masteryOpenLabel: LocalizedStringResource {
            LocalizedStringResource("help.mastery.open.label", defaultValue: "プロデュースタブの「習熟度」から", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲の行から 1 タップで段階を上げられます。 — 使い方の説明
        static var masteryStepDetail: LocalizedStringResource {
            LocalizedStringResource("help.mastery.step.detail", defaultValue: "曲の行から 1 タップで段階を上げられます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 1 タップで段階を上げる — できることの題
        static var masteryStepLabel: LocalizedStringResource {
            LocalizedStringResource("help.mastery.step.label", defaultValue: "1 タップで段階を上げる", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲ごとの覚え具合を付けて、シリーズやユニットごとにどこまで覚えたかを確かめられます。 — 分類の説明
        static var masterySummary: LocalizedStringResource {
            LocalizedStringResource("help.mastery.summary", defaultValue: "曲ごとの覚え具合を付けて、シリーズやユニットごとにどこまで覚えたかを確かめられます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 習熟度 — 分類の題
        static var masteryTitle: LocalizedStringResource {
            LocalizedStringResource("help.mastery.title", defaultValue: "習熟度", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 同じ曲に複数回投票しても、最新の選択で上書きされます (端末単位)。 — 使い方の説明
        static var penlightOnceDetail: LocalizedStringResource {
            LocalizedStringResource("help.penlight.once.detail", defaultValue: "同じ曲に複数回投票しても、最新の選択で上書きされます (端末単位)。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 1 端末 1 票で差し替え可能 — できることの題
        static var penlightOnceLabel: LocalizedStringResource {
            LocalizedStringResource("help.penlight.once.label", defaultValue: "1 端末 1 票で差し替え可能", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 投票結果は色セット別の票数で表示。ライブ前の「色合わせ」用にどうぞ。 — 使い方の説明
        static var penlightResultDetail: LocalizedStringResource {
            LocalizedStringResource("help.penlight.result.detail", defaultValue: "投票結果は色セット別の票数で表示。ライブ前の「色合わせ」用にどうぞ。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 集計結果を確認 — できることの題
        static var penlightResultLabel: LocalizedStringResource {
            LocalizedStringResource("help.penlight.result.label", defaultValue: "集計結果を確認", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// その曲で振りたい色を、みんなの投票で見られます。 — 分類の説明
        static var penlightSummary: LocalizedStringResource {
            LocalizedStringResource("help.penlight.summary", defaultValue: "その曲で振りたい色を、みんなの投票で見られます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ペンライト投票 — 分類の題
        static var penlightTitle: LocalizedStringResource {
            LocalizedStringResource("help.penlight.title", defaultValue: "ペンライト投票", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公式パレットの中から、その曲で振りたい色 (単色 / 複数色) を選んで投票できます。 — 使い方の説明
        static var penlightVoteDetail: LocalizedStringResource {
            LocalizedStringResource("help.penlight.vote.detail", defaultValue: "公式パレットの中から、その曲で振りたい色 (単色 / 複数色) を選んで投票できます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲詳細から好きな色セットを投票 — できることの題
        static var penlightVoteLabel: LocalizedStringResource {
            LocalizedStringResource("help.penlight.vote.label", defaultValue: "曲詳細から好きな色セットを投票", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「ロコ」と検索しても「伴田路子」がヒット。シャニやミリの別名表記も内部で名寄せ済み。 — アイドル名は原表記のまま
        static var searchAliasDetail: LocalizedStringResource {
            LocalizedStringResource("help.search.alias.detail", defaultValue: "「ロコ」と検索しても「伴田路子」がヒット。シャニやミリの別名表記も内部で名寄せ済み。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドル別名にも対応 — できることの題
        static var searchAliasLabel: LocalizedStringResource {
            LocalizedStringResource("help.search.alias.label", defaultValue: "アイドル別名にも対応", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「ライブに 8」のように、同じ語がほかのタブで何件当たるかも出ます。押すとそのタブへ移って同じ語で絞り込みます。 — 使い方の説明
        static var searchCrossDetail: LocalizedStringResource {
            LocalizedStringResource("help.search.cross.detail", defaultValue: "「ライブに 8」のように、同じ語がほかのタブで何件当たるかも出ます。押すとそのタブへ移って同じ語で絞り込みます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ほかのタブの件数 — できることの題
        static var searchCrossLabel: LocalizedStringResource {
            LocalizedStringResource("help.search.cross.label", defaultValue: "ほかのタブの件数", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブ / 楽曲 / アイドル 各タブの検索欄は、いま表示中の一覧をその場で絞り込みます。ブランドの絞り込みや並び順と組み合わせられます。 — 使い方の説明
        static var searchListDetail: LocalizedStringResource {
            LocalizedStringResource("help.search.list.detail", defaultValue: "ライブ / 楽曲 / アイドル 各タブの検索欄は、いま表示中の一覧をその場で絞り込みます。ブランドの絞り込みや並び順と組み合わせられます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 一覧の中で絞り込む — できることの題
        static var searchListLabel: LocalizedStringResource {
            LocalizedStringResource("help.search.list.label", defaultValue: "一覧の中で絞り込む", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブ・楽曲・アイドルの各一覧の検索欄から、その場で絞り込めます。 — 分類の説明
        static var searchSummary: LocalizedStringResource {
            LocalizedStringResource("help.search.summary", defaultValue: "ライブ・楽曲・アイドルの各一覧の検索欄から、その場で絞り込めます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 楽曲は曲名・アイドル名・作詞作曲者・歌詞、アイドルはアイドル名と CV 名を切り替えて探せます。打っている間、それぞれ何件当たるかが出ます。 — 使い方の説明
        static var searchTargetDetail: LocalizedStringResource {
            LocalizedStringResource("help.search.target.detail", defaultValue: "楽曲は曲名・アイドル名・作詞作曲者・歌詞、アイドルはアイドル名と CV 名を切り替えて探せます。打っている間、それぞれ何件当たるかが出ます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 何で探すかを切り替える — できることの題
        static var searchTargetLabel: LocalizedStringResource {
            LocalizedStringResource("help.search.target.label", defaultValue: "何で探すかを切り替える", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 検索 — 分類の題
        static var searchTitle: LocalizedStringResource {
            LocalizedStringResource("help.search.title", defaultValue: "検索", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 詳細表示では「初回収」「回収 3 回目」「未回収」が行に出て、セトリの上に「この公演で 12 曲回収」のような要約が出ます。 — 使い方の説明
        static var setlistCollectDetail: LocalizedStringResource {
            LocalizedStringResource("help.setlist.collect.detail", defaultValue: "詳細表示では「初回収」「回収 3 回目」「未回収」が行に出て、セトリの上に「この公演で 12 曲回収」のような要約が出ます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 自分の回収を重ねる — できることの題
        static var setlistCollectLabel: LocalizedStringResource {
            LocalizedStringResource("help.setlist.collect.label", defaultValue: "自分の回収を重ねる", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セトリ右上の「…」メニューから選べます。シンプルは曲名と歌った人だけ、詳細は自分の回収まで行に出します。 — 使い方の説明
        static var setlistDensityDetail: LocalizedStringResource {
            LocalizedStringResource("help.setlist.density.detail", defaultValue: "セトリ右上の「…」メニューから選べます。シンプルは曲名と歌った人だけ、詳細は自分の回収まで行に出します。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// シンプル / 普通 / 詳細 の 3 つの表示 — できることの題
        static var setlistDensityLabel: LocalizedStringResource {
            LocalizedStringResource("help.setlist.density.label", defaultValue: "シンプル / 普通 / 詳細 の 3 つの表示", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 会場の舞台が無い配信だけのライブと MV 上映会は、セトリには並びますが、披露回数・いつぶり・回収には数えません。 — 使い方の説明
        static var setlistExcludedDetail: LocalizedStringResource {
            LocalizedStringResource("help.setlist.excluded.detail", defaultValue: "会場の舞台が無い配信だけのライブと MV 上映会は、セトリには並びますが、披露回数・いつぶり・回収には数えません。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 数えない公演 — できることの題
        static var setlistExcludedLabel: LocalizedStringResource {
            LocalizedStringResource("help.setlist.excluded.label", defaultValue: "数えない公演", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// その曲が前にいつ歌われたかを出します。数えるのはその公演の時点なので、昔のライブを開くと当時の間隔が出ます。1 か月未満は「12 日ぶり」のように日数で出します。 — 使い方の説明
        static var setlistIntervalDetail: LocalizedStringResource {
            LocalizedStringResource("help.setlist.interval.detail", defaultValue: "その曲が前にいつ歌われたかを出します。数えるのはその公演の時点なので、昔のライブを開くと当時の間隔が出ます。1 か月未満は「12 日ぶり」のように日数で出します。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「初披露」「3 年 10 か月ぶり」 — できることの題
        static var setlistIntervalLabel: LocalizedStringResource {
            LocalizedStringResource("help.setlist.interval.label", defaultValue: "「初披露」「3 年 10 か月ぶり」", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// カバーや別ユニットで歌われた曲には、歌った本人にとって何回目か (オリメン 4 回目 など) を添えます。 — 使い方の説明
        static var setlistOriginalDetail: LocalizedStringResource {
            LocalizedStringResource("help.setlist.original.detail", defaultValue: "カバーや別ユニットで歌われた曲には、歌った本人にとって何回目か (オリメン 4 回目 など) を添えます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// オリメンにとって何回目か — できることの題
        static var setlistOriginalLabel: LocalizedStringResource {
            LocalizedStringResource("help.setlist.original.label", defaultValue: "オリメンにとって何回目か", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲ごとの「いつぶり」や自分の回収を、セトリの行で確かめられます。 — 分類の説明
        static var setlistSummary: LocalizedStringResource {
            LocalizedStringResource("help.setlist.summary", defaultValue: "曲ごとの「いつぶり」や自分の回収を、セトリの行で確かめられます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セットリストの見方 — 分類の題
        static var setlistTitle: LocalizedStringResource {
            LocalizedStringResource("help.setlist.title", defaultValue: "セットリストの見方", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Apple Music に契約していればプレビュー再生 / フル再生 OK。ジャケ写も自動取得。 — 使い方の説明
        static var songAppleDetail: LocalizedStringResource {
            LocalizedStringResource("help.song.apple.detail", defaultValue: "Apple Music に契約していればプレビュー再生 / フル再生 OK。ジャケ写も自動取得。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Apple Music 連携 — できることの題
        static var songAppleLabel: LocalizedStringResource {
            LocalizedStringResource("help.song.apple.label", defaultValue: "Apple Music 連携", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// マイマークで「回収済」を付けた曲だけ、または未回収だけを表示できます。 — 使い方の説明
        static var songCollectedDetail: LocalizedStringResource {
            LocalizedStringResource("help.song.collected.detail", defaultValue: "マイマークで「回収済」を付けた曲だけ、または未回収だけを表示できます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 回収済 / 未回収で絞り込み — できることの題
        static var songCollectedLabel: LocalizedStringResource {
            LocalizedStringResource("help.song.collected.label", defaultValue: "回収済 / 未回収で絞り込み", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲詳細から「どのライブで何回歌われたか」を一覧表示。担当曲の披露頻度がわかります。 — 使い方の説明
        static var songHistoryDetail: LocalizedStringResource {
            LocalizedStringResource("help.song.history.detail", defaultValue: "曲詳細から「どのライブで何回歌われたか」を一覧表示。担当曲の披露頻度がわかります。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌唱履歴で深掘り — できることの題
        static var songHistoryLabel: LocalizedStringResource {
            LocalizedStringResource("help.song.history.label", defaultValue: "歌唱履歴で深掘り", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 絞り込みで「KAMISABI収録曲のみ」を選ぶと収録曲だけになります。カードの所持も記録でき、収録率が分かります。 — 使い方の説明
        static var songKamisabiDetail: LocalizedStringResource {
            LocalizedStringResource("help.song.kamisabi.detail", defaultValue: "絞り込みで「KAMISABI収録曲のみ」を選ぶと収録曲だけになります。カードの所持も記録でき、収録率が分かります。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// KAMISABI の収録曲 — できることの題
        static var songKamisabiLabel: LocalizedStringResource {
            LocalizedStringResource("help.song.kamisabi.label", defaultValue: "KAMISABI の収録曲", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲一覧 / アルバムグリッド / シリーズグリッド を絞り込みパネルから切り替え可能。 — 使い方の説明
        static var songModeDetail: LocalizedStringResource {
            LocalizedStringResource("help.song.mode.detail", defaultValue: "曲一覧 / アルバムグリッド / シリーズグリッド を絞り込みパネルから切り替え可能。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 3 つの表示モード — できることの題
        static var songModeLabel: LocalizedStringResource {
            LocalizedStringResource("help.song.mode.label", defaultValue: "3 つの表示モード", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲名の下に、その曲についての補足が出ます。ログインすれば曲詳細から補足を書いたり直したりできます。 — 使い方の説明
        static var songNoteDetail: LocalizedStringResource {
            LocalizedStringResource("help.song.note.detail", defaultValue: "曲名の下に、その曲についての補足が出ます。ログインすれば曲詳細から補足を書いたり直したりできます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲の補足 — できることの題
        static var songNoteLabel: LocalizedStringResource {
            LocalizedStringResource("help.song.note.label", defaultValue: "曲の補足", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲のアイコン群はオリジナル歌唱メンバー (ライブ歌唱者ではなく)。ユニット曲はユニット名で表示されます。 — 使い方の説明
        static var songOriginalDetail: LocalizedStringResource {
            LocalizedStringResource("help.song.original.detail", defaultValue: "曲のアイコン群はオリジナル歌唱メンバー (ライブ歌唱者ではなく)。ユニット曲はユニット名で表示されます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// オリジナルメンバーを表示 — できることの題
        static var songOriginalLabel: LocalizedStringResource {
            LocalizedStringResource("help.song.original.label", defaultValue: "オリジナルメンバーを表示", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 既定はリリース日の新しい順です。件数の行にある並び替えメニューから、披露回数順などにすぐ切り替えられます。 — 使い方の説明
        static var songSortDetail: LocalizedStringResource {
            LocalizedStringResource("help.song.sort.detail", defaultValue: "既定はリリース日の新しい順です。件数の行にある並び替えメニューから、披露回数順などにすぐ切り替えられます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 並びはリリース日順 — できることの題
        static var songSortLabel: LocalizedStringResource {
            LocalizedStringResource("help.song.sort.label", defaultValue: "並びはリリース日順", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 自分の Spotify アプリの Client ID で連携すると、曲を Spotify でフル尺で鳴らして歌詞を追いかけられます (Spotify Premium が要ります)。セトリや自分のプレイリストを Spotify に書き出すこともできます。始め方はヘルプの「Spotify と連携する」に図つきで載っています。 — 使い方の説明
        static var songSpotifyDetail: LocalizedStringResource {
            LocalizedStringResource("help.song.spotify.detail", defaultValue: "自分の Spotify アプリの Client ID で連携すると、曲を Spotify でフル尺で鳴らして歌詞を追いかけられます (Spotify Premium が要ります)。セトリや自分のプレイリストを Spotify に書き出すこともできます。始め方はヘルプの「Spotify と連携する」に図つきで載っています。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Spotify 連携 — できることの題
        static var songSpotifyLabel: LocalizedStringResource {
            LocalizedStringResource("help.song.spotify.label", defaultValue: "Spotify 連携", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 2300曲以上を曲名・アルバム・シリーズで探索できます。 — 分類の説明
        static var songSummary: LocalizedStringResource {
            LocalizedStringResource("help.song.summary", defaultValue: "2300曲以上を曲名・アルバム・シリーズで探索できます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 楽曲を探す — 分類の題
        static var songTitle: LocalizedStringResource {
            LocalizedStringResource("help.song.title", defaultValue: "楽曲を探す", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アプリを作る画面を開く — ボタン。Spotify の開発者サイトを開く
        static var spotifyOpenCreate: LocalizedStringResource {
            LocalizedStringResource("help.spotify.open_create", defaultValue: "アプリを作る画面を開く", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Spotify の設定を開く — ボタン
        static var spotifyOpenSettings: LocalizedStringResource {
            LocalizedStringResource("help.spotify.open_settings", defaultValue: "Spotify の設定を開く", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 自分の Spotify アプリを作って、セトリを Spotify のプレイリストに。図つきで手順を案内します。 — ヘルプの行の説明
        static var spotifyRowDetail: LocalizedStringResource {
            LocalizedStringResource("help.spotify.row_detail", defaultValue: "自分の Spotify アプリを作って、セトリを Spotify のプレイリストに。図つきで手順を案内します。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイマスのライブの記録 — Spotify の画面の図に入れる見本の値 (説明の欄)
        static var spotifySampleDescription: LocalizedStringResource {
            LocalizedStringResource("help.spotify.sample_description", defaultValue: "アイマスのライブの記録", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドルライブDB — Spotify の画面の図に入れる見本の値 (アプリの名前の欄)
        static var spotifySampleName: LocalizedStringResource {
            LocalizedStringResource("help.spotify.sample_name", defaultValue: "アイドルライブDB", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Spotify と連携する — 画面の題
        static var spotifyTitle: LocalizedStringResource {
            LocalizedStringResource("help.spotify.title", defaultValue: "Spotify と連携する", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Apple Music のデータベースに登録されていない楽曲は画像が表示されません。また、MusicKit の利用には Apple Music サブスクリプションまたは無料トライアルが必要な場合があります。 — よくある質問の答え
        static var supportArtworkAnswer: LocalizedStringResource {
            LocalizedStringResource("help.support.artwork.answer", defaultValue: "Apple Music のデータベースに登録されていない楽曲は画像が表示されません。また、MusicKit の利用には Apple Music サブスクリプションまたは無料トライアルが必要な場合があります。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ジャケット画像が表示されない — よくある質問
        static var supportArtworkQuestion: LocalizedStringResource {
            LocalizedStringResource("help.support.artwork.question", defaultValue: "ジャケット画像が表示されない", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// GitHub Issue または コミュニティ機能の「修正提案」からご報告ください。確認後に反映します。 — よくある質問の答え
        static var supportDataAnswer: LocalizedStringResource {
            LocalizedStringResource("help.support.data.answer", defaultValue: "GitHub Issue または コミュニティ機能の「修正提案」からご報告ください。確認後に反映します。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// データが古い・間違っている — よくある質問
        static var supportDataQuestion: LocalizedStringResource {
            LocalizedStringResource("help.support.data.question", defaultValue: "データが古い・間違っている", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// よくある質問 — 見出し
        static var supportFaq: LocalizedStringResource {
            LocalizedStringResource("help.support.faq", defaultValue: "よくある質問", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// フィードバック・バグ報告 — 見出し
        static var supportFeedback: LocalizedStringResource {
            LocalizedStringResource("help.support.feedback", defaultValue: "フィードバック・バグ報告", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// はい、本アプリは非公式のファンメイドアプリです。バンダイナムコエンターテインメント等とは一切関係ありません。 — よくある質問の答え
        static var supportOfficialAnswer: LocalizedStringResource {
            LocalizedStringResource("help.support.official.answer", defaultValue: "はい、本アプリは非公式のファンメイドアプリです。バンダイナムコエンターテインメント等とは一切関係ありません。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アプリが公式アプリではないのですか? — よくある質問
        static var supportOfficialQuestion: LocalizedStringResource {
            LocalizedStringResource("help.support.official.question", defaultValue: "アプリが公式アプリではないのですか?", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// GitHub Issue で報告する — ボタン
        static var supportReport: LocalizedStringResource {
            LocalizedStringResource("help.support.report", defaultValue: "GitHub Issue で報告する", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 設定 > プライバシーとセキュリティ > 音声認識・カメラ で本アプリへのアクセスを許可してください。 — よくある質問の答え
        static var supportScannerAnswer: LocalizedStringResource {
            LocalizedStringResource("help.support.scanner.answer", defaultValue: "設定 > プライバシーとセキュリティ > 音声認識・カメラ で本アプリへのアクセスを許可してください。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セットリストスキャナーが認識しない — よくある質問
        static var supportScannerQuestion: LocalizedStringResource {
            LocalizedStringResource("help.support.scanner.question", defaultValue: "セットリストスキャナーが認識しない", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// iCloud にサインインしているか、設定 > Apple ID > iCloud で「ImasLiveDB」が有効になっているかご確認ください。 — よくある質問の答え
        static var supportSyncAnswer: LocalizedStringResource {
            LocalizedStringResource("help.support.sync.answer", defaultValue: "iCloud にサインインしているか、設定 > Apple ID > iCloud で「ImasLiveDB」が有効になっているかご確認ください。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// CloudKit 同期に失敗する — よくある質問
        static var supportSyncQuestion: LocalizedStringResource {
            LocalizedStringResource("help.support.sync.question", defaultValue: "CloudKit 同期に失敗する", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// サポート — 画面の題・リンク
        static var supportTitle: LocalizedStringResource {
            LocalizedStringResource("help.support.title", defaultValue: "サポート", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲詳細から既存のタグを付けたり、新しいタグを作って付けたりできます。 — 使い方の説明
        static var tagAddDetail: LocalizedStringResource {
            LocalizedStringResource("help.tag.add.detail", defaultValue: "曲詳細から既存のタグを付けたり、新しいタグを作って付けたりできます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲にタグを付ける — できることの題
        static var tagAddLabel: LocalizedStringResource {
            LocalizedStringResource("help.tag.add.label", defaultValue: "曲にタグを付ける", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグ一覧 → タグ詳細から、そのタグが付いた曲を一覧表示。「夏曲」「バラード」「神曲」など好きな切り口で検索可能。 — 使い方の説明
        static var tagBrowseDetail: LocalizedStringResource {
            LocalizedStringResource("help.tag.browse.detail", defaultValue: "タグ一覧 → タグ詳細から、そのタグが付いた曲を一覧表示。「夏曲」「バラード」「神曲」など好きな切り口で検索可能。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグから曲を辿る — できることの題
        static var tagBrowseLabel: LocalizedStringResource {
            LocalizedStringResource("help.tag.browse.label", defaultValue: "タグから曲を辿る", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 誰でもタグの説明を書き加えられます。Wikipedia のような共同編集スタイル。 — 使い方の説明
        static var tagDescriptionDetail: LocalizedStringResource {
            LocalizedStringResource("help.tag.description.detail", defaultValue: "誰でもタグの説明を書き加えられます。Wikipedia のような共同編集スタイル。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグの説明文を編集 — できることの題
        static var tagDescriptionLabel: LocalizedStringResource {
            LocalizedStringResource("help.tag.description.label", defaultValue: "タグの説明文を編集", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ユーザー投稿のタグで曲を自由に分類できます。 — 分類の説明
        static var tagSummary: LocalizedStringResource {
            LocalizedStringResource("help.tag.summary", defaultValue: "ユーザー投稿のタグで曲を自由に分類できます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// できること — 見出し
        static var topAbilities: LocalizedStringResource {
            LocalizedStringResource("help.top.abilities", defaultValue: "できること", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 機能カテゴリ — 見出し
        static var topCategories: LocalizedStringResource {
            LocalizedStringResource("help.top.categories", defaultValue: "機能カテゴリ", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 特集 — 見出し
        static var topFeatured: LocalizedStringResource {
            LocalizedStringResource("help.top.featured", defaultValue: "特集", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 使い方は今後さらに増えていく予定です。データの間違いに気づいたらログインしてその場で直せます。要望や不具合は GitHub Issue からお寄せください。 — 使い方の説明
        static var topFooter: LocalizedStringResource {
            LocalizedStringResource("help.top.footer", defaultValue: "使い方は今後さらに増えていく予定です。データの間違いに気づいたらログインしてその場で直せます。要望や不具合は GitHub Issue からお寄せください。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 各カテゴリで「こんなことができる」を一覧で紹介しています。気になる項目から覗いてみてください。 — 画面の頭
        static var topLead: LocalizedStringResource {
            LocalizedStringResource("help.top.lead", defaultValue: "各カテゴリで「こんなことができる」を一覧で紹介しています。気になる項目から覗いてみてください。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ヘルプ — 画面の題
        static var topScreen: LocalizedStringResource {
            LocalizedStringResource("help.top.screen", defaultValue: "ヘルプ", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドルライブDB の使い方 — 画面の頭
        static var topTitle: LocalizedStringResource {
            LocalizedStringResource("help.top.title", defaultValue: "アイドルライブDB の使い方", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 推しの画像をホーム画面に — 画面の頭
        static var widgetLead: LocalizedStringResource {
            LocalizedStringResource("help.widget.lead", defaultValue: "推しの画像をホーム画面に", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 自分でアプリに入れた画像だけを表示します。版権画像は使いません。 — 画面の頭
        static var widgetLeadDetail: LocalizedStringResource {
            LocalizedStringResource("help.widget.lead_detail", defaultValue: "自分でアプリに入れた画像だけを表示します。版権画像は使いません。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 推しの画像をホーム画面に。画像付きで手順を案内します。 — ヘルプの行の説明
        static var widgetRowDetail: LocalizedStringResource {
            LocalizedStringResource("help.widget.row_detail", defaultValue: "推しの画像をホーム画面に。画像付きで手順を案内します。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ホーム画面の何もない所を長押し → 左上の「＋」をタップ。 — 使い方の説明
        static var widgetStepAddDetail: LocalizedStringResource {
            LocalizedStringResource("help.widget.step_add.detail", defaultValue: "ホーム画面の何もない所を長押し → 左上の「＋」をタップ。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ホーム画面にウィジェットを追加 — 手順の題
        static var widgetStepAddTitle: LocalizedStringResource {
            LocalizedStringResource("help.widget.step_add.title", defaultValue: "ホーム画面にウィジェットを追加", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドル詳細 → プロフィール下の「ギャラリー」→「追加」から、好きな画像を何枚でも入れられます。先頭の1枚がアイコンになります。 — 使い方の説明
        static var widgetStepImageDetail: LocalizedStringResource {
            LocalizedStringResource("help.widget.step_image.detail", defaultValue: "アイドル詳細 → プロフィール下の「ギャラリー」→「追加」から、好きな画像を何枚でも入れられます。先頭の1枚がアイコンになります。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アプリで担当に画像を追加 — 手順の題
        static var widgetStepImageTitle: LocalizedStringResource {
            LocalizedStringResource("help.widget.step_image.title", defaultValue: "アプリで担当に画像を追加", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 置いたウィジェットを長押し →「ウィジェットを編集」→ アイドルを選択。画像を入れた担当が候補に出ます。 — 使い方の説明
        static var widgetStepPickDetail: LocalizedStringResource {
            LocalizedStringResource("help.widget.step_pick.detail", defaultValue: "置いたウィジェットを長押し →「ウィジェットを編集」→ アイドルを選択。画像を入れた担当が候補に出ます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// どのアイドルを出すか選ぶ — 手順の題
        static var widgetStepPickTitle: LocalizedStringResource {
            LocalizedStringResource("help.widget.step_pick.title", defaultValue: "どのアイドルを出すか選ぶ", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ウィジェット一覧で「担当」と検索。「担当の画像（タップで切替）」と「（タップでアプリ）」の2種類があります。好きな方を追加。 — ウィジェットの名前はウィジェット側の訳と合わせる
        static var widgetStepSearchDetail: LocalizedStringResource {
            LocalizedStringResource("help.widget.step_search.detail", defaultValue: "ウィジェット一覧で「担当」と検索。「担当の画像（タップで切替）」と「（タップでアプリ）」の2種類があります。好きな方を追加。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「担当」で検索して選ぶ — 手順の題
        static var widgetStepSearchTitle: LocalizedStringResource {
            LocalizedStringResource("help.widget.step_search.title", defaultValue: "「担当」で検索して選ぶ", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「タップで切替」版はタップするたびに次の画像にローテーション。放っておいても30分ごとに自動で切り替わります。「タップでアプリ」版はタップでアプリが開きます。 — 使い方の説明
        static var widgetStepTapDetail: LocalizedStringResource {
            LocalizedStringResource("help.widget.step_tap.detail", defaultValue: "「タップで切替」版はタップするたびに次の画像にローテーション。放っておいても30分ごとに自動で切り替わります。「タップでアプリ」版はタップでアプリが開きます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タップで次の画像へ — 手順の題
        static var widgetStepTapTitle: LocalizedStringResource {
            LocalizedStringResource("help.widget.step_tap.title", defaultValue: "タップで次の画像へ", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ロック画面ウィジェットは仕様上フルカラー写真を出せません（ホーム画面向けの機能です）。 — 使い方の説明
        static var widgetTipLock: LocalizedStringResource {
            LocalizedStringResource("help.widget.tip_lock", defaultValue: "ロック画面ウィジェットは仕様上フルカラー写真を出せません（ホーム画面向けの機能です）。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像を足した・消した時は、アプリを一度開くとウィジェットも更新されます。 — 使い方の説明
        static var widgetTipRefresh: LocalizedStringResource {
            LocalizedStringResource("help.widget.tip_refresh", defaultValue: "画像を足した・消した時は、アプリを一度開くとウィジェットも更新されます。", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当ウィジェットの使い方 — 画面の題
        static var widgetTitle: LocalizedStringResource {
            LocalizedStringResource("help.widget.title", defaultValue: "担当ウィジェットの使い方", table: "Help", locale: L10n.locale, bundle: L10n.bundle)
        }
    }
}
