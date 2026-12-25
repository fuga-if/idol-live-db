package com.fugaif.imaslivedb.data.community

import android.util.Log
import com.fugaif.imaslivedb.data.net.WorkerHttpClient
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.text
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONObject
import uniffi.imas_core.PDeskNoteInput

/**
 * Pデスクの材料 (iOS `DeskService` と `NoteService.following/popular`)。
 * `GET /desk` の応答はそのままコア (`p_desk.rs`) に渡す (読み方・並べ方はコア)。ここは通信だけ。
 */
class DeskApi(private val http: WorkerHttpClient) {

    /** `GET /desk?days=`。読めなければ null (端末のもの = 予定・誕生日だけで並べる)。 */
    suspend fun deskJson(days: UInt): String? = withContext(Dispatchers.IO) {
        try {
            val r = http.request("GET", "/desk?days=$days", authorized = false)
            if (r.isSuccess && !r.body.isNullOrEmpty()) r.body else null
        } catch (e: Exception) {
            Log.w(TAG, "GET /desk failed: ${e.message}"); null
        }
    }

    /** フォロー中の書き手のノート。誰もフォローしていない (か未ログイン) なら人気のノートを少し。 */
    suspend fun notes(isSignedIn: Boolean): List<PDeskNoteInput> = withContext(Dispatchers.IO) {
        if (isSignedIn) {
            val following = list("/me/following-notes?limit=20", authorized = true, following = true)
            if (following.isNotEmpty()) return@withContext following
        }
        list("/notes?sort=popular&limit=5", authorized = false, following = false)
    }

    /**
     * 自分が投票して締め切られたお題と投票先の順位 (`GET /me/poll-results`。ログイン中だけ呼ぶ)。
     * 応答はそのままコアに渡す。読めなければ null (コアは端末の投票の記録から結果の行を作る)。
     */
    suspend fun pollResultsJson(days: UInt): String? = withContext(Dispatchers.IO) {
        try {
            val r = http.request("GET", "/me/poll-results?days=$days", authorized = true)
            if (r.isSuccess && !r.body.isNullOrEmpty()) r.body else null
        } catch (e: Exception) {
            Log.w(TAG, "GET /me/poll-results failed: ${e.message}"); null
        }
    }

    /** 端末をまたいで揃える既読 (ログイン中だけ)。 */
    suspend fun reads(): com.fugaif.imaslivedb.ui.produce.PDeskViewModel.Reads? = withContext(Dispatchers.IO) {
        try {
            val r = http.request("GET", "/me/desk-reads", authorized = true)
            if (r.isSuccess && !r.body.isNullOrEmpty()) parseReads(JSONObject(r.body)) else null
        } catch (e: Exception) {
            Log.w(TAG, "GET /me/desk-reads failed: ${e.message}"); null
        }
    }

    /** 足すだけ (未読に戻す操作は無い)。合わせた結果が返る。 */
    suspend fun putReads(ids: List<String>, readBefore: Long, lastSeen: Long): com.fugaif.imaslivedb.ui.produce.PDeskViewModel.Reads? =
        withContext(Dispatchers.IO) {
            try {
                val body = JSONObject().put("readIds", org.json.JSONArray(ids)).put("readBefore", readBefore).put("lastSeen", lastSeen)
                val r = http.request("PUT", "/me/desk-reads", body, authorized = true)
                if (r.isSuccess && !r.body.isNullOrEmpty()) parseReads(JSONObject(r.body)) else null
            } catch (e: Exception) {
                Log.w(TAG, "PUT /me/desk-reads failed: ${e.message}"); null
            }
        }

    private fun parseReads(o: JSONObject): com.fugaif.imaslivedb.ui.produce.PDeskViewModel.Reads {
        val a = o.optJSONArray("readIds")
        return com.fugaif.imaslivedb.ui.produce.PDeskViewModel.Reads(
            ids = (0 until (a?.length() ?: 0)).map { a!!.getString(it) },
            readBefore = o.optLong("readBefore"),
            lastSeen = o.optLong("lastSeen")
        )
    }

    private fun list(path: String, authorized: Boolean, following: Boolean): List<PDeskNoteInput> = try {
        val r = http.request("GET", path, authorized = authorized)
        val arr = if (r.isSuccess && !r.body.isNullOrEmpty()) JSONObject(r.body).optJSONArray("notes") else null
        (0 until (arr?.length() ?: 0)).mapNotNull { i ->
            val n = arr!!.getJSONObject(i)
            val author = n.optJSONObject("author")
            val id = n.optString("id").ifEmpty { return@mapNotNull null }
            PDeskNoteInput(
                id = id,
                title = n.optString("title"),
                authorName = author?.optString("name")?.ifEmpty { null } ?: L10n.Models.authorAnonymous.text(),
                authorAvatarUrl = author?.takeUnless { it.isNull("avatarUrl") }?.optString("avatarUrl")?.ifEmpty { null },
                likeCount = n.optInt("likeCount").coerceAtLeast(0).toUInt(),
                publishedAt = n.optString("publishedAt"),
                following = following
            )
        }
    } catch (e: Exception) {
        Log.w(TAG, "GET $path failed: ${e.message}"); emptyList()
    }

    private companion object {
        const val TAG = "DeskApi"
    }
}
