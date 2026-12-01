package com.fugaif.imaslivedb.ui.fanart

import androidx.navigation.NavGraphBuilder
import androidx.navigation.NavHostController
import androidx.navigation.compose.composable
import com.fugaif.imaslivedb.data.fanart.FanartScope
import com.fugaif.imaslivedb.ui.navigation.NavRoutes

/**
 * ファンアートの行き先 (一覧・作品・作者・自分のファンアート)。
 * どのタブにも積める詳細画面なので、`detailRoutes` から全タブのグラフに登録する。
 */
internal fun NavGraphBuilder.fanartRoutes(navController: NavHostController) {
    val open: (String) -> Unit = { navController.navigate(NavRoutes.FanartDetail.createRoute(it)) }
    composable(NavRoutes.FanartList.ROUTE) { entry ->
        val kind = entry.arguments?.getString("kind") ?: return@composable
        val value = entry.arguments?.getString("value") ?: return@composable
        val title = entry.arguments?.getString("title") ?: "ファンアート"
        val scope = FanartScope.of(kind, value) ?: return@composable
        FanartListView(
            target = FanartListTarget(scope, title),
            onBack = { navController.popBackStack() },
            onFanartClick = open
        )
    }
    composable(NavRoutes.FanartDetail.ROUTE) { entry ->
        val id = entry.arguments?.getString("fanartId") ?: return@composable
        FanartDetailView(
            fanartId = id,
            onBack = { navController.popBackStack() },
            onArtistClick = { navController.navigate(NavRoutes.FanartArtist.createRoute(it)) },
            onIdolClick = { navController.navigate(NavRoutes.IdolDetail.createRoute(it)) },
            onSongClick = { navController.navigate(NavRoutes.SongDetail.createRoute(it)) },
            onShowClick = { navController.navigate(NavRoutes.Setlist.createRoute(it)) }
        )
    }
    composable(NavRoutes.FanartArtist.ROUTE) { entry ->
        val id = entry.arguments?.getString("artistId") ?: return@composable
        FanartArtistView(artistId = id, onBack = { navController.popBackStack() }, onFanartClick = open)
    }
    composable(NavRoutes.MyFanart.route) {
        MyFanartView(onBack = { navController.popBackStack() }, onFanartClick = open)
    }
}
