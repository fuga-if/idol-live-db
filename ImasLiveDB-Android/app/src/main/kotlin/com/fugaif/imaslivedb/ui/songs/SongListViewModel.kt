package com.fugaif.imaslivedb.ui.songs

import android.content.Context
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.fugaif.imaslivedb.data.community.CommunityApi
import com.fugaif.imaslivedb.data.core.SongSearchOnDeviceAi
import com.fugaif.imaslivedb.data.local.localWrite
import com.fugaif.imaslivedb.data.model.AlbumSummary
import com.fugaif.imaslivedb.data.model.JstDay
import com.fugaif.imaslivedb.data.model.SeriesSummary
import com.fugaif.imaslivedb.data.model.UserMark
import com.fugaif.imaslivedb.data.repository.SongSearchItem
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.theme.AppPreferences
import com.fugaif.imaslivedb.ui.theme.MasteryScale
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import uniffi.imas_core.KamisabiCompletion
import uniffi.imas_core.SearchChip
import uniffi.imas_core.SongSearchAiShape
import uniffi.imas_core.SongSearchContext
import uniffi.imas_core.SongSearchQuery
import uniffi.imas_core.SongSearchSuggestion
import uniffi.imas_core.SongTagVotes
import uniffi.imas_core.PickedSongs
import uniffi.imas_core.SongSearchView
import uniffi.imas_core.SortCondition
import uniffi.imas_core.songSearchDefaultQuery
import uniffi.imas_core.songSearchNeededTags
import uniffi.imas_core.songSearchRemoveChip

/** 曲一覧の表示形式。iOS `SongListMode` の移植。 */
enum class SongListMode {
    SONGS, ALBUMS, SERIES;
}

/**
 * 行のどこに当たった色を敷くか ([com.fugaif.imaslivedb.ui.components.SongRowMatch])。
 * 検索欄は文のまま打つ形になったので、一覧の行で色を敷くのは曲名の語だけ。
 */
enum class SongSearchMode {
    TITLE, PERFORMER, CREATOR;
}

