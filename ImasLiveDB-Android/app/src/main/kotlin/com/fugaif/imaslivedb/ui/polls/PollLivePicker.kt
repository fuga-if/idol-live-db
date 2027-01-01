package com.fugaif.imaslivedb.ui.polls

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import com.fugaif.imaslivedb.data.model.Event
import com.fugaif.imaslivedb.data.model.Song
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.ui.components.rememberSearchFiltered
import com.fugaif.imaslivedb.ui.designsystem.ImasBadgeKind
import com.fugaif.imaslivedb.ui.designsystem.ImasBadgeSpec
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyState
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyStateKind
import com.fugaif.imaslivedb.ui.designsystem.ImasEventRow
import com.fugaif.imaslivedb.ui.designsystem.ImasLoadingState
import com.fugaif.imaslivedb.ui.designsystem.ImasSearchField
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeader
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeaderStyle
import com.fugaif.imaslivedb.ui.designsystem.ImasShowRow
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbar
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbarKind
import com.fugaif.imaslivedb.ui.theme.AppPreferences
import com.fugaif.imaslivedb.ui.theme.DS
import uniffi.imas_core.pollPerformanceKey

/** ライブか公演か。 */
enum class PollLivePickerMode { EVENT, SHOW }

/** [PollLivePicker] の 1 件。 */
private data class LivePickItem(
    val id: String,
    val title: String,
    val subtitle: String?,
    val date: String?,
    val brandId: String?,
    val event: Event?
)

