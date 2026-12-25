package com.fugaif.imaslivedb.ui.settings

import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.automirrored.filled.Logout
import androidx.compose.material.icons.automirrored.filled.OpenInNew
import androidx.compose.material.icons.automirrored.filled.PlaylistAdd
import androidx.compose.material.icons.automirrored.filled.QueueMusic
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.ContentCopy
import androidx.compose.material.icons.filled.Image
import androidx.compose.material.icons.filled.Language
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.automirrored.filled.Login
import androidx.compose.material.icons.filled.Verified
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.style.TextOverflow
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.player.RoutedLyricsPlayback
import com.fugaif.imaslivedb.ui.designsystem.ImasActionRow
import com.fugaif.imaslivedb.ui.designsystem.ImasActionRowKind
import com.fugaif.imaslivedb.ui.designsystem.ImasButton
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonRole
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonSize
import com.fugaif.imaslivedb.ui.designsystem.ImasChoiceDialog
import com.fugaif.imaslivedb.ui.designsystem.ImasCopyField
import com.fugaif.imaslivedb.ui.designsystem.ImasErrorAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasFormBackdrop
import com.fugaif.imaslivedb.ui.designsystem.ImasIconTileTone
import com.fugaif.imaslivedb.ui.designsystem.ImasListSection
import com.fugaif.imaslivedb.ui.designsystem.ImasMenuRow
import com.fugaif.imaslivedb.ui.designsystem.ImasNotice
import com.fugaif.imaslivedb.ui.designsystem.ImasNoticeKind
import com.fugaif.imaslivedb.ui.designsystem.ImasNavRow
import com.fugaif.imaslivedb.ui.designsystem.ImasNote
import com.fugaif.imaslivedb.ui.designsystem.ImasPoint
import com.fugaif.imaslivedb.ui.designsystem.ImasPointList
import com.fugaif.imaslivedb.ui.designsystem.ImasRow
import com.fugaif.imaslivedb.ui.designsystem.ImasRowLeading
import com.fugaif.imaslivedb.ui.designsystem.ImasStep
import com.fugaif.imaslivedb.ui.designsystem.ImasStepList
import com.fugaif.imaslivedb.ui.designsystem.ImasTextFieldRow
import com.fugaif.imaslivedb.ui.designsystem.ImasValueRow
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasText
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import uniffi.imas_core.FullPlaybackService
import uniffi.imas_core.fullPlaybackOptions
import uniffi.imas_core.spotifyCheckClientId
import uniffi.imas_core.SpotifyGuidePlatform
import uniffi.imas_core.spotifySetupGuide

/** 設定の「Spotify」の行。状態を出して、案内の画面へ進む。iOS `SpotifySettingsRow`。 */
@Composable
fun SpotifySettingsRow(onOpen: () -> Unit) {
    val state by AppModule.from(LocalContext.current).spotifyService.state.collectAsState()
    ImasNavRow(
        title = if (state.isConnected) state.accountName ?: "Spotify" else L10n.Mypage.spotifyConnect.resolve(),
        subtitle = if (state.isConnected) L10n.Mypage.spotifyConnectedNote.resolve()
        else L10n.Mypage.spotifyConnectNote.resolve(),
        icon = Icons.AutoMirrored.Filled.QueueMusic,
        value = if (state.isConnected) L10n.Mypage.spotifyConnected.resolve() else null,
        onClick = onOpen,
    )
}

/**
 * Spotify 連携の案内と状態。iOS `SpotifySettingsView`。手順・貼る値・注意の文言はコア (`spotifySetupGuide`)。
 *
 * 連携していなければ、上から順にやれば終わるように「アプリを作る手順 → Client ID → ログイン」と並べる。
 * 手順の中で要る操作 (アプリを作る画面を開く・Redirect URI を写す) はその手順の真下に置く。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SpotifySettingsScreen(onBack: () -> Unit) {
    var showsHowTo by remember { mutableStateOf(false) }
    if (showsHowTo) {
        SpotifyHowToScreen(onBack = { showsHowTo = false })
        return
    }
    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text("Spotify") },
                navigationIcon = {
                    IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = L10n.Common.actionBack.resolve()) }
                }
            )
        }
    ) { padding ->
        ImasFormBackdrop(Modifier.fillMaxSize().padding(padding)) {
            Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(bottom = DS.Space.section)) {
                SpotifySettingsContent(onOpenHowTo = { showsHowTo = true })
            }
        }
    }
}

/**
 * 設定の画面と書き出しのシートで同じ中身。
 *
 * @param onOpenHowTo 図つきの手順へ進む。null なら入口を出さない (シートの中から画面を積まない)。
 */
