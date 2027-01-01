package com.fugaif.imaslivedb.ui.navigation

import androidx.compose.runtime.CompositionLocalProvider
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.consumeWindowInsets
import androidx.compose.runtime.remember
import androidx.compose.ui.platform.LocalConfiguration
import uniffi.imas_core.AppDestination
import uniffi.imas_core.NavSection
import com.fugaif.imaslivedb.ui.chatgpt.AssistantScreen
import uniffi.imas_core.appNavigationSectionsWithTabs
import com.fugaif.imaslivedb.ui.theme.AppPreferences
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import com.fugaif.imaslivedb.data.applink.PollLink
import com.fugaif.imaslivedb.data.applink.DetailLink
import com.fugaif.imaslivedb.data.applink.DetailLinkIncoming
import com.fugaif.imaslivedb.data.applink.PollLinkIncoming
import kotlinx.coroutines.flow.first
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.lifecycle.repeatOnLifecycle
import androidx.navigation.NavGraphBuilder
import androidx.navigation.NavType
import androidx.navigation.NavHostController
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.currentBackStackEntryAsState
import com.fugaif.imaslivedb.ui.designsystem.ImasSideMenu
import com.fugaif.imaslivedb.ui.designsystem.ImasSideMenuEdgeStrip
import com.fugaif.imaslivedb.ui.designsystem.ImasFullScreenDialog
import com.fugaif.imaslivedb.ui.settings.HelpScreen
import com.fugaif.imaslivedb.ui.produce.RecordsHubScreen
import com.fugaif.imaslivedb.ui.produce.ResearchHubScreen
import com.fugaif.imaslivedb.ui.settings.SettingsScope
import com.fugaif.imaslivedb.ui.settings.SideMenuContent
import com.fugaif.imaslivedb.ui.settings.SideMenuController
import com.fugaif.imaslivedb.ui.settings.SideMenuDestination
import androidx.navigation.compose.rememberNavController
import androidx.navigation.navArgument
import com.fugaif.imaslivedb.ui.components.NowPlayingBar
import com.fugaif.imaslivedb.ui.designsystem.LocalImasHaze
import com.fugaif.imaslivedb.ui.designsystem.imasHazeSource
import com.fugaif.imaslivedb.ui.edit.RecentEditsScreen
import com.fugaif.imaslivedb.ui.events.CostumeShowsScreen
import com.fugaif.imaslivedb.ui.events.EventListScreen
import com.fugaif.imaslivedb.ui.events.ShowPageScreen
import com.fugaif.imaslivedb.data.games.GameKind
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.ui.games.ColorMatchGameScreen
import com.fugaif.imaslivedb.ui.games.GamesHubScreen
import com.fugaif.imaslivedb.ui.games.IdolQuizModeSetting
import com.fugaif.imaslivedb.ui.games.IdolQuizScreen
import com.fugaif.imaslivedb.ui.games.IdolQuizSetupScreen
import com.fugaif.imaslivedb.ui.games.SetlistQuizScreen
import com.fugaif.imaslivedb.ui.games.SetlistQuizSetupScreen
import com.fugaif.imaslivedb.ui.games.SongGuessModeSetting
import com.fugaif.imaslivedb.ui.games.SongGuessScreen
import com.fugaif.imaslivedb.ui.games.SongGuessSetupScreen
import com.fugaif.imaslivedb.data.lyrics.LyricsFeature
import com.fugaif.imaslivedb.data.lyrics.LyricsFocusRequest
import com.fugaif.imaslivedb.ui.lyrics.CallGuideDashboardScreen
import com.fugaif.imaslivedb.ui.lyrics.LyricCoverageScreen
import com.fugaif.imaslivedb.ui.games.LyricsQuizModeSetting
import com.fugaif.imaslivedb.ui.games.LyricsQuizScreen
import com.fugaif.imaslivedb.ui.games.LyricsQuizSetupScreen
import com.fugaif.imaslivedb.ui.games.SongSingerQuizScreen
import com.fugaif.imaslivedb.ui.games.SongSingerQuizSetupScreen
import com.fugaif.imaslivedb.data.games.SortMakerSubject
import com.fugaif.imaslivedb.ui.sortmaker.SortMakerPlayScreen
import com.fugaif.imaslivedb.ui.sortmaker.SortMakerSetupScreen
import com.fugaif.imaslivedb.ui.sortmaker.TierListScreen
import com.fugaif.imaslivedb.data.games.SortMakerPurpose
import com.fugaif.imaslivedb.ui.idols.IdolCallListScreen
import com.fugaif.imaslivedb.ui.idols.IdolDetailScreen
import com.fugaif.imaslivedb.ui.idols.IdolListScreen
import com.fugaif.imaslivedb.ui.idols.IdolSongHistoryScreen
import com.fugaif.imaslivedb.ui.idols.IdolsByBirthMonthScreen
import com.fugaif.imaslivedb.ui.filtered.FilteredEventsScreen
import com.fugaif.imaslivedb.ui.filtered.FilteredIdolsScreen
import com.fugaif.imaslivedb.ui.filtered.FilteredShowsScreen
import com.fugaif.imaslivedb.ui.filtered.FilteredSongsScreen
import com.fugaif.imaslivedb.ui.introdon.IntroDonHomeScreen
import com.fugaif.imaslivedb.ui.introdon.IntroDonGameScreen
import com.fugaif.imaslivedb.ui.introdon.IntroDonMode
import com.fugaif.imaslivedb.ui.introdon.IntroDonPartyScreen
import com.fugaif.imaslivedb.ui.introdon.IntroDonSettings
import com.fugaif.imaslivedb.ui.introdon.IntroDonSetupScreen
import com.fugaif.imaslivedb.ui.introdon.decodeIntroDonBrandIds
import com.fugaif.imaslivedb.ui.introdon.encodeIntroDonBrandIds
import com.fugaif.imaslivedb.ui.mypage.AttendedEventsScreen
import com.fugaif.imaslivedb.ui.mypage.MarkedEventsKind
import com.fugaif.imaslivedb.ui.mypage.MarkedEventsScreen
import com.fugaif.imaslivedb.ui.mypage.FavoritesScreen
import com.fugaif.imaslivedb.ui.mypage.MyContributionsScreen
import com.fugaif.imaslivedb.ui.polls.MyVotesScreen
import com.fugaif.imaslivedb.ui.polls.PollDetailScreen
import com.fugaif.imaslivedb.ui.polls.PollsScreen
import com.fugaif.imaslivedb.ui.ledger.LedgerScreen
import com.fugaif.imaslivedb.ui.producercard.CardCaseScreen
import com.fugaif.imaslivedb.ui.producercard.MyProducerCardScreen
import com.fugaif.imaslivedb.ui.producercard.ProducerCardImageScreen
import com.fugaif.imaslivedb.ui.producercard.ReceivedCardDetailScreen
import com.fugaif.imaslivedb.ui.playlists.CommunityPlaylistDetailScreen
import com.fugaif.imaslivedb.ui.playlists.PlaylistDetailScreen
import com.fugaif.imaslivedb.ui.playlists.PlaylistsScreen
import com.fugaif.imaslivedb.ui.mastery.MasteryScreen
import com.fugaif.imaslivedb.ui.produce.CollectedSongsScreen
import com.fugaif.imaslivedb.ui.produce.PDeskNavigation
import com.fugaif.imaslivedb.ui.produce.PDeskScreen
import com.fugaif.imaslivedb.ui.filtered.SongFilterKind
import com.fugaif.imaslivedb.ui.produce.RecentsStore
import com.fugaif.imaslivedb.ui.timeline.BrandTimelineScreen
import com.fugaif.imaslivedb.ui.schedule.CalendarScreen
import com.fugaif.imaslivedb.ui.schedule.TicketBoardScreen
import com.fugaif.imaslivedb.data.repository.SearchScope
import com.fugaif.imaslivedb.ui.settings.SettingsScreen
import com.fugaif.imaslivedb.ui.songs.SongDetailScreen
import com.fugaif.imaslivedb.ui.songs.SongListScreen
import com.fugaif.imaslivedb.ui.stats.CommunityRankingScreen
import com.fugaif.imaslivedb.ui.stats.StatsScreen
import com.fugaif.imaslivedb.ui.tags.IdolTagDetailScreen
import com.fugaif.imaslivedb.ui.articles.ArticleNavigator
import com.fugaif.imaslivedb.ui.articles.ArticleScreen
import com.fugaif.imaslivedb.ui.articles.GlossaryIndexScreen
import com.fugaif.imaslivedb.ui.articles.LocalArticleNavigator
import com.fugaif.imaslivedb.ui.tags.TagActivityScreen
import com.fugaif.imaslivedb.ui.tags.TagDetailScreen
import com.fugaif.imaslivedb.ui.tags.TagListScreen
import com.fugaif.imaslivedb.ui.tags.UnitTagDetailScreen
import com.fugaif.imaslivedb.ui.units.UnitDetailScreen
import com.fugaif.imaslivedb.ui.search.CrossTabSearch
import com.fugaif.imaslivedb.ui.chatgpt.NaturalSearchKind
import com.fugaif.imaslivedb.data.chatgpt.AssistantScreen
import com.fugaif.imaslivedb.ui.chatgpt.AssistantScreenOpen
import com.fugaif.imaslivedb.ui.chatgpt.NaturalSearchOpen
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.material3.ScaffoldDefaults
import dev.chrisbanes.haze.HazeState

