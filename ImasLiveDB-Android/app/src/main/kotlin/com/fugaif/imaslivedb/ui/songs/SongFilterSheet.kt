package com.fugaif.imaslivedb.ui.songs

import android.app.Application
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Close
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import androidx.lifecycle.viewmodel.compose.viewModel
import com.fugaif.imaslivedb.data.model.Brand
import com.fugaif.imaslivedb.data.model.Idol
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.ui.components.ImasBrandPicker
import com.fugaif.imaslivedb.ui.designsystem.ImasActionRow
import com.fugaif.imaslivedb.ui.designsystem.ImasCardList
import com.fugaif.imaslivedb.ui.designsystem.ImasChipFlow
import com.fugaif.imaslivedb.ui.designsystem.ImasFilterChip
import com.fugaif.imaslivedb.ui.designsystem.ImasListSection
import com.fugaif.imaslivedb.ui.designsystem.ImasMenuRow
import com.fugaif.imaslivedb.ui.designsystem.ImasNavRow
import com.fugaif.imaslivedb.ui.designsystem.ImasSegmented
import com.fugaif.imaslivedb.ui.designsystem.ImasToggleRow
import com.fugaif.imaslivedb.ui.designsystem.ImasToolbarButton
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasText
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import com.fugaif.imaslivedb.ui.theme.ImasType
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import uniffi.imas_core.CreatorCondition
import uniffi.imas_core.CreatorRole
import uniffi.imas_core.PerformedCondition
import uniffi.imas_core.SearchChip
import uniffi.imas_core.SingerCondition
import uniffi.imas_core.SingerRole
import uniffi.imas_core.SongSearchQuery
import uniffi.imas_core.SongSearchSortOption
import uniffi.imas_core.SongTypeFilter
import uniffi.imas_core.SortCondition
import uniffi.imas_core.StreamingService
import uniffi.imas_core.StreamingState
import uniffi.imas_core.songSearchDefaultQuery
import uniffi.imas_core.songSearchSortOptions

/** 曲タイプの札の字 (並びは押しやすい順。語はコアの曲タイプの名前と同じ)。 */
private val SONG_TYPE_LABELS: List<Pair<SongTypeFilter, String>> = listOf(
    SongTypeFilter.SOLO to "ソロ",
    SongTypeFilter.UNIT to "ユニット",
    SongTypeFilter.ALL to "全体曲",
    SongTypeFilter.COVER to "カバー",
    SongTypeFilter.TIE_IN to "タイアップ"
)

/** サブスクの区画 (すべて・配信中・未解禁)。 */
private val STREAMING_STATES: List<Pair<StreamingState, String>> = listOf(
    StreamingState.ANY to "すべて",
    StreamingState.AVAILABLE to "配信中",
    StreamingState.UNRELEASED to "未解禁"
)

private val STREAMING_SERVICES: List<Pair<StreamingService, String>> = listOf(
    StreamingService.APPLE_MUSIC to "Apple Music",
    StreamingService.SPOTIFY to "Spotify",
    StreamingService.YOUTUBE_MUSIC to "YouTube Music",
    StreamingService.AMAZON_MUSIC to "Amazon Music",
    StreamingService.LINE_MUSIC to "LINE MUSIC"
)

/** 並び順のメニューの「おまかせ」(鍵が空 = 条件に合わせてコアが決める)。 */
private val SORT_AUTO = SongSearchSortOption(key = "", label = "おまかせ", defaultAscending = false)

/** シートの中で開いている「ページ」。[FilterPickerPage] の push/pop 相当。 */
private enum class FilterPage { MAIN, SINGERS, CREATORS, CD_SERIES, LIVE, VENUE }

/** ピッカーの候補 (ブランド / アイドル) をまとめて読む。 */
data class SongFilterOptions(
    val brands: List<Brand> = emptyList(),
    val idols: List<Idol> = emptyList()
)

class SongFilterOptionsViewModel(app: Application) : AndroidViewModel(app) {
    private val _options = MutableStateFlow(SongFilterOptions())
    val options: StateFlow<SongFilterOptions> = _options.asStateFlow()

    init {
        val module = AppModule.from(app)
        viewModelScope.launch {
            _options.value = SongFilterOptions(
                brands = runCatching { module.statsRepository.fetchBrands() }.getOrDefault(emptyList()),
                idols = runCatching { module.idolRepository.fetchIdolsForList() }.getOrDefault(emptyList())
            )
        }
    }
}

