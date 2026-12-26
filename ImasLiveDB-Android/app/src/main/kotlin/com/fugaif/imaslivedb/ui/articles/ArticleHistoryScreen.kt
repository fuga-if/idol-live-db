package com.fugaif.imaslivedb.ui.articles

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.style.TextDecoration
import com.fugaif.imaslivedb.data.community.ArticleFailure
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.components.signInWithFeedback
import com.fugaif.imaslivedb.ui.designsystem.ImasArticleProse
import com.fugaif.imaslivedb.ui.designsystem.ImasButton
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonRole
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonSize
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyState
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyStateKind
import com.fugaif.imaslivedb.ui.designsystem.ImasErrorAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasInlineLoading
import com.fugaif.imaslivedb.ui.designsystem.ImasListBackdrop
import com.fugaif.imaslivedb.ui.designsystem.ImasListSection
import com.fugaif.imaslivedb.ui.designsystem.ImasNote
import com.fugaif.imaslivedb.ui.designsystem.ImasRow
import com.fugaif.imaslivedb.ui.designsystem.ImasRowEmphasis
import com.fugaif.imaslivedb.ui.designsystem.ImasRowTrailing
import com.fugaif.imaslivedb.ui.designsystem.ImasSavingOverlay
import com.fugaif.imaslivedb.ui.designsystem.ImasSegmented
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbar
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbarKind
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import com.fugaif.imaslivedb.ui.theme.imasRowPress
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.launch
import uniffi.imas_core.Article
import uniffi.imas_core.ArticleDiffKind
import uniffi.imas_core.ArticleDiffLine
import uniffi.imas_core.ArticleOp
import uniffi.imas_core.ArticleRevision
import uniffi.imas_core.ArticleSaveOutcome
import uniffi.imas_core.ArticleTarget
import uniffi.imas_core.articleBlocks
import uniffi.imas_core.articleDiff
import uniffi.imas_core.articleHistoryFromJson
import uniffi.imas_core.articleRequest
import uniffi.imas_core.articleRevisionMarkdownFromJson
import uniffi.imas_core.articleSaveOutcome
import java.text.SimpleDateFormat
import java.util.Locale
import java.util.TimeZone

/**
 * 記事の編集履歴。iOS `ArticleHistoryView` の移植。
 * 版ごとに「いつ・誰が・変えたところ・字数の増減」を並べる。押すとその版の本文と、
 * ひとつ前の版との違いを見て、その版に戻せる (登録ユーザー)。
 */
