package com.fugaif.imaslivedb.ui.polls

import com.fugaif.imaslivedb.ui.designsystem.ImasRankNumber
import uniffi.imas_core.PollCommentInline
import android.net.Uri
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.AddCircle
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Image
import androidx.compose.material.icons.filled.ThumbUp
import androidx.compose.material.icons.filled.Visibility
import androidx.compose.material.icons.filled.VisibilityOff
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import kotlinx.coroutines.delay
import androidx.compose.runtime.produceState
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.foundation.clickable
import androidx.compose.foundation.rememberScrollState
import kotlinx.coroutines.launch
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel
import com.fugaif.imaslivedb.data.community.CommunityApi
import com.fugaif.imaslivedb.data.local.VoterAttributesStore
import com.fugaif.imaslivedb.data.model.Song
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.player.AudioPreviewManager
import com.fugaif.imaslivedb.ui.designsystem.ImasBoard
import com.fugaif.imaslivedb.ui.designsystem.ImasBoardCell
import com.fugaif.imaslivedb.ui.designsystem.ImasButton
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonRole
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonSize
import com.fugaif.imaslivedb.ui.designsystem.ImasCard
import com.fugaif.imaslivedb.ui.designsystem.ImasCardList
import com.fugaif.imaslivedb.ui.designsystem.ImasCardListStyle
import com.fugaif.imaslivedb.ui.designsystem.ImasChip
import com.fugaif.imaslivedb.ui.designsystem.ImasConfirmDestructive
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyState
import com.fugaif.imaslivedb.ui.designsystem.ImasErrorAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasEventRow
import com.fugaif.imaslivedb.ui.designsystem.ImasForecastMeasure
import com.fugaif.imaslivedb.ui.designsystem.ImasFullScreenDialog
import com.fugaif.imaslivedb.ui.designsystem.ImasForecastRow
import com.fugaif.imaslivedb.ui.designsystem.ImasIconButton
import com.fugaif.imaslivedb.ui.designsystem.ImasIconButtonStyle
import com.fugaif.imaslivedb.ui.designsystem.ImasLoadingState
import com.fugaif.imaslivedb.ui.designsystem.ImasMetric
import com.fugaif.imaslivedb.ui.designsystem.ImasNote
import com.fugaif.imaslivedb.ui.designsystem.ImasNotice
import com.fugaif.imaslivedb.ui.designsystem.ImasNoticeKind
import com.fugaif.imaslivedb.ui.designsystem.ImasPage
import com.fugaif.imaslivedb.ui.designsystem.ImasPodium
import com.fugaif.imaslivedb.ui.designsystem.ImasPodiumEntry
import com.fugaif.imaslivedb.ui.designsystem.ImasPodiumLayout
import com.fugaif.imaslivedb.ui.designsystem.ImasRankBadge
import com.fugaif.imaslivedb.ui.designsystem.ImasRowDivider
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeader
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeaderStyle
import com.fugaif.imaslivedb.ui.designsystem.ImasShowRow
import com.fugaif.imaslivedb.ui.designsystem.ImasSignInPrompt
import com.fugaif.imaslivedb.ui.designsystem.ImasSubjectPlate
import com.fugaif.imaslivedb.ui.designsystem.ImasSwipe
import com.fugaif.imaslivedb.ui.designsystem.ImasSwipeAction
import com.fugaif.imaslivedb.ui.designsystem.ImasSwipeKind
import com.fugaif.imaslivedb.ui.designsystem.ImasTabs
import com.fugaif.imaslivedb.ui.designsystem.ImasVoteTray
import com.fugaif.imaslivedb.ui.polls.voter.VoterAttributesPromptSheet
import com.fugaif.imaslivedb.ui.components.signInWithFeedback
import com.fugaif.imaslivedb.ui.share.ShareMessage
import com.fugaif.imaslivedb.ui.share.SocialShareChip
import com.fugaif.imaslivedb.ui.share.SocialShare
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasNumeralSize
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import com.fugaif.imaslivedb.i18n.PerLanguage
import uniffi.imas_core.BrandShortName
import uniffi.imas_core.PollBrandEntryInput
import uniffi.imas_core.PollCardTarget
import uniffi.imas_core.PollCommentEntityName
import uniffi.imas_core.PollMyStanding
import uniffi.imas_core.PollSegmentEntryInput
import uniffi.imas_core.PollSegmentRow
import uniffi.imas_core.PollSegmentTab
import uniffi.imas_core.pollBrandBreakdown
import uniffi.imas_core.pollCompetitionRanks
import uniffi.imas_core.pollPairKey
import uniffi.imas_core.pollSegmentView
import uniffi.imas_core.pollRowImprintWithCategory
import uniffi.imas_core.pollTargetMeta
import uniffi.imas_core.sharePayloadPlainText
import uniffi.imas_core.sharePollResultText
import uniffi.imas_core.voteLimitPerTarget
import uniffi.imas_core.votesRemaining
import androidx.compose.material.icons.filled.ThumbDown
import androidx.compose.material.icons.filled.Share
import androidx.compose.material.icons.outlined.ThumbDown
import androidx.compose.material.icons.outlined.ThumbUp
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.sizeIn
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import com.fugaif.imaslivedb.ui.theme.rememberImasHaptics
import androidx.compose.material.icons.automirrored.filled.Undo
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import uniffi.imas_core.PollModerationNoticeKind
import uniffi.imas_core.PollModerationView
import uniffi.imas_core.PollRating
import uniffi.imas_core.pollRatingTexts

/** 切り口のタブ (iOS `PollDetailView.ResultTab`)。 */
private sealed interface ResultTab {
    val label: String

    data object Overall : ResultTab { override val label: String get() = L10n.Polls.detailTabOverall.text() }
    data class Segment(val tab: PollSegmentTab) : ResultTab { override val label: String get() = tab.label }
    data object Brand : ResultTab { override val label: String get() = L10n.Polls.detailTabBrand.text() }
}

/** 選ぶシートが閉じきるのを待つ時間。 */
private const val SHEET_CLOSE_MS = 400L

