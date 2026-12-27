package com.fugaif.imaslivedb.ui.producercard

import android.content.Context
import android.graphics.Bitmap
import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.material.icons.filled.MilitaryTech
import androidx.compose.material.icons.filled.AccountCircle
import androidx.compose.material.icons.filled.Crop
import androidx.compose.material.icons.filled.PhotoLibrary
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.ui.geometry.Offset
import com.fugaif.imaslivedb.data.producercard.XAvatarFetcher
import com.fugaif.imaslivedb.data.producercard.FavoriteSongSource
import com.fugaif.imaslivedb.data.local.BrandRoleStore
import com.fugaif.imaslivedb.ui.designsystem.ImasFullScreenDialog
import com.fugaif.imaslivedb.ui.designsystem.ImasNavRow
import com.fugaif.imaslivedb.ui.designsystem.ImasMeishiPicture
import com.fugaif.imaslivedb.ui.designsystem.ImasMeishiSticker
import com.fugaif.imaslivedb.ui.designsystem.ImasProducerCardContent
import uniffi.imas_core.CardSticker
import uniffi.imas_core.cardStickersAdd
import com.fugaif.imaslivedb.ui.settings.BrandRoleSettingsScreen
import androidx.compose.material.icons.automirrored.filled.QueueMusic
import androidx.compose.material.icons.filled.RadioButtonChecked
import androidx.compose.material.icons.filled.RecentActors
import uniffi.imas_core.producerCardOshiPicks
import androidx.compose.runtime.collectAsState
import uniffi.imas_core.BrandRole
import uniffi.imas_core.ProfileSongInput
import uniffi.imas_core.favoriteSongPicks
import com.fugaif.imaslivedb.ui.designsystem.ImasCardDesignOption
import com.fugaif.imaslivedb.ui.designsystem.ImasCardDesignPicker
import com.fugaif.imaslivedb.ui.designsystem.ImasCardFace
import uniffi.imas_core.CardDesign
import uniffi.imas_core.cardQrLinkView
import uniffi.imas_core.cardXAvatarHandle
import androidx.compose.material.icons.filled.Link
import androidx.compose.material.icons.filled.Photo
import androidx.compose.material.icons.filled.QrCodeScanner
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import com.fugaif.imaslivedb.data.model.JstDay
import com.fugaif.imaslivedb.data.producercard.ProducerCardAssembler
import com.fugaif.imaslivedb.data.producercard.ProducerCardFiles
import com.fugaif.imaslivedb.ui.designsystem.ImasCardPortraitThumbnail
import com.fugaif.imaslivedb.ui.designsystem.ImasPortraitCrop
import com.fugaif.imaslivedb.ui.designsystem.ImasPortraitCropper
import com.fugaif.imaslivedb.ui.theme.ImasCardNameFonts
import java.io.File
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import uniffi.imas_core.CardLinkView
import uniffi.imas_core.ProducerCardInputError
import uniffi.imas_core.ScannedCode
import uniffi.imas_core.cardLinkView
import uniffi.imas_core.cardDesignKey
import uniffi.imas_core.cardDesigns
import uniffi.imas_core.classifyScannedCode
import uniffi.imas_core.encodeProducerCard
import uniffi.imas_core.normalizeCardQrUrl
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.unit.dp
import uniffi.imas_core.CardInk
import uniffi.imas_core.cardInkChoices
import uniffi.imas_core.cardInkNormalize
import com.fugaif.imaslivedb.ui.designsystem.ImasChoiceDialog
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.RemoveCircleOutline
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.SheetValue
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import com.fugaif.imaslivedb.data.model.Idol
import com.fugaif.imaslivedb.ui.theme.rememberImasHaptics
import com.fugaif.imaslivedb.data.model.MyProducerCard
import com.fugaif.imaslivedb.data.model.ProducerCardField
import com.fugaif.imaslivedb.data.producercard.ProducerCardMyRecord
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.designsystem.ImasAvatar
import com.fugaif.imaslivedb.ui.designsystem.ImasInkSwatch
import com.fugaif.imaslivedb.ui.designsystem.ImasInkSwatches
import com.fugaif.imaslivedb.ui.designsystem.ImasCardList
import com.fugaif.imaslivedb.ui.designsystem.ImasDiscardConfirmation
import com.fugaif.imaslivedb.ui.designsystem.ImasFormCard
import com.fugaif.imaslivedb.ui.designsystem.ImasFormField
import com.fugaif.imaslivedb.ui.designsystem.ImasFormTextArea
import com.fugaif.imaslivedb.ui.designsystem.ImasFormTextField
import com.fugaif.imaslivedb.ui.designsystem.ImasFormToggle
import com.fugaif.imaslivedb.ui.designsystem.ImasIconButton
import com.fugaif.imaslivedb.ui.designsystem.ImasIconButtonSize
import com.fugaif.imaslivedb.ui.designsystem.ImasIconButtonStyle
import com.fugaif.imaslivedb.ui.designsystem.ImasNote
import com.fugaif.imaslivedb.ui.designsystem.ImasPinnedPreview
import com.fugaif.imaslivedb.ui.designsystem.ImasSavingOverlay
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbar
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbarKind
import com.fugaif.imaslivedb.ui.theme.DS
import uniffi.imas_core.CardPhotoShape
import uniffi.imas_core.CardPhotoSource
import uniffi.imas_core.cardPhotoShape
import com.fugaif.imaslivedb.ui.designsystem.ImasProducerCard
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import com.fugaif.imaslivedb.ui.theme.imasRowPress
import java.time.LocalDate
import java.util.UUID
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch
import uniffi.imas_core.CardLink
import uniffi.imas_core.CardLinkKind
import uniffi.imas_core.cardLinkKinds
import uniffi.imas_core.normalizeCardLink
import uniffi.imas_core.producerCardInputErrorMessage
import uniffi.imas_core.producerCardEmbedsCardId
import uniffi.imas_core.producerCardLimits
import uniffi.imas_core.producerCardNewId
import uniffi.imas_core.validateProducerCard
import com.fugaif.imaslivedb.ui.designsystem.ImasActionRow
import com.fugaif.imaslivedb.ui.designsystem.ImasConfirmDestructive

/** 編集中のリンク 1 本。 */
private data class EditableLink(val id: String = UUID.randomUUID().toString(), val kind: CardLinkKind, val value: String)

private val renewCardIdNote: String get() = L10n.ProducerCard.editRenewIdNote.text()

/** 名刺 id を作り直す (名刺 id を名刺に載せている間だけ出す。コアの `producerCardEmbedsCardId`)。 */
@Composable
private fun CardIdCard(renewedCardId: String?, onRenew: () -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
        ImasCardList {
            ImasActionRow(
                title = if (renewedCardId == null) L10n.ProducerCard.editRenewId.resolve() else L10n.ProducerCard.editRenewIdDone.resolve(),
                icon = Icons.Filled.Refresh,
                onClick = onRenew
            )
        }
        ImasNote(renewCardIdNote)
    }
}

/**
 * 自分の P名刺を作る・直す。iOS `ProducerCardEditorView` の移植。書くのは名前・ひとこと・P歴・リンク・
 * 名刺のデザイン・名刺の写真・自分の QR・好きな曲で、担当と記録の数はアプリの記録から入る (載せたくない項目はここで外す)。
 * 担当ブランドはアプリ全体の設定へ行く。好きな曲と担当ブランドは名刺 (QR) には入らず、P名刺の画像 (SNS に貼る画像) に載る。
 * 上に名刺の見本を置き、変えたものはその場で見本に出る。
 *
 * デザインは 4 つ (入場証・かしこまった名刺・ポップ・担当を大きく) と「自作の画像」から選ぶだけ (細かい見た目は選ばせない)。
 * 自作の画像は写真から選んだ名刺の画像 (表・任意で裏) を、紙の名刺の取り込みと同じく四隅を見つけて平らにし、
 * 画像の QR があれば自分の QR に入れる。名刺の写真は X のアイコンからも取れる。
 *
 * 入力の検査・リンクと QR の URL の正規化・デザインの一覧・X のアイコンの規則はコア
 * (`validateProducerCard` / `normalizeCardLink` / `normalizeCardQrUrl` / `cardDesigns` / `cardXAvatarHandle`)。
 */
