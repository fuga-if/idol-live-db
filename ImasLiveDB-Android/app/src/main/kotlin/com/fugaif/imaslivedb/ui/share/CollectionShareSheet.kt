package com.fugaif.imaslivedb.ui.share

import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Link
import androidx.compose.material.icons.filled.Share
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.text.TextMeasurer
import androidx.compose.ui.text.font.createFontFamilyResolver
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import com.fugaif.imaslivedb.data.community.CollectionShareApi
import com.fugaif.imaslivedb.data.model.JstDay
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.DisplayLocale
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.designsystem.ImasButton
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonRole
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonSize
import com.fugaif.imaslivedb.ui.designsystem.ImasCardList
import com.fugaif.imaslivedb.ui.designsystem.ImasConfirmDestructive
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyState
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyStateKind
import com.fugaif.imaslivedb.ui.designsystem.ImasErrorAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasInlineLoading
import com.fugaif.imaslivedb.ui.designsystem.ImasMenuRow
import com.fugaif.imaslivedb.ui.designsystem.ImasNavRow
import com.fugaif.imaslivedb.ui.designsystem.ImasNote
import com.fugaif.imaslivedb.ui.designsystem.ImasRowDivider
import com.fugaif.imaslivedb.ui.designsystem.ImasToggleRow
import com.fugaif.imaslivedb.ui.designsystem.ImasYearShareTile
import com.fugaif.imaslivedb.ui.stats.UncollectedListScope
import com.fugaif.imaslivedb.ui.theme.DS
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import uniffi.imas_core.CollectionShareLink
import java.time.format.DateTimeFormatter
import java.time.format.FormatStyle
import java.util.Locale

/**
 * 回収をシェアする画面 (iOS `CollectionShareSheet` の移植)。回収率の 1 枚と未回収の一覧 (最大 3 枚) から
 * 画像を選び、一覧を Web で見られるリンクを付けて共有する。
 *
 * リンクはログインしているときだけ。サーバーに置くのは未回収の曲と数だけで、参加した公演は送らない。
 * 名前は「名前を出す」をオンにしたときだけ、画像とリンク先に出る。
 *
 * @param initialScope 開いたときに選んでおく範囲。無ければ担当のオリ曲 (担当がいなければ全ブランド)。
 */
