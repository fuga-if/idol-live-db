package com.fugaif.imaslivedb.ui.lyrics

import android.app.Application
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Campaign
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.filled.Mic
import androidx.compose.material.icons.filled.Sell
import androidx.compose.material.icons.filled.Verified
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewModelScope
import androidx.lifecycle.viewmodel.compose.viewModel
import com.fugaif.imaslivedb.data.lyrics.CallGuideDashboard
import com.fugaif.imaslivedb.data.model.Song
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.components.CommunityLoginPromptDialog
import com.fugaif.imaslivedb.ui.designsystem.ImasCardList
import com.fugaif.imaslivedb.ui.designsystem.ImasChip
import com.fugaif.imaslivedb.ui.designsystem.ImasChipStyle
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyState
import com.fugaif.imaslivedb.ui.designsystem.ImasInlineLoading
import com.fugaif.imaslivedb.ui.designsystem.ImasNotice
import com.fugaif.imaslivedb.ui.designsystem.ImasNoticeKind
import com.fugaif.imaslivedb.ui.designsystem.ImasPage
import com.fugaif.imaslivedb.ui.designsystem.ImasRowDensity
import com.fugaif.imaslivedb.ui.designsystem.ImasRowDivider
import com.fugaif.imaslivedb.ui.designsystem.ImasRowTrailing
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeader
import com.fugaif.imaslivedb.ui.designsystem.ImasSongRow
import com.fugaif.imaslivedb.ui.designsystem.ImasStatGrid
import com.fugaif.imaslivedb.ui.designsystem.ImasStatTile
import com.fugaif.imaslivedb.ui.designsystem.ImasButton
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonRole
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonSize
import com.fugaif.imaslivedb.ui.settings.BackOrMeButton
import com.fugaif.imaslivedb.ui.theme.DS
import kotlinx.coroutines.Job
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import uniffi.imas_core.relativeTime
import uniffi.imas_core.relativeTimes

// =============================================================================
// コールガイドの整備状況を 1 枚にまとめた画面。iOS CallGuideDashboardView の移植。
//
// 3 セクション:
// 1. コールガイドがある曲 (読みに行く導線)
// 2. 最近の編集 (誰が書いているかを見せる)
// 3. 「コール曲」タグが付いているのに未整備 (書き手を募る導線)
//
// どの行も曲の歌詞タブを開くところまでで、編集モードへは自動で入らない。
// サーバから届くのは曲 id と件数・日時・マスク済みの表示名だけ (歌詞もコール本文も来ない)。
// =============================================================================

data class CallGuideSongRow(
    val song: Song, val callLines: Int, val callCount: Int,
    /** 記録が無い (0) ときは null。1970 年として「56年前」と出さない。 */
    val updatedAtMs: Long?, val updatedBy: String
) {
    val detailLabel: String get() = L10n.CallGuide.rowDetail(lines = callLines, calls = callCount).text()
}

data class CallGuideEditRow(
    val id: Long, val song: Song, val atMs: Long, val by: String,
    val countBefore: Int, val countAfter: Int, val linesAfter: Int
) {
    /** サーバの summary は監査用の機械文字列なので、表示文言は 4 つの数から組み立てる。 */
    val label: String
        get() = when {
            countBefore == 0 && countAfter > 0 -> L10n.CallGuide.editAdded(count = countAfter, lines = linesAfter).text()
            countAfter == 0 && countBefore > 0 -> L10n.CallGuide.editRemoved(count = countBefore).text()
            else -> L10n.CallGuide.editUpdated(before = countBefore, after = countAfter).text()
        }
}

data class CallGuideDashboardUiState(
    val isLoading: Boolean = true,
    val loadFailed: Boolean = false,
    val withCalls: List<CallGuideSongRow> = emptyList(),
    val recentEdits: List<CallGuideEditRow> = emptyList(),
    val wanted: List<Song> = emptyList(),
    val tag: CallGuideDashboard.TagStatus? = null,
    /** サーバ側の上限で打ち切られているか (断り書き用)。 */
    val withCallsTruncated: Boolean = false,
    val wantedTruncated: Boolean = false,
    /** サーバが返したのに手元の曲一覧に無く、行にできなかった件数。 */
    val droppedCount: Int = 0,
    /** サーバがこの一覧を組み立てた時刻。エッジキャッシュ越しなので「今」ではない。 */
    val generatedAtMs: Long? = null
)

class CallGuideDashboardViewModel(app: Application) : AndroidViewModel(app) {
    private val lyricsApi = AppModule.from(app).lyricsApi
    private val songRepository = AppModule.from(app).songRepository

    private val _uiState = MutableStateFlow(CallGuideDashboardUiState())
    val uiState: StateFlow<CallGuideDashboardUiState> = _uiState.asStateFlow()
    private var loadJob: Job? = null

    init { load() }

