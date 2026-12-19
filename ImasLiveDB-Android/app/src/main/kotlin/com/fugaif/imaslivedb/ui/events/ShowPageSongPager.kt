package com.fugaif.imaslivedb.ui.events

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.systemBarsPadding
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Modifier
import com.fugaif.imaslivedb.data.community.SetlistLikeService
import com.fugaif.imaslivedb.data.model.PerformerRow
import com.fugaif.imaslivedb.data.model.SetlistRow
import com.fugaif.imaslivedb.player.AudioPreviewManager
import com.fugaif.imaslivedb.ui.components.ArtworkImage
import com.fugaif.imaslivedb.ui.designsystem.ImasAvatar
import com.fugaif.imaslivedb.ui.designsystem.ImasFullScreenDialog
import com.fugaif.imaslivedb.ui.designsystem.ImasQuietSinger
import com.fugaif.imaslivedb.ui.designsystem.ImasQuietSong
import com.fugaif.imaslivedb.ui.designsystem.ImasQuietSongBar
import com.fugaif.imaslivedb.ui.designsystem.ImasQuietSongFact
import com.fugaif.imaslivedb.ui.designsystem.ImasQuietSongGlowstick
import com.fugaif.imaslivedb.ui.designsystem.ImasQuietSongNeighbor
import com.fugaif.imaslivedb.ui.designsystem.ImasQuietSongPage
import com.fugaif.imaslivedb.ui.theme.BrandColors
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.displayName
import com.fugaif.imaslivedb.ui.theme.joined
import kotlinx.coroutines.launch
import uniffi.imas_core.PerformerNameMode
import uniffi.imas_core.RowNoteTone
import uniffi.imas_core.SongRecapLine
import uniffi.imas_core.glowstickHeading
import uniffi.imas_core.glowstickKinds
import uniffi.imas_core.glowstickMaxPerKind
import uniffi.imas_core.glowstickQuickKind
import uniffi.imas_core.showPagePerformerLine
import uniffi.imas_core.songPagerCounter
import uniffi.imas_core.songPagerTexts
import uniffi.imas_core.songUnitLine

/**
 * セトリの 1 曲を全画面に広げ、横にめくって 1 曲ずつ振り返る画面。iOS `ShowPageSongPager` と対。
 *
 * 公演の画面のセットリストで「1曲ずつ見る」か曲の行を押すと開く。この公演での披露・回収の回数、
 * 歌った人、Good、折った本数を 1 画面に出す。言葉と「披露」「回収」の段はコア
 * (`songPagerTexts` / `SetlistRowMetaRecord.recap`)、見た目は `ImasQuietSongPage`。
 *
 * @param index いま見ている曲 (行の並びの添字)。親が、閉じたときに戻る行を知るために持つ。
 * @param onOpenSong 「この曲のページへ」(曲の詳細へ進む)。
 */