@Composable
fun CollectionShareSheet(onDismiss: () -> Unit, initialScope: UncollectedListScope? = null) {
    val context = LocalContext.current
    val module = remember(context) { AppModule.from(context) }
    val coroutines = rememberCoroutineScope()
    val auth by module.authService.state.collectAsState()
    val userName = auth.displayName?.takeIf { it.isNotBlank() }

    var stats by remember { mutableStateOf<CollectionShareStats?>(null) }
    var scope by remember { mutableStateOf(initialScope) }
    var list by remember { mutableStateOf<UncollectedShareList?>(null) }
    var failed by remember { mutableStateOf(false) }
    // 外した画像 (0 = 回収率、1〜 = 一覧の n 枚目)。
    var unselected by remember { mutableStateOf(setOf<Int>()) }
    var withLink by rememberSaveable { mutableStateOf(true) }
    var withName by rememberSaveable { mutableStateOf(false) }
    var isSharing by remember { mutableStateOf(false) }
    var showLinks by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    // 同じ中身でもう一度押したときに、リンクを作り直さない。
    var made by remember { mutableStateOf<Pair<String, CollectionShareLink>?>(null) }
    val captures = remember { HashMap<Int, ShareCardCapture>() }

    LaunchedEffect(Unit) {
        runCatching { CollectionShareStats.load(context) }
            .onSuccess {
                stats = it
                if (scope == null) scope = if (it.picks.isEmpty()) UncollectedListScope.All else UncollectedListScope.MyPick
            }
            .onFailure { failed = true }
    }
    LaunchedEffect(scope, stats) {
        val target = scope ?: return@LaunchedEffect
        val loaded = stats ?: return@LaunchedEffect
        try {
            val record = module.statsRepository.fetchUncollectedSongs(module.songRepository.fetchCollectedSongIds(), target.toCore(module))
            val colors = if (target is UncollectedListScope.Brand) listOf(target.color) else loaded.bandColors
            list = withContext(Dispatchers.Default) {
                // 画像と同じ密度で測る (ShareCardCanvas は端末の密度と文字の大きさを使わない)。
                val density = Density(SHARE_CARD_SCALE, fontScale = 1f)
                val measurer = TextMeasurer(createFontFamilyResolver(context), density, LayoutDirection.Ltr, cacheSize = 0)
                UncollectedShareList.measure(measurer, density.density, colors, record)
            }
            unselected = emptySet()
            failed = false
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            failed = true
        }
    }

    ShareCardSheet(title = L10n.Stats.shareTitle.resolve(), onDismiss = onDismiss) {
        val currentStats = stats
        val currentList = list
        val currentScope = scope
        when {
            currentStats != null && currentList != null && currentScope != null -> {
                val name = currentScope.displayName()
                val date = remember {
                    // 端末ではなく、画面に出ている言語で書く。
                    val locale = Locale.forLanguageTag(DisplayLocale.of(context).languageTag)
                    JstDay.date().format(DateTimeFormatter.ofLocalizedDate(FormatStyle.LONG).withLocale(locale))
                }
                val note = listOfNotNull(userName.takeIf { withName }, date).joinToString("　")
                val count = 1 + currentList.layout.pages.size
                val selected = (0 until count).filter { it !in unselected }
                val linkOn = withLink && auth.isSignedIn
                val toggle = { i: Int -> unselected = if (i in unselected) unselected - i else unselected + i }

                // 全部を常に組んでおく (画面の外の画像も撮れるように)。
                Row(
                    Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()),
                    horizontalArrangement = Arrangement.spacedBy(DS.Space.gapLoose)
                ) {
                    repeat(count) { i ->
                        ImasYearShareTile(
                            title = if (i == 0) L10n.Stats.shareImageRate.resolve() else L10n.Stats.shareImageUncollected(name = name).resolve(),
                            isSelected = i !in unselected,
                            onToggle = { toggle(i) },
                            onOpen = { toggle(i) },
                            modifier = Modifier.width(TILE_WIDTH),
                            onBoard = false
                        ) {
                            val capture = rememberShareCardCapture()
                            SideEffect { captures[i] = capture }
                            ShareCardCanvas(size = ShareCardRatio.PORTRAIT.size, capture = capture) {
                                if (i == 0) CollectionRateCard(currentStats, note) else UncollectedListCard(name, currentList, i - 1, note)
                            }
                        }
                    }
                }

                val myPickName = L10n.Stats.scopeMyPick.resolve()
                val allName = L10n.Stats.scopeAllBrands.resolve()
                ImasCardList {
                    ImasMenuRow(
                        title = L10n.Stats.shareScope.resolve(),
                        options = buildList {
                            if (currentStats.picks.isNotEmpty()) add(UncollectedListScope.MyPick)
                            currentStats.brands.forEach { add(UncollectedListScope.Brand(it.id, it.name, it.color)) }
                            add(UncollectedListScope.All)
                        },
                        selection = currentScope,
                        onSelect = { scope = it },
                        label = {
                            when (it) {
                                UncollectedListScope.All -> allName
                                is UncollectedListScope.Brand -> it.name
                                UncollectedListScope.MyPick -> myPickName
                            }
                        }
                    )
                    ImasRowDivider(inset = DS.Space.rowH)
                    if (auth.isSignedIn) {
                        ImasToggleRow(
                            title = L10n.Stats.shareLink.resolve(), isOn = withLink, onCheckedChange = { withLink = it },
                            subtitle = L10n.Stats.shareLinkNote.resolve(), subtitleLineLimit = 4
                        )
                        ImasRowDivider(inset = DS.Space.rowH)
                        if (userName != null) {
                            ImasToggleRow(
                                title = L10n.Stats.shareName.resolve(), isOn = withName, onCheckedChange = { withName = it },
                                subtitle = L10n.Stats.shareNameNote.resolve(), subtitleLineLimit = 4
                            )
                            ImasRowDivider(inset = DS.Space.rowH)
                        }
                        ImasNavRow(title = L10n.Stats.shareLinks.resolve(), onClick = { showLinks = true })
                    } else {
                        ImasNote(
                            L10n.Stats.shareLinkSignedOut.resolve(),
                            modifier = Modifier.padding(horizontal = DS.Space.rowH, vertical = DS.Space.gapLoose)
                        )
                    }
                }

                ImasButton(
                    title = when {
                        selected.isEmpty() -> L10n.Stats.shareActionLink.resolve()
                        linkOn -> L10n.Stats.shareActionBoth(count = selected.size).resolve()
                        else -> L10n.Stats.shareActionImages(count = selected.size).resolve()
                    },
                    onClick = {
                        isSharing = true
                        coroutines.launch {
                            try {
                                val bitmaps = selected.mapNotNull { captures[it]?.toBitmap() }
                                if (bitmaps.size != selected.size) {
                                    error = L10n.ProducerCard.reportShareFailedRetry.text()
                                    return@launch
                                }
                                var text = "#アイドルライブDB"
                                if (linkOn) {
                                    val json = module.statsRepository.collectionShareJson(
                                        module.songRepository.fetchCollectedSongIds(), currentScope.toCore(module), withName
                                    )
                                    val link = made?.takeIf { it.first == json }?.second
                                        ?: module.collectionShareApi.create(json).also { made = json to it }
                                    text += "\n${link.url}"
                                }
                                val ok = when (bitmaps.size) {
                                    0 -> true.also { SocialShare.shareText(context, text) }
                                    1 -> ShareCardFiles.share(context, bitmaps.first(), "collection", text)
                                    else -> ShareCardFiles.shareAll(context, bitmaps, "collection", text)
                                }
                                if (!ok) error = L10n.ProducerCard.reportShareFailedRetry.text()
                            } catch (e: CancellationException) {
                                throw e
                            } catch (e: CollectionShareApi.FullException) {
                                error = L10n.Stats.shareLinkFull.text()
                            } catch (e: Exception) {
                                error = L10n.Stats.shareLinkFailed.text()
                            } finally {
                                isSharing = false
                            }
                        }
                    },
                    icon = Icons.Filled.Share,
                    role = ImasButtonRole.PRIMARY,
                    size = ImasButtonSize.LARGE,
                    isLoading = isSharing,
                    enabled = !isSharing && (selected.isNotEmpty() || linkOn)
                )
            }
            failed -> ImasEmptyState(
                ImasEmptyStateKind.FAILED, title = L10n.Stats.uncollectedFailed.resolve(), message = L10n.Stats.uncollectedFailedMessage.resolve()
            )
            else -> ImasInlineLoading()
        }
    }

    if (showLinks) {
        CollectionShareLinksSheet(names = stats?.brands.orEmpty().associate { it.id to it.name }, onDismiss = { showLinks = false })
    }
    ImasErrorAlert(message = error, onDismiss = { error = null }, title = L10n.Stats.shareTitle.resolve())
}