@Composable
fun ArticleHistoryScreen(
    target: ArticleTarget,
    current: Article?,
    onDismiss: () -> Unit,
    onReverted: (Article) -> Unit
) {
    val context = LocalContext.current
    val api = remember(context) { AppModule.from(context).articleSending }
    val scope = rememberCoroutineScope()
    var revisions by remember { mutableStateOf<List<ArticleRevision>>(emptyList()) }
    var nextBefore by remember { mutableStateOf<ULong?>(null) }
    var isLoading by remember { mutableStateOf(true) }
    var failed by remember { mutableStateOf(false) }
    var opened by remember { mutableStateOf<Int?>(null) }

    suspend fun load(reset: Boolean) {
        isLoading = true
        try {
            val json = api.send(articleRequest(ArticleOp.History(target, if (reset) null else nextBefore)))
            val page = articleHistoryFromJson(json) ?: throw ArticleFailure(0, "")
            revisions = if (reset) page.revisions else revisions + page.revisions
            nextBefore = page.nextBefore
            failed = false
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            failed = true
        } finally {
            isLoading = false
        }
    }
    LaunchedEffect(Unit) { load(reset = true) }

    val index = opened
    if (index != null && index in revisions.indices) {
        BackHandler { opened = null }
        ArticleRevisionScreen(
            target = target,
            revision = revisions[index],
            previous = revisions.getOrNull(index + 1),
            currentRevisionId = current?.revisionId,
            onBack = { opened = null },
            onReverted = onReverted
        )
        return
    }

    ImasListBackdrop(Modifier.fillMaxSize()) {
        Column(Modifier.fillMaxSize()) {
            ImasSheetToolbar(ImasSheetToolbarKind.Read(onClose = onDismiss), title = L10n.Articles.bodyActionHistory.resolve())
            LazyColumn(Modifier.fillMaxSize()) {
                when {
                    isLoading && revisions.isEmpty() -> item { ImasInlineLoading() }
                    failed && revisions.isEmpty() -> item {
                        ImasEmptyState(
                            ImasEmptyStateKind.FAILED,
                            title = L10n.Articles.historyLoadFailed.resolve(),
                            actionTitle = L10n.Articles.loadErrorAction.resolve(),
                            onAction = { scope.launch { load(reset = true) } }
                        )
                    }
                    revisions.isEmpty() -> item { ImasEmptyState(ImasEmptyStateKind.EMPTY, title = L10n.Articles.historyEmpty.resolve()) }
                    else -> item {
                        ImasListSection(title = L10n.Articles.historySection.resolve(), count = "${revisions.size}") {
                            revisions.forEachIndexed { i, rev ->
                                val note = when {
                                    rev.hidden -> L10n.Articles.historyHidden.resolve()
                                    rev.revertedFrom != null -> L10n.Articles.historyReverted(id = (rev.revertedFrom ?: 0uL).toInt()).resolve()
                                    else -> rev.summary.orEmpty()
                                }
                                ImasRow(
                                    title = rev.editorLabel,
                                    subtitle = listOf(articleDate(rev.createdAt), rev.charDeltaLabel, note)
                                        .filter { it.isNotEmpty() }.joinToString(" · "),
                                    subtitleLineLimit = 2,
                                    trailing = if (rev.hidden) ImasRowTrailing.None else ImasRowTrailing.Chevron,
                                    emphasis = if (rev.hidden) ImasRowEmphasis.DIMMED else ImasRowEmphasis.NORMAL,
                                    modifier = Modifier.background(DS.surface).imasRowPress(enabled = !rev.hidden) { opened = i }
                                )
                            }
                            if (nextBefore != null) {
                                ImasButton(
                                    L10n.Articles.historyOlder.resolve(),
                                    onClick = { scope.launch { load(reset = false) } },
                                    role = ImasButtonRole.PLAIN,
                                    size = ImasButtonSize.SMALL,
                                    isLoading = isLoading
                                )
                            }
                        }
                    }
                }
            }
        }
    }
}

/** "2026-12-01 12:34:56" (UTC) を端末の時刻で「2026/12/1 21:34」。 */
internal fun articleDate(raw: String): String {
    val parser = SimpleDateFormat("yyyy-MM-dd HH:mm:ss", Locale.US).apply { timeZone = TimeZone.getTimeZone("UTC") }
    val date = runCatching { parser.parse(raw) }.getOrNull() ?: return raw
    return SimpleDateFormat("yyyy/M/d H:mm", Locale.JAPAN).format(date)
}