    fun load() {
        // 重なった読み込みは新しい方だけを生かす (遅れて戻った古い一覧で上書きしない)。
        loadJob?.cancel()
        loadJob = viewModelScope.launch {
            _uiState.value = _uiState.value.copy(isLoading = true)
            val response = lyricsApi.callGuideDashboard()
            if (response == null) {
                // 失敗しても既に出ている行は消さない。
                _uiState.value = _uiState.value.copy(isLoading = false, loadFailed = true)
                return@launch
            }
            // 3 セクションぶんの曲 id を 1 回で解決する。曲一覧と同じ母集合なので、派生曲 (ソロ Ver. 等) と
            // 「その他」ブランドの曲は、コールが書かれていてもこの画面には出ない (一覧が隠しているものを、
            // この画面だけが見せる状態を作らない)。落とした件数は droppedCount で断る。
            val ids = (response.songsWithCalls.map { it.songId } + response.recentEdits.map { it.songId } +
                response.taggedWithoutCalls).distinct()
            val songs = runCatching { songRepository.fetchListableSongs(ids) }.getOrDefault(emptyList())
            val byId = songs.associateBy { it.id }
            _uiState.value = CallGuideDashboardUiState(
                isLoading = false,
                withCalls = response.songsWithCalls.mapNotNull { s ->
                    byId[s.songId]?.let {
                        CallGuideSongRow(it, s.callLines, s.callCount, if (s.updatedAt > 0) s.updatedAt * 1000 else null, s.updatedBy)
                    }
                },
                recentEdits = response.recentEdits.mapNotNull { e ->
                    byId[e.songId]?.let {
                        CallGuideEditRow(e.id, it, e.at * 1000, e.by, e.callCountBefore, e.callCountAfter, e.callLinesAfter)
                    }
                },
                wanted = response.taggedWithoutCalls.mapNotNull { byId[it] },
                tag = response.callTag,
                withCallsTruncated = response.songsWithCalls.size >= WITH_CALLS_SERVER_LIMIT,
                wantedTruncated = response.taggedWithoutCalls.size >= WANTED_SERVER_LIMIT,
                droppedCount = maxOf(0, ids.size - songs.size),
                generatedAtMs = response.generatedAt * 1000
            )
        }
    }

    private companion object {
        /** サーバ側の件数上限。ここに達していたら「打ち切られた」とみなす。 */
        const val WITH_CALLS_SERVER_LIMIT = 200
        const val WANTED_SERVER_LIMIT = 100
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun CallGuideDashboardScreen(
    onBack: (() -> Unit)?,
    /** 曲の歌詞タブを開く。 */
    onOpenSongLyrics: (String) -> Unit,
    onOpenTag: (String) -> Unit,
    viewModel: CallGuideDashboardViewModel = viewModel()
) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()
    val auth by AppModule.from(LocalContext.current).authService.state.collectAsState()
    var showLogin by remember { mutableStateOf(false) }
    val now = remember(state) { System.currentTimeMillis() }

    Scaffold(
        topBar = { TopAppBar(title = { Text(L10n.Nav.destinationCallGuide.resolve()) }, navigationIcon = { BackOrMeButton(onBack) }) }
    ) { padding ->
        ImasPage(modifier = Modifier.padding(padding)) {
            Summary(state, now)
            if (state.isLoading && state.withCalls.isEmpty() && state.wanted.isEmpty()) {
                ImasInlineLoading()
            } else {
                if (state.loadFailed) {
                    ImasNotice(kind = ImasNoticeKind.WARNING, message = L10n.CallGuide.loadFailedNetwork.resolve())
                }
                WithCallsSection(state, now, onOpenSongLyrics)
                RecentEditsSection(state, now, onOpenSongLyrics)
                WantedSection(
                    state, signedIn = auth.isSignedIn,
                    // 未ログインでも押せる。押すとログインの案内へ (行き止まりにせず「なぜ書けないか」をその場で解消する)。
                    onWrite = { if (auth.isSignedIn) onOpenSongLyrics(it.id) else showLogin = true },
                    onOpenTag = onOpenTag
                )
            }
        }
    }
    if (showLogin) {
        CommunityLoginPromptDialog(message = L10n.CallGuide.signInMessage.resolve(), onDismiss = { showLogin = false })
    }
}

@Composable
private fun Summary(state: CallGuideDashboardUiState, now: Long) {
    Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
        ImasStatGrid(columns = 3) {
            ImasStatTile(icon = Icons.Filled.Campaign, value = "${state.withCalls.size}", unit = L10n.Songs.song.resolve(), label = L10n.CallGuide.statWithGuide.resolve())
            ImasStatTile(icon = Icons.Filled.Sell, value = "${state.tag?.tagged ?: 0}", unit = L10n.Songs.song.resolve(), label = L10n.CallGuide.statTagged.resolve())
            ImasStatTile(icon = Icons.Filled.Edit, value = "${state.tag?.writable ?: 0}", unit = L10n.Songs.song.resolve(), label = L10n.CallGuide.statWanted.resolve())
        }
        Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight)) {
            MetaText(L10n.CallGuide.about.resolve())
            state.generatedAtMs?.let {
                // 全端末で共有するキャッシュ (最大 30 分) 越しなので「今」ではない。
                MetaText(L10n.CallGuide.asOf(time = relativeTime(it, now)).resolve())
            }
            if (state.droppedCount > 0) {
                MetaText(L10n.CallGuide.dropped(count = state.droppedCount).resolve())
            }
        }
    }
}

