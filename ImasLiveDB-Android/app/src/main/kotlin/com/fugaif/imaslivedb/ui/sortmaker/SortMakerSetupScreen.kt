package com.fugaif.imaslivedb.ui.sortmaker

import android.content.Context
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.Layers
import androidx.compose.material.icons.filled.SwapHoriz
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import com.fugaif.imaslivedb.data.games.SortMakerDepth
import com.fugaif.imaslivedb.data.games.SortMakerPurpose
import com.fugaif.imaslivedb.data.games.SortMakerSession
import com.fugaif.imaslivedb.data.games.SortMakerSubject
import com.fugaif.imaslivedb.data.games.TierListBoard
import com.fugaif.imaslivedb.data.model.Brand
import com.fugaif.imaslivedb.data.model.Idol
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.designsystem.ImasButton
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonRole
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonSize
import com.fugaif.imaslivedb.ui.designsystem.ImasCard
import com.fugaif.imaslivedb.ui.designsystem.ImasCardList
import com.fugaif.imaslivedb.ui.designsystem.ImasCardListStyle
import com.fugaif.imaslivedb.ui.designsystem.ImasConfirmDestructive
import com.fugaif.imaslivedb.ui.designsystem.ImasNavRow
import com.fugaif.imaslivedb.ui.designsystem.ImasNote
import com.fugaif.imaslivedb.ui.designsystem.ImasPage
import com.fugaif.imaslivedb.ui.designsystem.ImasProgressBar
import com.fugaif.imaslivedb.ui.designsystem.ImasRow
import com.fugaif.imaslivedb.ui.designsystem.ImasRowDivider
import com.fugaif.imaslivedb.ui.designsystem.ImasRowTrailing
import com.fugaif.imaslivedb.ui.designsystem.ImasSection
import com.fugaif.imaslivedb.ui.designsystem.ImasSegmented
import com.fugaif.imaslivedb.ui.designsystem.ImasSetupHeader
import com.fugaif.imaslivedb.ui.designsystem.ImasStatGrid
import com.fugaif.imaslivedb.ui.designsystem.ImasStatTile
import com.fugaif.imaslivedb.ui.designsystem.ImasToggleRow
import com.fugaif.imaslivedb.ui.components.ImasBrandPicker
import com.fugaif.imaslivedb.ui.songs.IdolMultiPickerPage
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasText
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import uniffi.imas_core.quizBrandIdsDecode
import uniffi.imas_core.quizBrandIdsEncode
import uniffi.imas_core.sortMakerEstimateTotal

// =============================================================================
// ソートメーカーの設定画面。iOS SortMakerSetupView.swift の移植。
// 対象 (ブランド・曲の種類・歌唱アイドル) と決め方 (ベスト10 / 全順位) を選んで始める。
// 途中のセッションがあれば「つづきから」を先頭に出す。
// =============================================================================

data class SortMakerSetupUiState(
    val brands: List<Brand> = emptyList(),
    val scope: SortMakerScope = SortMakerScope(),
    val depth: SortMakerDepth = SortMakerDepth.TOP10,
    val pickedIdols: List<Idol> = emptyList(),
    val allIdolsForPicker: List<Idol> = emptyList(),
    val candidates: List<SortMakerItem> = emptyList(),
    val isLoading: Boolean = true
) {
    val estimate: Int get() = sortMakerEstimateTotal(candidates.size.toUInt(), depth.rawValue.toUInt()).toInt()

    /** 始められるか (2 件以上)。ティアー表は全曲でも作れる (未分類は絞り込みと遅延表示)。 */
    fun canStart(purpose: SortMakerPurpose): Boolean =
        !isLoading && candidates.size >= 2
}

/** ティアー表に並べられる上限。 */

class SortMakerSetupViewModel : ViewModel() {

    private lateinit var subject: SortMakerSubject
    private var purpose: SortMakerPurpose = SortMakerPurpose.SORT
    private var appModule: AppModule? = null
    private var appContext: Context? = null