@OptIn(ExperimentalMaterial3Api::class, androidx.compose.foundation.ExperimentalFoundationApi::class)
@Composable
fun ProducerCardEditorSheet(
    card: MyProducerCard,
    record: ProducerCardMyRecord?,
    onSave: suspend (MyProducerCard) -> Unit,
    onDismiss: () -> Unit,
    importsFace: Boolean = false
) {
    val context = LocalContext.current
    val module = remember { AppModule.from(context) }
    val limits = remember { producerCardLimits() }
    val kinds = remember { cardLinkKinds() }
    val scope = rememberCoroutineScope()

    var name by remember { mutableStateOf(card.name) }
    var message by remember { mutableStateOf(card.message) }
    var sinceYear by remember { mutableStateOf(card.sinceYear) }
    val links = remember { mutableStateListOf(*card.links.map { EditableLink(kind = it.kind, value = it.value) }.toTypedArray()) }
    var hidden by remember { mutableStateOf(card.hidden) }
    // アプリの担当のアイドル (名刺に載せる担当を選ぶ材料。行に写真か判子を出す)。
    var oshiIdols by remember { mutableStateOf<Map<String, Idol>>(emptyMap()) }
    // 名刺に載せる担当の選択 (idol id、載せる順。null はまだ選んでいない)。
    var oshiChoice by remember { mutableStateOf(card.cardOshiChoice) }
    var showingOshiPicker by remember { mutableStateOf(false) }
    val oshiEntries = record?.oshiEntries.orEmpty()
    // 名刺に載せる担当 (本人の選択。まだ選んでいなければ自動の選び方。規則はコア)。
    val oshi = record?.cardOshiIds(oshiChoice).orEmpty().mapNotNull { oshiIdols[it] }
    // 先頭の担当の画像 (担当を大きく のデザインの札)。
    var leadImage by remember { mutableStateOf<String?>(null) }
    // 好きな曲 (お気に入りから選んだ曲 id、載せる順。null はまだ選んでいない)。
    var songs by remember { mutableStateOf(card.profile.songs) }
    var favorites by remember { mutableStateOf<List<ProfileSongInput>>(emptyList()) }
    var showingSongPicker by remember { mutableStateOf(false) }
    // 担当ブランドの設定の要約 (「メイン 765AS / 担当 シャイニーカラーズ」)。
    var brandRoleSummary by remember { mutableStateOf("") }
    var showingBrandSettings by remember { mutableStateOf(false) }
    var isSaving by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    var confirmDiscard by remember { mutableStateOf(false) }
    // 作り直した名刺 id (✓ で保存する。null は作り直していない)。
    var renewedCardId by remember { mutableStateOf<String?>(null) }
    var confirmRenewCardId by remember { mutableStateOf(false) }

    val designs = remember { cardDesigns() }
    var design by remember { mutableStateOf(cardDesignKey(if (importsFace) CardDesign.CUSTOM else card.cardDesign)) }
    // 刷る色 (null は先頭の担当の色。選べるのはコアの `cardInkChoices`)。
    var ink by remember { mutableStateOf(card.cardInk) }
    val selectedDesign = designs.firstOrNull { it.key == design } ?: designs.first()
    var qrUrl by remember { mutableStateOf(card.qrUrl.orEmpty()) }
    var qrNotice by remember { mutableStateOf<String?>(null) }

    // 名刺の写真 (切り抜く前) と切り抜き。変えたら ✓ のときに書く。
    var photoSource by remember { mutableStateOf<Bitmap?>(null) }
    var crop by remember { mutableStateOf(ImasPortraitCrop()) }
    var photoDirty by remember { mutableStateOf(false) }
    // 名刺用の担当の画像の書きかけ (担当の id → 見本の一時ファイルの URI。null はアプリの画像に戻す)。✓ で端末に書く。
    val oshiImageDraft = remember { mutableStateMapOf<String, String?>() }
    var oshiImageTarget by remember { mutableStateOf<String?>(null) }
    var oshiImageMenuTarget by remember { mutableStateOf<Idol?>(null) }
    // 表に重ねる素材 (置き方の並び)・端末に書いてある並び・見本に出す画像 (端末の画像か書きかけの一時ファイル)。✓ で端末に書く。
    var stickers by remember { mutableStateOf<List<CardSticker>>(emptyList()) }
    var savedStickers by remember { mutableStateOf<List<CardSticker>>(emptyList()) }
    val stickerImages = remember { mutableStateMapOf<String, String>() }
    val stickerNewData = remember { mutableMapOf<String, ByteArray>() }
    var stickerNewCount by remember { mutableStateOf(0) }
    var stickerSource by remember { mutableStateOf<Bitmap?>(null) }
    var placingStickers by remember { mutableStateOf(false) }
    // 写真を選び直した (元の写真も書き直す)。位置を直しただけなら元の写真は書き直さない。
    var photoSourceChanged by remember { mutableStateOf(false) }
    // 切り抜きを決めて見本を作っている間は保存させない (写真が書かれずに閉じないように)。
    var applyingCrop by remember { mutableStateOf(false) }
    var cropping by remember { mutableStateOf<CropDraft?>(null) }
    // 見本に出す切り抜き済みの写真 (✓ の前は一時ファイル)。
    var previewPortrait by remember { mutableStateOf<String?>(null) }
    // 名刺の写真の出どころ (X のアイコンは丸く出す。切り方はコアの `cardPhotoShape`)。
    var photoOrigin by remember { mutableStateOf(CardPhotoSource.PICKED) }
    var directory by remember { mutableStateOf(ProducerCardDirectory()) }

    // 自作の名刺の画像 (平らにした後)。変えた面だけ ✓ のときに書く (null は外した)。
    val faceImages = remember { mutableStateMapOf<ProducerCardFiles.Side, Bitmap>() }
    // 写真から選んだ元と見つけた四隅 (四隅を直すとき用。この編集で選んだ面だけ)。
    val faceSources = remember { mutableStateMapOf<ProducerCardFiles.Side, PaperPhotoSource>() }
    // 見本に出す画像 (保存済みのファイルか、✓ の前の一時ファイル)。
    val facePreview = remember { mutableStateMapOf<ProducerCardFiles.Side, String>() }
    val faceDirty = remember { mutableStateListOf<ProducerCardFiles.Side>() }
    var faceCorners by remember { mutableStateOf<FaceCornerDraft?>(null) }
    var faceNotice by remember { mutableStateOf<String?>(null) }
    var isReadingFace by remember { mutableStateOf(false) }
    var pickingFace by remember { mutableStateOf(ProducerCardFiles.Side.FRONT) }

    var isFetchingAvatar by remember { mutableStateOf(false) }
    var avatarNotice by remember { mutableStateOf<String?>(null) }
    // 取りに行っている X のアイコン (写真を選んだ・外したら取り消す。遅れて届いたアイコンで切り抜きを差し替えない)。
    var avatarJob by remember { mutableStateOf<Job?>(null) }

    fun cancelAvatar() {
        avatarJob?.cancel()
        avatarJob = null
        isFetchingAvatar = false
    }

    // アプリの担当すべてを引く (どの人を選んでも見本に出せるように)。
    LaunchedEffect(record) {
        val ids = record?.oshiIds.orEmpty()
        if (ids.isEmpty()) return@LaunchedEffect
        directory = ProducerCardDirectory.load(module, ids, emptyList())
        oshiIdols = directory.idols
    }
    // 先頭の担当の画像 (担当を大きく のデザインの札)。選び直したら引き直す。
    val leadId = oshi.firstOrNull()?.id
    val leadDraft = leadId?.let { if (oshiImageDraft.containsKey(it)) oshiImageDraft[it] else "" }
    LaunchedEffect(leadId, leadDraft) {
        leadImage = leadId?.let { id ->
            withContext(Dispatchers.IO) {
                val chosen = if (oshiImageDraft.containsKey(id)) oshiImageDraft[id] else ProducerCardFiles.myOshiImageUrl(context, id)
                chosen ?: module.customImageStore.primaryImageFile(id)?.let { Uri.fromFile(it).toString() }
            }
        }
    }
    LaunchedEffect(Unit) { favorites = FavoriteSongSource.load(module).map { it.input } }
    // 担当ブランドの設定が変わったら (設定の画面から戻った等) 要約を組み直す。
    val brandRolesJson by BrandRoleStore.json.collectAsState()
    LaunchedEffect(brandRolesJson) {
        val rows = BrandRoleStore.load(context, module).rows
        val main = rows.filter { it.role == BrandRole.MAIN }.map { it.label }
        val picked = rows.filter { it.role == BrandRole.OSHI }.map { it.label }
        brandRoleSummary = listOfNotNull(
            main.takeIf { it.isNotEmpty() }?.let { L10n.ProducerCard.editBrandsMain(names = it.joinToString("・")).text() },
            picked.takeIf { it.isNotEmpty() }?.let { L10n.ProducerCard.editBrandsOshi(names = it.joinToString("・")).text() }
        ).joinToString(" / ").ifEmpty { L10n.ProducerCard.editBrandsNone.text() }
    }
    LaunchedEffect(Unit) {
        if (photoDirty) return@LaunchedEffect
        withContext(Dispatchers.IO) {
            // 前に開いたときの見本の一時ファイルを片付ける。
            previewFolder(context).deleteRecursively()
            val source = ProducerCardFiles.decodeMyPhotoSource(context)
            val savedCrop = ProducerCardFiles.myPhotoCrop(context)
            val url = if (source == null) null else ProducerCardFiles.myPhotoUrl(context)
            val origin = ProducerCardFiles.myPhotoSource(context)
            withContext(Dispatchers.Main) {
                if (photoDirty) return@withContext
                photoSource = source
                photoOrigin = origin
                crop = savedCrop ?: ImasPortraitCrop()
                previewPortrait = url
            }
        }
    }
    LaunchedEffect(Unit) {
        val saved = withContext(Dispatchers.IO) { ProducerCardFiles.myStickerFiles(context) }
        savedStickers = saved.map { it.sticker }
        // 読み込み中に足した素材があれば、そちらを残す。
        if (stickers.isEmpty() && stickerNewCount == 0) {
            stickers = savedStickers
            saved.forEach { stickerImages[it.sticker.id] = it.url }
        }
    }
    LaunchedEffect(Unit) {
        if (faceDirty.isNotEmpty()) return@LaunchedEffect
        val saved = withContext(Dispatchers.IO) {
            faceFolder(context).deleteRecursively()
            ProducerCardFiles.Side.entries.associateWith { ProducerCardFiles.myFaceUrl(context, it) }
        }
        if (faceDirty.isNotEmpty()) return@LaunchedEffect
        saved.forEach { (side, url) -> if (url != null) facePreview[side] = url }
    }

    val pickPhoto = rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()) { uri ->
        if (uri == null) return@rememberLauncherForActivityResult
        cancelAvatar()
        scope.launch {
            val image = PaperCardCodeReader.loadBitmap(context, uri)
            if (image == null) {
                error = L10n.ProducerCard.editPhotoFailed.text()
                return@launch
            }
            cropping = CropDraft(image, ImasPortraitCrop(), CardPhotoSource.PICKED)
        }
    }

    /** 素材にする写真を選ぶ。整える画面を開く。 */
    val pickSticker = rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()) { uri ->
        if (uri == null) return@rememberLauncherForActivityResult
        scope.launch {
            val image = PaperCardCodeReader.loadBitmap(context, uri)
            if (image == null) {
                error = L10n.ProducerCard.editImageFailed.text()
                return@launch
            }
            stickerSource = image
        }
    }

    /** 整えた素材を足す (見本には一時ファイルで出し、✓ で端末に書く)。 */
    fun addSticker(png: ByteArray) {
        val id = UUID.randomUUID().toString().take(8).lowercase()
        scope.launch {
            val url = withContext(Dispatchers.IO) {
                val file = File(previewFolder(context).apply { mkdirs() }, "sticker-$id.png")
                runCatching { file.writeBytes(png) }.getOrNull()?.let { Uri.fromFile(file).toString() }
            } ?: return@launch
            val next = cardStickersAdd(stickers, id)
            if (next.size <= stickers.size) return@launch
            stickers = next
            stickerImages[id] = url
            stickerNewData[id] = png
            stickerNewCount = stickerNewData.size
            placingStickers = true
        }
    }

    /** 名刺用の担当の画像を選ぶ。選んだ画像は見本の一時ファイルにする (✓ で端末に書く)。 */
    val pickOshiImage = rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()) { uri ->
        val id = oshiImageTarget
        if (uri == null || id == null) return@rememberLauncherForActivityResult
        scope.launch {
            val image = PaperCardCodeReader.loadBitmap(context, uri)
            val jpeg = image?.let { ProducerCardFiles.jpeg(it, maxPixels = 2000) }
            if (jpeg == null) {
                error = L10n.ProducerCard.editImageFailed.text()
                return@launch
            }
            val file = withContext(Dispatchers.IO) {
                File(oshiDraftFolder(context).apply { mkdirs() }, "oshi-${UUID.randomUUID()}.jpg").also { it.writeBytes(jpeg) }
            }
            oshiImageDraft[id] = Uri.fromFile(file).toString()
        }
    }

    fun startPickOshiImage(id: String) {
        oshiImageTarget = id
        pickOshiImage.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly))
    }

    /** 名刺に出す担当の画像 (書きかけ → 名刺用に選んだ画像 → アプリの担当の画像)。 */
    fun hasCardOshiImage(id: String): Boolean =
        if (oshiImageDraft.containsKey(id)) oshiImageDraft[id] != null else ProducerCardFiles.myOshiImageFile(context, id) != null

    /** 写真に写った QR を読み、URL なら自分の QR に入れる (分け方はコア)。 */
    val pickQrPhoto = rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()) { uri ->
        if (uri == null) return@rememberLauncherForActivityResult
        qrNotice = null
        scope.launch {
            val image = PaperCardCodeReader.loadBitmap(context, uri)
            if (image == null) {
                qrNotice = L10n.ProducerCard.editPhotoFailed.text()
                return@launch
            }
            val code = PhotoQRReader.firstCode(image)
            if (code == null) {
                qrNotice = L10n.ProducerCard.editQrNotFound.text()
                return@launch
            }
            when (val kind = classifyScannedCode(code)) {
                is ScannedCode.Link ->
                    if (normalizeCardQrUrl(kind.url) != null) qrUrl = kind.url
                    else qrNotice = L10n.ProducerCard.editQrUnusable.text()
                is ScannedCode.Card -> qrNotice = L10n.ProducerCard.editQrIsCard.text()
                is ScannedCode.Text -> qrNotice = L10n.ProducerCard.editQrNotUrl.text()
            }
        }
    }

    /**
     * 画像に刷られた QR を読み、URL なら自分の QR に入れる (分け方はコア)。アプリの名刺の QR
     * (自分の交換用の QR) は名刺に初めから入っているので入れない。
     */
    suspend fun readFaceQr(image: Bitmap) {
        for (code in PaperCardCodeReader.codes(listOf(image))) {
            val link = classifyScannedCode(code) as? ScannedCode.Link ?: continue
            val normalized = normalizeCardQrUrl(link.url) ?: continue
            if (normalizeCardQrUrl(qrUrl) != normalized) {
                qrUrl = normalized
                faceNotice = L10n.ProducerCard.editQrFromFace(url = cardQrLinkView(normalized).display).text()
            }
            return
        }
    }

    /** 見本には一時ファイルで出し、✓ で端末に書く。 */
    suspend fun setFace(image: Bitmap, side: ProducerCardFiles.Side) {
        val url = withContext(Dispatchers.IO) {
            val jpeg = ProducerCardFiles.jpeg(image, maxPixels = 2000, quality = 90) ?: return@withContext null
            val dir = faceFolder(context).apply { mkdirs() }
            val file = File(dir, "${side.key}-${UUID.randomUUID()}.jpg")
            runCatching { file.writeBytes(jpeg) }.getOrNull() ?: return@withContext null
            Uri.fromFile(file).toString()
        } ?: return
        faceImages[side] = image
        facePreview[side] = url
        if (side !in faceDirty) faceDirty.add(side)
        readFaceQr(image)
    }

    /**
     * 写真から選んだ名刺の画像。紙の名刺を撮った写真なら四隅を見つけて平らにする (見つからなければ
     * 画像のまま)。画像の QR は自分の QR に入れる。
     */
    val pickFace = rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()) { uri ->
        if (uri == null) return@rememberLauncherForActivityResult
        val side = pickingFace
        faceNotice = null
        // 読み込みから保存させない (読み込み中に ✓ で閉じると、選んだ面が黙って書かれない)。
        isReadingFace = true
        scope.launch {
            try {
                val image = PaperCardCodeReader.loadBitmap(context, uri)
                if (image == null) {
                    faceNotice = L10n.ProducerCard.editImageFailed.text()
                    return@launch
                }
                val result = PaperCardRectifier.rectify(PaperCardRectifier.bounded(image))
                // 画面で作った画像は四隅が画像の縁なので見つからない。代わりに画像の中の小さな四角 (写真の枠など)
                // を拾うことがあるので、画像の半分に満たない四角では切り抜かない (四隅を直す で選び直せる)。
                val corners = result.corners?.takeIf { PaperCardCorners.area(it) >= 0.5f }
                faceSources[side] = PaperPhotoSource(result.original, corners)
                setFace(if (corners == null) result.original else result.image, side)
            } finally {
                isReadingFace = false
            }
        }
    }

    fun applyFaceCorners(side: ProducerCardFiles.Side, source: PaperPhotoSource, corners: List<Offset>) {
        isReadingFace = true
        scope.launch {
            try {
                val flat = withContext(Dispatchers.Default) { PaperCardRectifier.correct(source.original, corners) } ?: source.original
                faceSources[side] = PaperPhotoSource(source.original, corners)
                setFace(flat, side)
            } finally {
                isReadingFace = false
            }
        }
    }

    fun removeFace(side: ProducerCardFiles.Side) {
        faceImages.remove(side)
        faceSources.remove(side)
        facePreview.remove(side)
        if (side !in faceDirty) faceDirty.add(side)
    }

    /**
     * 名刺のリンクの X の ID からアイコンを取り、名刺の写真の枠に合わせる。取れなければ案内を出す
     * (写真から選ぶ形のまま)。
     */
    fun useXAvatar(handle: String) {
        avatarNotice = null
        isFetchingAvatar = true
        avatarJob?.cancel()
        avatarJob = scope.launch {
            val outcome = XAvatarFetcher.fetch(handle)
            isFetchingAvatar = false
            when (outcome) {
                is XAvatarFetcher.Outcome.Image -> cropping = CropDraft(outcome.bitmap, ImasPortraitCrop(), CardPhotoSource.X_ICON)
                is XAvatarFetcher.Outcome.Failed -> avatarNotice = outcome.message
            }
        }
    }

    /** 切り抜きを決めた。見本には一時ファイルで出し、✓ で端末に書く。 */
    fun applyCrop(image: Bitmap, result: ImasPortraitCrop, origin: CardPhotoSource) {
        avatarNotice = null
        applyingCrop = true
        scope.launch {
            val url = withContext(Dispatchers.IO) {
                val jpeg = result.render(image, ImasPortraitCrop.Frame.CARD)?.let { ProducerCardFiles.jpeg(it) } ?: return@withContext null
                val dir = previewFolder(context).apply { mkdirs() }
                val file = File(dir, "${UUID.randomUUID()}.jpg")
                runCatching { file.writeBytes(jpeg) }.getOrNull() ?: return@withContext null
                Uri.fromFile(file).toString()
            }
            applyingCrop = false
            if (url == null) {
                error = L10n.ProducerCard.editPhotoFailed.text()
                return@launch
            }
            if (image !== photoSource) photoSourceChanged = true
            photoSource = image
            photoOrigin = origin
            crop = result
            previewPortrait = url
            photoDirty = true
        }
    }

    fun removePhoto() {
        cancelAvatar()
        avatarNotice = null
        photoSource = null
        previewPortrait = null
        photoDirty = true
    }

    fun filled() = links.filter { it.value.isNotBlank() }
    fun draft(): MyProducerCard = card.copy(
        name = name.trim(),
        message = message.trim(),
        sinceYear = sinceYear
    ).withLinks(filled().mapNotNull { normalizeCardLink(CardLink(it.kind, it.value)) }).withHidden(hidden)
        .copy(design = design, qrUrl = normalizeCardQrUrl(qrUrl))
        .withCardInk(ink)
        .let { it.withProfile(it.profile.copy(songs = songs)) }
        .withCardOshiChoice(oshiChoice)
        .let { d -> renewedCardId?.let { d.copy(cardId = it) } ?: d }

    // 検査は名刺に載る中身 (担当・記録の数・書体も) で組んだ入力に、書きかけのリンクと QR の URL を
    // そのまま入れて渡す (載る中身を抜くと、QR に収まるかの見積もりが実物より短くなる)。
    val validation = validateProducerCard(
        ProducerCardAssembler.input(draft(), record ?: ProducerCardMyRecord(emptyList(), emptyList(), 0)).copy(
            name = name, message = message,
            links = filled().map { CardLink(it.kind, it.value) },
            qrUrl = qrUrl
        )
    )
    // 自作の画像のデザインは表の画像が要る (無いと入場証になってしまう)。画像の QR を読み終えるまで保存させない。
    val canSave = validation == null && !isSaving && !applyingCrop && !isReadingFace &&
        !(selectedDesign.usesFaceImage && facePreview[ProducerCardFiles.Side.FRONT] == null)
    val isDirty = name != card.name || message != card.message || sinceYear != card.sinceYear ||
        hidden != card.hidden || draft().linksJson != card.linksJson ||
        draft().cardDesign != card.cardDesign || draft().ink != card.ink || draft().qrUrl != card.qrUrl || photoDirty || faceDirty.isNotEmpty() ||
        songs != card.profile.songs || oshiChoice != card.cardOshiChoice || renewedCardId != null ||
        oshiImageDraft.isNotEmpty() || stickers != savedStickers || stickerNewCount > 0
    val qrInvalid = qrUrl.isNotBlank() && normalizeCardQrUrl(qrUrl) == null

    // ✕・✓ と払う動きは、押した時点の判定で決める (下の関数は組み立てたときの値を抱えたまま
    // 渡り続けることがあり、書きかけでも確かめずに閉じていた)。
    val dirtyNow by rememberUpdatedState(isDirty)
    val validationNow by rememberUpdatedState(validation)

    fun cancel() {
        if (dirtyNow) confirmDiscard = true else onDismiss()
    }

    // 持っている名刺を取り込むところから始めたら、表の画像がまだ無ければ開いてすぐ選んでもらう。
    LaunchedEffect(Unit) {
        if (importsFace) {
            // 端末に書いてある表の画像を読み終えてから確かめる。
            val saved = withContext(Dispatchers.IO) { ProducerCardFiles.myFaceUrl(context, ProducerCardFiles.Side.FRONT) }
            if (saved == null && facePreview[ProducerCardFiles.Side.FRONT] == null) {
                pickingFace = ProducerCardFiles.Side.FRONT
                pickFace.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly))
            }
        }
    }

    fun save() {
        val invalid = validationNow
        if (invalid != null) {
            error = producerCardInputErrorMessage(invalid)
            return
        }
        isSaving = true
        scope.launch {
            try {
                onSave(draft())
                // 名刺を保存できてから写真を書く (保存に失敗して編集をやめたとき、写真だけ変わらないように)。
                if (photoDirty) {
                    val source = photoSource
                    val result = crop
                    val origin = photoOrigin
                    withContext(Dispatchers.IO) {
                        if (source != null) ProducerCardFiles.saveMyPhoto(context, source, result, origin, writeSource = photoSourceChanged)
                        else ProducerCardFiles.deleteMyPhoto(context)
                    }
                }
                val oshiImages = oshiImageDraft.toMap()
                withContext(Dispatchers.IO) {
                    oshiImages.forEach { (id, uri) ->
                        val bitmap = uri?.let { ProducerCardFiles.decodeBounded(File(Uri.parse(it).path.orEmpty()), 2000) }
                        if (bitmap != null) ProducerCardFiles.saveMyOshiImage(context, bitmap, id)
                        else ProducerCardFiles.deleteMyOshiImage(context, id)
                    }
                }
                val placed = stickers
                val newStickers = stickerNewData.toMap()
                if (placed != savedStickers || newStickers.isNotEmpty()) {
                    withContext(Dispatchers.IO) { ProducerCardFiles.saveMyStickers(context, placed, newStickers) }
                }
                val faces = faceDirty.associateWith { faceImages[it] }
                withContext(Dispatchers.IO) {
                    faces.forEach { (side, image) ->
                        if (image != null) ProducerCardFiles.saveMyFace(context, image, side)
                        else ProducerCardFiles.deleteMyFace(context, side)
                    }
                }
                onDismiss()
            } catch (e: Exception) {
                error = L10n.ProducerCard.editSaveFailedReason(reason = e.message.orEmpty()).text()
            } finally {
                isSaving = false
            }
        }
    }

    // 書きかけを指で払って消さない (iOS `interactiveDismissDisabled(isDirty)`)。
    // 判定の関数は同じものを渡し続ける (書き換わるたびに別の関数を渡すと、シートの状態が作り直されて
    // 開き直しや閉じる動きが途中で入る)。止めるのは閉じる動きだけ。
    val sheetState = rememberModalBottomSheetState(
        skipPartiallyExpanded = true,
        confirmValueChange = remember { { value: SheetValue -> value != SheetValue.Hidden || !dirtyNow } }
    )
    ModalBottomSheet(onDismissRequest = { cancel() }, sheetState = sheetState, containerColor = DS.bg) {
        Box {
            // 見本は画面の上に固定する (下の欄は別にスクロールし、写真やリンクを足して見本の背が
            // 変わっても欄は動かない。実機で「操作するたびにレイアウトがずれる」と指摘された)。
            Column(Modifier.fillMaxWidth().fillMaxHeight(0.92f)) {
                ImasSheetToolbar(
                    ImasSheetToolbarKind.Edit(canSave = canSave, isSaving = isSaving, onCancel = { cancel() }, onSave = { save() }),
                    title = if (card.name.isEmpty()) L10n.ProducerCard.editTitleNew.text() else L10n.ProducerCard.editTitle.text()
                )
                ImasPinnedPreview {
                    CardPreview(
                        draft(), record, directory, previewPortrait, photoOrigin,
                        facePreview[ProducerCardFiles.Side.FRONT]?.let { ProducerCardFace(it, facePreview[ProducerCardFiles.Side.BACK]) },
                        oshiImageDraft,
                        previewStickers(stickers, stickerImages)
                    )
                }
                Column(
                    Modifier
                        .weight(1f)
                        .verticalScroll(rememberScrollState())
                        .padding(horizontal = DS.Space.screen)
                        .padding(bottom = DS.Space.section),
                    verticalArrangement = Arrangement.spacedBy(DS.Space.gapLoose)
                ) {
                    ImasFormCard {
                        ImasFormTextField(
                            label = L10n.ProducerCard.name.text(), imprint = "NAME", text = name, onTextChange = { name = it },
                            prompt = L10n.ProducerCard.editNamePrompt.text(),
                            error = if (name.length > limits.maxNameChars.toInt()) L10n.ProducerCard.nameTooLong(max = limits.maxNameChars.toInt()).text() else null,
                            isTitle = true
                        )
                        ImasFormTextArea(
                            label = L10n.ProducerCard.editMessage.text(), imprint = "MESSAGE", icon = null, text = message,
                            onTextChange = { message = it }, prompt = L10n.ProducerCard.editMessagePrompt.text(),
                            limit = limits.maxMessageChars.toInt()
                        )
                        ImasFormField(label = L10n.ProducerCard.editSince.text(), imprint = "SINCE") {
                            YearPicker(selected = sinceYear, onSelect = { sinceYear = it })
                        }
                    }

                    ImasFormCard {
                        ImasFormField(label = L10n.ProducerCard.editDesign.text(), imprint = "DESIGN") {
                            val assets = context.assets
                            val frontFace = facePreview[ProducerCardFiles.Side.FRONT]
                            val options = remember(designs, frontFace, leadImage) {
                                designs.map {
                                    ImasCardDesignOption(it.key, it.label, designLook(it.design, frontFace, leadImage), ImasCardNameFonts.family(assets, it.font.fileStem))
                                }
                            }
                            // 見本の札も刷る色で (墨なら色なし)。
                            val lead = when (val c = cardInkNormalize(ink, oshi.map { it.id })) {
                                CardInk.Sumi -> null
                                is CardInk.Oshi -> oshi.firstOrNull { it.id == c.idolId } ?: oshi.firstOrNull()
                                null -> oshi.firstOrNull()
                            }
                            ImasCardDesignPicker(
                                options = options, selection = design, onSelect = { design = it }, sample = name.trim(),
                                seed = lead?.color, brand = lead?.brandId
                            )
                        }
                        if (selectedDesign.usesFaceImage) {
                            ImasFormField(
                                label = L10n.ProducerCard.editFace.text(), imprint = "FACE",
                                error = if (facePreview[ProducerCardFiles.Side.FRONT] == null) L10n.ProducerCard.editFaceFrontRequired.text() else null
                            ) {
                                Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gapLoose)) {
                                    Row(horizontalArrangement = Arrangement.spacedBy(DS.Space.gapLoose), verticalAlignment = Alignment.Top) {
                                        listOf(ProducerCardFiles.Side.FRONT to L10n.ProducerCard.sideFront.text(), ProducerCardFiles.Side.BACK to L10n.ProducerCard.editFaceBackOptional.text()).forEach { (side, title) ->
                                            FaceSlot(
                                                title = title,
                                                preview = facePreview[side],
                                                canAdjust = faceSources[side] != null,
                                                onPick = {
                                                    pickingFace = side
                                                    pickFace.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly))
                                                },
                                                onAdjust = { faceSources[side]?.let { faceCorners = FaceCornerDraft(side, it) } },
                                                onRemove = { removeFace(side) },
                                                modifier = Modifier.weight(1f)
                                            )
                                        }
                                    }
                                    Text(
                                        L10n.ProducerCard.editFaceNote.text(),
                                        style = ImasTextRole.NOTE.style, color = ImasTextRole.NOTE.color
                                    )
                                    faceNotice?.let { Text(it, style = ImasTextRole.NOTE.style, color = DS.ink) }
                                }
                            }
                        } else {
                            InkField(ink = ink, oshi = oshi, onSelect = { ink = it })
                            CardStickerField(
                                stickers = stickers, images = stickerImages,
                                onPlace = { placingStickers = true },
                                onAdd = { pickSticker.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)) }
                            )
                        }
                    }

                    // 付けている称号 (称号ガチャ)。付け外しはガチャのサーバー (PUT /me/title) に置く。
                    if (module.authService.state.collectAsState().value.isSignedIn) {
                        val worn by module.gachaRepository.worn.collectAsState()
                        var pickingTitle by remember { mutableStateOf(false) }
                        LaunchedEffect(Unit) { module.gachaRepository.refresh() }
                        ImasFormCard {
                            ImasFormField(label = L10n.ProducerCard.editHonor.text(), imprint = "TITLE") {
                                ImasNavRow(
                                    title = worn?.title ?: L10n.ProducerCard.editHonorNone.text(),
                                    subtitle = worn?.let { L10n.ProducerCard.editHonorFromGacha(rarity = it.rarity).text() } ?: L10n.ProducerCard.editHonorHint.text(),
                                    icon = Icons.Filled.MilitaryTech,
                                    subtitleLineLimit = 2,
                                    onClick = { pickingTitle = true }
                                )
                            }
                        }
                        if (pickingTitle) {
                            ModalBottomSheet(
                                onDismissRequest = { pickingTitle = false },
                                sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
                                containerColor = DS.bg
                            ) {
                                Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(bottom = DS.Space.section)) {
                                    ImasSheetToolbar(ImasSheetToolbarKind.Read(onClose = { pickingTitle = false }))
                                    Box(Modifier.padding(horizontal = DS.Space.screen)) {
                                        com.fugaif.imaslivedb.ui.games.GachaTitlePickerContent(onDone = { pickingTitle = false })
                                    }
                                }
                            }
                        }
                    }

                    ImasFormCard {
                        ImasFormField(label = L10n.ProducerCard.editPhoto.text(), imprint = "PHOTO") {
                            val handle = cardXAvatarHandle(draft().links)
                            Row(horizontalArrangement = Arrangement.spacedBy(DS.Space.gapLoose), verticalAlignment = Alignment.Top) {
                                previewPortrait?.let { ImasCardPortraitThumbnail(url = it, round = cardPhotoShape(photoOrigin) == CardPhotoShape.ROUND) }
                                Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
                                    CardEditorAction(Icons.Filled.Photo, if (photoSource == null) L10n.ProducerCard.editPhotoPick.text() else L10n.ProducerCard.editPhotoChange.text()) {
                                        pickPhoto.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly))
                                    }
                                    if (handle != null) {
                                        CardEditorAction(
                                            Icons.Filled.AccountCircle,
                                            if (isFetchingAvatar) L10n.ProducerCard.editPhotoXLoading.text() else L10n.ProducerCard.editPhotoXUse(handle = handle).text(),
                                            enabled = !isFetchingAvatar
                                        ) { useXAvatar(handle) }
                                    }
                                    val source = photoSource
                                    if (source != null) {
                                        CardEditorAction(Icons.Filled.Crop, L10n.ProducerCard.editPhotoPosition.text()) { cropping = CropDraft(source, crop, photoOrigin) }
                                        CardEditorAction(Icons.Filled.RemoveCircleOutline, L10n.ProducerCard.editPhotoRemove.text(), tint = DS.danger, onClick = { removePhoto() })
                                    }
                                    val notice = avatarNotice
                                    if (notice != null) {
                                        Text(notice, style = ImasTextRole.NOTE.style, color = DS.danger)
                                    } else if (source == null) {
                                        Text(L10n.ProducerCard.editPhotoNote.text(), style = ImasTextRole.NOTE.style, color = ImasTextRole.NOTE.color)
                                    }
                                }
                            }
                        }
                    }

                    ImasFormCard {
                        ImasFormField(label = L10n.ProducerCard.editOshiTitle.text(), imprint = "OSHI") {
                            if (oshi.isEmpty()) {
                                Text(L10n.ProducerCard.editOshiEmpty.text(), style = ImasTextRole.NOTE.style, color = ImasTextRole.NOTE.color)
                            } else {
                                Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
                                    oshi.forEach { idol ->
                                        val cardImage = if (oshiImageDraft.containsKey(idol.id)) oshiImageDraft[idol.id]
                                        else ProducerCardFiles.myOshiImageUrl(context, idol.id)
                                        Row(horizontalArrangement = Arrangement.spacedBy(DS.Space.gap), verticalAlignment = Alignment.CenterVertically) {
                                            ImasAvatar(
                                                label = idol.shortName, seed = idol.color, brand = idol.brandId,
                                                size = DS.Size.avatarSmall, isPick = true,
                                                imageUrl = cardImage, entityId = if (cardImage == null) idol.id else null
                                            )
                                            Column(Modifier.weight(1f)) {
                                                Text(idol.name, style = ImasTextRole.ROW_TITLE.style, color = DS.ink)
                                                if (hasCardOshiImage(idol.id)) {
                                                    Text(L10n.ProducerCard.editOshiImage.text(), style = ImasTextRole.NOTE.style, color = ImasTextRole.NOTE.color)
                                                }
                                            }
                                            ImasIconButton(
                                                icon = Icons.Filled.Photo, label = L10n.ProducerCard.editOshiImageForIdol(name = idol.name).text(),
                                                size = ImasIconButtonSize.SMALL,
                                                onClick = {
                                                    if (hasCardOshiImage(idol.id)) oshiImageMenuTarget = idol else startPickOshiImage(idol.id)
                                                }
                                            )
                                        }
                                    }
                                    val byHand = producerCardOshiPicks(oshiChoice, oshiEntries).chosenByHand
                                    Text(
                                        L10n.ProducerCard.editOshiImageNote.text(),
                                        style = ImasTextRole.NOTE.style, color = ImasTextRole.NOTE.color
                                    )
                                    ImasNavRow(
                                        title = L10n.ProducerCard.editOshiPick.text(),
                                        subtitle = if (byHand) L10n.ProducerCard.editOshiPicked(count = oshi.size).text() else L10n.ProducerCard.editOshiAuto.text(),
                                        icon = Icons.Filled.RecentActors, subtitleLineLimit = 2
                                    ) { showingOshiPicker = true }
                                }
                            }
                        }
                        FieldToggle(ProducerCardField.OSHI, L10n.ProducerCard.editShowOshi.text(), null, hidden) { hidden = it }
                        FieldToggle(ProducerCardField.BRAND_LABELS, L10n.ProducerCard.editShowBrand.text(), null, hidden) { hidden = it }
                    }

                    ImasFormCard {
                        ImasFormField(label = L10n.ProducerCard.editLinks.text(), imprint = "LINKS") {
                            Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gapLoose)) {
                                links.forEachIndexed { index, link ->
                                    val info = kinds.firstOrNull { it.kind == link.kind }
                                    LinkEditor(
                                        label = info?.label.orEmpty(),
                                        placeholder = info?.placeholder.orEmpty(),
                                        link = link,
                                        onChange = { links[index] = link.copy(value = it) },
                                        onRemove = { links.removeAll { it.id == link.id } }
                                    )
                                }
                                if (links.size < limits.maxLinks.toInt()) {
                                    AddLinkMenu(kinds.map { it.label to it.kind }) { kind -> links.add(EditableLink(kind = kind, value = "")) }
                                }
                            }
                        }
                        FieldToggle(ProducerCardField.LINKS, L10n.ProducerCard.editShowLinks.text(), null, hidden) { hidden = it }
                    }

                    ImasFormCard {
                        ImasFormField(
                            label = L10n.ProducerCard.qrOwn.text(), imprint = "QR",
                            error = if (qrInvalid) producerCardInputErrorMessage(ProducerCardInputError.QR_URL_INVALID) else null
                        ) {
                            QrEditor(
                                value = qrUrl,
                                onChange = { qrUrl = it },
                                links = draft().links.map { cardLinkView(it) },
                                onReadPhoto = { pickQrPhoto.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)) },
                                notice = qrNotice
                            )
                        }
                    }

                    val summary = record?.summary
                    ImasFormCard {
                        FieldToggle(
                            ProducerCardField.SHOW_COUNT, L10n.ProducerCard.editShowCount.text(),
                            summary?.let { L10n.ProducerCard.statShowsValue(shows = ProducerCardDisplay.number(it.showCount.toLong())).text() }, hidden
                        ) { hidden = it }
                        FieldToggle(
                            ProducerCardField.SONG_COUNT, L10n.ProducerCard.editSongCount.text(),
                            record?.let { L10n.ProducerCard.statSongsValue(songs = ProducerCardDisplay.number(it.songCount.toLong())).text() }, hidden
                        ) { hidden = it }
                        FieldToggle(
                            ProducerCardField.NEXT, L10n.ProducerCard.statNextShow.text(),
                            if (summary?.nextShowId == null) L10n.ProducerCard.editNoNext.text() else null, hidden
                        ) { hidden = it }
                        FieldToggle(ProducerCardField.ATTENDED, L10n.ProducerCard.editAttended.text(), L10n.ProducerCard.editAttendedDetail.text(), hidden) { hidden = it }
                    }

                    // P名刺の画像に載るもの (名刺の QR には入らない)。
                    ImasFormCard {
                        ImasFormField(label = L10n.ProducerCard.editSongsTitle.text(), imprint = "SONGS") {
                            Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
                                ImasNavRow(
                                    title = L10n.ProducerCard.songsPick.text(), subtitle = songsSummary(songs, favorites),
                                    icon = Icons.AutoMirrored.Filled.QueueMusic, subtitleLineLimit = 2
                                ) { showingSongPicker = true }
                                Text(
                                    L10n.ProducerCard.editSongsNote.text(),
                                    style = ImasTextRole.NOTE.style, color = ImasTextRole.NOTE.color
                                )
                            }
                        }
                        ImasFormField(label = L10n.ProducerCard.editBrandsTitle.text(), imprint = "BRANDS") {
                            ImasNavRow(
                                title = L10n.ProducerCard.editBrandsPick.text(), subtitle = brandRoleSummary,
                                icon = Icons.Filled.RadioButtonChecked, subtitleLineLimit = 2
                            ) { showingBrandSettings = true }
                        }
                    }

                    val shownError = error ?: validation?.takeIf { it == ProducerCardInputError.TOO_LONG }?.let { producerCardInputErrorMessage(it) }
                    shownError?.let { Text(it, style = ImasTextRole.NOTE.style, color = DS.danger) }
                    if (producerCardEmbedsCardId()) {
                        CardIdCard(renewedCardId, onRenew = { confirmRenewCardId = true })
                        ImasNote(L10n.ProducerCard.editNoteCardId.text())
                    } else if (design != designs[0].key || ink != null || qrUrl.trim().isNotEmpty()) {
                        ImasNote(L10n.ProducerCard.editNoteNewDesign.text())
                    }
                    ImasNote(L10n.ProducerCard.editNoteOffline.text())
                }
            }
            ImasSavingOverlay(isSaving = isSaving || isReadingFace, label = if (isReadingFace) L10n.ProducerCard.editProcessingImage.text() else L10n.Common.statusSaving.text())
        }
    }

    ImasDiscardConfirmation(isPresented = confirmDiscard, onDismiss = { confirmDiscard = false }, onDiscard = {
        confirmDiscard = false
        onDismiss()
    })
    ImasChoiceDialog(
        title = oshiImageMenuTarget?.let { L10n.ProducerCard.editOshiImageForIdol(name = it.name).text() }.orEmpty(),
        isPresented = oshiImageMenuTarget != null,
        options = listOf("repick" to L10n.ProducerCard.editOshiImageChange.text(), "revert" to L10n.ProducerCard.editOshiImageReset.text()),
        onPick = { key ->
            val idol = oshiImageMenuTarget
            if (idol != null) {
                if (key == "repick") startPickOshiImage(idol.id) else oshiImageDraft[idol.id] = null
            }
        },
        onDismiss = { oshiImageMenuTarget = null }
    )
    ImasConfirmDestructive(
        title = L10n.ProducerCard.editRenewIdConfirm.text(),
        isPresented = confirmRenewCardId,
        onDismiss = { confirmRenewCardId = false },
        actionTitle = L10n.ProducerCard.editRenewIdAction.text(),
        message = renewCardIdNote,
        onConfirm = { renewedCardId = producerCardNewId(UUID.randomUUID().toString()) }
    )
    faceCorners?.let { draft ->
        PaperCardCornerSheet(
            image = draft.source.original,
            initial = draft.source.corners ?: PaperCardRectifier.defaultCorners,
            onDone = { applyFaceCorners(draft.side, draft.source, it) },
            onDismiss = { faceCorners = null }
        )
    }
    if (showingSongPicker) {
        ImasFullScreenDialog(onDismissRequest = { showingSongPicker = false }) {
            FavoriteSongPickerScreen(chosen = songs, onChange = { songs = it }, onBack = { showingSongPicker = false })
        }
    }
    if (showingOshiPicker) {
        ImasFullScreenDialog(onDismissRequest = { showingOshiPicker = false }) {
            CardOshiPickerScreen(
                chosen = oshiChoice, oshi = oshiEntries, idols = oshiIdols,
                onChange = { oshiChoice = it }, onBack = { showingOshiPicker = false }
            )
        }
    }
    stickerSource?.let { image ->
        StickerPrepSheet(image = image, onUse = { png -> addSticker(png) }, onDismiss = { stickerSource = null })
    }
    if (placingStickers) {
        ImasFullScreenDialog(onDismissRequest = { placingStickers = false }) {
            StickerPlacementScreen(
                card = rememberPreviewContent(
                    draft(), record, directory, previewPortrait, photoOrigin,
                    facePreview[ProducerCardFiles.Side.FRONT]?.let { ProducerCardFace(it, facePreview[ProducerCardFiles.Side.BACK]) },
                    oshiImageDraft, emptyList()
                ),
                images = stickerImages, stickers = stickers,
                onChange = { stickers = it },
                onBack = { placingStickers = false }
            )
        }
    }
    if (showingBrandSettings) {
        ImasFullScreenDialog(onDismissRequest = { showingBrandSettings = false }) { BrandRoleSettingsScreen(onBack = { showingBrandSettings = false }) }
    }
    cropping?.let { draft ->
        CardPhotoCropSheet(
            image = draft.image,
            initial = draft.crop,
            onDone = { applyCrop(draft.image, it, draft.origin) },
            onDismiss = { cropping = null },
            round = cardPhotoShape(draft.origin) == CardPhotoShape.ROUND
        )
    }
}

