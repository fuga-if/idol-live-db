package com.fugaif.imaslivedb.ui.filtered

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewModelScope
import com.fugaif.imaslivedb.data.model.Show
import com.fugaif.imaslivedb.data.model.VenueDirectory
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.text
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import com.fugaif.imaslivedb.ui.theme.AppPreferences
import uniffi.imas_core.groupIndicesByYearDesc

/** 一覧に出す公演 1 行ぶんの表示値。整形はすべて ViewModel 側で済ませる。 */
data class FilteredShowRowUi(
    val showId: String,
    /** 半券の日付欄 (`yyyy-MM-dd`)。年は見出しにあるので [subtitle] には含めない。 */
    val date: String,
    val title: String,
    val subtitle: String,
    val brandId: String?,
    /** 合同ライブ (複数ブランド) の行。1 ブランドの色を出すと嘘になるのでリードバーを虹色にする。 */
    val rainbow: Boolean
)

/** 年見出しと、その年の公演。 */
/** 年の塊。見出し (`2026年` / `日程未定`) はコアが付ける。 */
data class FilteredShowYearGroup(val label: String, val rows: List<FilteredShowRowUi>)

data class FilteredShowsUiState(
    val title: String = "",
    val groups: List<FilteredShowYearGroup> = emptyList(),
    val showCount: Int = 0,
    val isLoading: Boolean = true
)

/**
 * 「この会場での公演」「この日の公演」(iOS `FilteredShowsView`)。
 *
 * 会場での一覧は 20〜30 公演が数年にまたがるので、ライブ一覧と同じく**年で束ねる**。
 * 会場名・ライブ名の解決を行ごとにやると公演数ぶん問い合わせが増えるので、
 * イベントと会場マスタは 1 回ずつまとめて読んでメモリ上で突き合わせる。
 */
class FilteredShowsViewModel(
    app: Application,
    private val kind: String,
    private val value: String
) : AndroidViewModel(app) {

    private val events = AppModule.from(app).eventRepository

    private val _uiState = MutableStateFlow(FilteredShowsUiState(title = value))
    val uiState: StateFlow<FilteredShowsUiState> = _uiState.asStateFlow()

    init {
        viewModelScope.launch { load() }
    }

    private suspend fun load() {
        val shows = when (kind) {
            ShowFilterKind.VENUE -> events.fetchShowsAtVenue(value)
            ShowFilterKind.DATE -> events.fetchShowsOnDate(value)
            else -> emptyList()
        }
        if (shows.isEmpty()) {
            _uiState.value = FilteredShowsUiState(title = resolveTitle(VenueDirectory.EMPTY), isLoading = false)
            return
        }

        val directory = events.fetchVenueDirectory()
        // 行ごとに fetchEvent を撃つと公演数に比例して境界を跨ぐ。出てくるイベントを 1 回で読んで id で引く。
        val eventsById = events.fetchEventsWithDateByIds(shows.map { it.eventId }.distinct()).associateBy { it.event.id }

        // 同じ会場での一覧は全行が同じ会場なので、行に会場名を出すのは冗長。
        // 日付での一覧は行ごとに会場が違うので出す。
        val showsVenueInRow = kind != ShowFilterKind.VENUE

        // 年ごとの塊・新しい年が上・読めない日付は末尾の「日程未定」はコア。
        val groups = groupIndicesByYearDesc(shows.map { it.date })
            .map { group ->
                FilteredShowYearGroup(
                    label = group.label,
                    rows = group.indices.map { shows[it.toInt()] }.map { show ->
                        val eventWithDate = eventsById[show.eventId]
                        val event = eventWithDate?.event
                        FilteredShowRowUi(
                            showId = show.id,
                            date = show.date,
                            title = event?.name?.let { AppPreferences.eventDisplayName(it) } ?: show.name,
                            subtitle = subtitle(show, directory, showsVenueInRow),
                            brandId = event?.brandId,
                            rainbow = eventWithDate?.isJoint == true
                        )
                    }
                )
            }

        _uiState.value = FilteredShowsUiState(
            title = resolveTitle(directory),
            groups = groups,
            showCount = shows.size,
            isLoading = false
        )
    }

    /**
     * 会場一覧のタイトルは会場 ID ではなく名前で出す
     * (解決前だと "venue_京王アリーナtokyo での公演" のような ID がそのまま見えてしまう)。
     * 一覧の代表には現在名を使う — 行ごとの「当時の名前」は各行が別に解決する。
     */
    private fun resolveTitle(directory: VenueDirectory): String = when (kind) {
        ShowFilterKind.VENUE -> L10n.Models.filterTitleShowsVenue(venue = directory.venue(value)?.name ?: value).text()
        ShowFilterKind.DATE -> L10n.Models.filterTitleShowsDate(date = value).text()
        else -> value
    }

    /** 「DAY2 ・ メインアリーナ」。日付は半券の日付欄にあるのでここには出さない。 */
    private fun subtitle(show: Show, directory: VenueDirectory, showsVenueInRow: Boolean): String {
        val parts = mutableListOf<String>()
        if (show.name.isNotEmpty()) parts.add(show.name)
        val venue = directory.displayName(show) ?: show.venue
        if (showsVenueInRow && !venue.isNullOrEmpty()) {
            parts.add(venue)
        } else {
            // 同じ会場でもホールが違えば別物なので、会場名を省く代わりにホールは出す。
            show.hall?.takeIf { it.isNotEmpty() }?.let { parts.add(it) }
        }
        return parts.joinToString(" ・ ")
    }

    class Factory(
        private val app: Application,
        private val kind: String,
        private val value: String
    ) : ViewModelProvider.Factory {
        @Suppress("UNCHECKED_CAST")
        override fun <T : androidx.lifecycle.ViewModel> create(modelClass: Class<T>): T =
            FilteredShowsViewModel(app, kind, value) as T
    }
}
