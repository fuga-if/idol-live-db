package com.fugaif.imaslivedb.ui.polls

import androidx.compose.foundation.clickable
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.ErrorOutline
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.ui.components.rememberSearchFiltered
import com.fugaif.imaslivedb.ui.designsystem.ImasButton
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonRole
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonSize
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyState
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyStateKind
import com.fugaif.imaslivedb.ui.designsystem.ImasEventPickCard
import com.fugaif.imaslivedb.ui.designsystem.ImasEventPickDay
import com.fugaif.imaslivedb.ui.designsystem.ImasEventPickTrailing
import com.fugaif.imaslivedb.ui.designsystem.ImasLoadingState
import com.fugaif.imaslivedb.ui.designsystem.ImasNote
import com.fugaif.imaslivedb.ui.designsystem.ImasPickState
import com.fugaif.imaslivedb.ui.designsystem.ImasPickTray
import com.fugaif.imaslivedb.ui.designsystem.ImasQuietDay
import com.fugaif.imaslivedb.ui.designsystem.ImasQuietDays
import com.fugaif.imaslivedb.ui.designsystem.ImasQuietSegment
import com.fugaif.imaslivedb.ui.designsystem.ImasRow
import com.fugaif.imaslivedb.ui.designsystem.ImasRowDensity
import com.fugaif.imaslivedb.ui.designsystem.ImasRowLeading
import com.fugaif.imaslivedb.ui.designsystem.ImasRowTrailing
import com.fugaif.imaslivedb.ui.designsystem.ImasSearchField
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeader
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeaderStyle
import com.fugaif.imaslivedb.ui.designsystem.ImasSegmented
import com.fugaif.imaslivedb.ui.designsystem.ImasSelectionMark
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbar
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbarKind
import com.fugaif.imaslivedb.ui.designsystem.ImasVoteTray
import com.fugaif.imaslivedb.ui.theme.AppPreferences
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import uniffi.imas_core.PollLive
import uniffi.imas_core.PollLiveSong
import uniffi.imas_core.pollManualMax
import uniffi.imas_core.pollPerformanceParts
import uniffi.imas_core.pollToggleCandidates
import java.io.File

// =============================================================================
// 披露 (公演 × 曲) を、ライブ → セトリの順に選ぶ (docs/POLLS-V2.md「披露をライブから選ぶ」)。iOS PollLiveSongPicker.swift と対。
//
// PollLiveSongPicker   投票の選ぶ画面。「ライブから｜曲から」を上で切り替える。
// PollLiveSetlistSheet 候補を公演で決めたお題で、ライブ 1 本のセトリを開く。
// PollShowsPicker      お題を作る画面で、候補の公演を選ぶ。ライブまるごとか公演ごと。
// PollLiveSongsEditor  選んだライブから曲を外す (戻す)。
//
// 選べるライブ・公演の名前・曲の並びは共有コア (`poll_live_pick`) が決める。
// =============================================================================

/** 「2公演 · 59曲」。 */
@Composable
internal fun PollLive.countLabel(): String =
    "${L10n.Polls.liveShowCount(count = shows.size).resolve()} · ${L10n.Polls.liveSongCount(count = songCount.toInt()).resolve()}"

/** 「DAY1・DAY2 · 59曲」(候補の公演のカード)。 */
@Composable
internal fun PollLive.showsLabel(): String =
    "${shows.joinToString("・") { it.label }} · ${L10n.Polls.liveSongCount(count = songCount.toInt()).resolve()}"

/** 取り込んであるライブのバナー (無ければ null)。 */
@Composable
internal fun rememberLiveBanner(): (String) -> File? {
    val context = LocalContext.current
    val store = remember { AppModule.from(context).eventBannerStore }
    val saved by store.state.collectAsState()
    return remember(saved.entries) { { id: String -> store.bannerFile(id) } }
}

