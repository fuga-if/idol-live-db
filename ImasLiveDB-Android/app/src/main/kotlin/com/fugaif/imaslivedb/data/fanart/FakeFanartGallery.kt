package com.fugaif.imaslivedb.data.fanart

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import java.io.File
import java.util.Locale

/**
 * DEBUG の見本の応答 (Worker 未デプロイ・ログイン無しで画面を確かめる)。iOS `FakeFanartGallery` の移植。
 * 絵は端末のキャッシュに図形を描いた JPEG を作って file URL で渡す。
 * 切り替えは [FanartDebug] (起動の intent の `FAKE_FANART`)。
 */
class FakeFanartGallery(context: Context) : FanartGallery {
    private val dir = File(context.cacheDir, "fake_fanart").apply { mkdirs() }
    private val lock = Mutex()
    private var items = mutableListOf<Fanart>()
    private val likes = mutableSetOf<String>()
    private val blocks = mutableListOf<FanartArtist>()
    private var artist: FanartMyArtist? =
        FanartMyArtist("a_me", "ふが", "https://www.pixiv.net/users/1", "https://x.com/idollivedb", trusted = false)

    private fun seedIfNeeded(scope: FanartScope?) {
        if (items.isNotEmpty()) return
        val idolId = (scope as? FanartScope.Idol)?.value ?: "765as_天海春香"
        for (i in 0 until 14) {
            val (w, h) = SIZES[i % SIZES.size]
            val file = File(dir, "f$i.jpg")
            if (!file.exists()) file.writeBytes(draw(i, w, h))
            val author = ARTISTS[i % 3]
            val tags = mutableListOf(idolId)
            if (i % 3 == 1) tags.add("765as_如月千早")
            items.add(
                Fanart(
                    id = "f$i",
                    title = if (i % 2 == 0) "春の絵 ${i + 1}" else null,
                    caption = if (i == 0) "ライブの帰り道に描きました。" else null,
                    sourceUrl = if (i % 2 == 0) "https://www.pixiv.net/artworks/${1000 + i}" else null,
                    width = w * 2, height = h * 2, thumbWidth = w, thumbHeight = h,
                    thumbUrl = fileUrl(file), imageUrl = fileUrl(file),
                    artist = author, idolIds = tags,
                    songIds = if (i % 4 == 0) listOf("765as_ready") else emptyList(),
                    showIds = (scope as? FanartScope.Show)?.let { listOf(it.value) } ?: emptyList(),
                    likeCount = 30 - i,
                    publishedAt = String.format(Locale.ROOT, "2026-11-%02d 12:00:00", 28 - i),
                    status = if (author.id == "a_me") (if (i == 2) "pending" else "published") else null,
                    holdReason = if (i == 2) "first_posts" else null
                )
            )
        }
    }

    private fun fileUrl(file: File) = "file://${file.absolutePath}"

    private fun draw(i: Int, width: Int, height: Int): ByteArray {
        val (bg, mid, fg) = PALETTE[i % PALETTE.size]
        val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        paint.color = bg.toInt(); canvas.drawRect(0f, 0f, width.toFloat(), height.toFloat(), paint)
        paint.color = mid.toInt()
        val r = minOf(width, height) * 0.28f
        canvas.drawCircle(width / 2f, height * 0.36f, r, paint)
        paint.color = fg.toInt()
        canvas.drawRect(width * 0.2f, height * 0.66f, width * 0.8f, height.toFloat(), paint)
        val out = java.io.ByteArrayOutputStream()
        bitmap.compress(Bitmap.CompressFormat.JPEG, 80, out)
        bitmap.recycle()
        return out.toByteArray()
    }

    private fun visible(scope: FanartScope?): List<Fanart> = items.filter { f ->
        if (f.status != null && f.status != "published") return@filter false
        when (scope) {
            is FanartScope.Idol -> scope.value in f.idolIds
            is FanartScope.Song -> scope.value in f.songIds
            is FanartScope.Show -> scope.value in f.showIds
            is FanartScope.Artist -> f.artist?.id == scope.value
            null -> true
        }
    }

    override suspend fun list(scope: FanartScope?, before: String?, limit: Int): FanartPage = lock.withLock {
        seedIfNeeded(scope)
        val all = visible(scope)
        val start = before?.let { b -> all.indexOfFirst { it.id == b }.takeIf { it >= 0 }?.plus(1) } ?: 0
        val page = all.drop(start).take(limit)
        val next = if (start + page.size < all.size) page.lastOrNull()?.id else null
        FanartPage(page, if (before == null) all.size else null, next)
    }

    override suspend fun fanart(id: String): Fanart = lock.withLock {
        seedIfNeeded(null)
        items.firstOrNull { it.id == id } ?: throw FanartException(404, "見つかりませんでした。")
    }

