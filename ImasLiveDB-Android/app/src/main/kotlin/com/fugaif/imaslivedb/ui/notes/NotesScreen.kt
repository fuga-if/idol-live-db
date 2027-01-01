package com.fugaif.imaslivedb.ui.notes

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.EditNote
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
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
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalUriHandler
import androidx.lifecycle.compose.LifecycleResumeEffect
import com.fugaif.imaslivedb.data.community.NoteApi
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.ui.components.CommunityLoginPromptDialog
import com.fugaif.imaslivedb.ui.designsystem.ImasChoiceDialog
import com.fugaif.imaslivedb.ui.designsystem.ImasCompletionAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasConfirmDestructive
import com.fugaif.imaslivedb.ui.designsystem.ImasErrorAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasFullScreenDialog
import com.fugaif.imaslivedb.ui.designsystem.ImasSignInPrompt
import com.fugaif.imaslivedb.ui.designsystem.ImasTabs
import com.fugaif.imaslivedb.ui.designsystem.NotePaper
import com.fugaif.imaslivedb.ui.designsystem.NoteQuietLine
import com.fugaif.imaslivedb.ui.designsystem.NoteRow
import com.fugaif.imaslivedb.ui.designsystem.NoteSectionLabel
import com.fugaif.imaslivedb.ui.share.SocialShare
import kotlinx.coroutines.launch
import uniffi.imas_core.noteModerationTexts
import uniffi.imas_core.noteWebUrlFor

/**
 * ブログの入口。iOS `NotesView` と対。
 *
 * 上の切り替えで「みんな」(新しく公開されたブログ) と「自分」(下書きと公開したもの)。右上の ✎ で書く。
 * みんなのブログは Web のページで読む。自分のブログと下書きは押すと書く画面で開く。
 * 見た目はブログの紙 ([NotePaper]) に揃え、アプリのほかの画面より静かにする。
 * 公開したブログと下書きは長押しで消せる。みんなのブログは長押しで通報できる (自分のものには出さない)。
 *
 * @param initialTab 0 = みんな、1 = 自分。
 */