/** 切り抜きのシートに渡すもの。 */
private class CropDraft(val image: Bitmap, val crop: ImasPortraitCrop, val origin: CardPhotoSource)

/** 自作の名刺の画像の四隅を直すシートに渡すもの。 */
private class FaceCornerDraft(val side: ProducerCardFiles.Side, val source: PaperPhotoSource)

/** 見本に出す切り抜き済みの写真の一時置き場。 */
private fun previewFolder(context: Context): File = File(context.cacheDir, "producer_card_edit")

/** 名刺用の担当の画像の一時置き場。 */
private fun oshiDraftFolder(context: Context): File = File(context.cacheDir, "producer_card_oshi_edit")

/** 自作の名刺の画像の一時置き場。 */
private fun faceFolder(context: Context): File = File(context.cacheDir, "producer_card_face_edit")

/** デザインの札に組む小さな名刺の形。 */
private fun designLook(design: CardDesign, frontFace: String?, leadImage: String?): ImasCardDesignOption.Look = when (design) {
    CardDesign.PASS -> ImasCardDesignOption.Look.Pass
    CardDesign.TICKET -> ImasCardDesignOption.Look.Ticket
    CardDesign.FORMAL -> ImasCardDesignOption.Look.Formal
    CardDesign.VERTICAL -> ImasCardDesignOption.Look.Vertical
    CardDesign.POP -> ImasCardDesignOption.Look.Pop
    CardDesign.SUMI -> ImasCardDesignOption.Look.Sumi
    CardDesign.NIGHT -> ImasCardDesignOption.Look.Night
    CardDesign.CHEKI -> ImasCardDesignOption.Look.Cheki
    CardDesign.TRADING -> ImasCardDesignOption.Look.Trading
    CardDesign.STRIPES -> ImasCardDesignOption.Look.Stripes
    CardDesign.OSHI -> ImasCardDesignOption.Look.Oshi(leadImage)
    CardDesign.CUSTOM -> ImasCardDesignOption.Look.Face(frontFace)
}

