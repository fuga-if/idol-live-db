package com.fugaif.imaslivedb.ui.events

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.automirrored.filled.List
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.filled.GraphicEq
import androidx.compose.material.icons.filled.Groups
import androidx.compose.material.icons.filled.History
import androidx.compose.material.icons.filled.IosShare
import androidx.compose.material.icons.filled.Mic
import androidx.compose.material.icons.filled.MoreVert
import androidx.compose.material.icons.filled.MusicNote
import androidx.compose.material.icons.filled.Schedule
import androidx.compose.material.icons.filled.Share
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalUriHandler
import androidx.lifecycle.viewmodel.compose.viewModel
import com.fugaif.imaslivedb.data.auth.canEdit
import com.fugaif.imaslivedb.data.auth.showEditAffordance
import com.fugaif.imaslivedb.data.auth.startCommunityEdit
import com.fugaif.imaslivedb.data.community.CommunityApi
import com.fugaif.imaslivedb.data.community.SetlistLikeService
import com.fugaif.imaslivedb.data.local.localWrite
import com.fugaif.imaslivedb.data.model.Event
import com.fugaif.imaslivedb.data.model.JstDay
import com.fugaif.imaslivedb.data.model.SetlistRow
import com.fugaif.imaslivedb.data.model.Show
import com.fugaif.imaslivedb.data.model.UserMark
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.articles.ArticleReadingSection
import com.fugaif.imaslivedb.ui.chatgpt.PrepDjSheet
import com.fugaif.imaslivedb.ui.components.ArtworkImage
import com.fugaif.imaslivedb.ui.components.CommunityLoginPromptDialog
import com.fugaif.imaslivedb.ui.components.Copyable
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyState
import com.fugaif.imaslivedb.ui.designsystem.ImasFullScreenDialog
import com.fugaif.imaslivedb.ui.designsystem.ImasLoadingState
import com.fugaif.imaslivedb.ui.designsystem.ImasQuiet
import com.fugaif.imaslivedb.ui.components.safeHttp
import com.fugaif.imaslivedb.ui.theme.imasPress
import com.fugaif.imaslivedb.ui.designsystem.ImasQuietBreadcrumb
import com.fugaif.imaslivedb.ui.designsystem.ImasQuietCrumb
import com.fugaif.imaslivedb.ui.designsystem.ImasQuietDay
import com.fugaif.imaslivedb.ui.designsystem.ImasQuietDays
import com.fugaif.imaslivedb.ui.designsystem.ImasQuietFootnote
import com.fugaif.imaslivedb.ui.designsystem.ImasQuietGroup
import com.fugaif.imaslivedb.ui.designsystem.ImasQuietMeta
import com.fugaif.imaslivedb.ui.designsystem.ImasQuietLink
import com.fugaif.imaslivedb.ui.designsystem.ImasEventBanner
import com.fugaif.imaslivedb.ui.designsystem.ImasEventBannerViewer
import com.fugaif.imaslivedb.ui.designsystem.ImasQuietSectionHeader
import com.fugaif.imaslivedb.ui.designsystem.ImasQuietSegment
import com.fugaif.imaslivedb.ui.designsystem.ImasQuietSimpleSongRow
import com.fugaif.imaslivedb.ui.designsystem.ImasQuietSongMark
import com.fugaif.imaslivedb.ui.designsystem.ImasQuietSongRow
import com.fugaif.imaslivedb.ui.designsystem.ImasQuietTabs
import com.fugaif.imaslivedb.ui.designsystem.ImasQuietTitle
import com.fugaif.imaslivedb.ui.designsystem.ImasValueRow
import com.fugaif.imaslivedb.ui.designsystem.imasQuietDivider
import com.fugaif.imaslivedb.ui.edit.EventEditScreen
import com.fugaif.imaslivedb.ui.edit.RecordHistorySheet
import com.fugaif.imaslivedb.ui.edit.SetlistEditScreen
import com.fugaif.imaslivedb.ui.edit.ShowEditScreen
import com.fugaif.imaslivedb.ui.filtered.EventFilterKind
import com.fugaif.imaslivedb.ui.playlists.SpotifyExportSheet
import com.fugaif.imaslivedb.ui.playlists.SpotifyExportSong
import com.fugaif.imaslivedb.ui.polls.PollCreateSheet
import com.fugaif.imaslivedb.ui.share.SetlistCommentComposeSheet
import com.fugaif.imaslivedb.ui.share.SocialShare
import com.fugaif.imaslivedb.ui.theme.AppPreferences
import com.fugaif.imaslivedb.ui.theme.BrandColors
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasThemeProvider
import com.fugaif.imaslivedb.ui.theme.displayName
import com.fugaif.imaslivedb.ui.theme.joined
import kotlinx.coroutines.launch
import uniffi.imas_core.PerformerNameMode
import uniffi.imas_core.PollCardTarget
import uniffi.imas_core.PollSubjectKind
import uniffi.imas_core.RowNoteTone
import uniffi.imas_core.SetlistDisplayMode
import uniffi.imas_core.SetlistShareInput
import uniffi.imas_core.ShowCreditLine
import uniffi.imas_core.ShowCreditRole
import uniffi.imas_core.ShowPageTab
import uniffi.imas_core.dateLabel
import uniffi.imas_core.setlistDisplayModeIsCompact
import uniffi.imas_core.setlistDisplayModes
import uniffi.imas_core.shareEventText
import uniffi.imas_core.shareSetlistText
import uniffi.imas_core.showPageDayDate
import uniffi.imas_core.showPageDefaultShowIndex
import uniffi.imas_core.showPagePerformerLine
import uniffi.imas_core.showPageTabs
import uniffi.imas_core.showPageTitle
import uniffi.imas_core.showPageVenueLine
import uniffi.imas_core.songPagerStartIndex
import uniffi.imas_core.songPagerTexts
import uniffi.imas_core.viewingMarksOffered

