package com.fugaif.imaslivedb.ui.producercard

import android.widget.Toast
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.FormatListBulleted
import androidx.compose.material.icons.filled.Share
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.fugaif.imaslivedb.data.producercard.YearReportSource
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.designsystem.ImasButton
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonRole
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonSize
import com.fugaif.imaslivedb.ui.designsystem.ImasInlineLoading
import com.fugaif.imaslivedb.ui.designsystem.ImasJapanTileMap
import com.fugaif.imaslivedb.ui.designsystem.ImasMeishiInk
import com.fugaif.imaslivedb.ui.designsystem.ImasNavRow
import com.fugaif.imaslivedb.ui.designsystem.ImasStoryProgress
import com.fugaif.imaslivedb.ui.designsystem.ImasToolbarButton
import com.fugaif.imaslivedb.ui.designsystem.ImasYearAlbum
import com.fugaif.imaslivedb.ui.designsystem.ImasYearBoardRow
import com.fugaif.imaslivedb.ui.designsystem.ImasYearComebackRow
import com.fugaif.imaslivedb.ui.designsystem.ImasYearHeadline
import com.fugaif.imaslivedb.ui.designsystem.ImasYearName
import com.fugaif.imaslivedb.ui.designsystem.ImasYearNameGroup
import com.fugaif.imaslivedb.ui.designsystem.ImasYearNameGroups
import com.fugaif.imaslivedb.ui.designsystem.ImasYearPageScroll
import com.fugaif.imaslivedb.ui.designsystem.ImasYearSong
import com.fugaif.imaslivedb.ui.designsystem.ImasYearSongGroup
import com.fugaif.imaslivedb.ui.designsystem.ImasYearSongGroups
import com.fugaif.imaslivedb.ui.designsystem.ImasYearReportStyle
import com.fugaif.imaslivedb.ui.designsystem.ImasYearCountUp
import com.fugaif.imaslivedb.ui.designsystem.ImasYearImprint
import com.fugaif.imaslivedb.ui.designsystem.ImasYearNote
import com.fugaif.imaslivedb.ui.designsystem.ImasYearReportBoard
import com.fugaif.imaslivedb.ui.designsystem.ImasYearShareTile
import com.fugaif.imaslivedb.ui.designsystem.ImasYearStubRoll
import com.fugaif.imaslivedb.ui.designsystem.ImasYearStubRow
import com.fugaif.imaslivedb.ui.designsystem.ImasYearTitle
import com.fugaif.imaslivedb.ui.designsystem.ImasYearVenueRow
import com.fugaif.imaslivedb.ui.share.ShareCardActionPane
import com.fugaif.imaslivedb.ui.share.ShareCardCanvas
import com.fugaif.imaslivedb.ui.share.ShareCardCapture
import com.fugaif.imaslivedb.ui.share.ShareCardFiles
import com.fugaif.imaslivedb.ui.share.ShareCardRatio
import com.fugaif.imaslivedb.ui.share.ShareCardSheet
import com.fugaif.imaslivedb.ui.share.YearReportShareAssets
import com.fugaif.imaslivedb.ui.share.YearReportShareCard
import com.fugaif.imaslivedb.ui.share.imageScale
import com.fugaif.imaslivedb.ui.share.rememberShareCardCapture
import com.fugaif.imaslivedb.ui.theme.DS
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import uniffi.imas_core.YearReport
import uniffi.imas_core.YearReportCollectedGroup
import uniffi.imas_core.YearReportPage
import uniffi.imas_core.YearShareCard
import uniffi.imas_core.YearShareCardKind

/** 1 ページを見せる長さ (ミリ秒)。 */
private const val PAGE_MILLIS = 6000L

/** 左のこの幅を押すと前のページ。 */
private val BACK_ZONE = 120.dp

/** シェアのページの主役の画像と、下に並べる画像の幅。 */
private val HERO_WIDTH = 300.dp
private val TILE_WIDTH = 112.dp

/** 会場のページの地図の幅。 */
private val MAP_WIDTH = 228.dp

