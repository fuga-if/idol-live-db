package com.fugaif.imaslivedb.ui.events

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.clickable
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.AutoAwesome
import androidx.compose.material.icons.filled.CalendarMonth
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.ConfirmationNumber
import androidx.compose.material.icons.filled.Groups
import androidx.compose.material.icons.filled.HowToReg
import androidx.compose.material.icons.filled.OndemandVideo
import androidx.compose.material.icons.filled.Album
import androidx.compose.material.icons.outlined.OndemandVideo
import androidx.compose.material.icons.outlined.Album
import androidx.compose.material.icons.filled.LibraryMusic
import androidx.compose.material.icons.filled.Mic
import androidx.compose.material.icons.filled.MusicNote
import androidx.compose.material.icons.filled.MoreVert
import androidx.compose.material.icons.filled.Schedule
import androidx.compose.material.icons.filled.Share
import androidx.compose.material.icons.filled.Star
import androidx.compose.material.icons.filled.StarBorder
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel
import com.fugaif.imaslivedb.data.model.EventAttendance
import com.fugaif.imaslivedb.data.model.EventStats
import com.fugaif.imaslivedb.data.model.Idol
import com.fugaif.imaslivedb.data.model.Show
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.ui.designsystem.ImasAvatar
import com.fugaif.imaslivedb.ui.designsystem.ImasBadge
import com.fugaif.imaslivedb.ui.designsystem.ImasBadgeKind
import com.fugaif.imaslivedb.ui.designsystem.ImasCard
import com.fugaif.imaslivedb.ui.designsystem.ImasCardList
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyState
import com.fugaif.imaslivedb.ui.components.safeHttp
import com.fugaif.imaslivedb.ui.designsystem.ImasLabeledRow
import com.fugaif.imaslivedb.ui.designsystem.ImasNote
import com.fugaif.imaslivedb.ui.designsystem.ImasRowDivider
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeader
import com.fugaif.imaslivedb.ui.designsystem.ImasStatGrid
import com.fugaif.imaslivedb.ui.designsystem.ImasStatTile
import com.fugaif.imaslivedb.ui.designsystem.ImasPriceList
import com.fugaif.imaslivedb.ui.designsystem.ImasPriceRow
import com.fugaif.imaslivedb.ui.designsystem.ImasToggleRow
import com.fugaif.imaslivedb.data.model.ShowTicket
import com.fugaif.imaslivedb.data.model.VenueDirectory
import com.fugaif.imaslivedb.ui.filtered.ShowFilterKind
import uniffi.imas_core.formatYen
import uniffi.imas_core.ticketArchive
import uniffi.imas_core.ticketKindLabel
import uniffi.imas_core.ticketPriceRanges
import uniffi.imas_core.ticketsForKind
import com.fugaif.imaslivedb.ui.filtered.EventFilterKind
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasText
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import com.fugaif.imaslivedb.ui.theme.imasRowPress
import com.fugaif.imaslivedb.ui.theme.imasTheme
import com.fugaif.imaslivedb.ui.theme.imasThemeForBrand
import com.fugaif.imaslivedb.ui.theme.penlight
import kotlinx.coroutines.launch
import java.time.LocalDate
import uniffi.imas_core.TicketSaleStage
import com.fugaif.imaslivedb.data.local.localWrite
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.ui.schedule.weekdayShortName
import java.time.Instant
import uniffi.imas_core.ticketApplicationChoices
import uniffi.imas_core.ticketApplicationLabel
import uniffi.imas_core.TicketApplication

// 公演の画面の「出演」「公演情報」タブのうち、ライブ全体のこと (出演者・数・チケット受付・投票・衣装・
// ブランドと年度)。以前はライブの画面 (EventDetailScreen) のタブだった。iOS `EventCastPanel` /
// `ShowPageInfoPanel` と対。

// MARK: - Panel 1: 出演

/**
 * 出演。[focusShowId] は日の切り替えで選んでいる公演で、渡すと主演・ゲスト・出演者をその日のぶんだけにする
 * (欠席は残す。iOS `EventCastPanel.focusShowId`)。
 */