    private val _uiState = MutableStateFlow(SortMakerSetupUiState())
    val uiState: StateFlow<SortMakerSetupUiState> = _uiState.asStateFlow()

    /** 条件が変わっている間に読み込みが終わっても、古い件数で上書きしない。 */
    private var loadRequest = 0

    fun load(context: Context, subject: SortMakerSubject, purpose: SortMakerPurpose = SortMakerPurpose.SORT) {
        this.subject = subject
        this.purpose = purpose
        val module = AppModule.from(context)
        appModule = module
        appContext = context.applicationContext
        val prefs = prefs()
        val savedBrandIds = quizBrandIdsDecode(prefs?.getString(keyBrandIds(subject), "") ?: "").toSet()
        val savedDepth = SortMakerDepth.fromRawValue(prefs?.getInt(keyDepth(subject), SortMakerDepth.TOP10.rawValue) ?: SortMakerDepth.TOP10.rawValue)
        _uiState.value = SortMakerSetupUiState(
            scope = SortMakerScope(brandIds = savedBrandIds),
            depth = savedDepth
        )
        viewModelScope.launch {
            val brands = module.statsRepository.fetchBrands()
            val allIdols = if (subject == SortMakerSubject.SONG) module.idolRepository.fetchIdolsForList(null) else emptyList()
            _uiState.value = _uiState.value.copy(brands = brands, allIdolsForPicker = allIdols)
            reload()
        }
    }

    fun updateScope(newScope: SortMakerScope) {
        val old = _uiState.value.scope
        _uiState.value = _uiState.value.copy(scope = newScope)
        if (old.brandIds != newScope.brandIds) {
            prefs()?.edit()?.putString(keyBrandIds(subject), quizBrandIdsEncode(newScope.brandIds.toList()))?.apply()
        }
        viewModelScope.launch { reload() }
    }

    fun setPickedIdols(idols: List<Idol>) {
        _uiState.value = _uiState.value.copy(pickedIdols = idols)
    }

    fun setDepth(depth: SortMakerDepth) {
        _uiState.value = _uiState.value.copy(depth = depth)
        prefs()?.edit()?.putInt(keyDepth(subject), depth.rawValue)?.apply()
    }

    /** 前回の続きを消して最初から始める。 */
    fun start(): SortMakerSession {
        val state = _uiState.value
        val session = SortMakerSession(
            subject = subject,
            itemIds = state.candidates.map { it.id },
            seed = kotlin.random.Random.nextLong().toULong(),
            topK = state.depth.rawValue,
            scopeLabel = scopeLabel(state),
            answers = ""
        )
        appModule?.sortMakerStore?.save(session)
        return session
    }

    /** ティアー表を新しく作って開く。 */
    fun startTier(): TierListBoard {
        val state = _uiState.value
        val board = TierListBoard(
            subject = subject,
            itemIds = state.candidates.map { it.id },
            placements = emptyMap(),
            scopeLabel = scopeLabel(state)
        )
        appModule?.tierListStore?.save(board)
        return board
    }

    fun scopeLabel(state: SortMakerSetupUiState = _uiState.value): String {
        val separator = L10n.Sortmaker.scopeSeparator.text()
        val parts = mutableListOf<String>()
        val names = state.brands.filter { state.scope.brandIds.contains(it.id) }.map { it.shortName }
        parts.add(if (names.isEmpty()) L10n.Sortmaker.scopeAllBrands.text() else names.joinToString(separator))
        if (subject == SortMakerSubject.SONG) {
            if (state.scope.songType != SortMakerSongType.ANY) parts.add(state.scope.songType.label)
            if (state.pickedIdols.isNotEmpty()) {
                parts.add(
                    if (state.pickedIdols.size <= 2) state.pickedIdols.joinToString(separator) { it.name }
                    else L10n.Sortmaker.scopeAndMore(name = state.pickedIdols.first().name).text()
                )
            }
        }
        val base = parts.joinToString(separator) + " ${state.candidates.size}${subject.counter}"
        if (purpose != SortMakerPurpose.SORT) return base
        return when (state.depth) {
            SortMakerDepth.TOP10 -> L10n.Sortmaker.scopeTop10(scope = base).text()
            SortMakerDepth.ALL -> L10n.Sortmaker.scopeAll(scope = base).text()
        }
    }

