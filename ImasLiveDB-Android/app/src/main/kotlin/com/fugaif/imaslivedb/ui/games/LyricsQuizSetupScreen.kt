package com.fugaif.imaslivedb.ui.games

import android.app.Application
import android.content.Context
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.automirrored.filled.ReadMore
import androidx.compose.material.icons.filled.FormatQuote
import androidx.compose.material.icons.filled.MusicNote
import androidx.compose.material.icons.filled.Refresh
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
import androidx.compose.ui.text.font.FontWeight
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewModelScope
import androidx.lifecycle.viewmodel.compose.viewModel
import com.fugaif.imaslivedb.data.model.Brand
import com.fugaif.imaslivedb.data.model.SongWithArtists
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.components.LyricsLicenseNotice
import com.fugaif.imaslivedb.ui.designsystem.ImasCandidateCount
import com.fugaif.imaslivedb.ui.designsystem.ImasChoice
import com.fugaif.imaslivedb.ui.designsystem.ImasChoiceCards
import com.fugaif.imaslivedb.ui.designsystem.ImasNotice
import com.fugaif.imaslivedb.ui.designsystem.ImasNoticeKind
import com.fugaif.imaslivedb.ui.designsystem.ImasPage
import com.fugaif.imaslivedb.ui.designsystem.ImasSection
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeaderStyle
import com.fugaif.imaslivedb.ui.designsystem.ImasSetupHeader
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import uniffi.imas_core.LyricsQuizMode
import uniffi.imas_core.LyricsQuizSongRef
import uniffi.imas_core.lyricsQuizMinimumPool
import uniffi.imas_core.lyricsQuizPoolEstimate
import uniffi.imas_core.quizBrandIdsDecode
import uniffi.imas_core.quizBrandIdsEncode

// =============================================================================
// 歌詞クイズの出題設定画面。iOS LyricsQuizSetupView の移植。
// 形式とブランドを選んでから開始する。設定は SharedPreferences で保持する。
//
// 母集団は「歌詞を公開している曲」なので、サーバの公開曲一覧 (GET /lyrics/published、
// 本文は含まない) が要る。オフラインでは始められないので、その旨を出して再試行させる。
// 候補の数え方はゲーム本体と同じコアの `domain/lyrics_quiz.rs`。
// =============================================================================

/** 歌詞クイズの出題形式 (保存値)。コアの [LyricsQuizMode] と 1:1。[raw] は iOS の保存値と同じ。 */
enum class LyricsQuizModeSetting(
    val raw: String, val core: LyricsQuizMode, val icon: ImageVector
) {
    TITLE("title", LyricsQuizMode.TITLE, Icons.Filled.MusicNote),
    NEXT_LINE("nextLine", LyricsQuizMode.NEXT_LINE, Icons.AutoMirrored.Filled.ReadMore);

    val label: String
        get() = when (this) {
            TITLE -> L10n.Games.lyricsModeTitle.text()
            NEXT_LINE -> L10n.Games.lyricsModeNext.text()
        }

    val blurb: String
        get() = when (this) {
            TITLE -> L10n.Games.lyricsModeTitleNote.text()
            NEXT_LINE -> L10n.Games.lyricsModeNextNote.text()
        }

    companion object {
        fun fromRaw(raw: String?): LyricsQuizModeSetting = entries.firstOrNull { it.raw == raw } ?: TITLE
    }
}

/**
 * 同梱 SQLite の曲 → 歌詞クイズの母集団に渡す射影。設定画面の見積りとゲーム本体が
 * 同じ母集団を見るよう、変換はこの 1 か所に置く。
 */
internal fun lyricsQuizSongRefs(songs: List<SongWithArtists>): List<LyricsQuizSongRef> =
    songs.map { LyricsQuizSongRef(id = it.song.id, brandId = it.song.brandId.orEmpty()) }

data class LyricsQuizSetupUiState(
    val brands: List<Brand> = emptyList(),
    val selectedBrandIds: Set<String> = emptySet(),
    val mode: LyricsQuizModeSetting = LyricsQuizModeSetting.TITLE,
    /** 出題候補の曲数。公開曲の一覧が取れていない間は null。 */
    val songCount: Int? = null,
    val isSufficient: Boolean = false,
    val loadFailed: Boolean = false,
    val isLoading: Boolean = true
) {
    val canStart: Boolean get() = !isLoading && songCount != null && isSufficient
}

class LyricsQuizSetupViewModel(app: Application) : AndroidViewModel(app) {
    private val songRepository = AppModule.from(app).songRepository
    private val lyricsApi = AppModule.from(app).lyricsApi
    private val stats = AppModule.from(app).statsRepository
    private val prefs = app.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    private var songs: List<SongWithArtists> = emptyList()
    private var publishedIds: List<String>? = null

