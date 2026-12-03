package com.fugaif.imaslivedb.ui.settings

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.automirrored.filled.Login
import androidx.compose.material.icons.automirrored.filled.Logout
import androidx.compose.material.icons.automirrored.outlined.HelpOutline
import androidx.compose.material.icons.filled.Badge
import androidx.compose.material.icons.filled.Inbox
import androidx.compose.material.icons.outlined.AccountCircle
import androidx.compose.material.icons.outlined.FavoriteBorder
import androidx.compose.material.icons.outlined.Settings
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.ui.components.signInWithFeedback
import com.fugaif.imaslivedb.ui.designsystem.ImasConfirmDestructive
import com.fugaif.imaslivedb.ui.designsystem.ImasMeAvatar
import com.fugaif.imaslivedb.ui.designsystem.ImasNavRow
import com.fugaif.imaslivedb.ui.designsystem.ImasSideMenuHeader
import com.fugaif.imaslivedb.ui.designsystem.ImasRowDivider
import com.fugaif.imaslivedb.ui.theme.DS
import kotlinx.coroutines.launch

/** 横メニューから開く画面 (iOS `SideMenuDestination`)。 */
enum class SideMenuDestination { ME, SETTINGS, PRODUCER_CARD, CARD_CASE, HELP }

/** 横メニューの開閉と、開く行き先 (アプリのルートが見て出す)。iOS `SideMenuState`。 */
object SideMenuController {
    var isOpen by mutableStateOf(false)
    var destination by mutableStateOf<SideMenuDestination?>(null)

    fun open() {
        isOpen = true
    }

    fun go(dest: SideMenuDestination) {
        isOpen = false
        destination = dest
    }
}

/** タブのルートの左上の自分のアイコン。押すと横メニュー (iOS `MeToolbarButton`)。 */
@Composable
fun MeTopBarButton() {
    val context = LocalContext.current
    val auth by AppModule.from(context).authService.state.collectAsState()
    IconButton(onClick = SideMenuController::open) {
        ImasMeAvatar(monogram = auth.avatarMonogram, imageUrl = auth.avatarUrl, size = 30.dp)
    }
}

/** 戻る先があれば「戻る」、無ければ (タブのルート) 自分のアイコン。 */
@Composable
fun BackOrMeButton(onBack: (() -> Unit)?) {
    if (onBack != null) {
        IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "戻る") }
    } else {
        MeTopBarButton()
    }
}

/** 横メニューの中身 (iOS `SideMenuView`)。上に自分、真ん中に自分の入口、下に 設定・使い方・ログイン/ログアウト。 */
@Composable
fun ColumnScope.SideMenuContent() {
    val context = LocalContext.current
    val authService = remember { AppModule.from(context).authService }
    val auth by authService.state.collectAsState()
    val scope = rememberCoroutineScope()
    var confirmLogout by remember { mutableStateOf(false) }

    if (auth.isSignedIn) {
        ImasSideMenuHeader(
            monogram = auth.avatarMonogram,
            imageUrl = auth.avatarUrl,
            title = auth.displayName?.takeIf { it.isNotBlank() } ?: "ユーザー",
            subtitle = auth.writerHandle?.let { "@$it" }
        ) { SideMenuController.go(SideMenuDestination.ME) }
    } else {
        ImasSideMenuHeader(
            monogram = null,
            title = "ログインしていません",
            subtitle = "ログインすると編集・投票ができます"
        ) {
            SideMenuController.isOpen = false
            scope.launch { authService.signInWithFeedback(context) }
        }
    }
    Column(Modifier.weight(1f).fillMaxWidth().verticalScroll(rememberScrollState()).padding(vertical = DS.Space.gap)) {
        ImasNavRow(title = "自分", icon = Icons.Outlined.AccountCircle, showsChevron = false) { SideMenuController.go(SideMenuDestination.ME) }
        ImasNavRow(title = "担当アイドル", icon = Icons.Outlined.FavoriteBorder, showsChevron = false) { SideMenuController.go(SideMenuDestination.ME) }
        ImasNavRow(title = "P名刺", icon = Icons.Filled.Badge, showsChevron = false) { SideMenuController.go(SideMenuDestination.PRODUCER_CARD) }
        ImasNavRow(title = "名刺入れ", icon = Icons.Filled.Inbox, showsChevron = false) { SideMenuController.go(SideMenuDestination.CARD_CASE) }
    }
    ImasRowDivider()
    Column(Modifier.fillMaxWidth().padding(vertical = DS.Space.gap)) {
        ImasNavRow(title = "設定", icon = Icons.Outlined.Settings, showsChevron = false) { SideMenuController.go(SideMenuDestination.SETTINGS) }
        ImasNavRow(title = "使い方", icon = Icons.AutoMirrored.Outlined.HelpOutline, showsChevron = false) { SideMenuController.go(SideMenuDestination.HELP) }
        if (auth.isSignedIn) {
            ImasNavRow(title = "ログアウト", icon = Icons.AutoMirrored.Filled.Logout, showsChevron = false) { confirmLogout = true }
        } else {
            ImasNavRow(title = "ログイン", icon = Icons.AutoMirrored.Filled.Login, showsChevron = false) {
                SideMenuController.isOpen = false
                scope.launch { authService.signInWithFeedback(context) }
            }
        }
    }
    ImasConfirmDestructive(
        title = "ログアウトしますか？",
        isPresented = confirmLogout,
        onDismiss = { confirmLogout = false },
        actionTitle = "ログアウト",
        onConfirm = {
            SideMenuController.isOpen = false
            authService.signOut()
        }
    )
}