/**
 * 公演の画面。ライブ (公演) とセトリを 1 つの画面にまとめたもの。iOS `ShowPageView` と対。
 *
 * 以前はライブの画面 (出演・日の一覧) とセトリの画面 (日ごと) に分かれていて、日を選ぶためだけに
 * 1 画面あり、出演を見るには 1 つ戻る必要があった。いまは日 (DAY1・DAY2) を頭の切り替えで行き来し、
 * タブはセットリスト・出演・公演情報・参加レポの 4 つ (これからの公演だけ「予想」が加わる)。
 *
 * - セットリストは読むだけ。記録のボタン・印・入力は置かず、記録の前後で見た目を変えない。
 * - 自分の記録 (見た記録・座席・折ったサイリウム) は「参加レポ」にまとめる。
 * - どのタブを出すか・名前の分け方・見た記録の読み方はコア (`domain/show_page.rs`)。
 *   見た目は `ImasQuiet*` (docs/DESIGN_SYSTEM.md「公演の画面」)。
 *
 * 入口は 2 つ: ライブから開く ([eventId]。どの日を出すかは画面が決める) と、公演から開く ([showId]。その日で開く)。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ShowPageScreen(
    eventId: String? = null,
    showId: String? = null,
    onBack: () -> Unit,
    onSongClick: (String) -> Unit,
    onIdolClick: (String) -> Unit,
    /** 会場/日付の行から「同じ会場・同じ日の公演一覧」へ (kind は [com.fugaif.imaslivedb.ui.filtered.ShowFilterKind])。 */
    onFilteredShowsClick: (String, String) -> Unit = { _, _ -> },
    /** パンくずとブランド/年度の行から「同じ条件のライブ一覧」へ (kind は [EventFilterKind])。 */
    onFilteredEventsClick: (String, String) -> Unit = { _, _ -> },
    /** 公演情報の衣装行から、その衣装の着用公演一覧へ (引数は costume id)。 */
    onCostumeClick: (String) -> Unit = {},
    /** 「このお題」の行から、お題の詳細へ。 */
    onPollClick: (String) -> Unit = {},
    /** true なら予想タブで開く (プロデュースの「次のライブ」→「セトリを予想」)。 */
    opensPrediction: Boolean = false
) {
    val context = LocalContext.current
    val module = remember { AppModule.from(context) }
    val scope = rememberCoroutineScope()
    val entryKey = eventId ?: "show:$showId"

    // 公演から開いたときは、まず親のライブを引く。
    val resolvedEventId by produceState(eventId, eventId, showId) {
        if (value == null && showId != null) value = module.eventRepository.fetchShowInfo(showId)?.show?.eventId
    }
    val eventVM: EventDetailViewModel = viewModel(key = "show_page_$entryKey")
    val eventState by eventVM.uiState.collectAsState()
    // 編集後の読み直しの鍵 (編集は裏で DB を書き換えるので、画面に残っている値を引き直す)。
    var reloadToken by remember(entryKey) { mutableIntStateOf(0) }
    // 編集フォームには Event の行そのものが要る。
    var eventRecord by remember(entryKey) { mutableStateOf<Event?>(null) }
    LaunchedEffect(resolvedEventId, reloadToken) {
        val id = resolvedEventId ?: return@LaunchedEffect
        eventVM.load(context, id)
        eventRecord = module.eventRepository.fetchEvent(id)
    }
    // 利用者が取り込んだライブのバナー (頭の上に切らずに出す。押すと全画面)。
    val bannerState by module.eventBannerStore.state.collectAsState()
    val bannerFile = resolvedEventId?.takeIf { it in bannerState.entries }?.let { module.eventBannerStore.bannerFile(it) }
    // 公式ページ。取り込んだバナーの JSON にあればそれ、無ければライブに登録された案内の URL。
    val officialPage = resolvedEventId?.takeIf { it in bannerState.entries }?.let { module.eventBannerStore.pageUrl(it) }
        ?: safeHttp(eventState.ticketUrl)
    var showBannerFull by remember(entryKey) { mutableStateOf(false) }
    val uriHandler = LocalUriHandler.current

    val shows = eventState.shows
    // 選んでいる日 (公演 id)。ライブから開いたときは、読めてからコアが決めた日にする。
    var selectedShowId by rememberSaveable(entryKey) { mutableStateOf(showId.orEmpty()) }
    LaunchedEffect(shows) {
        if (selectedShowId.isEmpty()) {
            showPageDefaultShowIndex(shows.map { it.date }, JstDay.today())?.toInt()
                ?.let { shows.getOrNull(it) }?.let { selectedShowId = it.id }
        }
    }
    val show: Show? = shows.firstOrNull { it.id == selectedShowId } ?: shows.firstOrNull()

    // 日ごとのセトリの読み込み。日を行き来しても読み直さないよう、公演ごとに ViewModel を持つ。
    val setlistVM: SetlistViewModel? = show?.let { viewModel(key = it.id, factory = SetlistViewModel.factory(it.id)) }
    val uiState = setlistVM?.uiState?.collectAsState()?.value ?: SetlistUiState()
    val marks = setlistVM?.showMarks?.collectAsState()?.value ?: ShowMarks()
    val likes = setlistVM?.likes?.collectAsState()?.value ?: emptyMap()
    val glowsticks = setlistVM?.glowsticks?.collectAsState()?.value ?: GlowstickState()
    val displayMode by SetlistViewPrefs.displayMode(context).collectAsState()
    val voteLoginPrompt = setlistVM?.loginPrompt?.collectAsState()?.value ?: false
    val authState by module.authService.state.collectAsState()
    // 権限フラグは認証状態が変わった時だけコアへ問い合わせる (data/auth/EditPermission.kt のヘッダ参照)。
    val canShowEditActions = remember(authState) { authState.showEditAffordance }
    val isSignedIn = remember(authState) { authState.canEdit }

    // 歌唱者をどの名前で出すか・「配信も回収に含める」。**行の添え物と回収の答えがこれで変わる**ので、
    // 読み込みの鍵に入れて設定変更に追従させる。
    val performerName = AppPreferences.performerName
    LaunchedEffect(setlistVM, performerName, AppPreferences.includeStreamInCollection) {
        setlistVM?.load(performerName, AppPreferences.includeStreamInCollection)
    }
    val setlist = uiState.setlist
    val hasSetlist = setlist.isNotEmpty()
    // 「良かった」投票。セトリが埋まっている公演だけ取りに行く。
    LaunchedEffect(setlistVM, hasSetlist) { if (hasSetlist) setlistVM?.refreshLikes() }

    // 公演ページ末尾の奥付 (セトリ・歌唱者を入れた人) と、閲覧の記録 (1 端末 1 週 1 公演 1 回)。
    var creditLines by remember(show?.id) { mutableStateOf<List<ShowCreditLine>>(emptyList()) }
    LaunchedEffect(show?.id) {
        val id = show?.id ?: return@LaunchedEffect
        creditLines = module.contributionFeedbackService.creditLines(id)
        module.contributionFeedbackService.reportShowView(id)
    }
    // 入口の名前 (予習 / 復習) と、出すかどうかはコアが決める。セトリが入ったら引き直す。
    val prepDjLabel by produceState<String?>(null, show?.id, hasSetlist) {
        value = show?.id?.let { id -> runCatching { module.prepDjRunner.entryLabel(id) }.getOrNull() }
    }

    // ライブに付ける印 (お気に入り・円盤) と、担当。
    val userMarks = module.userMarkRepository
    var favoriteOn by remember(entryKey) { mutableStateOf(false) }
    var discOn by remember(entryKey) { mutableStateOf(false) }
    var myPickIdolIds by remember { mutableStateOf<Set<String>>(emptySet()) }
    LaunchedEffect(resolvedEventId) {
        val id = resolvedEventId ?: return@LaunchedEffect
        favoriteOn = userMarks.isOn(UserMark.EVENT, id, UserMark.FAVORITE)
        discOn = userMarks.isOn(UserMark.EVENT, id, UserMark.OWNED)
        myPickIdolIds = userMarks.pickedIdolIds()
    }
    val viewingOffered = remember(shows) {
        shows.isNotEmpty() && viewingMarksOffered(shows.map { it.date }, JstDay.today())
    }

    // 画面がまとう色。合同ライブは中立。
    val seed: String? = if (eventState.isJoint) null else eventState.brandColorHex
    val brand = eventState.brandId
    val seedHex = BrandColors.hex(brand)

    // 曲名と歌唱者だけに絞る形か (スクリーンショット向け)。頭とセトリだけを出す。
    val simpleMode = setlistDisplayModeIsCompact(displayMode)
    // 公演が未来か (今日も含む)。「今日」は JST 固定 — 端末ローカルの TZ だと海外で 1 日ずれる。
    val isFuture = show?.date?.let { JstDay.isTodayOrLater(it) } ?: false
    val tabs = remember(isFuture, hasSetlist) { showPageTabs(isFuture, hasSetlist) }
    var selectedTab by rememberSaveable(entryKey) {
        mutableStateOf(if (opensPrediction) ShowPageTab.PREDICTION else ShowPageTab.SETLIST)
    }
    // いま中身を出すタブ。選んでいたタブが出せないとき (日を替えたら予想が無い等) は先頭。
    val candidates = tabs.map { it.tab }
        .filter { !simpleMode || it == ShowPageTab.SETLIST || it == ShowPageTab.PREDICTION }
    val currentTab = if (selectedTab in candidates) selectedTab else candidates.firstOrNull() ?: ShowPageTab.SETLIST

    val titleParts = remember(eventState.eventName, show?.name) {
        showPageTitle(eventState.eventName.ifEmpty { show?.name.orEmpty() })
    }
    val venueLine = show?.let {
        showPageVenueLine(
            titleParts.qualifier,
            uiState.venues.displayName(it) ?: it.venue,
            // 日が 1 つだけなら切り替えを出さないので、日付はここに添える。
            if (shows.size > 1) null else dateLabel(it.date, JstDay.today())
        )
    }.orEmpty()
    // 感想カードに載せる名前。ライブ名と公演名を重ねる (同じ言葉を 2 度書かない)。
    val shareName = show?.let { s ->
        if (eventState.eventName.isNotEmpty() && !s.name.contains(eventState.eventName)) "${eventState.eventName} ${s.name}" else s.name
    } ?: eventState.eventName

    var menuOpen by remember { mutableStateOf(false) }
    var showSetlistEdit by remember { mutableStateOf(false) }
    var showEventEdit by remember { mutableStateOf(false) }
    var showShowEdit by remember { mutableStateOf(false) }
    var showShowCreate by remember { mutableStateOf(false) }
    var showSetlistHistory by remember { mutableStateOf(false) }
    var showEventHistory by remember { mutableStateOf(false) }
    var showSpotifyExport by remember { mutableStateOf(false) }
    var showPrepDj by remember { mutableStateOf(false) }
    var showPollCreate by remember { mutableStateOf(false) }
    var showEditLogin by remember { mutableStateOf(false) }
    var commentShareItem by remember { mutableStateOf<SetlistRow?>(null) }
    // 1 曲ずつ振り返る画面 (開いているかと、いま見ている曲の添字)。曲の詳細へ進んで戻ったとき、同じ曲で開き直す。
    var songPagerOpen by rememberSaveable(entryKey) { mutableStateOf(false) }
    var songPagerIndex by rememberSaveable(entryKey) { mutableIntStateOf(0) }
    val pagerTexts = remember { songPagerTexts() }
    /** 1 曲ずつ振り返る画面を開く。押した行があればその曲から、無ければ 1 曲目から (位置を決めるのはコア)。 */
    fun openSongPager(item: SetlistRow?) {
        if (setlist.isEmpty()) return
        songPagerIndex = songPagerStartIndex(setlist.map { it.id }, item?.id).toInt()
        songPagerOpen = true
    }
    val report = rememberShowReportState()
    show?.let { ShowReportNotesLoader(it.id, report) }

    /** 編集導線の共通ゲート。未ログインならログイン誘導、BAN は無反応 (導線自体を隠している)。 */
    fun startEdit(present: () -> Unit) =
        authState.startCommunityEdit(promptLogin = { showEditLogin = true }, present = present)

    ImasThemeProvider(seed = seed, brand = brand) {
        Scaffold(
            containerColor = DS.bg,
            topBar = {
                TopAppBar(
                    // 頭に公演名を大きく出しているので、バーの題は重ねない (iOS と同じ)。
                    title = {},
                    colors = TopAppBarDefaults.topAppBarColors(containerColor = DS.bg, scrolledContainerColor = DS.bg),
                    navigationIcon = {
                        IconButton(onClick = onBack) {
                            Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = L10n.Common.actionBack.resolve())
                        }
                    },
                    actions = {
                        IconButton(onClick = {
                            // 文面と URL はコアが作る。曲目を何曲で畳むかも、公演名とライブ名の重ね方もコア。
                            val text = show?.let { s ->
                                shareSetlistText(SetlistShareInput(
                                    showId = s.id, showName = s.name,
                                    eventName = eventState.eventName.ifEmpty { null },
                                    date = s.date,
                                    venue = uiState.venues.displayName(s) ?: s.venue,
                                    songTitles = setlist.map { it.songTitle }
                                ))
                            } ?: resolvedEventId?.let { shareEventText(it, eventState.eventName) }
                            if (text != null) SocialShare.shareText(context, text)
                        }) {
                            Icon(Icons.Filled.Share, contentDescription = L10n.Events.menuShareShow.resolve())
                        }
                        IconButton(onClick = { menuOpen = true }) {
                            Icon(Icons.Filled.MoreVert, contentDescription = L10n.Events.menuMoreA11y.resolve())
                        }
                        DropdownMenu(expanded = menuOpen, onDismissRequest = { menuOpen = false }) {
                            // 並びも文言もコア (setlistDisplayModes) が持つ。いま選んでいるものにチェックが付く。
                            setlistDisplayModes().forEach { option ->
                                DropdownMenuItem(
                                    text = { Text(option.label) },
                                    leadingIcon = {
                                        Icon(if (option.mode == displayMode) Icons.Filled.Check else Icons.AutoMirrored.Filled.List, null)
                                    },
                                    onClick = { menuOpen = false; SetlistViewPrefs.setDisplayMode(context, option) }
                                )
                            }
                            if (canShowEditActions) {
                                if (show != null) {
                                    DropdownMenuItem(
                                        text = { Text(L10n.Events.menuEditSetlist.resolve()) },
                                        leadingIcon = { Icon(Icons.Filled.Edit, null) },
                                        onClick = { menuOpen = false; startEdit { showSetlistEdit = true } }
                                    )
                                    DropdownMenuItem(
                                        text = { Text(L10n.Events.menuEditShow.resolve()) },
                                        onClick = { menuOpen = false; startEdit { showShowEdit = true } }
                                    )
                                }
                                DropdownMenuItem(
                                    text = { Text(L10n.Events.menuAddShow.resolve()) },
                                    onClick = { menuOpen = false; startEdit { showShowCreate = true } }
                                )
                                DropdownMenuItem(
                                    text = { Text(L10n.Events.menuEditEvent.resolve()) },
                                    enabled = eventRecord != null,
                                    onClick = { menuOpen = false; startEdit { showEventEdit = true } }
                                )
                            }
                            if (isSignedIn && show != null) {
                                DropdownMenuItem(
                                    text = { Text(L10n.Events.menuMakePoll.resolve()) },
                                    onClick = { menuOpen = false; showPollCreate = true }
                                )
                            }
                            if (show != null) {
                                DropdownMenuItem(
                                    text = { Text(L10n.Events.menuSetlistHistory.resolve()) },
                                    leadingIcon = { Icon(Icons.Filled.History, null) },
                                    onClick = { menuOpen = false; showSetlistHistory = true }
                                )
                            }
                            DropdownMenuItem(
                                text = { Text(L10n.Events.menuEventHistory.resolve()) },
                                leadingIcon = { Icon(Icons.Filled.History, null) },
                                onClick = { menuOpen = false; showEventHistory = true }
                            )
                            // 開催前は予測の上位を流れに並べ (予習)、セトリがあれば披露順に流す (復習)。
                            prepDjLabel?.let { label ->
                                DropdownMenuItem(
                                    text = { Text(label) },
                                    leadingIcon = { Icon(Icons.Filled.GraphicEq, null) },
                                    onClick = { menuOpen = false; showPrepDj = true }
                                )
                            }
                            if (hasSetlist) {
                                DropdownMenuItem(
                                    text = { Text(L10n.Events.menuSpotify.resolve()) },
                                    leadingIcon = { Icon(Icons.Filled.IosShare, null) },
                                    onClick = { menuOpen = false; showSpotifyExport = true }
                                )
                            }
                        }
                    }
                )
            }
        ) { innerPadding ->
            if (eventState.isLoading) {
                ImasLoadingState(Modifier.fillMaxSize().padding(innerPadding))
                return@Scaffold
            }
            val listState = rememberLazyListState()
            // タブの見出しが何番目の行か (見えている間に覚えておく。上へ流れると見える行から消えるため)。
            var tabsIndex by remember { mutableIntStateOf(-1) }
            LaunchedEffect(listState) {
                snapshotFlow { listState.layoutInfo.visibleItemsInfo.firstOrNull { it.key == "tabs" }?.index }
                    .collect { if (it != null) tabsIndex = it }
            }
            // タブを替えたら、前のタブで下まで流していても次のタブは頭 (タブの見出しの下) から見せる。
            LaunchedEffect(currentTab) {
                val idx = tabsIndex
                if (idx >= 0 && (idx < listState.firstVisibleItemIndex ||
                        (idx == listState.firstVisibleItemIndex && listState.firstVisibleItemScrollOffset > 0))
                ) listState.scrollToItem(idx)
            }
            // 1 曲ずつ振り返る画面でめくったら、下の一覧もその曲の行へ送っておく (閉じたとき同じ曲に戻る)。
            LaunchedEffect(songPagerOpen, songPagerIndex) {
                if (!songPagerOpen || currentTab != ShowPageTab.SETLIST) return@LaunchedEffect
                val target = setlist.getOrNull(songPagerIndex) ?: return@LaunchedEffect
                // 頭・日の切り替え・タブのあとに、区切りごとの見出しと曲の行が並ぶ。
                var position = 1 + (if (shows.size > 1) 1 else 0) + (if (simpleMode) 0 else 1)
                for (section in uiState.sections) {
                    position += 1
                    val at = section.items.indexOfFirst { it.id == target.id }
                    if (at >= 0) {
                        listState.scrollToItem(position + at, -listState.layoutInfo.viewportSize.height / 3)
                        break
                    }
                    position += section.items.size
                }
            }
            LazyColumn(state = listState, modifier = Modifier.fillMaxSize().padding(innerPadding)) {
                if (bannerFile != null) {
                    item(key = "banner") {
                        ImasEventBanner(bannerFile, Modifier.imasPress(onClickLabel = L10n.Events.pageBannerFullA11y.resolve()) { showBannerFull = true })
                    }
                }
                item(key = "head") {
                    Column(Modifier.fillMaxWidth().padding(start = ImasQuiet.headInset, end = ImasQuiet.headInset, top = ImasQuiet.headTop)) {
                        // 上の階層 (ブランド › ツアー) へのパンくず。現在地 (公演) はすぐ下の大見出しが言う。
                        val crumbs = buildList {
                            val brandName = eventState.brandShortName
                            if (!eventState.isJoint && brand != null && brandName != null) {
                                add(ImasQuietCrumb("brand", brandName) { onFilteredEventsClick(EventFilterKind.BRAND, brand) })
                            }
                            titleParts.tour?.let { tour ->
                                add(ImasQuietCrumb("tour", tour) { onFilteredEventsClick(EventFilterKind.TOUR, tour) })
                            }
                        }
                        if (crumbs.isNotEmpty()) ImasQuietBreadcrumb(crumbs)
                        Copyable(eventState.eventName.ifEmpty { titleParts.title }, label = L10n.Events.menuCopyName.resolve()) {
                            ImasQuietTitle(
                                title = titleParts.title,
                                isFavorite = favoriteOn,
                                onToggleFavorite = {
                                    val id = resolvedEventId ?: return@ImasQuietTitle
                                    scope.launch {
                                        localWrite(L10n.Events.writeFavorite.text()) { userMarks.toggle(UserMark.EVENT, id, UserMark.FAVORITE) }
                                            ?.let { favoriteOn = it }
                                    }
                                },
                                modifier = Modifier.padding(top = ImasQuiet.titleTop)
                            )
                        }
                        if (venueLine.isNotEmpty()) ImasQuietMeta(venueLine, Modifier.padding(top = ImasQuiet.metaTop))
                        if (officialPage != null) {
                            ImasQuietLink(
                                title = L10n.Events.menuOpenOfficial.resolve(),
                                onClick = { runCatching { uriHandler.openUri(officialPage) } },
                                modifier = Modifier.padding(top = ImasQuiet.daysTop)
                            )
                        }
                    }
                }
                if (shows.size > 1) {
                    item(key = "days") {
                        ImasQuietDays(
                            items = shows.map { ImasQuietDay(it.id, it.name, showPageDayDate(it.date)) },
                            selection = show?.id ?: selectedShowId,
                            onSelect = { selectedShowId = it },
                            modifier = Modifier.padding(top = ImasQuiet.daysTop)
                        )
                    }
                }
                if (show == null || setlistVM == null) {
                    // 公演がまだ 1 つも無いライブ (登録したばかり)。
                    item(key = "no_shows") {
                        ImasEmptyState(
                            icon = Icons.Filled.Mic,
                            title = L10n.Events.pageNoShowTitle.resolve(),
                            message = if (canShowEditActions) L10n.Events.pageNoShowMessage.resolve() else null,
                            actionTitle = if (canShowEditActions) L10n.Events.menuAddShow.resolve() else null,
                            onAction = if (canShowEditActions) ({ startEdit { showShowCreate = true } }) else null,
                            modifier = Modifier.padding(top = ImasQuiet.groupTop)
                        )
                    }
                    return@LazyColumn
                }
                if (!simpleMode) {
                    item(key = "tabs") {
                        ImasQuietTabs(
                            labels = tabs.map { it.label },
                            selection = tabs.indexOfFirst { it.tab == currentTab }.coerceAtLeast(0),
                            onSelect = { index -> tabs.getOrNull(index)?.let { selectedTab = it.tab } },
                            modifier = Modifier.padding(top = ImasQuiet.tabsTop)
                        )
                    }
                }
                if (uiState.isLoading) {
                    // 日を替えた直後 (その日のセトリをまだ読んでいる)。頭と日の切り替えは出したままにする。
                    item(key = "show_loading") { ImasLoadingState(Modifier.fillMaxWidth().padding(top = ImasQuiet.sectionTop)) }
                    return@LazyColumn
                }
                when (currentTab) {
                    ShowPageTab.SETLIST -> setlistTab(
                        uiState = uiState,
                        simpleMode = simpleMode,
                        isDetailed = displayMode == SetlistDisplayMode.DETAILED,
                        canShowEditActions = canShowEditActions,
                        seedHex = seedHex,
                        onStartEdit = { startEdit { showSetlistEdit = true } },
                        performerName = performerName,
                        myPickIdolIds = myPickIdolIds,
                        likes = likes,
                        onToggleLike = { setlistVM.toggleLike(it) },
                        onSongClick = onSongClick,
                        pagerEntryTitle = pagerTexts.enter,
                        onOpenPager = { openSongPager(it) },
                        onLongPress = { commentShareItem = it },
                        creditLines = creditLines
                    )
                    ShowPageTab.PREDICTION -> {
                        item(key = "prediction") { SetlistPredictionSection(showId = show.id, seed = seedHex) }
                        if (!hasSetlist) {
                            item(key = "prediction_empty") {
                                ImasEmptyState(
                                    icon = Icons.Filled.Schedule, title = L10n.Events.pageBeforeShowTitle.resolve(),
                                    message = L10n.Events.pageBeforeShowMessage.resolve(), seed = seedHex
                                )
                            }
                        }
                    }
                    ShowPageTab.CAST -> {
                        item(key = "cast_top") { Spacer(Modifier.height(ImasQuiet.groupTop)) }
                        castSection(eventState, seed, brand, focusShowId = show.id.takeIf { shows.size > 1 }, onIdolClick = onIdolClick)
                        item(key = "cast_tail") { Spacer(Modifier.height(ImasQuiet.tail)) }
                    }
                    ShowPageTab.INFO -> {
                        // その日の公演のこと (会場・キャパ・配信・日付・チケットの価格) → ライブ全体のこと。
                        item(key = "venue_date") {
                            Box(Modifier.padding(top = ImasQuiet.groupTop)) {
                                VenueDateCard(show = show, venues = uiState.venues, brandId = brand, onFilteredShowsClick = onFilteredShowsClick)
                            }
                        }
                        if (uiState.tickets.isNotEmpty()) {
                            item(key = "tickets") { Box(Modifier.padding(top = DS.Space.screen)) { ShowTicketPrices(uiState.tickets) } }
                        }
                        resolvedEventId?.let { id ->
                            item(key = "article") {
                                ArticleReadingSection("event", id, eventState.eventName, modifier = Modifier.padding(top = DS.Space.screen, bottom = DS.Space.screen))
                            }
                            infoSection(
                                eventState, seed, brand, brand, onFilteredEventsClick, onCostumeClick, id, onPollClick,
                                discOn = discOn.takeIf { viewingOffered },
                                onDiscChange = { value ->
                                    scope.launch {
                                        localWrite(L10n.Events.writeOwnedDisc.text()) { userMarks.setOn(UserMark.EVENT, id, UserMark.OWNED, value) }
                                            ?.let { discOn = value }
                                    }
                                }
                            )
                        }
                        item(key = "info_tail") { Spacer(Modifier.height(ImasQuiet.tail)) }
                    }
                    ShowPageTab.REPORT -> showReportTab(
                        show = show, setlist = setlist, marks = marks,
                        collection = uiState.collectionSummary, glowsticks = glowsticks,
                        viewModel = setlistVM, report = report,
                        onWrite = { scope.launch { report.startWriting(module, show.id) } }
                    )
                }
            }
        }

        if (show != null && setlistVM != null) {
            ShowReportPresentations(show = show, marks = marks, glowsticks = glowsticks, viewModel = setlistVM, report = report)
        }
    }

    if (songPagerOpen && setlistVM != null) {
        ImasThemeProvider(seed = seed, brand = brand) {
            ShowPageSongPager(
                uiState = uiState, likes = likes, glowsticks = glowsticks, viewModel = setlistVM,
                index = songPagerIndex, onIndexChange = { songPagerIndex = it },
                performerName = performerName, myPickIdolIds = myPickIdolIds, seedHex = seedHex,
                onOpenSong = onSongClick,
                onDismiss = { songPagerOpen = false }
            )
        }
    }
    commentShareItem?.let { item ->
        SetlistCommentComposeSheet(
            songTitle = item.songTitle,
            showName = shareName,
            showDate = show?.date,
            // 感想カードの差し色。ブランドカラーを hex で渡す (ブランド ID のままだと色エンジンがニュートラルへ落ちる)。
            seed = seedHex,
            artworkUrl = item.artworkUrl,
            onDismiss = { commentShareItem = null }
        )
    }
    if (voteLoginPrompt || showEditLogin) {
        CommunityLoginPromptDialog(
            message = L10n.Events.pageSignInRequired.resolve(),
            onDismiss = { showEditLogin = false; setlistVM?.dismissLoginPrompt() }
        )
    }
    if (showPollCreate && show != null) {
        PollCreateSheet(
            onDismiss = { showPollCreate = false },
            onCreated = {},
            initialSubject = CommunityApi.PollSubject(PollSubjectKind.SHOW, show.id),
            initialTarget = PollCardTarget.PERFORMANCE
        )
    }
    // 編集フォームはフルスクリーン Dialog に載せる。
    if (showSetlistEdit && show != null) {
        ImasFullScreenDialog(onDismissRequest = { showSetlistEdit = false }) {
            SetlistEditScreen(
                show = show,
                eventName = eventState.eventName,
                onDismiss = { showSetlistEdit = false },
                onSaved = { showSetlistEdit = false; setlistVM?.reload() }
            )
        }
    }
    if (showBannerFull && bannerFile != null) {
        ImasEventBannerViewer(bannerFile) { showBannerFull = false }
    }

    val editingEvent = eventRecord
    if (showEventEdit && editingEvent != null) {
        ImasFullScreenDialog(onDismissRequest = { showEventEdit = false }) {
            EventEditScreen(
                original = editingEvent,
                onDismiss = { showEventEdit = false },
                onSaved = { showEventEdit = false; reloadToken++ }
            )
        }
    }
    if (showShowEdit && show != null) {
        ImasFullScreenDialog(onDismissRequest = { showShowEdit = false }) {
            ShowEditScreen(
                original = show,
                eventId = show.eventId,
                onDismiss = { showShowEdit = false },
                onSaved = { showShowEdit = false; reloadToken++; setlistVM?.reload() }
            )
        }
    }
    val createEventId = resolvedEventId
    if (showShowCreate && createEventId != null) {
        ImasFullScreenDialog(onDismissRequest = { showShowCreate = false }) {
            ShowEditScreen(
                eventId = createEventId,
                // 既存公演数を初期の並び順にする (末尾に足すのが普通なので)。
                suggestedSortOrder = shows.size,
                onDismiss = { showShowCreate = false },
                onSaved = { showShowCreate = false; reloadToken++ }
            )
        }
    }
    if (showPrepDj && show != null) {
        PrepDjSheet(showId = show.id, onDismiss = { showPrepDj = false })
    }
    if (showSpotifyExport) {
        SpotifyExportSheet(
            name = show?.name.orEmpty(),
            songs = setlist.map { SpotifyExportSong(it.songId, it.songTitle) },
            onDismiss = { showSpotifyExport = false }
        )
    }
    if (showSetlistHistory && show != null) {
        SetlistEditHistorySheet(showId = show.id, showName = show.name, onDismiss = { showSetlistHistory = false })
    }
    val historyEventId = resolvedEventId
    if (showEventHistory && historyEventId != null) {
        RecordHistorySheet(recordType = "Event", recordName = historyEventId, onDismiss = { showEventHistory = false })
    }
}

