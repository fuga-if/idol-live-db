package com.fugaif.imaslivedb.ui.polls

import android.app.Application
import android.os.Looper
import com.fugaif.imaslivedb.data.community.CommunityApi
import com.fugaif.imaslivedb.data.net.WorkerHttpClient
import com.fugaif.imaslivedb.data.net.WorkerResponse
import com.fugaif.imaslivedb.testing.FakeWorkerTransport
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import uniffi.imas_core.PollFeed

/**
 * 投票のお題の一覧は `GET /polls` を 1 回呼ぶだけで作る (お題ごとに詳細を取りに行かない)。
 */
@RunWith(RobolectricTestRunner::class)
class PollsViewModelTest {

    private val app: Application = RuntimeEnvironment.getApplication()

    @Test
    fun listIsBuiltFromOneRequest() {
        val transport = FakeWorkerTransport { request ->
            // 総数 (並び替えの行に出す) は一覧と別に 1 回だけ取る。
            if (request.url.contains("/polls/counts")) return@FakeWorkerTransport WorkerResponse(200, COUNTS)
            check(request.url.contains("/polls?status=active")) { "一覧以外を読んだ: ${request.url}" }
            WorkerResponse(200, POLLS)
        }
        val api = CommunityApi(WorkerHttpClient(app, { null }, transport))
        val viewModel = PollsViewModel(app, api) { type, id -> "$type:$id" }

        viewModel.refresh()
        val deadline = System.currentTimeMillis() + 10_000
        while (viewModel.uiState.value.isLoading && System.currentTimeMillis() < deadline) {
            shadowOf(Looper.getMainLooper()).idle()
            Thread.sleep(10)
        }

        assertEquals(1, transport.listRequests().size)
        assertEquals(1, transport.requests.count { it.url.contains("/polls/counts") })
        assertEquals(37, viewModel.uiState.value.totalCount)
        val cards = viewModel.uiState.value.cards
        assertEquals(listOf("p1", "p2"), cards.map { it.poll.id })
        assertEquals(listOf(12, 0), cards.map { it.poll.totalVotes })
        assertEquals(listOf("song:s1", null), cards.map { it.topEntityName })
        assertEquals(CommunityApi.PollCandidateScope.BRAND, cards[0].poll.candidateScope)
        assertEquals(listOf("765as", "cg"), cards[0].poll.scopeBrandIds)
    }

    /**
     * 終了タブは `status=past` の件数既定 20 で古いお題が切れるため、`/polls/months` で月を取り、
     * 最初は新しい月だけ読んで、末尾まで見たら 1 か月古い月を読む (iOS PollListViewModel と同じ契約)。
     */
    @Test
    fun pastLoadsNewestMonthThenGoesBackOneMonthAtATime() {
        val past = System.currentTimeMillis() / 1000 - 86_400 * 30
        val transport = FakeWorkerTransport { request ->
            when {
                request.url.contains("/polls/months") -> WorkerResponse(200, MONTHS)
                request.url.contains("month=2026-10") -> WorkerResponse(
                    200,
                    """[{"id":"oct","title":"10月のお題","target_type":"song","status":"removed","ends_at":$past,
                        "candidate_scope":"all","scope_brand_ids":[],"scope_entity_ids":[],
                        "total_votes":0,"entry_count":0,"my_vote_count":0,"top_entity_id":null}]""".trimIndent()
                )
                request.url.contains("month=2026-09") -> WorkerResponse(
                    200,
                    """[{"id":"sep1","title":"9月のお題1","target_type":"song","status":"removed","ends_at":$past,
                        "candidate_scope":"all","scope_brand_ids":[],"scope_entity_ids":[],
                        "total_votes":0,"entry_count":0,"my_vote_count":0,"top_entity_id":null},
                       {"id":"sep2","title":"9月のお題2","target_type":"song","status":"removed","ends_at":$past,
                        "candidate_scope":"all","scope_brand_ids":[],"scope_entity_ids":[],
                        "total_votes":0,"entry_count":0,"my_vote_count":0,"top_entity_id":null}]""".trimIndent()
                )
                else -> throw AssertionError("想定外のリクエスト: ${request.url}")
            }
        }
        val api = CommunityApi(WorkerHttpClient(app, { null }, transport))
        val viewModel = PollsViewModel(app, api) { type, id -> "$type:$id" }

        viewModel.setShowActive(false)
        idleUntil { !viewModel.uiState.value.isLoading }

        assertEquals(listOf("oct"), viewModel.uiState.value.pastSections.flatMap { it.cards }.map { it.poll.id })
        assertEquals(true, viewModel.uiState.value.hasMorePast)

        viewModel.loadMorePast()
        idleUntil { !viewModel.uiState.value.isLoadingMore }

        assertEquals(listOf("2026-10", "2026-09"), viewModel.uiState.value.pastSections.map { it.month.month })
        assertEquals(
            listOf("oct", "sep1", "sep2"),
            viewModel.uiState.value.pastSections.flatMap { it.cards }.map { it.poll.id }
        )
        assertEquals(false, viewModel.uiState.value.hasMorePast)

        // 読み直しても、さかのぼった月は畳まない (詳細から戻ったときに相当)。
        viewModel.refresh()
        idleUntil { !viewModel.uiState.value.isLoading }
        assertEquals(listOf("2026-10", "2026-09"), viewModel.uiState.value.pastSections.map { it.month.month })
    }