/**
 * 回収した楽曲一覧のルート。件数が端末ローカルのマークから毎回導出されるので、
 * 条件を経路に載せる [NavRoutes.FilteredSongs] には相乗りできない。
 */
private const val ROUTE_COLLECTED_SONGS = "collected_songs"

/** 年表を「ブランド指定なし」で開くための番人役の値 ([NavRoutes.BrandTimeline] の引数は必須)。 */
private const val ALL_BRANDS = "all"

/** 年表をサイドバーから開くときの根。ブランド未指定 = 先頭ブランド (ルート引数の要らない入口)。 */
private const val ROUTE_TIMELINE_ROOT = "brand_timeline_root"
/** 横メニューの区分から開く一覧の画面 (プロデュースのグラフに積む)。 */
private const val ROUTE_HUB_RECORDS = "hub_records"
private const val ROUTE_HUB_RESEARCH = "hub_research"

/** 広い画面とみなす幅。iOS の regular size class (iPad 全幅・Mac) に当たる。 */
private const val WIDE_SCREEN_MIN_DP = 600

@Composable
fun AppNavigation() {
    var current by rememberSaveable { mutableStateOf(AppDestination.SCHEDULE) }
    // 行き先の一覧 (並び・見出し・タブバーに載るか) はコアが決める。タブバーの並びは設定で選ぶ。
    // Android には歌詞 (コールガイド) が無いので false。チャットは ChatGPT とつないだ人にだけ出て、
    // タブバーに入れるかは、つないだときに利用者が入れ替え先を選ぶ (タブバーは 5 枠まで。決めるのはコア)。
    val tabKeys = AppPreferences.tabBarKeys
    val chatState by AppModule.from(LocalContext.current).chatGptPlanService.state.collectAsState()
    val chatConnected = chatState.canUsePlan
    val sections = remember(tabKeys, chatConnected) {
        appNavigationSectionsWithTabs(lyricsAvailable = LyricsFeature.isAvailable, chatConnected = chatConnected, tabKeys = tabKeys)
    }
    val tabItems = remember(sections) { sections.flatMap { it.items }.filter { it.inTabBar } }
    val barItems = tabItems
    val wide = LocalConfiguration.current.screenWidthDp >= WIDE_SCREEN_MIN_DP
    // 最初の画面 (スケジュール) や今いる画面をタブから外したら、タブバーの先頭か、
    // 外した画面の入口があるプロデュースへ。
    LaunchedEffect(barItems) {
        if (!wide && barItems.none { it.destination == current }) {
            current = if (current == AppDestination.SCHEDULE) tabItems.first().destination else AppDestination.PRODUCE
        }
    }
    // 狭くなったら (画面分割など) サイドバーだけの行き先から、同じ画面の入口がある
    // プロデュースへ戻す。iOS の AdaptiveRootTabs と同じ規則。
    LaunchedEffect(wide) {
        if (!wide && barItems.none { it.destination == current }) current = AppDestination.PRODUCE
    }
    // 「他のタブに N 件」を押されたら、そのタブへ移る。語の受け渡しは移った先の
    // 一覧が `CrossTabSearch.take()` で拾う。generation を鍵にするのは、同じタブへ
    // 続けて渡したときも気づけるようにするため。
    LaunchedEffect(CrossTabSearch.generation) {
        CrossTabSearch.target?.let { t ->
            current = if (wide || tabItems.any { it.destination == t.destination }) t.destination else AppDestination.PRODUCE
        }
    }

    // One NavController per destination to maintain independent back stacks
    val navControllers = AppDestination.entries.associateWith { rememberNavController() }
    // お題の共有 URL から開かれたら、お題の画面へ (iOS ContentView の `.poll`)。
    // お題の行き先がタブにもサイドバーにも無ければ、同じ画面の入口があるプロデュースに積む。
    // 行き先を切り替えた直後は NavHost がまだ組まれていないので、グラフができるまで待ってから積む。
    val pollLink by PollLinkIncoming.pending.collectAsState()
    LaunchedEffect(pollLink) {
        val link = pollLink ?: return@LaunchedEffect
        val target = if (wide || tabItems.any { it.destination == AppDestination.POLLS }) {
            AppDestination.POLLS
        } else {
            AppDestination.PRODUCE
        }
        current = target
        val nav = navControllers.getValue(target)
        nav.currentBackStackEntryFlow.first()
        when (link) {
            is PollLink.Detail -> nav.navigate(NavRoutes.PollDetail.createRoute(link.pollId)) { launchSingleTop = true }
            PollLink.List -> if (target == AppDestination.POLLS) {
                nav.popBackStack(nav.graph.startDestinationId, inclusive = false)
            } else {
                nav.navigate(NavRoutes.Polls.route) { launchSingleTop = true }
            }
        }
        PollLinkIncoming.consume()
    }
    // 公演・イベントのリンク (共有リンク・公開サイトの「アプリで開く」) から開かれたら、その詳細へ
    // (iOS ContentView の `.event` / `.show`)。ライブのタブがタブバーに無ければプロデュースに積む。
    val detailLink = DetailLinkIncoming.pending
    LaunchedEffect(detailLink) {
        val link = detailLink ?: return@LaunchedEffect
        val route = when (link) {
            is DetailLink.Event -> NavRoutes.EventDetail.createRoute(link.eventId)
            is DetailLink.Show -> NavRoutes.Setlist.createRoute(link.showId)
        }
        val tab = TopLevelTab.Events
        val target = if (wide || tabItems.any { it.destination == tab.destination }) tab.destination else AppDestination.PRODUCE
        current = target
        val nav = navControllers.getValue(target)
        nav.currentBackStackEntryFlow.first()
        nav.navigate(route) { launchSingleTop = true }
        DetailLinkIncoming.consume()
    }
    // 「文で探す」の結果の行を押されたら、その詳細を開く。シートは本体のナビの外にあるので、依頼を
    // ここで受けて、該当のタブ (タブバーに無ければ詳細の入口があるプロデュース) へ積む。
    val naturalOpen = NaturalSearchOpen.pending
    LaunchedEffect(naturalOpen) {
        val req = naturalOpen ?: return@LaunchedEffect
        val (tab, route) = when (req.kind) {
            NaturalSearchKind.SONG -> TopLevelTab.Songs to NavRoutes.SongDetail.createRoute(req.id)
            NaturalSearchKind.IDOL -> TopLevelTab.Idols to NavRoutes.IdolDetail.createRoute(req.id)
            NaturalSearchKind.EVENT -> TopLevelTab.Events to NavRoutes.EventDetail.createRoute(req.id)
            NaturalSearchKind.SHOW -> TopLevelTab.Events to NavRoutes.Setlist.createRoute(req.id)
            NaturalSearchKind.UNIT -> TopLevelTab.Idols to NavRoutes.UnitDetail.createRoute(req.id)
        }
        val target = if (wide || tabItems.any { it.destination == tab.destination }) tab.destination else AppDestination.PRODUCE
        current = target
        val nav = navControllers.getValue(target)
        nav.currentBackStackEntryFlow.first()
        nav.navigate(route) { launchSingleTop = true }
        NaturalSearchOpen.consume()
    }
    // チャットの「画面を開く」(P名刺・収支など)。入口はプロデュースのタブにあるので、そこへ切り替えて積む。
    val screenOpen = AssistantScreenOpen.pending
    LaunchedEffect(screenOpen) {
        val req = screenOpen ?: return@LaunchedEffect
        val route = when (req) {
            AssistantScreen.ProducerCard -> NavRoutes.ProducerCard.route
            AssistantScreen.CardCase -> NavRoutes.CardCase.route
            AssistantScreen.Ledger -> NavRoutes.Ledger.route
            AssistantScreen.Playlists -> NavRoutes.Playlists.route
            AssistantScreen.Mastery -> NavRoutes.Mastery.route
            AssistantScreen.Favorites -> NavRoutes.Favorites.route
            AssistantScreen.MyVotes -> NavRoutes.MyVotes.route
            AssistantScreen.MyContributions -> NavRoutes.MyContributions.route
        }
        current = AppDestination.PRODUCE
        val nav = navControllers.getValue(AppDestination.PRODUCE)
        nav.currentBackStackEntryFlow.first()
        nav.navigate(route) { launchSingleTop = true }
        AssistantScreenOpen.consume()
    }
    // 再生中バーから開く曲。楽曲タブをまだ一度も開いていないと NavHost が組まれておらずグラフが無いので、
    // その場で navigate すると IllegalArgumentException で落ちる (Play の最多クラッシュだった)。
    // お題の URL と同じく、楽曲タブへ切り替えてグラフができるのを待ってから積む。
    var nowPlayingSongToOpen by remember { mutableStateOf<String?>(null) }
    LaunchedEffect(nowPlayingSongToOpen) {
        val songId = nowPlayingSongToOpen ?: return@LaunchedEffect
        val nav = navControllers.getValue(AppDestination.SONGS)
        nav.currentBackStackEntryFlow.first()
        nav.navigate(NavRoutes.SongDetail.createRoute(songId))
        nowPlayingSongToOpen = null
    }
    // 今いるタブをもう一度押したら、そのタブの最初の画面まで戻る (iOS のタブと同じ)。
    // 押しても何も起きないと、戻る矢印の無い画面から抜ける手が「戻る」ジェスチャーしか無くなる。
    val selectDestination: (AppDestination) -> Unit = { destination ->
        if (destination == current) {
            val nav = navControllers.getValue(destination)
            nav.popBackStack(nav.graph.startDestinationId, inclusive = false)
        } else {
            current = destination
        }
    }

    // 横メニューから開く画面。P名刺・名刺入れはプロデュースのタブに積む (チャットの「画面を開く」と同じ)。
    // 自分・設定・使い方はタブの上に全画面で重ねる (iOS はシート)。
    val menuDest = SideMenuController.destination
    // 設定の「言語」で画面が作り直されても、開いたままにする。
    var menuOverlay by rememberSaveable { mutableStateOf<SideMenuDestination?>(null) }
    val menuAuth = AppModule.from(LocalContext.current).authService
    val openInProduce: (String) -> Unit = { route ->
        current = AppDestination.PRODUCE
        val nav = navControllers.getValue(AppDestination.PRODUCE)
        nav.navigate(route) { launchSingleTop = true }
    }
    LaunchedEffect(menuDest) {
        val dest = menuDest ?: return@LaunchedEffect
        when (dest) {
            SideMenuDestination.PRODUCER_CARD, SideMenuDestination.GACHA, SideMenuDestination.PLAY, SideMenuDestination.RECORDS,
            SideMenuDestination.RESEARCH, SideMenuDestination.POLLS, SideMenuDestination.NOTES -> {
                current = AppDestination.PRODUCE
                val nav = navControllers.getValue(AppDestination.PRODUCE)
                nav.currentBackStackEntryFlow.first()
                val route = when (dest) {
                    SideMenuDestination.PRODUCER_CARD -> NavRoutes.ProducerCard.route
                    SideMenuDestination.GACHA -> NavRoutes.GamesGacha.route
                    SideMenuDestination.PLAY -> NavRoutes.GamesHub.route
                    SideMenuDestination.RECORDS -> ROUTE_HUB_RECORDS
                    SideMenuDestination.RESEARCH -> ROUTE_HUB_RESEARCH
                    // ログイン中は自分のブログから、未ログインはみんなのブログから。
                    SideMenuDestination.NOTES -> NavRoutes.Notes.createRoute(menuAuth.state.value.isSignedIn)
                    else -> NavRoutes.Polls.route
                }
                nav.navigate(route) { launchSingleTop = true }
            }
            else -> menuOverlay = dest
        }
        // 行き先を空にするのは開き終えてから。先に空にするとこの処理のキーが変わり、プロデュースのタブを
        // まだ開いていない (グラフを待つ) ときに途中で打ち切られて、Pデスクの頭が出たままになる。
        SideMenuController.destination = null
    }
    // タブのルートにいるときだけ、左端から右へ払って横メニューを開ける。
    val currentEntry by navControllers.getValue(current).currentBackStackEntryAsState()
    val atTabRoot = currentEntry != null && navControllers.getValue(current).previousBackStackEntry == null

    // Pデスクの未読の数をタブに出すため、開く前に 1 回読む (画面と同じ 1 つを見る)。
    val pdesk = com.fugaif.imaslivedb.ui.produce.pDeskViewModel()
    val pdeskState by pdesk.uiState.collectAsState()
    LaunchedEffect(Unit) { pdesk.refresh() }

    // 称号ガチャの入口 (開いたときの帯・Pデスク・横メニュー) に出す、今日の無料と絵。日付が変わっていたら読み直す。
    val gachaModule = AppModule.from(LocalContext.current)
    val gachaAuth by gachaModule.authService.state.collectAsState()
    val lifecycleOwner = androidx.lifecycle.compose.LocalLifecycleOwner.current
    LaunchedEffect(gachaAuth.isSignedIn, lifecycleOwner) {
        if (!gachaAuth.isSignedIn) {
            gachaModule.gachaRepository.signedOut()
            return@LaunchedEffect
        }
        lifecycleOwner.repeatOnLifecycle(androidx.lifecycle.Lifecycle.State.RESUMED) {
            com.fugaif.imaslivedb.ui.games.GachaArtStore.loadEntry(gachaModule)
            gachaModule.gachaRepository.refreshEntry()
        }
    }

    Box(Modifier.fillMaxSize()) {
    Row {
        if (wide) {
            AppSidebar(
                sections = sections,
                current = current,
                onSelect = selectDestination
            )
        }
        // ステージ (タブバーを隠すゲームの画面) は会場の地を画面の端まで敷く。システムバーの分の
        // 余白は画面の側が取る (QuizStageScaffold・イントロドン)。それ以外は外枠が空ける。
        val stage = BottomBarVisibility.isHidden
        Scaffold(
            contentWindowInsets = if (stage) WindowInsets(0) else ScaffoldDefaults.contentWindowInsets,
            bottomBar = {
                // ナビゲーションバー本体 (地は平らなまま)。再生中バーはここに相乗りせず、
                // 中身の上に浮く枠として下で重ねる (ステージの間は出さない)。
                if (!wide && !BottomBarVisibility.isHidden) {
                    BottomNavBar(
                        items = barItems, current = current, onSelect = selectDestination,
                        badges = mapOf(AppDestination.PRODUCE to pdeskState.unreadCount)
                    )
                }
            }
        ) { innerPadding ->
            // 余白を消費したことも中へ伝える。伝えないと、各画面の Scaffold / TopAppBar が
            // ステータスバーの高さをもう一度空け、題の上に空の帯ができる (二重の余白)。
            Box(modifier = Modifier.padding(innerPadding).consumeWindowInsets(innerPadding)) {
                // タブから外した画面をプロデュースの「そのほか」から開いたとき、根で戻るとプロデュースへ帰る。
                val offTab = !wide && barItems.none { it.destination == current }
                BackHandler(enabled = offTab && navControllers.getValue(current).previousBackStackEntry == null) {
                    current = AppDestination.PRODUCE
                }
                // 浮いている再生中バーが後ろの中身をぼかすための器 (API 31 以降)。
                val hazeState = remember { HazeState() }
                // 行き先ごとに NavHost を持つので戻る履歴は独立。表示中の 1 つだけ組む。
                CompositionLocalProvider(
                    LocalOpenDestination provides { current = it },
                    LocalImasHaze provides hazeState
                ) {
                    Box(Modifier.fillMaxSize().imasHazeSource()) {
                        DestinationNavHost(current, navControllers.getValue(current))
                    }
                }
                // 再生中バーはナビゲーションバーの真上に浮く枠。鳴っている間だけ出る。
                // タップした曲は「楽曲」タブの詳細で開く (どのタブから鳴らしても行き先は同じ)。
                // ステージの間は出さない (イントロの出題曲の名前とジャケが見えてしまう)。
                if (!stage) {
                    Column(Modifier.align(Alignment.BottomCenter)) {
                        // 称号ガチャの帯は、タブの最初の画面にいる間だけ。
                        if (atTabRoot) com.fugaif.imaslivedb.ui.games.GachaBandSlot()
                        NowPlayingBar(
                            onSongClick = { songId ->
                                current = AppDestination.SONGS
                                nowPlayingSongToOpen = songId
                            }
                        )
                    }
                }
            }
        }
    }
    if (atTabRoot && !BottomBarVisibility.isHidden) {
        ImasSideMenuEdgeStrip(open = SideMenuController::open, modifier = Modifier.align(Alignment.CenterStart))
    }
    ImasSideMenu(isOpen = SideMenuController.isOpen, onClose = { SideMenuController.isOpen = false }) {
        SideMenuContent()
    }
    }
    menuOverlay?.let { dest ->
        val close = { menuOverlay = null }
        ImasFullScreenDialog(onDismissRequest = close) {
            when (dest) {
                SideMenuDestination.HELP -> HelpScreen(onBack = close)
                // 担当アイドル (iOS `MyOshiView`)。入場証を押すとプロデュースのタブでアイドル詳細。
                SideMenuDestination.OSHI -> com.fugaif.imaslivedb.ui.settings.MyOshiScreen(
                    onBack = close,
                    onOpenIdol = { close(); openInProduce(NavRoutes.IdolDetail.createRoute(it)) }
                )
                else -> SettingsScreen(
                    onBack = close,
                    scope = if (dest == SideMenuDestination.SETTINGS) SettingsScope.SETTINGS else SettingsScope.ME,
                    onOpenIdol = { close(); openInProduce(NavRoutes.IdolDetail.createRoute(it)) },
                    onOpenProducerCard = { close(); openInProduce(NavRoutes.ProducerCard.route) }
                )
            }
        }
    }
}