@OptIn(ExperimentalMaterial3Api::class, ExperimentalFoundationApi::class)
@Composable
fun NotesScreen(onBack: () -> Unit, initialTab: Int = 0) {
    val context = LocalContext.current
    val module = remember { AppModule.from(context) }
    val api = module.noteApi
    val auth by module.authService.state.collectAsState()
    val scope = rememberCoroutineScope()
    val uriHandler = LocalUriHandler.current
    val moderation = remember { noteModerationTexts() }

    var tab by rememberSaveable { mutableIntStateOf(initialTab) }
    var latest by remember { mutableStateOf<List<NoteApi.Item>>(emptyList()) }
    var mine by remember { mutableStateOf<List<NoteApi.Item>>(emptyList()) }
    var drafts by remember { mutableStateOf<List<NoteApi.DraftItem>>(emptyList()) }
    var loadError by remember { mutableStateOf<String?>(null) }
    var isLoading by remember { mutableStateOf(true) }
    var editing by remember { mutableStateOf<NoteEditorRequest?>(null) }
    var showsStart by remember { mutableStateOf(false) }
    var showLogin by remember { mutableStateOf(false) }
    var errorMessage by remember { mutableStateOf<String?>(null) }
    var withdrawing by remember { mutableStateOf<NoteApi.Item?>(null) }
    var withdrawError by remember { mutableStateOf<String?>(null) }
    var reporting by remember { mutableStateOf<NoteApi.Item?>(null) }
    var showsReported by remember { mutableStateOf(false) }
    /** 長押しのメニューを出している自分のブログ・下書き。 */
    var menuNote by remember { mutableStateOf<NoteApi.Item?>(null) }
    var menuDraft by remember { mutableStateOf<NoteApi.DraftItem?>(null) }

    suspend fun load() {
        isLoading = true
        try {
            if (tab == 0) {
                latest = api.latest()
                // 通報を自分のブログに出さないため。読めなくても一覧は出す (シートの側でも確かめる)。
                if (auth.isSignedIn) runCatching { api.mine() }.getOrNull()?.let { mine = it }
            } else if (auth.isSignedIn) {
                drafts = api.drafts()
                mine = api.mine()
            }
            loadError = null
        } catch (e: NoteApi.Failure) {
            loadError = e.message
        } finally {
            isLoading = false
        }
    }
    LaunchedEffect(tab, auth.isSignedIn) { load() }
    // Web で書いた下書き・公開したブログを、アプリに戻ったときに拾う (書く画面を開いている間は読まない)。
    LifecycleResumeEffect(Unit) {
        if (editing == null) scope.launch { load() }
        onPauseOrDispose { }
    }

    /** 自分のブログか。公開したものの id で見る (書き手の @ID が同じでも見る)。 */
    fun isMine(item: NoteApi.Item): Boolean =
        mine.any { it.id == item.id } || (!auth.writerHandle.isNullOrEmpty() && item.author.handle == auth.writerHandle)

    fun open(request: suspend () -> NoteEditorRequest) = scope.launch {
        try {
            editing = request()
        } catch (e: NoteApi.Failure) {
            errorMessage = e.message
        }
    }
    fun openDraft(d: NoteApi.DraftItem) = open {
        val full = api.draft(d.id)
        NoteEditorRequest(full.kind, full.title, full.markdown, full.showIds, full.noteId, full.id, full.updatedAt)
    }
    fun openNote(item: NoteApi.Item) = open {
        val full = api.note(item.id)
        NoteEditorRequest(full.kind, full.title, full.markdown, full.showIds, noteId = full.id)
    }

    Scaffold(
        containerColor = NotePaper.bg,
        topBar = {
            TopAppBar(
                title = { Text(L10n.Notes.listTitle.resolve()) },
                colors = TopAppBarDefaults.topAppBarColors(containerColor = NotePaper.bg, scrolledContainerColor = NotePaper.bg),
                navigationIcon = { IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = L10n.Common.actionBack.resolve()) } },
                actions = {
                    IconButton(onClick = { if (auth.isSignedIn) showsStart = true else showLogin = true }) {
                        Icon(Icons.Filled.EditNote, contentDescription = L10n.Notes.listWrite.resolve())
                    }
                }
            )
        }
    ) { inner ->
        PullToRefreshBox(isRefreshing = false, onRefresh = { scope.launch { load() } }, modifier = Modifier.fillMaxSize().padding(inner)) {
            LazyColumn(Modifier.fillMaxSize().background(NotePaper.bg).padding(horizontal = NotePaper.Space.side)) {
                item(key = "tabs") {
                    ImasTabs(labels = listOf(L10n.Notes.listTabEveryone.resolve(), L10n.Notes.listTabMine.resolve()), selection = tab, onSelect = { tab = it }, modifier = Modifier.fillMaxWidth())
                }
                if (tab == 0) {
                    when {
                        isLoading && latest.isEmpty() -> item { NoteQuietLine(L10n.Notes.listLoading.resolve()) }
                        loadError != null && latest.isEmpty() -> item { NoteQuietLine(loadError.orEmpty()) }
                        latest.isEmpty() -> item { NoteQuietLine(L10n.Notes.listEmptyEveryone.resolve()) }
                        else -> items(latest, key = { "latest_${it.id}" }) { item ->
                            NoteRow(
                                kind = item.kind, title = item.title, preview = item.preview, date = item.publishedAt,
                                byline = item.author.handle?.takeIf { it.isNotEmpty() }?.let { "@$it" } ?: item.author.name,
                                modifier = Modifier.combinedClickable(
                                    onLongClickLabel = moderation.reportAction,
                                    onClick = { runCatching { uriHandler.openUri(noteWebUrlFor(item.id)) } },
                                    onLongClick = {
                                        if (isMine(item)) return@combinedClickable
                                        if (auth.isSignedIn) reporting = item else showLogin = true
                                    }
                                )
                            )
                        }
                    }
                } else {
                    when {
                        !auth.isSignedIn -> item { ImasSignInPrompt(message = L10n.Notes.listSignIn.resolve()) }
                        isLoading && mine.isEmpty() && drafts.isEmpty() -> item { NoteQuietLine(L10n.Notes.listLoading.resolve()) }
                        mine.isEmpty() && drafts.isEmpty() ->
                            item { NoteQuietLine(loadError ?: L10n.Notes.listEmptyMine.resolve()) }
                        else -> {
                            if (drafts.isNotEmpty()) {
                                item(key = "drafts_label") { NoteSectionLabel(L10n.Notes.editorDraft.resolve()) }
                                items(drafts, key = { "draft_${it.id}" }) { d ->
                                    NoteRow(
                                        kind = d.kind, title = d.title.ifEmpty { L10n.Notes.listUntitled.resolve() }, preview = d.head.ifEmpty { null },
                                        byline = if (d.noteId == null) null else L10n.Notes.listRewriting.resolve(), date = d.updatedAt,
                                        modifier = Modifier.combinedClickable(onClick = { openDraft(d) }, onLongClick = { menuDraft = d })
                                    )
                                }
                            }
                            if (mine.isNotEmpty()) {
                                item(key = "mine_label") { NoteSectionLabel(L10n.Notes.listPublished.resolve()) }
                                items(mine, key = { "mine_${it.id}" }) { item ->
                                    NoteRow(
                                        kind = item.kind, title = item.title, preview = item.preview, date = item.publishedAt,
                                        byline = if (item.status == "hidden") L10n.Notes.listHidden.resolve() else null,
                                        modifier = Modifier.combinedClickable(onClick = { openNote(item) }, onLongClick = { menuNote = item })
                                    )
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    if (showsStart) {
        NoteStartSheet(onDismiss = { showsStart = false }) { request ->
            showsStart = false
            editing = request
        }
    }
    editing?.let { request ->
        ImasFullScreenDialog(onDismissRequest = { }) {
            NoteWritingScreen(request, onDismiss = { editing = null; scope.launch { load() } }, onChange = { scope.launch { load() } })
        }
    }
    if (showLogin) CommunityLoginPromptDialog(message = L10n.Notes.listSignInOrReport.resolve(), onDismiss = { showLogin = false })
    reporting?.let { NoteReportSheet(noteId = it.id, onDismiss = { reporting = null }, onReported = { showsReported = true }) }
    ImasCompletionAlert(title = moderation.reportTitle, message = moderation.reported.takeIf { showsReported }, onDismiss = { showsReported = false })

    val note = menuNote
    ImasChoiceDialog(
        title = note?.title.orEmpty(),
        isPresented = note != null,
        options = listOf("open" to L10n.Notes.openPage.resolve(), "share" to L10n.Notes.share.resolve(), "delete" to moderation.deleteAction),
        onPick = { key ->
            menuNote = null
            val target = note ?: return@ImasChoiceDialog
            val url = noteWebUrlFor(target.id)
            when (key) {
                "open" -> runCatching { uriHandler.openUri(url) }
                "share" -> SocialShare.shareText(context, "${target.title}\n$url")
                "delete" -> withdrawing = target
            }
        },
        onDismiss = { menuNote = null }
    )
    val draft = menuDraft
    ImasConfirmDestructive(
        title = L10n.Notes.listDeleteDraft.resolve(),
        isPresented = draft != null,
        onDismiss = { menuDraft = null },
        onConfirm = {
            menuDraft = null
            draft?.let { d -> scope.launch { api.deleteDraft(d.id); load() } }
        },
        actionTitle = L10n.Design.memoClearA11y.resolve(),
        message = draft?.title?.ifEmpty { L10n.Notes.listUntitled.resolve() }
    )
    val target = withdrawing
    ImasConfirmDestructive(
        title = moderation.deleteConfirm,
        isPresented = target != null,
        onDismiss = { withdrawing = null },
        onConfirm = {
            withdrawing = null
            target?.let { item ->
                scope.launch {
                    try {
                        api.withdraw(item.id)
                        load()
                    } catch (e: NoteApi.Failure) {
                        withdrawError = e.message
                    }
                }
            }
        },
        actionTitle = moderation.deleteButton
    )
    ImasErrorAlert(message = errorMessage, onDismiss = { errorMessage = null }, title = L10n.Notes.listOpenFailed.resolve())
    ImasErrorAlert(message = withdrawError, onDismiss = { withdrawError = null }, title = moderation.deleteFailedTitle)
}