    private val _uiState = MutableStateFlow(
        LyricsQuizSetupUiState(
            selectedBrandIds = quizBrandIdsDecode(prefs.getString(KEY_BRAND_IDS, "") ?: "").toSet(),
            mode = LyricsQuizModeSetting.fromRaw(prefs.getString(KEY_MODE, null))
        )
    )
    val uiState: StateFlow<LyricsQuizSetupUiState> = _uiState.asStateFlow()

    init { load() }

    fun load() {
        viewModelScope.launch {
            _uiState.value = _uiState.value.copy(isLoading = true, loadFailed = false)
            if (_uiState.value.brands.isEmpty()) {
                val brands = runCatching { stats.fetchBrands() }.getOrDefault(emptyList())
                _uiState.value = _uiState.value.copy(brands = brands)
            }
            if (songs.isEmpty()) songs = runCatching { songRepository.fetchSongs() }.getOrDefault(emptyList())
            publishedIds = lyricsApi.publishedSongIds()?.toList()
            _uiState.value = _uiState.value.copy(isLoading = false, loadFailed = publishedIds == null)
            refreshEstimate()
        }
    }

    fun setMode(mode: LyricsQuizModeSetting) {
        _uiState.value = _uiState.value.copy(mode = mode)
        prefs.edit().putString(KEY_MODE, mode.raw).apply()
    }

    fun toggleBrand(id: String) {
        val current = _uiState.value.selectedBrandIds
        setBrands(if (current.contains(id)) current - id else current + id)
    }

    fun clearBrands() = setBrands(emptySet())

    private fun setBrands(ids: Set<String>) {
        _uiState.value = _uiState.value.copy(selectedBrandIds = ids)
        prefs.edit().putString(KEY_BRAND_IDS, quizBrandIdsEncode(ids.toList())).apply()
        refreshEstimate()
    }

    private fun refreshEstimate() {
        val published = publishedIds
        val estimate = lyricsQuizPoolEstimate(
            songs = lyricsQuizSongRefs(songs),
            publishedSongIds = published.orEmpty(),
            selectedBrandIds = _uiState.value.selectedBrandIds.toList()
        )
        _uiState.value = _uiState.value.copy(
            songCount = if (published == null) null else estimate.songCount.toInt(),
            isSufficient = estimate.isSufficient
        )
    }

    companion object {
        private const val PREFS_NAME = "quiz_setup_prefs"
        private const val KEY_BRAND_IDS = "lyrics_quiz_brand_ids"
        private const val KEY_MODE = "lyrics_quiz_mode"
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun LyricsQuizSetupScreen(
    onBack: () -> Unit,
    onStart: (Set<String>, LyricsQuizModeSetting) -> Unit,
    viewModel: LyricsQuizSetupViewModel = viewModel()
) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(L10n.Games.lyricsTitle.resolve(), fontWeight = FontWeight.Bold) },
                navigationIcon = { IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, L10n.Common.actionBack.text()) } }
            )
        }
    ) { padding ->
        ImasPage(modifier = Modifier.padding(padding)) {
            ImasSetupHeader(
                icon = Icons.Filled.FormatQuote,
                title = L10n.Games.lyricsTitle.resolve(),
                message = L10n.Games.lyricsLead.resolve()
            )
            ImasSection(title = L10n.Games.setupFormat.resolve(), style = ImasSectionHeaderStyle.SMALL) {
                ImasChoiceCards(
                    choices = LyricsQuizModeSetting.entries.map {
                        ImasChoice(value = it, title = it.label, subtitle = it.blurb, icon = it.icon)
                    },
                    selection = state.mode,
                    onSelect = { viewModel.setMode(it) }
                )
            }
            QuizSetupBrandSection(
                brands = state.brands, selectedBrandIds = state.selectedBrandIds,
                onToggle = { viewModel.toggleBrand(it) }, onClearAll = { viewModel.clearBrands() }
            )
            ImasCandidateCount(
                count = state.songCount, unit = L10n.Games.unitSongs.resolve(), label = L10n.Games.setupPool.resolve(),
                note = L10n.Games.lyricsPoolNote.resolve(),
                isLoading = state.isLoading, loadingText = L10n.Games.lyricsCounting.resolve()
            )
            if (!state.isLoading && state.loadFailed) {
                ImasNotice(
                    kind = ImasNoticeKind.ERROR,
                    message = L10n.Games.lyricsLoadFailed.resolve(),
                    actionTitle = L10n.Common.actionRetry.resolve(), actionIcon = Icons.Filled.Refresh, onAction = { viewModel.load() }
                )
            } else if (!state.isLoading && !state.isSufficient) {
                ImasNotice(
                    kind = ImasNoticeKind.WARNING,
                    message = L10n.Games.lyricsNeedMore(count = lyricsQuizMinimumPool().toInt()).resolve()
                )
            }
            QuizPrimaryButton(title = L10n.Games.setupStart.resolve(), enabled = state.canStart) { onStart(state.selectedBrandIds, state.mode) }
            LyricsLicenseNotice()
        }
    }
}
