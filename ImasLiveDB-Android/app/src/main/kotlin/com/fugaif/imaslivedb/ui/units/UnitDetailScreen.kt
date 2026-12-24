package com.fugaif.imaslivedb.ui.units

import com.fugaif.imaslivedb.ui.designsystem.imasResetScrollOnTabChange
import com.fugaif.imaslivedb.ui.components.singerLine
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.ErrorOutline
import androidx.compose.material.icons.filled.Groups
import androidx.compose.material.icons.filled.MusicNote
import androidx.compose.material.icons.filled.Sell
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
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel
import com.fugaif.imaslivedb.data.auth.AuthState
import com.fugaif.imaslivedb.data.auth.shouldPromptLogin
import com.fugaif.imaslivedb.data.auth.showEditAffordance
import com.fugaif.imaslivedb.data.auth.startCommunityEdit
import com.fugaif.imaslivedb.data.community.CommunityApi
import com.fugaif.imaslivedb.data.model.ImasUnit
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.DisplayText
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.ui.components.CommunityLoginPromptDialog
import com.fugaif.imaslivedb.ui.components.ImasSongRow
import com.fugaif.imaslivedb.ui.components.UnitGridSection
import com.fugaif.imaslivedb.ui.components.CopyItem
import com.fugaif.imaslivedb.ui.components.Copyable
import com.fugaif.imaslivedb.ui.designsystem.ImasCallMatrix
import com.fugaif.imaslivedb.ui.designsystem.ImasCallMatrixCell
import com.fugaif.imaslivedb.ui.designsystem.ImasCallMatrixCellKind
import com.fugaif.imaslivedb.ui.designsystem.ImasCallMatrixMember
import com.fugaif.imaslivedb.ui.designsystem.ImasCallMatrixSelection
import com.fugaif.imaslivedb.ui.designsystem.ImasCallPairCard
import com.fugaif.imaslivedb.ui.designsystem.ImasCardList
import com.fugaif.imaslivedb.ui.designsystem.ImasChip
import com.fugaif.imaslivedb.ui.designsystem.ImasChipFlow
import com.fugaif.imaslivedb.ui.designsystem.ImasChipStyle
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyState
import com.fugaif.imaslivedb.ui.designsystem.ImasHero
import com.fugaif.imaslivedb.ui.designsystem.ImasHeroLayout
import com.fugaif.imaslivedb.ui.designsystem.ImasIdolRow
import com.fugaif.imaslivedb.ui.designsystem.ImasLoadingState
import com.fugaif.imaslivedb.ui.designsystem.ImasNote
import com.fugaif.imaslivedb.ui.designsystem.ImasRowDensity
import com.fugaif.imaslivedb.ui.designsystem.ImasRowTrailing
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeader
import com.fugaif.imaslivedb.ui.designsystem.ImasSegmented
import com.fugaif.imaslivedb.ui.designsystem.ImasSignInPrompt
import com.fugaif.imaslivedb.ui.designsystem.ImasUnitAvatar
import com.fugaif.imaslivedb.ui.designsystem.imasCallMatrixSelectionSaver
import uniffi.imas_core.UnitCallCellKind
import com.fugaif.imaslivedb.ui.components.PersonalTagsSection
import com.fugaif.imaslivedb.ui.polls.PollAchievementBadges
import com.fugaif.imaslivedb.ui.tags.UnitTagPickerSheet
import com.fugaif.imaslivedb.ui.tags.TagRemovalConfirm
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.imasRowPress

/**
 * ユニット詳細のタブ (iOS `UnitDetailTab`)。添字ではなくこの enum で持つ
 * (呼称表タブの有無でタブの個数が変わるため、Int の添字は選択がずれる)。
 */
enum class UnitDetailTab {
    SONGS, MEMBERS, CALLS, COMMUNITY;

    val label: DisplayText
        get() = when (this) {
            SONGS -> L10n.Units.detailTabSongs
            MEMBERS -> L10n.Units.detailTabMembers
            CALLS -> L10n.Units.detailTabCalls
            COMMUNITY -> L10n.Units.detailTabCommunity
        }
}

