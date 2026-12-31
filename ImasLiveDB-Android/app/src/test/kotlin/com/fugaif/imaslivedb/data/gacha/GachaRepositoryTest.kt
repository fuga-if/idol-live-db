package com.fugaif.imaslivedb.data.gacha

import android.content.Context
import com.fugaif.imaslivedb.data.net.WorkerHttpClient
import com.fugaif.imaslivedb.data.net.WorkerResponse
import com.fugaif.imaslivedb.testing.FakeWorkerTransport
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment

/** 称号ガチャの応答の読み取り。毎日の無料・選べる SSR・昇格を知らない前のサーバーの応答でも読めること (iOS `GachaAPITests`)。 */
@RunWith(RobolectricTestRunner::class)
class GachaRepositoryTest {

    private val context = RuntimeEnvironment.getApplication()

    private fun repository(points: String, draw: String = "{}") = GachaRepository(
        WorkerHttpClient(context, { "jwt" }, FakeWorkerTransport { request ->
            when {
                request.url.toString().contains("/me/points") -> WorkerResponse(200, points)
                request.url.toString().contains("/gacha/draw") -> WorkerResponse(201, draw)
                else -> WorkerResponse(200, """{"titles":[],"worn":null}""")
            }
        }),
        context.getSharedPreferences("gacha_test", Context.MODE_PRIVATE)
    )

    @Test
    fun readsPreviousServerResponses() = runBlocking {
        val repo = repository(
            points = """{"balance":326,"today":12,"dailyCap":100,"firstDrawFree":false,"cost":{"all":20,"brand":30},"rules":[{"kind":"open","points":5,"dailyCap":5}]}""",
            draw = """{"draw":{"id":"d","cost":20,"balance":306},"effect":{"cue":"white","closeups":["white","white","gold"],"puchun":false,"urBrand":null},
                "items":[{"kind":"song","id":"ml_thank_you","title":"Thank You!","brand":"ミリオン","brandId":"ml","color":null,"rarity":"SR",
                "from":null,"isNew":false,"count":2,"previewSongId":"ml_thank_you"}]}"""
        )
        repo.refresh()
        val points = repo.points.value!!
        assertEquals(326, points.balance)
        assertNull(points.dailyFreeCount)
        assertFalse(points.dailyFree)
        assertTrue(repo.picks.value.isEmpty())

        val item = repo.draw(1, null).items.single()
        assertNull(item.promotedFrom)
        assertNull(item.pickId)
        assertEquals(306, repo.points.value!!.balance)
        assertTrue(repo.picks.value.isEmpty())
    }

    @Test
    fun readsDailyFreeAndPicks() = runBlocking {
        val repo = repository(
            points = """{"balance":0,"today":0,"dailyCap":100,"dailyFree":{"count":10,"available":true},"cost":{"all":20,"brand":30},"rules":[],
                "picks":[{"id":"p1","brand":null,"kind":"song","itemId":"ml_thank_you","title":"Thank You!"}]}"""
        )
        repo.refresh()
        assertTrue(repo.points.value!!.dailyFree)
        assertEquals(listOf("p1"), repo.picks.value.map { it.id })
        assertNull(repo.picks.value.single().brand)
    }
}
