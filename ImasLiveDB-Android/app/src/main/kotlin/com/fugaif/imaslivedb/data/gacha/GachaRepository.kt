package com.fugaif.imaslivedb.data.gacha

import android.content.SharedPreferences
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
import uniffi.imas_core.GachaEntry
import uniffi.imas_core.GachaItemInput
import uniffi.imas_core.GachaItemKind
import uniffi.imas_core.GachaPointRuleInput
import uniffi.imas_core.GachaPointsSheet
import uniffi.imas_core.GachaTitleInput
import uniffi.imas_core.gachaDefaultCost
import uniffi.imas_core.gachaDrawButtons
import uniffi.imas_core.gachaKindId
import uniffi.imas_core.gachaNotEnoughText
import uniffi.imas_core.gachaPointsSheet
import uniffi.imas_core.gachaShowsEntryBand
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId

// 称号ガチャの API (imas-live-api/src/routes/gacha.ts) と状態。iOS `GachaAPI` + `GachaStore` の移植。
//
//   GET  /me/points   残高・今日ついた点・上限・値段・今日の 10 連が無料か・選べる SSR の残り・ポイントがつくこと
//   POST /gacha/draw  { count: 1 | 10, brand? } (brand は "ml" など。楽曲のガチャは "song") → 201 { draw, effect, items } / 409 not_enough_points・all_ur
//   POST /gacha/pick  { pickId, kind, id } → 201 { item, picks }  UR がもう一度出たとき、好きな SSR をもらう
//   GET  /me/titles   持っている称号と付けている称号
//   PUT  /me/title    付ける { kind, id, rarity } / 外す { kind: null }
//
// 見せ方 (値段のボタン・演出の時間割・称号の並べ方) はコア (domain::gacha)。ここは運ぶだけ。

data class GachaPoints(
    val balance: Int,
    val today: Int,
    val dailyCap: Int,
    /** ALL の 10 連の、1 日 1 回の無料。何回分か (サーバーが知らないときは null) と、今日まだ残っているか。 */
    val dailyFreeCount: Int?,
    val dailyFree: Boolean,
    val costAll: Int,
    val costBrand: Int,
    /** 楽曲のガチャ。まだ知らないサーバーなら null。 */
    val costSong: Int?,
    val rules: List<Pair<String, Int>>
)

/** UR がもう一度出たときに、好きな SSR を 1 つ選べる 1 回分。[brand] は引いたガチャ (null は ALL)。 */
data class GachaPick(val id: String, val brand: String?, val kind: String, val itemId: String, val title: String)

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
    val previewSongId: String?,
    /** もう一度出て上がったとき、持っていたレア度。 */
    val promotedFrom: String? = null,
    /** UR がもう一度出たとき、好きな SSR を選ぶための id。 */
    val pickId: String? = null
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
    val count: Int,
    /** はじめて出た日時 (ISO 8601)。 */
    val firstDrawnAt: String? = null
) {
    val coreInput: GachaTitleInput
        get() = GachaTitleInput(kind, id, rarity, title, brandId, color, count.coerceAtLeast(0).toUInt(), firstDrawnAt)
    /** P名刺に刷る形。 */
    val cardTitle: CardTitle get() = CardTitle(kind = kind, label = title, rarity = rarity)
    fun sameAs(other: GachaOwnedTitle) = kind == other.kind && id == other.id && rarity == other.rarity
}

class GachaRepository(private val http: WorkerHttpClient, private val prefs: SharedPreferences) {
    private val _points = MutableStateFlow<GachaPoints?>(null)
    val points: StateFlow<GachaPoints?> = _points.asStateFlow()
    private val _titles = MutableStateFlow<List<GachaOwnedTitle>>(emptyList())
    val titles: StateFlow<List<GachaOwnedTitle>> = _titles.asStateFlow()
    private val _worn = MutableStateFlow<GachaOwnedTitle?>(null)
    val worn: StateFlow<GachaOwnedTitle?> = _worn.asStateFlow()
    private val _titlesLoaded = MutableStateFlow(false)
    val titlesLoaded: StateFlow<Boolean> = _titlesLoaded.asStateFlow()

