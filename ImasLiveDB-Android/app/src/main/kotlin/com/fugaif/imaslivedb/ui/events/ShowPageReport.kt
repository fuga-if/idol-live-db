package com.fugaif.imaslivedb.ui.events

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalUriHandler
import com.fugaif.imaslivedb.data.community.NoteApi
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.ui.components.CommunityLoginPromptDialog
import com.fugaif.imaslivedb.ui.designsystem.ImasCompletionAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasQuietMoreCell
import com.fugaif.imaslivedb.ui.designsystem.ImasQuietNoteCard
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbar
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbarKind
import com.fugaif.imaslivedb.ui.designsystem.imasQuietDivider
import com.fugaif.imaslivedb.ui.designsystem.ImasErrorAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasFullScreenDialog
import com.fugaif.imaslivedb.ui.designsystem.ImasQuietNavCell
import com.fugaif.imaslivedb.ui.notes.NOTE_KIND_REPORT
import com.fugaif.imaslivedb.ui.notes.NoteData
import com.fugaif.imaslivedb.ui.notes.NoteEditorRequest
import com.fugaif.imaslivedb.ui.notes.NoteReportSheet
import com.fugaif.imaslivedb.ui.notes.NoteWritingScreen
import com.fugaif.imaslivedb.ui.theme.DS
import uniffi.imas_core.noteModerationTexts
import uniffi.imas_core.noteWebUrlFor
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.Notes
import androidx.compose.material.icons.filled.Chair
import androidx.compose.material.icons.filled.HighlightOff
import androidx.compose.material.icons.filled.LiveTv
import androidx.compose.material.icons.filled.Stadium
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Stable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import com.fugaif.imaslivedb.data.model.AttendanceType
import com.fugaif.imaslivedb.data.model.JstDay
import com.fugaif.imaslivedb.data.model.SetlistRow
import com.fugaif.imaslivedb.data.model.Show
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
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

    // 参戦レポ (ブログ)。
    /** ほかの人の、この公演の参戦レポ (新しい順)。 */
    var others by mutableStateOf<List<NoteApi.Item>>(emptyList())
    /** 自分が公開した、この公演の参戦レポ。 */
    var mine by mutableStateOf<NoteApi.Item?>(null)
    /** 自分の、この公演の参戦レポの下書き (公開したものの書き直しも含む)。 */
    var draft by mutableStateOf<NoteApi.DraftItem?>(null)
    /** この公演に参戦レポを書けるか (開催済みでセトリがある。規則はコアの `noteReportableShowIds`)。 */
    var reportable by mutableStateOf(false)
    /** 書く画面 (null = 出していない)。 */
    var editing by mutableStateOf<NoteEditorRequest?>(null)
    var errorMessage by mutableStateOf<String?>(null)
    /** 読み直しの鍵 (公開した・下書きを残した・ログインした)。 */
    var reloadToken by mutableIntStateOf(0)
    /** ログインしたら続けて書く画面を開く。 */
    var writesAfterLogin by mutableStateOf(false)
    /** 通報するレポ (null = 出していない)。 */
    var reporting by mutableStateOf<NoteApi.Item?>(null)
    var showsReported by mutableStateOf(false)
    var showsAll by mutableStateOf(false)
    var showLogin by mutableStateOf(false)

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
    report: ShowReportState,
    /** 参戦レポを書く・直す。 */
    onWrite: () -> Unit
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

    // 自分の参戦レポ。今のブログの書く画面を、種類「参戦レポ」とこの公演を選んだ状態で開く。
    if (seen != null && report.reportable) {
        item(key = "report_mine") {
            Column {
                ImasQuietSectionHeader(L10n.Events.reportMine.resolve(), Modifier.padding(top = ImasQuiet.sectionTop, bottom = ImasQuiet.groupTop))
                ImasQuietGroup {
                    val mine = report.mine
                    if (mine != null) {
                        val uriHandler = LocalUriHandler.current
                        ImasQuietNoteCard(
                            title = mine.title, preview = mine.preview, meta = noteMeta(mine),
                            modifier = Modifier.clickable(onClickLabel = L10n.Events.reportReadNoteA11y.resolve()) {
                                runCatching { uriHandler.openUri(noteWebUrlFor(mine.id)) }
                            }
                        )
                        ImasQuietMoreCell(L10n.Events.reportEdit.resolve(), onClick = onWrite, modifier = Modifier.imasQuietDivider())
                    } else {
                        ImasQuietNavCell(L10n.Events.reportWrite.resolve(), onClick = onWrite, icon = Icons.AutoMirrored.Filled.Notes)
                    }
                }
            }
        }
    }

    if (report.others.isNotEmpty()) {
        item(key = "report_others") {
            Column {
                ImasQuietSectionHeader(
                    L10n.Events.reportOthers.resolve(),
                    Modifier.padding(top = ImasQuiet.sectionTop, bottom = ImasQuiet.groupTop),
                    trailing = L10n.Events.count(count = report.others.size).resolve()
                )
                ImasQuietGroup {
                    report.others.take(REPORT_PREVIEW_COUNT).forEachIndexed { index, note ->
                        ShowReportNoteCard(note, report, Modifier.imasQuietDivider(if (index > 0) ImasQuiet.noInset else null))
                    }
                    ImasQuietMoreCell(L10n.Events.reportShowAll.resolve(), onClick = { report.showsAll = true }, modifier = Modifier.imasQuietDivider())
                }
            }
        }
    }

    item(key = "report_tail") { Spacer(Modifier.height(ImasQuiet.tail)) }
}

