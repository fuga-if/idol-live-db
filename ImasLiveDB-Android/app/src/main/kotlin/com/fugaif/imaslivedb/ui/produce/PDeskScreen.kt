package com.fugaif.imaslivedb.ui.produce

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Cake
import androidx.compose.material.icons.filled.ConfirmationNumber
import androidx.compose.material.icons.filled.FormatListNumbered
import androidx.compose.material.icons.filled.FormatQuote
import androidx.compose.material.icons.filled.HowToVote
import androidx.compose.material.icons.filled.Mic
import androidx.compose.material.icons.filled.ThumbUp
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Event
import androidx.compose.material.icons.filled.LiveTv
import androidx.compose.material.icons.filled.Radio
import androidx.compose.material.icons.filled.ShoppingBag
import androidx.compose.material.icons.filled.SportsEsports
import androidx.compose.material.icons.filled.FilterList
import androidx.compose.material.icons.filled.MoreVert
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.composed
import androidx.compose.ui.layout.boundsInWindow
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import com.fugaif.imaslivedb.ui.designsystem.ImasReadMarker
import com.fugaif.imaslivedb.ui.theme.hexToColor
import uniffi.imas_core.pDeskReadAfterSeconds
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LifecycleEventEffect
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import com.fugaif.imaslivedb.data.model.Idol
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.designsystem.ImasArtwork
import com.fugaif.imaslivedb.ui.designsystem.ImasAvatar
import com.fugaif.imaslivedb.ui.designsystem.ImasButton
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonRole
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonSize
import com.fugaif.imaslivedb.ui.designsystem.ImasCard
import com.fugaif.imaslivedb.ui.designsystem.ImasCardList
import com.fugaif.imaslivedb.ui.designsystem.ImasDeskBrand
import com.fugaif.imaslivedb.ui.designsystem.ImasDeskBrandFilterLabel
import com.fugaif.imaslivedb.ui.designsystem.ImasDeskDayHeader
import com.fugaif.imaslivedb.ui.designsystem.ImasLoadingState
import com.fugaif.imaslivedb.ui.designsystem.ImasRowDivider
import com.fugaif.imaslivedb.ui.designsystem.ImasDeskRow
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaEntryCard
import com.fugaif.imaslivedb.ui.designsystem.ImasIconTile
import com.fugaif.imaslivedb.ui.designsystem.ImasIconTileSize
import com.fugaif.imaslivedb.ui.designsystem.ImasMeAvatar
import com.fugaif.imaslivedb.ui.designsystem.ImasNewsPlate
import com.fugaif.imaslivedb.ui.designsystem.ImasPage
import com.fugaif.imaslivedb.ui.designsystem.ImasShortcutGroup
import com.fugaif.imaslivedb.ui.designsystem.ImasShortcutTile
import com.fugaif.imaslivedb.ui.designsystem.ImasTabs
import com.fugaif.imaslivedb.ui.designsystem.ImasTicket
import com.fugaif.imaslivedb.ui.designsystem.ImasTicketCountdown
import com.fugaif.imaslivedb.ui.games.GachaArtStore
import com.fugaif.imaslivedb.ui.navigation.LocalOpenDestination
import com.fugaif.imaslivedb.ui.navigation.icon
import com.fugaif.imaslivedb.ui.settings.MeTopBarButton
import com.fugaif.imaslivedb.ui.theme.AppPreferences
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasText
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import uniffi.imas_core.PDeskFilter
import uniffi.imas_core.PDeskItem
import uniffi.imas_core.PDeskKind
import com.fugaif.imaslivedb.ui.designsystem.ImasDeskVideoRow
import uniffi.imas_core.PDeskLeading
import uniffi.imas_core.PDeskLink
import uniffi.imas_core.PDeskSymbol
import uniffi.imas_core.appNavigationSectionsWithTabs
import uniffi.imas_core.dateLabel
import uniffi.imas_core.noteWebUrlFor
import uniffi.imas_core.pDeskFilterOptions

