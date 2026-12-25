package com.fugaif.imaslivedb.ui.games

import android.app.Application
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Cancel
import androidx.compose.material.icons.filled.Checklist
import androidx.compose.material.icons.filled.ChevronRight
import androidx.compose.material.icons.filled.Explore
import androidx.compose.material.icons.filled.Flag
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.Share
import androidx.compose.material.icons.filled.Timer
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewModelScope
import androidx.lifecycle.viewmodel.compose.viewModel
import com.fugaif.imaslivedb.data.games.GameKind
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.player.AudioPreviewManager
import com.fugaif.imaslivedb.ui.components.ArtworkImage
import com.fugaif.imaslivedb.ui.components.rememberSongRowPlay
import com.fugaif.imaslivedb.ui.designsystem.ImasArtwork
import com.fugaif.imaslivedb.ui.designsystem.ImasStageCandidate
import com.fugaif.imaslivedb.ui.designsystem.ImasStageCandidateList
import com.fugaif.imaslivedb.ui.designsystem.ImasStageCaption
import com.fugaif.imaslivedb.ui.designsystem.ImasStageDock
import com.fugaif.imaslivedb.ui.designsystem.ImasStageGuessBoard
import com.fugaif.imaslivedb.ui.designsystem.ImasStageGuessMemo
import com.fugaif.imaslivedb.ui.designsystem.ImasStageHoldButton
import com.fugaif.imaslivedb.ui.designsystem.ImasStageRevealTicket
import com.fugaif.imaslivedb.ui.designsystem.ImasStageSearchField
import com.fugaif.imaslivedb.ui.designsystem.ImasStageStatValue
import com.fugaif.imaslivedb.ui.designsystem.ImasStageTurnMeter
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyState
import com.fugaif.imaslivedb.ui.designsystem.ImasInlineLoading
import com.fugaif.imaslivedb.ui.designsystem.ImasStageBadgeStamp
import com.fugaif.imaslivedb.ui.designsystem.ImasStageInfoRow
import com.fugaif.imaslivedb.ui.designsystem.ImasStageProgressBar
import com.fugaif.imaslivedb.ui.designsystem.ImasStageStatTile
import com.fugaif.imaslivedb.ui.share.SocialShare
import com.fugaif.imaslivedb.ui.theme.QS
import com.fugaif.imaslivedb.ui.theme.rememberImasHaptics
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import uniffi.imas_core.QuizSessionResult
import uniffi.imas_core.SongGuessCandidate
import uniffi.imas_core.SongGuessGame
import uniffi.imas_core.SongGuessNote
import uniffi.imas_core.SongGuessRow
import uniffi.imas_core.songGuessIsOver
import uniffi.imas_core.songGuessMaxGuesses
import uniffi.imas_core.songGuessNotes
import uniffi.imas_core.songGuessResult
import uniffi.imas_core.songGuessShareText
import uniffi.imas_core.songGuessTimeLimitSecs
import kotlin.random.Random

// =============================================================================
// 曲当て。iOS SongGuessView の移植。伏せた 1 曲を、曲名で答えて点灯した項目
// (ブランド・歌唱・初出年・作曲・作詞) から当てる。
//
// 正解と 0 曲目の選び方・項目の比べ方・候補の探し方・点は imas-core の `domain/song_guess.rs` にあり、
// iOS と同じ実装を共有する。この画面は描画・入力・持ち時間の数えだけ。
// 着想元: アイマス楽曲当てクイズ (famiellie さん)。結果画面にクレジットを出す。
// =============================================================================

data class SongGuessUiState(
    val isLoading: Boolean = true,
    val game: SongGuessGame? = null,
    /** 自分の回答 (古い順)。0 曲目は `game.opening`。 */
    val rows: List<SongGuessRow> = emptyList(),
    val query: String = "",
    val candidates: List<SongGuessCandidate> = emptyList(),
    /** 推理メモ (回答を足すたびにコアが作り直す)。 */
    val notes: List<SongGuessNote> = emptyList(),
    /** まだ答えの候補として残っている曲の数 (推理メモの「残り N 曲」)。数えている間は null。 */
    val remaining: Int? = null,
    val isJudging: Boolean = false,
    val secondsLeft: Int = 0,
    val result: QuizSessionResult? = null,
    val isNewBest: Boolean = false,
    val previousBest: Int? = null
) {
    val solved: Boolean get() = rows.lastOrNull()?.isCorrect == true
}

