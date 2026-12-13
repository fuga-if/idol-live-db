package com.fugaif.imaslivedb.ui.events

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.sp
import com.fugaif.imaslivedb.data.local.localWrite
import com.fugaif.imaslivedb.data.model.JstDay
import com.fugaif.imaslivedb.data.model.Show
import com.fugaif.imaslivedb.data.model.UserMark
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.ui.designsystem.ImasFormBackdrop
import com.fugaif.imaslivedb.ui.designsystem.ImasListSection
import com.fugaif.imaslivedb.ui.designsystem.ImasRowTrailing
import com.fugaif.imaslivedb.ui.designsystem.ImasSelectableRow
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasType
import kotlinx.coroutines.launch
import uniffi.imas_core.viewingMarksOffered

private const val WATCHED_FOOTER = "アーカイブ配信・円盤・レンタルなど、見た手段は問いません。参加とは別の記録で、回収率には数えません。"

/**
 * ライブの「視聴」を公演 (show) 単位で付け外しするシート。iOS `EventWatchedSheet` の移植。
 * 参加 ([EventAttendanceSheet]) とは別の印 (`kind = watched`) で、回収には数えない。
 * 始まっていない公演は出さない (規則はコア `viewingMarksOffered`)。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun EventWatchedSheet(
    shows: List<Show>,
    seed: String? = null,
    brand: String? = null,
    onDismiss: () -> Unit,
    onChange: () -> Unit
) {
    val context = LocalContext.current
    val marks = remember { AppModule.from(context).userMarkRepository }
    val scope = rememberCoroutineScope()
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    val offered = remember(shows) {
        val today = JstDay.today()
        shows.filter { viewingMarksOffered(listOf(it.date), today) }
    }

    var watched by remember { mutableStateOf<Set<String>>(emptySet()) }
    suspend fun reload() { watched = marks.watchedShowIds(shows.map { it.id }) }
    LaunchedEffect(shows) { reload() }

    val allWatched = offered.isNotEmpty() && offered.all { it.id in watched }

    fun set(ids: List<String>, on: Boolean) {
        scope.launch {
            localWrite("視聴の記録") { ids.forEach { marks.setOn(UserMark.SHOW, it, UserMark.WATCHED, on) } }
            reload()
            onChange()
        }
    }

    ModalBottomSheet(onDismissRequest = onDismiss, sheetState = sheetState, containerColor = DS.bg) {
        ImasFormBackdrop(Modifier.fillMaxWidth().fillMaxHeight(0.92f)) {
            Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState())) {
                Text(
                    "視聴した公演",
                    style = ImasType.heading(17.sp, FontWeight.Bold),
                    color = DS.ink,
                    modifier = Modifier.padding(horizontal = DS.Space.rowH, vertical = DS.Space.gap)
                )
                if (offered.size > 1) {
                    ImasListSection(footer = WATCHED_FOOTER) {
                        ImasSelectableRow(
                            title = "全公演を視聴済みにする",
                            trailing = ImasRowTrailing.Value("${offered.size}公演"),
                            isSelected = allWatched,
                            seed = seed,
                            brand = brand,
                            onClick = { set(offered.map { it.id }, !allWatched) }
                        )
                    }
                }
                ImasListSection(
                    title = if (offered.size > 1) "公演ごとに選ぶ" else null,
                    footer = if (offered.size > 1) null else WATCHED_FOOTER
                ) {
                    offered.forEach { show ->
                        val on = show.id in watched
                        ImasSelectableRow(
                            title = show.name,
                            subtitle = listOfNotNull(show.date.takeIf { it.isNotBlank() }, show.venue?.takeIf { it.isNotBlank() })
                                .joinToString(" ・ ").ifEmpty { null },
                            isSelected = on,
                            seed = seed,
                            brand = brand,
                            onClick = { set(listOf(show.id), !on) }
                        )
                    }
                }
            }
        }
    }
}
