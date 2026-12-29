package com.fugaif.imaslivedb.data.sync

import android.content.SharedPreferences
import android.util.Log
import androidx.room.withTransaction
import com.fugaif.imaslivedb.data.db.AppDatabase
import com.fugaif.imaslivedb.data.model.UserMark
import com.fugaif.imaslivedb.data.repository.includeStreamMark
import com.fugaif.imaslivedb.data.repository.writeIncludeStreamMark
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import java.util.concurrent.atomic.AtomicBoolean
import uniffi.imas_core.BackupUserMarkRecord
import uniffi.imas_core.markSyncKindToAndroid
import uniffi.imas_core.markSyncKindToCanonical
import uniffi.imas_core.markSyncParseResponse
import uniffi.imas_core.markSyncRequestJson
import uniffi.imas_core.markSyncRowsToApply
import uniffi.imas_core.markSyncRowsToPush

/**
 * 自分の記録 (参加・お気に入り・回収・所有・メモ・担当・座席・習熟度…) を、ログイン中のアカウントで
 * 同期する (`POST /me/marks/sync`)。iOS・Web も同じ口を使うので、同じアカウントなら同じ記録が出る。
 * iOS `UserMarkSyncService` の 1:1 移植。
 *
 * - 端末の DB (user_marks) が手元の正。ログインしていなければ何もしない (端末だけで動く)。
 * - 何を送るか・受けた行を書くか・時刻の形・JSON はコア (`markSync*`)。ここは通信と保存だけ。
 * - 呼ぶのは: 記録を付け外ししたあと ([scheduleSync]、少し待ってまとめる)・アプリに戻ったとき・ログインしたとき・
 *   バックアップから戻したとき ([resendAll]。戻した行は時刻が古く、印より前なので送られないため)。
 * - 送った印 (watermark) と読んだ位置 (cursor) はアカウントごと。別のアカウントに入ったら最初から
 *   (端末の記録をそのアカウントに足す。消しはしない)。
 * - 同時には 1 本だけ走る。走っている間に頼まれたら、終わってからもう 1 周だけ回す。
 * - DB の読み書きと通信はメインスレッドの外で。
 * - 収支などは端末だけに置く方針なので、user_marks 以外は送らない。
 *
 * @param accountId いまサインインしているアカウントの ID (サインインしていなければ null)。
 * @param post 本文 (JSON) を `POST /me/marks/sync` に送って応答本文を返す。失敗は例外。
 * @param prefs 同期位置の保存先 (サインアウトしても残してよい。アカウントが違えば捨てる)。
 */
