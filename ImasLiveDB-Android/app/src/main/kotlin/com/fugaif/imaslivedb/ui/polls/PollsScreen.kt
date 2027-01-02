package com.fugaif.imaslivedb.ui.polls

import com.fugaif.imaslivedb.ui.settings.BackOrMeButton
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.CropSquare
import androidx.compose.material.icons.filled.ErrorOutline
import androidx.compose.material.icons.filled.HowToVote
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.lifecycle.compose.LifecycleEventEffect
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import androidx.compose.runtime.LaunchedEffect
import com.fugaif.imaslivedb.data.community.CommunityApi
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.ui.designsystem.ImasContentState
import com.fugaif.imaslivedb.ui.designsystem.ImasDateHeader
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyState
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyStateKind
import com.fugaif.imaslivedb.ui.designsystem.ImasInlineLoading
import com.fugaif.imaslivedb.ui.designsystem.BANNER_RATIO
import com.fugaif.imaslivedb.ui.designsystem.ImasEventBanner
import com.fugaif.imaslivedb.ui.designsystem.ImasHeaderFilterMenu
import com.fugaif.imaslivedb.ui.designsystem.ImasHeaderMenuItem
import com.fugaif.imaslivedb.ui.designsystem.ImasHeaderMenuSection
import com.fugaif.imaslivedb.ui.designsystem.ImasIconTileTone
import com.fugaif.imaslivedb.ui.designsystem.ImasListSummary
import com.fugaif.imaslivedb.ui.designsystem.ImasMetric
import com.fugaif.imaslivedb.ui.designsystem.ImasNote
import com.fugaif.imaslivedb.ui.designsystem.ImasRow
import com.fugaif.imaslivedb.ui.designsystem.ImasRowLeading
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeader
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeaderStyle
import com.fugaif.imaslivedb.ui.designsystem.ImasSegmented
import com.fugaif.imaslivedb.ui.designsystem.ImasRowPosition
import com.fugaif.imaslivedb.ui.designsystem.ImasRowTrailing
import com.fugaif.imaslivedb.ui.designsystem.ImasSignInPrompt
import com.fugaif.imaslivedb.ui.designsystem.ImasSkeletonKind
import com.fugaif.imaslivedb.ui.designsystem.ImasStateContainer
import com.fugaif.imaslivedb.ui.designsystem.ImasTabs
import com.fugaif.imaslivedb.ui.designsystem.ImasToolbarButton
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasNumeralSize
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import com.fugaif.imaslivedb.ui.theme.imasRowPress
import com.fugaif.imaslivedb.ui.share.ShareMessage
import com.fugaif.imaslivedb.ui.share.SocialShare
import com.fugaif.imaslivedb.ui.share.SocialShareIconButton
import uniffi.imas_core.PollCardTarget
import uniffi.imas_core.PollFeed
import uniffi.imas_core.pollDeadlineBadge
import uniffi.imas_core.pollRecentVotersLabel
import uniffi.imas_core.pollRowImprint
import uniffi.imas_core.pollRowImprintWithCategory
import uniffi.imas_core.pollTargetMeta
import uniffi.imas_core.pollTargetsInOrder
import uniffi.imas_core.relativeTime

