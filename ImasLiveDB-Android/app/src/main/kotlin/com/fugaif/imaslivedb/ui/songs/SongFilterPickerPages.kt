package com.fugaif.imaslivedb.ui.songs

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.filled.Check
import androidx.compose.material3.Icon
import androidx.compose.runtime.produceState
import androidx.compose.ui.platform.LocalContext
import com.fugaif.imaslivedb.data.model.VenueDirectory
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.ui.designsystem.ImasNavRow
import com.fugaif.imaslivedb.ui.designsystem.ImasRowDivider
import com.fugaif.imaslivedb.ui.designsystem.ImasSearchField
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeader
import com.fugaif.imaslivedb.ui.theme.imasPress
import uniffi.imas_core.CdPickerGroup
import uniffi.imas_core.CdPickerRow
import uniffi.imas_core.CdPickerRowKind
import uniffi.imas_core.CdPickerSection
import uniffi.imas_core.LivePickerSection
import uniffi.imas_core.VenueAreaEntry
import uniffi.imas_core.groupVenuesByArea
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import com.fugaif.imaslivedb.data.model.Brand
import com.fugaif.imaslivedb.data.model.Idol
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.ui.components.ImasBrandPicker
import com.fugaif.imaslivedb.ui.components.NameFilterField
import com.fugaif.imaslivedb.ui.components.rememberSearchFiltered
import com.fugaif.imaslivedb.ui.designsystem.ImasActionRow
import com.fugaif.imaslivedb.ui.designsystem.ImasCardList
import com.fugaif.imaslivedb.ui.designsystem.ImasSelectableRow
import com.fugaif.imaslivedb.ui.designsystem.ImasToolbarButton
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasText
import com.fugaif.imaslivedb.ui.theme.ImasTextRole

/**
 * フィルタシートの中で開く「選択ページ」。
 *
 * iOS はシートの NavigationStack に NavigationLink で push しているが、Compose に同じものは
 * 無い。ModalBottomSheet を入れ子にすると スクリム が二重に掛かって、どちらを閉じているのか
 * 読めなくなるので、**同じシートの中身を差し替える**ことで push/pop を再現する。
 * 選択して戻るまでシート自体は一度も閉じないので、選択中のほかの条件も消えない。
 */
@Composable
fun FilterPickerPage(
    title: String,
    onBack: () -> Unit,
    content: @Composable () -> Unit
) {
    Column(modifier = Modifier.fillMaxWidth()) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            ImasToolbarButton(icon = Icons.AutoMirrored.Filled.ArrowBack, label = L10n.Songs.filterBackA11y.resolve(), onClick = onBack)
            ImasText(title, ImasTextRole.SECTION_TITLE)
        }
        content()
    }
}

/**
 * アイドルを複数選ぶページ。ブランドチップ + 名前絞り込みで目当てまで降りる。
 *
 * 選択は押すたびに呼び出し側へ返す (ページを閉じるまで溜めない)。フィルタシート本体が
 * 「適用」を押すまで反映しないので、ここで二重に確定を挟むと確定ボタンが 2 つになる。
 */