    /**
     * 開催中タブは 20 件ずつ。末尾まで見たら offset を進めて次のページを読み、
     * 読み直し (詳細から戻ったとき) は読んだ件数ぶんを 1 回で取り直して一覧を畳まない。
     */
    @Test
    fun activeLoadsTwentyAtATimeAndReloadKeepsLoadedCount() {
        val all = (1..25).map { "a$it" }
        val transport = FakeWorkerTransport { request ->
            if (request.url.contains("/polls/counts")) return@FakeWorkerTransport WorkerResponse(200, COUNTS)
            check(request.url.contains("/polls?status=active")) { "一覧以外を読んだ: ${request.url}" }
            val limit = Regex("limit=(\\d+)").find(request.url)!!.groupValues[1].toInt()
            val offset = Regex("offset=(\\d+)").find(request.url)!!.groupValues[1].toInt()
            WorkerResponse(200, activeJson(all.drop(offset).take(limit)))
        }
        val api = CommunityApi(WorkerHttpClient(app, { null }, transport))
        val viewModel = PollsViewModel(app, api) { type, id -> "$type:$id" }

        viewModel.refresh()
        idleUntil { !viewModel.uiState.value.isLoading }
        assertEquals(all.take(20), viewModel.uiState.value.cards.map { it.poll.id })
        assertEquals(true, viewModel.uiState.value.hasMoreActive)
        assertTrue(transport.listRequests().last().url.contains("limit=20&offset=0"))

        viewModel.loadMoreActive()
        idleUntil { !viewModel.uiState.value.isLoadingMore }
        assertEquals(all, viewModel.uiState.value.cards.map { it.poll.id })
        assertEquals(false, viewModel.uiState.value.hasMoreActive)
        assertTrue(transport.listRequests().last().url.contains("limit=20&offset=20"))

        viewModel.refresh()
        idleUntil { transport.listRequests().size >= 3 }
        shadowOf(Looper.getMainLooper()).idle()
        assertEquals(3, transport.listRequests().size)
        assertTrue(transport.listRequests()[2].url.contains("limit=25&offset=0"))
        assertEquals(all, viewModel.uiState.value.cards.map { it.poll.id })
    }

