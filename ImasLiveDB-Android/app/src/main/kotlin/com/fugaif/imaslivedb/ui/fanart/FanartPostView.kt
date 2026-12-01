package com.fugaif.imaslivedb.ui.fanart

import android.graphics.BitmapFactory
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.background
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Description
import androidx.compose.material.icons.filled.Image
import androidx.compose.material.icons.filled.Link
import androidx.compose.material.icons.filled.MusicNote
import androidx.compose.material.icons.filled.Palette
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.Draw
import androidx.compose.material.icons.filled.ConfirmationNumber
import androidx.compose.material.icons.filled.WifiOff
import androidx.compose.runtime.Composable
import androidx.compose.material3.Text
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.setValue
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.runtime.collectAsState
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.input.KeyboardType
import com.fugaif.imaslivedb.data.fanart.FanartDebug
import com.fugaif.imaslivedb.data.fanart.FanartImagePrep
import com.fugaif.imaslivedb.data.fanart.FanartMyArtist
import com.fugaif.imaslivedb.data.fanart.FanartUnavailable
import com.fugaif.imaslivedb.data.fanart.FanartUpload
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.ui.components.signInWithFeedback
import com.fugaif.imaslivedb.ui.designsystem.ImasButton
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonRole
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonSize
import com.fugaif.imaslivedb.ui.designsystem.ImasChip
import com.fugaif.imaslivedb.ui.designsystem.ImasChipFlow
import com.fugaif.imaslivedb.ui.designsystem.ImasChipStyle
import com.fugaif.imaslivedb.ui.designsystem.ImasCompletionAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasDiscardConfirmation
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyState
import com.fugaif.imaslivedb.ui.designsystem.ImasErrorAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasFanartThumb
import com.fugaif.imaslivedb.ui.designsystem.ImasFormCard
import com.fugaif.imaslivedb.ui.designsystem.ImasFormField
import com.fugaif.imaslivedb.ui.designsystem.ImasFormLink
import com.fugaif.imaslivedb.ui.designsystem.ImasFormPage
import com.fugaif.imaslivedb.ui.designsystem.ImasFormTextArea
import com.fugaif.imaslivedb.ui.designsystem.ImasFormTextField
import com.fugaif.imaslivedb.ui.designsystem.ImasFormToggle
import com.fugaif.imaslivedb.ui.designsystem.ImasFullScreenDialog
import com.fugaif.imaslivedb.ui.designsystem.ImasLoadingState
import com.fugaif.imaslivedb.ui.designsystem.ImasNote
import com.fugaif.imaslivedb.ui.designsystem.ImasNotice
import com.fugaif.imaslivedb.ui.designsystem.ImasNoticeKind
import com.fugaif.imaslivedb.ui.designsystem.ImasSavingOverlay
import com.fugaif.imaslivedb.ui.designsystem.ImasSetupHeader
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbar
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbarKind
import com.fugaif.imaslivedb.ui.designsystem.ImasStepIndicator
import com.fugaif.imaslivedb.ui.edit.IdolMultiSelectSheet
import com.fugaif.imaslivedb.ui.edit.SongPickerSheet
import com.fugaif.imaslivedb.ui.settings.TermsOfServiceScreen
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import com.fugaif.imaslivedb.ui.theme.imasPress
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import uniffi.imas_core.FanartArtistInput
import uniffi.imas_core.FanartArtistIssue
import uniffi.imas_core.FanartDraftInput
import uniffi.imas_core.FanartDraftIssue
import uniffi.imas_core.fanartArtistIssueMessage
import uniffi.imas_core.fanartCheckArtist
import uniffi.imas_core.fanartCheckDraft
import uniffi.imas_core.fanartDraftIssueMessage
import uniffi.imas_core.fanartPostedMessage
import uniffi.imas_core.fanartUploadLimits

private enum class Gate { CHECKING, SIGN_IN, REGISTER, READY, UNAVAILABLE, FAILED }

