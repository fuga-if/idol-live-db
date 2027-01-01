package com.fugaif.imaslivedb.i18n

import android.app.Application
import android.content.Context
import com.fugaif.imaslivedb.i18n.generated.L10n
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

/** アプリの中で選んだ表示言語。端末が日本語のまま、選んだ言語の文言が引ける。 */
@RunWith(RobolectricTestRunner::class)
@Config(qualifiers = "ja-rJP")
class AppLanguageTest {
    private val app: Context get() = RuntimeEnvironment.getApplication()

    @After
    fun reset() {
        AppLanguage.save(app, null)
        AppLanguage.applied = null
    }

    /** Android 12 以下: 保存した言語を上書きした構成で引ける。 */
    @Test
    @Config(sdk = [31], application = Application::class)
    fun overridesResourcesBeforeAndroid13() {
        assertNull(AppLanguage.choice(app))
        assertNull(AppLanguage.overrideConfiguration(app))
        AppLanguage.save(app, "ko")
        assertEquals("ko", AppLanguage.choice(app))
        val localized = app.createConfigurationContext(AppLanguage.overrideConfiguration(app)!!)
        assertEquals("닫기", L10n.Common.actionClose.resolve(localized))
        assertEquals("ko", DisplayLocale.of(localized).languageTag)
        AppLanguage.save(app, null)
        assertNull(AppLanguage.choice(app))
    }

    /** Android 13 以上: OS の「アプリの言語」に入る。 */
    @Test
    @Config(sdk = [34], application = Application::class)
    fun usesSystemAppLanguageFromAndroid13() {
        assertNull(AppLanguage.choice(app))
        AppLanguage.save(app, "ko")
        assertEquals("ko", AppLanguage.choice(app))
        assertNull(AppLanguage.overrideConfiguration(app))
    }

    @Test
    fun tellsLanguageBeforeSwitching() {
        assertEquals("ko", AppLanguage.languageTag(app, "ko"))
        assertEquals("ja", AppLanguage.languageTag(app, "ja"))
        // 対応しない言語は基準言語で出る。
        assertEquals("ja", AppLanguage.languageTag(app, "fr"))
    }

    @Test
    fun namesAreWrittenInTheirOwnLanguage() {
        assertEquals(listOf("日本語", "한국어", "English"), listOf("ja", "ko", "en").map(AppLanguage::nativeName))
        assertEquals("韓国語", AppLanguage.displayName("ko", "ja"))
        assertEquals("일본어", AppLanguage.displayName("ja", "ko"))
        assertEquals(listOf("ja", "ko", "en"), AppLanguage.options(app).take(3))
    }

    @Test
    fun cachedValueFollowsLanguage() {
        var made = 0
        val value = PerLanguage { "${AppLanguage.applied}${++made}" }
        AppLanguage.applied = "ja"
        assertEquals("ja1", value.value)
        assertEquals("ja1", value.value)
        AppLanguage.applied = "ko"
        assertEquals("ko2", value.value)
    }
}
