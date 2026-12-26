package com.fugaif.imaslivedb.data.core

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

/**
 * 端末の AI の答え (JSON) を [uniffi.imas_core.SongSearchAiShape] に読むところ。
 * AI は前後に地の文や ``` を付けることがあり、鍵を省くこともある。
 */
@RunWith(RobolectricTestRunner::class)
class SongSearchOnDeviceAiTest {

    @Test
    fun readsShapeEvenWithSurroundingText() {
        val answer = """
            はい、こうなります。
            ```json
            {"performers": ["千早"], "venues": ["武道館"], "yearFrom": 2025, "yearTo": 2025,
             "yearIsPerformance": true, "firstTime": true, "songTypes": ["solo"], "sort": "performance"}
            ```
        """.trimIndent()
        val shape = SongSearchOnDeviceAi.parse(answer)!!
        assertEquals(listOf("千早"), shape.performers)
        assertEquals(listOf("武道館"), shape.venues)
        assertEquals(2025, shape.yearFrom)
        assertTrue(shape.yearIsPerformance)
        assertTrue(shape.firstTime)
        assertFalse(shape.joint)
        assertEquals(listOf("solo"), shape.songTypes)
        assertEquals("performance", shape.sort)
        assertNull(shape.collected)
        assertEquals(emptyList<String>(), shape.singers)
    }

    @Test
    fun dropsBlankNamesAndNulls() {
        val shape = SongSearchOnDeviceAi.parse("""{"singers": ["", " 春香 "], "streaming": null, "collected": false}""")!!
        assertEquals(listOf("春香"), shape.singers)
        assertNull(shape.streaming)
        assertEquals(false, shape.collected)
    }

    @Test
    fun unreadableAnswerIsNull() {
        assertNull(SongSearchOnDeviceAi.parse("わかりません"))
        assertNull(SongSearchOnDeviceAi.parse("{ 壊れた"))
    }
}
