package com.fugaif.imaslivedb.ui.fanart

import androidx.compose.runtime.staticCompositionLocalOf
import androidx.navigation.NavHostController
import com.fugaif.imaslivedb.ui.navigation.NavRoutes

/**
 * ファンアートの行き先 (iOS `DetailDestination` の fanarts / fanart / fanartArtist に当たる)。
 *
 * アイドル・曲・公演の詳細の「ファンアート」の段が、画面ごとにコールバックを引き回さずに
 * 開けるよう、タブごとの NavHost が [LocalFanartNavigator] で渡す。
 */
class FanartNavigator(private val nav: NavHostController) {
    fun openList(target: FanartListTarget) {
        nav.navigate(NavRoutes.FanartList.createRoute(target.scope.key, target.scope.value, target.title))
    }

    fun openFanart(id: String) {
        nav.navigate(NavRoutes.FanartDetail.createRoute(id))
    }

    fun openArtist(id: String) {
        nav.navigate(NavRoutes.FanartArtist.createRoute(id))
    }

    fun openIdol(id: String) {
        nav.navigate(NavRoutes.IdolDetail.createRoute(id))
    }

    fun openSong(id: String) {
        nav.navigate(NavRoutes.SongDetail.createRoute(id))
    }

    fun openShow(id: String) {
        nav.navigate(NavRoutes.Setlist.createRoute(id))
    }

    fun openMyFanart() {
        nav.navigate(NavRoutes.MyFanart.route)
    }
}

/** NavHost の外 (プレビューなど) では null。段は押しても何も起きない。 */
val LocalFanartNavigator = staticCompositionLocalOf<FanartNavigator?> { null }