/** 戻る先があるときだけ「戻る」を返す。サイドバーの根として開いた画面には矢印を出さない。 */
private fun NavHostController.backOrNull(): (() -> Unit)? =
    if (previousBackStackEntry != null) ({ popBackStack() }) else null

@Composable
private fun DestinationNavHost(destination: AppDestination, navController: NavHostController) {
    when (destination) {
        AppDestination.SCHEDULE -> TabNavHost(navController, NavRoutes.Schedule.route) { scheduleNavGraph(navController) }
        AppDestination.EVENTS -> TabNavHost(navController, NavRoutes.EventList.route) { eventsNavGraph(navController) }
        AppDestination.SONGS -> TabNavHost(navController, NavRoutes.SongList.route) { songsNavGraph(navController) }
        AppDestination.IDOLS -> TabNavHost(navController, NavRoutes.IdolList.route) { idolsNavGraph(navController) }
        AppDestination.PRODUCE -> TabNavHost(navController, NavRoutes.Produce.route) { produceNavGraph(navController) }
        // サイドバーだけの行き先。中身はプロデュースから push するのと同じ画面 (同じグラフ) を根から開く。
        AppDestination.STATS -> TabNavHost(navController, NavRoutes.Stats.route) { produceNavGraph(navController) }
        AppDestination.TIMELINE -> TabNavHost(navController, ROUTE_TIMELINE_ROOT) { produceNavGraph(navController) }
        AppDestination.POLLS -> TabNavHost(navController, NavRoutes.Polls.route) { produceNavGraph(navController) }
        AppDestination.COMMUNITY_ACTIVITY -> TabNavHost(navController, NavRoutes.EditHistory.route) { produceNavGraph(navController) }
        AppDestination.TAG_ACTIVITY -> TabNavHost(navController, NavRoutes.TagActivity.route) { produceNavGraph(navController) }
        AppDestination.GAMES -> TabNavHost(navController, NavRoutes.GamesHub.route) { produceNavGraph(navController) }
        // チャットはシートでなくタブの中身として出す (閉じるボタンなし。「開く」は NaturalSearchOpen 経由で本体が開く)。
        AppDestination.CHAT -> AssistantScreen(initialOrder = "", isTab = true, onClose = {}, controller = AppModule.from(LocalContext.current).assistantTabController)
        AppDestination.CALL_GUIDE -> TabNavHost(navController, NavRoutes.CallGuideDashboard.route) { produceNavGraph(navController) }
    }
}

