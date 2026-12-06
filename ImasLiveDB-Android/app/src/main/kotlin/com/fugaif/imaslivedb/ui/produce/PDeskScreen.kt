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
import com.fugaif.imaslivedb.ui.designsystem.ImasArtwork
import com.fugaif.imaslivedb.ui.designsystem.ImasAvatar
import com.fugaif.imaslivedb.ui.designsystem.ImasButton
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonRole
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonSize
import com.fugaif.imaslivedb.ui.designsystem.ImasCard
import com.fugaif.imaslivedb.ui.designsystem.ImasCardList
import com.fugaif.imaslivedb.ui.designsystem.ImasDeskDayHeader
import com.fugaif.imaslivedb.ui.designsystem.ImasDeskRow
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
import com.fugaif.imaslivedb.ui.navigation.LocalOpenDestination
import com.fugaif.imaslivedb.ui.navigation.icon
import com.fugaif.imaslivedb.ui.settings.MeTopBarButton
import com.fugaif.imaslivedb.ui.theme.AppPreferences
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasText
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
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
    val onPredictSetlist: (String) -> Unit
)

/**
 * Pデスク (tab4。iOS `PDeskView`)。いちばん上に次のライブの札を固定し、その下に日ごとの見出しで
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
            TopAppBar(
                title = { Text("Pデスク", fontWeight = FontWeight.Bold) },
                // 左上は自分のアイコン (押すと横メニュー)。
                navigationIcon = { MeTopBarButton() },
                actions = {
                    Box {
                        IconButton(onClick = { menuOpen = true }) {
                            Icon(Icons.Filled.MoreVert, contentDescription = "Pデスクのメニュー")
                        }
                        DropdownMenu(expanded = menuOpen, onDismissRequest = { menuOpen = false }) {
                            DropdownMenuItem(
                                text = { Text("すべて既読にする") },
                                enabled = state.unreadCount > 0,
                                onClick = { menuOpen = false; viewModel.markAllRead() }
                            )
                        }
                    }
                }
            )
        }
    ) { padding ->
        ImasPage(modifier = Modifier.padding(padding)) {
            state.nextLive?.let { next ->
                NextLiveTicket(next = next, seed = state.pickSeed, onPredict = { nav.onPredictSetlist(next.show.id) })
            }
            OthersSection(pickSeed = state.pickSeed)
            Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
                ImasTabs(
                    options = filters.map { it.filter },
                    selection = state.filter,
                    onSelect = viewModel::select,
                    label = { f -> filters.firstOrNull { it.filter == f }?.label.orEmpty() }
                )
                BrandMenu(state = state, onToggle = viewModel::toggleBrand, onSet = viewModel::setBrands)
                val desk = state.desk
                if (desk == null) {
                    Box(Modifier.fillMaxWidth().padding(vertical = DS.Space.section), contentAlignment = Alignment.Center) {
                        CircularProgressIndicator()
                    }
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
                            title = if (state.isLoadingMore) "読み込んでいます" else "もっと前を見る",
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
        Row(
            Modifier.fillMaxWidth().clickable { open = true }.padding(horizontal = 4.dp, vertical = 2.dp)
                .semantics { contentDescription = "ブランドを絞る: " + if (chosen.isEmpty()) "すべて" else chosen.joinToString("、") { it.label } },
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            Icon(Icons.Filled.FilterList, contentDescription = null, tint = DS.ink2, modifier = Modifier.size(16.dp))
            if (chosen.isEmpty()) {
                ImasText("すべてのブランド", ImasTextRole.META, color = DS.ink2)
            } else {
                chosen.forEach { b ->
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                        Box(Modifier.width(3.dp).height(11.dp).background(b.color?.let { runCatching { hexToColor(it) }.getOrNull() } ?: DS.ink))
                        ImasText(b.label, ImasTextRole.META, color = DS.ink, maxLines = 1)
                    }
                }
            }
        }
        DropdownMenu(expanded = open, onDismissRequest = { open = false }) {
            state.brandOptions.forEach { b ->
                DropdownMenuItem(
                    text = { Text(b.label) },
                    leadingIcon = { if (b.id in state.brandIds) Icon(Icons.Filled.Check, contentDescription = "選択中") },
                    onClick = { onToggle(b.id) }
                )
            }
            HorizontalDivider()
            DropdownMenuItem(text = { Text("すべてのブランド") }, onClick = { open = false; onSet(emptyList()) })
            DropdownMenuItem(text = { Text("担当ブランドに合わせる") }, onClick = { open = false; onSet(null) })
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

/** 次のライブ。チケット + 「セトリを予想」(iOS の「コールを見る」は歌詞が無いので出さない)。 */
@Composable
private fun NextLiveTicket(next: PDeskNextLive, seed: String?, onPredict: () -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
        ImasTicket(
            label = if (next.isPlanned) "参加予定" else "お気に入り",
            imprint = if (next.isPlanned) "ADMIT ONE" else null,
            title = AppPreferences.eventDisplayName(next.event.name),
            metaImprint = dateLabel(next.show.date, com.fugaif.imaslivedb.data.model.JstDay.today()),
            meta = next.show.name.takeIf { it.isNotEmpty() && it != next.event.name },
            seed = seed,
            brand = next.event.brandId,
            countdown = next.daysUntil?.let {
                if (it == 0u) ImasTicketCountdown(value = "今日", prefix = "", unit = "") else ImasTicketCountdown(value = "$it")
            },
            onOpen = onPredict
        )
        ImasButton(
            title = "セトリを予想する",
            onClick = onPredict,
            role = ImasButtonRole.PRIMARY,
            size = ImasButtonSize.MEDIUM,
            fillsWidth = true
        )
    }
}

/** タブバーから外した画面の入口 (外していなければ出さない)。並べ方はコア。 */
@Composable
private fun OthersSection(pickSeed: String?) {
    val tabKeys = AppPreferences.tabBarKeys
    val chatState by AppModule.from(LocalContext.current).chatGptPlanService.state.collectAsState()
    val chatConnected = chatState.canUsePlan
    val others = remember(tabKeys, chatConnected) {
        appNavigationSectionsWithTabs(lyricsAvailable = false, chatConnected = chatConnected, tabKeys = tabKeys)
            .firstOrNull { it.title == "そのほか" }?.items.orEmpty()
    }
    if (others.isEmpty()) return
    val open = LocalOpenDestination.current
    ImasShortcutGroup("そのほか") {
        others.forEach { item ->
            ImasShortcutTile(icon = item.destination.icon, label = item.label, seed = pickSeed, onClick = { open(item.destination) })
        }
    }
}
