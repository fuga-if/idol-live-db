package com.fugaif.imaslivedb.ui.produce

import androidx.compose.foundation.layout.padding
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalUriHandler
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.ui.designsystem.ImasErrorAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasPage
import com.fugaif.imaslivedb.ui.settings.BackOrMeButton

// 横メニューの区分から開く一覧の画面 (タブとは別。iOS MenuHubs.swift と対)。
// 遊ぶ = ゲーム一覧 (GamesHub)、記録 = あなたの記録、しらべる・みんな = 入口の組。中身はプロデュースと同じ部品。

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun HubScaffold(title: String, onBack: (() -> Unit)?, content: @Composable () -> Unit) {
    Scaffold(topBar = { TopAppBar(title = { Text(title) }, navigationIcon = { BackOrMeButton(onBack) }) }) { padding ->
        ImasPage(modifier = Modifier.padding(padding)) { content() }
    }
}

@Composable
fun RecordsHubScreen(
    onBack: (() -> Unit)?,
    onAttendedClick: () -> Unit,
    onFavoritesClick: () -> Unit,
    onContributionsClick: () -> Unit,
    onVotesClick: () -> Unit,
    onCollectedClick: () -> Unit,
    onMasteryClick: () -> Unit,
    onLedgerClick: () -> Unit,
    onCardCaseClick: () -> Unit,
    onPlaylistsClick: () -> Unit,
    viewModel: ProduceViewModel = viewModel()
) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()
    val feedback by AppModule.from(LocalContext.current).contributionFeedbackService.feedback.collectAsState()
    HubScaffold("記録", onBack) {
        ActivitySection(
            state = state,
            onAttendedClick = onAttendedClick,
            onFavoritesClick = onFavoritesClick,
            onContributionsClick = onContributionsClick,
            feedback = feedback,
            onVotesClick = onVotesClick,
            onCollectedClick = onCollectedClick,
            onMasteryClick = onMasteryClick,
            onLedgerClick = onLedgerClick,
            onCardCaseClick = onCardCaseClick,
            onPlaylistsClick = onPlaylistsClick
        )
    }
}

@Composable
fun ResearchHubScreen(onBack: (() -> Unit)?, onNavigateToStats: () -> Unit, onNavigateToTimeline: () -> Unit) {
    HubScaffold("しらべる", onBack) {
        ResearchShortcutGroup(pickSeed = null, onNavigateToStats = onNavigateToStats, onNavigateToTimeline = onNavigateToTimeline)
    }
}

@Composable
fun CommunityHubScreen(
    onBack: (() -> Unit)?,
    onNavigateToPolls: () -> Unit,
    onNavigateToEditHistory: () -> Unit,
    onNavigateToTagActivity: () -> Unit,
    onNavigateToTagList: () -> Unit,
    viewModel: ProduceViewModel = viewModel()
) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()
    val auth by AppModule.from(LocalContext.current).authService.state.collectAsState()
    val uriHandler = LocalUriHandler.current
    // 発行できた Discord 認可 URL はブラウザへ渡して消す (1 回限りなので開き直さない)。
    LaunchedEffect(state.discordLinkUrl) {
        val url = state.discordLinkUrl ?: return@LaunchedEffect
        viewModel.consumeDiscordLinkUrl()
        runCatching { uriHandler.openUri(url) }
    }
    HubScaffold("みんな", onBack) {
        CommunityShortcutGroup(
            pickSeed = null,
            onNavigateToPolls = onNavigateToPolls,
            onNavigateToEditHistory = onNavigateToEditHistory,
            onNavigateToTagActivity = onNavigateToTagActivity,
            onNavigateToTagList = onNavigateToTagList,
            isSignedIn = auth.isSignedIn,
            isLinkingDiscord = state.isLinkingDiscord,
            onRequestDiscordLink = viewModel::requestDiscordLink
        )
    }
    ImasErrorAlert(message = state.discordErrorMessage, onDismiss = viewModel::clearDiscordError, title = "エラー")
}