@Composable
private fun TabNavHost(
    navController: NavHostController,
    startDestination: String,
    graphBuilder: NavGraphBuilder.() -> Unit
) {
    // 「最近見た」の記録はここ 1 箇所に置く。詳細画面はどのタブからも積めるので、
    // 遷移のコールバック側 (20 箇所以上) に記録を撒くと必ずどこかで漏れる。
    // どのルートが記録対象かは RecentsStore が決める (画面側は行き先を渡すだけ)。
    val context = LocalContext.current
    LaunchedEffect(navController) {
        navController.currentBackStackEntryFlow.collect { entry ->
            RecentsStore.recordRoute(context, entry.destination.route) { entry.arguments?.getString(it) }
        }
    }
    // 記事のリンク (タグ・言葉・曲など) は、開いたタブの中に積む。
    val articleNavigator = remember(navController) { articleNavigator(navController) }
    CompositionLocalProvider(LocalArticleNavigator provides articleNavigator) {
        NavHost(
            navController = navController,
            startDestination = startDestination,
            modifier = Modifier.fillMaxSize(),
            builder = graphBuilder
        )
    }
}

/** 記事のリンクの行き先。iOS `ArticleLinkRouting` の移植 (Android は id だけで開ける)。 */
private fun articleNavigator(navController: NavHostController) = ArticleNavigator(
    open = { kind, id, title ->
        val route = when (kind) {
            "song_tag" -> NavRoutes.TagDetail.createRoute(id)
            "idol_tag" -> NavRoutes.IdolTagDetail.createRoute(id)
            "unit_tag" -> NavRoutes.UnitTagDetail.createRoute(id)
            "term" -> NavRoutes.Article.createRoute("term", id, title)
            "song" -> NavRoutes.SongDetail.createRoute(id)
            "idol" -> NavRoutes.IdolDetail.createRoute(id)
            "unit" -> NavRoutes.UnitDetail.createRoute(id)
            "event" -> NavRoutes.EventDetail.createRoute(id)
            "show" -> NavRoutes.Setlist.createRoute(id)
            else -> null
        }
        if (route != null) navController.navigate(route)
    },
    openGlossary = { navController.navigate(NavRoutes.Glossary.route) }
)

// --- Per-tab nav graphs ---

internal fun NavGraphBuilder.eventsNavGraph(navController: NavHostController) {
    composable(NavRoutes.EventList.route) {
        EventListScreen(
            onEventClick = { eventId ->
                navController.navigate(NavRoutes.EventDetail.createRoute(eventId))
            },
        )
    }
    detailRoutes(navController)
}

internal fun NavGraphBuilder.songsNavGraph(navController: NavHostController) {
    composable(NavRoutes.SongList.route) {
        SongListScreen(
            onSongClick = { songId ->
                navController.navigate(NavRoutes.SongDetail.createRoute(songId))
            },
        )
    }
    detailRoutes(navController)
}

internal fun NavGraphBuilder.idolsNavGraph(navController: NavHostController) {
    composable(NavRoutes.IdolList.route) {
        IdolListScreen(
            onNavigateToIdolDetail = { idolId ->
                navController.navigate(NavRoutes.IdolDetail.createRoute(idolId))
            },
            onNavigateToUnitDetail = { unitId ->
                navController.navigate(NavRoutes.UnitDetail.createRoute(unitId))
            },
        )
    }
    detailRoutes(navController)
}

internal fun NavGraphBuilder.scheduleNavGraph(navController: NavHostController) {
    composable(NavRoutes.Schedule.route) {
        CalendarScreen(
            onNavigateToShow = { navController.navigate(NavRoutes.Setlist.createRoute(it)) },
            onNavigateToSong = { navController.navigate(NavRoutes.SongDetail.createRoute(it)) },
            onNavigateToIdol = { navController.navigate(NavRoutes.IdolDetail.createRoute(it)) },
            onNavigateToEvent = { navController.navigate(NavRoutes.EventDetail.createRoute(it)) },
            onNavigateToSettings = { navController.navigate(NavRoutes.Settings.route) },
            onNavigateToTicketBoard = { navController.navigate(NavRoutes.TicketBoard.route) }
        )
    }
    composable(NavRoutes.Settings.route) {
        SettingsScreen(
            onBack = navController.backOrNull(),
            onOpenIdol = { navController.navigate(NavRoutes.IdolDetail.createRoute(it)) },
            onOpenProducerCard = { navController.navigate(NavRoutes.ProducerCard.route) }
        )
    }
    producerCardRoutes(navController)
    composable(NavRoutes.TicketBoard.route) {
        TicketBoardScreen(
            onBack = { navController.popBackStack() },
            onEventClick = { navController.navigate(NavRoutes.EventDetail.createRoute(it)) }
        )
    }
    detailRoutes(navController)
}

/** 自分の P名刺・名刺の画像・名刺入れ・受け取った名刺。「自分」の画面 (設定) から開くので、設定のあるグラフに置く。 */
private fun NavGraphBuilder.producerCardRoutes(navController: NavHostController) {
    composable(NavRoutes.ProducerCard.route) {
        MyProducerCardScreen(
            onBack = { navController.popBackStack() },
            onOpenCardCase = { navController.navigate(NavRoutes.CardCase.route) },
            onOpenImage = { navController.navigate(NavRoutes.ProducerCardImage.route) }
        )
    }
    composable(NavRoutes.ProducerCardImage.route) {
        ProducerCardImageScreen(onBack = { navController.popBackStack() })
    }
    composable(NavRoutes.CardCase.route) {
        CardCaseScreen(
            onBack = { navController.popBackStack() },
            onOpenCard = { navController.navigate(NavRoutes.ReceivedCard.createRoute(it)) },
            // 自分の名刺の画面から来たならそこへ戻る (重ねない)。
            onOpenMyCard = {
                if (navController.previousBackStackEntry?.destination?.route == NavRoutes.ProducerCard.route) {
                    navController.popBackStack()
                } else {
                    navController.navigate(NavRoutes.ProducerCard.route)
                }
            }
        )
    }
    composable(NavRoutes.ReceivedCard.ROUTE) { backStackEntry ->
        val cardId = backStackEntry.arguments?.getString("cardId") ?: return@composable
        ReceivedCardDetailScreen(
            cardId = cardId,
            onBack = { navController.popBackStack() },
            onOpenIdol = { navController.navigate(NavRoutes.IdolDetail.createRoute(it)) },
            onOpenShow = { navController.navigate(NavRoutes.Setlist.createRoute(it)) }
        )
    }
}

