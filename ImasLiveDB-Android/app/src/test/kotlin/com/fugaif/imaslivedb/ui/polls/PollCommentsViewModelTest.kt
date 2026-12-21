package com.fugaif.imaslivedb.ui.polls

import com.fugaif.imaslivedb.data.community.PollCommentFailure
import com.fugaif.imaslivedb.data.community.PollCommenting
import com.fugaif.imaslivedb.data.local.PollCommentHideStoring
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import uniffi.imas_core.PollCommentEntityName
import uniffi.imas_core.PollCommentEntryKind
import uniffi.imas_core.PollCommentLocalHides
import uniffi.imas_core.PollCommentRequest
import uniffi.imas_core.PollCommentRowKind

/** [PollCommenting] のフェイク。メソッドとパスで応答を引く。 */
class FakePollCommenting : PollCommenting {
    /** "GET /polls/p1/comments" → 応答の JSON。[PollCommentFailure] を入れると投げる。 */
    val responses = mutableMapOf<String, Any>()
    val sent = mutableListOf<PollCommentRequest>()

    override suspend fun send(request: PollCommentRequest): String {
        sent += request
        return when (val r = responses["${request.method} ${request.path}"]) {
            is String -> r
            is PollCommentFailure -> throw r
            else -> throw PollCommentFailure(500, "")
        }
    }
}

class MemoryHideStore : PollCommentHideStoring {
    var hides = PollCommentLocalHides(emptyList(), emptyList())
    override fun load() = hides
    override fun save(hides: PollCommentLocalHides) {
        this.hides = hides
    }
}

/** お題のコメント ([PollCommentsViewModel]) の取り決め。iOS `PollCommentsViewModelTests` と同じ観点。 */
class PollCommentsViewModelTest {
    private val page = """
    {"comments":[
      {"id":"c1","body":"いい曲","entityId":"s1","author":{"name":"はるかP","publicId":"u1"},"likeCount":5,"status":"published","createdAt":1790000000,"edited":false},
      {"id":"c2","body":"隠れた","entityId":"s2","author":{"name":"x","publicId":"u2"},"likeCount":0,"status":"hidden","createdAt":1790000000,"edited":false},
      {"id":"c3","body":"夜道で","entityId":"s1","author":{"name":"y","publicId":"u3"},"likeCount":1,"status":"published","createdAt":1790000000,"edited":false}
    ],"total":2,"nextOffset":null}
    """.trimIndent()
    private val mine = """{"comment":null,"likedIds":[],"reportedIds":[],"votedEntityIds":["s1"],"canWrite":"ok"}"""
    private val names = listOf(PollCommentEntityName("s1", "M@STERPIECE"))

    private class Rig(val vm: PollCommentsViewModel, val api: FakePollCommenting, val store: MemoryHideStore)

    private fun makeVM(): Rig {
        val api = FakePollCommenting()
        api.responses["GET /polls/p1/comments"] = page
        api.responses["GET /polls/p1/comments/me"] = mine
        val store = MemoryHideStore()
        return Rig(PollCommentsViewModel("p1", api, store), api, store)
    }

    private fun Rig.section(limit: UInt?, signedIn: Boolean = true) =
        pollCommentsSection(vm.state.value, limit, signedIn, names)

    @Test
    fun loadShowsRowsAndEntry() = runBlocking {
        val r = makeVM()
        r.vm.load(signedIn = true)
        val view = r.section(3u)
        assertEquals(listOf("c1", "c2", "c3"), view.rows.map { it.comment.id })
        assertEquals(PollCommentRowKind.REPORTED, view.rows[1].kind)
        assertEquals("M@STERPIECE に入れた理由をコメント", view.entry.text)
        assertNull(view.seeAll)
    }

    @Test
    fun inlinePutsTopCommentUnderItsEntity() = runBlocking {
        val r = makeVM()
        r.api.responses["GET /polls/p1/comments/top"] = """
        {"hidden":false,"groups":[
          {"entityId":"s1","total":2,"comments":[
            {"id":"c1","body":"いい曲","entityId":"s1","author":{"name":"はるかP","publicId":"u1"},"likeCount":5,"status":"published","createdAt":1790000000,"edited":false}]}
        ]}
        """.trimIndent()
        assertNull("読む前は行の下に置かない", pollCommentsInline(r.vm.state.value, signedIn = true))
        r.vm.load(signedIn = true)
        r.vm.loadTop()
        val item = pollCommentsInline(r.vm.state.value, signedIn = true)!!.items.first()
        assertEquals("c1", item.row?.comment?.id)
        assertEquals("ほか1件", item.more)
        // ♥ は行の下の分にも効く
        r.api.responses["PUT /poll-comments/c1/like"] = """{"liked":true,"likeCount":6}"""
        r.vm.toggleLike("c1")
        assertEquals(6u, pollCommentsInline(r.vm.state.value, signedIn = true)!!.items.first().row?.comment?.likeCount)
    }

