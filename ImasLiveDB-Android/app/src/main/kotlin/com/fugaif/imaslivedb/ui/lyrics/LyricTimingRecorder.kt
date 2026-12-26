package com.fugaif.imaslivedb.ui.lyrics

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.fugaif.imaslivedb.data.lyrics.LyricLinePartBreak
import com.fugaif.imaslivedb.data.lyrics.Lyrics
import com.fugaif.imaslivedb.data.lyrics.LyricsApi
import com.fugaif.imaslivedb.data.lyrics.PartsLine
import com.fugaif.imaslivedb.data.lyrics.TimingEntry
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.text
import uniffi.imas_core.LyricPartSegment
import uniffi.imas_core.lyricNextRecordable
import uniffi.imas_core.lyricRecordCursorAt
import uniffi.imas_core.lyricPartErase
import uniffi.imas_core.lyricPartInk
import uniffi.imas_core.lyricPartPaint
import uniffi.imas_core.lyricPartSegments

/**
 * 歌詞行とコールの再生位置 (タイミング) を付ける・直す画面の状態。iOS `LyricTimingRecorder` の移植。
 *
 * 段は 2 本: 歌詞の行と、コール。どちらも「歌い出しで押す」で次の 1 つを記録し、
 * タイムラインで前後に寄せる。保存 ([LyricsApi.saveTimings]) するまでサーバにも端末にも残さない。
 * 行の本文・コールの文言は持たない (id と種別だけ)。
 *
 * 「次に記録する行」の決め方はコア ([lyricNextRecordable]) が持つ。再生位置を動かすと
 * その位置の次の行へ寄せる ([aim]) ので、記録済みの曲も途中から押し直せる。
 */
class LyricTimingRecorder(lyrics: Lyrics, val songId: String) {

    sealed interface SaveState {
        data object Idle : SaveState
        data object Saving : SaveState
        data class Failed(val message: String) : SaveState
    }

    enum class Lane { LINES, CALLS, PARTS }

    /** 表示順の行 ID。 */
    val lineIds: List<String> = lyrics.lines.map { it.id }

    /** 曲の順 (行の順 → 行の中の順) に並べたコールの ID と、ぶら下がる行の添字。 */
    val callIds: List<String>
    val callLineIndexes: List<Int>

    /** 表示順の各行の種別 (`lyric` / `marker` / `blank`)。コアへ渡す。 */
    private val kinds: List<String> = lyrics.lines.map { it.kind.raw }

    /** 表示順の各行の開始 ms。 */
    var starts: List<Int?> by mutableStateOf(lyrics.lines.map { it.startMs })
        private set
    private val originalStarts: List<Int?> = starts

    /** 曲の順の各コールの開始 ms。 */
    var callStarts: List<Int?> by mutableStateOf(emptyList())
        private set
    private val originalCallStarts: List<Int?>

    /** 表示順の各行の被せ指定 ("overlay" / "main" / null = 括弧で決める)。 */
    var layers: List<String?> by mutableStateOf(lyrics.lines.map { it.layer })
        private set
    private val originalLayers: List<String?> = layers

    /** 表示順の各行の歌唱者 (アイドル id)。パートの段で付け外しする。 */
    var singers: List<List<String>> by mutableStateOf(lyrics.lines.map { it.singers })
        private set
    private val originalSingers: List<List<String>> = singers
    /** 表示順の各行の、途中で歌う人が変わるところ。 */
    var breaks: List<List<LyricLinePartBreak>> by mutableStateOf(lyrics.lines.map { it.partBreaks })
        private set
    private val originalBreaks: List<List<LyricLinePartBreak>> = breaks
    /** 各行の本文のコードポイント数 (区切りの位置の上限)。 */
    private val lengths: List<Int> = lyrics.lines.map { it.text.codePointCount(0, it.text.length) }

    var lane: Lane by mutableStateOf(Lane.LINES)

    /** 次に記録する行 / コールの添字。最後まで記録したら null。 */
    var cursor: Int? by mutableStateOf(null)
        private set
    var callCursor: Int? by mutableStateOf(null)
        private set
    var saveState: SaveState by mutableStateOf(SaveState.Idle)
        private set

    /** 取り消し / やり直しの 1 手。「どの段のどれが・そのとき何だったか・カーソルはどこだったか」。 */
    private data class Step(
        val lane: Lane,
        val index: Int,
        val time: Int? = null,
        val cursor: Int? = null,
        val singers: List<String> = emptyList(),
        val breaks: List<LyricLinePartBreak> = emptyList()
    )
    /** 取り消し用。1 回ごとに、変える前の様子を積む。 */
    private val history = ArrayDeque<Step>()
    /** やり直し用。取り消すたびに、取り消す前の様子を積む。新しく手を入れたら捨てる。 */
    private val redoStack = ArrayDeque<Step>()
    /** 直前の履歴が「微調整」か。なぞっている間は 1 回の取り消しにまとめる。 */
    private var lastWasAdjust = false