internal fun LazyListScope.castSection(
    state: EventDetailUiState,
    seed: String?,
    brand: String?,
    focusShowId: String?,
    onIdolClick: (String) -> Unit
) {
    val attendance = state.attendance
    if (attendance == null || attendance.brandIdols.isEmpty()) {
        item {
            ImasEmptyState(
                icon = Icons.Filled.Groups,
                title = L10n.Events.pageNoCastTitle.resolve(),
                message = L10n.Events.pageNoCastMessage.resolve(),
                seed = seed, brand = brand
            )
        }
        return
    }

    // ImasSectionHeader は左右の余白を自分で持つので、見出しを含む Column には重ねて
    // padding を足さない (足すと二重になる)。見出しの下に置く中身の側だけ screen 幅を与える。
    if (attendance.leadIdols.isNotEmpty()) {
        item {
            Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
                ImasSectionHeader(
                    title = L10n.Events.castLead.resolve(),
                    count = if (attendance.leadIdols.size > 1) L10n.Events.castCount(count = attendance.leadIdols.size).resolve() else null,
                    tight = true
                )
                RoleSection(
                    attendance, attendance.leadByShow, attendance.leadIdols, ImasBadgeKind.LEAD, L10n.Events.castLead.resolve(), seed, brand, focusShowId, onIdolClick,
                    modifier = Modifier.padding(horizontal = DS.Space.screen)
                )
            }
        }
    }
    if (attendance.guestIdols.isNotEmpty()) {
        item {
            Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
                ImasSectionHeader(
                    title = L10n.Events.castGuest.resolve(),
                    count = if (attendance.guestIdols.size > 1) L10n.Events.castCount(count = attendance.guestIdols.size).resolve() else null,
                    tight = true
                )
                RoleSection(
                    attendance, attendance.guestByShow, attendance.guestIdols, ImasBadgeKind.GUEST, L10n.Events.castGuest.resolve(), seed, brand, focusShowId, onIdolClick,
                    modifier = Modifier.padding(horizontal = DS.Space.screen)
                )
            }
        }
    }
    if (attendance.isFullAttendance) {
        item { FullAttendanceBanner(attendance, Modifier.fillMaxWidth().padding(horizontal = DS.Space.screen)) }
    }
    // 出演者の塊。複数日は日付ごと (DAY の見出し)、単日は「出演」、最後に「欠席」。
    // 塊の切り方・並びはコア (attendance_groups)。日付ごとの塊だけ、主演・ゲストと同じ
    // DAY の見出し (札 + 日付 + 公演名) にして人数を添える。
    val present = attendance.presentIdols.mapTo(mutableSetOf()) { it.id }
    val groups = if (focusShowId != null && attendance.shows.size > 1) {
        attendance.groups.filter { it.showId == null || it.showId == focusShowId }
    } else {
        attendance.groups
    }
    items(groups, key = { it.id }) { group ->
        Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
            val show = group.showId?.let { id -> attendance.shows.firstOrNull { it.id == id } }
            if (show != null) {
                val index = attendance.shows.indexOf(show)
                Row(
                    modifier = Modifier.padding(horizontal = DS.Space.screen),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(DS.Space.gapTight)
                ) {
                    DayHeader(index, show, Modifier.weight(1f, fill = true))
                    ImasText(L10n.Events.castCount(count = group.idols.size).resolve(), role = ImasTextRole.META)
                }
            } else {
                ImasSectionHeader(title = group.label, count = L10n.Events.castCount(count = group.idols.size).resolve(), tight = true)
            }
            ImasCard(modifier = Modifier.padding(horizontal = DS.Space.screen)) {
                AvatarGrid(
                    idols = group.idols, chipKind = null, chipText = null, seed = seed, brand = brand,
                    onClick = onIdolClick, dim = { idol -> idol.id !in present }
                )
            }
        }
    }
}

