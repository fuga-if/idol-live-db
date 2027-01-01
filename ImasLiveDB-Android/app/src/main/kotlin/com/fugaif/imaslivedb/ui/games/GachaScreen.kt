package com.fugaif.imaslivedb.ui.games

import android.app.Application
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.PagerState
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewModelScope
import androidx.lifecycle.viewmodel.compose.viewModel
import com.fugaif.imaslivedb.data.gacha.GachaDrawResult
import com.fugaif.imaslivedb.data.gacha.GachaRepository
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.designsystem.ImasCardList
import com.fugaif.imaslivedb.ui.designsystem.ImasErrorAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasFullScreenDialog
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaBalance
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaDrawButtons
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaKindRateRow
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaLink
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaLinkDivider
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaRateRow
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaTabs
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaTicketCard
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaTicketWidth
import com.fugaif.imaslivedb.ui.designsystem.ImasLoadingState
import com.fugaif.imaslivedb.ui.designsystem.ImasNavRow
import com.fugaif.imaslivedb.ui.designsystem.ImasRowDivider
import com.fugaif.imaslivedb.ui.designsystem.ImasSection
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeaderStyle
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbar
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbarKind
import com.fugaif.imaslivedb.ui.designsystem.ImasSignInPrompt
import com.fugaif.imaslivedb.ui.designsystem.ImasValueRow
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import com.fugaif.imaslivedb.ui.theme.imasPress
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.collectLatest
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.drop
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.launch
import uniffi.imas_core.GachaDrawButton
import uniffi.imas_core.GachaTicket
import uniffi.imas_core.gachaDrawNote
import uniffi.imas_core.gachaRatesSheet
import uniffi.imas_core.gachaSongsId

// =============================================================================
// 称号ガチャ。iOS `GachaView` の移植。Pポイントで引き、曲・アイドル・ユニット・公演の称号が当たる。
// ALL と各ブランドの券が横に並び、送るとそのガチャになる。
// 中身・コンプリートまでの残り・値段のボタンはコア (domain::gacha / gacha_collection)。引く・当たりはサーバー。
// =============================================================================

/**
 * 演出 1 回分。[brand] は引いたガチャ (null は ALL)。
 * 結果の中身が前と同じでも別の回として扱うため、値の比較をしない (data class にしない)。
 */
class GachaShowRequest(val result: GachaDrawResult, val brand: String?)

class GachaViewModel(app: Application) : AndroidViewModel(app) {
    private val module = AppModule.from(app)
    val repo: GachaRepository = module.gachaRepository
    private val _tickets = MutableStateFlow<List<GachaTicket>>(emptyList())
    val tickets: StateFlow<List<GachaTicket>> = _tickets.asStateFlow()
    private val _show = MutableStateFlow<GachaShowRequest?>(null)
    val show: StateFlow<GachaShowRequest?> = _show.asStateFlow()
    private val _drawing = MutableStateFlow(false)
    val drawing: StateFlow<Boolean> = _drawing.asStateFlow()
    private val _error = MutableStateFlow<String?>(null)
    val error: StateFlow<String?> = _error.asStateFlow()

    /** 今の演出をリザルトまで見たか。 */
    var resultSeen = false

    init {
        val auth = module.authService.state
        viewModelScope.launch {
            GachaArtStore.load(module)
            if (repo.titlesLoaded.value || !auth.value.isSignedIn) count()
            if (auth.value.isSignedIn) repo.refresh()
            count()
            repo.titles.drop(1).collectLatest { count() }
        }
        viewModelScope.launch {
            auth.map { it.isSignedIn }.distinctUntilChanged().drop(1).collect { if (it) repo.refresh() else repo.signedOut() }
        }
        if (com.fugaif.imaslivedb.BuildConfig.DEBUG) _show.value = GachaDemo.draw()?.let { GachaShowRequest(it, null) }
    }

