package com.fugaif.imaslivedb.ui.producercard

import uniffi.imas_core.YearShareCardKind

/**
 * P 活動報告のシェアのページで画像を選ぶ規則 (iOS `YearReportView` の `selected` / `toggle`)。
 * 選べる数 (上限) はコア (`shareMaxCards`)。選んだ順ではなくコアの並びで投稿するので、ここは集合として持つ。
 */
object YearReportSelection {
    /** 最初に選んである画像: コアの並びの先頭から上限まで。 */
    fun initial(kinds: List<YearShareCardKind>, limit: Int): Set<YearShareCardKind> =
        kinds.take(limit.coerceAtLeast(0)).toSet()

    /** 選んでいれば外し、選んでいなければ上限に達していない間だけ足す。 */
    fun toggle(selected: Set<YearShareCardKind>, kind: YearShareCardKind, limit: Int): Set<YearShareCardKind> = when {
        kind in selected -> selected - kind
        selected.size < limit -> selected + kind
        else -> selected
    }

    /** 投稿する画像: コアの並びのまま、選んだものだけ。 */
    fun inOrder(all: List<YearShareCardKind>, selected: Set<YearShareCardKind>): List<YearShareCardKind> =
        all.filter { it in selected }
}
