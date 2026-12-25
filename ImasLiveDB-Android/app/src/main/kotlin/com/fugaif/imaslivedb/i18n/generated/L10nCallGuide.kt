// 生成物: i18n/catalog/call_guide.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/call_guide.json の文言。L10n.CallGuide から引く (iOS の L10n.CallGuide と同じ名前)。 */
object L10nCallGuide {
    /** 歌詞の行ごとに「ここでこう叫ぶ」を書き込むのがコールガイドです。歌詞タブから直接付けられます。 — コールガイドのまとめの画面 */
    val about: DisplayText get() = DisplayText.Res(R.string.call_guide_about)
    /** {time}時点の情報です (最大 30 分ほど遅れます)。 — time は「3分前」のような書式済みの時刻 — 引数: time (string) */
    fun asOf(time: String): DisplayText = DisplayText.Res(R.string.call_guide_as_of, listOf(time))
    /** {count} 曲は、この端末の曲一覧に出ない曲 (別バージョン等) のため表示していません。 — コールガイドのまとめの画面 — 引数: count (count) */
    fun dropped(count: Int): DisplayText = DisplayText.Plural(R.plurals.call_guide_dropped, count, listOf(count))
    /** コールを付けた ({count}件・{lines}行) — 編集の行 — 引数: count (int), lines (int) */
    fun editAdded(count: Int, lines: Int): DisplayText = DisplayText.Res(R.string.call_guide_edit_added, listOf(count, lines))
    /** コールを削除した ({count}件→0) — 編集の行 — 引数: count (int) */
    fun editRemoved(count: Int): DisplayText = DisplayText.Res(R.string.call_guide_edit_removed, listOf(count))
    /** コールを更新 ({before}→{after}件) — 編集の行 — 引数: before (int), after (int) */
    fun editUpdated(before: Int, after: Int): DisplayText = DisplayText.Res(R.string.call_guide_edit_updated, listOf(before, after))
    /** コールガイドの情報を取得できませんでした (通信エラー) — コールガイドの一覧の取得の失敗 */
    val loadFailedNetwork: DisplayText get() = DisplayText.Res(R.string.call_guide_load_failed_network)
    /** 「{tag}」タグを見る — リンク — 引数: tag (string) */
    fun openTag(tag: String): DisplayText = DisplayText.Res(R.string.call_guide_open_tag, listOf(tag))
    /** 誰かがコールを書き込むと、ここに残ります。 — 空の画面の説明 */
    val recentEmptyMessage: DisplayText get() = DisplayText.Res(R.string.call_guide_recent_empty_message)
    /** まだ編集がありません — 空の画面の題 */
    val recentEmptyTitle: DisplayText get() = DisplayText.Res(R.string.call_guide_recent_empty_title)
    /** 最近の編集 — 見出し */
    val recentTitle: DisplayText get() = DisplayText.Res(R.string.call_guide_recent_title)
    /** {lines}行・{calls}コール — 曲の行 — 引数: lines (int), calls (int) */
    fun rowDetail(lines: Int, calls: Int): DisplayText = DisplayText.Res(R.string.call_guide_row_detail, listOf(lines, calls))
    /** コールガイドを書くにはログインが必要です。 — ログインを促すダイアログの本文 */
    val signInMessage: DisplayText get() = DisplayText.Res(R.string.call_guide_sign_in_message)
    /** ログインして書く — ボタン */
    val signInToWrite: DisplayText get() = DisplayText.Res(R.string.call_guide_sign_in_to_write)
    /** コール曲タグ — 数の札 */
    val statTagged: DisplayText get() = DisplayText.Res(R.string.call_guide_stat_tagged)
    /** 書き手募集中 — 数の札。タグはあるがコールがまだ無い曲の数 */
    val statWanted: DisplayText get() = DisplayText.Res(R.string.call_guide_stat_wanted)
    /** ガイドあり — 数の札 */
    val statWithGuide: DisplayText get() = DisplayText.Res(R.string.call_guide_stat_with_guide)
    /** 「コール曲」タグが付いた曲は、いまのところ全部書かれています。 — 空の画面の説明。コール曲 はサーバのタグ名 */
    val wantedEmptyMessage: DisplayText get() = DisplayText.Res(R.string.call_guide_wanted_empty_message)
    /** 未整備の曲はありません — 空の画面の題 */
    val wantedEmptyTitle: DisplayText get() = DisplayText.Res(R.string.call_guide_wanted_empty_title)
    /** コール曲タグが付いているのに未整備 — 見出し */
    val wantedTitle: DisplayText get() = DisplayText.Res(R.string.call_guide_wanted_title)
    /** コール曲タグが付いているのに未整備 ({count}曲) — 見出し — 引数: count (count) */
    fun wantedTitleCount(count: Int): DisplayText = DisplayText.Plural(R.plurals.call_guide_wanted_title_count, count, listOf(count))
    /** ここに出ているのは、タグの票が多い順に上位 100 件です。 — コールガイドのまとめの画面 */
    val wantedTruncated: DisplayText get() = DisplayText.Res(R.string.call_guide_wanted_truncated)
    /** 歌詞が未登録の {count} 曲は、歌詞が入るまで書けません。 — コールガイドのまとめの画面 — 引数: count (count) */
    fun wantedWithoutLyrics(count: Int): DisplayText = DisplayText.Plural(R.plurals.call_guide_wanted_without_lyrics, count, listOf(count))
    /** 「コール曲」タグの付いた曲から書き始められます。 — 空の画面の説明。コール曲 はサーバのタグ名 */
    val withCallsEmptyMessage: DisplayText get() = DisplayText.Res(R.string.call_guide_with_calls_empty_message)
    /** まだコールガイドがありません — 空の画面の題 */
    val withCallsEmptyTitle: DisplayText get() = DisplayText.Res(R.string.call_guide_with_calls_empty_title)
    /** コールガイドがある曲 ({count}曲) — 見出し — 引数: count (count) */
    fun withCallsTitle(count: Int): DisplayText = DisplayText.Plural(R.plurals.call_guide_with_calls_title, count, listOf(count))
    /** ここに出ているのは、最近更新された 200 曲です。 — コールガイドのまとめの画面 */
    val withCallsTruncated: DisplayText get() = DisplayText.Res(R.string.call_guide_with_calls_truncated)
    /** 書く — ボタン */
    val write: DisplayText get() = DisplayText.Res(R.string.call_guide_write)
}
