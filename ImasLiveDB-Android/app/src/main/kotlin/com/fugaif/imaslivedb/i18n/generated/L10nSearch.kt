// 生成物: i18n/catalog/search.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/search.json の文言。L10n.Search から引く (iOS の L10n.Search と同じ名前)。 */
object L10nSearch {
    /** チャットで聞く — 検索 */
    val askChat: DisplayText get() = DisplayText.Res(R.string.search_ask_chat)
    /** {tab}に {count} — 同じ語がほかのタブに何件あるかのチップ。tab はタブの名前 — 引数: tab (string), count (int) */
    fun crossTabCount(tab: String, count: Int): DisplayText = DisplayText.Res(R.string.search_cross_tab_count, listOf(tab, count))
    /** 別のタブ — ほかのタブで見つかった件数の見出し */
    val crossTabTitle: DisplayText get() = DisplayText.Res(R.string.search_cross_tab_title)
}