    init {
        val calls = lyrics.lines.flatMapIndexed { i, line -> line.calls.map { i to it } }
        callIds = calls.map { it.second.id }
        callLineIndexes = calls.map { it.first }
        callStarts = calls.map { it.second.startMs }
        originalCallStarts = callStarts
        // 途中から続けられるよう、まだ時刻の無い最初のものから始める。全部あれば先頭から。
        cursor = firstUntimed(starts) { after -> lyricNextRecordable(kinds, after) }
        callCursor = firstUntimed(callStarts) { after ->
            val next = (after?.toInt()?.plus(1)) ?: 0
            if (next < callStarts.size) next.toUInt() else null
        }
    }

    private fun firstUntimed(values: List<Int?>, next: (UInt?) -> UInt?): Int? {
        val first = next(null)?.toInt()
        var candidate = first
        while (candidate != null && values[candidate] != null) {
            candidate = next(candidate.toUInt())?.toInt()
        }
        return candidate ?: first
    }

    val isDirty: Boolean
        get() = starts != originalStarts || callStarts != originalCallStarts || layers != originalLayers || partsChanged

    private val partsChanged: Boolean get() = singers != originalSingers || breaks != originalBreaks

    /** 行の被せ指定を切り替える (被せ ⇄ メイン)。括弧の判定より指定が勝つ。 */
    fun setOverlay(lineId: String, overlay: Boolean) {
        val i = lineIds.indexOf(lineId)
        if (i < 0) return
        layers = layers.toMutableList().also { it[i] = if (overlay) "overlay" else "main" }
    }

    /**
     * 行の字の範囲 [start]..[end] を [idolIds] (筆。複数人を一度に) に塗り替える (前の人と入れ替え。
     * 範囲の字がみなもう筆の人たちちょうどなら外す)。
     * 区切りは塗った結果から作り直す。並びは [order] (原唱者の並び) にそろえる。規則はコア
     * ([lyricPartPaint])。タイミング編集で、歌う人を選んでから歌詞の語をタップ・なぞって塗るのに使う。
     */
    fun paint(lineId: String, start: Int, end: Int, idolIds: List<String>, order: List<String>) {
        val i = lineIds.indexOf(lineId)
        if (i < 0 || kinds[i] != "lyric") return
        pushPartsUndo(i)
        val painted = lyricPartPaint(
            len = lengths[i].toUInt(), singers = singers[i], breaks = breaks[i].map { it.core },
            start = maxOf(0, start).toUInt(), end = maxOf(0, end).toUInt(), idols = idolIds, order = order
        )
        singers = singers.toMutableList().also { it[i] = painted.singers }
        breaks = breaks.toMutableList().also { it[i] = painted.breaks.map(LyricLinePartBreak::of) }
    }

    /** 行の字の範囲 [start]..[end] から歌う人をみな外す (消しゴム)。規則はコア ([lyricPartErase])。 */
    fun erase(lineId: String, start: Int, end: Int) {
        val i = lineIds.indexOf(lineId)
        if (i < 0 || kinds[i] != "lyric") return
        pushPartsUndo(i)
        val erased = lyricPartErase(
            len = lengths[i].toUInt(), singers = singers[i], breaks = breaks[i].map { it.core },
            start = maxOf(0, start).toUInt(), end = maxOf(0, end).toUInt()
        )
        singers = singers.toMutableList().also { it[i] = erased.singers }
        breaks = breaks.toMutableList().also { it[i] = erased.breaks.map(LyricLinePartBreak::of) }
    }

    /** 行のひと続き (区切りが無ければ行まるごと 1 つ)。規則はコア。 */
    fun segments(lineId: String): List<LyricPartSegment> {
        val i = lineIds.indexOf(lineId)
        if (i < 0) return emptyList()
        return lyricPartSegments(lengths[i].toUInt(), singers[i], breaks[i].map { it.core })
    }

    /** 行の字を歌う人の色で塗るひと続き (空白と歌う人のいない所を抜く)。[text] はその行の本文。規則はコア。 */
    fun inkSegments(lineId: String, text: String): List<LyricPartSegment> {
        val i = lineIds.indexOf(lineId)
        if (i < 0) return emptyList()
        return lyricPartInk(text, singers[i], breaks[i].map { it.core })
    }

