package com.fugaif.imaslivedb.ui.articles

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import com.fugaif.imaslivedb.data.community.ArticleSending
import com.fugaif.imaslivedb.data.community.CommunityApi
import com.fugaif.imaslivedb.di.AppModule
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import uniffi.imas_core.Article
import uniffi.imas_core.ArticleBlockView
import uniffi.imas_core.ArticleLinks
import uniffi.imas_core.ArticleOp
import uniffi.imas_core.ArticleTarget
import uniffi.imas_core.articleBlocks
import uniffi.imas_core.articleFromJson
import uniffi.imas_core.articleLinksFromJson
import uniffi.imas_core.articleRequest

/**
 * 記事 1 本の読み込みと、つながっているページ。iOS `ArticleModel` の移植。
 *
 * 何を送るか・応答をどう読むかはコア (`articleRequest` / `article*FromJson`) が決める。
 * ここは送って受け取るだけ。記事タブ (タグ詳細) と言葉のページ ([ArticleScreen]) の両方から使う。
 */
class ArticleModel(val target: ArticleTarget, val api: ArticleSending) {
    var article by mutableStateOf<Article?>(null)
        private set
    var blocks by mutableStateOf<List<ArticleBlockView>>(emptyList())
        private set
    var links by mutableStateOf<ArticleLinks?>(null)
        private set
    var isLoading by mutableStateOf(true)
        private set
    var failed by mutableStateOf(false)
        private set

    suspend fun load() {
        isLoading = true
        try {
            coroutineScope {
                val linksJson = async { runCatching { api.send(articleRequest(ArticleOp.Links(target))) }.getOrNull() }
                val a = articleFromJson(api.send(articleRequest(ArticleOp.Get(target))))
                article = a
                blocks = a?.let { articleBlocks(it.markdown) } ?: emptyList()
                links = linksJson.await()?.let { articleLinksFromJson(it) }
                failed = false
            }
        } catch (e: Exception) {
            if (e is kotlinx.coroutines.CancellationException) throw e
            failed = article == null
        } finally {
            isLoading = false
        }
    }

    /** 保存・戻しのあと、返ってきた記事をそのまま反映する (読み直さない)。 */
    fun apply(saved: Article) {
        article = saved
        blocks = articleBlocks(saved.markdown)
    }
}

/**
 * 記事の名前帳。つながりの一覧などで、タグの id から名前を引く。iOS `ArticleNameBook` の移植。
 *
 * タグの語彙は 3 つのプールに分かれていて、記事の API は id しか返さない。
 * プールごとに一度だけ一覧を読んで覚える (アプリが動いている間)。
 */
object ArticleNameBook {
    private val mutex = Mutex()
    private val pools = HashMap<String, List<CommunityApi.CommunityTag>>()

    suspend fun name(module: AppModule, kind: String, id: String): String? = when (kind) {
        "term" -> id
        "song_tag", "idol_tag", "unit_tag" -> tags(module, kind).firstOrNull { it.id == id }?.name
        "song" -> runCatching { module.songRepository.fetchSongsByIds(listOf(id)).firstOrNull()?.title }.getOrNull()
        "idol" -> runCatching { module.idolRepository.fetchIdol(id)?.name }.getOrNull()
        "unit" -> runCatching { module.unitRepository.fetchUnit(id)?.name }.getOrNull()
        "event" -> runCatching { module.eventRepository.fetchEvent(id)?.name }.getOrNull()
        else -> null
    }

    /** プール 1 つぶんのタグ (名前順)。索引とリンク先選びでも使う。失敗したら空 (覚えない)。 */
    suspend fun tags(module: AppModule, kind: String): List<CommunityApi.CommunityTag> {
        mutex.withLock { pools[kind] }?.let { return it }
        val api = module.communityApi
        val loaded = runCatching {
            when (kind) {
                "song_tag" -> api.tags(sort = "name")
                "idol_tag" -> api.idolTagCatalog(sort = "name")
                "unit_tag" -> api.unitTagCatalog(sort = "name")
                else -> emptyList()
            }
        }.getOrNull() ?: return emptyList()
        if (loaded.isNotEmpty()) mutex.withLock { pools[kind] = loaded }
        return loaded
    }
}

/**
 * 記事のリンクの行き先を開く口。タブごとの NavHost が用意する (どのタブから開いても同じ行き先)。
 *
 * [open] は (種類, id, 見出し語)。タグ・言葉・曲・アイドル・ユニット・イベント・公演を開く。
 */
class ArticleNavigator(
    val open: (kind: String, id: String, title: String) -> Unit,
    val openGlossary: () -> Unit
)

val LocalArticleNavigator = staticCompositionLocalOf<ArticleNavigator?> { null }