/**
 * 今年の P 活動報告。1 年の記録を 1 枚ずつめくって見せる物語 (全画面)。iOS `YearReportView` の移植。
 *
 * 画面の右を押すと次、左で前、長押しで止める。ページは数秒で次へ進み、最後のシェアのページで止まる。
 * シェアのページは 1 年を 1 枚にまとめた「〈年〉 年のぜんぶ」を大きく出し、最初から選んでおく。ほかの画像は
 * 下に並べ、✓ で足して 4 枚までまとめて投稿できる。画像を押すとその 1 枚を開いて保存・シェアできる。下の「〈年〉 年のぜんぶ」で 1 年の記録を省かず全部見る。
 * 中身 (数・題・載せる行・どのページを出すか) はコア (`yearReport`)、部品は DS (`ImasYearReport`)。
 * 動きを減らす設定では動かさず、最後の形をそのまま出す。
 */
@Composable
fun YearReportScreen(initialYear: Int, onDismiss: () -> Unit) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var loaded by remember { mutableStateOf<YearReportSource.Loaded?>(null) }
    // 画像に使うブランドの色。
    val assets = remember(loaded) { loaded?.let { YearReportShareAssets(it.report) } }
    var isLoading by remember { mutableStateOf(true) }
    var year by remember { mutableStateOf(initialYear) }
    var index by remember { mutableStateOf(0) }
    var progress by remember { mutableFloatStateOf(0f) }
    var held by remember { mutableStateOf(false) }
    // 公演の一覧をスクロールしている間・曲や会場の一覧を読み始めた後 (読んでいる間はページを進めない)。
    var scrolling by remember { mutableStateOf(false) }
    val paused = held || scrolling
    // シェアのページで選んだ画像 (コアの並び順で投稿する)。
    var selected by remember { mutableStateOf<Set<YearShareCardKind>>(emptySet()) }
    // 1 枚だけ開いた画像。
    var openedCard by remember { mutableStateOf<YearShareCard?>(null) }
    var showsDetail by remember { mutableStateOf(false) }
    // 格子の画像ごとの撮影の取っ手 (まとめてシェアで使う)。
    val captures = remember { HashMap<YearShareCardKind, ShareCardCapture>() }

    LaunchedEffect(year) {
        isLoading = true
        val next = YearReportSource.load(context, year)
        index = 0
        progress = 0f
        loaded = next
        selected = emptySet()
        isLoading = false
    }

    val current = loaded
    val pages = current?.report?.pages.orEmpty()
    val lastIndex = (pages.size - 1).coerceAtLeast(0)
    val onSharePage = pages.getOrNull(index.coerceAtMost(lastIndex)) == YearReportPage.SHARE

    fun go(next: Int) {
        if (next < 0 || next >= pages.size) return
        progress = 0f
        scrolling = false
        index = next
    }

    // 今のページの進み具合を進め、満ちたら次へ。止めている間・シェアのページでは進めない。
    LaunchedEffect(year, index, paused, current != null) {
        if (pages.isEmpty()) return@LaunchedEffect
        // シェアのページは最後の棒まで満たして止める (止めている間でも)。
        if (onSharePage) {
            progress = 1f
            return@LaunchedEffect
        }
        if (paused) return@LaunchedEffect
        val step = 50L
        while (progress < 1f) {
            delay(step)
            progress = (progress + step.toFloat() / PAGE_MILLIS).coerceAtMost(1f)
        }
        go(index + 1)
    }

    val backZonePx = with(LocalDensity.current) { BACK_ZONE.toPx() }

    Dialog(
        onDismissRequest = onDismiss,
        properties = DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false)
    ) {
        ImasYearReportBoard {
            if (current != null && assets != null && !current.report.isEmpty) {
                TopBar(current, pages.size, index, progress, year, onYear = { year = it }, onClose = onDismiss)
                Box(
                    Modifier
                        .weight(1f)
                        .fillMaxWidth()
                        .pointerInput(pages, index) {
                            detectTapGestures(
                                onPress = {
                                    // 長押しの間は止める。
                                    val hold = scope.launch {
                                        delay(300)
                                        held = true
                                    }
                                    tryAwaitRelease()
                                    hold.cancel()
                                    held = false
                                },
                                onTap = { at ->
                                    // シェアのページは画像を選べるよう、めくりは左 (前へ) だけ。
                                    if (at.x < backZonePx) go(index - 1) else if (!onSharePage) go(index + 1)
                                }
                            )
                        }
                ) {
                    key(year, index) {
                        val page = pages[index.coerceAtMost(lastIndex)]
                        if (page == YearReportPage.SHARE) {
                            SharePage(
                                current.report, assets, selected, captures,
                                onToggle = { selected = YearReportSelection.toggle(selected, it, current.report.shareMaxCards.toInt()) },
                                onOpen = { openedCard = it },
                                onShowDetail = { showsDetail = true },
                                onShare = {
                                    scope.launch { shareSelected(context, current.report, selected, captures) }
                                },
                                onAppear = {
                                    if (selected.isEmpty()) {
                                        selected = YearReportSelection.initial(current.report.shareCards.map { it.kind })
                                    }
                                }
                            )
                        } else {
                            Page(page, current, assets, onScrolling = { scrolling = it })
                        }
                    }
                }
            } else if (isLoading) {
                Box(Modifier.weight(1f).fillMaxWidth(), contentAlignment = Alignment.Center) { ImasInlineLoading() }
            } else {
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.End) { CloseButton(onDismiss) }
                Column(
                    Modifier.weight(1f).fillMaxWidth(),
                    verticalArrangement = Arrangement.spacedBy(DS.Space.gap, Alignment.CenterVertically)
                ) {
                    ImasYearTitle(L10n.ProducerCard.reportEmptyTitle(year = year.toString()).text())
                    ImasYearNote(L10n.ProducerCard.reportEmptyMessage.text())
                }
            }
        }
    }

    // 画像を 1 枚開く。シェアの外枠はほかの入口と同じ (ShareCardSheet)。
    val opened = openedCard
    val report = current?.report
    if (opened != null && report != null && assets != null) {
        ShareCardSheet(title = opened.title, onDismiss = { openedCard = null }) {
            ShareCardActionPane(
                ratios = listOf(ShareCardRatio.PORTRAIT),
                shareText = report.shareText,
                fileNamePrefix = "year_report_${opened.kind.name.lowercase()}",
                imageScale = opened.kind.imageScale
            ) { size ->
                YearReportShareCard(report, opened, assets, size = size)
            }
        }
    }
    if (showsDetail && report != null && assets != null) {
        YearReportDetailScreen(report, assets, onDismiss = { showsDetail = false })
    }
}

