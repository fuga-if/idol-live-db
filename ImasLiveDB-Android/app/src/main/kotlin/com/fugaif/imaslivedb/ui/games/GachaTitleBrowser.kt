package com.fugaif.imaslivedb.ui.games

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.GridItemSpan
import androidx.compose.foundation.lazy.grid.LazyGridState
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.lazy.grid.rememberLazyGridState
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ConfirmationNumber
import androidx.compose.material.icons.filled.Search
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.input.nestedscroll.NestedScrollConnection
import androidx.compose.ui.input.nestedscroll.NestedScrollSource
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalFocusManager
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.fugaif.imaslivedb.data.gacha.GachaRepository
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.designsystem.ImasChipRow
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyState
import com.fugaif.imaslivedb.ui.designsystem.ImasFilterChip
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaEntryCell
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaGridSize
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaKindTab
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaKindTabs
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaRarityJump
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaRarityJumpWidth
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaTitleSectionHeader
import com.fugaif.imaslivedb.ui.designsystem.ImasLoadingState
import com.fugaif.imaslivedb.ui.designsystem.ImasSearchField
import com.fugaif.imaslivedb.ui.designsystem.ImasSegmented
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.imasPress
import kotlinx.coroutines.launch
import uniffi.imas_core.GachaItemKind
import uniffi.imas_core.GachaTitleBrand
import uniffi.imas_core.GachaTitleEntry
import uniffi.imas_core.GachaTitleOrder
import uniffi.imas_core.GachaTitleQuery
import uniffi.imas_core.GachaTitleSection
import uniffi.imas_core.GachaTitleShelf

/**
 * 集めた称号を、種類・ブランド・並べ方・名前で探す一覧 (iOS `GachaTitleBrowser`)。
 * 「集めた称号」と、付ける称号を選ぶ画面で同じものを使う。並びと絞り込みはコア (domain::gacha_titles)。
 *
 * @param includesMissing 名前で探したとき、まだ持っていないものも出すか。
 * @param mark 絵に重ねる印 (「付けている」など)。無ければ null。
 */
@Composable
fun GachaTitleBrowser(
    modifier: Modifier = Modifier, includesMissing: Boolean = true,
    mark: (GachaTitleEntry) -> String?, onSelect: (GachaTitleEntry) -> Unit
) {
    val context = LocalContext.current
    val module = remember(context) { AppModule.from(context) }
    val repo = module.gachaRepository
    val titles by repo.titles.collectAsStateWithLifecycle()
    val loaded by repo.titlesLoaded.collectAsStateWithLifecycle()
    var kind by rememberSaveable { mutableStateOf<GachaItemKind?>(null) }
    var brand by rememberSaveable { mutableStateOf<String?>(null) }
    var order by rememberSaveable { mutableStateOf(GachaTitleOrder.RARITY) }
    var text by rememberSaveable { mutableStateOf("") }
    var shelf by remember { mutableStateOf<GachaTitleShelf?>(null) }
    val isSearching = text.isNotBlank()

    LaunchedEffect(Unit) {
        GachaArtStore.load(module)
        repo.refresh()
    }
    // 打っている途中の古い結果は、ここが作り直されて捨てられる。
    LaunchedEffect(kind, brand, order, text, titles) {
        val input = titles.map { it.coreInput }
        val query = GachaTitleQuery(kind, brand, order, text, GachaRepository.today(), includesMissing)
        runCatching { module.snapshotStoreProvider.query { it.gachaTitleShelf(input, query) } }.getOrNull()?.let { shelf = it }
    }

    Column(modifier.fillMaxSize()) {
        val s = shelf
        when {
            !loaded || (s == null && titles.isNotEmpty()) -> ImasLoadingState()
            s == null || titles.isEmpty() -> ImasEmptyState(
                icon = Icons.Filled.ConfirmationNumber, title = L10n.Gacha.titlesEmpty.resolve(), message = L10n.Gacha.titlesEmptyNote.resolve()
            )
            else -> {
                if (s.showsTools) {
                    ImasSearchField(
                        prompt = L10n.Gacha.titlesSearch.text(), text = text, onTextChange = { text = it },
                        modifier = Modifier.fillMaxWidth().padding(horizontal = DS.sp6, vertical = DS.sp3)
                    )
                    ImasGachaKindTabs(s.tabs.map { ImasGachaKindTab(it.kind, it.label, "%,d".format(it.count.toInt())) }, kind) { kind = it }
                }
                // 絞り込みを変えたら先頭から見せる。文字を打つ間は、打つたびに作り直さない。
                key(kind, brand, order, isSearching) {
                    TitleGrid(s, kind, isSearching, mark, onSelect) { TitleFilters(s, brand, { brand = it }, order, { order = it }) }
                }
            }
        }
    }
}