/** 投票・予想。Worker D1 のポールを表示し、選択肢に投票できる (端末ベース)。 */
@OptIn(ExperimentalMaterial3Api::class, ExperimentalFoundationApi::class)
@Composable
fun PollsScreen(
    onBack: (() -> Unit)?,
    onPollClick: (String) -> Unit = {},
    viewModel: PollsViewModel = viewModel()
) {
    val state by viewModel.uiState.collectAsState()
    var showCreateSheet by remember { mutableStateOf(false) }

    val context = LocalContext.current
    val authService = remember { AppModule.from(context).authService }
    val authState by authService.state.collectAsState()

    // 運営でなくなったら、メニューから消える絞り込みを残さない。
    LaunchedEffect(authState.isAdmin) { if (!authState.isAdmin) viewModel.setXPostFilter(PollXPostFilter.ALL) }

    // 詳細でお題を削除したり投票したりして戻ってきた時に一覧を追従させる
    // (この画面はバックスタックに残るので、composable の初回起動だけでは古いままになる)。
    LifecycleEventEffect(Lifecycle.Event.ON_RESUME) { viewModel.refresh() }

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(L10n.Polls.listScreenTitle.resolve()) },
                navigationIcon = { BackOrMeButton(onBack) },
                actions = {
                    // 作成はログイン必須 (サーバが 401 を返す)。未ログインでは押せるボタンを出さない。
                    if (authState.isSignedIn) {
                        ImasToolbarButton(icon = Icons.Filled.Add, label = L10n.Polls.listCreate.resolve(), onClick = { showCreateSheet = true })
                    }
                }
            )
        }
    ) { padding ->
        Column(Modifier.fillMaxSize().padding(padding)) {
            ImasTabs(
                labels = listOf(L10n.Polls.listTabActive.resolve(), L10n.Polls.listTabEnded.resolve()),
                selection = if (state.showActive) 0 else 1,
                onSelect = { viewModel.setShowActive(it == 0) },
                modifier = Modifier.padding(horizontal = DS.Space.screen)
            )
            // カテゴリで絞って 0 件になっても、切り替えと絞り込みは出したままにする。
            val isEmpty = if (state.showActive) state.cards.isEmpty() && state.categoryFilter == null else state.pastSections.isEmpty()
            val uiContentState = when {
                state.isLoading -> ImasContentState.Loading
                isEmpty -> ImasContentState.Empty
                else -> ImasContentState.Loaded
            }
            if (uiContentState == ImasContentState.Loaded && !state.showActive) {
                // 終了タブの件数 / 並び替え。並びはその場のメニューで切り替える (曲一覧と同じ部品)。
                // 月ごとに読むので件数はサーバの総数。取れなかったときは読んだ件数で、
                // まだ続きがあれば「件以上」にする (読んだ分を総数のように見せない)。
                val (count, isPartial) = state.pastTotal
                ImasListSummary(
                    count = count,
                    unit = if (isPartial) L10n.Polls.unitItemsOrMore.resolve() else L10n.Polls.unitItems.resolve(),
                    sortOptions = CommunityApi.PollSortKey.pastOptions,
                    sortSelection = state.sort.key,
                    onSortChange = viewModel::setPastSortKey,
                    sortLabel = { it.label },
                    sortAscending = state.sort.ascending,
                    onSortAscendingChange = viewModel::setPastSortAscending
                )
            }
            ImasStateContainer(
                state = uiContentState,
                modifier = Modifier.fillMaxSize(),
                skeleton = ImasSkeletonKind.List(),
                empty = {
                    Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                        // 一覧が出せない理由は「まだ無い」と「取れなかった」で違うので出し分ける。
                        if (state.loadError != null) {
                            ImasEmptyState(Icons.Filled.ErrorOutline, L10n.AppShell.linkFailedTitle.resolve(), state.loadError)
                        } else {
                            ImasEmptyState(
                                Icons.Filled.HowToVote,
                                if (state.showActive) L10n.Polls.listEmptyActiveTitle.resolve() else L10n.Polls.listEmptyEndedTitle.resolve(),
                                if (state.showActive) L10n.Polls.listEmptyActiveMessage.resolve() else null
                            )
                        }
                    }
                }
            ) {
                val listState = rememberLazyListState()
                // 並びを変えたら先頭から読み直すので、見る位置も先頭へ戻す (途中に居残ると何順か分からなくなる)。
                // 詳細から戻って画面に入り直したときは戻さない (見ていた位置を保つ) ので、最後に戻した並びを覚えておく。
                // 開催中は、切り替えが上に貼り付くまで流していたときだけ、切り替えの下から見せる。
                val picks = state.filtered(state.pickCards)
                val feedIndex = (if (authState.isSignedIn) 0 else 1) + (if (picks.isEmpty()) 0 else picks.size + 2)
                val sortKey = "${state.showActive}:${if (state.showActive) state.shownFeed.name else state.sort.query}"
                var scrolledFor by rememberSaveable { mutableStateOf(sortKey) }
                LaunchedEffect(sortKey) {
                    if (scrolledFor != sortKey) {
                        scrolledFor = sortKey
                        if (!state.showActive) listState.scrollToItem(0)
                        else if (listState.firstVisibleItemIndex > feedIndex) listState.scrollToItem(feedIndex)
                    }
                }
                LazyColumn(modifier = Modifier.fillMaxSize(), state = listState) {
                    if (!authState.isSignedIn) {
                        item {
                            ImasSignInPrompt(
                                message = L10n.Polls.detailSignIn.resolve(),
                                buttonTitle = L10n.Polls.signInGoogle.resolve(),
                                modifier = Modifier.padding(DS.Space.screen)
                            )
                        }
                    }
                    if (state.showActive) {
                        // 担当のお題 (担当アイドル・担当のユニットが主役の開催中のお題)。
                        if (picks.isNotEmpty()) {
                            item(key = "picks-header") {
                                ImasSectionHeader(
                                    title = L10n.Polls.listMyPick.resolve(), count = "${picks.size}", style = ImasSectionHeaderStyle.SMALL,
                                    contentPadding = PaddingValues(horizontal = DS.Space.rowH, vertical = DS.Space.header)
                                )
                            }
                            itemsIndexed(picks, key = { _, c -> "pick-${c.poll.id}" }) { idx, card ->
                                PollRow(
                                    card = card,
                                    onClick = { onPollClick(card.poll.id) },
                                    position = if (idx == 0) ImasRowPosition.FIRST else ImasRowPosition.FOLLOWING
                                )
                            }
                            item(key = "picks-gap") { Spacer(Modifier.height(DS.Space.section)) }
                        }
                        // 並びの切り替え。スクロールしても上に残す (下の行が透けないよう地の色を敷く)。
                        stickyHeader(key = "feed") {
                            ImasSegmented(
                                labels = state.feedOptions.map { it.label },
                                selection = state.feedOptions.indexOfFirst { it.feed == state.feed },
                                onSelect = { viewModel.setFeed(state.feedOptions[it].feed) },
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .background(DS.bg)
                                    .padding(horizontal = DS.Space.screen, vertical = DS.Space.gapTight)
                            )
                        }
                        val now = System.currentTimeMillis()
                        item(key = "active-summary") {
                            ActiveSummary(state, now, viewModel::setKindFilter, viewModel::setCategoryFilter)
                        }
                        val shown = state.filtered(state.cards)
                        val rows = { cards: List<PollCard> ->
                            val ranks = state.ranks(cards)
                            itemsIndexed(cards, key = { _, c -> c.poll.id }) { idx, card ->
                                PollRow(
                                    card = card,
                                    onClick = { onPollClick(card.poll.id) },
                                    position = if (idx == 0) ImasRowPosition.FIRST else ImasRowPosition.FOLLOWING,
                                    feed = state.shownFeed,
                                    rank = ranks[card.poll.id]
                                )
                            }
                        }
                        if (shown.isEmpty()) {
                            if (!state.hasMoreActive) {
                                item(key = "active-empty") { ImasEmptyState(Icons.Filled.HowToVote, L10n.Polls.listEmptyActiveTitle.resolve()) }
                            }
                        } else if (state.shownFeed == PollFeed.ENDING_TODAY) {
                            // 今日 (次の朝 4 時まで) のぶんの下に、明日以降を締切の近い順で続ける。
                            val (today, later) = state.splitByToday(shown, now)
                            if (today.isEmpty()) {
                                item(key = "today-empty") {
                                    ImasNote(L10n.Polls.listEmptyToday.resolve(), Modifier.padding(horizontal = DS.Space.rowH))
                                }
                            } else {
                                rows(today)
                            }
                            if (later.isNotEmpty()) {
                                item(key = "later-header") {
                                    ImasSectionHeader(
                                        title = L10n.Polls.listLater.resolve(), style = ImasSectionHeaderStyle.SMALL,
                                        modifier = Modifier.padding(top = DS.Space.section),
                                        contentPadding = PaddingValues(horizontal = DS.Space.rowH, vertical = DS.Space.header)
                                    )
                                }
                                rows(later)
                            }
                        } else {
                            rows(shown)
                        }
                        // 開催中は 20 件ずつ。末尾まで来たら次のページを読む (終了タブの月送りと同じ形)。
                        if (state.hasMoreActive) {
                            item(key = "load-more-active") {
                                LaunchedEffect(state.cards.size) { viewModel.loadMoreActive() }
                                ImasInlineLoading(modifier = Modifier.fillMaxWidth())
                            }
                        }
                    } else {
                        // 終了したお題は締切の月 (日本時間) ごとに区切り、末尾まで来たら 1 か月古い月を読む。
                        item(key = "past-header") {
                            // 結果を X に投稿したかの絞り込みは運営だけ。
                            ListHeader(
                                L10n.Polls.listEnded.resolve(), state, viewModel::setKindFilter, viewModel::setCategoryFilter,
                                onXPost = if (authState.isAdmin) viewModel::setXPostFilter else null
                            )
                        }
                        val sections = state.visiblePastSections
                        if (sections.isEmpty() && !state.hasMorePast) {
                            item(key = "past-empty") {
                                ImasEmptyState(Icons.Filled.HowToVote, L10n.Polls.listEmptyEndedTitle.resolve())
                            }
                        }
                        sections.forEach { section ->
                            val (count, isPartial) = state.pastCount(section)
                            item(key = "month-${section.month.month}") {
                                ImasDateHeader(
                                    big = section.month.label,
                                    imprint = (if (isPartial) L10n.Polls.listMonthCountOrMore(count = count) else L10n.Polls.listMonthCount(count = count)).resolve(),
                                    isPast = true,
                                    modifier = Modifier.padding(horizontal = DS.Space.screen)
                                )
                            }
                            itemsIndexed(state.visibleCards(section), key = { _, c -> c.poll.id }) { idx, card ->
                                PollRow(
                                    card = card,
                                    onClick = { onPollClick(card.poll.id) },
                                    position = if (idx == 0) ImasRowPosition.FIRST else ImasRowPosition.FOLLOWING
                                )
                            }
                        }
                        if (state.hasMorePast && state.loadError != null) {
                            // 短い一覧では続きを読む印が出直さないので、読めなかったら押して読み直せるようにする。
                            item(key = "past-retry") {
                                ImasEmptyState(
                                    Icons.Filled.ErrorOutline, state.loadError.orEmpty(),
                                    actionTitle = L10n.Common.actionRetry.resolve(), onAction = viewModel::retryPast
                                )
                            }
                        } else if (state.hasMorePast) {
                            item(key = "load-more-past") {
                                LaunchedEffect(state.pastProgress) { viewModel.loadMorePast() }
                                ImasInlineLoading(modifier = Modifier.fillMaxWidth())
                            }
                        }
                    }
                }
            }
        }
    }

    if (showCreateSheet) {
        PollCreateSheet(
            onDismiss = { showCreateSheet = false },
            onCreated = { viewModel.insertCreated(it) }
        )
    }
}

