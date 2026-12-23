package com.fugaif.imaslivedb.ui.events

import com.fugaif.imaslivedb.data.model.Event
import com.fugaif.imaslivedb.data.model.EventWithDateRange
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * `groupEventsByYear` の配線のテスト。規則そのものはコア (imas-core) の Rust テストが持つ。
 * iOS `EventGroupingTests.testMultiDayEventStaysUpcomingOnItsLastDay` と同じ入力・同じ答え。
 */
class EventListFilteringTest {

    private fun event(id: String, first: String, last: String) = EventWithDateRange(
        event = Event(id = id, brandId = null, name = id, eventType = "", isStreaming = false),
        firstDate = first,
        lastDate = last
    )

    /** 最終日もコアに渡っていること (DAY2 の当日に開催済みへ移らない)。 */
    @Test
    fun multiDayEventStaysUpcomingOnItsLastDay() {
        val events = listOf(event("two-days", "2026-12-26", "2026-12-27"))

        assertEquals(1, groupEventsByYear(events, upcoming = true, todayKey = "2026-12-27").size)
        assertTrue(groupEventsByYear(events, upcoming = false, todayKey = "2026-12-27").isEmpty())
        assertEquals(1, groupEventsByYear(events, upcoming = false, todayKey = "2026-12-28").size)
    }
}
