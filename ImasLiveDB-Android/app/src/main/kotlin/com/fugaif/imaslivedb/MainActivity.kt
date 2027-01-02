package com.fugaif.imaslivedb

import uniffi.imas_core.CardReceiveVia
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.net.Uri
import android.content.res.Configuration
import android.os.Build
import androidx.core.content.ContextCompat
import com.fugaif.imaslivedb.player.LyricsPip
import com.fugaif.imaslivedb.player.LyricsSession
import kotlinx.coroutines.flow.combine
import android.os.Bundle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.SystemUpdate
import androidx.compose.material.icons.filled.Warning
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.lifecycle.lifecycleScope
import com.fugaif.imaslivedb.data.core.SnapshotUnavailableException
import com.fugaif.imaslivedb.data.db.DatabaseBoot
import com.fugaif.imaslivedb.data.notification.NotificationScheduler
import com.fugaif.imaslivedb.data.sync.CloudKitSyncEngine
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyState
import com.fugaif.imaslivedb.ui.games.DailyPickSheet
import com.fugaif.imaslivedb.ui.settings.BrandRoleSetupSheet
import com.fugaif.imaslivedb.data.local.BrandRoleLaunchPrompt
import com.fugaif.imaslivedb.ui.ledger.TicketExpensePrompt
import com.fugaif.imaslivedb.ui.navigation.AppNavigation
import com.fugaif.imaslivedb.ui.theme.ImasLiveDBTheme
import kotlinx.coroutines.launch
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.TextButton
import com.fugaif.imaslivedb.data.local.LocalWriteFailure
import com.fugaif.imaslivedb.data.sync.LocalDataStartup
import com.fugaif.imaslivedb.data.applink.PollLinkIncoming
import com.fugaif.imaslivedb.data.applink.DetailLinkIncoming
import com.fugaif.imaslivedb.data.applink.DetailLinks
import com.fugaif.imaslivedb.data.applink.PollLinks
import com.fugaif.imaslivedb.data.producercard.IncomingProducerCard
import com.fugaif.imaslivedb.data.producercard.ProducerCardIncoming
import com.fugaif.imaslivedb.data.producercard.ProducerCardIntent
import com.fugaif.imaslivedb.data.producercard.ProducerCardIntents
import com.fugaif.imaslivedb.i18n.AppLanguage
import com.fugaif.imaslivedb.i18n.LocalizedActivity
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.producercard.ProducerCardIncomingHost