    /**
     * 開催中の切り替え: 急上昇で開く。替えると読み進めた続きを捨てて先頭の 20 件から読み直し、
     * 続きのページも同じ並びで読む。順位の数字はランキングだけに付く。
     */
    @Test
    fun changingFeedReloadsFromTheTopInThatOrder() {
        // 2 件ずつ同じ票数。
        val all = (1..45).map { "a$it" }
        val transport = FakeWorkerTransport { request ->
            if (request.url.contains("/polls/counts")) return@FakeWorkerTransport WorkerResponse(200, COUNTS)
            val limit = Regex("limit=(\\d+)").find(request.url)!!.groupValues[1].toInt()
            val offset = Regex("offset=(\\d+)").find(request.url)!!.groupValues[1].toInt()
            WorkerResponse(200, activeJson(all.drop(offset).take(limit)) { 100 - all.indexOf(it) / 2 })
        }
        val api = CommunityApi(WorkerHttpClient(app, { null }, transport))
        val viewModel = PollsViewModel(app, api) { type, id -> "$type:$id" }

        viewModel.refresh()
        idleUntil { !viewModel.uiState.value.isLoading }
        assertEquals(listOf("ランキング", "急上昇", "新着", "本日締切"), viewModel.uiState.value.feedOptions.map { it.label })
        assertEquals(PollFeed.HOT, viewModel.uiState.value.feed)
        assertTrue(transport.listRequests().last().url.endsWith("limit=20&offset=0&sort=hot&order=desc&kinds=v2"))
        assertTrue(viewModel.uiState.value.ranks(viewModel.uiState.value.cards).isEmpty())
        viewModel.loadMoreActive()
        idleUntil { !viewModel.uiState.value.isLoadingMore }
        assertEquals(40, viewModel.uiState.value.cards.size)

        viewModel.setFeed(PollFeed.RANKING)
        idleUntil { viewModel.uiState.value.shownFeed == PollFeed.RANKING }
        assertEquals(20, viewModel.uiState.value.cards.size)
        assertTrue(transport.listRequests().last().url.endsWith("limit=20&offset=0&sort=votes&order=desc&kinds=v2"))
        val ranks = viewModel.uiState.value.ranks(viewModel.uiState.value.cards)
        // 同票は同じ順位で、次は飛ぶ。
        assertEquals(1, ranks["a1"])
        assertEquals(1, ranks["a2"])
        assertEquals(3, ranks["a3"])
        assertEquals(19, ranks["a20"])

        viewModel.loadMoreActive()
        idleUntil { !viewModel.uiState.value.isLoadingMore }
        assertTrue(transport.listRequests().last().url.endsWith("limit=20&offset=20&sort=votes&order=desc&kinds=v2"))

        // 同じ並びを選び直しても読み直さない。
        val before = transport.listRequests().size
        viewModel.setFeed(PollFeed.RANKING)
        shadowOf(Looper.getMainLooper()).idle()
        assertEquals(before, transport.listRequests().size)
    }

    /** 読めなかった切り替えは、出ている一覧の並びに戻す (名前と中身を食い違わせない)。 */
    @Test
    fun failedFeedChangeGoesBackToTheShownFeed() {
        val transport = FakeWorkerTransport { request ->
            when {
                request.url.contains("/polls/counts") -> WorkerResponse(200, COUNTS)
                request.url.contains("sort=votes") -> WorkerResponse(500, "")
                else -> WorkerResponse(200, POLLS)
            }
        }
        val api = CommunityApi(WorkerHttpClient(app, { null }, transport))
        val viewModel = PollsViewModel(app, api) { type, id -> "$type:$id" }
        viewModel.refresh()
        idleUntil { !viewModel.uiState.value.isLoading }

        viewModel.setFeed(PollFeed.RANKING)
        idleUntil { viewModel.uiState.value.loadError != null }

        assertEquals(PollFeed.HOT, viewModel.uiState.value.feed)
        assertEquals(PollFeed.HOT, viewModel.uiState.value.shownFeed)
        assertEquals(listOf("p1", "p2"), viewModel.uiState.value.cards.map { it.poll.id })
    }