/**
 * お題詳細・ランキング・投票。iOS PollDetailView の移植。実績バッジのタップ先や、お題一覧カードからの深掘りに使う。
 *
 * 上から: 主役の名札 → 状態・札・説明 → (締切後) 掲示板と表彰台 → 切り口のタブ → ランキング (候補) → 自分の投票のシェア。
 * 開催中は下に投票券の帯を固定する (残りの票・「候補を足す」)。行は右に引いて投票 / 取消 (行の投票ボタンも残す)。
 * 順位を伏せたお題は見出しが「候補」になり、票数と順位を出さない (並びはサーバが返す entity_id の順)。
 * 投票したら見えるお題は、1 票入れると頭に戻って「あなたの投票」(自分の票の順位と票数) とランキングを出し、
 * 全部取り消すと伏せた形に戻る。
 *
 * @param onOpen 主役・候補を開く (詳細画面へ)。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun PollDetailScreen(
    pollId: String,
    onBack: () -> Unit,
    onOpen: (PollDestination) -> Unit = {},
    viewModel: PollDetailViewModel = viewModel()
) {
    val context = LocalContext.current
    val state by viewModel.uiState.collectAsState()
    var picker by remember { mutableStateOf<PollCardTarget?>(null) }
    // 披露の 2 段目 (曲を選んだあとに開く披露の一覧)。
    var performanceSong by remember { mutableStateOf<Song?>(null) }
    // 削除は取り返しがつかないので、ボタンタップ→即実行にせず確認を挟む。
    var showDeleteConfirm by remember { mutableStateOf(false) }
    // 結果の画像をシェアするシート。
    var showResultShare by remember { mutableStateOf(false) }
    var isPreparingInviteShare by remember { mutableStateOf(false) }
    var showVoteShare by remember { mutableStateOf(false) }
    // はじめての投票で 1 度だけ聞くシート。閉じたら pendingVote を続ける。
    var showsVotePrompt by remember { mutableStateOf(false) }
    var pendingVote by remember { mutableStateOf<(() -> Unit)?>(null) }
    var resultTab by remember { mutableIntStateOf(0) }
    // 選ぶシートが閉じきってから属性のシートを出すために溜めておく投票 (重ねて出すと投票が送られない)。
    var deferredVote by remember { mutableStateOf<(() -> Unit)?>(null) }
    val scope = rememberCoroutineScope()
    val authService = remember { AppModule.from(context).authService }
    val authState by authService.state.collectAsState()
    // ひとこと (公開コメント) の区画と、「すべて見る」の一覧 (一覧は並び替えるので別に持つ)。
    val commentModule = remember { AppModule.from(context) }
    val comments = rememberPollCommentsViewModel(pollId, commentModule.pollCommenting, commentModule.pollCommentHideStore)
    val commentVotedNames = remember(state.candidates) { state.candidates.values.map { PollCommentEntityName(it.id, it.title) } }
    val commentEntity: (String) -> PollCommentEntityInfo? = remember(state.candidates) {
        { id -> state.candidates[id]?.let { PollCommentEntityInfo(it.title, seed = (it.face as? PollFace.IdolFace)?.idol?.color, brand = it.brandId) } }
    }
    var showsAllComments by remember { mutableStateOf(false) }
    // 「ほか2件」で開く、投票先で絞った一覧 (投票先の id と名前)。
    var commentFilter by remember { mutableStateOf<Pair<String, String>?>(null) }
    val commentsListOpen = showsAllComments || commentFilter != null
    // 一覧で書いた・消した・隠したものを、詳細の区画と行の下にも出す (一覧は別に読んでいる)。
    var wasShowingAllComments by remember { mutableStateOf(false) }
    LaunchedEffect(commentsListOpen) {
        if (wasShowingAllComments && !commentsListOpen) {
            comments.load(authService.state.value.isSignedIn)
            comments.loadTop()
        }
        wasShowingAllComments = commentsListOpen
    }
    // 投票先ごとの数件 (ランキングの行の下に置く分)。読めていなければ null。
    // 順位を伏せるお題の開催中は、自分のコメント (自分の行の下) だけが入る。
    LaunchedEffect(pollId) { comments.loadTop() }
    val commentsState by comments.state.collectAsState()
    val inlineView = remember(commentsState, authState.isSignedIn) { pollCommentsInline(commentsState, authState.isSignedIn) }
    val inlineComments = inlineView?.items?.associateBy { it.entityId }
    // 投票した直後に、入れた行の真下に欄を開く (投票の取消で外す)。読む前 (null) からの変化は投票と取り違えない。
    val votedIds = state.detail?.entries?.filter { it.mine }?.map { it.entityId }
    var lastVotedIds by remember { mutableStateOf<List<String>?>(null) }
    LaunchedEffect(votedIds) {
        val old = lastVotedIds
        lastVotedIds = votedIds
        if (old == null || votedIds == null) return@LaunchedEffect
        comments.state.value.inlineComposeEntityId?.let { if (it !in votedIds) comments.dropInlineCompose() }
        val added = votedIds.lastOrNull { it !in old } ?: return@LaunchedEffect
        // 投票したら見えるお題は順位を見せるのが先。欄は 1 行の入口のまま置き、キーボードを出さない。
        if (state.detail?.revealsOnVote == true) return@LaunchedEffect
        comments.openInlineCompose(added)
    }
    // 行の真下に欄 (または縮んだ入口) を置く投票先。投票した直後はその行、あとから開いたときは
    // 自分の投票先の先頭の行。もう書いた・書けない人には出さない。
    val composeTarget = if (state.detail?.isActive == true && authState.isSignedIn && commentsState.top != null &&
        commentsState.canComposeInline && votedIds != null
    ) {
        commentsState.inlineComposeEntityId?.takeIf { it in votedIds } ?: votedIds.firstOrNull()
    } else {
        null
    }
    val inlineComment: @Composable (PollCommentInline) -> Unit = { item ->
        PollInlineComment(item, comments, commentEntity) {
            commentFilter = item.entityId to (state.candidates[item.entityId]?.title ?: L10n.Polls.commentVotedFor.text())
        }
    }

    LaunchedEffect(pollId) { viewModel.load(pollId) }
    LaunchedEffect(authState.isSignedIn) { viewModel.reloadForAuthChange() }
    // 投票・取消で書けるか (投票先) が変わるので、自分の分を読み直す。
    LaunchedEffect(authState.isSignedIn, state.detail?.myVoteCount) {
        if (state.detail != null) comments.load(authState.isSignedIn)
    }

    val detail = state.detail
    // 「あなたの投票」にまとめる、自分の票のいまの順位と票数。投票したら見えるお題だけ (締切後も残す)。
    val standings = remember(detail) { detail?.takeIf { it.revealOnVote }?.myStandings().orEmpty() }
    // 票を入れて順位が見えたら、頭の「あなたの投票」まで戻す。読む前 (null) からの変化は投票と取り違えない。
    val pageScroll = rememberScrollState()
    var wasHidden by remember { mutableStateOf<Boolean?>(null) }
    LaunchedEffect(detail?.votesHidden) {
        val opened = wasHidden == true && detail?.votesHidden == false
        wasHidden = detail?.votesHidden
        if (opened && standings.isNotEmpty()) pageScroll.animateScrollTo(0)
    }
    // 削除は作成者本人か管理者だけ (iOS PollDetailView.canDelete と同じ条件)。自分のお題かは
    // サーバ (is_own_poll) が決める。最終判定もサーバ (403) なので、ここは前さばき。
    val canDelete = authState.isAdmin || detail?.isOwnPoll == true
    // Good / Bad・隠したお題の帯・運営の「戻す」 (コアの pollModerationView)。
    val moderation = state.moderation(authState.isAdmin)

    // 区分の結果 (締切後だけ) と、候補のブランド別。タブはこの 2 つから決まる。
    val segmentView = remember(state.segmentsJson, detail?.entries, state.brands) {
        val json = state.segmentsJson
        if (json == null || detail == null) null
        else pollSegmentView(
            json,
            detail.entries.map { PollSegmentEntryInput(it.entityId, it.voteCount.coerceAtLeast(0).toUInt()) },
            state.brands.map { BrandShortName(it.id, it.shortName) }
        )
    }
    val brandSections = remember(detail?.entries, state.candidates, state.brands, state.isVotesHidden) {
        if (detail == null || state.isVotesHidden) emptyList()
        else {
            val input = detail.entries.map { e ->
                // ブランドの引けない候補も brandId "" で全部渡す (全体の順位がずれないように)。
                PollBrandEntryInput(e.entityId, e.voteCount.coerceAtLeast(0).toUInt(), state.candidates[e.entityId]?.brandId.orEmpty())
            }
            pollBrandBreakdown(input, state.brands.sortedBy { it.sortOrder }.map { it.id })
        }
    }
    val resultTabs = remember(segmentView, brandSections) {
        buildList<ResultTab> {
            add(ResultTab.Overall)
            segmentView?.tabs?.forEach { add(ResultTab.Segment(it)) }
            if (brandSections.size >= 2) add(ResultTab.Brand)
        }
    }
    val activeTab = resultTabs.getOrElse(resultTab) { ResultTab.Overall }

    /**
     * はじめての投票で 1 度だけ属性を聞いてから投票を続ける。聞いたかはアカウントの値で見る
     * (別の端末で答えていれば聞かない)。以後は答えた属性がすべての投票に添えられる。
     */
    fun guarded(action: () -> Unit) {
        scope.launch {
            VoterAttributesStore.ensureLoaded(context)
            if (VoterAttributesStore.needsFirstPrompt(context)) {
                pendingVote = action
                showsVotePrompt = true
            } else {
                action()
            }
        }
    }

    /** 選ぶ画面で決めた候補に入れる (もう入れてあれば何もしない)。 */
    fun addCandidate(entityId: String) {
        val d = viewModel.uiState.value.detail ?: return
        if (d.entries.any { it.entityId == entityId && it.mine }) return
        deferredVote = { viewModel.applyPickerSelection(listOf(entityId), unvoteDeselected = false) }
    }

    LaunchedEffect(picker, performanceSong, deferredVote) {
        val action = deferredVote
        if (action != null && picker == null && performanceSong == null) {
            kotlinx.coroutines.delay(SHEET_CLOSE_MS)
            deferredVote = null
            guarded(action)
        }
    }

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(detail?.title ?: "", maxLines = 1, overflow = TextOverflow.Ellipsis) },
                navigationIcon = {
                    IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, L10n.Common.actionBack.resolve()) }
                },
                actions = {
                    // シェアは 1 つの入口。票が見えるお題は画像 (全体 + ブランド別) を選ぶシート、
                    // 票が無い・伏せているお題は本文だけを OS の共有シートへ
                    // (投票した人にだけ見えるお題も、画像にすると誰にでも見えるので締切まで本文だけ)。
                    if (detail != null) {
                        ImasIconButton(
                            icon = Icons.Filled.Share,
                            label = L10n.Polls.share.resolve(),
                            style = ImasIconButtonStyle.PLAIN,
                            isLoading = isPreparingInviteShare,
                            onClick = {
                                if (detail.entries.isNotEmpty() && !state.isVotesHidden && !detail.isInterimSecret) {
                                    showResultShare = true
                                } else if (!isPreparingInviteShare) {
                                    // 誘いはサーバが描いた縦長の画像 (票の状況入り) を本文に添える。
                                    val payload = ShareMessage.pollInvitePayload(detail.id, detail.title, detail.description, detail.endsAtMs, detail.isActive, state.scopeNote)
                                    isPreparingInviteShare = true
                                    scope.launch {
                                        try {
                                            SocialShare.shareSheetWithRemoteImage(context, payload, SocialShare.pollImageUrl(detail.id))
                                        } finally {
                                            isPreparingInviteShare = false
                                        }
                                    }
                                }
                            }
                        )
                    }
                    if (canDelete) {
                        ImasIconButton(
                            icon = Icons.Filled.Delete,
                            label = L10n.Polls.deleteA11y.resolve(),
                            style = ImasIconButtonStyle.PLAIN,
                            isLoading = state.isDeleting,
                            onClick = { showDeleteConfirm = true }
                        )
                    }
                }
            )
        },
        // 開催中は投票券の帯を下に固定する (残りの票・「候補を足す」)。
        bottomBar = {
            val tray = state.tray
            if (detail != null && detail.isActive && authState.isSignedIn && moderation?.votingLocked != true && tray != null) {
                ImasVoteTray(
                    total = tray.total.toInt(),
                    used = tray.used.toInt(),
                    remainingLabel = tray.remainingLabel,
                    isBusy = state.isVoting,
                    message = state.voteError,
                    onAdd = if (tray.canAddCandidate) ({ picker = detail.target }) else null
                )
            }
        }
    ) { padding ->
        if (state.isLoading && detail == null) {
            Box(Modifier.fillMaxSize().padding(padding), contentAlignment = Alignment.Center) {
                ImasLoadingState()
            }
        } else if (detail == null) {
            Box(Modifier.fillMaxSize().padding(padding), contentAlignment = Alignment.Center) {
                ImasEmptyState(icon = Icons.Filled.AddCircle, title = L10n.AppShell.linkFailedTitle.resolve())
            }
        } else {
            val remaining = votesRemaining(detail.myVoteCount.coerceAtLeast(0).toUInt()).toInt()
            val canVote = authState.isSignedIn && detail.isActive

            // 自分の投票のシェア。画像 (私の投票) を先頭に。文字だけのシェア (X / その他) はその下。
            val myVoteNames = detail.entries.filter { it.mine }.mapNotNull { state.candidates[it.entityId]?.title }
            val myVoteShare: @Composable () -> Unit = {
                SocialShareChip(
                    title = L10n.Polls.voteShareTitle.resolve(),
                    payload = ShareMessage.pollVotesPayload(detail.id, detail.title, myVoteNames),
                    leadingItems = { close ->
                        // 画像は自分の票の順位と票数を刷るので、伏せるお題は締切まで出さない (文字のシェアは残す)。
                        if (!state.isVotesHidden && !detail.isInterimSecret) {
                            DropdownMenuItem(
                                text = { Text(L10n.Polls.detailShareImage.resolve()) },
                                leadingIcon = { Icon(Icons.Filled.Image, contentDescription = null) },
                                onClick = { close(); showVoteShare = true }
                            )
                        }
                    }
                )
            }

            ImasPage(modifier = Modifier.fillMaxSize().padding(padding), scrollState = pageScroll) {
                // 隠したお題 (立てた本人・運営) と、Bad を付けたあとの帯。運営には「戻す」。
                moderation?.notice?.let { notice ->
                    ImasNotice(
                        kind = if (notice.kind == PollModerationNoticeKind.HIDDEN) ImasNoticeKind.WARNING else ImasNoticeKind.INFO,
                        title = notice.title,
                        message = notice.message,
                        icon = if (notice.kind == PollModerationNoticeKind.HIDDEN) Icons.Filled.VisibilityOff else Icons.Filled.ThumbDown,
                        actionTitle = if (state.isModerating) null else notice.actionTitle,
                        actionIcon = Icons.AutoMirrored.Filled.Undo,
                        onAction = notice.actionTitle?.let { { viewModel.restore() } }
                    )
                }
                // お題の頭 (主役の名札・状態・候補の範囲・説明・票の合計)。
                Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
                    state.subject?.let { subject ->
                        val kind = detail.subject?.kind
                        ImasSubjectPlate(
                            imprint = L10n.Polls.detailSubject(kind = kind?.let { pollTargetMeta(it.candidateTarget).imprint }.orEmpty()).resolve(),
                            name = subject.title,
                            onClick = subject.destination?.let { dest -> { onOpen(dest) } }
                        ) { PollCandidateFace(subject, size = DS.Size.Face.row) }
                    }
                    // カテゴリの印字 (「SONG · 季節・時間」、一覧の行と同じコアの言葉)。未分類のお題には出さない (iOS と同じ)。
                    if (detail.categoryOption != null) {
                        Text(
                            pollRowImprintWithCategory(pollTargetMeta(detail.target).imprint, detail.target, detail.category),
                            style = ImasTextRole.IMPRINT.style, color = DS.ink3, maxLines = 1
                        )
                    }
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        // 開催中は分まで数える (1 分ごとに書き換える)。
                        val now by produceState(System.currentTimeMillis()) {
                            while (true) {
                                delay(60_000L - value % 60_000L)
                                value = System.currentTimeMillis()
                            }
                        }
                        Text(detail.statusLabel(now, precise = true), style = ImasTextRole.META.style, color = if (detail.isActive) DS.pick else DS.ink3)
                        ScopeBadge(detail)
                    }
                    Row(horizontalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
                        ImasChip(text = pollTargetMeta(detail.target).label)
                        detail.interimNotice?.let { notice ->
                            ImasChip(
                                text = notice.chip,
                                icon = if (notice.isHidden) Icons.Filled.VisibilityOff else Icons.Filled.Visibility
                            )
                        }
                    }
                    // どのブランドに限ったお題かを名前で出す (札は数しか持たない。iOS は同じ所にブランド名を並べる)。
                    if (state.scopeBrandNames.isNotEmpty()) {
                        Text(L10n.Polls.detailScopeBrands(brands = state.scopeBrandNames.joinToString("・")).resolve(), style = ImasTextRole.META.style, color = DS.ink2)
                    }
                    if (!detail.description.isNullOrEmpty()) {
                        Text(detail.description, style = ImasTextRole.BODY.style, color = DS.ink2)
                    }
                    Text(L10n.Polls.detailVotesAndCandidates(votes = detail.totalVotes, candidates = detail.entries.size).resolve(), style = ImasTextRole.META.style, color = DS.ink3)
                    if (moderation != null && (moderation.showsRating || moderation.adminTally != null)) {
                        PollRatingRow(
                            moderation = moderation,
                            enabled = !state.isModerating,
                            onTap = { rating ->
                                if (authState.isSignedIn) viewModel.rate(rating, authState.isAdmin)
                                else scope.launch { authService.signInWithFeedback(context) }
                            }
                        )
                    }
                }

                // 締切後は掲示板と表彰台。
                if (!detail.isActive && detail.entries.isNotEmpty()) {
                    ResultBoard(detail, state, segmentView?.totalVoters, onOpen)
                    // 表彰台は横並びで行の下に置けないので、すぐ下に 1〜3 位のコメントを順に並べる。
                    inlineComments?.let { inline -> PodiumComments(detail, state, inline, inlineComment, onOpen) }
                }

                if (standings.isNotEmpty()) {
                    MyStandingsBlock(
                        standings = standings, voteCount = detail.myVoteCount, state = state, onOpen = onOpen,
                        share = if (myVoteNames.isNotEmpty()) myVoteShare else null
                    )
                }

                if (resultTabs.size > 1) {
                    Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
                        ImasTabs(
                            labels = resultTabs.map { it.label },
                            selection = resultTab.coerceAtMost(resultTabs.size - 1),
                            onSelect = { resultTab = it }
                        )
                        val note = segmentView?.unansweredNote
                        if (activeTab is ResultTab.Segment && note != null) ImasNote(note)
                    }
                }

                when (activeTab) {
                    ResultTab.Overall -> RankingSection(
                        detail = detail, state = state, canVote = canVote, remaining = remaining,
                        onToggle = { entry ->
                            if (state.isVoting) Unit
                            else if (entry.mine) viewModel.unvote(entry.entityId)
                            else guarded { viewModel.vote(entry.entityId) }
                        },
                        onOpen = onOpen,
                        inline = inlineComments,
                        inlineComment = inlineComment,
                        composeTarget = composeTarget,
                        inlineCompose = { id -> PollInlineCompose(comments, id) }
                    )
                    is ResultTab.Segment -> SegmentSections(activeTab.tab, state, onOpen)
                    ResultTab.Brand -> BrandSections(brandSections, state, onOpen)
                }

                if (!authState.isSignedIn) {
                    ImasSignInPrompt(message = L10n.Polls.detailSignIn.resolve(), buttonTitle = L10n.Polls.signInGoogle.resolve())
                }

                // 自分の投票のシェアは締切後も残す (結果が出てからの方が話題になる)。
                // 頭に「あなたの投票」を出しているときは、シェアもそちらに付いている。
                if (standings.isEmpty() && myVoteNames.isNotEmpty()) {
                    Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth()) {
                        Text(L10n.Polls.detailMyVotes(votes = myVoteNames.size, max = voteLimitPerTarget().toInt()).resolve(), style = ImasTextRole.META.style, color = DS.ink3)
                        Spacer(Modifier.weight(1f))
                        myVoteShare()
                    }
                }

                // コメントを行の下に置けているときは、下の区画は出さない。
                // 順位を伏せるお題の開催中だけ、ほかの人のコメントを締切までここにまとめる。
                if (inlineView?.enabled != true) {
                    PollCommentsSection(
                        vm = comments,
                        signedIn = authState.isSignedIn,
                        votedNames = commentVotedNames,
                        entity = commentEntity,
                        onSignIn = { scope.launch { authService.signInWithFeedback(context) } },
                        onSeeAll = { showsAllComments = true },
                        minesUnderRow = commentsState.top != null
                    )
                }
            }
        }
    }
    PollCommentActions(comments, commentEntity)
    if (showsAllComments) {
        ImasFullScreenDialog(onDismissRequest = { showsAllComments = false }) {
            val listVm = rememberPollCommentsViewModel(pollId, commentModule.pollCommenting, commentModule.pollCommentHideStore, scopeKey = "list")
            PollCommentsListScreen(
                vm = listVm,
                signedIn = authState.isSignedIn,
                votedNames = commentVotedNames,
                entity = commentEntity,
                onBack = { showsAllComments = false }
            )
        }
    }
    commentFilter?.let { (entityId, name) ->
        ImasFullScreenDialog(onDismissRequest = { commentFilter = null }) {
            val listVm = rememberPollCommentsViewModel(
                pollId, commentModule.pollCommenting, commentModule.pollCommentHideStore, scopeKey = "list", entityId = entityId
            )
            PollCommentsListScreen(
                vm = listVm,
                signedIn = authState.isSignedIn,
                votedNames = commentVotedNames,
                entity = commentEntity,
                onBack = { commentFilter = null },
                entityName = name
            )
        }
    }

    // 「候補を足す」で開く選ぶ画面。
    val pickerTarget = picker
    if (pickerTarget != null && detail != null) {
        val alreadySelected = detail.entries.filter { it.mine }.map { it.entityId }.toSet()
        val remaining = votesRemaining(detail.myVoteCount.coerceAtLeast(0).toUInt()).toInt()
        // ブランド限定のお題は、どの種類でも候補を許可されたブランドに絞る。
        val restrictedBrandIds = if (detail.candidateScope == CommunityApi.PollCandidateScope.BRAND) detail.scopeBrandIds.toSet() else null
        val close = { picker = null }
        // 選択状態を見せる選択肢 (アイドル・ユニット) は外したものを取り消す。曲は足すだけ (iOS と同じ)。
        fun applyOrdered(ordered: List<String>, unvote: Boolean) {
            close()
            deferredVote = { viewModel.applyPickerSelection(ordered, unvoteDeselected = unvote) }
        }
        when (pickerTarget) {
            PollCardTarget.IDOL -> IdolPollCandidatePicker(
                alreadySelected = alreadySelected, remaining = remaining, restrictedBrandIds = restrictedBrandIds,
                onDismiss = close, onConfirm = { applyOrdered(it, true) }
            )
            PollCardTarget.UNIT -> UnitPollCandidatePicker(
                alreadySelected = alreadySelected, remaining = remaining, restrictedBrandIds = restrictedBrandIds,
                onDismiss = close, onConfirm = { applyOrdered(it, true) }
            )
            PollCardTarget.PAIR -> IdolPollCandidatePicker(
                // ペアは 2 人を選ぶ (候補の id はコアの pollPairKey)。
                alreadySelected = emptySet(), remaining = 2, restrictedBrandIds = restrictedBrandIds,
                exactCount = 2, title = L10n.Polls.pair.resolve(),
                onDismiss = close,
                onConfirm = { ids ->
                    close()
                    if (ids.size == 2) pollPairKey(ids[0], ids[1])?.let { addCandidate(it) }
                }
            )
            PollCardTarget.EVENT -> PollLivePicker(
                PollLivePickerMode.EVENT, onDismiss = close, onPick = { addCandidate(it) },
                restrictedBrandIds = restrictedBrandIds, selectedIds = alreadySelected
            )
            PollCardTarget.SHOW -> PollLivePicker(
                PollLivePickerMode.SHOW, onDismiss = close, onPick = { addCandidate(it) },
                restrictedBrandIds = restrictedBrandIds, selectedIds = alreadySelected
            )
            PollCardTarget.PERFORMANCE -> {
                val module = AppModule.from(context)
                SongPollCandidatePicker(
                    alreadySelected = emptySet(), remaining = 1, restrictedBrandIds = restrictedBrandIds,
                    onDismiss = close,
                    onConfirm = { ids ->
                        close()
                        val id = ids.firstOrNull()
                        if (id != null) {
                            // 曲を選んだら 2 段目 (その曲の披露) を開く。
                            scope.launch { module.songRepository.fetchSong(id)?.let { performanceSong = it } }
                        }
                    }
                )
            }
            PollCardTarget.SONG -> SongPollCandidatePicker(
                alreadySelected = alreadySelected, remaining = remaining, restrictedBrandIds = restrictedBrandIds,
                onDismiss = close, onConfirm = { applyOrdered(it, false) }
            )
        }
    }

    performanceSong?.let { song ->
        PollPerformancePicker(song = song, onDismiss = { performanceSong = null }, onPick = { addCandidate(it) })
    }

    if (showsVotePrompt) {
        VoterAttributesPromptSheet {
            showsVotePrompt = false
            val next = pendingVote
            pendingVote = null
            next?.invoke()
        }
    }

    if (showVoteShare && detail != null) {
        val myVoteNames = detail.entries.filter { it.mine }.mapNotNull { state.candidates[it.entityId]?.title }
        PollVoteShareSheet(
            detail = detail,
            candidates = state.candidates,
            shareText = sharePayloadPlainText(ShareMessage.pollVotesPayload(detail.id, detail.title, myVoteNames)),
            onDismiss = { showVoteShare = false }
        )
    }

    if (showResultShare && detail != null) {
        PollShareSheet(
            detail = detail,
            candidates = state.candidates,
            brands = state.brands,
            // 本文はお題名・立てた人の説明文・タグ (URL は付けない。画像に結果が刷ってある)。
            shareText = sharePollResultText(detail.title, detail.description, state.scopeNote),
            loadComment = { comments.shareComment() },
            // 投稿したかを付けるのは運営だけ、終わったお題だけ。
            setXPosted = if (authState.isAdmin && !detail.isActive) viewModel::setXPosted else null,
            isMarkingXPosted = state.isMarkingXPosted,
            onDismiss = { showResultShare = false }
        )
    }

    ImasConfirmDestructive(
        title = L10n.Polls.deleteConfirm.resolve(),
        message = L10n.Polls.deleteMessage.resolve(),
        isPresented = showDeleteConfirm,
        onDismiss = { showDeleteConfirm = false },
        onConfirm = {
            // 削除できた時だけ戻る。一覧は再表示時の再ロードでこのお題が消える。
            viewModel.delete(onDeleted = onBack)
        },
        actionTitle = L10n.Polls.deleteAction.resolve()
    )

    if (state.moderationError != null) {
        ImasErrorAlert(message = state.moderationError, onDismiss = { viewModel.clearModerationError() }, title = L10n.Polls.errorFailed.resolve())
    }
    if (state.deleteError != null) {
        ImasErrorAlert(message = state.deleteError, onDismiss = { viewModel.clearDeleteError() }, title = L10n.Common.errorTitle.resolve())
    }
}