    private val _picks = MutableStateFlow<List<GachaPick>>(emptyList())
    /** まだ選んでいない SSR (古い順)。 */
    val picks: StateFlow<List<GachaPick>> = _picks.asStateFlow()
    /** ポイントを読んだ日 (日本時間)。日付が変わったら無料の 10 連が戻るので読み直す。 */
    private var pointsDay: String? = null
    private val _bandClosedDay = MutableStateFlow(prefs.getString(BAND_KEY, null))
    /** 開いたときの帯を閉じた日。 */
    val bandClosedDay: StateFlow<String?> = _bandClosedDay.asStateFlow()

    /** アプリを開いたときに、下に出す帯を見せるか (出すかどうかはコア)。 */
    fun showsBand(points: GachaPoints?, closedDay: String?): Boolean =
        gachaShowsEntryBand(points?.dailyFree ?: false, today(), closedDay)

    fun closeBand() {
        _bandClosedDay.value = today()
        prefs.edit().putString(BAND_KEY, today()).apply()
    }

    /** 足りない・通信の失敗。[message] は画面に出す 1 行。 */
    class DrawFailure(message: String) : Exception(message)

    val cost: GachaCost
        get() = _points.value?.let { GachaCost(it.costAll.toUInt(), it.costBrand.toUInt(), it.costSong?.toUInt()) } ?: gachaDefaultCost()

    /** 引くボタン。[brand] null は ALL。 */
    fun drawButtons(brand: String?): List<GachaDrawButton> {
        // 見本では、続けて引く流れを見られるよう残高がある扱いにする。
        if (com.fugaif.imaslivedb.BuildConfig.DEBUG && com.fugaif.imaslivedb.ui.games.GachaDemo.mode != null) {
            return gachaDrawButtons(cost, brand, false, 9999u)
        }
        val p = _points.value
        return gachaDrawButtons(cost, brand, p?.dailyFree ?: false, (p?.balance ?: 0).coerceAtLeast(0).toUInt())
    }

    fun pointsSheet(): GachaPointsSheet {
        val p = _points.value
        return gachaPointsSheet(
            p?.rules?.map { GachaPointRuleInput(it.first, it.second.coerceAtLeast(0).toUInt()) } ?: emptyList(),
            (p?.dailyCap ?: 0).toUInt()
        )
    }

    /** 持っている称号 (無ければ null)。 */
    fun owned(kind: GachaItemKind, id: String): GachaOwnedTitle? = gachaKindId(kind).let { k -> _titles.value.firstOrNull { it.kind == k && it.id == id } }

    fun isWorn(t: GachaOwnedTitle): Boolean = _worn.value?.sameAs(t) == true

    /** 入口 (Pデスク・横メニュー・帯) に出す分だけ読む。今日もう読んでいれば何もしない。 */
    suspend fun refreshEntry() = withContext(Dispatchers.IO) {
        if (pointsDay == today()) return@withContext
        try {
            loadPoints()
        } catch (e: Exception) {
            Log.w(TAG, "entry refresh failed: ${e.message}")
        }
    }

    private fun loadPoints() {
        val day = today()
        val json = http.request("GET", "/me/points").takeIf { it.isSuccess }?.body?.let { JSONObject(it) } ?: return
        _points.value = parsePoints(json)
        _picks.value = json.optJSONArray("picks").objects().map(::parsePick)
        pointsDay = day
    }

