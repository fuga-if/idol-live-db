package com.fugaif.imaslivedb.ui.lyrics

import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Book
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.DocumentScanner
import androidx.compose.material.icons.filled.MusicNote
import androidx.compose.material.icons.filled.PhotoLibrary
import androidx.compose.material.icons.filled.TextFields
import androidx.compose.material.icons.filled.Visibility
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.MutableState
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.TextFieldValue
import com.fugaif.imaslivedb.data.lyrics.LyricSubmissionDrafts
import com.fugaif.imaslivedb.data.lyrics.LyricsApi
import com.fugaif.imaslivedb.data.model.Song
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.chatgpt.CallSheetImportSheet
import com.fugaif.imaslivedb.ui.designsystem.ImasButton
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonRole
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonSize
import com.fugaif.imaslivedb.ui.designsystem.ImasCompletionAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasDiscardConfirmation
import com.fugaif.imaslivedb.ui.designsystem.ImasErrorAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasFormCard
import com.fugaif.imaslivedb.ui.designsystem.ImasFormField
import com.fugaif.imaslivedb.ui.designsystem.ImasFormLink
import com.fugaif.imaslivedb.ui.designsystem.ImasFormPage
import com.fugaif.imaslivedb.ui.designsystem.ImasFormSelectableTextArea
import com.fugaif.imaslivedb.ui.designsystem.ImasFormToggle
import com.fugaif.imaslivedb.ui.designsystem.ImasFullScreenDialog
import com.fugaif.imaslivedb.ui.designsystem.ImasIconButton
import com.fugaif.imaslivedb.ui.designsystem.ImasIconButtonSize
import com.fugaif.imaslivedb.ui.designsystem.ImasIconButtonStyle
import com.fugaif.imaslivedb.ui.designsystem.ImasRubyPreview
import com.fugaif.imaslivedb.ui.designsystem.ImasSavingOverlay
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbar
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbarKind
import com.fugaif.imaslivedb.ui.designsystem.ImasStep
import com.fugaif.imaslivedb.ui.designsystem.ImasStepList
import com.fugaif.imaslivedb.ui.designsystem.ImasSuggestionBar
import com.fugaif.imaslivedb.ui.designsystem.ImasSuggestionBarStyle
import com.fugaif.imaslivedb.ui.designsystem.ImasTextSelectionAction
import com.fugaif.imaslivedb.ui.producercard.PaperCardCodeReader
import com.fugaif.imaslivedb.ui.producercard.cardCameraAvailable
import com.fugaif.imaslivedb.ui.producercard.rememberDocumentCamera
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasText
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import kotlinx.coroutines.launch
import uniffi.imas_core.LyricSubmissionIssue
import uniffi.imas_core.RubyMark
import uniffi.imas_core.callSheetLyricText
import uniffi.imas_core.lyricOcrAppend
import uniffi.imas_core.lyricOcrSteps
import uniffi.imas_core.lyricRemoveLines
import uniffi.imas_core.lyricRubyJoin
import uniffi.imas_core.lyricRubyLikeLines
import uniffi.imas_core.lyricRubyMarkAt
import uniffi.imas_core.lyricRubyMarkFound
import uniffi.imas_core.lyricSubmissionCheck
import uniffi.imas_core.lyricSubmissionIssueBlocks
import uniffi.imas_core.lyricSubmissionIssueMessage
import uniffi.imas_core.lyricSubmissionMaxChars

