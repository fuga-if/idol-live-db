package com.fugaif.imaslivedb.ui.games

import android.app.Application
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.ConfirmationNumber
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
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewModelScope
import androidx.lifecycle.viewmodel.compose.viewModel
import com.fugaif.imaslivedb.data.gacha.GachaDrawResult
import com.fugaif.imaslivedb.data.gacha.GachaRepository
import com.fugaif.imaslivedb.data.model.Brand
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.components.ImasBrandPicker
import com.fugaif.imaslivedb.ui.designsystem.ImasCandidateCount
import com.fugaif.imaslivedb.ui.designsystem.ImasCardList
import com.fugaif.imaslivedb.ui.designsystem.ImasErrorAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaDrawButtons
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaPointPanel
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaRateRow
import com.fugaif.imaslivedb.ui.designsystem.ImasNavRow
import com.fugaif.imaslivedb.ui.designsystem.ImasPage
import com.fugaif.imaslivedb.ui.designsystem.ImasRowDivider
import com.fugaif.imaslivedb.ui.designsystem.ImasSection
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeaderStyle
import com.fugaif.imaslivedb.ui.designsystem.ImasSetupHeader
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbar
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbarKind
import com.fugaif.imaslivedb.ui.designsystem.ImasSignInPrompt
import com.fugaif.imaslivedb.ui.designsystem.ImasValueRow
import com.fugaif.imaslivedb.ui.theme.DS
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import uniffi.imas_core.GachaDrawButton
import uniffi.imas_core.GachaPoolCount
import uniffi.imas_core.gachaBrandIds
import uniffi.imas_core.gachaRatesSheet
import java.time.LocalDate
import java.time.ZoneId
import java.time.format.DateTimeFormatter

// =============================================================================
// 称号ガチャ。iOS `GachaView` の移植。Pポイントで引き、曲・アイドル・ユニット・公演の称号が当たる。
// 値段・ボタン・候補の数はコア (domain::gacha)。引く・当たりはサーバー。
// =============================================================================

/** 演出 1 回分。結果の中身が前と同じでも別の回として扱うため、値の比較をしない (data class にしない)。 */
class GachaShowRequest(val result: GachaDrawResult)

class GachaViewModel(app: Application) : AndroidViewModel(app) {
    private val module = AppModule.from(app)
    val repo: GachaRepository = module.gachaRepository
    private val _brands = MutableStateFlow<List<Brand>>(emptyList())
    val brands: StateFlow<List<Brand>> = _brands.asStateFlow()
    private val _selection = MutableStateFlow<Set<String>>(emptySet())
    val selection: StateFlow<Set<String>> = _selection.asStateFlow()
    private val _pool = MutableStateFlow<GachaPoolCount?>(null)
    val pool: StateFlow<GachaPoolCount?> = _pool.asStateFlow()
    private val _show = MutableStateFlow<GachaShowRequest?>(null)
    val show: StateFlow<GachaShowRequest?> = _show.asStateFlow()
    private val _drawing = MutableStateFlow(false)
    val drawing: StateFlow<Boolean> = _drawing.asStateFlow()
    private val _error = MutableStateFlow<String?>(null)
    val error: StateFlow<String?> = _error.asStateFlow()

    /** 今の演出をリザルトまで見たか。 */
    var resultSeen = false

    val brand: String? get() = _selection.value.firstOrNull()

    init {
        viewModelScope.launch {
            val order = gachaBrandIds()
            _brands.value = runCatching { module.statsRepository.fetchBrands() }.getOrDefault(emptyList())
                .filter { it.id in order }.sortedBy { order.indexOf(it.id) }
        }
        countPool()
        refresh()
        if (com.fugaif.imaslivedb.BuildConfig.DEBUG) _show.value = GachaDemo.draw()?.let(::GachaShowRequest)
    }

    fun refresh() = viewModelScope.launch { repo.refresh() }

    fun select(ids: Set<String>) {
        _selection.value = ids
        countPool()
    }

    private fun countPool() = viewModelScope.launch {
        _pool.value = null
        val b = brand
        _pool.value = runCatching { module.snapshotStoreProvider.query { it.gachaPoolCount(b) } }.getOrNull()
    }

