package com.fugaif.imaslivedb.ui.producercard

import android.graphics.Bitmap
import android.widget.Toast
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.Badge
import androidx.compose.material.icons.filled.ConfirmationNumber
import androidx.compose.material.icons.automirrored.filled.QueueMusic
import androidx.compose.material.icons.filled.Download
import androidx.compose.material.icons.filled.Groups
import androidx.compose.material.icons.filled.Share
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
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
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import com.fugaif.imaslivedb.data.local.BrandRoleStore
import com.fugaif.imaslivedb.data.model.MyProducerCard
import com.fugaif.imaslivedb.data.producercard.ProfileSheetAssembler
import com.fugaif.imaslivedb.data.producercard.ProfileSheetMaterials
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.designsystem.ImasActionRow
import com.fugaif.imaslivedb.ui.designsystem.ImasButton
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonRole
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonSize
import com.fugaif.imaslivedb.ui.designsystem.ImasCard
import com.fugaif.imaslivedb.ui.designsystem.ImasCardList
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyState
import com.fugaif.imaslivedb.ui.designsystem.ImasErrorAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasFormBackdrop
import com.fugaif.imaslivedb.ui.designsystem.ImasIconTileTone
import com.fugaif.imaslivedb.ui.designsystem.ImasListSection
import com.fugaif.imaslivedb.ui.designsystem.ImasNavRow
import com.fugaif.imaslivedb.ui.designsystem.ImasLoadingState
import com.fugaif.imaslivedb.ui.designsystem.ImasPage
import com.fugaif.imaslivedb.ui.designsystem.ImasPinnedPreview
import com.fugaif.imaslivedb.ui.designsystem.ImasRowPosition
import com.fugaif.imaslivedb.ui.designsystem.ImasSegmented
import com.fugaif.imaslivedb.ui.designsystem.ImasToggleRow
import com.fugaif.imaslivedb.ui.polls.UnitPollCandidatePicker
import com.fugaif.imaslivedb.ui.settings.BrandRoleSetupSheet
import com.fugaif.imaslivedb.ui.share.ProfileSheetPreview
import com.fugaif.imaslivedb.ui.share.ShareCardCapture
import com.fugaif.imaslivedb.ui.share.ShareCardFiles
import com.fugaif.imaslivedb.ui.share.ShareCardSaveResult
import com.fugaif.imaslivedb.ui.share.rememberShareCardCapture
import com.fugaif.imaslivedb.ui.theme.DS
import kotlin.coroutines.cancellation.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import uniffi.imas_core.ProfileAutoField
import uniffi.imas_core.ProfileAutoFieldRow
import uniffi.imas_core.ProfileSheet
import uniffi.imas_core.ProfileSheetLayout
import uniffi.imas_core.profileAutoFieldGroups
import uniffi.imas_core.profileSheetLayout
import uniffi.imas_core.profileSheetSizes
import uniffi.imas_core.profileToggleField
import uniffi.imas_core.profileSheetShareText
import uniffi.imas_core.profileUnitsMax
import uniffi.imas_core.profileUnitsNormalize

private const val FILE_PREFIX = "producer_card_image"