/** 選べるライブの一覧。参加したライブを先頭に、その下にすべて (新しい順)。名前・会場で絞る。 */
@Composable
private fun ColumnScope.PollLiveList(
    restrictedBrandIds: Set<String>?,
    query: String,
    onQueryChange: (String) -> Unit,
    listState: LazyListState,
    row: @Composable (PollLive) -> Unit
) {
    val module = AppModule.from(LocalContext.current)
    var lives by remember { mutableStateOf<List<PollLive>?>(null) }
    var attendedShowIds by remember { mutableStateOf<Set<String>>(emptySet()) }
    LaunchedEffect(restrictedBrandIds) {
        attendedShowIds = runCatching { module.userMarkRepository.attendedShowMarks() }.getOrDefault(emptyList()).map { it.showId }.toSet()
        lives = runCatching { module.eventRepository.fetchPollLives(restrictedBrandIds) }.getOrDefault(emptyList())
    }
    val shown = rememberSearchFiltered(lives.orEmpty(), query) { it.searchFields }
    val attended = remember(shown, attendedShowIds) { shown.filter { live -> live.shows.any { it.showId in attendedShowIds } } }
    ImasSearchField(
        prompt = L10n.Polls.livePickPrompt.resolve(), text = query, onTextChange = onQueryChange,
        modifier = Modifier.padding(horizontal = DS.Space.screen, vertical = DS.Space.gapTight)
    )
    when {
        lives == null -> Box(Modifier.fillMaxSize().weight(1f), contentAlignment = Alignment.Center) { ImasLoadingState() }
        shown.isEmpty() -> Box(Modifier.fillMaxSize().weight(1f), contentAlignment = Alignment.Center) {
            ImasEmptyState(ImasEmptyStateKind.NO_RESULTS, L10n.Polls.liveNoResults.resolve())
        }
        else -> LazyColumn(Modifier.fillMaxWidth().weight(1f), state = listState) {
            if (attended.isNotEmpty()) {
                item(key = "h_attended") {
                    ImasSectionHeader(title = L10n.Polls.liveAttendedEvents.resolve(), count = "${attended.size}", style = ImasSectionHeaderStyle.SMALL)
                }
                items(attended, key = { "a_${it.event.id}" }) { LiveCardCell { row(it) } }
            }
            item(key = "h_all") {
                ImasSectionHeader(title = L10n.Polls.liveAllEvents.resolve(), count = "${shown.size}", style = ImasSectionHeaderStyle.SMALL)
            }
            items(shown, key = { "s_${it.event.id}" }) { LiveCardCell { row(it) } }
        }
    }
}

@Composable
private fun LiveCardCell(content: @Composable () -> Unit) {
    Box(Modifier.padding(horizontal = DS.Space.screen, vertical = DS.Space.gapTight)) { content() }
}

/** セトリの票の操作 (画面の状態を渡すだけ。投票の送信と、はじめての投票の問いは呼び出し側)。 */
internal class PollLiveVoting(
    val votedIds: Set<String>,
    val remaining: Int,
    val isVoting: Boolean,
    val votingEntityId: String?,
    val onToggle: (entityId: String, voted: Boolean) -> Unit,
    /** 下の投票券の帯。 */
    val tray: @Composable () -> Unit
)

/** 詳細の状態から組む。投票できないとき (締切後・未ログイン) は呼ばない。 */
internal fun pollLiveVoting(state: PollDetailUiState, remaining: Int, onToggle: (String, Boolean) -> Unit) = PollLiveVoting(
    votedIds = state.detail?.entries.orEmpty().filter { it.mine }.map { it.entityId }.toSet(),
    remaining = remaining,
    isVoting = state.isVoting,
    votingEntityId = state.votingEntityId,
    onToggle = onToggle,
    tray = {
        state.tray?.let {
            ImasVoteTray(total = it.total.toInt(), used = it.used.toInt(), remainingLabel = it.remainingLabel, isBusy = state.isVoting, message = state.voteError)
        }
    }
)