/** Pデスクの行き先 (遷移は呼び手 = AppNavigation)。 */
data class PDeskNavigation(
    val onShow: (String) -> Unit,
    val onEvent: (String) -> Unit,
    val onIdol: (String) -> Unit,
    val onSong: (String) -> Unit,
    /** 曲の並び (`題|id,id`)。 */
    val onSongs: (title: String, ids: List<String>) -> Unit,
    val onPoll: (String) -> Unit,
    val onMyContributions: () -> Unit,
    /** 次のライブ → その公演のセトリを予想タブで。 */
    val onPredictSetlist: (String) -> Unit,
    /** 称号ガチャ。 */
    val onGacha: () -> Unit
)

/**
 * Pデスク (tab4。iOS `PDeskView`)。日ごとの見出しで (次のライブも予定の行として流す)
 * 新しい順のフィード (公式ニュース・予定・ノート・アプリの更新・担当の誕生日)。
 * 何を出すか・言葉・並べ方はコア (`p_desk.rs`)。担当・P名刺・記録・遊ぶ・しらべる・みんな は横メニュー。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun PDeskScreen(nav: PDeskNavigation, viewModel: PDeskViewModel = pDeskViewModel()) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()
    LifecycleEventEffect(Lifecycle.Event.ON_RESUME) {
        viewModel.beginVisit()
        viewModel.refresh()
    }
    LifecycleEventEffect(Lifecycle.Event.ON_PAUSE) { viewModel.endVisit() }
    var menuOpen by remember { mutableStateOf(false) }
    val uriHandler = LocalUriHandler.current
    val filters = remember { pDeskFilterOptions() }

    Scaffold(
        topBar = {
            Column {
            TopAppBar(
                title = { Text(L10n.Produce.title.resolve(), fontWeight = FontWeight.Bold) },
                // 左上は自分のアイコン (押すと横メニュー)。
                navigationIcon = { MeTopBarButton() },
                actions = {
                    Box {
                        IconButton(onClick = { menuOpen = true }) {
                            Icon(Icons.Filled.MoreVert, contentDescription = L10n.Produce.menuA11y.resolve())
                        }
                        DropdownMenu(expanded = menuOpen, onDismissRequest = { menuOpen = false }) {
                            DropdownMenuItem(
                                text = { Text(L10n.Produce.readAll.resolve()) },
                                enabled = state.unreadCount > 0,
                                onClick = { menuOpen = false; viewModel.markAllRead() }
                            )
                        }
                    }
                }
            )
            // 種類の切り替えとブランドの行は、流しても上に残す (紙の地に下端の細い罫線。iOS と同じ)。
            Column(Modifier.fillMaxWidth().background(DS.bg)) {
                Column(
                    Modifier.padding(horizontal = DS.Space.screen).padding(bottom = DS.sp2),
                    verticalArrangement = Arrangement.spacedBy(DS.sp2)
                ) {
                    ImasTabs(
                        options = filters.map { it.filter },
                        selection = state.filter,
                        onSelect = viewModel::select,
                        label = { f -> filters.firstOrNull { it.filter == f }?.label.orEmpty() }
                    )
                    BrandMenu(state = state, onToggle = viewModel::toggleBrand, onSet = viewModel::setBrands)
                }
                com.fugaif.imaslivedb.ui.designsystem.ImasRowDivider()
            }
            }
        }
    ) { padding ->
        ImasPage(modifier = Modifier.padding(padding)) {
            Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
                if (state.filter == PDeskFilter.ALL) GachaEntry(nav.onGacha)
                val desk = state.desk
                if (desk == null) {
                    ImasLoadingState(Modifier.padding(vertical = DS.Space.section))
                } else {
                    if (desk.days.isEmpty()) {
                        ImasCard { ImasText(desk.emptyMessage.orEmpty(), ImasTextRole.NOTE) }
                    }
                    desk.days.forEach { day ->
                        ImasDeskDayHeader(title = day.title, sub = day.sub)
                        ImasCardList {
                            day.items.forEachIndexed { index, item ->
                                if (item.markerAbove) ImasReadMarker()
                                val onOpen: () -> Unit = {
                                        viewModel.markRead(item)
                                        when (val link = item.link) {
                                            is PDeskLink.Url -> runCatching { uriHandler.openUri(link.url) }
                                            is PDeskLink.Note -> runCatching { uriHandler.openUri(noteWebUrlFor(link.noteId)) }
                                            is PDeskLink.Poll -> nav.onPoll(link.pollId)
                                            is PDeskLink.MyContributions -> nav.onMyContributions()
                                            is PDeskLink.Songs -> nav.onSongs(link.title, link.songIds)
                                            is PDeskLink.Show -> nav.onShow(link.showId)
                                            is PDeskLink.Event -> nav.onEvent(link.eventId)
                                            is PDeskLink.Idol -> nav.onIdol(link.idolId)
                                            is PDeskLink.Song -> nav.onSong(link.songId)
                                        }
                                }
                                val thumb = (item.leading as? PDeskLeading.Artwork)?.url
                                if (item.kind == PDeskKind.VIDEO) {
                                    ImasDeskVideoRow(
                                        modifier = Modifier.markReadWhenSeen(item, state.isUnread(item)) { viewModel.markRead(item) },
                                        kicker = item.kicker,
                                        title = item.title,
                                        thumbnailUrl = thumb,
                                        showsDivider = index > 0 && !item.markerAbove,
                                        isUnread = state.isUnread(item),
                                        onClick = onOpen
                                    )
                                } else {
                                    ImasDeskRow(
                                        modifier = Modifier.markReadWhenSeen(item, state.isUnread(item)) { viewModel.markRead(item) },
                                        isUnread = state.isUnread(item),
                                        kicker = item.kicker,
                                        title = item.title,
                                        accentHex = item.accentColor,
                                        detail = item.detail,
                                        showsDivider = index > 0 && !item.markerAbove,
                                        onClick = onOpen
                                    ) { Leading(item, state.pickedIdols) }
                                }
                            }
                        }
                    }
                    val more = desk.moreDays
                    if (more != null && desk.days.isNotEmpty()) {
                        ImasButton(
                            title = if (state.isLoadingMore) L10n.Produce.loading.resolve() else L10n.Produce.loadMore.resolve(),
                            onClick = { viewModel.loadMore(more) },
                            role = ImasButtonRole.SECONDARY,
                            size = ImasButtonSize.MEDIUM,
                            fillsWidth = true,
                            enabled = !state.isLoadingMore
                        )
                    }
                }
            }
        }
    }
}

/** いちばん上の称号ガチャの入口。種類を絞っているときは出さない (iOS `PDeskView.gachaEntry`)。 */
@Composable
private fun GachaEntry(onOpen: () -> Unit) {
    val context = LocalContext.current
    val module = remember(context) { AppModule.from(context) }
    val points by module.gachaRepository.points.collectAsStateWithLifecycle()
    val entry by GachaArtStore.entry.collectAsStateWithLifecycle()
    LaunchedEffect(Unit) { GachaArtStore.loadEntry(module) }
    ImasGachaEntryCard(
        art = remember(entry) { entry.take(8).map(GachaArtStore::art) },
        isFree = points?.dailyFree ?: false, balance = points?.balance, onClick = onOpen
    )
}