data class SongListUiState(
    val isLoading: Boolean = true,
    /** 一覧の行 (コア `songSearch` の並びどおり)。 */
    val rows: List<SongSearchItem> = emptyList(),
    /** 検索欄の文 (文のまま打てる)。 */
    val searchText: String = "",
    /** 札を外した鍵 (文から拾った札)。文の中のその語を拾わなくなる。 */
    val dismissed: List<String> = emptyList(),
    /** 絞り込みシートで組んだ条件。検索欄の文から組んだ条件はコアがこれに合わせる。 */
    val sheet: SongSearchQuery = songSearchDefaultQuery(),
    /** 端末の AI の答え (規則で拾い残しがあったときだけ)。文が変わったら捨てる。 */
    val aiShape: SongSearchAiShape? = null,
    /** 文 + シート (+ AI) から組んだクエリ・札・欄の中の色。 */
    val view: SongSearchView? = null,
    /** [view] を組んだときの文。欄の色 (UTF-16 の範囲) は、この文と欄の文が同じときだけ敷く。 */
    val viewText: String = "",
    /** コアが実際に使った並び。 */
    val sortKey: String = "",
    val sortLabel: String = "",
    val ascending: Boolean = false,
    /** 表示形式 (楽曲 / アルバム / シリーズ)。 */
    val listMode: SongListMode = SongListMode.SONGS,
    // タグ絞り込み (TagFilterSheet) で選択中のタグ。id は sheet.mine.tags と揃える。
    val selectedTags: List<CommunityApi.CommunityTag> = emptyList(),
    // 行アイコン用のマーク集合・回収数 (song_id ベース)。
    val myPickSongIds: Set<String> = emptySet(),
    /** 「KAMISABI収録のみ」絞り込み中だけ入る所持コンプ (分母の規則はコア一本)。 */
    val kamisabiCompletion: KamisabiCompletion? = null,
    val collectedCounts: Map<String, Int> = emptyMap(),
    /** 習熟度の段階 (0 = 未設定)。一覧の行に出す。 */
    val masteryLevels: Map<String, UByte> = emptyMap(),
    val masteryScale: MasteryScale = MasteryScale.standard,
    // タグ絞り込み中(単一タグ選択時のみ)の song_id → 票数。
    val tagVoteCounts: Map<String, Int> = emptyMap(),
    /** タグ絞り込みの取得が (オフライン等で) 失敗し、絞り込みを掛けていないか。 */
    val tagFilterError: Boolean = false,
    /** 「歌詞がある曲のみ」の集合が取れず、絞り込みを掛けていないか。 */
    val lyricsFilterError: Boolean = false,
    /** 表示形式 = アルバム / シリーズ のときのカード。 */
    val albums: List<AlbumSummary> = emptyList(),
    val series: List<SeriesSummary> = emptyList(),
    /**
     * 0 曲で、検索欄以外の絞り込みが付いているとき、検索欄の文だけなら何曲当たるか
     * (「外すと N 曲」)。それ以外は null。
     */
    val textOnlyCount: Int? = null,
    /** 打っている途中の語の候補 (検索モードで出す)。[suggestionsText] の文に対するもの。 */
    val suggestions: List<SongSearchSuggestion> = emptyList(),
    val suggestionsText: String = "",
    /** 検索の履歴 (確定した文。新しい順、最大 5 件)。 */
    val history: List<String> = emptyList()
) {
    /** 一覧を引くクエリ (文 + シート)。まだ組めていなければシートのまま。 */
    val query: SongSearchQuery get() = view?.query ?: sheet

    /** 検索欄の下に 1 段で並べる札。 */
    val chips: List<SearchChip> get() = view?.chips.orEmpty()

    /** ツールバーの絞り込みのバッジ。シートで選んだ札の数 (タグは専用のボタンがあるので数えない)。 */
    val filterBadgeCount: Int
        get() = chips.count { !it.fromText && !it.key.startsWith("tag:") } +
            (if (listMode != SongListMode.SONGS) 1 else 0)

    /** 検索欄以外の絞り込みの名前 (札のうち文から拾っていないもの。「種類 名前」)。ChatGPT の答えの札は数えない。 */
    val filterNames: List<String>
        get() = chips.filter { !it.fromText && it.key != "picked" }.map { chip ->
            val name = if (chip.key.startsWith("tag:")) {
                selectedTags.firstOrNull { it.id == chip.name }?.name ?: chip.name
            } else {
                chip.name
            }
            listOf(chip.kind, name).filter { it.isNotEmpty() }.joinToString(" ")
        }

    /** 規則で拾い残しがあるか (「ChatGPTに聞く」の候補。つないでいるかは画面が見る)。 */
    val needsAi: Boolean get() = searchText.isNotBlank() && view?.needsAi == true
}

class SongListViewModel : ViewModel() {

    private val _uiState = MutableStateFlow(SongListUiState())
    val uiState: StateFlow<SongListUiState> = _uiState.asStateFlow()

    private var loadJob: Job? = null
    private var aiJob: Job? = null
    private var appContext: Context? = null
    /** 直近に取れた歌詞の公開曲 id と取得時刻。打鍵のたびに引き直さない。 */
    private var lyricsIdsCache: Pair<Long, Set<String>>? = null

    /** タグの詳細 (付いた曲の一覧) を少しの間覚える。 */
    private val tagDetailCache = mutableMapOf<String, Pair<Long, CommunityApi.TagDetail>>()

    private suspend fun tagDetail(module: AppModule, tagId: String): CommunityApi.TagDetail? {
        val now = System.currentTimeMillis()
        tagDetailCache[tagId]?.let { (at, detail) -> if (now - at < TAG_DETAIL_TTL_MS) return detail }
        val fetched = runCatching { module.communityApi.tagDetail(tagId) }.getOrNull() ?: return null
        tagDetailCache[tagId] = now to fetched
        return fetched
    }