/** 披露の投票の選ぶ画面 (シート)。ライブを押すと、同じシートの中でそのセトリへ進む。 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
internal fun PollLiveSongPicker(
    voting: PollLiveVoting,
    restrictedBrandIds: Set<String>?,
    onDismiss: () -> Unit,
    /** 「曲から」で曲を決めた (このあと、その曲の披露を選ぶ画面が開く)。 */
    onPickSong: (String) -> Unit
) {
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    // 0 = ライブから、1 = 曲から。
    var way by remember { mutableIntStateOf(0) }
    var opened by remember { mutableStateOf<PollLive?>(null) }
    // セトリから戻ったとき、絞り込みと位置をそのままにする。
    var query by remember { mutableStateOf("") }
    val listState = rememberLazyListState()
    val banner = rememberLiveBanner()
    val ways: @Composable () -> Unit = {
        ImasSegmented(
            labels = listOf(L10n.Polls.liveFromLive.resolve(), L10n.Polls.liveFromSong.resolve()),
            selection = way, onSelect = { way = it },
            modifier = Modifier.padding(horizontal = DS.Space.screen, vertical = DS.Space.gapTight)
        )
    }
    ModalBottomSheet(onDismissRequest = onDismiss, sheetState = sheetState) {
        val live = opened
        if (way == 1) {
            SongPollCandidatePickerContent(
                alreadySelected = emptySet(), remaining = 1, restrictedBrandIds = restrictedBrandIds, header = ways,
                onDismiss = onDismiss, onConfirm = { ids -> onDismiss(); ids.firstOrNull()?.let(onPickSong) }
            )
        } else if (live != null) {
            BackHandler { opened = null }
            SetlistContent(live, voting, ImasSheetToolbarKind.Pushed(onBack = { opened = null }, onClose = onDismiss))
        } else {
            Column(Modifier.fillMaxWidth().fillMaxHeight(0.92f)) {
                ImasSheetToolbar(kind = ImasSheetToolbarKind.Read(onClose = onDismiss), title = L10n.Polls.livePickTitle.resolve())
                ways()
                PollLiveList(restrictedBrandIds, query, { query = it }, listState) {
                    ImasEventPickCard(
                        title = AppPreferences.eventDisplayName(it.event.name), banner = banner(it.event.id), brand = it.event.brandId,
                        period = it.dateRange, detail = it.countLabel(), onClick = { opened = it }
                    )
                }
            }
        }
    }
}

/**
 * ライブ 1 本のセトリ (シート)。渡した公演と曲だけを出すので、候補に無い DAY は出ない。
 *
 * @param voting null なら曲だけを見せる (締切後・未ログイン)。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
internal fun PollLiveSetlistSheet(live: PollLive, voting: PollLiveVoting?, onDismiss: () -> Unit) {
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    ModalBottomSheet(onDismissRequest = onDismiss, sheetState = sheetState) {
        SetlistContent(live, voting, ImasSheetToolbarKind.Read(onClose = onDismiss))
    }
}

/** セトリから投票する。票を入れても閉じない (1 つのお題に続けて入れられる)。 */
@Composable
private fun SetlistContent(live: PollLive, voting: PollLiveVoting?, toolbar: ImasSheetToolbarKind) {
    val module = AppModule.from(LocalContext.current)
    var showId by remember(live) { mutableStateOf(live.shows.firstOrNull()?.showId.orEmpty()) }
    LaunchedEffect(live) {
        // 参加した公演があれば、その公演から開く。
        val attended = runCatching { module.userMarkRepository.attendedShowMarks() }.getOrDefault(emptyList()).map { it.showId }.toSet()
        live.shows.firstOrNull { it.showId in attended }?.let { showId = it.showId }
    }
    Column(Modifier.fillMaxWidth().fillMaxHeight(0.92f)) {
        ImasSheetToolbar(kind = toolbar, title = AppPreferences.eventDisplayName(live.event.name))
        LiveDays(live, showId) { showId = it }
        LiveSongRows(live, showId, Modifier.weight(1f)) { song ->
            val voted = voting != null && song.entityId in voting.votedIds
            LiveSongRow(
                song,
                if (voting == null) ImasRowTrailing.None
                else ImasRowTrailing.Custom {
                    ImasButton(
                        title = if (voted) L10n.Polls.voteDone.resolve() else L10n.Polls.voteAction.resolve(),
                        onClick = { voting.onToggle(song.entityId, voted) },
                        icon = if (voted) Icons.Filled.Check else null,
                        role = if (voted) ImasButtonRole.PRIMARY else ImasButtonRole.SECONDARY,
                        size = ImasButtonSize.SMALL,
                        isLoading = voting.isVoting && voting.votingEntityId == song.entityId,
                        enabled = (voted || voting.remaining > 0) && !voting.isVoting,
                        accessibilityLabel = "${song.title}、${if (voted) L10n.Polls.voteUndo.resolve() else L10n.Polls.voteNoun.resolve()}"
                    )
                }
            )
        }
        voting?.tray?.invoke()
    }
}

