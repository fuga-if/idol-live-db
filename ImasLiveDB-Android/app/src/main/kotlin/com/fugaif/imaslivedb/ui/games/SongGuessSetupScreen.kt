package com.fugaif.imaslivedb.ui.games

import android.app.Application
import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.AllInclusive
import androidx.compose.material.icons.filled.Checklist
import androidx.compose.material.icons.filled.Explore
import androidx.compose.material.icons.filled.Numbers
import androidx.compose.material.icons.filled.Timer
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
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
import com.fugaif.imaslivedb.ui.designsystem.ImasCardList
import com.fugaif.imaslivedb.ui.designsystem.ImasChoice
import com.fugaif.imaslivedb.ui.designsystem.ImasChoiceCards
import com.fugaif.imaslivedb.ui.designsystem.ImasChoiceCardsStyle
import com.fugaif.imaslivedb.ui.designsystem.ImasNavRow
import com.fugaif.imaslivedb.ui.designsystem.ImasNotice
import com.fugaif.imaslivedb.ui.designsystem.ImasNoticeKind
import com.fugaif.imaslivedb.ui.designsystem.ImasPage
import com.fugaif.imaslivedb.ui.designsystem.ImasSection
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeaderStyle
import com.fugaif.imaslivedb.ui.designsystem.ImasSetupHeader
import kotlinx.coroutines.Job
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import uniffi.imas_core.SongGuessMode
import uniffi.imas_core.quizBrandIdsDecode
import uniffi.imas_core.quizBrandIdsEncode

// =============================================================================
// 曲当ての出題設定画面。iOS SongGuessSetupView の移植。
// 遊び方と出題ブランドを選んで始める。設定は SharedPreferences で次回まで保持する。
// 候補数の見積りはゲーム本体と同じ条件で imas-core の `domain/song_guess.rs` が数える。
// =============================================================================

/** 曲当ての遊び方 (保存値)。コアの `SongGuessMode` と 1:1。name は保存値なので変えない。 */
enum class SongGuessModeSetting(val icon: ImageVector) {
    STANDARD(Icons.Filled.Numbers),
    UNLIMITED(Icons.Filled.AllInclusive),
    TIMED(Icons.Filled.Timer);

    val label: String
        get() = when (this) {
            STANDARD -> L10n.Games.songModeStandard.text()
            UNLIMITED -> L10n.Games.songModeUnlimited.text()
            TIMED -> L10n.Games.songModeTimed.text()
        }

    val blurb: String
        get() = when (this) {
            STANDARD -> L10n.Games.songModeStandardNote.text()
            UNLIMITED -> L10n.Games.songModeUnlimitedNote.text()
            TIMED -> L10n.Games.songModeTimedNote.text()
        }

    val core: SongGuessMode
        get() = when (this) {
            STANDARD -> SongGuessMode.STANDARD
            UNLIMITED -> SongGuessMode.UNLIMITED
            TIMED -> SongGuessMode.TIMED
        }

    companion object {
        fun fromName(name: String?): SongGuessModeSetting = entries.firstOrNull { it.name == name } ?: STANDARD
    }
}

/** 着想元のクイズ。製作者の了承を得て、遊び方を参考に作り直した。設定画面と結果画面に必ず出す。 */
object SongGuessCredit {
    const val TITLE = "アイマス楽曲当てクイズ"
    const val AUTHOR = "famiellie"
    const val URL = "https://famiellie.github.io/imas-song-quiz/"

    fun open(context: Context) {
        context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(URL)))
    }
}

data class SongGuessSetupUiState(
    val mode: SongGuessModeSetting = SongGuessModeSetting.STANDARD,
    val brands: List<Brand> = emptyList(),
    val selectedBrandIds: Set<String> = emptySet(),
    val songCount: Int = 0,
    val isSufficient: Boolean = false,
    val isEstimating: Boolean = true
) {
    val canStart: Boolean get() = isEstimating || isSufficient
}

class SongGuessSetupViewModel(app: Application) : AndroidViewModel(app) {
    private val snapshots = AppModule.from(app).snapshotStoreProvider
    private val stats = AppModule.from(app).statsRepository
    private val prefs = app.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
    private var estimateJob: Job? = null