@Composable
private fun RoleSection(
    attendance: EventAttendance,
    byShow: Map<String, Set<String>>,
    allIdols: List<Idol>,
    chipKind: ImasBadgeKind,
    chipText: String,
    seed: String?,
    brand: String?,
    focusShowId: String?,
    onIdolClick: (String) -> Unit,
    modifier: Modifier = Modifier
) {
    if (attendance.shows.size > 1) {
        Column(modifier, verticalArrangement = Arrangement.spacedBy(DS.Space.card)) {
            attendance.shows.forEachIndexed { idx, show ->
                if (focusShowId != null && show.id != focusShowId) return@forEachIndexed
                val ids = byShow[show.id] ?: emptySet()
                val dayIdols = allIdols.filter { it.id in ids }
                if (dayIdols.isNotEmpty()) {
                    Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight)) {
                        DayHeader(idx, show)
                        ImasCard {
                            AvatarGrid(dayIdols, chipKind, chipText, seed, brand, onIdolClick)
                        }
                    }
                }
            }
        }
    } else {
        ImasCard(modifier = modifier) {
            AvatarGrid(allIdols, chipKind, chipText, seed, brand, onIdolClick)
        }
    }
}

/** DAY 見出し: 「DAYn」札 (墨塗り) + 日付(M/D(曜)) + 公演名。 */
@Composable
private fun DayHeader(index: Int, show: Show, modifier: Modifier = Modifier) {
    Row(
        modifier,
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(DS.Space.gapTight)
    ) {
        ImasBadge(text = "DAY${index + 1}", kind = ImasBadgeKind.LEAD)
        shortDate(show.date)?.let { ImasText(it, role = ImasTextRole.META) }
        if (show.name.isNotEmpty() && show.name != "DAY${index + 1}") {
            ImasText(show.name, role = ImasTextRole.META, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
    }
}

/** "2026-09-19" → "9/19(土)"。パース不能なら null。 */
private fun shortDate(ymd: String): String? {
    val date = runCatching { LocalDate.parse(ymd) }.getOrNull() ?: return null
    return "${date.monthValue}/${date.dayOfMonth}(${weekdayShortName(date.dayOfWeek)})"
}

@Composable
private fun FullAttendanceBanner(attendance: EventAttendance, modifier: Modifier = Modifier) {
    ImasCard(modifier = modifier) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Icon(Icons.Filled.AutoAwesome, contentDescription = null, tint = DS.warning, modifier = Modifier.size(18.dp))
            Spacer(Modifier.width(DS.Space.gap))
            ImasText(L10n.Events.castFull.resolve(), role = ImasTextRole.CARD_TITLE, modifier = Modifier.weight(1f))
            ImasText(L10n.Events.castRatio(present = attendance.brandIdols.size, all = attendance.brandIdols.size).resolve(), role = ImasTextRole.NOTE)
        }
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun AvatarGrid(
    idols: List<Idol>,
    chipKind: ImasBadgeKind?,
    chipText: String?,
    seed: String?,
    brand: String?,
    onClick: (String) -> Unit,
    dim: (Idol) -> Boolean = { false }
) {
    FlowRow(horizontalArrangement = Arrangement.spacedBy(DS.Space.card), verticalArrangement = Arrangement.spacedBy(DS.Space.card)) {
        idols.forEach { idol ->
            val faded = dim(idol)
            Column(
                modifier = Modifier.width(64.dp).clickable { onClick(idol.id) }.alpha(if (faded) 0.45f else 1f),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight)
            ) {
                ImasAvatar(label = idol.shortName, seed = idol.color, brand = idol.brandId, size = 52.dp, entityId = idol.id)
                if (chipKind != null && !chipText.isNullOrEmpty()) {
                    ImasBadge(chipText, kind = chipKind, seed = seed, brand = brand)
                }
                ImasText(
                    idol.shortName, role = ImasTextRole.META, color = DS.ink,
                    maxLines = 1, overflow = TextOverflow.Ellipsis
                )
            }
        }
    }
}

// MARK: - Panel 2: 情報

internal fun LazyListScope.infoSection(
    state: EventDetailUiState,
    seed: String?,
    brand: String?,
    brandId: String?,
    onFilteredEventsClick: (String, String) -> Unit,
    onCostumeClick: (String) -> Unit,
    eventId: String,
    onPollClick: (String) -> Unit,
    /** 円盤を持っている印 (ライブに付ける)。始まったライブだけ渡す (規則はコア `viewingMarksOffered`)。null なら出さない。 */
    discOn: Boolean? = null,
    onDiscChange: (Boolean) -> Unit = {}
) {
    state.stats?.let { stats ->
        item { StatsGrid(stats, seed, brand) }
    }
    if (state.ticketSales.isNotEmpty() || safeHttp(state.ticketUrl) != null || state.isFutureEvent) {
        item { TicketInfoSection(state, seed, brand) }
    }
    // このライブ (と各公演) が主役のみんなの投票。
    item(key = "polls") {
        com.fugaif.imaslivedb.ui.polls.PollSubjectSection(
            subjects = listOf(com.fugaif.imaslivedb.data.community.CommunityApi.PollSubject(uniffi.imas_core.PollSubjectKind.EVENT, eventId)) +
                state.shows.map { com.fugaif.imaslivedb.data.community.CommunityApi.PollSubject(uniffi.imas_core.PollSubjectKind.SHOW, it.id) },
            onOpenPoll = onPollClick
        )
    }
    // 衣装。行は衣装単位で、押すとイベントをまたいだ着用公演へ。
    state.costumes?.let { costumes ->
        item(key = "costumes") { EventCostumesSection(costumes, brandId, onCostumeClick) }
    }
    if (discOn != null) {
        item(key = "disc") {
            ImasCardList(modifier = Modifier.padding(horizontal = DS.Space.screen)) {
                ImasToggleRow(title = L10n.Events.infoOwnsDisc.resolve(), isOn = discOn, onCheckedChange = onDiscChange, icon = Icons.Filled.Album)
            }
        }
    }
    if (state.brandShortName != null || firstShowYear(state) != null) {
        item { MetaSection(state, seed, brand, brandId, onFilteredEventsClick) }
    }
}

@Composable
private fun StatsGrid(stats: EventStats, seed: String?, brand: String?) {
    ImasStatGrid(modifier = Modifier.padding(horizontal = DS.Space.screen), columns = 2) {
        ImasStatTile(Icons.Filled.Mic, "${stats.showCount}", L10n.Community.recordShow.resolve(), seed = seed, brand = brand)
        ImasStatTile(Icons.Filled.LibraryMusic, "${stats.totalSongs}", L10n.Events.infoTotalSongs.resolve(), seed = seed, brand = brand)
        ImasStatTile(Icons.Filled.MusicNote, "${stats.uniqueSongs}", L10n.Events.infoUniqueSongs.resolve(), seed = seed, brand = brand)
        ImasStatTile(Icons.Filled.Groups, "${stats.castCount}", L10n.Events.infoCast.resolve(), seed = seed, brand = brand)
    }
}

@Composable
private fun TicketInfoSection(state: EventDetailUiState, seed: String?, brand: String?) {
    val uriHandler = LocalUriHandler.current
    val context = LocalContext.current
    val marks = remember { AppModule.from(context).userMarkRepository }
    val scope = rememberCoroutineScope()
    // 自分の申込の記録 (端末ローカル)。付け替えたらその場で読み直す。
    var applications by remember { mutableStateOf<Map<String, TicketApplication>>(emptyMap()) }
    LaunchedEffect(state.ticketSales) { applications = marks.ticketApplications() }
    val hasAny = state.ticketSales.isNotEmpty() || safeHttp(state.ticketUrl) != null
    Column(verticalArrangement = Arrangement.spacedBy(DS.Space.header)) {
        // ImasSectionHeader は左右の余白を自分で持つので、追加の padding は付けない (二重になる)。
        ImasSectionHeader(title = L10n.Events.infoSales.resolve(), tight = true)
        ImasCardList(modifier = Modifier.padding(horizontal = DS.Space.screen)) {
            var shown = false
            state.ticketSales.forEach { sale ->
                if (shown) ImasRowDivider(inset = DS.Space.rowH)
                TicketSaleRow(sale, seed, brand, applications[sale.id]) { next ->
                    scope.launch {
                        marks.setTicketApplication(sale.id, next)
                        applications = marks.ticketApplications()
                    }
                }
                shown = true
            }
            safeHttp(state.ticketUrl)?.let { url ->
                if (shown) ImasRowDivider(inset = DS.Space.rowH)
                TicketUrlRow(url, seed, brand) { uriHandler.openUri(url) }
                shown = true
            }
            if (!hasAny) {
                ImasNote(
                    L10n.Events.infoSalesEmpty.resolve(),
                    modifier = Modifier.padding(horizontal = DS.Space.rowH, vertical = DS.Space.rowVCompact)
                )
            }
        }
    }
}

@Composable
private fun TicketUrlRow(url: String, seed: String?, brand: String?, onClick: () -> Unit) {
    val t = imasThemeForBrand(seed, brand)
    Row(
        Modifier.fillMaxWidth().imasRowPress(onClick = onClick)
            .padding(horizontal = DS.Space.rowH, vertical = DS.Space.rowVCompact),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(DS.Space.gap)
    ) {
        Icon(Icons.Filled.ConfirmationNumber, contentDescription = null, tint = t.accent, modifier = Modifier.size(16.dp))
        ImasText(L10n.Events.infoOpenOfficialTicket.resolve(), role = ImasTextRole.ROW_LABEL, color = t.accent)
    }
}

/**
 * チケット受付 1 件の行。種別・段階・期間・当落・申込リンクをまとめて出す。
 * 表示文字列 (kindLabel / stageLabel / periodLabel / resultLabel) は共有コアが確定させた
 * ものをそのまま出す (画面で組み立て直さない)。
 */
@Composable
private fun TicketSaleRow(
    sale: uniffi.imas_core.TicketSale,
    seed: String?,
    brand: String?,
    application: TicketApplication?,
    onSetApplication: (TicketApplication?) -> Unit
) {
    val uriHandler = LocalUriHandler.current
    val t = imasThemeForBrand(seed, brand)
    Column(
        Modifier.fillMaxWidth().padding(horizontal = DS.Space.rowH, vertical = DS.Space.rowVCompact),
        verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight)
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(DS.Space.gapTight)) {
            // 段階 (受付中・結果待ち・受付前・終了) は状態なので札に、種別 (最速先行・一般 等) は
            // 添え字にする (§10.1: 札は状態を表す)。stage は今回 Android の binding に加わった値。
            ImasBadge(sale.stageLabel, kind = stageBadgeKind(sale.stage))
            application?.let { ImasBadge(ticketApplicationLabel(sale.kind, it), kind = ticketApplicationBadgeKind(it)) }
            ImasText(sale.name, role = ImasTextRole.ROW_LABEL, maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f))
            ImasText(sale.kindLabel, role = ImasTextRole.META)
        }
        if (sale.showLabels.isNotEmpty()) {
            ImasText(sale.showLabels.joinToString(" / "), role = ImasTextRole.META)
        }
        sale.periodLabel?.let { ImasText(it, role = ImasTextRole.NOTE) }
        sale.resultLabel?.let { ImasText(L10n.Events.infoLotteryResult(date = it).resolve(), role = ImasTextRole.NOTE) }
        safeHttp(sale.url)?.let { url ->
            Row(
                modifier = Modifier.imasRowPress(onClick = { uriHandler.openUri(url) }),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(DS.Space.gapTight)
            ) {
                Icon(Icons.Filled.ConfirmationNumber, contentDescription = null, tint = t.accent, modifier = Modifier.size(14.dp))
                ImasText(L10n.Events.infoOpenSale.resolve(), role = ImasTextRole.NOTE, color = t.accent)
            }
        }
        TicketApplicationMenu(sale, application, t.accent, onSetApplication)
    }
}