/** 候補の公演を選ぶ (お題を作る画面のシート)。ライブを押すとまるごと、下の行で公演ごとに選ぶ。 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
internal fun PollShowsPicker(selected: List<String>, onDismiss: () -> Unit, onDone: (List<String>) -> Unit) {
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    var ids by remember { mutableStateOf(selected) }
    var overLimit by remember { mutableStateOf(false) }
    var query by remember { mutableStateOf("") }
    val picked = remember(ids) { ids.toSet() }
    val banner = rememberLiveBanner()
    fun toggle(group: List<String>) {
        val next = pollToggleCandidates(ids, group)
        ids = next.ids
        overLimit = next.overLimit
    }
    ModalBottomSheet(onDismissRequest = onDismiss, sheetState = sheetState) {
        Column(Modifier.fillMaxWidth().fillMaxHeight(0.92f)) {
            ImasSheetToolbar(
                kind = ImasSheetToolbarKind.Select(onCancel = onDismiss, onFinish = { onDone(ids); onDismiss() }),
                title = L10n.Polls.createShowsTitle.resolve()
            )
            PollLiveList(null, query, { query = it }, rememberLazyListState()) { live ->
                val state = ImasPickState.of(live.shows.sumOf { show -> show.entityIds.count { it in picked } }, live.songCount.toInt())
                ImasEventPickCard(
                    title = AppPreferences.eventDisplayName(live.event.name), banner = banner(live.event.id), brand = live.event.brandId,
                    period = live.dateRange, detail = live.countLabel(), trailing = ImasEventPickTrailing.Check(state),
                    days = if (state == ImasPickState.OFF || live.shows.size < 2) emptyList() else live.shows.map { show ->
                        ImasEventPickDay(
                            label = show.label, date = show.dateLabel,
                            value = L10n.Polls.liveSongCount(count = show.entityIds.size).resolve(),
                            state = ImasPickState.of(show.entityIds.count { it in picked }, show.entityIds.size),
                            onClick = { toggle(show.entityIds) }
                        )
                    },
                    onClick = { toggle(live.shows.flatMap { it.entityIds }) }
                )
            }
            val shows = remember(ids) { ids.mapNotNull { pollPerformanceParts(it)?.showId }.toSet().size }
            val max = pollManualMax().toInt()
            ImasPickTray(
                text = "${L10n.Polls.liveShowCount(count = shows).resolve()} · ${L10n.Polls.createCandidateSongs(count = ids.size, max = max).resolve()}",
                message = if (overLimit) L10n.Polls.createOverLimit(max = max).resolve() else null
            )
        }
    }
}

/** 選んだライブのセトリから、候補の曲を外す・戻す (お題を作る画面から押して開く)。 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
internal fun PollLiveSongsEditor(live: PollLive, ids: List<String>, onIdsChange: (List<String>) -> Unit, onDismiss: () -> Unit) {
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    val picked = remember(ids) { ids.toSet() }
    // 候補のある公演から開く。
    var showId by remember(live) {
        mutableStateOf((live.shows.firstOrNull { show -> show.entityIds.any { it in picked } } ?: live.shows.firstOrNull())?.showId.orEmpty())
    }
    var overLimit by remember { mutableStateOf(false) }
    val max = pollManualMax().toInt()
    fun toggle(group: List<String>) {
        val next = pollToggleCandidates(ids, group)
        overLimit = next.overLimit
        onIdsChange(next.ids)
    }
    val group = live.shows.firstOrNull { it.showId == showId }?.entityIds.orEmpty()
    val count = group.count { it in picked }
    ModalBottomSheet(onDismissRequest = onDismiss, sheetState = sheetState) {
        Column(Modifier.fillMaxWidth().fillMaxHeight(0.92f)) {
            ImasSheetToolbar(kind = ImasSheetToolbarKind.Read(onClose = onDismiss), title = AppPreferences.eventDisplayName(live.event.name))
            LiveDays(live, showId) { showId = it }
            Row(
                Modifier.fillMaxWidth().padding(horizontal = DS.Space.screen, vertical = DS.Space.gapTight),
                horizontalArrangement = Arrangement.spacedBy(DS.Space.gap), verticalAlignment = Alignment.CenterVertically
            ) {
                Text(
                    L10n.Polls.createPickedSongs(picked = count, total = group.size).resolve(),
                    style = ImasTextRole.META.style, color = DS.ink, modifier = Modifier.weight(1f)
                )
                ImasButton(
                    title = if (count == 0) L10n.Polls.createSelectAll.resolve() else L10n.Polls.createClearAll.resolve(),
                    // 一部だけ選んでいるときは「すべて外す」。足すのは 1 曲も無いときだけ。
                    onClick = { toggle(if (count == 0) group else group.filter { it in picked }) },
                    role = ImasButtonRole.SECONDARY, size = ImasButtonSize.SMALL
                )
            }
            if (overLimit) {
                ImasNote(
                    L10n.Polls.createOverLimit(max = max).resolve(),
                    Modifier.padding(horizontal = DS.Space.screen), icon = Icons.Filled.ErrorOutline, color = DS.danger
                )
            }
            LiveSongRows(live, showId, Modifier.weight(1f)) { song ->
                val on = song.entityId in picked
                Box(
                    Modifier
                        .clickable { toggle(listOf(song.entityId)) }
                        .semantics { selected = on }
                        .alpha(if (on) 1f else 0.45f)
                ) {
                    LiveSongRow(song, ImasRowTrailing.Custom { ImasSelectionMark(isSelected = on) })
                }
            }
        }
    }
}

// MARK: - 部品

/** 公演の切り替え。1 公演だけのライブは、何の公演かを 1 行で出す。 */
@Composable
private fun LiveDays(live: PollLive, selection: String, onSelect: (String) -> Unit) {
    Box(Modifier.padding(vertical = DS.Space.gapTight)) {
        if (live.shows.size > 1) {
            ImasQuietDays(items = live.shows.map { ImasQuietDay(it.showId, it.label, it.dateLabel) }, selection = selection, onSelect = onSelect)
        } else live.shows.firstOrNull()?.let { show ->
            Text(
                listOf(show.label, show.dateLabel).filter { it.isNotEmpty() }.joinToString(" "),
                style = ImasTextRole.META.style, color = ImasTextRole.META.color,
                modifier = Modifier.padding(horizontal = DS.Space.screen)
            )
        }
    }
}