/**
 * 歌詞を投稿する画面 (iOS `LyricSubmissionSheet` の移植)。CD の歌詞カードなどの一次ソースを
 * 見て入力した歌詞を送る。
 *
 * 歌詞の無い曲なら送るとすぐ公開され、運営があとから確認する ([LyricsApi.submitLyricSubmission])。
 * 投稿ガイドラインに同意しないと送れない。入力元は書かせない (どこから写したかは確かめようが
 * なく、規約で縛る)。本文の整え方・上限・注意はコア ([lyricSubmissionCheck]) が決める。
 *
 * 入力は [LyricSubmissionDrafts] に置く (曲ごと・メモリだけ)。画面が作り直されても消えない
 * ようにするため (同期の完了などで再構成されると `remember` は消える)。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun LyricSubmissionScreen(song: Song, onDismiss: () -> Unit) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    val draft = LyricSubmissionDrafts.draft(song.id)
    val text = draft.text
    val agreed = draft.agreed
    val rubies = draft.rubies
    /** 送る形の本文 (読み仮名を記法で入れたもの)。画面には出さない。 */
    val markup = lyricRubyJoin(text, rubies)
    fun setText(new: String) = LyricSubmissionDrafts.setText(song.id, new)
    val rubyEditor = remember { RubyEditorState() }
    fun setAgreed(new: Boolean) = LyricSubmissionDrafts.update(song.id) { it.copy(agreed = new) }

    var isSaving by remember { mutableStateOf(false) }
    var errorMessage by remember { mutableStateOf<String?>(null) }
    var confirmDiscard by remember { mutableStateOf(false) }
    /** 送れたあとの知らせ (公開したか、直しの提案として預かったか)。 */
    var sentMessage by remember { mutableStateOf<String?>(null) }
    var isReading by remember { mutableStateOf(false) }
    var ocrMessage by remember { mutableStateOf<String?>(null) }
    var showGuide by remember { mutableStateOf(false) }
    var showCallSheet by remember { mutableStateOf(false) }
    val chatGpt by AppModule.from(context).chatGptPlanService.state.collectAsState()

    val check = lyricSubmissionCheck(markup, agreed)
    val isDirty = text.trim().isNotEmpty()

    fun requestDismiss() {
        if (isDirty) confirmDiscard = true else onDismiss()
    }

    fun submit() {
        val currentCheck = check
        if (!currentCheck.canSubmit) return
        isSaving = true
        scope.launch {
            try {
                val published = AppModule.from(context).lyricsApi.submitLyricSubmission(
                    songId = song.id,
                    text = currentCheck.normalized
                )
                LyricSubmissionDrafts.clear(song.id)
                isSaving = false
                sentMessage = if (published) {
                    L10n.Songs.lyricPublished.text()
                } else {
                    L10n.Songs.lyricProposed.text()
                }
            } catch (e: Exception) {
                isSaving = false
                errorMessage = L10n.Common.errorTryLater(reason = e.message.toString()).text()
            }
        }
    }

    /** 書類カメラ・写真で撮った歌詞カードを読む。読んだ文字は入力欄に足すだけで、本人が見直してから送る。 */
    fun read(uris: List<Uri>) {
        if (uris.isEmpty()) return
        isReading = true
        scope.launch {
            val images = uris.mapNotNull { PaperCardCodeReader.loadBitmap(context, it) }
            val reading = LyricsCardOcr.read(images)
            isReading = false
            if (reading.text.isEmpty()) {
                ocrMessage = L10n.Songs.lyricScanTakeHint.text()
            } else {
                val current = LyricSubmissionDrafts.draft(song.id).text
                LyricSubmissionDrafts.setText(song.id, lyricOcrAppend(current, reading.text))
                LyricSubmissionDrafts.update(song.id) { it.copy(doubtfulLines = it.doubtfulLines + reading.doubtfulLines) }
            }
        }
    }

    val openCamera = rememberDocumentCamera(maxPages = 10, onFinish = { uris -> read(uris) })
    val pickPhotos = rememberLauncherForActivityResult(ActivityResultContracts.PickMultipleVisualMedia(10)) { read(it) }

    Box(Modifier.fillMaxWidth()) {
        Column(Modifier.fillMaxWidth()) {
            ImasSheetToolbar(
                kind = ImasSheetToolbarKind.Submit(
                    canSubmit = check.canSubmit && !isSaving,
                    isSubmitting = isSaving,
                    onCancel = { requestDismiss() },
                    onSubmit = { submit() }
                ),
                title = L10n.Songs.lyricSubmitTitle.resolve()
            )
            ImasFormPage(Modifier.weight(1f), dismissKeyboardOnScroll = false) {
                ImasFormCard {
                    ImasFormField(label = L10n.Songs.song.resolve(), imprint = "SONG", icon = Icons.Filled.MusicNote) {
                        Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight)) {
                            Text(song.title)
                            val singer = song.singerLabel
                            if (!singer.isNullOrEmpty()) {
                                ImasText(singer, ImasTextRole.NOTE)
                            }
                        }
                    }
                }

                ImasFormCard {
                    ImasFormLink(
                        label = L10n.Songs.lyricGuideline.resolve(),
                        value = L10n.Songs.lyricGuidelineDetail.resolve(),
                        onClick = { showGuide = true },
                        imprint = "GUIDE",
                        icon = Icons.Filled.Book
                    )
                }

                ImasFormCard {
                    LyricsRubyFields(
                        state = rubyEditor,
                        text = text,
                        onTextChange = { setText(it) },
                        onAddRuby = { start, end, reading ->
                            val mark = lyricRubyMarkAt(plain = text, start = start.toUInt(), end = end.toUInt(), reading = reading)
                            if (mark != null) {
                                LyricSubmissionDrafts.update(song.id) { it.copy(rubies = it.rubies + mark) }
                            }
                        }
                    )
                }

                RubySection(songId = song.id, text = text, rubies = rubies)

                OcrButtons(
                    canUseCamera = cardCameraAvailable(context),
                    enabled = !isReading && !isSaving,
                    onCamera = openCamera,
                    onPickPhotos = {
                        pickPhotos.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly))
                    }
                )

                // ChatGPT とつないでいる人にだけ出す (つないでいない人に入口を増やさない)。
                if (chatGpt.canUsePlan) {
                    ImasButton(
                        title = L10n.Songs.callFromImage.resolve(),
                        onClick = { showCallSheet = true },
                        icon = Icons.Filled.DocumentScanner,
                        role = ImasButtonRole.SECONDARY,
                        size = ImasButtonSize.SMALL,
                        fillsWidth = true,
                        enabled = !isReading && !isSaving
                    )
                }

                IssueNotes(song.id, check.lineCount, check.charCount, check.issues, draft.doubtfulLines)

                PreviewSection(text = text, markup = markup)

                ImasFormCard {
                    ImasFormToggle(
                        label = L10n.Songs.lyricConfirm.resolve(),
                        imprint = "CHECK",
                        title = L10n.Songs.lyricConfirmLabel.resolve(),
                        isOn = agreed,
                        onCheckedChange = { setAgreed(it) }
                    )
                }

                ImasText(
                    L10n.Songs.lyricSubmitFooter.resolve(),
                    ImasTextRole.NOTE
                )
            }
            // キーボードのすぐ上の帯 (iOS の入力欄の inputAccessoryView)。歌詞が長くて下の
            // 「選んだ字に読み仮名を付ける」が画面の外にあっても、字を選んだまま押せる。
            if (rubyEditor.focused) {
                ImasSuggestionBar(
                    icon = Icons.Filled.TextFields,
                    title = L10n.Songs.lyricRubyButton.resolve(),
                    detail = if (rubyEditor.selected == null) L10n.Songs.lyricRubySelectFirst.resolve() else null,
                    onClick = { rubyEditor.ask(rubyEditor.selected) },
                    style = ImasSuggestionBarStyle.PROMINENT,
                    isEnabled = rubyEditor.selected != null
                )
            }
        }
        ImasSavingOverlay(isSaving || isReading, label = if (isReading) L10n.Songs.lyricScanning.resolve() else L10n.Common.statusSending.resolve())
    }

    ImasDiscardConfirmation(
        isPresented = confirmDiscard,
        onDismiss = { confirmDiscard = false },
        onDiscard = { confirmDiscard = false; LyricSubmissionDrafts.clear(song.id); onDismiss() }
    )

    ImasErrorAlert(message = errorMessage, onDismiss = { errorMessage = null }, title = L10n.Common.errorSendFailed.resolve())
    ImasErrorAlert(message = ocrMessage, onDismiss = { ocrMessage = null }, title = L10n.Songs.lyricScanFailed.resolve())

    ImasCompletionAlert(
        title = L10n.Songs.lyricSent.resolve(),
        message = sentMessage,
        onDismiss = { sentMessage = null; onDismiss() }
    )

    if (showCallSheet) {
        CallSheetImportSheet(
            onUse = { reading ->
                // 読んだ歌詞は入力欄に足すだけ。本人が歌詞カードと見比べてから送る。
                val current = LyricSubmissionDrafts.draft(song.id).text
                LyricSubmissionDrafts.setText(song.id, lyricOcrAppend(current, callSheetLyricText(reading)))
            },
            onDismiss = { showCallSheet = false },
        )
    }

    if (showGuide) {
        ImasFullScreenDialog(onDismissRequest = { showGuide = false }) {
            LyricSubmissionGuideScreen(onBack = { showGuide = false })
        }
    }
}