// MARK: - 上

@Composable
private fun TopBar(
    loaded: YearReportSource.Loaded,
    pageCount: Int,
    index: Int,
    progress: Float,
    year: Int,
    onYear: (Int) -> Unit,
    onClose: () -> Unit
) {
    Column(
        Modifier.padding(top = DS.Space.gap, bottom = DS.Space.gapLoose),
        verticalArrangement = Arrangement.spacedBy(DS.Space.gap)
    ) {
        ImasStoryProgress(count = pageCount, index = index, progress = progress)
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            if (loaded.years.size > 1) {
                var open by remember { mutableStateOf(false) }
                Box {
                    ImasYearImprint(
                        L10n.ProducerCard.reportYearMenu(year = year.toString()).resolve(),
                        Modifier.clickable(onClickLabel = L10n.ProducerCard.reportYearMenuA11y.text()) { open = true }
                    )
                    DropdownMenu(expanded = open, onDismissRequest = { open = false }) {
                        loaded.years.forEach { y ->
                            DropdownMenuItem(text = { Text(L10n.ProducerCard.reportYear(year = y.toString()).resolve()) }, onClick = {
                                open = false
                                onYear(y)
                            })
                        }
                    }
                }
            } else {
                ImasYearImprint(L10n.ProducerCard.reportYear(year = year.toString()).resolve())
            }
            Box(Modifier.weight(1f))
            CloseButton(onClose)
        }
    }
}

@Composable
private fun CloseButton(onClose: () -> Unit) {
    ImasToolbarButton(Icons.Filled.Close, label = L10n.Common.actionClose.resolve(), onClick = onClose, tint = DS.boardInk)
}

// MARK: - ページ