/** 切り替えの下の行: 左に件数、右に種類とカテゴリの絞り込み (4 つの並びすべてに効く)。 */
@Composable
private fun ActiveSummary(
    state: PollsUiState,
    nowMs: Long,
    onKind: (PollCardTarget?) -> Unit,
    onCategory: (String?) -> Unit
) {
    val (count, isPartial) = state.activeCount(nowMs)
    Row(
        Modifier.fillMaxWidth().padding(start = DS.Space.rowH, end = DS.Space.gapTight),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Box(Modifier.weight(1f)) {
            ImasMetric("$count", unit = if (isPartial) L10n.Polls.unitItemsOrMore.resolve() else L10n.Polls.unitItems.resolve(), size = ImasNumeralSize.SMALL)
        }
        PollFilterMenu(state, onKind, onCategory)
    }
}

/** 終了タブの見出しと絞り込み。 */
@Composable
private fun ListHeader(
    title: String,
    state: PollsUiState,
    onKind: (PollCardTarget?) -> Unit,
    onCategory: (String?) -> Unit,
    onXPost: ((PollXPostFilter) -> Unit)?
) {
    Row(
        Modifier.fillMaxWidth().padding(start = DS.Space.rowH, end = DS.Space.gapTight),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Box(Modifier.weight(1f)) {
            ImasSectionHeader(
                title = title, style = ImasSectionHeaderStyle.SMALL,
                contentPadding = PaddingValues(vertical = DS.Space.header)
            )
        }
        PollFilterMenu(state, onKind, onCategory, title = state.pastFilterLabel, onXPost = onXPost)
    }
}

