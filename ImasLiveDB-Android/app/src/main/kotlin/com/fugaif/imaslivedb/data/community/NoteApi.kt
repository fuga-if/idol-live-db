package com.fugaif.imaslivedb.data.community

import com.fugaif.imaslivedb.data.net.WorkerHttpClient
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.text
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import uniffi.imas_core.noteImageRejectionMessage
import uniffi.imas_core.noteModerationRejectionMessage
import uniffi.imas_core.noteRejectionMessage
import uniffi.imas_core.noteReportBodyJson
import java.net.URLEncoder

/**
 * ノート (ブログ) の読み書き (`imas-live-api/src/routes/notes.ts`)。iOS `NoteService` と対。
 * 書き方の規則・断られたときの言い方はコア (`notes.rs`)。ここは通信だけ。
 */
class NoteApi(private val http: WorkerHttpClient) {

    data class Author(val name: String, val handle: String?, val avatarUrl: String?)

    /** 一覧の 1 行 (公開したノート)。 */
    data class Item(
        val id: String,
        val kind: String,
        val title: String,
        val preview: String?,
        val showIds: List<String>,
        val likeCount: Int,
        val publishedAt: String,
        val author: Author,
        /** 自分のノートだけ (`published` / `hidden`)。 */
        val status: String?
    )

    /** 1 本 (本文つき)。 */
    data class Full(val id: String, val kind: String, val title: String, val showIds: List<String>, val markdown: String)

    /** 下書きの一覧の 1 行。 */
    data class DraftItem(
        val id: String,
        val noteId: String?,
        val kind: String,
        val title: String,
        val head: String,
        val showIds: List<String>,
        val updatedAt: String
    )

    /** 下書き 1 本。[updatedAt] は最後に保存した時刻 (保存のときに送り、別の端末が先に書き換えていたら気づくため)。 */
    data class Draft(
        val id: String,
        val noteId: String?,
        val kind: String,
        val title: String,
        val markdown: String,
        val showIds: List<String>,
        val updatedAt: String?
    )

    /** 送る中身。[showIds] は参戦レポの公演 (古い順)、[noteId] は書き直しの元のノート (新しく書くなら null)。 */
    data class Payload(
        val kind: String,
        val title: String,
        val markdown: String,
        val showIds: List<String> = emptyList(),
        val noteId: String? = null
    )

    /** 下書きを残した結果。[forkedMessage] は、別の端末が先に書き換えていて新しい下書きに分けたときに出す 1 行。 */
    data class SavedDraft(val id: String, val updatedAt: String?, val forkedMessage: String?)

    /** 読む人とノートの間柄 (`GET /notes/:id/me`)。通報に要る 2 つだけ。 */
    data class ViewerState(val reported: Boolean, val mine: Boolean)

    /** 断られた (画面に出す 1 行はコアが決めたもの)。 */
    class Failure(override val message: String) : Exception(message)

    // MARK: - 読む

    suspend fun latest(): List<Item> = items(get("/notes?sort=latest", authorized = false))

    /** その公演・曲などが出てくるブログ (新しい順。`GET /notes/refs/:kind/:id`)。 */
    suspend fun refs(kind: String, id: String, limit: Int = 50): List<Item> =
        items(get("/notes/refs/$kind/${URLEncoder.encode(id, "UTF-8").replace("+", "%20")}?limit=$limit", authorized = false))

    suspend fun mine(): List<Item> = items(get("/me/notes"))

    suspend fun drafts(): List<DraftItem> {
        val arr = get("/me/note-drafts").optJSONArray("drafts") ?: return emptyList()
        return (0 until arr.length()).map { i ->
            val d = arr.getJSONObject(i)
            DraftItem(
                id = d.getString("id"), noteId = d.str("noteId"), kind = d.optString("kind"),
                title = d.optString("title"), head = d.optString("head"), showIds = shows(d),
                updatedAt = d.optString("updatedAt")
            )
        }
    }

    suspend fun note(id: String): Full {
        val n = get("/notes/$id", authorized = false).optJSONObject("note") ?: throw broken()
        return Full(n.getString("id"), n.optString("kind"), n.optString("title"), shows(n), n.optString("markdown"))
    }

    suspend fun draft(id: String): Draft {
        val d = get("/me/note-drafts/$id").optJSONObject("draft") ?: throw broken()
        return Draft(
            d.getString("id"), d.str("noteId"), d.optString("kind"), d.optString("title"),
            d.optString("markdown"), shows(d), d.str("updatedAt")
        )
    }

    // MARK: - 書く

    /**
     * 下書きを残す。[draftId] が null なら作る。[baseUpdatedAt] は書く画面が最後に読んだ・保存した時刻。
     * アプリと Web で同じ下書きを開いていて向こうが先に書き換えていたら、API は上書きせず 409 (conflict) を返すので、
     * こちらは新しい下書きに残す。
     */
    suspend fun saveDraft(p: Payload, draftId: String?, baseUpdatedAt: String?): SavedDraft = io {
        val body = body(p).apply { p.showIds.firstOrNull()?.let { put("showId", it) } }
        if (draftId != null) {
            val put = JSONObject(body.toString()).apply { baseUpdatedAt?.let { put("baseUpdatedAt", it) } }
            val r = raw("PUT", "/me/note-drafts/$draftId", put)
            if (r.isSuccess) {
                return@io SavedDraft(draftId, parse(r.body).str("updatedAt"), null)
            }
            if (!(r.code == 409 && r.body.orEmpty().contains("\"conflict\":true"))) throw rejected(r.code, r.body)
            val made = send("POST", "/me/note-drafts", body)
            return@io SavedDraft(made.getString("id"), made.str("updatedAt"), noteRejectionMessage(409u, r.body.orEmpty()))
        }
        val made = send("POST", "/me/note-drafts", body)
        SavedDraft(made.getString("id"), made.str("updatedAt"), null)
    }