    private suspend fun reload() {
        val module = appModule ?: return
        val requestId = ++loadRequest
        _uiState.value = _uiState.value.copy(isLoading = true)
        val requestedScope = _uiState.value.scope
        val loaded = SortMakerCandidates.load(subject, requestedScope, module.songRepository, module.idolRepository)
        // 読んでいる間に条件が変わっていたら捨てる (古い件数で上書きしない)。
        if (requestId != loadRequest) return
        _uiState.value = _uiState.value.copy(candidates = loaded, isLoading = false)
    }

    private fun prefs(): android.content.SharedPreferences? =
        appContext?.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    companion object {
        private const val PREFS_NAME = "sort_maker_setup_prefs"
        private fun keyBrandIds(subject: SortMakerSubject) = "sortMaker.${subject.key}.brandIds"
        private fun keyDepth(subject: SortMakerSubject) = "sortMaker.${subject.key}.depth"
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SortMakerSetupScreen(
    subject: SortMakerSubject,
    purpose: SortMakerPurpose = SortMakerPurpose.SORT,
    onBack: () -> Unit,
    onPlay: (SortMakerSession) -> Unit,
    onOpenTier: (TierListBoard) -> Unit = {},
    viewModel: SortMakerSetupViewModel = viewModel(key = "sort_maker_setup_${purpose}_${subject.key}")
) {
    val context = LocalContext.current
    val state by viewModel.uiState.collectAsStateWithLifecycle()
    // 「つづきから」の有無は SortMakerStore/TierListStore を直接購読する (ViewModel の uiState は
    // load() 時点のスナップショットで、Play/編集画面から戻ってきても古いままになるため)。
    val sortMakerSessions by AppModule.from(context).sortMakerStore.sessions.collectAsStateWithLifecycle()
    val tierBoards by AppModule.from(context).tierListStore.boards.collectAsStateWithLifecycle()
    val savedSession = sortMakerSessions[subject]
    val boardsForSubject = remember(tierBoards, subject) { tierBoards.filter { it.subject == subject } }
    var confirmRestart by rememberSaveable { mutableStateOf(false) }
    var deletingBoard by remember { mutableStateOf<TierListBoard?>(null) }
    var showIdolPicker by rememberSaveable { mutableStateOf(false) }

    androidx.compose.runtime.LaunchedEffect(subject, purpose) {
        viewModel.load(context, subject, purpose)
    }

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(if (purpose == SortMakerPurpose.SORT) subject.title else subject.tierTitle, fontWeight = FontWeight.Bold) },
                navigationIcon = { IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, L10n.Common.actionBack.text()) } }
            )
        },
        bottomBar = {
            StartBar(canStart = state.canStart(purpose), purpose = purpose) {
                if (purpose == SortMakerPurpose.SORT && savedSession != null && (savedSession.isFinished || savedSession.answers.isNotEmpty())) {
                    confirmRestart = true
                } else if (purpose == SortMakerPurpose.TIER) {
                    onOpenTier(viewModel.startTier())
                } else {
                    onPlay(viewModel.start())
                }
            }
        }
    ) { padding ->
        ImasPage(modifier = Modifier.padding(padding)) {
            Header(subject, purpose)
            if (purpose == SortMakerPurpose.SORT) {
                savedSession?.let { saved -> SavedCard(saved) { onPlay(saved) } }
            } else if (boardsForSubject.isNotEmpty()) {
                SavedBoardsSection(boards = boardsForSubject, onOpen = { onOpenTier(it) }, onRequestDelete = { deletingBoard = it })
            }
            BrandSection(state) { viewModel.updateScope(state.scope.copy(brandIds = it)) }
            if (subject == SortMakerSubject.SONG) {
                SongSection(
                    state = state,
                    onSongTypeChange = { viewModel.updateScope(state.scope.copy(songType = it)) },
                    onRemixesChange = { viewModel.updateScope(state.scope.copy(includeRemixes = it)) },
                    onOpenIdolPicker = { showIdolPicker = true },
                    onClearIdols = {
                        viewModel.updateScope(state.scope.copy(idolIds = emptySet()))
                        viewModel.setPickedIdols(emptyList())
                    }
                )
            }
            if (purpose == SortMakerPurpose.SORT) {
                DepthSection(state.depth) { viewModel.setDepth(it) }
            }
            Summary(state, subject, purpose)
        }
    }

    ImasConfirmDestructive(
        title = if (savedSession?.isFinished == true) L10n.Sortmaker.setupRestartFinished.resolve() else L10n.Sortmaker.setupRestartUnfinished.resolve(),
        isPresented = confirmRestart,
        onDismiss = { confirmRestart = false },
        onConfirm = { onPlay(viewModel.start()) },
        actionTitle = L10n.Sortmaker.setupRestart.resolve()
    )

    deletingBoard?.let { board ->
        ImasConfirmDestructive(
            title = L10n.Sortmaker.boardsDeleteConfirm(title = board.displayTitle).resolve(),
            isPresented = true,
            onDismiss = { deletingBoard = null },
            onConfirm = { AppModule.from(context).tierListStore.delete(board.id) }
        )
    }

    if (showIdolPicker) {
        val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
        val scope = rememberCoroutineScopeCompat()
        ModalBottomSheet(onDismissRequest = { showIdolPicker = false }, sheetState = sheetState, containerColor = DS.bg) {
            IdolMultiPickerPage(
                idols = state.allIdolsForPicker,
                brands = state.brands,
                selected = state.scope.idolIds,
                onBack = { showIdolPicker = false },
                onToggle = { id ->
                    val updated = if (state.scope.idolIds.contains(id)) state.scope.idolIds - id else state.scope.idolIds + id
                    viewModel.updateScope(state.scope.copy(idolIds = updated))
                    viewModel.setPickedIdols(state.allIdolsForPicker.filter { updated.contains(it.id) })
                },
                onClear = {
                    viewModel.updateScope(state.scope.copy(idolIds = emptySet()))
                    viewModel.setPickedIdols(emptyList())
                }
            )
        }
    }
}

