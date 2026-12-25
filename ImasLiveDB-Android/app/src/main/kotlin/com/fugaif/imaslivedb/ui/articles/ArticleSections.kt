package com.fugaif.imaslivedb.ui.articles

import androidx.compose.ui.unit.Dp
import com.fugaif.imaslivedb.i18n.DisplayText
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeader
import androidx.compose.material.icons.outlined.Info
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.automirrored.outlined.Article
import androidx.compose.material.icons.filled.History
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.style.TextOverflow
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.ui.components.signInWithFeedback
import com.fugaif.imaslivedb.ui.designsystem.ImasArticleProse
import com.fugaif.imaslivedb.ui.designsystem.ImasButton
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonRole
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonSize
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyState
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyStateKind
import com.fugaif.imaslivedb.ui.designsystem.ImasFullScreenDialog
import com.fugaif.imaslivedb.ui.designsystem.ImasInlineLoading
import com.fugaif.imaslivedb.ui.designsystem.ImasListBackdrop
import com.fugaif.imaslivedb.ui.designsystem.ImasListSection
import com.fugaif.imaslivedb.ui.designsystem.ImasNote
import com.fugaif.imaslivedb.ui.designsystem.ImasNotice
import com.fugaif.imaslivedb.ui.designsystem.ImasNoticeKind
import com.fugaif.imaslivedb.ui.designsystem.ImasRow
import com.fugaif.imaslivedb.ui.designsystem.ImasRowTrailing
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import com.fugaif.imaslivedb.ui.theme.imasRowPress
import kotlinx.coroutines.launch
import uniffi.imas_core.ArticleLinkEntry
import uniffi.imas_core.ArticleTarget
import uniffi.imas_core.articleInitialAiNotice

/** 記事の対象 ([targetType] と [targetId]) の [ArticleModel] を作って読み込む。 */
@Composable
fun rememberArticleModel(targetType: String, targetId: String): ArticleModel {
    val context = LocalContext.current
    val model = remember(targetType, targetId) {
        ArticleModel(ArticleTarget(targetType, targetId), AppModule.from(context).articleSending)
    }
    LaunchedEffect(model) { model.load() }
    return model
}

/**
 * 記事 1 本の区画。記事が無ければ「最初に書く」の入口。iOS `ArticleSections` の移植。
 *
 * タグ詳細の「記事」タブと、言葉のページ ([ArticleScreen]) で同じものを使う。
 * 書くのはログインした人だけ (Wiki の自治)。
 *
 * @param title 見出し語 (編集画面の題に出す)。
 */
@Composable
fun ArticleSections(model: ArticleModel, title: String, inset: Dp = DS.Space.screen) {
    val context = LocalContext.current
    val module = remember(context) { AppModule.from(context) }
    val navigator = LocalArticleNavigator.current
    val scope = rememberCoroutineScope()
    var editing by remember { mutableStateOf(false) }
    var showsHistory by remember { mutableStateOf(false) }
    var linkNames by remember { mutableStateOf<Map<String, String>>(emptyMap()) }

    fun startEditing() {
        scope.launch {
            if (!module.authService.state.value.isSignedIn) {
                module.authService.signInWithFeedback(context)
                if (!module.authService.state.value.isSignedIn) return@launch
            }
            editing = true
        }
    }

    val links = model.links
    LaunchedEffect(links) {
        val l = links ?: return@LaunchedEffect
        val names = HashMap<String, String>()
        (l.linkedFrom + l.related).forEach { e ->
            val key = "${e.targetType}:${e.targetId}"
            if (key !in names) ArticleNameBook.name(module, e.targetType, e.targetId)?.let { names[key] = it }
        }
        linkNames = names
    }

    Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gapLoose)) {
        val article = model.article
        when {
            model.isLoading && article == null -> ImasInlineLoading()
            article != null -> {
                if (article.isInitialAi) {
                    // 本文より前に出さない小さな断り (枠の案内にすると本文より目立つ)。
                    ImasNote(
                        articleInitialAiNotice(),
                        modifier = Modifier.padding(horizontal = inset),
                        icon = Icons.Outlined.Info
                    )
                }
                ImasArticleProse(
                    model.blocks,
                    modifier = Modifier.fillMaxWidth().padding(horizontal = inset)
                ) { kind, id, text -> navigator?.open(kind, id, text) }
                Column(Modifier.padding(horizontal = inset), verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
                    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                        ImasButton(L10n.Articles.bodyActionEdit.resolve(), onClick = { startEditing() }, role = ImasButtonRole.PLAIN, size = ImasButtonSize.SMALL)
                        ImasButton(
                            L10n.Articles.bodyActionHistory.resolve(),
                            onClick = { showsHistory = true },
                            icon = Icons.Filled.History,
                            role = ImasButtonRole.PLAIN,
                            size = ImasButtonSize.SMALL
                        )
                    }
                    ImasNote(
                        L10n.Articles.bodyCredit(
                            revisions = article.revisionCount.toInt(),
                            editors = article.editorCount.toInt()
                        ).resolve()
                    )
                }
                LinkSections(model, linkNames) { e, name -> navigator?.open(e.targetType, e.targetId, name) }
            }
            model.failed -> ImasListSection {
                ImasEmptyState(
                    ImasEmptyStateKind.FAILED,
                    title = L10n.Articles.loadErrorTitle.resolve(),
                    actionTitle = L10n.Articles.loadErrorAction.resolve(),
                    onAction = { scope.launch { model.load() } }
                )
            }
            else -> {
                ImasListSection {
                    ImasEmptyState(
                        icon = Icons.AutoMirrored.Outlined.Article,
                        title = articleEmptyTitleText(model.target.targetType).resolve(),
                        message = L10n.Articles.emptyMessage.resolve(),
                        actionTitle = L10n.Articles.emptyAction.resolve(),
                        onAction = { startEditing() }
                    )
                }
                ImasNote(L10n.Articles.emptySignUpNote.resolve(), Modifier.padding(horizontal = inset))
                LinkSections(model, linkNames) { e, name -> navigator?.open(e.targetType, e.targetId, name) }
            }
        }
    }

    if (editing) {
        ImasFullScreenDialog(onDismissRequest = { editing = false }) {
            ArticleEditorScreen(
                target = model.target,
                title = title,
                article = model.article,
                onDismiss = { editing = false },
                onSaved = { model.apply(it) }
            )
        }
    }
    if (showsHistory) {
        ImasFullScreenDialog(onDismissRequest = { showsHistory = false }) {
            ArticleHistoryScreen(
                target = model.target,
                current = model.article,
                onDismiss = { showsHistory = false },
                onReverted = { model.apply(it); showsHistory = false }
            )
        }
    }
}

