package com.fugaif.imaslivedb.ui.produce

import android.app.Application
import android.content.Context
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.fugaif.imaslivedb.data.model.JstDay
import com.fugaif.imaslivedb.data.model.Event
import com.fugaif.imaslivedb.data.model.Idol
import com.fugaif.imaslivedb.data.model.Show
import com.fugaif.imaslivedb.data.local.BrandRoleStore
import com.fugaif.imaslivedb.di.AppModule
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import org.json.JSONArray
import org.json.JSONObject
import kotlinx.coroutines.async
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import uniffi.imas_core.PDesk
import uniffi.imas_core.PDeskBrandOption
import uniffi.imas_core.PDeskItem
import uniffi.imas_core.pDeskDefaultBrandIds
import uniffi.imas_core.pDeskMergeReadIds
import uniffi.imas_core.pDeskFirstReadBeforeMs
import uniffi.imas_core.PDeskFilter
import uniffi.imas_core.PDeskNoteInput
import uniffi.imas_core.PDeskPersonal
import uniffi.imas_core.PDeskRequest
import uniffi.imas_core.attendanceStatus
import uniffi.imas_core.nextShowIndex
import uniffi.imas_core.pDeskFirstDays

/** いちばん上の札に出す次のライブ (iOS `NextLive`)。 */
data class PDeskNextLive(
    val show: Show,
    val event: Event,
    /** 参加予定 (公演 / イベントの参加マーク)。false ならお気に入りのライブ。 */
    val isPlanned: Boolean,
    /** 公演まで何日か (0 = 今日)。 */
    val daysUntil: UInt?
)

data class PDeskUiState(
    val nextLive: PDeskNextLive? = null,
    val pickedIdols: List<Idol> = emptyList(),
    val filter: PDeskFilter = PDeskFilter.ALL,
    val desk: PDesk? = null,
    val isLoadingMore: Boolean = false,
    /** タブの印に出す未読の数。 */
    val unreadCount: Int = 0,
    /** 既読にした行の id (画面の未読の点を消すのに使う)。 */
    val readIds: Set<String> = emptySet(),
    val brandOptions: List<PDeskBrandOption> = emptyList(),
    /** いま絞っているブランド (空 = すべて)。 */
    val brandIds: List<String> = emptyList()
) {
    /** 未読か (どの行も見たら既読。投票の依頼も)。 */
    fun isUnread(item: PDeskItem): Boolean = item.isUnread && !(item.marksReadOnView && item.id in readIds)

    val pickSeed: String? get() = pickedIdols.firstOrNull()?.color
}

/**
 * Pデスク (iOS `PDeskView`)。材料 (`GET /desk`・ノート・手応え・端末の印) を集め、
 * 何をどの順に出すかはコア (`p_desk.rs`) に任せる。
 */
class PDeskViewModel(app: Application) : AndroidViewModel(app) {
    private val module = AppModule.from(app)
    private val marks = module.userMarkRepository

    private val _uiState = MutableStateFlow(PDeskUiState())
    val uiState: StateFlow<PDeskUiState> = _uiState.asStateFlow()

    private var days: UInt = pDeskFirstDays()
    private var deskJson: String? = null
    private var notes: List<PDeskNoteInput> = emptyList()
    private var personal = PDeskPersonal(
        pickIdolIds = emptyList(), attendedShowIds = emptyList(), plannedEventIds = emptyList(), pinnedShowId = null,
        votedPollIds = emptyList(), newMyLyrics = 0u, newMyGoods = 0u,
        readIds = emptyList(), readBeforeMs = 0L, seenBeforeMs = null
    )
    private val prefs = app.getSharedPreferences("p_desk", Context.MODE_PRIVATE)
    private var reads = Reads.load(prefs)
    /** この画面を開いたときの「前に見た時刻」(開いている間は動かさない = 線が動かない)。 */
    private var seenBeforeThisVisit: Long? = null
    private var pending = Reads()
    private var pushJob: Job? = null
    /** 自分で選んだブランド (null = 設定の担当ブランドに合わせる)。 */
    private var chosenBrands: List<String>? =
        prefs.getString(KEY_BRANDS, null)?.let { j -> JSONArray(j).let { a -> (0 until a.length()).map { a.getString(it) } } }

    init {
        if (!reads.initialized) {
            // 初めて開いたときは今日の分だけを未読にする (いきなり 2 週間ぶんを未読にしない。時刻はコア)。
            reads = reads.copy(
                readBefore = maxOf(reads.readBefore, pDeskFirstReadBeforeMs(System.currentTimeMillis() / 1000)),
                initialized = true
            )
            reads.save(prefs)
        }
        _uiState.value = _uiState.value.copy(readIds = reads.ids.toSet())
    }

    private fun brandIds(): List<String> =
        chosenBrands ?: pDeskDefaultBrandIds(BrandRoleStore.json(getApplication()), _uiState.value.brandOptions)

