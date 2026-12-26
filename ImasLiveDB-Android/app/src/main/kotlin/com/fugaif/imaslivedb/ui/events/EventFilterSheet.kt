package com.fugaif.imaslivedb.ui.events

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import com.fugaif.imaslivedb.data.model.Brand
import com.fugaif.imaslivedb.data.model.Vocab
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.components.ImasBrandPicker
import com.fugaif.imaslivedb.ui.designsystem.ImasChipFlow
import com.fugaif.imaslivedb.ui.designsystem.ImasFilterChip
import com.fugaif.imaslivedb.ui.designsystem.ImasFilterSheetToolbar
import com.fugaif.imaslivedb.ui.designsystem.ImasFormBackdrop
import com.fugaif.imaslivedb.ui.designsystem.ImasListSection
import com.fugaif.imaslivedb.ui.designsystem.ImasSegmented
import com.fugaif.imaslivedb.ui.designsystem.ImasToggleRow
import com.fugaif.imaslivedb.ui.theme.DS

/**
 * イベント種別 (events.kind) の値と語。並び・語はコアの vocabulary (最後が「その他」)。
 * 知らない種別は「その他」として扱う (コアの event_kind。Q-08l)。
 */
val EVENT_KINDS: List<Pair<String, String>>
    get() = Vocab.table.eventKinds.map { it.value to it.shortLabel }

fun eventKindLabel(kind: String): String = Vocab.eventKind(kind)?.shortLabel ?: kind

/**
 * 催しの性格 (events.event_type) の語。コアの vocabulary。
 *
 * 配信があったかどうかは**この軸ではない** (shows.stream_platform が持つ)。
 * 未分類 (空文字) と語彙外は null。画面は「種別を出さない」で扱う。
 */
fun eventTypeLabel(eventType: String): String? = Vocab.eventType(eventType)?.shortLabel

/** 参加状態フィルタの値。コアの EventFilterCriteria.attendanceFilter がそのまま受ける文字列。 */
private val ATTENDANCE_OPTIONS: List<Pair<String, String>>
    get() = listOf("all" to L10n.Songs.filterAll.text(), "attended" to L10n.Events.filterAttended.text(), "not_attended" to L10n.Events.filterNotAttended.text())