/**
 * 歌詞カードを撮る・写真から読む (iOS `LyricSubmissionSheet.ocrButtons` の移植)。
 * 読み取りは端末の中だけで行い、読んだ文字は入力欄に足すだけで本人が見直してから送る。
 */
@Composable
private fun OcrButtons(canUseCamera: Boolean, enabled: Boolean, onCamera: () -> Unit, onPickPhotos: () -> Unit) {
    Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight)) {
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
            if (canUseCamera) {
                ImasButton(
                    title = L10n.Songs.lyricTakePhoto.resolve(),
                    onClick = onCamera,
                    modifier = Modifier.weight(1f),
                    icon = Icons.Filled.DocumentScanner,
                    role = ImasButtonRole.SECONDARY,
                    fillsWidth = true,
                    enabled = enabled
                )
            }
            ImasButton(
                title = L10n.Songs.lyricScanPhoto.resolve(),
                onClick = onPickPhotos,
                modifier = Modifier.weight(1f),
                icon = Icons.Filled.PhotoLibrary,
                role = ImasButtonRole.SECONDARY,
                fillsWidth = true,
                enabled = enabled
            )
        }
        ImasStepList(
            // Android には iOS の「テキストをスキャン」(LiveTextCapture) に当たる機能が無い。
            steps = lyricOcrSteps(tapScanner = false).map { ImasStep(title = it.title, detail = it.detail) },
            modifier = Modifier.padding(top = DS.Space.gapTight)
        )
        ImasText(
            L10n.Songs.lyricScanPrivacyPhoto.resolve(),
            ImasTextRole.NOTE,
            color = DS.ink3
        )
    }
}