@Composable
fun SpotifySettingsContent(onOpenHowTo: (() -> Unit)? = null) {
    val service = AppModule.from(LocalContext.current).spotifyService
    val state by service.state.collectAsState()
    if (state.isConnected) ConnectedSections() else SetupSections(onOpenHowTo)
    ImasErrorAlert(message = state.signInError, onDismiss = service::clearSignInError, title = L10n.Mypage.spotifySignInFailed.resolve())
}

@Composable
private fun ConnectedSections() {
    val service = AppModule.from(LocalContext.current).spotifyService
    val state by service.state.collectAsState()
    var confirmSignOut by remember { mutableStateOf(false) }
    ImasListSection("Spotify") {
        ImasRow(
            title = state.accountName ?: L10n.Mypage.spotifyAccount.resolve(),
            subtitle = L10n.Mypage.spotifyConnected.resolve(),
            leading = ImasRowLeading.Icon(Icons.Filled.Verified, tone = ImasIconTileTone.SOLID),
            titleRole = ImasTextRole.ROW_LABEL,
        )
        state.clientId?.let { ImasValueRow(key = "Client ID", value = masked(it), monospaced = true) }
    }
    PlaybackSection()
    ImasListSection(L10n.Mypage.spotifyFeatures.resolve()) {
        ImasPointList(
            points = listOf(
                ImasPoint(Icons.AutoMirrored.Filled.QueueMusic, L10n.Mypage.spotifyFeatureSetlistMenu.resolve()),
                ImasPoint(Icons.AutoMirrored.Filled.PlaylistAdd, L10n.Mypage.spotifyFeatureExport.resolve()),
                ImasPoint(Icons.Filled.PlayArrow, L10n.Mypage.spotifyFeaturePlay.resolve()),
                ImasPoint(Icons.AutoMirrored.Filled.OpenInNew, L10n.Mypage.spotifyFeatureOpenMenu.resolve()),
            ),
            modifier = Modifier.padding(horizontal = DS.Space.rowH, vertical = DS.Space.gap),
        )
    }
    ImasListSection(footer = L10n.Mypage.spotifyDisconnectNote.resolve()) {
        ImasActionRow(
            title = L10n.Mypage.spotifyDisconnect.resolve(),
            onClick = { confirmSignOut = true },
            icon = Icons.AutoMirrored.Filled.Logout,
            kind = ImasActionRowKind.DESTRUCTIVE,
        )
    }
    ImasChoiceDialog(
        title = L10n.Mypage.spotifyDisconnectTitle.resolve(),
        isPresented = confirmSignOut,
        options = listOf("keep" to L10n.Mypage.spotifyDisconnectConfirm.resolve(), "forget" to L10n.Mypage.spotifyDisconnectForget.resolve()),
        onPick = { if (it == "keep") service.signOut() else service.forgetClientId() },
        onDismiss = { confirmSignOut = false },
        dismissTitle = L10n.Mypage.stop.resolve(),
    )
}

