package com.fugaif.imaslivedb.data.auth

import android.util.Log
import com.fugaif.imaslivedb.data.net.WorkerHttpClient
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.withContext
import org.json.JSONObject
import uniffi.imas_core.HandleCheck
import uniffi.imas_core.writerHandleCheckFromServer
import uniffi.imas_core.writerHandleSaveError

/**
 * 書き手の @ID の読み書き (`imas-live-api/src/routes/handles.ts`)。iOS `WriterHandleService` の移植。
 * 形・言い方・次に変えられる日の規則はコア (`writer_handle.rs`)。ここは通信と [AuthService] への反映だけ。
 */
class WriterHandleService(
    private val http: WorkerHttpClient,
    private val authService: AuthService
) {
    data class Mine(val handle: String?, /** 次に変えられる日時 (ISO 8601)。null なら今変えられる。 */ val changeableAt: String?)

    /** 保存の失敗。[message] はコアが決めた画面に出す 1 行。 */
    class SaveFailure(message: String) : Exception(message)

    /** 自分の @ID と次に変えられる日時。 */
    suspend fun loadMine(): Mine? = withContext(Dispatchers.IO) {
        try {
            val response = http.request("GET", "/users/me/handle")
            if (!response.isSuccess || response.body.isNullOrEmpty()) return@withContext null
            val mine = parseMine(JSONObject(response.body!!))
            authService.adoptWriterHandle(mine.handle)
            mine
        } catch (e: Exception) {
            Log.w(TAG, "loadMine failed: ${e.message}")
            null
        }
    }

    /** その @ID が使えるか (入力中に引く)。通信の失敗は UNKNOWN (保存のときにサーバがもう一度確かめる)。 */
    suspend fun check(handle: String): HandleCheck = withContext(Dispatchers.IO) {
        try {
            // ログインしていれば付ける (自分が持っていた ID は「使える」と答えてもらうため)。
            val response = http.request("GET", "/handles/$handle", authorized = authService.state.value.isSignedIn)
            if (!response.isSuccess || response.body.isNullOrEmpty()) return@withContext HandleCheck.UNKNOWN
            val json = JSONObject(response.body!!)
            writerHandleCheckFromServer(
                handle = handle,
                current = authService.state.value.writerHandle,
                available = json.optBoolean("available", false),
                reason = json.optStringOrNull("reason")
            )
        } catch (e: Exception) {
            HandleCheck.UNKNOWN
        }
    }

    /** @ID を決める・変える。失敗は [SaveFailure]。 */
    suspend fun save(handle: String): Mine = withContext(Dispatchers.IO) {
        val now = System.currentTimeMillis() / 1000
        val response = try {
            http.request("PUT", "/users/me/handle", JSONObject().put("handle", handle))
        } catch (e: Exception) {
            throw SaveFailure(writerHandleSaveError(0u, null, null, now))
        }
        val json = response.body?.takeIf { it.isNotEmpty() }?.let { runCatching { JSONObject(it) }.getOrNull() }
        if (!response.isSuccess || json == null) {
            throw SaveFailure(
                writerHandleSaveError(
                    response.code.coerceIn(0, 65535).toUShort(),
                    json?.optStringOrNull("reason"),
                    json?.optStringOrNull("changeableAt"),
                    now
                )
            )
        }
        val mine = parseMine(json)
        authService.adoptWriterHandle(mine.handle)
        mine
    }

    // MARK: - ノートを公開する前

    private val _publishGate = MutableStateFlow<CompletableDeferred<String?>?>(null)
    /** 公開の前に @ID を決める画面を待っている要求。アプリのルートが見て出す。 */
    val publishGate: StateFlow<CompletableDeferred<String?>?> = _publishGate.asStateFlow()

    /**
     * ノートを公開する前に通す。@ID が無ければ決める画面を出し、決まった @ID を返す
     * (決めずに閉じたら null。呼ぶ側は公開をやめる)。
     */
    suspend fun ensureBeforePublish(): String? {
        authService.state.value.writerHandle?.let { return it }
        loadMine()?.handle?.let { return it }
        val waiting = _publishGate.value ?: CompletableDeferred<String?>().also { _publishGate.value = it }
        return waiting.await()
    }

    /** ルートが公開前の画面を閉じたときに呼ぶ。 */
    fun finishPublishGate(handle: String?) {
        _publishGate.value?.complete(handle)
        _publishGate.value = null
    }

    private fun parseMine(json: JSONObject) = Mine(json.optStringOrNull("handle"), json.optStringOrNull("changeableAt"))

    private fun JSONObject.optStringOrNull(key: String): String? =
        if (isNull(key)) null else optString(key).ifEmpty { null }

    companion object {
        private const val TAG = "WriterHandleService"
    }
}