@Composable
private fun rememberCoroutineScopeCompat() = androidx.compose.runtime.rememberCoroutineScope()

// MARK: - ヘッダ

@Composable
private fun Header(subject: SortMakerSubject, purpose: SortMakerPurpose) {
    ImasSetupHeader(
        icon = if (purpose == SortMakerPurpose.SORT) Icons.Filled.SwapHoriz else Icons.Filled.Layers,
        title = if (purpose == SortMakerPurpose.SORT) L10n.Sortmaker.setupSortTitle.resolve() else L10n.Sortmaker.setupTierTitle.resolve(),
        message = if (purpose == SortMakerPurpose.SORT)
            (if (subject == SortMakerSubject.SONG) L10n.Sortmaker.setupSortSongsLead else L10n.Sortmaker.setupSortIdolsLead).resolve()
        else
            L10n.Sortmaker.setupTierLead.resolve()
    )
}

// MARK: - つづきから / 前回の結果

@Composable
private fun SavedCard(s: SortMakerSession, onOpen: () -> Unit) {
    val stateResult = remember(s) { s.replay() }
    ImasCard {
        Row(horizontalArrangement = Arrangement.spacedBy(DS.sp4), verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(DS.sp1)) {
                ImasText(if (s.isFinished) L10n.Sortmaker.setupLastResult.resolve() else L10n.Sortmaker.setupResumeLabel.resolve(), ImasTextRole.META)
                if (s.isFinished) {
                    ImasText(s.topNames.firstOrNull()?.let { L10n.Sortmaker.setupTopName(name = it).resolve() } ?: s.scopeLabel, ImasTextRole.ROW_TITLE, maxLines = 1)
                } else {
                    ImasText(L10n.Sortmaker.setupProgress(percent = stateResult.progressPercent.toInt(), count = stateResult.answered.toInt()).resolve(), ImasTextRole.ROW_TITLE)
                }
                ImasText(s.scopeLabel, ImasTextRole.META, maxLines = 1)
                if (!s.isFinished) {
                    ImasProgressBar(fraction = stateResult.progressPercent.toDouble() / 100, modifier = Modifier.padding(top = DS.Space.gapTight))
                }
            }
            ImasButton(title = if (s.isFinished) L10n.Sortmaker.setupOpenResult.resolve() else L10n.Sortmaker.setupResume.resolve(), onClick = onOpen, role = ImasButtonRole.PRIMARY, size = ImasButtonSize.MEDIUM)
        }
    }
}