    /** 行の歌唱者を、ひとつ前の歌詞の行と同じにする (同じ人が続く所を 1 タップで)。 */
    fun copyPreviousSingers(lineId: String) {
        val i = lineIds.indexOf(lineId)
        if (i < 0) return
        val prev = (i - 1 downTo 0).firstOrNull { kinds[it] == "lyric" } ?: return
        pushPartsUndo(i)
        // 前の行の終わりを歌っている人を、この行の頭に付ける。
        singers = singers.toMutableList().also { it[i] = breaks[prev].lastOrNull()?.singers ?: singers[prev] }
    }

    private fun pushPartsUndo(index: Int) {
        pushHistory(Lane.PARTS, index)
        lastWasAdjust = false
    }

    /** いまの様子 (段の index 番) を 1 手として写す。 */
    private fun snapshot(lane: Lane, index: Int): Step = when (lane) {
        Lane.LINES -> Step(lane, index, time = starts[index], cursor = cursor)
        Lane.CALLS -> Step(lane, index, time = callStarts[index], cursor = callCursor)
        Lane.PARTS -> Step(lane, index, singers = singers[index], breaks = breaks[index])
    }

    private fun restore(step: Step) {
        when (step.lane) {
            Lane.LINES -> {
                starts = starts.toMutableList().also { it[step.index] = step.time }
                cursor = step.cursor
            }
            Lane.CALLS -> {
                callStarts = callStarts.toMutableList().also { it[step.index] = step.time }
                callCursor = step.cursor
            }
            Lane.PARTS -> {
                singers = singers.toMutableList().also { it[step.index] = step.singers }
                breaks = breaks.toMutableList().also { it[step.index] = step.breaks }
            }
        }
    }

    /** 変える前の様子を積む。新しく手を入れたので、やり直しの先は捨てる。 */
    private fun pushHistory(lane: Lane, index: Int) {
        history.addLast(snapshot(lane, index))
        redoStack.clear()
    }

    val canUndo: Boolean get() = history.isNotEmpty()
    val canRedo: Boolean get() = redoStack.isNotEmpty()
    val hasCalls: Boolean get() = callIds.isNotEmpty()

    /** 行またはコールの開始 ms (id で引く)。 */
    fun start(id: String): Int? {
        lineIds.indexOf(id).takeIf { it >= 0 }?.let { return starts[it] }
        callIds.indexOf(id).takeIf { it >= 0 }?.let { return callStarts[it] }
        return null
    }

    /** 記録できる行か (空行は記録しない)。判定はコアの「次の行」と同じ規則に寄せる。 */
    fun isRecordable(lineId: String): Boolean {
        val index = lineIds.indexOf(lineId)
        if (index < 0) return false
        val previous = if (index == 0) null else (index - 1).toUInt()
        return lyricNextRecordable(kinds, previous) == index.toUInt()
    }

    /** いま記録している段の「次」。 */
    val laneCursor: Int?
        get() = when (lane) {
            Lane.LINES -> cursor
            Lane.CALLS -> callCursor
            Lane.PARTS -> null
        }

    /** いま記録している段の次の 1 つを、今の再生位置で記録する (大きい記録ボタン)。 */
    fun recordNext(positionMs: Int) {
        when (lane) {
            Lane.LINES -> {
                val index = cursor ?: return
                pushHistory(Lane.LINES, index)
                starts = starts.toMutableList().also { it[index] = positionMs }
                cursor = lyricNextRecordable(kinds, index.toUInt())?.toInt()
            }
            Lane.CALLS -> {
                val index = callCursor ?: return
                pushHistory(Lane.CALLS, index)
                callStarts = callStarts.toMutableList().also { it[index] = positionMs }
                callCursor = if (index + 1 < callIds.size) index + 1 else null
            }
            Lane.PARTS -> return
        }
        lastWasAdjust = false
    }

    /**
     * 再生位置を動かしたら、次に記録するものをその位置へ寄せる (いま鳴っている行・コールの次)。
     * 記録済みの曲を途中から押し直すため。戻さずに頭から押せば、これまでどおり頭から上書きする。
     * 規則はコア ([lyricRecordCursorAt])。
     */
    fun aim(positionMs: Int) {
        val position = positionMs.toLong()
        cursor = lyricRecordCursorAt(kinds, startsForCore, position)?.toInt()
        callCursor = lyricRecordCursorAt(List(callIds.size) { "lyric" }, callStartsForCore, position)?.toInt()
        lastWasAdjust = false
    }