    fun init(context: Context) {
        appContext = context.applicationContext
        _uiState.value = _uiState.value.copy(history = SongSearchHistory.load(context))
        load()
    }

    /**
     * 文で確定する (検索モードの検索キー・履歴・例)。その文で探し、履歴に足す。
     */
    fun submitSearch(text: String) {
        setSearchText(text)
        val ctx = appContext ?: return
        _uiState.value = _uiState.value.copy(history = SongSearchHistory.add(ctx, text))
    }

    /** 「ChatGPTに聞く」の「一覧で見る」。答えの曲を札 (ChatGPT) にし、検索欄の文は空にする。 */
    fun showPicked(picked: PickedSongs) {
        val state = _uiState.value
        _uiState.value = state.copy(
            searchText = "",
            dismissed = emptyList(),
            aiShape = null,
            listMode = SongListMode.SONGS,
            sheet = state.sheet.copy(picked = picked)
        )
        load()
    }

    /**
     * 0 曲のときの「絞り込みを外す」。絞り込みシートの条件・ブランド・タグを既定に戻す
     * (検索欄の文と文から拾った札・ChatGPT の答えの札は残す。並びはそのまま)。
     */
    fun clearFilters() {
        val state = _uiState.value
        _uiState.value = state.copy(
            sheet = songSearchDefaultQuery().copy(sort = state.sheet.sort, picked = state.sheet.picked),
            selectedTags = emptyList()
        )
        load()
    }

    /** 検索欄の文。札と欄の中の色はすぐ、一覧は打ち終わりを少し待ってから引き直す。 */
    fun setSearchText(text: String) {
        val state = _uiState.value
        if (state.searchText == text) return
        _uiState.value = state.copy(
            searchText = text,
            // AI の答えはその文に対するもの。文が変わったら捨てる。
            aiShape = null,
            // 消したら外した札も忘れる (次に打つ文は別の話)。
            dismissed = if (text.isBlank()) emptyList() else state.dismissed
        )
        load(debounceMs = SEARCH_DEBOUNCE_MS)
    }

    /** 札の × 。文から拾った札は「その語を拾わない」に、シートの札はシートの条件から外す。 */
    fun removeChip(chip: SearchChip) {
        val state = _uiState.value
        _uiState.value = if (chip.fromText) {
            state.copy(dismissed = state.dismissed + chip.key)
        } else {
            val sheet = songSearchRemoveChip(state.sheet, chip.key)
            state.copy(sheet = sheet, selectedTags = state.selectedTags.filter { it.id in sheet.mine.tags })
        }
        load()
    }

    /** 絞り込みシートの ✓ 。 */
    fun applySheet(sheet: SongSearchQuery, listMode: SongListMode) {
        val state = _uiState.value
        _uiState.value = state.copy(
            sheet = sheet,
            listMode = listMode,
            selectedTags = state.selectedTags.filter { it.id in sheet.mine.tags }
        )
        load()
    }

    /** 件数行のメニューから並びを変える。軸を変えたら方向はその軸の既定に戻す。 */
    fun setSortKey(key: String) {
        val state = _uiState.value
        if (state.sheet.sort.key == key) return
        _uiState.value = state.copy(sheet = state.sheet.copy(sort = SortCondition(key = key, ascending = null)))
        load()
    }

    fun setSortAscending(ascending: Boolean) {
        val state = _uiState.value
        if (state.ascending == ascending) return
        // おまかせの並びのまま向きだけ変えるときは、いま使っている軸に決めて向きを付ける。
        val key = state.sheet.sort.key.ifEmpty { state.sortKey }
        _uiState.value = state.copy(sheet = state.sheet.copy(sort = SortCondition(key = key, ascending = ascending)))
        load()
    }

    /** アルバムのカードを押したら、その CD で絞った曲一覧に戻す。 */
    fun drillIntoAlbum(album: AlbumSummary) {
        val state = _uiState.value
        _uiState.value = state.copy(
            listMode = SongListMode.SONGS,
            sheet = state.sheet.copy(cdSeries = listOf(album.cdSeries), seriesGroups = emptyList())
        )
        load()
    }

