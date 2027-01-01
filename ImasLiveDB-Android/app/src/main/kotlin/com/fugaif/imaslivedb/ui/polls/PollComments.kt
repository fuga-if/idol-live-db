package com.fugaif.imaslivedb.ui.polls

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.relocation.BringIntoViewRequester
import androidx.compose.foundation.relocation.bringIntoViewRequester
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.ChatBubbleOutline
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
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.foundation.layout.padding
import androidx.compose.ui.Modifier
import androidx.lifecycle.viewmodel.compose.viewModel
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import com.fugaif.imaslivedb.data.community.PollCommenting
import com.fugaif.imaslivedb.data.local.PollCommentHideStoring
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.ui.designsystem.ImasActionRow
import com.fugaif.imaslivedb.ui.designsystem.ImasBadge
import com.fugaif.imaslivedb.ui.designsystem.ImasBadgeKind
import com.fugaif.imaslivedb.ui.designsystem.ImasButton
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonRole
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonSize
import com.fugaif.imaslivedb.ui.designsystem.ImasCardList
import com.fugaif.imaslivedb.ui.designsystem.ImasCardListStyle
import com.fugaif.imaslivedb.ui.designsystem.ImasChipFlow
import com.fugaif.imaslivedb.ui.designsystem.ImasChoiceDialog
import com.fugaif.imaslivedb.ui.designsystem.ImasCommentCollapsedRow
import com.fugaif.imaslivedb.ui.designsystem.ImasCommentEntry
import com.fugaif.imaslivedb.ui.designsystem.ImasCommentField
import com.fugaif.imaslivedb.ui.designsystem.ImasCommentFieldActions
import com.fugaif.imaslivedb.ui.designsystem.ImasCommentRow
import com.fugaif.imaslivedb.ui.designsystem.ImasCommentSegment
import com.fugaif.imaslivedb.ui.designsystem.ImasCommentSheet
import com.fugaif.imaslivedb.ui.designsystem.ImasConfirmDestructive
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyState
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyStateKind
import com.fugaif.imaslivedb.ui.designsystem.ImasErrorAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasFilterChip
import com.fugaif.imaslivedb.ui.designsystem.ImasFormPage
import com.fugaif.imaslivedb.ui.designsystem.ImasInlineComment
import com.fugaif.imaslivedb.ui.designsystem.ImasInlineCommentMore
import com.fugaif.imaslivedb.ui.designsystem.ImasLazyPage
import com.fugaif.imaslivedb.ui.designsystem.ImasListSummary
import com.fugaif.imaslivedb.ui.designsystem.ImasLoadingState
import com.fugaif.imaslivedb.ui.designsystem.ImasNote
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeader
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeaderStyle
import com.fugaif.imaslivedb.ui.designsystem.ImasSelectableRow
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbar
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbarKind
import com.fugaif.imaslivedb.ui.designsystem.ImasSwipe
import com.fugaif.imaslivedb.ui.designsystem.ImasSwipeAction
import com.fugaif.imaslivedb.ui.designsystem.ImasSwipeKind
import com.fugaif.imaslivedb.ui.theme.DS
import kotlinx.coroutines.launch
import com.fugaif.imaslivedb.i18n.PerLanguage
import uniffi.imas_core.PollComment
import uniffi.imas_core.PollCommentEntityName
import uniffi.imas_core.PollCommentEntryKind
import uniffi.imas_core.PollCommentInline
import uniffi.imas_core.PollCommentRow
import uniffi.imas_core.PollCommentRowKind
import uniffi.imas_core.PollCommentSectionView
import uniffi.imas_core.pollCommentEntityListTitle
import uniffi.imas_core.pollCommentReportReasons
import uniffi.imas_core.pollCommentSortOptions
import uniffi.imas_core.pollCommentTexts

// =============================================================================
// お題のひとこと (docs/POLL-COMMENTS.md)。iOS `Views/Polls/PollComments.swift` の移植。
//
// PollCommentsSection   お題の詳細に差し込む区画 (書く入口・♥ の多い順に 3 件・すべて見る)。
// PollInlineComment     ランキングの行の真下に置く 1 件と「ほか2件」(投票先ごと)。
// PollCommentsListScreen 「すべて見る」の一覧 (♥ の多い順 / 新しい順)。投票先で絞った一覧にもなる。
// PollCommentActions    書く・通報・非表示・消すのシートと確認 (区画と一覧で共通)。
//
// 行の並び・畳み方・言葉はコア (`pollCommentSection` と `pollCommentTexts`)。ここは部品に流し込むだけ。
// =============================================================================