class SongGuessViewModel(
    app: Application,
    private val selectedBrandIds: Set<String>,
    val mode: SongGuessModeSetting
) : AndroidViewModel(app) {
    private val snapshots = AppModule.from(app).snapshotStoreProvider
    private val progressStore = AppModule.from(app).gameProgressStore

    private val _uiState = MutableStateFlow(SongGuessUiState())
    val uiState: StateFlow<SongGuessUiState> = _uiState.asStateFlow()

    val maxGuesses: Int? = songGuessMaxGuesses(mode.core)?.toInt()
    val timeLimit: Int? = songGuessTimeLimitSecs(mode.core)?.toInt()

    private var searchJob: Job? = null
    private var timerJob: Job? = null

    init {
        startGame()
    }

    fun startGame() {
        timerJob?.cancel()
        AudioPreviewManager.stop()
        viewModelScope.launch {
            val seed = Random.Default.nextLong().toULong()
            val brandIds = selectedBrandIds.toList()
            val game = runCatching { snapshots.query { it.songGuessStart(brandIds, seed) } }.getOrNull()
            _uiState.value = SongGuessUiState(
                isLoading = false, game = game,
                notes = game?.let { songGuessNotes(listOf(it.opening)) }.orEmpty()
            )
            restartTimer()
            countRemaining()
        }
    }

    fun setQuery(text: String) {
        _uiState.value = _uiState.value.copy(query = text)
        searchJob?.cancel()
        val game = _uiState.value.game ?: return
        if (text.isBlank()) {
            _uiState.value = _uiState.value.copy(candidates = emptyList())
            return
        }
        val exclude = _uiState.value.rows.map { it.songId } + game.opening.songId
        searchJob = viewModelScope.launch {
            val hits = runCatching { snapshots.query { it.songGuessCandidates(text, exclude) } }.getOrDefault(emptyList())
            if (_uiState.value.query == text) _uiState.value = _uiState.value.copy(candidates = hits)
        }
    }

    fun pick(songId: String) {
        val s = _uiState.value
        val game = s.game ?: return
        if (s.isJudging || s.result != null) return
        _uiState.value = s.copy(isJudging = true)
        viewModelScope.launch {
            val row = runCatching { snapshots.query { it.songGuessJudge(game.answerSongId, songId) } }.getOrNull()
            _uiState.value = _uiState.value.copy(isJudging = false)
            if (row != null) append(row)
        }
    }

    private fun append(row: SongGuessRow) {
        val rows = _uiState.value.rows + row
        val opening = listOfNotNull(_uiState.value.game?.opening)
        _uiState.value = _uiState.value.copy(
            rows = rows, query = "", candidates = emptyList(), notes = songGuessNotes(opening + rows)
        )
        countRemaining()
        if (songGuessIsOver(mode.core, row.isCorrect, rows.size.toUInt())) finish() else restartTimer()
    }

    private var remainingJob: Job? = null

    /** 回答が増えるたびに、残りの候補を数え直す (判定はコア)。 */
    private fun countRemaining() {
        remainingJob?.cancel()
        val s = _uiState.value
        val game = s.game ?: return
        val guessed = listOf(game.opening.songId) + s.rows.map { it.songId }
        val brandIds = selectedBrandIds.toList()
        remainingJob = viewModelScope.launch {
            val n = runCatching {
                snapshots.query { it.songGuessRemainingCount(brandIds, game.answerSongId, guessed) }
            }.getOrNull()
            _uiState.value = _uiState.value.copy(remaining = n?.toInt())
        }
    }

    fun finish() {
        val s = _uiState.value
        if (s.result != null || s.game == null) return
        timerJob?.cancel()
        val result = songGuessResult(s.solved, s.rows.size.toUInt())
        val previousBest = progressStore.previousBestScore(GameKind.songGuess)
        val update = progressStore.recordResult(GameKind.songGuess, score = result.points.toInt(), outOf = result.outOf.toInt())
        _uiState.value = s.copy(result = result, isNewBest = update.isNewBest, previousBest = previousBest, candidates = emptyList())
    }

    /** 真剣モードの持ち時間を数え直す。切れたら、適当な曲を答えたことにする (選ぶのはコア)。 */
    private fun restartTimer() {
        timerJob?.cancel()
        val limit = timeLimit ?: return
        val game = _uiState.value.game ?: return
        if (_uiState.value.result != null) return
        _uiState.value = _uiState.value.copy(secondsLeft = limit)
        timerJob = viewModelScope.launch {
            while (_uiState.value.secondsLeft > 0) {
                delay(1000)
                _uiState.value = _uiState.value.copy(secondsLeft = _uiState.value.secondsLeft - 1)
            }
            if (_uiState.value.result != null) return@launch
            val exclude = _uiState.value.rows.map { it.songId } + game.opening.songId
            val seed = Random.Default.nextLong().toULong()
            val picked = runCatching {
                snapshots.query { it.songGuessTimeoutPick(game.answerSongId, exclude, seed) }
            }.getOrNull() ?: return@launch
            val row = runCatching { snapshots.query { it.songGuessJudge(game.answerSongId, picked) } }.getOrNull()
                ?: return@launch
            append(row)
        }
    }

    fun shareText(): String {
        val s = _uiState.value
        return songGuessShareText(mode.core, s.rows, s.solved)
    }

    override fun onCleared() {
        AudioPreviewManager.stop()
        super.onCleared()
    }

    class Factory(
        private val app: Application,
        private val selectedBrandIds: Set<String>,
        private val mode: SongGuessModeSetting
    ) : ViewModelProvider.Factory {
        @Suppress("UNCHECKED_CAST")
        override fun <T : androidx.lifecycle.ViewModel> create(modelClass: Class<T>): T =
            SongGuessViewModel(app, selectedBrandIds, mode) as T
    }
}