    @Test
    fun inlineIsOffWhileEntitiesAreHidden() = runBlocking {
        val r = makeVM()
        r.api.responses["GET /polls/p1/comments/top"] = """{"hidden":true,"groups":[]}"""
        r.vm.load(signedIn = true)
        r.vm.loadTop()
        val view = pollCommentsInline(r.vm.state.value, signedIn = true)!!
        assertFalse("順位を伏せる間はほかの人のコメントを行の下に置かない", view.enabled)
        assertTrue("自分のコメントがなければ何も置かない", view.items.isEmpty())
    }

    @Test
    fun badFoldsTheCommentAndCanBeUndone() = runBlocking {
        val r = makeVM()
        r.vm.load(signedIn = true)
        r.api.responses["POST /poll-comments/c1/report"] = """{"reported":true}"""
        r.vm.toggleBad("c1")
        assertEquals("""{"reason":"bad"}""", r.api.sent.last().jsonBody)
        var row = r.section(null).rows[0]
        assertEquals(PollCommentRowKind.BAD_BY_ME, row.kind)
        assertEquals("Bad を付けたコメント", row.collapsedText)
        assertEquals("取り消す", row.collapsedAction)
        r.api.responses["DELETE /poll-comments/c1/report"] = """{"reported":false}"""
        r.vm.toggleBad("c1")
        row = r.section(null).rows[0]
        assertEquals(PollCommentRowKind.COMMENT, row.kind)
        assertTrue(row.canBad)
    }

    @Test
    fun badFailureRollsBack() = runBlocking {
        val r = makeVM()
        r.vm.load(signedIn = true)
        r.vm.toggleBad("c1")
        assertEquals(PollCommentRowKind.COMMENT, r.section(null).rows[0].kind)
        assertNotNull(r.vm.state.value.errorMessage)
    }

    @Test
    fun inlineComposeOpensOnlyWhenNothingIsWritten() = runBlocking {
        val r = makeVM()
        r.vm.openInlineCompose("s1")
        assertFalse("自分の分を読む前は開かない", r.vm.state.value.isInlineComposeOpen)
        r.vm.load(signedIn = true)
        r.vm.openInlineCompose("s1")
        assertTrue(r.vm.state.value.isInlineComposeOpen)
        assertEquals("s1", r.vm.state.value.draftEntityId)
        r.vm.closeInlineCompose()
        assertFalse(r.vm.state.value.isInlineComposeOpen)
        assertEquals("×では 1 行の入口に縮むだけ", "s1", r.vm.state.value.inlineComposeEntityId)

        r.api.responses["GET /polls/p1/comments/me"] =
            """{"comment":{"id":"m1","body":"好き","entityId":"s1","author":{"name":"わたし","publicId":"me"},"likeCount":0,"status":"published","createdAt":1790000000,"edited":false},"likedIds":[],"reportedIds":[],"votedEntityIds":["s1"],"canWrite":"ok"}"""
        r.vm.load(signedIn = true)
        assertFalse("1 人 1 件なので、書いたあとは出さない", r.vm.state.value.canComposeInline)
    }

    @Test
    fun signedOutDoesNotAskForMine() = runBlocking {
        val r = makeVM()
        r.vm.load(signedIn = false)
        assertEquals(listOf("/polls/p1/comments"), r.api.sent.map { it.path })
        assertEquals(PollCommentEntryKind.SIGN_IN, r.section(3u, signedIn = false).entry.kind)
    }

    @Test
    fun likeIsOptimisticAndTakesServerCount() = runBlocking {
        val r = makeVM()
        r.vm.load(signedIn = true)
        r.api.responses["PUT /poll-comments/c1/like"] = """{"liked":true,"likeCount":9}"""
        r.vm.toggleLike("c1")
        val row = r.section(null).rows[0]
        assertTrue(row.liked)
        assertEquals(9u, row.comment.likeCount)
    }

