package com.fugaif.imaslivedb.ui.producercard

import com.fugaif.imaslivedb.ui.designsystem.ImasRowDivider
import com.fugaif.imaslivedb.ui.designsystem.ImasStubDate
import com.fugaif.imaslivedb.ui.designsystem.ImasStubRow
import com.fugaif.imaslivedb.ui.designsystem.ImasBadgeKind
import com.fugaif.imaslivedb.ui.designsystem.ImasBadgeSpec
import uniffi.imas_core.cardMeetingRestorable
import uniffi.imas_core.cardMeetingViews
import uniffi.imas_core.CardMeetingView
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.automirrored.filled.Undo
import androidx.compose.material.icons.filled.ConfirmationNumber
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.filled.ErrorOutline
import androidx.compose.material.icons.filled.MoreHoriz
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalUriHandler
import coil3.compose.AsyncImage
import com.fugaif.imaslivedb.data.model.ProducerCardShowInfo
import com.fugaif.imaslivedb.data.model.ReceivedProducerCard
import com.fugaif.imaslivedb.data.producercard.ProducerCardAssembler
import com.fugaif.imaslivedb.data.producercard.ProducerCardInbox
import com.fugaif.imaslivedb.data.repository.LedgerShowOption
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.designsystem.ImasActionRow
import com.fugaif.imaslivedb.ui.designsystem.ImasCard
import com.fugaif.imaslivedb.ui.designsystem.ImasCardList
import com.fugaif.imaslivedb.ui.designsystem.ImasCardStyle
import com.fugaif.imaslivedb.ui.designsystem.ImasConfirmDestructive
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyState
import com.fugaif.imaslivedb.ui.designsystem.ImasErrorAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasInlineLoading
import com.fugaif.imaslivedb.ui.designsystem.ImasPage
import com.fugaif.imaslivedb.ui.designsystem.ImasRowPosition
import com.fugaif.imaslivedb.ui.designsystem.ImasSection
import com.fugaif.imaslivedb.ui.designsystem.ImasValueRow
import com.fugaif.imaslivedb.ui.ledger.LedgerShowPickerSheet
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.designsystem.ImasProducerCard
import com.fugaif.imaslivedb.ui.designsystem.ImasProducerCardDetails
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import uniffi.imas_core.CardCommon
import uniffi.imas_core.ProducerCard
import uniffi.imas_core.producerCardCommon