/** 選んだ曲の題 (まだ選んでいなければお気に入りの新しい順。並べ方はコア)。 */
private fun songsSummary(chosen: List<String>?, favorites: List<ProfileSongInput>): String {
    if (favorites.isEmpty()) return L10n.ProducerCard.songsEmptyTitle.text()
    val picks = favoriteSongPicks(chosen, favorites)
    val titles = picks.picked.joinToString("") { "「${it.title}」" }
    if (titles.isEmpty()) return L10n.ProducerCard.editHidden.text()
    return if (picks.chosenByHand) titles else L10n.ProducerCard.editSongsAuto(titles = titles).text()
}

/** 自作の名刺の画像の 1 面 (表・裏) の欄。 */
@Composable
private fun FaceSlot(
    title: String,
    preview: String?,
    canAdjust: Boolean,
    onPick: () -> Unit,
    onAdjust: () -> Unit,
    onRemove: () -> Unit,
    modifier: Modifier = Modifier
) {
    Column(modifier, verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
        Text(title, style = ImasTextRole.ROW_LABEL.style, color = DS.ink2)
        if (preview != null) ImasCardFace(front = preview, label = L10n.ProducerCard.editFaceSideA11y(side = title).resolve())
        CardEditorAction(Icons.Filled.PhotoLibrary, if (preview == null) L10n.ProducerCard.editFacePick.resolve() else L10n.ProducerCard.editFaceRepick.resolve(), onClick = onPick)
        if (canAdjust) CardEditorAction(Icons.Filled.Crop, L10n.ProducerCard.cornersTitle.resolve(), onClick = onAdjust)
        if (preview != null) CardEditorAction(Icons.Filled.RemoveCircleOutline, L10n.ProducerCard.actionRemove.resolve(), tint = DS.danger, onClick = onRemove)
    }
}

