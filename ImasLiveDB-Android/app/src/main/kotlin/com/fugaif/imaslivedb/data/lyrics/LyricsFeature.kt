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
 * 曲の画面を歌詞タブで開く頼みごと (コールガイドの一覧・歌詞クイズの「歌詞で出題箇所を見る」)。
 * iOS は `DetailDestination.songLyrics(song, focusLineIds:)`。行 id を渡すと、その行に印を付ける。
 * 持つのは行 id だけで、歌詞の本文は持たない。曲の画面が開いたときに 1 回だけ受け取る。
 */
object LyricsFocusRequest {
    private var pending: Pair<String, Set<String>>? = null

    fun set(songId: String, lineIds: Collection<String> = emptyList()) {
        pending = songId to lineIds.toSet()
    }

    /** その曲あての頼みごとがあれば受け取って消す (無ければ null、印なしで開くだけなら空集合)。 */
    fun take(songId: String): Set<String>? {
        val p = pending ?: return null
        if (p.first != songId) return null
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