/**
 * ファンアートの投稿 (3 段: ① 絵を選ぶ ② タグ・題・ひとこと・元の投稿 ③ 確認)。
 *
 * 開いていたアイドル・曲・公演が最初から入る。ログインしていなければログインへ、
 * 作者登録が無ければ先に作者登録 (名前・pixiv・X・ルールへの同意)。
 * 入力の規則 (上限・URL・同意) と絵の大きさはコア (`fanartCheckDraft` / `fanartImagePlan`)。
 *
 * @param previewStep DEBUG の見た目確認が渡す段。
 * @param previewImage DEBUG の見た目確認が渡す見本の絵。
 */
@Composable
fun FanartPostView(
    prefill: FanartPrefill,
    onClose: () -> Unit,
    onPosted: () -> Unit,
    previewStep: Int = 0,
    previewImage: ByteArray? = null
) {
    val context = LocalContext.current
    val module = remember(context) { AppModule.from(context) }
    val session = module.fanartSession
    val scope = rememberCoroutineScope()
    val signedIn = rememberFanartSignedIn()
    val myArtist by session.myArtist.collectAsState()

    var gate by remember { mutableStateOf(Gate.CHECKING) }
    var step by remember { mutableIntStateOf(0) }

    var prepared by remember { mutableStateOf<FanartImagePrep.Prepared?>(null) }
    var preview by remember { mutableStateOf<ImageBitmap?>(null) }
    var isPreparing by remember { mutableStateOf(false) }
    var imageError by remember { mutableStateOf<String?>(null) }
    var prepareJob by remember { mutableStateOf<Job?>(null) }

    var idolIds by remember { mutableStateOf(prefill.idolIds) }
    var songIds by remember { mutableStateOf(prefill.songIds) }
    var showIds by remember { mutableStateOf(prefill.showIds) }
    var tags by remember { mutableStateOf(FanartTags()) }
    var title by remember { mutableStateOf("") }
    var caption by remember { mutableStateOf("") }
    var sourceUrl by remember { mutableStateOf("") }
    var agreedOwnWork by remember { mutableStateOf(false) }
    var agreedContent by remember { mutableStateOf(false) }

    var showIdolPicker by remember { mutableStateOf(false) }
    var showSongPicker by remember { mutableStateOf(false) }
    var showTerms by remember { mutableStateOf(false) }
    var isPosting by remember { mutableStateOf(false) }
    var errorMessage by remember { mutableStateOf<String?>(null) }
    var postedMessage by remember { mutableStateOf<String?>(null) }
    var confirmDiscard by remember { mutableStateOf(false) }

    val check = fanartCheckDraft(
        FanartDraftInput(
            idolIds.size.toUInt(), songIds.size.toUInt(), showIds.size.toUInt(),
            title, caption, sourceUrl, agreedOwnWork, agreedContent
        )
    )
    /** ② の欄で直せる注意 (同意は ③ で付ける)。 */
    val tagIssues = check.issues.filter { it != FanartDraftIssue.NotAgreed }
    val isDirty = prepared != null || title.isNotEmpty() || caption.isNotEmpty() || sourceUrl.isNotEmpty()

    suspend fun resolveTags() {
        tags = FanartTags.resolve(module, idolIds, songIds, showIds)
    }

    suspend fun checkGate() {
        if (!session.isSignedIn) { gate = Gate.SIGN_IN; return }
        if (gate != Gate.READY) gate = Gate.CHECKING
        gate = try {
            if (session.reloadArtist() == null) Gate.REGISTER else Gate.READY
        } catch (e: Exception) {
            if (FanartUnavailable.matches(e)) Gate.UNAVAILABLE else Gate.FAILED
        }
    }

    fun prepare(uri: android.net.Uri) {
        // 続けて選んだら前の読み込みは止め、最後に選んだものだけを使う。失敗で前の絵は残さない。
        prepareJob?.cancel()
        isPreparing = true
        imageError = null
        prepared = null
        preview = null
        prepareJob = scope.launch {
            try {
                val result = withContext(Dispatchers.IO) { FanartImagePrep.prepare(context, uri) }
                prepared = result
                preview = BitmapFactory.decodeByteArray(result.thumb, 0, result.thumb.size)?.asImageBitmap()
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                imageError = (e as? FanartImagePrep.Failure)?.message ?: FanartImagePrep.Failure.Unreadable.message
            } finally {
                isPreparing = false
            }
        }
    }

    val photoPicker = rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()) { uri ->
        if (uri != null) prepare(uri)
    }

    suspend fun submit() {
        // 二度押しで 2 枚送らない。
        val image = prepared ?: return
        if (!check.canSubmit || isPosting) return
        isPosting = true
        try {
            val posted = module.fanartGallery.post(
                FanartUpload(
                    image = image.image, thumb = image.thumb, dhash = image.dhash,
                    idolIds = idolIds, songIds = songIds, showIds = showIds,
                    title = check.title, caption = check.caption, sourceUrl = check.sourceUrl
                )
            )
            session.didPost(posted)
            postedMessage = fanartPostedMessage(posted.status ?: "pending")
        } catch (e: Exception) {
            // 画像の置き場がまだ無い (503) ときは、汎用の失敗ではなく準備中として出す。
            if (FanartUnavailable.matches(e)) gate = Gate.UNAVAILABLE else errorMessage = e.message
        } finally {
            isPosting = false
        }
    }

    LaunchedEffect(Unit) {
        resolveTags()
        checkGate()
        if (previewImage != null) {
            runCatching {
                val tmp = java.io.File(context.cacheDir, "fanart_preview.jpg").also { it.writeBytes(previewImage) }
                val result = withContext(Dispatchers.IO) { FanartImagePrep.prepare(context, android.net.Uri.fromFile(tmp)) }
                prepared = result
                preview = BitmapFactory.decodeByteArray(result.thumb, 0, result.thumb.size)?.asImageBitmap()
                title = "春の帰り道"
                sourceUrl = "https://www.pixiv.net/artworks/123456"
                agreedOwnWork = true
            }.onFailure { android.util.Log.w("FanartPost", "preview prepare failed", it) }
        }
        step = previewStep
    }
    LaunchedEffect(signedIn) { if (gate != Gate.CHECKING) checkGate() }

    Box(Modifier.fillMaxSize().background(DS.bg)) {
        Column(Modifier.fillMaxSize()) {
            ImasSheetToolbar(
                kind = ImasSheetToolbarKind.Submit(
                    canSubmit = gate == Gate.READY && step == 2 && check.canSubmit && prepared != null && !isPosting,
                    isSubmitting = isPosting,
                    onCancel = { if (isDirty) confirmDiscard = true else onClose() },
                    onSubmit = { scope.launch { submit() } }
                ),
                title = if (gate == Gate.REGISTER) "作者登録" else "ファンアートを投稿"
            )
            Box(Modifier.weight(1f)) {
                when (gate) {
                    Gate.CHECKING -> ImasLoadingState()
                    Gate.SIGN_IN -> ImasFormPage {
                        ImasSetupHeader(
                            icon = Icons.Filled.Palette, title = "ログインして投稿",
                            message = "ファンアートは、描いた本人がログインして投稿します。見るだけならログインは要りません。"
                        )
                        SignInButton()
                    }
                    Gate.REGISTER -> FanartArtistRegistration(onShowTerms = { showTerms = true }, onSaved = { gate = Gate.READY })
                    Gate.READY -> ImasFormPage {
                        ImasStepIndicator(
                            labels = listOf("絵", "タグ", "確認"), current = step,
                            modifier = Modifier.padding(vertical = DS.Space.gap), onSelect = { step = it }
                        )
                        when (step) {
                            0 -> {
                                ImageStep(
                                    preview = preview, prepared = prepared, isPreparing = isPreparing, imageError = imageError,
                                    onPick = { photoPicker.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)) }
                                )
                            }
                            1 -> TagStep(
                                tags = tags, title = title, onTitle = { title = it }, caption = caption, onCaption = { caption = it },
                                sourceUrl = sourceUrl, onSourceUrl = { sourceUrl = it },
                                issues = check.issues, tagIssues = tagIssues,
                                onAddIdol = { showIdolPicker = true }, onAddSong = { showSongPicker = true },
                                onRemoveIdol = { id -> idolIds = idolIds - id; scope.launch { resolveTags() } },
                                onRemoveSong = { id -> songIds = songIds - id; scope.launch { resolveTags() } },
                                onRemoveShow = { id -> showIds = showIds - id; scope.launch { resolveTags() } }
                            )
                            else -> ConfirmStep(
                                preview = preview, prepared = prepared, tags = tags, titleText = check.title,
                                agreedOwnWork = agreedOwnWork, onAgreedOwnWork = { agreedOwnWork = it },
                                agreedContent = agreedContent, onAgreedContent = { agreedContent = it },
                                trusted = myArtist?.trusted == true, onShowTerms = { showTerms = true }
                            )
                        }
                        if (step < 2) {
                            ImasButton(
                                title = "次へ", role = ImasButtonRole.PRIMARY, size = ImasButtonSize.LARGE, fillsWidth = true,
                                enabled = if (step == 0) prepared != null else tagIssues.isEmpty(),
                                onClick = { step += 1 }
                            )
                        }
                    }
                    Gate.UNAVAILABLE -> ImasEmptyState(
                        icon = Icons.Filled.Palette, title = "ファンアートの投稿は準備中です", message = "もうしばらくお待ちください。"
                    )
                    Gate.FAILED -> ImasEmptyState(
                        icon = Icons.Filled.WifiOff, title = "読み込めませんでした", actionTitle = "もう一度",
                        onAction = { scope.launch { checkGate() } }
                    )
                }
            }
        }
        ImasSavingOverlay(isPosting, label = "送信中")
    }

    if (showIdolPicker) {
        IdolMultiSelectSheet(
            selected = idolIds.toSet(),
            title = "アイドル",
            onDismiss = { showIdolPicker = false },
            onConfirm = { picked ->
                showIdolPicker = false
                // 前から付いていた順を保ち、増えた分を後ろに足す。
                idolIds = idolIds.filter { it in picked } + (picked - idolIds.toSet()).sorted()
                scope.launch { resolveTags() }
            }
        )
    }
    if (showSongPicker) {
        SongPickerSheet(
            onDismiss = { showSongPicker = false },
            onSelect = { song ->
                showSongPicker = false
                if (song.id !in songIds) songIds = songIds + song.id
                scope.launch { resolveTags() }
            }
        )
    }
    if (showTerms) {
        ImasFullScreenDialog(onDismissRequest = { showTerms = false }) { TermsOfServiceScreen(onBack = { showTerms = false }) }
    }
    ImasErrorAlert(errorMessage, onDismiss = { errorMessage = null }, title = "送信できませんでした")
    ImasCompletionAlert(
        title = "投稿しました", message = postedMessage,
        onDismiss = { postedMessage = null; onPosted(); onClose() }
    )
    ImasDiscardConfirmation(isPresented = confirmDiscard, onDismiss = { confirmDiscard = false }, onDiscard = onClose)
}

