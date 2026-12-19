package com.fugaif.imaslivedb.ui.events

import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Chair
import androidx.compose.material.icons.filled.HighlightOff
import androidx.compose.material.icons.filled.LiveTv
import androidx.compose.material.icons.filled.Stadium
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import com.fugaif.imaslivedb.data.model.AttendanceType
import com.fugaif.imaslivedb.data.model.JstDay
import com.fugaif.imaslivedb.data.model.SetlistRow
import com.fugaif.imaslivedb.data.model.Show
import com.fugaif.imaslivedb.ui.designsystem.ImasQuiet
import com.fugaif.imaslivedb.ui.designsystem.ImasQuietAsk
import com.fugaif.imaslivedb.ui.designsystem.ImasQuietFootnote
import com.fugaif.imaslivedb.ui.designsystem.ImasQuietGroup
import com.fugaif.imaslivedb.ui.designsystem.ImasQuietMenuItem
import com.fugaif.imaslivedb.ui.designsystem.ImasQuietRecordCell
import com.fugaif.imaslivedb.ui.designsystem.ImasQuietSeatSheet
import com.fugaif.imaslivedb.ui.designsystem.ImasQuietSectionHeader
import com.fugaif.imaslivedb.ui.designsystem.ImasQuietSegment
import com.fugaif.imaslivedb.ui.designsystem.ImasQuietStepperRow
import uniffi.imas_core.SeenKind
import uniffi.imas_core.ShowCollectionRecord
import uniffi.imas_core.glowstickHeading
import uniffi.imas_core.glowstickKinds
import uniffi.imas_core.glowstickMaxPerKind
import uniffi.imas_core.glowstickQuickKind
import uniffi.imas_core.glowstickTotalLine
import uniffi.imas_core.seenCollectionLine
import uniffi.imas_core.seenTexts
import uniffi.imas_core.seenVenueAttendanceType

/**
 * 公演の画面の「参加レポ」タブが出すシートの状態 (iOS `ShowReportController` のうち画面が出すもの)。
 * 中身は一覧の行に分けて出すので、シートは画面の側 ([ShowReportPresentations]) が 1 回だけ付ける。
 */
@Stable
class ShowReportState {
    var seatSheet by mutableStateOf(false)
    var seatDraft by mutableStateOf("")
    /** 色ごとに本数を直す行 (null = 出していない)。 */
    var glowstickEdit by mutableStateOf<SetlistRow?>(null)

    fun openSeatSheet(current: String?) {
        seatDraft = current.orEmpty()
        seatSheet = true
    }
}

@Composable
fun rememberShowReportState(): ShowReportState = remember { ShowReportState() }

/** これからの公演か (予定の言い方にする)。今日の公演は「見た」の側。 */
private fun Show.isUpcomingForReport(): Boolean = date > JstDay.today()

/**
 * 「参加レポ」タブの中身 (一覧の行の並び)。iOS `ShowPageReportRows` と対。
 *
 * 記録する前: 「このライブを見ましたか？」と 2 つの答え。記録したあと: 見た記録と回収の 1 行 →
 * 折ったサイリウム (曲ごとの −／＋)。言葉も読み方もコア (`seenTexts` / `seenKind`)。
 */