/** フル尺をどちらで鳴らすか。鳴らす許可の無いログイン (プレイリストだけの頃) なら、ログインし直しを促す。iOS と対。 */
@Composable
private fun PlaybackSection() {
    val context = LocalContext.current
    val service = AppModule.from(context).spotifyService
    val playback = AppModule.from(context).lyricsPlayback as? RoutedLyricsPlayback
    val state by service.state.collectAsState()
    if (state.canControlPlayback) {
        val options = remember { fullPlaybackOptions() }
        ImasListSection(
            L10n.Mypage.spotifyFullPlayback.resolve(),
            footer = L10n.Mypage.spotifyFullPlaybackNote.resolve(),
        ) {
            ImasMenuRow(
                title = L10n.Mypage.spotifyFullPlaybackService.resolve(),
                options = options.map { it.service },
                selection = playback?.currentService() ?: state.fullPlaybackPreference ?: FullPlaybackService.SPOTIFY,
                onSelect = service::setFullPlaybackPreference,
                label = { s -> options.first { it.service == s }.label },
                icon = Icons.Filled.PlayArrow,
            )
        }
    } else {
        ImasListSection(L10n.Mypage.spotifyFullPlayback.resolve()) {
            ImasNotice(
                kind = ImasNoticeKind.INFO,
                title = L10n.Mypage.spotifySignInAgainTitle.resolve(),
                message = L10n.Mypage.spotifySignInAgainNote.resolve(),
                modifier = Modifier.padding(horizontal = DS.Space.rowH, vertical = DS.Space.gap),
            )
            state.clientId?.let { clientId ->
                ImasActionRow(
                    title = L10n.Mypage.spotifySignInAgain.resolve(),
                    onClick = { service.startSignIn(context, clientId) },
                    icon = Icons.AutoMirrored.Filled.Login,
                    isLoading = state.isSigningIn,
                )
            }
        }
    }
}

@Composable
private fun SetupSections(onOpenHowTo: (() -> Unit)?) {
    val context = LocalContext.current
    val service = AppModule.from(context).spotifyService
    val state by service.state.collectAsState()
    val guide = remember { spotifySetupGuide(SpotifyGuidePlatform.ANDROID) }
    var clientIdInput by remember { mutableStateOf(state.clientId ?: "") }
    val check = spotifyCheckClientId(clientIdInput)

    ImasListSection {
        ImasText(guide.lead, role = ImasTextRole.BODY, modifier = Modifier.padding(horizontal = DS.Space.rowH, vertical = DS.Space.gap))
    }
    ImasListSection(L10n.Mypage.spotifyCreateApp.resolve()) {
        ImasStepList(
            steps = guide.steps.mapIndexed { index, step ->
                when (index) {
                    0 -> ImasStep(step.title, step.detail) {
                        ImasButton(
                            title = L10n.Mypage.spotifyOpenCreateApp.resolve(),
                            onClick = { context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(guide.createAppUrl))) },
                            icon = Icons.Filled.Language,
                            role = ImasButtonRole.SECONDARY,
                            size = ImasButtonSize.SMALL,
                        )
                    }
                    else -> if (step.values.isEmpty()) {
                        ImasStep(step.title, step.detail)
                    } else {
                        ImasStep(step.title, step.detail) {
                            Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
                                step.values.forEach { ImasCopyField(it.label, it.value) }
                            }
                        }
                    }
                }
            },
            modifier = Modifier.padding(horizontal = DS.Space.rowH, vertical = DS.Space.gapLoose),
        )
        if (onOpenHowTo != null) {
            ImasNavRow(
                title = L10n.Mypage.spotifyHowTo.resolve(),
                subtitle = L10n.Mypage.spotifyHowToNote.resolve(),
                icon = Icons.Filled.Image,
                onClick = onOpenHowTo,
            )
        }
    }
    ImasListSection("Client ID", footer = guide.notes.joinToString("\n")) {
        ImasTextFieldRow(
            title = "Client ID",
            text = clientIdInput,
            onTextChange = { clientIdInput = it },
            prompt = L10n.Mypage.spotifyClientIdPrompt.resolve(),
            error = check.problem,
        )
        ImasButton(
            title = L10n.Mypage.spotifySignIn.resolve(),
            onClick = { check.normalized?.let { service.startSignIn(context, it) } },
            modifier = Modifier.padding(horizontal = DS.Space.rowH, vertical = DS.Space.gap),
            icon = Icons.AutoMirrored.Filled.Login,
            size = ImasButtonSize.LARGE,
            isLoading = state.isSigningIn,
            enabled = check.normalized != null,
        )
    }
    ImasListSection(L10n.Mypage.spotifyTrouble.resolve()) {
        Column(
            Modifier.padding(horizontal = DS.Space.rowH, vertical = DS.Space.gap),
            verticalArrangement = Arrangement.spacedBy(DS.Space.gap),
        ) {
            guide.troubleshooting.forEach { ImasNote(it) }
        }
    }
}

/** 長い値は頭と尾だけ見せる (どのアプリの ID かが分かれば足りる)。 */
private fun masked(id: String): String = if (id.length <= 8) id else "${id.take(4)}…${id.takeLast(4)}"
