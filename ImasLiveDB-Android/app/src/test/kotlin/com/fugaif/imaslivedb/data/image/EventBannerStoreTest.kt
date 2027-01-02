package com.fugaif.imaslivedb.data.image

import com.fugaif.imaslivedb.ui.settings.ImageImportTarget
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

/** ライブのバナーの取り込み (iOS EventBannerServiceTests と同じ内容)。通信の要らない部分。 */
@RunWith(RobolectricTestRunner::class)
class EventBannerStoreTest {

    /** 値が文字列 (画像の URL だけ) でも、`{banner, page}` でも読める。 */
    @Test
    fun parseAcceptsStringAndObjectValues() {
        val json = """
            {
              "ev_a": "https://example.com/a.jpeg",
              "ev_b": {"banner": "https://example.com/b.jpeg", "page": "https://example.com/live/b/"},
              "ev_c": {"banner": "https://example.com/c.jpeg"}
            }
        """.trimIndent()
        val items = EventBannerStore.parse(json.toByteArray())!!
        assertEquals(EventBannerStore.Item("https://example.com/a.jpeg", null), items["ev_a"])
        assertEquals(EventBannerStore.Item("https://example.com/b.jpeg", "https://example.com/live/b/"), items["ev_b"])
        assertEquals(EventBannerStore.Item("https://example.com/c.jpeg", null), items["ev_c"])
    }

    /** 空の URL・形の違う値の件は飛ばし、残りは読む。 */
    @Test
    fun parseSkipsBrokenEntries() {
        val json = """{"ev_a": "", "ev_b": 3, "ev_c": {"page": "https://x"}, "ev_d": "https://example.com/d.png"}"""
        assertEquals(setOf("ev_d"), EventBannerStore.parse(json.toByteArray())!!.keys)
    }

    @Test
    fun parseRejectsNonObject() {
        assertNull(EventBannerStore.parse("[1, 2]".toByteArray()))
        assertNull(EventBannerStore.parse("not json".toByteArray()))
    }

    /** URL の欄には、利用者が決めた URL があればそれを、無ければはじめから入れておく URL を出す。 */
    @Test
    fun inputUrlKeepsSavedSource() {
        assertEquals(EventBannerStore.DEFAULT_SOURCE_URL, EventBannerStore.inputUrl(""))
        assertEquals("https://example.com/mine.json", EventBannerStore.inputUrl("https://example.com/mine.json"))
    }

    /** はじめから入れておくのはアイドルとバナーだけ。ブランドとユニットの欄は空のまま。 */
    @Test
    fun onlyIdolTargetHasDefaultSourceUrl() {
        assertTrue(ImageImportTarget.IDOL.defaultSourceUrl.startsWith("https://"))
        assertEquals("", ImageImportTarget.BRAND.defaultSourceUrl)
        assertEquals("", ImageImportTarget.UNIT.defaultSourceUrl)
    }

    /** ファイル名は id のハッシュで、iOS と同じ名前になる。形式で拡張子が決まる。 */
    @Test
    fun fileNameIsStableHashWithExtension() {
        val png = byteArrayOf(0x89.toByte(), 0x50, 0x4E, 0x47, 0x0D, 0x0A)
        val jpeg = byteArrayOf(0xFF.toByte(), 0xD8.toByte(), 0xFF.toByte())
        val id = "ev_学園アイドルマスター_the_3rd_period/becoming"
        val a = EventBannerStore.fileName(id, png)
        assertEquals(a, EventBannerStore.fileName(id, png))
        assertTrue(a.endsWith(".png"))
        assertTrue(EventBannerStore.fileName(id, jpeg).endsWith(".jpg"))
        assertFalse(a.contains("/"))
        assertEquals(36, a.length)
    }
}