    fun draw(button: GachaDrawButton) {
        if (_drawing.value) return
        viewModelScope.launch {
            _drawing.value = true
            try {
                val demo = if (com.fugaif.imaslivedb.BuildConfig.DEBUG) GachaDemo.draw() else null
                val result = demo ?: repo.draw(button.count.toInt(), brand)
                resultSeen = false
                _show.value = GachaShowRequest(result)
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
        if (next != null) draw(next) else _show.value = null
    }

    fun clearError() { _error.value = null }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun GachaScreen(
    onBack: () -> Unit,
    onOpenTitles: () -> Unit,
    onOpenItem: (kind: String, id: String) -> Unit,
    viewModel: GachaViewModel = viewModel()
) {
    val context = LocalContext.current
    val auth = remember(context) { AppModule.from(context).authService }
    val authState by auth.state.collectAsState()
    val points by viewModel.repo.points.collectAsStateWithLifecycle()
    val titles by viewModel.repo.titles.collectAsStateWithLifecycle()
    val titlesLoaded by viewModel.repo.titlesLoaded.collectAsStateWithLifecycle()
    val brands by viewModel.brands.collectAsStateWithLifecycle()
    val selection by viewModel.selection.collectAsStateWithLifecycle()
    val pool by viewModel.pool.collectAsStateWithLifecycle()
    val show by viewModel.show.collectAsStateWithLifecycle()
    val drawing by viewModel.drawing.collectAsStateWithLifecycle()
    val error by viewModel.error.collectAsStateWithLifecycle()
    var sheet by remember { mutableStateOf<String?>(null) }

    LaunchedEffect(authState.isSignedIn) {
        if (authState.isSignedIn) viewModel.refresh() else viewModel.repo.signedOut()
    }

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(L10n.Gacha.title.resolve(), fontWeight = FontWeight.Bold) },
                navigationIcon = { IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, L10n.Common.actionBack.text()) } }
            )
        },
        bottomBar = {
            ImasGachaDrawButtons(
                buttons = remember(points, selection) { viewModel.repo.drawButtons(selection.isNotEmpty()) },
                disabled = !authState.isSignedIn || drawing || points == null,
                modifier = Modifier.fillMaxWidth().navigationBarsPadding()
                    .padding(horizontal = DS.Space.screen, vertical = DS.Space.gapLoose),
                onDraw = { viewModel.draw(it) }
            )
        }
    ) { padding ->
        ImasPage(modifier = Modifier.padding(padding)) {
            ImasSetupHeader(icon = Icons.Filled.ConfirmationNumber, title = L10n.Gacha.title.resolve())
            if (authState.isSignedIn) {
                ImasGachaPointPanel(
                    dateLabel = LocalDate.now(ZoneId.of("Asia/Tokyo")).format(DateTimeFormatter.ofPattern("yyyy.MM.dd")),
                    balance = points?.balance, today = points?.today, dailyCap = points?.dailyCap ?: 100,
                    titleCount = if (titlesLoaded) titles.size else null
                )
            } else {
                ImasSignInPrompt(message = L10n.Gacha.signIn.resolve())
            }
            ImasSection(title = L10n.Gacha.poolBrand.resolve(), style = ImasSectionHeaderStyle.SMALL) {
                ImasBrandPicker(
                    brands = brands, selection = selection, onSelectionChange = { viewModel.select(it) },
                    allLabel = L10n.Gacha.poolAll.resolve(), allowsMultiple = false
                )
            }
            ImasCandidateCount(
                count = pool?.total?.toInt(), unit = L10n.Gacha.poolUnit.resolve(), label = L10n.Gacha.poolCount.resolve(),
                isLoading = pool == null, loadingText = L10n.Gacha.poolCounting.resolve()
            )
            ImasCardList {
                ImasNavRow(title = L10n.Gacha.titlesCollected.resolve(), value = if (titlesLoaded) "${titles.size}" else null, onClick = onOpenTitles)
                ImasRowDivider()
                ImasNavRow(title = L10n.Gacha.ratesTitle.resolve(), onClick = { sheet = "rates" })
                ImasRowDivider()
                ImasNavRow(title = L10n.Gacha.pointsTitle.resolve(), onClick = { sheet = "points" })
            }
        }
    }

    if (sheet != null) {
        ModalBottomSheet(
            onDismissRequest = { sheet = null },
            sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
            containerColor = DS.bg
        ) {
            Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(bottom = DS.Space.section)) {
                ImasSheetToolbar(ImasSheetToolbarKind.Read(onClose = { sheet = null }))
                Box(Modifier.padding(horizontal = DS.Space.screen)) {
                    if (sheet == "rates") GachaRatesContent(viewModel.repo) else GachaPointsContent(viewModel.repo)
                }
            }
        }
    }

    show?.let { request ->
        Dialog(
            onDismissRequest = { viewModel.closeShow(null) },
            properties = DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false)
        ) {
            // 続けて引いたら、場面も絵も新しい回のものに作り直す。
            key(request) {
                GachaShow(
                    result = request.result,
                    brandSelected = selection.isNotEmpty(),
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

    ImasErrorAlert(message = error, onDismiss = { viewModel.clearError() }, title = L10n.Gacha.errorDrawTitle.text())
}

/** 値段と出る割合 (iOS `GachaRatesSheetView`)。 */
@Composable
private fun GachaRatesContent(repo: GachaRepository) {
    val cost = repo.cost
    val sheet = remember { gachaRatesSheet() }
    Column {
        Text(L10n.Gacha.ratesTitle.resolve(), style = com.fugaif.imaslivedb.ui.theme.ImasTextRole.SECTION_TITLE.style, color = DS.ink)
        ImasSection(title = L10n.Gacha.ratesCost.resolve(), style = ImasSectionHeaderStyle.SMALL) {
            ImasCardList {
                ImasValueRow(key = L10n.Gacha.poolAll.resolve(), value = L10n.Gacha.ratesCostValue(one = cost.all.toInt(), ten = cost.all.toInt() * 10).resolve(), monospaced = true)
                ImasRowDivider()
                ImasValueRow(key = L10n.Gacha.ratesByBrand.resolve(), value = L10n.Gacha.ratesCostValue(one = cost.brand.toInt(), ten = cost.brand.toInt() * 10).resolve(), monospaced = true)
            }
        }
        ImasSection(title = L10n.Gacha.ratesRarity.resolve(), style = ImasSectionHeaderStyle.SMALL) {
            ImasCardList {
                sheet.rarities.forEachIndexed { i, r ->
                    if (i > 0) ImasRowDivider()
                    ImasGachaRateRow(r.rarity, r.note, r.rate)
                }
            }
        }
        ImasSection(title = L10n.Gacha.ratesKinds.resolve(), style = ImasSectionHeaderStyle.SMALL, footer = sheet.footnote) {
            ImasCardList {
                sheet.kinds.forEachIndexed { i, k ->
                    if (i > 0) ImasRowDivider()
                    ImasValueRow(key = k.label, value = k.rate, monospaced = true)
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
        Text(L10n.Gacha.pointsTitle.resolve(), style = com.fugaif.imaslivedb.ui.theme.ImasTextRole.SECTION_TITLE.style, color = DS.ink)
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