    /** 次に記録するものを、この行 (またはコール) にする。 */
    fun aim(id: String) {
        val li = lineIds.indexOf(id)
        if (li >= 0 && isRecordable(id)) {
            cursor = li
            lane = Lane.LINES
        } else {
            val ci = callIds.indexOf(id)
            if (ci < 0) return
            callCursor = ci
            lane = Lane.CALLS
        }
        lastWasAdjust = false
    }

    /**
     * 次に記録するものを 1 つ前 / 後ろへ (上下の矢印)。空行は飛ばす。端では止まる。
     * 最後まで記録し終えた (次が無い) ときに前へ戻すと、最後のものを指す。
     */
    fun stepCursor(delta: Int) {
        when (lane) {
            Lane.LINES -> {
                val recordable = lineIds.indices.filter { isRecordable(lineIds[it]) }
                if (recordable.isEmpty()) return
                val at = cursor?.let { recordable.indexOf(it).takeIf { i -> i >= 0 } } ?: recordable.size
                cursor = recordable[(at + delta).coerceIn(0, recordable.size - 1)]
            }
            Lane.CALLS -> {
                if (callIds.isEmpty()) return
                callCursor = ((callCursor ?: callIds.size) + delta).coerceIn(0, callIds.size - 1)
            }
            Lane.PARTS -> return
        }
        lastWasAdjust = false
    }

    /** 次に記録する行に、もう時刻が入っているか (押すと上書きになる)。 */
    val cursorOverwrites: Boolean
        get() = when (lane) {
            Lane.LINES -> cursor?.let { starts[it] != null } ?: false
            Lane.CALLS -> callCursor?.let { callStarts[it] != null } ?: false
            Lane.PARTS -> false
        }

    /** 行またはコールの開始を指定の時刻にする (つまみ・微調整)。カーソルは動かさない。 */
    fun adjust(id: String, toMs: Int) {
        val lane: Lane
        val index: Int
        val li = lineIds.indexOf(id)
        if (li >= 0 && isRecordable(id)) {
            lane = Lane.LINES; index = li
        } else {
            val ci = callIds.indexOf(id)
            if (ci < 0) return
            lane = Lane.CALLS; index = ci
        }
        if (!(lastWasAdjust && history.lastOrNull()?.lane == lane && history.lastOrNull()?.index == index)) {
            pushHistory(lane, index)
        }
        val clamped = maxOf(0, toMs)
        if (lane == Lane.LINES) {
            starts = starts.toMutableList().also { it[index] = clamped }
        } else {
            callStarts = callStarts.toMutableList().also { it[index] = clamped }
        }
        lastWasAdjust = true
    }

    /** 前後に寄せる (-0.1 秒 / +0.1 秒)。記録の無いものは動かさない。 */
    fun nudge(id: String, byMs: Int) {
        val current = start(id) ?: return
        adjust(id, current + byMs)
    }

    /** 表示順の各行の開始 ms (コアに渡す形)。 */
    val startsForCore: List<Long?> get() = starts.map { it?.toLong() }
    /** 曲の順の各コールの開始 ms (コアに渡す形)。 */
    val callStartsForCore: List<Long?> get() = callStarts.map { it?.toLong() }

    /** 直前の記録を取り消す (カーソルも戻す)。取り消す前の様子はやり直し用に取っておく。 */
    fun undo() {
        val last = history.removeLastOrNull() ?: return
        lastWasAdjust = false
        redoStack.addLast(snapshot(last.lane, last.index))
        restore(last)
    }

    /** 取り消したものをやり直す (カーソルも進め直す)。 */
    fun redo() {
        val next = redoStack.removeLastOrNull() ?: return
        lastWasAdjust = false
        history.addLast(snapshot(next.lane, next.index))
        restore(next)
    }

    suspend fun save(api: LyricsApi): Boolean {
        if (saveState == SaveState.Saving) return false
        saveState = SaveState.Saving
        val lines = lineIds.indices.map { TimingEntry(lineIds[it], starts[it], layers[it]) }
        val calls = callIds.indices.map { TimingEntry(callIds[it], callStarts[it]) }
        return try {
            api.saveTimings(songId, lines, calls)
            if (partsChanged) {
                val parts = lineIds.indices.mapNotNull { i ->
                    if (singers[i].isEmpty() && breaks[i].isEmpty()) null
                    else PartsLine(lineIds[i], singers[i], breaks[i])
                }
                api.saveParts(songId, parts)
            }
            saveState = SaveState.Idle
            true
        } catch (e: Exception) {
            saveState = SaveState.Failed(e.message ?: L10n.Songs.saveFailed.text())
            false
        }
    }
}