/**
 * ユニット詳細。iOS 構造: hero(ユニット名) → [楽曲/メンバー/呼称表/コミュニティ] セグメント
 * (呼称表はメンバーどうしの呼び方があるユニットだけ)。
 * `ui.idols.IdolDetailScreen` のセグメント切替パターンを踏襲 (「ライブ」相当はユニットに馴染まないため)。
 * 画像登録機能は iOS のみの対応 (Android は今回未実装)。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun UnitDetailScreen(
    unitId: String,
    onNavigateBack: () -> Unit,
    onNavigateToIdolDetail: (String) -> Unit,
    onNavigateToSongDetail: (String) -> Unit,
    onNavigateToUnitDetail: (String) -> Unit = {},
    onPollClick: (String) -> Unit = {},
    onUnitTagClick: (String) -> Unit = {},
    viewModel: UnitDetailViewModel = viewModel(
        factory = UnitDetailViewModel.Factory(
            LocalContext.current.applicationContext as android.app.Application, unitId
        )
    )
) {
    val context = LocalContext.current
    val state by viewModel.uiState.collectAsState()
    val unit = state.unit
    // 呼称表はメンバーどうしの呼び方があるユニットだけ (読み込みが終わってから足す)。読み込み中に
    // 選んだタブを戻さない (callMatrix が後から届いてタブの個数が変わっても tab はそのまま)。
    val tabs = remember(state.callMatrix != null) {
        if (state.callMatrix == null) listOf(UnitDetailTab.SONGS, UnitDetailTab.MEMBERS, UnitDetailTab.COMMUNITY)
        else listOf(UnitDetailTab.SONGS, UnitDetailTab.MEMBERS, UnitDetailTab.CALLS, UnitDetailTab.COMMUNITY)
    }
    var tab by rememberSaveable(unitId) { mutableStateOf(UnitDetailTab.SONGS) }
    var callSelection by rememberSaveable(unitId, stateSaver = imasCallMatrixSelectionSaver()) {
        mutableStateOf(ImasCallMatrixSelection(0, 1))
    }
    var showTagPicker by rememberSaveable { mutableStateOf(false) }
    var removingTag by remember { mutableStateOf<CommunityApi.UnitTag?>(null) }
    var showLoginPrompt by rememberSaveable { mutableStateOf(false) }
    val authState by AppModule.from(context).authService.state.collectAsState()

    // 投稿/編集導線の共通ゲート (iOS UnitDetailView.startCommunityEdit と同じ)。優先順はコアが持つので
    // if で並べ直さない。BAN 済みは iOS の .ignore と同じく無反応 (onBanned 既定) —
    // この画面の編集導線は showEditAffordance で隠れており、押せるのはタグチップだけ。
    fun startCommunityEdit(present: () -> Unit) =
        authState.startCommunityEdit(promptLogin = { showLoginPrompt = true }, present = present)

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(unit?.displayName ?: "", maxLines = 1, overflow = TextOverflow.Ellipsis) },
                navigationIcon = {
                    IconButton(onClick = onNavigateBack) {
                        Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = L10n.Common.actionBack.resolve())
                    }
                }
            )
        }
    ) { padding ->
        if (state.loadError != null) {
            Box(Modifier.fillMaxSize().padding(padding), contentAlignment = Alignment.Center) {
                ImasEmptyState(
                    icon = Icons.Filled.ErrorOutline,
                    title = L10n.Units.detailLoadErrorTitle.resolve(),
                    message = state.loadError?.resolve(),
                    actionTitle = L10n.Common.actionRetry.resolve(),
                    onAction = { viewModel.retry() }
                )
            }
        } else if (state.isLoading || unit == null) {
            ImasLoadingState(modifier = Modifier.fillMaxSize().padding(padding))
        } else {
            val scroll = rememberScrollState()
            Column(Modifier.fillMaxSize().padding(padding).verticalScroll(scroll)) {
                Hero(unit)
                ImasSegmented(
                    labels = tabs.map { it.label.resolve() },
                    selection = tabs.indexOf(tab).coerceAtLeast(0),
                    onSelect = { tab = tabs[it] },
                    modifier = imasResetScrollOnTabChange(scroll, tabs.indexOf(tab))
                        .fillMaxWidth().padding(horizontal = 16.dp, vertical = 12.dp)
                )
                when (tab) {
                    UnitDetailTab.SONGS -> SongsBody(state, onNavigateToSongDetail)
                    UnitDetailTab.MEMBERS -> MembersBody(state, onNavigateToIdolDetail)
                    UnitDetailTab.CALLS -> CallsBody(state, callSelection) { callSelection = it }
                    UnitDetailTab.COMMUNITY -> Column(verticalArrangement = Arrangement.spacedBy(20.dp)) {
                        // 読みもの (このユニットの記事)。
                        com.fugaif.imaslivedb.ui.articles.ArticleReadingSection("unit", unit.id, unit.displayName)
                        CommunityBody(
                            unitId = unit.id,
                            tags = state.tags,
                            authState = authState,
                            similarUnits = state.similarUnits,
                            similarSharedTags = state.similarSharedTags,
                            // 外す方向はゲートしないが、誤タップで外れないよう確認を挟む。
                            // 付ける方向はタグ投票の書き込みなので共通ゲートを通す。
                            onToggleTag = { tag ->
                                if (tag.mine) removingTag = tag
                                else startCommunityEdit { viewModel.toggleTag(tag) }
                            },
                            onOpenTagPicker = { startCommunityEdit { showTagPicker = true } },
                            onPollClick = onPollClick,
                            onTagDetailClick = onUnitTagClick,
                            onUnitClick = onNavigateToUnitDetail
                        )
                        PersonalTagsSection(
                            tags = state.personalTags.map { it.tagName },
                            onAdd = viewModel::addPersonalTag,
                            onRemove = viewModel::removePersonalTag
                        )
                    }
                }
                Box(Modifier.size(24.dp))
            }
        }
    }

    TagRemovalConfirm(
        tag = removingTag, name = { it.name },
        onDismiss = { removingTag = null },
        onConfirm = viewModel::toggleTag
    )

    if (showTagPicker && unit != null) {
        UnitTagPickerSheet(
            unitId = unit.id,
            alreadyAppliedTagIds = state.tags.filter { it.mine }.map { it.id }.toSet(),
            onDismiss = { showTagPicker = false },
            onApplied = { viewModel.onTagsApplied() }
        )
    }

    if (showLoginPrompt) {
        CommunityLoginPromptDialog(
            message = L10n.Units.detailCommunityLoginDialog.resolve(),
            onDismiss = { showLoginPrompt = false }
        )
    }
}

/** 頭 (iOS `ImasHero(layout: .leading)` + `ImasUnitAvatar`)。長押しでユニット名・別名をコピーできる。 */
@Composable
private fun Hero(unit: ImasUnit) {
    Copyable(
        items = listOf(
            CopyItem(L10n.Units.detailCopyName.resolve(), unit.displayName),
            CopyItem(L10n.Units.detailCopyNameAlt.resolve(), unit.nameAlt)
        ),
        modifier = Modifier.fillMaxWidth()
    ) {
        ImasHero(title = unit.displayName, layout = ImasHeroLayout.LEADING) {
            ImasUnitAvatar(unit, size = 72.dp)
        }
    }
}

