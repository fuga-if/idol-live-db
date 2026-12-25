package com.fugaif.imaslivedb.ui.producercard

import uniffi.imas_core.CardReceiveVia
import android.content.Context
import android.net.Uri
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ConfirmationNumber
import androidx.compose.material.icons.filled.ErrorOutline
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import com.fugaif.imaslivedb.data.model.ProducerCardShowInfo
import com.fugaif.imaslivedb.data.model.ReceivedProducerCard
import com.fugaif.imaslivedb.data.producercard.IncomingProducerCard
import com.fugaif.imaslivedb.data.producercard.NearbyCardExchange
import com.fugaif.imaslivedb.data.producercard.ProducerCardAssembler
import com.fugaif.imaslivedb.data.producercard.ProducerCardInbox
import com.fugaif.imaslivedb.data.producercard.ProducerCardMyRecord
import com.fugaif.imaslivedb.data.producercard.StickerFile
import com.fugaif.imaslivedb.data.repository.LedgerShowOption
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.designsystem.ImasCard
import com.fugaif.imaslivedb.ui.designsystem.ImasCardList
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyState
import com.fugaif.imaslivedb.ui.designsystem.ImasErrorAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasFormCard
import com.fugaif.imaslivedb.ui.designsystem.ImasFormLink
import com.fugaif.imaslivedb.ui.designsystem.ImasNote
import com.fugaif.imaslivedb.ui.designsystem.ImasRowPosition
import com.fugaif.imaslivedb.ui.designsystem.ImasSavingOverlay
import com.fugaif.imaslivedb.ui.designsystem.ImasSection
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeaderStyle
import com.fugaif.imaslivedb.ui.designsystem.ImasSelectableRow
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbar
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbarKind
import com.fugaif.imaslivedb.ui.designsystem.ImasValueRow
import com.fugaif.imaslivedb.ui.ledger.LedgerShowPickerSheet
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.designsystem.ImasProducerCard
import com.fugaif.imaslivedb.ui.designsystem.ImasProducerCardDetails
import com.fugaif.imaslivedb.ui.theme.rememberImasHaptics
import java.io.File
import java.util.UUID
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import uniffi.imas_core.CardFileImage
import uniffi.imas_core.CardFileImageKind
import uniffi.imas_core.CardPhotoSource
import uniffi.imas_core.CardSamePersonChoice
import uniffi.imas_core.CardSamePersonConfirm
import uniffi.imas_core.CardSamePersonSide
import uniffi.imas_core.ProducerCard
import uniffi.imas_core.decodeProducerCard
import uniffi.imas_core.producerCardCommon

/** 公演の候補 → 名刺に出す公演 (会場は候補に無いので出さない)。 */
internal fun LedgerShowOption.toShowInfo() =
    ProducerCardShowInfo(id = id, eventId = eventId, date = date, label = label, venue = null)

/**
 * 受け取りの確認。相手の名刺を見せ、受け取った公演を確かめて ✓ で名刺入れへ。iOS `ProducerCardReceiveView` の移植。
 *
 * QR を読んだとき・名刺のリンク (App Links) を開いたとき・名刺ファイルを開いたときの共通の画面。
 * QR から来たときは近くの相手の端末から写真と担当の画像が届くのを待つ (届かなくても保存できる)。
 *
 * @param nearby 近くの相手から画像を受け取る口 (QR を読んだときだけ)。
 * @param onDone 終わったとき (しまえたら相手の名前と名刺入れの id、やめたら null)。
 */