    fun toggleBrand(id: String) {
        val ids = brandIds().toMutableList()
        if (!ids.remove(id)) ids += id
        setBrands(ids)
    }

    /** すべて ([]) / 担当ブランドに合わせる (null)。 */
    fun setBrands(ids: List<String>?) {
        chosenBrands = ids
        prefs.edit().apply { if (ids == null) remove(KEY_BRANDS) else putString(KEY_BRANDS, JSONArray(ids).toString()) }.apply()
        viewModelScope.launch { rebuild() }
    }

    /** 画面を開いた。 */
    fun beginVisit() {
        if (seenBeforeThisVisit == null) seenBeforeThisVisit = reads.lastSeen.takeIf { it > 0 }
    }

    /** 画面を離れた (いまを「最後に見た時刻」に)。 */
    fun endVisit() {
        reads = reads.copy(lastSeen = maxOf(reads.lastSeen, System.currentTimeMillis()))
        pending = pending.copy(lastSeen = reads.lastSeen)
        reads.save(prefs)
        seenBeforeThisVisit = null
        schedulePush()
    }

    /** 行を読んだ (押した・しばらく見えていた)。 */
    fun markRead(item: PDeskItem) {
        if (!item.marksReadOnView || item.id in reads.ids) return
        val wasUnread = _uiState.value.isUnread(item)
        reads = reads.copy(ids = pDeskMergeReadIds(reads.ids, listOf(item.id)))
        pending = pending.copy(ids = pending.ids + item.id)
        reads.save(prefs)
        _uiState.value = _uiState.value.copy(
            readIds = reads.ids.toSet(),
            unreadCount = if (wasUnread) (_uiState.value.unreadCount - 1).coerceAtLeast(0) else _uiState.value.unreadCount
        )
        schedulePush()
    }

    /** すべて既読。 */
    fun markAllRead() {
        viewModelScope.launch {
            val all = runCatching { module.snapshotStoreProvider.query { it.pDesk(request(PDeskFilter.ALL)) } }.getOrNull()
            val ids = all?.days?.flatMap { d -> d.items }?.filter { it.marksReadOnView }?.map { it.id }.orEmpty()
            reads = reads.copy(ids = pDeskMergeReadIds(reads.ids, ids), readBefore = maxOf(reads.readBefore, System.currentTimeMillis()))
            pending = pending.copy(ids = pending.ids + ids, readBefore = reads.readBefore)
            reads.save(prefs)
            _uiState.value = _uiState.value.copy(readIds = reads.ids.toSet())
            schedulePush()
            rebuild()
        }
    }

    private fun merge(server: Reads) {
        reads = reads.copy(
            ids = pDeskMergeReadIds(reads.ids, server.ids),
            readBefore = maxOf(reads.readBefore, server.readBefore),
            lastSeen = maxOf(reads.lastSeen, server.lastSeen)
        )
        reads.save(prefs)
        _uiState.value = _uiState.value.copy(readIds = reads.ids.toSet())
    }

    /** 書き込みはまとめて少し遅らせる。ログイン中だけ。 */
    private fun schedulePush() {
        if (!module.authService.state.value.isSignedIn) { pending = Reads(); return }
        pushJob?.cancel()
        pushJob = viewModelScope.launch {
            delay(3000)
            val delta = pending
            pending = Reads()
            module.deskApi.putReads(delta.ids, delta.readBefore, delta.lastSeen)?.let { merge(it) }
        }
    }

    /** 画面が前面に来るたびに呼ぶ。 */
    fun refresh() {
        viewModelScope.launch {
            val json = async { module.deskApi.deskJson(days) }
            val serverReads = async { if (module.authService.state.value.isSignedIn) module.deskApi.reads() else null }
            val pollResults = async { if (module.authService.state.value.isSignedIn) module.deskApi.pollResultsJson(days) else null }
            val options = runCatching { module.snapshotStoreProvider.query { it.pDeskBrandOptions() } }.getOrNull()
            if (options != null) _uiState.value = _uiState.value.copy(brandOptions = options)
            val picks = marks.pickedIdols()
            val attendedShowIds = marks.attendedShowMarks().map { it.showId }.toSet()
            val attendedEventIds = marks.attendedEventIds()
            val plannedEventIds = attendedEventIds + marks.favoriteEventIds()
            val next = resolveNextLive(attendedShowIds, attendedEventIds, plannedEventIds)
            module.contributionFeedbackService.refresh()
            val feedback = module.contributionFeedbackService.feedback.value
            personal = PDeskPersonal(
                pickIdolIds = picks.map { it.id },
                attendedShowIds = attendedShowIds.toList(),
                plannedEventIds = plannedEventIds.toList(),
                // いちばん上の札は出さない (2026-12-06 オーナー判断) ので、次のライブも予定の行として流す。
                pinnedShowId = null,
                votedPollIds = module.localPollVoteLog.allEntries().keys.toList(),
                newMyLyrics = (feedback?.lyrics?.newPublishedCount ?: 0).coerceAtLeast(0).toUInt(),
                newMyGoods = (feedback?.newGoodTotal ?: 0).coerceAtLeast(0).toUInt(),
                readIds = emptyList(), readBeforeMs = 0L, seenBeforeMs = null,
                pollResultsJson = pollResults.await()
            )
            serverReads.await()?.let { merge(it) }
            // 読めなかったときは前の材料で並べ直す (ネットが切れても消さない)。
            json.await()?.let { deskJson = it }
            _uiState.value = _uiState.value.copy(nextLive = next, pickedIdols = picks)
            rebuild()
        }
    }

