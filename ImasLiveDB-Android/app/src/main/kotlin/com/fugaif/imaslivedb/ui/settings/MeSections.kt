package com.fugaif.imaslivedb.ui.settings

import android.graphics.Bitmap
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import com.fugaif.imaslivedb.ui.designsystem.ImasButton
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonRole
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonSize
import com.fugaif.imaslivedb.ui.designsystem.ImasFormBackdrop
import com.fugaif.imaslivedb.ui.designsystem.ImasTextFieldRow
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import uniffi.imas_core.InputField
import uniffi.imas_core.inputIsAcceptable
import uniffi.imas_core.inputLimitMax
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.AccountBox
import androidx.compose.material.icons.filled.Badge
import androidx.compose.material.icons.filled.CameraAlt
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material.icons.filled.Image
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import com.fugaif.imaslivedb.data.model.Idol
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.ui.designsystem.ImasAvatar
import com.fugaif.imaslivedb.ui.designsystem.ImasAvatarCropState
import com.fugaif.imaslivedb.ui.designsystem.ImasAvatarCropper
import com.fugaif.imaslivedb.ui.designsystem.ImasCard
import com.fugaif.imaslivedb.ui.designsystem.ImasCarousel
import com.fugaif.imaslivedb.ui.designsystem.ImasConfirmDestructive
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyState
import com.fugaif.imaslivedb.ui.designsystem.ImasErrorAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasFullScreenDialog
import com.fugaif.imaslivedb.ui.designsystem.ImasIconBadge
import com.fugaif.imaslivedb.ui.designsystem.ImasInlineSpinner
import com.fugaif.imaslivedb.ui.designsystem.ImasListSection
import com.fugaif.imaslivedb.ui.designsystem.ImasMeAvatar
import com.fugaif.imaslivedb.ui.designsystem.ImasNavRow
import com.fugaif.imaslivedb.ui.designsystem.ImasPass
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeader
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeaderStyle
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbar
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbarKind
import com.fugaif.imaslivedb.ui.designsystem.ImasTicketRow
import com.fugaif.imaslivedb.ui.theme.imasPress
import com.fugaif.imaslivedb.ui.designsystem.squareAvatarJpeg
import com.fugaif.imaslivedb.ui.producercard.PaperCardCodeReader
import com.fugaif.imaslivedb.ui.theme.DS
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import uniffi.imas_core.userAvatarRejectionMessage
import uniffi.imas_core.userAvatarTexts
import uniffi.imas_core.writerHandlePageUrl

// =============================================================================
// 「自分」の画面の頭 (iOS MyPageView.profileSection / oshiSection と対)。
// プロフィール画像・表示名・@ID・書き手のページ → 担当アイドルと P名刺。
// (iOS の「自分のブログ」は Android にブログが無いので出さない)
// =============================================================================

/**
 * 「自分」の頭 (iOS `MyPageView.accountSection` の頭)。大きいプロフィール画像 (押すと選ぶ/外す)・表示名・@ID と、
 * 「プロフィールを編集」1 つ (画像・表示名・@ID を 1 つの画面で)。サインインしているときだけ呼ぶ。
 */
@Composable
internal fun ProfileSection(accountViewModel: AccountViewModel) {
    val context = LocalContext.current
    val authState by AppModule.from(context).authService.state.collectAsState()
    var editing by remember { mutableStateOf(false) }
    Column(
        Modifier.fillMaxWidth().padding(horizontal = DS.Space.screen, vertical = DS.Space.gapLoose),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(DS.Space.gapLoose)
    ) {
        ProfileAvatarButton(size = 88.dp)
        Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight)) {
            Text(
                authState.displayName?.takeIf { it.isNotBlank() } ?: "ユーザー",
                style = ImasTextRole.CARD_TITLE.style, color = ImasTextRole.CARD_TITLE.color, maxLines = 2
            )
            authState.writerHandle?.let {
                Text("@$it", style = ImasTextRole.ROW_SUBTITLE.style, color = ImasTextRole.ROW_SUBTITLE.color)
            }
        }
        ImasButton(
            title = "プロフィールを編集",
            icon = Icons.Filled.Edit,
            role = ImasButtonRole.SECONDARY,
            size = ImasButtonSize.SMALL,
            onClick = {
                accountViewModel.startEditingName()
                editing = true
            }
        )
    }
    if (editing) ProfileEditDialog(accountViewModel) { editing = false }
}