@Composable
fun SongGuessScreen(
    selectedBrandIds: Set<String>,
    mode: SongGuessModeSetting,
    onBack: () -> Unit,
    onSongClick: (String) -> Unit,
    viewModel: SongGuessViewModel = viewModel(
        factory = SongGuessViewModel.Factory(
            LocalContext.current.applicationContext as Application, selectedBrandIds, mode
        )
    )
) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()
    val context = LocalContext.current
    val game = state.game
    val result = state.result
    val maxGuesses = viewModel.maxGuesses
    val header = when {
        // 結果は 1 問だけなので「全 N 問」の見出しは出さず、ゲーム名だけにする。
        result != null -> QuizStageHeader.None
        state.isLoading || game == null || maxGuesses == null -> QuizStageHeader.None
        else -> QuizStageHeader.Question(
            current = minOf(state.rows.size + 1, maxGuesses), total = maxGuesses,
            points = songGuessResult(true, (state.rows.size + 1).toUInt()).points.toInt()
        )
    }

    QuizStageScaffold(
        title = L10n.Games.songTitle.resolve(),
        header = header,
        onClose = onBack,
        scrollKey = result != null,
        trailing = {
            if (result != null) {
                QuizStageRoundButton(Icons.Filled.Share, L10n.Design.guessShareA11y.resolve()) {
                    SocialShare.shareText(context, viewModel.shareText())
                }
            }
        },
        bottomBar = { if (game != null && result == null && !state.isLoading) SongGuessInputDock(state, viewModel) }
    ) {
        when {
            state.isLoading -> ImasInlineLoading(tint = QS.ink)
            game == null -> ImasEmptyState(Icons.Filled.Checklist, L10n.Games.songEmpty.resolve())
            result != null -> SongGuessResult(
                game = game, state = state, result = result,
                onSongClick = onSongClick, onReplay = { viewModel.startGame() }, onClose = onBack,
                onCredit = { SongGuessCredit.open(context) }
            )
            else -> SongGuessPlay(game, state, viewModel)
        }
    }
}

// MARK: - 遊ぶ画面

@Composable
private fun SongGuessPlay(game: SongGuessGame, state: SongGuessUiState, viewModel: SongGuessViewModel) {
    val haptics = rememberImasHaptics()
    LaunchedEffect(state.rows.size) {
        if (state.rows.isNotEmpty()) {
            if (state.rows.last().isCorrect) haptics.impactMedium() else haptics.impactLight()
        }
    }

    ImasStageTurnMeter(
        used = state.rows.size, total = viewModel.maxGuesses,
        secondsLeft = viewModel.timeLimit?.let { state.secondsLeft }, timeLimit = viewModel.timeLimit
    )
    ImasStageGuessMemo(state.notes, state.remaining)
    ImasStageGuessBoard(rows = state.rows, opening = game.opening)
    // 降参は押し間違えないよう長押しにする。
    ImasStageHoldButton(L10n.Games.songGiveUpHold.resolve(), Icons.Filled.Flag, accessibilityTitle = L10n.Games.songGiveUpA11y.resolve()) { viewModel.finish() }
}