/** 「みんなの参戦レポ」にそのまま並べる数 (残りは「すべて見る」)。 */
private const val REPORT_PREVIEW_COUNT = 3

/** 参戦レポ 1 件。押すとブログを読む (今のブログと同じく Web のページ)。長押しで通報。 */
@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun ShowReportNoteCard(note: NoteApi.Item, report: ShowReportState, modifier: Modifier = Modifier) {
    val uriHandler = LocalUriHandler.current
    val context = LocalContext.current
    val texts = remember { noteModerationTexts() }
    ImasQuietNoteCard(
        title = note.title,
        preview = note.preview,
        meta = noteMeta(note),
        modifier = modifier.combinedClickable(
            onClickLabel = L10n.Events.reportReadNoteA11y.resolve(),
            onLongClickLabel = texts.reportAction,
            onClick = { runCatching { uriHandler.openUri(noteWebUrlFor(note.id)) } },
            onLongClick = {
                if (AppModule.from(context).authService.state.value.isSignedIn) report.reporting = note else report.showLogin = true
            }
        )
    )
}

/** ♥ を絵文字 (赤いハート) でなく文字として出す (字形の指定を添える)。 */
private const val HEART = "\u2665\uFE0E"

/** 「あお・11/8・♥ 24」。 */
private fun noteMeta(note: NoteApi.Item): String {
    val day = note.publishedAt.take(10).split("-")
    val date = if (day.size == 3) "${day[1].toIntOrNull() ?: 0}/${day[2].toIntOrNull() ?: 0}" else ""
    return listOf(note.author.name, date, "$HEART ${note.likeCount}").filter { it.isNotEmpty() }.joinToString("・")
}

/** この公演の参戦レポを読む (`/notes/refs/show/:id` を種類 report に絞る)。 */
@Composable
internal fun ShowReportNotesLoader(showId: String, report: ShowReportState) {
    val context = LocalContext.current
    val module = remember { AppModule.from(context) }
    val auth by module.authService.state.collectAsState()
    LaunchedEffect(showId) {
        report.others = emptyList()
        report.mine = null
        report.draft = null
        report.reportable = false
    }
    LaunchedEffect(showId, auth.isSignedIn, report.reloadToken) {
        val api = module.noteApi
        report.reportable = showId in NoteData.reportable(module, listOf(showId))
        var myNotes = emptyList<NoteApi.Item>()
        if (auth.isSignedIn) {
            myNotes = runCatching { api.mine() }.getOrDefault(emptyList())
            val drafts = runCatching { api.drafts() }.getOrDefault(emptyList())
            val mineHere = myNotes.firstOrNull { it.kind == NOTE_KIND_REPORT && showId in it.showIds }
            report.mine = mineHere
            report.draft = drafts.firstOrNull {
                it.kind == NOTE_KIND_REPORT && showId in it.showIds && (it.noteId == null || it.noteId == mineHere?.id)
            }
        } else {
            report.mine = null
            report.draft = null
        }
        val refs = runCatching { api.refs("show", showId) }.getOrDefault(emptyList())
        val myIds = myNotes.map { it.id }.toSet()
        report.others = refs.filter { it.kind == NOTE_KIND_REPORT && it.id !in myIds }
        // ログインして初めて自分の下書き・公開済みが分かるので、読んでから書く画面を開く。
        if (report.writesAfterLogin && auth.isSignedIn) {
            report.writesAfterLogin = false
            report.startWriting(module, showId)
        }
    }
}