    private suspend fun count() {
        val titles = repo.titles.value.map { it.coreInput }
        runCatching { module.snapshotStoreProvider.query { it.gachaTickets(titles, GachaArtStore.seed) } }.getOrNull()?.let { all ->
            // 楽曲のガチャをまだ知らないサーバーなら、楽曲の券は出さない。
            _tickets.value = if (repo.cost.song == null) all.filter { it.brand != gachaSongsId() } else all
        }
    }

    fun draw(button: GachaDrawButton, brand: String?) {
        if (_drawing.value) return
        viewModelScope.launch {
            _drawing.value = true
            try {
                val demo = if (com.fugaif.imaslivedb.BuildConfig.DEBUG) GachaDemo.draw() else null
                val result = demo ?: repo.draw(button.count.toInt(), brand)
                resultSeen = false
                _show.value = GachaShowRequest(result, brand)
            } catch (e: GachaRepository.DrawFailure) {
                _show.value = null
                _error.value = e.message
            } finally {
                _drawing.value = false
            }
        }
    }

    fun closeShow(next: GachaDrawButton?) {
        // 続けて引くときは画面を閉じずに、新しい結果へ差し替える。
        if (next != null) draw(next, _show.value?.brand) else _show.value = null
    }

    fun clearError() { _error.value = null }
}

