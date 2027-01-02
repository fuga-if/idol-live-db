package com.fugaif.imaslivedb.ui.games

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.ConfirmationNumber
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.fugaif.imaslivedb.data.gacha.GachaPick
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.designsystem.ImasButton
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyState
import com.fugaif.imaslivedb.ui.designsystem.ImasErrorAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaAgainPlate
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaArt
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaEntryCell
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaGridSize
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaKindTab
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaKindTabs
import com.fugaif.imaslivedb.ui.designsystem.ImasLoadingState
import com.fugaif.imaslivedb.ui.designsystem.ImasRowChevron
import com.fugaif.imaslivedb.ui.designsystem.ImasRowDivider
import com.fugaif.imaslivedb.ui.designsystem.ImasSegmented
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import com.fugaif.imaslivedb.ui.theme.QS
import com.fugaif.imaslivedb.ui.theme.imasPress
import kotlinx.coroutines.launch
import uniffi.imas_core.GachaEntry
import uniffi.imas_core.GachaItemKind
import uniffi.imas_core.GachaOwnedFilter
import uniffi.imas_core.GachaPickSheet
import uniffi.imas_core.GachaRarity
import uniffi.imas_core.GachaTicket
import uniffi.imas_core.gachaKindLabel
import uniffi.imas_core.gachaParseKind
import uniffi.imas_core.gachaSongsId

/** 並べる順。 */
private val KINDS = listOf(GachaItemKind.SONG, GachaItemKind.IDOL, GachaItemKind.UNIT, GachaItemKind.EVENT)

/**
 * 出る称号 (iOS `GachaContentsView`)。そのガチャに入っている曲・アイドル・ユニット・公演を並べ、持っているものにはレア度を付ける。
 * 楽曲の券は曲だけなので、種類の代わりにブランドで絞り込む。並びと絞り込みはコア (domain::gacha_collection)。
 *
 * @param brand null は ALL。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun GachaContentsScreen(brand: String?, name: String, onBack: () -> Unit) {
    val context = LocalContext.current
    val module = remember(context) { AppModule.from(context) }
    val repo = module.gachaRepository
    val isSongs = brand == gachaSongsId()
    val titles by repo.titles.collectAsStateWithLifecycle()
    var kind by rememberSaveable { mutableStateOf(GachaItemKind.SONG) }
    var filter by rememberSaveable { mutableStateOf(GachaOwnedFilter.ALL) }
    /** 楽曲の券の中で選んでいるブランド (null は全部)。 */
    var within by rememberSaveable { mutableStateOf<String?>(null) }
    var ticket by remember { mutableStateOf<GachaTicket?>(null) }
    var entries by remember { mutableStateOf<List<GachaEntry>?>(null) }
    var showsRates by remember { mutableStateOf(false) }

    LaunchedEffect(titles) {
        GachaArtStore.load(module)
        val input = titles.map { it.coreInput }
        ticket = runCatching { module.snapshotStoreProvider.query { it.gachaTickets(input, 0u) } }.getOrDefault(emptyList())
            .firstOrNull { it.brand == brand }
    }
    LaunchedEffect(kind, within, filter, titles) {
        val input = titles.map { it.coreInput }
        val (k, w, f) = Triple(kind, within, filter)
        entries = runCatching { module.snapshotStoreProvider.query { it.gachaContents(brand, k, w, f, input) } }.getOrDefault(emptyList())
    }

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(L10n.Gacha.contentsTitle(name = name).resolve(), fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis) },
                navigationIcon = { IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, L10n.Common.actionBack.text()) } },
                actions = {
                    // 種類のタブが無いので、持っている数はここに出す。
                    ticket?.takeIf { isSongs }?.let {
                        Text("%,d/%,d".format(it.owned.toInt(), it.total.toInt()), style = QS.num(15), color = DS.ink2, maxLines = 1, modifier = Modifier.padding(end = DS.sp6))
                    }
                }
            )
        }
    ) { padding ->
        Column(Modifier.fillMaxSize().padding(padding)) {
            if (isSongs) {
                GachaBrandChips(ticket?.brands.orEmpty(), within, Modifier.padding(top = DS.sp3)) { within = it }
            } else {
                ImasGachaKindTabs(ticket?.kinds.orEmpty().map { ImasGachaKindTab(it.kind, it.label, "${it.owned}/${it.total}") }, kind) { kind = it }
            }
            Row(
                verticalAlignment = Alignment.CenterVertically,
                modifier = Modifier.fillMaxWidth().padding(horizontal = DS.sp6, vertical = DS.sp3)
            ) {
                ImasSegmented(
                    options = listOf(GachaOwnedFilter.ALL, GachaOwnedFilter.OWNED, GachaOwnedFilter.MISSING), selection = filter,
                    onSelect = { filter = it },
                    label = {
                        when (it) {
                            GachaOwnedFilter.ALL -> L10n.Gacha.contentsFilterAll
                            GachaOwnedFilter.OWNED -> L10n.Gacha.contentsFilterOwned
                            GachaOwnedFilter.MISSING -> L10n.Gacha.contentsFilterMissing
                        }.text()
                    },
                    modifier = Modifier.weight(1.4f)
                )
                Spacer(Modifier.weight(0.3f))
                Row(
                    verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(DS.sp2),
                    modifier = Modifier.heightIn(min = DS.Size.touch).imasPress { showsRates = true }
                ) {
                    Text(L10n.Gacha.contentsRates.resolve(), style = ImasTextRole.VALUE.style, color = DS.ink2)
                    ImasRowChevron()
                }
            }
            val list = entries
            when {
                list == null -> ImasLoadingState()
                list.isEmpty() -> ImasEmptyState(
                    icon = Icons.Filled.ConfirmationNumber,
                    title = (if (filter == GachaOwnedFilter.MISSING) L10n.Gacha.contentsEmptyMissing else L10n.Gacha.contentsEmptyOwned).resolve()
                )
                else -> key(kind, within) { GachaEntryGrid(kind, list, Modifier.fillMaxSize()) }
            }
        }
    }
    if (showsRates) GachaRatesSheet(repo, brand, name) { showsRates = false }
}

