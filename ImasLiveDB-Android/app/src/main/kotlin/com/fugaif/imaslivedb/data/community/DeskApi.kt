package com.fugaif.imaslivedb.data.community

import android.util.Log
import com.fugaif.imaslivedb.data.net.WorkerHttpClient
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
                authorName = author?.optString("name")?.ifEmpty { null } ?: "匿名",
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