    private val _uiState = MutableStateFlow(
        SongGuessSetupUiState(
            mode = SongGuessModeSetting.fromName(prefs.getString(KEY_MODE, null)),
            selectedBrandIds = quizBrandIdsDecode(prefs.getString(KEY_BRAND_IDS, "") ?: "").toSet()
        )
    )
    val uiState: StateFlow<SongGuessSetupUiState> = _uiState.asStateFlow()

    init {
        viewModelScope.launch {
            val brands = runCatching { stats.fetchBrands() }.getOrDefault(emptyList())
            _uiState.value = _uiState.value.copy(brands = brands)
        }
        estimatePool()
    }

    fun setMode(mode: SongGuessModeSetting) {
        _uiState.value = _uiState.value.copy(mode = mode)
        prefs.edit().putString(KEY_MODE, mode.name).apply()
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

    private fun estimatePool() {
        estimateJob?.cancel()
        estimateJob = viewModelScope.launch {
            _uiState.value = _uiState.value.copy(isEstimating = true)
            val brandIds = _uiState.value.selectedBrandIds.toList()
            val estimate = runCatching { snapshots.query { store -> store.songGuessPoolEstimate(brandIds) } }.getOrNull()
            _uiState.value = _uiState.value.copy(
                songCount = estimate?.songCount?.toInt() ?: _uiState.value.songCount,
                isSufficient = estimate?.isSufficient ?: _uiState.value.isSufficient,
                isEstimating = false
            )
        }
    }

    companion object {
        private const val PREFS_NAME = "quiz_setup_prefs"
        /** iOS の AppStorage キー "songGuessBrandIds" / "songGuessMode" に相当。 */
        private const val KEY_BRAND_IDS = "song_guess_brand_ids"
        private const val KEY_MODE = "song_guess_mode"
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SongGuessSetupScreen(
    onBack: () -> Unit,
    onStart: (Set<String>, SongGuessModeSetting) -> Unit,
    viewModel: SongGuessSetupViewModel = viewModel()
) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()
    val context = LocalContext.current

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(L10n.Games.songTitle.resolve(), fontWeight = FontWeight.Bold) },
                navigationIcon = { IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, L10n.Common.actionBack.text()) } }
            )
        }
    ) { padding ->
        ImasPage(modifier = Modifier.padding(padding)) {
            ImasSetupHeader(
                icon = Icons.Filled.Checklist,
                title = L10n.Games.songTitle.resolve(),
                message = L10n.Games.songLead.resolve()
            )
            ImasSection(title = L10n.Games.setupHowToPlay.resolve(), style = ImasSectionHeaderStyle.SMALL) {
                ImasChoiceCards(
                    choices = SongGuessModeSetting.entries.map {
                        ImasChoice(value = it, title = it.label, subtitle = it.blurb, icon = it.icon)
                    },
                    selection = state.mode,
                    onSelect = { viewModel.setMode(it) },
                    style = ImasChoiceCardsStyle.ROW
                )
            }
            QuizSetupBrandSection(
                brands = state.brands, selectedBrandIds = state.selectedBrandIds,
                onToggle = { viewModel.toggleBrand(it) }, onClearAll = { viewModel.clearBrands() },
                footer = L10n.Games.songBrandsFooter.resolve()
            )
            ImasCandidateCount(
                count = state.songCount, unit = L10n.Games.unitSongs.resolve(), label = L10n.Games.setupPool.resolve(),
                note = L10n.Games.songPoolNote.resolve(),
                isLoading = state.isEstimating, loadingText = L10n.Games.setupCounting.resolve()
            )
            if (!state.isEstimating && !state.canStart) {
                ImasNotice(
                    kind = ImasNoticeKind.WARNING,
                    message = L10n.Games.songNeedMore.resolve()
                )
            }
            QuizPrimaryButton(title = L10n.Games.setupStart.resolve(), enabled = state.canStart) { onStart(state.selectedBrandIds, state.mode) }
            ImasSection(title = L10n.Games.songCredit.resolve(), style = ImasSectionHeaderStyle.SMALL) {
                ImasCardList {
                    ImasNavRow(
                        title = SongGuessCredit.TITLE,
                        subtitle = L10n.Games.songCreditNote(name = SongGuessCredit.AUTHOR).resolve(),
                        icon = Icons.Filled.Explore,
                        subtitleLineLimit = 2,
                        onClick = { SongGuessCredit.open(context) }
                    )
                }
            }
        }
    }
}
