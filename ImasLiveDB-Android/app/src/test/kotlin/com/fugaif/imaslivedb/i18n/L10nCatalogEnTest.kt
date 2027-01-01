package com.fugaif.imaslivedb.i18n

import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

/**
 * [L10nCatalogJaTest] と同じ検査を en で行う。
 *
 * JVM の単体テストは
 * debug でだけ回り、Robolectric は debug の統合済みリソースを見るので、ここから en の表が引ける。
 * en の訳が無いキーは values/ (ja) に落ちる (期待値も同じ)。
 */
@RunWith(RobolectricTestRunner::class)
@Config(qualifiers = "en")
class L10nCatalogEnTest {

    private val app = RuntimeEnvironment.getApplication()

    /** en の表が実際に引けている こと。 */
    @Test
    fun displayLocaleIsEn() {
        val locale = DisplayLocale.of(app)
        assertEquals("en", locale.languageTag)
        assertEquals("en", locale.formattingLocale.language)
    }

    @Test
    fun everyKeyRendersTheExpectedEn() {
        assertCatalogRenders(app, "en")
    }
}