private enum class GachaSheet { RATES, POINTS }

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun GachaScreen(
    onBack: () -> Unit,
    onOpenTitles: () -> Unit,
    onOpenContents: (brand: String?, name: String) -> Unit,
    onOpenItem: (kind: String, id: String) -> Unit,
    viewModel: GachaViewModel = viewModel()
) {
    val context = LocalContext.current
    val auth = remember(context) { AppModule.from(context).authService }
    val authState by auth.state.collectAsState()
    val points by viewModel.repo.points.collectAsStateWithLifecycle()
    val titles by viewModel.repo.titles.collectAsStateWithLifecycle()
    val titlesLoaded by viewModel.repo.titlesLoaded.collectAsStateWithLifecycle()
    val picks by viewModel.repo.picks.collectAsStateWithLifecycle()
    val tickets by viewModel.tickets.collectAsStateWithLifecycle()
    val show by viewModel.show.collectAsStateWithLifecycle()
    val drawing by viewModel.drawing.collectAsStateWithLifecycle()
    val error by viewModel.error.collectAsStateWithLifecycle()
    var sheet by remember { mutableStateOf<GachaSheet?>(null) }
    var showsPick by remember { mutableStateOf(false) }
    val scope = rememberCoroutineScope()
    val pager = rememberPagerState { tickets.size }
    val ticket = tickets.getOrNull(pager.currentPage)

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(L10n.Gacha.title.resolve(), fontWeight = FontWeight.Bold) },
                navigationIcon = { IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, L10n.Common.actionBack.text()) } },
                actions = {
                    points?.let { p ->
                        Box(
                            contentAlignment = Alignment.Center,
                            modifier = Modifier.heightIn(min = DS.Size.touch)
                                .imasPress(onClickLabel = L10n.Gacha.pointsTitle.text()) { sheet = GachaSheet.POINTS }
                                .padding(horizontal = DS.Space.screen)
                        ) { ImasGachaBalance(p.balance) }
                    }
                }
            )
        },
        bottomBar = {
            if (ticket != null) {
                Column(
                    horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(DS.sp3),
                    modifier = Modifier.fillMaxWidth().navigationBarsPadding().padding(start = DS.sp6, end = DS.sp6, top = DS.sp3, bottom = DS.sp4)
                ) {
                    if (authState.isSignedIn) {
                        Text(gachaDrawNote(ticket.brand, ticket.remaining == 0u), style = ImasTextRole.META.style, color = DS.ink2, textAlign = TextAlign.Center)
                        ImasGachaDrawButtons(
                            buttons = remember(points, ticket.brand) { viewModel.repo.drawButtons(ticket.brand) },
                            disabled = drawing || points == null || ticket.urRemaining == 0u,
                            modifier = Modifier.fillMaxWidth(),
                            onDraw = { viewModel.draw(it, ticket.brand) }
                        )
                    } else {
                        ImasSignInPrompt(message = L10n.Gacha.signIn.resolve())
                    }
                }
            }
        }
    ) { padding ->
        if (tickets.isEmpty()) {
            ImasLoadingState(Modifier.padding(padding))
        } else {
            Column(Modifier.fillMaxSize().padding(padding)) {
                ImasGachaTabs(remember(tickets) { tickets.map { it.name } }, pager.currentPage, onSelect = { i -> scope.launch { pager.animateScrollToPage(i) } })
                Column(Modifier.weight(1f).verticalScroll(rememberScrollState()).padding(vertical = DS.sp4)) {
                    GachaTicketPager(tickets, pager) { onOpenContents(it.brand, it.name) }
                    // UR がもう一度出て、まだ選んでいない分。選ぶ前に閉じても、ここから選べる。
                    if (picks.isNotEmpty()) {
                        Box(Modifier.padding(start = DS.sp8, end = DS.sp8, top = DS.sp4)) {
                            ImasCardList { ImasNavRow(title = L10n.Gacha.pickTitle.resolve(), value = "${picks.size}", onClick = { showsPick = true }) }
                        }
                    }
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        modifier = Modifier.fillMaxWidth().padding(start = DS.sp8, end = DS.sp8, top = DS.sp3)
                    ) {
                        ImasGachaLink(L10n.Gacha.ratesTitle.resolve(), Modifier.weight(1f)) { sheet = GachaSheet.RATES }
                        ImasGachaLinkDivider()
                        ImasGachaLink(L10n.Gacha.titlesCollected.resolve(), Modifier.weight(1f), count = if (titlesLoaded) titles.size else null, onClick = onOpenTitles)
                    }
                }
            }
        }
    }

    when (sheet) {
        GachaSheet.RATES -> GachaRatesSheet(viewModel.repo, ticket?.brand, ticket?.name.orEmpty()) { sheet = null }
        GachaSheet.POINTS -> GachaBottomSheet({ sheet = null }) { GachaPointsContent(viewModel.repo) }
        null -> Unit
    }
    if (showsPick) ImasFullScreenDialog(onDismissRequest = { showsPick = false }) { GachaPickScreen(onClose = { showsPick = false }) }

    show?.let { request ->
        Dialog(
            onDismissRequest = { viewModel.closeShow(null) },
            properties = DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false)
        ) {
            // 続けて引いたら、場面も絵も新しい回のものに作り直す。
            key(request) {
                GachaShow(
                    result = request.result,
                    brand = request.brand,
                    onClose = { viewModel.closeShow(it) },
                    // 詳細や称号の一覧から戻ると、この画面ごと作り直される。リザルトまで見ていたらリザルトから出す。
                    startAtResult = viewModel.resultSeen,
                    onResult = { viewModel.resultSeen = true },
                    onOpenTitles = onOpenTitles,
                    onOpenItem = onOpenItem
                )
            }
        }
    }

    ImasErrorAlert(message = error, onDismiss = { viewModel.clearError() }, title = L10n.Gacha.errorTitle.text())
}