@Composable
private fun Page(
    page: YearReportPage,
    loaded: YearReportSource.Loaded,
    assets: YearReportShareAssets,
    onScrolling: (Boolean) -> Unit
) {
    val r = loaded.report
    when (page) {
        YearReportPage.SHOWS -> Column(Modifier.fillMaxSize(), verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
            ImasYearTitle(r.showsTitle)
            Row(horizontalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
                ImasYearCountUp(value = r.showCount.toInt(), animate = true, modifier = Modifier.alignByBaseline())
                ImasYearNote(r.showsCaption, Modifier.alignByBaseline())
            }
            ImasYearStubRoll(
                count = r.showRows.size, animate = true, modifier = Modifier.weight(1f), onScrolling = onScrolling
            ) { i ->
                val s = r.showRows[i]
                ImasYearStubRow(dateLabel = s.dateLabel, title = s.title, venue = s.venue, streamLabel = s.streamLabel)
            }
        }
        YearReportPage.TRAVEL -> Column(Modifier.fillMaxSize(), verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
            ImasYearTitle(r.travelTitle)
            val ink = ImasMeishiInk.screen(loaded.accentSeed, loaded.accentBrand)
            ImasYearPageScroll(Modifier.weight(1f), onTouch = { onScrolling(true) }) {
                item {
                    Box(Modifier.fillMaxWidth().padding(vertical = DS.Space.gapLoose), contentAlignment = Alignment.Center) {
                        ImasJapanTileMap(
                            lit = r.prefectures.map { it.code.toInt() },
                            accent = ink.nightAccent ?: DS.boardInk,
                            animate = true,
                            modifier = Modifier.widthIn(max = MAP_WIDTH)
                        )
                    }
                }
                items(r.venues) {
                    ImasYearVenueRow(
                        prefecture = it.prefectureLabel, name = it.name, showsLabel = it.showsLabel, countLabel = it.countLabel
                    )
                }
            }
        }
        YearReportPage.DEBUTS -> Column(Modifier.fillMaxSize(), verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
            ImasYearHeadline(title = r.overview.debutTitle, value = r.debutCount.toInt(), unit = r.overview.songUnit)
            ImasYearNameGroups(
                groups = r.debutGroups.map { nameGroup(it, assets) },
                modifier = Modifier.weight(1f), onTouch = { onScrolling(true) }
            )
        }
        YearReportPage.COMEBACKS -> Column(Modifier.fillMaxSize(), verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
            ImasYearHeadline(title = r.overview.comebackTitle)
            ImasYearPageScroll(Modifier.weight(1f), onTouch = { onScrolling(true) }) {
                items(r.comebacks, key = { it.songId }) {
                    ImasYearComebackRow(
                        title = it.title, showLabel = it.showLabel, sinceLabel = it.sinceLabel,
                        previousLabel = it.previousLabel, bar = assets.brandColor(it.brandId)
                    )
                }
            }
        }
        YearReportPage.COLLECTED -> Column(Modifier.fillMaxSize(), verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
            ImasYearHeadline(
                title = r.collectedTitle, value = r.collectedSongCount.toInt(), unit = r.overview.songUnit, note = r.collectedNote
            )
            ImasYearSongGroups(
                groups = r.collectedGroups.map { songGroup(it, assets) },
                modifier = Modifier.weight(1f), seed = loaded.accentSeed, onTouch = { onScrolling(true) }
            )
        }
        YearReportPage.MONEY -> Column(Modifier.fillMaxSize(), verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
            ImasYearTitle(L10n.ProducerCard.reportMoneyTitle.resolve())
            r.expenseTotalLabel?.let { total ->
                Row(horizontalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
                    Text(total, style = ImasYearReportStyle.mid, color = DS.boardInk, maxLines = 1, modifier = Modifier.alignByBaseline())
                    ImasYearNote(L10n.ProducerCard.reportYen.resolve(), Modifier.alignByBaseline())
                }
            }
            Column(Modifier.weight(1f).verticalScroll(rememberScrollState())) {
                r.expenses.forEach { ImasYearBoardRow(title = it.label, trailing = it.amountLabel) }
            }
        }
        YearReportPage.SHARE -> Unit
    }
}

private fun songGroup(group: YearReportCollectedGroup, assets: YearReportShareAssets) = ImasYearSongGroup(
    id = group.eventId, dateLabel = group.dateLabel, title = group.title, countLabel = group.countLabel,
    bar = assets.brandColor(group.brandId),
    albums = group.jackets.map { jacket ->
        ImasYearAlbum(jacket.artworkUrl, jacket.songs.map { i -> group.songs[i.toInt()].let { ImasYearSong(it.title, it.note) } })
    }
)