    fun drillIntoSeries(series: SeriesSummary) {
        val state = _uiState.value
        _uiState.value = state.copy(
            listMode = SongListMode.SONGS,
            sheet = state.sheet.copy(seriesGroups = listOf(series.name), cdSeries = emptyList())
        )
        load()
    }

    fun applyTagFilter(tags: List<CommunityApi.CommunityTag>) {
        val state = _uiState.value
        _uiState.value = state.copy(
            selectedTags = tags,
            sheet = state.sheet.copy(mine = state.sheet.mine.copy(tags = tags.map { it.id })),
            // タグはアルバム/シリーズ集計には掛からない。曲一覧に戻してから絞る。
            listMode = if (tags.isNotEmpty()) SongListMode.SONGS else state.listMode
        )
        load()
    }

    /** 行のスワイプで習熟度を付け替える (一覧は取り直さない)。 */
    fun setMastery(songId: String, level: UByte) {
        val ctx = appContext ?: return
        viewModelScope.launch {
            localWrite(L10n.Components.writeMastery.text()) { AppModule.from(ctx).userMarkRepository.setMastery(songId, level) }
                ?: return@launch
            _uiState.value = _uiState.value.copy(
                masteryLevels = _uiState.value.masteryLevels + (songId to level)
            )
        }
    }

    /** 歌詞の公開曲 id。取れなければ手元に残っている分、それも無ければ null。 */
    /** 直前に引いた歌詞の語と当たり (同じ語で何度も Worker を叩かない。語が変われば捨てる)。 */
    private var lastLyricsHits: Pair<String, List<String>?>? = null

    private suspend fun lyricsHitIds(module: AppModule, lyrics: String?): List<String>? {
        val text = lyrics?.trim().orEmpty()
        if (text.isEmpty()) return null
        lastLyricsHits?.let { (q, ids) -> if (q == text) return ids }
        val ids = module.lyricsApi.searchSongIds(text)?.toList()
        lastLyricsHits = text to ids
        return ids
    }

    private suspend fun lyricsSongIds(module: AppModule): Set<String>? {
        val now = System.currentTimeMillis()
        lyricsIdsCache?.let { (at, ids) -> if (now - at < LYRICS_IDS_TTL_MS) return ids }
        val fresh = module.lyricsApi.publishedSongIds()
        if (fresh != null) {
            lyricsIdsCache = now to fresh
            return fresh
        }
        return lyricsIdsCache?.second
    }

    /** 絞り込みシートが、編集中の条件で行の値 (札) を出すのに使う。文から拾った札も含む。 */
    suspend fun chipsFor(sheet: SongSearchQuery): List<SearchChip> {
        val ctx = appContext ?: return emptyList()
        val state = _uiState.value
        return try {
            AppModule.from(ctx).songRepository
                .songSearchView(state.searchText, state.dismissed, sheet, state.aiShape, JstDay.today()).chips
        } catch (e: CancellationException) {
            throw e
        } catch (_: Exception) {
            emptyList()
        }
    }

    private fun load(debounceMs: Long = 0) {
        val ctx = appContext ?: return
        loadJob?.cancel()
        aiJob?.cancel()
        loadJob = viewModelScope.launch {
            val module = AppModule.from(ctx)
            // 札と欄の中の色は打つたびにすぐ出す (文を読むのは軽い)。
            val before = _uiState.value
            val today = JstDay.today()
            val view = module.songRepository.songSearchView(
                before.searchText, before.dismissed, before.sheet, before.aiShape, today
            )
            val suggestions = if (before.searchText.isBlank()) {
                emptyList()
            } else {
                runCatching { module.songRepository.songSearchSuggest(before.searchText, today) }.getOrDefault(emptyList())
            }
            _uiState.value = _uiState.value.copy(
                view = view,
                viewText = before.searchText,
                suggestions = suggestions,
                suggestionsText = before.searchText
            )

            if (debounceMs > 0) delay(debounceMs)
            val state = _uiState.value
            val hasRows = when (state.listMode) {
                SongListMode.SONGS -> state.rows.isNotEmpty()
                SongListMode.ALBUMS -> state.albums.isNotEmpty()
                SongListMode.SERIES -> state.series.isNotEmpty()
            }
            if (!hasRows) _uiState.value = state.copy(isLoading = true)
            if (state.listMode != SongListMode.SONGS) {
                loadCollections(module, state)
                return@launch
            }
            loadSongs(module, view, state)
            scheduleAi(state, view)
        }
    }