/** 「プロフィールを編集」(iOS `ProfileEditSheet`)。画像・表示名・書き手の ID を 1 つの画面で変える。 */
@Composable
internal fun ProfileEditDialog(viewModel: AccountViewModel, onClose: () -> Unit) {
    val state by viewModel.uiState.collectAsState()
    val authState by viewModel.authState.collectAsState()
    val name = state.editingName ?: ""
    // メールの形の表示名 (古いログインで入ったもの) は空にして、名前を決めてもらう。
    androidx.compose.runtime.LaunchedEffect(Unit) {
        if (uniffi.imas_core.userDisplayNameIsEmail(name)) viewModel.setEditingName("")
    }
    var saving by remember { mutableStateOf(false) }
    // 保存が通ると editingName が null に戻る → 閉じる。
    androidx.compose.runtime.LaunchedEffect(state.editingName, state.isSavingName) {
        if (saving && !state.isSavingName && state.editingName == null) onClose()
    }
    ImasFullScreenDialog(onDismissRequest = { viewModel.cancelEditingName(); onClose() }) {
        Column(Modifier.fillMaxSize().background(DS.bg)) {
            ImasSheetToolbar(
                ImasSheetToolbarKind.Edit(
                    canSave = inputIsAcceptable(InputField.DISPLAY_NAME, name) && name.trim().isNotEmpty() &&
                        name.trim() != authState.displayName,
                    isSaving = state.isSavingName,
                    onCancel = { viewModel.cancelEditingName(); onClose() },
                    onSave = { saving = true; viewModel.saveName() }
                ),
                title = "プロフィールを編集"
            )
            ImasFormBackdrop(Modifier.fillMaxSize()) {
                Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) {
                    Box(Modifier.fillMaxWidth().padding(vertical = DS.Space.gapLoose), contentAlignment = Alignment.Center) {
                        ProfileAvatarButton(size = 96.dp)
                    }
                    ImasListSection(
                        "表示名",
                        footer = "ブログ・お題・公演ページのクレジットに出る名前です (${inputLimitMax(InputField.DISPLAY_NAME)} 文字まで)"
                    ) {
                        ImasTextFieldRow(title = "表示名", text = name, onTextChange = viewModel::setEditingName)
                    }
                    ImasListSection("書き手の ID") {
                        WriterHandleRow(handle = authState.writerHandle)
                    }
                }
            }
        }
    }
    state.nameError?.let { message ->
        ImasErrorAlert(message, onDismiss = viewModel::dismissNameError, title = "表示名の保存に失敗")
    }
}

/** 自分のプロフィール画像。押すと「画像を選ぶ」「画像を外す」(iOS `ProfileAvatarButton`)。頭と編集で同じもの。 */
@Composable
internal fun ProfileAvatarButton(size: androidx.compose.ui.unit.Dp) {
    val context = LocalContext.current
    val auth = remember { AppModule.from(context).authService }
    val authState by auth.state.collectAsState()
    val texts = remember { userAvatarTexts() }
    val scope = rememberCoroutineScope()

    var menuOpen by remember { mutableStateOf(false) }
    var cropping by remember { mutableStateOf<Bitmap?>(null) }
    var isSaving by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    var confirmRemove by remember { mutableStateOf(false) }

    val pick = rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()) { uri ->
        if (uri == null) return@rememberLauncherForActivityResult
        scope.launch {
            val bitmap = PaperCardCodeReader.loadBitmap(context, uri)
            if (bitmap == null) error = userAvatarRejectionMessage(400u, "") else cropping = bitmap
        }
    }

    Box {
        Box(
            Modifier
                .imasPress(onClick = { if (!isSaving) menuOpen = true })
                .semantics { contentDescription = "プロフィール画像を変える" }
        ) {
            ImasMeAvatar(monogram = authState.avatarMonogram, imageUrl = authState.avatarUrl, size = size)
            ImasIconBadge(Icons.Filled.CameraAlt, modifier = Modifier.align(Alignment.BottomEnd).offset(x = 2.dp, y = 2.dp))
            if (isSaving) ImasInlineSpinner(Modifier.align(Alignment.Center))
        }
        DropdownMenu(expanded = menuOpen, onDismissRequest = { menuOpen = false }) {
            DropdownMenuItem(
                text = { Text(texts.choose) },
                leadingIcon = { Icon(Icons.Filled.Image, null) },
                onClick = {
                    menuOpen = false
                    pick.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly))
                }
            )
            if (authState.avatarUrl != null) {
                DropdownMenuItem(
                    text = { Text(texts.remove, color = DS.danger) },
                    leadingIcon = { Icon(Icons.Filled.Delete, null, tint = DS.danger) },
                    onClick = {
                        menuOpen = false
                        confirmRemove = true
                    }
                )
            }
        }
    }

    cropping?.let { bitmap ->
        val cropState = remember(bitmap) { ImasAvatarCropState() }
        ImasFullScreenDialog(onDismissRequest = { if (!isSaving) cropping = null }) {
            Column {
                ImasSheetToolbar(
                    ImasSheetToolbarKind.Submit(
                        isSubmitting = isSaving,
                        onCancel = { cropping = null },
                        onSubmit = {
                            if (isSaving) return@Submit
                            isSaving = true
                            scope.launch {
                                val rect = cropState.cropRect(bitmap)
                                val jpeg = withContext(Dispatchers.Default) { squareAvatarJpeg(bitmap, rect) }
                                val result = if (jpeg == null) {
                                    Result.failure(IllegalStateException(userAvatarRejectionMessage(400u, "")))
                                } else {
                                    auth.uploadAvatar(jpeg)
                                }
                                isSaving = false
                                result.onSuccess { cropping = null }.onFailure { error = it.message }
                            }
                        }
                    ),
                    title = texts.cropTitle
                )
                ImasAvatarCropper(bitmap = bitmap, state = cropState, hint = texts.cropHint, guideline = texts.guideline)
            }
        }
    }

    ImasConfirmDestructive(
        title = uniffi.imas_core.userAvatarRemoveConfirm(authState.avatarUrl ?: ""),
        isPresented = confirmRemove,
        onDismiss = { confirmRemove = false },
        actionTitle = texts.remove,
        onConfirm = {
            isSaving = true
            scope.launch {
                auth.removeAvatar().onFailure { error = it.message }
                isSaving = false
            }
        }
    )
    ImasErrorAlert(error, onDismiss = { error = null }, title = texts.failedTitle)
}

