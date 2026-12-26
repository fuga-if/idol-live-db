package com.fugaif.imaslivedb.ui.songs

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.layout.imePadding
import androidx.compose.material.icons.filled.History
import androidx.compose.material.icons.filled.Search
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.platform.LocalSoftwareKeyboardController
import com.fugaif.imaslivedb.ui.chatgpt.NaturalSearchListContext
import com.fugaif.imaslivedb.ui.chatgpt.NaturalSearchPicked
import com.fugaif.imaslivedb.ui.designsystem.ImasButton
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonRole
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonSize
import com.fugaif.imaslivedb.ui.designsystem.ImasChip
import com.fugaif.imaslivedb.ui.designsystem.ImasChipStyle
import com.fugaif.imaslivedb.ui.designsystem.ImasHighlightTransformation
import com.fugaif.imaslivedb.ui.designsystem.ImasPageDots
import com.fugaif.imaslivedb.ui.designsystem.ImasSearchComposeField
import com.fugaif.imaslivedb.ui.designsystem.ImasSearchSuggestionRow
import com.fugaif.imaslivedb.ui.designsystem.ImasSearchTextRow
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeader
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeaderStyle
import kotlinx.coroutines.delay
import uniffi.imas_core.songSearchExamples
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.FilterList
import androidx.compose.material.icons.filled.Sell
import androidx.compose.material.icons.outlined.ChatBubbleOutline
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.lifecycle.viewmodel.compose.viewModel
import com.fugaif.imaslivedb.data.auth.showEditAffordance
import com.fugaif.imaslivedb.data.auth.startCommunityEdit
import com.fugaif.imaslivedb.data.model.SongWithArtists
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.ui.chatgpt.NaturalSearchSheet
import com.fugaif.imaslivedb.ui.components.CommunityLoginPromptDialog
import com.fugaif.imaslivedb.ui.components.SongRow
import com.fugaif.imaslivedb.ui.components.SongRowMatch
import com.fugaif.imaslivedb.ui.designsystem.ImasActionRow
import com.fugaif.imaslivedb.ui.designsystem.ImasChipRow
import com.fugaif.imaslivedb.ui.designsystem.ImasConditionChip
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyState
import com.fugaif.imaslivedb.ui.designsystem.ImasFullScreenDialog
import com.fugaif.imaslivedb.ui.designsystem.ImasListSkeleton
import com.fugaif.imaslivedb.ui.designsystem.ImasListSummary
import com.fugaif.imaslivedb.ui.designsystem.ImasNotice
import com.fugaif.imaslivedb.ui.designsystem.ImasNoticeKind
import com.fugaif.imaslivedb.ui.designsystem.ImasRowDivider
import com.fugaif.imaslivedb.ui.designsystem.ImasSearchField
import com.fugaif.imaslivedb.ui.designsystem.ImasSwipe
import com.fugaif.imaslivedb.ui.designsystem.ImasSwipeAction
import com.fugaif.imaslivedb.ui.designsystem.ImasSwipeKind
import com.fugaif.imaslivedb.ui.designsystem.ImasToolbarButton
import com.fugaif.imaslivedb.ui.designsystem.ReadableWidth
import com.fugaif.imaslivedb.ui.designsystem.SkeletonThumb
import com.fugaif.imaslivedb.ui.edit.SongEditScreen
import com.fugaif.imaslivedb.ui.navigation.TopLevelTab
import com.fugaif.imaslivedb.ui.search.CrossTabCountChips
import com.fugaif.imaslivedb.ui.search.CrossTabSearch
import com.fugaif.imaslivedb.ui.settings.MeTopBarButton
import com.fugaif.imaslivedb.ui.tags.TagFilterSheet
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasText
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import com.fugaif.imaslivedb.ui.theme.MasteryPalette
import com.fugaif.imaslivedb.ui.theme.imasPress
import com.fugaif.imaslivedb.ui.theme.imasTheme
import uniffi.imas_core.SearchChip
import uniffi.imas_core.kamisabiCompletionLabel
import uniffi.imas_core.songSearchSortOptions

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SongListScreen(
    onSongClick: (String) -> Unit,
    viewModel: SongListViewModel = viewModel()
) {
    val context = LocalContext.current
    val uiState by viewModel.uiState.collectAsState()
    var showFilter by remember { mutableStateOf(false) }
    var showTagFilter by remember { mutableStateOf(false) }
    var showSongCreate by remember { mutableStateOf(false) }
    var showLoginPrompt by remember { mutableStateOf(false) }
    // 行の左スワイプ「プレイリスト」で足す曲 (null = シートを出さない)。
    var playlistTarget by remember { mutableStateOf<com.fugaif.imaslivedb.data.model.Song?>(null) }
    // 「ChatGPTに聞く」で開く文 (null = 開かない)。
    var naturalSearch by remember { mutableStateOf<String?>(null) }
    val module = AppModule.from(context)
    val authState by module.authService.state.collectAsState()
    val chatGpt by module.chatGptPlanService.state.collectAsState()
    // 権限フラグは認証状態が変わった時だけコアへ問い合わせる (詳細は data/auth/EditPermission.kt)。
    val canEditHere = remember(authState) { authState.showEditAffordance }

    LaunchedEffect(Unit) { viewModel.init(context) }
    // 「ChatGPTに聞く」(楽曲一覧の外) の「一覧で見る」から来たら、答えの曲を札にする。
    LaunchedEffect(NaturalSearchPicked.pending) {
        NaturalSearchPicked.consume()?.let { viewModel.showPicked(it) }
    }

    // 検索欄の例の文。押す前はプレースホルダを数秒ごとに入れ替える。
    val examples = remember { songSearchExamples() }
    var exampleIndex by remember { mutableIntStateOf(0) }
    LaunchedEffect(examples.size) {
        while (examples.size > 1) {
            delay(EXAMPLE_INTERVAL_MS)
            exampleIndex = (exampleIndex + 1) % examples.size
        }
    }
    val examplePrompt = examples.getOrNull(exampleIndex) ?: L10n.Songs.searchPrompt.resolve()

    // 検索モード (欄を押したら入る)。キャンセルで入る前の文に戻す。
    var searchMode by remember { mutableStateOf(false) }
    var textBeforeSearch by remember { mutableStateOf("") }
    val focusManager = LocalFocusManager.current
    val keyboard = LocalSoftwareKeyboardController.current
    fun leaveSearch() {
        searchMode = false
        focusManager.clearFocus()
        keyboard?.hide()
    }
    fun commitSearch(text: String) {
        viewModel.submitSearch(text)
        leaveSearch()
    }
    fun cancelSearch() {
        viewModel.setSearchText(textBeforeSearch)
        leaveSearch()
    }
    BackHandler(enabled = searchMode) { cancelSearch() }

    // 文のまま打てる。拾った語 (コアが返す範囲) に欄の中で色を敷く。
    // 範囲は組んだときの文に対する UTF-16 の位置なので、欄の文と同じときだけ敷く。
    val accent = imasTheme(seed = null).accent
    val spans = if (uiState.viewText == uiState.searchText) uiState.view?.highlights.orEmpty() else emptyList()
    val transformation = remember(spans, accent) {
        ImasHighlightTransformation(spans.map { it.start.toInt() until it.end.toInt() }, accent.copy(alpha = 0.28f))
    }

    Scaffold(
        topBar = {
            if (!searchMode) TopAppBar(
                title = { Text(L10n.Nav.destinationSongs.resolve()) },
                navigationIcon = { MeTopBarButton() },
                actions = {
                    // BAN 済みには導線自体を出さない。未ログインはゲートがログイン誘導へ回す。
                    if (canEditHere) {
                        ImasToolbarButton(
                            icon = Icons.Filled.Add,
                            label = L10n.Songs.add.resolve(),
                            onClick = {
                                authState.startCommunityEdit(
                                    promptLogin = { showLoginPrompt = true },
                                    present = { showSongCreate = true }
                                )
                            }
                        )
                    }
                    ImasToolbarButton(
                        icon = Icons.Filled.Sell,
                        label = L10n.Songs.filterByTag.resolve(),
                        badge = uiState.selectedTags.size,
                        onClick = { showTagFilter = true }
                    )
                    ImasToolbarButton(
                        icon = Icons.Filled.FilterList,
                        label = L10n.Songs.filterTitle.resolve(),
                        badge = uiState.filterBadgeCount,
                        onClick = { showFilter = true }
                    )
                }
            )
        }
    ) { innerPadding ->
        if (searchMode) {
            SongSearchMode(
                uiState = uiState,
                examples = examples,
                prompt = examplePrompt,
                transformation = transformation,
                onTextChange = viewModel::setSearchText,
                onCommit = { commitSearch(it) },
                onCancel = { cancelSearch() },
                modifier = Modifier.padding(innerPadding)
            )
            return@Scaffold
        }
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(innerPadding)
        ) {
            // 押すと検索モードに入る (欄にフォーカスが来たら)。
            ImasSearchField(
                prompt = examplePrompt,
                text = uiState.searchText,
                onTextChange = { viewModel.setSearchText(it) },
                visualTransformation = transformation,
                modifier = Modifier
                    .padding(horizontal = DS.Space.screen, vertical = DS.Space.gapTight)
                    .onFocusChanged { focus ->
                        if (focus.hasFocus && !searchMode) {
                            textBeforeSearch = uiState.searchText
                            searchMode = true
                        }
                    }
            )
            // 欄が空のあいだは、いまどの例かの点と、押せばその文で探す例のチップ。
            if (uiState.searchText.isEmpty()) {
                ImasPageDots(
                    count = examples.size,
                    index = exampleIndex,
                    modifier = Modifier.align(Alignment.CenterHorizontally).padding(vertical = DS.Space.gapTight)
                )
                ImasChipRow(modifier = Modifier.padding(vertical = DS.Space.gapTight)) {
                    examples.forEach { example ->
                        ImasChip(
                            text = example,
                            style = ImasChipStyle.OUTLINED,
                            icon = Icons.Filled.Search,
                            onClick = { viewModel.submitSearch(example) }
                        )
                    }
                }
            }

            // 拾った語と絞り込みシートの条件の札 (1 段・横に流す)。× で外す。
            SearchChipRow(uiState = uiState, onRemove = viewModel::removeChip)

            // 同じ語がアイドル・ライブに何件あるか (虫眼鏡を畳んだ代わりの導線)。
            // 「文で探す」は一覧の最後の「ChatGPTに聞く」に寄せる。
            CrossTabCountChips(query = uiState.searchText, from = TopLevelTab.Songs, offersNaturalSearch = false)
            // 「他のタブに N 件」から飛んで来たら、その語で絞り込む。
            LaunchedEffect(CrossTabSearch.generation) {
                CrossTabSearch.take(TopLevelTab.Songs)?.let { viewModel.setSearchText(it) }
            }

            TagFilterErrorBanner(visible = uiState.tagFilterError)
            LyricsFilterErrorBanner(visible = uiState.lyricsFilterError)
            KamisabiCompletionBanner(uiState = uiState)

            // 件数 / 並び。並びはその場のメニューで切り替える (選択肢・名前はコア)。
            val sortOptions = remember { songSearchSortOptions(true) }
            val selectedSort = sortOptions.firstOrNull { it.key == uiState.sortKey }
            ImasListSummary(
                count = when (uiState.listMode) {
                    SongListMode.SONGS -> uiState.rows.size
                    SongListMode.ALBUMS -> uiState.albums.size
                    SongListMode.SERIES -> uiState.series.size
                },
                unit = when (uiState.listMode) {
                    SongListMode.SONGS -> L10n.Songs.song.resolve()
                    SongListMode.ALBUMS -> L10n.ProducerCard.caseUnit.resolve()
                    SongListMode.SERIES -> L10n.Songs.filterSeries.resolve()
                },
                sortOptions = if (uiState.listMode == SongListMode.SONGS) sortOptions else emptyList(),
                sortSelection = selectedSort,
                onSortChange = { viewModel.setSortKey(it.key) },
                sortLabel = { if (it.key == uiState.sortKey) uiState.sortLabel else it.label },
                sortAscending = uiState.ascending,
                onSortAscendingChange = viewModel::setSortAscending
            )
            ImasRowDivider()

            val offersChatGpt = chatGpt.canUsePlan && uiState.needsAi
            if (uiState.isLoading) {
                ImasListSkeleton(rows = 12, thumb = SkeletonThumb.Square)
            } else if (uiState.listMode == SongListMode.ALBUMS) {
                AlbumGrid(albums = uiState.albums, onSelect = viewModel::drillIntoAlbum)
            } else if (uiState.listMode == SongListMode.SERIES) {
                SeriesGrid(series = uiState.series, onSelect = viewModel::drillIntoSeries)
            } else if (uiState.rows.isEmpty() && !offersChatGpt &&
                (uiState.searchText.isNotEmpty() || uiState.sheet.picked != null) &&
                uiState.filterNames.isNotEmpty()
            ) {
                // 検索欄の文 (か ChatGPT の答えの札) はあるが、ほかの絞り込みのせいで 0 曲。
                // 何で絞っているかと、外すと何曲かを出す。ChatGPT の答えは端末のマイマーク等を知らずに選ぶ。
                val count = if (uiState.searchText.isEmpty()) uiState.sheet.picked?.songIds?.size else uiState.textOnlyCount
                val after = when {
                    count == null -> ""
                    count == 0 -> L10n.Songs.listWithoutFiltersZero.resolve()
                    else -> L10n.Songs.listWithoutFilters(count = count).resolve()
                }
                ImasEmptyState(
                    icon = Icons.Filled.FilterList,
                    title = L10n.Events.listSearchEmptyTitle.resolve(),
                    message = L10n.Songs.listNarrowedToZero(filters = uiState.filterNames.joinToString("・"), rest = after).resolve(),
                    actionTitle = L10n.Songs.listRemoveFilters.resolve(),
                    onAction = viewModel::clearFilters
                )
            } else if (uiState.rows.isEmpty() && !offersChatGpt) {
                ImasEmptyState(
                    icon = Icons.Filled.FilterList,
                    title = if (uiState.searchText.isEmpty()) {
                        L10n.Songs.listFilterEmptyTitle.resolve()
                    } else {
                        L10n.Events.listSearchEmptyTitle.resolve()
                    },
                    message = if (uiState.searchText.isEmpty()) {
                        L10n.Songs.listFilterEmptyMessage.resolve()
                    } else {
                        L10n.Songs.listSearchEmpty(query = uiState.searchText).resolve()
                    }
                )
            } else {
                // 行の曲名に色を敷くのは、曲名の語が 1 つのときだけ (複数の語は 1 か所に並ばない)。
                val titleWord = uiState.query.words.singleOrNull()
                // 広い画面では本文幅を抑える (iOS の readableContentMargins と対)。
                ReadableWidth { readable ->
                    LazyColumn(modifier = Modifier.fillMaxSize(), contentPadding = readable) {
                        // 「近い曲」(語の一部だけが当たった曲) は、最初の 1 曲の手前に見出しを 1 回出す。
                        val firstNear = uiState.rows.indexOfFirst { it.near }
                        val exact = if (firstNear < 0) uiState.rows else uiState.rows.subList(0, firstNear)
                        val near = if (firstNear < 0) emptyList() else uiState.rows.subList(firstNear, uiState.rows.size)
                        items(exact, key = { it.song.song.id }) { row ->
                            SongListRow(row.song, row.note, titleWord, uiState, viewModel, onSongClick) {
                                playlistTarget = row.song.song
                            }
                        }
                        if (near.isNotEmpty()) {
                            item(key = "__near__") { ImasSectionHeader(title = L10n.Songs.listNear.resolve(), style = ImasSectionHeaderStyle.SMALL) }
                            items(near, key = { it.song.song.id }) { row ->
                                SongListRow(row.song, row.note, titleWord, uiState, viewModel, onSongClick) {
                                    playlistTarget = row.song.song
                                }
                            }
                        }
                        if (offersChatGpt) {
                            item(key = "__chatgpt__") {
                                ImasActionRow(
                                    title = L10n.Songs.listAskChatgpt.resolve(),
                                    icon = Icons.Outlined.ChatBubbleOutline,
                                    onClick = { naturalSearch = uiState.searchText }
                                )
                            }
                        }
                    }
                }
            }
        }
    }

    naturalSearch?.let {
        NaturalSearchSheet(
            initialQuery = it,
            onDismiss = { naturalSearch = null },
            // 一覧の札と、札にできなかった語を最初の発言の下に見せる。
            listContext = uiState.view?.let { view -> NaturalSearchListContext(view.chips, view.unmatchedWords) },
            onShowInList = { picked -> viewModel.showPicked(picked) }
        )
    }

    if (showFilter) {
        SongFilterSheet(
            current = uiState.sheet,
            currentListMode = uiState.listMode,
            brandIdsForPickers = uiState.query.brands,
            chipsFor = viewModel::chipsFor,
            onDismiss = { showFilter = false },
            onApply = { sheet, listMode ->
                viewModel.applySheet(sheet, listMode)
                showFilter = false
            }
        )
    }

    if (showTagFilter) {
        TagFilterSheet(
            initialSelection = uiState.selectedTags,
            onDismiss = { showTagFilter = false },
            onDone = { viewModel.applyTagFilter(it) }
        )
    }

    // 編集フォームはフルスクリーン Dialog に載せる (RecentEditsScreen → SetlistEditScreen と同じ)。
    if (showSongCreate) {
        ImasFullScreenDialog(onDismissRequest = { showSongCreate = false }) {
            SongEditScreen(
                // 1 ブランドに絞り込んでいる時だけ初期値にする (その文脈で追加するのが普通なので)。
                initialBrandId = uiState.query.brands.singleOrNull(),
                onDismiss = { showSongCreate = false },
                onSaved = {
                    showSongCreate = false
                    // admin が即時反映した時に一覧へ載るよう引き直す。
                    viewModel.init(context)
                }
            )
        }
    }

    if (showLoginPrompt) {
        CommunityLoginPromptDialog(
            message = L10n.Songs.listAddSignIn.resolve(),
            onDismiss = { showLoginPrompt = false }
        )
    }

    playlistTarget?.let { song ->
        Dialog(onDismissRequest = { playlistTarget = null }) {
            com.fugaif.imaslivedb.ui.playlists.AddToPlaylistSheet(
                song = song,
                onDismiss = { playlistTarget = null }
            )
        }
    }
}