/**
 * みんなの投票でライブか公演を 1 つ選ぶ画面 (選択シート。選んだ瞬間に閉じる)。iOS `PollLivePickerView` の移植。
 *
 * 参加したライブ・公演を先頭に、その下にすべて (新しい順)。名前・会場で絞る (照合はコアの `TextSearchCatalog`)。
 * 候補・主役・投票の 3 か所で同じものを使う (ライブと公演の選択はこれが唯一)。
 *
 * @param restrictedBrandIds ブランド限定のお題のときの許可ブランド (null なら全部)。
 * @param selectedIds もう選んである id (印を付けて出す)。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun PollLivePicker(
    mode: PollLivePickerMode,
    onDismiss: () -> Unit,
    onPick: (String) -> Unit,
    restrictedBrandIds: Set<String>? = null,
    selectedIds: Set<String> = emptySet()
) {
    val module = AppModule.from(LocalContext.current)
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    var items by remember { mutableStateOf<List<LivePickItem>>(emptyList()) }
    var attendedIds by remember { mutableStateOf<Set<String>>(emptySet()) }
    var isLoading by remember { mutableStateOf(true) }
    var query by remember { mutableStateOf("") }

    LaunchedEffect(mode, restrictedBrandIds) {
        val events = runCatching { module.eventRepository.fetchLiveEventsWithDate() }.getOrDefault(emptyList())
        val allowed: (String?) -> Boolean = { brand -> restrictedBrandIds == null || (brand != null && brand in restrictedBrandIds) }
        when (mode) {
            PollLivePickerMode.EVENT -> {
                attendedIds = runCatching { module.eventRepository.fetchAttendedEvents() }.getOrDefault(emptyList())
                    .map { it.event.id }.toSet()
                items = events.filter { allowed(it.event.brandId) }
                    .sortedByDescending { it.firstDate.orEmpty() }
                    .map {
                        LivePickItem(it.event.id, AppPreferences.eventDisplayName(it.event.name), it.dateRange, it.firstDate, it.event.brandId, it.event)
                    }
            }
            PollLivePickerMode.SHOW -> {
                val brandByEvent = events.associate { it.event.id to it.event.brandId }
                attendedIds = runCatching { module.userMarkRepository.attendedShowMarks() }.getOrDefault(emptyList())
                    .map { it.showId }.toSet()
                items = runCatching { module.eventRepository.fetchAllShowsWithEventName() }.getOrDefault(emptyList())
                    .filter { allowed(brandByEvent[it.eventId]) }
                    .sortedByDescending { it.date }
                    .map { show ->
                        LivePickItem(
                            show.id, show.name,
                            listOfNotNull(AppPreferences.eventDisplayName(show.eventName), show.venue).joinToString(" · "),
                            show.date, brandByEvent[show.eventId], null
                        )
                    }
            }
        }
        isLoading = false
    }

    val shown = rememberSearchFiltered(items, query) { listOf(it.title, it.subtitle) }
    val attended = shown.filter { it.id in attendedIds }

    ModalBottomSheet(onDismissRequest = onDismiss, sheetState = sheetState) {
        Column(Modifier.fillMaxWidth().fillMaxHeight(0.92f)) {
            ImasSheetToolbar(
                kind = ImasSheetToolbarKind.Read(onClose = onDismiss),
                title = if (mode == PollLivePickerMode.EVENT) L10n.Polls.liveEvents.resolve() else L10n.Polls.liveShows.resolve()
            )
            ImasSearchField(
                prompt = if (mode == PollLivePickerMode.EVENT) L10n.Polls.liveSearchEvents.resolve() else L10n.Polls.liveSearchShows.resolve(),
                text = query,
                onTextChange = { query = it },
                modifier = Modifier.padding(horizontal = DS.Space.screen, vertical = DS.Space.gapTight)
            )
            when {
                isLoading -> Box(Modifier.fillMaxSize().weight(1f), contentAlignment = Alignment.Center) { ImasLoadingState() }
                shown.isEmpty() -> Box(Modifier.fillMaxSize().weight(1f), contentAlignment = Alignment.Center) {
                    ImasEmptyState(ImasEmptyStateKind.NO_RESULTS, L10n.Polls.liveNoResults.resolve())
                }
                else -> LazyColumn(Modifier.fillMaxWidth().weight(1f)) {
                    if (attended.isNotEmpty()) {
                        item(key = "h_attended") {
                            ImasSectionHeader(
                                title = if (mode == PollLivePickerMode.EVENT) L10n.Polls.liveAttendedEvents.resolve() else L10n.Polls.liveAttendedShows.resolve(),
                                count = "${attended.size}", style = ImasSectionHeaderStyle.SMALL
                            )
                        }
                        items(attended, key = { "a_${it.id}" }) { LivePickRow(mode, it, it.id in selectedIds) { onPick(it.id); onDismiss() } }
                    }
                    item(key = "h_all") {
                        ImasSectionHeader(
                            title = if (mode == PollLivePickerMode.EVENT) L10n.Polls.liveAllEvents.resolve() else L10n.Polls.liveAllShows.resolve(),
                            count = "${shown.size}", style = ImasSectionHeaderStyle.SMALL
                        )
                    }
                    items(shown, key = { "s_${it.id}" }) { LivePickRow(mode, it, it.id in selectedIds) { onPick(it.id); onDismiss() } }
                }
            }
        }
    }
}

@Composable
private fun LivePickRow(mode: PollLivePickerMode, item: LivePickItem, selected: Boolean, onClick: () -> Unit) {
    val badges = if (selected) listOf(ImasBadgeSpec(L10n.Polls.selected.resolve(), ImasBadgeKind.POSITIVE)) else emptyList()
    when (mode) {
        PollLivePickerMode.EVENT -> item.event?.let { event ->
            ImasEventRow(event = event, date = item.date, subtitle = item.subtitle, badges = badges, onClick = onClick)
        }
        PollLivePickerMode.SHOW -> Box(Modifier.clickable(onClick = onClick)) {
            ImasShowRow(
                date = item.date.orEmpty(), title = item.title, subtitle = item.subtitle,
                brand = item.brandId, badges = badges, subtitleLineLimit = 2
            )
        }
    }
}

/**
 * 披露 (公演 × 曲) を選ぶ 2 段目: 選んだ曲の披露の一覧。1 段目の曲は [SongPollCandidatePicker] で選ぶ。
 * 決めた披露の候補 id はコアの `pollPerformanceKey` で組む。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun PollPerformancePicker(song: Song, onDismiss: () -> Unit, onPick: (String) -> Unit) {
    val module = AppModule.from(LocalContext.current)
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    var history by remember { mutableStateOf<List<com.fugaif.imaslivedb.data.model.PerformanceHistoryRow>?>(null) }
    LaunchedEffect(song.id) {
        history = runCatching { module.songRepository.fetchSongPerformanceHistory(song.id) }.getOrDefault(emptyList())
            .sortedByDescending { it.date }
    }
    ModalBottomSheet(onDismissRequest = onDismiss, sheetState = sheetState) {
        Column(Modifier.fillMaxWidth().fillMaxHeight(0.92f)) {
            ImasSheetToolbar(kind = ImasSheetToolbarKind.Read(onClose = onDismiss), title = L10n.Polls.performanceTitle.resolve())
            val rows = history
            when {
                rows == null -> Box(Modifier.fillMaxSize().weight(1f), contentAlignment = Alignment.Center) { ImasLoadingState() }
                rows.isEmpty() -> Box(Modifier.fillMaxSize().weight(1f), contentAlignment = Alignment.Center) {
                    ImasEmptyState(ImasEmptyStateKind.EMPTY, L10n.Polls.performanceEmpty.resolve())
                }
                else -> LazyColumn(Modifier.fillMaxWidth().weight(1f)) {
                    item(key = "h") {
                        ImasSectionHeader(title = L10n.Polls.performanceSection(title = song.title).resolve(), count = "${rows.size}", style = ImasSectionHeaderStyle.SMALL)
                    }
                    items(rows, key = { it.showId }) { row ->
                        Box(Modifier.clickable { onPick(pollPerformanceKey(row.showId, song.id)); onDismiss() }) {
                            ImasShowRow(
                                date = row.date, title = row.showName,
                                subtitle = "${AppPreferences.eventDisplayName(row.eventName)} · M${row.position}",
                                brand = song.brandId, subtitleLineLimit = 2
                            )
                        }
                    }
                }
            }
        }
    }
}