@Composable
private fun SongsBody(state: UnitDetailUiState, onSongClick: (String) -> Unit) {
    Column(modifier = Modifier.padding(top = DS.Space.gapTight)) {
        if (state.songs.isEmpty()) {
            ImasEmptyState(icon = Icons.Filled.MusicNote, title = L10n.Units.detailSongsEmptyTitle.resolve())
        } else {
            ImasSectionHeader(L10n.Units.detailSongsHeader.resolve(), count = "${state.songs.size}", tight = true)
            ImasCardList(
                items = state.songs,
                modifier = Modifier.padding(horizontal = DS.Space.screen),
                key = { it.id }
            ) { song ->
                ImasSongRow(
                    song = song,
                    subtitle = song.singerLine,
                    showsBrandBar = true,
                    density = ImasRowDensity.COMPACT,
                    onClick = { onSongClick(song.id) }
                )
            }
        }
    }
}

/** メンバー一覧。iOS `UnitDetailView.membersBody` と同じく `ImasIdolRow` の行 (担当は Android では未算出)。 */
@Composable
private fun MembersBody(state: UnitDetailUiState, onIdolClick: (String) -> Unit) {
    Column(modifier = Modifier.padding(top = DS.Space.gapTight)) {
        if (state.members.isEmpty()) {
            ImasEmptyState(icon = Icons.Filled.Groups, title = L10n.Units.detailMembersEmptyTitleAndroid.resolve())
        } else {
            ImasSectionHeader(L10n.Units.detailMembersHeader.resolve(), count = "${state.members.size}", tight = true)
            ImasCardList(
                items = state.members,
                modifier = Modifier.padding(horizontal = DS.Space.screen),
                key = { it.id }
            ) { idol ->
                ImasIdolRow(
                    idol = idol,
                    subtitle = idol.currentVoiceActor,
                    trailing = ImasRowTrailing.Chevron,
                    density = ImasRowDensity.COMPACT,
                    modifier = Modifier.imasRowPress(onClick = { onIdolClick(idol.id) })
                )
            }
        }
    }
}

/**
 * 呼称表タブ。メンバー × (メンバー + P) のマス目。マスを押すと下に双方向の呼び方 (iOS `UnitDetailView.callsBody`)。
 */
