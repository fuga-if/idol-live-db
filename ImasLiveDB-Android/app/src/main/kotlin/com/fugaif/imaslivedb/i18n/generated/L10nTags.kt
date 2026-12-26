// 生成物: i18n/catalog/tags.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/tags.json の文言。L10n.Tags から引く (iOS の L10n.Tags と同じ名前)。 */
object L10nTags {
    /** 「{name}」タグが付きました — タグの画面 — 引数: name (string) */
    fun activityAttached(name: String): DisplayText = DisplayText.Res(R.string.tags_activity_attached, listOf(name))
    /** アイドルにタグを付けると、ここに反映されます。 — タグの画面 */
    val activityEmptyIdol: DisplayText get() = DisplayText.Res(R.string.tags_activity_empty_idol)
    /** 曲にタグを付けると、ここに反映されます。 — タグの画面 */
    val activityEmptySong: DisplayText get() = DisplayText.Res(R.string.tags_activity_empty_song)
    /** まだ動きがありません — タグの画面 */
    val activityEmptyTitle: DisplayText get() = DisplayText.Res(R.string.tags_activity_empty_title)
    /** アイドルを読み込み中 — タグの画面 */
    val activityLoadingIdol: DisplayText get() = DisplayText.Res(R.string.tags_activity_loading_idol)
    /** 曲を読み込み中 — タグの画面 */
    val activityLoadingSong: DisplayText get() = DisplayText.Res(R.string.tags_activity_loading_song)
    /** 最近つけられたタグ — タグの画面 */
    val activityRecent: DisplayText get() = DisplayText.Res(R.string.tags_activity_recent)
    /** 直近{n}件 — タグの画面。Android は桁区切りを付けずに出す — 引数: n (int) */
    fun activityRecentCountPlain(n: Int): DisplayText = DisplayText.Res(R.string.tags_activity_recent_count_plain, listOf(n))
    /** {count}件 — タグの画面 — 引数: count (count) */
    fun activityRiseCount(count: Int): DisplayText = DisplayText.Plural(R.plurals.tags_activity_rise_count, count, listOf(count))
    /** タグが急増中 — タグの画面 */
    val activityRising: DisplayText get() = DisplayText.Res(R.string.tags_activity_rising)
    /** アイドル — 切り替え (曲 / アイドル) */
    val activityTabIdol: DisplayText get() = DisplayText.Res(R.string.tags_activity_tab_idol)
    /** 曲 — 切り替え (曲 / アイドル) */
    val activityTabSong: DisplayText get() = DisplayText.Res(R.string.tags_activity_tab_song)
    /** 累計{n} — タグの画面。Android は桁区切りを付けずに出す — 引数: n (int) */
    fun activityTotalCountPlain(n: Int): DisplayText = DisplayText.Res(R.string.tags_activity_total_count_plain, listOf(n))
    /** 伸びてるタグ — タグの画面 */
    val activityTrending: DisplayText get() = DisplayText.Res(R.string.tags_activity_trending)
    /** 外せなかったものがあります — タグの画面 */
    val attachDetachFailed: DisplayText get() = DisplayText.Res(R.string.tags_attach_detach_failed)
    /** タグを付けられませんでした — タグの画面 */
    val attachFailed: DisplayText get() = DisplayText.Res(R.string.tags_attach_failed)
    /** タグを付ける — タグを付ける相手を選ぶ画面の題 */
    val attachTitle: DisplayText get() = DisplayText.Res(R.string.tags_attach_title)
    /** 元に戻す — タグの画面 */
    val attachUndo: DisplayText get() = DisplayText.Res(R.string.tags_attach_undo)
    /** 作成に失敗しました — タグの画面 */
    val createFailed: DisplayText get() = DisplayText.Res(R.string.tags_create_failed)
    /** 1日10件まで作成できます。明日試してください — タグの画面 */
    val createLimit: DisplayText get() = DisplayText.Res(R.string.tags_create_limit)
    /** タグの作成にはサインインが必要です(設定画面からサインインしてください) — ログインしていないとき */
    val createSignIn: DisplayText get() = DisplayText.Res(R.string.tags_create_sign_in)
    /** 新規タグ作成 — タグの画面 */
    val createTitle: DisplayText get() = DisplayText.Res(R.string.tags_create_title)
    /** 外す — 付いているタグを外すボタン */
    val detachAction: DisplayText get() = DisplayText.Res(R.string.tags_detach_action)
    /** 「{name}」を外しますか？ — 付いているタグを外す前の確認。name はタグ名 — 引数: name (string) */
    fun detachConfirm(name: String): DisplayText = DisplayText.Res(R.string.tags_detach_confirm, listOf(name))
    /** アイドルに付ける — このタグをアイドルに付けるボタンの読み上げ */
    val detailAttachIdol: DisplayText get() = DisplayText.Res(R.string.tags_detail_attach_idol)
    /** 曲に付ける — このタグを曲に付けるボタンの読み上げ */
    val detailAttachSong: DisplayText get() = DisplayText.Res(R.string.tags_detail_attach_song)
    /** ユニットに付ける — このタグをユニットに付けるボタンの読み上げ */
    val detailAttachUnit: DisplayText get() = DisplayText.Res(R.string.tags_detail_attach_unit)
    /** タグの説明を編集 — タグの画面 */
    val detailEdit: DisplayText get() = DisplayText.Res(R.string.tags_detail_edit)
    /** まだこのタグが付いたアイドルはいません — タグの画面 */
    val detailEmptyIdols: DisplayText get() = DisplayText.Res(R.string.tags_detail_empty_idols)
    /** まだこのタグが付いた曲はありません — タグの画面 */
    val detailEmptySongs: DisplayText get() = DisplayText.Res(R.string.tags_detail_empty_songs)
    /** まだこのタグが付いたユニットはいません — タグの画面 */
    val detailEmptyUnits: DisplayText get() = DisplayText.Res(R.string.tags_detail_empty_units)
    /** アイドルを探して付ける — タグの画面 */
    val detailFindIdol: DisplayText get() = DisplayText.Res(R.string.tags_detail_find_idol)
    /** 曲を探して付ける — タグの画面 */
    val detailFindSong: DisplayText get() = DisplayText.Res(R.string.tags_detail_find_song)
    /** ユニットを探して付ける — タグの画面 */
    val detailFindUnit: DisplayText get() = DisplayText.Res(R.string.tags_detail_find_unit)
    /** タグの説明の編集履歴 — タグの画面 */
    val detailHistory: DisplayText get() = DisplayText.Res(R.string.tags_detail_history)
    /** 「{tag}」なアイドルランキング ({n}人) — タグの詳細の一覧の見出し — 引数: tag (string), n (int) */
    fun detailRankingIdolsList(tag: String, n: Int): DisplayText = DisplayText.Res(R.string.tags_detail_ranking_idols_list, listOf(tag, n))
    /** 「{tag}」な曲ランキング ({n}曲) — タグの詳細の一覧の見出し — 引数: tag (string), n (int) */
    fun detailRankingSongsList(tag: String, n: Int): DisplayText = DisplayText.Res(R.string.tags_detail_ranking_songs_list, listOf(tag, n))
    /** 「{tag}」なユニットランキング ({n}組) — タグの詳細の一覧の見出し — 引数: tag (string), n (int) */
    fun detailRankingUnitsList(tag: String, n: Int): DisplayText = DisplayText.Res(R.string.tags_detail_ranking_units_list, listOf(tag, n))
    /** 不適切なタグを通報 — タグの画面 */
    val detailReport: DisplayText get() = DisplayText.Res(R.string.tags_detail_report)
    /** 付いたアイドル {n} — タグ詳細の切り替え (記事 / 付いたアイドル) — 引数: n (int) */
    fun detailTabIdols(n: Int): DisplayText = DisplayText.Res(R.string.tags_detail_tab_idols, listOf(n))
    /** 付いた曲 {n} — タグ詳細の切り替え (記事 / 付いた曲) — 引数: n (int) */
    fun detailTabSongs(n: Int): DisplayText = DisplayText.Res(R.string.tags_detail_tab_songs, listOf(n))
    /** 付いたユニット {n} — タグ詳細の切り替え (記事 / 付いたユニット) — 引数: n (int) */
    fun detailTabUnits(n: Int): DisplayText = DisplayText.Res(R.string.tags_detail_tab_units, listOf(n))
    /** 保存に失敗しました — タグの画面 */
    val editFailed: DisplayText get() = DisplayText.Res(R.string.tags_edit_failed)
    /** タグの編集にはサインインが必要です(設定画面からサインインしてください) — ログインしていないとき */
    val editSignIn: DisplayText get() = DisplayText.Res(R.string.tags_edit_sign_in)
    /** 「{name}」を編集 — タグの画面 — 引数: name (string) */
    fun editTitle(name: String): DisplayText = DisplayText.Res(R.string.tags_edit_title, listOf(name))
    /** タグがありません — タグの画面 */
    val filterEmpty: DisplayText get() = DisplayText.Res(R.string.tags_filter_empty)
    /** タグ名で検索 — タグの画面 */
    val filterSearch: DisplayText get() = DisplayText.Res(R.string.tags_filter_search)
    /** 選択中 ({count}) — すべてを含む曲に絞り込み — タグの画面 — 引数: count (count) */
    fun filterSelected(count: Int): DisplayText = DisplayText.Plural(R.plurals.tags_filter_selected, count, listOf(count))
    /** {n}曲 — そのタグが付いた曲の数 — 引数: n (int) */
    fun filterUses(n: Int): DisplayText = DisplayText.Res(R.string.tags_filter_uses, listOf(n))
    /** カテゴリ(任意) — カテゴリの欄の名前 (括弧は半角) */
    val formCategoryForm: DisplayText get() = DisplayText.Res(R.string.tags_form_category_form)
    /** 色(任意) — 色の欄の名前 (括弧は半角) */
    val formColorForm: DisplayText get() = DisplayText.Res(R.string.tags_form_color_form)
    /** 説明文(任意) — 説明文の欄の名前と薄い字 (括弧は半角) */
    val formDescriptionForm: DisplayText get() = DisplayText.Res(R.string.tags_form_description_form)
    /** 説明文 — タグの説明文を直す欄の名前と薄い字 */
    val formDescriptionPlain: DisplayText get() = DisplayText.Res(R.string.tags_form_description_plain)
    /** タグ名(1〜{limit}文字) — タグ名の欄の名前 — 引数: limit (int) */
    fun formNameLimit(limit: Int): DisplayText = DisplayText.Res(R.string.tags_form_name_limit, listOf(limit))
    /** 編集履歴はありません — タグの画面 */
    val historyEmpty: DisplayText get() = DisplayText.Res(R.string.tags_history_empty)
    /** (説明なし) — 編集履歴の行。説明文が空のとき (括弧は半角) */
    val historyNoDescriptionRow: DisplayText get() = DisplayText.Res(R.string.tags_history_no_description_row)
    /** 編集履歴 — タグの画面 */
    val historyTitle: DisplayText get() = DisplayText.Res(R.string.tags_history_title)
    /** タグはまだありません — タグの画面 */
    val listEmptyTitle: DisplayText get() = DisplayText.Res(R.string.tags_list_empty_title)
    /** カテゴリで絞り込み — タグ一覧の右上のボタン */
    val listFilterCategory: DisplayText get() = DisplayText.Res(R.string.tags_list_filter_category)
    /** カテゴリ別 — 見せ方の切り替え */
    val listLayoutCategory: DisplayText get() = DisplayText.Res(R.string.tags_list_layout_category)
    /** 一覧 — 見せ方の切り替え */
    val listLayoutFlat: DisplayText get() = DisplayText.Res(R.string.tags_list_layout_flat)
    /** タグ名で絞り込み — タグの画面 */
    val listNameFilter: DisplayText get() = DisplayText.Res(R.string.tags_list_name_filter)
    /** 「{query}」に一致するタグがありません — タグの画面 — 引数: query (string) */
    fun listNoMatchMessage(query: String): DisplayText = DisplayText.Res(R.string.tags_list_no_match_message, listOf(query))
    /** タグ: {name} — タグの画面 — 引数: name (string) */
    fun listRowA11y(name: String): DisplayText = DisplayText.Res(R.string.tags_list_row_a11y, listOf(name))
    /** 並び順 — タグの画面 */
    val listSort: DisplayText get() = DisplayText.Res(R.string.tags_list_sort)
    /** 名前 — 並び順 */
    val listSortName: DisplayText get() = DisplayText.Res(R.string.tags_list_sort_name)
    /** 人気 — 並び順 */
    val listSortPopular: DisplayText get() = DisplayText.Res(R.string.tags_list_sort_popular)
    /** 新着 — 並び順 */
    val listSortRecent: DisplayText get() = DisplayText.Res(R.string.tags_list_sort_recent)
    /** タグ — タグの画面 */
    val listTitle: DisplayText get() = DisplayText.Res(R.string.tags_list_title)
    /** 候補 — 検索に合ったタグ */
    val pickerCandidates: DisplayText get() = DisplayText.Res(R.string.tags_picker_candidates)
    /** 色やカテゴリを付けて新規作成 — タグの画面 */
    val pickerCreateFull: DisplayText get() = DisplayText.Res(R.string.tags_picker_create_full)
    /** 「{name}」を作成 — 検索した言葉で新しいタグを作る — 引数: name (string) */
    fun pickerCreateNamed(name: String): DisplayText = DisplayText.Res(R.string.tags_picker_create_named, listOf(name))
    /** タグの追加に失敗しました — タグの画面 */
    val pickerFailed: DisplayText get() = DisplayText.Res(R.string.tags_picker_failed)
    /** タグが見つかりません — タグの画面 */
    val pickerNoResults: DisplayText get() = DisplayText.Res(R.string.tags_picker_no_results)
    /** よく使われるタグ — タグの画面 */
    val pickerPopular: DisplayText get() = DisplayText.Res(R.string.tags_picker_popular)
    /** タグを検索 / 新規作成 — タグの画面 */
    val pickerSearch: DisplayText get() = DisplayText.Res(R.string.tags_picker_search)
    /** タグの追加にはサインインが必要です(設定画面からサインインしてください) — ログインしていないとき */
    val pickerSignIn: DisplayText get() = DisplayText.Res(R.string.tags_picker_sign_in)
    /** タグを追加 — タグの画面 */
    val pickerTitle: DisplayText get() = DisplayText.Res(R.string.tags_picker_title)
    /** 通報する — タグの画面 */
    val reportAction: DisplayText get() = DisplayText.Res(R.string.tags_report_action)
    /** ご報告ありがとうございます。内容を確認します。 — タグの画面 */
    val reportDoneMessage: DisplayText get() = DisplayText.Res(R.string.tags_report_done_message)
    /** 通報しました — タグの画面 */
    val reportDoneTitle: DisplayText get() = DisplayText.Res(R.string.tags_report_done_title)
    /** 通報に失敗しました。しばらくしてからお試しください。 — タグの通報に失敗したとき */
    val reportErrorFailed: DisplayText get() = DisplayText.Res(R.string.tags_report_error_failed)
    /** 通報エラー — タグの画面 */
    val reportErrorTitle: DisplayText get() = DisplayText.Res(R.string.tags_report_error_title)
    /** 不適切なコンテンツとして通報します — タグの画面 */
    val reportMessage: DisplayText get() = DisplayText.Res(R.string.tags_report_message)
    /** タグを通報 — タグの画面 */
    val reportTitle: DisplayText get() = DisplayText.Res(R.string.tags_report_title)
    /** この操作は制限されています。 — 投稿を止められている利用者がタグを作る・直すとき */
    val restricted: DisplayText get() = DisplayText.Res(R.string.tags_restricted)
    /** 文字 — 入力欄の「N / 上限」の後に付ける単位 */
    val unitChars: DisplayText get() = DisplayText.Res(R.string.tags_unit_chars)
    /** 票 — 票数の数字のすぐ後ろに付く単位 */
    val unitVotes: DisplayText get() = DisplayText.Res(R.string.tags_unit_votes)
}