    private suspend fun loadSongs(module: AppModule, view: SongSearchView, state: SongListUiState) {
        val query = view.query
        // タグ: Worker D1 (端末外) のタグ詳細を引いて積を取る。1 つでも取れなければ絞らない (null)。
        // 空集合で絞ると「オフラインで引けなかった」が「該当 0 件」と区別が付かない。
        val tagIds = query.mine.tags
        val tagDetails = tagIds.map { tagDetail(module, it) }
        val tagFilterError = tagIds.isNotEmpty() && tagDetails.any { it == null }
        val tagSongIds = if (tagIds.isEmpty() || tagFilterError) {
            null
        } else {
            tagDetails.map { d -> d!!.songs.mapTo(mutableSetOf()) { it.songId } as Set<String> }
                .reduce { acc, s -> acc intersect s }
        }
        val tagVoteCounts = if (tagIds.size == 1 && !tagFilterError) {
            tagDetails[0]!!.songs.associate { it.songId to it.voteCount }
        } else {
            emptyMap()
        }

        // 文の「爽やかな曲」「ロックな曲」に要るタグ。1 つでも引けなければ null (コアは引けた分だけで当てる)。
        val topicTags = songSearchNeededTags(query).map { id -> id to tagDetail(module, id) }
        val topicTagError = topicTags.any { it.second == null }
        val topicTagVotes = if (topicTags.isEmpty() || topicTagError) {
            null
        } else {
            topicTags.flatMap { (id, d) -> d!!.songs.map { SongTagVotes(id, it.songId, it.voteCount.toLong()) } }
        }

        val marks = module.userMarkRepository
        val favoriteIds = marks.favoriteSongIds()
        val notedIds = marks.notedIds(UserMark.SONG)
        val myPickIds = module.songRepository.fetchSongIdsWithAnyArtist(marks.pickedIdolIds())
        val collectedCounts = module.songRepository.fetchSongCollectedCounts()
        val masteryLevels = marks.masteryLevels()
        // 歌詞あり: 取れなければ絞らない (null) で、注意書きで断る。
        val lyricsIds = if (query.has.lyrics) lyricsSongIds(module) else null
        val lyricsFilterError = query.has.lyrics && lyricsIds == null

        val context = SongSearchContext(
            // Android の回収状態は song_id → 回数なので、回収済み (回数 > 0) の集合へ落とす。
            collectedIds = collectedCounts.filterValues { it > 0 }.keys.toList(),
            favoriteIds = favoriteIds.toList(),
            noteIds = notedIds.toList(),
            myPickSongIds = myPickIds.toList(),
            tagSongIds = tagSongIds?.toList(),
            tagVoteCounts = tagVoteCounts.mapValues { it.value.toLong() },
            // コールガイド・歌詞タイミング・パート分けの集合は Android ではまだ引かない (null = 絞らない)。
            callGuideSongIds = null,
            lyricTimingSongIds = null,
            partSongIds = null,
            lyricsSongIds = lyricsIds?.toList(),
            // 歌詞の語 (文の「歌詞 〇〇」) は Worker で引く。取れなければ null (= 絞らない)。
            lyricsHitIds = lyricsHitIds(module, query.lyrics),
            // 並びに要る参加マークはリポジトリが足す。
            attendedShowIds = emptyList(),
            attendedEventIds = emptyList(),
            tagVotes = topicTagVotes
        )
        val page = module.songRepository.searchSongs(query, context)

        // 「KAMISABI収録のみ」のときだけコンプ率 (分母の規則はコア)。
        val kamisabiCompletion = if (query.hidden.kamisabiOnly) {
            module.songRepository.fetchKamisabiCompletion(query.brands.singleOrNull(), marks.ownedSongIds().toList())
        } else {
            null
        }

        // 0 曲で、検索欄以外の絞り込みが付いているときだけ「文だけなら何曲」を数える (コア)。
        val textOnlyCount = if (page.rows.isEmpty() && state.searchText.isNotBlank() && view.chips.any { !it.fromText }) {
            runCatching {
                module.songRepository.songSearchCountTextOnly(state.searchText, state.dismissed, context, JstDay.today())
            }.getOrNull()
        } else {
            null
        }

        _uiState.value = _uiState.value.copy(
            isLoading = false,
            rows = page.rows,
            textOnlyCount = textOnlyCount,
            sortKey = page.sortKey,
            sortLabel = page.sortLabel,
            ascending = page.ascending,
            myPickSongIds = myPickIds,
            kamisabiCompletion = kamisabiCompletion,
            collectedCounts = collectedCounts,
            masteryLevels = masteryLevels,
            masteryScale = AppPreferences.masteryScale,
            tagVoteCounts = tagVoteCounts,
            tagFilterError = tagFilterError || topicTagError,
            lyricsFilterError = lyricsFilterError
        )
    }

