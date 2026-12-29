package com.fugaif.imaslivedb.data.sync

import android.content.Context
import androidx.room.Room
import com.fugaif.imaslivedb.data.db.AppDatabase
import com.fugaif.imaslivedb.data.model.UserMark
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.runBlocking
import org.json.JSONObject
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import uniffi.imas_core.BackupUserMarkRecord

@RunWith(RobolectricTestRunner::class)
class UserMarkSyncServiceTest {

    private lateinit var db: AppDatabase
    private val sent = mutableListOf<JSONObject>()
    private var reply = """{"marks":[],"next":null,"cursor":7}"""
    private var account: String? = "acct-1"
    private var includeStream = false

    private fun service(): UserMarkSyncService {
        val prefs = RuntimeEnvironment.getApplication()
            .getSharedPreferences("test_mark_sync", Context.MODE_PRIVATE)
        return UserMarkSyncService(
            db = db,
            scope = CoroutineScope(Dispatchers.Unconfined),
            accountId = { account },
            post = { body -> sent += JSONObject(body); reply },
            prefs = prefs,
            includeStream = { includeStream },
            onIncludeStream = { includeStream = it }
        )
    }

    @Before
    fun setUp() {
        RuntimeEnvironment.getApplication().getSharedPreferences("test_mark_sync", Context.MODE_PRIVATE)
            .edit().clear().commit()
        db = Room.inMemoryDatabaseBuilder(RuntimeEnvironment.getApplication(), AppDatabase::class.java)
            .allowMainThreadQueries()
            .build()
    }

    @After
    fun tearDown() {
        db.close()
    }

    private fun remote(kind: String, on: Boolean, at: String, id: String = "i1", text: String? = null) =
        BackupUserMarkRecord("idol", id, kind, on, text, at)

    @Test
    fun appliesOnlyNewerRemoteRows() = runBlocking {
        val dao = db.userMarkDao()
        dao.upsert(UserMark("idol", "newer_local", "favorite", true, null, "2026-12-10T00:00:00.000Z"))
        dao.upsert(UserMark("idol", "older_local", "favorite", true, null, "2026-12-01T00:00:00.000Z"))

        val written = service().applySynced(
            listOf(
                remote("favorite", false, "2026-12-05T00:00:00.000Z", id = "newer_local"), // 古い → 書かない
                remote("favorite", false, "2026-12-05T00:00:00.000Z", id = "older_local"), // 新しい → 外した行になる
                remote("favorite", true, "2026-12-05T00:00:00.000Z", id = "absent")        // 端末に無い → 足す
            )
        )

        assertEquals(2, written)
        assertTrue(dao.isOn("idol", "newer_local", "favorite"))
        assertFalse(dao.isOn("idol", "older_local", "favorite"))
        assertTrue(dao.isOn("idol", "absent", "favorite"))
    }

    @Test
    fun kindDialectIsConvertedOnApplyAndPush() = runBlocking {
        // 受けた canonical (myPick / note) は Android の kind (pick / memo) で書く。
        service().applySynced(
            listOf(
                remote("myPick", true, "2026-12-05T00:00:00.000Z", id = "a"),
                remote("note", false, "2026-12-05T00:00:00.000Z", id = "b", text = "メモ")
            )
        )
        val dao = db.userMarkDao()
        assertTrue(dao.isOn("idol", "a", "pick"))
        assertEquals("メモ", dao.mark("idol", "b", "memo")?.textValue)
        assertNull(dao.mark("idol", "a", "myPick"))

        // 送るときは canonical に戻す。
        service().syncNow()
        val changes = sent.first().getJSONArray("changes")
        val kinds = (0 until changes.length()).map { changes.getJSONObject(it).getString("kind") }.toSet()
        assertEquals(setOf("myPick", "note"), kinds)
    }

    @Test
    fun syncPushesOffRowsStoresCursorAndResetsOnAccountSwitch() = runBlocking {
        val dao = db.userMarkDao()
        dao.upsert(UserMark("song", "s1", "favorite", false, null, "2026-12-12T00:00:00.000Z"))

        val svc = service()
        svc.syncNow()
        val first = sent.last()
        assertEquals(1, first.getJSONArray("changes").length())
        assertFalse(first.getJSONArray("changes").getJSONObject(0).getBoolean("boolValue"))
        assertTrue(first.isNull("since") || !first.has("since"))

        // 2 回目: 送った印より後の行が無いので changes は空、since は前の cursor。
        svc.syncNow()
        assertEquals(0, sent.last().getJSONArray("changes").length())
        assertEquals(7, sent.last().getInt("since"))

        // 別のアカウント: 最初から (全部送り直し、since なし)。
        account = "acct-2"
        svc.syncNow()
        assertEquals(1, sent.last().getJSONArray("changes").length())
        assertTrue(sent.last().isNull("since") || !sent.last().has("since"))
    }

    @Test
    fun resendAllSendsEveryRowAgain() = runBlocking {
        db.userMarkDao().upsert(UserMark("song", "s1", "favorite", true, null, "2026-12-12T00:00:00.000Z"))
        val svc = service()
        svc.syncNow()
        svc.syncNow()
        assertEquals(0, sent.last().getJSONArray("changes").length())

        svc.resendAll()
        svc.syncNow()
        assertEquals(1, sent.last().getJSONArray("changes").length())
    }

    @Test
    fun doesNothingWhenSignedOut() = runBlocking {
        account = null
        service().syncNow()
        assertTrue(sent.isEmpty())
    }

    @Test
    fun jwtSubjectIsReadFromSessionToken() {
        val payload = java.util.Base64.getUrlEncoder().withoutPadding()
            .encodeToString("""{"sub":"user-9"}""".toByteArray())
        assertEquals("user-9", com.fugaif.imaslivedb.data.auth.AuthService.jwtSubject("h.$payload.s"))
        assertNull(com.fugaif.imaslivedb.data.auth.AuthService.jwtSubject("garbage"))
    }

    /** 「配信参加も回収に含める」は記録の行に写して送り、ほかの端末で変わった値は設定に写す。 */
    @Test
    fun includeStreamSettingTravelsWithMarks() = runBlocking {
        // オフのままなら行を作らない。
        service().syncNow()
        assertEquals(0, db.userMarkDao().getAll().size)

        includeStream = true
        service().syncNow()
        val row = sent.last { it.getJSONArray("changes").length() > 0 }.getJSONArray("changes").getJSONObject(0)
        assertEquals("setting", row.getString("entityType"))
        assertEquals("includeStream", row.getString("kind"))
        assertTrue(row.getBoolean("boolValue"))

        reply = """{"marks":[{"entityType":"setting","entityId":"collection","kind":"includeStream","boolValue":false,"updatedAt":"2099-01-01T00:00:00.000Z"}],"next":null,"cursor":8}"""
        service().syncNow()
        assertFalse(includeStream)
    }
}