/**
 * セットリストタブの中身: 区切りごとの見出しと面 (曲ごとに一覧の行を分ける) → 奥付。
 * セトリが無ければ「セトリ未登録」。どこで切るか・見出しはコア (`SetlistRowMetaRecord`)。
 */
private fun LazyListScope.setlistTab(
    uiState: SetlistUiState,
    simpleMode: Boolean,
    isDetailed: Boolean,
    canShowEditActions: Boolean,
    seedHex: String?,
    onStartEdit: () -> Unit,
    performerName: PerformerNameMode,
    myPickIdolIds: Set<String>,
    likes: Map<String, SetlistLikeService.LikeEntry>,
    onToggleLike: (String) -> Unit,
    onSongClick: (String) -> Unit,
    /** 最初の見出しの右の入口の言葉 (`1曲ずつ見る`)。 */
    pagerEntryTitle: String,
    /** 1 曲ずつ振り返る画面を開く (行を押したらその曲から、見出しの入口は null = 1 曲目から)。 */
    onOpenPager: (SetlistRow?) -> Unit,
    onLongPress: (SetlistRow) -> Unit,
    creditLines: List<ShowCreditLine>
) {
    if (uiState.setlist.isEmpty()) {
        item(key = "empty") {
            ImasEmptyState(
                icon = Icons.Filled.MusicNote,
                title = L10n.Events.pageNoSetlistTitle.resolve(),
                message = L10n.Events.pageNoSetlistMessage.resolve(),
                seed = seedHex,
                actionTitle = if (canShowEditActions) L10n.Events.pageAddSetlist.resolve() else null,
                onAction = if (canShowEditActions) onStartEdit else null,
                modifier = Modifier.padding(top = ImasQuiet.groupTop)
            )
        }
        return
    }
    uiState.sections.forEachIndexed { sectionIndex, section ->
        // 同じ見出しが 2 度来ても鍵がぶつからないよう、塊の順番を鍵にする。
        item(key = "section_$sectionIndex") {
            // 最初の見出しの右に「1曲ずつ見る」(1 曲目から開く)。シンプル表示は撮るための形なので置かない。
            ImasQuietSectionHeader(
                section.sectionName,
                Modifier.padding(top = ImasQuiet.sectionTop, bottom = ImasQuiet.captionGap),
                actionTitle = pagerEntryTitle.takeIf { sectionIndex == 0 && !simpleMode },
                onAction = { onOpenPager(null) }
            )
        }
        itemsIndexed(section.items, key = { _, item -> "row_${item.id}" }) { index, item ->
            val meta = uiState.rowMetaByItemId[item.id]
            val brandHex = BrandColors.hex(item.songBrandId) ?: seedHex
            ImasQuietSegment(
                isFirst = index == 0, isLast = index == section.items.lastIndex,
                dividerInset = if (index == 0) null else if (simpleMode) ImasQuiet.cellInset else ImasQuiet.songDividerInset
            ) {
                if (simpleMode) {
                    ImasQuietSimpleSongRow(
                        number = index + 1,
                        title = item.songTitle,
                        performerLabel = meta?.performerLabel.orEmpty(),
                        brandHex = brandHex,
                        onClick = { onSongClick(item.songId) }
                    )
                } else {
                    val performers = uiState.performersByItemId[item.id].orEmpty()
                    val like = likes[item.songId]
                    ImasQuietSongRow(
                        number = "${index + 1}",
                        title = item.songTitle,
                        // 歌唱者の 1 行の組み方はコア。
                        performers = showPagePerformerLine(
                            meta?.performerLabel, meta?.unitNames.orEmpty(), meta?.isFullCast == true,
                            performers.map { it.displayName(performerName, uiState.isCharacterLive).joined() }
                        ),
                        // 詳細表示は同じ行に 3 つ足す: 曲名の右の添え書き・歌唱者の末尾の `・オリメン`・3 行目の印
                        // (`初披露` `初回収` と半年以上の `ぶり`。何を言うか・強さはコアの rowMarks)。
                        titleNote = item.notes.takeIf { isDetailed },
                        note = if (isDetailed) meta?.lineup?.label else item.notes,
                        marks = if (isDetailed) {
                            meta?.rowMarks.orEmpty().map {
                                ImasQuietSongMark(it.text, isStrong = it.tone == RowNoteTone.DEBUT || it.tone == RowNoteTone.MINE)
                            }
                        } else {
                            emptyList()
                        },
                        isDetailed = isDetailed,
                        // 担当がこの行で歌っているか (普通の行は曲順を差し色に、詳しい行は左の帯)。
                        isPick = performers.any { it.idolId != null && it.idolId in myPickIdolIds },
                        likeCount = like?.likeCount ?: 0,
                        isLiked = like?.hasUserLiked == true,
                        // 行を押すと、1 曲ずつ振り返る画面をこの曲から開く (曲の詳細へはその画面から)。
                        onSelect = { onOpenPager(item) },
                        onLike = { onToggleLike(item.songId) },
                        // 長押し → 感想カード (曲名 + コメントのシェア画像)。
                        onLongPress = { onLongPress(item) }
                    ) {
                        ArtworkImage(
                            url = item.artworkUrl, size = ImasQuiet.artwork, previewUrl = item.previewUrl,
                            songTitle = item.songTitle, songId = item.songId, seed = brandHex
                        )
                    }
                }
            }
        }
    }
    // 奥付。このセトリを入れた人を末尾に載せる。誰も関わっていなければ出さない。
    if (!simpleMode && creditLines.isNotEmpty()) {
        item(key = "credits") {
            Column {
                ImasQuietSectionHeader(L10n.Events.creditTitle.resolve(), Modifier.padding(top = ImasQuiet.sectionTop, bottom = ImasQuiet.captionGap))
                ImasQuietGroup {
                    creditLines.forEachIndexed { index, line ->
                        ImasValueRow(
                            key = creditRoleLabel(line.role), value = creditNames(line),
                            modifier = Modifier.imasQuietDivider(if (index > 0) ImasQuiet.noInset else null)
                        )
                    }
                }
                ImasQuietFootnote(
                    L10n.Events.creditFooterSettings.resolve(),
                    Modifier.padding(top = ImasQuiet.captionGap)
                )
            }
        }
    }
    item(key = "setlist_tail") { Spacer(Modifier.height(ImasQuiet.tail)) }
}

private fun creditRoleLabel(role: ShowCreditRole): String = when (role) {
    ShowCreditRole.SETLIST -> L10n.Events.creditRoleSetlist.text()
    ShowCreditRole.PERFORMERS -> L10n.Events.creditRolePerformers.text()
    ShowCreditRole.LYRICS -> L10n.Events.creditRoleLyrics.text()
}

/** 「A・B ほか 2 人」。名前を載せる人がいなければ「3 人」。 */
private fun creditNames(line: ShowCreditLine): String {
    val names = line.names.joinToString("・")
    val unnamed = line.unnamedCount.toInt()
    if (unnamed == 0) return names
    return if (names.isEmpty()) L10n.Events.creditUnnamed(count = unnamed).text() else L10n.Events.creditNamesAnd(names = names, count = unnamed).text()
}
