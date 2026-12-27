package com.fugaif.imaslivedb.ui.songs

import com.fugaif.imaslivedb.ui.theme.ImasMotion
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.delay
import android.content.Context
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.fugaif.imaslivedb.data.model.WeightedSampling
import com.fugaif.imaslivedb.data.model.Brand
import com.fugaif.imaslivedb.data.model.Idol
import com.fugaif.imaslivedb.data.model.ImasUnit
import com.fugaif.imaslivedb.data.model.PerformanceHistoryRow
import com.fugaif.imaslivedb.data.model.Song
import com.fugaif.imaslivedb.data.model.SongPerformanceEvidence
import com.fugaif.imaslivedb.data.model.SongVideo
import com.fugaif.imaslivedb.data.model.UserMark
import com.fugaif.imaslivedb.data.community.CommunityApi
import com.fugaif.imaslivedb.di.AppModule
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import uniffi.imas_core.KamisabiCompletion
import uniffi.imas_core.SongDateRow
import uniffi.imas_core.SongStreamLink
import uniffi.imas_core.ShowWithEventNameRecord
import com.fugaif.imaslivedb.data.local.localWrite
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.text

data class SongDetailUiState(
    val isLoading: Boolean = true,
    val song: Song? = null,
    val originalArtists: List<Idol> = emptyList(),
    /** 原唱者がこの曲を歌うときの色 (idol id → `#RRGGBB`)。パート分けとペンライトの「アイドルの色」に使う。 */
    val singerColors: Map<String, String> = emptyMap(),
    val performerArtists: List<Idol> = emptyList(),
    val performanceHistory: List<PerformanceHistoryRow> = emptyList(),
    /** 日付の行 (初出・CD 発売日・配信開始日)。並びと出す条件はコアが決める。 */
    val dateRows: List<SongDateRow> = emptyList(),
    /** 「サブスク」の行の下に並べるリンク (未解禁で買える曲の購入)。出すかはコアが決める。 */
    val streamLinks: List<SongStreamLink> = emptyList(),
    val unit: ImasUnit? = null,
    val brand: Brand? = null,
    /** 現地回収済み (参加ライブでこの曲が披露された) 公演一覧。 */
    val collectedShows: List<ShowWithEventNameRecord> = emptyList(),
    /** 関連楽曲 (同シリーズ/ユニット/原唱共有, ローカル算出)。 */
    val relatedSongs: List<Song> = emptyList(),
    /**
     * 披露実績から出した共起曲と歌唱者 (共有コアのスナップショット走査)。
     * EMPTY になるのは披露 0 回の曲だけで、そのとき画面は
     * 節を出さない。単位が 2 つある点は [SongPerformanceEvidence] の注記を参照。
     */
    val performanceEvidence: SongPerformanceEvidence = SongPerformanceEvidence.EMPTY,
    /** タグが似ている楽曲 (この曲が好きな人にはこれも, サーバ算出)。 */
    val similarTagSongs: List<Song> = emptyList(),
    val similarSharedTags: Map<String, Int> = emptyMap(),
    val songVideos: List<SongVideo> = emptyList(),
    val tags: List<CommunityApi.SongTag> = emptyList(),
    val penlight: CommunityApi.PenlightResult? = null,
    val isFavorite: Boolean = false,
    /** みんなのお気に入り・再生回数 (集計を取れなかったら null)。 */
    val communityCounts: uniffi.imas_core.SongCommunityStat? = null,
    /** [communityCounts] を読んだ時点でお気に入りが付いていたか。サーバの数はこの印を含んでいる。 */
    val favoriteAtLoad: Boolean = false,
    /** KAMISABI カードを所持済みか (song.hasKamisabiCard が true の曲でのみ意味を持つ)。 */
    val isCardOwned: Boolean = false,
    /**
     * この曲のブランド (商品) での所持コンプ。分母の規則はコア一本
     * (`SnapshotStore.kamisabiCompletion` / [SongRepository.fetchKamisabiCompletion])
     * なので、ここでは受け取った値をそのまま持つだけで加工しない。
     */
    val kamisabiCompletion: KamisabiCompletion? = null,
    /** 歌詞タブの取得結果。歌詞タブを一度開くまでは null (束ね取得に同梱せず遅延取得)。 */
    val lyrics: com.fugaif.imaslivedb.data.lyrics.LyricsResult? = null,
    val isLyricsLoading: Boolean = false
) {
    /**
     * ★ の横に出すお気に入りの数。読んだ時点から印が変わった分だけその場で足し引きする
     * (送信は通信を待たない)。数を読めていなければ null。iOS `DetailSheetViewModel.favoriteCount`。
     */
    val favoriteCount: Long?
        get() = communityCounts?.let { c ->
            val delta = (if (isFavorite) 1 else 0) - (if (favoriteAtLoad) 1 else 0)
            maxOf(0L, c.favorites.toLong() + delta)
        }
}

