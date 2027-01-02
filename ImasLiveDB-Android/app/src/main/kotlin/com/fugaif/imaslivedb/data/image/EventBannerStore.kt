package com.fugaif.imaslivedb.data.image

import android.content.Context
import android.graphics.BitmapFactory
import android.util.Log
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.text
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import org.json.JSONObject
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest

/**
 * ライブ (event) ごとのバナー画像。利用者が指定した外部 JSON の URL から取り、端末内にだけ置く。
 * iOS `ImasLiveDB/Services/EventBannerService.swift` の 1:1 移植。
 *
 * アプリにバナーの画像は同梱しない (CONTRIBUTING §2)。利用者が「ライブのバナー」の JSON の URL を決めて
 * 「読み込む」を押すと、その中の画像を取り込む。欄には [DEFAULT_SOURCE_URL] をはじめから入れておくが、
 * 押すまでは読みに行かない。新しいライブの分が後から足されるので URL を覚えておき、
 * アプリが前面に来たときに (前回から 20 時間以上たっていれば) 読み直して、増えた分・変わった分だけ取る。
 *
 * JSON は `{event_id: 値}`。値は画像の URL の文字列か、`{"banner": 画像の URL, "page": 公式ページの URL}`。
 * 置き場所は `filesDir/event_banners/`。ファイル名は event_id のハッシュ。対応は `index.json`。
 */
class EventBannerStore(context: Context) {

    data class Entry(val file: String, val source: String, val page: String?)

    data class Item(val banner: String, val page: String?)

    data class State(
        val entries: Map<String, Entry> = emptyMap(),
        val isSyncing: Boolean = false,
        /** 最後の読み込みの結果 (設定画面に出す)。 */
        val statusMessage: String = "",
        val sourceUrl: String = "",
        val lastSyncAtMillis: Long = 0L,
    )

    private val prefs = context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
    private val directory = File(context.applicationContext.filesDir, DIRECTORY).apply { mkdirs() }
    private val indexFile = File(directory, "index.json")
    private val mutex = Mutex()

    private val _state = MutableStateFlow(
        State(
            entries = readIndex(),
            sourceUrl = prefs.getString(KEY_SOURCE, "").orEmpty(),
            lastSyncAtMillis = prefs.getLong(KEY_LAST_SYNC, 0L),
        )
    )
    val state: StateFlow<State> = _state.asStateFlow()

    /** そのライブのバナーのファイル (取り込んでいなければ null)。 */
    fun bannerFile(eventId: String?): File? {
        val entry = eventId?.let { _state.value.entries[it] } ?: return null
        return File(directory, entry.file)
    }

    /** 公式ページの URL (http(s) のときだけ)。 */
    fun pageUrl(eventId: String?): String? {
        val page = eventId?.let { _state.value.entries[it]?.page } ?: return null
        return page.takeIf { it.startsWith("https://") || it.startsWith("http://") }
    }

    /** 利用者が URL の欄で「読み込む」を押したとき。URL を覚えて、すぐに読み込む。 */
    suspend fun setSource(urlString: String) {
        val trimmed = urlString.trim()
        if (!isHttpUrl(trimmed)) {
            _state.value = _state.value.copy(statusMessage = L10n.Errors.bannerBadUrl.text())
            return
        }
        prefs.edit().putString(KEY_SOURCE, trimmed).apply()
        _state.value = _state.value.copy(sourceUrl = trimmed)
        sync(force = true)
    }

    /** アプリが前面に来たときに呼ぶ。URL が設定されていて、前回から間が空いていれば読み直す。 */
    suspend fun syncIfDue() = sync(force = false)