class UserMarkSyncService(
    private val db: AppDatabase,
    private val scope: CoroutineScope,
    private val accountId: () -> String?,
    private val post: suspend (body: String) -> String,
    private val prefs: SharedPreferences,
    private val debounceMs: Long = DEBOUNCE_MS,
    /** 端末の設定「配信参加も回収に含める」。記録の行に写して一緒に運ぶ。 */
    private val includeStream: () -> Boolean = { false },
    /** ほかの端末で変わった値を、この端末の設定に写す。 */
    private val onIncludeStream: (Boolean) -> Unit = {}
) {
    private val lock = Mutex()
    private var pending: Job? = null
    private val running = AtomicBoolean(false)
    private val again = AtomicBoolean(false)

    /** 記録を書き換えたあとに呼ぶ。続けて押しても 3 秒待って 1 回にまとめる。 */
    fun scheduleSync() {
        pending?.cancel()
        pending = scope.launch {
            delay(debounceMs)
            syncNow()
        }
    }

    /** 端末の行を全部送り直す (バックアップから戻したあと)。 */
    fun resendAll() {
        prefs.edit().remove(KEY_WATERMARK).apply()
        scheduleSync()
    }

    /**
     * すぐ同期する (アプリに戻ったとき・ログインしたとき)。走っている途中なら、それが終わってからもう 1 周。
     * 書いた行数を返す (走っている途中に頼んだ呼び出しは、終わりを待って 0)。
     */
    suspend fun syncNow(): Int {
        again.set(true)
        if (!running.compareAndSet(false, true)) {
            lock.withLock { }
            // 走っていた周が、頼みを見ずに終わっていたらもう 1 回。
            return if (again.get()) syncNow() else 0
        }
        return lock.withLock {
            var applied = 0
            try {
                withContext(Dispatchers.IO) {
                    while (again.getAndSet(false)) applied += run()
                }
            } finally {
                running.set(false)
            }
            applied
        }
    }

    /** 書いた行数を返す (テスト・ログ用)。 */
    private suspend fun run(): Int {
        val account = accountId() ?: return 0
        if (prefs.getString(KEY_ACCOUNT, null) != account) {
            prefs.edit().putString(KEY_ACCOUNT, account).remove(KEY_CURSOR).remove(KEY_WATERMARK).apply()
        }
        var applied = 0
        try {
            // 設定を同期に載せる前から「配信参加も回収に含める」をオンにしていた端末の分。
            if (includeStream()) writeIncludeStreamMark(db.userMarkDao(), true, onlyIfAbsent = true)
            // 送る: 前回の印より後に書き換わった行 (多ければ 500 行ずつ)。受け取るのは応答と一緒に、
            // 多ければ page で続きを読む。送り残しがあれば読み終えてからもう 1 周。
            var watermark = prefs.getString(KEY_WATERMARK, null)
            var since = if (prefs.contains(KEY_CURSOR)) prefs.getLong(KEY_CURSOR, 0) else null
            var morePush = true
            outer@ while (morePush) {
                val rows = db.userMarkDao().getAll().map { it.toCanonicalRecord() }
                val plan = markSyncRowsToPush(rows, watermark)
                morePush = plan.more
                var page: String? = null
                var changes = plan.indices.map { rows[it.toInt()] }
                do {
                    val body = markSyncRequestJson(changes, since, page)
                    val res = markSyncParseResponse(post(body)) ?: break@outer
                    if (changes.isNotEmpty()) {
                        watermark = plan.watermark
                        prefs.edit().apply { if (watermark != null) putString(KEY_WATERMARK, watermark) }.apply()
                        changes = emptyList()
                    }
                    applied += applySynced(res.marks)
                    page = res.next
                    val cursor = res.cursor
                    if (page == null && cursor != null) {
                        since = cursor
                        prefs.edit().putLong(KEY_CURSOR, cursor).apply()
                    }
                } while (page != null)
            }
        } catch (e: Exception) {
            // 通信できない・ログインが切れた等。端末の記録はそのまま、次の機会にもう一度。
            Log.i(TAG, "mark sync skipped: ${e.message}")
        }
        if (applied > 0) {
            Log.i(TAG, "mark sync applied $applied rows")
            includeStreamMark(db.userMarkDao())?.boolValue?.let { if (it != includeStream()) onIncludeStream(it) }
        }
        return applied
    }

    /**
     * アカウントの同期で受け取った行を書く。書くかどうかは書き込みの中で今の行と比べて決める
     * (規則はコアの `markSyncRowsToApply`: 新しい方が勝つ)。同期の通信中に画面で付け外しした
     * 行を、通信の前に読んだ古い行と比べて上書きしないため。書いた行数を返す。
     * [remote] の kind は canonical (iOS 表記)。端末には Android の kind で書く。
     */
    suspend fun applySynced(remote: List<BackupUserMarkRecord>): Int {
        if (remote.isEmpty()) return 0
        return db.withTransaction {
            val dao = db.userMarkDao()
            val local = dao.getAll().map { it.toCanonicalRecord() }
            val rows = markSyncRowsToApply(local, remote).map { remote[it.toInt()].toAndroidMark() }
            dao.upsertAll(rows)
            rows.size
        }
    }

    companion object {
        private const val TAG = "UserMarkSync"
        const val PREFS_NAME = "user_mark_sync"
        private const val KEY_ACCOUNT = "account"
        private const val KEY_CURSOR = "cursor"
        private const val KEY_WATERMARK = "watermark"
        const val DEBOUNCE_MS = 3_000L
    }
}

// MARK: - kind の方言変換
//
// Android の user_marks.kind は担当 = `pick`・メモ = `memo`。アカウントに載せる名前は canonical
// (iOS 表記 `myPick` / `note`)。知らない kind は素通しする (次に書き戻すときそのまま戻る)。

/** kind の方言の変換はコア (`markSyncKindTo*`。バックアップと同じ表)。 */
internal fun kindToCanonical(androidKind: String): String = markSyncKindToCanonical(androidKind)

internal fun kindToAndroid(canonicalKind: String): String = markSyncKindToAndroid(canonicalKind)

private fun UserMark.toCanonicalRecord() =
    BackupUserMarkRecord(entityType, entityId, kindToCanonical(kind), boolValue, textValue, updatedAt)

private fun BackupUserMarkRecord.toAndroidMark() =
    UserMark(entityType, entityId, kindToAndroid(kind), boolValue, textValue, updatedAt)