/**
 * 受け取った名刺 1 枚。iOS `ReceivedCardDetailView` の移植。相手の名刺 (自分の名刺と同じ部品)・
 * あなたとの共通点・メモ・紙の名刺の写真。
 *
 * 共通点 (同じ担当・同じ公演にいた回数・はじめて同じ会場) はコア (`producerCardCommon`)。
 * 公演の行を押すとその公演のセトリへ。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ReceivedCardDetailScreen(
    cardId: String,
    onBack: () -> Unit,
    onOpenIdol: (String) -> Unit,
    onOpenShow: (String) -> Unit
) {
    val context = LocalContext.current
    val module = remember { AppModule.from(context) }
    val uriHandler = LocalUriHandler.current
    val scope = rememberCoroutineScope()

    var row by remember { mutableStateOf<ReceivedProducerCard?>(null) }
    var card by remember { mutableStateOf<ProducerCard?>(null) }
    var common by remember { mutableStateOf<CardCommon?>(null) }
    var meetings by remember { mutableStateOf<List<CardMeetingView>>(emptyList()) }
    var directory by remember { mutableStateOf(ProducerCardDirectory()) }
    var images by remember { mutableStateOf(ReceivedCardImages()) }
    var myOshi by remember { mutableStateOf<Set<String>>(emptySet()) }
    var showOptions by remember { mutableStateOf<List<LedgerShowOption>>(emptyList()) }
    var loaded by remember { mutableStateOf(false) }

    var editingMemo by remember { mutableStateOf(false) }
    var pickingShow by remember { mutableStateOf(false) }
    var confirmDelete by remember { mutableStateOf(false) }
    var menuOpen by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    // 「この時の名刺に戻す」の確認中の記録。
    var restoringMeeting by remember { mutableStateOf<CardMeetingView?>(null) }

    suspend fun load() {
        val found = module.producerCardRepository.receivedCard(cardId)
        if (found == null) {
            row = null
            loaded = true
            return
        }
        val decoded = found.card
        val record = runCatching { ProducerCardAssembler.loadMyRecord(module) }.getOrNull()
        val c = if (decoded != null && record != null) {
            producerCardCommon(decoded, record.oshiIds, record.summary.attendedPast)
        } else null
        val views = cardMeetingViews(module.producerCardRepository.meetings(cardId).map { it.record })
        val showIds = listOfNotNull(found.showId, decoded?.nextShowId, c?.sharedShowIds?.firstOrNull()) +
            views.mapNotNull { it.showId }
        directory = ProducerCardDirectory.load(module, decoded?.oshiIdolIds.orEmpty(), showIds)
        showOptions = runCatching { module.expenseRepository.attendedShowOptions() }.getOrDefault(emptyList())
        images = withContext(Dispatchers.IO) { ReceivedCardImages.load(context, found.id, decoded?.oshiIdolIds.orEmpty()) }
        myOshi = record?.oshiIds.orEmpty().toSet()
        common = c
        meetings = views
        row = found
        card = decoded
        loaded = true
    }

    LaunchedEffect(cardId) { load() }
    LaunchedEffect(cardId) { ProducerCardInbox.changes.collect { load() } }

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(card?.name ?: L10n.ProducerCard.detailTitle.text()) },
                navigationIcon = {
                    IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = L10n.Common.actionBack.text()) }
                },
                actions = {
                    Box {
                        IconButton(onClick = { menuOpen = true }) { Icon(Icons.Filled.MoreHoriz, contentDescription = L10n.ProducerCard.detailMoreA11y.text()) }
                        DropdownMenu(expanded = menuOpen, onDismissRequest = { menuOpen = false }) {
                            DropdownMenuItem(
                                text = { Text(L10n.ProducerCard.detailChangeShow.text()) },
                                leadingIcon = { Icon(Icons.Filled.ConfirmationNumber, contentDescription = null) },
                                onClick = { menuOpen = false; pickingShow = true }
                            )
                            DropdownMenuItem(
                                text = { Text(L10n.ProducerCard.detailDelete.text(), color = DS.danger) },
                                leadingIcon = { Icon(Icons.Filled.Delete, contentDescription = null, tint = DS.danger) },
                                onClick = { menuOpen = false; confirmDelete = true }
                            )
                        }
                    }
                }
            )
        }
    ) { padding ->
        ImasPage(modifier = Modifier.padding(padding)) {
            val r = row
            val c = card
            when {
                r != null && c != null -> {
                    val content = rememberProducerCardContent(
                        card = c, directory = directory, sharedWith = myOshi,
                        imageUrls = images.oshi,
                        portraitUrl = images.portraitUrl,
                        portraitSource = images.portraitSource,
                        face = images.face,
                        payload = r.payload,
                        stickers = ProducerCardDisplay.stickers(images.stickers)
                    )
                    ImasProducerCard(content)
                    ImasProducerCardDetails(
                        content,
                        onOpenLink = { link -> runCatching { uriHandler.openUri(link.url) } },
                        onOpenOshi = { oshi -> onOpenIdol(oshi.id) }
                    )
                    CommonSection(r, common, directory, onOpenShow, onPickShow = { pickingShow = true })
                    MeetingsSection(meetings, directory, r, onRestore = { restoringMeeting = it })
                    ImasSection(L10n.ProducerCard.memo.text(), actionTitle = L10n.Common.actionEdit.text(), actionIcon = Icons.Filled.Edit, onAction = { editingMemo = true }) {
                        ImasCard {
                            val memo = r.memo
                            Text(
                                memo ?: L10n.ProducerCard.detailMemoEmpty.text(),
                                style = if (memo == null) ImasTextRole.NOTE.style else ImasTextRole.BODY.style,
                                color = if (memo == null) ImasTextRole.NOTE.color else ImasTextRole.BODY.color,
                                modifier = Modifier.fillMaxWidth()
                            )
                        }
                    }
                    PhotoSection(images.paperPhotos)
                }
                loaded -> ImasCard {
                    ImasEmptyState(
                        icon = Icons.Filled.ErrorOutline,
                        title = L10n.ProducerCard.receiveFailed.text(),
                        message = L10n.ProducerCard.detailFailedMessage.text()
                    )
                }
                else -> ImasInlineLoading()
            }
        }
    }

    if (editingMemo) row?.let { CardMemoEditorSheet(card = it, onDismiss = { editingMemo = false }) }
    if (pickingShow) {
        LedgerShowPickerSheet(
            options = showOptions,
            onPick = { option ->
                pickingShow = false
                val current = row ?: return@LedgerShowPickerSheet
                scope.launch {
                    // 最後に会った記録の公演を変える (名刺の行にも写す)。
                    runCatching {
                        module.producerCardRepository.changeLatestMeetingShow(current.id, option?.id, option?.date)
                        ProducerCardInbox.changed()
                    }
                        .onFailure { error = it.message ?: L10n.ProducerCard.imageSaveFailed.text() }
                }
            },
            onDismiss = { pickingShow = false }
        )
    }
    ImasConfirmDestructive(
        title = L10n.ProducerCard.detailDeleteConfirm.text(),
        isPresented = confirmDelete,
        onDismiss = { confirmDelete = false },
        message = L10n.ProducerCard.detailDeleteMessage.text(),
        onConfirm = {
            confirmDelete = false
            val current = row ?: return@ImasConfirmDestructive
            scope.launch {
                runCatching { ProducerCardInbox.delete(context, current) }
                    .onSuccess { onBack() }
                    .onFailure { error = it.message ?: L10n.ProducerCard.actionDeleteFailed.text() }
            }
        }
    )
    ImasConfirmDestructive(
        title = L10n.ProducerCard.detailRestoreConfirm.text(),
        isPresented = restoringMeeting != null,
        onDismiss = { restoringMeeting = null },
        actionTitle = L10n.ProducerCard.detailRestore.text(),
        message = restoringMeeting?.let { L10n.ProducerCard.detailRestoreMessage(date = it.date).text() },
        onConfirm = {
            val meeting = restoringMeeting ?: return@ImasConfirmDestructive
            restoringMeeting = null
            scope.launch {
                runCatching { module.producerCardRepository.restorePayload(cardId, meeting.id) }
                    .onSuccess { ProducerCardInbox.changed() }
                    .onFailure { error = it.message ?: L10n.ProducerCard.detailFixFailed.text() }
            }
        }
    )
    ImasErrorAlert(message = error, onDismiss = { error = null }, title = L10n.ProducerCard.detailSaveFailed.text())
}

@Composable
private fun CommonSection(
    row: ReceivedProducerCard,
    common: CardCommon?,
    directory: ProducerCardDirectory,
    onOpenShow: (String) -> Unit,
    onPickShow: () -> Unit
) {
    val sharedNames = common?.sharedOshiIds.orEmpty().mapNotNull { directory.idols[it]?.name }
    val sharedShows = common?.sharedShowIds.orEmpty()
    val first: ProducerCardShowInfo? = sharedShows.firstOrNull()?.let { directory.shows[it] }
    val received = row.showId?.let { directory.shows[it] }
    ImasSection(L10n.ProducerCard.commonTitle.resolve()) {
        ImasCardList {
            ImasValueRow(
                key = L10n.ProducerCard.commonOshi.resolve(), value = if (sharedNames.isEmpty()) L10n.ProducerCard.commonNone.resolve() else sharedNames.joinToString("・"),
                position = ImasRowPosition.FIRST
            )
            ImasValueRow(key = L10n.ProducerCard.commonShows.resolve(), value = L10n.ProducerCard.commonTimes(count = sharedShows.size).resolve(), monospaced = true, position = ImasRowPosition.FOLLOWING)
            if (first != null) {
                ImasValueRow(
                    key = L10n.ProducerCard.commonFirstVenue.resolve(), value = "${first.date.take(4)} · ${first.label}", isLink = true,
                    position = ImasRowPosition.FOLLOWING, onClick = { onOpenShow(first.id) }
                )
            }
            if (received != null) {
                ImasValueRow(
                    key = L10n.ProducerCard.receivedShow.resolve(), value = received.label, isLink = true,
                    position = ImasRowPosition.FOLLOWING, onClick = { onOpenShow(received.id) }
                )
            } else {
                ImasValueRow(
                    key = L10n.ProducerCard.receivedShow.resolve(), value = L10n.ProducerCard.detailPick.resolve(), isLink = true,
                    position = ImasRowPosition.FOLLOWING, onClick = onPickShow
                )
            }
        }
    }
}

/**
 * 会った記録 (同じ人と会うたびに積んだもの)。公演の半券の行、会場で交換していれば朱の線の札「会場で交換」。
 * 並び・何回目か・札はコア (`cardMeetingViews`)。そのときの名刺の中身が今と違う記録には「この時の名刺に戻す」を
 * 添える (戻せるかはコアの `cardMeetingRestorable`)。iOS `ReceivedCardDetailView.meetingsSection` と対。
 */