// MARK: - 掲示板と表彰台 (締切後)

@Composable
private fun ResultBoard(
    detail: CommunityApi.PollDetail,
    state: PollDetailUiState,
    totalVoters: UInt?,
    onOpen: (PollDestination) -> Unit
) {
    val meta = pollTargetMeta(detail.target)
    val deadline = remember(detail.endsAtMs) { detail.deadline }
    // 候補の数・属性を答えた人の割合は出さない (結果を見る人には要らない数)。
    val cells = buildList {
        add(ImasBoardCell(value = detail.totalVotes.coerceAtLeast(detail.entries.sumOf { it.voteCount }).toString(), unit = L10n.Polls.unitVotes.resolve(), label = L10n.Polls.voteNoun.resolve()))
        if (totalVoters != null && totalVoters > 0u) add(ImasBoardCell(value = totalVoters.toString(), unit = L10n.Polls.unitPeople.resolve(), label = L10n.Polls.detailVoters.resolve()))
        add(ImasBoardCell(value = deadline.date, unit = deadline.time, label = L10n.Polls.detailDeadline.resolve()))
    }
    val ranks = pollCompetitionRanks(detail.entries.map { it.voteCount.coerceAtLeast(0).toUInt() })
    val podium = detail.entries.take(3).mapIndexed { index, entry ->
        val c = state.candidates[entry.entityId]
        ImasPodiumEntry(
            id = entry.entityId,
            rank = ranks[index].toInt(),
            title = c?.title ?: L10n.Polls.deleted.resolve(),
            subtitle = L10n.Polls.votes(votes = entry.voteCount).resolve(),
            visual = { if (c != null) PollCandidateFace(c, size = if (index == 0) DS.Size.Face.podiumFirst else DS.Size.Face.podium) },
            onClick = { c?.destination?.let(onOpen) }
        )
    }
    Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gapLoose)) {
        ImasBoard(cells = cells, title = "RESULT", trailing = meta.imprint)
        ImasPodium(entries = podium, layout = ImasPodiumLayout.ROW)
    }
}