internal fun NavGraphBuilder.produceNavGraph(navController: NavHostController) {
    composable(NavRoutes.Produce.route) {
        PDeskScreen(
            nav = PDeskNavigation(
                onShow = { navController.navigate(NavRoutes.Setlist.createRoute(it)) },
                onEvent = { navController.navigate(NavRoutes.EventDetail.createRoute(it)) },
                onIdol = { navController.navigate(NavRoutes.IdolDetail.createRoute(it)) },
                onSong = { navController.navigate(NavRoutes.SongDetail.createRoute(it)) },
                onSongs = { title, ids ->
                    navController.navigate(NavRoutes.FilteredSongs.createRoute(SongFilterKind.IDS, "$title|${ids.joinToString(",")}"))
                },
                onPoll = { navController.navigate(NavRoutes.PollDetail.createRoute(it)) },
                onMyContributions = { navController.navigate(NavRoutes.MyContributions.route) },
                onPredictSetlist = { navController.navigate(NavRoutes.Setlist.createRoute(it, predict = true)) },
                onGacha = { navController.navigate(NavRoutes.GamesGacha.route) }
            )
        )
    }
    composable(ROUTE_HUB_RECORDS) {
        RecordsHubScreen(
            onBack = navController.backOrNull(),
            onAttendedClick = { navController.navigate(NavRoutes.AttendedEvents.route) },
            onFavoritesClick = { navController.navigate(NavRoutes.Favorites.route) },
            onContributionsClick = { navController.navigate(NavRoutes.MyContributions.route) },
            onVotesClick = { navController.navigate(NavRoutes.MyVotes.route) },
            onCollectedClick = { navController.navigate(ROUTE_COLLECTED_SONGS) },
            onMasteryClick = { navController.navigate(NavRoutes.Mastery.route) },
            onLedgerClick = { navController.navigate(NavRoutes.Ledger.route) },
            onCardCaseClick = { navController.navigate(NavRoutes.CardCase.route) },
            onPlaylistsClick = { navController.navigate(NavRoutes.Playlists.route) },
            onWatchedClick = { navController.navigate(NavRoutes.WatchedEvents.route) },
            onDiscOwnedClick = { navController.navigate(NavRoutes.DiscOwnedEvents.route) }
        )
    }
    composable(ROUTE_HUB_RESEARCH) {
        ResearchHubScreen(
            onBack = navController.backOrNull(),
            onNavigateToStats = { navController.navigate(NavRoutes.Stats.route) },
            onNavigateToTimeline = { navController.navigate(ROUTE_TIMELINE_ROOT) },
            onNavigateToTagActivity = { navController.navigate(NavRoutes.TagActivity.route) },
            onNavigateToEditHistory = { navController.navigate(NavRoutes.EditHistory.route) },
            onNavigateToTagList = { navController.navigate(NavRoutes.TagList.route) },
            onNavigateToCallGuide = { navController.navigate(NavRoutes.CallGuideDashboard.route) },
            onNavigateToLyricCoverage = { navController.navigate(NavRoutes.LyricCoverage.route) }
        )
    }
    composable(NavRoutes.Playlists.route) {
        PlaylistsScreen(
            onBack = { navController.popBackStack() },
            onPlaylistClick = { navController.navigate(NavRoutes.PlaylistDetail.createRoute(it)) },
            onCommunityPlaylistClick = { navController.navigate(NavRoutes.CommunityPlaylistDetail.createRoute(it)) }
        )
    }
    composable(NavRoutes.PlaylistDetail.ROUTE) { backStackEntry ->
        val playlistId = backStackEntry.arguments?.getString("playlistId") ?: return@composable
        PlaylistDetailScreen(
            playlistId = playlistId,
            onBack = { navController.popBackStack() }
        )
    }
    composable(NavRoutes.CommunityPlaylistDetail.ROUTE) { backStackEntry ->
        val playlistId = backStackEntry.arguments?.getString("playlistId") ?: return@composable
        CommunityPlaylistDetailScreen(
            playlistId = playlistId,
            onBack = { navController.popBackStack() }
        )
    }
    composable(ROUTE_COLLECTED_SONGS) {
        CollectedSongsScreen(
            onBack = { navController.popBackStack() },
            onSongClick = { navController.navigate(NavRoutes.SongDetail.createRoute(it)) }
        )
    }
    composable(ROUTE_TIMELINE_ROOT) {
        BrandTimelineScreen(
            initialBrandId = null,
            onBack = navController.backOrNull(),
            onEventClick = { navController.navigate(NavRoutes.EventDetail.createRoute(it)) },
            onFilteredSongsClick = { kind, value ->
                navController.navigate(NavRoutes.FilteredSongs.createRoute(kind, value))
            }
        )
    }
    composable(NavRoutes.BrandTimeline.ROUTE) { backStackEntry ->
        val raw = backStackEntry.arguments?.getString("brandId")
        BrandTimelineScreen(
            initialBrandId = raw?.takeIf { it != ALL_BRANDS },
            onBack = { navController.popBackStack() },
            onEventClick = { navController.navigate(NavRoutes.EventDetail.createRoute(it)) },
            onFilteredSongsClick = { kind, value ->
                navController.navigate(NavRoutes.FilteredSongs.createRoute(kind, value))
            }
        )
    }
    composable(NavRoutes.Mastery.route) {
        MasteryScreen(onOpenSong = { navController.navigate(NavRoutes.SongDetail.createRoute(it)) })
    }
    composable(NavRoutes.Ledger.route) { LedgerScreen() }
    producerCardRoutes(navController)
    composable(NavRoutes.Stats.route) {
        StatsScreen(
            onBack = navController.backOrNull(),
            onOpenRanking = { navController.navigate(NavRoutes.CommunityRanking.route) }
        )
    }
    composable(NavRoutes.CommunityRanking.route) {
        CommunityRankingScreen(
            onBack = { navController.popBackStack() },
            onSongClick = { navController.navigate(NavRoutes.SongDetail.createRoute(it)) }
        )
    }
    composable(NavRoutes.Settings.route) {
        SettingsScreen(
            onBack = navController.backOrNull(),
            onOpenIdol = { navController.navigate(NavRoutes.IdolDetail.createRoute(it)) },
            onOpenProducerCard = { navController.navigate(NavRoutes.ProducerCard.route) }
        )
    }
    composable(
        NavRoutes.Notes.route,
        arguments = listOf(navArgument("mine") { type = NavType.BoolType; defaultValue = false })
    ) { backStackEntry ->
        com.fugaif.imaslivedb.ui.notes.NotesScreen(
            onBack = { navController.popBackStack() },
            initialTab = if (backStackEntry.arguments?.getBoolean("mine") == true) 1 else 0
        )
    }
    composable(NavRoutes.Polls.route) {
        PollsScreen(
            onBack = navController.backOrNull(),
            onPollClick = { navController.navigate(NavRoutes.PollDetail.createRoute(it)) }
        )
    }
    composable(NavRoutes.Favorites.route) {
        FavoritesScreen(
            onBack = { navController.popBackStack() },
            onNavigateToSong = { navController.navigate(NavRoutes.SongDetail.createRoute(it)) },
            onNavigateToIdol = { navController.navigate(NavRoutes.IdolDetail.createRoute(it)) },
            onNavigateToEvent = { navController.navigate(NavRoutes.EventDetail.createRoute(it)) }
        )
    }
    composable(NavRoutes.AttendedEvents.route) {
        AttendedEventsScreen(
            onBack = { navController.popBackStack() },
            onEventClick = { navController.navigate(NavRoutes.EventDetail.createRoute(it)) }
        )
    }
    composable(NavRoutes.WatchedEvents.route) {
        MarkedEventsScreen(
            kind = MarkedEventsKind.WATCHED,
            onBack = { navController.popBackStack() },
            onEventClick = { navController.navigate(NavRoutes.EventDetail.createRoute(it)) }
        )
    }
    composable(NavRoutes.DiscOwnedEvents.route) {
        MarkedEventsScreen(
            kind = MarkedEventsKind.DISC_OWNED,
            onBack = { navController.popBackStack() },
            onEventClick = { navController.navigate(NavRoutes.EventDetail.createRoute(it)) }
        )
    }
    composable(NavRoutes.MyContributions.route) {
        MyContributionsScreen(onBack = { navController.popBackStack() })
    }
    composable(NavRoutes.MyVotes.route) {
        MyVotesScreen(onBack = { navController.popBackStack() })
    }
    composable(NavRoutes.EditHistory.route) {
        RecentEditsScreen(onBack = navController.backOrNull())
    }
    composable(NavRoutes.TagList.route) {
        TagListScreen(
            onBack = { navController.popBackStack() },
            onTagClick = { navController.navigate(NavRoutes.TagDetail.createRoute(it)) },
            onSongClick = { navController.navigate(NavRoutes.SongDetail.createRoute(it)) }
        )
    }
    composable(NavRoutes.TagActivity.route) {
        TagActivityScreen(
            onBack = navController.backOrNull(),
            onSongTagClick = { navController.navigate(NavRoutes.TagDetail.createRoute(it)) },
            onIdolTagClick = { navController.navigate(NavRoutes.IdolTagDetail.createRoute(it)) },
            onSongClick = { navController.navigate(NavRoutes.SongDetail.createRoute(it)) },
            onIdolClick = { navController.navigate(NavRoutes.IdolDetail.createRoute(it)) }
        )
    }
    composable(NavRoutes.CallGuideDashboard.route) {
        CallGuideDashboardScreen(
            onBack = navController.backOrNull(),
            onOpenSongLyrics = { songId ->
                LyricsFocusRequest.set(songId)
                navController.navigate(NavRoutes.SongDetail.createRoute(songId))
            },
            onOpenTag = { navController.navigate(NavRoutes.TagDetail.createRoute(it)) }
        )
    }
    composable(NavRoutes.LyricCoverage.route) {
        LyricCoverageScreen(
            onBack = navController.backOrNull(),
            onOpenSongs = { title, ids ->
                navController.navigate(NavRoutes.FilteredSongs.createRoute(SongFilterKind.IDS, title + "|" + ids.joinToString(",")))
            }
        )
    }
    composable(NavRoutes.GamesHub.route) {
        GamesHubScreen(
            onBack = navController.backOrNull(),
            onNavigateToIntroDon = { navController.navigate(NavRoutes.IntroDonHome.route) },
            onNavigateToColorMatch = { navController.navigate(NavRoutes.GamesColorMatch.route) },
            onNavigateToIdolQuizSetup = { navController.navigate(NavRoutes.GamesIdolQuizSetup.route) },
            onNavigateToSongQuizSetup = { navController.navigate(NavRoutes.GamesSongQuizSetup.route) },
            onNavigateToSetlistQuizSetup = { navController.navigate(NavRoutes.GamesSetlistQuizSetup.route) },
            onNavigateToLyricsQuizSetup = { navController.navigate(NavRoutes.GamesLyricsQuizSetup.route) },
            onNavigateToSongGuessSetup = { navController.navigate(NavRoutes.GamesSongGuessSetup.route) },
            onNavigateToSortMakerSetup = { navController.navigate(NavRoutes.GamesSortMakerSetup.createRoute(it.key)) },
            onNavigateToTierListSetup = { navController.navigate(NavRoutes.GamesTierListSetup.createRoute(it.key)) },
            onNavigateToGacha = { navController.navigate(NavRoutes.GamesGacha.route) },
            onResume = { navController.navigate(NavRoutes.GamesResume.createRoute(it)) }
        )
    }
    composable(NavRoutes.GamesGacha.route) {
        com.fugaif.imaslivedb.ui.games.GachaScreen(
            onBack = { navController.popBackStack() },
            onOpenTitles = { navController.navigate(NavRoutes.GamesGachaTitles.route) },
            onOpenContents = { brand, name -> navController.navigate(NavRoutes.GamesGachaContents.createRoute(brand, name)) },
            onOpenItem = { kind, id ->
                when (kind) {
                    "song" -> navController.navigate(NavRoutes.SongDetail.createRoute(id))
                    "idol" -> navController.navigate(NavRoutes.IdolDetail.createRoute(id))
                    "unit" -> navController.navigate(NavRoutes.UnitDetail.createRoute(id))
                    "event" -> navController.navigate(NavRoutes.EventDetail.createRoute(id))
                }
            }
        )
    }
    composable(NavRoutes.GamesGachaTitles.route) {
        com.fugaif.imaslivedb.ui.games.GachaTitlesScreen(onBack = { navController.popBackStack() })
    }
    composable(NavRoutes.GamesGachaContents.route) { entry ->
        com.fugaif.imaslivedb.ui.games.GachaContentsScreen(
            brand = NavRoutes.GamesGachaContents.brand(entry.arguments?.getString("brand")),
            name = entry.arguments?.getString("name").orEmpty(),
            onBack = { navController.popBackStack() }
        )
    }
    composable(NavRoutes.GachaTitlePicker.route) {
        com.fugaif.imaslivedb.ui.games.GachaTitlePickerScreen(onBack = { navController.popBackStack() })
    }
    composable(NavRoutes.GamesResume.ROUTE) { backStackEntry ->
        // 途中経過は開いた時点のものを 1 回だけ読む (遊ぶと上書きされるので、読み直さない)。
        val context = LocalContext.current
        val kindName = backStackEntry.arguments?.getString("kind")
        val suspended = remember(kindName) {
            GameKind.entries.firstOrNull { it.name == kindName }
                ?.let { AppModule.from(context).quizResumeStore.suspended(it) }
        }
        val onBack: () -> Unit = { navController.popBackStack() }
        when (suspended?.kind) {
            GameKind.idolQuiz -> IdolQuizScreen(
                selectedBrandIds = suspended.brandIds.toSet(),
                mode = IdolQuizModeSetting.fromName(suspended.idolQuizMode),
                onBack = onBack, resume = suspended
            )
            GameKind.songSingerQuiz -> SongSingerQuizScreen(selectedBrandIds = suspended.brandIds.toSet(), onBack = onBack, resume = suspended)
            GameKind.setlistQuiz -> SetlistQuizScreen(selectedBrandIds = suspended.brandIds.toSet(), onBack = onBack, resume = suspended)
            GameKind.colorMatch -> ColorMatchGameScreen(onBack = onBack, resume = suspended)
            GameKind.lyricsQuiz -> LyricsQuizScreen(
                mode = LyricsQuizModeSetting.fromRaw(suspended.lyricsMode),
                selectedBrandIds = suspended.brandIds.toSet(), onBack = onBack,
                onOpenSong = { navController.navigate(NavRoutes.SongDetail.createRoute(it)) }, resume = suspended
            )
            // 消えていた (別の画面で遊び終えた等) ときは一覧へ戻す。
            else -> LaunchedEffect(Unit) { navController.popBackStack() }
        }
    }
    composable(NavRoutes.IntroDonHome.route) {
        IntroDonHomeScreen(
            onBack = { navController.popBackStack() },
            onNavigateToSetup = { navController.navigate(NavRoutes.IntroDonSetup.route) }
        )
    }
    composable(NavRoutes.IntroDonSetup.route) {
        IntroDonSetupScreen(
            onBack = { navController.popBackStack() },
            onStartGame = { settings ->
                navController.navigate(
                    NavRoutes.IntroDonGame.createRoute(
                        mode = settings.mode.name,
                        brandIds = encodeIntroDonBrandIds(settings.selectedBrandIds),
                        questionCount = settings.questionCount,
                        introDurationMs = settings.introDurationMs,
                        rushTimeLimitSec = settings.rushTimeLimitSec
                    )
                )
            },
            onStartParty = { settings ->
                navController.navigate(
                    NavRoutes.IntroDonParty.createRoute(
                        brandIds = encodeIntroDonBrandIds(settings.selectedBrandIds),
                        questionCount = settings.questionCount,
                        introDurationMs = settings.introDurationMs
                    )
                )
            }
        )
    }
    composable(NavRoutes.IntroDonGame.ROUTE) { backStackEntry ->
        val args = backStackEntry.arguments
        val settings = IntroDonSettings(
            mode = IntroDonMode.valueOf(args?.getString("mode") ?: IntroDonMode.NORMAL.name),
            questionCount = args?.getString("questionCount")?.toIntOrNull() ?: 10,
            introDurationMs = args?.getString("introDurationMs")?.toLongOrNull() ?: 5_000L,
            rushTimeLimitSec = args?.getString("rushTimeLimitSec")?.toIntOrNull() ?: 60,
            selectedBrandIds = decodeIntroDonBrandIds(args?.getString("brandIds"))
        )
        IntroDonGameScreen(settings = settings, onExit = { navController.popBackStack(NavRoutes.IntroDonHome.route, false) })
    }
    composable(NavRoutes.IntroDonParty.ROUTE) { backStackEntry ->
        val args = backStackEntry.arguments
        val settings = IntroDonSettings(
            mode = IntroDonMode.PARTY,
            questionCount = args?.getString("questionCount")?.toIntOrNull() ?: 10,
            introDurationMs = args?.getString("introDurationMs")?.toLongOrNull() ?: 5_000L,
            selectedBrandIds = decodeIntroDonBrandIds(args?.getString("brandIds"))
        )
        IntroDonPartyScreen(settings = settings, onExit = { navController.popBackStack(NavRoutes.IntroDonHome.route, false) })
    }
    composable(NavRoutes.GamesColorMatch.route) {
        ColorMatchGameScreen(onBack = { navController.popBackStack() })
    }
    composable(NavRoutes.GamesIdolQuizSetup.route) {
        IdolQuizSetupScreen(
            onBack = { navController.popBackStack() },
            onStart = { brandIds, mode ->
                navController.navigate(NavRoutes.GamesIdolQuiz.createRoute(brandIds, mode.name))
            }
        )
    }
    composable(NavRoutes.GamesIdolQuiz.ROUTE) { backStackEntry ->
        val brandIds = decodeGameBrandIds(backStackEntry.arguments?.getString("brandIds"))
        IdolQuizScreen(
            selectedBrandIds = brandIds,
            mode = IdolQuizModeSetting.fromName(backStackEntry.arguments?.getString("mode")),
            onBack = { navController.popBackStack() }
        )
    }
    composable(NavRoutes.GamesSongQuizSetup.route) {
        SongSingerQuizSetupScreen(
            onBack = { navController.popBackStack() },
            onStart = { brandIds -> navController.navigate(NavRoutes.GamesSongQuiz.createRoute(brandIds)) }
        )
    }
    composable(NavRoutes.GamesSongQuiz.ROUTE) { backStackEntry ->
        val brandIds = decodeGameBrandIds(backStackEntry.arguments?.getString("brandIds"))
        SongSingerQuizScreen(selectedBrandIds = brandIds, onBack = { navController.popBackStack() })
    }
    composable(NavRoutes.GamesSongGuessSetup.route) {
        SongGuessSetupScreen(
            onBack = { navController.popBackStack() },
            onStart = { brandIds, mode -> navController.navigate(NavRoutes.GamesSongGuess.createRoute(brandIds, mode.name)) }
        )
    }
    composable(NavRoutes.GamesSongGuess.ROUTE) { backStackEntry ->
        val brandIds = decodeGameBrandIds(backStackEntry.arguments?.getString("brandIds"))
        SongGuessScreen(
            selectedBrandIds = brandIds,
            mode = SongGuessModeSetting.fromName(backStackEntry.arguments?.getString("mode")),
            onBack = { navController.popBackStack() },
            onSongClick = { navController.navigate(NavRoutes.SongDetail.createRoute(it)) }
        )
    }
    composable(NavRoutes.GamesLyricsQuizSetup.route) {
        LyricsQuizSetupScreen(
            onBack = { navController.popBackStack() },
            onStart = { brandIds, mode ->
                navController.navigate(NavRoutes.GamesLyricsQuiz.createRoute(brandIds, mode.raw))
            }
        )
    }
    composable(NavRoutes.GamesLyricsQuiz.ROUTE) { backStackEntry ->
        LyricsQuizScreen(
            mode = LyricsQuizModeSetting.fromRaw(backStackEntry.arguments?.getString("mode")),
            selectedBrandIds = decodeGameBrandIds(backStackEntry.arguments?.getString("brandIds")),
            onBack = { navController.popBackStack() },
            onOpenSong = { navController.navigate(NavRoutes.SongDetail.createRoute(it)) }
        )
    }
    composable(NavRoutes.GamesSetlistQuizSetup.route) {
        SetlistQuizSetupScreen(
            onBack = { navController.popBackStack() },
            onStart = { brandIds -> navController.navigate(NavRoutes.GamesSetlistQuiz.createRoute(brandIds)) }
        )
    }
    composable(NavRoutes.GamesSetlistQuiz.ROUTE) { backStackEntry ->
        val brandIds = decodeGameBrandIds(backStackEntry.arguments?.getString("brandIds"))
        SetlistQuizScreen(selectedBrandIds = brandIds, onBack = { navController.popBackStack() })
    }
    composable(NavRoutes.GamesSortMakerSetup.ROUTE) { backStackEntry ->
        val subject = SortMakerSubject.fromKey(backStackEntry.arguments?.getString("subject")) ?: SortMakerSubject.SONG
        SortMakerSetupScreen(
            subject = subject,
            purpose = SortMakerPurpose.SORT,
            onBack = { navController.popBackStack() },
            onPlay = { navController.navigate(NavRoutes.GamesSortMakerPlay.createRoute(subject.key)) }
        )
    }
    composable(NavRoutes.GamesSortMakerPlay.ROUTE) { backStackEntry ->
        val subject = SortMakerSubject.fromKey(backStackEntry.arguments?.getString("subject")) ?: SortMakerSubject.SONG
        val context = LocalContext.current
        val session = remember(subject) { AppModule.from(context).sortMakerStore.session(subject) }
        if (session == null) {
            LaunchedEffect(Unit) { navController.popBackStack() }
        } else {
            SortMakerPlayScreen(
                session = session,
                onBack = { navController.popBackStack() },
                onItemClick = { item ->
                    when (item) {
                        is com.fugaif.imaslivedb.ui.sortmaker.SortMakerItem.SongItem ->
                            navController.navigate(NavRoutes.SongDetail.createRoute(item.song.id))
                        is com.fugaif.imaslivedb.ui.sortmaker.SortMakerItem.IdolItem ->
                            navController.navigate(NavRoutes.IdolDetail.createRoute(item.idol.id))
                    }
                },
                onPlayAgain = {
                    navController.popBackStack(NavRoutes.GamesSortMakerSetup.createRoute(subject.key), false)
                },
                onOpenTierList = { navController.navigate(NavRoutes.GamesTierListEdit.createRoute(it.id)) }
            )
        }
    }
    composable(NavRoutes.GamesTierListSetup.ROUTE) { backStackEntry ->
        val subject = SortMakerSubject.fromKey(backStackEntry.arguments?.getString("subject")) ?: SortMakerSubject.SONG
        SortMakerSetupScreen(
            subject = subject,
            purpose = SortMakerPurpose.TIER,
            onBack = { navController.popBackStack() },
            onPlay = {},
            onOpenTier = { navController.navigate(NavRoutes.GamesTierListEdit.createRoute(it.id)) }
        )
    }
    composable(NavRoutes.GamesTierListEdit.ROUTE) { backStackEntry ->
        val boardId = backStackEntry.arguments?.getString("boardId") ?: ""
        val context = LocalContext.current
        val board = remember(boardId) { AppModule.from(context).tierListStore.find(boardId) }
        if (board == null) {
            LaunchedEffect(Unit) { navController.popBackStack() }
        } else {
            TierListScreen(
                board = board,
                onBack = { navController.popBackStack() },
                onItemClick = { item ->
                    when (item) {
                        is com.fugaif.imaslivedb.ui.sortmaker.SortMakerItem.SongItem ->
                            navController.navigate(NavRoutes.SongDetail.createRoute(item.song.id))
                        is com.fugaif.imaslivedb.ui.sortmaker.SortMakerItem.IdolItem ->
                            navController.navigate(NavRoutes.IdolDetail.createRoute(item.idol.id))
                    }
                }
            )
        }
    }
    detailRoutes(navController)
}