/** 横に並ぶ券。真ん中に 1 枚、両脇に隣の券の端が見える。 */
@Composable
private fun GachaTicketPager(tickets: List<GachaTicket>, state: PagerState, onContents: (GachaTicket) -> Unit) {
    BoxWithConstraints(Modifier.fillMaxWidth()) {
        val side = maxOf(DS.sp8, (maxWidth - ImasGachaTicketWidth) / 2)
        HorizontalPager(
            state = state, contentPadding = PaddingValues(horizontal = side), pageSpacing = DS.sp4,
            verticalAlignment = Alignment.Top, key = { tickets.getOrNull(it)?.brand ?: "ALL" }
        ) { page ->
            val t = tickets[page]
            ImasGachaTicketCard(t, remember(t.art) { t.art.map(GachaArtStore::art) }) { onContents(t) }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun GachaBottomSheet(onClose: () -> Unit, content: @Composable () -> Unit) {
    ModalBottomSheet(
        onDismissRequest = onClose,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = DS.bg
    ) {
        Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(bottom = DS.Space.section)) {
            ImasSheetToolbar(ImasSheetToolbarKind.Read(onClose = onClose))
            Box(Modifier.padding(horizontal = DS.Space.screen)) { content() }
        }
    }
}

/** 値段と出る割合 (iOS `GachaRatesSheetView`)。[brand] のガチャの、1 つあたりの割合まで出す。 */
@Composable
fun GachaRatesSheet(repo: GachaRepository, brand: String?, name: String, onClose: () -> Unit) = GachaBottomSheet(onClose) {
    val context = LocalContext.current
    val cost = repo.cost
    var sheet by remember { mutableStateOf(gachaRatesSheet(null)) }
    LaunchedEffect(brand) {
        sheet = gachaRatesSheet(runCatching { AppModule.from(context).snapshotStoreProvider.query { it.gachaPoolCount(brand) } }.getOrNull())
    }
    Column {
        Text(L10n.Gacha.ratesTitle.resolve(), style = ImasTextRole.SECTION_TITLE.style, color = DS.ink)
        ImasSection(title = L10n.Gacha.ratesCost.resolve(), style = ImasSectionHeaderStyle.SMALL, footer = sheet.priceNote) {
            ImasCardList {
                ImasValueRow(key = "ALL", value = L10n.Gacha.ratesCostValue(one = cost.all.toInt(), ten = cost.all.toInt() * 10).resolve(), monospaced = true)
                cost.song?.toInt()?.let { song ->
                    ImasRowDivider()
                    ImasValueRow(key = L10n.Gacha.poolSongs.resolve(), value = L10n.Gacha.ratesCostValue(one = song, ten = song * 10).resolve(), monospaced = true)
                }
                ImasRowDivider()
                ImasValueRow(key = L10n.Gacha.poolBrand.resolve(), value = L10n.Gacha.ratesCostValue(one = cost.brand.toInt(), ten = cost.brand.toInt() * 10).resolve(), monospaced = true)
            }
        }
        ImasSection(title = L10n.Gacha.ratesRarity.resolve(), style = ImasSectionHeaderStyle.SMALL, footer = sheet.rarityNote) {
            ImasCardList {
                sheet.rarities.forEachIndexed { i, r ->
                    if (i > 0) ImasRowDivider()
                    ImasGachaRateRow(r.rarity, r.note, r.rate)
                }
            }
        }
        ImasSection(title = L10n.Gacha.ratesKinds(name = name).resolve(), style = ImasSectionHeaderStyle.SMALL) {
            ImasCardList {
                sheet.kinds.forEachIndexed { i, k ->
                    if (i > 0) ImasRowDivider()
                    ImasGachaKindRateRow(k.label, k.each, k.rate)
                }
            }
        }
        ImasSection(title = L10n.Gacha.ratesRepeat.resolve(), style = ImasSectionHeaderStyle.SMALL) {
            ImasCardList {
                sheet.repeats.forEachIndexed { i, text ->
                    if (i > 0) ImasRowDivider()
                    ImasGachaKindRateRow(text, null, "")
                }
            }
        }
    }
}

/** ポイントがつくこと (iOS `GachaPointsSheetView`)。 */
@Composable
private fun GachaPointsContent(repo: GachaRepository) {
    val sheet = repo.pointsSheet()
    Column {
        Text(L10n.Gacha.pointsTitle.resolve(), style = ImasTextRole.SECTION_TITLE.style, color = DS.ink)
        ImasSection(footer = sheet.footnote) {
            ImasCardList {
                sheet.rows.forEachIndexed { i, r ->
                    if (i > 0) ImasRowDivider()
                    ImasValueRow(key = r.label, value = "${r.points}pt", monospaced = true)
                }
            }
        }
    }
}