/** 締切後の表彰台 (1〜3 位) のコメント。順位と名前の行を立て、その下に置く (iOS `podiumComments`)。 */
@Composable
private fun PodiumComments(
    detail: CommunityApi.PollDetail,
    state: PollDetailUiState,
    inline: Map<String, PollCommentInline>,
    inlineComment: @Composable (PollCommentInline) -> Unit,
    onOpen: (PollDestination) -> Unit
) {
    val ranks = pollCompetitionRanks(detail.entries.map { it.voteCount.coerceAtLeast(0).toUInt() })
    val top = detail.entries.take(3).mapIndexedNotNull { index, entry -> inline[entry.entityId]?.let { Triple(index, entry, it) } }
    if (top.isEmpty()) return
    ImasCardList(style = ImasCardListStyle.PANEL) {
        top.forEachIndexed { i, (index, entry, item) ->
            if (i > 0) ImasRowDivider(inset = DS.Space.rowH)
            val c = state.candidates[entry.entityId]
            Row(
                Modifier
                    .fillMaxWidth()
                    .then(if (c?.destination != null) Modifier.clickable { c?.destination?.let(onOpen) } else Modifier)
                    .padding(horizontal = DS.Space.rowH, vertical = DS.Space.rowVCompact),
                horizontalArrangement = Arrangement.spacedBy(DS.Space.rowGap),
                verticalAlignment = Alignment.CenterVertically
            ) {
                ImasRankNumber(ranks[index].toInt())
                if (c != null) PollCandidateFace(c, size = DS.Size.Face.row)
                Text(c?.title ?: L10n.Polls.deleted.resolve(), style = ImasTextRole.ROW_TITLE.style, color = ImasTextRole.ROW_TITLE.color, maxLines = 1)
            }
            inlineComment(item)
        }
    }
}

