package com.fugaif.imaslivedb.ui.components

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Cancel
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.ExperimentalMaterial3Api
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
import com.fugaif.imaslivedb.data.model.AttendanceType
import com.fugaif.imaslivedb.data.model.Show
import com.fugaif.imaslivedb.data.model.UserMark
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.designsystem.ImasActionRow
import com.fugaif.imaslivedb.ui.designsystem.ImasActionRowKind
import com.fugaif.imaslivedb.ui.designsystem.ImasFormBackdrop
import com.fugaif.imaslivedb.ui.designsystem.ImasListSection
import com.fugaif.imaslivedb.ui.designsystem.ImasSelectableRow
import com.fugaif.imaslivedb.ui.designsystem.ImasSwipe
import com.fugaif.imaslivedb.ui.designsystem.ImasSwipeAction
import com.fugaif.imaslivedb.ui.designsystem.ImasSwipeKind
import com.fugaif.imaslivedb.ui.events.EventAttendanceSheet
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasType
import kotlinx.coroutines.launch

/**
 * 公演の行をスワイプすると出る参加登録アクション (iOS `AttendanceSwipeActions` の移植)。
 * 指の操作は DesignSystem の `ImasSwipe` (右に引く = 記録を付ける。`ImasSwipeKind.ATTEND`)。
 *
 * 選択肢と取り消しの出し分けは [AttendanceType.options] を呼ぶだけ。これは SetlistScreen の
 * 参加確認ダイアログ (`AttendanceDialog`) が使う規則と同じもので、ここで新しい判定を
 * 書き足すと、ダイアログ版とスワイプ版で規則が二重管理になる。
 *
 * 現地/配信/LV の 3 択を swipe のボタンに直接並べると実機の幅を超える (iOS は文字だけにして
 * しのいでいるが、取消を含め 4 択は Android の行幅でも苦しい)。右に引くとまずシートを開き、
 * そこで形態を付け外しする (習熟度画面の群一覧が右スワイプでシートを出しているのと同じ作り)。
 * 形態は複数付けられる (現地で見て配信のアーカイブも買った)。
 * 左スワイプは使わない — 端から引くと OS の「戻る」に取られて画面ごと閉じる
 * (エミュで実測済み)。取り消しはシートの中に置く。
 *
 * 一覧行数は公演単位 (多くて数十件) なので、行ごとに現在値を読んでも習熟度一覧
 * (数千曲) のような再評価コストにはならない (iOS の実装コメントと同じ判断)。
 */
@Composable
fun AttendanceSwipeRow(
    showId: String,
    showName: String? = null,
    onChange: () -> Unit = {},
    content: @Composable () -> Unit
) {
    val context = LocalContext.current
    val marks = remember { AppModule.from(context).userMarkRepository }
    val scope = rememberCoroutineScope()
    var current by remember(showId) { mutableStateOf<List<AttendanceType>>(emptyList()) }
    var showSheet by remember { mutableStateOf(false) }

    LaunchedEffect(showId) { current = marks.attendedTypes(UserMark.SHOW, showId) }

    ImasSwipe(
        leading = listOf(
            ImasSwipeAction(
                kind = ImasSwipeKind.ATTEND,
                title = if (current.isEmpty()) L10n.Components.attendanceAdd.resolve()
                else L10n.Components.attendanceCurrent(kinds = current.joinToString("・") { it.label }).resolve(),
                action = { showSheet = true }
            )
        )
    ) {
        content()
    }

    if (showSheet) {
        AttendancePickerSheet(
            showName = showName,
            current = current,
            onToggle = { type, on ->
                scope.launch {
                    localWrite(L10n.Events.writeAttendance.text()) { marks.setAttendance(UserMark.SHOW, showId, type, on) } ?: return@launch
                    current = marks.attendedTypes(UserMark.SHOW, showId)
                    onChange()
                }
            },
            onClear = {
                showSheet = false
                scope.launch {
                    localWrite(L10n.Events.writeAttendance.text()) { marks.clearAttendance(UserMark.SHOW, showId) } ?: return@launch
                    current = emptyList()
                    onChange()
                }
            },
            onDismiss = { showSheet = false }
        )
    }
}