    /** 「本日締切」は朝 4 時 (日本時間) で今日と明日以降に分け、件数は今日のぶんだけを数える。 */
    @Test
    fun endingTodaySplitsAtFourInTheMorning() {
        val now = 1_798_167_600_000 // 2026-12-25 12:00 JST
        fun card(id: String, hours: Long) =
            PollCard(CommunityApi.PollSummary(id = id, title = id, targetType = "song", endsAtMs = now + hours * 3_600_000), null)
        // 16 時間後は翌朝 4:00 ちょうど (今日のぶん)、17 時間後は 5:00 (24 時間を切っていても明日)。
        val state = PollsUiState(
            cards = listOf(card("a", 1), card("b", 16), card("c", 17), card("d", 60)),
            shownFeed = PollFeed.ENDING_TODAY, totalCount = 205
        )
        val (today, later) = state.splitByToday(state.cards, now)
        assertEquals(listOf("a", "b"), today.map { it.poll.id })
        assertEquals(listOf("c", "d"), later.map { it.poll.id })
        assertEquals(2 to false, state.activeCount(now))
        assertEquals(205 to false, state.copy(shownFeed = PollFeed.HOT).activeCount(now))
    }

    /** 行の絵と添える言葉に使う値を読む。古いサーバ (値が無い) では null。 */
    @Test
    fun parsesFirstVoteAndRecentVoters() {
        val transport = FakeWorkerTransport { request ->
            if (request.url.contains("/polls/counts")) return@FakeWorkerTransport WorkerResponse(200, COUNTS)
            WorkerResponse(
                200,
                """[{"id":"new","title":"n","target_type":"idol","status":"active","ends_at":$FAR,"created_at":1000,
                    "hide_interim":true,"my_vote_count":1,"my_first_entity_id":"i1","recent_voters":14},
                   {"id":"old","title":"o","target_type":"idol","status":"active","ends_at":$FAR}]"""
            )
        }
        val api = CommunityApi(WorkerHttpClient(app, { null }, transport))
        val viewModel = PollsViewModel(app, api) { type, id -> "$type:$id" }
        viewModel.refresh()
        idleUntil { !viewModel.uiState.value.isLoading }

        val polls = viewModel.uiState.value.cards.map { it.poll }
        assertEquals(listOf("i1", null), polls.map { it.myFirstEntityId })
        assertEquals(listOf(14, null), polls.map { it.recentVoters })
        assertEquals(listOf(1_000_000L, null), polls.map { it.createdAtMs })
        assertEquals(listOf(true, false), polls.map { it.hidesRanking })
    }

    /** 終了したお題は 1 位の票数 (top_vote_count) を読む。無投票・古いサーバでは null。 */
    @Test
    fun pastPollParsesTopVoteCount() {
        val past = System.currentTimeMillis() / 1000 - 86_400 * 30
        val transport = FakeWorkerTransport { request ->
            when {
                request.url.contains("/polls/months") -> WorkerResponse(200, """[{"month":"2026-10","label":"2026.10","count":2}]""")
                request.url.contains("month=2026-10") -> WorkerResponse(
                    200,
                    """[{"id":"won","title":"決着","target_type":"song","status":"active","ends_at":$past,
                        "total_votes":9,"top_entity_id":"s1","top_vote_count":5},
                       {"id":"none","title":"無投票","target_type":"song","status":"active","ends_at":$past,
                        "total_votes":0,"top_entity_id":null,"top_vote_count":null}]""".trimIndent()
                )
                else -> throw AssertionError("想定外のリクエスト: ${request.url}")
            }
        }
        val api = CommunityApi(WorkerHttpClient(app, { null }, transport))
        val viewModel = PollsViewModel(app, api) { type, id -> "$type:$id" }

        viewModel.setShowActive(false)
        idleUntil { !viewModel.uiState.value.isLoading }

        val cards = viewModel.uiState.value.pastSections.flatMap { it.cards }
        assertEquals(listOf(5, null), cards.map { it.poll.topVoteCount })
        assertEquals(listOf("song:s1", null), cards.map { it.topEntityName })
    }