/**
 * 称号の格子 (iOS `GachaEntryGrid`)。アイドルは丸いアイコンを 4 列、ほかはジャケットなどを 3 列 (広い画面では増える)。
 *
 * @param selectedId 選んでいるもの (選ぶ画面だけ)。
 */
@Composable
fun GachaEntryGrid(
    kind: GachaItemKind, entries: List<GachaEntry>, modifier: Modifier = Modifier,
    selectedId: String? = null, onSelect: ((GachaEntry) -> Unit)? = null
) {
    LazyVerticalGrid(
        columns = GridCells.Adaptive(if (kind == GachaItemKind.IDOL) ImasGachaGridSize.idol else ImasGachaGridSize.picture),
        horizontalArrangement = Arrangement.spacedBy(DS.sp4), verticalArrangement = Arrangement.spacedBy(DS.sp5),
        contentPadding = PaddingValues(start = DS.sp6, end = DS.sp6, top = DS.sp3, bottom = DS.sp8),
        modifier = modifier
    ) {
        items(entries, key = { it.id }) { e ->
            ImasGachaEntryCell(
                kind = e.kind, title = e.title, rarity = e.rarity, art = remember(e) { GachaArtStore.art(e) }, isSelected = e.id == selectedId,
                modifier = if (onSelect != null) Modifier.imasPress { onSelect(e) } else Modifier
            )
        }
    }
}

