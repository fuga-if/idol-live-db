// 生成物: i18n/catalog/community.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/community.json の文言。L10n.Community から引く (iOS の L10n.Community と同じ名前)。 */
object L10nCommunity {
    /** この編集はすぐには反映されず、承認後に反映されます。 — 編集リクエストを送ったあとの説明 */
    val editRequestMessage: DisplayText get() = DisplayText.Res(R.string.community_edit_request_message)
    /** 進捗を見る — 依頼のページ (GitHub) を開くリンク */
    val editRequestProgress: DisplayText get() = DisplayText.Res(R.string.community_edit_request_progress)
    /** 編集リクエストを送信しました — 一般の利用者の編集が、承認待ちの依頼として送られたときのダイアログの題 */
    val editRequestTitle: DisplayText get() = DisplayText.Res(R.string.community_edit_request_title)
    /** この操作は利用できません。 — 編集を止められている人へのエラー */
    val editsBanned: DisplayText get() = DisplayText.Res(R.string.community_edits_banned)
    /** 誰かがデータを編集すると、ここに新着順で表示されます。 — みんなの編集・データを選ぶ画面 */
    val editsEmptyAll: DisplayText get() = DisplayText.Res(R.string.community_edits_empty_all)
    /** ライブ・楽曲・セトリを編集すると、ここに履歴が残ります。 — みんなの編集・データを選ぶ画面 */
    val editsEmptyMine: DisplayText get() = DisplayText.Res(R.string.community_edits_empty_mine)
    /** まだ編集がありません — みんなの編集・データを選ぶ画面 */
    val editsEmptyTitle: DisplayText get() = DisplayText.Res(R.string.community_edits_empty_title)
    /** みんなの編集 — 「最近の編集」の画面の切り替え。もう一方は「自分の編集」 */
    val editsEveryone: DisplayText get() = DisplayText.Res(R.string.community_edits_everyone)
    /** Good を付ける — 読み上げ */
    val editsGoodAdd: DisplayText get() = DisplayText.Res(R.string.community_edits_good_add)
    /** 、{count} 件 — Good のボタンの読み上げの後ろに足す数 — 引数: count (count) */
    fun editsGoodCountA11y(count: Int): DisplayText = DisplayText.Plural(R.plurals.community_edits_good_count_a11y, count, listOf(count))
    /** Good を取り消す — 読み上げ */
    val editsGoodRemove: DisplayText get() = DisplayText.Res(R.string.community_edits_good_remove)
    /** 変更履歴 — みんなの編集・データを選ぶ画面 */
    val editsHistory: DisplayText get() = DisplayText.Res(R.string.community_edits_history)
    /** 読み込みに失敗しました。 — エラー */
    val editsLoadFailedShort: DisplayText get() = DisplayText.Res(R.string.community_edits_load_failed_short)
    /** ログインが必要です。 — エラー */
    val editsNeedSignIn: DisplayText get() = DisplayText.Res(R.string.community_edits_need_sign_in)
    /** 編集を提案 — 編集の種類を選ぶシートを開くボタン */
    val editsPropose: DisplayText get() = DisplayText.Res(R.string.community_edits_propose)
    /** Googleでログイン — ボタン */
    val editsSignInAction: DisplayText get() = DisplayText.Res(R.string.community_edits_sign_in_action)
    /** 自分の編集履歴を見るにはログインしてください。 — ログインしていないとき */
    val editsSignInMessage: DisplayText get() = DisplayText.Res(R.string.community_edits_sign_in_message)
    /** 編集の提案や Good にはログインが必要です。 — ログインを促すダイアログの本文 */
    val editsSignInPrompt: DisplayText get() = DisplayText.Res(R.string.community_edits_sign_in_prompt)
    /** 最近の編集 — 画面の題 */
    val editsTitle: DisplayText get() = DisplayText.Res(R.string.community_edits_title)
    /** 自分の編集 — 画面の題 */
    val editsTitleMine: DisplayText get() = DisplayText.Res(R.string.community_edits_title_mine)
    /** 操作が多すぎます。しばらく待ってからお試しください。 — みんなの編集・データを選ぶ画面 */
    val editsTooMany: DisplayText get() = DisplayText.Res(R.string.community_edits_too_many)
    /** あなたの編集 — 自分が編集した記録の札 */
    val editsYours: DisplayText get() = DisplayText.Res(R.string.community_edits_yours)
    /** 追加 — 編集の内容の札 */
    val opCreate: DisplayText get() = DisplayText.Res(R.string.community_op_create)
    /** 削除 — 編集の内容の札 */
    val opDelete: DisplayText get() = DisplayText.Res(R.string.community_op_delete)
    /** 差戻し — 編集の内容の札 */
    val opRevert: DisplayText get() = DisplayText.Res(R.string.community_op_revert)
    /** セトリ更新 — 編集の内容の札 */
    val opSnapshot: DisplayText get() = DisplayText.Res(R.string.community_op_snapshot)
    /** 更新 — 編集の内容の札 */
    val opUpdate: DisplayText get() = DisplayText.Res(R.string.community_op_update)
    /** 色: {name} — みんなの編集・データを選ぶ画面 — 引数: name (string) */
    fun penlightColorA11y(name: String): DisplayText = DisplayText.Res(R.string.community_penlight_color_a11y, listOf(name))
    /** ペンライトの色を選んで投票してください。複数選択できます。 — みんなの編集・データを選ぶ画面 */
    val penlightIntro: DisplayText get() = DisplayText.Res(R.string.community_penlight_intro)
    /** 通信状況を確認して再度お試しください — みんなの編集・データを選ぶ画面 */
    val penlightLoadErrorMessage: DisplayText get() = DisplayText.Res(R.string.community_penlight_load_error_message)
    /** カラーを取得できません — みんなの編集・データを選ぶ画面 */
    val penlightLoadErrorTitle: DisplayText get() = DisplayText.Res(R.string.community_penlight_load_error_title)
    /** 読み込み中… — みんなの編集・データを選ぶ画面 */
    val penlightLoading: DisplayText get() = DisplayText.Res(R.string.community_penlight_loading)
    /** カラーを選択 — みんなの編集・データを選ぶ画面 */
    val penlightPick: DisplayText get() = DisplayText.Res(R.string.community_penlight_pick)
    /** ペンライトカラーを投票 — みんなの編集・データを選ぶ画面 */
    val penlightTitle: DisplayText get() = DisplayText.Res(R.string.community_penlight_title)
    /** 全て — 曲タイプを絞らない */
    val pickerAll: DisplayText get() = DisplayText.Res(R.string.community_picker_all)
    /** フィルター — ボタンの読み上げ */
    val pickerFilter: DisplayText get() = DisplayText.Res(R.string.community_picker_filter)
    /** アイドル — 絞り込みの見出し・選ぶ画面の題 */
    val pickerIdol: DisplayText get() = DisplayText.Res(R.string.community_picker_idol)
    /** 見つかりません — みんなの編集・データを選ぶ画面 */
    val pickerNoResults: DisplayText get() = DisplayText.Res(R.string.community_picker_no_results)
    /** 「{query}」に一致する公演がありません — みんなの編集・データを選ぶ画面 — 引数: query (string) */
    fun pickerNoShow(query: String): DisplayText = DisplayText.Res(R.string.community_picker_no_show, listOf(query))
    /** 「{query}」に一致する楽曲がありません — みんなの編集・データを選ぶ画面 — 引数: query (string) */
    fun pickerNoSong(query: String): DisplayText = DisplayText.Res(R.string.community_picker_no_song, listOf(query))
    /** 選択なし — みんなの編集・データを選ぶ画面 */
    val pickerNone: DisplayText get() = DisplayText.Res(R.string.community_picker_none)
    /** 公演名・イベント名で検索 — みんなの編集・データを選ぶ画面 */
    val pickerShowPrompt: DisplayText get() = DisplayText.Res(R.string.community_picker_show_prompt)
    /** 最近の公演がここに表示されます — 公演を選ぶシートの、検索する前の空の表示 */
    val pickerShowRecent: DisplayText get() = DisplayText.Res(R.string.community_picker_show_recent)
    /** 公演を選択 — みんなの編集・データを選ぶ画面 */
    val pickerShowTitle: DisplayText get() = DisplayText.Res(R.string.community_picker_show_title)
    /** 曲名で検索 — みんなの編集・データを選ぶ画面 */
    val pickerSongPrompt: DisplayText get() = DisplayText.Res(R.string.community_picker_song_prompt)
    /** まだ登録されていないライブ・イベントを作る — 「ライブを追加」の下の説明 */
    val proposeEventDetail: DisplayText get() = DisplayText.Res(R.string.community_propose_event_detail)
    /** 既存の楽曲・アイドル・ライブの修正、公演の追加は、それぞれの詳細画面から行えます。 — 編集の種類の一覧の下の説明 */
    val proposeFooter: DisplayText get() = DisplayText.Res(R.string.community_propose_footer)
    /** 公演の楽曲・出演者の追加/修正/削除 — 「セトリを編集」の下の説明 */
    val proposeSetlistDetail: DisplayText get() = DisplayText.Res(R.string.community_propose_setlist_detail)
    /** まだ登録されていない楽曲を作る — 「曲を追加」の下の説明 */
    val proposeSongDetail: DisplayText get() = DisplayText.Res(R.string.community_propose_song_detail)
    /** 編集の種類を選択 — シートの題 */
    val proposeTitle: DisplayText get() = DisplayText.Res(R.string.community_propose_title)
    /** ライブ・イベント — 編集したデータの種類 */
    val recordEvent: DisplayText get() = DisplayText.Res(R.string.community_record_event)
    /** セットリスト — 編集したデータの種類 */
    val recordSetlist: DisplayText get() = DisplayText.Res(R.string.community_record_setlist)
    /** セトリ出演者 — 編集したデータの種類 */
    val recordSetlistPerformer: DisplayText get() = DisplayText.Res(R.string.community_record_setlist_performer)
    /** 公演 — 編集したデータの種類 */
    val recordShow: DisplayText get() = DisplayText.Res(R.string.community_record_show)
    /** 出演キャスト — 編集したデータの種類 */
    val recordShowCast: DisplayText get() = DisplayText.Res(R.string.community_record_show_cast)
    /** 楽曲 — 編集したデータの種類 */
    val recordSong: DisplayText get() = DisplayText.Res(R.string.community_record_song)
    /** 楽曲アーティスト — 編集したデータの種類 */
    val recordSongArtist: DisplayText get() = DisplayText.Res(R.string.community_record_song_artist)
    /** コーレス (終了) — 編集したデータの種類。もう受け付けていない */
    val recordSongCall: DisplayText get() = DisplayText.Res(R.string.community_record_song_call)
    /** 履歴がありません — 1 件のデータの変更履歴 */
    val recordHistoryEmpty: DisplayText get() = DisplayText.Res(R.string.community_record_history_empty)
    /** 変更履歴の取得に失敗しました — 1 件のデータの変更履歴 */
    val recordHistoryFailed: DisplayText get() = DisplayText.Res(R.string.community_record_history_failed)
    /** (差戻し済み) — 履歴の行の札 */
    val recordHistoryReverted: DisplayText get() = DisplayText.Res(R.string.community_record_history_reverted)
}
