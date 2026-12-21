package com.fugaif.imaslivedb.data.lyrics

/**
 * 歌詞タブ (= コールガイド) を画面に出してよいか。iOS `Services/LyricsFeature.swift` と対。
 *
 * 2026-10-06 に歌詞を全削除して閉じ、同日から利用者の投稿で集め直すことにして開け直した。
 */
object LyricsFeature {
    val isAvailable: Boolean get() = true

    /** 歌詞の投稿 ([com.fugaif.imaslivedb.ui.lyrics.LyricSubmissionScreen]) を受け付けるか。 */
    val acceptsSubmissions: Boolean get() = true
}

/**
 * 曲の画面を「歌詞タブ・この行に印」で開く頼みごと (歌詞クイズの「歌詞で出題箇所を見る」)。
 * iOS は `DetailDestination.songLyrics(song, focusLineIds:)`。持つのは行 id だけで、歌詞の本文は持たない。
 * 曲の画面が開いたときに 1 回だけ受け取る。
 */
object LyricsFocusRequest {
    private var pending: Pair<String, Set<String>>? = null

    fun set(songId: String, lineIds: Collection<String>) {
        pending = songId to lineIds.toSet()
    }

    /** その曲あての頼みごとがあれば受け取って消す。 */
    fun take(songId: String): Set<String> {
        val p = pending ?: return emptySet()
        if (p.first != songId) return emptySet()
        pending = null
        return p.second
    }
}

/** Android 版の許諾 (2026年10月〜2027年9月、以降自動更新)。 */
object JASRACLicense {
    const val NUMBER = "J261043814"
    const val NOTICE = "JASRAC許諾第${NUMBER}号"
}

object NexToneLicense {
    const val NUMBER = "ID000012667"
    const val NOTICE = "NexTone許諾番号 $NUMBER"
}