/**
 * 誕生月で絞ったアイドル一覧への行き先。
 *
 * タブごとに NavHost が独立しているので、アイドル詳細を積める全グラフに同じ行き先を
 * 登録する。登録が漏れたタブでは詳細のプロフィール行を押しても遷移できない
 * (どの行が押せるかはコアが決めており、画面側で握りつぶすと OS 間で挙動がズレる)。
 */
private fun NavGraphBuilder.idolsByBirthMonthRoute(navController: NavHostController) {
    composable(NavRoutes.IdolsByBirthMonth.ROUTE) { backStackEntry ->
        val month = backStackEntry.arguments?.getString("month")?.toIntOrNull() ?: return@composable
        IdolsByBirthMonthScreen(
            month = month,
            onBack = { navController.popBackStack() },
            onIdolClick = { navController.navigate(NavRoutes.IdolDetail.createRoute(it)) }
        )
    }
}

/**
 * 絞り込み一覧 4 種 + アイドル×曲の披露履歴。
 *
 * [idolsByBirthMonthRoute] と同じ理由でタブごとの全グラフに登録する — 詳細画面はどのタブにも
 * 積めるので、登録が漏れたタブでは行を押しても遷移できない (押せる見た目だけ残る) 。
 *
 * ルート引数の value は `createRoute` 側で `Uri.encode` 済み。Navigation の
 * `NavDeepLink.getMatchingPathArguments` が取り出す時点で `Uri.decode` するので、
 * ここで復号し直さないこと (`%` を含む値が二重復号で壊れる)。
 */
