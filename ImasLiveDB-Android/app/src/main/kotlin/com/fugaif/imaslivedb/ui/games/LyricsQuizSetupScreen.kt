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
    val raw: String, val core: LyricsQuizMode, val label: String, val blurb: String, val icon: ImageVector
) {
    TITLE("title", LyricsQuizMode.TITLE, "曲名当て", "歌詞の1行から曲名を当てる", Icons.Filled.MusicNote),
    NEXT_LINE("nextLine", LyricsQuizMode.NEXT_LINE, "続きはどれ", "歌詞の続きのフレーズを当てる", Icons.AutoMirrored.Filled.ReadMore);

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
                title = { Text("歌詞クイズ", fontWeight = FontWeight.Bold) },
                navigationIcon = { IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, "戻る") } }
            )
        }
    ) { padding ->
        ImasPage(modifier = Modifier.padding(padding)) {
            ImasSetupHeader(
                icon = Icons.Filled.FormatQuote,
                title = "歌詞クイズ",
                message = "歌詞のワンフレーズから、曲名や続きを 4 択で当てよう"
            )
            ImasSection(title = "出題形式", style = ImasSectionHeaderStyle.SMALL) {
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
                count = state.songCount, unit = "曲", label = "出題候補",
                note = "歌詞を掲載している曲から出題します",
                isLoading = state.isLoading, loadingText = "歌詞のある曲を確認中…"
            )
            if (!state.isLoading && state.loadFailed) {
                ImasNotice(
                    kind = ImasNoticeKind.ERROR,
                    message = "歌詞のある曲を確認できませんでした。歌詞クイズは通信が必要です。",
                    actionTitle = "再試行", actionIcon = Icons.Filled.Refresh, onAction = { viewModel.load() }
                )
            } else if (!state.isLoading && !state.isSufficient) {
                ImasNotice(
                    kind = ImasNoticeKind.WARNING,
                    message = "4 択を出すには歌詞のある曲が最低 ${lyricsQuizMinimumPool()} 曲必要です。ブランドの選択を増やしてください。"
                )
            }
            QuizPrimaryButton(title = "スタート", enabled = state.canStart) { onStart(state.selectedBrandIds, state.mode) }
            LyricsLicenseNotice()
        }
    }
}
