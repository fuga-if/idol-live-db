package com.fugaif.imaslivedb.ui.fanart

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.ScrollState
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Palette
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.material.icons.filled.WifiOff
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.foundation.layout.Arrangement
import com.fugaif.imaslivedb.data.fanart.Fanart
import com.fugaif.imaslivedb.data.fanart.FanartScope
import com.fugaif.imaslivedb.data.fanart.FanartUnavailable
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.ui.designsystem.ImasButton
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonRole
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonSize
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyState
import com.fugaif.imaslivedb.ui.designsystem.ImasFanartBoard
import com.fugaif.imaslivedb.ui.designsystem.ImasFanartThumb
import com.fugaif.imaslivedb.ui.designsystem.ImasFullScreenDialog
import com.fugaif.imaslivedb.ui.designsystem.ImasInlineLoading
import com.fugaif.imaslivedb.ui.designsystem.ImasListSummary
import com.fugaif.imaslivedb.ui.designsystem.ImasLoadingState
import com.fugaif.imaslivedb.ui.designsystem.ImasToolbarButton
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasMotion
import com.fugaif.imaslivedb.ui.theme.imasPress
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import uniffi.imas_core.fanartBoardLayout

/**
 * ファンアートの一覧。縦横比を保った 2 列の石垣、新しい順。下まで流すと続きを読み足す。
 * 右上の ＋ で投稿へ (開いていたアイドル・曲・公演が最初から入る)。見ない作者の絵は出さない。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun FanartListView(
    target: FanartListTarget,
    onBack: () -> Unit,
    onFanartClick: (String) -> Unit
) {
    val context = LocalContext.current
    val module = remember(context) { AppModule.from(context) }
    val model = remember(target.scope) { FanartBoardModel(module) }
    val scrollState = rememberScrollState()
    val scope = rememberCoroutineScope()
    var postPrefill by remember { mutableStateOf<FanartPrefill?>(null) }
    var isRefreshing by remember { mutableStateOf(false) }

    LaunchedEffect(target.scope) {
        delay(ImasMotion.LOAD_AFTER_TRANSITION_MS)
        model.start(target.scope)
    }
    LoadMoreOnScroll(scrollState, model)

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(target.title, maxLines = 1) },
                navigationIcon = {
                    IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "戻る") }
                },
                actions = {
                    ImasToolbarButton(Icons.Filled.Add, "ファンアートを投稿", onClick = { postPrefill = target.prefill })
                }
            )
        }
    ) { padding ->
        PullToRefreshBox(
            isRefreshing = isRefreshing,
            onRefresh = {
                scope.launch {
                    isRefreshing = true
                    model.reload()
                    isRefreshing = false
                }
            },
            modifier = Modifier.fillMaxSize().padding(padding)
        ) {
            Column(
                Modifier
                    .fillMaxSize()
                    .verticalScroll(scrollState)
                    .padding(horizontal = DS.Space.screen)
                    .padding(top = DS.Space.gap, bottom = DS.Space.section)
            ) {
                FanartBoardContent(model = model, onFanartClick = onFanartClick, onPost = { postPrefill = target.prefill })
            }
        }
    }
    postPrefill?.let { prefill ->
        ImasFullScreenDialog(onDismissRequest = { postPrefill = null }) {
            FanartPostView(prefill = prefill, onClose = { postPrefill = null }, onPosted = { scope.launch { model.reload() } })
        }
    }
}

/** 下まで流れてきたら、続きを読み足す (石垣は縦に全部組むので、読み足しの合図はスクロールの位置で取る)。 */
@Composable
internal fun LoadMoreOnScroll(scroll: ScrollState, model: FanartBoardModel) {
    LaunchedEffect(scroll, model) {
        snapshotFlow { scroll.maxValue - scroll.value }.collect { remaining ->
            // 組む前の maxValue は Int の最大なので、描いてから効く。
            if (remaining < LOAD_MORE_DISTANCE_PX) model.loadMore()
        }
    }
}

private const val LOAD_MORE_DISTANCE_PX = 1800

/** 石垣に並べる絵を読む (一覧と作者のページで共通)。 */
class FanartBoardModel(private val module: AppModule) {
    enum class Phase { LOADING, UNAVAILABLE, FAILED, LOADED }

    /** 読んだ絵 (手元の投稿・削除を足し引きする前)。 */
    private var loaded by mutableStateOf<List<Fanart>>(emptyList())
    var total by mutableStateOf<Int?>(null)
        private set
    var phase by mutableStateOf(Phase.LOADING)
        private set
    var isLoadingMore by mutableStateOf(false)
        private set
    var loadMoreFailed by mutableStateOf(false)
        private set
    private var next: String? by mutableStateOf(null)
    private var scope: FanartScope? = null

    /** 並べる絵。手元で投稿した絵を頭に足し、消した絵を外す (一覧はエッジに 2 分残るため)。 */
    val items: List<Fanart> get() = module.fanartSession.merged(loaded, scope)