/** 画面と同じ寿命の 1 つ (タブの未読の印と同じものを見る)。 */
@Composable
fun pDeskViewModel(): PDeskViewModel =
    viewModel(viewModelStoreOwner = LocalContext.current as androidx.lifecycle.ViewModelStoreOwner)

/**
 * しばらく画面に見えていたら既読にする (流し読みで既読になり、素通りでは既読にならない)。
 * 見えているかは行の半分以上が窓の中にあるか。待つ長さはコア (`pDeskReadAfterSeconds`)。
 */
private fun Modifier.markReadWhenSeen(item: PDeskItem, unread: Boolean, onRead: () -> Unit): Modifier = composed {
    if (!unread || !item.marksReadOnView) return@composed this
    var visible by remember(item.id) { mutableStateOf(false) }
    val view = androidx.compose.ui.platform.LocalView.current
    LaunchedEffect(item.id, visible) {
        if (visible) {
            kotlinx.coroutines.delay((pDeskReadAfterSeconds() * 1000).toLong())
            onRead()
        }
    }
    onGloballyPositioned { c ->
        val b = c.boundsInWindow()
        val h = c.size.height.coerceAtLeast(1)
        val shown = (minOf(b.bottom, view.height.toFloat()) - maxOf(b.top, 0f)).coerceAtLeast(0f)
        visible = shown / h >= 0.5f
    }
}