/**
 * 楽曲の絞り込みシート。組むのは [SongSearchQuery] (検索欄の文から組んだ条件とはコアが合わせる)。
 *
 * 上に × と ✓、見出し「絞り込み」。区画は 曲タイプ / サブスク / サービス / 名前で選ぶ
 * (歌唱・作詞・作曲・編曲・CDシリーズ・ライブ・会場) の後に、今までの項目 (表示形式・回収・
 * マイマーク・歌詞・並び順・ブランド・隠すもの) を残す。
 *
 * 編集中の値はシートの中に持ち、✓ でまとめて返す (触るたびに一覧を引き直さない)。
 * 「名前で選ぶ」の行の値は、文から拾った札も含めて出す ([chipsFor] = コアの札)。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SongFilterSheet(
    current: SongSearchQuery,
    currentListMode: SongListMode,
    /** CD・ライブを選ぶページで最初から選んでおくブランド (一覧でいま絞っているブランド)。 */
    brandIdsForPickers: List<String>,
    chipsFor: suspend (SongSearchQuery) -> List<SearchChip>,
    onDismiss: () -> Unit,
    onApply: (SongSearchQuery, SongListMode) -> Unit,
    optionsViewModel: SongFilterOptionsViewModel = viewModel()
) {
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    val options by optionsViewModel.options.collectAsState()

    var page by remember { mutableStateOf(FilterPage.MAIN) }
    var q by remember { mutableStateOf(current) }
    var listMode by remember { mutableStateOf(currentListMode) }
    var chips by remember { mutableStateOf<List<SearchChip>>(emptyList()) }
    LaunchedEffect(q) { chips = chipsFor(q) }

    fun reset() {
        val base = songSearchDefaultQuery()
        // タグはツールバーのタグの絞り込みで選ぶので、ここでは消さない。
        q = base.copy(mine = base.mine.copy(tags = q.mine.tags))
        listMode = SongListMode.SONGS
    }

    ModalBottomSheet(onDismissRequest = onDismiss, sheetState = sheetState) {
        when (page) {
            FilterPage.SINGERS -> IdolMultiPickerPage(
                idols = options.idols,
                brands = options.brands,
                selected = q.singers.mapTo(mutableSetOf()) { it.id },
                onBack = { page = FilterPage.MAIN },
                onToggle = { id ->
                    q = q.copy(
                        singers = if (q.singers.any { it.id == id }) {
                            q.singers.filter { it.id != id }
                        } else {
                            q.singers + SingerCondition(id = id, role = SingerRole.ORIGINAL)
                        }
                    )
                },
                onClear = { q = q.copy(singers = emptyList()) }
            )
            FilterPage.CREATORS -> CreatorPickerPage(
                initial = q.creators.firstOrNull(),
                onBack = { page = FilterPage.MAIN },
                onChange = { condition -> q = q.copy(creators = listOfNotNull(condition)) }
            )
            FilterPage.CD_SERIES -> CdSeriesPickerPage(
                brands = options.brands,
                initialBrandIds = brandIdsForPickers,
                selectedCds = q.cdSeries,
                hasSelection = q.cdSeries.isNotEmpty() || q.seriesGroups.isNotEmpty(),
                onBack = { page = FilterPage.MAIN },
                onClear = {
                    q = q.copy(cdSeries = emptyList(), seriesGroups = emptyList())
                    page = FilterPage.MAIN
                },
                onPickCd = { cd ->
                    q = q.copy(cdSeries = listOf(cd), seriesGroups = emptyList())
                    page = FilterPage.MAIN
                },
                onPickGroup = { group ->
                    q = if (group.allSeriesGroup != null) {
                        q.copy(seriesGroups = listOf(group.allSeriesGroup!!), cdSeries = emptyList())
                    } else {
                        q.copy(cdSeries = group.allCdSeries, seriesGroups = emptyList())
                    }
                    page = FilterPage.MAIN
                }
            )
            FilterPage.LIVE -> LivePickerPage(
                brands = options.brands,
                initialBrandIds = brandIdsForPickers,
                selectedEventIds = q.sheetPerformed().lives,
                onBack = { page = FilterPage.MAIN },
                onPick = { eventId ->
                    q = q.withSheetPerformed { it.copy(lives = listOfNotNull(eventId)) }
                    page = FilterPage.MAIN
                }
            )
            FilterPage.VENUE -> VenuePickerPage(
                selectedNames = q.sheetPerformed().venues,
                onBack = { page = FilterPage.MAIN },
                onPick = { name ->
                    q = q.withSheetPerformed { it.copy(venues = listOfNotNull(name)) }
                    page = FilterPage.MAIN
                }
            )
            FilterPage.MAIN -> Column(modifier = Modifier.fillMaxWidth()) {
                SheetToolbar(onClose = onDismiss, onApply = { onApply(q, listMode) })
                Column(modifier = Modifier.fillMaxWidth().verticalScroll(rememberScrollState())) {
                    MainPage(
                        q = q,
                        onChange = { q = it },
                        chips = chips,
                        listMode = listMode,
                        onListMode = { listMode = it },
                        brands = options.brands,
                        onOpen = { page = it },
                        onReset = { reset() }
                    )
                }
            }
        }
    }
}

