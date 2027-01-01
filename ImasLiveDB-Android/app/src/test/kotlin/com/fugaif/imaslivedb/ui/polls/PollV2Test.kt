package com.fugaif.imaslivedb.ui.polls

import com.fugaif.imaslivedb.data.community.CommunityApi
import com.fugaif.imaslivedb.data.community.pollTargetOrSong
import com.fugaif.imaslivedb.data.net.WorkerHttpClient
import com.fugaif.imaslivedb.data.net.WorkerResponse
import com.fugaif.imaslivedb.testing.FakeWorkerTransport
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import uniffi.imas_core.PollCardTarget
import uniffi.imas_core.PollSubjectKind

/** みんなの投票 v2 (種類・主役・順位を伏せる・属性) の取り決め。 */
@RunWith(RobolectricTestRunner::class)
class PollV2Test {

    private val context = RuntimeEnvironment.getApplication()

    private fun api(transport: FakeWorkerTransport) = CommunityApi(WorkerHttpClient(context, { "jwt" }, transport))

    @Test
    fun unknownTargetFallsBackToSongAndNewKindsAreRead() {
        assertEquals(PollCardTarget.SONG, pollTargetOrSong("something_new"))
        assertEquals(PollCardTarget.PAIR, pollTargetOrSong("pair"))
        assertEquals(PollCardTarget.PERFORMANCE, pollTargetOrSong("performance"))
    }

    @Test
    fun listAndDetailRequestsCarryKindsV2() = runBlocking {
        val transport = FakeWorkerTransport { request ->
            if (request.url.contains("/polls/p1")) WorkerResponse(200, """{"poll":{"id":"p1","title":"t","target_type":"pair","subject_type":"idol","subject_id":"i1","hide_interim":true},"entries":[],"votes_hidden":true}""")
            else WorkerResponse(200, "[]")
        }
        val a = api(transport)
        a.polls("active"); a.activePolls(0); a.pastPolls("2026-10"); a.pollAchievements("s1")
        val detail = a.pollDetail("p1")!!
        assertTrue(transport.requests.all { it.url.contains("kinds=v2") })
        assertEquals(PollCardTarget.PAIR, detail.target)
        assertEquals(CommunityApi.PollSubject(PollSubjectKind.IDOL, "i1"), detail.subject)
        assertTrue(detail.hideInterim)
        assertTrue(detail.votesHidden)
    }

    @Test
    fun xPostedMarkIsSentAndRead() = runBlocking {
        val transport = FakeWorkerTransport { request ->
            when {
                request.body.toString().contains("true") -> WorkerResponse(200, """{"id":"p1","x_posted_at":1798435500}""")
                request.body.toString().contains("false") -> WorkerResponse(200, """{"id":"p1","x_posted_at":null}""")
                else -> WorkerResponse(403, """{"error":"Forbidden"}""")
            }
        }
        val a = api(transport)
        assertEquals(CommunityApi.PollXPosted(1_798_435_500_000), a.setPollXPosted("p1", true))
        assertEquals(CommunityApi.PollXPosted(null), a.setPollXPosted("p1", false))
        assertTrue(transport.requests.all { it.method == "PUT" && it.url.endsWith("/admin/polls/p1/x-posted") })
    }

    @Test
    fun voteBodyCarriesAttrsAsObject() = runBlocking {
        val transport = FakeWorkerTransport { WorkerResponse(200, """{"entity_id":"a|b","vote_count":1,"my_vote_count":1}""") }
        api(transport).votePoll("p1", "a|b", """{"gender":"female","brands":["283"]}""")
        val body = transport.requests.single().body.toString()
        assertTrue(body, body.contains("\"attrs\""))
        assertTrue(body, body.contains("\"gender\":\"female\""))
    }

    @Test
    fun createBodyCarriesSubjectAndHide() = runBlocking {
        val transport = FakeWorkerTransport { WorkerResponse(200, """{"id":"p9","title":"t","target_type":"performance"}""") }
        api(transport).createPoll(
            title = "t", description = null, targetType = "performance", days = 7,
            candidateScope = CommunityApi.PollCandidateScope.ALL, scopeBrandIds = null, scopeEntityIds = null,
            subject = CommunityApi.PollSubject(PollSubjectKind.SHOW, "s1"), hideInterim = true, revealOnVote = true, category = "live"
        )
        val body = transport.requests.single().body.toString()
        assertTrue(body, body.contains("\"subject_type\":\"show\"") && body.contains("\"subject_id\":\"s1\"") && body.contains("\"hide_interim\":true"))
        assertTrue(body, body.contains("\"reveal_on_vote\":true"))
        assertTrue(body, body.contains("\"category\":\"live\""))
    }

    private fun hiddenDetail(entries: List<CommunityApi.PollEntry>) = CommunityApi.PollDetail(
        id = "p", title = "t", targetType = "song", totalVotes = 5, entries = entries, votesHidden = true
    )

