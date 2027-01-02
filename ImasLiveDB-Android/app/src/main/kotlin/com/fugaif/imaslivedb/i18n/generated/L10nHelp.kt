// 生成物: i18n/catalog/help.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/help.json の文言。L10n.Help から引く (iOS の L10n.Help と同じ名前)。 */
object L10nHelp {
    /** {font} (P名刺の書体) — 書体の名前 — 引数: font (string) */
    fun aboutCardFont(font: String): DisplayText = DisplayText.Res(R.string.help_about_card_font, listOf(font))
    /** 開発者 — 見出し・行 */
    val aboutDeveloper: DisplayText get() = DisplayText.Res(R.string.help_about_developer)
    /** 開発をサポートする — リンク (Ko-fi) */
    val aboutDonate: DisplayText get() = DisplayText.Res(R.string.help_about_donate)
    /** ライセンス情報 — 見出し */
    val aboutLicense: DisplayText get() = DisplayText.Res(R.string.help_about_license)
    /** アプリを評価する — リンク (App Store) */
    val aboutRate: DisplayText get() = DisplayText.Res(R.string.help_about_rate)
    /** {font} (お題の結果の画像の書体) — 書体の名前 — 引数: font (string) */
    fun aboutShareFont(font: String): DisplayText = DisplayText.Res(R.string.help_about_share_font, listOf(font))
    /** アイドルのイメージカラー — 情報源の説明 */
    val aboutSourceColor: DisplayText get() = DisplayText.Res(R.string.help_about_source_color)
    /** 楽曲・ライブセトリのデータ参照元 — 情報源の説明 */
    val aboutSourceSetlist: DisplayText get() = DisplayText.Res(R.string.help_about_source_setlist)
    /** 楽曲・ライブ等のデータ参照元 — 情報源の説明 */
    val aboutSourceSongLive: DisplayText get() = DisplayText.Res(R.string.help_about_source_song_live)
    /** マイページ → アカウントを削除 で、サーバー上の編集履歴とユーザー情報をすべて削除します。 — 使い方の説明 */
    val accountDeleteDetail: DisplayText get() = DisplayText.Res(R.string.help_account_delete_detail)
    /** アカウント削除も可能 — できることの題 */
    val accountDeleteLabel: DisplayText get() = DisplayText.Res(R.string.help_account_delete_label)
    /** 閲覧機能には不要。データを編集したい時だけログインしてください。 — 使い方の説明 */
    val accountSignInDetail: DisplayText get() = DisplayText.Res(R.string.help_account_sign_in_detail)
    /** Google ログインは編集用 — 画面の文言 */
    val accountSignInLabelAndroid: DisplayText get() = DisplayText.Res(R.string.help_account_sign_in_label_android)
    /** CloudKit で常に最新のデータ、 Sign in with Apple で編集に参加。 — 分類の説明 */
    val accountSummary: DisplayText get() = DisplayText.Res(R.string.help_account_summary)
    /** 新しいライブやセトリは CloudKit から差分配信されます。アプリ更新を待たずに最新化されます。 — 使い方の説明 */
    val accountSyncDetail: DisplayText get() = DisplayText.Res(R.string.help_account_sync_detail)
    /** マスタデータは CloudKit で自動同期 — できることの題 */
    val accountSyncLabel: DisplayText get() = DisplayText.Res(R.string.help_account_sync_label)
    /** 同期とアカウント — 分類の題 */
    val accountTitle: DisplayText get() = DisplayText.Res(R.string.help_account_title)
    /** それぞれ別色で表示。タップで詳細にジャンプ。 — 使い方の説明 */
    val calendarColorDetail: DisplayText get() = DisplayText.Res(R.string.help_calendar_color_detail)
    /** ライブ・リリース・誕生日を色分け — できることの題 */
    val calendarColorLabel: DisplayText get() = DisplayText.Res(R.string.help_calendar_color_label)
    /** 月単位で全アイマスイベントを俯瞰。 — 使い方の説明 */
    val calendarOpenDetail: DisplayText get() = DisplayText.Res(R.string.help_calendar_open_detail)
    /** スケジュールタブ — 画面の文言 */
    val calendarOpenLabelAndroid: DisplayText get() = DisplayText.Res(R.string.help_calendar_open_label_android)
    /** ライブ・CD リリース・アイドル誕生日を月別に表示。 — 分類の説明 */
    val calendarSummary: DisplayText get() = DisplayText.Res(R.string.help_calendar_summary)
    /** 編集した数と「良かった」をもらった数で貢献度が積み上がり、マイページに称号バッジとして表示されます。 — 使い方の説明 */
    val editContributionDetail: DisplayText get() = DisplayText.Res(R.string.help_edit_contribution_detail)
    /** 貢献が積み上がる — できることの題 */
    val editContributionLabel: DisplayText get() = DisplayText.Res(R.string.help_edit_contribution_label)
    /** 承認待ちはありません。ログインユーザーがセトリ・新曲・新イベント・参考動画などを直接追加・修正でき、CloudKit 経由ですぐ全員の端末に届きます。Wikipedia のような共同編集スタイルです。 — 使い方の説明 */
    val editDirectDetail: DisplayText get() = DisplayText.Res(R.string.help_edit_direct_detail)
    /** 直接編集して、すぐ反映 — できることの題 */
    val editDirectLabel: DisplayText get() = DisplayText.Res(R.string.help_edit_direct_label)
    /** 誰がいつ何を変えたかが変更前後つきで記録されます。各データの編集履歴や、プロデュースタブの「最近の編集」フィードからたどれます。 — 使い方の説明 */
    val editHistoryDetail: DisplayText get() = DisplayText.Res(R.string.help_edit_history_detail)
    /** すべての編集に履歴が残る — できることの題 */
    val editHistoryLabel: DisplayText get() = DisplayText.Res(R.string.help_edit_history_label)
    /** 自分の編集はいつでも取り消せます。誤りや荒らしはワンタップで元に戻され、悪質な場合はアカウントが利用停止になります。安心して編集してください。 — 使い方の説明 */
    val editRevertDetail: DisplayText get() = DisplayText.Res(R.string.help_edit_revert_detail)
    /** 間違いはすぐ戻せる — できることの題 */
    val editRevertLabel: DisplayText get() = DisplayText.Res(R.string.help_edit_revert_label)
    /** 閲覧はログイン不要。編集に参加したい時だけ設定からログインしてください。各画面の「+」や鉛筆アイコンから編集できます。 — 画面の文言 */
    val editSignInDetailAndroid: DisplayText get() = DisplayText.Res(R.string.help_edit_sign_in_detail_android)
    /** 編集には Google ログイン — 画面の文言 */
    val editSignInLabelAndroid: DisplayText get() = DisplayText.Res(R.string.help_edit_sign_in_label_android)
    /** ログインすればセトリ・楽曲・ライブ情報を直接編集でき、その場で全員に反映されます。 — 分類の説明 */
    val editSummary: DisplayText get() = DisplayText.Res(R.string.help_edit_summary)
    /** 他の人の編集に「良かった」を付けられます。人気・感謝の指標で、付けた数・もらった数がマイページに表示されます。 — 使い方の説明 */
    val editThanksDetail: DisplayText get() = DisplayText.Res(R.string.help_edit_thanks_detail)
    /** 「良かった」で感謝を伝える — できることの題 */
    val editThanksLabel: DisplayText get() = DisplayText.Res(R.string.help_edit_thanks_label)
    /** みんなで編集 — 分類の題 */
    val editTitle: DisplayText get() = DisplayText.Res(R.string.help_edit_title)
    /** 出題は 30 秒のプレビュー再生です。配信のある曲だけが出題対象になります。 — 画面の文言 */
    val gameIntroDetailAndroid: DisplayText get() = DisplayText.Res(R.string.help_game_intro_detail_android)
    /** イントロドンは配信のある曲で遊べる — 画面の文言 */
    val gameIntroLabelAndroid: DisplayText get() = DisplayText.Res(R.string.help_game_intro_label_android)
    /** アイドル当て・ソロ曲クイズ・セトリ当て・イントロドン・メンバーカラー合わせがあります。 — 画面の文言 */
    val gameKindsDetailAndroid: DisplayText get() = DisplayText.Res(R.string.help_game_kinds_detail_android)
    /** 5 種類のクイズ — 画面の文言 */
    val gameKindsLabelAndroid: DisplayText get() = DisplayText.Res(R.string.help_game_kinds_label_android)
    /** 出題するブランドを選べます。イントロドンは再生秒数で難易度を調整できます。 — 画面の文言 */
    val gameLevelDetailAndroid: DisplayText get() = DisplayText.Res(R.string.help_game_level_detail_android)
    /** ブランド・難易度を選択 — できることの題 */
    val gameLevelLabel: DisplayText get() = DisplayText.Res(R.string.help_game_level_label)
    /** 遊ぶほどポイントが貯まります。途中でやめても「つづきから」で再開できます。結果は画像にしてシェアできます。 — 使い方の説明 */
    val gamePointsDetail: DisplayText get() = DisplayText.Res(R.string.help_game_points_detail)
    /** 累計ポイントと「つづきから」 — できることの題 */
    val gamePointsLabel: DisplayText get() = DisplayText.Res(R.string.help_game_points_label)
    /** 実際の公演のセトリの空欄に入る曲を 4 択で当てます。 — 使い方の説明 */
    val gameSetlistDetail: DisplayText get() = DisplayText.Res(R.string.help_game_setlist_detail)
    /** セトリ当て — できることの題 */
    val gameSetlistLabel: DisplayText get() = DisplayText.Res(R.string.help_game_setlist_label)
    /** プロデュースタブの「クイズ・ゲーム」で 5 種類のクイズが遊べます。 — 画面の文言 */
    val gameSummaryAndroid: DisplayText get() = DisplayText.Res(R.string.help_game_summary_android)
    /** ロコ ↔ 伴田路子 のような別名表記も内部で同一アイドルとして紐づいています。 — アイドル名は原表記のまま */
    val idolAliasDetail: DisplayText get() = DisplayText.Res(R.string.help_idol_alias_detail)
    /** 別名 (aliases) も検索対象 — できることの題 */
    val idolAliasLabel: DisplayText get() = DisplayText.Res(R.string.help_idol_alias_label)
    /** キュート/クール/パッション (CG)、 Fairy/Angel/Princess (ML)、 1年/3年 (学マス) などブランドごとの属性で絞れます。 — 使い方の説明 */
    val idolAttributeDetail: DisplayText get() = DisplayText.Res(R.string.help_idol_attribute_detail)
    /** 属性で絞り込み — できることの題 */
    val idolAttributeLabel: DisplayText get() = DisplayText.Res(R.string.help_idol_attribute_label)
    /** 上部の切り替えボタンで、密な一覧 (リスト) と画像中心のグリッドを切り替えられます。 — 使い方の説明 */
    val idolLayoutDetail: DisplayText get() = DisplayText.Res(R.string.help_idol_layout_detail)
    /** リスト / グリッド 切り替え — できることの題 */
    val idolLayoutLabel: DisplayText get() = DisplayText.Res(R.string.help_idol_layout_label)
    /** 絞り込みパネルから「CV名で表示」に切り替えると、 声優名で一覧化されます。 — 使い方の説明 */
    val idolNameDetail: DisplayText get() = DisplayText.Res(R.string.help_idol_name_detail)
    /** アイドル名 ↔ CV 名 で表示切替 — できることの題 */
    val idolNameLabel: DisplayText get() = DisplayText.Res(R.string.help_idol_name_label)
    /** アイドルをタップすると、担当曲・出演ライブ・誕生日・カラーが見られます。担当曲はソロ・ユニット・全体曲・カバーの小タブで切り替えられます。 — 使い方の説明 */
    val idolShowDetail: DisplayText get() = DisplayText.Res(R.string.help_idol_show_detail)
    /** アイドル詳細で担当曲・出演ライブを確認 — できることの題 */
    val idolShowLabel: DisplayText get() = DisplayText.Res(R.string.help_idol_show_label)
    /** 全ブランドのアイドルを名前・CV名・属性で横断検索できます。 — 分類の説明 */
    val idolSummary: DisplayText get() = DisplayText.Res(R.string.help_idol_summary)
    /** アイドル・CVを探す — 分類の題 */
    val idolTitle: DisplayText get() = DisplayText.Res(R.string.help_idol_title)
    /** 型紙には別名表記も含まれているので、 ロコ でも 伴田路子 でも好きな表記の URL を書けます。 — アイドル名は原表記のまま */
    val imageAliasDetail: DisplayText get() = DisplayText.Res(R.string.help_image_alias_detail)
    /** JSON で {{アイドル名: 画像URL}} の形式を渡せば、まとめてダウンロード+保存できます。キャラクター画像とライブのバナーの URL は、はじめから欄に入っています。 — 使い方の説明 */
    val imageOpenDetail: DisplayText get() = DisplayText.Res(R.string.help_image_open_detail)
    /** 設定 → キャラクター画像 — 画面の文言 */
    val imageOpenLabelAndroid: DisplayText get() = DisplayText.Res(R.string.help_image_open_label_android)
    /** 失敗したり差し替えたい時は「カスタム画像を全削除」でリセットできます。 — 使い方の説明 */
    val imageResetDetail: DisplayText get() = DisplayText.Res(R.string.help_image_reset_detail)
    /** 全画像リセット可能 — できることの題 */
    val imageResetLabel: DisplayText get() = DisplayText.Res(R.string.help_image_reset_label)
    /** アイドル・ブランドのアイコン画像を一括取り込み。 — 分類の説明 */
    val imageSummary: DisplayText get() = DisplayText.Res(R.string.help_image_summary)
    /** アプリ内から型紙 (全アイドル/全ブランド名がキーになった JSON) を書き出せます。それに画像URLを書き足すだけ。 — 使い方の説明 */
    val imageTemplateDetail: DisplayText get() = DisplayText.Res(R.string.help_image_template_detail)
    /** 型紙 JSON をダウンロード — できることの題 */
    val imageTemplateLabel: DisplayText get() = DisplayText.Res(R.string.help_image_template_label)
    /** 画像インポート — 分類の題 */
    val imageTitle: DisplayText get() = DisplayText.Res(R.string.help_image_title)
    /** 支出を公演に紐づけると、「この遠征でいくら使ったか」と 1 公演あたりの額が分かります。課金や通販は紐づけずに同じ帳簿へ入れられます。 — 使い方の説明 */
    val ledgerLinkDetail: DisplayText get() = DisplayText.Res(R.string.help_ledger_link_detail)
    /** 公演に紐づける — できることの題 */
    val ledgerLinkLabel: DisplayText get() = DisplayText.Res(R.string.help_ledger_link_label)
    /** 収支は端末の中に保存します。引き継ぎコードを発行したときと、ChatGPTに収支を聞いたときだけ、端末の外に送ります。 — 使い方の説明 */
    val ledgerLocalDetail: DisplayText get() = DisplayText.Res(R.string.help_ledger_local_detail)
    /** 端末の中に保存 — できることの題 */
    val ledgerLocalLabel: DisplayText get() = DisplayText.Res(R.string.help_ledger_local_label)
    /** 日付と金額と費目 (チケット・交通・宿・グッズ・課金 など) で記録します。月別・年別の合計と費目ごとの内訳が出ます。 — 使い方の説明 */
    val ledgerOpenDetail: DisplayText get() = DisplayText.Res(R.string.help_ledger_open_detail)
    /** プロデュースタブの「収支」から — できることの題 */
    val ledgerOpenLabel: DisplayText get() = DisplayText.Res(R.string.help_ledger_open_label)
    /** チケット代・交通費・グッズ代など、アイマスに使ったお金を記録できます。 — 分類の説明 */
    val ledgerSummary: DisplayText get() = DisplayText.Res(R.string.help_ledger_summary)
    /** 参加を付けたとき、チケット価格が分かっている公演ならその額で記録するかを確認します。過去の参加から、まだ記録していないチケット代をまとめて取り込むこともできます。 — 使い方の説明 */
    val ledgerTicketDetail: DisplayText get() = DisplayText.Res(R.string.help_ledger_ticket_detail)
    /** チケット代を自動で聞く — できることの題 */
    val ledgerTicketLabel: DisplayText get() = DisplayText.Res(R.string.help_ledger_ticket_label)
    /** 収支（家計簿） — 分類の題。収支も家計簿も 가계부 */
    val ledgerTitle: DisplayText get() = DisplayText.Res(R.string.help_ledger_title)
    /** 公演の行を右にスワイプすると、その場で参加 (現地 / 配信 / LV) を登録できます。現地で見て配信のアーカイブも買った公演のように、形態は複数付けられます (チケット代も形態ごとに記録できます)。詳細画面からも付けられ、マイページの参加カウントに加算されます。 — 画面の文言 */
    val liveAttendDetailAndroid: DisplayText get() = DisplayText.Res(R.string.help_live_attend_detail_android)
    /** 参加したライブを記録 — できることの題 */
    val liveAttendLabel: DisplayText get() = DisplayText.Res(R.string.help_live_attend_label)
    /** 右上の絞り込みボタンから、765AS / シンデレラ / ミリオン / SideM / シャニ / 学マス / ヴイアラ など特定ブランドだけに絞れます。 — 使い方の説明 */
    val liveBrandDetail: DisplayText get() = DisplayText.Res(R.string.help_live_brand_detail)
    /** ブランドでフィルタ — できることの題 */
    val liveBrandLabel: DisplayText get() = DisplayText.Res(R.string.help_live_brand_label)
    /** イベント詳細の「情報」タブに、そのイベントで着た衣装がまとまっています。衣装を開くと、ほかのイベントも含めてその衣装を着た公演と曲をたどれます。 — 使い方の説明 */
    val liveCostumeDetail: DisplayText get() = DisplayText.Res(R.string.help_live_costume_detail)
    /** 衣装と着用公演 — できることの題 */
    val liveCostumeLabel: DisplayText get() = DisplayText.Res(R.string.help_live_costume_label)
    /** 周年ライブ・オーケストラ・他社イベント・リリースイベント・バースデーライブなどの種別が付いています。絞り込みで種別ごとに外すこともできます。 — 使い方の説明 */
    val liveKindDetail: DisplayText get() = DisplayText.Res(R.string.help_live_kind_detail)
    /** ライブの種別で見分ける — できることの題 */
    val liveKindLabel: DisplayText get() = DisplayText.Res(R.string.help_live_kind_label)
    /** 開催前の公演では、みんなの予想に加えて、過去のセトリから推定した「機械予測」が出ます。気になる曲はそのまま自分の予想に入れられます。 — 使い方の説明 */
    val livePredictionDetail: DisplayText get() = DisplayText.Res(R.string.help_live_prediction_detail)
    /** 開催前のセトリ予想 — できることの題 */
    val livePredictionLabel: DisplayText get() = DisplayText.Res(R.string.help_live_prediction_label)
    /** ライブをタップすると、公演日ごとのセトリ、出演アイドル、参考動画、チケット情報まで確認できます。 — 使い方の説明 */
    val liveShowDetail: DisplayText get() = DisplayText.Res(R.string.help_live_show_detail)
    /** 詳細でセトリ・出演者・チケット情報を確認 — できることの題 */
    val liveShowLabel: DisplayText get() = DisplayText.Res(R.string.help_live_show_label)
    /** 全ブランドのライブ・公演・セットリストを年別に閲覧できます。 — 分類の説明 */
    val liveSummary: DisplayText get() = DisplayText.Res(R.string.help_live_summary)
    /** ライブを探す — 分類の題 */
    val liveTitle: DisplayText get() = DisplayText.Res(R.string.help_live_title)
    /** 公演を年ごとに分け、新しい順に並べています。 — 使い方の説明 */
    val liveYearsDetail: DisplayText get() = DisplayText.Res(R.string.help_live_years_detail)
    /** 年別リストで時系列に追える — できることの題 */
    val liveYearsLabel: DisplayText get() = DisplayText.Res(R.string.help_live_years_label)
    /** ライブ詳細から「参加した」を付けると、マイページに参加履歴が積み上がります。 — 使い方の説明 */
    val markAttendedDetail: DisplayText get() = DisplayText.Res(R.string.help_mark_attended_detail)
    /** 参加ライブ — できることの題 */
    val markAttendedLabel: DisplayText get() = DisplayText.Res(R.string.help_mark_attended_label)
    /** 曲詳細から「回収済」を付けると、自分のコレクション管理ができます。楽曲一覧で「回収済のみ」表示も可能。 — 使い方の説明 */
    val markCollectedDetail: DisplayText get() = DisplayText.Res(R.string.help_mark_collected_detail)
    /** 回収済 (持ってる) 楽曲 — できることの題 */
    val markCollectedLabel: DisplayText get() = DisplayText.Res(R.string.help_mark_collected_label)
    /** ローカル保存されるので、ログインなしで使えます。機種変更のときは 設定 → バックアップ の引き継ぎコードで移せます。 — 画面の文言 */
    val markLocalDetailAndroid: DisplayText get() = DisplayText.Res(R.string.help_mark_local_detail_android)
    /** マイマークは端末に保存 — できることの題 */
    val markLocalLabel: DisplayText get() = DisplayText.Res(R.string.help_mark_local_label)
    /** アイドル詳細から「担当」を付けると、マイページに集約されて確認できます。 — 使い方の説明 */
    val markPickDetail: DisplayText get() = DisplayText.Res(R.string.help_mark_pick_detail)
    /** 担当アイドル・回収済楽曲・参加ライブを記録できます。 — 分類の説明 */
    val markSummary: DisplayText get() = DisplayText.Res(R.string.help_mark_summary)
    /** マイマーク（記録） — 分類の題 */
    val markTitle: DisplayText get() = DisplayText.Res(R.string.help_mark_title)
    /** 設定の「習熟度」で、段の数 (2〜4 段) と呼び名を変えられます。呼び名を変えても、付けた記録はそのまま残ります。 — 画面の文言 */
    val masteryLevelsDetailAndroid: DisplayText get() = DisplayText.Res(R.string.help_mastery_levels_detail_android)
    /** 段階は自分で決める — できることの題 */
    val masteryLevelsLabel: DisplayText get() = DisplayText.Res(R.string.help_mastery_levels_label)
    /** シリーズ・ユニット・年代ごとに曲がまとまっていて、あと何曲覚えればいいかが分かります。 — 使い方の説明 */
    val masteryOpenDetail: DisplayText get() = DisplayText.Res(R.string.help_mastery_open_detail)
    /** プロデュースタブの「習熟度」から — できることの題 */
    val masteryOpenLabel: DisplayText get() = DisplayText.Res(R.string.help_mastery_open_label)
    /** 曲の行から 1 タップで段階を上げられます。右にスワイプでも上げられ、下げたり特定の段へ飛ばすのは長押しのピッカーから選べます。 — 画面の文言 */
    val masteryStepDetailAndroid: DisplayText get() = DisplayText.Res(R.string.help_mastery_step_detail_android)
    /** 1 タップで段階を上げる — できることの題 */
    val masteryStepLabel: DisplayText get() = DisplayText.Res(R.string.help_mastery_step_label)
    /** 曲ごとの覚え具合を付けて、シリーズやユニットごとにどこまで覚えたかを確かめられます。 — 分類の説明 */
    val masterySummary: DisplayText get() = DisplayText.Res(R.string.help_mastery_summary)
    /** iOS 版と共有する自作のコアライブラリです。外部ライセンスはありません。 — imas-core のライセンスの欄 */
    val ossCoreLicense: DisplayText get() = DisplayText.Res(R.string.help_oss_core_license)
    /** 本アプリの一部 (Rust) — imas-core の持ち主の欄 */
    val ossCoreOwner: DisplayText get() = DisplayText.Res(R.string.help_oss_core_owner)
    /** Apache License 2.0 / LGPL 2.1 のデュアルライセンス — JNA のライセンス */
    val ossDualLicense: DisplayText get() = DisplayText.Res(R.string.help_oss_dual_license)
    /** 本アプリは以下のオープンソースソフトウェアを利用しています。各ライセンスの全文はそれぞれのプロジェクトの配布物に含まれます。 — オープンソースライセンスの画面の説明 */
    val ossLead: DisplayText get() = DisplayText.Res(R.string.help_oss_lead)
    /** オープンソースライセンス — 設定の行と画面の見出し (Android) */
    val ossTitle: DisplayText get() = DisplayText.Res(R.string.help_oss_title)
    /** 同じ曲に複数回投票しても、最新の選択で上書きされます (端末単位)。 — 使い方の説明 */
    val penlightOnceDetail: DisplayText get() = DisplayText.Res(R.string.help_penlight_once_detail)
    /** 1 端末 1 票で差し替え可能 — できることの題 */
    val penlightOnceLabel: DisplayText get() = DisplayText.Res(R.string.help_penlight_once_label)
    /** 投票結果は色セット別の票数で表示。ライブ前の「色合わせ」用にどうぞ。 — 使い方の説明 */
    val penlightResultDetail: DisplayText get() = DisplayText.Res(R.string.help_penlight_result_detail)
    /** 集計結果を確認 — できることの題 */
    val penlightResultLabel: DisplayText get() = DisplayText.Res(R.string.help_penlight_result_label)
    /** その曲で振りたい色を、みんなの投票で見られます。 — 分類の説明 */
    val penlightSummary: DisplayText get() = DisplayText.Res(R.string.help_penlight_summary)
    /** ペンライト投票 — 分類の題 */
    val penlightTitle: DisplayText get() = DisplayText.Res(R.string.help_penlight_title)
    /** 公式パレットの中から、その曲で振りたい色 (単色 / 複数色) を選んで投票できます。 — 使い方の説明 */
    val penlightVoteDetail: DisplayText get() = DisplayText.Res(R.string.help_penlight_vote_detail)
    /** 曲詳細から好きな色セットを投票 — できることの題 */
    val penlightVoteLabel: DisplayText get() = DisplayText.Res(R.string.help_penlight_vote_label)
    /** 「ロコ」と検索しても「伴田路子」がヒット。シャニやミリの別名表記も内部で名寄せ済み。 — アイドル名は原表記のまま */
    val searchAliasDetail: DisplayText get() = DisplayText.Res(R.string.help_search_alias_detail)
    /** アイドル別名にも対応 — できることの題 */
    val searchAliasLabel: DisplayText get() = DisplayText.Res(R.string.help_search_alias_label)
    /** 「ライブに 8」のように、同じ語がほかのタブで何件当たるかも出ます。押すとそのタブへ移って同じ語で絞り込みます。 — 使い方の説明 */
    val searchCrossDetail: DisplayText get() = DisplayText.Res(R.string.help_search_cross_detail)
    /** ほかのタブの件数 — できることの題 */
    val searchCrossLabel: DisplayText get() = DisplayText.Res(R.string.help_search_cross_label)
    /** ライブ / 楽曲 / アイドル 各タブの検索欄は、いま表示中の一覧をその場で絞り込みます。ブランドの絞り込みや並び順と組み合わせられます。 — 使い方の説明 */
    val searchListDetail: DisplayText get() = DisplayText.Res(R.string.help_search_list_detail)
    /** 一覧の中で絞り込む — できることの題 */
    val searchListLabel: DisplayText get() = DisplayText.Res(R.string.help_search_list_label)
    /** ライブ・楽曲・アイドルの各一覧の検索欄から、その場で絞り込めます。 — 分類の説明 */
    val searchSummary: DisplayText get() = DisplayText.Res(R.string.help_search_summary)
    /** 楽曲は曲名・アイドル名・作詞作曲者、アイドルはアイドル名と CV 名を切り替えて探せます。打っている間、それぞれ何件当たるかが出ます。 — 画面の文言 */
    val searchTargetDetailAndroid: DisplayText get() = DisplayText.Res(R.string.help_search_target_detail_android)
    /** 何で探すかを切り替える — できることの題 */
    val searchTargetLabel: DisplayText get() = DisplayText.Res(R.string.help_search_target_label)
    /** 検索 — 分類の題 */
    val searchTitle: DisplayText get() = DisplayText.Res(R.string.help_search_title)
    /** 詳細表示では「初回収」「回収 3 回目」「未回収」が行に出て、セトリの上に「この公演で 12 曲回収」のような要約が出ます。 — 使い方の説明 */
    val setlistCollectDetail: DisplayText get() = DisplayText.Res(R.string.help_setlist_collect_detail)
    /** 自分の回収を重ねる — できることの題 */
    val setlistCollectLabel: DisplayText get() = DisplayText.Res(R.string.help_setlist_collect_label)
    /** セトリ右上の「その他」メニューから選べます。シンプルは曲名と歌った人だけ、詳細は自分の回収まで行に出します。 — 「その他」はセトリの画面の ⋮ ボタンの読み上げ */
    val setlistDensityDetailAndroid: DisplayText get() = DisplayText.Res(R.string.help_setlist_density_detail_android)
    /** シンプル / 普通 / 詳細 の 3 つの表示 — できることの題 */
    val setlistDensityLabel: DisplayText get() = DisplayText.Res(R.string.help_setlist_density_label)
    /** 会場の舞台が無い配信だけのライブと MV 上映会は、セトリには並びますが、披露回数・いつぶり・回収には数えません。 — 使い方の説明 */
    val setlistExcludedDetail: DisplayText get() = DisplayText.Res(R.string.help_setlist_excluded_detail)
    /** 数えない公演 — できることの題 */
    val setlistExcludedLabel: DisplayText get() = DisplayText.Res(R.string.help_setlist_excluded_label)
    /** その曲が前にいつ歌われたかを出します。数えるのはその公演の時点なので、昔のライブを開くと当時の間隔が出ます。1 か月未満は「12 日ぶり」のように日数で出します。 — 使い方の説明 */
    val setlistIntervalDetail: DisplayText get() = DisplayText.Res(R.string.help_setlist_interval_detail)
    /** 「初披露」「3 年 10 か月ぶり」 — できることの題 */
    val setlistIntervalLabel: DisplayText get() = DisplayText.Res(R.string.help_setlist_interval_label)
    /** カバーや別ユニットで歌われた曲には、歌った本人にとって何回目か (オリメン 4 回目 など) を添えます。 — 使い方の説明 */
    val setlistOriginalDetail: DisplayText get() = DisplayText.Res(R.string.help_setlist_original_detail)
    /** オリメンにとって何回目か — できることの題 */
    val setlistOriginalLabel: DisplayText get() = DisplayText.Res(R.string.help_setlist_original_label)
    /** 曲ごとの「いつぶり」や自分の回収を、セトリの行で確かめられます。 — 分類の説明 */
    val setlistSummary: DisplayText get() = DisplayText.Res(R.string.help_setlist_summary)
    /** セットリストの見方 — 分類の題 */
    val setlistTitle: DisplayText get() = DisplayText.Res(R.string.help_setlist_title)
    /** マイマークで「回収済」を付けた曲だけ、または未回収だけを表示できます。 — 使い方の説明 */
    val songCollectedDetail: DisplayText get() = DisplayText.Res(R.string.help_song_collected_detail)
    /** 回収済 / 未回収で絞り込み — できることの題 */
    val songCollectedLabel: DisplayText get() = DisplayText.Res(R.string.help_song_collected_label)
    /** 曲詳細から「どのライブで何回歌われたか」を一覧表示。担当曲の披露頻度がわかります。 — 使い方の説明 */
    val songHistoryDetail: DisplayText get() = DisplayText.Res(R.string.help_song_history_detail)
    /** 歌唱履歴で深掘り — できることの題 */
    val songHistoryLabel: DisplayText get() = DisplayText.Res(R.string.help_song_history_label)
    /** 絞り込みで「KAMISABI収録曲のみ」を選ぶと収録曲だけになります。カードの所持も記録でき、収録率が分かります。 — 使い方の説明 */
    val songKamisabiDetail: DisplayText get() = DisplayText.Res(R.string.help_song_kamisabi_detail)
    /** KAMISABI の収録曲 — できることの題 */
    val songKamisabiLabel: DisplayText get() = DisplayText.Res(R.string.help_song_kamisabi_label)
    /** 曲一覧 / アルバムグリッド / シリーズグリッド を絞り込みパネルから切り替え可能。 — 使い方の説明 */
    val songModeDetail: DisplayText get() = DisplayText.Res(R.string.help_song_mode_detail)
    /** 3 つの表示モード — できることの題 */
    val songModeLabel: DisplayText get() = DisplayText.Res(R.string.help_song_mode_label)
    /** 曲名の下に、その曲についての補足が出ます。ログインすれば曲詳細から補足を書いたり直したりできます。 — 使い方の説明 */
    val songNoteDetail: DisplayText get() = DisplayText.Res(R.string.help_song_note_detail)
    /** 曲の補足 — できることの題 */
    val songNoteLabel: DisplayText get() = DisplayText.Res(R.string.help_song_note_label)
    /** 曲のアイコン群はオリジナル歌唱メンバー (ライブ歌唱者ではなく)。ユニット曲はユニット名で表示されます。 — 使い方の説明 */
    val songOriginalDetail: DisplayText get() = DisplayText.Res(R.string.help_song_original_detail)
    /** オリジナルメンバーを表示 — できることの題 */
    val songOriginalLabel: DisplayText get() = DisplayText.Res(R.string.help_song_original_label)
    /** 配信のある曲は 30 秒のプレビューを再生できます。ジャケ写も自動取得。 — 画面の文言 */
    val songPreviewDetail: DisplayText get() = DisplayText.Res(R.string.help_song_preview_detail)
    /** 試聴とジャケ写 — 画面の文言 */
    val songPreviewLabel: DisplayText get() = DisplayText.Res(R.string.help_song_preview_label)
    /** 既定はリリース日の新しい順です。件数の行にある並び替えメニューから、披露回数順などにすぐ切り替えられます。 — 使い方の説明 */
    val songSortDetail: DisplayText get() = DisplayText.Res(R.string.help_song_sort_detail)
    /** 並びはリリース日順 — できることの題 */
    val songSortLabel: DisplayText get() = DisplayText.Res(R.string.help_song_sort_label)
    /** 自分の Spotify アプリの Client ID で連携すると、曲を Spotify でフル尺で鳴らして歌詞を追いかけられます (Spotify Premium が要ります)。セトリや自分のプレイリストを Spotify に書き出すこともできます。始め方は使い方の「Spotify と連携する」に図つきで載っています。 — 画面の文言 */
    val songSpotifyDetailAndroid: DisplayText get() = DisplayText.Res(R.string.help_song_spotify_detail_android)
    /** Spotify 連携 — できることの題 */
    val songSpotifyLabel: DisplayText get() = DisplayText.Res(R.string.help_song_spotify_label)
    /** 2300曲以上を曲名・アルバム・シリーズで探索できます。 — 分類の説明 */
    val songSummary: DisplayText get() = DisplayText.Res(R.string.help_song_summary)
    /** 楽曲を探す — 分類の題 */
    val songTitle: DisplayText get() = DisplayText.Res(R.string.help_song_title)
    /** Spotify の設定を開く — ボタン */
    val spotifyOpenSettings: DisplayText get() = DisplayText.Res(R.string.help_spotify_open_settings)
    /** 自分の Spotify アプリを作って、セトリを Spotify のプレイリストに。図つきで手順を案内します。 — ヘルプの行の説明 */
    val spotifyRowDetail: DisplayText get() = DisplayText.Res(R.string.help_spotify_row_detail)
    /** アイマスのライブの記録 — Spotify の画面の図に入れる見本の値 (説明の欄) */
    val spotifySampleDescription: DisplayText get() = DisplayText.Res(R.string.help_spotify_sample_description)
    /** アイドルライブDB — Spotify の画面の図に入れる見本の値 (アプリの名前の欄) */
    val spotifySampleName: DisplayText get() = DisplayText.Res(R.string.help_spotify_sample_name)
    /** Spotify と連携する — 画面の題 */
    val spotifyTitle: DisplayText get() = DisplayText.Res(R.string.help_spotify_title)
    /** 配信ストアのデータベースに登録されていない楽曲は画像が表示されません。 — 画面の文言 */
    val supportArtworkAnswerAndroid: DisplayText get() = DisplayText.Res(R.string.help_support_artwork_answer_android)
    /** ジャケット画像が表示されない — よくある質問 */
    val supportArtworkQuestion: DisplayText get() = DisplayText.Res(R.string.help_support_artwork_question)
    /** GitHub Issue または コミュニティ機能の「修正提案」からご報告ください。確認後に反映します。 — よくある質問の答え */
    val supportDataAnswer: DisplayText get() = DisplayText.Res(R.string.help_support_data_answer)
    /** データが古い・間違っている — よくある質問 */
    val supportDataQuestion: DisplayText get() = DisplayText.Res(R.string.help_support_data_question)
    /** よくある質問 — 見出し */
    val supportFaq: DisplayText get() = DisplayText.Res(R.string.help_support_faq)
    /** フィードバック・バグ報告 — 見出し */
    val supportFeedback: DisplayText get() = DisplayText.Res(R.string.help_support_feedback)
    /** はい、本アプリは非公式のファンメイドアプリです。バンダイナムコエンターテインメント等とは一切関係ありません。 — よくある質問の答え */
    val supportOfficialAnswer: DisplayText get() = DisplayText.Res(R.string.help_support_official_answer)
    /** アプリが公式アプリではないのですか? — よくある質問 */
    val supportOfficialQuestion: DisplayText get() = DisplayText.Res(R.string.help_support_official_question)
    /** GitHub Issue で報告する — ボタン */
    val supportReport: DisplayText get() = DisplayText.Res(R.string.help_support_report)
    /** 通信環境をご確認のうえ、設定画面から「全データ同期」をお試しください。 — 画面の文言 */
    val supportSyncAnswerAndroid: DisplayText get() = DisplayText.Res(R.string.help_support_sync_answer_android)
    /** 同期に失敗する — 画面の文言 */
    val supportSyncQuestionAndroid: DisplayText get() = DisplayText.Res(R.string.help_support_sync_question_android)
    /** 曲詳細から既存のタグを付けたり、新しいタグを作って付けたりできます。 — 使い方の説明 */
    val tagAddDetail: DisplayText get() = DisplayText.Res(R.string.help_tag_add_detail)
    /** 曲にタグを付ける — できることの題 */
    val tagAddLabel: DisplayText get() = DisplayText.Res(R.string.help_tag_add_label)
    /** タグ一覧 → タグ詳細から、そのタグが付いた曲を一覧表示。「夏曲」「バラード」「神曲」など好きな切り口で検索可能。 — 使い方の説明 */
    val tagBrowseDetail: DisplayText get() = DisplayText.Res(R.string.help_tag_browse_detail)
    /** タグから曲を辿る — できることの題 */
    val tagBrowseLabel: DisplayText get() = DisplayText.Res(R.string.help_tag_browse_label)
    /** 誰でもタグの説明を書き加えられます。Wikipedia のような共同編集スタイル。 — 使い方の説明 */
    val tagDescriptionDetail: DisplayText get() = DisplayText.Res(R.string.help_tag_description_detail)
    /** タグの説明文を編集 — できることの題 */
    val tagDescriptionLabel: DisplayText get() = DisplayText.Res(R.string.help_tag_description_label)
    /** ユーザー投稿のタグで曲を自由に分類できます。 — 分類の説明 */
    val tagSummary: DisplayText get() = DisplayText.Res(R.string.help_tag_summary)
    /** 機能カテゴリ — 見出し */
    val topCategories: DisplayText get() = DisplayText.Res(R.string.help_top_categories)
    /** 特集 — 見出し */
    val topFeatured: DisplayText get() = DisplayText.Res(R.string.help_top_featured)
    /** 各カテゴリで「こんなことができる」を一覧で紹介しています。気になる項目から覗いてみてください。 — 画面の頭 */
    val topLead: DisplayText get() = DisplayText.Res(R.string.help_top_lead)
    /** アイドルライブDB の使い方 — 画面の頭 */
    val topTitle: DisplayText get() = DisplayText.Res(R.string.help_top_title)
}