class MainActivity : LocalizedActivity() {
    /** P名刺のリンク・名刺ファイルで起動した。はじめの案内 (担当ブランド) より受け取りを優先して、案内は出さない。 */
    private var openedByLink = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // 引数なしの enableEdgeToEdge() は、システムバーのアイコン色を**端末の**ライト/ダーク
        // 設定から決める (auto)。アプリの配色 (ImasLiveDBTheme) も同じ設定に追従するので、
        // 「暗い面には明るいアイコン / 明るい面には暗いアイコン」が常に揃う。
        // SystemBarStyle.dark などで固定すると、ライトモードで明るいアイコンが明るい地に乗って消える。
        // 端末のモードに関係なく下端まで暗い画面 (ゲームのステージ) は、ImasDarkNavigationBar で
        // ナビゲーションバーのアイコンだけ個別に明るくする。
        enableEdgeToEdge()
        // 画面の崩れの検知 (デバッグ版だけ。`am start … --ez layout_audit true` で起動したとき)。
        if (BuildConfig.DEBUG && intent?.getBooleanExtra("layout_audit", false) == true) {
            com.fugaif.imaslivedb.ui.designsystem.ImasLayoutAudit.enabled = true
        }
        val module = AppModule.from(this)
        // 右上の自分と「自分」の画面をサンプルのアカウントで撮る (デバッグ版だけ。`--es me_preview signedIn|photo`)。
        if (BuildConfig.DEBUG) intent?.getStringExtra("me_preview")?.let { module.authService.debugPreview(this, it) }
        // 検索欄に語を入れた状態で撮る (デバッグ版だけ。`--es initial_search 千早が… --es initial_tab songs|events`)。
        // adb では日本語を打てないので、タブ間の受け渡し (`CrossTabSearch`) に乗せて入れる。
        if (BuildConfig.DEBUG) {
            intent?.getStringExtra("initial_search")?.let { q ->
                val tab = if (intent?.getStringExtra("initial_tab") == "events") {
                    com.fugaif.imaslivedb.ui.navigation.TopLevelTab.Events
                } else {
                    com.fugaif.imaslivedb.ui.navigation.TopLevelTab.Songs
                }
                com.fugaif.imaslivedb.ui.search.CrossTabSearch.hand(q, tab)
            }
            // 称号ガチャの演出を見本の結果で流す (GachaDemo)。
            com.fugaif.imaslivedb.ui.games.GachaDemo.mode = intent?.getStringExtra("gacha_demo")
            intent?.getStringExtra("initial_cd_query")?.let { com.fugaif.imaslivedb.ui.songs.DebugLaunch.cdQuery = it }
        }
        val boot = module.databaseBoot
        val sync = module.syncEngine
        val versionGate = module.minimumVersionGate
        openDatabase()
        // P名刺のリンク・名刺ファイルで開かれた (回転などで作り直したときは二度受け取らない)。
        if (savedInstanceState == null) {
            openedByLink = ProducerCardIntents.parse(intent) != null || PollLinks.parse(intent) != null ||
                DetailLinks.parse(intent) != null
            handleProducerCardIntent(intent)
            handlePollLinkIntent(intent)
            handleDetailLinkIntent(intent)
        }
        setUpLyricsPip()
        setContent {
            ImasLiveDBTheme {
                // 下限より古い版は、どの画面よりも先に止める (古い版のまま同期・編集させない)。
                // 前回取れた下限で判定するので、取りに行く前から効いている。
                val minimumVersion by versionGate.minimum.collectAsState()
                if (versionGate.requiresUpdate(minimumVersion)) {
                    ForceUpdateScreen()
                    return@ImasLiveDBTheme
                }
                when (val bootState = boot.state.collectAsState().value) {
                    DatabaseBoot.State.Preparing -> SyncLoadingScreen(CloudKitSyncEngine.SyncState.Idle, onRetry = {})
                    is DatabaseBoot.State.Failed -> DatabaseRecoveryScreen(bootState.detail, onRetry = ::openDatabase)
                    DatabaseBoot.State.Ready -> {
                        androidx.compose.foundation.layout.Box(androidx.compose.ui.Modifier.fillMaxSize()) {
                            AppRoot(sync)
                            // 参考動画の小窓。画面を移っても流れ続けるよう、画面の一番上に重ねる。
                            com.fugaif.imaslivedb.ui.components.VideoPiPHost()
                        }
                        com.fugaif.imaslivedb.ui.components.SpotifyPlaybackAlert()
                        com.fugaif.imaslivedb.ui.components.UpdateAvailableAlert()
                        com.fugaif.imaslivedb.ui.components.ReviewPromptHost()
                        // 歌詞のピクチャ・イン・ピクチャの間は、窓いっぱいに歌詞の行だけを出す。
                        if (LyricsPip.isInPip.collectAsState().value) {
                            com.fugaif.imaslivedb.ui.lyrics.LyricsPipContent()
                        }
                    }
                }
            }
        }
    }

    /**
     * 端末の DB を開き、開けたら DB を読む起動時の処理を始める。開けなければ復旧画面が出る
     * (その「もう一度試す」もここを呼ぶ)。
     */
    private fun openDatabase() {
        val module = AppModule.from(this)
        lifecycleScope.launch {
            module.databaseBoot.prepare()
            // P名刺のすれちがいをオンのままにしていたら再開する (12 時間を過ぎていれば止める)。
            if (module.databaseBoot.state.value == DatabaseBoot.State.Ready) module.streetPassService.resumeIfNeeded()
            // 通知の積み直しはスナップショットを読むので、seed の投入・入れ直しの後 (AppRoot) に回す。
        }
    }

    /** DB を開けた後の画面。 */
    @Composable
    private fun AppRoot(sync: CloudKitSyncEngine) {
        val state by sync.state.collectAsState()
        // null=判定中 / true=データあり / false=データ無し
        // 設定の「言語」で作り直したときは、名前まで読み直し終えているので準備の画面を挟まない。
        val switched = remember { AppLanguage.consumeSwitched() }
        var hasData by remember { mutableStateOf(if (switched) true else null) }
        var retryKey by remember { mutableStateOf(0) }
        /** マスタのスナップショットを読み込めなかったときの詳細。 */
        var loadError by remember { mutableStateOf<String?>(null) }
        LaunchedEffect(retryKey) {
            if (switched && retryKey == 0) return@LaunchedEffect
            loadError = null
            // 初回 (データ無し) は seed DB を投入してから判定する。これで CloudKit token
            // 未設定でも実データで起動できる (token はリリース版の最新化のためだけ)。
            val module = AppModule.from(this@MainActivity)
            // マスタの読み取りはスナップショットだけが答えるので、seed の投入・入れ直しを済ませてから
            // 読み直したものを画面に出す (先に誰かが読んだ空・古いスナップショットを出さない)。
            // 読み込めなければ再試行の画面へ。
            val prepared = try {
                LocalDataStartup.prepare(sync, module.snapshotStoreProvider) != null
            } catch (e: SnapshotUnavailableException) {
                loadError = L10n.AppShell.bootLoadFailed(message = e.message.orEmpty(), detail = e.cause?.message ?: L10n.AppShell.bootUnknown.text()).text()
                return@LaunchedEffect
            }
            // データありなら即UI表示してバックグラウンド差分同期 (アプリのスコープで走る)。
            sync.requestSync(automatic = true)
            if (prepared) {
                // ローカル通知を毎回まるごと組み直す (iOS ImasLiveDBApp と同じ起動時フック)。
                // AlarmManager の予約はアプリ更新や端末再起動で消えるうえ、担当/お気に入りの
                // 増減も起動のたびに拾い直したいので、差分更新ではなく全消去 → 全再スケジュール。
                // 未許可なら中で何もしないので、ここで権限を要求することはない。
                // マスタを読み直した後に回す (RedTeam A-M3)。画面は待たない。
                module.appScope.launch { NotificationScheduler.rescheduleAll(this@MainActivity) }
            }
            hasData = prepared
        }
        // 端末の設定で言語が変わって作り直したときは、名前が新しい言語になるまで待つ (前の言語の名前を画面が覚えるため)。
        val snapshots = remember { AppModule.from(this@MainActivity).snapshotStoreProvider }
        val ready = loadError == null && (hasData == true ||
            (state is CloudKitSyncEngine.SyncState.Completed && snapshots.nameLanguage == AppLanguage.applied))
        if (ready) {
            // 起動時の日替わりピック。データが揃ってから 1 回だけ枠を消費する
            // (「今日はもう出したか」の判定と印付けはコア + GameProgressStore)。
            // 回転などで作り直されても出したままにする (枠は消費済みなので、remember だと二度と出ない)。
            var showDailyPick by rememberSaveable {
                mutableStateOf(AppModule.from(this@MainActivity).gameProgressStore.consumeDailySheetSlot())
            }
            // 初回起動 (入れたばかり) はまず担当ブランドを選んでもらう (飛ばしても 1 度きり)。
            // 既存のユーザーには P名刺の画像 (SNS に貼る画像) をはじめて開いたときに出す。リンクから開いたときは出さない。
            var showBrandSetup by rememberSaveable { mutableStateOf(BrandRoleLaunchPrompt.consume(this@MainActivity, openedByLink)) }
            // オーバーレイにするのは、この上でタグピッカー (ModalBottomSheet) を開くため。
            // ボトムシートの中からボトムシートを開くと重なりとタッチ処理が壊れる。
            Box(modifier = Modifier.fillMaxSize()) {
                AppNavigation()
                // 参加を付けた直後の「チケット代を記録しますか」。参加登録の入口は
                // 一覧のスワイプ・公演の参加シート・セトリ画面と複数あるので、
                // 出すのは**アプリのルート 1 箇所**にまとめる (iOS ContentView と同じ)。
                TicketExpensePrompt()
                // P名刺のリンク・名刺ファイルを開いたときの受け取りの確認 (アプリのどこからでも)。
                ProducerCardIncomingHost()
                // 端末にしか無いデータの書き込み失敗は、どの画面で起きてもここで知らせる。
                LocalWriteFailureAlert()
                // ログイン直後・ノートを公開する前の書き手の @ID 決め (iOS は最前面のウィンドウ)。
                com.fugaif.imaslivedb.ui.writer.WriterHandlePromptHost()
                if (showBrandSetup) {
                    BrandRoleSetupSheet(onDismiss = { showBrandSetup = false })
                } else if (showDailyPick) {
                    DailyPickSheet(onDismiss = { showDailyPick = false })
                }
            }
        } else {
            // seed 投入失敗などでデータが無いまま Error になった場合、再起動せず
            // その場でやり直せるように再試行を用意する (無限「データを準備中…」の防止)。
            val shown = loadError?.let { CloudKitSyncEngine.SyncState.Error(it) } ?: state
            SyncLoadingScreen(shown, onRetry = { retryKey++ })
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleProducerCardIntent(intent)
        handlePollLinkIntent(intent)
        handleDetailLinkIntent(intent)
    }

    /** お題の共有 URL を開いたら、お題の画面へ (iOS `ContentView.handleDeeplink` の `.poll`)。 */
    /** 公演・イベントのリンク (iOS `Deeplink.event` / `.show`)。開くのは AppNavigation。 */
    private fun handleDetailLinkIntent(intent: Intent?) {
        DetailLinks.parse(intent)?.let(DetailLinkIncoming::present)
    }

    private fun handlePollLinkIntent(intent: Intent?) {
        PollLinks.parse(intent)?.let(PollLinkIncoming::present)
    }

    /**
     * P名刺の URL・名刺ファイル (.imascard) を受け取りの確認へ渡す (iOS `ContentView.handleDeeplink`)。
     * どの形を名刺と読むか・ファイルの中身の検査はコア。読めないファイルは知らせだけ出す。
     */
    private fun handleProducerCardIntent(intent: Intent?) {
        when (val link = ProducerCardIntents.parse(intent)) {
            is ProducerCardIntent.Card -> ProducerCardIncoming.present(
                IncomingProducerCard(link.payload, emptyList(), CardReceiveVia.LINK)
            )
            is ProducerCardIntent.File -> lifecycleScope.launch {
                val contents = ProducerCardIntents.readCardFile(this@MainActivity, link.uri)
                if (contents != null) {
                    ProducerCardIncoming.present(
                        IncomingProducerCard(contents.payload, contents.images, CardReceiveVia.FILE)
                    )
                } else {
                    ProducerCardIncoming.reportFileFailed()
                }
            }
            null -> Unit
        }
    }

    // MARK: - 歌詞のピクチャ・イン・ピクチャ (LyricsPip)

    private val pipToggleReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            AppModule.from(context).lyricsPlayback.togglePlay()
        }
    }

    /** PiP の窓の再生ボタンを受け、自分で浮かぶかどうか・ボタンの記号を再生の状態に合わせて更新し続ける。 */
    private fun setUpLyricsPip() {
        if (!LyricsPip.isSupported(this)) return
        ContextCompat.registerReceiver(
            this, pipToggleReceiver, IntentFilter(LyricsPip.ACTION_TOGGLE_PLAY), ContextCompat.RECEIVER_NOT_EXPORTED
        )
        val playback = AppModule.from(this).lyricsPlayback
        lifecycleScope.launch {
            combine(playback.isPlaying, playback.loadedSongId, LyricsSession.state, LyricsPip.playerVisible) { _, _, _, _ -> }
                .collect { runCatching { setPictureInPictureParams(LyricsPip.params(this@MainActivity, playback)) } }
        }
    }

    /** API 30 までは自分で浮かぶ設定が無いので、ホームへ出る合図で浮かべる。 */
    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) return
        val playback = AppModule.from(this).lyricsPlayback
        if (LyricsPip.isSupported(this) && LyricsPip.shouldAutoEnter(playback)) LyricsPip.enter(this, playback)
    }

    override fun onPictureInPictureModeChanged(isInPictureInPictureMode: Boolean, newConfig: Configuration) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        LyricsPip.setInPip(isInPictureInPictureMode)
    }

    override fun onDestroy() {
        if (LyricsPip.isSupported(this)) runCatching { unregisterReceiver(pipToggleReceiver) }
        super.onDestroy()
    }

    override fun onStart() {
        super.onStart()
        // サインイン済みなら isAdmin / BAN 状態をサーバから最新化する。BAN は /auth/login では
        // 返らないため、これが無いと BAN 済みユーザーに編集導線が出続ける。前面に出たときに、
        // 間隔を空けて問い合わせる (iOS は起動時)。
        val module = AppModule.from(this)
        // 古い版を締め出す下限を取り直す。起動 (作り直しを含む) では必ず、前面に戻ったときは
        // 取り直し間隔 (コア) が経っていれば。
        val forceVersionCheck = !versionCheckedThisProcess
        versionCheckedThisProcess = true
        module.appScope.launch { module.minimumVersionGate.refresh(force = forceVersionCheck) }
        // セッションの期限が近ければ先に再発行する (JWT は 1 年で切れる)。
        module.appScope.launch {
            module.authService.refreshSessionIfDue()
            // ほかの端末・Web で付けた記録を拾う (ログイン中だけ)。再発行が済んでから。
            launch { module.userMarkSyncService.syncNow() }
            module.authService.refreshMeIfDue()
        }
        // 送れなかったお気に入りの集計を送り直す。
        module.appScope.launch { module.favoriteAggregation.flushPending() }
        // 貯めた再生回数を送る (1 時間に 1 回まで。空なら何もしない)。
        module.appScope.launch { module.playCountRepository.flushIfDue() }
        // ライブのバナーの取り込み元が設定されていれば、新しいライブの分を取る (1 日 1 回)。
        module.appScope.launch { module.eventBannerStore.syncIfDue() }
    }

    override fun onStop() {
        super.onStop()
        // 背面に回るときも送る (送る時間でなければ何もしない)。
        val module = AppModule.from(this)
        module.appScope.launch { module.playCountRepository.flushIfDue() }
    }
}

