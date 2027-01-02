package com.fugaif.imaslivedb.ui.polls

import uniffi.imas_core.pollManualMax
import uniffi.imas_core.PollLive
import com.fugaif.imaslivedb.ui.theme.AppPreferences
import androidx.compose.material.icons.filled.MusicNote
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyStateKind
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyState
import com.fugaif.imaslivedb.ui.designsystem.ImasEventPickTrailing
import com.fugaif.imaslivedb.ui.designsystem.ImasEventPickCard
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.AddCircle
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.filled.Info
import androidx.compose.material.icons.filled.PersonPin
import androidx.compose.material.icons.filled.VisibilityOff
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.lifecycle.viewmodel.compose.viewModel
import com.fugaif.imaslivedb.data.community.CommunityApi
import com.fugaif.imaslivedb.data.model.Song
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.components.ImasBrandPicker
import com.fugaif.imaslivedb.ui.designsystem.ImasActionRow
import com.fugaif.imaslivedb.ui.designsystem.ImasCardList
import com.fugaif.imaslivedb.ui.designsystem.ImasChipFlow
import com.fugaif.imaslivedb.ui.designsystem.ImasChoice
import com.fugaif.imaslivedb.ui.designsystem.ImasChoiceCards
import com.fugaif.imaslivedb.ui.designsystem.ImasChoiceCardsStyle
import com.fugaif.imaslivedb.ui.designsystem.ImasFormCard
import com.fugaif.imaslivedb.ui.designsystem.ImasFormLink
import com.fugaif.imaslivedb.ui.designsystem.ImasFormPage
import com.fugaif.imaslivedb.ui.designsystem.ImasFormTextArea
import com.fugaif.imaslivedb.ui.designsystem.ImasFormTextField
import com.fugaif.imaslivedb.ui.designsystem.ImasFormToggle
import com.fugaif.imaslivedb.ui.designsystem.ImasNote
import com.fugaif.imaslivedb.ui.designsystem.ImasNotice
import com.fugaif.imaslivedb.ui.designsystem.ImasNoticeKind
import com.fugaif.imaslivedb.ui.designsystem.ImasPinnedPreview
import com.fugaif.imaslivedb.ui.designsystem.ImasRemovableChip
import com.fugaif.imaslivedb.ui.designsystem.ImasRowPosition
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeader
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeaderStyle
import com.fugaif.imaslivedb.ui.designsystem.ImasSegmented
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbar
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbarKind
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import kotlinx.coroutines.launch
import uniffi.imas_core.InputField
import uniffi.imas_core.PollCardTarget
import uniffi.imas_core.PollSubjectKind
import uniffi.imas_core.inputClamp
import uniffi.imas_core.inputIsAcceptable
import uniffi.imas_core.inputLength
import uniffi.imas_core.inputLimitMax
import uniffi.imas_core.pollCategory
import uniffi.imas_core.pollCategoryOptions
import uniffi.imas_core.pollEndsAtMs
import uniffi.imas_core.pollPairKey
import uniffi.imas_core.pollTargetMeta
import uniffi.imas_core.pollTargetsInOrder
import uniffi.imas_core.voteLimitPerTarget

private val DAY_OPTIONS = listOf(7, 14, 30)
private val SCOPES = listOf(
    CommunityApi.PollCandidateScope.ALL,
    CommunityApi.PollCandidateScope.BRAND,
    CommunityApi.PollCandidateScope.MANUAL
)

/** 候補指定スコープの上限 (サーバの scope_entity_ids と同じ値)。超える分はピッカー側で切る。 */
private const val MAX_MANUAL_CANDIDATES = 500

/** 主役にできる種類 (並びは iOS の主役の種類の選択と同じ)。 */
private val SUBJECT_KINDS = listOf(
    PollSubjectKind.IDOL, PollSubjectKind.UNIT, PollSubjectKind.SONG, PollSubjectKind.EVENT, PollSubjectKind.SHOW
)

