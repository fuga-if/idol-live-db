// 生成物: i18n/catalog/assistant.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/assistant.json の文言。L10n.Assistant から引く (iOS の L10n.Assistant と同じ名前)。 */
object L10nAssistant {
    /** 済み — 操作の状態 */
    val actionsDone: DisplayText get() = DisplayText.Res(R.string.assistant_actions_done)
    /** Web や X を読んだ番の操作は、初めは 1 つも選んでいません。頼んだものだけ選んでください。 — ChatGPT とつなぐ機能の画面 */
    val actionsExternalNote: DisplayText get() = DisplayText.Res(R.string.assistant_actions_external_note)
    /** 失敗 — 操作の状態 */
    val actionsFailed: DisplayText get() = DisplayText.Res(R.string.assistant_actions_failed)
    /** 未実行 — 操作の状態 */
    val actionsNotRun: DisplayText get() = DisplayText.Res(R.string.assistant_actions_not_run)
    /** 頼んだこと — 履歴から開いた会話の操作の見出し */
    val actionsPast: DisplayText get() = DisplayText.Res(R.string.assistant_actions_past)
    /** 読み直した会話の操作は、ここからは実行できません。やるなら、もう一度頼んでください。 — ChatGPT とつなぐ機能の画面 */
    val actionsPastNote: DisplayText get() = DisplayText.Res(R.string.assistant_actions_past_note)
    /** 端末 — 操作がどこに効くか (この端末の中だけ) */
    val actionsReachDevice: DisplayText get() = DisplayText.Res(R.string.assistant_actions_reach_device)
    /** 表示 — 操作がどこに効くか (画面を開くだけ) */
    val actionsReachScreen: DisplayText get() = DisplayText.Res(R.string.assistant_actions_reach_screen)
    /** サーバ — 操作がどこに効くか (サーバに送る) */
    val actionsReachServer: DisplayText get() = DisplayText.Res(R.string.assistant_actions_reach_server)
    /** {count} 件の操作は、データベースで確かめられなかったので外しました。 — ChatGPT とつなぐ機能の画面 — 引数: count (count) */
    fun actionsRejected(count: Int): DisplayText = DisplayText.Plural(R.plurals.assistant_actions_rejected, count, listOf(count))
    /** 選んだ {count} 件を実行する — ボタン — 引数: count (count) */
    fun actionsRun(count: Int): DisplayText = DisplayText.Plural(R.plurals.assistant_actions_run, count, listOf(count))
    /** 「サーバ」と付いたものは送信され、数が他の人にも見えます。やるものだけ選んでください。 — 「サーバ」は assistant.actions.reach.server */
    val actionsServerNote: DisplayText get() = DisplayText.Res(R.string.assistant_actions_server_note)
    /** これからやること — ChatGPT に頼んだ操作の一覧の見出し */
    val actionsTitle: DisplayText get() = DisplayText.Res(R.string.assistant_actions_title)
    /** 外す・消す・置き換える・もう入っていそうな操作は、初めは選ばれていません。 — ChatGPT とつなぐ機能の画面 */
    val actionsUnselectedNote: DisplayText get() = DisplayText.Res(R.string.assistant_actions_unselected_note)
    /** 画像を添える — 読み上げ */
    val attachA11y: DisplayText get() = DisplayText.Res(R.string.assistant_attach_a11y)
    /** 貼り付ける — メニュー */
    val attachPaste: DisplayText get() = DisplayText.Res(R.string.assistant_attach_paste)
    /** 写真を選ぶ — メニュー */
    val attachPhoto: DisplayText get() = DisplayText.Res(R.string.assistant_attach_photo)
    /** 選んだ画像は、あなたの ChatGPT のアカウントに送られます。 — ChatGPT とつなぐ機能の画面 */
    val callSheetCautionAccount: DisplayText get() = DisplayText.Res(R.string.assistant_call_sheet_caution_account)
    /** 歌詞は、歌詞カードと見比べて直してから投稿してください (投稿ガイドラインは変わりません)。 — ChatGPT とつなぐ機能の画面 */
    val callSheetCautionLyrics: DisplayText get() = DisplayText.Res(R.string.assistant_call_sheet_caution_lyrics)
    /** 自分で作ったコール表か、作った人が使ってよいと言っているものだけを選んでください。 — ChatGPT とつなぐ機能の画面 */
    val callSheetCautionRights: DisplayText get() = DisplayText.Res(R.string.assistant_call_sheet_caution_rights)
    /** 読んだ中身 — 見出し */
    val callSheetContents: DisplayText get() = DisplayText.Res(R.string.assistant_call_sheet_contents)
    /** 確かめられなかった行 — 読み上げ */
    val callSheetDoubtfulA11y: DisplayText get() = DisplayText.Res(R.string.assistant_call_sheet_doubtful_a11y)
    /** 印の付いた {count} 行は、端末の文字認識で同じ字を確かめられませんでした。歌詞の下書きには入れません。 — ChatGPT とつなぐ機能の画面 — 引数: count (count) */
    fun callSheetDoubtfulLyrics(count: Int): DisplayText = DisplayText.Plural(R.plurals.assistant_call_sheet_doubtful_lyrics, count, listOf(count))
    /** 読み取れませんでした — 失敗の題 */
    val callSheetFailed: DisplayText get() = DisplayText.Res(R.string.assistant_call_sheet_failed)
    /** コール表の画像を ChatGPT に書き写してもらい、歌詞の下書きを作ります。できるのは下書きまでで、送る前にあなたが確かめます。 — 画像を選ぶ前の説明 */
    val callSheetIntroLyricsOnly: DisplayText get() = DisplayText.Res(R.string.assistant_call_sheet_intro_lyrics_only)
    /** マイページで ChatGPT とつなぐと使えます。 — ChatGPT とつなぐ機能の画面 */
    val callSheetNeedConnect: DisplayText get() = DisplayText.Res(R.string.assistant_call_sheet_need_connect)
    /** 確かめられた行が無いので、歌詞の下書きは作れません。字がはっきり写った画像で試してください。 — ChatGPT とつなぐ機能の画面 */
    val callSheetNoneUsable: DisplayText get() = DisplayText.Res(R.string.assistant_call_sheet_none_usable)
    /** 画像を開けませんでした — 失敗の文 */
    val callSheetOpenFailed: DisplayText get() = DisplayText.Res(R.string.assistant_call_sheet_open_failed)
    /** 画像を開いています… — 待つ間の表示 */
    val callSheetOpening: DisplayText get() = DisplayText.Res(R.string.assistant_call_sheet_opening)
    /** 確かめられた {count} 行だけを入れます。残りは歌詞カードを見て足してください。 — ChatGPT とつなぐ機能の画面 — 引数: count (count) */
    fun callSheetPartial(count: Int): DisplayText = DisplayText.Plural(R.plurals.assistant_call_sheet_partial, count, listOf(count))
    /** 画像を選ぶ — ボタン */
    val callSheetPick: DisplayText get() = DisplayText.Res(R.string.assistant_call_sheet_pick)
    /** 歌詞 {lines} 行・コール {calls} 件を読みました。 — ChatGPT とつなぐ機能の画面 — 引数: lines (int), calls (int) */
    fun callSheetRead(lines: Int, calls: Int): DisplayText = DisplayText.Res(R.string.assistant_call_sheet_read, listOf(lines, calls))
    /** 別の画像で読み直す — ボタン */
    val callSheetReread: DisplayText get() = DisplayText.Res(R.string.assistant_call_sheet_reread)
    /** コール表から下書き — 画面の題 */
    val callSheetTitle: DisplayText get() = DisplayText.Res(R.string.assistant_call_sheet_title)
    /** 端末の文字認識で字を拾えなかったので、読んだ中身を確かめられていません。 — ChatGPT とつなぐ機能の画面 */
    val callSheetUnchecked: DisplayText get() = DisplayText.Res(R.string.assistant_call_sheet_unchecked)
    /** 歌詞の投稿に入れる — ボタン */
    val callSheetUseLyrics: DisplayText get() = DisplayText.Res(R.string.assistant_call_sheet_use_lyrics)
    /** 答えられませんでした — 失敗の題 */
    val chatFailed: DisplayText get() = DisplayText.Res(R.string.assistant_chat_failed)
    /** データベースを引いて質問に答えます。参加の記録・お気に入り・プレイリスト・収支など、アプリの中で自分でできる操作も頼めます。頼んだ操作は一覧で確かめてから実行します。歌詞やコールのように人が書くものは、その画面を開くところまでです。あなたの記録 (参加・お気に入り・担当・収支など) は、訊かれたことに答えるのに要るときだけ ChatGPT に送ります。 — ChatGPT とつなぐ機能の画面 */
    val chatFooter: DisplayText get() = DisplayText.Res(R.string.assistant_chat_footer)
    /** 画像 {count} 枚を添えました (画像は残していません)。 — 履歴から開いた会話 — 引数: count (count) */
    fun chatImagesAttached(count: Int): DisplayText = DisplayText.Plural(R.plurals.assistant_chat_images_attached, count, listOf(count))
    /** 新しい会話 — ボタンの読み上げ */
    val chatNew: DisplayText get() = DisplayText.Res(R.string.assistant_chat_new)
    /** 答えはデータベースを引いて作ります。頼んだ操作は、一覧で確かめて押すまで実行しません。 — ChatGPT とつなぐ機能の画面 */
    val chatNote: DisplayText get() = DisplayText.Res(R.string.assistant_chat_note)
    /** チャットを開く — ボタン */
    val chatOpen: DisplayText get() = DisplayText.Res(R.string.assistant_chat_open)
    /** 聞きたいこと・やってほしいこと — 入力欄の案内 */
    val chatPrompt: DisplayText get() = DisplayText.Res(R.string.assistant_chat_prompt)
    /** 考えています… — 返事を待つ間 */
    val chatThinking: DisplayText get() = DisplayText.Res(R.string.assistant_chat_thinking)
    /** ChatGPT アカウント — メールアドレスが取れないときの名前 */
    val connectAccount: DisplayText get() = DisplayText.Res(R.string.assistant_connect_account)
    /** ChatGPT プランの利用を許可する — ボタン */
    val connectAllowPlan: DisplayText get() = DisplayText.Res(R.string.assistant_connect_allow_plan)
    /** ログインをやめる — ボタン */
    val connectCancelSignIn: DisplayText get() = DisplayText.Res(R.string.assistant_connect_cancel_sign_in)
    /** 連携中 — 状態 */
    val connectConnected: DisplayText get() = DisplayText.Res(R.string.assistant_connect_connected)
    /** 連携を解除 — ボタン */
    val connectDisconnect: DisplayText get() = DisplayText.Res(R.string.assistant_connect_disconnect)
    /** 解除する — 確かめのボタン */
    val connectDisconnectAction: DisplayText get() = DisplayText.Res(R.string.assistant_connect_disconnect_action)
    /** ChatGPT との連携を解除しますか？ — 確かめの題 */
    val connectDisconnectConfirm: DisplayText get() = DisplayText.Res(R.string.assistant_connect_disconnect_confirm)
    /** ChatGPT とつなげませんでした — 失敗の題 */
    val connectFailed: DisplayText get() = DisplayText.Res(R.string.assistant_connect_failed)
    /** ChatGPT とつなぐと、「去年の合同ライブに出たシャニマスのアイドル」のような文で探せるようになります。 — ChatGPT とつなぐ機能の画面 */
    val connectLead: DisplayText get() = DisplayText.Res(R.string.assistant_connect_lead)
    /** モデル — ChatGPT のモデルを選ぶ行 */
    val connectModel: DisplayText get() = DisplayText.Res(R.string.assistant_connect_model)
    /** ChatGPT の設定を開く — ボタン */
    val connectOpenSettings: DisplayText get() = DisplayText.Res(R.string.assistant_connect_open_settings)
    /** 別のアカウントでログイン — ボタン */
    val connectOtherAccount: DisplayText get() = DisplayText.Res(R.string.assistant_connect_other_account)
    /** プランの利用が許可されていません — 状態 */
    val connectPlanDenied: DisplayText get() = DisplayText.Res(R.string.assistant_connect_plan_denied)
    /** ライブ前の「予習 DJ」で、注文どおりに曲を並べて語りを付けてもらえます。 — ChatGPT とつなぐ機能の画面 */
    val connectPointDj: DisplayText get() = DisplayText.Res(R.string.assistant_connect_point_dj)
    /** ChatGPT Plus か Pro のアカウントが要ります。 — ChatGPT とつなぐ機能の画面 */
    val connectPointPlan: DisplayText get() = DisplayText.Res(R.string.assistant_connect_point_plan)
    /** 料金は ChatGPT のプランに含まれます。このアプリからの請求はありません。 — ChatGPT とつなぐ機能の画面 */
    val connectPointPrice: DisplayText get() = DisplayText.Res(R.string.assistant_connect_point_price)
    /** ログインの情報はこの端末の中にだけ保存します。 — ChatGPT とつなぐ機能の画面 */
    val connectPointPrivacy: DisplayText get() = DisplayText.Res(R.string.assistant_connect_point_privacy)
    /** ChatGPT 側の解除は確認できませんでした。ChatGPT の設定から連携を外せます。 — ChatGPT とつなぐ機能の画面 */
    val connectRevokeUnknown: DisplayText get() = DisplayText.Res(R.string.assistant_connect_revoke_unknown)
    /** 文で探せるようになります — 設定の行の説明 (つなぐ前) */
    val connectRowOff: DisplayText get() = DisplayText.Res(R.string.assistant_connect_row_off)
    /** 文で探せます — 設定の行の説明 (つないだあと) */
    val connectRowOn: DisplayText get() = DisplayText.Res(R.string.assistant_connect_row_on)
    /** つなぐ — 見出し */
    val connectSection: DisplayText get() = DisplayText.Res(R.string.assistant_connect_section)
    /** ブラウザで ChatGPT にログインして許可すると、自動でアプリに戻ります。 — ChatGPT とつなぐ機能の画面 */
    val connectSectionFooter: DisplayText get() = DisplayText.Res(R.string.assistant_connect_section_footer)
    /** ChatGPT でログイン — ボタン */
    val connectSignIn: DisplayText get() = DisplayText.Res(R.string.assistant_connect_sign_in)
    /** ChatGPT とつなぐ — 設定の行。ほかの文でもこの名前で呼ぶ */
    val connectTitle: DisplayText get() = DisplayText.Res(R.string.assistant_connect_title)
    /** 探すたび・話すたびに ChatGPT のプランの利用量を使います。このアプリからの請求はありません。 — ChatGPT とつなぐ機能の画面 */
    val connectUsageFooter: DisplayText get() = DisplayText.Res(R.string.assistant_connect_usage_footer)
    /** {count}件 — 件数 — 引数: count (count) */
    fun count(count: Int): DisplayText = DisplayText.Plural(R.plurals.assistant_count, count, listOf(count))
    /** 語りを付けてもらう — ボタン */
    val djAddTalk: DisplayText get() = DisplayText.Res(R.string.assistant_dj_add_talk)
    /** DJ に頼む — 見出し */
    val djAskSection: DisplayText get() = DisplayText.Res(R.string.assistant_dj_ask_section)
    /** {count}曲 — 流れの区切りごとの曲の数 — 引数: count (count) */
    fun djGroupCount(count: Int): DisplayText = DisplayText.Plural(R.plurals.assistant_dj_group_count, count, listOf(count))
    /** 読み込めませんでした — 失敗の題 */
    val djLoadFailed: DisplayText get() = DisplayText.Res(R.string.assistant_dj_load_failed)
    /** 語りは ChatGPT が書いています。事実と違うことがあります。 — ChatGPT とつなぐ機能の画面 */
    val djModelNote: DisplayText get() = DisplayText.Res(R.string.assistant_dj_model_note)
    /** マイページで ChatGPT とつなぐと、注文どおりに組み直して 1 曲ごとの語りが付きます。 — ChatGPT とつなぐ機能の画面 */
    val djNeedConnect: DisplayText get() = DisplayText.Res(R.string.assistant_dj_need_connect)
    /** 注文 (無くても頼めます) — 入力欄のヒント */
    val djOrderField: DisplayText get() = DisplayText.Res(R.string.assistant_dj_order_field)
    /** 流す — ボタン */
    val djPlay: DisplayText get() = DisplayText.Res(R.string.assistant_dj_play)
    /** 再生中 — 曲の状態 */
    val djPlaying: DisplayText get() = DisplayText.Res(R.string.assistant_dj_playing)
    /** 組み直してもらう — ボタン */
    val djRebuild: DisplayText get() = DisplayText.Res(R.string.assistant_dj_rebuild)
    /** プレイリストに保存 — ボタン */
    val djSave: DisplayText get() = DisplayText.Res(R.string.assistant_dj_save)
    /** 保存できませんでした。{reason} — reason は OS のエラー文 — 引数: reason (string) */
    fun djSaveFailed(reason: String): DisplayText = DisplayText.Res(R.string.assistant_dj_save_failed, listOf(reason))
    /** プレイリスト「{title}」に保存しました。 — ChatGPT とつなぐ機能の画面 — 引数: title (string) */
    fun djSaved(title: String): DisplayText = DisplayText.Res(R.string.assistant_dj_saved, listOf(title))
    /** Apple Music で聴けない {count} 曲は飛ばします。 — ChatGPT とつなぐ機能の画面 — 引数: count (count) */
    fun djSkips(count: Int): DisplayText = DisplayText.Plural(R.plurals.assistant_dj_skips, count, listOf(count))
    /** 流れを考えています… — 返事を待つ間 */
    val djThinking: DisplayText get() = DisplayText.Res(R.string.assistant_dj_thinking)
    /** 予習 DJ — 画面の題。ライブ前に公演の曲を並べて流す機能 */
    val djTitle: DisplayText get() = DisplayText.Res(R.string.assistant_dj_title)
    /** セトリが無く、予測もできない公演です — 空の画面の説明 */
    val djUnavailableMessage: DisplayText get() = DisplayText.Res(R.string.assistant_dj_unavailable_message)
    /** この公演の流れは組めません — 空の画面の題 */
    val djUnavailableTitle: DisplayText get() = DisplayText.Res(R.string.assistant_dj_unavailable_title)
    /** 聴けない — 曲の状態 */
    val djUnplayable: DisplayText get() = DisplayText.Res(R.string.assistant_dj_unplayable)
    /** たとえば — 例の見出し */
    val examples: DisplayText get() = DisplayText.Res(R.string.assistant_examples)
    /** すべて消す — ボタン */
    val historyDeleteAll: DisplayText get() = DisplayText.Res(R.string.assistant_history_delete_all)
    /** これまでの会話をすべて消しますか？ — 確かめの題 */
    val historyDeleteConfirm: DisplayText get() = DisplayText.Res(R.string.assistant_history_delete_confirm)
    /** 送った会話は、この端末の中に残ります — 空の画面の説明 */
    val historyEmptyMessage: DisplayText get() = DisplayText.Res(R.string.assistant_history_empty_message)
    /** まだ会話がありません — 空の画面の題 */
    val historyEmptyTitle: DisplayText get() = DisplayText.Res(R.string.assistant_history_empty_title)
    /** 会話はこの端末の中にだけ残ります (バックアップにも入れません)。添えた画像は残しません。行を左に引くと消せます。 — 会話の履歴の一覧の下の説明 */
    val historyFooterSwipe: DisplayText get() = DisplayText.Res(R.string.assistant_history_footer_swipe)
    /** これまでの会話 — 見出し */
    val historySection: DisplayText get() = DisplayText.Res(R.string.assistant_history_section)
    /** {date}・{turns} 往復 — 会話の日時とやり取りの回数 — 引数: date (string), turns (int) */
    fun historySubtitle(date: String, turns: Int): DisplayText = DisplayText.Res(R.string.assistant_history_subtitle, listOf(date, turns))
    /** 会話の履歴 — 画面の題・ボタンの読み上げ */
    val historyTitle: DisplayText get() = DisplayText.Res(R.string.assistant_history_title)
    /** マイページの「ChatGPT とつなぐ」から、ChatGPT Plus / Pro のアカウントでログインしてください — 空の画面の説明。「ChatGPT とつなぐ」は assistant.connect.title */
    val needConnectMessage: DisplayText get() = DisplayText.Res(R.string.assistant_need_connect_message)
    /** ChatGPT とつなぐと使えます — 空の画面の題 */
    val needConnectTitle: DisplayText get() = DisplayText.Res(R.string.assistant_need_connect_title)
    /** 続けて流す — ボタン */
    val playAll: DisplayText get() = DisplayText.Res(R.string.assistant_play_all)
    /** もう一度 — ボタン */
    val retry: DisplayText get() = DisplayText.Res(R.string.assistant_retry)
    /** 一覧の札と、札にできなかった語も渡しました — 一覧で絞っていた条件の札 */
    val searchContext: DisplayText get() = DisplayText.Res(R.string.assistant_search_context)
    /** 見つかりませんでした — 当てはまるものが無いとき */
    val searchEmptyTitle: DisplayText get() = DisplayText.Res(R.string.assistant_search_empty_title)
    /** ライブ — 見つかったライブの見出し */
    val searchEvents: DisplayText get() = DisplayText.Res(R.string.assistant_search_events)
    /** 探せませんでした — 失敗の題 */
    val searchFailed: DisplayText get() = DisplayText.Res(R.string.assistant_search_failed)
    /** 続けて聞く — 入力欄の案内 */
    val searchFollowUp: DisplayText get() = DisplayText.Res(R.string.assistant_search_follow_up)
    /** 続けて聞く（例: {example}） — 入力欄の案内 — 引数: example (string) */
    fun searchFollowUpExample(example: String): DisplayText = DisplayText.Res(R.string.assistant_search_follow_up_example, listOf(example))
    /** 曲・アイドル・ライブの一覧の検索欄に文を打つと、「文で探す」が出ます。出てくるのはデータベースにあるものだけです。ライブのセトリ画面の「その他」メニューにある「予習 DJ」では、注文を聞いて曲を並べ、1 曲ごとの語りを付けます。 — ChatGPT の設定の画面の説明 */
    val searchFooterMenu: DisplayText get() = DisplayText.Res(R.string.assistant_search_footer_menu)
    /** 言い方を変えるか、文を短くして試してください — ChatGPT とつなぐ機能の画面 */
    val searchHint: DisplayText get() = DisplayText.Res(R.string.assistant_search_hint)
    /** {count}人 — アイドルの数 — 引数: count (count) */
    fun searchIdolCount(count: Int): DisplayText = DisplayText.Plural(R.plurals.assistant_search_idol_count, count, listOf(count))
    /** アイドル — 見つかったアイドルの見出し */
    val searchIdols: DisplayText get() = DisplayText.Res(R.string.assistant_search_idols)
    /** 探しています… — 探している間の表示 */
    val searchSearching: DisplayText get() = DisplayText.Res(R.string.assistant_search_searching)
    /** 一覧で見る — ボタン */
    val searchShowInList: DisplayText get() = DisplayText.Res(R.string.assistant_search_show_in_list)
    /** 一覧で見る＝この条件を札にして楽曲一覧に戻る — ボタンの説明 */
    val searchShowInListNote: DisplayText get() = DisplayText.Res(R.string.assistant_search_show_in_list_note)
    /** {count}曲 — 見つかった曲の数 — 引数: count (count) */
    fun searchSongCount(count: Int): DisplayText = DisplayText.Plural(R.plurals.assistant_search_song_count, count, listOf(count))
    /** 文で探す — 機能の名前 */
    val searchTitle: DisplayText get() = DisplayText.Res(R.string.assistant_search_title)
    /** うまく探せませんでした — 文の意味を読み取れなかったとき */
    val searchUnreadableTitle: DisplayText get() = DisplayText.Res(R.string.assistant_search_unreadable_title)
    /** やめる — 途中の操作をやめるボタン */
    val stop: DisplayText get() = DisplayText.Res(R.string.assistant_stop)
    /** チャットをタブバーに入れる — ボタン */
    val tabAdd: DisplayText get() = DisplayText.Res(R.string.assistant_tab_add)
    /** 空いている枠に入れる — ボタン */
    val tabAddEmpty: DisplayText get() = DisplayText.Res(R.string.assistant_tab_add_empty)
    /** タブバーに置けるのは 5 つまでです。入れ替えた画面は、プロデュースの「そのほか」から開けます。あとで設定の「タブバー」で変えられます。 — 確かめの説明 */
    val tabConfirmMessage: DisplayText get() = DisplayText.Res(R.string.assistant_tab_confirm_message)
    /** チャットをタブバーに入れますか？ — 確かめの題 */
    val tabConfirmTitle: DisplayText get() = DisplayText.Res(R.string.assistant_tab_confirm_title)
    /** 「{tab}」と入れ替える — ボタン。tab は今タブバーにある画面の名前 — 引数: tab (string) */
    fun tabReplace(tab: String): DisplayText = DisplayText.Res(R.string.assistant_tab_replace, listOf(tab))
    /** 入れない — ボタン */
    val tabSkip: DisplayText get() = DisplayText.Res(R.string.assistant_tab_skip)
}
