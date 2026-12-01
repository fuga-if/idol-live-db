package com.fugaif.imaslivedb.ui.fanart

import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.remember
import androidx.compose.ui.platform.LocalContext
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.rememberNavController
import com.fugaif.imaslivedb.data.fanart.FakeFanartGallery
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.ui.navigation.NavRoutes

/**
 * ファンアートの画面をエミュレータで撮る DEBUG 専用ハーネス (iOS `FanartPreviewHarness` の移植)。
 *
 *     adb shell am start -n com.fugaif.imaslivedb/.MainActivity --ez FAKE_FANART true --es FANART_PREVIEW list
 *
 * `list`・`detail`・`artist`・`post` (`--ei FANART_POST_STEP 0〜2`)・`mine`。MainActivity が DEBUG のときだけ呼ぶ。
 */
@Composable
fun FanartPreviewHarness(mode: String, step: Int) {
    val context = LocalContext.current
    if (mode == "post") {
        val sample = remember { (AppModule.from(context).fanartGallery as? FakeFanartGallery)?.sampleImage() }
        FanartPostView(
            prefill = FanartPrefill(idolIds = listOf("765as_天海春香", "765as_如月千早"), songIds = listOf("765as_ready")),
            onClose = {}, onPosted = {}, previewStep = step, previewImage = sample
        )
        return
    }
    val nav = rememberNavController()
    val navigator = remember(nav) { FanartNavigator(nav) }
    val start = when (mode) {
        "detail" -> NavRoutes.FanartDetail.createRoute("f0")
        "artist" -> NavRoutes.FanartArtist.createRoute("a_haru")
        "mine" -> NavRoutes.MyFanart.route
        else -> NavRoutes.FanartList.createRoute("idol", "765as_天海春香", "天海春香のファンアート")
    }
    CompositionLocalProvider(LocalFanartNavigator provides navigator) {
        NavHost(nav, startDestination = start) { fanartRoutes(nav) }
    }
}