class SongDetailViewModel : ViewModel() {

    private val _uiState = MutableStateFlow(SongDetailUiState())
    val uiState: StateFlow<SongDetailUiState> = _uiState.asStateFlow()

    private var api: CommunityApi? = null
    private var currentSongId: String? = null
    private var appModule: AppModule? = null

    fun load(context: Context, songId: String) {
        currentSongId = songId
        viewModelScope.launch {
            val module = AppModule.from(context)
            appModule = module
            api = module.communityApi
            // 画面遷移のアニメーション中に中身を差し替えると引っかかるので、**出すのは**遷移の後。
            // 読むのは今すぐ始める (待ってから読み始めると、待ち時間ぶんがそのまま遅れになる)。
            val transition = launch { delay(ImasMotion.LOAD_AFTER_TRANSITION_MS) }
            // 集計系コミュニティ (Worker D1) はネットワーク。手元の読みと並べて投げる。
            val community = async { fetchCommunity(songId) }

            val songs = module.songRepository
            val song = songs.fetchSong(songId)
            // 互いに独立な読みは並べる。直列に待つと、その本数ぶん中身が出るのが遅れる。
            val originalArtistsJob = async { songs.fetchSongArtists(songId, "original") }
            val singerColorsJob = async { songs.fetchSongSingerColors(songId) }
            val performerArtistsJob = async { songs.fetchSongArtists(songId, "performer") }
            val historyJob = async { songs.fetchSongPerformanceHistory(songId) }
            val dateRowsJob = async { songs.fetchSongDateRows(songId) }
            val streamLinksJob = async { runCatching { songs.fetchSongStreamLinks(songId) }.getOrDefault(emptyList()) }
            val unitJob = async { song?.unitId?.let { module.unitRepository.fetchUnit(it) } }
            val brandJob = async { song?.brandId?.let { id -> module.statsRepository.fetchSongBrands().firstOrNull { it.id == id } } }
            val collectedShowsJob = async { songs.fetchCollectedShows(songId) }
            val relatedSongsJob = async {
                if (song != null) songs.fetchRelatedSongs(song, limit = 8) else emptyList()
            }
            // 曲詳細 1 オープンにつき FFI は 1 回だけ。共起と歌唱者はコア側で束ねてある
            // (スナップショットが無いときは Room の固定 4 クエリ。行ごとには引かない)。
            val evidenceJob = async { module.performanceEvidenceRepository.fetchSongPerformanceEvidence(songId) }
            val videosJob = async { module.database.communityDao().videosForSong(songId) }
            val isFavoriteJob = async { module.userMarkRepository.isOn(UserMark.SONG, songId, UserMark.FAVORITE) }
            // コンプ率は KAMISABI 収録曲だけが対象。それ以外の曲では無駄な集計を避ける。
            // 分母は**この曲のブランド (商品)** — KAMISABI は ML/SideM/シャニの別商品なので、
            // 全商品合算 (brandId=null) を出すと「収録 150 曲中」のような実態と合わない数になる。
            var isCardOwned = false
            var kamisabiCompletion: KamisabiCompletion? = null
            if (song?.hasKamisabiCard == true) {
                val ownedIds = module.userMarkRepository.ownedSongIds()
                kamisabiCompletion = songs.fetchKamisabiCompletion(song.brandId, ownedIds.toList())
                isCardOwned = songId in ownedIds
            }
            val loaded = SongDetailUiState(
                isLoading = false,
                song = song,
                originalArtists = originalArtistsJob.await(),
                singerColors = singerColorsJob.await(),
                performerArtists = performerArtistsJob.await(),
                performanceHistory = historyJob.await(),
                dateRows = dateRowsJob.await(),
                streamLinks = streamLinksJob.await(),
                unit = unitJob.await(),
                brand = brandJob.await(),
                collectedShows = collectedShowsJob.await(),
                relatedSongs = relatedSongsJob.await(),
                performanceEvidence = evidenceJob.await(),
                songVideos = videosJob.await(),
                isFavorite = isFavoriteJob.await(),
                isCardOwned = isCardOwned,
                kamisabiCompletion = kamisabiCompletion
            )
            transition.join()
            _uiState.value = loaded
            // 失敗しても本体表示は維持。
            val fetched = community.await()
            applyCommunity(songId, fetched)
            applySimilarSongs(songId, fetched.detail?.similar.orEmpty())
        }
    }

