package com.fugaif.imaslivedb.ui.produce

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.fugaif.imaslivedb.data.model.JstDay
import com.fugaif.imaslivedb.data.model.Event
import com.fugaif.imaslivedb.data.model.Idol
import com.fugaif.imaslivedb.data.model.Show
import com.fugaif.imaslivedb.di.AppModule
import kotlinx.coroutines.async
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import uniffi.imas_core.PDesk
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
    val isLoadingMore: Boolean = false
) {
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
        votedPollIds = emptyList(), newMyLyrics = 0u, newMyGoods = 0u
    )

    /** 画面が前面に来るたびに呼ぶ。 */
    fun refresh() {
        viewModelScope.launch {
            val json = async { module.deskApi.deskJson(days) }
            val noteInputs = async { module.deskApi.notes(module.authService.state.value.isSignedIn) }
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
                pinnedShowId = next?.show?.id,
                votedPollIds = module.localPollVoteLog.allEntries().keys.toList(),
                newMyLyrics = (feedback?.lyrics?.newPublishedCount ?: 0).coerceAtLeast(0).toUInt(),
                newMyGoods = (feedback?.newGoodTotal ?: 0).coerceAtLeast(0).toUInt()
            )
            // 読めなかったときは前の材料で並べ直す (ネットが切れても消さない)。
            json.await()?.let { deskJson = it }
            notes = noteInputs.await()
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
            module.deskApi.deskJson(next)?.let {
                days = next
                deskJson = it
                rebuild()
            }
            _uiState.value = _uiState.value.copy(isLoadingMore = false)
        }
    }

    private suspend fun rebuild() {
        val request = PDeskRequest(
            nowEpochSeconds = System.currentTimeMillis() / 1000, filter = _uiState.value.filter, days = days,
            deskJson = deskJson, notes = notes, personal = personal
        )
        val desk = runCatching { module.snapshotStoreProvider.query { it.pDesk(request) } }.getOrNull() ?: return
        _uiState.value = _uiState.value.copy(desk = desk)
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