/** 上の帯: 左に ×、真ん中に「絞り込み」、右に ✓。 */
@Composable
private fun SheetToolbar(onClose: () -> Unit, onApply: () -> Unit) {
    Box(
        Modifier
            .fillMaxWidth()
            .heightIn(min = 56.dp)
            .padding(horizontal = DS.Space.gap)
    ) {
        ImasToolbarButton(
            icon = Icons.Filled.Close,
            label = "閉じる",
            onClick = onClose,
            modifier = Modifier.align(Alignment.CenterStart)
        )
        Text(
            "絞り込み",
            style = ImasType.heading(17.sp, FontWeight.Bold),
            color = DS.ink,
            maxLines = 1,
            modifier = Modifier
                .align(Alignment.Center)
                .semantics { heading() }
        )
        ImasToolbarButton(
            icon = Icons.Filled.Check,
            label = "この条件で絞る",
            onClick = onApply,
            modifier = Modifier.align(Alignment.CenterEnd)
        )
    }
}

@Composable
private fun MainPage(
    q: SongSearchQuery,
    onChange: (SongSearchQuery) -> Unit,
    chips: List<SearchChip>,
    listMode: SongListMode,
    onListMode: (SongListMode) -> Unit,
    brands: List<Brand>,
    onOpen: (FilterPage) -> Unit,
    onReset: () -> Unit
) {
    val songsMode = listMode == SongListMode.SONGS
    val chipPadding = Modifier.fillMaxWidth().padding(horizontal = DS.Space.rowH, vertical = DS.Space.gap)

    if (songsMode) {
        ImasListSection("曲タイプ") {
            ImasChipFlow(chipPadding) {
                ImasFilterChip(label = "すべて", selected = q.songTypes.isEmpty(), onClick = { onChange(q.copy(songTypes = emptyList())) })
                SONG_TYPE_LABELS.forEach { (type, label) ->
                    val on = type in q.songTypes
                    ImasFilterChip(
                        label = label,
                        selected = on,
                        onClick = { onChange(q.copy(songTypes = if (on) q.songTypes - type else q.songTypes + type)) }
                    )
                }
            }
        }

        ImasListSection("サブスク") {
            ImasSegmented(
                labels = STREAMING_STATES.map { it.second },
                selection = STREAMING_STATES.indexOfFirst { it.first == q.streaming.state },
                onSelect = { i -> onChange(q.copy(streaming = q.streaming.copy(state = STREAMING_STATES[i].first))) },
                modifier = chipPadding
            )
        }

        ImasListSection("サービス") {
            ImasChipFlow(chipPadding) {
                STREAMING_SERVICES.forEach { (service, label) ->
                    val on = service in q.streaming.services
                    ImasFilterChip(
                        label = label,
                        selected = on,
                        onClick = {
                            val services = if (on) q.streaming.services - service else q.streaming.services + service
                            onChange(q.copy(streaming = q.streaming.copy(services = services)))
                        }
                    )
                }
            }
        }

        // 名前で選ぶ。値は文から拾った札も含めて出す (札はコアが組む。ここは鍵の形で行に振り分けるだけ)。
        ImasListSection("名前で選ぶ") {
            NameRow("歌唱", chips.namesWhere { it.startsWith("singer:") || it.contains(":by:") }) { onOpen(FilterPage.SINGERS) }
            NameRow("作詞・作曲・編曲", chips.namesWhere { it.startsWith("creator:") }) { onOpen(FilterPage.CREATORS) }
            NameRow("CDシリーズ", chips.namesWhere { it.startsWith("cd:") || it.startsWith("series:") }) { onOpen(FilterPage.CD_SERIES) }
            NameRow("ライブ", chips.namesWhere { it.startsWith("performed:") && (it.contains(":live:") || it.endsWith(":joint")) }) {
                onOpen(FilterPage.LIVE)
            }
            NameRow("会場", chips.namesWhere { it.contains(":venue:") }) { onOpen(FilterPage.VENUE) }
        }
    }

    ImasListSection("表示形式") {
        ImasSegmented(
            labels = listOf("楽曲", "アルバム", "シリーズ"),
            selection = SongListMode.entries.indexOf(listMode),
            onSelect = { onListMode(SongListMode.entries[it]) },
            modifier = chipPadding
        )
    }

    if (songsMode) {
        ImasListSection("現地回収") {
            ImasChipFlow(chipPadding) {
                listOf(null to "すべて", true to "回収済のみ", false to "未回収のみ").forEach { (value, label) ->
                    ImasFilterChip(
                        label = label,
                        selected = q.mine.collected == value,
                        onClick = { onChange(q.copy(mine = q.mine.copy(collected = value))) }
                    )
                }
            }
        }

        ImasListSection("マイマーク", footer = "チェック ON で AND 条件絞り込み") {
            ImasToggleRow(
                title = "担当アイドルの曲のみ",
                subtitle = "担当アイドルが歌唱者にいる曲だけ表示",
                isOn = q.mine.myPick,
                onCheckedChange = { onChange(q.copy(mine = q.mine.copy(myPick = it))) }
            )
            ImasToggleRow(
                title = "お気に入りのみ",
                isOn = q.mine.favorite,
                onCheckedChange = { onChange(q.copy(mine = q.mine.copy(favorite = it))) }
            )
            ImasToggleRow(
                title = "メモがある曲のみ",
                isOn = q.mine.note,
                onCheckedChange = { onChange(q.copy(mine = q.mine.copy(note = it))) }
            )
        }

        ImasListSection("歌詞", footer = "歌詞が登録されている曲だけを表示します (通信が必要)。") {
            ImasToggleRow(
                title = "歌詞がある曲のみ",
                isOn = q.has.lyrics,
                onCheckedChange = { onChange(q.copy(has = q.has.copy(lyrics = it))) }
            )
        }

        ImasListSection("並び順") {
            val options = remember { listOf(SORT_AUTO) + songSearchSortOptions(true) }
            ImasMenuRow(
                title = "並び順",
                options = options,
                selection = options.firstOrNull { it.key == q.sort.key } ?: SORT_AUTO,
                onSelect = {
                    // 並び順を変えたら方向は新しい並び順の既定へ戻す。
                    if (q.sort.key != it.key) onChange(q.copy(sort = SortCondition(key = it.key, ascending = null)))
                },
                label = { it.label }
            )
            SortDirectionRow(
                sortAscending = q.sort.ascending,
                onChange = { onChange(q.copy(sort = q.sort.copy(ascending = it))) }
            )
        }
    }

    ImasListSection("ブランド") {
        ImasBrandPicker(
            brands = brands,
            selection = q.brands.toSet(),
            onSelectionChange = { onChange(q.copy(brands = it.toList())) },
            modifier = chipPadding
        )
    }

    if (songsMode) {
        ImasListSection {
            ImasToggleRow(
                title = "ライブ限定曲を隠す",
                subtitle = "セトリにしか無い曲(カバー等)を一覧から隠します。既定 ON",
                isOn = q.hidden.excludeLiveOnly,
                onCheckedChange = { onChange(q.copy(hidden = q.hidden.copy(excludeLiveOnly = it))) }
            )
            ImasToggleRow(
                title = "「その他」を表示",
                subtitle = "歌枠で歌っただけのカバー等。既定では隠しています",
                isOn = q.hidden.includeOtherBrand,
                onCheckedChange = { onChange(q.copy(hidden = q.hidden.copy(includeOtherBrand = it))) }
            )
        }
        ImasListSection {
            ImasToggleRow(
                title = "リミックスを含む",
                subtitle = "アレンジ・リミックス曲を表示",
                isOn = q.hidden.includeRemixes,
                onCheckedChange = { onChange(q.copy(hidden = q.hidden.copy(includeRemixes = it))) }
            )
        }
        ImasListSection {
            ImasToggleRow(
                title = "KAMISABI収録のみ",
                subtitle = "音楽カードゲーム KAMISABI にカードがある曲だけ表示",
                isOn = q.hidden.kamisabiOnly,
                onCheckedChange = { onChange(q.copy(hidden = q.hidden.copy(kamisabiOnly = it))) }
            )
        }
    }

    ImasCardList(modifier = Modifier.padding(horizontal = DS.Space.screen, vertical = DS.Space.gap)) {
        ImasActionRow(title = "リセット", onClick = onReset)
    }
}

