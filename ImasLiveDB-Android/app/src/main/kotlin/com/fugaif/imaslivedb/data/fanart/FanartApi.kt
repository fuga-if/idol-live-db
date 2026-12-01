package com.fugaif.imaslivedb.data.fanart

import com.fugaif.imaslivedb.data.net.WorkerHttpClient
import com.fugaif.imaslivedb.data.net.WorkerResponse
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.io.IOException
import java.net.URLEncoder

/** ファンアートの API クライアント ([FanartGallery] の実装)。iOS `FanartAPI` の移植。 */
class FanartApi(private val http: WorkerHttpClient) : FanartGallery {

    override suspend fun list(scope: FanartScope?, before: String?, limit: Int): FanartPage {
        val query = buildList {
            add("limit=$limit")
            scope?.let { add("${it.key}=${enc(it.value)}") }
            before?.let { add("before=${enc(it)}") }
        }.joinToString("&")
        val json = call("GET", "/fanart?$query", authorized = false)
        return FanartPage(
            fanarts = json.optJSONArray("fanarts").objects().map(::parseFanart),
            total = json.optIntOrNull("total"),
            next = json.optStringOrNull("next")
        )
    }

    override suspend fun fanart(id: String): Fanart {
        // ログイン中は作者・モデレーターなら確認待ちも見える。
        val json = call("GET", "/fanart/${enc(id)}", authorized = http.currentSession() != null)
        return parseFanart(json.getJSONObject("fanart"))
    }

    override suspend fun artistPage(id: String): FanartArtistPage {
        val json = call("GET", "/fanart/artists/${enc(id)}", authorized = false)
        return FanartArtistPage(parseArtist(json.getJSONObject("artist")), json.optInt("published_count"))
    }

    override suspend fun myArtist(): FanartMyArtist? {
        val json = call("GET", "/me/fanart-artist")
        return json.optJSONObject("artist")?.let(::parseMyArtist)
    }

    override suspend fun saveArtist(name: String, pixivUrl: String?, xUrl: String?): FanartMyArtist {
        val body = JSONObject()
            .put("name", name)
            .put("pixiv_url", pixivUrl ?: JSONObject.NULL)
            .put("x_url", xUrl ?: JSONObject.NULL)
            .put("agreed_to_rules", true)
        val json = call("PUT", "/me/fanart-artist", body)
        return parseMyArtist(json.getJSONObject("artist"))
    }

    override suspend fun post(upload: FanartUpload): Fanart {
        val meta = JSONObject()
            .put("agreed_to_rules", true)
            .put("idol_ids", JSONArray(upload.idolIds))
            .put("song_ids", JSONArray(upload.songIds))
            .put("show_ids", JSONArray(upload.showIds))
            .put("title", upload.title ?: JSONObject.NULL)
            .put("caption", upload.caption ?: JSONObject.NULL)
            .put("source_url", upload.sourceUrl ?: JSONObject.NULL)
            .put("dhash", upload.dhash ?: JSONObject.NULL)
        val response = io {
            http.requestMultipart(
                "POST", "/fanart",
                listOf(
                    WorkerHttpClient.MultipartPart("meta", meta.toString().toByteArray(Charsets.UTF_8)),
                    WorkerHttpClient.MultipartPart("image", upload.image, "image.jpg", "image/jpeg"),
                    WorkerHttpClient.MultipartPart("thumb", upload.thumb, "thumb.jpg", "image/jpeg")
                )
            )
        }
        return parseFanart(parse(response).getJSONObject("fanart"))
    }

    override suspend fun delete(id: String) {
        call("DELETE", "/fanart/${enc(id)}")
    }

    override suspend fun setLiked(id: String, liked: Boolean): Int =
        call(if (liked) "POST" else "DELETE", "/fanart/${enc(id)}/like").optInt("like_count")

    override suspend fun myLikes(): Set<String> =
        call("GET", "/me/fanart-likes").optJSONArray("ids").strings().toSet()

    override suspend fun report(id: String, reason: String, note: String?) {
        val body = JSONObject().put("reason", reason).put("note", note ?: JSONObject.NULL)
        call("POST", "/fanart/${enc(id)}/report", body)
    }