    suspend fun sync(force: Boolean) {
        if (!mutex.tryLock()) return
        try {
            val source = _state.value.sourceUrl
            if (!isHttpUrl(source)) return
            val last = _state.value.lastSyncAtMillis
            if (!force && last > 0 && System.currentTimeMillis() - last < AUTO_INTERVAL_MS) return
            _state.value = _state.value.copy(
                isSyncing = true,
                statusMessage = if (force) L10n.Models.bannerLoading.text() else _state.value.statusMessage,
            )

            val remote = runCatching { parse(fetchBytes(URL(source))) }.getOrElse {
                Log.w(TAG, "バナーの JSON を読めなかった", it)
                _state.value = _state.value.copy(isSyncing = false, statusMessage = L10n.Errors.bannerFailed(reason = it.message ?: L10n.Errors.apiTransport.text()).text())
                return
            }
            if (remote == null) {
                _state.value = _state.value.copy(isSyncing = false, statusMessage = L10n.Errors.bannerBadJson.text())
                return
            }

            val next = _state.value.entries.toMutableMap()
            var added = 0
            var failed = 0
            // JSON から消えたライブは、端末からも消す (取り込み元が「出さない」と決めた分)。
            for (eventId in next.keys.toList()) {
                if (eventId !in remote) {
                    next.remove(eventId)?.let { withContext(Dispatchers.IO) { File(directory, it.file).delete() } }
                }
            }
            for ((eventId, item) in remote.toSortedMap()) {
                val current = next[eventId]
                if (current != null && current.source == item.banner) {
                    next[eventId] = current.copy(page = item.page)
                    continue
                }
                if (!isHttpUrl(item.banner)) {
                    failed += 1
                    continue
                }
                val ok = runCatching {
                    val bytes = fetchBytes(URL(item.banner))
                    val decodable = withContext(Dispatchers.Default) {
                        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
                        bounds.outWidth > 0 && bounds.outHeight > 0
                    }
                    if (!decodable) return@runCatching false
                    val file = fileName(eventId, bytes)
                    withContext(Dispatchers.IO) {
                        if (current != null && current.file != file) File(directory, current.file).delete()
                        File(directory, file).writeBytes(bytes)
                    }
                    next[eventId] = Entry(file, item.banner, item.page)
                    true
                }.getOrElse {
                    Log.w(TAG, "バナーを取れなかった: $eventId", it)
                    false
                }
                if (ok) added += 1 else failed += 1
                // 取り込み元のサーバに続けて投げすぎない。
                delay(REQUEST_INTERVAL_MS)
            }

            withContext(Dispatchers.IO) { writeIndex(next) }
            val now = System.currentTimeMillis()
            prefs.edit().putLong(KEY_LAST_SYNC, now).apply()
            val message = when {
                added > 0 && failed > 0 -> L10n.Models.bannerDoneAddedFailed(total = next.size, added = added, failed = failed).text()
                added > 0 -> L10n.Models.bannerDoneAdded(total = next.size, added = added).text()
                failed > 0 -> L10n.Models.bannerDoneFailed(total = next.size, failed = failed).text()
                else -> L10n.Models.bannerDone(total = next.size).text()
            }
            _state.value = _state.value.copy(
                entries = next, isSyncing = false, statusMessage = message, lastSyncAtMillis = now,
            )
        } finally {
            mutex.unlock()
        }
    }

    /** バナーを全部消し、取り込み元の URL も外す (次から自動で読み直さない)。 */
    suspend fun clearAll() = withContext(Dispatchers.IO) {
        directory.listFiles()?.forEach { it.delete() }
        prefs.edit().remove(KEY_SOURCE).remove(KEY_LAST_SYNC).apply()
        _state.value = State()
    }

    // MARK: - 中身

    private fun readIndex(): Map<String, Entry> = runCatching {
        val json = JSONObject(indexFile.readText())
        json.keys().asSequence().mapNotNull { key ->
            val o = json.optJSONObject(key) ?: return@mapNotNull null
            val file = o.optString("file").takeIf { it.isNotEmpty() } ?: return@mapNotNull null
            // ファイルが消えている分は落とす (次の読み込みで取り直す)。
            if (!File(directory, file).exists()) return@mapNotNull null
            key to Entry(file, o.optString("source"), o.optString("page").takeIf { it.isNotEmpty() })
        }.toMap()
    }.getOrDefault(emptyMap())

