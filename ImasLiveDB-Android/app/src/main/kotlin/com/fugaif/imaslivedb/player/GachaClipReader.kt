package com.fugaif.imaslivedb.player

import android.content.Context
import android.media.Image
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaExtractor
import android.media.MediaFormat
import uniffi.imas_core.GachaClipInfo
import java.nio.ByteBuffer
import java.util.ArrayDeque
import java.util.concurrent.Semaphore
import java.util.concurrent.TimeUnit
import kotlin.concurrent.thread

/** 動画 1 コマの明るさ (Y) と色差 (U・V を交互に並べたもの)。行の余りは詰めてある。 */
class GachaPlanes(val width: Int, val height: Int) {
    val y: ByteBuffer = ByteBuffer.allocateDirect(width * height)
    val uv: ByteBuffer = ByteBuffer.allocateDirect((width / 2) * (height / 2) * 2)

    fun copyFrom(image: Image) {
        val (yp, up, vp) = image.planes
        copyRows(yp.buffer, yp.rowStride, width, height, y)
        val w = width / 2
        val h = height / 2
        val u = up.buffer
        val v = vp.buffer
        if (up.pixelStride == 2 && isNv12(u, v)) {
            copyRows(u, up.rowStride, w * 2, h, uv)
        } else {
            val a = ByteArray(up.rowStride)
            val b = ByteArray(vp.rowStride)
            val out = ByteArray(w * 2)
            uv.clear()
            for (r in 0 until h) {
                row(u, r * up.rowStride, a)
                row(v, r * vp.rowStride, b)
                for (x in 0 until w) {
                    out[x * 2] = a[x * up.pixelStride]
                    out[x * 2 + 1] = b[x * vp.pixelStride]
                }
                uv.put(out)
            }
        }
        y.position(0)
        uv.position(0)
    }

    /** U の隣が V か (NV12)。逆順 (NV21) や別々の面のときは 1 つずつ並べ直す。 */
    private fun isNv12(u: ByteBuffer, v: ByteBuffer): Boolean {
        val n = minOf(64, v.limit(), u.limit() - 1)
        return (0 until n).all { u.get(it + 1) == v.get(it) } && (0 until n - 1).any { u.get(it) != v.get(it + 1) || u.get(it) != u.get(it + 1) }
    }

    private fun row(src: ByteBuffer, at: Int, into: ByteArray) {
        val d = src.duplicate()
        d.position(minOf(at, d.limit()))
        d.get(into, 0, minOf(into.size, d.remaining()))
    }

    private fun copyRows(src: ByteBuffer, stride: Int, bytes: Int, rows: Int, dst: ByteBuffer) {
        dst.clear()
        val s = src.duplicate()
        for (r in 0 until rows) {
            val at = r * stride
            s.limit(minOf(at + bytes, src.limit()))
            s.position(at)
            dst.position(r * bytes)
            dst.put(s) // 色差の最後の行は 1 バイト足りないことがある (次の行を position で合わせる)
        }
    }
}

/** 1 ファイルを頭から順に読む。 */
private class GachaTrack(context: Context, name: String) {
    private val extractor = MediaExtractor()
    private val codec: MediaCodec
    private val info = MediaCodec.BufferInfo()
    private var inputDone = false
    val width: Int
    val height: Int

    init {
        context.assets.openFd("gacha_$name.mp4").use { extractor.setDataSource(it.fileDescriptor, it.startOffset, it.length) }
        extractor.selectTrack(0)
        val format = extractor.getTrackFormat(0)
        width = format.getInteger(MediaFormat.KEY_WIDTH)
        height = format.getInteger(MediaFormat.KEY_HEIGHT)
        format.setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible)
        codec = MediaCodec.createDecoderByType(format.getString(MediaFormat.KEY_MIME)!!)
        try {
            codec.configure(format, null, null, 0)
            codec.start()
        } catch (e: Exception) {
            codec.release()
            extractor.release()
            throw e
        }
    }

    /** 次のコマを [into] に写す。終わりなら false。 */
    fun next(into: GachaPlanes): Boolean {
        while (true) {
            if (!inputDone) {
                val i = codec.dequeueInputBuffer(0)
                if (i >= 0) {
                    val n = extractor.readSampleData(codec.getInputBuffer(i)!!, 0)
                    if (n < 0) {
                        codec.queueInputBuffer(i, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                        inputDone = true
                    } else {
                        codec.queueInputBuffer(i, 0, n, extractor.sampleTime, 0)
                        extractor.advance()
                    }
                }
            }
            val o = codec.dequeueOutputBuffer(info, if (inputDone) 20_000 else 5_000)
            if (o < 0) continue
            if (info.size > 0) codec.getOutputImage(o)?.use { into.copyFrom(it) }
            val end = info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0
            val got = info.size > 0
            codec.releaseOutputBuffer(o, false)
            if (got) return true
            if (end) return false
        }
    }

    fun close() {
        runCatching { codec.stop() }
        codec.release()
        extractor.release()
    }
}