/** 押す前のプレースホルダを入れ替える間隔。 */
private const val EXAMPLE_INTERVAL_MS = 4_000L

/**
 * 検索モード (欄を押したら一覧の代わりに出す)。上に「キャンセル」、大きな入力欄、その下に
 * 欄が空なら「最近」と「こんな探し方も」、打ち始めたら語の候補 (コア)。
 * 候補を押すと文を置き換える (確定はしない)。履歴・例を押すか検索キーで確定する。
 */
@Composable
private fun SongSearchMode(
    uiState: SongListUiState,
    examples: List<String>,
    prompt: String,
    transformation: ImasHighlightTransformation,
    onTextChange: (String) -> Unit,
    onCommit: (String) -> Unit,
    onCancel: () -> Unit,
    modifier: Modifier = Modifier
) {
    val focus = remember { FocusRequester() }
    LaunchedEffect(Unit) { focus.requestFocus() }
    Column(modifier.fillMaxSize().imePadding()) {
        Row(
            Modifier.fillMaxWidth().padding(horizontal = DS.Space.screen, vertical = DS.Space.gapTight),
            horizontalArrangement = Arrangement.End
        ) {
            ImasButton(title = L10n.Common.actionCancel.resolve(), onClick = onCancel, role = ImasButtonRole.PLAIN, size = ImasButtonSize.SMALL)
        }
        ImasSearchComposeField(
            text = uiState.searchText,
            onTextChange = onTextChange,
            prompt = prompt,
            onSubmit = { onCommit(uiState.searchText) },
            focusRequester = focus,
            visualTransformation = transformation,
            modifier = Modifier.padding(horizontal = DS.Space.screen, vertical = DS.Space.gap)
        )
        LazyColumn(Modifier.fillMaxWidth().weight(1f)) {
            if (uiState.searchText.isEmpty()) {
                if (uiState.history.isNotEmpty()) {
                    item(key = "__recent__") { ImasSectionHeader(title = L10n.Songs.searchRecent.resolve(), style = ImasSectionHeaderStyle.SMALL) }
                    items(uiState.history, key = { "h:$it" }) { text ->
                        ImasSearchTextRow(text = text, icon = Icons.Filled.History, onClick = { onCommit(text) })
                    }
                }
                item(key = "__examples__") { ImasSectionHeader(title = L10n.Songs.searchExamples.resolve(), style = ImasSectionHeaderStyle.SMALL) }
                items(examples, key = { "e:$it" }) { text ->
                    ImasSearchTextRow(text = text, icon = Icons.Filled.Search, onClick = { onCommit(text) })
                }
            } else if (uiState.suggestionsText == uiState.searchText) {
                items(uiState.suggestions, key = { "s:${it.kind}:${it.name}:${it.text}" }) { s ->
                    ImasSearchSuggestionRow(
                        kind = s.kind,
                        name = s.name,
                        detail = s.detail,
                        highlight = s.highlight?.let { it.start.toInt() until it.end.toInt() },
                        onClick = { onTextChange(s.text) }
                    )
                }
            }
        }
    }
}

