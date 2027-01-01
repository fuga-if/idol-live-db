package com.fugaif.imaslivedb.ui.polls

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.fugaif.imaslivedb.data.community.CommunityApi
import com.fugaif.imaslivedb.data.community.pollTargetOrSong
import uniffi.imas_core.PollCardTarget
import uniffi.imas_core.PollCategoryOption
import uniffi.imas_core.PollFeed
import uniffi.imas_core.PollFeedOption
import uniffi.imas_core.PollSubjectKind
import uniffi.imas_core.pollCategory
import uniffi.imas_core.pollCategoryOptions
import uniffi.imas_core.pollCompetitionRanks
import uniffi.imas_core.pollEndsToday
import uniffi.imas_core.pollFeedDefault
import uniffi.imas_core.pollFeedOptions
import uniffi.imas_core.pollTargetMeta
import uniffi.imas_core.pollTargetsInOrder
import uniffi.imas_core.pollSubjectQueryKey
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.DisplayText
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.text
import kotlinx.coroutines.async
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import uniffi.imas_core.pollListShows

/**
 * 一覧の 1 行。お題の要約と、いま 1 位の候補の名前 (まだ票が無ければ null)。
 * 候補ごとの票と投票は詳細画面で扱う (iOS の一覧と同じ)。
 */
data class PollCard(
    val poll: CommunityApi.PollSummary,
    val topEntityName: String?
)

/**
 * カテゴリの組 (アイドル系・曲系)。見出しはその組の種類の名前を「・」でつないだもの (iOS `PollCategoryGroup`)。
 * 組の中身と並びはコア (`pollCategoryOptions`)。同じ組かどうかは中身で決め、画面で種類を振り分けない。
 */
data class PollCategoryGroup(val targets: List<PollCardTarget>, val options: List<PollCategoryOption>) {
    val title: String get() = targets.joinToString("・") { pollTargetMeta(it).label }

    companion object {
        fun groups(targets: List<PollCardTarget>): List<PollCategoryGroup> {
            val result = mutableListOf<PollCategoryGroup>()
            for (target in targets) {
                val options = pollCategoryOptions(target)
                val i = result.indexOfFirst { it.options == options }
                if (i >= 0) result[i] = PollCategoryGroup(result[i].targets + target, options)
                else result.add(PollCategoryGroup(listOf(target), options))
            }
            return result
        }
    }
}

/** 終了タブの 1 か月分 (iOS PollMonthSection の移植)。 */
data class PollMonthSection(
    val month: CommunityApi.PollMonth,
    val cards: List<PollCard>,
    /** その月にまだ読んでいない続きがあるか (直前のページが満杯だった)。 */
    val hasMore: Boolean = false
)

/** 終了したお題を、結果を公式の X に投稿したかで絞る (運営だけ。iOS `PollXPostFilter`)。 */
enum class PollXPostFilter {
    ALL, NOT_POSTED, POSTED;

    val label: DisplayText
        get() = when (this) {
            ALL -> L10n.Polls.listFilterAll
            NOT_POSTED -> L10n.Polls.listXPostNone
            POSTED -> L10n.Polls.listXPostDone
        }

    fun includes(poll: CommunityApi.PollSummary): Boolean = when (this) {
        ALL -> true
        NOT_POSTED -> poll.xPostedAtMs == null
        POSTED -> poll.xPostedAtMs != null
    }
}

