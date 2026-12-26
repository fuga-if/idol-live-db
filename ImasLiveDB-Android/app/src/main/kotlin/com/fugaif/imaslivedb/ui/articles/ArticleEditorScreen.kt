package com.fugaif.imaslivedb.ui.articles

import android.annotation.SuppressLint
import android.os.Handler
import android.os.Looper
import android.webkit.JavascriptInterface
import android.webkit.WebView
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Link
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.data.community.ArticleFailure
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.designsystem.ImasButton
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonRole
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonSize
import com.fugaif.imaslivedb.ui.designsystem.ImasChoiceDialog
import com.fugaif.imaslivedb.ui.designsystem.ImasDiscardConfirmation
import com.fugaif.imaslivedb.ui.designsystem.ImasErrorAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasFormTextField
import com.fugaif.imaslivedb.ui.designsystem.ImasFullScreenDialog
import com.fugaif.imaslivedb.ui.designsystem.ImasNotice
import com.fugaif.imaslivedb.ui.designsystem.ImasNoticeKind
import com.fugaif.imaslivedb.ui.designsystem.ImasRowDivider
import com.fugaif.imaslivedb.ui.designsystem.ImasSavingOverlay
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbar
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbarKind
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import org.json.JSONArray
import org.json.JSONObject
import uniffi.imas_core.Article
import uniffi.imas_core.ArticleOp
import uniffi.imas_core.ArticleSaveOutcome
import uniffi.imas_core.ArticleTarget
import uniffi.imas_core.articleDraftFromJson
import uniffi.imas_core.articleEditorJson
import uniffi.imas_core.articleMarkdownFromEditorJson
import uniffi.imas_core.articleRequest
import uniffi.imas_core.articleSaveOutcome
import uniffi.imas_core.articleTemplate

/**
 * 記事の見たまま編集 (note のような書き味)。iOS `ArticleEditorSheet` の移植。
 *
 * 本文は WebView の contenteditable で書く (iOS と同じ `article_editor.html` を assets から読む)。
 * 段落の種類 (小見出し・本文・箇条書き) とリンクは下の道具で替える。`## ` や `- ` と打ってもその場で替わる。
 * WebView とは JSON でやりとりし、Markdown との行き来はコアがする。
 *
 * 書いている途中は下書きとして自動で保存する (本人だけ・端末をまたぐ)。公開 (✓) で下書きは消える。
 * 先に誰かが書き換えていたら (409)、読み込み直すか自分の文で上書きするかを選ぶ。
 */