@OptIn(ExperimentalFoundationApi::class)
@Composable
internal fun ShowPageSongPager(
    uiState: SetlistUiState,
    likes: Map<String, SetlistLikeService.LikeEntry>,
    glowsticks: GlowstickState,
    viewModel: SetlistViewModel,
    index: Int,
    onIndexChange: (Int) -> Unit,
    performerName: PerformerNameMode,
    myPickIdolIds: Set<String>,
    seedHex: String?,
    onOpenSong: (String) -> Unit,
    onDismiss: () -> Unit
) {
    val items = uiState.setlist
    if (items.isEmpty()) return
    val texts = remember { songPagerTexts() }
    val scope = rememberCoroutineScope()
    val pagerState = rememberPagerState(initialPage = index.coerceIn(0, items.lastIndex)) { items.size }
    // めくったら親に伝える (下の一覧もその曲の行へ送っておく)。
    LaunchedEffect(pagerState) {
        snapshotFlow { pagerState.currentPage }.collect { onIndexChange(it) }
    }
    val playback by AudioPreviewManager.playbackState.collectAsState()
    var glowstickEdit by remember { mutableStateOf<SetlistRow?>(null) }
    val quick = remember { glowstickQuickKind().let { key -> glowstickKinds().firstOrNull { it.key == key } } }
    val maxPerKind = remember { glowstickMaxPerKind().toInt() }

    ImasFullScreenDialog(onDismissRequest = onDismiss) {
        Column(Modifier.fillMaxSize().background(DS.bg).systemBarsPadding()) {
            ImasQuietSongBar(
                back = texts.back,
                counter = songPagerCounter(pagerState.currentPage.toUInt(), items.size.toUInt()),
                onBack = onDismiss
            )
            BoxWithConstraints(Modifier.fillMaxSize()) {
                val pageHeight = maxHeight
                val artworkSide = ImasQuietSong.artworkSide(maxWidth)
                HorizontalPager(state = pagerState, key = { items[it].id }) { page ->
                    val item = items[page]
                    val meta = uiState.rowMetaByItemId[item.id]
                    val performers = uiState.performersByItemId[item.id].orEmpty()
                    val isFullCast = meta?.isFullCast == true
                    val like = likes[item.songId]
                    val previewUrl = item.previewUrl?.takeIf { it.isNotBlank() }
                    // 全員で歌う行と、歌った人が分からない行は 1 行で出す (1 人ずつ並べない)。
                    val listsSingers = !isFullCast && performers.isNotEmpty()
                    fun name(row: PerformerRow) = row.displayName(performerName, uiState.isCharacterLive).joined()
                    fun neighbor(offset: Int, caption: String) = items.getOrNull(offset)?.let { other ->
                        ImasQuietSongNeighbor(caption, other.songTitle) { scope.launch { pagerState.animateScrollToPage(offset) } }
                    }
                    ImasQuietSongPage(
                        section = meta?.sectionHeading.orEmpty(),
                        title = item.songTitle,
                        titleNote = item.notes,
                        pickLine = texts.pick.takeIf { performers.any { it.idolId != null && it.idolId in myPickIdolIds } },
                        unitLine = songUnitLine(meta?.unitNames.orEmpty(), isFullCast, meta?.lineup?.label),
                        singers = if (listsSingers) {
                            performers.map { row ->
                                val label = name(row)
                                // 歌った人 1 人。アイコンは設定した写真、無ければ判子 (アイコンを消さない)。
                                ImasQuietSinger(row.id, label) {
                                    ImasAvatar(
                                        label = row.idolId?.let { uiState.idolsById[it]?.shortName } ?: label.take(1),
                                        seed = row.idolColor,
                                        size = ImasQuietSong.avatar,
                                        entityId = row.idolId,
                                        reservesPickRing = false
                                    )
                                }
                            }
                        } else {
                            emptyList()
                        },
                        singersLine = if (listsSingers) null else showPagePerformerLine(
                            meta?.performerLabel, emptyList(), isFullCast, performers.map(::name)
                        ),
                        facts = meta?.recap.orEmpty().map(::fact),
                        previewTitle = texts.preview.takeIf { previewUrl != null },
                        isPreviewing = playback.isPlaying(item.songId),
                        onPreview = { previewUrl?.let { AudioPreviewManager.togglePreview(it, item.songId) } },
                        likeCount = like?.likeCount ?: 0,
                        isLiked = like?.hasUserLiked == true,
                        onLike = { viewModel.toggleLike(item.songId) },
                        // 折った本数を残せるのは、見た記録があり、始まった公演の、出演者が歌った行 (参加レポと同じ条件)。
                        glowstick = if (glowsticks.records && item.id in uiState.sungItemIds) {
                            val counts = glowsticks.byItemId[item.id].orEmpty()
                            val quickCount = counts.firstOrNull { it.kind.key == quick?.key }?.count?.toInt() ?: 0
                            ImasQuietSongGlowstick(
                                count = counts.sumOf { it.count.toInt() },
                                accessibilityLabel = glowstickHeading(),
                                onAdd = { if (quick != null && quickCount < maxPerKind) viewModel.addQuickGlowstick(item.id, 1) },
                                lessTitle = texts.glowstickLess,
                                onLess = {
                                    // 押して足す色が無く別の色だけなら、色ごとのシートで直す。
                                    if (quick != null && quickCount > 0) viewModel.addQuickGlowstick(item.id, -1) else glowstickEdit = item
                                },
                                clearTitle = texts.glowstickClear,
                                onClear = {
                                    viewModel.setGlowsticks(item.id, counts.filter { it.count > 0u }.associate { it.kind.key to 0 }) {}
                                },
                                editTitle = texts.glowstickEdit,
                                onEdit = { glowstickEdit = item }
                            )
                        } else {
                            null
                        },
                        songPageTitle = texts.songPage,
                        onSongPage = { onOpenSong(item.songId) },
                        previous = neighbor(page - 1, texts.previous),
                        next = neighbor(page + 1, texts.next),
                        minHeight = pageHeight,
                        modifier = Modifier.verticalScroll(rememberScrollState())
                    ) {
                        ArtworkImage(
                            url = item.artworkUrl, size = artworkSide,
                            songTitle = item.songTitle, songId = item.songId,
                            seed = BrandColors.hex(item.songBrandId) ?: seedHex
                        )
                    }
                }
            }
        }
        glowstickEdit?.let { item ->
            GlowstickEditSheet(
                songTitle = item.songTitle,
                current = glowsticks.byItemId[item.id].orEmpty(),
                onSave = { counts -> viewModel.setGlowsticks(item.id, counts) { glowstickEdit = null } },
                onDismiss = { glowstickEdit = null }
            )
        }
    }
}

/** 「披露」「回収」の 1 行。強さの軸はコアの `tone` (初披露・初回収は強く、未回収・間隔は薄く)。 */
private fun fact(line: SongRecapLine) = ImasQuietSongFact(
    label = line.label,
    value = line.value,
    emphasis = when (line.tone) {
        RowNoteTone.DEBUT, RowNoteTone.MINE -> ImasQuietSongFact.Emphasis.STRONG
        RowNoteTone.MISSING, RowNoteTone.DETAIL -> ImasQuietSongFact.Emphasis.MUTED
        RowNoteTone.VALUE -> ImasQuietSongFact.Emphasis.NORMAL
    },
    since = line.since
)