    suspend fun refresh() = withContext(Dispatchers.IO) {
        try {
            loadPoints()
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
            if (json.optString("error") == "all_ur") throw DrawFailure(L10n.Gacha.errorAllUr.text())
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
        _points.value = _points.value?.let {
            it.copy(balance = result.balance, dailyFree = it.dailyFree && !(brand == null && count == it.dailyFreeCount))
        }
        merge(result.items)
        _picks.value += result.items.mapNotNull { i -> i.pickId?.let { GachaPick(it, brand, i.kind, i.id, i.title) } }
        result
    }

    /** 好きな SSR をもらう。もらえたら true。 */
    suspend fun pick(pick: GachaPick, entry: GachaEntry): Boolean = withContext(Dispatchers.IO) {
        try {
            val body = JSONObject().put("pickId", pick.id).put("kind", gachaKindId(entry.kind)).put("id", entry.id)
            val json = http.request("POST", "/gacha/pick", body).takeIf { it.isSuccess }?.body?.let { JSONObject(it) }
            if (json != null) {
                merge(listOf(parseItem(json.getJSONObject("item"))))
                _picks.value = json.optJSONArray("picks").objects().map(::parsePick)
                return@withContext true
            }
        } catch (e: Exception) {
            Log.w(TAG, "pick failed: ${e.message}")
        }
        refresh()
        false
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
        _picks.value = emptyList()
        pointsDay = null
    }

    /** 引いた分を手元の称号に足す (一覧を開き直さなくても数が合うように)。 */
    private fun merge(items: List<GachaDrawnItem>) {
        val list = _titles.value.toMutableList()
        val now = Instant.now().toString()
        for (item in items) {
            // 同じものは 1 つだけ持つ。上がったら、前のレア度の分と入れ替える。はじめて出た日は変えない。
            val first = list.firstOrNull { it.kind == item.kind && it.id == item.id }?.firstDrawnAt
            list.removeAll { it.kind == item.kind && it.id == item.id }
            list.add(0, item.owned.copy(firstDrawnAt = first ?: now))
            // 付けている称号は、上がったレア度に付いてくる。
            _worn.value?.let { w -> if (w.kind == item.kind && w.id == item.id) _worn.value = item.owned }
        }
        _titles.value = list
    }

    private fun parsePoints(j: JSONObject): GachaPoints {
        val cost = j.optJSONObject("cost")
        return GachaPoints(
            balance = j.optInt("balance"),
            today = j.optInt("today"),
            dailyCap = j.optInt("dailyCap", 100),
            dailyFreeCount = j.optJSONObject("dailyFree")?.optInt("count"),
            dailyFree = j.optJSONObject("dailyFree")?.optBoolean("available") ?: false,
            costAll = cost?.optInt("all", 20) ?: 20,
            costBrand = cost?.optInt("brand", 30) ?: 30,
            costSong = cost?.takeIf { it.has("song") }?.optInt("song"),
            rules = j.optJSONArray("rules").objects().map { it.optString("kind") to it.optInt("points") }
        )
    }

    private fun parsePick(j: JSONObject) = GachaPick(
        id = j.optString("id"),
        brand = j.optStringOrNull("brand"),
        kind = j.optString("kind"),
        itemId = j.optString("itemId"),
        title = j.optString("title")
    )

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
        previewSongId = j.optStringOrNull("previewSongId"),
        promotedFrom = j.optStringOrNull("promotedFrom"),
        pickId = j.optStringOrNull("pickId")
    )

    private fun parseOwned(j: JSONObject) = GachaOwnedTitle(
        kind = j.optString("kind"),
        id = j.optString("id"),
        rarity = j.optString("rarity", "N"),
        title = j.optString("title"),
        brandId = j.optStringOrNull("brandId"),
        color = j.optStringOrNull("color"),
        count = j.optInt("count", 1),
        firstDrawnAt = j.optStringOrNull("firstDrawnAt")
    )

    companion object {
        private const val TAG = "GachaRepository"
        private const val BAND_KEY = "gacha_band_closed_day"

        /** 日本時間の今日 (`2026-12-27`)。 */
        fun today(): String = LocalDate.now(ZoneId.of("Asia/Tokyo")).toString()
    }
}

private fun JSONArray?.objects(): List<JSONObject> =
    if (this == null) emptyList() else (0 until length()).mapNotNull { optJSONObject(it) }

private fun JSONArray?.strings(): List<String> =
    if (this == null) emptyList() else (0 until length()).map { optString(it) }

private fun JSONObject.optStringOrNull(key: String): String? =
    if (isNull(key) || !has(key)) null else optString(key).takeIf { it.isNotEmpty() }
