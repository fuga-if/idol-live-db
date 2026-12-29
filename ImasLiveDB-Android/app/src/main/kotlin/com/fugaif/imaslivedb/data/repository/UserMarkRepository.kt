package com.fugaif.imaslivedb.data.repository

import com.fugaif.imaslivedb.data.db.AppDatabase
import com.fugaif.imaslivedb.data.model.AttendanceType
import com.fugaif.imaslivedb.data.model.Idol
import com.fugaif.imaslivedb.data.model.Song
import com.fugaif.imaslivedb.data.model.UserMark
import kotlinx.coroutines.flow.MutableSharedFlow
import kotlinx.coroutines.flow.SharedFlow
import kotlinx.coroutines.flow.asSharedFlow
import com.fugaif.imaslivedb.data.db.dao.UserMarkDao
import uniffi.imas_core.collectionIncludeStreamMark
import uniffi.imas_core.BackupUserMarkRecord
import uniffi.imas_core.backupMeaningfulMarkIndices
import uniffi.imas_core.markSyncStamp
import uniffi.imas_core.remapMasteryLevel
import uniffi.imas_core.ticketApplicationRaw
import uniffi.imas_core.ticketApplicationFromRaw
import uniffi.imas_core.TicketApplication
import uniffi.imas_core.attendanceSetType
import uniffi.imas_core.attendanceTypes
import uniffi.imas_core.GlowstickCount
import uniffi.imas_core.GlowstickMark
import uniffi.imas_core.glowstickAdd
import uniffi.imas_core.glowstickSet

/** 参加が付いた (取り消しではない) 直後の通知。iOS `.attendanceMarked` 通知と対。 */
data class AttendanceMarkedEvent(val showId: String, val type: AttendanceType)

/**
 * 担当/お気に入り等のユーザーマークを管理 (端末ローカル)。
 *
 * @param onSongFavoriteChanged 曲のお気に入りを付け外ししたときに呼ぶ (みんなの集計に送る。iOS と同じ)。
 * @param onAttendanceAdded 参加の形態を付けたとき (外したときは呼ばない) に呼ぶ。
 *   レビュー依頼の好機に数える (iOS `ReviewPrompt.noteMilestone()` と同じ位置)。
 */