/** 端末に保存してあるティアー表 (新しく触ったものから)。タップで開き、長押しで削除。 */
@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun SavedBoardsSection(boards: List<TierListBoard>, onOpen: (TierListBoard) -> Unit, onRequestDelete: (TierListBoard) -> Unit) {
    val fmt = remember { java.text.SimpleDateFormat("yyyy/MM/dd HH:mm", java.util.Locale.getDefault()) }
    ImasSection(title = L10n.Sortmaker.boardsTitle.resolve(), count = "${boards.size}", footer = L10n.Sortmaker.boardsDeleteNote.resolve()) {
        ImasCardList(style = ImasCardListStyle.PANEL) {
            boards.forEachIndexed { i, b ->
                if (i > 0) ImasRowDivider(inset = DS.sp4)
                ImasRow(
                    title = b.displayTitle,
                    subtitle = L10n.Sortmaker.boardsSummary(placed = b.placedCount, total = b.itemIds.size, date = fmt.format(java.util.Date(b.savedAt))).resolve(),
                    trailing = ImasRowTrailing.Chevron,
                    modifier = Modifier.combinedClickable(onClick = { onOpen(b) }, onLongClick = { onRequestDelete(b) })
                )
            }
        }
    }
}

// MARK: - ブランド

@Composable
private fun BrandSection(state: SortMakerSetupUiState, onChange: (Set<String>) -> Unit) {
    Section(title = L10n.Sortmaker.setupBrands.resolve(), note = L10n.Sortmaker.setupBrandsNote.resolve()) {
        ImasBrandPicker(
            brands = state.brands,
            selection = state.scope.brandIds,
            onSelectionChange = onChange
        )
    }
}

// MARK: - 曲の絞り込み

@Composable
private fun SongSection(
    state: SortMakerSetupUiState,
    onSongTypeChange: (SortMakerSongType) -> Unit,
    onRemixesChange: (Boolean) -> Unit,
    onOpenIdolPicker: () -> Unit,
    onClearIdols: () -> Unit
) {
    Section(title = L10n.Sortmaker.setupType.resolve(), note = null) {
        Column(verticalArrangement = Arrangement.spacedBy(DS.sp5)) {
            val options = SortMakerSongType.entries.toList()
            ImasSegmented(
                labels = options.map { it.label },
                selection = options.indexOf(state.scope.songType),
                onSelect = { onSongTypeChange(options[it]) }
            )

            ImasNavRow(
                title = L10n.Sortmaker.setupBySinger.resolve(),
                subtitle = if (state.scope.idolIds.isEmpty()) L10n.Sortmaker.setupSingerNone.resolve() else state.pickedIdols.joinToString("、") { it.name },
                onClick = onOpenIdolPicker
            )
            if (state.scope.idolIds.isNotEmpty()) {
                ImasButton(title = L10n.Sortmaker.setupSingerClear.resolve(), onClick = onClearIdols, role = ImasButtonRole.PLAIN, size = ImasButtonSize.SMALL)
            }

            ImasToggleRow(title = L10n.Sortmaker.setupRemixes.resolve(), isOn = state.scope.includeRemixes, onCheckedChange = onRemixesChange)
        }
    }
}