private fun NavGraphBuilder.filteredListRoutes(navController: NavHostController) {
    composable(NavRoutes.FilteredSongs.ROUTE) { backStackEntry ->
        val kind = backStackEntry.arguments?.getString("kind") ?: return@composable
        val value = backStackEntry.arguments?.getString("value") ?: return@composable
        FilteredSongsScreen(
            kind = kind,
            value = value,
            onBack = { navController.popBackStack() },
            onSongClick = { navController.navigate(NavRoutes.SongDetail.createRoute(it)) }
        )
    }
    composable(NavRoutes.FilteredEvents.ROUTE) { backStackEntry ->
        val kind = backStackEntry.arguments?.getString("kind") ?: return@composable
        val value = backStackEntry.arguments?.getString("value") ?: return@composable
        FilteredEventsScreen(
            kind = kind,
            value = value,
            onBack = { navController.popBackStack() },
            onEventClick = { navController.navigate(NavRoutes.EventDetail.createRoute(it)) }
        )
    }
    composable(NavRoutes.FilteredShows.ROUTE) { backStackEntry ->
        val kind = backStackEntry.arguments?.getString("kind") ?: return@composable
        val value = backStackEntry.arguments?.getString("value") ?: return@composable
        FilteredShowsScreen(
            kind = kind,
            value = value,
            onBack = { navController.popBackStack() },
            onShowClick = { navController.navigate(NavRoutes.Setlist.createRoute(it)) }
        )
    }
    composable(NavRoutes.FilteredIdols.ROUTE) { backStackEntry ->
        val kind = backStackEntry.arguments?.getString("kind") ?: return@composable
        val value = backStackEntry.arguments?.getString("value") ?: return@composable
        FilteredIdolsScreen(
            kind = kind,
            value = value,
            onBack = { navController.popBackStack() },
            onIdolClick = { navController.navigate(NavRoutes.IdolDetail.createRoute(it)) }
        )
    }
    composable(NavRoutes.IdolSongHistory.ROUTE) { backStackEntry ->
        val idolId = backStackEntry.arguments?.getString("idolId") ?: return@composable
        val songId = backStackEntry.arguments?.getString("songId") ?: return@composable
        IdolSongHistoryScreen(
            idolId = idolId,
            songId = songId,
            onBack = { navController.popBackStack() },
            onShowClick = { navController.navigate(NavRoutes.Setlist.createRoute(it)) }
        )
    }
}

/**
 * どのタブにも積める詳細画面と、そこから押せる行き先 (公演/曲/アイドル/ユニット/イベント/
 * お題/タグ/絞り込み一覧)。
 *
 * タブごとに NavHost が独立しているので、詳細画面から押せる行き先は全タブのグラフに
 * 要る。登録の無い行き先へ navigate すると IllegalArgumentException で落ちる。
 * タブ側で詳細を個別に書き写すと、コールバックの渡し漏れ (ユニットのタグが押せない) や
 * 行き先の登録漏れが起きるので、全タブがこれ 1 つを呼ぶ。
 */
