package com.fugaif.imaslivedb.ui.producercard

import org.junit.Assert.assertEquals
import org.junit.Test
import uniffi.imas_core.YearShareCardKind

/** P 活動報告のシェアのページで画像を選ぶ規則 (上限・外す・投稿の並び)。 */
class YearReportSelectionTest {
    private val all = listOf(
        YearShareCardKind.SHOWS, YearShareCardKind.SONGS, YearShareCardKind.IDOLS,
        YearShareCardKind.COLLECTED, YearShareCardKind.MONEY, YearShareCardKind.TRAVEL
    )

    @Test
    fun startsWithTheFirstOnesUpToTheLimit() {
        assertEquals(all.take(4).toSet(), YearReportSelection.initial(all, 4))
        assertEquals(all.take(2).toSet(), YearReportSelection.initial(all.take(2), 4))
    }

    @Test
    fun cannotAddBeyondTheLimit() {
        val full = YearReportSelection.initial(all, 4)
        assertEquals(full, YearReportSelection.toggle(full, YearShareCardKind.TRAVEL, 4))
    }

    @Test
    fun removingFreesASlot() {
        val full = YearReportSelection.initial(all, 4)
        val freed = YearReportSelection.toggle(full, YearShareCardKind.SHOWS, 4)
        assertEquals(3, freed.size)
        assertEquals(freed + YearShareCardKind.TRAVEL, YearReportSelection.toggle(freed, YearShareCardKind.TRAVEL, 4))
    }

    @Test
    fun postsInTheCoreOrderNotTheOrderPicked() {
        var picked = emptySet<YearShareCardKind>()
        picked = YearReportSelection.toggle(picked, YearShareCardKind.MONEY, 4)
        picked = YearReportSelection.toggle(picked, YearShareCardKind.SHOWS, 4)
        assertEquals(listOf(YearShareCardKind.SHOWS, YearShareCardKind.MONEY), YearReportSelection.inOrder(all, picked))
    }
}
