package com.fugaif.imaslivedb.ui.idols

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
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.ui.components.ImasBrandPicker
import com.fugaif.imaslivedb.ui.designsystem.ImasChipFlow
import com.fugaif.imaslivedb.ui.designsystem.ImasFilterChip
import com.fugaif.imaslivedb.ui.designsystem.ImasFilterSheetToolbar
import com.fugaif.imaslivedb.ui.designsystem.ImasFormBackdrop
import com.fugaif.imaslivedb.ui.designsystem.ImasListSection
import com.fugaif.imaslivedb.ui.designsystem.ImasMenuRow
import com.fugaif.imaslivedb.ui.designsystem.ImasNote
import com.fugaif.imaslivedb.ui.designsystem.ImasSegmented
import com.fugaif.imaslivedb.ui.designsystem.ImasToggleRow
import com.fugaif.imaslivedb.ui.theme.DS
import uniffi.imas_core.idolAttributeOptions
import uniffi.imas_core.idolSubAttributeOptions

/**
 * アイドル一覧のフィルタシート。iOS `IdolFilterSheet` の移植:
 * 表示形式(名前/CV名 + CV併記) + 並び順 + ブランド複数選択 + 属性(単一ブランド選択時のみ) + マイマーク3種。
 *
 * 見た目は `EventFilterSheet` と同じ体裁 (`ImasFilterSheetToolbar` + `ImasListSection` の区画)。
 * リセットはツールバーにだけ置き、画面末尾には置かない (DESIGN_SYSTEM.md §2.6)。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun IdolFilterSheet(
    brands: List<Brand>,
    currentBrandIds: Set<String>,
    currentAttribute: String?,
    currentSubAttribute: String?,
    currentDisplayMode: IdolDisplayMode,
    currentShowCV: Boolean,
    currentRequireMyPick: Boolean,
    currentRequireFavorite: Boolean,
    currentRequireNote: Boolean,
    currentSortOrder: IdolSortOrder,
    currentSortAscending: Boolean?,
    onDismiss: () -> Unit,
    onApply: (
        brandIds: Set<String>,
        attribute: String?,
        subAttribute: String?,
        displayMode: IdolDisplayMode,
        showCV: Boolean,
        requireMyPick: Boolean,
        requireFavorite: Boolean,
        requireNote: Boolean,
        sortOrder: IdolSortOrder,
        sortAscending: Boolean?
    ) -> Unit
) {
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)

    var displayMode by remember { mutableStateOf(currentDisplayMode) }
    var showCV by remember { mutableStateOf(currentShowCV) }
    var brandIds by remember { mutableStateOf(currentBrandIds) }
    var attribute by remember { mutableStateOf(currentAttribute) }
    var subAttribute by remember { mutableStateOf(currentSubAttribute) }
    var requireMyPick by remember { mutableStateOf(currentRequireMyPick) }
    var requireFavorite by remember { mutableStateOf(currentRequireFavorite) }
    var requireNote by remember { mutableStateOf(currentRequireNote) }
    var sortOrder by remember { mutableStateOf(currentSortOrder) }
    var sortAscending by remember { mutableStateOf(currentSortAscending) }

    // 属性チップは単一ブランド選択時のみ (ブランド共通のサブ属性が無いため)。
    // 選択肢と表示名は共有コアが持つ (iOS FilterSheet と同じ idolAttributeOptions)。
    val attributesForBrand = brandIds.singleOrNull()?.let { idolAttributeOptions(it) } ?: emptyList()
    // 属性を選ぶと、その属性を 2 つに分けたサブ属性 (ミリシタ BATTLE OF THEATER) で更に絞れる。
    val subAttributesForAttribute = attribute?.let { idolSubAttributeOptions(it) } ?: emptyList()

    // リセットは絞り込みと並び順だけ戻す (表示形式と CV名併記は表示の好みなので残す。前の Android と同じ)。
    val hasActiveFilters = brandIds.isNotEmpty() || attribute != null || subAttribute != null ||
        requireMyPick || requireFavorite || requireNote ||
        sortOrder != IdolSortOrder.OFFICIAL || sortAscending != null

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
                        attribute = null
                        subAttribute = null
                        requireMyPick = false
                        requireFavorite = false
                        requireNote = false
                        sortOrder = IdolSortOrder.OFFICIAL
                        sortAscending = null
                    },
                    onApply = {
                        onApply(brandIds, attribute, subAttribute, displayMode, showCV, requireMyPick, requireFavorite, requireNote, sortOrder, sortAscending)
                        onDismiss()
                    },
                    title = L10n.Design.filterTitle.resolve()
                )

                ImasListSection(title = L10n.Songs.filterListMode.resolve()) {
                    ImasSegmented(
                        labels = listOf(L10n.Idols.targetName.resolve(), L10n.Idols.targetCv.resolve()),
                        selection = if (displayMode == IdolDisplayMode.CV_NAME) 1 else 0,
                        onSelect = { displayMode = if (it == 1) IdolDisplayMode.CV_NAME else IdolDisplayMode.IDOL_NAME },
                        modifier = Modifier.fillMaxWidth().padding(horizontal = DS.Space.rowH, vertical = DS.Space.gap)
                    )
                    // CV名表示中は併記の意味が無いので押せなくする。
                    ImasToggleRow(
                        title = L10n.Components.filterShowCv.resolve(),
                        subtitle = L10n.Idols.filterShowCvNote.resolve(),
                        isOn = showCV,
                        onCheckedChange = { showCV = it },
                        enabled = displayMode == IdolDisplayMode.IDOL_NAME
                    )
                }

                ImasListSection(
                    title = L10n.Components.historyFieldSortOrder.resolve(),
                    footer = if (sortOrder.keepsBrandGrouping) null else L10n.Components.filterNoBrandGroups.resolve()
                ) {
                    ImasMenuRow(
                        title = L10n.Components.historyFieldSortOrder.resolve(),
                        options = IdolSortOrder.entries,
                        selection = sortOrder,
                        onSelect = {
                            sortOrder = it
                            // 並び順を変えたら方向は新しい並び順の既定に戻す
                            // (「高い順」のまま誕生日に切り替わると 12月からになって驚くため)。
                            sortAscending = null
                        },
                        label = { it.label }
                    )
                    ImasSegmented(
                        labels = listOf(sortOrder.ascendingLabel, sortOrder.descendingLabel),
                        selection = if (sortAscending ?: sortOrder.defaultAscending) 0 else 1,
                        onSelect = { sortAscending = it == 0 },
                        modifier = Modifier.fillMaxWidth().padding(horizontal = DS.Space.rowH, vertical = DS.Space.gap)
                    )
                }

                ImasListSection(title = L10n.Design.guessBrand.resolve()) {
                    ImasBrandPicker(
                        brands = brands,
                        includesAll = false,
                        selection = brandIds,
                        onSelectionChange = { brandIds = it; attribute = null; subAttribute = null },
                        modifier = Modifier.fillMaxWidth().padding(horizontal = DS.Space.rowH, vertical = DS.Space.gap)
                    )
                }

                if (attributesForBrand.isNotEmpty()) {
                    ImasListSection(title = L10n.Components.filterAttribute.resolve()) {
                        ImasChipFlow(modifier = Modifier.fillMaxWidth().padding(horizontal = DS.Space.rowH, vertical = DS.Space.gap)) {
                            ImasFilterChip(label = L10n.Components.all.resolve(), selected = attribute == null, onClick = { attribute = null; subAttribute = null })
                            attributesForBrand.forEach { option ->
                                ImasFilterChip(
                                    label = option.label,
                                    selected = attribute == option.value,
                                    // 属性を変えたらサブ属性は外す (別の属性のサブ属性は選べない)。
                                    onClick = { if (attribute != option.value) subAttribute = null; attribute = option.value }
                                )
                            }
                        }
                        if (subAttributesForAttribute.isNotEmpty()) {
                            ImasChipFlow(modifier = Modifier.fillMaxWidth().padding(horizontal = DS.Space.rowH, vertical = DS.Space.gap)) {
                                ImasFilterChip(label = L10n.Components.all.resolve(), selected = subAttribute == null, onClick = { subAttribute = null })
                                subAttributesForAttribute.forEach { option ->
                                    ImasFilterChip(label = option.label, selected = subAttribute == option.value, onClick = { subAttribute = option.value })
                                }
                            }
                        }
                    }
                }

                ImasListSection(title = L10n.Songs.filterMyMarks.resolve()) {
                    ImasToggleRow(title = L10n.Components.filterMyPickOnly.resolve(), isOn = requireMyPick, onCheckedChange = { requireMyPick = it })
                    ImasToggleRow(title = L10n.Songs.filterFavoriteOnly.resolve(), isOn = requireFavorite, onCheckedChange = { requireFavorite = it })
                    ImasToggleRow(title = L10n.Components.filterIdolNoteOnly.resolve(), isOn = requireNote, onCheckedChange = { requireNote = it })
                }
            }
        }
    }
}