    override suspend fun myFanarts(): List<Fanart> =
        call("GET", "/me/fanart").optJSONArray("fanarts").objects().map(::parseFanart)

    override suspend fun blockedArtists(): List<FanartArtist> =
        call("GET", "/me/fanart-blocks").optJSONArray("artists").objects().map(::parseArtist)

    override suspend fun setBlocked(artistId: String, blocked: Boolean) {
        call(if (blocked) "PUT" else "DELETE", "/me/fanart-blocks/${enc(artistId)}")
    }

    // MARK: - 通信

    private suspend fun call(method: String, path: String, body: JSONObject? = null, authorized: Boolean = true): JSONObject =
        parse(io { http.request(method, path, body, authorized) })

    private suspend fun io(block: () -> WorkerResponse): WorkerResponse = withContext(Dispatchers.IO) {
        try {
            block()
        } catch (e: IOException) {
            throw FanartException(0, "通信できませんでした。電波のよいところでもう一度お試しください。")
        }
    }

    private fun parse(response: WorkerResponse): JSONObject {
        if (!response.isSuccess) throw FanartException(response.code, failureMessage(response))
        val text = response.body
        return if (text.isNullOrBlank()) JSONObject() else JSONObject(text)
    }

    /** 失敗の理由を利用者向けの言葉に (サーバの英語の文言は出さない)。 */
    private fun failureMessage(response: WorkerResponse): String = when (response.code) {
        401 -> "ログインが必要です。"
        403 -> "この操作はできません。作者登録が済んでいるか、確かめてください。"
        404 -> "見つかりませんでした。"
        409 -> "いまの状態では、この操作はできません。"
        413 -> "絵のサイズが大きすぎて送れませんでした。"
        429 -> "しばらく時間をおいてから、もう一度お試しください。"
        503 -> "ファンアートは準備中です。"
        else -> "サーバーでうまくいきませんでした。時間をおいてもう一度お試しください。"
    }

    // MARK: - 解釈

    private fun parseArtist(o: JSONObject) = FanartArtist(
        id = o.optString("id"),
        name = o.optString("name"),
        pixivUrl = o.optStringOrNull("pixiv_url"),
        xUrl = o.optStringOrNull("x_url")
    )

    private fun parseMyArtist(o: JSONObject) = FanartMyArtist(
        id = o.optString("id"),
        name = o.optString("name"),
        pixivUrl = o.optStringOrNull("pixiv_url"),
        xUrl = o.optStringOrNull("x_url"),
        trusted = o.optBoolean("trusted")
    )

    private fun parseFanart(o: JSONObject) = Fanart(
        id = o.optString("id"),
        title = o.optStringOrNull("title"),
        caption = o.optStringOrNull("caption"),
        sourceUrl = o.optStringOrNull("source_url"),
        width = o.optInt("width"),
        height = o.optInt("height"),
        thumbWidth = o.optInt("thumb_width"),
        thumbHeight = o.optInt("thumb_height"),
        thumbUrl = o.optString("thumb_url"),
        imageUrl = o.optString("image_url"),
        artist = o.optJSONObject("artist")?.let(::parseArtist),
        idolIds = o.optJSONArray("idol_ids").strings(),
        songIds = o.optJSONArray("song_ids").strings(),
        showIds = o.optJSONArray("show_ids").strings(),
        likeCount = o.optInt("like_count"),
        publishedAt = o.optStringOrNull("published_at"),
        createdAt = o.optStringOrNull("created_at"),
        status = o.optStringOrNull("status"),
        holdReason = o.optStringOrNull("hold_reason")
    )

    private fun enc(s: String): String = URLEncoder.encode(s, "UTF-8").replace("+", "%20")
}

private fun JSONObject.optStringOrNull(name: String): String? =
    if (isNull(name)) null else optString(name).ifEmpty { null }

private fun JSONObject.optIntOrNull(name: String): Int? = if (isNull(name) || !has(name)) null else optInt(name)

private fun JSONArray?.objects(): List<JSONObject> = if (this == null) emptyList() else (0 until length()).map { getJSONObject(it) }

private fun JSONArray?.strings(): List<String> = if (this == null) emptyList() else (0 until length()).map { getString(it) }