@Composable
private fun CallsBody(
    state: UnitDetailUiState,
    selection: ImasCallMatrixSelection,
    onSelectionChange: (ImasCallMatrixSelection) -> Unit
) {
    val matrix = state.callMatrix ?: return
    val byId = state.members.associateBy { it.id }
    val members = matrix.memberIds.map { id ->
        val idol = byId[id]
        ImasCallMatrixMember(id = id, label = idol?.shortName ?: id, name = idol?.name ?: id, seed = idol?.color, imageUrl = null)
    }
    val rows = matrix.rows.map { row ->
        row.map { cell -> ImasCallMatrixCell(kind = cell.kind.toMatrixKind(), text = cell.text) }
    }
    Column(
        modifier = Modifier.padding(horizontal = DS.Space.screen, vertical = DS.Space.gapTight),
        verticalArrangement = Arrangement.spacedBy(DS.Space.gap)
    ) {
        ImasSectionHeader(
            L10n.Units.detailCallsHeader.resolve(),
            count = L10n.Units.detailCallsDirection.resolve(),
            tight = true
        )
        ImasCallMatrix(members = members, rows = rows, selection = selection, onSelectionChange = onSelectionChange)
        if (selection.row < members.size && selection.column < members.size && selection.row != selection.column) {
            ImasCallPairCard(
                forwardTitle = "${members[selection.row].label} → ${members[selection.column].label}",
                forward = rows[selection.row][selection.column].text,
                backwardTitle = "${members[selection.column].label} → ${members[selection.row].label}",
                backward = rows[selection.column][selection.row].text
            )
        }
        ImasNote(L10n.Units.detailCallsSource.resolve())
    }
}

private fun UnitCallCellKind.toMatrixKind(): ImasCallMatrixCellKind = when (this) {
    UnitCallCellKind.FIRST_PERSON -> ImasCallMatrixCellKind.FIRST_PERSON
    UnitCallCellKind.MEMBER -> ImasCallMatrixCellKind.MEMBER
    UnitCallCellKind.PRODUCER -> ImasCallMatrixCellKind.PRODUCER
}

/**
 * コミュニティタブ。`ui.idols.IdolDetailScreen` の CommunityBody をユニット向けに置換したもの。
 * タグ表示・付与 (unit_tag_master) + タグが似ているユニット (サーバ算出) + 投票実績バッジ。
 */
@OptIn(ExperimentalLayoutApi::class, ExperimentalFoundationApi::class)
@Composable
private fun CommunityBody(
    unitId: String,
    tags: List<CommunityApi.UnitTag>,
    authState: AuthState,
    similarUnits: List<ImasUnit>,
    similarSharedTags: Map<String, Int>,
    onToggleTag: (CommunityApi.UnitTag) -> Unit,
    onOpenTagPicker: () -> Unit,
    onPollClick: (String) -> Unit,
    onTagDetailClick: (String) -> Unit,
    onUnitClick: (String) -> Unit
) {
    // 権限フラグは認証状態が変わった時だけコアへ問い合わせる (再コンポーズごとに
    // EditPermissionRules を RustBuffer へ詰め直して JNA を跨がないため)。
    val canEditHere = remember(authState) { authState.showEditAffordance }
    Column(verticalArrangement = Arrangement.spacedBy(DS.Space.section)) {
        PollAchievementBadges(entityId = unitId, onOpenPoll = onPollClick)
        com.fugaif.imaslivedb.ui.polls.PollSubjectSection(
            subjects = listOf(com.fugaif.imaslivedb.data.community.CommunityApi.PollSubject(uniffi.imas_core.PollSubjectKind.UNIT, unitId)),
            onOpenPoll = onPollClick,
            modifier = Modifier.padding(horizontal = DS.Space.screen)
        )
        ImasSignInPrompt(
            modifier = Modifier.padding(horizontal = DS.Space.screen),
            message = L10n.Units.detailCommunityLoginPrompt.resolve()
        )
        Column {
            ImasSectionHeader(
                L10n.Units.detailTagsHeader.resolve(), count = "${tags.size}",
                actionTitle = if (canEditHere) L10n.Units.detailTagsActionAdd.resolve() else null,
                actionIcon = if (canEditHere) Icons.Filled.Add else null,
                onAction = if (canEditHere) onOpenTagPicker else null
            )
            if (tags.isEmpty()) {
                ImasEmptyState(icon = Icons.Filled.Sell, title = L10n.Units.detailTagsEmptyTitle.resolve())
            } else {
                ImasChipFlow(modifier = Modifier.fillMaxWidth().padding(horizontal = DS.Space.screen)) {
                    tags.forEach { tag ->
                        ImasChip(
                            text = tag.name,
                            // 票数は名前と別に出す (名前が長くても票数は省略されない)。
                            count = if (tag.voteCount > 0) "${tag.voteCount}" else null,
                            style = if (tag.mine) ImasChipStyle.SELECTED else ImasChipStyle.THEMED,
                            // タップは投票トグル、長押しでタグ詳細 (アイドルタグのチップと同じ作法)。
                            modifier = Modifier.combinedClickable(
                                onClick = { onToggleTag(tag) },
                                onLongClick = { onTagDetailClick(tag.id) }
                            )
                        )
                    }
                }
            }
        }
        // タグが似ているユニット (このユニットが好きな人にはこのユニットも, サーバ算出)
        if (similarUnits.isNotEmpty()) {
            UnitGridSection(L10n.Units.detailSimilarHeader.resolve(), similarUnits, onUnitClick)
        }
    }
}