/** ひとことの札と帯に使う投票先 (端末のマスタで引いたもの)。 */
data class PollCommentEntityInfo(val name: String, val seed: String? = null, val brand: String? = null)

private val commentTexts get() = commentTextsByLanguage.value
private val commentTextsByLanguage = PerLanguage { pollCommentTexts() }

// MARK: - 1 行

/** コアの行を部品に流し、左に引く操作を付ける。 */
@Composable
private fun PollCommentRowCell(
    row: PollCommentRow,
    vm: PollCommentsViewModel,
    entity: (String) -> PollCommentEntityInfo?,
    // 投票先の札を出すか。ランキングの行の真下では名前のくり返しになるので出さない (帯の色は残す)。
    showsEntity: Boolean = true,
    background: androidx.compose.ui.graphics.Color = DS.surface
) {
    val scope = rememberCoroutineScope()
    when (row.kind) {
        PollCommentRowKind.COMMENT -> {
            val info = row.comment.entityId?.let(entity)
            // Android の ImasSwipe は並べた順に左から置く。iOS と同じ見え方 (端に 消す・通報) にする。
            val swipes = if (row.isMine) {
                if (row.canEdit) {
                    listOf(
                        ImasSwipeAction(ImasSwipeKind.EDIT, commentTexts.swipeEdit) { vm.startCompose() },
                        ImasSwipeAction(ImasSwipeKind.DELETE, commentTexts.swipeDelete) { vm.setConfirmingWithdraw(true) }
                    )
                } else {
                    emptyList()
                }
            } else {
                // 通報は Bad に置きかえた。左に引くと出すのは非表示だけ。
                buildList {
                    if (row.canHide) add(ImasSwipeAction(ImasSwipeKind.HIDE, commentTexts.swipeHide) { vm.setHideTarget(row.comment) })
                }
            }
            ImasSwipe(trailing = swipes, allowsFullSwipe = false, background = background) {
                ImasCommentRow(
                    author = row.comment.authorName,
                    time = row.timeLabel,
                    text = row.comment.body,
                    likeCount = row.comment.likeCount.toInt(),
                    entityName = if (row.comment.entityId == null || !showsEntity) null else (info?.name ?: L10n.Polls.commentVotedFor.resolve()),
                    seed = info?.seed,
                    brand = info?.brand,
                    badge = row.badge,
                    liked = row.liked,
                    canLike = row.canLike,
                    onLike = { scope.launch { vm.toggleLike(row.comment.id) } },
                    onBad = if (row.canBad) ({ scope.launch { vm.toggleBad(row.comment.id) } }) else null,
                    badLabel = commentTexts.badLabel,
                    badAccessibilityLabel = commentTexts.badActionLabel
                )
            }
        }
        PollCommentRowKind.REPORTED, PollCommentRowKind.HIDDEN_BY_ME, PollCommentRowKind.BAD_BY_ME ->
            ImasCommentCollapsedRow(text = row.collapsedText.orEmpty(), actionTitle = row.collapsedAction.orEmpty()) {
                when (row.kind) {
                    PollCommentRowKind.REPORTED -> vm.reveal(row.comment.id)
                    PollCommentRowKind.BAD_BY_ME -> scope.launch { vm.toggleBad(row.comment.id) }
                    else -> vm.restore(row)
                }
            }
    }
}

/** 行を紙の 1 行ぶんずつ並べる。 */
@Composable
private fun PollCommentRows(rows: List<PollCommentRow>, vm: PollCommentsViewModel, entity: (String) -> PollCommentEntityInfo?) {
    if (rows.isEmpty()) return
    ImasCommentSheet {
        rows.forEachIndexed { index, row ->
            androidx.compose.runtime.key(row.comment.id) {
                ImasCommentSegment(isFirst = index == 0) { PollCommentRowCell(row, vm, entity) }
            }
        }
    }
}

// MARK: - ランキングの行の下

/** 投票先の行の真下に置く 1 件と「ほか2件」(iOS `PollInlineComment`)。 */
@Composable
fun PollInlineComment(
    item: PollCommentInline,
    vm: PollCommentsViewModel,
    entity: (String) -> PollCommentEntityInfo?,
    onMore: () -> Unit
) {
    item.row?.let { row ->
        ImasInlineComment(isLast = item.more == null) {
            PollCommentRowCell(row, vm, entity, showsEntity = false, background = DS.sunk)
        }
    }
    item.more?.let { more -> ImasInlineCommentMore(title = more, onClick = onMore) }
}