/** 行数・文字数と、コアが出した注意。送信を止める注意は朱で出す。読み取りに自信の無い行があれば見直しを促す。 */
@Composable
private fun IssueNotes(
    songId: String,
    lineCount: UInt,
    charCount: UInt,
    issues: List<LyricSubmissionIssue>,
    doubtfulLines: List<String>
) {
    Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight)) {
        if (lineCount > 0u) {
            ImasText(L10n.Songs.lyricSize(lines = lineCount.toInt(), chars = charCount.toInt(), max = lyricSubmissionMaxChars().toInt()).resolve(), ImasTextRole.NOTE)
        }
        if (doubtfulLines.isNotEmpty()) {
            Text(
                L10n.Songs.lyricScanUnsure(lines = doubtfulLines.take(12).joinToString("\n") { "・$it" }).resolve(),
                style = ImasTextRole.NOTE.style.copy(fontWeight = FontWeight.SemiBold),
                color = DS.ink2
            )
        }
        issues.forEach { issue ->
            if (issue != LyricSubmissionIssue.Empty) {
                ImasText(
                    lyricSubmissionIssueMessage(issue),
                    ImasTextRole.NOTE,
                    color = if (lyricSubmissionIssueBlocks(issue)) DS.danger else ImasTextRole.NOTE.color
                )
                if (issue is LyricSubmissionIssue.RubyLikeLines) {
                    ImasButton(
                        title = L10n.Songs.lyricRemoveLine.resolve(),
                        onClick = {
                            LyricSubmissionDrafts.update(songId) {
                                it.copy(text = lyricRemoveLines(it.text, lyricRubyLikeLines(it.text)))
                            }
                        },
                        role = ImasButtonRole.SECONDARY,
                        size = ImasButtonSize.SMALL
                    )
                }
            }
        }
    }
}