/** 「名前で選ぶ」の 1 行。未選択は「なし」。 */
@Composable
private fun NameRow(title: String, names: List<String>, onClick: () -> Unit) {
    ImasNavRow(
        title = title,
        value = when {
            names.isEmpty() -> "なし"
            names.size <= 2 -> names.joinToString("・")
            else -> "${names.take(2).joinToString("・")} 他${names.size - 2}"
        },
        onClick = onClick
    )
}

private fun List<SearchChip>.namesWhere(key: (String) -> Boolean): List<String> =
    filter { key(it.key) }.map { it.name }.distinct()

/**
 * シートが組む披露の条件 (ライブ・会場)。シートでは 1 つにまとめる
 * (ライブと会場を両方選んだら「そのライブのその会場での披露」)。
 */
private fun SongSearchQuery.sheetPerformed(): PerformedCondition =
    performed.firstOrNull() ?: PerformedCondition(
        lives = emptyList(), venues = emptyList(), by = emptyList(), `when` = null, joint = false, firstTime = false
    )

private fun SongSearchQuery.withSheetPerformed(transform: (PerformedCondition) -> PerformedCondition): SongSearchQuery {
    val next = transform(sheetPerformed())
    val empty = next.lives.isEmpty() && next.venues.isEmpty() && next.by.isEmpty() &&
        next.`when` == null && !next.joint && !next.firstTime
    val rest = performed.drop(1)
    return copy(performed = if (empty) rest else listOf(next) + rest)
}

