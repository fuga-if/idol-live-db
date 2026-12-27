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
import androidx.compose.material.icons.filled.BarChart
import androidx.compose.material.icons.filled.ConfirmationNumber
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.filled.HowToVote
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.SportsEsports
import androidx.compose.material.icons.outlined.FavoriteBorder
import androidx.compose.material.icons.outlined.Settings
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.ui.components.launchSignIn
import com.fugaif.imaslivedb.ui.designsystem.ImasConfirmDestructive
import com.fugaif.imaslivedb.ui.designsystem.ImasMeAvatar
import com.fugaif.imaslivedb.ui.designsystem.ImasNavRow
import com.fugaif.imaslivedb.ui.designsystem.ImasSideMenuHeader
import com.fugaif.imaslivedb.ui.designsystem.ImasRowDivider
import com.fugaif.imaslivedb.ui.theme.DS

/** 横メニューから開く画面 (iOS `SideMenuDestination`)。 */
enum class SideMenuDestination { ME, SETTINGS, OSHI, PRODUCER_CARD, GACHA, HELP, POLLS, NOTES, PLAY, RECORDS, RESEARCH }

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
        IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = L10n.Common.actionBack.resolve()) }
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
    var confirmLogout by remember { mutableStateOf(false) }

    if (auth.isSignedIn) {
        ImasSideMenuHeader(
            monogram = auth.avatarMonogram,
            imageUrl = auth.avatarUrl,
            title = auth.displayName?.takeIf { it.isNotBlank() } ?: L10n.Mypage.accountNoName.resolve(),
            subtitle = auth.writerHandle?.let { "@$it" }
        ) { SideMenuController.go(SideMenuDestination.ME) }
    } else {
        ImasSideMenuHeader(
            monogram = null,
            title = L10n.Mypage.accountSignedOut.resolve(),
            subtitle = L10n.Mypage.accountSignedOutNoteVote.resolve()
        ) {
            SideMenuController.isOpen = false
            authService.launchSignIn(context)
        }
    }
    // 右に薄く添える数 (担当の人数・参加ライブ数)。プロデュースと同じ集計。
    val produce: com.fugaif.imaslivedb.ui.produce.ProduceViewModel = androidx.lifecycle.viewmodel.compose.viewModel()
    val records by produce.uiState.collectAsState()
    val gachaRepo = remember { AppModule.from(context).gachaRepository }
    val gacha by gachaRepo.points.collectAsState()
    // 開くたびに数え直す (メニューを開いている間だけここが画面にある)。
    androidx.compose.runtime.LaunchedEffect(Unit) { produce.refreshRecords() }
    androidx.compose.runtime.LaunchedEffect(Unit) { if (auth.isSignedIn) gachaRepo.refreshEntry() }
    Column(Modifier.weight(1f).fillMaxWidth().verticalScroll(rememberScrollState()).padding(vertical = DS.Space.gap)) {
        ImasNavRow(
            title = L10n.Mypage.oshiTitle.resolve(), icon = Icons.Outlined.FavoriteBorder, showsChevron = false,
            value = records.pickedIdols.size.takeIf { it > 0 }?.toString()
        ) { SideMenuController.go(SideMenuDestination.OSHI) }
        ImasNavRow(title = L10n.Mypage.menuCard.resolve(), icon = Icons.Filled.Badge, showsChevron = false) { SideMenuController.go(SideMenuDestination.PRODUCER_CARD) }
        // 称号ガチャ。今日の無料が残っていれば右にそう書き、使った後は持っている pt。
        val free = gacha?.dailyFree == true
        ImasNavRow(
            title = L10n.Gacha.title.resolve(), icon = Icons.Filled.ConfirmationNumber, showsChevron = false,
            value = if (free) L10n.Gacha.entryFree.resolve() else gacha?.let { "${it.balance}pt" },
            valueColor = if (free) DS.stamp else DS.ink2
        ) { SideMenuController.go(SideMenuDestination.GACHA) }
        ImasRowDivider(inset = DS.Space.rowH)
        // お題は 1 行で一覧を直に開く。区分 (遊ぶ・記録・しらべる) は押すとその区分の一覧の画面 (タブとは別)。
        ImasNavRow(title = L10n.Mypage.menuPolls.resolve(), icon = Icons.Filled.HowToVote, showsChevron = false) { SideMenuController.go(SideMenuDestination.POLLS) }
        ImasNavRow(title = L10n.Mypage.menuNotes.resolve(), icon = Icons.Filled.Edit, showsChevron = false) { SideMenuController.go(SideMenuDestination.NOTES) }
        ImasNavRow(title = L10n.Mypage.menuPlay.resolve(), icon = Icons.Filled.SportsEsports, showsChevron = false) { SideMenuController.go(SideMenuDestination.PLAY) }
        ImasNavRow(
            title = L10n.Mypage.menuRecords.resolve(), icon = Icons.Filled.BarChart, showsChevron = false,
            value = records.attendedCount.takeIf { it > 0 }?.let { L10n.Mypage.menuAttendedCount(count = it).resolve() }
        ) { SideMenuController.go(SideMenuDestination.RECORDS) }
        ImasNavRow(title = L10n.Mypage.menuResearch.resolve(), icon = Icons.Filled.Search, showsChevron = false) { SideMenuController.go(SideMenuDestination.RESEARCH) }
    }
    ImasRowDivider()
    Column(Modifier.fillMaxWidth().padding(vertical = DS.Space.gap)) {
        ImasNavRow(title = L10n.Mypage.settings.resolve(), icon = Icons.Outlined.Settings, showsChevron = false) { SideMenuController.go(SideMenuDestination.SETTINGS) }
        ImasNavRow(title = L10n.Mypage.howToTitle.resolve(), icon = Icons.AutoMirrored.Outlined.HelpOutline, showsChevron = false) { SideMenuController.go(SideMenuDestination.HELP) }
        if (auth.isSignedIn) {
            ImasNavRow(title = L10n.Mypage.accountLogout.resolve(), icon = Icons.AutoMirrored.Filled.Logout, showsChevron = false) { confirmLogout = true }
        } else {
            ImasNavRow(title = L10n.Mypage.accountMethod.resolve(), icon = Icons.AutoMirrored.Filled.Login, showsChevron = false) {
                SideMenuController.isOpen = false
                authService.launchSignIn(context)
            }
        }
    }
    ImasConfirmDestructive(
        title = L10n.Mypage.accountLogoutConfirm.resolve(),
        isPresented = confirmLogout,
        onDismiss = { confirmLogout = false },
        actionTitle = L10n.Mypage.accountLogout.resolve(),
        onConfirm = {
            SideMenuController.isOpen = false
            authService.signOut()
        }
    )
}