/**
 * 歌詞の入力欄と「選んだ字に読み仮名を付ける」(iOS `LyricsRubyEditor` の移植。文字の選択を読む)。
 * 字を選んで下のボタンか、選んだときに出るメニューの「ルビ」から付ける。
 * 本文は書き換えず、選んだ範囲 (コードポイントの位置) と読みを [onAddRuby] で返す。読み仮名は
 * 本文と分けて持つ。選択は [TextFieldValue.selection] の UTF-16 の位置なので、呼び出し側に渡す前に
 * コードポイントの位置へ直す。
 */
@Composable
private fun LyricsRubyFields(
    state: RubyEditorState,
    text: String,
    onTextChange: (String) -> Unit,
    onAddRuby: (Int, Int, String) -> Unit
) {
    var field by rememberRubyFieldValue(text)

    fun codepoints(selection: TextRange): IntRange? =
        if (selection.collapsed) null else text.codePointCount(0, selection.min) until text.codePointCount(0, selection.max)

    ImasFormSelectableTextArea(
        label = L10n.Songs.lyrics.resolve(),
        value = field,
        onValueChange = {
            field = it
            state.selected = if (it.selection.collapsed) null else it.text.codePointCount(0, it.selection.min) until it.text.codePointCount(0, it.selection.max)
            if (it.text != text) onTextChange(it.text)
        },
        prompt = L10n.Songs.lyricPlaceholder.resolve(),
        modifier = Modifier.onFocusChanged { state.focused = it.hasFocus },
        imprint = "LYRICS",
        selectionActions = listOf(
            ImasTextSelectionAction(L10n.Songs.lyricRubyShort.resolve()) { range -> state.ask(codepoints(range)) }
        )
    )
    ImasFormField(label = L10n.Songs.lyricRubyAdd.resolve(), imprint = "RUBY", icon = Icons.Filled.TextFields) {
        val selected = codepoints(field.selection)
        ImasButton(
            title = if (selected == null) L10n.Songs.lyricRubySelectFirst.resolve() else L10n.Songs.lyricRubyAddSelected.resolve(),
            onClick = { state.ask(selected) },
            role = ImasButtonRole.SECONDARY,
            size = ImasButtonSize.SMALL,
            enabled = selected != null
        )
    }

    val range = state.pending
    if (range != null) {
        RubyReadingDialog(
            reading = state.reading,
            onReadingChange = { state.reading = it },
            onConfirm = {
                onAddRuby(range.first, range.last + 1, state.reading)
                state.pending = null
            },
            onDismiss = { state.pending = null }
        )
    }
}

/**
 * 歌詞の入力欄の選択 (コードポイントの位置) と、読みを聞いている範囲。入力欄と、キーボードの上の帯で分け合う。
 */
@Stable
private class RubyEditorState {
    var selected by mutableStateOf<IntRange?>(null)
    var focused by mutableStateOf(false)
    var pending by mutableStateOf<IntRange?>(null)
    var reading by mutableStateOf("")