@Composable
fun ArticleEditorScreen(
    target: ArticleTarget,
    title: String,
    article: Article?,
    onDismiss: () -> Unit,
    onSaved: (Article) -> Unit
) {
    val context = LocalContext.current
    val api = remember(context) { AppModule.from(context).articleSending }
    val scope = rememberCoroutineScope()
    val bridge = remember { ArticleEditorBridge() }
    var baseRevisionId by remember { mutableStateOf(article?.revisionId) }
    var summary by remember { mutableStateOf("") }
    var isSaving by remember { mutableStateOf(false) }
    var errorMessage by remember { mutableStateOf<String?>(null) }
    var conflict by remember { mutableStateOf<Article?>(null) }
    var showsDiscard by remember { mutableStateOf(false) }
    var resumedDraft by remember { mutableStateOf(false) }
    var lastDraftJson by remember { mutableStateOf("") }

    fun load(markdown: String, base: ULong?) {
        baseRevisionId = base
        bridge.load(articleEditorJson(markdown))
    }

    LaunchedEffect(Unit) {
        var markdown = article?.markdown ?: articleTemplate(target.targetType)
        val draft = runCatching { api.send(articleRequest(ArticleOp.DraftGet(target))) }.getOrNull()
            ?.let { articleDraftFromJson(it) }
        if (draft != null && draft.baseRevisionId == article?.revisionId && draft.markdown.isNotEmpty()) {
            markdown = draft.markdown
            resumedDraft = true
        }
        load(markdown, article?.revisionId)
    }

    // 書いている途中は 2 秒止まったら下書きに残す (打つたびにやり直す)。
    val json = bridge.json
    LaunchedEffect(json) {
        if (json.isEmpty() || json == lastDraftJson || !bridge.isDirty) return@LaunchedEffect
        delay(2_000)
        lastDraftJson = json
        val md = articleMarkdownFromEditorJson(json)
        runCatching { api.send(articleRequest(ArticleOp.DraftPut(target, md, baseRevisionId))) }
    }

    fun cancel() {
        if (bridge.isDirty) showsDiscard = true else onDismiss()
    }

    fun save(force: Boolean) {
        scope.launch {
            val md = articleMarkdownFromEditorJson(bridge.json)
            val trimmed = summary.trim().ifEmpty { null }
            isSaving = true
            val outcome = try {
                articleSaveOutcome(200u, api.send(articleRequest(ArticleOp.Save(target, md, trimmed, baseRevisionId))))
            } catch (f: ArticleFailure) {
                if (f.status == 0) {
                    ArticleSaveOutcome.Rejected(L10n.Articles.editorFailedOffline.text())
                } else {
                    articleSaveOutcome(f.status.coerceIn(0, 65535).toUShort(), f.body)
                }
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                ArticleSaveOutcome.Rejected(L10n.Articles.editorFailedRetry.text())
            } finally {
                isSaving = false
            }
            when (outcome) {
                is ArticleSaveOutcome.Saved -> {
                    bridge.isDirty = false
                    onSaved(outcome.article)
                    onDismiss()
                }
                is ArticleSaveOutcome.Conflict -> {
                    // 下書きには残しておく (読み直して書き直せるように)。
                    runCatching { api.send(articleRequest(ArticleOp.DraftPut(target, md, baseRevisionId))) }
                    val current = outcome.current
                    if (current != null && !force) conflict = current
                    else errorMessage = L10n.Articles.editorConflictReopen.text()
                }
                is ArticleSaveOutcome.Rejected -> errorMessage = outcome.message
            }
        }
    }

    BackHandler { cancel() }

    Box(Modifier.fillMaxSize().background(DS.bg)) {
        Column(Modifier.fillMaxSize()) {
            ImasSheetToolbar(
                ImasSheetToolbarKind.Submit(
                    canSubmit = bridge.hasText && !isSaving,
                    isSubmitting = isSaving,
                    onCancel = { cancel() },
                    onSubmit = { save(force = false) }
                ),
                title = L10n.Articles.editorTitle(name = title).resolve()
            )
            if (resumedDraft) {
                ImasNotice(
                    ImasNoticeKind.INFO,
                    L10n.Articles.editorResumed.resolve(),
                    modifier = Modifier.padding(horizontal = DS.Space.screen, vertical = DS.Space.gapTight)
                )
            }
            ArticleEditorWebView(bridge, Modifier.fillMaxWidth().weight(1f).background(DS.surface))
            Column(
                Modifier.fillMaxWidth().padding(horizontal = DS.Space.screen, vertical = DS.Space.gap),
                verticalArrangement = Arrangement.spacedBy(DS.Space.gap)
            ) {
                ImasFormTextField(
                    label = L10n.Articles.editorSummary.resolve(),
                    text = summary,
                    onTextChange = { summary = it },
                    prompt = L10n.Articles.editorSummaryPrompt.resolve()
                )
                Text(
                    L10n.Articles.editorRule.resolve(),
                    style = ImasTextRole.NOTE.style,
                    color = ImasTextRole.NOTE.color
                )
            }
            EditorToolbar(bridge)
        }
        ImasSavingOverlay(isSaving, label = L10n.Articles.editorPublishing.resolve())
    }

    ImasErrorAlert(errorMessage, onDismiss = { errorMessage = null }, title = L10n.Articles.editorFailedTitle.resolve())
    ImasDiscardConfirmation(isPresented = showsDiscard, onDismiss = { showsDiscard = false }, onDiscard = onDismiss)
    ImasChoiceDialog(
        title = L10n.Articles.editorConflictTitle.resolve(),
        isPresented = conflict != null,
        options = listOf("reload" to L10n.Articles.editorConflictReload.resolve(), "overwrite" to L10n.Articles.editorConflictOverwrite.resolve()),
        message = L10n.Articles.editorConflictMessage.resolve(),
        onDismiss = { conflict = null },
        onPick = { key ->
            val current = conflict ?: return@ImasChoiceDialog
            if (key == "reload") {
                load(current.markdown, current.revisionId)
            } else {
                baseRevisionId = current.revisionId
                save(force = true)
            }
        }
    )
    val linkRequest = bridge.linkRequest
    if (linkRequest != null) {
        ImasFullScreenDialog(onDismissRequest = { bridge.linkRequest = null }) {
            ArticleLinkPicker(
                text = linkRequest,
                onDismiss = { bridge.linkRequest = null },
                onPick = { kind, id, display ->
                    bridge.linkRequest = null
                    bridge.insertLink(kind, id, display)
                }
            )
        }
    }
}