/**
 * 今の入力で組んだ名刺の表 (保存前でもその場で見た目に出す)。名刺は 91:55 の紙 1 枚なので、
 * 入力で背が変わらない (名刺の下の詳細は出さない・返さない)。
 */
@Composable
private fun CardPreview(
    draft: MyProducerCard,
    record: ProducerCardMyRecord?,
    directory: ProducerCardDirectory,
    portraitUrl: String?,
    portraitSource: CardPhotoSource,
    face: ProducerCardFace?,
    oshiImageDraft: Map<String, String?>,
    stickers: List<ImasMeishiSticker>
) {
    val content = rememberPreviewContent(draft, record, directory, portraitUrl, portraitSource, face, oshiImageDraft, stickers)
    ImasProducerCard(content, isFlippable = false, modifier = Modifier.semantics { contentDescription = L10n.ProducerCard.editPreviewA11y.text() })
}

/** 今の入力で組んだ名刺の中身 (素材を重ねるかは [stickers] で決める。素材を置く画面の下敷きは空で渡す)。 */
@Composable
private fun rememberPreviewContent(
    draft: MyProducerCard,
    record: ProducerCardMyRecord?,
    directory: ProducerCardDirectory,
    portraitUrl: String?,
    portraitSource: CardPhotoSource,
    face: ProducerCardFace?,
    oshiImageDraft: Map<String, String?>,
    stickers: List<ImasMeishiSticker>
): ImasProducerCardContent {
    val rec = record ?: ProducerCardMyRecord(oshiIds = emptyList(), attended = emptyList(), songCount = 0)
    val sample = draft.copy(name = draft.name.ifEmpty { L10n.ProducerCard.name.resolve() })
    val card = encodeProducerCard(ProducerCardAssembler.input(sample, rec)).card
    return rememberProducerCardContent(
        card = card, directory = directory, ownImages = true, portraitUrl = portraitUrl, portraitSource = portraitSource, face = face,
        ownOshiDraft = oshiImageDraft, stickers = stickers
    )
}