/**
 * 自分の申込の記録を付ける口 (iOS `ticketApplicationMenu`)。選べる段階 (当選・落選は当落発表の日から) は
 * コアが決める。端末にだけ残る本人の記録なので、ログインは要らない。
 */
@Composable
private fun TicketApplicationMenu(
    sale: uniffi.imas_core.TicketSale,
    current: TicketApplication?,
    accent: androidx.compose.ui.graphics.Color,
    onSet: (TicketApplication?) -> Unit
) {
    var open by remember { mutableStateOf(false) }
    val choices = remember(sale, open) {
        ticketApplicationChoices(sale.kind, sale.stage, sale.resultAt, Instant.now().epochSecond)
    }
    Box {
        Row(
            modifier = Modifier.imasRowPress(onClick = { open = true }),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(DS.Space.gapTight)
        ) {
            Icon(Icons.Filled.ConfirmationNumber, contentDescription = null, tint = accent, modifier = Modifier.size(14.dp))
            ImasText(if (current == null) L10n.Events.infoRecordAdd.resolve() else L10n.Events.infoRecordChange.resolve(), role = ImasTextRole.NOTE, color = accent)
        }
        DropdownMenu(expanded = open, onDismissRequest = { open = false }) {
            choices.forEach { choice ->
                DropdownMenuItem(
                    text = { Text(ticketApplicationLabel(sale.kind, choice), color = DS.ink) },
                    trailingIcon = if (choice == current) {
                        { Icon(Icons.Filled.Check, contentDescription = null, tint = DS.ink) }
                    } else null,
                    onClick = { open = false; onSet(choice) }
                )
            }
            if (current != null) {
                DropdownMenuItem(
                    text = { Text(L10n.Events.infoRecordRemove.resolve(), color = DS.danger) },
                    onClick = { open = false; onSet(null) }
                )
            }
        }
    }
}

