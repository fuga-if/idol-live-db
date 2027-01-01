package com.fugaif.imaslivedb

import com.fugaif.imaslivedb.data.core.NameDisplay
import android.app.Application
import android.content.Context
import android.content.res.Configuration
import android.content.res.Resources
import com.fugaif.imaslivedb.data.notification.NotificationScheduler
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.AppLanguage
import com.fugaif.imaslivedb.i18n.AppStrings
import com.fugaif.imaslivedb.i18n.DisplayLocale
import com.fugaif.imaslivedb.player.AudioPreviewManager
import com.fugaif.imaslivedb.widget.WidgetUpdateScheduler
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import uniffi.imas_core.setDisplayLanguage

/**
 * プロセスはウィジェット・通知の Receiver・設定 Activity からも起動するので、ここでは
 * 重い処理 (スナップショットの全読み・ExoPlayer の生成・サーバへの問い合わせ) をしない。
 * それらは画面が出たとき ([MainActivity]) か、初めて使うときに始まる。
 */
class ImasLiveDBApplication : Application() {

    /** Eagerly initialised DI container; accessible from ViewModels via AppModule.from(context). */
    lateinit var appModule: AppModule
        private set

    /** Android 12 以下で、選んだ言語を当てた Context。通知・ウィジェット・ViewModel の文言もこの Resources で引く。 */
    @Volatile
    private var localizedContext: Context? = null

    override fun getResources(): Resources = localizedContext?.resources ?: super.getResources()

    private fun refreshLocalizedContext() {
        localizedContext = AppLanguage.overrideConfiguration(baseContext)?.let(baseContext::createConfigurationContext)
    }

    override fun onCreate() {
        super.onCreate()
        refreshLocalizedContext()
        AppStrings.init(this)
        // コア (Rust) が作る文言の言語。どの画面よりも先に決める。
        applyDisplayLanguage(DisplayLocale.of(this).languageTag)
        appModule = AppModule.from(this)
        // Apple Music の再生器は「いま前に出ている Activity」を Activity のライフサイクルで覚える。
        // 歌詞を開いた時点で初めて作ると最初の Activity を取り逃がすので、起動時に作っておく。
        appModule.lyricsPlayback
        // 曲の再生回数: 試聴は 5 秒、フル再生は 30 秒流れ続けたら数える。
        appModule.playCountRepository.observe(AudioPreviewManager.playbackState, appModule.lyricsPlayback)
        // プレイヤーは初めて鳴らすときに作る。ここでは Context を渡すだけ。
        AudioPreviewManager.init(this)
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        val tag = DisplayLocale.of(this).languageTag
        if (tag == AppLanguage.applied) return
        // 端末の設定 (Android 13 以上の「アプリの言語」を含む) で変わった。名前は画面の作り直しが読み直す (MainActivity)。
        applyDisplayLanguage(tag)
        refreshOutsideOfScreen(reloadsNames = true)
    }

    /**
     * 設定の「言語」で選んだ言語に切り替える。名前を読み直してから保存するので、作り直した画面は
     * はじめから新しい言語の名前を読む。画面の作り直しは、Android 13 以上は OS、12 以下は呼び元が行う。
     */
    suspend fun switchLanguage(choice: String?) {
        val tag = AppLanguage.languageTag(this, choice)
        val changes = tag != AppLanguage.applied
        if (changes) {
            applyDisplayLanguage(tag)
            withContext(Dispatchers.IO) { appModule.snapshotStoreProvider.reload() }
            AppLanguage.markSwitched()
        }
        AppLanguage.save(this, choice)
        refreshLocalizedContext()
        if (changes) refreshOutsideOfScreen(reloadsNames = false)
    }

    /** 予約済みの通知 (文言は予約したときに決まる) とウィジェットを、いまの言語で作り直す。 */
    private fun refreshOutsideOfScreen(reloadsNames: Boolean) {
        appModule.appScope.launch {
            if (reloadsNames) appModule.snapshotStoreProvider.reload()
            NotificationScheduler.rescheduleAll(this@ImasLiveDBApplication)
            if (WidgetUpdateScheduler.hasAnyWidget(this@ImasLiveDBApplication)) {
                WidgetUpdateScheduler.redrawInfo(this@ImasLiveDBApplication)
            }
        }
    }

    private fun applyDisplayLanguage(tag: String) {
        AppLanguage.applied = tag
        setDisplayLanguage(tag)
        NameDisplay.isTranslated = tag != "ja"
    }

    override fun onTerminate() {
        super.onTerminate()
        AudioPreviewManager.release()
    }
}