@Composable
fun ProducerCardReceiveContent(
    incoming: IncomingProducerCard,
    nearby: NearbyCardExchange?,
    onDone: (Pair<String, String>?) -> Unit
) {
    val context = LocalContext.current
    val module = remember { AppModule.from(context) }
    val scope = rememberCoroutineScope()
    val haptics = rememberImasHaptics()
    val card: ProducerCard? = remember(incoming.payload) { decodeProducerCard(incoming.payload) }

    var record by remember { mutableStateOf<ProducerCardMyRecord?>(null) }
    var directory by remember { mutableStateOf(ProducerCardDirectory()) }
    var images by remember { mutableStateOf<List<CardFileImage>>(emptyList()) }
    var imageUrls by remember { mutableStateOf<Map<String, String>>(emptyMap()) }
    // 届いた名刺の写真 (名刺ファイル・近くの端末から。QR だけなら無い)。
    var portraitUrl by remember { mutableStateOf<String?>(null) }
    // 届いた自作の名刺の画像 (名刺ファイル・近くの端末から。QR だけなら無いので入場証で描く)。
    var face by remember { mutableStateOf<ProducerCardFace?>(null) }
    // 届いた素材 (置き方と一時ファイル)。
    var stickers by remember { mutableStateOf<List<StickerFile>>(emptyList()) }
    var show by remember { mutableStateOf<ProducerCardShowInfo?>(null) }
    var showOptions by remember { mutableStateOf<List<LedgerShowOption>>(emptyList()) }
    var pickingShow by remember { mutableStateOf(false) }
    var isSaving by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    // 同じ人か確かめる画面 (要らなければ null)。
    var samePerson by remember { mutableStateOf<CardSamePersonConfirm?>(null) }
    var samePersonChoice by remember { mutableStateOf(CardSamePersonChoice.SEPARATE) }

    /** 届いた画像をプレビューできるよう一時フォルダに書く (しまうときは名刺入れの置き場へ)。 */
    suspend fun accept(new: List<CardFileImage>) {
        if (new.isEmpty()) return
        images = new
        val preview = writePreviewImages(context, new)
        imageUrls = preview.oshi
        portraitUrl = preview.portrait
        face = preview.face
        stickers = preview.stickers
    }

    LaunchedEffect(incoming) {
        accept(incoming.images)
        nearby?.received?.value?.takeIf { it.payload == incoming.payload }?.let { accept(it.images) }
        samePerson = ProducerCardInbox.samePersonConfirm(context, incoming.payload)
        val rec = runCatching { ProducerCardAssembler.loadMyRecord(module) }.getOrNull()
        record = rec
        showOptions = runCatching { module.expenseRepository.attendedShowOptions() }.getOrDefault(emptyList())
        val candidate = rec?.let { ProducerCardInbox.exchangeShowCandidates(it).firstOrNull() }
        val idols = card?.oshiIdolIds.orEmpty() + rec?.oshiIds.orEmpty()
        directory = ProducerCardDirectory.load(module, idols, listOfNotNull(candidate, card?.nextShowId))
        if (show == null && candidate != null) show = directory.shows[candidate]
    }

    // 近くの相手から画像が届いたら差し替える。
    val nearbyReceived = nearby?.received?.collectAsState()?.value
    LaunchedEffect(nearbyReceived) {
        nearbyReceived?.takeIf { it.payload == incoming.payload }?.let { accept(it.images) }
    }
    val phase = nearby?.phase?.collectAsState()?.value

    fun save() {
        val c = card ?: return
        isSaving = true
        scope.launch {
            try {
                val choice = if (samePerson == null) CardSamePersonChoice.UNDECIDED else samePersonChoice
                val saved = ProducerCardInbox.store(context, incoming.payload, images, ReceivedProducerCard.Source.APP, incoming.via, show, choice = choice)
                haptics.impactMedium()
                onDone(c.name to saved.id)
            } catch (e: Exception) {
                error = e.message ?: L10n.ProducerCard.imageSaveFailed.text()
            } finally {
                isSaving = false
            }
        }
    }

    Box {
        Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(bottom = DS.Space.section)) {
            ImasSheetToolbar(
                ImasSheetToolbarKind.Edit(
                    canSave = card != null && !isSaving, isSaving = isSaving,
                    onCancel = { onDone(null) }, onSave = { save() }
                ),
                title = L10n.ProducerCard.receiveTitle.text()
            )
            Column(
                Modifier.padding(horizontal = DS.Space.screen),
                verticalArrangement = Arrangement.spacedBy(DS.Space.section)
            ) {
                if (card != null) {
                    SamePersonSection(samePerson, samePersonChoice, onChoose = { samePersonChoice = it })
                    val content = rememberProducerCardContent(
                        card = card, directory = directory, sharedWith = record?.oshiIds.orEmpty().toSet(),
                        imageUrls = imageUrls, portraitUrl = portraitUrl,
                        portraitSource = images.firstOrNull { it.kind == CardFileImageKind.PHOTO }?.photoSource ?: CardPhotoSource.PICKED,
                        face = face, payload = incoming.payload, stickers = ProducerCardDisplay.stickers(stickers)
                    )
                    ImasProducerCard(content)
                    ImasProducerCardDetails(content)
                    record?.let { CommonSummary(card, it, directory) }
                    ImasFormCard {
                        ImasFormLink(
                            label = L10n.ProducerCard.receivedShow.text(), imprint = "SHOW", icon = Icons.Filled.ConfirmationNumber,
                            value = show?.label, placeholder = L10n.ProducerCard.receivedShowNone.text(), onClick = { pickingShow = true }
                        )
                    }
                    if (nearby != null && incoming.via == CardReceiveVia.CAMERA_QR) {
                        ImasNote(nearbyNote(phase, images.isEmpty()))
                    }
                } else {
                    ImasCard {
                        ImasEmptyState(
                            icon = Icons.Filled.ErrorOutline,
                            title = L10n.ProducerCard.receiveFailed.text(),
                            message = L10n.ProducerCard.receiveFailedMessage.text()
                        )
                    }
                }
            }
        }
        ImasSavingOverlay(isSaving = isSaving, label = L10n.Common.statusSaving.text())
    }

    if (pickingShow) {
        LedgerShowPickerSheet(
            options = showOptions,
            onPick = { option ->
                show = option?.toShowInfo()
                pickingShow = false
            },
            onDismiss = { pickingShow = false }
        )
    }
    ImasErrorAlert(message = error, onDismiss = { error = null }, title = L10n.ProducerCard.caseSaveFailed.text())
}