@Composable
private fun WithCallsSection(state: CallGuideDashboardUiState, now: Long, onOpen: (String) -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(DS.sp3)) {
        ImasSectionHeader(title = L10n.CallGuide.withCallsTitle(count = state.withCalls.size).resolve(), tight = true)
        if (state.withCalls.isEmpty()) {
            ImasEmptyState(
                icon = Icons.Filled.Mic, title = L10n.CallGuide.withCallsEmptyTitle.resolve(),
                message = L10n.CallGuide.withCallsEmptyMessage.resolve()
            )
        } else {
            // 相対時刻の言い回しはコア。記録のある行ぶんを 1 回で引く。
            val timed = state.withCalls.filter { it.updatedAtMs != null }
            val times = remember(state.withCalls, now) {
                timed.map { it.song.id }.zip(relativeTimes(timed.map { it.updatedAtMs ?: 0 }, now)).toMap()
            }
            ImasCardList {
                state.withCalls.forEachIndexed { i, row ->
                    if (i > 0) ImasRowDivider(inset = DS.sp4)
                    SongRow(
                        row.song,
                        subtitle = listOfNotNull(row.detailLabel, times[row.song.id], row.updatedBy).joinToString(" ・ ")
                    ) { onOpen(row.song.id) }
                }
            }
            if (state.withCallsTruncated) MetaText(L10n.CallGuide.withCallsTruncated.resolve())
        }
    }
}

@Composable
private fun RecentEditsSection(state: CallGuideDashboardUiState, now: Long, onOpen: (String) -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(DS.sp3)) {
        ImasSectionHeader(title = L10n.CallGuide.recentTitle.resolve(), tight = true)
        if (state.recentEdits.isEmpty()) {
            ImasEmptyState(
                icon = Icons.Filled.Edit, title = L10n.CallGuide.recentEmptyTitle.resolve(),
                message = L10n.CallGuide.recentEmptyMessage.resolve()
            )
        } else {
            val times = remember(state.recentEdits, now) { relativeTimes(state.recentEdits.map { it.atMs }, now) }
            ImasCardList {
                state.recentEdits.forEachIndexed { i, row ->
                    if (i > 0) ImasRowDivider(inset = DS.sp4)
                    SongRow(row.song, subtitle = "${row.label} ・ ${times.getOrNull(i).orEmpty()} ・ ${row.by}") { onOpen(row.song.id) }
                }
            }
        }
    }
}

@Composable
private fun WantedSection(
    state: CallGuideDashboardUiState,
    signedIn: Boolean,
    onWrite: (Song) -> Unit,
    onOpenTag: (String) -> Unit
) {
    val tag = state.tag
    Column(verticalArrangement = Arrangement.spacedBy(DS.sp3)) {
        // 件数はサーバの内訳から出す (一覧は上限 100 件で打ち切られるため、行数とは一致しない)。
        ImasSectionHeader(
            title = tag?.let { L10n.CallGuide.wantedTitleCount(count = it.writable).resolve() } ?: L10n.CallGuide.wantedTitle.resolve(),
            tight = true
        )
        if (state.wanted.isEmpty()) {
            ImasEmptyState(
                icon = Icons.Filled.Verified, title = L10n.CallGuide.wantedEmptyTitle.resolve(),
                message = L10n.CallGuide.wantedEmptyMessage.resolve()
            )
        } else {
            ImasCardList {
                state.wanted.forEachIndexed { i, song ->
                    if (i > 0) ImasRowDivider(inset = DS.sp4)
                    ImasSongRow(
                        title = song.title, artworkUrl = song.artworkUrl, brand = song.brandId,
                        trailing = ImasRowTrailing.Custom {
                            ImasChip(
                                text = if (signedIn) L10n.CallGuide.write.resolve() else L10n.CallGuide.signInToWrite.resolve(),
                                icon = Icons.Filled.Edit, style = ImasChipStyle.SELECTED
                            )
                        },
                        density = ImasRowDensity.COMPACT,
                        onClick = { onWrite(song) }
                    )
                }
            }
        }
        Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight)) {
            if (tag != null && tag.withoutLyrics > 0) {
                MetaText(L10n.CallGuide.wantedWithoutLyrics(count = tag.withoutLyrics).resolve())
            }
            if (state.wantedTruncated) MetaText(L10n.CallGuide.wantedTruncated.resolve())
            if (tag != null) {
                ImasButton(
                    title = L10n.CallGuide.openTag(tag = tag.tagName).resolve(), onClick = { onOpenTag(tag.tagId) },
                    role = ImasButtonRole.PLAIN, size = ImasButtonSize.SMALL, fillsWidth = false
                )
            }
        }
    }
}

@Composable
private fun SongRow(song: Song, subtitle: String, onClick: () -> Unit) {
    ImasSongRow(
        title = song.title, subtitle = subtitle, artworkUrl = song.artworkUrl, brand = song.brandId,
        trailing = ImasRowTrailing.Chevron, density = ImasRowDensity.COMPACT, onClick = onClick
    )
}