    private class CommunityFetch(
        val detail: CommunityApi.SongDetail?,
        val counts: uniffi.imas_core.SongCommunityStat?
    )

    /** タグ・ペンライト・似ている曲は束ねの 1 往復。数は 30 分持っている全曲ぶんの集計から引く。 */
    private suspend fun fetchCommunity(songId: String): CommunityFetch = coroutineScope {
        val a = api ?: return@coroutineScope CommunityFetch(null, null)
        val detail = async { runCatching { a.songDetail(songId) }.getOrNull() }
        val stats = async { runCatching { a.songStats() }.getOrNull() }
        CommunityFetch(
            detail.await(),
            stats.await()?.let { uniffi.imas_core.communityStatFor(it, songId) }
        )
    }

    private fun applyCommunity(songId: String, fetched: CommunityFetch) {
        if (currentSongId != songId) return
        _uiState.value = _uiState.value.copy(
            tags = fetched.detail?.tags ?: emptyList(),
            penlight = fetched.detail?.penlight,
            communityCounts = fetched.counts,
            favoriteAtLoad = _uiState.value.isFavorite
        )
    }

    /** タグや投票を変えた後の取り直し。似ている曲は入れ替えない (顔ぶれが変わると落ち着かない)。 */
    private suspend fun loadCommunity(songId: String) {
        applyCommunity(songId, fetchCommunity(songId))
    }

    /**
     * タグ類似のおすすめ楽曲をサーバから取得し、ローカル DB で Song に解決する。
     *
     * サーバは候補を近い順に多め (50 件) 返すので、そこから表示分を**毎回抽選**する。
     * 近さを重みにした重み付き抽選なので、似ている曲が中心に出つつ、
     * 少しだけタグが被っている曲もときどき混ざる。曲を開き直すと顔ぶれが変わる。
     */
    private suspend fun applySimilarSongs(songId: String, candidates: List<CommunityApi.SimilarSongEntry>) {
        val module = appModule ?: return
        if (candidates.isEmpty() || currentSongId != songId) return
        val picked = WeightedSampling.pick(candidates, SIMILAR_SONGS_DISPLAY_COUNT) { it.pickWeight }
        val resolved = module.songRepository.fetchSongsByIds(picked.map { it.songId })
        val byId = resolved.associateBy { it.id }
        val sharedTags = picked.associate { it.songId to it.sharedTags }
        // 抽選順 (重み付きのランダム順) を維持する。
        val ordered = picked.mapNotNull { byId[it.songId] }
        if (currentSongId == songId) {
            _uiState.value = _uiState.value.copy(similarTagSongs = ordered, similarSharedTags = sharedTags)
        }
    }