private fun nameGroup(group: YearReportCollectedGroup, assets: YearReportShareAssets) = ImasYearNameGroup(
    id = group.eventId, dateLabel = group.dateLabel, title = group.title, countLabel = group.countLabel,
    songs = group.songs.map { ImasYearName(it.title, assets.brandColor(it.brandId)) }
)

// MARK: - シェア

@Composable
private fun SharePage(
    r: YearReport,
    assets: YearReportShareAssets,
    selected: Set<YearShareCardKind>,
    captures: HashMap<YearShareCardKind, ShareCardCapture>,
    onToggle: (YearShareCardKind) -> Unit,
    onOpen: (YearShareCard) -> Unit,
    onShowDetail: () -> Unit,
    onShare: () -> Unit,
    onAppear: () -> Unit
) {
    val limit = r.shareMaxCards.toInt()
    LaunchedEffect(Unit) { onAppear() }
    Column(Modifier.fillMaxSize(), verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
        ImasYearHeadline(title = L10n.ProducerCard.reportShareTitle.resolve())
        // 全部を常に組んでおく (まとめてシェアのとき、画面の外の画像も撮れるように)。
        Column(
            Modifier.weight(1f).verticalScroll(rememberScrollState()),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(DS.Space.gapLoose)
        ) {
            val tile: @Composable (YearShareCard, Modifier, Boolean) -> Unit = { card, modifier, marksCorner ->
                ImasYearShareTile(
                    title = card.title,
                    isSelected = card.kind in selected,
                    isSelectable = selected.size < limit,
                    onToggle = { onToggle(card.kind) },
                    onOpen = { onOpen(card) },
                    modifier = modifier,
                    marksCorner = marksCorner
                ) {
                    val capture = rememberShareCardCapture()
                    SideEffect { captures[card.kind] = capture }
                    ShareCardCanvas(size = ShareCardRatio.PORTRAIT.size, capture = capture, scale = card.kind.imageScale) {
                        YearReportShareCard(r, card, assets)
                    }
                }
            }
            r.shareCards.firstOrNull()?.let { tile(it, Modifier.widthIn(max = HERO_WIDTH), true) }
            if (r.shareCards.size > 1) {
                Row(
                    Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()),
                    horizontalArrangement = Arrangement.spacedBy(DS.Space.gapLoose)
                ) {
                    r.shareCards.drop(1).forEach { tile(it, Modifier.width(TILE_WIDTH), false) }
                }
            }
            ImasNavRow(
                title = r.detailTitle, subtitle = L10n.ProducerCard.reportDetailSubtitle.resolve(),
                icon = Icons.Filled.FormatListBulleted, onClick = onShowDetail
            )
        }
        ImasButton(
            title = if (selected.isEmpty()) L10n.ProducerCard.reportPickImage.resolve()
            else L10n.ProducerCard.reportShareCount(count = selected.size).resolve(),
            onClick = onShare,
            icon = if (selected.isEmpty()) null else Icons.Filled.Share,
            role = ImasButtonRole.PRIMARY,
            size = ImasButtonSize.LARGE,
            enabled = selected.isNotEmpty(),
            modifier = Modifier.padding(bottom = DS.Space.gap)
        )
    }
}

/** 選んだ画像 (コアの並び) をまとめてシェアする (画像 N 枚 + 本文)。 */
private suspend fun shareSelected(
    context: android.content.Context,
    report: YearReport,
    selected: Set<YearShareCardKind>,
    captures: Map<YearShareCardKind, ShareCardCapture>
) {
    val kinds = YearReportSelection.inOrder(report.shareCards.map { it.kind }, selected)
    val bitmaps = kinds.mapNotNull { captures[it]?.toBitmap() }
    if (bitmaps.isEmpty() || bitmaps.size != kinds.size) {
        Toast.makeText(context, L10n.ProducerCard.reportShareFailedRetry.text(), Toast.LENGTH_SHORT).show()
        return
    }
    val ok = if (bitmaps.size == 1) {
        ShareCardFiles.share(context, bitmaps.first(), "year_report", report.shareText)
    } else {
        ShareCardFiles.shareAll(context, bitmaps, "year_report", report.shareText)
    }
    if (!ok) Toast.makeText(context, L10n.ProducerCard.reportShareOpenFailed.text(), Toast.LENGTH_SHORT).show()
}