/** 種類 (端末で絞る) とカテゴリ (サーバで絞る) の絞り込み。[onXPost] を渡すと、結果を X に投稿したかも選べる。 */
@Composable
private fun PollFilterMenu(
    state: PollsUiState,
    onKind: (PollCardTarget?) -> Unit,
    onCategory: (String?) -> Unit,
    title: String = state.filterLabel,
    onXPost: ((PollXPostFilter) -> Unit)? = null
) {
    val xPost = onXPost?.let { select ->
        ImasHeaderMenuSection(
            L10n.Polls.listXPost.resolve(),
            PollXPostFilter.entries.map { ImasHeaderMenuItem(it.label.resolve(), state.xPostFilter == it) { select(it) } }
        )
    }
    val groups = state.categoryGroups
    val categoryItem = { wire: String?, label: String ->
        ImasHeaderMenuItem(label, state.categoryFilter == wire) { onCategory(wire) }
    }
    val kinds = ImasHeaderMenuSection(
        L10n.Polls.listKind.resolve(),
        (listOf<PollCardTarget?>(null) + pollTargetsInOrder()).map { kind ->
            ImasHeaderMenuItem(kind?.let { pollTargetMeta(it).label } ?: L10n.Polls.listKindAll.resolve(), state.kindFilter == kind) { onKind(kind) }
        }
    )
    // 種類を選んでいなければ、アイドル系・曲系の組をその組の種類の名前を見出しにして分ける。
    val categories = if (groups.size == 1) {
        listOf(ImasHeaderMenuSection(L10n.Polls.category.resolve(), listOf(categoryItem(null, L10n.Polls.listCategoryAll.resolve())) +
            groups.first().options.map { categoryItem(it.wire, it.label) }))
    } else {
        listOf(ImasHeaderMenuSection(L10n.Polls.category.resolve(), listOf(categoryItem(null, L10n.Polls.listCategoryAll.resolve())))) +
            groups.map { g -> ImasHeaderMenuSection(g.title, g.options.map { categoryItem(it.wire, it.label) }) }
    }
    ImasHeaderFilterMenu(title = title, sections = listOfNotNull(xPost, kinds) + categories)
}

