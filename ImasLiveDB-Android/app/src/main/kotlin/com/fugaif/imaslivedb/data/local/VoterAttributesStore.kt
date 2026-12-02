package com.fugaif.imaslivedb.data.local

import android.content.Context
import android.content.SharedPreferences
import android.util.Log
import com.fugaif.imaslivedb.di.AppModule
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import org.json.JSONObject
import uniffi.imas_core.VoterAttributes
import uniffi.imas_core.VoterAttributesAccountSync
import uniffi.imas_core.voterAttributesAccountBody
import uniffi.imas_core.voterAttributesAccountSync
import uniffi.imas_core.voterAttributesFromAccount
import uniffi.imas_core.voterAttributesFromJson
import uniffi.imas_core.voterAttributesToJson
import uniffi.imas_core.voterAttrsPayload
import java.util.Calendar

/**
 * 投票に添える属性 (性別・年代・P歴・担当ブランドを添えるか)。iOS `VoterAttributesStore` と対。
 *
 * 正はログインしたアカウント (サーバの `users.voter_attrs`、`/users/me/voter-attributes`)。端末
 * (SharedPreferences `imas_settings`) には写しを持ち、通信できないときもその値で投票に添える。一度答えれば
 * 以後の投票すべてに添え、聞くのははじめての投票の 1 度だけ (別の端末でも聞き直さない)。
 *
 * 本文の組み立て・応答の読み取り・前の版の端末の値を移すかはコア (`voterAttributesAccountBody` /
 * `voterAttributesFromAccount` / `voterAttributesAccountSync`)。何を送るか (`voterAttrsPayload`) もコア。
 * 担当ブランドは設定 ([BrandRoleStore]) のメインをそのまま添える (ここでは添えるかのスイッチだけ持つ)。
 */
object VoterAttributesStore {
    /** 前の版 (端末にだけ持っていた頃) の保存。iOS の UserDefaults と同じキー。アカウントへ移したら消す。 */
    const val LEGACY_KEY = "poll_voter_attributes_json"
    /** アカウントの値の写し。サインアウトで捨てる。 */
    private const val CACHE_KEY = "poll_voter_attributes_account_json"
    /** アカウントへまだ送れていない変更があるか。 */
    private const val UNSENT_KEY = "poll_voter_attributes_unsent"
    private const val PREFS_NAME = "imas_settings"
    private const val PATH = "/users/me/voter-attributes"
    private const val TAG = "VoterAttributes"

