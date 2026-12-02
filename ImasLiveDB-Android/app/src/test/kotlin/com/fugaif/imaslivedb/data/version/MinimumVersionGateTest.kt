package com.fugaif.imaslivedb.data.version

import android.app.Application
import com.fugaif.imaslivedb.data.net.WorkerResponse
import com.fugaif.imaslivedb.testing.FakeWorkerTransport
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment

/** 古い版を締め出す下限 ([MinimumVersionGate])。比べ方そのものはコアのテストが持つ。 */
@RunWith(RobolectricTestRunner::class)
class MinimumVersionGateTest {
    private val context: Application = RuntimeEnvironment.getApplication()

    private fun gate(version: String, body: String?, code: Int = 200, now: Long = 1_000_000L) =
        MinimumVersionGate(
            context,
            currentVersion = version,
            // null は圏外 (送れなかった)。
            transport = FakeWorkerTransport { request ->
                check(request.url.endsWith("/minimum-version")) { request.url }
                body?.let { WorkerResponse(code, it) }
            },
            now = { now }
        )

    @Test
    fun locksOutOnlyVersionsOlderThanAndroidsMinimum() = runBlocking {
        val old = gate("2.10.0", """{"ios":"9.0.0","android":"2.11.0"}""")
        old.refresh(force = true)
        assertEquals("2.11.0", old.minimum.value)
        assertTrue(old.requiresUpdate())
        assertFalse(gate("2.11.0", null).requiresUpdate()) // 同じ版は通す (覚えている値で判定)
    }

    /** 取れなかったら覚えている値のまま。次の起動では取りに行く前から効く。 */
    @Test
    fun keepsTheRememberedMinimumWhenOffline() = runBlocking {
        gate("2.10.0", """{"android":"2.11.0"}""").refresh(force = true)
        val offline = gate("2.10.0", null)
        assertTrue(offline.requiresUpdate())
        offline.refresh(force = true)
        assertTrue(offline.requiresUpdate())
        val broken = gate("2.10.0", "<html>", code = 200)
        broken.refresh(force = true)
        assertTrue(broken.requiresUpdate())
    }

    /** 空に戻せば締め出しが外れる。 */
    @Test
    fun anEmptyMinimumLetsEveryoneIn() = runBlocking {
        gate("2.10.0", """{"android":"2.11.0"}""").refresh(force = true)
        val cleared = gate("2.10.0", """{"android":""}""")
        cleared.refresh(force = true)
        assertFalse(cleared.requiresUpdate())
    }

    /** 前面に戻るたびには取りに行かない (間隔はコア)。 */
    @Test
    fun doesNotRefetchWithinTheInterval() = runBlocking {
        gate("2.10.0", """{"android":""}""", now = 1_000_000L).refresh(force = true)
        val soon = gate("2.10.0", """{"android":"2.11.0"}""", now = 1_000_000L + 60_000L)
        soon.refresh(force = false)
        assertFalse(soon.requiresUpdate())
        val later = gate("2.10.0", """{"android":"2.11.0"}""", now = 1_000_000L + 31 * 60_000L)
        later.refresh(force = false)
        assertTrue(later.requiresUpdate())
    }
}
