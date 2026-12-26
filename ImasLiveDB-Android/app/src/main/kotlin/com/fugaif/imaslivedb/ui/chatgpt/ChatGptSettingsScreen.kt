package com.fugaif.imaslivedb.ui.chatgpt

import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.Logout
import androidx.compose.material.icons.automirrored.filled.OpenInNew
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.AccountCircle
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.GraphicEq
import androidx.compose.material.icons.filled.Group
import androidx.compose.material.icons.filled.Lock
import androidx.compose.material.icons.filled.Memory
import androidx.compose.material.icons.filled.Paid
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.Verified
import androidx.compose.material.icons.filled.Warning
import androidx.compose.material.icons.automirrored.filled.Login
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.material.icons.outlined.ChatBubbleOutline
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
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.designsystem.ImasActionRow
import com.fugaif.imaslivedb.ui.designsystem.ImasActionRowKind
import com.fugaif.imaslivedb.ui.designsystem.ImasButton
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonSize
import com.fugaif.imaslivedb.ui.designsystem.ImasChoiceDialog
import com.fugaif.imaslivedb.ui.designsystem.ImasErrorAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasFormBackdrop
import com.fugaif.imaslivedb.ui.designsystem.ImasIconTileTone
import com.fugaif.imaslivedb.ui.designsystem.ImasListSection
import com.fugaif.imaslivedb.ui.designsystem.ImasMenuRow
import com.fugaif.imaslivedb.ui.designsystem.ImasNavRow
import com.fugaif.imaslivedb.ui.designsystem.ImasPoint
import com.fugaif.imaslivedb.ui.designsystem.ImasPointList
import com.fugaif.imaslivedb.ui.designsystem.ImasRow
import com.fugaif.imaslivedb.ui.designsystem.ImasRowLeading
import com.fugaif.imaslivedb.ui.theme.AppPreferences
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasText
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import kotlinx.coroutines.launch
import uniffi.imas_core.ChatGptSignInIntent
import uniffi.imas_core.chatTabOffer
import uniffi.imas_core.tabBarKeysWithChat
import uniffi.imas_core.naturalSearchExamples
import uniffi.imas_core.naturalSearchPickModel

private const val USAGE_URL = "https://chatgpt.com/#settings"

/** 設定の「ChatGPT」の行。状態を出して、案内の画面へ進む。iOS `ChatGPTSettingsRow`。 */
@Composable
fun ChatGptSettingsRow(onOpen: () -> Unit) {
    val state by AppModule.from(LocalContext.current).chatGptPlanService.state.collectAsState()
    ImasNavRow(
        title = if (state.isSignedIn) state.registration?.email ?: "ChatGPT" else L10n.Assistant.connectTitle.resolve(),
        subtitle = if (state.isSignedIn) L10n.Assistant.connectRowOn.resolve() else L10n.Assistant.connectRowOff.resolve(),
        icon = Icons.Filled.Search,
        value = if (state.isSignedIn) L10n.Assistant.connectConnected.resolve() else null,
        showsChevron = false,
        onClick = onOpen,
    )
}