    @Test
    fun likeFailureRollsBack() = runBlocking {
        val r = makeVM()
        r.vm.load(signedIn = true)
        r.api.responses["PUT /poll-comments/c1/like"] = PollCommentFailure(500, "")
        r.vm.toggleLike("c1")
        val row = r.section(null).rows[0]
        assertFalse(row.liked)
        assertEquals(5u, row.comment.likeCount)
        assertNotNull(r.vm.state.value.errorMessage)
    }

    @Test
    fun hideStaysOnDeviceAndRestores() = runBlocking {
        val r = makeVM()
        r.vm.load(signedIn = true)
        r.vm.hide(r.vm.state.value.comments[0], wholeAuthor = true)
        assertEquals(listOf("u1"), r.store.hides.authorPublicIds)
        val row = r.section(null).rows[0]
        assertEquals(PollCommentRowKind.HIDDEN_BY_ME, row.kind)
        assertTrue(row.hiddenByAuthor)
        r.vm.restore(row)
        assertEquals(emptyList<String>(), r.store.hides.authorPublicIds)
        assertFalse("非表示はサーバーに送らない", r.api.sent.any { it.path.contains("hide") })
    }

    @Test
    fun reportRemovesFromMyScreen() = runBlocking {
        val r = makeVM()
        r.vm.load(signedIn = true)
        r.api.responses["POST /poll-comments/c3/report"] = """{"reported":true}"""
        assertTrue(r.vm.report("c3", "rivalry"))
        assertEquals("""{"reason":"rivalry"}""", r.api.sent.last().jsonBody)
        assertFalse(r.section(null).rows.any { it.comment.id == "c3" })
    }

    @Test
    fun ngWordBlocksSendUntilFixed() = runBlocking {
        val r = makeVM()
        r.vm.load(signedIn = true)
        r.vm.startCompose()
        assertEquals("s1", r.vm.state.value.draftEntityId)
        r.vm.setDraft("ほかの曲はにわか向け")
        r.api.responses["PUT /polls/p1/comment"] = PollCommentFailure(422, """{"code":"ng_word","word":"にわか"}""")
        assertFalse(r.vm.send())
        val draft = r.vm.state.value.draftView
        assertFalse(draft.canSend)
        assertEquals(listOf(5 until 8), draft.highlights.map { it.start.toInt() until it.end.toInt() })
        assertEquals("「にわか」は使えません。ほかの曲やファンを下げる言葉は載せられません。", draft.message)
        r.vm.setDraft("夜に聴きたい")
        assertTrue(r.vm.state.value.draftView.canSend)
    }

    @Test
    fun sendStoresMineAndWithdrawRemovesIt() = runBlocking {
        val r = makeVM()
        r.vm.load(signedIn = true)
        r.vm.startCompose()
        r.vm.setDraft("秋の夜長に")
        r.api.responses["PUT /polls/p1/comment"] =
            """{"comment":{"id":"m1","body":"秋の夜長に","entityId":"s1","author":{"name":"me","publicId":"me"},"likeCount":0,"status":"pending","createdAt":1790000000,"edited":false}}"""
        assertTrue(r.vm.send())
        var view = r.section(3u)
        assertEquals("m1", view.rows.first().comment.id)
        assertEquals("確認中（自分にだけ見えています）", view.rows.first().badge)
        assertEquals(PollCommentEntryKind.EDIT, view.entry.kind)

        r.api.responses["DELETE /polls/p1/comment"] = """{"withdrawn":true}"""
        r.vm.withdraw()
        view = r.section(3u)
        assertNotEquals("m1", view.rows.firstOrNull()?.comment?.id)
        assertEquals(PollCommentEntryKind.WRITE, view.entry.kind)
    }

    @Test
    fun cooldownKeepsSendEnabled() = runBlocking {
        val r = makeVM()
        r.vm.load(signedIn = true)
        r.vm.startCompose()
        r.vm.setDraft("いい曲")
        r.api.responses["PUT /polls/p1/comment"] = PollCommentFailure(429, """{"code":"cooldown","retryAfter":10}""")
        r.vm.send()
        assertTrue(r.vm.state.value.draftView.canSend)
        assertEquals("少し待ってから送ってください", r.vm.state.value.draftView.message)
    }

    @Test
    fun unreachableShowsNetworkMessageNotRejection() = runBlocking {
        val r = makeVM()
        r.vm.load(signedIn = true)
        r.vm.startCompose()
        r.vm.setDraft("いい曲")
        r.api.responses["PUT /polls/p1/comment"] = PollCommentFailure(0, "")
        assertFalse(r.vm.send())
        assertNull(r.vm.state.value.rejection)
        assertNotNull(r.vm.state.value.errorMessage)
    }
}