/**
 * お題作成シート (申込書)。iOS PollCreateSheet の移植。上に一覧での見え方の見本を固定し、種類を大きな札で先に選ぶ。
 *
 * 欄: 種類 (曲/アイドル/ユニット/ペア/ライブ/公演/披露) → 題・説明 → 主役 (任意) → 候補の範囲 → 期間 → 締切まで順位を伏せる。
 * 主役が公演で種類が披露のときは、その公演のセトリ全曲を指定候補にする。
 * 披露の「候補指定」は「公演を指定」。ライブまるごとか公演ごとに選び、要らない曲はセトリから外す。
 * 候補指定スコープのピッカーは、お題詳細の「候補を追加」と同じものを使い回す。
 *
 * @param initialSubject 主役を入れた状態で開く (アイドル・ユニット・曲・ライブ・公演の詳細の「このお題」から)。
 * @param initialTarget 種類の既定 (公演の披露で作るなど)。null なら未選択で開く
 *   (曲とアイドルの取り違えが多かったため、自分で選ぶまで投稿できず、カテゴリと投票候補の欄も出さない。iOS と同じ)。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun PollCreateSheet(
    onDismiss: () -> Unit,
    onCreated: (CommunityApi.PollSummary) -> Unit,
    initialSubject: CommunityApi.PollSubject? = null,
    initialTarget: PollCardTarget? = null,
    viewModel: PollCreateViewModel = viewModel()
) {
    val state by viewModel.uiState.collectAsState()
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    val scope0 = rememberCoroutineScope()
    val module = AppModule.from(LocalContext.current)

    var title by remember { mutableStateOf("") }
    var description by remember { mutableStateOf("") }
    var target by remember { mutableStateOf(initialTarget) }
    /** カテゴリの値 (必須)。選べる組は種類で変わる (コアの `pollCategoryOptions`)。 */
    var category by remember { mutableStateOf<String?>(null) }
    var dayIndex by remember { mutableIntStateOf(1) }   // 既定は 14 日間 (iOS と同じ)
    var scopeIndex by remember { mutableIntStateOf(0) }
    var hideInterim by remember { mutableStateOf(true) }
    var selectedBrandIds by remember { mutableStateOf(emptySet<String>()) }
    var showCandidatePicker by remember { mutableStateOf(false) }
    var showSubjectKinds by remember { mutableStateOf(false) }
    var subjectPicker by remember { mutableStateOf<PollSubjectKind?>(null) }
    var performanceSong by remember { mutableStateOf<Song?>(null) }

    val targetNoun = target?.let { pollTargetMeta(it).label }.orEmpty()
    val scope = SCOPES[scopeIndex]
    val isPerformance = target == PollCardTarget.PERFORMANCE
    val manualIds = state.manualIds(target)
    // 披露の候補は公演で決める: 公演を選ぶシートと、ライブから曲を外すシート。
    var showShowsPicker by remember { mutableStateOf(false) }
    var editingLive by remember { mutableStateOf<PollLive?>(null) }
    LaunchedEffect(isPerformance) { if (isPerformance) viewModel.loadLives() }

    // iOS canSubmit と同じ条件。ブランド限定は 1 つ以上、候補指定は 2 件以上ないとサーバが弾く。
    // 開くたびに今日の作成枠を読み直す (ViewModel は画面に残るので、前に開いたときの数が残っている)。
    LaunchedEffect(Unit) {
        viewModel.loadQuota()
        if (initialSubject != null) viewModel.setSubject(initialSubject)
    }

    val canSubmit = inputIsAcceptable(InputField.POLL_TITLE, title) && !state.isSubmitting &&
        state.quotaNote?.isExhausted != true && target != null && category != null && when (scope) {
        CommunityApi.PollCandidateScope.ALL -> true
        CommunityApi.PollCandidateScope.BRAND -> selectedBrandIds.isNotEmpty()
        CommunityApi.PollCandidateScope.MANUAL -> manualIds.size >= 2
    }

    /** 主役が公演で種類が披露ならセトリ全曲を指定候補にして、範囲を「候補指定」にする。 */
    fun fillSetlist() {
        val t = target ?: return
        scope0.launch { if (viewModel.fillSetlistIfNeeded(t)) scopeIndex = 2 }
    }
    LaunchedEffect(state.subject, target) { fillSetlist() }

    // 送る値は押した瞬間の状態 (remember の State) から読む。組み立て時に計算した値を
    // 閉じ込めると、ボタンが古い送信処理を持ったときに古い題が送られる (題が「あ」になった件)。
    fun submit() {
        val target = target ?: return
        viewModel.submit(
            title = title.trim(),
            description = description.trim().ifEmpty { null },
            target = target,
            days = DAY_OPTIONS[dayIndex],
            scope = SCOPES[scopeIndex],
            brandIds = selectedBrandIds,
            hideInterim = hideInterim,
            category = category,
            onCreated = { poll -> onCreated(poll); onDismiss() }
        )
    }

    ModalBottomSheet(onDismissRequest = onDismiss, sheetState = sheetState) {
        Column(Modifier.fillMaxWidth()) {
            ImasSheetToolbar(
                kind = ImasSheetToolbarKind.Submit(canSubmit = canSubmit, isSubmitting = state.isSubmitting, onCancel = onDismiss, onSubmit = { submit() }),
                title = L10n.Polls.createTitle.resolve()
            )
            // 上に一覧での見え方 (題の上の印字・主役の顔) の見本を固定する。
            ImasPinnedPreview {
                val summary = remember(title, target, dayIndex, scope, selectedBrandIds, manualIds, state.subject, hideInterim, category) {
                    CommunityApi.PollSummary(
                        id = "preview",
                        title = title.trim().ifEmpty { L10n.Polls.createSampleTitle.text() },
                        // 未選択のあいだは印字を差し替えるので、ここの種類は使われない。
                        targetType = pollTargetMeta(target ?: PollCardTarget.SONG).wire,
                        endsAtMs = pollEndsAtMs(DAY_OPTIONS[dayIndex].toUInt(), System.currentTimeMillis()),
                        candidateScope = scope,
                        scopeBrandIds = if (scope == CommunityApi.PollCandidateScope.BRAND) selectedBrandIds.toList() else emptyList(),
                        scopeEntityIds = if (scope == CommunityApi.PollCandidateScope.MANUAL) manualIds else emptyList(),
                        subjectType = state.subject?.wire,
                        subjectId = state.subject?.id,
                        hideInterim = hideInterim,
                        category = category
                    )
                }
                ImasCardList {
                    PollRow(
                        PollCard(summary, null), onClick = {}, position = ImasRowPosition.STANDALONE, showsShare = false,
                        placeholderImprint = if (target == null) L10n.Polls.createSampleKind.resolve() else null
                    )
                }
            }
            ImasFormPage(Modifier.weight(1f)) {
                ImasNote(L10n.Polls.createIntro(max = voteLimitPerTarget().toInt()).resolve())

                // 書き始める前に分かるよう、案内のすぐ下に出す。使い切ったら読まないと困るので注意にする (iOS と同じ)。
                state.quotaNote?.let { note ->
                    if (note.isExhausted) {
                        ImasNotice(kind = ImasNoticeKind.WARNING, message = note.text)
                    } else {
                        ImasNote(note.text, icon = Icons.Filled.Edit)
                    }
                }

                Column(verticalArrangement = Arrangement.spacedBy(DS.Space.header)) {
                    ImasSectionHeader(title = L10n.Polls.createTarget.resolve(), style = ImasSectionHeaderStyle.SMALL)
                    val kinds = remember { pollTargetsInOrder() }
                    val choice = { kind: PollCardTarget -> ImasChoice<PollCardTarget?>(value = kind, title = pollTargetMeta(kind).label, icon = pollTargetIcon(kind)) }
                    val onSelect = onSelect@{ kind: PollCardTarget? ->
                        if (kind == null) return@onSelect
                        // 種類をまたいだ候補は作れないので、切り替えたら選択済み候補は捨てる。
                        if (kind != target) viewModel.clearCandidates()
                        // カテゴリはその種類の組に無ければ外す (アイドル⇄ユニットのように同じ組なら選んだまま)。
                        if (pollCategory(kind, category) == null) category = null
                        target = kind
                    }
                    ImasChoiceCards(choices = kinds.take(4).map(choice), selection = target, onSelect = onSelect)
                    ImasChoiceCards(choices = kinds.drop(4).map(choice), selection = target, onSelect = onSelect)
                    if (target == null) ImasNote(L10n.Polls.createTargetHint.resolve(), icon = Icons.Filled.Info)
                }

                // 種類を選んだ直後に必須で 1 つ選ぶ。並び・名前・例はコア。例は選択肢の下の小さな文字 (iOS と同じ)。
                // 選べる組は種類で決まるので、種類を選ぶまで出さない。
                target?.let { selectedTarget -> Column(verticalArrangement = Arrangement.spacedBy(DS.Space.header)) {
                    ImasSectionHeader(title = L10n.Polls.category.resolve(), style = ImasSectionHeaderStyle.SMALL)
                    val options = remember(selectedTarget) { pollCategoryOptions(selectedTarget) }
                    ImasChoiceCards(
                        choices = options.map { ImasChoice<String?>(value = it.wire, title = it.label, subtitle = it.hint) },
                        selection = category,
                        onSelect = { category = it },
                        style = ImasChoiceCardsStyle.ROW
                    )
                    if (category == null) ImasNote(L10n.Polls.createPickOne.resolve(), icon = Icons.Filled.Info)
                } }

                ImasFormCard {
                    ImasFormTextField(
                        label = L10n.Polls.createFieldTitle.resolve(),
                        text = title,
                        onTextChange = { title = inputClamp(InputField.POLL_TITLE, it) },
                        imprint = "TITLE",
                        prompt = L10n.Polls.createTitlePrompt.resolve(),
                        limit = inputLimitMax(InputField.POLL_TITLE).toInt(),
                        count = inputLength(InputField.POLL_TITLE, title).toInt(),
                        countUnit = L10n.Polls.unitChars.resolve()
                    )
                    ImasFormTextArea(
                        label = L10n.Polls.createFieldDescriptionForm.resolve(),
                        text = description,
                        onTextChange = { description = inputClamp(InputField.POLL_DESCRIPTION, it) },
                        prompt = L10n.Polls.createDescriptionPromptForm.resolve(),
                        imprint = "DESCRIPTION",
                        limit = inputLimitMax(InputField.POLL_DESCRIPTION).toInt(),
                        count = inputLength(InputField.POLL_DESCRIPTION, description).toInt(),
                        countUnit = L10n.Polls.unitChars.resolve()
                    )
                    Box {
                        ImasFormLink(
                            label = L10n.Polls.createFieldSubjectForm.resolve(),
                            imprint = "SUBJECT",
                            icon = Icons.Filled.PersonPin,
                            value = state.subjectCandidate?.let { c ->
                                "${c.title}(${state.subject?.kind?.let { pollTargetMeta(it.candidateTarget).label }.orEmpty()})"
                            },
                            placeholder = L10n.Polls.createSubjectNone.resolve(),
                            onClick = { showSubjectKinds = true }
                        )
                        // 主役の種類を選ぶ (そのあと種類ごとの選ぶ画面が開く)。
                        DropdownMenu(expanded = showSubjectKinds, onDismissRequest = { showSubjectKinds = false }) {
                            SUBJECT_KINDS.forEach { kind ->
                                DropdownMenuItem(
                                    text = { Text(pollTargetMeta(kind.candidateTarget).label) },
                                    onClick = { showSubjectKinds = false; subjectPicker = kind }
                                )
                            }
                            if (state.subject != null) {
                                DropdownMenuItem(
                                    text = { Text(L10n.Polls.createSubjectRemove.resolve(), color = DS.danger) },
                                    onClick = { showSubjectKinds = false; viewModel.setSubject(null) }
                                )
                            }
                        }
                    }
                }

                // 候補の範囲も種類で決まるので、種類を選ぶまで出さない。
                if (target != null) Column(verticalArrangement = Arrangement.spacedBy(DS.Space.header)) {
                    ImasSectionHeader(title = L10n.Polls.createCandidates.resolve(), style = ImasSectionHeaderStyle.SMALL)
                    ImasSegmented(labels = listOf(L10n.Polls.createScopeAll.resolve(), L10n.Polls.scopeBrand.resolve(), (if (isPerformance) L10n.Polls.createScopeShows else L10n.Polls.createScopeManual).resolve()), selection = scopeIndex, onSelect = { scopeIndex = it })
                    when (scope) {
                        CommunityApi.PollCandidateScope.ALL ->
                            ImasNote(if (isPerformance) L10n.Polls.createScopeShowsNote.resolve() else L10n.Polls.createScopeAllNote(target = targetNoun).resolve())

                        CommunityApi.PollCandidateScope.BRAND -> Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
                            ImasNote(L10n.Polls.createScopeBrandNoteForm(target = targetNoun).resolve())
                            ImasBrandPicker(
                                brands = state.brands,
                                selection = selectedBrandIds,
                                onSelectionChange = { selectedBrandIds = it },
                                includesAll = false
                            )
                            if (selectedBrandIds.isEmpty()) {
                                ImasNote(L10n.Polls.createPickSome.resolve(), color = DS.danger)
                            }
                        }

                        CommunityApi.PollCandidateScope.MANUAL -> if (isPerformance) PollShowsScope(
                            lives = state.lives, ids = state.performanceIds,
                            onIdsChange = viewModel::setPerformances,
                            onEdit = { editingLive = it },
                            onAddShows = { showShowsPicker = true },
                            onAddFromSong = { showCandidatePicker = true }
                        ) else Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
                            Row(modifier = Modifier.fillMaxWidth()) {
                                ImasNote(L10n.Polls.createNeedTwo.resolve(), modifier = Modifier.weight(1f))
                                Text(
                                    L10n.Polls.createSelectedCount(count = state.candidates.size).resolve(),
                                    style = ImasTextRole.META.style,
                                    color = if (state.candidates.size >= 2) DS.ink2 else DS.danger
                                )
                            }
                            if (state.candidates.isNotEmpty()) {
                                ImasChipFlow {
                                    state.candidates.forEach { candidate ->
                                        ImasRemovableChip(text = candidate.title, onRemove = { viewModel.removeCandidate(candidate.id) })
                                    }
                                }
                            }
                            ImasActionRow(
                                title = L10n.Polls.createAddCandidate.resolve(),
                                icon = Icons.Filled.AddCircle,
                                onClick = { showCandidatePicker = true }
                            )
                        }
                    }
                }

                Column(verticalArrangement = Arrangement.spacedBy(DS.Space.header)) {
                    ImasSectionHeader(title = L10n.Polls.createPeriod.resolve(), style = ImasSectionHeaderStyle.SMALL)
                    ImasSegmented(labels = DAY_OPTIONS.map { L10n.Polls.createDays(count = it).resolve() }, selection = dayIndex, onSelect = { dayIndex = it })
                }

                ImasFormCard {
                    ImasFormToggle(
                        label = L10n.Polls.createRank.resolve(), imprint = "HIDE", icon = Icons.Filled.VisibilityOff,
                        title = L10n.Polls.hideRank.resolve(), isOn = hideInterim, onCheckedChange = { hideInterim = it }
                    )
                }
                ImasNote(L10n.Polls.createHideRankNote.resolve())

                if (state.errorMessage != null) {
                    ImasNotice(kind = ImasNoticeKind.ERROR, message = state.errorMessage)
                }
            }
        }
    }

    // 主役を選ぶ画面 (種類ごと)。選んだら主役にして閉じる。
    subjectPicker?.let { kind ->
        val close = { subjectPicker = null }
        val set = { id: String -> viewModel.setSubject(CommunityApi.PollSubject(kind, id)) }
        when (kind) {
            PollSubjectKind.IDOL -> IdolPollCandidatePicker(
                alreadySelected = emptySet(), remaining = 1, exactCount = 1, title = L10n.Polls.createSubject.resolve(),
                onDismiss = close, onConfirm = { ids -> close(); ids.firstOrNull()?.let(set) }
            )
            PollSubjectKind.UNIT -> UnitPollCandidatePicker(
                alreadySelected = emptySet(), remaining = 1,
                onDismiss = close, onConfirm = { ids -> close(); ids.firstOrNull()?.let(set) }
            )
            PollSubjectKind.SONG -> SongPollCandidatePicker(
                alreadySelected = emptySet(), remaining = 1,
                onDismiss = close, onConfirm = { ids -> close(); ids.firstOrNull()?.let(set) }
            )
            PollSubjectKind.EVENT -> PollLivePicker(PollLivePickerMode.EVENT, onDismiss = close, onPick = set)
            PollSubjectKind.SHOW -> PollLivePicker(PollLivePickerMode.SHOW, onDismiss = close, onPick = set)
        }
    }

    performanceSong?.let { song ->
        PollPerformancePicker(
            song = song, onDismiss = { performanceSong = null },
            onPick = { if (it !in state.performanceIds) viewModel.setPerformances(state.performanceIds + it) }
        )
    }

    if (showShowsPicker) {
        PollShowsPicker(selected = state.performanceIds, onDismiss = { showShowsPicker = false }, onDone = viewModel::setPerformances)
    }
    editingLive?.let { live ->
        PollLiveSongsEditor(live = live, ids = state.performanceIds, onIdsChange = viewModel::setPerformances, onDismiss = { editingLive = null })
    }

    if (showCandidatePicker) {
        val alreadySelected = state.candidates.map { it.id }.toSet()
        // ピッカーは選択全体 (既に選んだ分も含む) を返す。外したものは抜き、残したものは元の並び、
        // 新しく選んだものを末尾に足す (iOS と同じ差分の当て方)。そのまま足すと候補が二重になり、
        // サーバに重複で弾かれる。
        val appendCandidates: (List<String>) -> Unit = { picked ->
            val pickedSet = picked.toSet()
            val kept = state.candidates.map { it.id }.filter { it in pickedSet }
            val keptSet = kept.toSet()
            target?.let { viewModel.setCandidates(it, kept + picked.filter { it !in keptSet }.distinct()) }
            showCandidatePicker = false
        }
        val close = { showCandidatePicker = false }
        val remaining = (MAX_MANUAL_CANDIDATES - alreadySelected.size).coerceAtLeast(0)
        when (target) {
            PollCardTarget.IDOL -> IdolPollCandidatePicker(
                alreadySelected = alreadySelected, remaining = remaining,
                onDismiss = close, onConfirm = appendCandidates
            )
            PollCardTarget.UNIT -> UnitPollCandidatePicker(
                alreadySelected = alreadySelected, remaining = remaining,
                onDismiss = close, onConfirm = appendCandidates
            )
            PollCardTarget.PAIR -> IdolPollCandidatePicker(
                alreadySelected = emptySet(), remaining = 2, exactCount = 2, title = L10n.Polls.pair.resolve(),
                onDismiss = close,
                onConfirm = { ids ->
                    close()
                    if (ids.size == 2) pollPairKey(ids[0], ids[1])?.let { viewModel.appendCandidate(PollCardTarget.PAIR, it) }
                }
            )
            PollCardTarget.EVENT -> PollLivePicker(
                PollLivePickerMode.EVENT, onDismiss = close, selectedIds = alreadySelected,
                onPick = { viewModel.appendCandidate(PollCardTarget.EVENT, it) }
            )
            PollCardTarget.SHOW -> PollLivePicker(
                PollLivePickerMode.SHOW, onDismiss = close, selectedIds = alreadySelected,
                onPick = { viewModel.appendCandidate(PollCardTarget.SHOW, it) }
            )
            PollCardTarget.PERFORMANCE -> SongPollCandidatePicker(
                alreadySelected = emptySet(), remaining = 1, restrictedBrandIds = null,
                onDismiss = close,
                onConfirm = { ids ->
                    close()
                    val id = ids.firstOrNull() ?: return@SongPollCandidatePicker
                    scope0.launch { module.songRepository.fetchSong(id)?.let { performanceSong = it } }
                }
            )
            PollCardTarget.SONG -> SongPollCandidatePicker(
                alreadySelected = alreadySelected, remaining = remaining,
                // ブランド限定は「候補指定」と排他なので、ここでは曲の絞り込みを掛けない。
                restrictedBrandIds = null,
                onDismiss = close, onConfirm = appendCandidates
            )
            // 種類を選ぶまで「候補を追加」は出ない。
            null -> Unit
        }
    }
}