class UserMarkRepository(
    private val db: AppDatabase,
    // onSongFavoriteChanged を最後に置く (テストが末尾ラムダで渡している)。
    private val onAttendanceAdded: () -> Unit = {},
    /** 記録を書き換えたあとに呼ぶ (アカウントの同期を少し待って送るため。iOS `scheduleBackup` の同期側と同じ位置)。 */
    private val onMarksChanged: () -> Unit = {},
    /** バックアップから行を戻したとき (戻した行は時刻が古いので、アカウントへは全部を送り直す)。 */
    private val onMarksRestored: () -> Unit = {},
    private val onSongFavoriteChanged: (songId: String, value: Boolean) -> Unit = { _, _ -> },
) {

    private val dao get() = db.userMarkDao()

    // 公演の参加シートの「全部現地」は公演の数だけ続けて流す。受け手がシートを出している
    // 間に溢れると tryEmit が黙って捨てる (2days の片方が聞かれなかった) ので、余裕を持たせる。
    private val _attendanceMarked = MutableSharedFlow<AttendanceMarkedEvent>(extraBufferCapacity = 64)

    /**
     * 参加登録の入口は複数ある (行のスワイプ / 公演の参加シート / セトリ画面) が、
     * どこから付けても [setAttendance] を必ず通るので、ここ 1 箇所に集めて流す。
     * 「チケット代を記録するか」の判断はここに持たせない (DB を引く判断なので、
     * 受け手 ([com.fugaif.imaslivedb.ui.ledger.TicketExpensePrompt]) に任せる)。
     */
    val attendanceMarked: SharedFlow<AttendanceMarkedEvent> = _attendanceMarked.asSharedFlow()

    suspend fun isOn(type: String, id: String, kind: String): Boolean = dao.isOn(type, id, kind)

    /** ON/OFF をトグルして新しい状態を返す。 */
    suspend fun toggle(type: String, id: String, kind: String): Boolean {
        val now = !dao.isOn(type, id, kind)
        if (now) {
            dao.upsert(UserMark(type, id, kind, true, null, stamp(type, id, kind)))
        } else {
            writeOff(type, id, kind)
        }
        onMarksChanged()
        if (type == UserMark.SONG && kind == UserMark.FAVORITE) onSongFavoriteChanged(id, now)
        return now
    }

    /**
     * 付いている参加形態 (語彙の順。未参加は空)。1 公演に複数付けられる (現地 + 配信)。
     * 読み方 (種別の無い旧データ = 現地 など) はコア ([attendanceTypes])。
     * 参加は公演 (show) 単位で持つのが正で、イベント単位のマークは旧データの互換のみ。
     */
    suspend fun attendedTypes(type: String, id: String): List<AttendanceType> {
        val text = attendanceText(type, id) ?: return emptyList()
        return attendanceTypes(text).mapNotNull { AttendanceType.from(it) }
    }

    /** 参加マークの保存値そのまま (コアに渡す経路用)。未参加は null、形態の無い旧データは空文字。 */
    suspend fun attendanceText(type: String, id: String): String? {
        if (!dao.isOn(type, id, UserMark.ATTENDED)) return null
        return dao.textValue(type, id, UserMark.ATTENDED) ?: ""
    }

    /**
     * 1 つの形態を付ける ([on]) / 外す。最後の 1 つを外すと参加マークごと外れる。
     * 付け外しの規則 (並び・区切り) はコア ([attendanceSetType])。
     */
    suspend fun setAttendance(type: String, id: String, value: AttendanceType, on: Boolean) {
        val attended = dao.isOn(type, id, UserMark.ATTENDED)
        val current = if (attended) dao.textValue(type, id, UserMark.ATTENDED) else null
        val text = attendanceSetType(current, attended, value.raw, on)
        writeAttendance(type, id, text, added = value.takeIf { on })
    }

    /** 参加を取り消す (形態をすべて外す)。 */
    suspend fun clearAttendance(type: String, id: String) = writeAttendance(type, id, null, added = null)

    private suspend fun writeAttendance(type: String, id: String, text: String?, added: AttendanceType?) {
        if (text == null) {
            writeOff(type, id, UserMark.ATTENDED)
        } else {
            dao.upsert(UserMark(type, id, UserMark.ATTENDED, true, text, stamp(type, id, UserMark.ATTENDED)))
        }
        onMarksChanged()
        // 参加ライブの登録は「一区切りついた瞬間」なのでレビュー依頼の好機に数える。
        // 取り消しは数えない (良い体験ではないので)。
        if (added != null) onAttendanceAdded()
        // 公演単位で付いたときだけ、いま付けた 1 つの形態を流す (現地に配信を足したなら配信の
        // チケット代を聞く)。取り消し・外しは対象外 (チケット代の確認は「付けた直後」の一度きり
        // でよい) — イベント単位の互換マークも対象外 (どの公演のチケットか特定できない)。
        if (added != null && type == UserMark.SHOW) {
            _attendanceMarked.tryEmit(AttendanceMarkedEvent(id, added))
        }
    }

    /**
     * メモ本文 (未入力は null)。空白だけの保存は「無い」と同じ扱いにする
     * (空文字が残ると UI の「メモあり」判定が立ちっぱなしになるため)。
     */
    suspend fun note(type: String, id: String): String? =
        dao.memo(type, id)?.takeIf { it.isNotBlank() }

    /** メモを保存する。null / 空白のみ なら外した行にして「メモなし」に戻す。 */
    suspend fun setNote(type: String, id: String, text: String?) =
        setText(type, id, UserMark.MEMO, text)

    /** 座席メモ (未入力は null)。 */
    suspend fun seat(type: String, id: String): String? =
        meaningful(listOfNotNull(dao.mark(type, id, SEAT))).firstOrNull()?.textValue?.takeIf { it.isNotBlank() }

    /** 座席メモを保存する。null / 空白のみ なら外した行にする。 */
    suspend fun setSeat(type: String, id: String, text: String?) =
        setText(type, id, SEAT, text)

    // ---- 習熟度 (段階) ----
    //
    // 保存するのは**序数だけ** (text_value に "1".."8")。ラベルはユーザーが設定で決めるので
    // 保存値に入れない (入れると「ラベルを直したら記録が迷子になる」が必ず起きる)。
    // 段数から導ける規則 (次の段 / 重み / 段数を変えたときの寄せ先) と群化・集計は
    // 共有コア (imas-core `domain/mastery.rs`) にある。ここは読み書きだけ。

    /** 全曲の習熟度。一覧の全行が読むので、行ごとに引かずまとめて 1 回。 */
    suspend fun masteryLevels(): Map<String, UByte> =
        meaningful(dao.marksOf(UserMark.SONG, UserMark.MASTERY))
            .mapNotNull { row ->
                val level = row.textValue?.toUByteOrNull() ?: return@mapNotNull null
                if (level > 0u) row.entityId to level else null
            }
            .toMap()

    /**
     * 習熟度の段数。超える値は最上段に丸めて書く (iOS `setMastery` と同じ)。
     * [includeStreamInCollection] と同じく、設定側 (AppPreferences) が読み込み時と変更時に押し込む
     * (data → ui の依存を作らない)。押し込まれるまでは丸めない。
     */
    @Volatile var masterySteps: UByte = UByte.MAX_VALUE

    /** 1 曲の段階を決める。0 で未設定に戻す (外した行にする)。 */
    suspend fun setMastery(songId: String, level: UByte) {
        val clamped = minOf(level, masterySteps)
        setText(UserMark.SONG, songId, UserMark.MASTERY,
                if (clamped.toInt() == 0) null else clamped.toString())
    }

    /** まとめて決める。1 曲ずつ書くのと同じ結果だが、呼び出し側の再読込を 1 回で済ませる。 */
    suspend fun setMastery(songIds: List<String>, level: UByte) {
        val clamped = minOf(level, masterySteps)
        val text = if (clamped.toInt() == 0) null else clamped.toString()
        songIds.forEach { setText(UserMark.SONG, it, UserMark.MASTERY, text) }
    }

    /** 段数を [newSteps] に減らしたとき、上の段から寄せられる曲の数。 */
    suspend fun masteryCountAbove(newSteps: UByte): Int =
        masteryLevels().values.count { it > newSteps }

    /**
     * 段を減らしたぶんを 1 つ下へ寄せる (記録は消さない)。寄せ先の規則はコア (`remapMasteryLevel`)。
     * 増やすとき・同数のときは何もしない。
     */
    suspend fun remapMastery(oldSteps: UByte, newSteps: UByte) {
        if (newSteps >= oldSteps) return
        masteryLevels().forEach { (songId, level) ->
            val moved = remapMasteryLevel(level, oldSteps, newSteps)
            if (moved != level) {
                setText(UserMark.SONG, songId, UserMark.MASTERY,
                        if (moved.toInt() == 0) null else moved.toString())
            }
        }
    }

    /**
     * 読む価値のあるマークだけに絞る (bool が true か、文字に空白以外がある)。
     *
     * iOS は習熟度・座席・メモを `bool_value = false` のまま文字に値を入れて保存し、
     * その行はバックアップでそのまま Android に入る。`bool_value = 1` で絞ると iOS から
     * 持ってきた値が読めない。規則はコア (`backup_meaningful_mark_indices`) が持つ。
     */
    private fun meaningful(marks: List<UserMark>): List<UserMark> {
        if (marks.isEmpty()) return marks
        val records = marks.map {
            BackupUserMarkRecord(it.entityType, it.entityId, it.kind, it.boolValue, it.textValue, it.updatedAt)
        }
        return backupMeaningfulMarkIndices(records).map { marks[it.toInt()] }
    }

    /**
     * text_value を持つマークの共通の書き込み口。
     *
     * `bool_value` は true で入れる (iOS は false で入れるが、読む側はどちらも読める)。
     */
    private suspend fun setText(type: String, id: String, kind: String, text: String?) {
        val trimmed = text?.trim()
        if (trimmed.isNullOrEmpty()) {
            writeOff(type, id, kind)
        } else {
            dao.upsert(UserMark(type, id, kind, true, trimmed, stamp(type, id, kind)))
        }
        onMarksChanged()
    }

    /**
     * 外す。行は消さず、bool false・文字なし・今の時刻の行にする (iOS と同じ)。
     * この行が「外した」をほかの端末・Web に運ぶ (消すと、相手の側に付いたままの印が戻ってくる)。
     * 読む側は bool と文字で見るので、この行は付いていない扱い。元から行が無ければ何も書かない。
     */
    private suspend fun writeOff(type: String, id: String, kind: String) {
        if (dao.mark(type, id, kind) == null) return
        dao.upsert(UserMark(type, id, kind, false, null, stamp(type, id, kind)))
    }

    /**
     * 書き込みの updated_at。今 (ミリ秒 3 桁の UTC) だが、前の値より必ず後にする
     * (時計の遅れた端末で付け直しても、アカウントの同期で古い扱いにならないように。規則はコア)。
     */
    private suspend fun stamp(type: String, id: String, kind: String): String =
        markSyncStamp(dao.mark(type, id, kind)?.updatedAt)

    // ---- チケット受付への申込 ----

    /** 受付ごとの自分の申込の記録 (記録の無い受付は入らない)。保存値の解釈はコア。 */
    suspend fun ticketApplications(): Map<String, TicketApplication> =
        meaningful(dao.marksOf(UserMark.TICKET_SALE, UserMark.APPLICATION))
            .mapNotNull { row -> ticketApplicationFromRaw(row.textValue)?.let { row.entityId to it } }
            .toMap()

    /** 申込の記録を付ける。null で外す (外した行にする)。 */
    suspend fun setTicketApplication(saleId: String, application: TicketApplication?) =
        setText(UserMark.TICKET_SALE, saleId, UserMark.APPLICATION, application?.let { ticketApplicationRaw(it) })

    // ---- 折ったサイリウムの本数 (セトリ 1 行) ----

    /** 公演のセトリ行ごとの本数 (記録の無い行は入らない)。読み方はコア。 */
    suspend fun glowstickCounts(setlistItemIds: Collection<String>): Map<String, List<GlowstickCount>> {
        if (setlistItemIds.isEmpty()) return emptyMap()
        val ids = setlistItemIds.toSet()
        return dao.marksOf(UserMark.SETLIST_ITEM, UserMark.GLOWSTICKS)
            .filter { it.entityId in ids }
            .mapNotNull { row -> uniffi.imas_core.glowstickCounts(row.textValue).takeIf { it.isNotEmpty() }?.let { row.entityId to it } }
            .toMap()
    }

    /** 1 色を [delta] 本動かす (0 本より下にはしない・上限はコア)。最後の 1 本を引くと外した行にする。 */
    suspend fun addGlowstick(setlistItemId: String, kind: String, delta: Int) {
        val current = dao.mark(UserMark.SETLIST_ITEM, setlistItemId, UserMark.GLOWSTICKS)?.textValue
        setText(UserMark.SETLIST_ITEM, setlistItemId, UserMark.GLOWSTICKS, glowstickAdd(current, kind, delta))
    }

    /** 1 色を [count] 本にする。 */
    suspend fun setGlowstick(setlistItemId: String, kind: String, count: Int) {
        val current = dao.mark(UserMark.SETLIST_ITEM, setlistItemId, UserMark.GLOWSTICKS)?.textValue
        setText(UserMark.SETLIST_ITEM, setlistItemId, UserMark.GLOWSTICKS,
            glowstickSet(current, kind, count.coerceAtLeast(0).toUInt()))
    }

    /** 記録ぜんぶ (コアの集計に 1 回で渡す形)。 */
    suspend fun glowstickMarks(): List<GlowstickMark> =
        dao.marksOf(UserMark.SETLIST_ITEM, UserMark.GLOWSTICKS)
            .filter { it.textValue != null }
            .sortedBy { it.entityId }
            .map { GlowstickMark(it.entityId, it.textValue) }

    /** その曲で「ここ好き」を付けた歌詞行の ID (本文は持たない)。 */
    suspend fun lyricLikes(songId: String): Set<String> =
        uniffi.imas_core.lyricLikesParse(dao.mark(UserMark.SONG, songId, UserMark.LYRIC_LIKES)?.textValue).toSet()

    /** 行の「ここ好き」を付け外しし、付いた後なら true を返す。並べ方・消し方はコア。 */
    suspend fun toggleLyricLike(songId: String, lineId: String): Boolean {
        val stored = dao.mark(UserMark.SONG, songId, UserMark.LYRIC_LIKES)?.textValue
        val next = uniffi.imas_core.lyricLikesToggle(stored, lineId)
        setText(UserMark.SONG, songId, UserMark.LYRIC_LIKES, next)
        return uniffi.imas_core.lyricLikesParse(next).contains(lineId)
    }

    /** ON/OFF を指定して書く (既にその状態なら何もしない)。 */
    suspend fun setOn(type: String, id: String, kind: String, on: Boolean) {
        if (dao.isOn(type, id, kind) == on) return
        if (on) dao.upsert(UserMark(type, id, kind, true, null, stamp(type, id, kind)))
        else writeOff(type, id, kind)
        onMarksChanged()
    }

    /** 与えた公演のうち視聴済みの印が付いているものの id (視聴は公演の印、参加とは別)。 */
    suspend fun watchedShowIds(showIds: List<String>): Set<String> =
        if (showIds.isEmpty()) emptySet()
        else dao.onIdsIn(UserMark.SHOW, UserMark.WATCHED, showIds).toSet()

    /** 与えた公演のうち参加マークが付いているものの id。 */
    suspend fun attendedShowIds(showIds: List<String>): Set<String> =
        if (showIds.isEmpty()) emptySet()
        else dao.onIdsIn(UserMark.SHOW, UserMark.ATTENDED, showIds).toSet()

    /** 参加を付けた公演の id と、付いている参加形態 (チャットに渡す記録の射影用)。 */
    data class AttendedShow(val showId: String, val types: List<AttendanceType>)

    suspend fun attendedShowMarks(): List<AttendedShow> =
        dao.attendedMarks(UserMark.SHOW, UserMark.ATTENDED).map { row ->
            AttendedShow(row.entityId, row.textValue?.let { text -> attendanceTypes(text).mapNotNull { AttendanceType.from(it) } }.orEmpty())
        }

    /** 担当アイドル一覧。 */
    suspend fun pickedIdols(): List<Idol> =
        db.songDao().let { _ -> fetchIdols(dao.idsFor(UserMark.IDOL, UserMark.PICK)) }

    /** 担当アイドルの ID (印を付けた新しい順)。P名刺の担当の並び (iOS `markedEntityIds(.idol, .myPick)`)。 */
    suspend fun pickedIdolIdList(): List<String> = dao.idsFor(UserMark.IDOL, UserMark.PICK)

    /** 担当アイドルの ID セット (回収ダッシュボードの担当スコープ絞り込み用)。 */
    suspend fun pickedIdolIds(): Set<String> = dao.idsFor(UserMark.IDOL, UserMark.PICK).toSet()

    /** お気に入りアイドルの ID セット。 */
    suspend fun favoriteIdolIds(): Set<String> = dao.idsFor(UserMark.IDOL, UserMark.FAVORITE).toSet()

    /** メモがあるアイドルの ID セット。 */
    suspend fun notedIdolIds(): Set<String> = notedIds(UserMark.IDOL)

    /** メモがあるエンティティの ID セット (「メモあり」の印と絞り込み)。 */
    suspend fun notedIds(type: String): Set<String> =
        meaningful(dao.marksOf(type, UserMark.MEMO)).mapTo(mutableSetOf()) { it.entityId }

    /**
     * 回収に配信参加も含めるか (既定 = 現地参加のみ)。地方勢など配信中心の人向けの設定。
     *
     * 設定の保存先 ([com.fugaif.imaslivedb.ui.theme.AppPreferences]) は Context を要るので、
     * リポジトリから読みに行かず**押し込んでもらう**。逆向き (data → ui) の依存を作らずに
     * 済ませるための向きで、押し込みは設定の読み込み時と変更時の 2 箇所。
     *
     * 実体は [CollectionPreferences] (回収の判定に絡む [SongRepository] / [EventRepository]
     * とも共有するため、このリポジトリのインスタンスには閉じ込めていない)。
     */
    var includeStreamInCollection: Boolean
        get() = CollectionPreferences.includeStream
        set(value) { CollectionPreferences.includeStream = value }

    /**
     * 「配信参加も回収に含める」の設定を記録の行に写す。アカウントの同期に載せて、ほかの端末と Web で
     * 同じ数にするため (設定の実体は端末の設定のまま)。値が同じなら書かない。iOS `saveCollectionIncludeStreamMark` と対。
     */
    suspend fun saveIncludeStreamMark(on: Boolean) {
        if (writeIncludeStreamMark(dao, on)) onMarksChanged()
    }

    /** お気に入りアイドル一覧。 */
    suspend fun favoriteIdols(): List<Idol> =
        fetchIdols(dao.idsFor(UserMark.IDOL, UserMark.FAVORITE))

    /** お気に入り曲一覧。 */
    suspend fun favoriteSongs(): List<Song> =
        db.songDao().let { sdao ->
            val ids = dao.idsFor(UserMark.SONG, UserMark.FAVORITE)
            ids.mapNotNull { sdao.fetchSong(it) }
        }

    /** お気に入り曲の ID (印を付けた新しい順)。P名刺の好きな曲の候補 (iOS `markedEntityIds(.song, .favorite)`)。 */
    suspend fun favoriteSongIdList(): List<String> = dao.idsFor(UserMark.SONG, UserMark.FAVORITE)

    /** お気に入りの曲と、お気に入りに付けた時刻 (ISO 8601)。 */
    suspend fun favoriteSongTimes(): Map<String, String> =
        dao.markedTimes(UserMark.SONG, UserMark.FAVORITE).associate { it.entityId to it.updatedAt }

    /** お気に入り曲 ID セット (曲一覧行アイコン/絞り込み用の軽量版)。 */
    suspend fun favoriteSongIds(): Set<String> = dao.idsFor(UserMark.SONG, UserMark.FAVORITE).toSet()

    /** カード所持 (KAMISABI 等) をマークした曲 ID セット。曲詳細のコンプ率計算用。 */
    suspend fun ownedReleaseIds(): Set<String> = dao.idsFor(UserMark.RELEASE, UserMark.OWNED).toSet()

    /** お気に入りのライブ (イベント)。P履歴書の「思い出の公演」の既定に使う。 */
    suspend fun favoriteEventIds(): Set<String> = dao.idsFor(UserMark.EVENT, UserMark.FAVORITE).toSet()

    /** 参加 (予定を含む) の印を付けたライブ (公演ごとでなくライブ全体に付けたもの)。 */
    suspend fun attendedEventIds(): Set<String> = dao.idsFor(UserMark.EVENT, UserMark.ATTENDED).toSet()

    suspend fun ownedSongIds(): Set<String> = dao.idsFor(UserMark.SONG, UserMark.OWNED).toSet()

    private suspend fun fetchIdols(ids: List<String>): List<Idol> {
        val idao = db.idolDao()
        return ids.mapNotNull { idao.fetchIdol(it) }
    }

    /** バックアップエクスポート用の全件取得。 */
    suspend fun getAll(): List<UserMark> = dao.getAll()

    /**
     * バックアップからの復元 (非破壊): ローカルに無い (entityType, entityId, kind) の組だけ追加する。
     * 既存のマークは一切上書きしない。
     */
    suspend fun restoreIfAbsent(marks: List<UserMark>): Int {
        val existingKeys = dao.getAll().map { Triple(it.entityType, it.entityId, it.kind) }.toSet()
        val toInsert = marks.filter { Triple(it.entityType, it.entityId, it.kind) !in existingKeys }
        if (toInsert.isNotEmpty()) {
            dao.insertAll(toInsert)
            onMarksRestored()
        }
        return toInsert.size
    }

    companion object {
        /**
         * 座席メモの kind (iOS `UserMarkKind.seat` と同じ生値)。
         *
         * `UserMark` の定数群には無いので、ここをマークの意味の持ち主として正本にする。
         * 画面側で "seat" を直接書かないこと (綴りがズレると別のマークになる)。
         */
        const val SEAT = "seat"
    }
}

data class AttendedEventTypeSets(
    val live: Set<String>,
    val stream: Set<String>,
    val liveViewing: Set<String>
)

/** 設定の行の鍵 (コアの `collectionIncludeStreamMark`)。 */
internal suspend fun includeStreamMark(dao: UserMarkDao): UserMark? {
    val key = collectionIncludeStreamMark(true, null)
    return dao.mark(key.entityType, key.entityId, key.kind)
}

/** 設定の行を書く。書いたら true。[onlyIfAbsent] なら、行が無いときだけ。 */
internal suspend fun writeIncludeStreamMark(dao: UserMarkDao, on: Boolean, onlyIfAbsent: Boolean = false): Boolean {
    val current = includeStreamMark(dao)
    if (current?.boolValue == on || (onlyIfAbsent && current != null)) return false
    val r = collectionIncludeStreamMark(on, current?.updatedAt)
    dao.upsert(UserMark(r.entityType, r.entityId, r.kind, r.boolValue, r.textValue, r.updatedAt))
    return true
}