/** 申込の記録の札 (iOS と同じ対応)。当選は自分の記録の塗り、落選は薄字、申込済みは灰の線。 */
private fun ticketApplicationBadgeKind(application: TicketApplication): ImasBadgeKind = when (application) {
    TicketApplication.APPLIED -> ImasBadgeKind.GUEST
    TicketApplication.WON -> ImasBadgeKind.POSITIVE
    TicketApplication.LOST -> ImasBadgeKind.NEGATIVE
}

/**
 * 段階の札の種類。受付中/結果待ちは「墨の線」(§10.1 `.attention` が受付中を例示)、
 * 受付前/終了は「灰」(`.neutral` が終了・未定を例示)。色の数を増やさない (iOS と同じ対応)。
 */
private fun stageBadgeKind(stage: TicketSaleStage): ImasBadgeKind = when (stage) {
    TicketSaleStage.OPEN, TicketSaleStage.AWAITING_RESULT -> ImasBadgeKind.ATTENTION
    TicketSaleStage.UPCOMING, TicketSaleStage.ENDED -> ImasBadgeKind.NEUTRAL
}

@Composable
private fun MetaSection(
    state: EventDetailUiState,
    seed: String?,
    brand: String?,
    brandId: String?,
    onFilteredEventsClick: (String, String) -> Unit
) {
    ImasCardList(modifier = Modifier.padding(horizontal = DS.Space.screen)) {
        var shown = false
        state.brandShortName?.let { name ->
            if (shown) ImasRowDivider(inset = DS.Space.rowH)
            // brand_id がまだ解決できていない間は押せない普通の行にしておく
            // (押せる見た目だけ出して何も起きない方が悪い)。
            ImasLabeledRow(
                key = L10n.Events.infoBrand.resolve(), value = name, seed = seed, brand = brand,
                tappable = brandId != null,
                onClick = brandId?.let { id -> { onFilteredEventsClick(EventFilterKind.BRAND, id) } }
            )
            shown = true
        }
        firstShowYear(state)?.let { year ->
            if (shown) ImasRowDivider(inset = DS.Space.rowH)
            ImasLabeledRow(
                key = L10n.Events.infoYear.resolve(), value = L10n.Events.infoYearValue(year = year.toString()).resolve(), seed = seed, brand = brand,
                tappable = true,
                onClick = { onFilteredEventsClick(EventFilterKind.YEAR, year.toString()) }
            )
        }
    }
}

