package com.fugaif.imaslivedb

import com.fugaif.imaslivedb.data.core.NameDisplay
import android.app.Application
import android.content.res.Configuration
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.AppStrings
import com.fugaif.imaslivedb.i18n.DisplayLocale
import com.fugaif.imaslivedb.player.AudioPreviewManager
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

    override fun onCreate() {
        super.onCreate()
        AppStrings.init(this)
        // コア (Rust) が作る文言の言語。どの画面よりも先に決める。
        applyDisplayLanguage()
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
        applyDisplayLanguage()
    }

    private fun applyDisplayLanguage() {
        val tag = DisplayLocale.of(this).languageTag
        setDisplayLanguage(tag)
        NameDisplay.isTranslated = tag != "ja"
    }

    override fun onTerminate() {
        super.onTerminate()
        AudioPreviewManager.release()
    }
}