@Composable
fun IdolMultiPickerPage(
    idols: List<Idol>,
    brands: List<Brand>,
    selected: Set<String>,
    onBack: () -> Unit,
    onToggle: (String) -> Unit,
    onClear: () -> Unit
) {
    var query by remember { mutableStateOf("") }
    var brandIds by remember { mutableStateOf(emptySet<String>()) }
    // 語で絞ってからブランドで絞る (索引は idols 全体で組んであるため)。並びは入力順のまま。
    // CV 名でも引ける・ブランドは複数選べる (iOS IdolPickerView と同じ)。
    val matched = rememberSearchFiltered(idols, query) { listOf(it.name, it.nameKana, it.currentVoiceActor, it.aliases) }
    val visible = remember(matched, brandIds) {
        matched.filter { brandIds.isEmpty() || it.brandId in brandIds }
    }
    // 絞り込み (ブランド・語) を変えたら一覧の先頭へ戻す (iOS IdolPickerView と同じ)。
    val listState = rememberLazyListState()
    LaunchedEffect(brandIds, query.trim()) { listState.scrollToItem(0) }

    FilterPickerPage(title = L10n.Songs.filterSingersCount(count = selected.size).resolve(), onBack = onBack) {
        ImasBrandPicker(
            brands = brands,
            selection = brandIds,
            onSelectionChange = { brandIds = it },
            modifier = Modifier.fillMaxWidth().padding(horizontal = DS.Space.screen, vertical = DS.Space.gap)
        )
        NameFilterField(prompt = L10n.Songs.filterIdolPrompt.resolve(), value = query, onValueChange = { query = it })
        if (selected.isNotEmpty()) {
            ImasCardList {
                ImasActionRow(title = L10n.Songs.filterClearSelection.resolve(), onClick = onClear)
            }
        }
        LazyColumn(modifier = Modifier.fillMaxWidth().heightIn(max = 420.dp), state = listState) {
            items(visible, key = { it.id }) { idol ->
                ImasSelectableRow(
                    title = idol.name,
                    subtitle = idol.nameKana?.takeIf { it.isNotBlank() },
                    isSelected = selected.contains(idol.id),
                    seed = idol.color,
                    brand = idol.brandId,
                    onClick = { onToggle(idol.id) }
                )
            }
        }
    }
}

/** 選ぶページの一覧の高さ (シートの中で伸びすぎないように)。 */
private val PickerListMaxHeight = 520.dp

/**
 * 「CDシリーズで絞る」(CD1〜CD4)。検索欄「CD名・シリーズ名」、ブランドの札 (一覧でいま絞っている
 * ブランドを最初から選ぶ)、見出しと件数、行は名前と「N枚　最新 日付」、最後に「配信のシングル」。
 * シリーズの中 (CD2) は「このシリーズ全部（N枚）」と「新しい順」。
 *
 * 見出し・行・文言・並びは全部コア (`cdPicker` / `cdPickerGroup`) が返す。ここは描くだけ。
 */
@Composable
fun CdSeriesPickerPage(
    brands: List<Brand>,
    initialBrandIds: List<String>,
    selectedCds: List<String>,
    hasSelection: Boolean,
    onBack: () -> Unit,
    onClear: () -> Unit,
    onPickCd: (String) -> Unit,
    onPickGroup: (CdPickerGroup) -> Unit
) {
    val repo = AppModule.from(LocalContext.current).songRepository
    var query by remember { mutableStateOf(DebugLaunch.cdQuery) }
    var brandIds by remember { mutableStateOf(initialBrandIds.toSet()) }
    // 開いているシリーズ (null = 一覧)。
    var opened by remember { mutableStateOf<CdPickerRow?>(null) }

    val current = opened
    if (current != null) {
        val group by produceState<CdPickerGroup?>(null, current, brandIds) {
            value = runCatching { repo.cdPickerGroup(brandIds.toList(), current.kind, current.value) }.getOrNull()
        }
        FilterPickerPage(title = group?.title ?: current.title, onBack = { opened = null }) {
            val g = group ?: return@FilterPickerPage
            LazyColumn(modifier = Modifier.fillMaxWidth().heightIn(max = PickerListMaxHeight)) {
                item(key = "__all__") {
                    ImasNavRow(title = g.allLabel, showsChevron = false, onClick = { onPickGroup(g) })
                }
                if (g.orderLabel.isNotEmpty()) {
                    item(key = "__order__") { ImasSectionHeader(title = g.orderLabel, tight = true) }
                }
                items(g.rows, key = { "${it.kind}:${it.value}" }) { row ->
                    CdRow(row, selectedCds, onPickCd = onPickCd, onOpen = { opened = it })
                }
            }
        }
        return
    }

    val sections by produceState(emptyList<CdPickerSection>(), query, brandIds) {
        value = runCatching { repo.cdPicker(brandIds.toList(), query) }.getOrDefault(emptyList())
    }
    FilterPickerPage(title = L10n.Songs.filterByCd.resolve(), onBack = onBack) {
        ImasSearchField(
            prompt = L10n.Songs.filterCdPrompt.resolve(),
            text = query,
            onTextChange = { query = it },
            modifier = Modifier.padding(horizontal = DS.Space.screen, vertical = DS.Space.gapTight)
        )
        ImasBrandPicker(
            brands = brands,
            selection = brandIds,
            onSelectionChange = { brandIds = it },
            allLabel = L10n.Songs.filterAll.resolve(),
            modifier = Modifier.fillMaxWidth().padding(horizontal = DS.Space.screen, vertical = DS.Space.gap)
        )
        LazyColumn(modifier = Modifier.fillMaxWidth().heightIn(max = PickerListMaxHeight)) {
            if (hasSelection) {
                item(key = "__none__") {
                    ImasSelectableRow(title = L10n.Songs.filterNone.resolve(), isSelected = false, isSingle = true, onClick = onClear)
                }
            }
            sections.forEachIndexed { index, section ->
                if (section.title.isNotEmpty()) {
                    item(key = "h_$index") {
                        ImasSectionHeader(title = section.title, count = section.count?.toString(), tight = true)
                    }
                }
                items(section.rows, key = { "$index:${it.kind}:${it.value}" }) { row ->
                    CdRow(row, selectedCds, onPickCd = onPickCd, onOpen = { opened = it })
                }
            }
        }
    }
}

