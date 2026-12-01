package com.fugaif.imaslivedb.ui.fanart

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Brush
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.foundation.layout.Arrangement
import com.fugaif.imaslivedb.data.fanart.Fanart
import com.fugaif.imaslivedb.data.fanart.FanartScope
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.ui.designsystem.ImasButton
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonRole
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonSize
import com.fugaif.imaslivedb.ui.designsystem.ImasFanartStrip
import com.fugaif.imaslivedb.ui.designsystem.ImasFullScreenDialog
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeader
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeaderStyle
import com.fugaif.imaslivedb.ui.theme.DS
import kotlinx.coroutines.launch
import uniffi.imas_core.fanartVisibleIndices

/**
 * 詳細の「ファンアート」の段の読み込み。置く側が [rememberFanartSection] で持ち、
 * [isVisible] のときだけ段 ([FanartSectionView]) を置く。
 *
 * サーバにまだ無い (404 / 503)・読めないときは段ごと出さない (詳細の脇役なので、失敗を見せて画面を騒がせない)。
 */
class FanartSectionModel(private val module: AppModule) {
    private var loaded by mutableStateOf<List<Fanart>>(emptyList())
    private var serverTotal by mutableStateOf(0)
    private var scope by mutableStateOf<FanartScope?>(null)
    var isVisible by mutableStateOf(false)
        private set

    /** 手元で投稿・削除した分を足し引きした絵 (一覧はエッジに 2 分残るため)。読む側は session の流れも collect する。 */
    val items: List<Fanart> get() = module.fanartSession.merged(loaded, scope)

    /** 枚数 (サーバの数に、手元で足し引きした分を反映)。 */
    val total: Int get() = maxOf(0, serverTotal + items.size - loaded.size)

    suspend fun load(module: AppModule, target: FanartListTarget) {
        scope = target.scope
        module.fanartSession.refreshIfNeeded()
        try {
            val page = module.fanartGallery.list(target.scope, before = null, limit = 6)
            loaded = page.fanarts
            serverTotal = page.total ?: page.fanarts.size
            isVisible = true
        } catch (e: Exception) {
            isVisible = false
        }
    }
}

/** 段の読み込みを持つ。[target] が変わったら読み直す。 */
@Composable
fun rememberFanartSection(target: FanartListTarget): FanartSectionModel {
    val context = LocalContext.current
    val model = remember(target.scope) { FanartSectionModel(AppModule.from(context)) }
    LaunchedEffect(target.scope) { model.load(AppModule.from(context), target) }
    return model
}

/**
 * アイドル・曲・公演の詳細に置く「ファンアート」の段。
 *
 * 新しい 3 枚を横に並べ、見出しの右の「すべて見る N枚」で一覧へ。まだ 1 枚も無ければ
 * 「最初の 1 枚を投稿する」の導線だけ。
 *
 * @param headerStyle 見出しの大きさ (その画面のほかの区画に揃える)。
 */
@Composable
fun FanartSectionView(
    model: FanartSectionModel,
    target: FanartListTarget,
    modifier: Modifier = Modifier,
    headerStyle: ImasSectionHeaderStyle = ImasSectionHeaderStyle.SMALL
) {
    val context = LocalContext.current
    val module = remember(context) { AppModule.from(context) }
    val navigator = LocalFanartNavigator.current
    val blocked by module.fanartSession.blockedArtists.collectAsState()
    val posted by module.fanartSession.postedHere.collectAsState()
    val deleted by module.fanartSession.deletedHere.collectAsState()
    var postPrefill by remember { mutableStateOf<FanartPrefill?>(null) }
    val scope = rememberCoroutineScope()

    val shown = remember(model.items, blocked, posted, deleted) {
        fanartVisibleIndices(model.items.map { it.tileInput() }, blocked.map { it.id }, 3u).map { model.items[it.toInt()] }
    }
    // 見ない作者の絵ばかりで 3 枚が空でも、絵があれば「すべて見る」は残す。
    val isEmpty = model.total == 0
    Column(modifier.fillMaxWidth().padding(horizontal = DS.Space.screen), verticalArrangement = Arrangement.spacedBy(DS.Space.header)) {
        ImasSectionHeader(
            title = "ファンアート",
            style = headerStyle,
            seeAllTitle = "すべて見る ${model.total}枚",
            onSeeAll = if (isEmpty) null else ({ navigator?.openList(target) }),
            contentPadding = PaddingValues(vertical = DS.Space.gap)
        )
        if (isEmpty) {
            ImasButton(
                title = "最初の 1 枚を投稿する",
                icon = Icons.Filled.Brush,
                role = ImasButtonRole.SECONDARY,
                size = ImasButtonSize.MEDIUM,
                fillsWidth = true,
                onClick = { postPrefill = target.prefill }
            )
        } else if (shown.isNotEmpty()) {
            ImasFanartStrip(
                urls = shown.map { it.thumbUrl },
                labels = shown.map { f -> listOfNotNull(f.title, f.artist?.let { "${it.name} さんの作品" }).joinToString("、") },
                onTap = { i -> navigator?.openFanart(shown[i].id) }
            )
        }
    }
    postPrefill?.let { prefill ->
        ImasFullScreenDialog(onDismissRequest = { postPrefill = null }) {
            FanartPostView(prefill = prefill, onClose = { postPrefill = null }, onPosted = { scope.launch { model.load(module, target) } })
        }
    }
}
