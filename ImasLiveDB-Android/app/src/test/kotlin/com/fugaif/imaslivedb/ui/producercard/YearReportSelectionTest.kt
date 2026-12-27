package com.fugaif.imaslivedb.ui.producercard

import org.junit.Assert.assertEquals
import org.junit.Test
import uniffi.imas_core.YearShareCardKind

/** P 活動報告のシェアのページで画像を選ぶ規則 (上限・外す・投稿の並び)。 */
class YearReportSelectionTest {
    private val all = listOf(
        YearShareCardKind.OVERVIEW, YearShareCardKind.COLLECTED, YearShareCardKind.TRAVEL,
        YearShareCardKind.GLOWSTICKS, YearShareCardKind.MONEY
    )
    private val full = all.take(4).toSet()

    @Test
    fun startsWithOnlyTheOverview() {
        assertEquals(setOf(YearShareCardKind.OVERVIEW), YearReportSelection.initial(all))
        assertEquals(emptySet<YearShareCardKind>(), YearReportSelection.initial(emptyList()))
    }

    @Test
    fun cannotAddBeyondTheLimit() {
        assertEquals(full, YearReportSelection.toggle(full, YearShareCardKind.MONEY, 4))
    }

    @Test
    fun removingFreesASlot() {
        val freed = YearReportSelection.toggle(full, YearShareCardKind.OVERVIEW, 4)
        assertEquals(3, freed.size)
        assertEquals(freed + YearShareCardKind.MONEY, YearReportSelection.toggle(freed, YearShareCardKind.MONEY, 4))
    }

    @Test
    fun postsInTheCoreOrderNotTheOrderPicked() {
        var picked = emptySet<YearShareCardKind>()
        picked = YearReportSelection.toggle(picked, YearShareCardKind.MONEY, 4)
        picked = YearReportSelection.toggle(picked, YearShareCardKind.OVERVIEW, 4)
        assertEquals(listOf(YearShareCardKind.OVERVIEW, YearShareCardKind.MONEY), YearReportSelection.inOrder(all, picked))
    }
}