// MARK: - 決める順位

@Composable
private fun DepthSection(depth: SortMakerDepth, onChange: (SortMakerDepth) -> Unit) {
    Section(
        title = L10n.Sortmaker.setupDepth.resolve(),
        note = if (depth == SortMakerDepth.TOP10) L10n.Sortmaker.setupDepthTopNote.resolve() else L10n.Sortmaker.setupDepthAllNote.resolve()
    ) {
        val options = SortMakerDepth.entries.toList()
        ImasSegmented(
            labels = options.map { it.label },
            selection = options.indexOf(depth),
            onSelect = { onChange(options[it]) }
        )
    }
}

// MARK: - 件数と見積り

@Composable
private fun Summary(state: SortMakerSetupUiState, subject: SortMakerSubject, purpose: SortMakerPurpose) {
    Column(verticalArrangement = Arrangement.spacedBy(DS.Space.note)) {
        ImasStatGrid(columns = if (purpose == SortMakerPurpose.SORT) 2 else 1) {
            ImasStatTile(icon = null, value = if (state.isLoading) "…" else "${state.candidates.size}", label = L10n.Sortmaker.setupTarget.resolve(), unit = subject.counter)
            if (purpose == SortMakerPurpose.SORT) {
                ImasStatTile(icon = null, value = if (state.isLoading) "…" else L10n.Sortmaker.setupAbout(number = state.estimate).resolve(), label = L10n.Sortmaker.setupBattles.resolve(), unit = L10n.Sortmaker.unitBattles.resolve())
            }
        }
        val hint = hintFor(state, subject, purpose)
        if (!state.isLoading && hint != null) {
            ImasNote(hint)
        }
    }
}

/** 対戦が長すぎる / 少なすぎるときのひとこと。 */
private fun hintFor(state: SortMakerSetupUiState, subject: SortMakerSubject, purpose: SortMakerPurpose): String? {
    if (state.candidates.size < 2) return L10n.Sortmaker.setupTooFew(unit = subject.counter).text()
    if (purpose == SortMakerPurpose.TIER) {
        if (state.candidates.size <= 200) return null
        return (if (subject == SortMakerSubject.SONG) L10n.Sortmaker.setupManySongs else L10n.Sortmaker.setupManyIdols).text()
    }
    if (state.estimate > 600) {
        return if (state.depth == SortMakerDepth.ALL) {
            L10n.Sortmaker.setupVeryLong.text()
        } else {
            L10n.Sortmaker.setupLong.text()
        }
    }
    return null
}

// MARK: - 開始

@Composable
private fun StartBar(canStart: Boolean, purpose: SortMakerPurpose, onStart: () -> Unit) {
    ImasButton(
        title = if (purpose == SortMakerPurpose.SORT) L10n.Sortmaker.setupStart.resolve() else L10n.Sortmaker.setupStartTier.resolve(),
        onClick = onStart,
        role = ImasButtonRole.PRIMARY,
        size = ImasButtonSize.LARGE,
        enabled = canStart,
        modifier = Modifier
            .padding(horizontal = DS.sp5, vertical = DS.sp3)
            .background(DS.bg)
    )
}

// MARK: - 部品

@Composable
private fun Section(title: String, note: String?, content: @Composable () -> Unit) {
    ImasCard {
        Column(verticalArrangement = Arrangement.spacedBy(DS.sp4)) {
            Column(verticalArrangement = Arrangement.spacedBy(DS.sp1)) {
                ImasText(title, ImasTextRole.VALUE)
                if (note != null) ImasNote(note)
            }
            content()
        }
    }
}