/**
 * 好きなSSRを選ぶ (iOS `GachaPickView`)。UR がもう一度出たときに、同じガチャの中から 1 つ SSR でもらう。
 * 何回分かあるときは、もらうたびに次の分へ移る。候補はコア (domain::gacha_collection)、もらうのはサーバー。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun GachaPickScreen(onClose: () -> Unit) {
    val context = LocalContext.current
    val module = remember(context) { AppModule.from(context) }
    val repo = module.gachaRepository
    val picks by repo.picks.collectAsStateWithLifecycle()
    val pick = picks.firstOrNull()
    val scope = rememberCoroutineScope()
    var kind by remember { mutableStateOf(GachaItemKind.SONG) }
    var sheet by remember { mutableStateOf<GachaPickSheet?>(null) }
    var again by remember { mutableStateOf<ImasGachaArt?>(null) }
    var chosen by remember { mutableStateOf<GachaEntry?>(null) }
    var sending by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }

    LaunchedEffect(pick?.id) {
        if (pick == null) { onClose(); return@LaunchedEffect }
        GachaArtStore.load(module)
        val artwork = if (pick.kind == "song") runCatching { module.songRepository.fetchSong(pick.itemId) }.getOrNull()?.artworkUrl else null
        again = GachaArtStore.art(pick.entry(artwork))
        val input = repo.titles.value.map { it.coreInput }
        val next = runCatching { module.snapshotStoreProvider.query { it.gachaPickSheet(pick.brand, input) } }.getOrNull()
        chosen = null
        sheet = next
        if (next != null && next.entries.none { it.kind == kind }) KINDS.firstOrNull { k -> next.entries.any { it.kind == k } }?.let { kind = it }
    }

    val ur = sheet?.rarity == GachaRarity.UR
    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text((if (ur) L10n.Gacha.pickTitleUr else L10n.Gacha.pickTitle).resolve(), fontWeight = FontWeight.Bold) },
                navigationIcon = { IconButton(onClick = onClose) { Icon(Icons.Filled.Close, L10n.Common.actionClose.text()) } }
            )
        },
        bottomBar = {
            if (pick != null && sheet != null) {
                Column {
                    ImasRowDivider()
                    val e = chosen
                    Box(Modifier.padding(horizontal = DS.sp6, vertical = DS.sp4)) {
                        ImasButton(
                            title = when {
                                e == null -> (if (ur) L10n.Gacha.pickTitleUr else L10n.Gacha.pickTitle).resolve()
                                ur -> L10n.Gacha.pickGetUr(title = e.title).resolve()
                                else -> L10n.Gacha.pickGet(title = e.title).resolve()
                            },
                            onClick = {
                                if (e != null && !sending) scope.launch {
                                    sending = true
                                    if (!repo.pick(pick, e)) error = L10n.Gacha.errorPick.text()
                                    sending = false
                                }
                            },
                            fillsWidth = true, enabled = e != null && !sending
                        )
                    }
                }
            }
        }
    ) { padding ->
        val s = sheet
        if (pick == null || s == null) {
            ImasLoadingState(Modifier.padding(padding))
        } else {
            Column(Modifier.fillMaxSize().padding(padding)) {
                again?.let {
                    ImasGachaAgainPlate(it, L10n.Gacha.pickAgain(title = pick.title).resolve(), Modifier.padding(horizontal = DS.sp6, vertical = DS.sp3))
                }
                ImasGachaKindTabs(
                    remember(s) {
                        KINDS.mapNotNull { k ->
                            s.entries.count { it.kind == k }.takeIf { it > 0 }?.let { ImasGachaKindTab(k, gachaKindLabel(k), "$it") }
                        }
                    }, kind
                ) { kind = it }
                key(kind) {
                    GachaEntryGrid(kind, remember(s, kind) { s.entries.filter { it.kind == kind } }, Modifier.weight(1f),
                        selectedId = chosen?.takeIf { it.kind == kind }?.id) { chosen = it }
                }
            }
        }
    }
    ImasErrorAlert(message = error, onDismiss = { error = null }, title = L10n.Gacha.errorTitle.text())
}

/** もう一度出た UR の絵。候補には入っていないので、引いたときの名前から作る。 */
private fun GachaPick.entry(artwork: String?) = GachaEntry(
    kind = gachaParseKind(kind) ?: GachaItemKind.SONG, id = itemId, title = title,
    brandId = brand.takeIf { it != gachaSongsId() }, color = null, artworkUrl = artwork, date = null, rarity = GachaRarity.UR
)