/** 画面の下の入力欄 + 候補 (指の届く位置。候補は欄の上に出す)。 */
@Composable
private fun SongGuessInputDock(state: SongGuessUiState, viewModel: SongGuessViewModel) {
    var focused by remember { mutableStateOf(false) }
    val focusManager = LocalFocusManager.current
    ImasStageDock {
        AnimatedVisibility(visible = state.candidates.isNotEmpty() && focused, enter = fadeIn(), exit = fadeOut()) {
            ImasStageCandidateList(
                items = state.candidates.map { ImasStageCandidate(it.songId, it.title, it.detail, it.artworkUrl) }
            ) {
                focusManager.clearFocus()
                viewModel.pick(it.id)
            }
        }
        ImasStageSearchField(
            text = state.query,
            onTextChange = { viewModel.setQuery(it) },
            prompt = L10n.Games.songField.resolve(),
            isBusy = state.isJudging,
            onFocusChange = { focused = it }
        ) {
            state.candidates.firstOrNull()?.let { viewModel.pick(it.songId) }
        }
    }
}

// MARK: - 結果

@Composable
private fun SongGuessResult(
    game: SongGuessGame,
    state: SongGuessUiState,
    result: QuizSessionResult,
    onSongClick: (String) -> Unit,
    onReplay: () -> Unit,
    onClose: () -> Unit,
    onCredit: () -> Unit
) {
    var appeared by remember { mutableStateOf(false) }
    LaunchedEffect(game.answerSongId) { appeared = true }
    val play = rememberSongRowPlay(game.answerSongId, game.answerAppleMusicId, game.answerPreviewUrl)

    ImasStageRevealTicket(
        caption = if (state.solved) L10n.Games.songSolvedAt(count = state.rows.size).resolve() else L10n.Games.songReveal.resolve(),
        captionHighlighted = state.solved,
        title = game.answerTitle,
        detail = game.answerDetail,
        artwork = {
            ArtworkImage(
                url = game.answerArtworkUrl, size = 84.dp, previewUrl = game.answerPreviewUrl,
                songTitle = game.answerTitle, songId = game.answerSongId, play = play
            )
        },
        actionTitle = L10n.Games.songOpenDetail.resolve(),
        onAction = { onSongClick(game.answerSongId) }
    )

    Row(horizontalArrangement = Arrangement.spacedBy(DS.sp3)) {
        ImasStageStatTile(
            label = L10n.Games.songEarned.resolve(), modifier = Modifier.weight(1f),
            trailing = if (state.isNewBest) {
                {
                    ImasStageBadgeStamp(
                        title = L10n.Games.songBest.resolve(), detail = state.previousBest?.let { "$it → ${result.points}" }, appeared = appeared
                    )
                }
            } else null
        ) { ImasStageStatValue("${result.points}", "/ ${result.maxPoints} pt") }
        ImasStageStatTile(label = L10n.Games.songGuesses.resolve(), modifier = Modifier.weight(1f)) {
            ImasStageStatValue("${state.rows.size}", L10n.Games.unitSongs.resolve())
        }
    }

    if (state.rows.isNotEmpty()) {
        // 回答の振り返り (遊んでいたときと同じ盤面。行をタップすると内訳が開く)。
        ImasStageCaption(L10n.Games.songBoard.resolve())
        ImasStageGuessBoard(rows = state.rows, opening = game.opening)
    }

    Row(horizontalArrangement = Arrangement.spacedBy(DS.sp3)) {
        QuizStageSecondaryButton(L10n.Games.resultToList.resolve(), modifier = Modifier.weight(1f), onClick = onClose)
        QuizStagePrimaryButton(L10n.Games.songNewGame.resolve(), modifier = Modifier.weight(1.4f), icon = Icons.Filled.Refresh, onClick = onReplay)
    }
    ImasStageInfoRow(
        icon = Icons.Filled.Explore,
        title = L10n.Games.songCreditTitle(title = SongGuessCredit.TITLE).resolve(),
        detail = L10n.Games.songCreditNote(name = SongGuessCredit.AUTHOR).resolve(),
        showsChevron = true,
        onClick = onCredit
    )
}
