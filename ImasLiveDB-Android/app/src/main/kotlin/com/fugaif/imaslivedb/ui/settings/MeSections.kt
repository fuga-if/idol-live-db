package com.fugaif.imaslivedb.ui.settings

import android.graphics.Bitmap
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
// (iOS の「自分のノート」は Android にノートが無いので出さない)
// =============================================================================

/** 自分 (プロフィール画像・表示名・@ID)。サインインしているときだけ呼ぶ。 */
@Composable
internal fun ProfileSection(accountViewModel: AccountViewModel) {
    val context = LocalContext.current
    val auth = remember { AppModule.from(context).authService }
    val authState by auth.state.collectAsState()
    val texts = remember { userAvatarTexts() }
    val scope = rememberCoroutineScope()
    val uriHandler = LocalUriHandler.current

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

    Column(Modifier.padding(horizontal = DS.Space.screen, vertical = DS.Space.gap)) {
        ImasPass(
            leftImprint = "ACCOUNT",
            rightImprint = "ログイン中",
            title = authState.displayName?.takeIf { it.isNotBlank() } ?: "ユーザー",
            subtitle = authState.writerHandle?.let { "@$it" } ?: "コミュニティで表示される名前",
            trailing = {
                Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
                    IconButton(onClick = accountViewModel::startEditingName) {
                        Icon(Icons.Filled.Edit, contentDescription = "表示名を変更", tint = DS.ink2)
                    }
                    Box {
                        Box(
                            Modifier
                                .imasPress(onClick = { if (!isSaving) menuOpen = true })
                                .semantics { contentDescription = "プロフィール画像を変える" }
                        ) {
                            ImasMeAvatar(monogram = authState.avatarMonogram, imageUrl = authState.avatarUrl, size = 60.dp)
                            ImasIconBadge(
                                Icons.Filled.CameraAlt,
                                modifier = Modifier.align(Alignment.BottomEnd).offset(x = 4.dp, y = 4.dp)
                            )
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
                }
            }
        )
    }
    authState.writerHandle?.let { handle ->
        ImasListSection {
            ImasNavRow(
                title = "書き手のページ",
                subtitle = "ほかの人から見えるノートの一覧",
                icon = Icons.Filled.AccountBox,
                value = "@$handle",
                onClick = { runCatching { uriHandler.openUri(writerHandlePageUrl(handle)) } }
            )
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
