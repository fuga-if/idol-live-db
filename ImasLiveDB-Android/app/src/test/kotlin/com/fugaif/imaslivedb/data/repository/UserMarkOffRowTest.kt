package com.fugaif.imaslivedb.data.repository

import androidx.room.Room
import com.fugaif.imaslivedb.data.db.AppDatabase
import com.fugaif.imaslivedb.data.model.UserMark
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment

/**
 * 外したときは行を消さず「外した行」(bool false・文字なし・今の時刻) にする。
 * この行が「外した」をアカウントの同期でほかの端末・Web に運ぶ。読む側は付いていない扱い。
 */
@RunWith(RobolectricTestRunner::class)
class UserMarkOffRowTest {

    private lateinit var db: AppDatabase
    private lateinit var marks: UserMarkRepository
    private var changed = 0

    @Before
    fun setUp() {
        db = Room.inMemoryDatabaseBuilder(RuntimeEnvironment.getApplication(), AppDatabase::class.java)
            .allowMainThreadQueries()
            .build()
        marks = UserMarkRepository(db, onMarksChanged = { changed++ })
    }

    @After
    fun tearDown() {
        db.close()
    }

    @Test
    fun toggleOffKeepsAnOffRowAndIsOnIsFalse() = runBlocking {
        assertTrue(marks.toggle(UserMark.SONG, "s1", UserMark.FAVORITE))
        val onAt = db.userMarkDao().mark(UserMark.SONG, "s1", UserMark.FAVORITE)!!.updatedAt

        Thread.sleep(2)
        assertFalse(marks.toggle(UserMark.SONG, "s1", UserMark.FAVORITE))

        val row = db.userMarkDao().mark(UserMark.SONG, "s1", UserMark.FAVORITE)
        assertNotNull(row)
        assertFalse(row!!.boolValue)
        assertNull(row.textValue)
        assertTrue(row.updatedAt > onAt)
        assertFalse(marks.isOn(UserMark.SONG, "s1", UserMark.FAVORITE))
        assertEquals(emptySet<String>(), marks.favoriteSongIds())
        assertEquals(emptyMap<String, String>(), marks.favoriteSongTimes())
        assertEquals(2, changed)
    }

    @Test
    fun clearedTextMarksAreOffRowsAndReadAsAbsent() = runBlocking {
        marks.setNote(UserMark.SONG, "s1", "メモ")
        marks.setSeat(UserMark.SHOW, "sh1", "A3")
        marks.setMastery("s1", 3.toUByte())
        marks.setAttendance(UserMark.SHOW, "sh1", com.fugaif.imaslivedb.data.model.AttendanceType.LIVE, true)

        marks.setNote(UserMark.SONG, "s1", " ")
        marks.setSeat(UserMark.SHOW, "sh1", null)
        marks.setMastery("s1", 0.toUByte())
        marks.clearAttendance(UserMark.SHOW, "sh1")

        assertNull(marks.note(UserMark.SONG, "s1"))
        assertNull(marks.seat(UserMark.SHOW, "sh1"))
        assertEquals(emptyMap<String, UByte>(), marks.masteryLevels())
        assertEquals(emptySet<String>(), marks.notedIds(UserMark.SONG))
        assertNull(marks.attendanceText(UserMark.SHOW, "sh1"))
        assertEquals(emptySet<String>(), marks.attendedShowIds(listOf("sh1")))
        assertEquals(emptyList<UserMarkRepository.AttendedShow>(), marks.attendedShowMarks())
        // 行は残っている (外したことを運ぶため)。
        assertEquals(4, db.userMarkDao().getAll().size)
    }

    @Test
    fun turningOffAnAbsentMarkWritesNothing() = runBlocking {
        marks.setNote(UserMark.SONG, "none", null)
        marks.clearAttendance(UserMark.SHOW, "none")
        assertEquals(0, db.userMarkDao().getAll().size)
    }
}