/**
 * 検索欄の下の札 (1 段・横に流す)。種類の小さな字 + 名前 (+ 小さな添え字) + ×。
 * 札の中身 (種類・名前・添え字) はコアが組む。タグの札だけは名前をこちらの選択から引く
 * (コアはタグの id しか知らない)。
 */
@Composable
private fun SearchChipRow(uiState: SongListUiState, onRemove: (SearchChip) -> Unit) {
    val chips = uiState.chips
    if (chips.isEmpty()) return
    val tagNames = remember(uiState.selectedTags) { uiState.selectedTags.associate { it.id to it.name } }
    ImasChipRow(modifier = Modifier.padding(vertical = DS.Space.gapTight)) {
        chips.forEach { chip ->
            val name = if (chip.key.startsWith("tag:")) tagNames[chip.name] ?: chip.name else chip.name
            ImasConditionChip(kind = chip.kind, name = name, detail = chip.detail, onRemove = { onRemove(chip) })
        }
    }
}

/**
 * 一覧の 1 行。確実な一致とあいまい候補 (「もしかして」) で同じ見た目を使う。
 * 候補であることは行ではなく見出しで示すので、行の側は一切変えない。
 */
@Composable
private fun SongListRow(
    item: SongWithArtists,
    note: String?,
    titleWord: String?,
    uiState: SongListUiState,
    viewModel: SongListViewModel,
    onSongClick: (String) -> Unit,
    onAddToPlaylist: () -> Unit
) {
    // 行を引いて習熟度を付ける (iOS `MasterySwipeActions` と同じ)。左に引くと段が並び、最上段が
    // 画面の端 (指の届く位置) に来る。右に引くと「未設定」に戻す。長押しのメニューは一覧に付けない
    // (スクロールの途中の指を長押しと取り違え、一覧を流す邪魔になるため)。
    val scale = uiState.masteryScale
    val levels = remember(scale) { (1..scale.steps.toInt()).map { it.toUByte() } }
    ImasSwipe(
        leading = listOf(
            ImasSwipeAction(kind = ImasSwipeKind.UNDO, title = L10n.Components.masteryUnset.resolve()) { viewModel.setMastery(item.song.id, 0u) },
            ImasSwipeAction(kind = ImasSwipeKind.PLAYLIST, title = L10n.Events.playlistTitle.resolve()) { onAddToPlaylist() }
        ),
        trailing = levels.map { level ->
            ImasSwipeAction(
                kind = ImasSwipeKind.MEMO,
                title = scale.swipeLabel(level),
                id = "mastery_$level",
                showsIcon = false,
                tint = MasteryPalette.fill(level, scale.steps)
            ) { viewModel.setMastery(item.song.id, level) }
        },
        allowsFullSwipe = false
    ) {
    SongRow(
        title = item.song.title, songId = item.song.id,
        artistNames = item.artistNames,
        singerLabel = item.song.singerLabel,
        unitName = item.song.unitName,
        artworkUrl = item.song.artworkUrl,
        previewUrl = item.song.previewUrl,
        appleMusicId = item.song.appleMusicId,
        brandId = item.song.brandId,
        releaseDate = item.song.releaseDate,
        isMyPick = uiState.myPickSongIds.contains(item.song.id),
        collectedCount = uiState.collectedCounts[item.song.id],
        masteryLevel = uiState.masteryLevels[item.song.id] ?: 0u,
        masteryScale = uiState.masteryScale,
        tagVoteCount = if (uiState.query.mine.tags.size == 1) uiState.tagVoteCounts[item.song.id] else null,
        // 曲名の語に当たった箇所に色を敷く。
        searchMatch = titleWord?.let { SongRowMatch(text = it, scope = SongSearchMode.TITLE) },
        note = note,
        modifier = Modifier
            .fillMaxWidth()
            .clickable { onSongClick(item.song.id) }
            .padding(horizontal = DS.Space.screen, vertical = DS.Space.gapTight)
    )
    }
    // 68dp = 画面の余白 + 行頭のジャケ写の幅ぶん (SongRow 自身の余白と揃える)。
    ImasRowDivider(inset = DS.sp5 + 52.dp)
}

