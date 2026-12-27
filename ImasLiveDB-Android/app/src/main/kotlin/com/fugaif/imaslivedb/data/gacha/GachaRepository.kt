package com.fugaif.imaslivedb.data.gacha

import android.util.Log
import com.fugaif.imaslivedb.data.net.WorkerHttpClient
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.text
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import uniffi.imas_core.CardTitle
import uniffi.imas_core.GachaCost
import uniffi.imas_core.GachaDrawButton
import uniffi.imas_core.GachaItemInput
import uniffi.imas_core.GachaPointRuleInput
import uniffi.imas_core.GachaPointsSheet
import uniffi.imas_core.GachaTitleGroup
import uniffi.imas_core.GachaTitleInput
import uniffi.imas_core.GachaWornInput
import uniffi.imas_core.gachaDefaultCost
import uniffi.imas_core.gachaDrawButtons
import uniffi.imas_core.gachaNotEnoughText
import uniffi.imas_core.gachaPointsSheet
import uniffi.imas_core.gachaTitleGroups

// 称号ガチャの API (imas-live-api/src/routes/gacha.ts) と状態。iOS `GachaAPI` + `GachaStore` の移植。
//
//   GET  /me/points   残高・今日ついた点・上限・はじめの 1 回が無料か・値段・ポイントがつくこと
//   POST /gacha/draw  { count: 1 | 10, brand? } → 201 { draw, effect, items } / 409 not_enough_points
//   GET  /me/titles   持っている称号と付けている称号
//   PUT  /me/title    付ける { kind, id, rarity } / 外す { kind: null }
//
// 見せ方 (値段のボタン・演出の時間割・称号の並べ方) はコア (domain::gacha)。ここは運ぶだけ。

data class GachaPoints(
    val balance: Int,
    val today: Int,
    val dailyCap: Int,
    val firstDrawFree: Boolean,
    val costAll: Int,
    val costBrand: Int,
    val rules: List<Pair<String, Int>>
)

data class GachaDrawnItem(
    val kind: String,
    val id: String,
    val title: String,
    val brand: String?,
    val brandId: String?,
    val color: String?,
    val rarity: String,
    val from: String?,
    val isNew: Boolean,
    val count: Int,
    val previewSongId: String?
) {
    val coreInput: GachaItemInput get() = GachaItemInput(kind, id, rarity, from, color, previewSongId)
    val owned: GachaOwnedTitle get() = GachaOwnedTitle(kind, id, rarity, title, brandId, color, count)
}

data class GachaEffect(val cue: String, val closeups: List<String>, val puchun: Boolean, val urBrand: String?)

data class GachaDrawResult(val cost: Int, val balance: Int, val effect: GachaEffect, val items: List<GachaDrawnItem>)

data class GachaOwnedTitle(
    val kind: String,
    val id: String,
    val rarity: String,
    val title: String,
    val brandId: String?,
    val color: String?,
    val count: Int
) {
    val coreInput: GachaTitleInput get() = GachaTitleInput(kind, id, rarity, title, color, count.coerceAtLeast(0).toUInt())
    /** P名刺に刷る形。 */
    val cardTitle: CardTitle get() = CardTitle(kind = kind, label = title, rarity = rarity)
    fun sameAs(other: GachaOwnedTitle) = kind == other.kind && id == other.id && rarity == other.rarity
}

class GachaRepository(private val http: WorkerHttpClient) {
    private val _points = MutableStateFlow<GachaPoints?>(null)
    val points: StateFlow<GachaPoints?> = _points.asStateFlow()
    private val _titles = MutableStateFlow<List<GachaOwnedTitle>>(emptyList())
    val titles: StateFlow<List<GachaOwnedTitle>> = _titles.asStateFlow()
    private val _worn = MutableStateFlow<GachaOwnedTitle?>(null)
    val worn: StateFlow<GachaOwnedTitle?> = _worn.asStateFlow()
    private val _titlesLoaded = MutableStateFlow(false)
    val titlesLoaded: StateFlow<Boolean> = _titlesLoaded.asStateFlow()

    /** 足りない・通信の失敗。[message] は画面に出す 1 行。 */
    class DrawFailure(message: String) : Exception(message)

    val cost: GachaCost
        get() = _points.value?.let { GachaCost(it.costAll.toUInt(), it.costBrand.toUInt()) } ?: gachaDefaultCost()

    fun drawButtons(brandSelected: Boolean): List<GachaDrawButton> {
        // 見本では、続けて引く流れを見られるよう残高がある扱いにする。
        if (com.fugaif.imaslivedb.BuildConfig.DEBUG && com.fugaif.imaslivedb.ui.games.GachaDemo.mode != null) {
            return gachaDrawButtons(cost, brandSelected, false, 9999u)
        }
        val p = _points.value
        return gachaDrawButtons(cost, brandSelected, p?.firstDrawFree ?: false, (p?.balance ?: 0).coerceAtLeast(0).toUInt())
    }

    fun pointsSheet(): GachaPointsSheet {
        val p = _points.value
        return gachaPointsSheet(
            p?.rules?.map { GachaPointRuleInput(it.first, it.second.coerceAtLeast(0).toUInt()) } ?: emptyList(),
            (p?.dailyCap ?: 0).toUInt()
        )
    }

    fun titleGroups(): List<GachaTitleGroup> =
        gachaTitleGroups(_titles.value.map { it.coreInput }, _worn.value?.let { GachaWornInput(it.kind, it.id, it.rarity) })

    fun isWorn(t: GachaOwnedTitle): Boolean = _worn.value?.sameAs(t) == true