    val hasMore: Boolean get() = next != null

    private val gallery get() = module.fanartGallery

    suspend fun start(scope: FanartScope) {
        this.scope = scope
        module.fanartSession.refreshIfNeeded()
        reload()
    }

    suspend fun reload() {
        val scope = scope ?: return
        try {
            val page = gallery.list(scope, before = null, limit = PAGE_SIZE)
            loaded = page.fanarts
            total = page.total
            next = page.next
            loadMoreFailed = false
            phase = Phase.LOADED
        } catch (e: Exception) {
            phase = if (FanartUnavailable.matches(e)) Phase.UNAVAILABLE else Phase.FAILED
        }
    }

    /** 見えている最後の数枚に来たら呼ぶ。読み足した分が見ない作者の絵ばかりなら、もう 1 ページ続けて読む (最大 3)。 */
    suspend fun loadMore() {
        val scope = scope ?: return
        if (isLoadingMore || phase != Phase.LOADED) return
        isLoadingMore = true
        try {
            repeat(3) {
                val before = next ?: return
                try {
                    val page = gallery.list(scope, before = before, limit = PAGE_SIZE)
                    val known = loaded.map { it.id }.toSet()
                    val fresh = page.fanarts.filter { it.id !in known }
                    loaded = loaded + fresh
                    next = page.next
                    loadMoreFailed = false
                    if (fresh.any { !module.fanartSession.isBlocked(it.artist?.id) }) return
                } catch (e: Exception) {
                    loadMoreFailed = true
                    return
                }
            }
        } finally {
            isLoadingMore = false
        }
    }

    private companion object {
        const val PAGE_SIZE = 30
    }
}

/** 石垣と、読み込み・空・準備中の出し分け。 */
@Composable
fun FanartBoardContent(
    model: FanartBoardModel,
    onFanartClick: (String) -> Unit,
    modifier: Modifier = Modifier,
    /** 空のときの「最初の 1 枚を投稿する」。null なら出さない (作者のページ)。 */
    onPost: (() -> Unit)? = null,
    /** 「N 枚」の行を出すか (作者のページは頭に数を出しているので出さない)。 */
    showsSummary: Boolean = true
) {
    val context = LocalContext.current
    val session = remember(context) { AppModule.from(context).fanartSession }
    val blocked by session.blockedArtists.collectAsState()
    val posted by session.postedHere.collectAsState()
    val deleted by session.deletedHere.collectAsState()
    val scope = rememberCoroutineScope()
    when {
        model.phase == FanartBoardModel.Phase.LOADING -> ImasLoadingState(modifier)
        model.phase == FanartBoardModel.Phase.UNAVAILABLE -> ImasEmptyState(
            icon = Icons.Filled.Palette, title = "ファンアートは準備中です", message = "もうしばらくお待ちください。", modifier = modifier
        )
        model.phase == FanartBoardModel.Phase.FAILED -> ImasEmptyState(
            icon = Icons.Filled.WifiOff, title = "読み込めませんでした", actionTitle = "もう一度",
            onAction = { scope.launch { model.reload() } }, modifier = modifier
        )
        model.items.isEmpty() && !model.hasMore -> ImasEmptyState(
            icon = Icons.Filled.Palette,
            title = "まだファンアートがありません",
            message = if (onPost == null) null else "描いた絵を、作者として投稿できます。",
            actionTitle = if (onPost == null) null else "最初の 1 枚を投稿する",
            onAction = onPost,
            modifier = modifier
        )
        else -> {
            val items = remember(model.items, posted, deleted) { model.items }
            val layout = remember(items, blocked) {
                fanartBoardLayout(items.map { it.tileInput() }, blocked.map { it.id }, 2u)
            }
            val allHidden = layout.columns.all { it.isEmpty() }
            Column(modifier, verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
                val count = model.total
                if (showsSummary && count != null) ImasListSummary<Nothing>(count = count, unit = "枚")
                ImasFanartBoard(items = items, columns = layout.columns.map { column -> column.map { it.toInt() } }) { item ->
                    ImasFanartThumb(
                        url = item.thumbUrl,
                        aspect = item.aspect,
                        contentDescription = listOfNotNull(item.title, item.artist?.let { "${it.name} さんの作品" }).joinToString("、").ifEmpty { "ファンアート" },
                        modifier = Modifier.imasPress(onClickLabel = "ファンアートを開く") { onFanartClick(item.id) }
                    )
                }
                if (model.isLoadingMore) {
                    ImasInlineLoading()
                } else if (model.loadMoreFailed || (allHidden && model.hasMore)) {
                    ImasButton(
                        title = "続きを読み込む", icon = Icons.Filled.Refresh, role = ImasButtonRole.SECONDARY,
                        size = ImasButtonSize.MEDIUM, fillsWidth = true, onClick = { scope.launch { model.loadMore() } }
                    )
                }
            }
        }
    }
}