@Composable
private fun SignInButton() {
    val context = LocalContext.current
    val auth = remember(context) { AppModule.from(context).authService }
    val scope = rememberCoroutineScope()
    ImasButton(
        title = "ログイン", role = ImasButtonRole.PRIMARY, size = ImasButtonSize.LARGE, fillsWidth = true,
        onClick = { scope.launch { auth.signInWithFeedback(context) } }
    )
}

@Composable
private fun ImageStep(
    preview: ImageBitmap?,
    prepared: FanartImagePrep.Prepared?,
    isPreparing: Boolean,
    imageError: String?,
    onPick: () -> Unit
) {
    if (preview != null && prepared != null) {
        ImasFanartThumb(
            url = null, localImage = preview, aspect = prepared.thumbHeight.toFloat() / maxOf(1, prepared.thumbWidth),
            contentDescription = "選んだ絵。押すと選び直せます",
            modifier = Modifier.imasPress(onClickLabel = "絵を選び直す", onClick = onPick)
        )
    } else {
        ImasFormCard {
            ImasFormLink(
                label = "絵", imprint = "IMAGE", icon = Icons.Filled.Image,
                value = if (isPreparing) "読み込み中…" else null, placeholder = "写真から絵を選ぶ",
                onClick = { if (!isPreparing) onPick() }
            )
        }
    }
    if (imageError != null) ImasNotice(kind = ImasNoticeKind.WARNING, message = imageError)
    ImasNote(
        if (prepared == null) "自分で描いた絵だけを投稿できます。送る前にアプリで描き直し、撮影した場所などの情報は消します。"
        else "押すと選び直せます。送る前にアプリで描き直し、撮影した場所などの情報は消します。"
    )
}