/** 版 1 つ。本文と、ひとつ前の版からの違い。今の版でなければ「この版に戻す」。 */
@Composable
private fun ArticleRevisionScreen(
    target: ArticleTarget,
    revision: ArticleRevision,
    previous: ArticleRevision?,
    currentRevisionId: ULong?,
    onBack: () -> Unit,
    onReverted: (Article) -> Unit
) {
    val context = LocalContext.current
    val module = remember(context) { AppModule.from(context) }
    val api = module.articleSending
    val scope = rememberCoroutineScope()
    var markdown by remember { mutableStateOf<String?>(null) }
    var diff by remember { mutableStateOf<List<ArticleDiffLine>>(emptyList()) }
    var showsDiff by remember { mutableStateOf(0) }
    var isReverting by remember { mutableStateOf(false) }
    var errorMessage by remember { mutableStateOf<String?>(null) }

    suspend fun fetch(id: ULong): String? =
        runCatching { api.send(articleRequest(ArticleOp.Revision(target, id))) }.getOrNull()
            ?.let { articleRevisionMarkdownFromJson(it) }

    LaunchedEffect(revision.id) {
        val md = fetch(revision.id) ?: ""
        val before = previous?.takeIf { !it.hidden }
        val old = before?.let { fetch(it.id) } ?: ""
        diff = articleDiff(old, md)
        markdown = md
    }

    fun revert() {
        scope.launch {
            if (!module.authService.state.value.isSignedIn) {
                module.authService.signInWithFeedback(context)
                if (!module.authService.state.value.isSignedIn) return@launch
            }
            isReverting = true
            val outcome = try {
                articleSaveOutcome(200u, api.send(articleRequest(ArticleOp.Revert(target, revision.id, currentRevisionId))))
            } catch (f: ArticleFailure) {
                articleSaveOutcome(f.status.coerceIn(0, 65535).toUShort(), f.body)
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                ArticleSaveOutcome.Rejected(L10n.Articles.revisionFailedRetry.text())
            } finally {
                isReverting = false
            }
            when (outcome) {
                is ArticleSaveOutcome.Saved -> onReverted(outcome.article)
                is ArticleSaveOutcome.Conflict -> errorMessage = L10n.Articles.revisionFailedConflict.text()
                is ArticleSaveOutcome.Rejected -> errorMessage = outcome.message
            }
        }
    }

    ImasListBackdrop(Modifier.fillMaxSize()) {
        Column(Modifier.fillMaxSize()) {
            ImasSheetToolbar(ImasSheetToolbarKind.Read(onClose = onBack), title = L10n.Articles.revisionTitle(editor = revision.editorLabel).resolve())
            LazyColumn(Modifier.fillMaxSize()) {
                item {
                    ImasSegmented(
                        labels = listOf(L10n.Articles.revisionDiff.resolve(), L10n.Articles.revisionBody.resolve()),
                        selection = showsDiff,
                        onSelect = { showsDiff = it },
                        modifier = Modifier.padding(horizontal = DS.Space.screen, vertical = DS.Space.gap)
                    )
                }
                val md = markdown
                if (md == null) {
                    item { ImasInlineLoading() }
                } else if (showsDiff == 0) {
                    item {
                        ImasListSection {
                            Column(
                                Modifier.fillMaxWidth().background(DS.surface).padding(horizontal = DS.Space.rowH, vertical = DS.Space.gap),
                                verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight)
                            ) { diff.forEach { DiffRow(it) } }
                        }
                    }
                } else {
                    item {
                        ImasArticleProse(
                            articleBlocks(md),
                            modifier = Modifier.fillMaxWidth().padding(horizontal = DS.Space.screen, vertical = DS.Space.gap)
                        ) { _, _, _ -> }
                    }
                }
                if (revision.id != currentRevisionId && md != null) {
                    item {
                        Column(
                            Modifier.padding(horizontal = DS.Space.screen, vertical = DS.Space.gapLoose),
                            verticalArrangement = Arrangement.spacedBy(DS.Space.gap)
                        ) {
                            ImasButton(
                                L10n.Articles.revisionRevert.resolve(),
                                onClick = { revert() },
                                role = ImasButtonRole.SECONDARY,
                                enabled = !isReverting,
                                fillsWidth = true
                            )
                            ImasNote(L10n.Articles.revisionRevertNote.resolve())
                        }
                    }
                }
            }
        }
        ImasSavingOverlay(isReverting, label = L10n.Articles.revisionReverting.resolve())
    }
    ImasErrorAlert(errorMessage, onDismiss = { errorMessage = null }, title = L10n.Articles.revisionFailedTitle.resolve())
}

@Composable
private fun DiffRow(line: ArticleDiffLine) {
    val (mark, color) = when (line.kind) {
        ArticleDiffKind.ADDED -> "＋" to DS.successInk
        ArticleDiffKind.REMOVED -> "−" to DS.danger
        ArticleDiffKind.SAME -> "　" to DS.ink3
    }
    Row(horizontalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
        Text(mark, style = ImasTextRole.BODY.style, color = color)
        Text(
            line.text,
            style = ImasTextRole.BODY.style.let {
                if (line.kind == ArticleDiffKind.REMOVED) it.copy(textDecoration = TextDecoration.LineThrough) else it
            },
            color = if (line.kind == ArticleDiffKind.SAME) DS.ink2 else DS.ink,
            modifier = Modifier.weight(1f)
        )
    }
}