/** ブランドの札 (1 段で横に送る)。[selected] null は全ブランド。 */
@Composable
internal fun GachaBrandChips(brands: List<GachaTitleBrand>, selected: String?, modifier: Modifier = Modifier, onSelect: (String?) -> Unit) {
    Box(modifier) {
        ImasChipRow(contentPadding = DS.sp6) {
            ImasFilterChip(label = L10n.Gacha.titlesAllBrands.resolve(), selected = selected == null, onClick = { onSelect(null) })
            brands.forEach { b ->
                ImasFilterChip(label = b.name, selected = selected == b.id, onClick = { onSelect(if (selected == b.id) null else b.id) }, brand = b.id)
            }
        }
    }
}

/** ブランドと並べ方。 */
@Composable
private fun TitleFilters(
    shelf: GachaTitleShelf, brand: String?, onBrand: (String?) -> Unit, order: GachaTitleOrder, onOrder: (GachaTitleOrder) -> Unit
) {
    Column(Modifier.fillMaxWidth().background(DS.bg).padding(vertical = DS.sp3), verticalArrangement = Arrangement.spacedBy(DS.sp3)) {
        if (shelf.showsTools) {
            GachaBrandChips(shelf.brands, brand, onSelect = onBrand)
        }
        ImasSegmented(
            options = listOf(GachaTitleOrder.RARITY, GachaTitleOrder.NEWEST), selection = order, onSelect = onOrder,
            label = { (if (it == GachaTitleOrder.RARITY) L10n.Gacha.titlesOrderRarity else L10n.Gacha.titlesOrderNewest).text() },
            modifier = Modifier.fillMaxWidth(0.6f).padding(start = DS.sp6)
        )
    }
}

/**
 * 区切りごとの格子。上に [filters] を重ね、下へ送っている間は隠して一覧を広く見せる。
 * 今見えている区切りの見出しは、上に残す。
 */