    suspend fun refresh() = withContext(Dispatchers.IO) {
        try {
            http.request("GET", "/me/points").takeIf { it.isSuccess }?.body?.let { _points.value = parsePoints(JSONObject(it)) }
            http.request("GET", "/me/titles").takeIf { it.isSuccess }?.body?.let {
                val json = JSONObject(it)
                _titles.value = json.optJSONArray("titles").objects().map(::parseOwned)
                _worn.value = json.optJSONObject("worn")?.let(::parseOwned)
                _titlesLoaded.value = true
            }
        } catch (e: Exception) {
            Log.w(TAG, "refresh failed: ${e.message}")
        }
    }

    /** 引く。足りない・失敗は [DrawFailure]。 */
    suspend fun draw(count: Int, brand: String?): GachaDrawResult = withContext(Dispatchers.IO) {
        val body = JSONObject().put("count", count)
        if (brand != null) body.put("brand", brand)
        val response = try {
            http.request("POST", "/gacha/draw", body)
        } catch (e: Exception) {
            throw DrawFailure(L10n.Gacha.errorDraw.text())
        }
        val json = response.body?.takeIf { it.isNotEmpty() }?.let { runCatching { JSONObject(it) }.getOrNull() }
        if (response.code == 409 && json != null) {
            refresh()
            throw DrawFailure(
                gachaNotEnoughText(json.optInt("balance").coerceAtLeast(0).toUInt(), json.optInt("cost").coerceAtLeast(0).toUInt())
            )
        }
        if (!response.isSuccess || json == null) throw DrawFailure(L10n.Gacha.errorDraw.text())
        val draw = json.getJSONObject("draw")
        val effect = json.getJSONObject("effect")
        val result = GachaDrawResult(
            cost = draw.optInt("cost"),
            balance = draw.optInt("balance"),
            effect = GachaEffect(
                cue = effect.optString("cue", "white"),
                closeups = effect.optJSONArray("closeups").strings(),
                puchun = effect.optBoolean("puchun"),
                urBrand = effect.optStringOrNull("urBrand")
            ),
            items = json.optJSONArray("items").objects().map(::parseItem)
        )
        _points.value = _points.value?.copy(balance = result.balance, firstDrawFree = false)
        merge(result.items)
        result
    }

    /** 名刺に付ける (null で外す)。 */
    suspend fun wear(title: GachaOwnedTitle?): Boolean = withContext(Dispatchers.IO) {
        val body = if (title == null) JSONObject().put("kind", JSONObject.NULL)
        else JSONObject().put("kind", title.kind).put("id", title.id).put("rarity", title.rarity)
        try {
            val response = http.request("PUT", "/me/title", body)
            if (!response.isSuccess) return@withContext false
            _worn.value = response.body?.let { JSONObject(it).optJSONObject("worn")?.let(::parseOwned) }
            true
        } catch (e: Exception) {
            false
        }
    }

    fun signedOut() {
        _points.value = null
        _titles.value = emptyList()
        _worn.value = null
        _titlesLoaded.value = false
    }

    /** 引いた分を手元の称号に足す (一覧を開き直さなくても数が合うように)。 */
    private fun merge(items: List<GachaDrawnItem>) {
        val list = _titles.value.toMutableList()
        for (item in items) {
            val i = list.indexOfFirst { it.kind == item.kind && it.id == item.id && it.rarity == item.rarity }
            if (i >= 0) list[i] = list[i].copy(count = item.count) else list.add(0, item.owned)
        }
        _titles.value = list
    }

    private fun parsePoints(j: JSONObject): GachaPoints {
        val cost = j.optJSONObject("cost")
        return GachaPoints(
            balance = j.optInt("balance"),
            today = j.optInt("today"),
            dailyCap = j.optInt("dailyCap", 100),
            firstDrawFree = j.optBoolean("firstDrawFree"),
            costAll = cost?.optInt("all", 20) ?: 20,
            costBrand = cost?.optInt("brand", 30) ?: 30,
            rules = j.optJSONArray("rules").objects().map { it.optString("kind") to it.optInt("points") }
        )
    }

    private fun parseItem(j: JSONObject) = GachaDrawnItem(
        kind = j.optString("kind"),
        id = j.optString("id"),
        title = j.optString("title"),
        brand = j.optStringOrNull("brand"),
        brandId = j.optStringOrNull("brandId"),
        color = j.optStringOrNull("color"),
        rarity = j.optString("rarity", "N"),
        from = j.optStringOrNull("from"),
        isNew = j.optBoolean("isNew"),
        count = j.optInt("count", 1),
        previewSongId = j.optStringOrNull("previewSongId")
    )

    private fun parseOwned(j: JSONObject) = GachaOwnedTitle(
        kind = j.optString("kind"),
        id = j.optString("id"),
        rarity = j.optString("rarity", "N"),
        title = j.optString("title"),
        brandId = j.optStringOrNull("brandId"),
        color = j.optStringOrNull("color"),
        count = j.optInt("count", 1)
    )

    private companion object {
        const val TAG = "GachaRepository"
    }
}

private fun JSONArray?.objects(): List<JSONObject> =
    if (this == null) emptyList() else (0 until length()).mapNotNull { optJSONObject(it) }

private fun JSONArray?.strings(): List<String> =
    if (this == null) emptyList() else (0 until length()).map { optString(it) }

private fun JSONObject.optStringOrNull(key: String): String? =
    if (isNull(key) || !has(key)) null else optString(key).takeIf { it.isNotEmpty() }
