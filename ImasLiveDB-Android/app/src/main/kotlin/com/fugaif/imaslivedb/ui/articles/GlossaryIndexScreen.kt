package com.fugaif.imaslivedb.ui.articles

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyState
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyStateKind
import com.fugaif.imaslivedb.ui.designsystem.ImasInlineLoading
import com.fugaif.imaslivedb.ui.designsystem.ImasListBackdrop
import com.fugaif.imaslivedb.ui.designsystem.ImasListSection
import com.fugaif.imaslivedb.ui.designsystem.ImasNote
import com.fugaif.imaslivedb.ui.designsystem.ImasRow
import com.fugaif.imaslivedb.ui.designsystem.ImasRowEmphasis
import com.fugaif.imaslivedb.ui.designsystem.ImasRowTrailing
import com.fugaif.imaslivedb.ui.designsystem.ImasSegmented
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.imasRowPress
import kotlinx.coroutines.CancellationException
import uniffi.imas_core.ArticleIndexInput
import uniffi.imas_core.ArticleIndexView
import uniffi.imas_core.ArticleOp
import uniffi.imas_core.articleIndex
import uniffi.imas_core.articleIndexFromJson
import uniffi.imas_core.articleRequest
import uniffi.imas_core.articleWantedFromJson

/** 索引の切り替え (記事の対象の種類・ラベル・数の単位)。 */
private enum class GlossaryPool(val type: String) {
    SONG_TAG("song_tag"),
    IDOL_TAG("idol_tag"),
    UNIT_TAG("unit_tag"),
    TERM("term");

    val label: String
        get() = when (this) {
            SONG_TAG -> L10n.Articles.glossaryTabSong
            IDOL_TAG -> L10n.Articles.glossaryTabIdol
            UNIT_TAG -> L10n.Articles.glossaryTabUnit
            TERM -> L10n.Articles.glossaryTabTerm
        }.text()

    val unit: String?
        get() = when (this) {
            SONG_TAG -> L10n.Articles.glossaryUnitSong
            IDOL_TAG -> L10n.Articles.glossaryUnitIdol
            UNIT_TAG -> L10n.Articles.glossaryUnitUnit
            TERM -> null
        }?.text()
}

/**
 * 用語辞典の入口 (本の巻末の索引の形)。iOS `GlossaryIndexView` の移植。
 *
 * 曲・アイドル・ユニットのタグと、タグでない言葉を切り替えて、五十音の行で区切って並べる。
 * 並べ方と行の決め方はコア (`articleIndex`)。記事の頭の文を下に出し、
 * まだ記事の無い言葉は薄く出す (書く入口になる)。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun GlossaryIndexScreen(onBack: () -> Unit) {
    val context = LocalContext.current
    val module = remember(context) { AppModule.from(context) }
    val api = module.articleSending
    val navigator = LocalArticleNavigator.current
    var selection by remember { mutableIntStateOf(0) }
    val pool = GlossaryPool.entries[selection]
    val cache = remember { mutableStateMapOf<GlossaryPool, ArticleIndexView>() }
    var isLoading by remember { mutableStateOf(true) }
    var failed by remember { mutableStateOf(false) }
    var reload by remember { mutableIntStateOf(0) }

    LaunchedEffect(pool, reload) {
        if (reload == 0 && cache[pool] != null) return@LaunchedEffect
        isLoading = true
        try {
            val articles = articleIndexFromJson(api.send(articleRequest(ArticleOp.Index(pool.type)))).orEmpty()
            val byId = articles.associateBy { it.targetId }
            val inputs = if (pool == GlossaryPool.TERM) {
                val wanted = runCatching { api.send(articleRequest(ArticleOp.Wanted("term"))) }.getOrNull()
                    ?.let { articleWantedFromJson(it) }.orEmpty()
                (articles.map { it.targetId } + wanted).distinct().map { id ->
                    ArticleIndexInput(id, id, byId[id]?.preview, byId[id]?.isInitialAi ?: false, null)
                }
            } else {
                ArticleNameBook.tags(module, pool.type).map { tag ->
                    ArticleIndexInput(tag.id, tag.name, byId[tag.id]?.preview, byId[tag.id]?.isInitialAi ?: false, tag.totalUses.coerceAtLeast(0).toUInt())
                }
            }
            cache[pool] = articleIndex(inputs)
            failed = false
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            failed = true
        } finally {
            isLoading = false
        }
    }

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(L10n.Articles.glossaryTitle.resolve()) },
                navigationIcon = {
                    IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = L10n.Common.actionBack.resolve()) }
                }
            )
        }
    ) { padding ->
        ImasListBackdrop(Modifier.fillMaxSize().padding(padding)) {
            val view = cache[pool]
            LazyColumn(Modifier.fillMaxSize()) {
                item {
                    Column(Modifier.fillMaxWidth().padding(horizontal = DS.Space.screen, vertical = DS.Space.gap)) {
                        ImasSegmented(
                            labels = GlossaryPool.entries.map { it.label },
                            selection = selection,
                            onSelect = { selection = it }
                        )
                        if (view != null) {
                            ImasNote(L10n.Articles.glossaryCount(total = view.total.toInt(), written = view.withArticle.toInt()).resolve(), Modifier.padding(top = DS.Space.gap))
                        }
                    }
                }
                when {
                    isLoading && view == null -> item { ImasInlineLoading() }
                    failed && view == null -> item {
                        ImasEmptyState(
                            ImasEmptyStateKind.FAILED,
                            title = L10n.Articles.glossaryLoadFailed.resolve(),
                            actionTitle = L10n.Articles.loadErrorAction.resolve(),
                            onAction = { reload++ }
                        )
                    }
                    view != null && view.sections.isEmpty() -> item {
                        ImasEmptyState(
                            ImasEmptyStateKind.EMPTY,
                            title = if (pool == GlossaryPool.TERM) L10n.Articles.glossaryEmptyTermTitle.resolve() else L10n.Articles.glossaryEmptyTitle.resolve(),
                            message = if (pool == GlossaryPool.TERM) L10n.Articles.glossaryEmptyTermMessage.resolve() else null
                        )
                    }
                    view != null -> items(view.sections, key = { "${pool.type}:${it.label}" }) { section ->
                        ImasListSection(title = section.label) {
                            section.rows.forEach { row ->
                                ImasRow(
                                    title = row.name,
                                    subtitle = row.subtitle,
                                    trailing = row.count?.let { ImasRowTrailing.Metric("$it", unit = pool.unit) } ?: ImasRowTrailing.Chevron,
                                    emphasis = if (row.hasArticle) ImasRowEmphasis.NORMAL else ImasRowEmphasis.DIMMED,
                                    modifier = Modifier.background(DS.surface).imasRowPress {
                                        navigator?.open(pool.type, row.targetId, row.name)
                                    }
                                )
                            }
                        }
                    }
                }
            }
        }
    }
}