/**
 * 投票した行の真下の欄 (iOS `PollInlineCompose`)。投票した直後は開いてキーボードが出る。
 * ×で閉じると 1 行の入口に縮み、押せばまた開く。送ると欄は自分のコメントに置き換わる。
 */
@OptIn(ExperimentalFoundationApi::class)
@Composable
fun PollInlineCompose(vm: PollCommentsViewModel, entityId: String) {
    val state by vm.state.collectAsState()
    val scope = rememberCoroutineScope()
    val isOpen = state.isInlineComposeOpen && state.inlineComposeEntityId == entityId
    // 候補を足して入れたときは行が画面の外にあるので、開いた欄が見える所まで送る。
    val bringIntoView = remember { BringIntoViewRequester() }
    LaunchedEffect(isOpen) { if (isOpen) bringIntoView.bringIntoView() }
    ImasInlineComment(isLast = true) {
        Box(Modifier.bringIntoViewRequester(bringIntoView)) {
            InlineComposeBody(vm, state, entityId, isOpen, onSend = { scope.launch { vm.sendInline() } })
        }
    }
}

@Composable
private fun InlineComposeBody(
    vm: PollCommentsViewModel,
    state: PollCommentsUiState,
    entityId: String,
    isOpen: Boolean,
    onSend: () -> Unit
) {
    if (isOpen) {
        val draft = state.draftView
        ImasCommentField(
            text = state.draft,
            onTextChange = vm::setDraft,
            prompt = commentTexts.composePlaceholder,
            counter = draft.counterLabel,
            highlights = draft.highlights.map { it.start.toInt() until it.end.toInt() },
            isOver = draft.overLimit,
            message = draft.message,
            actions = ImasCommentFieldActions(
                canSend = draft.canSend,
                isSending = state.isSending,
                onClose = vm::closeInlineCompose,
                onSend = onSend
            )
        )
    } else {
        ImasCommentEntry(text = commentTexts.inlineEntry) { vm.openInlineCompose(entityId) }
    }
}

/** 投票先で絞った一覧の題 (「天海春香 · コメント 3」)。 */
fun pollCommentEntityTitle(name: String, total: UInt): String = pollCommentEntityListTitle(name, total)

// MARK: - 詳細の区画

/**
 * お題の詳細に入れる区画 (iOS `PollCommentsSection`)。
 *
 * @param votedNames 書く入口の言葉に使う候補の名前 (自分の投票先かどうかはコアが見る)。
 */
@Composable
fun PollCommentsSection(
    vm: PollCommentsViewModel,
    signedIn: Boolean,
    votedNames: List<PollCommentEntityName>,
    entity: (String) -> PollCommentEntityInfo?,
    onSignIn: () -> Unit,
    onSeeAll: () -> Unit,
    modifier: Modifier = Modifier,
    // 自分のコメントをランキングの自分の行の下に出しているか (順位を伏せるお題の開催中)。
    // 出しているときは、ここにはほかの人のコメントだけを並べ、書く入口も出さない (書くのは行の下の欄)。
    minesUnderRow: Boolean = false
) {
    val state by vm.state.collectAsState()
    val view: PollCommentSectionView = remember(state, signedIn, votedNames) {
        pollCommentsSection(state, PollCommentsViewModel.limits.previewCount, signedIn, votedNames)
    }
    Column(modifier, verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
        ImasSectionHeader(
            title = commentTexts.sectionTitle,
            count = view.countLabel,
            imprint = commentTexts.sectionImprint,
            style = ImasSectionHeaderStyle.SMALL,
            contentPadding = PaddingValues(bottom = DS.Space.header)
        )
        // 自分の分を読み終えてから出す (読む前の入口の言葉が一瞬出て変わるのを避ける)。
        if (state.didLoad && !minesUnderRow) ImasCommentSheet {
            ImasCommentEntry(
                text = view.entry.text,
                isEnabled = view.entry.kind != PollCommentEntryKind.DISABLED,
                isSignIn = view.entry.kind == PollCommentEntryKind.SIGN_IN
            ) {
                when (view.entry.kind) {
                    PollCommentEntryKind.SIGN_IN -> onSignIn()
                    PollCommentEntryKind.WRITE, PollCommentEntryKind.EDIT -> vm.startCompose()
                    PollCommentEntryKind.DISABLED -> Unit
                }
            }
        }
        if (view.isEmpty && state.didLoad) ImasNote(commentTexts.emptyMessage)
        PollCommentRows(if (minesUnderRow) view.rows.filter { !it.isMine } else view.rows, vm, entity)
        view.seeAll?.let { seeAll ->
            ImasCardList(style = ImasCardListStyle.SHEET) {
                ImasActionRow(title = seeAll, icon = Icons.Filled.ChatBubbleOutline, onClick = onSeeAll)
            }
        }
    }
}

