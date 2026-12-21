package com.fugaif.imaslivedb.player

import android.content.Context
import android.media.AudioAttributes
import android.media.SoundPool
import com.fugaif.imaslivedb.R

/**
 * 称号ガチャの効果音 (res/raw/gacha_*.wav。tools/gacha_sounds/make_gacha_sounds.py で作った自作の音)。
 * iOS `GachaSoundPlayer` の移植。ゲームの効果音として鳴らす (音楽は止めない)。
 */
class GachaSoundPlayer(context: Context) {
    enum class Sound(val res: Int) {
        OPEN(R.raw.gacha_open),
        CLOSEUP(R.raw.gacha_closeup),
        PUCHUN(R.raw.gacha_puchun),
        HIT(R.raw.gacha_hit),
        HIT_RAINBOW(R.raw.gacha_hit_rainbow),
        PILLAR(R.raw.gacha_pillar),
        FLIP(R.raw.gacha_flip),
        PROMOTE(R.raw.gacha_promote),
        EGG_MILLION(R.raw.gacha_egg_ml),
        EGG_CINDERELLA_BELL(R.raw.gacha_egg_cg_bell),
        EGG_CINDERELLA_GLASS(R.raw.gacha_egg_cg_glass),
        EGG_GAKUEN(R.raw.gacha_egg_gakuen),
        EGG_765(R.raw.gacha_egg_765),
        EGG_SHINY_COLORS(R.raw.gacha_egg_sc)
    }

    private val pool = SoundPool.Builder()
        .setMaxStreams(4)
        .setAudioAttributes(
            AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_GAME)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
        )
        .build()
    private val ids: Map<Sound, Int> = Sound.entries.associateWith { pool.load(context, it.res, 1) }

    fun play(sound: Sound) {
        ids[sound]?.let { pool.play(it, 1f, 1f, 1, 0, 1f) }
    }

    fun release() = pool.release()
}