/**
 * イベントの行をスワイプすると出る参加登録アクション (iOS `EventAttendanceSwipeActions` の移植)。
 *
 * イベントは公演 (show) を複数束ねることがあり、参加は show 単位でしか保存できない。
 * 「1 公演だけなら直接登録」のような出し分けをここで新設すると、[EventAttendanceSheet] が
 * 既に持つ「公演ごとに選ぶ / 全公演に現地参加」の規則と二重管理になる。そのため公演数に
 * よらず、常に同じ [EventAttendanceSheet] (ライブ単位の参加の付け外し) を開く。
 */
@Composable
fun EventAttendanceSwipeRow(
    eventId: String,
    seed: String? = null,
    brand: String? = null,
    onChange: () -> Unit = {},
    content: @Composable () -> Unit
) {
    val context = LocalContext.current
    val eventRepository = remember { AppModule.from(context).eventRepository }
    val scope = rememberCoroutineScope()
    var shows by remember(eventId) { mutableStateOf<List<Show>>(emptyList()) }
    var showSheet by remember { mutableStateOf(false) }

    ImasSwipe(
        leading = listOf(
            ImasSwipeAction(
                kind = ImasSwipeKind.ATTEND,
                title = L10n.Components.attendanceAdd.resolve(),
                action = {
                    scope.launch {
                        shows = eventRepository.fetchShows(eventId)
                        showSheet = true
                    }
                }
            )
        )
    ) {
        content()
    }

    if (showSheet) {
        EventAttendanceSheet(
            shows = shows,
            seed = seed,
            brand = brand,
            onDismiss = { showSheet = false },
            onChange = onChange
        )
    }
}

/**
 * 公演への参加形態を選ぶシート。現地 / 配信 / LV の 3 形態を常に出す
 * ([AttendanceType.options]) — 開催情報の欠落で選べなくなるより、選び間違いのほうが
 * 実害が小さいという判断 (iOS `AttendanceAvailability` と同じ)。形態は複数付けられ、
 * 押すたびに付け外しする (最後の 1 つを外すと不参加)。シートは開いたまま。
 * 取り消しはここに置く (行のスワイプには乗せない)。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun AttendancePickerSheet(
    showName: String?,
    current: List<AttendanceType>,
    onToggle: (AttendanceType, Boolean) -> Unit,
    onClear: () -> Unit,
    onDismiss: () -> Unit
) {
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    ModalBottomSheet(onDismissRequest = onDismiss, sheetState = sheetState, containerColor = DS.bg) {
        ImasFormBackdrop(Modifier.fillMaxWidth()) {
            Column(Modifier.fillMaxWidth().padding(bottom = DS.Space.section)) {
                Text(
                    showName ?: L10n.Components.attendanceSheetTitle.resolve(),
                    style = ImasType.heading(17.sp, FontWeight.Bold),
                    color = DS.ink,
                    maxLines = 2,
                    modifier = Modifier.padding(horizontal = DS.Space.rowH, vertical = DS.Space.gap)
                )
                ImasListSection(footer = L10n.Components.attendanceSheetNote.resolve()) {
                    AttendanceType.options().forEach { type ->
                        val on = type in current
                        ImasSelectableRow(
                            title = L10n.Components.attendanceAddKindA11y(kind = type.label).resolve(),
                            isSelected = on,
                            onClick = { onToggle(type, !on) }
                        )
                    }
                }
                if (current.isNotEmpty()) {
                    ImasActionRow(
                        title = L10n.Components.attendanceCancel.resolve(),
                        onClick = onClear,
                        icon = Icons.Filled.Cancel,
                        kind = ImasActionRowKind.DESTRUCTIVE
                    )
                }
            }
        }
    }
}
