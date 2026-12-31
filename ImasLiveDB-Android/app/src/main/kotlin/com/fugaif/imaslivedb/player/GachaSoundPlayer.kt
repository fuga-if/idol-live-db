package com.fugaif.imaslivedb.player

import android.content.Context
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.os.Handler
import android.os.Looper
import uniffi.imas_core.gachaSoundNames

/**
 * 称号ガチャの音 (iOS と同じ `ImasLiveDB/Resources/GachaSounds` を assets に載せる。作り方は
 * tools/gacha_sounds/build_gacha_sounds.py)。iOS `GachaSoundPlayer` の移植。
 *
 * ゲームの効果音として鳴らす (音楽は止めない)。ファイルが無いときは何も鳴らさない。main スレッドから使う。
 */
class GachaSoundPlayer(context: Context) {
    private class Voice(val player: MediaPlayer) {
        var volume = 0f
        var fade = 0
    }

    private val assets = context.applicationContext.assets
    private val handler = Handler(Looper.getMainLooper())
    private val voices = HashMap<String, Voice>()
    private val leaving = HashSet<Voice>()
    private var released = false

    /** 鳴らし始めが遅れないよう、先に読んでおく。 */
    fun prepare() = gachaSoundNames().forEach { voice(it) }

    fun play(name: String, volume: Float = 1f, loops: Boolean = false, fadeIn: Double = 0.0) {
        val v = voice(name) ?: return
        runCatching {
            if (v.player.isPlaying) v.player.pause()
            v.player.seekTo(0)
            v.player.isLooping = loops
            set(v, if (fadeIn > 0) 0f else volume)
            v.player.start()
            if (fadeIn > 0) ramp(v, volume, fadeIn)
        }
    }

    /** 鳴っているものの大きさを変える。 */
    fun setVolume(name: String, volume: Float, seconds: Double) {
        voices[name]?.let { ramp(it, volume, seconds) }
    }

    /** 鳴っている音を短く下げて止める。[except] は残す。 */
    fun fadeOut(seconds: Double = 0.12, except: Set<String> = emptySet()) {
        val out = voices.filter { (name, v) -> name !in except && runCatching { v.player.isPlaying }.getOrDefault(false) }
        out.forEach { (name, v) ->
            // 下げている間に同じ音を鳴らし直せるよう、下げるものは手放して新しく読み直す。
            voices.remove(name)
            leaving += v
            ramp(v, 0f, seconds) { if (leaving.remove(v)) v.player.release() }
        }
    }

    fun release() {
        released = true
        handler.removeCallbacksAndMessages(null)
        (voices.values + leaving).forEach { it.player.release() }
        voices.clear()
        leaving.clear()
    }

    private fun set(v: Voice, volume: Float) {
        v.fade++
        v.volume = volume
        v.player.setVolume(volume, volume)
    }

    private fun ramp(v: Voice, to: Float, seconds: Double, then: () -> Unit = {}) {
        val from = v.volume
        val id = ++v.fade
        val steps = maxOf(1, (seconds * 1000 / STEP).toInt())
        fun step(i: Int) {
            if (released || v.fade != id) return
            v.volume = from + (to - from) * i / steps
            runCatching { v.player.setVolume(v.volume, v.volume) }
            if (i < steps) handler.postDelayed({ step(i + 1) }, STEP) else then()
        }
        step(1)
    }

    private fun voice(name: String): Voice? = voices[name] ?: runCatching {
        val p = MediaPlayer()
        try {
            p.setAudioAttributes(
                AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_GAME).setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build()
            )
            assets.openFd("$name.m4a").use { p.setDataSource(it.fileDescriptor, it.startOffset, it.length) }
            p.prepare()
        } catch (e: Exception) {
            p.release()
            throw e
        }
        Voice(p).also { voices[name] = it }
    }.getOrNull()

    private companion object {
        const val STEP = 16L
    }
}