private fun nearbyNote(phase: NearbyCardExchange.Phase?, noImages: Boolean): String = when (phase) {
    NearbyCardExchange.Phase.SEARCHING, NearbyCardExchange.Phase.CONNECTED, NearbyCardExchange.Phase.WAITING ->
        L10n.ProducerCard.receiveNearbyReceivingAndroid.text()
    NearbyCardExchange.Phase.RECEIVED ->
        if (noImages) L10n.ProducerCard.receiveNearbyReceivedPlain.text() else L10n.ProducerCard.receiveNearbyReceived.text()
    else ->
        L10n.ProducerCard.receiveNearbyNotFoundAndroid.text()
}

/**
 * 名刺入れの名刺と同じ人か確かめる (名刺 id が同じで名前が違う・名前と担当が同じで中身が違う。
 * 決めるのはコアの `cardReceivePlan` / `cardSamePersonConfirm`)。「同じ人として更新」か「別の名刺として残す」を
 * 選べる行で選ばせる (既定は別の名刺。黙って中身を差し替えない)。iOS `ProducerCardReceiveView.samePersonSection` と対。
 */
@Composable
private fun SamePersonSection(
    samePerson: CardSamePersonConfirm?,
    choice: CardSamePersonChoice,
    onChoose: (CardSamePersonChoice) -> Unit
) {
    if (samePerson == null) return
    ImasSection(samePerson.title, style = ImasSectionHeaderStyle.SMALL) {
        Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
            ImasNote(samePerson.reason)
            ImasCardList {
                SamePersonSide(samePerson.before, first = true)
                SamePersonSide(samePerson.after, first = false)
            }
            ImasCardList {
                ImasSelectableRow(
                    title = samePerson.separateLabel, isSelected = choice == CardSamePersonChoice.SEPARATE,
                    isSingle = true, position = ImasRowPosition.FIRST, onClick = { onChoose(CardSamePersonChoice.SEPARATE) }
                )
                ImasSelectableRow(
                    title = samePerson.samePersonLabel, isSelected = choice == CardSamePersonChoice.SAME_PERSON,
                    isSingle = true, position = ImasRowPosition.FOLLOWING, onClick = { onChoose(CardSamePersonChoice.SAME_PERSON) }
                )
            }
            // 選んだ方の説明 (行の副題では切れるので下に出す)。
            ImasNote(if (choice == CardSamePersonChoice.SAME_PERSON) samePerson.samePersonNote else samePerson.separateNote)
        }
    }
}

@Composable
private fun SamePersonSide(side: CardSamePersonSide, first: Boolean) {
    ImasValueRow(key = side.label, value = side.name, position = if (first) ImasRowPosition.FIRST else ImasRowPosition.FOLLOWING)
    side.links.forEach { link ->
        ImasValueRow(key = link.label, value = link.display, position = ImasRowPosition.FOLLOWING)
    }
}

