package com.fugaif.imaslivedb.data.local

import android.content.Context
import android.content.SharedPreferences
import com.fugaif.imaslivedb.di.AppModule
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import uniffi.imas_core.VoterAttributes
import uniffi.imas_core.voterAgeReviewDue
import uniffi.imas_core.voterAttributesFromJson
import uniffi.imas_core.voterAttributesToJson
import uniffi.imas_core.voterAttrsPayload
import java.util.Calendar

/**
 * 投票に添える属性 (性別・年代・P歴・担当ブランドを添えるか) の端末保存。iOS `VoterAttributesStore` と対。
 *
 * 保存の形はコアの `voterAttributesToJson` の文字列 1 つ (SharedPreferences `imas_settings`)。何を送るか
 * (`voterAttrsPayload`)・年代を見直す時期 (`voterAgeReviewDue`) もコアが決める。
 * 担当ブランドは設定 ([BrandRoleStore]) のメインをそのまま添える (ここでは添えるかのスイッチだけ持つ)。
 */
object VoterAttributesStore {
    /** iOS の UserDefaults と同じキー。 */
    const val KEY = "poll_voter_attributes_json"
    private const val PREFS_NAME = "imas_settings"

    @Volatile private var state: MutableStateFlow<VoterAttributes>? = null

    private fun flow(context: Context): MutableStateFlow<VoterAttributes> =
        state ?: synchronized(this) {
            state ?: MutableStateFlow(voterAttributesFromJson(json(context))).also { state = it }
        }

    private fun prefs(context: Context): SharedPreferences =
        context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    /** 保存の形 (バックアップに載せる)。まだ一度も保存していなければ空。 */
    fun json(context: Context): String = prefs(context).getString(KEY, null).orEmpty()

    /** 今の属性 (変わると流れる)。 */
    fun attributes(context: Context): StateFlow<VoterAttributes> = flow(context).asStateFlow()

    fun current(context: Context): VoterAttributes = flow(context).value

    fun save(context: Context, next: VoterAttributes) {
        flow(context).value = next
        prefs(context).edit().putString(KEY, voterAttributesToJson(next)).apply()
    }

    /** バックアップから戻す (保存の形のまま)。 */
    fun restore(context: Context, json: String) {
        if (json.isEmpty()) return
        save(context, voterAttributesFromJson(json))
    }

    /** はじめての投票で聞くシートをまだ出していないか。 */
    fun needsFirstPrompt(context: Context): Boolean = !current(context).prompted

    /** 年代の見直しを聞く時期か (コア)。 */
    fun ageReviewDue(context: Context, nowMs: Long = System.currentTimeMillis()): Boolean =
        voterAgeReviewDue(current(context), nowMs / 1000L)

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
}