/** ブランドの絞り込み (選んでいるブランドの色の棒と短い名前。押すと選ぶメニュー)。 */
@Composable
private fun BrandMenu(state: PDeskUiState, onToggle: (String) -> Unit, onSet: (List<String>?) -> Unit) {
    var open by remember { mutableStateOf(false) }
    val chosen = state.brandOptions.filter { it.id in state.brandIds }
    Box {
        ImasDeskBrandFilterLabel(
            brands = chosen.map { ImasDeskBrand(it.id, it.label, it.color) },
            modifier = Modifier.clickable { open = true }
                .semantics { contentDescription = L10n.Produce.deskBrandFilterA11y(brands = if (chosen.isEmpty()) L10n.Produce.filterAllA11y.text() else chosen.joinToString("、") { it.label }).text() }
        )
        DropdownMenu(expanded = open, onDismissRequest = { open = false }) {
            state.brandOptions.forEach { b ->
                DropdownMenuItem(
                    text = { Text(b.label) },
                    leadingIcon = { if (b.id in state.brandIds) Icon(Icons.Filled.Check, contentDescription = L10n.Design.selectedA11y.resolve()) },
                    onClick = { onToggle(b.id) }
                )
            }
            ImasRowDivider()
            DropdownMenuItem(text = { Text(L10n.Produce.filterAllBrands.resolve()) }, onClick = { open = false; onSet(emptyList()) })
            DropdownMenuItem(text = { Text(L10n.Produce.filterMyBrands.resolve()) }, onClick = { open = false; onSet(null) })
        }
    }
}

@Composable
private fun Leading(item: PDeskItem, picks: List<Idol>) {
    when (val l = item.leading) {
        is PDeskLeading.News -> ImasNewsPlate()
        is PDeskLeading.Idol -> {
            val idol = picks.firstOrNull { it.id == l.idolId }
            if (idol != null) {
                ImasAvatar(label = idol.shortName, seed = idol.color, brand = idol.brandId, size = 36.dp,
                    entityId = idol.id, reservesPickRing = false)
            } else {
                ImasIconTile(Icons.Filled.Cake, size = ImasIconTileSize.S36, seed = item.accentColor)
            }
        }
        is PDeskLeading.Artwork -> ImasArtwork(title = l.title, seed = l.color, size = 40.dp, imageUrl = l.url)
        is PDeskLeading.Person -> ImasMeAvatar(monogram = l.monogram, imageUrl = l.avatarUrl, size = 36.dp)
        is PDeskLeading.Symbol -> ImasIconTile(symbolIcon(l.symbol), size = ImasIconTileSize.S36, seed = item.accentColor)
    }
}

private fun symbolIcon(symbol: PDeskSymbol): ImageVector = when (symbol) {
    PDeskSymbol.RADIO -> Icons.Filled.Radio
    PDeskSymbol.STREAM -> Icons.Filled.LiveTv
    PDeskSymbol.GAME -> Icons.Filled.SportsEsports
    PDeskSymbol.GOODS -> Icons.Filled.ShoppingBag
    PDeskSymbol.CALENDAR -> Icons.Filled.Event
    PDeskSymbol.SETLIST -> Icons.Filled.FormatListNumbered
    PDeskSymbol.LYRICS -> Icons.Filled.FormatQuote
    PDeskSymbol.TICKET -> Icons.Filled.ConfirmationNumber
    PDeskSymbol.POLL -> Icons.Filled.HowToVote
    PDeskSymbol.LIVE -> Icons.Filled.Mic
    PDeskSymbol.GOOD -> Icons.Filled.ThumbUp
}