/**
 * 一覧の 1 行 (要約だけ)。題・状態・票の合計・候補の範囲・いまの 1 位を出し、押すと詳細へ。
 * 候補ごとの票と投票は詳細画面で行う (iOS の PollRowView と同じ役割)。
 *
 * 題の上に種類の印字 (主役があれば「SONG · 花海咲季のお題」、文言はコアの `pollRowImprint`)。
 * 顔は主役 (アイドルの写真か判子・ユニットの顔・曲のジャケ・ライブは記号)、主役が無ければ 1 位、
 * まだ票が無いなら種類の記号。締切まで順位を伏せるお題は 1 位の代わりに、投票する前は選べる候補を 3 つ重ね、
 * 投票した後は自分が最初に入れた候補を出す (どちらも順位の手がかりにならない)。
 */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun PollRow(
    card: PollCard,
    onClick: () -> Unit,
    position: ImasRowPosition,
    showsShare: Boolean = true,
    /** 開催中の一覧の並び。急上昇は「2日で14人」、新着は「7時間前」、本日締切は締切の時刻を添える。 */
    feed: PollFeed? = null,
    /** ランキングの順位。 */
    rank: Int? = null,
    /** 作成画面の見本で種類が未選択のとき、印字をこの文に差し替え、記号も種類のものを出さない。 */
    placeholderImprint: String? = null
) {
    val poll = card.poll
    val context = LocalContext.current
    val resolver = remember { PollCandidateResolver(AppModule.from(context)) }
    val subject by produceState<PollCandidate?>(null, poll.id, poll.subjectType, poll.subjectId) {
        value = poll.subject?.let { runCatching { resolver.resolveSubject(it) }.getOrNull() }
    }
    val top by produceState<PollCandidate?>(null, poll.id, poll.topEntityId) {
        value = poll.topEntityId?.let { id -> runCatching { resolver.resolve(listOf(id), poll.target)[id] }.getOrNull() }
    }
    // ブランド限定のお題の終了後のシェア文 (「お題「…」の結果が出ました！（シャイニーカラーズ限定）」) に使う注釈。
    val scopeNote by produceState<String?>(null, poll.id, poll.candidateScope, poll.isActive) {
        if (showsShare && !poll.isActive && poll.candidateScope == CommunityApi.PollCandidateScope.BRAND) {
            val brands = runCatching { AppModule.from(context).statsRepository.fetchBrands() }.getOrDefault(emptyList())
            value = ShareMessage.pollScopeNote(poll.title, poll.scopeBrandIds, brands)
        }
    }
    // 順位を伏せたお題の絵 (自分が最初に入れた候補か、選べる候補 3 つ)。引けるまで null。
    val hiddenFaces by produceState<List<PollCandidate>?>(
        null, poll.id, poll.hidesRanking, poll.myFirstEntityId, poll.targetType, poll.candidateScope, poll.scopeBrandIds, poll.scopeEntityIds
    ) {
        value = if (!poll.hidesRanking) null else runCatching {
            poll.myFirstEntityId?.let { id -> resolver.resolve(listOf(id), poll.target)[id] }?.let { listOf(it) }
                ?: resolver.choiceFaces(poll)
        }.getOrDefault(emptyList())
    }
    // 自分の票の絵は 1 つだけの顔として出す (候補が 1 つしか無いときも同じ)。
    val face = subject ?: if (poll.hidesRanking) hiddenFaces?.singleOrNull() else top
    val leading: ImasRowLeading = if (placeholderImprint != null) {
        ImasRowLeading.Icon(Icons.Filled.CropSquare, tone = ImasIconTileTone.THEMED, seed = "placeholder")
    } else if (face == null && poll.hidesRanking && hiddenFaces?.isEmpty() != true) {
        // 引けるまでは絵の幅だけ空けておく (記号から絵に替わると題の頭が動く)。
        ImasRowLeading.Custom(width = DS.Size.Face.stack) { PollChoiceFaces(hiddenFaces.orEmpty()) }
    } else when (val f = face?.face) {
        null -> ImasRowLeading.Icon(pollTargetIcon(poll.target), tone = ImasIconTileTone.THEMED, seed = poll.targetType)
        is PollFace.SongFace -> ImasRowLeading.Artwork(f.song.title, brand = f.song.brandId, imageUrl = f.song.artworkUrl)
        else -> {
            // バナーを取り込んであるライブは、ほかの行の絵と同じ高さでバナーを出す。
            val bannerStore = remember { AppModule.from(context).eventBannerStore }
            val banners by bannerStore.state.collectAsState()
            val banner = (f as? PollFace.EventFace)?.event?.id?.takeIf { it in banners.entries }?.let { bannerStore.bannerFile(it) }
            if (banner != null) ImasRowLeading.Custom(width = DS.Size.Face.row * BANNER_RATIO) { ImasEventBanner(banner, cornerRadius = 5.dp) }
            else ImasRowLeading.Custom(width = DS.Size.Face.row) { PollCandidateFace(face, size = DS.Size.Face.row) }
        }
    }
    ImasRow(
        title = poll.title,
        // 前は行数制限なし (利用者が付けたお題名を途中で切らない)。
        titleLineLimit = Int.MAX_VALUE,
        modifier = Modifier.fillMaxWidth().imasRowPress(onClick = onClick),
        position = position,
        leading = leading,
        rank = rank,
        eyebrow = placeholderImprint ?: pollRowImprintWithCategory(pollRowImprint(poll.target, subject?.title), poll.target, poll.category),
        trailing = if (showsShare) ImasRowTrailing.Custom {
            SocialShareIconButton(
                payload = ShareMessage.pollInvitePayload(poll.id, poll.title, poll.description, poll.endsAtMs, poll.isActive, scopeNote),
                contentDescription = L10n.Polls.shareThisA11y.resolve(),
                imageUrl = SocialShare.pollImageUrl(poll.id)
            )
        } else ImasRowTrailing.None
    ) {
        // 言葉が増える並びでも切れないよう、入りきらないぶんは次の行へ送る。
        FlowRow(verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight)) {
            val centered = Modifier.align(Alignment.CenterVertically)
            val now = System.currentTimeMillis()
            // 自分が入れたお題か。先頭に置いて、一覧を流し見しても入れたかどうかが拾えるように。
            MyVoteBadge(poll, centered)
            XPostedBadge(poll, centered)
            Text(
                // 「本日締切」の並びでは時刻まで (「14:40 締切」「明日 14:40 締切」)。
                if (feed == PollFeed.ENDING_TODAY && poll.isActive) pollDeadlineBadge(poll.endsAtMs, now) else poll.statusLabel,
                style = ImasTextRole.META.style, color = if (poll.isActive) DS.pick else DS.ink3, modifier = centered
            )
            if (poll.totalVotes > 0) {
                Text(L10n.Polls.listTotalVotesPlain(n = poll.totalVotes).resolve(), style = ImasTextRole.META.style, color = DS.ink3, modifier = centered.padding(start = DS.Space.gap))
            }
            // 並びの理由になる言葉。急上昇は伸び、新着は作った時刻。
            when (feed) {
                PollFeed.HOT -> pollRecentVotersLabel(poll.recentVoters?.coerceAtLeast(0)?.toUInt())
                PollFeed.NEW -> poll.createdAtMs?.let { relativeTime(it, now) }
                else -> null
            }?.let {
                Text(
                    it, style = ImasTextRole.META.style, color = if (feed == PollFeed.HOT) DS.ink2 else DS.ink3,
                    fontWeight = if (feed == PollFeed.HOT) FontWeight.SemiBold else null,
                    modifier = centered.padding(start = DS.Space.gap)
                )
            }
            ScopeBadge(poll, centered)
        }
        // 終わったお題は確定した 1 位なので名前と票数を出す (殿堂の代わり。古いサーバは票数を返さないので名前だけ)。
        if (!poll.isActive) {
            (top?.title ?: card.topEntityName)?.let { name ->
                val votes = poll.topVoteCount
                val line = if (votes != null) L10n.Polls.listWinnerVotes(name = name, votes = votes).resolve() else L10n.Polls.listWinner(name = name).resolve()
                Text(line, style = ImasTextRole.ROW_SUBTITLE.style, color = DS.ink2, maxLines = 1)
            }
        } else {
            card.topEntityName?.let { name ->
                if (!poll.hideInterim) Text(L10n.Polls.listWinner(name = name).resolve(), style = ImasTextRole.ROW_SUBTITLE.style, color = DS.ink2, maxLines = 1)
            }
        }
    }
}
