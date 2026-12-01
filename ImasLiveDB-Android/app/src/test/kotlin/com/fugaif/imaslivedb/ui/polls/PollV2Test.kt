package com.fugaif.imaslivedb.ui.polls

import com.fugaif.imaslivedb.data.community.CommunityApi
import com.fugaif.imaslivedb.data.community.pollTargetOrSong
import com.fugaif.imaslivedb.data.net.WorkerHttpClient
import com.fugaif.imaslivedb.data.net.WorkerResponse
import com.fugaif.imaslivedb.testing.FakeWorkerTransport
import com.fugaif.imaslivedb.ui.polls.voter.voterAttributesAfterEdit
import com.fugaif.imaslivedb.ui.polls.voter.voterAttributesAfterPrompt
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import uniffi.imas_core.AgeBand
import uniffi.imas_core.PollCardTarget
import uniffi.imas_core.PollSubjectKind
import uniffi.imas_core.VoterAttributes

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
            subject = CommunityApi.PollSubject(PollSubjectKind.SHOW, "s1"), hideInterim = true, category = "live"
        )
        val body = transport.requests.single().body.toString()
        assertTrue(body, body.contains("\"subject_type\":\"show\"") && body.contains("\"subject_id\":\"s1\"") && body.contains("\"hide_interim\":true"))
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
    fun attributeEditsConfirmAgeAndPrompted() {
        val none = VoterAttributes(null, null, null, false, null, false)
        val edited = voterAttributesAfterEdit(none, none.copy(age = AgeBand.TWENTIES), 1000L)
        assertTrue(edited.prompted)
        assertEquals(1000L, edited.ageConfirmedEpoch)
        val cleared = voterAttributesAfterEdit(edited, edited.copy(age = null), 2000L)
        assertNull(cleared.ageConfirmedEpoch)
        // 「あとで」でも聞いたことにする。入力は捨てる。
        val later = voterAttributesAfterPrompt(none, none.copy(age = AgeBand.TEENS), record = false, nowEpoch = 5L)
        assertTrue(later.prompted)
        assertNull(later.age)
        val recorded = voterAttributesAfterPrompt(none, none.copy(age = AgeBand.TEENS), record = true, nowEpoch = 5L)
        assertEquals(5L, recorded.ageConfirmedEpoch)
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