private fun firstShowYear(state: EventDetailUiState): Int? {
    val date = state.shows.firstOrNull()?.date ?: return null
    return if (date.length >= 4) date.take(4).toIntOrNull() else null
}

// MARK: - その日の公演 (会場・キャパ・配信・日付・チケットの価格)

/**
 * 会場 / キャパ / 配信 / 日付 のカード。会場と日付は「同じ条件の公演」への入口になる。
 *
 * 会場は ID で持つ (表記ゆれで同じ会場が分断されないように) ので、ID を持たない古い公演では
 * 押せない普通の行に落とす — 生の会場文字列でも引けはするが、押した先が表記ゆれで
 * 分断された一部だけになり、「この会場での公演」という約束を守れないため。
 * キャパはホール指定があればホール側を優先 ([VenueDirectory.capacity])。
 */
@Composable
internal fun VenueDateCard(
    show: Show,
    venues: VenueDirectory,
    brandId: String?,
    onFilteredShowsClick: (String, String) -> Unit
) {
    ImasCardList(modifier = Modifier.padding(horizontal = DS.Space.screen)) {
        var shown = false
        val venueId = show.venueId?.takeIf { it.isNotEmpty() }
        val venueLabel = venues.displayName(show) ?: show.venue
        if (!venueLabel.isNullOrEmpty()) {
            ImasLabeledRow(
                key = L10n.Events.infoVenue.resolve(), value = venueLabel, brand = brandId,
                tappable = venueId != null,
                onClick = venueId?.let { id -> { onFilteredShowsClick(ShowFilterKind.VENUE, id) } }
            )
            shown = true
        }
        // キャパが分かる会場では規模も出す (ホール指定があればホール側を優先)。
        venues.capacity(show)?.let { cap ->
            if (shown) ImasRowDivider(inset = DS.Space.rowH)
            ImasLabeledRow(key = L10n.Events.infoCapacity.resolve(), value = L10n.Events.infoCapacityValue(count = "%,d".format(cap)).resolve(), mono = true, brand = brandId)
            shown = true
        }
        show.streamPlatform?.takeIf { it.isNotBlank() }?.let { stream ->
            if (shown) ImasRowDivider(inset = DS.Space.rowH)
            ImasLabeledRow(key = L10n.Events.infoStream.resolve(), value = stream, brand = brandId)
            shown = true
        }
        if (show.date.isNotEmpty()) {
            if (shown) ImasRowDivider(inset = DS.Space.rowH)
            ImasLabeledRow(
                key = L10n.Events.infoDate.resolve(), value = show.date, brand = brandId, tappable = true,
                onClick = { onFilteredShowsClick(ShowFilterKind.DATE, show.date) }
            )
        }
    }
}

