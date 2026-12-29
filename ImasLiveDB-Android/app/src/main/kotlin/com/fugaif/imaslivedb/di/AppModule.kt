package com.fugaif.imaslivedb.di

import android.content.Context
import android.util.Log
import com.fugaif.imaslivedb.data.auth.AuthService
import com.fugaif.imaslivedb.data.backup.BackupTransferApi
import com.fugaif.imaslivedb.data.core.SnapshotStoreProvider
import com.fugaif.imaslivedb.data.core.VoiceActorDirectory
import com.fugaif.imaslivedb.data.db.AppDatabase
import com.fugaif.imaslivedb.data.db.DatabaseBoot
import com.fugaif.imaslivedb.data.edit.EditApi
import com.fugaif.imaslivedb.data.image.BulkImageImporter
import com.fugaif.imaslivedb.data.image.CustomImageStore
import com.fugaif.imaslivedb.data.local.ReviewPrompt
import com.fugaif.imaslivedb.data.repository.CalendarRepository
import com.fugaif.imaslivedb.data.repository.EditFeedRepository
import com.fugaif.imaslivedb.data.repository.EventRepository
import com.fugaif.imaslivedb.data.repository.ExpenseRepository
import com.fugaif.imaslivedb.data.repository.IdolRepository
import com.fugaif.imaslivedb.data.repository.MasterEditRepository
import com.fugaif.imaslivedb.data.repository.PerformanceEvidenceRepository
import com.fugaif.imaslivedb.data.repository.PersonalTagRepository
import com.fugaif.imaslivedb.data.repository.CoreSetlistForecastRepository
import com.fugaif.imaslivedb.data.repository.PredictionServiceVoting
import com.fugaif.imaslivedb.data.repository.SearchRepository
import com.fugaif.imaslivedb.data.repository.SetlistForecastReading
import com.fugaif.imaslivedb.data.repository.SetlistPredictionVoting
import com.fugaif.imaslivedb.data.repository.ShowTicketRepository
import com.fugaif.imaslivedb.data.repository.SongRepository
import com.fugaif.imaslivedb.data.repository.StatsRepository
import com.fugaif.imaslivedb.data.repository.UnitRepository
import com.fugaif.imaslivedb.data.repository.UserMarkRepository
import com.fugaif.imaslivedb.data.community.CommunityApi
import com.fugaif.imaslivedb.data.community.DiscordLinkService
import com.fugaif.imaslivedb.data.community.FavoriteAggregation
import com.fugaif.imaslivedb.data.community.BadgeService
import com.fugaif.imaslivedb.data.community.LocalPollVoteLog
import com.fugaif.imaslivedb.data.community.SetlistLikeService
import com.fugaif.imaslivedb.data.community.SetlistPredictionService
import com.fugaif.imaslivedb.data.net.WorkerHttpClient
import com.fugaif.imaslivedb.data.games.GameProgressStore
import com.fugaif.imaslivedb.data.games.QuizResumeStore
import com.fugaif.imaslivedb.data.games.SortMakerStore
import com.fugaif.imaslivedb.data.games.TierListStore
import com.fugaif.imaslivedb.data.sync.CloudKitSyncEngine
import com.fugaif.imaslivedb.data.spotify.SpotifyService
import com.fugaif.imaslivedb.ui.theme.BrandColors
import kotlinx.coroutines.CoroutineExceptionHandler
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/**
 * Manual DI container. Obtain via AppModule.from(context).
 * All instances are singletons scoped to the Application.
 */
class AppModule private constructor(context: Context) {

    private val appContext: Context = context.applicationContext
    val database: AppDatabase = AppDatabase.getInstance(context)

    /** 起動時に DB を開く流れ。開けるまで画面は DB を読まない (開けなければ復旧画面)。 */
    val databaseBoot: DatabaseBoot = DatabaseBoot {
        withContext(Dispatchers.IO) { database.openHelper.writableDatabase }
    }

    /**
     * プロセス寿命の処理用 (画面を離れても止まらない)。個々の失敗が他を巻き込まないよう
     * SupervisorJob、捕まえ損ねた例外でプロセスごと落とさないようハンドラで受けて記録だけする。
     */
    val appScope: CoroutineScope = CoroutineScope(
        SupervisorJob() + Dispatchers.IO +
            CoroutineExceptionHandler { _, e -> Log.e(TAG, "バックグラウンドの処理が失敗", e) }
    )