data class PollsUiState(
    /** 開催中タブの一覧。 */
    val cards: List<PollCard> = emptyList(),
    /** 開催中タブ: まだ読んでいない次のページがあるか (直前のページが満杯だった)。 */
    val hasMoreActive: Boolean = false,
    /** 終了タブ: 締切の月 (日本時間) ごとのセクション (新しい月から)。 */
    val pastSections: List<PollMonthSection> = emptyList(),
    /** 終了タブにまだ読んでいない続き (最後の月の残りか、古い月) があるか。 */
    val hasMorePast: Boolean = false,
    /** 読み直しと重なって続きを捨てた回数 (続きをもう一度読むための値)。 */
    val pastAttempt: Int = 0,
    val isLoading: Boolean = true,
    /** 開催中タブの次のページ / 終了タブの「1 か月古い月」を読んでいる最中か。 */
    val isLoadingMore: Boolean = false,
    /** 表示中のセグメント。true=開催中 / false=終了。 */
    val showActive: Boolean = true,
    /** 直近の取得に失敗した時の文言。既に一覧が出ている時は消さず、空の時だけ画面に出す。 */
    val loadError: String? = null,
    /** 担当のお題 (担当アイドル・担当のユニットが主役の開催中のお題)。 */
    val pickCards: List<PollCard> = emptyList(),
    /** 種類の絞り込み (端末で絞る)。null = すべて。 */
    val kindFilter: PollCardTarget? = null,
    /** 結果を X に投稿したかの絞り込み (運営だけ。終了タブだけに効き、端末で絞る)。 */
    val xPostFilter: PollXPostFilter = PollXPostFilter.ALL,
    /** カテゴリの絞り込み (`wire`)。null = すべて。読み込みごとサーバで絞る (`category=`)。 */
    val categoryFilter: String? = null,
    /** 開催中の 4 つの切り替え (並べる順・名前・API の並びはコア)。 */
    val feedOptions: List<PollFeedOption> = pollFeedOptions(),
    /** 開催中で選んでいる切り替え。 */
    val feed: PollFeed = pollFeedDefault(),
    /**
     * いま一覧に出ている並び。切り替えた直後は次の一覧が届くまで前の並びのまま
     * (前の一覧に、次の並びの順位や「明日以降」を付けないため)。
     */
    val shownFeed: PollFeed = pollFeedDefault(),
    /** 作った直後に先頭へ差し込んだお題 (並びの位置ではないので順位を付けない)。次の読み直しで消す。 */
    val insertedIds: Set<String> = emptySet(),
    /** 終了タブの並び (軸と向き)。 */
    val sort: CommunityApi.PollListSort = CommunityApi.PollListSort.pastDefault,
    /**
     * 表示中のセグメントのお題の総数。開催中は `GET /polls/counts`、終了は月ごとの件数の合計。
     * 取れていなければ null (読んだ件数を総数のように見せない)。
     */
    val totalCount: Int? = null
) {
    /**
     * 種類・カテゴリの絞り込みを掛けた並び (カテゴリはサーバで絞った後だが、担当のお題はここで絞る)。
     * 自分が通報したお題も外す (コアの `pollListShows`。ページ送りの数は変えないので cards からは外さない)。
     */
    fun filtered(cards: List<PollCard>): List<PollCard> = cards.filter {
        pollListShows(it.poll.reportedByMe) &&
            (kindFilter == null || it.poll.target == kindFilter) && (categoryFilter == null || it.poll.category == categoryFilter)
    }

    /** 終了タブの 1 か月分のうち、絞り込みに合うもの。 */
    fun visibleCards(section: PollMonthSection): List<PollCard> = filtered(section.cards).filter { xPostFilter.includes(it.poll) }

    /** 終了タブに出す月。カテゴリか X 投稿の絞り込みで空になった月は見出しごと出さない。 */
    val visiblePastSections: List<PollMonthSection>
        get() = pastSections.filter {
            (categoryFilter == null || it.cards.isNotEmpty()) &&
                (xPostFilter == PollXPostFilter.ALL || visibleCards(it).isNotEmpty())
        }

    /** 終了タブで読んだ月の数と件数。絞り込みで 1 件も増えなかったときも続きを読むための値。[pastAttempt] も含む。 */
    val pastProgress: Triple<Int, Int, Int>
        get() = Triple(pastSections.size, pastSections.lastOrNull()?.cards?.size ?: 0, pastAttempt)

    /** 終了タブの頭に出す件数と、まだ続きがあって「件以上」になるか。 */
    val pastTotal: Pair<Int, Boolean>
        get() = when {
            xPostFilter != PollXPostFilter.ALL -> pastSections.sumOf { visibleCards(it).size } to hasMorePast
            totalCount != null -> totalCount to false
            else -> pastSections.sumOf { it.cards.size } to hasMorePast
        }

    /** ランキングの行の頭に出す順位 (お題の id → 順位)。票の合計が同じお題は同じ順位 (お題の中の順位と同じ数え方)。ほかの並びでは空。 */
    fun ranks(cards: List<PollCard>): Map<String, Int> {
        if (feedOptions.none { it.feed == shownFeed && it.showsRank }) return emptyMap()
        val ranked = cards.filter { it.poll.id !in insertedIds }
        val ranks = pollCompetitionRanks(ranked.map { it.poll.totalVotes.coerceAtLeast(0).toUInt() })
        return ranked.zip(ranks).associate { (card, rank) -> card.poll.id to rank.toInt() }
    }

    /** 「本日締切」の一覧を、今日 (次の朝 4 時まで) のぶんと明日以降に分ける。 */
    fun splitByToday(cards: List<PollCard>, nowMs: Long): Pair<List<PollCard>, List<PollCard>> =
        cards.partition { pollEndsToday(it.poll.endsAtMs, nowMs) }

    /**
     * 開催中の一覧の頭に出す件数と、まだ続きがあって「件以上」になるか。
     * 「本日締切」は今日のぶんの数。種類で絞っているときは、読んだ中の件数 (種類は端末で絞るため)。
     */
    fun activeCount(nowMs: Long): Pair<Int, Boolean> {
        val visible = filtered(cards)
        if (shownFeed == PollFeed.ENDING_TODAY) {
            // 締切の近い順なので、明日以降のお題まで読んでいれば今日のぶんは読み切っている。
            val readAllToday = !hasMoreActive || cards.any { !pollEndsToday(it.poll.endsAtMs, nowMs) }
            return splitByToday(visible, nowMs).first.size to !readAllToday
        }
        if (kindFilter == null && totalCount != null) return totalCount to false
        return visible.size to hasMoreActive
    }

    /** 絞り込みのメニューに並べるカテゴリの組。種類を選んでいればその種類の組だけ、選んでいなければ両方。 */
    val categoryGroups: List<PollCategoryGroup>
        get() = PollCategoryGroup.groups(kindFilter?.let { listOf(it) } ?: pollTargetsInOrder())

    /** 終了タブの絞り込みのメニューの今の値 (「まだ投稿していない · 曲」)。 */
    val pastFilterLabel: String
        get() = when {
            xPostFilter == PollXPostFilter.ALL -> filterLabel
            kindFilter == null && categoryFilter == null -> xPostFilter.label.text()
            else -> "${xPostFilter.label.text()} · $filterLabel"
        }

    /** 絞り込みのメニューの今の値 (「曲 · 季節・時間」)。 */
    val filterLabel: String
        get() {
            val kind = kindFilter?.let { pollTargetMeta(it).label }
            val category = categoryFilter?.let { wire ->
                categoryGroups.asSequence().flatMap { it.options }.firstOrNull { it.wire == wire }?.label
            }
            return when {
                kind != null && category != null -> "$kind · $category"
                kind != null -> kind
                category != null -> category
                else -> L10n.Polls.listFilterAll.text()
            }
        }

    /**
     * 終了タブの月の見出しの件数と、その月にまだ続きがあって「件以上」になるか。
     * カテゴリ・X 投稿で絞っていれば読んだ中の件数 (月の件数は絞る前の数)。
     */
    fun pastCount(section: PollMonthSection): Pair<Int, Boolean> = when {
        xPostFilter != PollXPostFilter.ALL -> visibleCards(section).size to section.hasMore
        categoryFilter != null -> section.cards.size to section.hasMore
        else -> section.month.count to false
    }
}