/** 見本に重ねる素材 (画像の在り処が分かるものだけ。重なりの順)。 */
private fun previewStickers(stickers: List<CardSticker>, images: Map<String, String>): List<ImasMeishiSticker> =
    stickers.mapNotNull { s -> images[s.id]?.let { ProducerCardDisplay.stickerView(s, ImasMeishiPicture.Url(it)) } }

/** 自分の QR の欄 (URL を打つ・名刺のリンクから選ぶ・写真の QR を読む)。 */
@Composable
private fun QrEditor(
    value: String,
    onChange: (String) -> Unit,
    links: List<CardLinkView>,
    onReadPhoto: () -> Unit,
    notice: String?
) {
    Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
        Row(horizontalArrangement = Arrangement.spacedBy(DS.Space.gap), verticalAlignment = Alignment.CenterVertically) {
            val ink = DS.ink
            BasicTextField(
                value = value,
                onValueChange = onChange,
                singleLine = true,
                textStyle = ImasTextRole.VALUE.style.copy(color = ink),
                cursorBrush = SolidColor(ink),
                keyboardOptions = KeyboardOptions(
                    capitalization = KeyboardCapitalization.None,
                    autoCorrectEnabled = false,
                    keyboardType = KeyboardType.Uri
                ),
                modifier = Modifier.weight(1f),
                decorationBox = { inner ->
                    Box {
                        if (value.isEmpty()) Text("https://lit.link/…", style = ImasTextRole.VALUE.style, color = DS.ink3)
                        inner()
                    }
                }
            )
            if (value.isNotEmpty()) {
                ImasIconButton(
                    icon = Icons.Filled.RemoveCircleOutline,
                    label = L10n.ProducerCard.editQrRemoveA11y.resolve(),
                    onClick = { onChange("") },
                    size = ImasIconButtonSize.SMALL,
                    style = ImasIconButtonStyle.PLAIN
                )
            }
        }
        if (links.isNotEmpty()) {
            var open by remember { mutableStateOf(false) }
            Box {
                CardEditorAction(Icons.Filled.Link, L10n.ProducerCard.editQrFromLinks.resolve()) { open = true }
                DropdownMenu(expanded = open, onDismissRequest = { open = false }) {
                    links.forEach { view ->
                        DropdownMenuItem(text = { Text("${view.label} ${view.display}") }, onClick = { open = false; onChange(view.url) })
                    }
                }
            }
        }
        CardEditorAction(Icons.Filled.QrCodeScanner, L10n.ProducerCard.editQrFromPhoto.resolve(), onClick = onReadPhoto)
        notice?.let { Text(it, style = ImasTextRole.NOTE.style, color = DS.danger) }
    }
}