// MARK: - あなたの投票

/**
 * 投票したら見えるお題の頭に置く、自分の票の順位と票数 (iOS `myStandingsBlock`)。
 * 候補が 50 を超えるお題でも、下まで探さずに分かる。
 */
@Composable
private fun MyStandingsBlock(
    standings: List<PollMyStanding>,
    voteCount: Int,
    state: PollDetailUiState,
    onOpen: (PollDestination) -> Unit,
    share: (@Composable () -> Unit)?
) {
    Column(verticalArrangement = Arrangement.spacedBy(DS.Space.header)) {
        Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth()) {
            ImasSectionHeader(
                title = L10n.Polls.detailStandings.resolve(),
                count = "$voteCount/${voteLimitPerTarget()}",
                modifier = Modifier.weight(1f),
                style = ImasSectionHeaderStyle.SMALL,
                contentPadding = PaddingValues()
            )
            share?.invoke()
        }
        ImasCard {
            Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gapLoose)) {
                standings.forEach { standing ->
                    val c = state.candidates[standing.entityId]
                    val open = c?.destination
                    Row(
                        Modifier
                            .fillMaxWidth()
                            .then(if (open != null) Modifier.clickable { onOpen(open) } else Modifier),
                        horizontalArrangement = Arrangement.spacedBy(DS.Space.rowGap),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        if (c != null) PollCandidateFace(c, size = DS.Size.Face.row)
                        Text(
                            c?.title ?: L10n.Polls.deleted.resolve(), style = ImasTextRole.ROW_TITLE.style, color = ImasTextRole.ROW_TITLE.color,
                            maxLines = 2, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f)
                        )
                        PollStandingMetrics(standing)
                    }
                }
            }
        }
    }
}

