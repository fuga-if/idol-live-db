package com.fugaif.imaslivedb.data.version

import android.content.Context
import android.util.Log
import com.fugaif.imaslivedb.BuildConfig
import com.fugaif.imaslivedb.data.net.UrlConnectionTransport
import com.fugaif.imaslivedb.data.net.WorkerHttpClient
import com.fugaif.imaslivedb.data.net.WorkerRequest
import com.fugaif.imaslivedb.data.net.WorkerTransport
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import uniffi.imas_core.ClientPlatform
import uniffi.imas_core.appMinimumVersionFromJson
import uniffi.imas_core.appMinimumVersionPath
import uniffi.imas_core.appMinimumVersionRefreshSeconds
import uniffi.imas_core.appRequiresUpdate

/**
 * 古い版を締め出す下限 (最低バージョン。iOS `MinimumVersionGate` と同じ)。下限より古ければ
 * アプリを開けなくし、Google Play への導線だけを出す (`ForceUpdateScreen`)。
 *
 * **最後の手段。** 古い版のまま動かすと共有のデータを壊す (編集・同期の約束が変わった)
 * ときだけ使う。直した版を知らせるだけなら `UpdateAvailableAlert` の閉じられる案内で足りる。
 *
 * - 値は API の `GET /minimum-version` (wrangler.jsonc の vars)。手順は docs/MINIMUM_VERSION.md
 * - 比べ方・応答の読み方はコア (`app_version_gate.rs`)。**読めない値・空は誰も締め出さない**
 * - 前回取れた値を覚えておき、次の起動では取りに行く前から効かせる
 * - 取れなかったら覚えている値のまま (圏外で締め出しが外れない / 新たに締め出しもしない)
 */
class MinimumVersionGate(
    context: Context,
    private val currentVersion: String = BuildConfig.VERSION_NAME,
    private val transport: WorkerTransport = UrlConnectionTransport,
    private val now: () -> Long = System::currentTimeMillis
) {
    private val prefs = context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
    private val mutex = Mutex()

    private val _minimum = MutableStateFlow(prefs.getString(KEY_MINIMUM, "").orEmpty())

    /** 覚えている下限 (空 = 下限なし)。 */
    val minimum: StateFlow<String> = _minimum.asStateFlow()

    /** この版のままでは開けない。 */
    fun requiresUpdate(minimum: String = _minimum.value): Boolean = appRequiresUpdate(currentVersion, minimum)

    /** 下限を取り直す。[force] でなければ前回から取り直し間隔 (コア) が経つまで取りに行かない。 */
    suspend fun refresh(force: Boolean) {
        if (!mutex.tryLock()) return
        try {
            val elapsedMs = now() - prefs.getLong(KEY_FETCHED_AT, 0L)
            // 時計が巻き戻っていたら (経過が負) 取り直す。
            if (!force && elapsedMs >= 0 && elapsedMs < appMinimumVersionRefreshSeconds().toLong() * 1000) return
            val response = withContext(Dispatchers.IO) {
                runCatching {
                    transport.execute(
                        WorkerRequest("GET", WorkerHttpClient.BASE_URL + appMinimumVersionPath(), emptyMap(), null)
                    )
                }.getOrNull()
            } ?: return // 圏外などは覚えている値のまま
            if (response.code != 200) return
            val fetched = appMinimumVersionFromJson(response.body.orEmpty(), ClientPlatform.ANDROID) ?: return
            prefs.edit().putLong(KEY_FETCHED_AT, now()).putString(KEY_MINIMUM, fetched).apply()
            _minimum.value = fetched
            if (requiresUpdate(fetched)) Log.i(TAG, "更新が必要 current=$currentVersion minimum=$fetched")
        } finally {
            mutex.unlock()
        }
    }

    private companion object {
        const val TAG = "MinimumVersion"
        const val PREFS_NAME = "minimum_version"
        const val KEY_MINIMUM = "minimum"
        const val KEY_FETCHED_AT = "fetched_at"
    }
}