/** 受け取りの確認の「あなたとの共通点」(同じ担当・同じ公演にいた回数)。共通点はコア。 */
@Composable
private fun CommonSummary(card: ProducerCard, record: ProducerCardMyRecord, directory: ProducerCardDirectory) {
    val common = remember(card, record) { producerCardCommon(card, record.oshiIds, record.summary.attendedPast) }
    val sharedNames = common.sharedOshiIds.mapNotNull { directory.idols[it]?.name }
    if (sharedNames.isEmpty() && common.sharedShowIds.isEmpty()) return
    ImasSection(L10n.ProducerCard.commonTitle.resolve(), style = ImasSectionHeaderStyle.SMALL) {
        ImasCardList {
            if (sharedNames.isNotEmpty()) {
                ImasValueRow(key = L10n.ProducerCard.commonOshi.resolve(), value = sharedNames.joinToString("・"), position = ImasRowPosition.FIRST)
            }
            if (common.sharedShowIds.isNotEmpty()) {
                ImasValueRow(
                    key = L10n.ProducerCard.commonShows.resolve(), value = L10n.ProducerCard.commonTimes(count = common.sharedShowIds.size).resolve(), monospaced = true,
                    position = if (sharedNames.isEmpty()) ImasRowPosition.FIRST else ImasRowPosition.FOLLOWING
                )
            }
        }
    }
}

/** 届いた画像の画面に渡す在り処 (担当の id → 担当の画像、名刺の写真、自作の名刺の画像、素材)。 */
private class PreviewImages(
    val oshi: Map<String, String>,
    val portrait: String?,
    val face: ProducerCardFace?,
    val stickers: List<StickerFile>
)

/** 届いた画像を一時フォルダに書き、画面に渡す在り処を返す。 */
private suspend fun writePreviewImages(context: Context, images: List<CardFileImage>): PreviewImages =
    withContext(Dispatchers.IO) {
        val dir = File(File(context.cacheDir, "producer_card_incoming"), UUID.randomUUID().toString()).apply { mkdirs() }
        val oshi = mutableMapOf<String, String>()
        var portrait: String? = null
        var front: String? = null
        var back: String? = null
        val placed = mutableListOf<StickerFile>()
        images.forEachIndexed { i, image ->
            val file = File(dir, "$i.img")
            runCatching { file.writeBytes(image.jpeg) }.getOrNull() ?: return@forEachIndexed
            val url = Uri.fromFile(file).toString()
            when (image.kind) {
                CardFileImageKind.OSHI -> oshi[image.idolId] = url
                CardFileImageKind.PHOTO -> portrait = url
                CardFileImageKind.FACE_FRONT -> front = url
                CardFileImageKind.FACE_BACK -> back = url
                CardFileImageKind.STICKER -> image.sticker?.let { placed += StickerFile(it, url) }
            }
        }
        PreviewImages(oshi, portrait, front?.let { ProducerCardFace(it, back) }, placed)
    }

/** 名刺のリンク・名刺ファイルを開いたときのシート (アプリのどこからでも)。iOS `ProducerCardReceiveSheet` と対。 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ProducerCardReceiveSheet(incoming: IncomingProducerCard, onDismiss: () -> Unit) {
    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = DS.bg
    ) {
        ProducerCardReceiveContent(incoming = incoming, nearby = null, onDone = { onDismiss() })
    }
}

/**
 * アプリのルートに置く、外から届いた名刺の受け口 (iOS `ContentView` の `incomingCard` / 名刺ファイルの知らせ)。
 * 名刺交換の画面が開いている間はその中で受け取るので、ここには来ない ([ProducerCardIncoming.present])。
 */
@Composable
fun ProducerCardIncomingHost() {
    val pending = com.fugaif.imaslivedb.data.producercard.ProducerCardIncoming.pending.collectAsState().value
    val fileFailed = com.fugaif.imaslivedb.data.producercard.ProducerCardIncoming.fileFailed.collectAsState().value
    pending?.let { incoming ->
        ProducerCardReceiveSheet(incoming) { com.fugaif.imaslivedb.data.producercard.ProducerCardIncoming.consume() }
    }
    if (fileFailed) {
        com.fugaif.imaslivedb.ui.designsystem.ImasErrorAlert(
            message = L10n.AppShell.cardFileMessage.resolve(),
            onDismiss = { com.fugaif.imaslivedb.data.producercard.ProducerCardIncoming.dismissFileFailed() },
            title = L10n.AppShell.cardFileTitle.resolve()
        )
    }
}
