package com.fugaif.imaslivedb.ui.polls

import com.fugaif.imaslivedb.ui.settings.BackOrMeButton
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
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
import androidx.compose.ui.platform.LocalContext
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
import com.fugaif.imaslivedb.ui.designsystem.ImasHeaderFilterMenu
import com.fugaif.imaslivedb.ui.designsystem.ImasHeaderMenuItem
import com.fugaif.imaslivedb.ui.designsystem.ImasHeaderMenuSection
import com.fugaif.imaslivedb.ui.designsystem.ImasIconTileTone
import com.fugaif.imaslivedb.ui.designsystem.ImasListSummary
import com.fugaif.imaslivedb.ui.designsystem.ImasRow
import com.fugaif.imaslivedb.ui.designsystem.ImasRowLeading
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeader
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeaderStyle
import com.fugaif.imaslivedb.ui.designsystem.ImasRowPosition
import com.fugaif.imaslivedb.ui.designsystem.ImasRowTrailing
import com.fugaif.imaslivedb.ui.designsystem.ImasSignInPrompt
import com.fugaif.imaslivedb.ui.designsystem.ImasSkeletonKind
import com.fugaif.imaslivedb.ui.designsystem.ImasStateContainer
import com.fugaif.imaslivedb.ui.designsystem.ImasTabs
import com.fugaif.imaslivedb.ui.designsystem.ImasToolbarButton
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import com.fugaif.imaslivedb.ui.theme.imasRowPress
import com.fugaif.imaslivedb.ui.share.ShareMessage
import com.fugaif.imaslivedb.ui.share.SocialShare
import com.fugaif.imaslivedb.ui.share.SocialShareIconButton
import uniffi.imas_core.PollCardTarget
import uniffi.imas_core.pollRowImprint
import uniffi.imas_core.pollRowImprintWithCategory
import uniffi.imas_core.pollTargetMeta
import uniffi.imas_core.pollTargetsInOrder