/** 編集画面の小さな操作 (写真を選ぶ・位置を直す・リンクから選ぶ)。 */
@Composable
internal fun CardEditorAction(
    icon: ImageVector,
    title: String,
    tint: Color = DS.ink,
    enabled: Boolean = true,
    onClick: () -> Unit
) {
    Row(
        if (enabled) Modifier.imasRowPress(onClick = onClick) else Modifier,
        horizontalArrangement = Arrangement.spacedBy(DS.Space.gapTight),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Icon(icon, contentDescription = null, tint = tint)
        Text(title, style = ImasTextRole.ROW_LABEL.style, color = tint)
    }
}

/** 名刺の写真を枠に合わせるシート (iOS `CardPhotoCropSheet`)。引いて動かし、つまんで広げ、✓ で決める。 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
internal fun CardPhotoCropSheet(
    image: Bitmap,
    initial: ImasPortraitCrop,
    onDone: (ImasPortraitCrop) -> Unit,
    onDismiss: () -> Unit,
    /** 切り抜く枠 (P名刺は正方形)。 */
    frame: ImasPortraitCrop.Frame = ImasPortraitCrop.Frame.CARD,
    /** 丸く切る写真 (X のアイコン)。 */
    round: Boolean = false,
    note: String = L10n.ProducerCard.editPhotoCropNoteAndroid.resolve()
) {
    var crop by remember { mutableStateOf(initial.clamped(image.width.toFloat(), image.height.toFloat(), frame)) }
    ModalBottomSheet(
        onDismissRequest = onDismiss,
        // 写真を指で動かすので、引いてもシートが下がらないようにする (× で閉じる)。
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true, confirmValueChange = { it != SheetValue.Hidden }),
        containerColor = DS.bg
    ) {
        Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(bottom = DS.Space.section)) {
            ImasSheetToolbar(
                ImasSheetToolbarKind.Edit(canSave = true, isSaving = false, onCancel = onDismiss, onSave = {
                    onDone(crop)
                    onDismiss()
                }),
                title = L10n.ProducerCard.editPhotoCropTitle.resolve()
            )
            Column(
                Modifier.padding(horizontal = DS.Space.screen),
                verticalArrangement = Arrangement.spacedBy(DS.Space.gapLoose)
            ) {
                ImasPortraitCropper(image = image, crop = crop, onCropChange = { crop = it }, frame = frame, round = round)
                ImasNote(note)
            }
        }
    }
}