/**
 * タグ絞り込みの取得に失敗した (オフライン等) ことを知らせる札。
 *
 * 「タグに合致する曲が 0 件」との誤読を避けるため、VM は失敗時に一覧を空にせず
 * 絞り込み自体を見送る。ここでその状態を明示する。
 */
@Composable
private fun TagFilterErrorBanner(visible: Boolean) {
    if (!visible) return
    ImasNotice(
        kind = ImasNoticeKind.WARNING,
        message = L10n.Songs.listFailedTag.resolve(),
        modifier = Modifier.padding(horizontal = DS.Space.screen, vertical = DS.Space.note)
    )
}

/** 「歌詞がある曲のみ」の集合が取れなかった (オフライン等) ときの断り。一覧は絞られていない。 */
@Composable
private fun LyricsFilterErrorBanner(visible: Boolean) {
    if (!visible) return
    ImasNotice(
        kind = ImasNoticeKind.WARNING,
        message = L10n.Songs.listFailedLyrics.resolve(),
        modifier = Modifier.padding(horizontal = DS.Space.screen, vertical = DS.Space.note)
    )
}

/**
 * 「KAMISABI収録のみ」絞り込み中だけ出す所持コンプ (iOS `SongListView.kamisabiCompletionBanner` 相当)。
 *
 * **分母は `uiState.songs` を数えない。** KAMISABI はブランドごとの別商品 (ML/SideM/シャニ)
 * なので、表示行数を分母にすると (ブランド未選択のときは 3 商品合算の行数になり)
 * 実態と合わない数になる。分母の規則はコア一本 ([SongListViewModel] の
 * `kamisabiCompletion` = `SongRepository.fetchKamisabiCompletion` の値そのまま)。
 */
@Composable
private fun KamisabiCompletionBanner(uiState: SongListUiState) {
    val completion = uiState.kamisabiCompletion
    if (!uiState.query.hidden.kamisabiOnly || uiState.listMode != SongListMode.SONGS ||
        uiState.isLoading || completion == null
    ) {
        return
    }
    ImasText(
        kamisabiCompletionLabel(completion),
        ImasTextRole.SECTION_LABEL,
        modifier = Modifier.padding(horizontal = DS.Space.screen, vertical = DS.Space.gapTight)
    )
}