    /**
     * 規則で拾い残しがあり、打つ手が止まったら端末の AI に文を渡す (対応機種だけ)。
     * 答えが返ったときに文が変わっていなければ、その形で組み直す。
     */
    private fun scheduleAi(state: SongListUiState, view: SongSearchView) {
        if (!view.needsAi || state.aiShape != null || state.searchText.isBlank()) return
        val text = state.searchText
        aiJob = viewModelScope.launch {
            delay(AI_IDLE_MS)
            val ctx = appContext ?: return@launch
            // AI には、拾えなかった語の名前の候補を添えた文 (コアが組む) を渡す。
            val prompt = AppModule.from(ctx).songRepository.songSearchAiPrompt(text, state.dismissed, JstDay.today())
            val shape = SongSearchOnDeviceAi.shape(prompt) ?: return@launch
            val now = _uiState.value
            if (now.searchText != text || now.aiShape != null) return@launch
            _uiState.value = now.copy(aiShape = shape)
            load()
        }
    }

    /** アルバム / シリーズ表示のカード。名前の絞り込みは打った文をそのまま渡す (集計側が持つ)。 */
    private suspend fun loadCollections(module: AppModule, state: SongListUiState) {
        val query = state.searchText.takeIf { it.isNotBlank() }
        val brandIds = state.query.brands.toSet()
        val albums = if (state.listMode == SongListMode.ALBUMS) {
            module.songRepository.fetchAlbumSummaries(brandIds, query)
        } else {
            emptyList()
        }
        val series = if (state.listMode == SongListMode.SERIES) {
            module.songRepository.fetchSeriesSummaries(brandIds, query)
        } else {
            emptyList()
        }
        _uiState.value = _uiState.value.copy(isLoading = false, albums = albums, series = series)
    }

    private companion object {
        /** 歌詞の公開曲 id を持っておく時間 (サーバのエッジキャッシュと同じ 30 分)。 */
        const val LYRICS_IDS_TTL_MS = 30 * 60 * 1000L
        /** 検索欄の打ち終わりを待つ時間 (iOS の一覧の読み直しと同じ 200ms)。 */
        const val SEARCH_DEBOUNCE_MS = 200L
        /** 一覧を引いたあと、打つ手が止まったとみなして端末の AI に渡すまでの待ち (合わせて 800ms)。 */
        const val AI_IDLE_MS = 600L
        /** タグの詳細を持っておく時間。 */
        const val TAG_DETAIL_TTL_MS = 60 * 1000L
    }
}