@Composable
private fun FieldToggle(
    field: ProducerCardField,
    title: String,
    value: String?,
    hidden: Set<ProducerCardField>,
    onChange: (Set<ProducerCardField>) -> Unit
) {
    ImasFormToggle(
        label = value?.let { "${field.label} · $it" } ?: field.label,
        title = title,
        isOn = field !in hidden,
        onCheckedChange = { on -> onChange(if (on) hidden - field else hidden + field) }
    )
}

@Composable
private fun YearPicker(selected: Int?, onSelect: (Int?) -> Unit) {
    var open by remember { mutableStateOf(false) }
    val years = remember { (LocalDate.now().year.coerceAtLeast(2005) downTo 2005).toList() }
    Box {
        Text(
            selected?.let { L10n.ProducerCard.editYear(year = it.toString()).resolve() } ?: L10n.ProducerCard.editHidden.resolve(),
            style = ImasTextRole.VALUE.style,
            color = DS.ink,
            modifier = Modifier.imasRowPress(onClick = { open = true })
        )
        DropdownMenu(expanded = open, onDismissRequest = { open = false }) {
            DropdownMenuItem(text = { Text(L10n.ProducerCard.editHidden.resolve()) }, onClick = { open = false; onSelect(null) })
            years.forEach { year ->
                DropdownMenuItem(text = { Text(L10n.ProducerCard.editYear(year = year.toString()).resolve()) }, onClick = { open = false; onSelect(year) })
            }
        }
    }
}

@Composable
private fun AddLinkMenu(kinds: List<Pair<String, CardLinkKind>>, onAdd: (CardLinkKind) -> Unit) {
    var open by remember { mutableStateOf(false) }
    Box {
        Row(
            Modifier.imasRowPress(onClick = { open = true }),
            horizontalArrangement = Arrangement.spacedBy(DS.Space.gapTight),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Icon(Icons.Filled.Add, contentDescription = null, tint = DS.ink)
            Text(L10n.ProducerCard.editLinksAdd.resolve(), style = ImasTextRole.ROW_LABEL.style, color = DS.ink)
        }
        DropdownMenu(expanded = open, onDismissRequest = { open = false }) {
            kinds.forEach { (label, kind) ->
                DropdownMenuItem(text = { Text(label) }, onClick = { open = false; onAdd(kind) })
            }
        }
    }
}

@Composable
private fun LinkEditor(
    label: String,
    placeholder: String,
    link: EditableLink,
    onChange: (String) -> Unit,
    onRemove: () -> Unit
) {
    val invalid = link.value.isNotBlank() && normalizeCardLink(CardLink(link.kind, link.value)) == null
    Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight)) {
        Row(horizontalArrangement = Arrangement.spacedBy(DS.Space.gap), verticalAlignment = Alignment.CenterVertically) {
            Text(label, style = ImasTextRole.VALUE.style, color = DS.ink2)
            val ink = DS.ink
            BasicTextField(
                value = link.value,
                onValueChange = onChange,
                singleLine = true,
                textStyle = ImasTextRole.VALUE.style.copy(color = ink),
                cursorBrush = SolidColor(ink),
                keyboardOptions = KeyboardOptions(
                    capitalization = KeyboardCapitalization.None,
                    autoCorrectEnabled = false,
                    keyboardType = KeyboardType.Uri
                ),
                modifier = Modifier.weight(1f),
                decorationBox = { inner ->
                    Box {
                        if (link.value.isEmpty()) Text(placeholder, style = ImasTextRole.VALUE.style, color = DS.ink3)
                        inner()
                    }
                }
            )
            ImasIconButton(
                icon = Icons.Filled.RemoveCircleOutline,
                label = L10n.ProducerCard.editLinksRemoveA11y(label = label.ifEmpty { L10n.ProducerCard.editLinks.text() }).resolve(),
                onClick = onRemove,
                size = ImasIconButtonSize.SMALL,
                style = ImasIconButtonStyle.PLAIN
            )
        }
        if (invalid) Text(L10n.ProducerCard.editLinksInvalid.resolve(), style = ImasTextRole.NOTE.style, color = DS.danger)
    }
}

/** 刷る色: 名刺に載せる担当の誰の色で帯・罫・判子を刷るか、墨一色か (既定は先頭の担当)。iOS `inkField`。 */
@Composable
private fun InkField(ink: CardInk?, oshi: List<Idol>, onSelect: (CardInk?) -> Unit) {
    val byId = remember(oshi) { oshi.associateBy { it.id } }
    val choices = remember(ink, oshi) { cardInkChoices(ink, oshi.map { it.id }) }
    ImasFormField(label = L10n.ProducerCard.editInk.resolve(), imprint = "INK") {
        ImasInkSwatches(
            items = choices.map { choice ->
                val idol = choice.idolId?.let { byId[it] }
                ImasInkSwatch(
                    name = idol?.name ?: choice.label, stamp = idol?.shortName, seed = idol?.color, brand = idol?.brandId,
                    isSelected = choice.selected, accessibilityLabel = idol?.let { L10n.ProducerCard.editInkIdolA11y(name = it.name).resolve() } ?: L10n.ProducerCard.editInkBlackA11y.resolve()
                )
            }
        ) { i -> onSelect(choices[i].ink) }
    }
}