@Composable
private fun TagStep(
    tags: FanartTags,
    title: String, onTitle: (String) -> Unit,
    caption: String, onCaption: (String) -> Unit,
    sourceUrl: String, onSourceUrl: (String) -> Unit,
    issues: List<FanartDraftIssue>,
    tagIssues: List<FanartDraftIssue>,
    onAddIdol: () -> Unit, onAddSong: () -> Unit,
    onRemoveIdol: (String) -> Unit, onRemoveSong: (String) -> Unit, onRemoveShow: (String) -> Unit
) {
    ImasFormCard {
        ImasFormField(label = "描いたアイドル", imprint = "IDOL", icon = Icons.Filled.Person) {
            ImasChipFlow {
                FanartTagRows(FanartTags(idols = tags.idols), onRemoveIdol = onRemoveIdol)
                AddChip("アイドル", onAddIdol)
            }
        }
        ImasFormField(label = "曲 (なくてもよい)", imprint = "SONG", icon = Icons.Filled.MusicNote) {
            ImasChipFlow {
                FanartTagRows(FanartTags(songs = tags.songs), onRemoveSong = onRemoveSong)
                AddChip("曲", onAddSong)
            }
        }
        if (tags.shows.isNotEmpty()) {
            ImasFormField(label = "公演", imprint = "SHOW", icon = Icons.Filled.ConfirmationNumber) {
                ImasChipFlow { FanartTagRows(FanartTags(shows = tags.shows), onRemoveShow = onRemoveShow) }
            }
        }
    }
    ImasFormCard {
        ImasFormTextField(
            label = "題 (なくてもよい)", imprint = "TITLE", text = title, onTextChange = onTitle, prompt = "題",
            error = issues.firstOrNull { it is FanartDraftIssue.TitleTooLong }?.let { fanartDraftIssueMessage(it) }
        )
        ImasFormTextArea(
            label = "ひとこと (なくてもよい)", imprint = "NOTE", text = caption, onTextChange = onCaption,
            prompt = "描いたときのことなど", limit = fanartUploadLimits().captionMax.toInt()
        )
        ImasFormTextField(
            label = "元の投稿の URL (なくてもよい)", imprint = "SOURCE", icon = Icons.Filled.Link, text = sourceUrl, onTextChange = onSourceUrl,
            prompt = "pixiv・X・Bluesky の投稿の URL", keyboardType = KeyboardType.Uri,
            error = issues.firstOrNull { it == FanartDraftIssue.SourceUrlInvalid }?.let { fanartDraftIssueMessage(it) }
        )
    }
    tagIssues.filter { it !is FanartDraftIssue.TitleTooLong && it != FanartDraftIssue.SourceUrlInvalid }.forEach { issue ->
        ImasNotice(kind = ImasNoticeKind.WARNING, message = fanartDraftIssueMessage(issue))
    }
    ImasNote("元の投稿を入れておくと、作品のページから pixiv や X の投稿へ飛べます。")
}