    @Volatile private var state: MutableStateFlow<VoterAttributes>? = null
    /** このプロセスでアカウントの値を読んだ (または送れた) か。 */
    @Volatile private var loaded = false
    private val loadMutex = Mutex()
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)

    private fun flow(context: Context): MutableStateFlow<VoterAttributes> =
        state ?: synchronized(this) {
            state ?: MutableStateFlow(voterAttributesFromJson(json(context))).also { state = it }
        }

    private fun prefs(context: Context): SharedPreferences =
        context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    /** 保存の形 (バックアップに載せる)。アカウントの写しが無ければ前の版の値。どちらも無ければ空。 */
    fun json(context: Context): String =
        prefs(context).let { it.getString(CACHE_KEY, null) ?: it.getString(LEGACY_KEY, null) }.orEmpty()

    /** 今の属性 (変わると流れる)。 */
    fun attributes(context: Context): StateFlow<VoterAttributes> = flow(context).asStateFlow()

    fun current(context: Context): VoterAttributes = flow(context).value

    /** はじめての投票で聞くシートをまだ出していないか ([ensureLoaded] のあとに見る)。 */
    fun needsFirstPrompt(context: Context): Boolean = !current(context).prompted

    /** アカウントの値を読む (プロセスで 1 度)。送れていない変更があれば先に送る。通信できなければ写しのまま。 */
    suspend fun ensureLoaded(context: Context) {
        val app = context.applicationContext
        if (loaded || !AppModule.from(app).authService.state.value.isSignedIn) return
        loadMutex.withLock {
            if (loaded) return
            if (prefs(app).getBoolean(UNSENT_KEY, false)) {
                if (upload(app, current(app))) loaded = true
                return
            }
            val response = withContext(Dispatchers.IO) {
                runCatching { AppModule.from(app).workerHttpClient.request("GET", PATH) }.getOrNull()
            }
            if (response == null || !response.isSuccess) {
                Log.w(TAG, "GET $PATH failed: ${response?.code}")
                return
            }
            val account = voterAttributesFromAccount(response.body.orEmpty())
            val legacy = prefs(app).getString(LEGACY_KEY, null).orEmpty()
            when (val plan = voterAttributesAccountSync(account, legacy)) {
                is VoterAttributesAccountSync.Adopt -> { adopt(app, plan.attrs); loaded = true }
                is VoterAttributesAccountSync.UploadLegacy -> {
                    flow(app).value = plan.attrs
                    if (upload(app, plan.attrs)) loaded = true
                }
                VoterAttributesAccountSync.Empty -> {
                    adopt(app, VoterAttributes(null, null, null, false, false)); loaded = true
                }
            }
        }
    }

    /** 保存する。写しをすぐ変え、アカウントへ送る (送れなければ次に読むときに送る)。 */
    fun save(context: Context, next: VoterAttributes) {
        val app = context.applicationContext
        flow(app).value = next
        prefs(app).edit().putString(CACHE_KEY, voterAttributesToJson(next)).putBoolean(UNSENT_KEY, true).apply()
        scope.launch { upload(app, next) }
    }

    /** バックアップから戻す (保存の形のまま)。サインインしていなければ前の版の値として置き、次のサインインで移す。 */
    fun restore(context: Context, json: String) {
        if (json.isEmpty()) return
        val app = context.applicationContext
        if (AppModule.from(app).authService.state.value.isSignedIn) {
            save(app, voterAttributesFromJson(json))
        } else {
            prefs(app).edit().putString(LEGACY_KEY, json).apply()
            flow(app).value = voterAttributesFromJson(json)
        }
    }

    /** サインアウト。アカウントの写しを捨てる (別のアカウントに前の人の属性を添えない)。 */
    fun resetForSignOut(context: Context) {
        val app = context.applicationContext
        prefs(app).edit().remove(CACHE_KEY).remove(UNSENT_KEY).apply()
        loaded = false
        flow(app).value = voterAttributesFromJson(json(app))
    }

    /** 投票の本文に添える `attrs` の JSON (何も答えていなければ null)。 */
    suspend fun payload(context: Context, nowMs: Long = System.currentTimeMillis()): String? {
        val attrs = current(context)
        val mainBrandIds = if (attrs.shareBrands) {
            runCatching { BrandRoleStore.load(context, AppModule.from(context)) }.getOrNull()
                ?.rows?.filter { it.role == uniffi.imas_core.BrandRole.MAIN }?.map { it.brandId }.orEmpty()
        } else emptyList()
        val cal = Calendar.getInstance().apply { timeInMillis = nowMs }
        return voterAttrsPayload(attrs, mainBrandIds, cal.get(Calendar.YEAR).toUInt())
    }

    /** アカウントへ送り、受け付けた値を写す。 */
    private suspend fun upload(app: Context, attrs: VoterAttributes): Boolean = withContext(Dispatchers.IO) {
        val response = runCatching {
            AppModule.from(app).workerHttpClient.request("PUT", PATH, JSONObject(voterAttributesAccountBody(attrs)))
        }.getOrNull()
        if (response == null || !response.isSuccess) {
            Log.w(TAG, "PUT $PATH failed: ${response?.code}")
            return@withContext false
        }
        // 送っている間に次の変更が来ていたら、そちらを残す (その送信が写しを確定する)。
        if (attrs == current(app)) adopt(app, voterAttributesFromAccount(response.body.orEmpty()) ?: attrs)
        true
    }

    /** アカウントの値を写しにする (送れていない変更は無くなる・前の版の値はもう要らない)。 */
    private fun adopt(app: Context, attrs: VoterAttributes) {
        flow(app).value = attrs
        prefs(app).edit().putString(CACHE_KEY, voterAttributesToJson(attrs)).remove(UNSENT_KEY).remove(LEGACY_KEY).apply()
    }
}