/**
 * ライブ一覧のフィルタシート (iOS `EventFilterSheet` の移植)。見た目は DesignSystem の
 * `ImasFilterSheetToolbar` (リセット・適用) + `ImasListSection` の区画。
 *
 * 曲一覧のフィルタシートと同じ作り: 編集中の値はローカル状態に持ち、「適用」でまとめて返す。
 * 会場だけは候補が 244 件あって専用ピッカー ([VenuePickerSheet]) を持つので、
 * このシートには入れず一覧側のチップに残してある。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun EventFilterSheet(
    brands: List<Brand>,
    currentBrandIds: Set<String>,
    currentExcludedKinds: Set<String>,
    currentAttendanceFilter: String,
    currentRequireFavorite: Boolean,
    currentRequireNote: Boolean,
    currentShowEmptyEvents: Boolean,
    currentHideStreaming: Boolean,
    onDismiss: () -> Unit,
    onApply: (
        brandIds: Set<String>,
        excludedKinds: Set<String>,
        attendanceFilter: String,
        requireFavorite: Boolean,
        requireNote: Boolean,
        showEmptyEvents: Boolean,
        hideStreaming: Boolean
    ) -> Unit
) {
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)

    var brandIds by remember { mutableStateOf(currentBrandIds) }
    var excludedKinds by remember { mutableStateOf(currentExcludedKinds) }
    var attendance by remember { mutableStateOf(currentAttendanceFilter) }
    var requireFavorite by remember { mutableStateOf(currentRequireFavorite) }
    var requireNote by remember { mutableStateOf(currentRequireNote) }
    var showEmptyEvents by remember { mutableStateOf(currentShowEmptyEvents) }
    var hideStreaming by remember { mutableStateOf(currentHideStreaming) }

    val hasActiveFilters = brandIds.isNotEmpty() || excludedKinds.isNotEmpty() ||
        attendance != "all" || requireFavorite || requireNote || showEmptyEvents || hideStreaming

    ModalBottomSheet(onDismissRequest = onDismiss, sheetState = sheetState, containerColor = DS.bg) {
        ImasFormBackdrop(Modifier.fillMaxWidth()) {
            Column(
                Modifier
                    .fillMaxWidth()
                    .verticalScroll(rememberScrollState())
                    .padding(bottom = DS.sp8)
            ) {
                ImasFilterSheetToolbar(
                    canReset = hasActiveFilters,
                    onReset = {
                        brandIds = emptySet()
                        excludedKinds = emptySet()
                        attendance = "all"
                        requireFavorite = false
                        requireNote = false
                        showEmptyEvents = false
                        hideStreaming = false
                    },
                    onApply = {
                        onApply(
                            brandIds, excludedKinds, attendance,
                            requireFavorite, requireNote, showEmptyEvents, hideStreaming
                        )
                    },
                    title = L10n.Community.pickerFilter.resolve()
                )

                // ブランド (複数選択 = OR。合同ライブは joint_brand_ids 側も見る)
                ImasListSection(title = L10n.Events.infoBrand.resolve()) {
                    ImasBrandPicker(
                        brands = brands,
                        selection = brandIds,
                        onSelectionChange = { brandIds = it },
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = DS.Space.rowH, vertical = DS.Space.gap)
                    )
                }

                // 種別: チップは「表示する種別」を示す (ON = 表示)。内部では除外集合で持つ。
                // 未知 kind を除外集合に入れないことで、将来 kind が増えても勝手に消えない。
                ImasListSection(
                    title = L10n.Events.editKind.resolve(),
                    footer = if (excludedKinds.isEmpty()) {
                        L10n.Components.filterKindsAll.resolve()
                    } else {
                        L10n.Events.filterExcluded(kind = excludedKinds.map(::eventKindLabel).sorted().joinToString(" / ")).resolve()
                    }
                ) {
                    ImasChipFlow(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = DS.Space.rowH, vertical = DS.Space.gap)
                    ) {
                        EVENT_KINDS.forEach { (value, label) ->
                            val shown = !excludedKinds.contains(value)
                            ImasFilterChip(
                                label = label,
                                selected = shown,
                                onClick = {
                                    excludedKinds = if (shown) excludedKinds + value else excludedKinds - value
                                }
                            )
                        }
                    }
                }

                // 参加状態
                ImasListSection(title = L10n.Components.filterAttendance.resolve()) {
                    ImasSegmented(
                        labels = ATTENDANCE_OPTIONS.map { it.second },
                        selection = ATTENDANCE_OPTIONS.indexOfFirst { it.first == attendance }.coerceAtLeast(0),
                        onSelect = { attendance = ATTENDANCE_OPTIONS[it].first },
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = DS.Space.rowH, vertical = DS.Space.gap)
                    )
                }

                // マイマーク
                ImasListSection(title = L10n.Songs.filterMyMarks.resolve()) {
                    ImasToggleRow(title = L10n.Songs.filterFavoriteOnly.resolve(), isOn = requireFavorite, onCheckedChange = { requireFavorite = it })
                    ImasToggleRow(title = L10n.Events.filterNoteOnly.resolve(), isOn = requireNote, onCheckedChange = { requireNote = it })
                }

                // 表示設定
                ImasListSection(title = L10n.Components.filterDisplay.resolve()) {
                    ImasToggleRow(
                        title = L10n.Events.filterShowEmpty.resolve(),
                        subtitle = L10n.Events.filterShowEmptyDetail.resolve(),
                        isOn = showEmptyEvents,
                        onCheckedChange = { showEmptyEvents = it }
                    )
                    ImasToggleRow(
                        title = L10n.Events.filterHideStream.resolve(),
                        subtitle = L10n.Events.filterHideStreamDetail.resolve(),
                        isOn = hideStreaming,
                        onCheckedChange = { hideStreaming = it }
                    )
                }
            }
        }
    }
}