private fun NavGraphBuilder.detailRoutes(navController: NavHostController) {
    composable(NavRoutes.EventDetail.ROUTE) { backStackEntry ->
        val eventId = backStackEntry.arguments?.getString("eventId") ?: return@composable
        ShowPageScreen(
            eventId = eventId,
            onBack = { navController.popBackStack() },
            onSongClick = { navController.navigate(NavRoutes.SongDetail.createRoute(it)) },
            onIdolClick = { navController.navigate(NavRoutes.IdolDetail.createRoute(it)) },
            onFilteredShowsClick = { kind, value ->
                navController.navigate(NavRoutes.FilteredShows.createRoute(kind, value))
            },
            onFilteredEventsClick = { kind, value ->
                navController.navigate(NavRoutes.FilteredEvents.createRoute(kind, value))
            },
            onCostumeClick = { navController.navigate(NavRoutes.CostumeShows.createRoute(it)) },
            onPollClick = { navController.navigate(NavRoutes.PollDetail.createRoute(it)) }
        )
    }
    composable(NavRoutes.CostumeShows.ROUTE) { backStackEntry ->
        val costumeId = backStackEntry.arguments?.getString("costumeId") ?: return@composable
        CostumeShowsScreen(
            costumeId = costumeId,
            onBack = { navController.popBackStack() },
            onShowClick = { navController.navigate(NavRoutes.Setlist.createRoute(it)) }
        )
    }
    composable(
        NavRoutes.Setlist.ROUTE,
        arguments = listOf(navArgument("predict") { type = NavType.BoolType; defaultValue = false })
    ) { backStackEntry ->
        val showId = backStackEntry.arguments?.getString("showId") ?: return@composable
        ShowPageScreen(
            showId = showId,
            opensPrediction = backStackEntry.arguments?.getBoolean("predict") ?: false,
            onBack = { navController.popBackStack() },
            onSongClick = { navController.navigate(NavRoutes.SongDetail.createRoute(it)) },
            onIdolClick = { navController.navigate(NavRoutes.IdolDetail.createRoute(it)) },
            onFilteredShowsClick = { kind, value ->
                navController.navigate(NavRoutes.FilteredShows.createRoute(kind, value))
            },
            onFilteredEventsClick = { kind, value ->
                navController.navigate(NavRoutes.FilteredEvents.createRoute(kind, value))
            },
            onCostumeClick = { navController.navigate(NavRoutes.CostumeShows.createRoute(it)) },
            onPollClick = { navController.navigate(NavRoutes.PollDetail.createRoute(it)) }
        )
    }
    composable(NavRoutes.SongDetail.ROUTE) { backStackEntry ->
        val songId = backStackEntry.arguments?.getString("songId") ?: return@composable
        SongDetailScreen(
            songId = songId,
            onBack = { navController.popBackStack() },
            onUnitClick = { navController.navigate(NavRoutes.UnitDetail.createRoute(it)) },
            onIdolClick = { navController.navigate(NavRoutes.IdolDetail.createRoute(it)) },
            onShowClick = { navController.navigate(NavRoutes.Setlist.createRoute(it)) },
            onPollClick = { navController.navigate(NavRoutes.PollDetail.createRoute(it)) },
            onFilteredSongsClick = { kind, value ->
                navController.navigate(NavRoutes.FilteredSongs.createRoute(kind, value))
            }
        )
    }
    composable(NavRoutes.IdolDetail.ROUTE) { backStackEntry ->
        val idolId = backStackEntry.arguments?.getString("idolId") ?: return@composable
        IdolDetailScreen(
            idolId = idolId,
            onNavigateBack = { navController.popBackStack() },
            onNavigateToUnitDetail = { navController.navigate(NavRoutes.UnitDetail.createRoute(it)) },
            onNavigateToSongDetail = { navController.navigate(NavRoutes.SongDetail.createRoute(it)) },
            onNavigateToShowDetail = { navController.navigate(NavRoutes.Setlist.createRoute(it)) },
            onNavigateToIdolDetail = { navController.navigate(NavRoutes.IdolDetail.createRoute(it)) },
            onPollClick = { navController.navigate(NavRoutes.PollDetail.createRoute(it)) },
            onIdolTagClick = { navController.navigate(NavRoutes.IdolTagDetail.createRoute(it)) },
            onNavigateToBirthMonth = { navController.navigate(NavRoutes.IdolsByBirthMonth.createRoute(it)) },
            onNavigateToSongHistory = { id, songId ->
                navController.navigate(NavRoutes.IdolSongHistory.createRoute(id, songId))
            },
            onFilteredIdolsClick = { kind, value ->
                navController.navigate(NavRoutes.FilteredIdols.createRoute(kind, value))
            },
            onNavigateToIdolCalls = { navController.navigate(NavRoutes.IdolCalls.createRoute(it)) }
        )
    }
    composable(NavRoutes.IdolCalls.ROUTE) { backStackEntry ->
        val idolId = backStackEntry.arguments?.getString("idolId") ?: return@composable
        IdolCallListScreen(
            idolId = idolId,
            onNavigateBack = { navController.popBackStack() },
            onNavigateToIdolDetail = { navController.navigate(NavRoutes.IdolDetail.createRoute(it)) }
        )
    }
    composable(NavRoutes.UnitDetail.ROUTE) { backStackEntry ->
        val unitId = backStackEntry.arguments?.getString("unitId") ?: return@composable
        UnitDetailScreen(
            unitId = unitId,
            onNavigateBack = { navController.popBackStack() },
            onNavigateToIdolDetail = { navController.navigate(NavRoutes.IdolDetail.createRoute(it)) },
            onNavigateToSongDetail = { navController.navigate(NavRoutes.SongDetail.createRoute(it)) },
            onNavigateToUnitDetail = { navController.navigate(NavRoutes.UnitDetail.createRoute(it)) },
            onPollClick = { navController.navigate(NavRoutes.PollDetail.createRoute(it)) },
            onUnitTagClick = { navController.navigate(NavRoutes.UnitTagDetail.createRoute(it)) }
        )
    }
    composable(NavRoutes.PollDetail.ROUTE) { backStackEntry ->
        val pollId = backStackEntry.arguments?.getString("pollId") ?: return@composable
        PollDetailScreen(
            pollId = pollId,
            onBack = { navController.popBackStack() },
            onOpen = { dest ->
                val route = when (dest) {
                    is com.fugaif.imaslivedb.ui.polls.PollDestination.Idol -> NavRoutes.IdolDetail.createRoute(dest.id)
                    is com.fugaif.imaslivedb.ui.polls.PollDestination.Unit -> NavRoutes.UnitDetail.createRoute(dest.id)
                    is com.fugaif.imaslivedb.ui.polls.PollDestination.Song -> NavRoutes.SongDetail.createRoute(dest.id)
                    is com.fugaif.imaslivedb.ui.polls.PollDestination.Event -> NavRoutes.EventDetail.createRoute(dest.id)
                    is com.fugaif.imaslivedb.ui.polls.PollDestination.Show -> NavRoutes.Setlist.createRoute(dest.id)
                }
                navController.navigate(route)
            }
        )
    }
    composable(NavRoutes.TagDetail.ROUTE) { backStackEntry ->
        val tagId = backStackEntry.arguments?.getString("tagId") ?: return@composable
        TagDetailScreen(
            tagId = tagId,
            onBack = { navController.popBackStack() },
            onSongClick = { navController.navigate(NavRoutes.SongDetail.createRoute(it)) }
        )
    }
    composable(
        NavRoutes.Article.ROUTE,
        arguments = listOf(navArgument("title") { type = NavType.StringType; defaultValue = "" })
    ) { backStackEntry ->
        val type = backStackEntry.arguments?.getString("targetType") ?: return@composable
        val id = backStackEntry.arguments?.getString("targetId") ?: return@composable
        ArticleScreen(
            targetType = type,
            targetId = id,
            title = backStackEntry.arguments?.getString("title")?.ifEmpty { null } ?: id,
            onBack = { navController.popBackStack() }
        )
    }
    composable(NavRoutes.Glossary.route) {
        GlossaryIndexScreen(onBack = { navController.popBackStack() })
    }
    composable(NavRoutes.IdolTagDetail.ROUTE) { backStackEntry ->
        val tagId = backStackEntry.arguments?.getString("tagId") ?: return@composable
        IdolTagDetailScreen(
            tagId = tagId,
            onBack = { navController.popBackStack() },
            onIdolClick = { navController.navigate(NavRoutes.IdolDetail.createRoute(it)) }
        )
    }
    composable(NavRoutes.UnitTagDetail.ROUTE) { backStackEntry ->
        val tagId = backStackEntry.arguments?.getString("tagId") ?: return@composable
        UnitTagDetailScreen(
            tagId = tagId,
            onBack = { navController.popBackStack() },
            onUnitClick = { navController.navigate(NavRoutes.UnitDetail.createRoute(it)) }
        )
    }
    idolsByBirthMonthRoute(navController)
    filteredListRoutes(navController)
}