    override suspend fun artistPage(id: String): FanartArtistPage = lock.withLock {
        seedIfNeeded(null)
        val a = ARTISTS.firstOrNull { it.id == id } ?: throw FanartException(404, "見つかりませんでした。")
        FanartArtistPage(a, visible(FanartScope.Artist(id)).size)
    }

    override suspend fun myArtist(): FanartMyArtist? = artist

    override suspend fun saveArtist(name: String, pixivUrl: String?, xUrl: String?): FanartMyArtist {
        val a = FanartMyArtist("a_me", name, pixivUrl, xUrl, trusted = false)
        artist = a
        return a
    }

    override suspend fun post(upload: FanartUpload): Fanart = lock.withLock {
        val file = File(dir, "post_${items.size}.jpg").also { it.writeBytes(upload.thumb) }
        val bmp = BitmapFactory.decodeByteArray(upload.thumb, 0, upload.thumb.size)
        val f = Fanart(
            id = "p${items.size}", title = upload.title, caption = upload.caption, sourceUrl = upload.sourceUrl,
            width = (bmp?.width ?: 1) * 3, height = (bmp?.height ?: 1) * 3,
            thumbWidth = bmp?.width ?: 1, thumbHeight = bmp?.height ?: 1,
            thumbUrl = fileUrl(file), imageUrl = fileUrl(file), artist = ARTISTS[2],
            idolIds = upload.idolIds, songIds = upload.songIds, showIds = upload.showIds, likeCount = 0,
            publishedAt = null, status = "pending", holdReason = "first_posts"
        )
        items.add(0, f)
        f
    }

    override suspend fun delete(id: String) {
        lock.withLock { items.removeAll { it.id == id } }
    }

    override suspend fun setLiked(id: String, liked: Boolean): Int = lock.withLock {
        if (liked) likes.add(id) else likes.remove(id)
        val i = items.indexOfFirst { it.id == id }
        if (i < 0) return 0
        items[i] = items[i].copy(likeCount = items[i].likeCount + if (liked) 1 else -1)
        items[i].likeCount
    }

    override suspend fun myLikes(): Set<String> = likes.toSet()

    override suspend fun report(id: String, reason: String, note: String?) {}

    override suspend fun myFanarts(): List<Fanart> = lock.withLock {
        seedIfNeeded(null)
        items.filter { it.artist?.id == "a_me" }.map { if (it.status == null) it.copy(status = "published") else it }
    }

    override suspend fun blockedArtists(): List<FanartArtist> = blocks.toList()

    override suspend fun setBlocked(artistId: String, blocked: Boolean) {
        blocks.removeAll { it.id == artistId }
        if (blocked) ARTISTS.firstOrNull { it.id == artistId }?.let { blocks.add(it) }
    }

    /** 投稿の画面の見本の絵 (縦長の図形の JPEG)。 */
    fun sampleImage(): ByteArray = draw(0, 1200, 1600)

    private companion object {
        val ARTISTS = listOf(
            FanartArtist("a_haru", "はるかぜ", "https://www.pixiv.net/users/11", "https://x.com/harukaze"),
            FanartArtist("a_tiki", "千早描き", null, "https://x.com/chihaya_e"),
            FanartArtist("a_me", "ふが", "https://www.pixiv.net/users/1", "https://x.com/idollivedb")
        )
        val PALETTE = listOf(
            Triple(0xFFF6D5D6L, 0xFFE22B30L, 0xFF1B1822L), Triple(0xFF1B1822L, 0xFFE22B30L, 0xFFFFE43FL),
            Triple(0xFFFFFDF8L, 0xFFE22B30L, 0xFF2743D2L), Triple(0xFFFFE43FL, 0xFFE22B30L, 0xFF1B1822L),
            Triple(0xFF2743D2L, 0xFFFFFDF8L, 0xFFB4E04BL), Triple(0xFFE22B30L, 0xFFFFFDF8L, 0xFF1B1822L),
            Triple(0xFFB4E04BL, 0xFF1B1822L, 0xFFFFFDF8L), Triple(0xFFF3E9FFL, 0xFF9238BEL, 0xFF1B1822L),
            Triple(0xFF01A860L, 0xFFFFFDF8L, 0xFFFFE43FL)
        )
        val SIZES = listOf(600 to 800, 640 to 640, 600 to 800, 640 to 480, 500 to 800, 640 to 640, 480 to 640, 640 to 400, 600 to 900)
    }
}

/** DEBUG だけの切り替え (起動の intent の `FAKE_FANART` / `FANART_PREVIEW`)。リリースでは常に無効。 */
object FanartDebug {
    @Volatile var fake: Boolean = false
}