/**
 * SNS に貼る P名刺の画像: 自分の P名刺と記録を、P履歴書の様式の 1 枚絵にする (P名刺の 3 つ目の出し方)。
 * iOS `ProducerCardImageView` の移植。
 *
 * 開くとすぐできあがりの見本が上に固定で見え (押すと原寸)、そのまま書き出せる (簡単に作れる)。こだわるなら大きさ (4:5 / 9:16)、
 * 載せる項目の付け外し (見出しごと)、好きな曲と思い出の公演を自分で選べる。
 * 中身はすべて P名刺とアプリの記録から入る: 名前・P歴・写真・ひとこと・リンク・自分の QR は P名刺
 * (直すのは P名刺の編集)、担当ブランドの丸はアプリ全体の設定 ([BrandRoleStore])、参加した公演・回収は記録。
 * 名刺 (交換するもの) に載せない記録の数も、ここ (見せるもの) には載る。
 * 選んだものはその場で自分の名刺の行に保存する。欄の一覧と値・付け外しはコア
 * (`profileAutoFieldGroups` / `profileToggleField`、組みは `profileSheetLayout`)。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ProducerCardImageScreen(onBack: () -> Unit) {
    val context = LocalContext.current
    val module = remember { AppModule.from(context) }
    val scope = rememberCoroutineScope()

    var card by remember { mutableStateOf<MyProducerCard?>(null) }
    var materials by remember { mutableStateOf(ProfileSheetMaterials.EMPTY) }
    var loaded by remember { mutableStateOf(false) }
    var showingBrandSetup by remember { mutableStateOf(false) }
    var showingUnitPicker by remember { mutableStateOf(false) }
    var saveError by remember { mutableStateOf<String?>(null) }
    var exportError by remember { mutableStateOf<String?>(null) }
    var exporting by remember { mutableStateOf(false) }
    // この画面で好きな曲を選び直したか (選び直していなければ、保存のときに P名刺の編集で選んだ最新を使う)。
    var songsTouched by remember { mutableStateOf(false) }
    // 選ぶ画面 (好きな曲・思い出の公演) を開いているとき、その欄。
    var picking by remember { mutableStateOf<ProfileAutoField?>(null) }
    val capture = rememberShareCardCapture()
    // Android 9 以下の保存経路。保存先を選んで戻ってくるまで画像を持っておく。
    var pendingSave by remember { mutableStateOf<Bitmap?>(null) }
    val documentPicker = rememberLauncherForActivityResult(ActivityResultContracts.CreateDocument("image/png")) { uri ->
        val bitmap = pendingSave
        pendingSave = null
        if (uri == null || bitmap == null) return@rememberLauncherForActivityResult
        scope.launch {
            val ok = ShareCardFiles.writeTo(context, uri, bitmap)
            Toast.makeText(context, if (ok) L10n.ProducerCard.imageSaved.text() else L10n.ProducerCard.imageSaveFailedToast.text(), Toast.LENGTH_SHORT).show()
        }
    }

    val sizes = remember { profileSheetSizes() }
    // 最後に流した保存 (選択の保存は順に 1 本ずつ)。
    val lastSave = remember { mutableStateOf<Job?>(null) }

    LaunchedEffect(Unit) {
        val mine = runCatching { module.producerCardRepository.myCard() }.getOrNull()
        // 材料を読み終えてから名刺を入れる (読み込み中に空の材料で並べない)。
        if (mine != null) materials = ProfileSheetAssembler.load(context, module, mine)
        card = mine
        loaded = true
        // 担当ブランドをまだ決めていなければ、はじめて開いたときに 1 度だけ確かめてもらう (画像に丸が付く)。
        if (mine != null && BrandRoleStore.shouldPrompt(context)) {
            BrandRoleStore.markPrompted(context)
            showingBrandSetup = true
        }
    }
    // 担当ブランドの設定が変わったら (はじめの案内・設定の画面)、丸を描き直す。
    val brandRoles by BrandRoleStore.json.collectAsState()
    LaunchedEffect(brandRoles) {
        if (loaded) materials = materials.copy(record = materials.record.copy(brandRolesJson = BrandRoleStore.json(context)))
    }

    /**
     * 選んだらその場で保存する。保存は順に 1 本ずつ流し (古い選択が後から書かれないように。読んで重ねて書くのは
     * リポジトリが 1 本ずつ流す)、失敗したときは最後に変えた分だけ前の選択に戻す。
     * 名刺のほかの欄は DB の最新を使い、好きな曲もこの画面で選び直していなければ DB の最新 (P名刺の編集で直したもの) を使う
     * (開いた時の古い選択で戻さない)。
     * 保存はアプリのスコープで流す (選んですぐ戻っても、画面と一緒に取り消されて書き落とさない。iOS の Task と同じ)。
     */
    fun update(sheet: ProfileSheet) {
        val current = card ?: return
        val previous = current.profile
        card = current.withProfile(sheet)
        // 前の保存が終わってから書く (アプリのスコープは並んで走るので、古い選択が後から書かれないように)。
        val prior = lastSave.value
        lastSave.value = module.appScope.launch {
            prior?.join()
            try {
                module.producerCardRepository.updateMyCard { latest ->
                    val row = latest ?: current
                    row.withProfile(if (songsTouched) sheet else sheet.copy(songs = row.profile.songs))
                }
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                withContext(Dispatchers.Main) {
                    if (card?.profile == sheet) card = card?.withProfile(previous)
                    saveError = e.message ?: L10n.ProducerCard.imageRetryShort.text()
                }
            }
        }
    }

    /** 焼いた画像を渡す。焼けなければ知らせる。 */
    fun withImage(action: suspend (Bitmap) -> Unit) {
        exporting = true
        scope.launch {
            val bitmap = capture.toBitmap()
            if (bitmap == null) exportError = L10n.ProducerCard.imageRetryHint.text() else action(bitmap)
            exporting = false
        }
    }

    fun export() = withImage {
        // 投稿文の候補 (ハッシュタグ) を画像と一緒に渡す (X などで本文に入る)。
        ShareCardFiles.share(context, it, FILE_PREFIX, profileSheetShareText())
    }

    fun saveToPictures() = withImage { bitmap ->
        when (ShareCardFiles.saveToPictures(context, bitmap, FILE_PREFIX)) {
            ShareCardSaveResult.Saved -> Toast.makeText(context, L10n.ProducerCard.imageSavedPictures.text(), Toast.LENGTH_SHORT).show()
            ShareCardSaveResult.NeedsDocumentPicker -> {
                pendingSave = bitmap
                documentPicker.launch(ShareCardFiles.fileName(FILE_PREFIX))
            }
            ShareCardSaveResult.Failed -> Toast.makeText(context, L10n.ProducerCard.imageSaveFailedToast.text(), Toast.LENGTH_SHORT).show()
        }
    }

    // 好きな曲・思い出の公演を選ぶ画面 (この画面の上に重ねる)。戻るで元に戻る。
    val pickingNow = picking
    val mineNow = card
    if (pickingNow != null && mineNow != null) {
        BackHandler { picking = null }
        when (pickingNow) {
            ProfileAutoField.SONGS -> FavoriteSongPickerScreen(
                chosen = mineNow.profile.songs,
                onChange = { ids ->
                    songsTouched = true
                    update(mineNow.profile.copy(songs = ids))
                },
                onBack = { picking = null }
            )
            else -> MemoryShowPickerScreen(
                sheet = mineNow.profile,
                record = materials.record,
                // 選んだ公演だけを今の選択に移す (ほかの欄はこの画面の最新のまま)。
                onChange = { next -> card?.let { update(it.profile.copy(memories = next.memories)) } },
                onBack = { picking = null }
            )
        }
        return
    }

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(L10n.ProducerCard.imageTitle.text()) },
                navigationIcon = {
                    IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = L10n.Common.actionBack.text()) }
                },
                actions = {
                    if (card != null) {
                        IconButton(onClick = { export() }, enabled = !exporting) {
                            Icon(Icons.Filled.Share, contentDescription = L10n.ProducerCard.imageExport.text())
                        }
                    }
                }
            )
        }
    ) { padding ->
        val mine = card
        when {
            !loaded -> ImasLoadingState(Modifier.padding(padding))
            mine == null -> ImasPage(modifier = Modifier.padding(padding)) {
                ImasCard {
                    ImasEmptyState(
                        icon = Icons.Filled.Badge,
                        title = L10n.ProducerCard.mineEmptyTitle.text(),
                        message = L10n.ProducerCard.imageEmptyMessage.text()
                    )
                }
            }
            else -> {
                val sheet = mine.profile
                val layout = profileSheetLayout(sheet, materials.record)
                val groups = profileAutoFieldGroups(sheet, materials.record)
                Column(Modifier.fillMaxSize().padding(padding)) {
                    ImasPinnedPreview(full = { SheetPreview(layout, materials, rememberShareCardCapture()) }) {
                        SheetPreview(layout, materials, capture)
                    }
                    ImasFormBackdrop(Modifier.weight(1f).fillMaxWidth()) {
                        Column(
                            Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(bottom = DS.Space.section),
                            verticalArrangement = Arrangement.spacedBy(DS.Space.gap)
                        ) {
                            ImasListSection(L10n.ProducerCard.imageSize.text()) {
                                ImasSegmented(
                                    labels = sizes.map { "${it.label} ${it.caption}" },
                                    selection = sizes.indexOfFirst { it.size == sheet.size },
                                    onSelect = { i -> update(sheet.copy(size = sizes[i].size)) },
                                    modifier = Modifier.padding(horizontal = DS.Space.rowH, vertical = DS.Space.rowV)
                                )
                            }
                            groups.forEachIndexed { i, group ->
                                ImasListSection(
                                    group.title,
                                    footer = if (i == groups.size - 1) {
                                        L10n.ProducerCard.imageFooter.text()
                                    } else null
                                ) {
                                    group.rows.forEach { row ->
                                        ImasToggleRow(
                                            title = row.label,
                                            subtitle = subtitle(row),
                                            isOn = row.shown,
                                            onCheckedChange = { update(profileToggleField(sheet, row.field)) }
                                        )
                                        if (row.field == ProfileAutoField.UNITS) {
                                            ImasNavRow(
                                                title = L10n.ProducerCard.imagePickUnits(max = profileUnitsMax().toInt()).text(),
                                                icon = Icons.Filled.Groups,
                                                iconTone = ImasIconTileTone.NEUTRAL,
                                                showsChevron = false
                                            ) { showingUnitPicker = true }
                                        }
                                        if (row.pickable && row.shown) {
                                            ImasNavRow(
                                                title = if (row.field == ProfileAutoField.SONGS) L10n.ProducerCard.songsPick.text() else L10n.ProducerCard.imagePickShows.text(),
                                                icon = if (row.field == ProfileAutoField.SONGS) Icons.AutoMirrored.Filled.QueueMusic else Icons.Filled.ConfirmationNumber,
                                                iconTone = ImasIconTileTone.NEUTRAL,
                                                showsChevron = false
                                            ) { picking = row.field }
                                        }
                                    }
                                }
                            }
                            Column(
                                Modifier.padding(horizontal = DS.Space.screen),
                                verticalArrangement = Arrangement.spacedBy(DS.Space.gapLoose)
                            ) {
                                ImasButton(
                                    title = L10n.ProducerCard.imageExport.text(), icon = Icons.Filled.Share, role = ImasButtonRole.PRIMARY,
                                    size = ImasButtonSize.LARGE, fillsWidth = true, isLoading = exporting, onClick = { export() }
                                )
                                ImasCardList {
                                    ImasActionRow(
                                        title = L10n.Sortmaker.exportSave.text(), icon = Icons.Filled.Download,
                                        position = ImasRowPosition.FIRST, onClick = { saveToPictures() }
                                    )
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    val unitsCard = card
    if (showingUnitPicker && unitsCard != null) {
        UnitPollCandidatePicker(
            alreadySelected = unitsCard.profile.units.toSet(),
            remaining = profileUnitsMax().toInt(),
            onDismiss = { showingUnitPicker = false },
            onConfirm = { ids ->
                showingUnitPicker = false
                // 選んだ順を保つ: 残したものはそのまま、新しく選んだものを後ろに (上限はコアで切る)。
                val kept = unitsCard.profile.units.filter { it in ids }
                val added = materials.units.map { it.id }.filter { it in ids && it !in kept }
                val next = profileUnitsNormalize(kept + added)
                materials = materials.copy(
                    record = materials.record.copy(units = ProfileSheetMaterials.unitInputs(next, materials.units))
                )
                update(unitsCard.profile.copy(units = next))
            }
        )
    }
    if (showingBrandSetup) BrandRoleSetupSheet(onDismiss = { showingBrandSetup = false })
    ImasErrorAlert(message = saveError, onDismiss = { saveError = null }, title = L10n.ProducerCard.imageSaveFailed.text())
    ImasErrorAlert(message = exportError, onDismiss = { exportError = null }, title = L10n.ProducerCard.imageExportFailed.text())
}

/** 見本 (実寸の画像を幅に合わせて縮めて見せる。焼くのは [capture])。 */
@Composable
private fun SheetPreview(layout: ProfileSheetLayout, materials: ProfileSheetMaterials, capture: ShareCardCapture) {
    ProfileSheetPreview(
        layout, materials, capture,
        Modifier.clearAndSetSemantics { contentDescription = L10n.ProducerCard.imagePreviewA11y(title = layout.title).text() }
    )
}

/** 行の副題: 中身の出どころ (P名刺・設定) と今の値。 */
private fun subtitle(row: ProfileAutoFieldRow): String? {
    val from = when (row.field) {
        ProfileAutoField.BRANDS -> L10n.ProducerCard.imageFromSettings.text()
        else -> if (row.fromCard) L10n.ProducerCard.imageFromCard.text() else null
    }
    return listOfNotNull(from, row.value.ifEmpty { null }).joinToString(" · ").ifEmpty { null }
}
