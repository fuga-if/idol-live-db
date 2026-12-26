package com.fugaif.imaslivedb.ui.notes

import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.ime
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.FormatListNumbered
import androidx.compose.material.icons.automirrored.filled.KeyboardReturn
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.ArrowDownward
import androidx.compose.material.icons.filled.ArrowUpward
import androidx.compose.material.icons.filled.FormatBold
import androidx.compose.material.icons.filled.FormatQuote
import androidx.compose.material.icons.filled.Groups
import androidx.compose.material.icons.filled.KeyboardHide
import androidx.compose.material.icons.filled.Link
import androidx.compose.material.icons.filled.LinkOff
import androidx.compose.material.icons.filled.MusicNote
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.Photo
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.fugaif.imaslivedb.data.community.NoteApi
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.articles.ArticleLinkPicker
import com.fugaif.imaslivedb.ui.articles.ArticleNameBook
import com.fugaif.imaslivedb.ui.designsystem.ImasChoiceDialog
import com.fugaif.imaslivedb.ui.designsystem.ImasCompletionAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasErrorAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasSavingOverlay
import com.fugaif.imaslivedb.ui.designsystem.ImasTextInputDialog
import com.fugaif.imaslivedb.ui.designsystem.NoteEditorBar
import com.fugaif.imaslivedb.ui.designsystem.NoteFormatPanel
import com.fugaif.imaslivedb.ui.designsystem.NoteFormatToggle
import com.fugaif.imaslivedb.ui.designsystem.NotePaper
import com.fugaif.imaslivedb.ui.designsystem.NotePublished
import com.fugaif.imaslivedb.ui.designsystem.NoteRangeSong
import com.fugaif.imaslivedb.ui.designsystem.NoteSetlistRangeBar
import com.fugaif.imaslivedb.ui.designsystem.NoteToolButton
import com.fugaif.imaslivedb.ui.polls.IdolPollCandidatePicker
import com.fugaif.imaslivedb.ui.polls.SongPollCandidatePicker
import com.fugaif.imaslivedb.ui.polls.UnitPollCandidatePicker
import com.fugaif.imaslivedb.ui.share.SocialShare
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import uniffi.imas_core.NoteSetlistRange
import uniffi.imas_core.NoteSetlistSong
import uniffi.imas_core.noteCharCount
import uniffi.imas_core.noteEditorJson
import uniffi.imas_core.noteEmbedBlockJson
import uniffi.imas_core.noteEmbeddedSongIds
import uniffi.imas_core.noteImageRejectionMessage
import uniffi.imas_core.noteImageTexts
import uniffi.imas_core.noteKindLabel
import uniffi.imas_core.noteKinds
import uniffi.imas_core.notePublishProblem
import uniffi.imas_core.noteRejectionMessage
import uniffi.imas_core.noteSetlistRangeBlockJson
import uniffi.imas_core.noteSetlistRangePick
import uniffi.imas_core.noteSetlistSongShows
import uniffi.imas_core.noteSongBlockJson
import uniffi.imas_core.noteWebUrlCheck
import uniffi.imas_core.noteWebUrlFor

private enum class SaveState { IDLE, SAVING, SAVED, FAILED }

private enum class Chooser { SONG, IDOL, UNIT, SETLIST, LYRICS, SHOW }

/**
 * ノートを書く画面。iOS `NoteWritingSheet` と対。
 *
 * 静かな紙 1 枚に、題と本文を書く (`note_editor.html`。iOS と同じ 1 枚)。道具は本文を書いているときだけ
 * キーボードの上に出す (「Aa」でキーボードの代わりに書式のパネル、差し込みを押すと差し込みの道具)。
 * 書いている途中は 2 秒止まるたびに下書きに残す (本人だけ・端末をまたぐ)。✓ で公開前のプレビューに切り替え
 * (同じ紙面を書けなくして見せる)、そこで ✓ を押して初めて公開する。公開の前に @ID を確かめる。
 * 書き方の規則・断られたときの言い方はコア (`notes.rs`)。
 *
 * @param onChange 公開した・下書きを残した (一覧を読み直す)。
 */