// MARK: - ランキング

@Composable
private fun RankingSection(
    detail: CommunityApi.PollDetail,
    state: PollDetailUiState,
    canVote: Boolean,
    remaining: Int,
    onToggle: (CommunityApi.PollEntry) -> Unit,
    onOpen: (PollDestination) -> Unit,
    inline: Map<String, PollCommentInline>? = null,
    inlineComment: @Composable (PollCommentInline) -> Unit = {},
    // 行の真下に書く欄を置く投票先 (null なら置かない)。欄を置く行には、ほかの人のコメントは置かない。
    composeTarget: String? = null,
    inlineCompose: @Composable (String) -> Unit = {}
) {
    val hidden = state.isVotesHidden
    val active = detail.isActive
    val ranks = pollCompetitionRanks(detail.entries.map { it.voteCount.coerceAtLeast(0).toUInt() })
    val offset = if (active) 0 else 3
    val shown = if (active) detail.entries else detail.entries.drop(3)
    Column {
        if (shown.isNotEmpty() || active) {
            ImasSectionHeader(
                title = if (hidden) L10n.Polls.detailCandidates.resolve() else if (active) L10n.Polls.detailRanking.resolve() else L10n.Polls.detailRankFrom(rank = ranks.getOrNull(offset)?.toInt() ?: 4).resolve(),
                count = if (detail.entries.isEmpty()) null else "${detail.entries.size}${pollTargetMeta(detail.target).countUnit}",
                style = ImasSectionHeaderStyle.SMALL,
                contentPadding = androidx.compose.foundation.layout.PaddingValues(bottom = DS.Space.header)
            )
        }
        if (detail.entries.isEmpty()) {
            ImasEmptyState(icon = Icons.Filled.AddCircle, title = L10n.Polls.detailEmptyTitle.resolve(), message = L10n.Polls.detailEmptyMessage.resolve())
        } else if (shown.isNotEmpty()) {
            ImasCardList(style = ImasCardListStyle.PANEL) {
                shown.forEachIndexed { index, entry ->
                    if (index > 0) ImasRowDivider(inset = DS.Space.rowH)
                    CandidateRow(
                        entry = entry,
                        rank = ranks[index + offset].toInt(),
                        candidate = state.candidates[entry.entityId],
                        hidden = hidden,
                        canVote = canVote,
                        voteDisabled = (!entry.mine && remaining <= 0) || state.isVoting,
                        isVoting = state.isVoting && state.votingEntityId == entry.entityId,
                        onToggle = { onToggle(entry) },
                        onOpen = onOpen
                    )
                    if (entry.entityId == composeTarget) inlineCompose(entry.entityId)
                    else inline?.get(entry.entityId)?.let { item -> inlineComment(item) }
                }
            }
        }
        detail.interimNotice?.listNote?.let { ImasNote(it, Modifier.padding(top = DS.Space.note)) }
    }
}