/**
 * 端末ローカルの書き込み失敗の知らせ ([LocalWriteFailure])。出ている間は次を重ねない
 * (iOS `LocalWriteFailureAlert` と同じ)。ダイアログは別ウィンドウなので、シートの上にも出る。
 */
@Composable
private fun LocalWriteFailureAlert() {
    var notice by remember { mutableStateOf<LocalWriteFailure.Notice?>(null) }
    LaunchedEffect(Unit) {
        LocalWriteFailure.notices.collect { if (notice == null) notice = it }
    }
    notice?.let { shown ->
        AlertDialog(
            onDismissRequest = { notice = null },
            title = { Text(shown.title) },
            text = { Text(shown.message) },
            confirmButton = { TextButton(onClick = { notice = null }) { Text("OK") } }
        )
    }
}

/** プロセスの中で下限を一度でも取りに行ったか (最初の 1 回は間隔に関係なく取りに行く)。 */
private var versionCheckedThisProcess = false

/**
 * この版のままでは開けないときの全画面 (iOS `ForceUpdateView` と同じ。[MinimumVersionGate])。
 *
 * **閉じられない。** ここに来るのは「古い版のまま動かすと共有のデータを壊す」ときだけ。
 * 見た目は DB を開けなかったときの画面と同じ地に DS の空の状態を置き、端末のデータは
 * 消えないことを必ず添える。
 */