    fun ask(range: IntRange?) {
        if (range == null) return
        reading = ""
        pending = range
    }
}

/**
 * 付けた読み仮名の一覧 (外せる)。記法は見せない (iOS `rubySection` の移植)。
 */
@Composable
private fun RubySection(songId: String, text: String, rubies: List<RubyMark>) {
    if (rubies.isEmpty()) return
    ImasFormCard {
        ImasFormField(label = L10n.Songs.lyricRuby.resolve(), imprint = "RUBY", icon = Icons.Filled.TextFields) {
            Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight)) {
                rubies.forEachIndexed { index, mark ->
                    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(DS.Space.gap), verticalAlignment = Alignment.CenterVertically) {
                        Text("${mark.base} → ${mark.reading}")
                        if (!lyricRubyMarkFound(text, mark)) {
                            ImasText(L10n.Songs.lyricRubyMissing.resolve(), ImasTextRole.NOTE, color = DS.danger)
                        }
                        Spacer(Modifier.weight(1f))
                        ImasIconButton(
                            icon = Icons.Filled.Close,
                            label = L10n.Songs.lyricRubyRemoveA11y(text = mark.base).resolve(),
                            size = ImasIconButtonSize.SMALL,
                            style = ImasIconButtonStyle.PLAIN,
                            onClick = {
                                LyricSubmissionDrafts.update(songId) { d ->
                                    d.copy(rubies = d.rubies.filterIndexed { i, _ -> i != index })
                                }
                            }
                        )
                    }
                }
            }
        }
    }
}

/**
 * 送ったときの見た目の見本 (iOS `previewSection` の移植)。全行を大きめの字で出し、写真から読んだ字の
 * 見間違いを送る前に見つけてもらう。
 */
@Composable
private fun PreviewSection(text: String, markup: String) {
    if (text.isBlank()) return
    ImasFormCard {
        ImasFormField(label = L10n.Songs.lyricPreview.resolve(), imprint = "PREVIEW", icon = Icons.Filled.Visibility) {
            Column(verticalArrangement = Arrangement.spacedBy(DS.Space.note)) {
                ImasRubyPreview(text = markup)
                ImasText(
                    L10n.Songs.lyricScanCheck.resolve(),
                    ImasTextRole.NOTE,
                    color = DS.ink3
                )
            }
        }
    }
}

/** 外から渡された本文と、手元の入力 (選択を含む) を揃える。 */
@Composable
private fun rememberRubyFieldValue(text: String): MutableState<TextFieldValue> {
    val state = remember { mutableStateOf(TextFieldValue(text, TextRange(text.length))) }
    if (state.value.text != text) {
        state.value = TextFieldValue(text, TextRange(text.length))
    }
    return state
}

/** 読みを入れるダイアログ (iOS の `.alert("読み仮名", …)` の移植)。 */
@Composable
private fun RubyReadingDialog(
    reading: String,
    onReadingChange: (String) -> Unit,
    onConfirm: () -> Unit,
    onDismiss: () -> Unit
) {
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(L10n.Songs.lyricRuby.resolve()) },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight)) {
                Text(L10n.Songs.lyricRubyFooter.resolve())
                OutlinedTextField(
                    value = reading,
                    onValueChange = onReadingChange,
                    placeholder = { Text(L10n.Songs.lyricRubyPrompt.resolve(), color = DS.ink3) },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
            }
        },
        confirmButton = { ImasButton(title = L10n.Songs.lyricRubyApply.resolve(), onClick = onConfirm, role = ImasButtonRole.PLAIN, size = ImasButtonSize.SMALL) },
        dismissButton = { ImasButton(title = L10n.Common.actionCancel.resolve(), onClick = onDismiss, role = ImasButtonRole.PLAIN, size = ImasButtonSize.SMALL) }
    )
}
