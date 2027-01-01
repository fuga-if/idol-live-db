package com.fugaif.imaslivedb.ui.games

import android.app.Application
import android.content.Context
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.FormatListNumbered
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewModelScope
import androidx.lifecycle.viewmodel.compose.viewModel
import com.fugaif.imaslivedb.data.model.Brand
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.designsystem.ImasCandidateCount
import com.fugaif.imaslivedb.ui.designsystem.ImasNotice
import com.fugaif.imaslivedb.ui.designsystem.ImasNoticeKind
import com.fugaif.imaslivedb.ui.designsystem.ImasPage
import com.fugaif.imaslivedb.ui.designsystem.ImasSetupHeader
import kotlinx.coroutines.Job
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import uniffi.imas_core.quizBrandIdsDecode
import uniffi.imas_core.quizBrandIdsEncode

// =============================================================================
// セトリ当てクイズの出題設定画面。iOS SetlistQuizSetupView の移植。
// ブランドを絞り込んでからクイズを開始する。設定は SharedPreferences で次回起動まで保持する。
//
// 出題できる公演数の見積りはゲーム本体と同じ条件で imas-core の
// `domain/setlist_quiz.rs` が数える (SnapshotStore.setlistQuizPoolEstimate)。
// =============================================================================

data class SetlistQuizSetupUiState(
    val brands: List<Brand> = emptyList(),
    val selectedBrandIds: Set<String> = emptySet(),
    /** 出題できる公演数 (コアがゲーム本体と同じ条件で数えた結果)。 */
    val showCount: Int = 0,
    val isSufficient: Boolean = false,
    val isEstimating: Boolean = true
) {
    val canStart: Boolean get() = isEstimating || isSufficient
}

class SetlistQuizSetupViewModel(app: Application) : AndroidViewModel(app) {
    private val snapshots = AppModule.from(app).snapshotStoreProvider
    private val stats = AppModule.from(app).statsRepository
    private val prefs = app.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
    private var estimateJob: Job? = null

    private val _uiState = MutableStateFlow(
        SetlistQuizSetupUiState(
            selectedBrandIds = quizBrandIdsDecode(prefs.getString(KEY_BRAND_IDS, "") ?: "").toSet()
        )
    )
    val uiState: StateFlow<SetlistQuizSetupUiState> = _uiState.asStateFlow()

    init {
        viewModelScope.launch {
            val brands = runCatching { stats.fetchBrands() }.getOrDefault(emptyList())
            _uiState.value = _uiState.value.copy(brands = brands)
        }
        estimatePool()
    }

    fun toggleBrand(id: String) {
        val current = _uiState.value.selectedBrandIds
        val updated = if (current.contains(id)) current - id else current + id
        _uiState.value = _uiState.value.copy(selectedBrandIds = updated)
        prefs.edit().putString(KEY_BRAND_IDS, quizBrandIdsEncode(updated.toList())).apply()
        estimatePool()
    }

    fun clearBrands() {
        _uiState.value = _uiState.value.copy(selectedBrandIds = emptySet())
        prefs.edit().putString(KEY_BRAND_IDS, "").apply()
        estimatePool()
    }

    /** 出題候補の見積り。母集団の条件 (セトリの曲数など) はコアがゲーム本体と共有する。 */
    private fun estimatePool() {
        estimateJob?.cancel()
        estimateJob = viewModelScope.launch {
            _uiState.value = _uiState.value.copy(isEstimating = true)
            val brandIds = _uiState.value.selectedBrandIds.toList()
            val estimate = runCatching {
                snapshots.query { store -> store.setlistQuizPoolEstimate(brandIds) }
            }.getOrNull()
            _uiState.value = _uiState.value.copy(
                showCount = estimate?.showCount?.toInt() ?: _uiState.value.showCount,
                isSufficient = estimate?.isSufficient ?: _uiState.value.isSufficient,
                isEstimating = false
            )
        }
    }

    companion object {
        private const val PREFS_NAME = "quiz_setup_prefs"
        /** iOS の AppStorage キー "setlistQuizBrandIds" に相当。ソロ曲クイズとは別キー。 */
        private const val KEY_BRAND_IDS = "setlist_quiz_brand_ids"
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SetlistQuizSetupScreen(
    onBack: () -> Unit,
    onStart: (Set<String>) -> Unit,
    viewModel: SetlistQuizSetupViewModel = viewModel()
) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(L10n.Games.setlistTitle.resolve(), fontWeight = FontWeight.Bold) },
                navigationIcon = { IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, L10n.Common.actionBack.text()) } }
            )
        }
    ) { padding ->
        ImasPage(modifier = Modifier.padding(padding)) {
            ImasSetupHeader(
                icon = Icons.Filled.FormatListNumbered,
                title = L10n.Games.setlistTitle.resolve(),
                message = L10n.Games.setlistLead.resolve()
            )
            QuizSetupBrandSection(
                brands = state.brands, selectedBrandIds = state.selectedBrandIds,
                onToggle = { viewModel.toggleBrand(it) }, onClearAll = { viewModel.clearBrands() }
            )
            ImasCandidateCount(
                count = state.showCount, unit = L10n.Games.unitShows.resolve(), label = L10n.Games.setupPool.resolve(),
                note = L10n.Games.setlistPoolNote.resolve(),
                isLoading = state.isEstimating, loadingText = L10n.Games.setupCounting.resolve()
            )
            if (!state.isEstimating && !state.canStart) {
                ImasNotice(
                    kind = ImasNoticeKind.WARNING,
                    message = L10n.Games.setlistNeedMore.resolve()
                )
            }
            QuizPrimaryButton(title = L10n.Games.setupStart.resolve(), enabled = state.canStart) { onStart(state.selectedBrandIds) }
        }
    }
}