// MARK: - 一覧

/**
 * 「すべて見る」の一覧 (iOS `PollCommentsListView`)。♥ の多い順 / 新しい順。
 * 区画とは別の [PollCommentsViewModel] を持つ (並び替えるので)。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun PollCommentsListScreen(
    vm: PollCommentsViewModel,
    signedIn: Boolean,
    votedNames: List<PollCommentEntityName>,
    entity: (String) -> PollCommentEntityInfo?,
    onBack: () -> Unit,
    // 投票先で絞った一覧なら、その名前 (題に出す)。
    entityName: String? = null
) {
    val state by vm.state.collectAsState()
    val view = remember(state, signedIn, votedNames) {
        pollCommentsSection(state, null, signedIn, votedNames, entityId = vm.entityId)
    }
    val options = remember { pollCommentSortOptions() }
    val scope = rememberCoroutineScope()
    LaunchedEffect(signedIn) { vm.load(signedIn) }
    // 末尾の読み込み中の行が見えたら続きを読む。
    val hasMore = state.nextOffset != null
    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(entityName?.let { pollCommentEntityTitle(it, state.total) } ?: "${commentTexts.sectionTitle} ${view.countLabel}") },
                navigationIcon = { IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, L10n.Common.actionBack.resolve()) } }
            )
        }
    ) { padding ->
        ImasLazyPage(Modifier.padding(padding)) {
            item {
                ImasListSummary(
                    count = state.total.toInt(),
                    unit = L10n.Polls.unitItems.resolve(),
                    sortOptions = options.map { it.sort },
                    sortSelection = state.sort,
                    onSortChange = { sort -> scope.launch { vm.setSort(sort, signedIn) } },
                    sortLabel = { sort -> options.firstOrNull { it.sort == sort }?.label.orEmpty() }
                )
            }
            if (view.isEmpty && state.didLoad) {
                item { ImasEmptyState(ImasEmptyStateKind.EMPTY, title = commentTexts.emptyTitle, message = commentTexts.emptyMessage) }
            }
            if (view.rows.isNotEmpty()) {
                item { PollCommentRows(view.rows, vm, entity) }
            }
            if (hasMore) {
                item {
                    ImasLoadingState()
                    LaunchedEffect(state.nextOffset) { vm.loadMore() }
                }
            }
        }
    }
    PollCommentActions(vm, entity)
}

// MARK: - シート

/** 書く・通報・非表示・消すのシートと確認。区画と一覧の両方に付ける (iOS `.pollCommentActions`)。 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun PollCommentActions(vm: PollCommentsViewModel, entity: (String) -> PollCommentEntityInfo?) {
    val state by vm.state.collectAsState()
    val scope = rememberCoroutineScope()
    if (state.isComposing) PollCommentComposeSheet(vm, entity)
    state.reportTarget?.let { PollCommentReportSheet(vm, it, state.errorMessage) { vm.clearError() } }
    val hideTarget = state.hideTarget
    ImasChoiceDialog(
        title = commentTexts.swipeHide,
        isPresented = hideTarget != null,
        options = buildList {
            add("this" to commentTexts.hideThis)
            if (hideTarget?.authorPublicId != null) add("author" to commentTexts.hideAuthor)
        },
        onPick = { key -> hideTarget?.let { vm.hide(it, wholeAuthor = key == "author") } },
        onDismiss = { vm.setHideTarget(null) }
    )
    ImasConfirmDestructive(
        title = commentTexts.deleteConfirmTitle,
        isPresented = state.isConfirmingWithdraw,
        onDismiss = { vm.setConfirmingWithdraw(false) },
        onConfirm = { scope.launch { vm.withdraw() } },
        actionTitle = commentTexts.swipeDelete,
        message = commentTexts.deleteConfirmMessage
    )
    // 通報シートが開いている間は、そのシートの上で出す。
    if (state.reportTarget == null) ImasErrorAlert(message = state.errorMessage, onDismiss = { vm.clearError() }, title = L10n.Polls.errorFailed.resolve())
}

/** 書くシート (iOS `PollCommentComposeSheet`)。 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun PollCommentComposeSheet(vm: PollCommentsViewModel, entity: (String) -> PollCommentEntityInfo?) {
    val state by vm.state.collectAsState()
    val scope = rememberCoroutineScope()
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    val draft = state.draftView
    val close = { vm.setComposing(false) }
    ModalBottomSheet(onDismissRequest = { if (!state.isSending) close() }, sheetState = sheetState) {
        Column(Modifier.fillMaxWidth()) {
            ImasSheetToolbar(
                kind = ImasSheetToolbarKind.Submit(
                    canSubmit = draft.canSend,
                    isSubmitting = state.isSending,
                    onCancel = { close() },
                    onSubmit = { scope.launch { if (vm.send()) close() } }
                ),
                title = commentTexts.composeTitle
            )
            ImasFormPage(Modifier.weight(1f, fill = false)) {
                if (state.votedEntityIds.size > 1) {
                    Column(verticalArrangement = Arrangement.spacedBy(DS.Space.header)) {
                        ImasSectionHeader(title = commentTexts.composeChooseEntity, style = ImasSectionHeaderStyle.SMALL)
                        ImasChipFlow {
                            state.votedEntityIds.forEach { id ->
                                val info = entity(id)
                                ImasFilterChip(
                                    label = info?.name ?: id,
                                    selected = state.draftEntityId == id,
                                    onClick = { vm.setDraftEntity(id) },
                                    seed = info?.seed,
                                    brand = info?.brand
                                )
                            }
                        }
                    }
                }
                state.draftEntityId?.let { id ->
                    Row(horizontalArrangement = Arrangement.spacedBy(DS.Space.gap), verticalAlignment = androidx.compose.ui.Alignment.CenterVertically) {
                        ImasBadge(text = entity(id)?.name ?: L10n.Polls.commentVotedFor.resolve(), kind = ImasBadgeKind.NEUTRAL)
                        ImasNote(commentTexts.composeAsVoter)
                    }
                }
                ImasCommentField(
                    text = state.draft,
                    onTextChange = vm::setDraft,
                    prompt = commentTexts.composePlaceholder,
                    counter = draft.counterLabel,
                    highlights = draft.highlights.map { it.start.toInt() until it.end.toInt() },
                    isOver = draft.overLimit,
                    message = draft.message
                )
                ImasNote(commentTexts.composeRule)
            }
        }
    }
}

/** 通報シート (iOS `PollCommentReportSheet`)。 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun PollCommentReportSheet(vm: PollCommentsViewModel, comment: PollComment, errorMessage: String?, onClearError: () -> Unit) {
    val reasons = remember { pollCommentReportReasons() }
    var reason by remember { mutableStateOf(reasons.firstOrNull()?.wire ?: "other") }
    var isSending by remember { mutableStateOf(false) }
    val scope = rememberCoroutineScope()
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    val close = { vm.setReportTarget(null) }
    ModalBottomSheet(onDismissRequest = close, sheetState = sheetState) {
        Column(Modifier.fillMaxWidth()) {
            ImasSheetToolbar(kind = ImasSheetToolbarKind.Read(onClose = close), title = commentTexts.reportTitle)
            ImasErrorAlert(message = errorMessage, onDismiss = onClearError, title = L10n.Polls.commentReportFailed.resolve())
            ImasFormPage(Modifier.weight(1f, fill = false)) {
                ImasCardList(items = reasons, key = { it.wire }) { item ->
                    ImasSelectableRow(
                        title = item.label,
                        isSelected = reason == item.wire,
                        isSingle = true,
                        onClick = { reason = item.wire }
                    )
                }
                ImasButton(
                    title = commentTexts.reportButton,
                    onClick = {
                        isSending = true
                        scope.launch {
                            val ok = vm.report(comment.id, reason)
                            isSending = false
                            if (ok) close()
                        }
                    },
                    role = ImasButtonRole.DESTRUCTIVE,
                    size = ImasButtonSize.LARGE,
                    isLoading = isSending
                )
                ImasNote(commentTexts.reportRule)
            }
        }
    }
}

/**
 * お題の詳細・一覧が持つ [PollCommentsViewModel] (口と非表示の置き場は呼ぶ側が渡す)。
 * 区画と一覧は別々に持つので、[scopeKey] で見分ける。
 */
@Composable
fun rememberPollCommentsViewModel(
    pollId: String,
    api: PollCommenting,
    hideStore: PollCommentHideStoring,
    scopeKey: String = "section",
    entityId: String? = null
): PollCommentsViewModel = viewModel(
    key = "poll_comments_${scopeKey}_${pollId}_${entityId.orEmpty()}",
    factory = viewModelFactory { initializer { PollCommentsViewModel(pollId, api, hideStore, entityId) } }
)