/** CD の行は選ぶ、シリーズ・配信のシングル・「◯◯が歌っているCD」は中へ進む。 */
@Composable
private fun CdRow(
    row: CdPickerRow,
    selectedCds: List<String>,
    onPickCd: (String) -> Unit,
    onOpen: (CdPickerRow) -> Unit
) {
    val subtitle = row.subtitle.takeIf { it.isNotEmpty() }
    if (row.kind == CdPickerRowKind.CD) {
        ImasSelectableRow(
            title = row.title,
            subtitle = subtitle,
            isSelected = row.value in selectedCds,
            isSingle = true,
            onClick = { onPickCd(row.value) }
        )
    } else {
        ImasNavRow(title = row.title, subtitle = subtitle, onClick = { onOpen(row) })
    }
}

/**
 * 「ライブで絞る」(P1)。検索欄「ライブ名・会場・年」、ブランドの札、「すべてのライブ」(= ライブで絞らない)、
 * 年ごとの見出し (「2026年」と「N ライブ」)、行は日付・名前・会場。並びも文言もコア (`livePicker`)。
 *
 * @param onPick 選んだライブの id。null = すべてのライブ。
 */
@Composable
fun LivePickerPage(
    brands: List<Brand>,
    initialBrandIds: List<String>,
    selectedEventIds: List<String>,
    onBack: () -> Unit,
    onPick: (String?) -> Unit
) {
    val repo = AppModule.from(LocalContext.current).songRepository
    var query by remember { mutableStateOf("") }
    var brandIds by remember { mutableStateOf(initialBrandIds.toSet()) }
    val sections by produceState(emptyList<LivePickerSection>(), query, brandIds) {
        value = runCatching { repo.livePicker(brandIds.toList(), query) }.getOrDefault(emptyList())
    }

    FilterPickerPage(title = L10n.Songs.filterByLive.resolve(), onBack = onBack) {
        ImasSearchField(
            prompt = L10n.Songs.filterLivePrompt.resolve(),
            text = query,
            onTextChange = { query = it },
            modifier = Modifier.padding(horizontal = DS.Space.screen, vertical = DS.Space.gapTight)
        )
        ImasBrandPicker(
            brands = brands,
            selection = brandIds,
            onSelectionChange = { brandIds = it },
            allLabel = L10n.Songs.filterAll.resolve(),
            modifier = Modifier.fillMaxWidth().padding(horizontal = DS.Space.screen, vertical = DS.Space.gap)
        )
        LazyColumn(modifier = Modifier.fillMaxWidth().heightIn(max = PickerListMaxHeight)) {
            item(key = "__all__") {
                ImasSelectableRow(
                    title = L10n.Songs.filterAllLives.resolve(),
                    isSelected = selectedEventIds.isEmpty(),
                    isSingle = true,
                    onClick = { onPick(null) }
                )
            }
            sections.forEachIndexed { index, section ->
                item(key = "h_$index") {
                    ImasSectionHeader(title = section.title, count = section.countLabel, tight = true)
                }
                items(section.rows, key = { "$index:${it.eventId}" }) { row ->
                    LiveRow(
                        date = row.date,
                        name = row.name,
                        venue = row.venue,
                        selected = row.eventId in selectedEventIds,
                        onClick = { onPick(row.eventId) }
                    )
                }
            }
        }
    }
}