/** 投票・予想。Worker D1 のポールを表示し、選択肢に投票できる (端末ベース)。 */
@OptIn(ExperimentalMaterial3Api::class)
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
            val isEmpty = if (state.showActive) state.cards.isEmpty() else state.pastSections.isEmpty()
            val uiContentState = when {
                state.isLoading -> ImasContentState.Loading
                isEmpty -> ImasContentState.Empty
                else -> ImasContentState.Loaded
            }
            if (uiContentState == ImasContentState.Loaded) {
                // 件数 / 並び替え。並びはその場のメニューで切り替える (曲一覧と同じ部品)。
                // 開催中は 20 件ずつしか読まないので件数はサーバの総数。取れなかったときは読んだ件数で、
                // まだ続きがあれば「件以上」にする (読んだ分を総数のように見せない)。
                val loadedCount = if (state.showActive) state.cards.size else state.pastSections.sumOf { it.cards.size }
                val hasMore = if (state.showActive) state.hasMoreActive else state.hasMorePast
                ImasListSummary(
                    count = state.totalCount ?: loadedCount,
                    unit = if (state.totalCount == null && hasMore) L10n.Polls.unitItemsOrMore.resolve() else L10n.Polls.unitItems.resolve(),
                    sortOptions = CommunityApi.PollSortKey.entries,
                    sortSelection = state.sort.key,
                    onSortChange = viewModel::setSortKey,
                    sortLabel = { it.label(state.showActive) },
                    sortAscending = state.sort.ascending,
                    onSortAscendingChange = viewModel::setSortAscending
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
                val sortKey = "${state.showActive}:${state.sort.query}"
                var scrolledFor by rememberSaveable { mutableStateOf(sortKey) }
                LaunchedEffect(sortKey) {
                    if (scrolledFor != sortKey) {
                        scrolledFor = sortKey
                        listState.scrollToItem(0)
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
                        val picks = state.filtered(state.pickCards)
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
                        item(key = "active-header") { ListHeader(L10n.Polls.listActive.resolve(), state, viewModel::setKindFilter, viewModel::setCategoryFilter) }
                        itemsIndexed(state.filtered(state.cards), key = { _, c -> c.poll.id }) { idx, card ->
                            PollRow(
                                card = card,
                                onClick = { onPollClick(card.poll.id) },
                                position = if (idx == 0) ImasRowPosition.FIRST else ImasRowPosition.FOLLOWING
                            )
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
                        item(key = "past-header") { ListHeader(L10n.Polls.listEnded.resolve(), state, viewModel::setKindFilter, viewModel::setCategoryFilter) }
                        // カテゴリで絞って空になった月は見出しごと出さない。
                        state.pastSections.filter { state.categoryFilter == null || it.cards.isNotEmpty() }.forEach { section ->
                            item(key = "month-${section.month.month}") {
                                ImasDateHeader(
                                    big = section.month.label,
                                    imprint = L10n.Polls.listMonthCount(count = state.pastCount(section)).resolve(),
                                    isPast = true,
                                    modifier = Modifier.padding(horizontal = DS.Space.screen)
                                )
                            }
                            itemsIndexed(state.filtered(section.cards), key = { _, c -> c.poll.id }) { idx, card ->
                                PollRow(
                                    card = card,
                                    onClick = { onPollClick(card.poll.id) },
                                    position = if (idx == 0) ImasRowPosition.FIRST else ImasRowPosition.FOLLOWING
                                )
                            }
                        }
                        if (state.hasMorePast) {
                            item(key = "load-more-past") {
                                LaunchedEffect(state.pastSections.size) { viewModel.loadMorePast() }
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

/** 区画の見出しと、右に種類 (端末で絞る) とカテゴリ (サーバで絞る) の絞り込み。 */
@Composable
private fun ListHeader(
    title: String,
    state: PollsUiState,
    onKind: (PollCardTarget?) -> Unit,
    onCategory: (String?) -> Unit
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
        ImasHeaderFilterMenu(title = state.filterLabel, sections = listOf(kinds) + categories)
    }
}

/**
 * 一覧の 1 行 (要約だけ)。題・状態・票の合計・候補の範囲・いまの 1 位を出し、押すと詳細へ。
 * 候補ごとの票と投票は詳細画面で行う (iOS の PollRowView と同じ役割)。
 *
 * 題の上に種類の印字 (主役があれば「SONG · 花海咲季のお題」、文言はコアの `pollRowImprint`)。
 * 顔は主役 (アイドルの写真か判子・ユニットの顔・曲のジャケ・ライブは記号)、主役が無ければ 1 位、
 * まだ票が無い (伏せたお題も) なら種類の記号。
 */
@Composable
fun PollRow(
    card: PollCard,
    onClick: () -> Unit,
    position: ImasRowPosition,
    showsShare: Boolean = true,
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
    // ブランド限定のお題の終了後のシェア文 (「シャイニーカラーズのお題「…」の結果が出ました！」) に使う略称。
    val scopeBrandNames by produceState(emptyList<String>(), poll.id, poll.candidateScope, poll.isActive) {
        if (showsShare && !poll.isActive && poll.candidateScope == CommunityApi.PollCandidateScope.BRAND) {
            val byId = runCatching { AppModule.from(context).statsRepository.fetchBrands() }.getOrDefault(emptyList()).associateBy { it.id }
            value = poll.scopeBrandIds.map { byId[it]?.shortName ?: it }
        }
    }
    val face = subject ?: top
    val leading: ImasRowLeading = if (placeholderImprint != null) {
        ImasRowLeading.Icon(Icons.Filled.CropSquare, tone = ImasIconTileTone.THEMED, seed = "placeholder")
    } else when (val f = face?.face) {
        null -> ImasRowLeading.Icon(pollTargetIcon(poll.target), tone = ImasIconTileTone.THEMED, seed = poll.targetType)
        is PollFace.SongFace -> ImasRowLeading.Artwork(f.song.title, brand = f.song.brandId, imageUrl = f.song.artworkUrl)
        else -> ImasRowLeading.Custom(width = DS.Size.Face.row) { PollCandidateFace(face, size = DS.Size.Face.row) }
    }
    ImasRow(
        title = poll.title,
        // 前は行数制限なし (利用者が付けたお題名を途中で切らない)。
        titleLineLimit = Int.MAX_VALUE,
        modifier = Modifier.fillMaxWidth().imasRowPress(onClick = onClick),
        position = position,
        leading = leading,
        eyebrow = placeholderImprint ?: pollRowImprintWithCategory(pollRowImprint(poll.target, subject?.title), poll.target, poll.category),
        trailing = if (showsShare) ImasRowTrailing.Custom {
            SocialShareIconButton(
                payload = ShareMessage.pollInvitePayload(poll.id, poll.title, poll.description, poll.endsAtMs, poll.isActive, scopeBrandNames),
                contentDescription = L10n.Polls.shareThisA11y.resolve(),
                imageUrl = SocialShare.pollImageUrl(poll.id)
            )
        } else ImasRowTrailing.None
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            // 自分が入れたお題か。先頭に置いて、一覧を流し見しても入れたかどうかが拾えるように。
            MyVoteBadge(poll)
            Text(
                poll.statusLabel, style = ImasTextRole.META.style,
                color = if (poll.isActive) DS.pick else DS.ink3
            )
            if (poll.totalVotes > 0) {
                Text(L10n.Polls.listTotalVotesPlain(n = poll.totalVotes).resolve(), style = ImasTextRole.META.style, color = DS.ink3, modifier = Modifier.padding(start = DS.Space.gap))
            }
            ScopeBadge(poll)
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