internal fun LazyListScope.showReportTab(
    show: Show,
    setlist: List<SetlistRow>,
    marks: ShowMarks,
    collection: ShowCollectionRecord?,
    glowsticks: GlowstickState,
    viewModel: SetlistViewModel,
    report: ShowReportState
) {
    val texts = seenTexts(show.isUpcomingForReport())
    val seen = marks.seen

    if (seen != null) {
        item(key = "report_record") {
            ImasQuietGroup(Modifier.padding(top = ImasQuiet.recordTop)) {
                val openSeat = { report.openSeatSheet(marks.seat) }
                ImasQuietRecordCell(
                    title = if (seen == SeenKind.VENUE) texts.venue else texts.remote,
                    subtitle = marks.seat.takeIf { seen == SeenKind.VENUE },
                    actionTitle = texts.changeAction,
                    menu = buildList {
                        if (seen == SeenKind.VENUE) {
                            add(ImasQuietMenuItem(texts.editSeatAction, Icons.Filled.Chair, onClick = openSeat))
                            // 配信・LV があったかは Android の公演の行に無いので、形態はコアの既定 (配信) に任せる。
                            add(ImasQuietMenuItem(texts.switchToRemoteAction, Icons.Filled.LiveTv) { viewModel.recordRemote(null, null) })
                        } else {
                            add(ImasQuietMenuItem(texts.switchToVenueAction, Icons.Filled.Stadium, onClick = openSeat))
                        }
                        add(ImasQuietMenuItem(texts.clearAction, Icons.Filled.HighlightOff, isDestructive = true) { viewModel.clearRecord() })
                    }
                )
            }
        }
        val collectionLine = collection?.takeIf { it.attended }
            ?.let { seenCollectionLine(it.collectedSongs, it.firstCollectedSongs) }
        if (collectionLine != null) {
            item(key = "report_collection") {
                ImasQuietFootnote(collectionLine, Modifier.padding(top = ImasQuiet.captionGap))
            }
        }
    } else {
        item(key = "report_ask") {
            ImasQuietGroup(Modifier.padding(top = ImasQuiet.groupTop)) {
                ImasQuietAsk(
                    question = texts.question, first = texts.venue, second = texts.remote,
                    onFirst = { report.openSeatSheet(marks.seat) },
                    onSecond = { viewModel.recordRemote(null, null) }
                )
            }
        }
    }

    if (glowsticks.records) {
        item(key = "report_glow_header") {
            ImasQuietSectionHeader(
                glowstickHeading(),
                Modifier.padding(top = ImasQuiet.sectionTop, bottom = ImasQuiet.groupTop),
                trailing = glowsticks.summary?.let { glowstickTotalLine(it.tally.total, it.songCount) }
            )
        }
        val quick = glowstickQuickKind().let { key -> glowstickKinds().firstOrNull { it.key == key } }
        val maxPerKind = glowstickMaxPerKind().toInt()
        itemsIndexed(setlist, key = { _, item -> "report_glow_${item.id}" }) { index, item ->
            val counts = glowsticks.byItemId[item.id].orEmpty()
            val quickCount = counts.firstOrNull { it.kind.key == quick?.key }?.count?.toInt() ?: 0
            val edit = { report.glowstickEdit = item }
            ImasQuietSegment(
                isFirst = index == 0, isLast = index == setlist.lastIndex,
                dividerInset = if (index > 0) ImasQuiet.noInset else null
            ) {
                ImasQuietStepperRow(
                    number = "${index + 1}",
                    title = item.songTitle,
                    count = counts.sumOf { it.count.toInt() },
                    // 数字の色は、いちばん多く折った色 (記録が無ければ押して足す色)。
                    rgb = counts.maxByOrNull { it.count }?.kind?.rgb ?: quick?.rgb ?: 0u,
                    isAtMax = quickCount >= maxPerKind,
                    onMinus = {
                        // 押して足す色 (UO) が無く別の色だけなら、色ごとのシートで直す。
                        if (quick != null && quickCount > 0) viewModel.addQuickGlowstick(item.id, -1) else edit()
                    },
                    onPlus = { if (quick != null) viewModel.addQuickGlowstick(item.id, 1) },
                    onLongPress = edit
                )
            }
        }
    }

    item(key = "report_tail") { Spacer(Modifier.height(ImasQuiet.tail)) }
}

/** 「参加レポ」タブが出すシート (画面に 1 回だけ置く)。iOS `ShowReportPresentations` と対。 */
@Composable
internal fun ShowReportPresentations(
    show: Show,
    marks: ShowMarks,
    glowsticks: GlowstickState,
    viewModel: SetlistViewModel,
    report: ShowReportState
) {
    if (report.seatSheet) {
        val texts = seenTexts(show.isUpcomingForReport())
        val venue = AttendanceType.from(seenVenueAttendanceType()) ?: AttendanceType.LIVE
        // 会場の記録がまだ無ければ記録ごと、あれば座席だけ直す。
        val needsRecord = venue !in marks.attendance
        ImasQuietSeatSheet(
            title = texts.seatTitle, cancelTitle = texts.cancelAction,
            fieldLabel = texts.seatLabel, help = texts.seatHelp, submitTitle = texts.recordAction,
            seat = report.seatDraft,
            onSeatChange = { report.seatDraft = it },
            onCancel = { report.seatSheet = false },
            onSubmit = {
                val close = { report.seatSheet = false }
                if (needsRecord) viewModel.recordVenue(report.seatDraft, close) else viewModel.saveSeat(report.seatDraft, close)
            }
        )
    }
    report.glowstickEdit?.let { item ->
        GlowstickEditSheet(
            songTitle = item.songTitle,
            current = glowsticks.byItemId[item.id].orEmpty(),
            onSave = { counts -> viewModel.setGlowsticks(item.id, counts) { report.glowstickEdit = null } },
            onDismiss = { report.glowstickEdit = null }
        )
    }
}