    /**
     * カテゴリの絞り込みはサーバに `category=` を付けて先頭から読み直す。種類を別の組に変えたら外す
     * (iOS PollListViewModelTests と同じ契約)。一覧の行のカテゴリも読む。
     */
    @Test
    fun categoryFilterAsksServerAndKindOfOtherFamilyDropsIt() {
        val transport = FakeWorkerTransport { request ->
            when {
                request.url.contains("/polls/counts") -> WorkerResponse(200, COUNTS)
                request.url.contains("category=mood") -> WorkerResponse(
                    200,
                    """[{"id":"s1","title":"夏","target_type":"song","status":"active","ends_at":$FAR,"category":"mood"}]"""
                )
                else -> WorkerResponse(200, POLLS)
            }
        }
        val api = CommunityApi(WorkerHttpClient(app, { null }, transport))
        val viewModel = PollsViewModel(app, api) { type, id -> "$type:$id" }
        viewModel.refresh()
        idleUntil { !viewModel.uiState.value.isLoading }
        assertEquals("すべて", viewModel.uiState.value.filterLabel)
        assertEquals(2, viewModel.uiState.value.categoryGroups.size)

        viewModel.setCategoryFilter("mood")
        idleUntil { viewModel.uiState.value.cards.map { it.poll.id } == listOf("s1") }
        assertTrue(transport.listRequests().last().url.contains("category=mood"))
        assertEquals("mood", viewModel.uiState.value.cards.single().poll.category)
        assertEquals("聴きたい場面", viewModel.uiState.value.cards.single().poll.categoryOption?.label)
        assertEquals("聴きたい場面", viewModel.uiState.value.filterLabel)
        // 絞っているときの件数は読んだ件数 (件数の口は絞りを知らない)。
        assertEquals(1, viewModel.uiState.value.totalCount)

        // 曲系どうし (曲→披露) なら選んだまま。
        viewModel.setKindFilter(uniffi.imas_core.PollCardTarget.PERFORMANCE)
        assertEquals("mood", viewModel.uiState.value.categoryFilter)
        assertEquals(1, viewModel.uiState.value.categoryGroups.size)

        // アイドル系に変えたら外して読み直す。
        viewModel.setKindFilter(uniffi.imas_core.PollCardTarget.IDOL)
        idleUntil { viewModel.uiState.value.cards.size == 2 }
        assertEquals(null, viewModel.uiState.value.categoryFilter)
        assertTrue(!transport.listRequests().last().url.contains("category="))
    }

