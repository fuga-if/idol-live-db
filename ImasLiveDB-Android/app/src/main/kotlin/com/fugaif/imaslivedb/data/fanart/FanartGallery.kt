package com.fugaif.imaslivedb.data.fanart

/**
 * ファンアート (描いた本人が作者登録して投稿する絵) のポート。iOS `FanartGallery` の移植。
 *
 * サーバは `imas-live-api/src/routes/fanart.ts`。応答は snake_case の JSON。
 * まだ本番に出ていない間は 404 / 503 が返るので、読む側は「段ごと出さない」に倒す
 * (エラーにしない。見分けは [FanartUnavailable])。
 */
interface FanartGallery {
    /** `GET /fanart?idol=|song=|show=|artist=&before=&limit=`。新しい順。`total` は最初のページだけ。 */
    suspend fun list(scope: FanartScope?, before: String?, limit: Int): FanartPage

    /** `GET /fanart/:id`。作者の pixiv・X も入る。 */
    suspend fun fanart(id: String): Fanart

    /** `GET /fanart/artists/:artist_id`。 */
    suspend fun artistPage(id: String): FanartArtistPage

    /** `GET /me/fanart-artist`。登録が無ければ null。要ログイン。 */
    suspend fun myArtist(): FanartMyArtist?

    /** `PUT /me/fanart-artist`。要ログイン。 */
    suspend fun saveArtist(name: String, pixivUrl: String?, xUrl: String?): FanartMyArtist

    /** `POST /fanart` (multipart)。作者登録が無いと 403 なので、先に [myArtist] で確かめる。 */
    suspend fun post(upload: FanartUpload): Fanart

    /** `DELETE /fanart/:id` (作者かモデレーター)。 */
    suspend fun delete(id: String)

    /** `POST|DELETE /fanart/:id/like`。今の ♡ の数を返す。 */
    suspend fun setLiked(id: String, liked: Boolean): Int

    /** `GET /me/fanart-likes`。 */
    suspend fun myLikes(): Set<String>

    /** `POST /fanart/:id/report`。 */
    suspend fun report(id: String, reason: String, note: String?)

    /** `GET /me/fanart`。確認待ち・非公開も入る (状態つき)。 */
    suspend fun myFanarts(): List<Fanart>

    /** `GET /me/fanart-blocks`。 */
    suspend fun blockedArtists(): List<FanartArtist>

    /** `PUT|DELETE /me/fanart-blocks/:artist_id`。 */
    suspend fun setBlocked(artistId: String, blocked: Boolean)
}

/** 一覧の絞り方 (どのページから開いたか)。 */
sealed interface FanartScope {
    /** 一覧の問い合わせの鍵 (`idol` / `song` / `show` / `artist`)。 */
    val key: String
    val value: String

    data class Idol(override val value: String) : FanartScope { override val key = "idol" }
    data class Song(override val value: String) : FanartScope { override val key = "song" }
    data class Show(override val value: String) : FanartScope { override val key = "show" }
    data class Artist(override val value: String) : FanartScope { override val key = "artist" }

    companion object {
        fun of(key: String, value: String): FanartScope? = when (key) {
            "idol" -> Idol(value)
            "song" -> Song(value)
            "show" -> Show(value)
            "artist" -> Artist(value)
            else -> null
        }
    }
}

// MARK: - DTO

data class FanartArtist(
    /** 外に出す作者の id (`fanart_artists.public_id`)。 */
    val id: String,
    val name: String,
    val pixivUrl: String? = null,
    val xUrl: String? = null
)

data class Fanart(
    val id: String,
    val title: String?,
    val caption: String?,
    val sourceUrl: String?,
    val width: Int,
    val height: Int,
    val thumbWidth: Int,
    val thumbHeight: Int,
    val thumbUrl: String,
    val imageUrl: String,
    val artist: FanartArtist?,
    val idolIds: List<String>,
    val songIds: List<String>,
    val showIds: List<String>,
    val likeCount: Int,
    /** 公開した時刻 (`YYYY-MM-DD HH:MM:SS`、UTC)。確認待ちは null。 */
    val publishedAt: String?,
    val createdAt: String? = null,
    /** 自分の投稿 (`/me/fanart`・投稿の応答) にだけ入る。 */
    val status: String? = null,
    val holdReason: String? = null
) {
    /** 縦 ÷ 横 (縮小画像の大きさから。0 は正方形とみなす)。 */
    val aspect: Float get() = if (thumbWidth > 0 && thumbHeight > 0) thumbHeight.toFloat() / thumbWidth else 1f
}

data class FanartPage(val fanarts: List<Fanart>, val total: Int?, val next: String?)

data class FanartArtistPage(val artist: FanartArtist, val publishedCount: Int)

/** 自分の作者登録。 */
data class FanartMyArtist(
    val id: String,
    val name: String,
    val pixivUrl: String?,
    val xUrl: String?,
    /** 運営に 2 枚認められて、以降はすぐ公開される。 */
    val trusted: Boolean
)

/** 投稿の中身 (画像は描き直し済みの JPEG)。 */
class FanartUpload(
    val image: ByteArray,
    val thumb: ByteArray,
    val dhash: String?,
    val idolIds: List<String>,
    val songIds: List<String>,
    val showIds: List<String>,
    val title: String?,
    val caption: String?,
    val sourceUrl: String?
)

/** ファンアートの API の失敗。[status] は HTTP の状態 (通信そのものの失敗は 0)。 */
class FanartException(val status: Int, message: String) : Exception(message)

/** サーバに無い (まだ出ていない / 画像の置き場が無い) とき。段を出さない (エラーにしない)。 */
object FanartUnavailable {
    fun matches(error: Throwable): Boolean = error is FanartException && (error.status == 404 || error.status == 503)

    fun isNotFound(error: Throwable): Boolean = error is FanartException && error.status == 404
}