@Composable
private fun ForceUpdateScreen() {
    val context = androidx.compose.ui.platform.LocalContext.current
    Surface(modifier = Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background) {
        // 文字を大きくしている人でも読み切れるようにスクロールさせる。
        Column(
            modifier = Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(vertical = 32.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.Center
        ) {
            ImasEmptyState(
                icon = Icons.Filled.SystemUpdate,
                title = L10n.AppShell.forceUpdateTitle.resolve(),
                message = L10n.AppShell.forceUpdateMessagePlay.resolve(),
                actionTitle = L10n.AppShell.forceUpdateOpenPlay.resolve(),
                onAction = { openPlayStore(context) }
            )
        }
    }
}

private fun openPlayStore(context: Context) {
    val id = context.packageName
    runCatching {
        context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse("market://details?id=$id")))
    }.onFailure {
        runCatching {
            context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse("https://play.google.com/store/apps/details?id=$id")))
        }
    }
}

/**
 * DB を開けなかったときの画面 (iOS `DatabaseRecoveryView` と同じ)。端末のデータは消していないので、
 * 「もう一度試す」だけを出す。再インストールは勧めない (端末にしかないデータが消える)。
 */
@Composable
private fun DatabaseRecoveryScreen(detail: String, onRetry: () -> Unit) {
    Surface(modifier = Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background) {
        // 文字を大きくしている人でも読み切れるようにスクロールさせる。
        Column(
            modifier = Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(vertical = 32.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.Center
        ) {
            ImasEmptyState(
                icon = Icons.Filled.Warning,
                title = L10n.AppShell.bootFailedTitle.resolve(),
                message = L10n.AppShell.bootFailedMessage.resolve(),
                actionTitle = L10n.AppShell.bootFailedRetry.resolve(),
                onAction = onRetry
            )
            SelectionContainer {
                Text(
                    L10n.AppShell.bootFailedDetail(detail = detail).resolve(),
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    textAlign = TextAlign.Center,
                    modifier = Modifier.padding(horizontal = 24.dp)
                )
            }
        }
    }
}

@Composable
private fun SyncLoadingScreen(state: CloudKitSyncEngine.SyncState, onRetry: () -> Unit) {
    Surface(modifier = Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background) {
        Column(
            modifier = Modifier.fillMaxSize().padding(32.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.Center
        ) {
            when (state) {
                is CloudKitSyncEngine.SyncState.Error -> {
                    Text(
                        L10n.AppShell.syncFailedTitle.resolve(),
                        style = MaterialTheme.typography.titleMedium,
                        textAlign = TextAlign.Center
                    )
                    Text(
                        state.message,
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                        textAlign = TextAlign.Center,
                        modifier = Modifier.padding(top = 8.dp)
                    )
                    androidx.compose.material3.Button(onClick = onRetry, modifier = Modifier.padding(top = 16.dp)) {
                        Text(L10n.Common.actionRetry.resolve())
                    }
                }
                is CloudKitSyncEngine.SyncState.Syncing -> {
                    CircularProgressIndicator(modifier = Modifier.size(48.dp))
                    Text(
                        L10n.AppShell.syncProgress(name = state.label, step = state.step, total = state.total).resolve(),
                        style = MaterialTheme.typography.bodyMedium,
                        modifier = Modifier.padding(top = 16.dp)
                    )
                }
                else -> {
                    CircularProgressIndicator(modifier = Modifier.size(48.dp))
                    Text(
                        L10n.AppShell.syncPreparing.resolve(),
                        style = MaterialTheme.typography.bodyMedium,
                        modifier = Modifier.padding(top = 16.dp)
                    )
                }
            }
        }
    }
}