@Composable
private fun MeetingsSection(
    meetings: List<CardMeetingView>,
    directory: ProducerCardDirectory,
    row: ReceivedProducerCard,
    onRestore: (CardMeetingView) -> Unit
) {
    if (meetings.isEmpty()) return
    ImasSection(L10n.ProducerCard.detailMeetings.resolve()) {
        ImasCardList {
            meetings.forEachIndexed { index, meeting ->
                val show = meeting.showId?.let { directory.shows[it] }
                if (index > 0) ImasRowDivider(inset = DS.sp4)
                ImasStubRow(
                    date = ImasStubDate(meeting.date),
                    title = show?.label ?: L10n.ProducerCard.detailNoShow.resolve(),
                    subtitle = meeting.viaLabel,
                    badges = listOfNotNull(
                        meeting.badge?.let { ImasBadgeSpec(it, ImasBadgeKind.POSITIVE) },
                        meeting.ordinalLabel?.let { ImasBadgeSpec(it, ImasBadgeKind.NEUTRAL) }
                    )
                )
                if (cardMeetingRestorable(meeting.payload, row.payload)) {
                    ImasActionRow(
                        title = L10n.ProducerCard.detailRestore.resolve(), icon = Icons.AutoMirrored.Filled.Undo,
                        position = ImasRowPosition.FOLLOWING, onClick = { onRestore(meeting) }
                    )
                }
            }
        }
    }
}

@Composable
private fun PhotoSection(photos: List<String>) {
    if (photos.isEmpty()) return
    ImasSection(L10n.ProducerCard.paper.resolve(), footer = L10n.ProducerCard.detailPhotoFooter.resolve()) {
        Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
            photos.forEach { url ->
                ImasCard(style = ImasCardStyle.INSET) {
                    AsyncImage(
                        model = url,
                        contentDescription = L10n.ProducerCard.detailPhotoA11y.resolve(),
                        contentScale = ContentScale.FillWidth,
                        modifier = Modifier.fillMaxWidth()
                    )
                }
            }
        }
    }
}