/**
 * ChatGPT 連携の案内と状態。iOS `ChatGPTSettingsView`。
 *
 * 推論は利用者の ChatGPT プランで回る (このアプリからの請求は無い)。使えるのは ChatGPT Plus / Pro のアカウントだけで、
 * プラン外は推論時に ChatGPT 側で弾かれる。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ChatGptSettingsScreen(onBack: () -> Unit) {
    val context = LocalContext.current
    val service = remember { AppModule.from(context).chatGptPlanService }
    val state by service.state.collectAsState()
    var searchQuery by remember { mutableStateOf<String?>(null) }
    var assistantOpen by remember { mutableStateOf(false) }

    LaunchedEffect(state.tokens?.accessToken) { runCatching { service.loadModelsIfNeeded() } }

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text("ChatGPT") },
                navigationIcon = {
                    IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = L10n.Common.actionBack.resolve()) }
                }
            )
        }
    ) { padding ->
        ImasFormBackdrop(Modifier.fillMaxSize().padding(padding)) {
            Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(bottom = DS.Space.section)) {
                if (state.isSignedIn) ConnectedSections(onExample = { searchQuery = it }, onOpenAssistant = { assistantOpen = true }) else SetupSections()
            }
        }
    }
    ImasErrorAlert(message = state.signInError, onDismiss = service::clearSignInError, title = L10n.Assistant.connectFailed.resolve())
    searchQuery?.let { query ->
        NaturalSearchSheet(
            initialQuery = query,
            onDismiss = { searchQuery = null },
            // 設定の画面 (全画面) が本体の上にあるので、先に畳んでから詳細を開く。
            onOpen = { kind, id -> onBack(); NaturalSearchOpen.request(kind, id) },
        )
    }
    if (assistantOpen) {
        AssistantSheet(
            initialOrder = "",
            onDismiss = { assistantOpen = false },
            onOpen = { kind, id -> onBack(); NaturalSearchOpen.request(kind, id) },
            onOpenScreen = { screen -> onBack(); AssistantScreenOpen.request(screen) },
        )
    }
}

@Composable
private fun ConnectedSections(onExample: (String) -> Unit, onOpenAssistant: () -> Unit) {
    val context = LocalContext.current
    val service = remember { AppModule.from(context).chatGptPlanService }
    val state by service.state.collectAsState()
    val scope = rememberCoroutineScope()
    var signOutNote by remember { mutableStateOf<String?>(null) }
    var confirmSignOut by remember { mutableStateOf(false) }
    var savedModel by remember { mutableStateOf(service.savedModel) }
    var offersChatTab by remember { mutableStateOf(false) }
    // タブバーの並び (設定の「タブバー」と同じ保存先)。入れ替えられる枠・空きの有無はコアが決める。
    val chatTab = chatTabOffer(lyricsAvailable = com.fugaif.imaslivedb.data.lyrics.LyricsFeature.isAvailable, tabKeys = AppPreferences.tabBarKeys)

    // つないだ瞬間 (許可されていない → 使える) に 1 回、まだ入っていなければ訊く (勝手には入れ替えない)。
    var wasUsable by remember { mutableStateOf(state.canUsePlan) }
    LaunchedEffect(state.canUsePlan) {
        if (!wasUsable && state.canUsePlan && !chatTab.alreadyIn) offersChatTab = true
        wasUsable = state.canUsePlan
    }

    ImasListSection("ChatGPT", footer = signOutNote) {
        ImasRow(
            title = state.registration?.email ?: L10n.Assistant.connectAccount.resolve(),
            subtitle = if (state.canUsePlan) L10n.Assistant.connectConnected.resolve() else L10n.Assistant.connectPlanDenied.resolve(),
            leading = ImasRowLeading.Icon(
                if (state.canUsePlan) Icons.Filled.Verified else Icons.Filled.Warning,
                tone = ImasIconTileTone.SOLID,
            ),
            titleRole = ImasTextRole.ROW_LABEL,
        )
        if (!state.canUsePlan) {
            ImasActionRow(
                title = L10n.Assistant.connectAllowPlan.resolve(),
                onClick = { service.startSignIn(context, ChatGptSignInIntent.ENABLE_PLAN) },
                icon = Icons.Filled.Verified,
                isLoading = state.isSigningIn,
            )
            if (state.isSigningIn) {
                ImasActionRow(title = L10n.Assistant.connectCancelSignIn.resolve(), onClick = service::cancelSignIn, icon = Icons.Filled.Close)
            }
        } else if (state.models.size > 1) {
            val slugs = state.models.map { it.slug }
            ImasMenuRow(
                title = L10n.Assistant.connectModel.resolve(),
                options = slugs,
                selection = naturalSearchPickModel(slugs, savedModel) ?: "",
                onSelect = { service.savedModel = it; savedModel = it },
                label = { slug -> state.models.firstOrNull { it.slug == slug }?.label ?: slug },
                icon = Icons.Filled.Memory,
            )
        }
    }
    if (state.canUsePlan) {
        ImasListSection(
            L10n.Assistant.searchTitle.resolve(),
            footer = L10n.Assistant.searchFooterMenu.resolve(),
        ) {
            remember { naturalSearchExamples() }.forEach { example ->
                ImasNavRow(title = example, icon = Icons.Filled.Search, iconTone = ImasIconTileTone.NEUTRAL, onClick = { onExample(example) })
            }
        }
    }
    if (state.canUsePlan) {
        ImasListSection(
            L10n.Nav.destinationChat.resolve(),
            footer = L10n.Assistant.chatFooter.resolve(),
        ) {
            ImasNavRow(
                title = L10n.Assistant.chatOpen.resolve(),
                icon = Icons.Outlined.ChatBubbleOutline,
                iconTone = ImasIconTileTone.NEUTRAL,
                onClick = onOpenAssistant,
            )
            if (!chatTab.alreadyIn) {
                ImasActionRow(
                    title = L10n.Assistant.tabAdd.resolve(),
                    onClick = { offersChatTab = true },
                    icon = Icons.Outlined.ChatBubbleOutline,
                )
            }
        }
    }
    ImasChoiceDialog(
        title = L10n.Assistant.tabConfirmTitle.resolve(),
        isPresented = offersChatTab,
        options = buildList {
            if (chatTab.hasRoom) add("" to L10n.Assistant.tabAddEmpty.resolve())
            chatTab.replaceable.forEach { add(it.analyticsKey to L10n.Assistant.tabReplace(tab = it.label).resolve()) }
        },
        onPick = { key ->
            AppPreferences.setTabBarKeys(
                tabBarKeysWithChat(lyricsAvailable = com.fugaif.imaslivedb.data.lyrics.LyricsFeature.isAvailable, tabKeys = AppPreferences.tabBarKeys, replaceKey = key.ifEmpty { null })
            )
        },
        onDismiss = { offersChatTab = false },
        message = L10n.Assistant.tabConfirmMessage.resolve(),
        dismissTitle = L10n.Assistant.tabSkip.resolve(),
    )
    ImasListSection(footer = L10n.Assistant.connectUsageFooter.resolve()) {
        ImasNavRow(
            title = L10n.Assistant.connectOpenSettings.resolve(),
            icon = Icons.AutoMirrored.Filled.OpenInNew,
            showsChevron = false,
            onClick = { context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(USAGE_URL))) },
        )
        ImasActionRow(
            title = L10n.Assistant.connectDisconnect.resolve(),
            onClick = { confirmSignOut = true },
            icon = Icons.AutoMirrored.Filled.Logout,
            kind = ImasActionRowKind.DESTRUCTIVE,
        )
    }
    ImasChoiceDialog(
        title = L10n.Assistant.connectDisconnectConfirm.resolve(),
        isPresented = confirmSignOut,
        options = listOf("signout" to L10n.Assistant.connectDisconnectAction.resolve()),
        onPick = {
            scope.launch {
                val revoked = service.signOut()
                signOutNote = if (revoked) null else L10n.Assistant.connectRevokeUnknown.text()
            }
        },
        onDismiss = { confirmSignOut = false },
        dismissTitle = L10n.Assistant.stop.resolve(),
    )
}

@Composable
private fun SetupSections() {
    val context = LocalContext.current
    val service = remember { AppModule.from(context).chatGptPlanService }
    val state by service.state.collectAsState()
    ImasListSection {
        ImasText(
            L10n.Assistant.connectLead.resolve(),
            role = ImasTextRole.BODY,
            modifier = Modifier.padding(horizontal = DS.Space.rowH, vertical = DS.Space.gap),
        )
    }
    ImasListSection(L10n.Assistant.connectSection.resolve(), footer = L10n.Assistant.connectSectionFooter.resolve()) {
        ImasPointList(
            points = listOf(
                ImasPoint(Icons.Filled.GraphicEq, L10n.Assistant.connectPointDj.resolve()),
                ImasPoint(Icons.Filled.AccountCircle, L10n.Assistant.connectPointPlan.resolve()),
                ImasPoint(Icons.Filled.Paid, L10n.Assistant.connectPointPrice.resolve()),
                ImasPoint(Icons.Filled.Lock, L10n.Assistant.connectPointPrivacy.resolve()),
            ),
            modifier = Modifier.padding(horizontal = DS.Space.rowH, vertical = DS.Space.gap),
        )
        ImasButton(
            title = L10n.Assistant.connectSignIn.resolve(),
            onClick = { service.startSignIn(context, ChatGptSignInIntent.SIGN_IN) },
            modifier = Modifier.padding(horizontal = DS.Space.rowH, vertical = DS.Space.gap),
            icon = Icons.AutoMirrored.Filled.Login,
            size = ImasButtonSize.LARGE,
            isLoading = state.isSigningIn,
        )
        if (state.isSigningIn) {
            ImasActionRow(title = L10n.Assistant.connectCancelSignIn.resolve(), onClick = service::cancelSignIn, icon = Icons.Filled.Close)
        } else if (state.registration != null) {
            ImasActionRow(
                title = L10n.Assistant.connectOtherAccount.resolve(),
                onClick = { service.startSignIn(context, ChatGptSignInIntent.NEW_ACCOUNT) },
                icon = Icons.Filled.Group,
            )
        }
    }
}