/** 記事が無いときの見出し。日本語はコアの `articleEmptyTitle` と同じ (iOS の CoreLabelParityTests が見る)。 */
private fun articleEmptyTitleText(targetType: String): DisplayText = when (targetType) {
    "song" -> L10n.Articles.emptyTitleSong
    "idol" -> L10n.Articles.emptyTitleIdol
    "unit" -> L10n.Articles.emptyTitleUnit
    "event" -> L10n.Articles.emptyTitleEvent
    "song_tag", "idol_tag", "unit_tag" -> L10n.Articles.emptyTitleTag
    else -> L10n.Articles.emptyTitleTerm
}

@Composable
private fun LinkSections(
    model: ArticleModel,
    names: Map<String, String>,
    onOpen: (ArticleLinkEntry, String) -> Unit
) {
    val links = model.links ?: return
    if (links.linkedFrom.isNotEmpty()) {
        ImasListSection(title = L10n.Articles.linksLinkedFrom.resolve(), count = "${links.linkedFrom.size}") {
            links.linkedFrom.forEach { LinkRow(it, names, onOpen) }
        }
    }
    if (links.related.isNotEmpty()) {
        ImasListSection(title = L10n.Articles.linksRelated.resolve(), count = "${links.related.size}") {
            links.related.forEach { LinkRow(it, names, onOpen) }
        }
    }
}

@Composable
private fun LinkRow(entry: ArticleLinkEntry, names: Map<String, String>, onOpen: (ArticleLinkEntry, String) -> Unit) {
    val name = names["${entry.targetType}:${entry.targetId}"] ?: entry.targetId
    ImasRow(
        title = name,
        subtitle = entry.preview,
        trailing = ImasRowTrailing.Chevron,
        modifier = Modifier.background(DS.surface).imasRowPress { onOpen(entry, name) }
    )
}

/** 言葉のページ (タグでない言葉) や、記事だけを開く画面。iOS `ArticleScreen` の移植。 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ArticleScreen(targetType: String, targetId: String, title: String, onBack: () -> Unit) {
    val model = rememberArticleModel(targetType, targetId)
    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(title, maxLines = 1, overflow = TextOverflow.Ellipsis) },
                navigationIcon = {
                    IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = L10n.Common.actionBack.resolve()) }
                }
            )
        }
    ) { padding ->
        ImasListBackdrop(Modifier.fillMaxSize().padding(padding)) {
            LazyColumn(Modifier.fillMaxSize()) {
                item {
                    Column(
                        Modifier.fillMaxWidth().padding(horizontal = DS.Space.screen, vertical = DS.Space.gapLoose),
                        verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight)
                    ) {
                        Text("WORD", style = ImasTextRole.IMPRINT.style, color = ImasTextRole.IMPRINT.color)
                        Text(title, style = ImasTextRole.HERO_TITLE.style, color = DS.ink)
                    }
                }
                item { ArticleSections(model, title) }
                item { Box(Modifier.padding(bottom = DS.Space.section)) }
            }
        }
    }
}

/**
 * 曲・アイドル・ユニット・ライブの詳細に置く「読みもの」(その対象の記事)。iOS `ArticleReadingSection` の移植。
 * 中身はタグ詳細の記事タブと同じ [ArticleSections]。記事は空で始まる (AI の最初の版はタグだけ)。
 *
 * @param inset 左右の余白。外側の列がもう余白を持っているときは 0。
 */
@Composable
fun ArticleReadingSection(
    targetType: String,
    targetId: String,
    title: String,
    modifier: Modifier = Modifier,
    inset: Dp = DS.Space.screen
) {
    val model = rememberArticleModel(targetType, targetId)
    Column(modifier, verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
        Box(Modifier.padding(horizontal = inset)) { ImasSectionHeader(L10n.Articles.readingHeader.resolve()) }
        ArticleSections(model, title, inset)
    }
}