@Composable
private fun AddChip(label: String, onClick: () -> Unit) {
    ImasChip(text = label, icon = Icons.Filled.Add, style = ImasChipStyle.OUTLINED, onClick = onClick)
}

@Composable
private fun ConfirmStep(
    preview: ImageBitmap?,
    prepared: FanartImagePrep.Prepared?,
    tags: FanartTags,
    titleText: String?,
    agreedOwnWork: Boolean, onAgreedOwnWork: (Boolean) -> Unit,
    agreedContent: Boolean, onAgreedContent: (Boolean) -> Unit,
    trusted: Boolean,
    onShowTerms: () -> Unit
) {
    if (preview != null && prepared != null) {
        ImasFanartThumb(url = null, localImage = preview, aspect = prepared.thumbHeight.toFloat() / maxOf(1, prepared.thumbWidth))
    }
    if (!tags.isEmpty) ImasChipFlow { FanartTagRows(tags) }
    if (titleText != null) Text(titleText, style = ImasTextRole.CARD_TITLE.style, color = ImasTextRole.CARD_TITLE.color)
    ImasFormCard {
        ImasFormToggle(
            label = "確認", imprint = "CHECK",
            title = "自分で描いた絵です。公式の画像・ゲーム画面のトレースや加工、AI 生成ではありません",
            isOn = agreedOwnWork, onCheckedChange = onAgreedOwnWork
        )
        ImasFormToggle(
            label = "確認", imprint = "CHECK",
            title = "成人向け・実在の演者を描いたものではありません",
            isOn = agreedContent, onCheckedChange = onAgreedContent
        )
    }
    ImasFormCard {
        ImasFormLink(label = "利用規約", imprint = "TERMS", icon = Icons.Filled.Description, value = "ファンアートの投稿のきまり", onClick = onShowTerms)
    }
    if (!trusted) ImasNote("はじめの 2 枚は、運営が確認してから公開します。投稿した絵はマイページの「自分のファンアート」でいつでも削除できます。")
}

