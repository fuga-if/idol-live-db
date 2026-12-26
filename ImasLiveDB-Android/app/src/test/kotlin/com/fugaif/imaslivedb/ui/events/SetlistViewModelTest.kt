package com.fugaif.imaslivedb.ui.events

import android.app.Application
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.ViewModelStore
import androidx.lifecycle.viewmodel.MutableCreationExtras
import com.fugaif.imaslivedb.data.model.AttendanceType
import com.fugaif.imaslivedb.data.model.UserMark
import com.fugaif.imaslivedb.di.AppModule
import kotlinx.coroutines.delay
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import uniffi.imas_core.setlistDisplayModes

/** 公演のセトリ画面の [SetlistViewModel]。 */
@RunWith(RobolectricTestRunner::class)
class SetlistViewModelTest {

    private val app: Application = RuntimeEnvironment.getApplication()

    /** 「会場で見た」を押した直後に画面 (ViewModel) が破棄されても、書き込みは最後まで入る。 */
    @Test
    fun seenRecordIsSavedEvenAfterTheScreenGoesAway() = runBlocking {
        val showId = "sh_test_seen"
        val marks = AppModule.from(app).userMarkRepository
        val store = ViewModelStore()

        viewModel(store, showId).recordVenue("アリーナ A1")
        store.clear()

        withTimeout(10_000) {
            while (!marks.isOn(UserMark.SHOW, showId, UserMark.ATTENDED)) delay(20)
        }
        assertEquals(listOf(AttendanceType.LIVE), marks.attendedTypes(UserMark.SHOW, showId))
    }

    /** 「配信・LVで見た」に替えると現地が外れ、取り消すと参加も視聴済みも外れる (座席は残す)。 */
    @Test
    fun switchingToRemoteDropsVenueAndClearingRemovesTheRecord() = runBlocking {
        val showId = "sh_test_switch"
        val marks = AppModule.from(app).userMarkRepository
        val vm = viewModel(ViewModelStore(), showId)
        marks.setAttendance(UserMark.SHOW, showId, AttendanceType.LIVE, true)
        marks.setSeat(UserMark.SHOW, showId, "2F 3列")
        marks.setOn(UserMark.SHOW, showId, UserMark.WATCHED, true)

        vm.recordRemote(null, null)
        withTimeout(10_000) {
            while (marks.attendedTypes(UserMark.SHOW, showId) != listOf(AttendanceType.STREAM)) delay(20)
        }

        vm.clearRecord()
        withTimeout(10_000) {
            while (marks.isOn(UserMark.SHOW, showId, UserMark.ATTENDED) || marks.isOn(UserMark.SHOW, showId, UserMark.WATCHED)) delay(20)
        }
        assertEquals("2F 3列", marks.seat(UserMark.SHOW, showId))
    }

    /** 表示の詳しさは端末に残り、次に開いた公演でも同じ見方になる。 */
    @Test
    fun displayModeCarriesOverToTheNextShow() {
        val options = setlistDisplayModes()
        val first = viewModel(ViewModelStore(), "sh_test_first")
        val chosen = options.first { it.mode != first.displayMode.value }

        first.setDisplayMode(chosen)

        assertEquals(chosen.mode, first.displayMode.value)
        assertEquals(chosen.mode, viewModel(ViewModelStore(), "sh_test_next").displayMode.value)
    }

    private fun viewModel(store: ViewModelStore, showId: String): SetlistViewModel {
        val extras = MutableCreationExtras().apply {
            set(ViewModelProvider.AndroidViewModelFactory.APPLICATION_KEY, app)
        }
        return ViewModelProvider(store, SetlistViewModel.factory(showId), extras)[showId, SetlistViewModel::class.java]
    }
}
