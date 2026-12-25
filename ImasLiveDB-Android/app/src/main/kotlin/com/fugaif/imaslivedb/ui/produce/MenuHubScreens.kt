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
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LifecycleEventEffect
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.ui.designsystem.ImasErrorAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasPage
import com.fugaif.imaslivedb.ui.settings.BackOrMeButton

// 横メニューの区分から開く一覧の画面 (タブとは別。iOS MenuHubs.swift と対)。
// 遊ぶ = ゲーム一覧 (GamesHub)、記録 = あなたの記録、しらべる = 入口の組。お題は横メニューから一覧 (Polls) を直に開く。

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
    onWatchedClick: () -> Unit,
    onDiscOwnedClick: () -> Unit,
    viewModel: ProduceViewModel = viewModel()
) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()
    // 前面に来るたびに数え直す (一覧から戻ったとき、付け外しした分も写す)。
    LifecycleEventEffect(Lifecycle.Event.ON_RESUME) { viewModel.refreshRecords() }
    val feedback by AppModule.from(LocalContext.current).contributionFeedbackService.feedback.collectAsState()
    HubScaffold(L10n.Ledger.record.resolve(), onBack) {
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
            onPlaylistsClick = onPlaylistsClick,
            onWatchedClick = onWatchedClick,
            onDiscOwnedClick = onDiscOwnedClick
        )
    }
}

@Composable
fun ResearchHubScreen(
    onBack: (() -> Unit)?,
    onNavigateToStats: () -> Unit,
    onNavigateToTimeline: () -> Unit,
    onNavigateToTagActivity: () -> Unit,
    onNavigateToEditHistory: () -> Unit,
    onNavigateToTagList: () -> Unit,
    onNavigateToCallGuide: () -> Unit,
    onNavigateToLyricCoverage: () -> Unit
) {
    HubScaffold(L10n.Produce.explore.resolve(), onBack) {
        ResearchShortcutGroup(
            pickSeed = null,
            onNavigateToStats = onNavigateToStats,
            onNavigateToTimeline = onNavigateToTimeline,
            onNavigateToTagActivity = onNavigateToTagActivity,
            onNavigateToEditHistory = onNavigateToEditHistory,
            onNavigateToTagList = onNavigateToTagList,
            onNavigateToCallGuide = onNavigateToCallGuide,
            onNavigateToLyricCoverage = onNavigateToLyricCoverage
        )
    }
}