/**
 * 今のブログの書く画面を、種類「参戦レポ」とこの公演を選んだ状態で開く。
 * 下書きがあれば下書きから、公開済みなら書き直しで開く。未ログインならログインの案内。
 */
internal suspend fun ShowReportState.startWriting(module: AppModule, showId: String) {
    if (!module.authService.state.value.isSignedIn) {
        writesAfterLogin = true
        showLogin = true
        return
    }
    val api = module.noteApi
    try {
        val d = draft
        val m = mine
        editing = when {
            d != null -> api.draft(d.id).let { NoteEditorRequest(it.kind, it.title, it.markdown, it.showIds, it.noteId, it.id, it.updatedAt) }
            m != null -> api.note(m.id).let { NoteEditorRequest(it.kind, it.title, it.markdown, it.showIds, noteId = it.id) }
            else -> NoteEditorRequest(kind = NOTE_KIND_REPORT, showIds = listOf(showId))
        }
    } catch (e: NoteApi.Failure) {
        errorMessage = e.message
    }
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
    val texts = remember { noteModerationTexts() }
    report.reporting?.let { note ->
        NoteReportSheet(noteId = note.id, onDismiss = { report.reporting = null }, onReported = { report.showsReported = true })
    }
    ImasCompletionAlert(
        title = texts.reportTitle,
        message = texts.reported.takeIf { report.showsReported },
        onDismiss = { report.showsReported = false }
    )
    if (report.showLogin) {
        CommunityLoginPromptDialog(message = L10n.Events.reportSignInRequired.resolve(), onDismiss = { report.showLogin = false })
    }
    report.editing?.let { request ->
        ImasFullScreenDialog(onDismissRequest = { }) {
            NoteWritingScreen(
                request,
                onDismiss = { report.editing = null; report.reloadToken++ },
                onChange = { report.reloadToken++ }
            )
        }
    }
    ImasErrorAlert(message = report.errorMessage, onDismiss = { report.errorMessage = null }, title = L10n.Events.reportOpenFailed.resolve())
    if (report.showsAll) ShowReportListSheet(report)
    report.glowstickEdit?.let { item ->
        GlowstickEditSheet(
            songTitle = item.songTitle,
            current = glowsticks.byItemId[item.id].orEmpty(),
            onSave = { counts -> viewModel.setGlowsticks(item.id, counts) { report.glowstickEdit = null } },
            onDismiss = { report.glowstickEdit = null }
        )
    }
}

/** この公演の参戦レポの全部 (「すべて見る」)。 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun ShowReportListSheet(report: ShowReportState) {
    val close = { report.showsAll = false }
    ModalBottomSheet(
        onDismissRequest = close,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = DS.bg
    ) {
        Column(Modifier.fillMaxWidth()) {
            ImasSheetToolbar(kind = ImasSheetToolbarKind.Read(onClose = close), title = L10n.Events.reportOthers.resolve())
            Column(Modifier.verticalScroll(rememberScrollState()).padding(vertical = DS.Space.screen)) {
                ImasQuietGroup {
                    report.others.forEachIndexed { index, note ->
                        ShowReportNoteCard(note, report, Modifier.imasQuietDivider(if (index > 0) ImasQuiet.noInset else null))
                    }
                }
            }
        }
    }
}