/** 並び順の方向 (既定・昇順・降順)。「既定」= その並び順自身の既定。 */
@Composable
private fun SortDirectionRow(sortAscending: Boolean?, onChange: (Boolean?) -> Unit) {
    Row(
        modifier = Modifier.fillMaxWidth().heightIn(min = DS.Size.touch).padding(horizontal = DS.Space.rowH, vertical = DS.Space.rowVCompact),
        verticalAlignment = Alignment.CenterVertically
    ) {
        ImasText("方向", ImasTextRole.ROW_LABEL, modifier = Modifier.weight(1f))
        Row(horizontalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
            ImasFilterChip(label = "既定", selected = sortAscending == null, onClick = { onChange(null) })
            ImasFilterChip(label = "昇順", selected = sortAscending == true, onClick = { onChange(true) })
            ImasFilterChip(label = "降順", selected = sortAscending == false, onClick = { onChange(false) })
        }
    }
}

/** 作詞・作曲・編曲の名前を入れるページ。役割は すべて / 作詞 / 作曲 / 編曲 。 */
@Composable
private fun CreatorPickerPage(
    initial: CreatorCondition?,
    onBack: () -> Unit,
    onChange: (CreatorCondition?) -> Unit
) {
    val roles = listOf(CreatorRole.ANY to "すべて", CreatorRole.LYRICIST to "作詞", CreatorRole.COMPOSER to "作曲", CreatorRole.ARRANGER to "編曲")
    var name by remember { mutableStateOf(initial?.name.orEmpty()) }
    var role by remember { mutableStateOf(initial?.role ?: CreatorRole.ANY) }
    fun emit() = onChange(name.trim().takeIf { it.isNotEmpty() }?.let { CreatorCondition(name = it, role = role) })

    FilterPickerPage(title = "作詞・作曲・編曲", onBack = onBack) {
        ImasSegmented(
            labels = roles.map { it.second },
            selection = roles.indexOfFirst { it.first == role },
            onSelect = { role = roles[it].first; emit() },
            modifier = Modifier.fillMaxWidth().padding(horizontal = DS.Space.screen, vertical = DS.Space.gap)
        )
        com.fugaif.imaslivedb.ui.components.NameFilterField(
            prompt = "名前を入力",
            value = name,
            onValueChange = { name = it; emit() }
        )
    }
}