/** 担当アイドルと P名刺 (プロデュースタブから移した)。 */
@Composable
internal fun OshiSection(idols: List<Idol>, onOpenIdol: ((String) -> Unit)?, onOpenProducerCard: (() -> Unit)?) {
    Column(
        Modifier.fillMaxWidth().padding(horizontal = DS.Space.screen, vertical = DS.Space.gap),
        verticalArrangement = Arrangement.spacedBy(DS.Space.gapLoose)
    ) {
        ImasSectionHeader("担当", style = ImasSectionHeaderStyle.SMALL)
        if (idols.isEmpty()) {
            ImasCard {
                ImasEmptyState(
                    icon = Icons.Filled.Favorite,
                    title = "担当アイドルがいません",
                    message = "アイドル詳細の「担当」マークを付けると、ここに並びます"
                )
            }
        } else {
            ImasCarousel(items = idols, key = { it.id }) { idol ->
                ImasPass(
                    leftImprint = "PRODUCER PASS",
                    rightImprint = "担当",
                    title = idol.name,
                    subtitle = idol.currentVoiceActor?.let { "CV $it" },
                    seed = idol.color,
                    brand = idol.brandId,
                    onOpen = onOpenIdol?.let { open -> { open(idol.id) } },
                    media = {
                        // アイコンは写真か判子で必ず出す (担当なので二重の輪)。
                        ImasAvatar(
                            label = idol.shortName,
                            seed = idol.color,
                            brand = idol.brandId,
                            size = 60.dp,
                            isPick = true,
                            entityId = idol.id
                        )
                    }
                )
            }
        }
        if (onOpenProducerCard != null) {
            // 担当の入場証を 1 枚に広げた P名刺へ (会場での名刺交換)。
            ImasTicketRow(
                title = "P名刺",
                icon = Icons.Filled.Badge,
                subtitle = "担当と参加の記録を 1 枚にして、会場で交換する",
                onClick = onOpenProducerCard
            )
        }
    }
}

/** 担当アイドル (横メニューの「担当アイドル」。iOS `MyOshiView`)。 */
@OptIn(androidx.compose.material3.ExperimentalMaterial3Api::class)
@Composable
fun MyOshiScreen(onBack: () -> Unit, onOpenIdol: (String) -> Unit) {
    val context = LocalContext.current
    var idols by remember { mutableStateOf<List<Idol>?>(null) }
    androidx.compose.runtime.LaunchedEffect(Unit) {
        idols = runCatching { AppModule.from(context).userMarkRepository.pickedIdols() }.getOrDefault(emptyList())
    }
    androidx.compose.material3.Scaffold(
        topBar = {
            androidx.compose.material3.TopAppBar(
                title = { Text("担当アイドル") },
                navigationIcon = { BackOrMeButton(onBack) }
            )
        }
    ) { padding ->
        com.fugaif.imaslivedb.ui.designsystem.ImasPage(modifier = Modifier.padding(padding)) {
            val list = idols ?: return@ImasPage
            if (list.isEmpty()) {
                ImasCard {
                    ImasEmptyState(
                        icon = Icons.Filled.Favorite,
                        title = "担当アイドルがいません",
                        message = "アイドル詳細の「担当」マークを付けると、ここに並びます"
                    )
                }
            } else {
                Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
                    list.forEach { idol ->
                        ImasPass(
                            leftImprint = "PRODUCER PASS",
                            rightImprint = "担当",
                            title = idol.name,
                            subtitle = idol.currentVoiceActor?.let { "CV $it" },
                            seed = idol.color,
                            brand = idol.brandId,
                            onOpen = { onOpenIdol(idol.id) },
                            media = {
                                // アイコンは写真か判子で必ず出す (担当なので二重の輪)。
                                ImasAvatar(label = idol.shortName, seed = idol.color, brand = idol.brandId,
                                           size = 60.dp, isPick = true, entityId = idol.id)
                            }
                        )
                    }
                }
            }
        }
    }
}