@Composable
private fun TitleGrid(
    shelf: GachaTitleShelf, kind: GachaItemKind?, isSearching: Boolean,
    mark: (GachaTitleEntry) -> String?, onSelect: (GachaTitleEntry) -> Unit, filters: @Composable () -> Unit
) {
    if (shelf.sections.isEmpty()) {
        Column {
            if (!isSearching) filters()
            ImasEmptyState(
                icon = if (isSearching) Icons.Filled.Search else Icons.Filled.ConfirmationNumber,
                title = (if (isSearching) L10n.Gacha.titlesNotFound else L10n.Gacha.contentsEmptyOwned).resolve()
            )
        }
        return
    }
    val state = rememberLazyGridState()
    val scope = rememberCoroutineScope()
    val density = LocalDensity.current
    val focus = LocalFocusManager.current
    var hidden by remember { mutableStateOf(false) }
    var filterHeight by remember { mutableIntStateOf(0) }
    val slack = with(density) { DS.sp7.toPx() }
    val connection = remember(state) {
        object : NestedScrollConnection {
            /** 同じ向きに送った量。指の揺れで出たり消えたりしないようにする。 */
            private var run = 0f
            override fun onPostScroll(consumed: Offset, available: Offset, source: NestedScrollSource): Offset {
                val y = consumed.y
                if (y != 0f) {
                    if (source == NestedScrollSource.UserInput) focus.clearFocus()
                    run = if (run * y < 0f) y else run + y
                    if (run < -slack && state.firstVisibleItemIndex > 0) hidden = true else if (run > slack) hidden = false
                }
                if (!state.canScrollBackward) hidden = false
                return Offset.Zero
            }
        }
    }
    val showsFilters = !isSearching && !hidden
    val current by remember(shelf) { derivedStateOf { state.sectionAtTop(shelf.sections, if (hidden) filterHeight else 0) } }

    Box(Modifier.fillMaxSize().nestedScroll(connection)) {
        LazyVerticalGrid(
            state = state,
            columns = GridCells.Adaptive(ImasGachaGridSize.minimum(kind == GachaItemKind.IDOL, shelf.showsJump)),
            horizontalArrangement = Arrangement.spacedBy(DS.sp4), verticalArrangement = Arrangement.spacedBy(DS.sp5),
            contentPadding = PaddingValues(
                start = DS.sp6, end = if (shelf.showsJump) ImasGachaRarityJumpWidth + DS.sp4 else DS.sp6,
                top = if (isSearching) DS.sp1 else with(density) { filterHeight.toDp() }, bottom = DS.sp8
            ),
            modifier = Modifier.fillMaxSize()
        ) {
            shelf.sections.forEach { s ->
                item(key = "section ${s.id}", span = { GridItemSpan(maxLineSpan) }, contentType = "section") {
                    ImasGachaTitleSectionHeader(s.rarity, s.label, s.entries.size)
                }
                items(s.entries, key = { it.key }, contentType = { it.entry.kind }) { e ->
                    ImasGachaEntryCell(
                        kind = e.entry.kind, title = e.entry.title, rarity = e.entry.rarity, art = remember(e.entry) { GachaArtStore.art(e.entry) },
                        modifier = Modifier.imasPress { onSelect(e) }, mark = mark(e)
                    )
                }
            }
        }
        Column(Modifier.fillMaxWidth()) {
            AnimatedVisibility(showsFilters, enter = fadeIn(), exit = fadeOut()) {
                Box(Modifier.onSizeChanged { filterHeight = it.height }) { filters() }
            }
            current?.let { ImasGachaTitleSectionHeader(it.rarity, it.label, it.entries.size, Modifier.background(DS.bg).padding(horizontal = DS.sp6)) }
        }
        if (shelf.showsJump) {
            ImasGachaRarityJump(shelf.sections.mapNotNull { it.rarity }, Modifier.align(Alignment.CenterEnd).padding(end = DS.sp1)) { r ->
                val at = shelf.sections.indexOfFirst { it.rarity == r }
                scope.launch {
                    if (at <= 0) {
                        hidden = false
                        state.scrollToItem(0)
                    } else {
                        // 絞り込みを隠して、見出しを一覧のいちばん上に合わせる。
                        hidden = true
                        state.scrollToItem(shelf.sections.take(at).sumOf { it.entries.size + 1 }, filterHeight)
                    }
                }
            }
        }
    }
}

/**
 * 一覧の上端にかかっている区切り。先頭の見出しがまだ見えているときは null (重ねて出さない)。
 *
 * @param above 上に重ねるものが無くて、余白の分まで一覧が見えている高さ。
 */
private fun LazyGridState.sectionAtTop(sections: List<GachaTitleSection>, above: Int): GachaTitleSection? {
    if (!canScrollBackward) return null
    val first = layoutInfo.visibleItemsInfo.firstOrNull { it.offset.y + it.size.height > -above } ?: return null
    var from = 0
    for (s in sections) {
        val next = from + s.entries.size + 1
        if (first.index < next) return s.takeIf { first.index > from || first.offset.y < -above }
        from = next
    }
    return null
}