/** 試聴に使える URL (http/https でホストがあるものだけ)。 */
private fun safeHttp(url: String?): String? {
    if (url.isNullOrEmpty()) return null
    val uri = runCatching { Uri.parse(url) }.getOrNull() ?: return null
    val scheme = uri.scheme?.lowercase()
    return url.takeIf { (scheme == "https" || scheme == "http") && !uri.host.isNullOrEmpty() }
}

private fun songOf(candidate: PollCandidate?): Song? = when (val f = candidate?.face) {
    is PollFace.SongFace -> f.song
    is PollFace.PerformanceFace -> f.song
    else -> null
}

/**
 * ランキング 1 行。曲は試聴・歌唱者副題を持ち、アイドル・ユニット・ペアは顔 (写真か判子) で、
 * ライブ・公演は半券の行で出す。右に引いて投票 / 取消、行の投票ボタンも残す。
 * 投票ボタンだけを無効にし、残票切れでも行自体はいつでも開ける (iOS candidateRow と同じ)。
 */
@Composable
private fun CandidateRow(
    entry: CommunityApi.PollEntry,
    rank: Int,
    candidate: PollCandidate?,
    hidden: Boolean,
    canVote: Boolean,
    voteDisabled: Boolean,
    isVoting: Boolean,
    onToggle: () -> Unit,
    onOpen: (PollDestination) -> Unit
) {
    val open: (() -> Unit)? = candidate?.destination?.let { dest -> { onOpen(dest) } }
    val swipe = if (canVote && !voteDisabled) {
        listOf(
            if (entry.mine) ImasSwipeAction(ImasSwipeKind.UNDO, L10n.Polls.voteUndoShort.resolve(), action = onToggle)
            else ImasSwipeAction(ImasSwipeKind.PREDICT, L10n.Polls.voteNoun.resolve(), action = onToggle)
        )
    } else emptyList()
    ImasSwipe(leading = swipe) {
        when (val face = candidate?.face) {
            is PollFace.EventFace -> ImasEventRow(
                event = face.event, date = face.date, subtitle = candidate.subtitle, onClick = open
            ) { StubVoteLine(entry, rank, hidden, canVote, voteDisabled, isVoting, onToggle) }

            is PollFace.ShowFace -> Box(Modifier.then(if (open != null) Modifier.clickable(onClick = open) else Modifier)) {
                ImasShowRow(
                    date = face.show.date, title = face.show.name, subtitle = candidate.subtitle, brand = candidate.brandId
                ) { StubVoteLine(entry, rank, hidden, canVote, voteDisabled, isVoting, onToggle) }
            }

            else -> ForecastCandidateRow(entry, rank, candidate, hidden, canVote, voteDisabled, isVoting, onToggle, open)
        }
    }
}

@Composable
private fun ForecastCandidateRow(
    entry: CommunityApi.PollEntry,
    rank: Int,
    candidate: PollCandidate?,
    hidden: Boolean,
    canVote: Boolean,
    voteDisabled: Boolean,
    isVoting: Boolean,
    onToggle: () -> Unit,
    open: (() -> Unit)?
) {
    val song = songOf(candidate)
    val previewUrl = safeHttp(song?.previewUrl)
    val playback by AudioPreviewManager.playbackState.collectAsState()
    val isPreviewing = previewUrl != null && song != null && playback.isPlaying(song.id)
    val customLeading: (@Composable () -> Unit)? = when (candidate?.face) {
        is PollFace.IdolFace, is PollFace.UnitFace, is PollFace.PairFace -> ({ PollCandidateFace(candidate, size = DS.Size.Face.row) })
        else -> null
    }
    ImasForecastRow(
        rank = rank,
        title = candidate?.title ?: L10n.Polls.deleted.resolve(),
        measure = if (hidden) ImasForecastMeasure.Hidden else ImasForecastMeasure.Votes(entry.voteCount, share = 0.0),
        subtitle = candidate?.subtitle,
        artworkUrl = song?.artworkUrl,
        brand = song?.brandId,
        previewUrl = previewUrl,
        isPreviewing = isPreviewing,
        onPreviewTap = { if (previewUrl != null && song != null) AudioPreviewManager.togglePreview(previewUrl, song.id) },
        showsProportionLine = false,
        isMine = entry.mine,
        onVote = if (canVote) ({ if (!voteDisabled) onToggle() }) else null,
        voteLabel = L10n.Polls.voteAction.resolve(),
        votedLabel = L10n.Polls.voteDone.resolve(),
        voteAccessibilityLabel = L10n.Polls.voteNoun.resolve(),
        votedAccessibilityLabel = L10n.Polls.voteUndo.resolve(),
        voteDisabled = voteDisabled,
        isVoteLoading = isVoting,
        showsChevron = open != null,
        combineAccessibility = false,
        customLeading = customLeading,
        onClick = open
    )
}