/**
 * この公演のチケット価格の表 (iOS `ShowPageInfoPanel.priceRows`)。価格帯 (複数券種) は内訳行を従える。
 * 券種の絞り込み・並び・価格帯・推定の札は共有コア (`domain/ticket_prices.rs`) が一本で決める。
 */
@Composable
internal fun ShowTicketPrices(tickets: List<ShowTicket>) {
    val coreTickets = remember(tickets) { tickets.map { it.toCore() } }
    // アーカイブ視聴期間の一行は今の時刻で変わるので remember で固めない (iOS も描画ごとに引く)。
    val now = System.currentTimeMillis() / 1000
    val rows = buildList {
        ticketPriceRanges(coreTickets).forEach { range ->
            val banded = range.count.toInt() > 1
            if (banded) {
                add(ImasPriceRow(
                    id = "range-${range.kind}", label = ticketKindLabel(range.kind), amount = range.label,
                    note = if (range.hasEstimate) L10n.Events.infoPriceEstimated.resolve() else null
                ))
            }
            ticketsForKind(coreTickets, range.kind).forEach { ticket ->
                add(ImasPriceRow(
                    id = ticket.id,
                    label = if (banded) {
                        if (ticket.isEstimate) L10n.Events.infoTicketEstimated(name = ticket.name).resolve() else ticket.name
                    } else {
                        "${ticketKindLabel(range.kind)}・${ticket.name}"
                    },
                    amount = formatYen(ticket.price),
                    note = ticketArchive(ticket, now)?.note,
                    indented = banded
                ))
            }
        }
    }
    Column(
        Modifier.fillMaxWidth().padding(horizontal = DS.Space.screen),
        verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight)
    ) {
        ImasText(L10n.Events.editTicket.resolve(), role = ImasTextRole.SECTION_LABEL)
        ImasPriceList(rows = rows)
    }
}