    /**
     * 共有コア (imas-core) のインメモリスナップショット。読み取り系リポジトリの第一経路。
     * Application.onCreate の start() で起動時 load + sync 完了ごとの reload が始まる。
     */
    val snapshotStoreProvider: SnapshotStoreProvider by lazy {
        SnapshotStoreProvider(appContext, syncEngine).also { provider ->
            // ブランドの色は描画から同期で引く (読めていなければ null = ニュートラル)。
            BrandColors.install {
                provider.currentGeneration()?.let { (generation, store) ->
                    runCatching { store.brandRecords() }.getOrNull()?.let { generation to it }
                }
            }
            // 現任の声優も同じく描画から同期で引く (声優の履歴 idol_voice_actors が正)。
            VoiceActorDirectory.install { provider.currentGeneration() }
        }
    }

    val eventRepository: EventRepository by lazy { EventRepository(database, snapshotStoreProvider) }
    val calendarRepository: CalendarRepository by lazy { CalendarRepository(database, snapshotStoreProvider) }
    val songRepository: SongRepository by lazy { SongRepository(database, snapshotStoreProvider) }
    val idolRepository: IdolRepository by lazy { IdolRepository(database, snapshotStoreProvider) }
    val unitRepository: UnitRepository by lazy { UnitRepository(database, snapshotStoreProvider) }
    val statsRepository: StatsRepository by lazy { StatsRepository(database, communityApi, snapshotStoreProvider) }
    val searchRepository: SearchRepository by lazy { SearchRepository(snapshotStoreProvider) }
    // 曲詳細の披露実績 (共起曲 / 歌唱者)。集計はコアのスナップショットが答える。
    val performanceEvidenceRepository: PerformanceEvidenceRepository by lazy {
        PerformanceEvidenceRepository(database, snapshotStoreProvider)
    }
    /** ユーザーが端末に取り込んだアイドル/ユニット/ブランド画像。filesDir 配下でウィジェットと共有する。 */
    val customImageStore: CustomImageStore by lazy { CustomImageStore(appContext) }
    /** ライブのバナー (利用者が指定した外部 JSON から取り込む)。1 日 1 回読み直すので、アプリで 1 つ。 */
    val eventBannerStore: com.fugaif.imaslivedb.data.image.EventBannerStore by lazy {
        com.fugaif.imaslivedb.data.image.EventBannerStore(appContext)
    }
    /** 画像の一括インポート。進捗を画面をまたいで持つため、アプリで 1 つ。 */
    val bulkImageImporter: BulkImageImporter by lazy {
        BulkImageImporter(
            store = customImageStore,
            idolRepository = idolRepository,
            db = database,
        )
    }
    val userMarkRepository: UserMarkRepository by lazy {
        UserMarkRepository(
            database,
            onSongFavoriteChanged = favoriteAggregation::report,
            onAttendanceAdded = reviewPrompt::noteMilestone,
            onMarksChanged = { userMarkSyncService.scheduleSync() },
            onMarksRestored = { userMarkSyncService.resendAll() },
        )
    }
    /** 自分の記録をアカウントで同期する (ログイン中だけ動く)。 */
    val userMarkSyncService: com.fugaif.imaslivedb.data.sync.UserMarkSyncService by lazy {
        com.fugaif.imaslivedb.data.sync.UserMarkSyncService(
            db = database,
            scope = appScope,
            accountId = { authService.accountId },
            post = { body ->
                val response = workerHttpClient.request("POST", "/me/marks/sync", org.json.JSONObject(body))
                if (!response.isSuccess) throw java.io.IOException("HTTP ${response.code}")
                response.body ?: throw java.io.IOException("empty body")
            },
            prefs = appContext.getSharedPreferences(
                com.fugaif.imaslivedb.data.sync.UserMarkSyncService.PREFS_NAME, Context.MODE_PRIVATE
            ),
            includeStream = { userMarkRepository.includeStreamInCollection },
            onIncludeStream = { com.fugaif.imaslivedb.ui.theme.AppPreferences.applySyncedIncludeStream(appContext, it) },
        )
    }
    /** アプリ内レビューを出す時機 (参加ライブの登録を数える)。 */
    val reviewPrompt: ReviewPrompt by lazy { ReviewPrompt(appContext) }
    /** 曲のお気に入りをみんなの集計に送る (失敗は端末に積んで送り直す)。 */
    val favoriteAggregation: FavoriteAggregation by lazy {
        FavoriteAggregation(appContext, appScope, send = communityApi::toggleFavorite)
    }
    /** 曲の再生回数 (試聴 / フル) を数えて、みんなの集計に送る。貯めた分は端末に持つ。 */
    val playCountRepository: com.fugaif.imaslivedb.data.community.PlayCountRepository by lazy {
        com.fugaif.imaslivedb.data.community.PlayCountRepository(appContext, appScope, send = communityApi::postPlays)
    }
    val personalTagRepository: PersonalTagRepository by lazy { PersonalTagRepository(database) }
    val expenseRepository: ExpenseRepository by lazy { ExpenseRepository(database) }
    /** P名刺 (自分の名刺と名刺入れ。端末にだけある)。 */
    val producerCardRepository: com.fugaif.imaslivedb.data.repository.ProducerCardRepository by lazy {
        com.fugaif.imaslivedb.data.repository.ProducerCardRepository(database)
    }
    /** P名刺のすれちがいモード (プロセスの間ずっと 1 つ)。 */
    val streetPassService: com.fugaif.imaslivedb.data.producercard.StreetPassService by lazy {
        com.fugaif.imaslivedb.data.producercard.StreetPassService(appContext, this)
    }
    val playlistRepository: com.fugaif.imaslivedb.data.repository.PlaylistRepository by lazy {
        com.fugaif.imaslivedb.data.repository.PlaylistRepository(database)
    }
    val showTicketRepository: ShowTicketRepository by lazy { ShowTicketRepository(database) }
    val authService: AuthService by lazy {
        // 自分の投票履歴は端末ローカルでアカウントに紐づかないので、サインアウトで捨てる。
        // 投票に添える属性はアカウントの値。写しを捨てて、次のアカウントに前の人の属性を添えない。
        AuthService(appContext).also { auth ->
            // ログインしたら、この端末の記録をアカウントに足し、ほかの端末・Web の記録を受け取る。
            auth.addSignInListener { appScope.launch { userMarkSyncService.syncNow() } }
            auth.addSignOutListener {
                localPollVoteLog.clear()
                com.fugaif.imaslivedb.data.local.VoterAttributesStore.resetForSignOut(appContext)
            }
        }
    }
    val spotifyService: SpotifyService by lazy { SpotifyService(appContext, snapshotStoreProvider) }
    /** ChatGPT のプランで「文で探す」を動かす連携 (サインイン状態・保存)。 */
    val chatGptPlanService: com.fugaif.imaslivedb.data.chatgpt.ChatGptPlanService by lazy {
        com.fugaif.imaslivedb.data.chatgpt.ChatGptPlanService(appContext)
    }
    /** ChatGPT プランの仕事 (関数呼び出しの往復) の共通の実行役。 */
    val chatGptPlanTaskRunner: com.fugaif.imaslivedb.data.chatgpt.ChatGptPlanTaskRunner by lazy {
        com.fugaif.imaslivedb.data.chatgpt.ChatGptPlanTaskRunner(chatGptPlanService)
    }
    val naturalSearchRunner: com.fugaif.imaslivedb.data.chatgpt.NaturalSearchRunner by lazy {
        com.fugaif.imaslivedb.data.chatgpt.NaturalSearchRunner(chatGptPlanTaskRunner, snapshotStoreProvider)
    }
    val prepDjRunner: com.fugaif.imaslivedb.data.chatgpt.PrepDjRunner by lazy {
        com.fugaif.imaslivedb.data.chatgpt.PrepDjRunner(chatGptPlanTaskRunner, snapshotStoreProvider)
    }
    val callSheetRunner: com.fugaif.imaslivedb.data.chatgpt.CallSheetRunner by lazy {
        com.fugaif.imaslivedb.data.chatgpt.CallSheetRunner(chatGptPlanTaskRunner)
    }
    val assistantRunner: com.fugaif.imaslivedb.data.chatgpt.AssistantRunner by lazy {
        com.fugaif.imaslivedb.data.chatgpt.AssistantRunner(chatGptPlanTaskRunner, snapshotStoreProvider, playlistRepository, userMarkRepository, expenseRepository, producerCardRepository, appContext)
    }
    /**
     * タブとして出すチャットの状態の持ち主。画面より長く生きるので、タブを離れても返事待ちと実行は続く。
     * シートで出すチャットは、これとは別に [newAssistantController] で作る (閉じたら止める)。
     */
    val assistantTabController: com.fugaif.imaslivedb.ui.chatgpt.AssistantController by lazy { newAssistantController() }