private val TILE_WIDTH = 168.dp

/** シェアしたリンクの一覧。ここから消せる (iOS `CollectionShareLinksView`)。[names] はブランドの id → 短い名前。 */
@Composable
private fun CollectionShareLinksSheet(names: Map<String, String>, onDismiss: () -> Unit) {
    val context = LocalContext.current
    val api = remember(context) { AppModule.from(context).collectionShareApi }
    val coroutines = rememberCoroutineScope()
    val uri = LocalUriHandler.current
    var links by remember { mutableStateOf<List<CollectionShareLink>?>(null) }
    var failed by remember { mutableStateOf(false) }
    var asking by remember { mutableStateOf<CollectionShareLink?>(null) }
    var deleting by remember { mutableStateOf(setOf<String>()) }
    var error by remember { mutableStateOf<String?>(null) }

    LaunchedEffect(Unit) { runCatching { api.mine() }.onSuccess { links = it }.onFailure { failed = true } }

    val allName = L10n.Stats.scopeAllBrands.resolve()
    val myPickName = L10n.Stats.scopeMyPick.resolve()
    val scopeName = { link: CollectionShareLink ->
        when (link.scopeKind) {
            "all" -> allName
            "myPick" -> myPickName
            else -> names[link.brandId].orEmpty()
        }
    }

    ShareCardSheet(title = L10n.Stats.shareLinks.resolve(), onDismiss = onDismiss) {
        val current = links
        when {
            current != null && current.isEmpty() -> ImasEmptyState(icon = Icons.Filled.Link, title = L10n.Stats.shareLinksEmpty.resolve())
            current != null -> {
                ImasCardList(items = current, key = { it.id }) { link ->
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        ImasNavRow(
                            title = L10n.Stats.uncollectedTitleCount(name = scopeName(link), count = link.uncollected.toInt()).resolve(),
                            modifier = Modifier.weight(1f),
                            subtitle = listOfNotNull(
                                link.date.replace('-', '/'), if (link.showName) L10n.Stats.shareLinksNamed.resolve() else null
                            ).joinToString(" ・ "),
                            showsChevron = false,
                            onClick = { uri.openUri(link.url) }
                        )
                        ImasButton(
                            title = L10n.Stats.shareLinksDelete.resolve(),
                            onClick = { asking = link },
                            modifier = Modifier.padding(end = DS.Space.rowH),
                            role = ImasButtonRole.DESTRUCTIVE,
                            size = ImasButtonSize.SMALL,
                            isLoading = link.id in deleting
                        )
                    }
                }
                ImasNote(L10n.Stats.shareLinksNote.resolve())
            }
            failed -> ImasEmptyState(ImasEmptyStateKind.FAILED, title = L10n.Stats.shareLinksFailed.resolve())
            else -> ImasInlineLoading()
        }
    }

    asking?.let { link ->
        ImasConfirmDestructive(
            title = L10n.Stats.uncollectedTitleCount(name = scopeName(link), count = link.uncollected.toInt()).resolve(),
            isPresented = true,
            onDismiss = { asking = null },
            onConfirm = {
                asking = null
                deleting = deleting + link.id
                coroutines.launch {
                    runCatching { api.delete(link.id) }
                        .onSuccess { links = links?.filter { it.id != link.id } }
                        .onFailure { error = L10n.Stats.shareLinksDeleteFailed.text() }
                    deleting = deleting - link.id
                }
            },
            actionTitle = L10n.Stats.shareLinksDelete.resolve(),
            message = L10n.Stats.shareLinksNote.resolve()
        )
    }
    ImasErrorAlert(message = error, onDismiss = { error = null }, title = L10n.Stats.shareLinks.resolve())
}