@Composable
fun NoteWritingScreen(request: NoteEditorRequest, onDismiss: () -> Unit, onChange: () -> Unit = {}) {
    val context = LocalContext.current
    val module = remember { AppModule.from(context) }
    val api = module.noteApi
    val scope = rememberCoroutineScope()
    val uriHandler = LocalUriHandler.current
    val editor = remember { NoteEditorBridge() }
    val imageTexts = remember { noteImageTexts() }
    val kinds = remember { noteKinds().map { it.wire to it.label } }

    var kind by remember { mutableStateOf(request.kind) }
    var showIds by remember { mutableStateOf(request.showIds) }
    var showLabel by remember { mutableStateOf<String?>(null) }
    var draftId by remember { mutableStateOf(request.draftId) }
    var draftUpdatedAt by remember { mutableStateOf(request.draftUpdatedAt) }
    /** 別の端末と書き換えがぶつかり、新しい下書きに分けたときの知らせ。 */
    var forkedNotice by remember { mutableStateOf<String?>(null) }
    var saveState by remember { mutableStateOf(SaveState.IDLE) }
    var lastSaved by remember { mutableStateOf<NoteApi.Payload?>(null) }
    var showsSaveFailed by remember { mutableStateOf(false) }
    var isPublishing by remember { mutableStateOf(false) }
    var errorMessage by remember { mutableStateOf<String?>(null) }
    var publishedId by remember { mutableStateOf<String?>(null) }
    var isPreviewing by remember { mutableStateOf(false) }
    var chooser by remember { mutableStateOf<Chooser?>(null) }
    var setlistShow by remember { mutableStateOf<Pair<String, String>?>(null) }
    /** 歌詞の引用で選んだ曲 (id と曲名)。 */
    var lyricsSong by remember { mutableStateOf<Pair<String, String>?>(null) }
    var showsWebPrompt by remember { mutableStateOf(false) }
    var isUploading by remember { mutableStateOf(false) }
    var uploadError by remember { mutableStateOf<String?>(null) }
    var insertMenuOpen by remember { mutableStateOf(false) }
    var prepared by remember { mutableStateOf(false) }
    /** 選んでいるセトリの差し込みの公演のセトリ (範囲のメニューに並べる)。 */
    var rangeSongs by remember { mutableStateOf<Map<String, List<NoteSetlistSong>>>(emptyMap()) }
    /** 書く手が止まるのを待つ間 (2 秒)。押し直すたびに取り消す。 */
    var draftJob by remember { mutableStateOf<Job?>(null) }
    // 保存は 1 本ずつ順に送る (前の保存の時刻を受け取る前に次を送ると、自分の保存とぶつかったと誤って下書きを分けてしまう)。
    val saving = remember { Mutex() }

    fun payload() = NoteApi.Payload(
        kind = kind, title = editor.title.trim(), markdown = editor.markdown,
        showIds = if (kind == NOTE_KIND_REPORT) showIds else emptyList(), noteId = request.noteId
    )
    fun isSignedIn() = module.authService.state.value.isSignedIn
    fun worthSaving(p: NoteApi.Payload) = p != lastSaved && !(p.title.isEmpty() && p.markdown.isEmpty())

    fun refreshMeta() {
        val parts = buildList {
            add(noteKindLabel(kind))
            if (kind == NOTE_KIND_REPORT) add(showLabel ?: L10n.Notes.reportPickShow.text())
        }
        editor.setMeta(parts.joinToString("  ·  "))
    }

    suspend fun saveDraft(p: NoteApi.Payload) = saving.withLock {
        if (p == lastSaved) return@withLock
        saveState = SaveState.SAVING
        try {
            val saved = api.saveDraft(p, draftId, draftUpdatedAt)
            draftId = saved.id
            draftUpdatedAt = saved.updatedAt
            saved.forkedMessage?.let { forkedNotice = it }
            lastSaved = p
            saveState = SaveState.SAVED
            onChange()
        } catch (e: NoteApi.Failure) {
            saveState = SaveState.FAILED
        }
    }

    /** 書いている途中は 2 秒止まったら下書きに残す (題か本文があるときだけ)。 */
    fun scheduleDraft() {
        if (!prepared || publishedId != null || !isSignedIn()) return
        val p = payload()
        if (!worthSaving(p)) return
        draftJob?.cancel()
        draftJob = scope.launch {
            delay(DRAFT_IDLE_MS)
            saveDraft(p)
        }
    }

    /** 閉じる。書きかけは下書きに残してから閉じる (捨てるかどうかは聞かない。一覧から消せる)。 */
    fun close() {
        draftJob?.cancel()
        val p = payload()
        if (publishedId != null || !worthSaving(p) || !isSignedIn()) {
            onDismiss()
            return
        }
        scope.launch {
            saveDraft(p)
            // 残せなかったら閉じない (閉じると書いたものが消える)。
            if (saveState == SaveState.FAILED) showsSaveFailed = true else onDismiss()
        }
    }

    fun endPreview() {
        editor.setReadOnly(false)
        isPreviewing = false
    }

    /** 公開の前に、読む人に見える形で見せる。書けない問題があればここで止める (公開はまだしない)。 */
    fun startPreview() {
        val p = payload()
        notePublishProblem(p.title, p.markdown)?.let { errorMessage = it; return }
        editor.setReadOnly(true)
        isPreviewing = true
    }

    fun publish() = scope.launch {
        draftJob?.cancel()
        // 送っている最中の下書きの保存を待つ (公開で消す下書きと行き違わないように)。
        saving.withLock { }
        val p = payload()
        notePublishProblem(p.title, p.markdown)?.let {
            errorMessage = it
            endPreview()
            return@launch
        }
        // 公開の前に @ID を確かめる (決めなければ公開しない)。
        module.writerHandleService.ensureBeforePublish() ?: return@launch
        isPublishing = true
        try {
            val id = api.publish(p, draftId)
            editor.isDirty = false
            editor.dismissKeyboard()
            publishedId = id
            onChange()
        } catch (e: NoteApi.Failure) {
            errorMessage = e.message
        } finally {
            isPublishing = false
        }
    }

    fun insert(kind: String, id: String, name: String) = editor.insertEmbed(noteEmbedBlockJson(kind, id, null, null, name))

    /** 縮めて上げ、返った URL を差し込む ([pastedId] があれば、書く面の仮の枠の所に置く)。 */
    fun upload(original: ByteArray, pastedId: String?) = scope.launch {
        if (pastedId == null) isUploading = true
        try {
            val jpeg = NoteData.jpegForUpload(original) ?: throw NoteApi.Failure(noteImageRejectionMessage(400u, ""))
            val url = api.uploadImage(jpeg)
            val json = noteEmbedBlockJson("web", url, null, null, url)
            if (pastedId != null) editor.fillImage(pastedId, json) else editor.insertEmbed(json)
        } catch (e: NoteApi.Failure) {
            pastedId?.let { editor.cancelImage(it) }
            uploadError = e.message
        } finally {
            if (pastedId == null) isUploading = false
        }
    }
    val photoPicker = rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()) { uri ->
        if (uri == null) return@rememberLauncherForActivityResult
        val bytes = runCatching { context.contentResolver.openInputStream(uri)?.use { it.readBytes() } }.getOrNull()
        if (bytes == null) uploadError = noteImageRejectionMessage(400u, "") else upload(bytes, null)
    }

    // 読み込み: 差し込みの名前・セトリ・曲のカードを引いてから、書く面に渡す。
    LaunchedEffect(Unit) {
        editor.onPasteImage = { id, data -> upload(data, id) }
        if (request.showIds.isNotEmpty()) showLabel = NoteData.showsLabel(module, request.showIds)
        val names = NoteData.embedNames(module, request.markdown)
        val songs = noteSetlistSongShows(request.markdown).flatMap { NoteData.setlistSongs(module, it) }
        val cards = NoteData.songCards(module, noteEmbeddedSongIds(request.markdown))
        editor.load(request.title, noteEditorJson(request.markdown, names, songs, cards))
        lastSaved = payload()
        prepared = true
        refreshMeta()
        if (request.title.isEmpty()) editor.focusTitle()
    }
    LaunchedEffect(editor.json, editor.title, kind, showIds) { scheduleDraft() }
    LaunchedEffect(kind, showLabel, prepared) { if (prepared) refreshMeta() }
    // 頭の小さな行 (種類・公演) を押したら、参戦レポは公演を選ばせる。
    LaunchedEffect(editor.metaTaps) { if (editor.metaTaps > 0 && kind == NOTE_KIND_REPORT) chooser = Chooser.SHOW }
    // 選んでいるセトリの差し込みの公演のセトリを読んでおく (範囲のメニューに並べる)。
    val selected = editor.embed
    LaunchedEffect(selected?.id, selected?.kind) {
        val id = selected?.takeIf { it.kind == "setlist" }?.id ?: return@LaunchedEffect
        if (id !in rangeSongs) rangeSongs = rangeSongs + (id to NoteData.setlistSongs(module, id))
    }

    // 戻るの操作: プレビュー中は書く画面へ、ほかは下書きに残して閉じる。
    BackHandler { if (isPreviewing && publishedId == null) endPreview() else close() }

    // 最後に見えたキーボードの高さ (書式のパネルを同じ高さで出す)。
    val imeBottom = WindowInsets.ime.getBottom(LocalDensity.current)
    var keyboardHeight by remember { mutableIntStateOf(0) }
    if (imeBottom > keyboardHeight) keyboardHeight = imeBottom
    val panelHeight: Dp = if (keyboardHeight > 0) with(LocalDensity.current) { keyboardHeight.toDp() } else NotePaper.Space.panelFallback

    val count = noteCharCount(editor.markdown).toInt()
    val status = if (isPreviewing) {
        L10n.Notes.editorPreviewing.resolve()
    } else {
        val state = when (saveState) {
            SaveState.IDLE -> if (draftId == null) "" else L10n.Notes.editorDraft.resolve()
            SaveState.SAVING -> L10n.Notes.editorSaving.resolve()
            SaveState.SAVED -> L10n.Notes.editorSaved.resolve()
            SaveState.FAILED -> L10n.Notes.editorSaveFailedTitle.resolve()
        }
        val uploading = if (editor.pendingImages > 0) "${imageTexts.uploading}…" else ""
        listOf(uploading.ifEmpty { state }, if (count > 0) L10n.Notes.editorChars(chars = "%,d".format(count)).resolve() else "")
            .filter { it.isNotEmpty() }.joinToString(" · ")
    }
    val canPublish = !isPublishing && editor.pendingImages == 0 && editor.title.isNotBlank() && editor.markdown.isNotEmpty()

    Box(Modifier.fillMaxSize().background(NotePaper.bg)) {
        Column(Modifier.fillMaxSize()) {
            NoteEditorBar(
                kinds = kinds, kind = kind, onKind = { kind = it }, status = status,
                isPreviewing = isPreviewing, canPreview = canPublish, isSubmitting = isPublishing,
                canUndo = editor.canUndo, canRedo = editor.canRedo, onUndo = editor::undo, onRedo = editor::redo,
                onCancel = { close() }, onPreview = { startPreview() }, onBack = { endPreview() }, onSubmit = { publish() },
                showsActions = publishedId == null
            )
            val published = publishedId
            if (published != null) {
                val url = noteWebUrlFor(published)
                NotePublished(
                    title = editor.title, url = url,
                    onShare = { SocialShare.shareText(context, "${editor.title}\n$url") },
                    onOpen = { runCatching { uriHandler.openUri(url) } },
                    onClose = onDismiss,
                    modifier = Modifier.weight(1f)
                )
            } else {
                NoteEditorWebView(editor, Modifier.fillMaxWidth().weight(1f))
                if (!isPreviewing && editor.focused == "body") {
                    // キーボードの上の帯。差し込みを選んでいる間は差し込みの道具、ほかは書く道具。
                    Row(Modifier.fillMaxWidth().padding(horizontal = NotePaper.Space.toolsH, vertical = NotePaper.Space.toolsV)) {
                        val embed = editor.embed
                        if (embed != null) {
                            val from = embed.from
                            val to = embed.to
                            if (embed.kind == "setlist" && from != null && to != null) {
                                val songs = rangeSongs[embed.id].orEmpty()
                                NoteSetlistRangeBar(
                                    from = from, to = to,
                                    songs = songs.map { NoteRangeSong(it.position.toInt(), it.title) }
                                ) { end, no ->
                                    // セトリの差し込みの始めか終わりを替える (範囲の決まりと差し込みの中身はコア)。
                                    if (songs.isEmpty()) return@NoteSetlistRangeBar
                                    val range = noteSetlistRangePick(
                                        NoteSetlistRange(from.toUInt(), to.toUInt()), end, no.coerceAtLeast(1).toUInt(), songs.size.toUInt()
                                    )
                                    if (range.from.toInt() == from && range.to.toInt() == to) return@NoteSetlistRangeBar
                                    scope.launch {
                                        val name = NoteData.showName(module, embed.id).orEmpty()
                                        editor.replaceEmbed(noteSetlistRangeBlockJson(songs, embed.id, range, embed.hidden, name))
                                    }
                                }
                            }
                            Spacer(Modifier.weight(1f))
                            NoteToolButton(Icons.Filled.ArrowUpward, L10n.Notes.editorMoveUp.resolve(), { editor.moveBlock(-1) }, enabled = editor.canMoveUp)
                            NoteToolButton(Icons.Filled.ArrowDownward, L10n.Notes.editorMoveDown.resolve(), { editor.moveBlock(1) }, enabled = editor.canMoveDown)
                            NoteToolButton(Icons.AutoMirrored.Filled.KeyboardReturn, L10n.Notes.editorWriteBelow.resolve(), editor::writeBelow)
                        } else {
                            NoteFormatToggle(isOpen = editor.panel) { editor.showPanel(!editor.panel) }
                            NoteToolButton(Icons.Filled.FormatBold, L10n.Notes.formatBold.resolve(), editor::toggleBold, on = editor.bold)
                            if (editor.inLink) NoteToolButton(Icons.Filled.LinkOff, L10n.Notes.editorUnlink.resolve(), editor::removeLink, on = true)
                            else NoteToolButton(Icons.Filled.Link, L10n.Notes.editorLink.resolve(), editor::beginLink)
                            Box {
                                NoteToolButton(Icons.Filled.Add, L10n.Notes.editorInsert.resolve(), { insertMenuOpen = true })
                                DropdownMenu(expanded = insertMenuOpen, onDismissRequest = { insertMenuOpen = false }) {
                                    @Composable
                                    fun entry(title: String, icon: ImageVector, action: () -> Unit) = DropdownMenuItem(
                                        text = { Text(title) }, leadingIcon = { Icon(icon, contentDescription = null) },
                                        onClick = { insertMenuOpen = false; action() }
                                    )
                                    entry(L10n.Notes.insertSong.resolve(), Icons.Filled.MusicNote) { chooser = Chooser.SONG }
                                    entry(L10n.Notes.insertIdol.resolve(), Icons.Filled.Person) { chooser = Chooser.IDOL }
                                    entry(L10n.Notes.insertUnit.resolve(), Icons.Filled.Groups) { chooser = Chooser.UNIT }
                                    entry(L10n.Notes.insertSetlist.resolve(), Icons.Filled.FormatListNumbered) { chooser = Chooser.SETLIST }
                                    entry(L10n.Notes.insertLyrics.resolve(), Icons.Filled.FormatQuote) { chooser = Chooser.LYRICS }
                                    entry(imageTexts.menuLabel, Icons.Filled.Photo) {
                                        photoPicker.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly))
                                    }
                                    entry(L10n.Notes.insertUrl.resolve(), Icons.Filled.Link) { showsWebPrompt = true }
                                }
                            }
                            Spacer(Modifier.weight(1f))
                        }
                        NoteToolButton(Icons.Filled.KeyboardHide, L10n.Notes.editorCloseKeyboard.resolve(), editor::dismissKeyboard)
                    }
                    if (editor.panel && editor.embed == null) {
                        NoteFormatPanel(
                            block = editor.block, align = editor.align, bold = editor.bold,
                            canMoveUp = editor.canMoveUp, canMoveDown = editor.canMoveDown,
                            onBlock = editor::applyBlock, onAlign = editor::applyAlign, onBold = editor::toggleBold,
                            onRule = editor::insertRule, onMove = editor::moveBlock,
                            modifier = Modifier.height(panelHeight)
                        )
                    }
                }
            }
        }
        ImasSavingOverlay(isPublishing, label = L10n.Notes.editorPublishing.resolve())
        ImasSavingOverlay(isUploading, label = imageTexts.uploading)
    }

    ImasErrorAlert(message = uploadError, onDismiss = { uploadError = null }, title = imageTexts.failedTitle)
    ImasErrorAlert(message = errorMessage, onDismiss = { errorMessage = null }, title = L10n.Notes.editorPublishFailed.resolve())
    ImasCompletionAlert(title = L10n.Notes.editorForked.resolve(), message = forkedNotice, onDismiss = { forkedNotice = null })
    ImasChoiceDialog(
        title = L10n.Notes.editorSaveFailedTitle.resolve(),
        message = L10n.Notes.editorSaveFailedMessage.resolve(),
        isPresented = showsSaveFailed,
        options = listOf("discard" to L10n.Notes.editorSaveFailedDiscard.resolve()),
        onPick = { showsSaveFailed = false; onDismiss() },
        onDismiss = { showsSaveFailed = false }
    )
    editor.linkRequest?.let { text ->
        ArticleLinkPicker(text = text, onDismiss = { editor.linkRequest = null }) { linkKind, id, display ->
            editor.linkRequest = null
            editor.insertLink(linkKind, id, display)
        }
    }
    if (showsWebPrompt) {
        ImasTextInputDialog(
            title = L10n.Notes.editorWebTitle.resolve(), confirmLabel = L10n.Notes.editorInsert.resolve(), label = "https://", dismissTitle = L10n.Common.actionCancel.resolve(),
            onDismiss = { showsWebPrompt = false },
            onConfirm = { input ->
                showsWebPrompt = false
                val check = noteWebUrlCheck(input)
                val url = check.url
                if (url == null) uploadError = check.problem ?: imageTexts.webPromptHint else insert("web", url, url)
            }
        )
    }
    when (chooser) {
        // 曲は曲のカード (ジャケ・歌った人・試聴) で差し込む。セトリの 1 曲と同じ見た目。
        Chooser.SONG -> SongPollCandidatePicker(
            alreadySelected = emptySet(), remaining = PICK_LIMIT, title = L10n.Notes.insertSongTitle.resolve(),
            onDismiss = { chooser = null },
            onConfirm = { ids ->
                chooser = null
                scope.launch { NoteData.songCards(module, ids).forEach { editor.insertEmbed(noteSongBlockJson(it)) } }
            }
        )
        Chooser.IDOL -> IdolPollCandidatePicker(
            alreadySelected = emptySet(), remaining = 1, exactCount = 1, title = L10n.Notes.insertIdol.resolve(),
            onDismiss = { chooser = null },
            onConfirm = { ids ->
                chooser = null
                scope.launch { ids.forEach { insert("idol", it, ArticleNameBook.name(module, "idol", it) ?: it) } }
            }
        )
        Chooser.UNIT -> UnitPollCandidatePicker(
            alreadySelected = emptySet(), remaining = PICK_LIMIT, title = L10n.Notes.insertUnit.resolve(),
            onDismiss = { chooser = null },
            onConfirm = { ids ->
                chooser = null
                scope.launch { ids.forEach { insert("unit", it, ArticleNameBook.name(module, "unit", it) ?: it) } }
            }
        )
        Chooser.LYRICS -> SongPollCandidatePicker(
            alreadySelected = emptySet(), remaining = 1, title = L10n.Notes.insertLyricsTitle.resolve(),
            onDismiss = { chooser = null },
            onConfirm = { ids ->
                chooser = null
                ids.firstOrNull()?.let { id ->
                    scope.launch { lyricsSong = id to (ArticleNameBook.name(module, "song", id) ?: id) }
                }
            }
        )
        Chooser.SETLIST -> NoteShowPickerSheet(
            title = L10n.Notes.insertSetlistTitle.resolve(), onDismiss = { chooser = null },
            onPick = { option ->
                chooser = null
                option?.showIds?.firstOrNull()?.let { setlistShow = it to option.label }
            }
        )
        Chooser.SHOW -> NoteShowPickerSheet(
            title = L10n.Notes.reportShowTitle.resolve(), allowsNone = true, groups = true, onDismiss = { chooser = null },
            onPick = { option ->
                chooser = null
                showIds = option?.showIds.orEmpty()
                showLabel = option?.label
            }
        )
        null -> Unit
    }
    lyricsSong?.let { (songId, songTitle) ->
        NoteLyricsQuoteSheet(songId = songId, songTitle = songTitle, onDismiss = { lyricsSong = null }) { json -> editor.insertEmbed(json) }
    }
    setlistShow?.let { (showId, name) ->
        NoteSetlistSongPickerSheet(showId = showId, showName = name, onDismiss = { setlistShow = null }) { json ->
            editor.insertEmbeds(json)
        }
    }
}

/** 参戦レポの種類 (ブログの種類の保存値)。 */
const val NOTE_KIND_REPORT = "report"

/** 書く手が止まってから下書きに残すまで。 */
private const val DRAFT_IDLE_MS = 2_000L

/** 一度に差し込める数の上限 (選ぶ画面の「あと N」)。 */
private const val PICK_LIMIT = 20