    fun newAssistantController(): com.fugaif.imaslivedb.ui.chatgpt.AssistantController =
        com.fugaif.imaslivedb.ui.chatgpt.AssistantController(appContext, assistantRunner, assistantExecutor, chatGptPlanService)

    /** チャットの「これからやること」を既存の書き込み口に写す役。 */
    val assistantExecutor: com.fugaif.imaslivedb.data.chatgpt.AssistantExecutor by lazy {
        com.fugaif.imaslivedb.data.chatgpt.AssistantExecutor(
            marks = userMarkRepository,
            personalTags = personalTagRepository,
            playlists = playlistRepository,
            expenses = expenseRepository,
            songs = songRepository,
            events = eventRepository,
            context = appContext,
            playback = lyricsPlayback,
            predictions = setlistPredictionService,
            likes = setlistLikeService,
            cardEditor = com.fugaif.imaslivedb.data.chatgpt.AssistantCardEditor(appContext, this),
        )
    }
    /** Worker (imas-live-api) への HTTP。セッションはリクエストの時点の値を付ける。 */
    /** 回収のシェアのリンク。 */
    val collectionShareApi: com.fugaif.imaslivedb.data.community.CollectionShareApi by lazy {
        com.fugaif.imaslivedb.data.community.CollectionShareApi(workerHttpClient)
    }
    val workerHttpClient: WorkerHttpClient by lazy { WorkerHttpClient(appContext, { authService.sessionToken }, renewer = authService) }
    val communityApi: CommunityApi by lazy { CommunityApi(workerHttpClient) }
    /** 称号ガチャのポイント・称号 (ガチャ画面と P名刺で共有)。 */
    val gachaRepository: com.fugaif.imaslivedb.data.gacha.GachaRepository by lazy {
        com.fugaif.imaslivedb.data.gacha.GachaRepository(
            workerHttpClient, appContext.getSharedPreferences("gacha", Context.MODE_PRIVATE)
        )
    }
    val deskApi: com.fugaif.imaslivedb.data.community.DeskApi by lazy { com.fugaif.imaslivedb.data.community.DeskApi(workerHttpClient) }
    /** ノート (ブログ) の読み書き。 */
    val noteApi: com.fugaif.imaslivedb.data.community.NoteApi by lazy { com.fugaif.imaslivedb.data.community.NoteApi(workerHttpClient) }
    /** 記事 (用語辞典) の口。実体は [communityApi]。 */
    val articleSending: com.fugaif.imaslivedb.data.community.ArticleSending get() = communityApi
    /** お題のひとこと (公開コメント) の口と、非表示を覚える端末の置き場。 */
    val pollCommenting: com.fugaif.imaslivedb.data.community.PollCommenting get() = communityApi
    val pollCommentHideStore: com.fugaif.imaslivedb.data.local.PollCommentHideStoring by lazy {
        com.fugaif.imaslivedb.data.local.PollCommentHideStore(appContext)
    }
    /** みんなのプレイリスト (公開・一覧・差し替え・取り下げ)。 */
    val communityPlaylistApi: com.fugaif.imaslivedb.data.community.CommunityPlaylistApi by lazy {
        com.fugaif.imaslivedb.data.community.CommunityPlaylistApi(workerHttpClient)
    }
    /** 歌詞の追従・記録の再生 (フル再生。Apple Music か Spotify に振り分ける)。 */
    val lyricsPlayback: com.fugaif.imaslivedb.player.LyricsPlayback by lazy {
        com.fugaif.imaslivedb.player.RoutedLyricsPlayback(
            apple = com.fugaif.imaslivedb.player.AppleMusicLyricsPlayback(
                appContext as android.app.Application, workerHttpClient, songRepository
            ),
            spotifyPlayback = com.fugaif.imaslivedb.player.SpotifyLyricsPlayback(appContext, spotifyService),
            spotify = spotifyService,
        )
    }
    /** 歌詞 (取得・ここ好き・タイミング・行の区切り)。JASRAC・NexTone とも許諾取得済み。 */
    val lyricsApi: com.fugaif.imaslivedb.data.lyrics.LyricsApi by lazy {
        com.fugaif.imaslivedb.data.lyrics.LyricsApi(workerHttpClient)
    }
    val editApi: EditApi by lazy { EditApi(workerHttpClient, authService) }
    val setlistLikeService: SetlistLikeService by lazy { SetlistLikeService(workerHttpClient) }
    /** 手応え (Good の新着・セトリの閲覧数) と公演の奥付。 */
    /** 自分の編集の件数と内訳 (マイ投稿)。値はサーバにだけある。 */
    val badgeService: BadgeService by lazy { BadgeService(workerHttpClient, authService) }
    /** 書き手の @ID (ノートの書き手のページ)。 */
    val writerHandleService: com.fugaif.imaslivedb.data.auth.WriterHandleService by lazy {
        com.fugaif.imaslivedb.data.auth.WriterHandleService(workerHttpClient, authService)
    }
    val contributionFeedbackService: com.fugaif.imaslivedb.data.community.ContributionFeedbackService by lazy {
        com.fugaif.imaslivedb.data.community.ContributionFeedbackService(appContext, workerHttpClient, authService)
    }
    /** Discord のロール受け取り (認可 URL の発行)。 */
    val discordLinkService: DiscordLinkService by lazy { DiscordLinkService(workerHttpClient) }
    /** セトリ予想 (みんなの予想)。覚え書きを画面をまたいで共有するため、アプリで 1 つ。 */
    val setlistPredictionService: SetlistPredictionService by lazy { SetlistPredictionService(workerHttpClient) }
    /** セトリ予想への投票 (機械予測の「予想に入れる」が使う)。 */
    val setlistPredictionVoting: SetlistPredictionVoting by lazy { PredictionServiceVoting(setlistPredictionService) }
    /** セトリの機械予測。点数も理由もコアのスナップショットが答える。 */
    val setlistForecastReading: SetlistForecastReading by lazy { CoreSetlistForecastRepository(snapshotStoreProvider) }
    val editFeedRepository: EditFeedRepository by lazy { EditFeedRepository(snapshotStoreProvider) }
    val masterEditRepository: MasterEditRepository by lazy { MasterEditRepository(database, snapshotStoreProvider) }
    val syncEngine: CloudKitSyncEngine by lazy { CloudKitSyncEngine(appContext, database, scope = appScope) }
    val localPollVoteLog: LocalPollVoteLog by lazy { LocalPollVoteLog(appContext) }
    val gameProgressStore: GameProgressStore by lazy { GameProgressStore(appContext) }
    val quizResumeStore: QuizResumeStore by lazy { QuizResumeStore(appContext) }
    val sortMakerStore: SortMakerStore by lazy { SortMakerStore(appContext) }
    val tierListStore: TierListStore by lazy { TierListStore(appContext) }
    val backupTransferApi: BackupTransferApi by lazy { BackupTransferApi(workerHttpClient) }
    /** 古い版を締め出す下限 (最低バージョン)。 */
    val minimumVersionGate: com.fugaif.imaslivedb.data.version.MinimumVersionGate by lazy {
        com.fugaif.imaslivedb.data.version.MinimumVersionGate(appContext)
    }

    companion object {
        private const val TAG = "AppModule"

        @Volatile
        private var instance: AppModule? = null

        fun from(context: Context): AppModule {
            return instance ?: synchronized(this) {
                instance ?: AppModule(context.applicationContext).also { instance = it }
            }
        }
    }
}