    suspend fun deleteDraft(id: String) {
        runCatching { io { send("DELETE", "/me/note-drafts/$id", null) } }
    }

    /** 公開する ([Payload.noteId] があれば書き直し)。公開したノートの id を返す。 */
    suspend fun publish(p: Payload, draftId: String?): String = io {
        val body = body(p).apply {
            put("showId", p.showIds.firstOrNull() ?: JSONObject.NULL)
            draftId?.let { put("draftId", it) }
        }
        val r = send(if (p.noteId == null) "POST" else "PUT", p.noteId?.let { "/notes/$it" } ?: "/notes", body)
        r.optJSONObject("note")?.str("id") ?: p.noteId ?: throw broken()
    }

    /** 取り下げる (本人)。ページも見られなくなる。 */
    suspend fun withdraw(id: String) {
        io { send("DELETE", "/notes/$id", null, moderation = true) }
    }

    /** 写真を上げる (縮めた JPEG を渡す)。返すのは本文に差し込む URL。 */
    suspend fun uploadImage(jpeg: ByteArray): String = io {
        val r = try {
            http.upload("POST", "/notes/images", jpeg, "image/jpeg")
        } catch (e: Exception) {
            throw Failure(noteImageRejectionMessage(0u, ""))
        }
        if (!r.isSuccess) throw Failure(noteImageRejectionMessage(r.code.coerceIn(0, 65535).toUShort(), r.body.orEmpty()))
        runCatching { JSONObject(r.body.orEmpty()).getString("url") }.getOrElse { throw Failure(noteImageRejectionMessage(500u, "")) }
    }

    // MARK: - 通報

    suspend fun viewerState(id: String): ViewerState = io {
        val o = send("GET", "/notes/$id/me", null, moderation = true)
        ViewerState(reported = o.optBoolean("reported"), mine = o.optBoolean("mine"))
    }

    /** 通報する (本人のノートはサーバが断る)。[reason] は `noteReportReasons()` の wire。本文の形はコア。 */
    suspend fun report(id: String, reason: String, detail: String) {
        io { send("POST", "/notes/$id/report", JSONObject(noteReportBodyJson(reason, detail)), moderation = true) }
    }

    // MARK: - 通信

    private suspend fun <T> io(block: () -> T): T = withContext(Dispatchers.IO) { block() }

    private suspend fun get(path: String, authorized: Boolean = true): JSONObject = io { send("GET", path, null, authorized = authorized) }

    private fun raw(method: String, path: String, body: JSONObject?, authorized: Boolean = true) = try {
        http.request(method, path, body, authorized = authorized)
    } catch (e: Exception) {
        throw Failure(noteRejectionMessage(0u, ""))
    }

    /** [moderation] は断られたときの言い方 (書く側と、消す・通報する側で言葉が違う。どちらもコア)。 */
    private fun send(method: String, path: String, body: JSONObject?, authorized: Boolean = true, moderation: Boolean = false): JSONObject {
        val r = try {
            http.request(method, path, body, authorized = authorized)
        } catch (e: Exception) {
            throw rejected(0, "", moderation)
        }
        if (!r.isSuccess) throw rejected(r.code, r.body, moderation)
        return parse(r.body)
    }

    private fun parse(body: String?): JSONObject =
        runCatching { if (body.isNullOrBlank()) JSONObject() else JSONObject(body) }.getOrElse { throw broken() }

    private fun rejected(code: Int, body: String?, moderation: Boolean = false): Failure {
        val status = code.coerceIn(0, 65535).toUShort()
        return Failure(if (moderation) noteModerationRejectionMessage(status, body.orEmpty()) else noteRejectionMessage(status, body.orEmpty()))
    }

    private fun broken() = Failure(noteRejectionMessage(500u, ""))

    private fun body(p: Payload) = JSONObject()
        .put("kind", p.kind).put("title", p.title).put("markdown", p.markdown).put("showIds", JSONArray(p.showIds))
        .apply { p.noteId?.let { put("noteId", it) } }

    private fun items(o: JSONObject): List<Item> {
        val arr = o.optJSONArray("notes") ?: return emptyList()
        return (0 until arr.length()).mapNotNull { i ->
            val n = arr.getJSONObject(i)
            val id = n.str("id") ?: return@mapNotNull null
            val author = n.optJSONObject("author")
            Item(
                id = id, kind = n.optString("kind"), title = n.optString("title"), preview = n.str("preview"),
                showIds = shows(n), likeCount = n.optInt("likeCount").coerceAtLeast(0),
                publishedAt = n.optString("publishedAt"),
                author = Author(author?.str("name") ?: L10n.Models.authorAnonymous.text(), author?.str("handle"), author?.str("avatarUrl")),
                status = n.str("status")
            )
        }
    }

    /** 付けた公演。`showIds` が正、無ければ `showId` の 1 つ (`showIds` を返さない頃の API)。 */
    private fun shows(o: JSONObject): List<String> {
        o.optJSONArray("showIds")?.let { a -> return (0 until a.length()).map { a.getString(it) } }
        return listOfNotNull(o.str("showId"))
    }

    private fun JSONObject.str(key: String): String? = if (isNull(key)) null else optString(key).ifEmpty { null }
}