/**
 * 投票のお題の一覧。`GET /polls` を 1 回呼ぶだけで、要約 (票の合計・状態・候補の範囲・1 位) を出す。
 *
 * 以前はお題ごとに `GET /polls/:id` を順に取り、一覧に候補と投票のボタンまで並べていた。
 * 画面が前面に来るたびに Worker (D1) を 1+N 回読んでいたので、iOS と同じく要約だけにした。
 *
 * 開催中タブは `status=active` を 20 件ずつ読み、末尾まで見たら offset を進めて次のページを読む。
 * 終了タブは `status=past` の件数既定 20 で古いお題が切れるため、月 (日本時間) ごとに読む。
 * 最初は新しい月だけ取り、末尾まで見たら 1 か月ずつさかのぼる (iOS PollListViewModel と同じ契約)。
 *
 * 開催中の並びは 4 つの切り替え (ランキング / 急上昇 / 新着 / 本日締切、[PollFeed])、終了は締切日・作成日・票数 ×
 * 昇順 / 降順。どちらもサーバが並べる (開催中は 20 件ずつしか読まないので、手元で並べ直すと続きのページと食い違う)。
 * 終了タブでは月の区切りは新しい月からのままで、月の中が選んだ並びになる。
 */
class PollsViewModel internal constructor(
    app: Application,
    private val api: CommunityApi,
    /** 担当のお題を引く keys (`idol:ID` / `unit:ID`、20 個まで)。 */
    private val pickSubjectKeys: suspend () -> List<String> = { emptyList() },
    /** (種別, ID) → 表示名。端末の DB で引く (通信しない)。 */
    private val entityName: suspend (String, String) -> String
) : AndroidViewModel(app) {

    constructor(app: Application) : this(app, AppModule.from(app).communityApi, pickKeysResolver(app), localNameResolver(app))

    private val _uiState = MutableStateFlow(PollsUiState())
    val uiState: StateFlow<PollsUiState> = _uiState.asStateFlow()

    // セグメントごとのキャッシュ。開催中/終了を往復するだけで取り直さない。
    private var activeCards: List<PollCard>? = null
    /** 開催中の次のページがあるか (直前に読んだページが満杯だった)。 */
    private var activeHasMore: Boolean = false
    /** 終了したお題がある月 (新しい月から)。`pastSections` の先頭から順に埋まる。 */
    private var pastMonths: List<CommunityApi.PollMonth>? = null
    private var pastSections: List<PollMonthSection>? = null
    private val feedOptions = pollFeedOptions()
    /** 開催中で選んでいる切り替えと、いま一覧に出ている並び。 */
    private var feed: PollFeed = pollFeedDefault()
    private var shownFeed: PollFeed = pollFeedDefault()
    /** 開催中の並びごとに最後に読んだ先頭のページ。切り替えたときに先に出しておき、読み直して差し替える。 */
    private val firstPages = HashMap<PollFeed, List<PollCard>>()
    private var insertedIds: Set<String> = emptySet()
    /** 開催中の並び (選んでいる切り替えのもの)。 */
    private val activeSort: CommunityApi.PollListSort
        get() = feedOptions.firstOrNull { it.feed == feed }?.let { CommunityApi.PollListSort.of(it) }
            ?: CommunityApi.PollListSort.endingSoonest
    /** 終了タブの並び。 */
    private var pastSort = CommunityApi.PollListSort.pastDefault
    /** 開催中のお題の総数 (開催中を読むたびに取り直す)。 */
    private var activeTotal: Int? = null

    // 初回ロードは画面側の ON_RESUME (refresh) が担う。ここでも読むと、画面に出た瞬間に
    // 同じ一覧を 2 回取りに行くことになる。

    /** セグメント切替。読み込み済みならキャッシュを即出し、未読込のときだけ取りに行く。 */
    fun setShowActive(active: Boolean) {
        if (_uiState.value.showActive == active) return
        if (active) {
            val cached = activeCards
            _uiState.value = PollsUiState(
                pickCards = _uiState.value.pickCards,
                kindFilter = _uiState.value.kindFilter,
                xPostFilter = _uiState.value.xPostFilter,
                categoryFilter = categoryFilter,
                cards = cached.orEmpty(),
                hasMoreActive = cached != null && activeHasMore,
                isLoading = cached == null,
                showActive = true,
                feed = feed,
                shownFeed = shownFeed,
                insertedIds = insertedIds,
                sort = pastSort,
                totalCount = activeTotalShown()
            )
            if (cached == null) loadActive()
        } else {
            val cachedSections = pastSections
            _uiState.value = PollsUiState(
                pickCards = _uiState.value.pickCards,
                kindFilter = _uiState.value.kindFilter,
                xPostFilter = _uiState.value.xPostFilter,
                categoryFilter = categoryFilter,
                pastSections = cachedSections.orEmpty(),
                hasMorePast = hasMorePast(pastMonths, cachedSections),
                isLoading = cachedSections == null,
                showActive = false,
                feed = feed,
                shownFeed = shownFeed,
                sort = pastSort,
                totalCount = pastTotalShown()
            )
            if (cachedSections == null) loadPast()
        }
    }

    /**
     * 表示中セグメントを取り直す。詳細画面での削除・投票が一覧に反映されるよう、
     * 画面が前面に戻るたびに呼ばれる (iOS PollListView の .onAppear 再ロードと同じ意図)。
     */
    fun refresh() {
        if (_uiState.value.showActive) {
            loadPickSubjects()
            // 詳細から戻ったときの読み直しで、読み進めたページを畳まない (loadActive が既存の件数を保つ)。
            loadActive()
        } else {
            // 詳細から戻ったときの読み直しで、さかのぼった月を畳まない (loadPast が既存の件数を保つ)。
            loadPast()
        }
    }

    /** 結果を X に投稿したかの絞り込みを替える (端末で絞るだけ)。 */
    fun setXPostFilter(filter: PollXPostFilter) {
        _uiState.value = _uiState.value.copy(xPostFilter = filter)
    }

    /** カテゴリの絞り込み (`wire`)。null = すべて。 */
    private var categoryFilter: String? = null

    /**
     * 種類の絞り込みを替える (端末で絞るだけ)。選んでいたカテゴリがその種類の組に無ければ外して読み直す。
     */
    fun setKindFilter(kind: PollCardTarget?) {
        _uiState.value = _uiState.value.copy(kindFilter = kind)
        val category = categoryFilter
        if (kind != null && category != null && pollCategory(kind, category) == null) setCategoryFilter(null)
    }

    /**
     * カテゴリの絞り込みを替えて、開催中と (読んでいれば) 終了を先頭から読み直す。開催中は 20 件ずつしか
     * 読まないので、端末で絞ると 21 件目以降のそのカテゴリのお題が出てこない (iOS と同じくサーバで絞る)。
     */
    fun setCategoryFilter(wire: String?) {
        if (wire == categoryFilter) return
        categoryFilter = wire
        firstPages.clear()
        _uiState.value = _uiState.value.copy(categoryFilter = wire)
        // 読んだ一覧は前のカテゴリのもの。表示中でない側は捨てて、次に開いたときに読み直す。
        if (_uiState.value.showActive) {
            pastMonths = null
            pastSections = null
            loadActive(resetPaging = true)
        } else {
            activeCards = null
            loadPast(resetPaging = true)
        }
    }

    /** カテゴリで絞っているときは件数の口が絞りを知らないので、読み切ったときだけ読んだ件数を出す。 */
    private fun activeTotalShown(): Int? =
        if (categoryFilter == null) activeTotal else activeCards?.takeIf { !activeHasMore }?.size

    private fun pastTotalShown(): Int? =
        if (categoryFilter == null) pastTotal(pastMonths)
        else pastSections?.takeIf { !hasMorePast(pastMonths, it) }?.sumOf { it.cards.size }

    /** 担当のお題を読む。読めなかったときは今の表示を残す。 */
    private fun loadPickSubjects() {
        viewModelScope.launch {
            val keys = runCatching { pickSubjectKeys() }.getOrDefault(emptyList()).take(20)
            if (keys.isEmpty()) {
                _uiState.value = _uiState.value.copy(pickCards = emptyList())
                return@launch
            }
            val polls = runCatching { api.pollsBySubjects(keys, includeEnded = false) }.getOrNull() ?: return@launch
            _uiState.value = _uiState.value.copy(pickCards = polls.map { buildCard(it) })
        }
    }

    /**
     * 開催中の切り替えを変えて、先頭から読み直す。前に読んだ並びなら先にその一覧を出す。初めての並びは、
     * 届くまで今の一覧を出しておく (空にすると読み込み中の表示に切り替わって画面が跳ねる)。
     */
    fun setFeed(next: PollFeed) {
        if (next == feed) return
        feed = next
        val page = firstPages[next]
        if (page != null) {
            activeCards = page
            activeHasMore = page.size >= ACTIVE_PAGE_SIZE
            shownFeed = next
        }
        _uiState.value = _uiState.value.copy(
            feed = next, shownFeed = shownFeed, cards = activeCards.orEmpty(), hasMoreActive = activeHasMore
        )
        loadActive(resetPaging = true)
    }

    /**
     * 終了タブの並びの軸を変える。向きは新しい順・多い順に戻す。前の軸で選んだ向きを持ち越すと、
     * 「票数順」が少ない順から始まるような、選んだ直後に意図と逆の並びになる (曲一覧と同じ)。
     */
    fun setPastSortKey(key: CommunityApi.PollSortKey) = applyPastSort(CommunityApi.PollListSort(key, ascending = false))

    /** 終了タブの並びの向き (昇順 / 降順) を変える。 */
    fun setPastSortAscending(ascending: Boolean) = applyPastSort(pastSort.copy(ascending = ascending))

    /**
     * さかのぼった月は古い並びのものなので捨て、新しい月から読み直す。
     * 読み直すまでは今の一覧を出しておく (空にすると読み込み中の表示に切り替わって画面が跳ねる)。
     */
    private fun applyPastSort(sort: CommunityApi.PollListSort) {
        if (sort == pastSort) return
        pastSort = sort
        _uiState.value = _uiState.value.copy(sort = sort)
        loadPast(resetPaging = true)
    }

    private fun loadActive(resetPaging: Boolean = false) {
        viewModelScope.launch {
            val requested = feed
            val sort = activeSort
            val category = categoryFilter
            // 既に読んだ件数 (最低 1 ページ、上限はサーバの 100) ぶんを先頭から読み直す。並びを変えたときは 1 ページだけ。
            val limit = if (resetPaging) ACTIVE_PAGE_SIZE
            else (activeCards?.size ?: 0).coerceIn(ACTIVE_PAGE_SIZE, ACTIVE_MAX_LIMIT)
            // 総数は一覧と並べて取る。取れなくても一覧は出す (並び替えの行に件数が出ないだけ)。
            val counts = async { runCatching { api.pollCounts() }.getOrNull() }
            val polls = runCatching { api.activePolls(offset = 0, limit = limit, sort = sort, category = category) }.getOrNull()
            counts.await()?.let { activeTotal = it.active }
            // 待っている間に並び・カテゴリを変えられていたら、古い結果は捨てる。
            if (requested != feed || category != categoryFilter) return@launch
            // 読み込み中に利用者がセグメントを切り替えていたら、こちらの結果は捨てる
            // (遅れて届いた前のセグメントの一覧で上書きしないため)。
            val stillCurrent = { _uiState.value.showActive }
            if (polls == null) {
                // 取得失敗。表示中の一覧はそのまま残す (一度の通信エラーで全消えにしない)。
                // 切り替えも、出ている一覧の並びに戻す (名前と中身を食い違わせない)。
                feed = shownFeed
                if (stillCurrent()) _uiState.value = _uiState.value.copy(isLoading = false, loadError = L10n.Polls.errorNetwork.text(), feed = feed)
                return@launch
            }
            val cards = polls.map { buildCard(it) }
            activeCards = cards
            activeHasMore = polls.size >= limit
            shownFeed = requested
            insertedIds = emptySet()
            firstPages[requested] = cards.take(ACTIVE_PAGE_SIZE)
            if (stillCurrent()) {
                _uiState.value = _uiState.value.copy(
                    cards = cards,
                    hasMoreActive = activeHasMore,
                    shownFeed = shownFeed,
                    insertedIds = insertedIds,
                    isLoading = false,
                    loadError = null,
                    totalCount = activeTotalShown()
                )
            }
        }
    }

    /** 開催中タブの次のページ (20 件) を読む。末尾の行が見えたときに呼ぶ。 */
    fun loadMoreActive() {
        val cards = activeCards ?: return
        if (!activeHasMore) return
        if (_uiState.value.isLoadingMore || _uiState.value.isLoading) return
        _uiState.value = _uiState.value.copy(isLoadingMore = true)
        val requested = feed
        val sort = activeSort
        val category = categoryFilter
        viewModelScope.launch {
            val polls = runCatching {
                api.activePolls(offset = cards.size, limit = ACTIVE_PAGE_SIZE, sort = sort, category = category)
            }.getOrNull()
            // 待っている間に読み直し・作成・並び替えで中身が入れ替わっていたら付け足さない。
            if (activeCards !== cards || requested != feed || category != categoryFilter) {
                _uiState.value = _uiState.value.copy(isLoadingMore = false)
                return@launch
            }
            val stillCurrent = { _uiState.value.showActive }
            if (polls == null) {
                if (stillCurrent()) _uiState.value = _uiState.value.copy(isLoadingMore = false, loadError = L10n.Polls.errorNetwork.text())
                return@launch
            }
            // 読んでいる間に締切や新規作成で並びがずれると同じお題が重なるので、ID で重複を除く。
            val known = cards.mapTo(HashSet()) { it.poll.id }
            val newCards = cards + polls.filter { it.id !in known }.map { buildCard(it) }
            activeCards = newCards
            activeHasMore = polls.size >= ACTIVE_PAGE_SIZE
            if (stillCurrent()) {
                _uiState.value = _uiState.value.copy(
                    cards = newCards,
                    hasMoreActive = activeHasMore,
                    isLoadingMore = false,
                    loadError = null,
                    totalCount = activeTotalShown()
                )
            }
        }
    }

    private fun loadPast(resetPaging: Boolean = false) {
        viewModelScope.launch {
            val sort = pastSort
            val category = categoryFilter
            val stillCurrent = { !_uiState.value.showActive }
            val months = runCatching { api.pollMonths() }.getOrNull()
            if (months == null) {
                if (stillCurrent()) _uiState.value = _uiState.value.copy(isLoading = false, loadError = L10n.Polls.errorNetwork.text())
                return@launch
            }
            // 既に読んだ月数 (最低 1) ぶんを読み直す (詳細から戻ったときにさかのぼった月を畳まないため)。
            // 並びを変えたときは新しい月だけ。
            val keepCount = (if (resetPaging) 1 else maxOf(1, pastSections?.size ?: 0)).coerceAtMost(months.size)
            val sections = mutableListOf<PollMonthSection>()
            // 続きを足せるのは最後の月だけなので、それより新しい月は読み切る。
            // 最後の月は、前に読んだ件数までは読み直し、続きを畳まない。
            val kept = months.take(keepCount)
            kept.forEach { month ->
                val target = when {
                    month != kept.last() -> Int.MAX_VALUE
                    resetPaging -> 0
                    else -> pastSections?.firstOrNull { it.month.month == month.month }?.cards?.size ?: 0
                }
                var offset = 0
                val cards = mutableListOf<PollCard>()
                var hasMore: Boolean
                do {
                    val polls = runCatching {
                        api.pastPolls(month.month, offset = offset, limit = PAST_PAGE_SIZE, sort = sort, category = category)
                    }.getOrNull()
                    if (polls == null) {
                        if (stillCurrent()) _uiState.value = _uiState.value.copy(isLoading = false, loadError = L10n.Polls.errorNetwork.text())
                        return@launch
                    }
                    offset += polls.size
                    cards.addAll(newCards(polls, cards))
                    hasMore = polls.size >= PAST_PAGE_SIZE
                } while (hasMore && offset < target)
                sections.add(PollMonthSection(month, cards, hasMore))
            }
            if (sort != pastSort || category != categoryFilter) return@launch
            pastMonths = months
            pastSections = sections
            if (stillCurrent()) {
                _uiState.value = _uiState.value.copy(
                    pastSections = sections,
                    hasMorePast = hasMorePast(months, sections),
                    isLoading = false,
                    loadError = null,
                    totalCount = pastTotalShown()
                )
            }
        }
    }

    /** 終了タブの続きが読めなかったあと、もう一度読む。 */
    fun retryPast() {
        _uiState.value = _uiState.value.copy(loadError = null)
    }

    /**
     * 終了タブの続きを読む。最後の月に残りがあればその次のページ (1 か月に 100 件を超えることがある)、
     * 読み切っていれば 1 か月古い月。末尾の行が見えたときに呼ぶ。
     */
    fun loadMorePast() {
        val months = pastMonths ?: return
        val sections = pastSections ?: return
        if (!hasMorePast(months, sections)) return
        if (_uiState.value.isLoadingMore || _uiState.value.isLoading) return
        val rest = sections.lastOrNull()?.takeIf { it.hasMore }
        val month = rest?.month ?: months[sections.size]
        val read = rest?.cards.orEmpty()
        val sort = pastSort
        val category = categoryFilter
        _uiState.value = _uiState.value.copy(isLoadingMore = true)
        viewModelScope.launch {
            val polls = runCatching {
                api.pastPolls(month.month, offset = read.size, limit = PAST_PAGE_SIZE, sort = sort, category = category)
            }.getOrNull()
            // 待っている間に読み直し・並び替えで中身が入れ替わっていたら付け足さない。
            if (pastMonths !== months || pastSections !== sections || sort != pastSort || category != categoryFilter) {
                _uiState.value = _uiState.value.copy(isLoadingMore = false, pastAttempt = _uiState.value.pastAttempt + 1)
                return@launch
            }
            val stillCurrent = { !_uiState.value.showActive }
            if (polls == null) {
                if (stillCurrent()) _uiState.value = _uiState.value.copy(isLoadingMore = false, loadError = L10n.Polls.errorNetwork.text())
                return@launch
            }
            val section = PollMonthSection(month, read + newCards(polls, read), hasMore = polls.size >= PAST_PAGE_SIZE)
            val newSections = (if (rest == null) sections else sections.dropLast(1)) + section
            pastSections = newSections
            if (stillCurrent()) {
                _uiState.value = _uiState.value.copy(
                    pastSections = newSections,
                    hasMorePast = hasMorePast(months, newSections),
                    isLoadingMore = false,
                    loadError = null,
                    totalCount = pastTotalShown()
                )
            }
        }
    }

    /**
     * 作成直後のお題を一覧の先頭へ差し込む (開催中セグメントのみ)。iOS insertCreated の移植。
     * どの切り替えでも先頭に出す (作った直後に自分のお題が見えることを優先する。次の読み直しで並びの位置に戻る)。
     */
    fun insertCreated(poll: CommunityApi.PollSummary) {
        if (!poll.isActive) return
        if (categoryFilter != null && poll.category != categoryFilter) return
        viewModelScope.launch {
            val card = buildCard(poll)
            activeCards = listOf(card) + activeCards.orEmpty()
            activeTotal = activeTotal?.plus(1)
            insertedIds = insertedIds + poll.id
            firstPages.clear()
            if (_uiState.value.showActive) {
                _uiState.value = _uiState.value.copy(
                    cards = activeCards.orEmpty(), insertedIds = insertedIds, isLoading = false, totalCount = activeTotalShown()
                )
            }
        }
    }

    /** 読んだページのうち、まだ持っていないお題の行 (読んでいる間に並びがずれると同じお題が重なる)。 */
    private suspend fun newCards(polls: List<CommunityApi.PollSummary>, read: List<PollCard>): List<PollCard> {
        val known = read.mapTo(HashSet()) { it.poll.id }
        return polls.filter { it.id !in known }.map { buildCard(it) }
    }

    private suspend fun buildCard(poll: CommunityApi.PollSummary) =
        PollCard(poll, poll.topEntityId?.let { entityName(poll.targetType, it) })

    private companion object {
        /** 開催中タブの 1 ページの件数 (サーバの既定と同じ)。 */
        const val ACTIVE_PAGE_SIZE = 20
        /** 読み直しで一度に取れる上限 (サーバの limit の上限)。 */
        const val ACTIVE_MAX_LIMIT = 100
        /** 終了タブの 1 ページの件数 (サーバの limit の上限)。 */
        const val PAST_PAGE_SIZE = 100

        fun hasMorePast(months: List<CommunityApi.PollMonth>?, sections: List<PollMonthSection>?): Boolean =
            sections?.lastOrNull()?.hasMore == true || (months != null && (sections?.size ?: 0) < months.size)

        /** 終了したお題の総数 (月ごとの件数の合計)。月がまだ取れていなければ null。 */
        fun pastTotal(months: List<CommunityApi.PollMonth>?): Int? = months?.sumOf { it.count }

        fun localNameResolver(app: Application): suspend (String, String) -> String {
            val resolver = PollCandidateResolver(AppModule.from(app))
            return { targetType, id ->
                resolver.resolve(listOf(id), pollTargetOrSong(targetType))[id]?.title ?: id
            }
        }

        /** 担当のお題の keys: 担当アイドル (`idol:ID`) とそのユニット (`unit:ID`)。20 個まで。 */
        fun pickKeysResolver(app: Application): suspend () -> List<String> {
            val module = AppModule.from(app)
            return {
                val idolIds = module.userMarkRepository.pickedIdolIdList()
                val keys = idolIds.mapTo(ArrayList()) { pollSubjectQueryKey(PollSubjectKind.IDOL, it) }
                for (id in idolIds) {
                    if (keys.size >= 20) break
                    for (unit in module.unitRepository.fetchUnitsForIdol(id)) {
                        val key = pollSubjectQueryKey(PollSubjectKind.UNIT, unit.id)
                        if (key !in keys) keys.add(key)
                    }
                }
                keys.take(20)
            }
        }
    }
}