// MARK: - 作者登録

/** 作者登録の入力。 */
class FanartArtistFormState(existing: FanartMyArtist? = null) {
    var name by mutableStateOf(existing?.name ?: "")
    var pixiv by mutableStateOf(existing?.pixivUrl ?: "")
    var x by mutableStateOf(existing?.xUrl ?: "")
    var agreed by mutableStateOf(existing != null)

    val check get() = fanartCheckArtist(FanartArtistInput(name, pixiv, x, agreed))

    suspend fun save(module: AppModule): FanartMyArtist {
        val c = check
        return module.fanartGallery.saveArtist(c.name, c.pixivUrl, c.xUrl)
    }
}

/** 投稿の前の作者登録 (投稿の画面の中で 1 回だけ)。 */
@Composable
private fun FanartArtistRegistration(onShowTerms: () -> Unit, onSaved: () -> Unit) {
    val context = LocalContext.current
    val module = remember(context) { AppModule.from(context) }
    val scope = rememberCoroutineScope()
    val form = remember { FanartArtistFormState() }
    var isSaving by remember { mutableStateOf(false) }
    var errorMessage by remember { mutableStateOf<String?>(null) }
    ImasFormPage {
        ImasSetupHeader(
            icon = Icons.Filled.Draw, title = "まず作者として登録します",
            message = "作品のページに出る名前と、pixiv・X のプロフィールです。あとからマイページで直せます。"
        )
        FanartArtistFields(form, onShowTerms)
        ImasButton(
            title = "登録して次へ", role = ImasButtonRole.PRIMARY, size = ImasButtonSize.LARGE, fillsWidth = true,
            isLoading = isSaving, enabled = form.check.canSave,
            onClick = {
                scope.launch {
                    isSaving = true
                    try {
                        module.fanartSession.setArtist(form.save(module))
                        onSaved()
                    } catch (e: Exception) {
                        errorMessage = e.message
                    } finally {
                        isSaving = false
                    }
                }
            }
        )
    }
    ImasErrorAlert(errorMessage, onDismiss = { errorMessage = null }, title = "登録できませんでした")
}