/**
 * 会場の動画 1 本分 (同じ長さの 2〜3 ファイル) を、コマをそろえて先に読んでおく。iOS `GachaClipReader` の移植。
 *
 * 絵はコアが出すコマ番号で引くので、再生の時計は持たない。遅れたら途中のコマを捨てて追いつく。
 *
 * @param pillars 柱の本数。柱が出る前に終わる場面では 0 (読む動画が 1 本減る)。
 */
class GachaClipReader(private val context: Context, val info: GachaClipInfo, pillars: Int, private val loops: Boolean = false) {
    class Frame(val index: Int, val a: GachaPlanes, val b: GachaPlanes, val pillar: GachaPlanes?, internal val owned: List<GachaPlanes>)

    private val names = listOf("a", "b") + if (info.pillarFrom == null || pillars == 0) emptyList() else listOf(if (pillars > 1) "p10" else "p1")
    private val frames = ArrayDeque<Frame>()
    private val spare = ArrayDeque<List<GachaPlanes>>()
    private val room = Semaphore(AHEAD)

    @Volatile private var stopped = false

    init {
        thread(name = "gacha-${info.name}", isDaemon = true) { runCatching { run() } }
    }

    fun stop() {
        stopped = true
        room.release()
    }

    /** [index] コマ目。まだ読めていなければ、読めている中でいちばん近い手前のもの。返したコマは次に呼ぶまで使える。 */
    fun frame(index: Int): Frame? = synchronized(frames) {
        val first = frames.peekFirst() ?: return null
        val n = info.frames.toInt()
        var want = index - first.index
        // 繰り返しでは、頭に戻った番号を「1 周先」とみなす。
        if (loops && want < -n / 2) want += n
        while (frames.size > 1) {
            val second = frames.elementAt(1)
            var ahead = second.index - first.index
            if (loops && ahead < 0) ahead += n
            if (ahead > want) break
            spare.add(frames.removeFirst().owned)
            room.release()
        }
        frames.peekFirst()
    }

    private fun run() {
        var tracks = emptyList<GachaTrack>()
        try {
            var next = 0
            while (true) {
                while (!room.tryAcquire(200, TimeUnit.MILLISECONDS)) if (stopped) return
                if (stopped) return
                if (tracks.isEmpty()) tracks = open()
                val from = info.pillarFrom?.toInt() ?: 0
                val set = synchronized(frames) { spare.pollFirst() } ?: tracks.map { GachaPlanes(it.width, it.height) }
                val got = tracks.indices.map { (it >= 2 && next < from) || tracks[it].next(set[it]) }
                if (got.any { !it }) return
                val f = Frame(next, set[0], set[1], set.getOrNull(2)?.takeIf { next >= from }, set)
                synchronized(frames) { frames.addLast(f) }
                next++
                if (next == info.frames.toInt()) {
                    if (!loops) return
                    next = 0
                    tracks.forEach { it.close() }
                    tracks = emptyList()
                }
            }
        } finally {
            tracks.forEach { it.close() }
        }
    }

    private fun open(): List<GachaTrack> {
        val out = ArrayList<GachaTrack>()
        try {
            names.forEach { out += GachaTrack(context, "${info.name}_$it") }
        } catch (e: Exception) {
            out.forEach { it.close() }
            throw e
        }
        return out
    }

    companion object {
        private const val AHEAD = 4

        /** 動かない絵 (1 枚ずつの場面の背景) を全部のコマまとめて読む。読めなければ空。 */
        fun stills(context: Context): List<GachaPlanes> = runCatching {
            val t = GachaTrack(context, "still")
            try {
                buildList {
                    while (size < 4) {
                        val p = GachaPlanes(t.width, t.height)
                        if (!t.next(p)) break
                        add(p)
                    }
                }
            } finally {
                t.close()
            }
        }.getOrDefault(emptyList())
    }
}