    fun select(filter: PDeskFilter) {
        if (filter == _uiState.value.filter) return
        _uiState.value = _uiState.value.copy(filter = filter)
        viewModelScope.launch { rebuild() }
    }

    fun loadMore(next: UInt) {
        if (_uiState.value.isLoadingMore) return
        _uiState.value = _uiState.value.copy(isLoadingMore = true)
        viewModelScope.launch {
            val results = async { if (module.authService.state.value.isSignedIn) module.deskApi.pollResultsJson(next) else null }
            module.deskApi.deskJson(next)?.let {
                days = next
                deskJson = it
                results.await()?.let { r -> personal = personal.copy(pollResultsJson = r) }
                rebuild()
            }
            _uiState.value = _uiState.value.copy(isLoadingMore = false)
        }
    }

    private fun request(filter: PDeskFilter) = PDeskRequest(
        nowEpochSeconds = System.currentTimeMillis() / 1000, filter = filter, days = days,
        deskJson = deskJson, notes = notes,
        personal = personal.copy(readIds = reads.ids, readBeforeMs = reads.readBefore, seenBeforeMs = seenBeforeThisVisit),
        brandIds = brandIds()
    )

    private suspend fun rebuild() {
        val request = request(_uiState.value.filter)
        val desk = runCatching { module.snapshotStoreProvider.query { it.pDesk(request) } }.getOrNull() ?: return
        _uiState.value = _uiState.value.copy(desk = desk, unreadCount = desk.unreadCount.toInt(), brandIds = request.brandIds)
    }

    /** 端末の既読 (ログイン中は API と足し合わせる)。足し方 (重複・上限) はコア。 */
    data class Reads(
        val ids: List<String> = emptyList(),
        val readBefore: Long = 0L,
        val lastSeen: Long = 0L,
        /** 初めて開いたときの既定 (今日の分だけを未読にする) を入れたか。 */
        val initialized: Boolean = false
    ) {
        fun save(prefs: android.content.SharedPreferences) {
            prefs.edit().putString(KEY_READS, JSONObject()
                .put("ids", JSONArray(ids)).put("readBefore", readBefore).put("lastSeen", lastSeen)
                .put("initialized", initialized).toString()).apply()
        }

        companion object {
            fun load(prefs: android.content.SharedPreferences): Reads = runCatching {
                val o = JSONObject(prefs.getString(KEY_READS, null) ?: return Reads())
                val a = o.getJSONArray("ids")
                Reads((0 until a.length()).map { a.getString(it) }, o.optLong("readBefore"), o.optLong("lastSeen"), o.optBoolean("initialized"))
            }.getOrDefault(Reads())
        }
    }

    private companion object {
        const val KEY_READS = "reads.v1"
        const val KEY_BRANDS = "brands.v1"
    }

    /**
     * 参加予定 (公演 / イベントの参加マーク) かお気に入りのイベントのうち、今日以降でいちばん早い公演。
     * 「今日以降でいちばん早い」と何日後かはコア (`nextShowIndex` / `attendanceStatus`)。
     */
    private suspend fun resolveNextLive(
        attendedShowIds: Set<String>,
        attendedEventIds: Set<String>,
        wholeEventIds: Set<String>
    ): PDeskNextLive? {
        val today = JstDay.today()
        val events = module.eventRepository
        val showEventIds = attendedShowIds.mapNotNull { events.fetchShowInfo(it)?.show?.eventId }.toSet()
        val candidates = mutableListOf<Pair<Show, Event>>()
        for (eventId in wholeEventIds + showEventIds) {
            val event = events.fetchEvent(eventId) ?: continue
            val shows = events.fetchShows(eventId)
            if (nextShowIndex(listOf(shows.maxOfOrNull { it.date } ?: ""), today) == null) continue
            val whole = eventId in wholeEventIds
            for (show in shows) if (whole || show.id in attendedShowIds) candidates += show to event
        }
        val i = nextShowIndex(candidates.map { it.first.date }, today) ?: return null
        val (show, event) = candidates[i.toInt()]
        val planned = show.id in attendedShowIds || event.id in attendedEventIds
        val status = attendanceStatus(listOf(show.date), emptyList(), false, today)
        return PDeskNextLive(show, event, planned, status.daysUntil)
    }
}