/** 下の道具 (段落の種類とリンク)。 */
@Composable
private fun EditorToolbar(bridge: ArticleEditorBridge) {
    Column(Modifier.fillMaxWidth().background(DS.surface)) {
        ImasRowDivider()
        Row(
            Modifier.fillMaxWidth().padding(horizontal = DS.Space.screen, vertical = DS.Space.gapTight),
            horizontalArrangement = Arrangement.spacedBy(DS.Space.gap)
        ) {
            listOf("h" to L10n.Articles.editorHeading.resolve(), "p" to L10n.Articles.editorBody.resolve(), "ul" to L10n.Articles.editorList.resolve()).forEach { (kind, label) ->
                val on = bridge.block == kind
                ImasButton(
                    label,
                    onClick = { bridge.run("editor.setBlock('$kind')") },
                    role = if (on) ImasButtonRole.PRIMARY else ImasButtonRole.PLAIN,
                    size = ImasButtonSize.SMALL,
                    modifier = Modifier.semantics { selected = on }
                )
            }
            Spacer(Modifier.weight(1f))
            if (bridge.inLink) {
                ImasButton(L10n.Articles.editorUnlink.resolve(), onClick = { bridge.run("editor.removeLink()") }, role = ImasButtonRole.PLAIN, size = ImasButtonSize.SMALL)
            } else {
                ImasButton(
                    L10n.Articles.editorLink.resolve(),
                    onClick = { bridge.run("editor.beginLink()") },
                    icon = Icons.Filled.Link,
                    role = ImasButtonRole.PLAIN,
                    size = ImasButtonSize.SMALL
                )
            }
        }
    }
}

/** 見たまま編集の WebView との行き来。JS への命令と、JS から届く状態を持つ。 */
class ArticleEditorBridge {
    /** 今の本文 (編集画面の JSON)。 */
    var json by mutableStateOf("")
        private set
    /** カーソルのある段落の種類 (h / p / ul)。 */
    var block by mutableStateOf("p")
        private set
    var inLink by mutableStateOf(false)
        private set
    var isDirty by mutableStateOf(false)
    /** リンクにする文字 (null = 選んでいない)。 */
    var linkRequest by mutableStateOf<String?>(null)
    val hasText: Boolean get() = articleMarkdownFromEditorJson(json).isNotEmpty()

    internal var webView: WebView? = null
    internal var colors: Map<String, Color> = emptyMap()
    private val pending = mutableListOf<String>()
    private var ready = false
    private var loadedJson = ""

    fun load(json: String) {
        loadedJson = json
        this.json = json
        isDirty = false
        run("editor.load($json)")
    }

    fun insertLink(kind: String, id: String, text: String) {
        val args = JSONArray(listOf(kind, id, text)).toString().removePrefix("[").removeSuffix("]")
        run("editor.insertLink($args)")
    }

    fun run(script: String) {
        val web = webView
        if (!ready || web == null) {
            pending += script
            return
        }
        web.evaluateJavascript(script, null)
    }

    fun receive(raw: String) {
        val body = runCatching { JSONObject(raw) }.getOrNull() ?: return
        when (body.optString("type")) {
            "ready" -> {
                ready = true
                run("editor.theme(${themeJson()})")
                val queued = pending.toList()
                pending.clear()
                queued.forEach(::run)
            }
            "change" -> body.optString("json").takeIf { it.isNotEmpty() }?.let {
                json = it
                isDirty = it != loadedJson
            }
            "state" -> {
                block = body.optString("block", "p")
                inLink = body.optBoolean("inLink", false)
            }
            "link" -> linkRequest = body.optString("text", "")
        }
    }

    private fun themeJson(): String {
        val o = JSONObject()
        colors.forEach { (k, c) -> o.put(k, String.format("#%06X", 0xFFFFFF and c.toArgb())) }
        return o.toString()
    }
}

@SuppressLint("SetJavaScriptEnabled")
@Composable
private fun ArticleEditorWebView(bridge: ArticleEditorBridge, modifier: Modifier) {
    bridge.colors = mapOf("bg" to DS.surface, "ink" to DS.ink, "ink2" to DS.ink2, "ink3" to DS.ink3, "sep" to DS.sep)
    AndroidView(
        modifier = modifier,
        factory = { ctx ->
            val main = Handler(Looper.getMainLooper())
            WebView(ctx).apply {
                setBackgroundColor(android.graphics.Color.TRANSPARENT)
                settings.javaScriptEnabled = true
                settings.allowFileAccess = false
                settings.allowContentAccess = false
                addJavascriptInterface(object {
                    @JavascriptInterface
                    fun postMessage(message: String) {
                        main.post { bridge.receive(message) }
                    }
                }, "AndroidEditor")
                bridge.webView = this
                loadUrl("file:///android_asset/article_editor.html")
            }
        },
        onRelease = { web ->
            if (bridge.webView === web) bridge.webView = null
            web.removeJavascriptInterface("AndroidEditor")
            web.destroy()
        }
    )
}