/** ライブの 1 行: 左に日付、名前、その下に会場。選んでいれば末尾に ✓。 */
@Composable
private fun LiveRow(date: String, name: String, venue: String, selected: Boolean, onClick: () -> Unit) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .imasPress(onClick = onClick)
            .heightIn(min = DS.Size.touch)
            .padding(horizontal = DS.Space.screen, vertical = DS.Space.gap),
        horizontalArrangement = Arrangement.spacedBy(DS.Space.gapLoose),
        verticalAlignment = Alignment.CenterVertically
    ) {
        ImasText(date, ImasTextRole.META, modifier = Modifier.width(44.dp))
        Column(Modifier.weight(1f)) {
            ImasText(name, ImasTextRole.ROW_LABEL, maxLines = 2)
            if (venue.isNotEmpty()) ImasText(venue, ImasTextRole.META, maxLines = 1)
        }
        if (selected) {
            Icon(Icons.Filled.Check, contentDescription = L10n.Design.selectedA11y.resolve(), tint = DS.ink, modifier = Modifier.size(18.dp))
        }
    }
    ImasRowDivider(inset = DS.Space.screen)
}

/**
 * 会場を 1 つ選ぶページ (絞り込みシートの中)。会場の検索は現行名・読み・都道府県・旧名で当てる
 * (ライブ一覧の会場ピッカーと同じ綴り)。条件には会場名を入れる (コアが読み・旧名でも当てる)。
 *
 * @param onPick 選んだ会場名。null = 会場で絞らない。
 */
@Composable
fun VenuePickerPage(
    selectedNames: List<String>,
    onBack: () -> Unit,
    onPick: (String?) -> Unit
) {
    val module = AppModule.from(LocalContext.current)
    val directory by produceState<VenueDirectory?>(null) {
        value = runCatching { module.eventRepository.fetchVenueDirectory() }.getOrNull()
    }
    var query by remember { mutableStateOf("") }
    val venues = directory?.venues.orEmpty()
    val filtered = rememberSearchFiltered(venues, query) { v -> listOf(v.name, v.nameKana, v.prefecture) + v.aliasList }
    // 塊の切り方・並びはコア (groupVenuesByArea)。
    val grouped = remember(filtered) {
        groupVenuesByArea(filtered.map { VenueAreaEntry(it.prefecture, it.sortOrder.toLong()) })
            .map { group -> group.label to group.indices.map { filtered[it.toInt()] } }
    }

    FilterPickerPage(title = L10n.Events.infoVenue.resolve(), onBack = onBack) {
        NameFilterField(prompt = L10n.Songs.filterVenuePrompt.resolve(), value = query, onValueChange = { query = it })
        LazyColumn(modifier = Modifier.fillMaxWidth().heightIn(max = PickerListMaxHeight)) {
            item(key = "__none__") {
                ImasSelectableRow(title = L10n.Songs.filterNone.resolve(), isSelected = selectedNames.isEmpty(), isSingle = true, onClick = { onPick(null) })
            }
            grouped.forEach { (area, rows) ->
                item(key = "h_$area") { ImasSectionHeader(title = area, tight = true) }
                items(rows, key = { it.id }) { venue ->
                    ImasSelectableRow(
                        title = venue.name,
                        subtitle = venue.prefecture?.takeIf { it.isNotBlank() },
                        isSelected = venue.name in selectedNames,
                        isSingle = true,
                        onClick = { onPick(venue.name) }
                    )
                }
            }
        }
    }
}

/** 撮影用の起動時の指定 (デバッグ版だけ。`MainActivity` の `initial_cd_query`)。通常は空。 */
object DebugLaunch {
    var cdQuery: String = ""
}