    private fun writeIndex(entries: Map<String, Entry>) {
        val json = JSONObject()
        entries.forEach { (key, e) ->
            json.put(key, JSONObject().apply {
                put("file", e.file)
                put("source", e.source)
                e.page?.let { put("page", it) }
            })
        }
        indexFile.writeText(json.toString())
    }

    private suspend fun fetchBytes(url: URL): ByteArray = withContext(Dispatchers.IO) {
        val connection = (url.openConnection() as HttpURLConnection).apply {
            requestMethod = "GET"
            connectTimeout = TIMEOUT_MS
            readTimeout = TIMEOUT_MS
            instanceFollowRedirects = true
        }
        try {
            val code = connection.responseCode
            if (code !in 200..299) throw IllegalStateException("HTTP $code")
            connection.inputStream.use { it.readBytes() }
        } finally {
            connection.disconnect()
        }
    }

    companion object {
        /** 「ライブのバナーを読み込む」の欄にはじめから入れておく URL。iOS `EventBannerService.defaultSourceURL` と同じ値。 */
        const val DEFAULT_SOURCE_URL =
            "https://gist.githubusercontent.com/fuga-if/17071b96fc42e1f6abba823d8bc01ed4/raw/event_banners.json"

        /** URL の欄に出す値。利用者が決めた URL があればそれを、無ければはじめから入れておく URL を出す。 */
        fun inputUrl(saved: String): String = saved.ifEmpty { DEFAULT_SOURCE_URL }

        private const val TAG = "EventBannerStore"
        private const val PREFS_NAME = "event_banners"
        private const val DIRECTORY = "event_banners"
        private const val KEY_SOURCE = "event_banner_source_url"
        private const val KEY_LAST_SYNC = "event_banner_last_sync"
        private const val TIMEOUT_MS = 15_000
        private const val REQUEST_INTERVAL_MS = 50L
        /** 自動で読み直す間隔。毎晩の更新に合わせて 1 日 1 回程度。 */
        private const val AUTO_INTERVAL_MS = 20L * 60 * 60 * 1000

        private fun isHttpUrl(s: String): Boolean =
            (s.startsWith("https://") || s.startsWith("http://")) && runCatching { URL(s).host.isNotEmpty() }.getOrDefault(false)

        /**
         * `{id: "url"}` と `{id: {"banner": "url", "page": "url"}}` のどちらも読む。
         * 読めない値の件は飛ばす (1 件の書き間違いで全部を捨てない)。JSON のオブジェクトでなければ null。
         */
        fun parse(bytes: ByteArray): Map<String, Item>? {
            val json = runCatching { JSONObject(bytes.toString(Charsets.UTF_8)) }.getOrNull() ?: return null
            val out = mutableMapOf<String, Item>()
            for (key in json.keys()) {
                when (val value = json.opt(key)) {
                    is String -> value.trim().takeIf { it.isNotEmpty() }?.let { out[key] = Item(it, null) }
                    is JSONObject -> {
                        val banner = (value.opt("banner") as? String)?.trim().orEmpty()
                        val page = (value.opt("page") as? String)?.trim()?.takeIf { it.isNotEmpty() }
                        if (banner.isNotEmpty()) out[key] = Item(banner, page)
                    }
                }
            }
            return out
        }

        /** event_id のハッシュ + 画像の形式に合う拡張子 (iOS と同じ名前になる)。 */
        fun fileName(eventId: String, bytes: ByteArray): String {
            val digest = MessageDigest.getInstance("SHA-256").digest(eventId.toByteArray(Charsets.UTF_8))
            val hex = digest.joinToString("") { "%02x".format(it) }
            val isPng = bytes.size >= 4 && bytes[0] == 0x89.toByte() && bytes[1] == 0x50.toByte() &&
                bytes[2] == 0x4E.toByte() && bytes[3] == 0x47.toByte()
            return "${hex.take(32)}.${if (isPng) "png" else "jpg"}"
        }
    }
}
