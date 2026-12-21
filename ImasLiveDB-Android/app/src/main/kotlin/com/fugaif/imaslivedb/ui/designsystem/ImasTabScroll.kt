package com.fugaif.imaslivedb.ui.designsystem

import androidx.compose.foundation.ScrollState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.positionInParent

/**
 * タブを替えたとき、前のタブのスクロール位置のまま次のタブの途中が出ないようにする (iOS `imasTracksScrolledPast`)。
 * タブの見出しが上へ流れていれば、見出しまで戻す (流れていなければ動かさない)。
 *
 * 返す Modifier をタブの見出しに付ける。見出しはスクロールする Column の直下に置くこと (位置を親から測る)。
 */
@Composable
fun imasResetScrollOnTabChange(scroll: ScrollState, tab: Any, startsAtTabs: Boolean = false): Modifier {
    var tabsY by remember { mutableIntStateOf(0) }
    LaunchedEffect(tab) {
        if (scroll.value > tabsY) scroll.scrollTo(tabsY)
    }
    // タブを指定して開いた画面 (コールガイドの一覧 → 曲の歌詞) は、タブの中身から見せる。
    // 中身が届いて送れる長さになってから 1 回だけ送る。
    var didStart by remember { mutableStateOf(!startsAtTabs) }
    LaunchedEffect(tabsY, scroll.maxValue) {
        if (!didStart && tabsY > 0 && scroll.maxValue >= tabsY) {
            didStart = true
            scroll.scrollTo(tabsY)
        }
    }
    return Modifier.onGloballyPositioned { tabsY = it.positionInParent().y.toInt() }
}