/** 披露の候補を公演で決める欄 (iOS `showsScopePicker`)。選んだライブを並べ、押すとセトリから曲を外せる。 */
@Composable
internal fun PollShowsScope(
    lives: List<PollLive>,
    ids: List<String>,
    onIdsChange: (List<String>) -> Unit,
    onEdit: (PollLive) -> Unit,
    onAddShows: () -> Unit,
    onAddFromSong: () -> Unit
) {
    val picked = remember(ids) { ids.toSet() }
    val chosen = remember(lives, picked) { lives.filter { live -> live.shows.any { show -> show.entityIds.any { it in picked } } } }
    val banner = rememberLiveBanner()
    Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
        if (ids.isEmpty()) ImasCardList { ImasEmptyState(ImasEmptyStateKind.EMPTY, L10n.Polls.createShowsEmpty.resolve()) }
        chosen.forEach { live ->
            ImasEventPickCard(
                title = AppPreferences.eventDisplayName(live.event.name), banner = banner(live.event.id), brand = live.event.brandId,
                detail = pickedLabel(live, picked),
                trailing = ImasEventPickTrailing.Remove(L10n.Polls.createRemoveCandidate.resolve()) {
                    val gone = live.shows.flatMap { it.entityIds }.toSet()
                    onIdsChange(ids.filterNot { it in gone })
                },
                onClick = { onEdit(live) }
            )
        }
        ImasActionRow(title = L10n.Polls.createAddShow.resolve(), icon = Icons.Filled.AddCircle, onClick = onAddShows)
        ImasActionRow(title = L10n.Polls.createAddFromSong.resolve(), icon = Icons.Filled.MusicNote, onClick = onAddFromSong)
        Text(
            L10n.Polls.createCandidateSongs(count = ids.size, max = pollManualMax().toInt()).resolve(),
            style = ImasTextRole.META.style, color = if (ids.size >= 2) DS.ink2 else DS.danger
        )
        if (ids.isNotEmpty()) ImasNote(L10n.Polls.createShowsHint.resolve())
    }
}

/** 「DAY1・DAY2 · 59曲」。一部の曲だけなら「DAY1 · 30 / 35曲が候補」。 */
@Composable
private fun pickedLabel(live: PollLive, picked: Set<String>): String {
    val days = live.shows.map { show -> show to show.entityIds.count { it in picked } }.filter { it.second > 0 }
    val count = days.sumOf { it.second }
    val total = days.sumOf { it.first.entityIds.size }
    val songs = if (count == total) L10n.Polls.liveSongCount(count = count).resolve()
        else L10n.Polls.createPickedSongs(picked = count, total = total).resolve()
    return "${days.joinToString("・") { it.first.label }} · $songs"
}
