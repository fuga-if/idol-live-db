package com.fugaif.imaslivedb.i18n

import android.app.LocaleManager
import android.content.Context
import android.content.res.Configuration
import android.content.res.Resources
import android.os.Build
import android.os.Bundle
import android.os.LocaleList
import androidx.activity.ComponentActivity
import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.generated.L10n
import java.util.IllformedLocaleException
import java.util.Locale
import org.xmlpull.v1.XmlPullParser

/**
 * アプリの中で選んだ表示言語 (iOS `AppLanguageChoice` と対)。null は「端末の設定に合わせる」。
 *
 * - Android 13 以上: OS の「アプリの言語」そのもの。設定アプリで変えても同じ値になる。保存も画面の作り直しも OS が行う。
 * - Android 12 以下: OS に仕組みが無いので自分で保存し、言語だけを上書きした構成を Activity
 *   ([LocalizedActivity]) と Application ([com.fugaif.imaslivedb.ImasLiveDBApplication]) の両方に当てる。
 *   AppCompat の同じ機能は Activity にしか効かず、通知・ウィジェット・名前が端末の言語で残る。
 */
object AppLanguage {
    private const val PREFS = "app_language"
    private const val KEY = "tag"

    /** コアとスナップショットに渡した言語。切り替えの途中は、画面より先に新しい言語になる。 */
    @Volatile
    var applied: String? = null

    /** 名前まで読み直してから画面を作り直している印。作り直した画面は準備の画面を挟まない。 */
    @Volatile
    private var switched = false

    fun markSwitched() {
        switched = true
    }

    fun consumeSwitched(): Boolean = switched.also { switched = false }

    /** 選べる言語 (ビルドに入っている言語)。i18n/config.json の channel を上げると増える。 */
    fun options(context: Context): List<String> {
        val tags = mutableListOf<String>()
        val parser = context.resources.getXml(R.xml.locale_config)
        try {
            while (parser.next() != XmlPullParser.END_DOCUMENT) {
                if (parser.eventType == XmlPullParser.START_TAG && parser.name == "locale") {
                    parser.getAttributeValue(ANDROID_NS, "name")?.let(tags::add)
                }
            }
        } finally {
            parser.close()
        }
        return tags.sortedBy { tag -> ORDER.indexOf(tag).let { if (it < 0) ORDER.size else it } }
    }

    fun choice(context: Context): String? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            // 次の版で外した言語が残っていたら、選んでいないのと同じに扱う。
            return prefs(context).getString(KEY, null)?.takeIf { it in options(context) }
        }
        val locale = context.getSystemService(LocaleManager::class.java).applicationLocales.takeIf { !it.isEmpty }?.get(0) ?: return null
        // OS の設定は "ko-KR" のように地域付きで返すことがある。
        return options(context).firstOrNull { Locale.forLanguageTag(it).let { o -> o.language == locale.language && (o.script.isEmpty() || o.script == locale.script) } }
    }

    /** 選んだ言語を保存する。Android 13 以上ではここで OS が画面を作り直す。 */
    fun save(context: Context, tag: String?) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            context.getSystemService(LocaleManager::class.java).applicationLocales =
                if (tag == null) LocaleList.getEmptyLocaleList() else LocaleList.forLanguageTags(tag)
        } else {
            // 直後の Activity の作り直しが読むので、書き終わるのを待つ。
            prefs(context).edit().apply { if (tag == null) remove(KEY) else putString(KEY, tag) }.commit()
        }
    }

    /** Android 13 以上は保存しただけで OS が作り直す。12 以下は自分で作り直す。 */
    val needsManualRecreate: Boolean get() = Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU

    /** [choice] を選んだときに出る言語。null は端末の設定 (アプリが対応しない言語の端末では基準言語)。 */
    fun languageTag(context: Context, choice: String?): String {
        val locales = when {
            choice != null -> LocaleList.forLanguageTags(choice)
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU -> context.getSystemService(LocaleManager::class.java).systemLocales
            else -> Resources.getSystem().configuration.locales
        }
        val localized = context.createConfigurationContext(Configuration().apply { setLocales(locales) })
        return L10n.I18n.languageTag.resolve(localized)
    }

    /** Android 12 以下で当てる上書き (言語だけ。地域・文字サイズ・暗い配色などは端末のまま)。要らなければ null。 */
    fun overrideConfiguration(base: Context): Configuration? {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) return null
        val language = Locale.forLanguageTag(choice(base) ?: return null)
        val device = Resources.getSystem().configuration.locales[0]
        val locale = try {
            Locale.Builder().setLocale(device).setLanguage(language.language).setScript(language.script).build()
        } catch (e: IllformedLocaleException) {
            language
        }
        return Configuration().apply { setLocale(locale) }
    }

    /** 言語の名前を、その言語で (「日本語」「한국어」「English」)。何語の表示中でも同じ字になる。 */
    fun nativeName(tag: String): String = Locale.forLanguageTag(tag).let { it.getDisplayName(it) }

    /** 言語の名前を、[shown] の言語で (「韓国語」「일본어」)。 */
    fun displayName(tag: String, shown: String): String =
        Locale.forLanguageTag(tag).getDisplayName(Locale.forLanguageTag(shown))

    private fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    private val ORDER = listOf("ja", "ko", "en", "zh-Hans")
    private const val ANDROID_NS = "http://schemas.android.com/apk/res/android"
}

/** 表示言語ごとに 1 回だけ作る値 (コアの文言など)。`by lazy` に置くと、切り替えても前の言語で残る。 */
class PerLanguage<T : Any>(private val make: () -> T) {
    private var cached: Pair<String?, T>? = null

    val value: T
        @Synchronized get() {
            val tag = AppLanguage.applied
            cached?.let { if (it.first == tag) return it.second }
            return make().also { cached = tag to it }
        }
}

/** アプリの中で選んだ言語で出す Activity (Android 12 以下のための上書きと、切り替えの後始末)。 */
abstract class LocalizedActivity : ComponentActivity() {
    override fun attachBaseContext(newBase: Context) {
        super.attachBaseContext(newBase)
        AppLanguage.overrideConfiguration(newBase)?.let(::applyOverrideConfiguration)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // ViewModel は作り直しを越えて生き残り、前の言語の名前を持ったままになる。言語が変わったときだけ捨てる。
        val before = savedInstanceState?.getString(STATE_LANGUAGE)
        if (before != null && before != DisplayLocale.of(this).languageTag) viewModelStore.clear()
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        outState.putString(STATE_LANGUAGE, DisplayLocale.of(this).languageTag)
    }

    private companion object {
        const val STATE_LANGUAGE = "app_language"
    }
}