    /**
     * タグ投票のトグル。完了後にタグを再取得。
     *
     * ここに権限判定は無い (書き込みの素の口)。付ける方向は必ず画面側の
     * `startCommunityEdit` ゲートを通してから呼ぶこと — 直接呼ぶと未ログイン/BAN 済みでも
     * 投票が飛ぶ。外す方向 (`tag.mine`) は iOS の contextMenu 同様ゲートしない。
     */
    fun toggleTag(tag: CommunityApi.SongTag) {
        val songId = currentSongId ?: return
        val a = api ?: return
        viewModelScope.launch {
            runCatching {
                if (tag.mine) a.removeTag(songId, tag.id) else a.applyTag(songId, tag.id)
            }
            loadCommunity(songId)
        }
    }

    /** タグ追加ピッカー (SongTagPickerSheet) で新規タグを適用した後の再取得。 */
    fun onTagsApplied() {
        val songId = currentSongId ?: return
        viewModelScope.launch { loadCommunity(songId) }
    }

    /** お気に入りトグル (端末ローカル)。 */
    fun toggleFavorite() {
        val songId = currentSongId ?: return
        val module = appModule ?: return
        viewModelScope.launch {
            val now = localWrite(L10n.Songs.writeFavorite.text()) {
                module.userMarkRepository.toggle(UserMark.SONG, songId, UserMark.FAVORITE)
            } ?: return@launch
            _uiState.value = _uiState.value.copy(isFavorite = now)
        }
    }

    /**
     * KAMISABI カード所持トグル (端末ローカル)。
     *
     * `owned` を手元で加減しない — 数え方はコア一本 ([SongRepository.fetchKamisabiCompletion])
     * なので `load()` と同じ呼び方で引き直す。スナップショット上の 150 件走査で十分安く、
     * 手計算にすると数え方が変わったときに静かにズレる (iOS も引き直す形)。
     */
    fun toggleCardOwned() {
        val songId = currentSongId ?: return
        val module = appModule ?: return
        val brandId = _uiState.value.song?.brandId
        viewModelScope.launch {
            val now = localWrite(L10n.Songs.writeCard.text()) {
                module.userMarkRepository.toggle(UserMark.SONG, songId, UserMark.OWNED)
            } ?: return@launch
            val ownedIds = module.userMarkRepository.ownedSongIds()
            val completion = module.songRepository.fetchKamisabiCompletion(brandId, ownedIds.toList())
            _uiState.value = _uiState.value.copy(isCardOwned = now, kamisabiCompletion = completion)
        }
    }

    /** ペンライト投票完了後の再取得。 */
    fun onPenlightVoted() {
        val songId = currentSongId ?: return
        viewModelScope.launch { loadCommunity(songId) }
    }

    /**
     * 歌詞タブを初めて開いたとき (または再試行・保存後) に呼ぶ。iOS は曲詳細の束ね取得に
     * 同梱されて届くが、Android にその経路が無いので歌詞タブを開いたタイミングで
     * 個別に取りに行く ([LyricsApi.lyrics] は 1 リクエスト 1 曲、許諾の条件通り)。
     */
    fun loadLyrics() {
        val songId = currentSongId ?: return
        val module = appModule ?: return
        viewModelScope.launch {
            _uiState.value = _uiState.value.copy(isLyricsLoading = true)
            val result = module.lyricsApi.lyrics(songId)
            if (currentSongId == songId) {
                _uiState.value = _uiState.value.copy(lyrics = result, isLyricsLoading = false)
            }
        }
    }

    private companion object {
        /** おすすめとして画面に出す件数。候補はサーバから多めに取り、ここまで絞る。 */
        const val SIMILAR_SONGS_DISPLAY_COUNT = 6
    }
}