/** 公演 1 つの曲の行 (候補に入っているものだけ、セトリの順)。 */
@Composable
private fun LiveSongRows(live: PollLive, showId: String, modifier: Modifier, row: @Composable (PollLiveSong) -> Unit) {
    val module = AppModule.from(LocalContext.current)
    var songs by remember(live) { mutableStateOf<List<PollLiveSong>>(emptyList()) }
    LaunchedEffect(live) {
        songs = runCatching { module.eventRepository.fetchPollLiveSongs(live.shows.flatMap { it.entityIds }) }.getOrDefault(emptyList())
    }
    val rows = remember(songs, showId) {
        val ids = live.shows.firstOrNull { it.showId == showId }?.entityIds.orEmpty().toSet()
        songs.filter { it.entityId in ids }
    }
    LazyColumn(modifier.fillMaxWidth(), contentPadding = PaddingValues(vertical = DS.Space.gapTight)) {
        itemsIndexed(rows, key = { _, song -> song.entityId }) { index, song ->
            ImasQuietSegment(
                isFirst = index == 0, isLast = index == rows.lastIndex,
                dividerInset = if (index == 0) null else DS.Space.rowH
            ) { row(song) }
        }
    }
}

/** セトリの曲の行 (曲順・ジャケ・曲名・名義)。 */
@Composable
private fun LiveSongRow(song: PollLiveSong, trailing: ImasRowTrailing) {
    ImasRow(
        title = song.title,
        subtitle = song.credit.ifEmpty { null },
        leading = ImasRowLeading.NumberedArtwork(
            number = song.position.toString().padStart(2, '0'), title = song.title, brand = song.brandId, imageUrl = song.artworkUrl
        ),
        trailing = trailing,
        density = ImasRowDensity.COMPACT
    )
}