/** 半券の行 (ライブ・公演) の下段: 順位・票数・投票ボタン。 */
@Composable
private fun StubVoteLine(
    entry: CommunityApi.PollEntry,
    rank: Int,
    hidden: Boolean,
    canVote: Boolean,
    disabled: Boolean,
    isVoting: Boolean,
    onToggle: () -> Unit
) {
    Row(horizontalArrangement = Arrangement.spacedBy(DS.Space.gap), verticalAlignment = Alignment.CenterVertically) {
        if (!hidden) {
            ImasRankBadge(rank)
            ImasMetric("${entry.voteCount}", unit = L10n.Polls.unitVotes.resolve(), size = ImasNumeralSize.SMALL, emphasized = rank <= 3)
        }
        Spacer(Modifier.weight(1f))
        if (canVote) {
            ImasButton(
                title = if (entry.mine) L10n.Polls.voteDone.resolve() else L10n.Polls.voteAction.resolve(),
                onClick = { if (!disabled) onToggle() },
                icon = if (entry.mine) Icons.Filled.Check else Icons.Filled.ThumbUp,
                role = if (entry.mine) ImasButtonRole.PRIMARY else ImasButtonRole.SECONDARY,
                size = ImasButtonSize.SMALL,
                isLoading = isVoting,
                enabled = !disabled,
                accessibilityLabel = if (entry.mine) L10n.Polls.voteUndo.resolve() else L10n.Polls.voteNoun.resolve()
            )
        }
    }
}

// MARK: - 切り口

@Composable
private fun SegmentSections(tab: PollSegmentTab, state: PollDetailUiState, onOpen: (PollDestination) -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(DS.Space.section)) {
        tab.sections.forEach { section ->
            Column {
                ImasSectionHeader(
                    title = section.title, count = section.votersLabel, style = ImasSectionHeaderStyle.SMALL,
                    contentPadding = androidx.compose.foundation.layout.PaddingValues(bottom = DS.Space.header)
                )
                val note = section.hiddenNote
                if (note != null) ImasNote(note)
                else ResultRows(section.rows, state, onOpen)
            }
        }
    }
}

@Composable
private fun BrandSections(
    sections: List<uniffi.imas_core.PollBrandSection>,
    state: PollDetailUiState,
    onOpen: (PollDestination) -> Unit
) {
    val brandsById = state.brands.associateBy { it.id }
    Column(verticalArrangement = Arrangement.spacedBy(DS.Space.section)) {
        sections.forEach { section ->
            Column {
                ImasSectionHeader(
                    title = brandsById[section.brandId]?.shortName ?: section.brandId, style = ImasSectionHeaderStyle.SMALL,
                    contentPadding = androidx.compose.foundation.layout.PaddingValues(bottom = DS.Space.header)
                )
                ResultRows(section.rows, state, onOpen)
            }
        }
    }
}

/** 区分・ブランド別の行 (投票はしない。全体と順位が違えば「全体では N 位」)。 */
@Composable
private fun ResultRows(rows: List<PollSegmentRow>, state: PollDetailUiState, onOpen: (PollDestination) -> Unit) {
    ImasCardList(style = ImasCardListStyle.PANEL) {
        rows.forEachIndexed { index, row ->
            if (index > 0) ImasRowDivider(inset = DS.Space.rowH)
            val candidate = state.candidates[row.entityId]
            val song = songOf(candidate)
            val open: (() -> Unit)? = candidate?.destination?.let { dest -> { onOpen(dest) } }
            ImasForecastRow(
                rank = row.rank.toInt(),
                title = candidate?.title ?: L10n.Polls.deleted.resolve(),
                measure = ImasForecastMeasure.Votes(row.voteCount.toInt(), share = 0.0),
                subtitle = row.overallNote ?: candidate?.subtitle,
                artworkUrl = song?.artworkUrl,
                brand = song?.brandId,
                showsProportionLine = false,
                showsChevron = open != null,
                customLeading = if (candidate != null && song == null) ({ PollCandidateFace(candidate, size = DS.Size.Face.row) }) else null,
                onClick = open
            )
        }
    }
}

private val ratingTexts get() = ratingTextsByLanguage.value
private val ratingTextsByLanguage = PerLanguage { pollRatingTexts() }

/** 頭の下の Good / Bad (数は出さない)。運営にだけ件数の一行 (iOS `PollDetailView.ratingRow`)。 */
@Composable
private fun PollRatingRow(moderation: PollModerationView, enabled: Boolean, onTap: (PollRating) -> Unit) {
    Row(horizontalArrangement = Arrangement.spacedBy(DS.Space.gap), verticalAlignment = Alignment.CenterVertically) {
        if (moderation.showsRating) {
            val good = moderation.rating == PollRating.GOOD
            val bad = moderation.rating == PollRating.BAD
            PollRatingButton(
                label = ratingTexts.goodLabel,
                a11y = if (good) ratingTexts.goodSelectedLabel else ratingTexts.goodActionLabel,
                icon = if (good) Icons.Filled.ThumbUp else Icons.Outlined.ThumbUp,
                tint = if (good) DS.pick else DS.ink3,
                isOn = good,
                enabled = enabled,
                onClick = { onTap(PollRating.GOOD) }
            )
            PollRatingButton(
                label = ratingTexts.badLabel,
                a11y = if (bad) ratingTexts.badSelectedLabel else ratingTexts.badActionLabel,
                icon = if (bad) Icons.Filled.ThumbDown else Icons.Outlined.ThumbDown,
                tint = if (bad) DS.ink else DS.ink3,
                isOn = bad,
                enabled = enabled,
                onClick = { onTap(PollRating.BAD) }
            )
        }
        moderation.adminTally?.let { Text(it, style = ImasTextRole.IMPRINT.style, color = DS.ink3) }
    }
}

/** 親指の記号と言葉。付けたら塗る (Good は担当色、Bad は墨)。 */
@Composable
private fun PollRatingButton(
    label: String,
    a11y: String,
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    tint: androidx.compose.ui.graphics.Color,
    isOn: Boolean,
    enabled: Boolean,
    onClick: () -> Unit
) {
    val haptics = rememberImasHaptics()
    var last by remember { mutableStateOf(isOn) }
    LaunchedEffect(isOn) {
        if (isOn != last) {
            last = isOn
            haptics.impactLight()
        }
    }
    Row(
        Modifier
            .sizeIn(minWidth = DS.Size.touch, minHeight = DS.Size.chip)
            .clearAndSetSemantics { contentDescription = a11y }
            .clickable(enabled = enabled, role = Role.Button, onClick = onClick),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(DS.sp2)
    ) {
        Icon(icon, contentDescription = null, tint = tint, modifier = Modifier.size(18.dp))
        Text(label, style = ImasTextRole.CHIP.style, color = tint)
    }
}