    @Test
    fun hiddenPollKeepsZeroVotesAndIdOrderAfterOptimisticUpdate() {
        val detail = hiddenDetail(listOf(CommunityApi.PollEntry("b", 0, false), CommunityApi.PollEntry("c", 0, true)))
        val voted = applyVoteToDetail(detail, "a", CommunityApi.PollVoteResult("a", 7, 2), mine = true)
        assertEquals(listOf("a", "b", "c"), voted.entries.map { it.entityId })
        assertTrue(voted.entries.all { it.voteCount == 0 })
        // 取消した候補も消さない。
        val undone = applyVoteToDetail(voted, "a", CommunityApi.PollVoteResult("a", 0, 1), mine = false)
        assertEquals(listOf("a", "b", "c"), undone.entries.map { it.entityId })
        assertEquals(5, undone.totalVotes)
    }

    // 投票したら見えるお題 (reveal_on_vote)

    private fun revealDetail(entries: List<CommunityApi.PollEntry>, votesHidden: Boolean, endsAtMs: Long = Long.MAX_VALUE) =
        CommunityApi.PollDetail(
            id = "p", title = "t", targetType = "idol", totalVotes = 7, entries = entries,
            myVoteCount = entries.count { it.mine }, hideInterim = true, revealOnVote = true,
            votesHidden = votesHidden, endsAtMs = endsAtMs
        )

    @Test
    fun detailAsksForRevealAndReadsMyVoteCountFromTheTop() = runBlocking {
        val transport = FakeWorkerTransport {
            WorkerResponse(200, """{"poll":{"id":"p1","title":"t","target_type":"idol","hide_interim":true,"reveal_on_vote":true},"entries":[{"entity_id":"a","vote_count":4,"has_user_voted":false},{"entity_id":"b","vote_count":3,"has_user_voted":true}],"my_vote_count":1}""")
        }
        val detail = api(transport).pollDetail("p1")!!
        assertTrue(transport.requests.single().url.contains("reveal=voted"))
        assertTrue(detail.revealOnVote)
        assertEquals(1, detail.myVoteCount)
        val mine = detail.myStandings().single()
        assertEquals("b" to 2, mine.entityId to mine.rank.toInt())
        assertEquals(3, mine.voteCount.toInt())
    }

    @Test
    fun revealNoticeFollowsWhetherVotesAreVisible() {
        val entries = listOf(CommunityApi.PollEntry("a", 1, true))
        assertEquals("投票すると順位が見える", revealDetail(entries, votesHidden = true).interimNotice?.chip)
        val opened = revealDetail(entries, votesHidden = false)
        assertEquals("順位は投票した人だけ", opened.interimNotice?.chip)
        assertNull(opened.interimNotice?.listNote)
        // 見えていても、結果の画像は締切まで出さない。
        assertTrue(opened.isInterimSecret)
        val closed = revealDetail(entries, votesHidden = false, endsAtMs = 1L)
        assertNull(closed.interimNotice)
        assertTrue(!closed.isInterimSecret)
    }

    /** 投票の応答は票数を 0 で返す。見えている数を 0 にせず、全部取り消したら伏せた形に戻す。 */
    @Test
    fun revealPollKeepsCountsAndHidesAfterLastUnvote() {
        val detail = revealDetail(
            listOf(CommunityApi.PollEntry("a", 4, true), CommunityApi.PollEntry("b", 3, false)), votesHidden = false
        )
        val voted = applyVoteToDetail(detail, "b", CommunityApi.PollVoteResult("b", 0, 2), mine = true)
        assertEquals(listOf(4, 4), voted.entries.map { it.voteCount })
        val undone = applyVoteToDetail(voted, "b", CommunityApi.PollVoteResult("b", 0, 1), mine = false)
        assertEquals(listOf(4, 3), undone.entries.map { it.voteCount })
        val none = applyVoteToDetail(undone, "a", CommunityApi.PollVoteResult("a", 0, 0), mine = false)
        assertTrue(none.votesHidden)
        assertTrue(none.entries.all { it.voteCount == 0 })
        assertTrue(none.myStandings().isEmpty())
    }

    @Test
    fun openPollSortsByVotesAndDropsEmptiedCandidate() {
        val detail = CommunityApi.PollDetail(
            id = "p", title = "t", targetType = "song", totalVotes = 3,
            entries = listOf(CommunityApi.PollEntry("a", 2, false), CommunityApi.PollEntry("b", 1, true))
        )
        val next = applyVoteToDetail(detail, "b", CommunityApi.PollVoteResult("b", 0, 0), mine = false)
        assertEquals(listOf("a"), next.entries.map { it.entityId })
    }

    @Test
    fun pairSubtitleIsFirstSharedUnit() {
        fun unit(id: String, name: String) = com.fugaif.imaslivedb.data.model.ImasUnit(id = id, brandId = "b", name = name, nameAlt = null, isPermanent = true)
        val shared = sharedUnitName(listOf(unit("u1", "A"), unit("u2", "B")), listOf(unit("u2", "B"), unit("u3", "C")))
        assertEquals("B", shared)
        assertNull(sharedUnitName(listOf(unit("u1", "A")), listOf(unit("u3", "C"))))
        assertEquals("2026.03.01 初星音楽祭 DAY2 · M18", performanceSubtitle("2026-03-01", "初星音楽祭", "DAY2", 18))
    }
}