/** 作者登録の欄 (名前・pixiv・X・ルールへの同意)。 */
@Composable
fun FanartArtistFields(form: FanartArtistFormState, onShowTerms: () -> Unit) {
    // 空の名前は打つ前から赤くしない。
    fun error(match: (FanartArtistIssue) -> Boolean): String? =
        form.check.issues.firstOrNull { match(it) && it != FanartArtistIssue.NameEmpty }?.let { fanartArtistIssueMessage(it) }
    ImasFormCard {
        ImasFormTextField(
            label = "作者名", imprint = "NAME", text = form.name, onTextChange = { form.name = it }, prompt = "作品に出る名前",
            error = error { it is FanartArtistIssue.NameTooLong }
        )
        ImasFormTextField(
            label = "pixiv (なくてもよい)", imprint = "PIXIV", icon = Icons.Filled.Link, text = form.pixiv, onTextChange = { form.pixiv = it },
            prompt = "https://www.pixiv.net/users/…", keyboardType = KeyboardType.Uri, error = error { it == FanartArtistIssue.PixivInvalid }
        )
        ImasFormTextField(
            label = "X (なくてもよい)", imprint = "X", icon = Icons.Filled.Link, text = form.x, onTextChange = { form.x = it },
            prompt = "ID かプロフィールの URL", keyboardType = KeyboardType.Uri, error = error { it == FanartArtistIssue.XInvalid }
        )
    }
    ImasNote("X の投稿を元の投稿に入れるときは、ここの X と同じアカウントの投稿にしてください (違うと運営の確認に回ります)。")
    ImasFormCard {
        ImasFormToggle(
            label = "ルール", imprint = "RULES",
            title = "自分で描いた絵だけを投稿します。AI 生成・成人向け・実在の人物・公式の画像のトレースや加工は投稿しません",
            isOn = form.agreed, onCheckedChange = { form.agreed = it }
        )
    }
    ImasFormCard {
        ImasFormLink(label = "利用規約", imprint = "TERMS", icon = Icons.Filled.Description, value = "ファンアートの投稿のきまり", onClick = onShowTerms)
    }
}

/** 作者登録を直すシート (マイページから)。 */
@Composable
fun FanartArtistEditSheet(existing: FanartMyArtist?, onClose: () -> Unit) {
    val context = LocalContext.current
    val module = remember(context) { AppModule.from(context) }
    val scope = rememberCoroutineScope()
    val form = remember { FanartArtistFormState(existing) }
    var isSaving by remember { mutableStateOf(false) }
    var errorMessage by remember { mutableStateOf<String?>(null) }
    var showTerms by remember { mutableStateOf(false) }
    Box(Modifier.fillMaxSize().background(DS.bg)) {
        Column(Modifier.fillMaxSize()) {
            ImasSheetToolbar(
                kind = ImasSheetToolbarKind.Edit(
                    canSave = form.check.canSave && !isSaving, isSaving = isSaving, onCancel = onClose,
                    onSave = {
                        scope.launch {
                            isSaving = true
                            try {
                                module.fanartSession.setArtist(form.save(module))
                                onClose()
                            } catch (e: Exception) {
                                errorMessage = e.message
                            } finally {
                                isSaving = false
                            }
                        }
                    }
                ),
                title = if (existing == null) "作者登録" else "作者登録を編集"
            )
            Box(Modifier.weight(1f)) { ImasFormPage { FanartArtistFields(form, onShowTerms = { showTerms = true }) } }
        }
        ImasSavingOverlay(isSaving)
    }
    if (showTerms) {
        ImasFullScreenDialog(onDismissRequest = { showTerms = false }) { TermsOfServiceScreen(onBack = { showTerms = false }) }
    }
    ImasErrorAlert(errorMessage, onDismiss = { errorMessage = null })
}

// MARK: - ログイン

/** ♡・通報・見ない作者を押したときのログインの誘い。ログインできたら閉じる。 */
@Composable
fun FanartSignInSheet(onDismiss: () -> Unit) {
    val signedIn = rememberFanartSignedIn()
    LaunchedEffect(signedIn) { if (signedIn) onDismiss() }
    ImasFullScreenDialog(onDismissRequest = onDismiss) {
        Column(Modifier.fillMaxSize().background(DS.bg)) {
            ImasSheetToolbar(kind = ImasSheetToolbarKind.Read(onClose = onDismiss))
            Box(Modifier.weight(1f)) {
                ImasFormPage {
                    ImasSetupHeader(
                        icon = Icons.Filled.Palette, title = "ログインして使う",
                        message = "♡・通報・作者を見ないようにするにはログインが要ります。見るだけならログインは要りません。"
                    )
                    SignInButton()
                }
            }
        }
    }
}