    /**
     * 1 か月に 100 件を超えたら、古い月へ進む前にその月の残りを読む。結果を X に投稿したかの絞り込みは
     * 終了タブだけに効き、空になった月は出さない (iOS PollListViewModelTests と同じ契約)。
     */
    @Test
    fun pastReadsTheRestOfAMonthAndXPostFilterNarrowsIt() {
        val past = System.currentTimeMillis() / 1000 - 86_400
        fun rows(ids: List<String>) = ids.joinToString(",", "[", "]") { id ->
            val posted = if (id == "dec120") ""","x_posted_at":1798435500""" else ""
            """{"id":"$id","title":"$id","target_type":"song","status":"active","ends_at":$past$posted}"""
        }
        val december = (0 until 130).map { "dec$it" }
        val transport = FakeWorkerTransport { request ->
            when {
                request.url.contains("/polls/months") -> WorkerResponse(
                    200, """[{"month":"2026-12","label":"2026.12","count":130},{"month":"2026-11","label":"2026.11","count":1}]"""
                )
                request.url.contains("month=2026-11") -> WorkerResponse(200, rows(listOf("nov")))
                else -> {
                    val offset = Regex("[?&]offset=(\\d+)").find(request.url)!!.groupValues[1].toInt()
                    WorkerResponse(200, rows(december.drop(offset).take(100)))
                }
            }
        }
        val api = CommunityApi(WorkerHttpClient(app, { null }, transport))
        val viewModel = PollsViewModel(app, api) { type, id -> "$type:$id" }
        val read = { viewModel.uiState.value.pastSections.sumOf { it.cards.size } }

        viewModel.setShowActive(false)
        idleUntil { !viewModel.uiState.value.isLoading }
        assertEquals(100, read())
        viewModel.setXPostFilter(PollXPostFilter.POSTED)
        // まだ読んでいない分があるので「件以上」。空の月は出さない。
        assertEquals(0 to true, viewModel.uiState.value.pastTotal)
        assertTrue(viewModel.uiState.value.visiblePastSections.isEmpty())

        viewModel.loadMorePast()
        idleUntil { !viewModel.uiState.value.isLoadingMore }
        assertEquals(130, read())
        assertEquals(1, viewModel.uiState.value.pastSections.size)
        viewModel.loadMorePast()
        idleUntil { !viewModel.uiState.value.isLoadingMore }
        assertEquals(131, read())
        assertEquals(false, viewModel.uiState.value.hasMorePast)

        var state = viewModel.uiState.value
        assertEquals(listOf("dec120"), state.visiblePastSections.flatMap { state.visibleCards(it) }.map { it.poll.id })
        assertEquals(1_798_435_500_000, state.visibleCards(state.pastSections.first()).single().poll.xPostedAtMs)
        assertEquals(1 to false, state.pastTotal)
        assertEquals("投稿済み", state.pastFilterLabel)
        assertEquals("すべて", state.filterLabel)

        viewModel.setXPostFilter(PollXPostFilter.NOT_POSTED)
        state = viewModel.uiState.value
        assertEquals(130 to false, state.pastTotal)

        // 読み直しても、読んだ残りは畳まない。
        viewModel.refresh()
        val requests = transport.requests.size
        idleUntil { transport.requests.size >= requests && read() == 131 && !viewModel.uiState.value.isLoading }
        assertEquals(131, read())
    }

    /** 一覧 (`GET /polls?…`) の呼び出しだけ。総数 (`/polls/counts`) は数えない。 */
    private fun FakeWorkerTransport.listRequests() = synchronized(requests) { requests.filter { it.url.contains("/polls?") } }

    private fun idleUntil(condition: () -> Boolean) {
        val deadline = System.currentTimeMillis() + 10_000
        while (!condition() && System.currentTimeMillis() < deadline) {
            shadowOf(Looper.getMainLooper()).idle()
            Thread.sleep(10)
        }
    }

    private companion object {
        fun activeJson(ids: List<String>, votes: (String) -> Int = { 0 }): String = ids.joinToString(",", "[", "]") { id ->
            """{"id":"$id","title":"$id","target_type":"song","status":"active","ends_at":$FAR,
               "total_votes":${votes(id)},"top_entity_id":null}"""
        }

        val FAR = System.currentTimeMillis() / 1000 + 86_400 * 30
        val POLLS = """
            [{"id":"p1","title":"夏の曲","target_type":"song","status":"active","ends_at":$FAR,
              "candidate_scope":"brand","scope_brand_ids":["765as","cg"],"scope_entity_ids":[],
              "total_votes":12,"entry_count":4,"my_vote_count":0,"top_entity_id":"s1"},
             {"id":"p2","title":"推しユニット","target_type":"unit","status":"active","ends_at":$FAR,
              "candidate_scope":"all","scope_brand_ids":[],"scope_entity_ids":[],
              "total_votes":0,"entry_count":0,"my_vote_count":0,"top_entity_id":null}]
        """.trimIndent()
        val COUNTS = """{"active":37,"past":120}"""
        val MONTHS = """
            [{"month":"2026-10","label":"2026.10","count":1},
             {"month":"2026-09","label":"2026.09","count":2}]
        """.trimIndent()
    }
}
