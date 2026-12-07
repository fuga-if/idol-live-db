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
import com.fugaif.imaslivedb.player.AudioPreviewManager
import com.fugaif.imaslivedb.ui.components.ArtworkImage
import com.fugaif.imaslivedb.ui.components.rememberSongRowPlay
import com.fugaif.imaslivedb.ui.designsystem.ImasArtwork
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
        title = "曲当て",
        header = header,
        onClose = onBack,
        scrollKey = result != null,
        trailing = {
            if (result != null) {
                QuizStageRoundButton(Icons.Filled.Share, "結果をシェア") {
                    SocialShare.shareText(context, viewModel.shareText())
                }
            }
        },
        bottomBar = { if (game != null && result == null && !state.isLoading) SongGuessInputDock(state, viewModel) }
    ) {
        when {
            state.isLoading -> ImasInlineLoading(tint = QS.ink)
            game == null -> ImasEmptyState(Icons.Filled.Checklist, "出題できる曲がありません")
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

    // 残り回数 (ペンライト) と持ち時間。
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        val maxGuesses = viewModel.maxGuesses
        if (maxGuesses != null) {
            QuizPenlightRow(
                slots = (0 until maxGuesses).map { i ->
                    when {
                        i < state.rows.size -> QuizPenlight.Miss
                        i == state.rows.size -> QuizPenlight.Now
                        else -> QuizPenlight.Next
                    }
                }
            )
        }
        Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth()) {
            Text(
                when {
                    maxGuesses != null -> "あと ${maxOf(0, maxGuesses - state.rows.size)} 回"
                    state.rows.isEmpty() -> "回数の上限はありません"
                    else -> "${state.rows.size} 曲答えました"
                },
                style = QS.text(12, FontWeight.Bold), color = QS.dim, modifier = Modifier.weight(1f)
            )
            if (viewModel.timeLimit != null) {
                val urgent = state.secondsLeft <= 10
                Icon(Icons.Filled.Timer, null, tint = if (urgent) QS.stamp else QS.dim, modifier = Modifier.size(14.dp))
                Text(" ${state.secondsLeft}", style = QS.num(15), color = if (urgent) QS.stamp else QS.dim)
                Text("秒", style = QS.text(12, FontWeight.Bold), color = if (urgent) QS.stamp else QS.dim)
            }
        }
        viewModel.timeLimit?.let { limit ->
            ImasStageProgressBar(fraction = state.secondsLeft.toDouble() / limit, isUrgent = state.secondsLeft <= 10)
        }
    }

    SongGuessNotesCard(state.notes, state.remaining)
    SongGuessBoard(rows = state.rows, opening = game.opening)
    GiveUpButton { viewModel.finish() }
}

/** 画面の下の入力欄 + 候補 (指の届く位置。候補は欄の上に出す)。 */
@Composable
private fun SongGuessInputDock(state: SongGuessUiState, viewModel: SongGuessViewModel) {
    var focused by remember { mutableStateOf(false) }
    val focusManager = LocalFocusManager.current
    Column(
        verticalArrangement = Arrangement.spacedBy(8.dp),
        modifier = Modifier
            .fillMaxWidth()
            .background(QS.bg)
            .drawBehind { drawLine(QS.rowLine, Offset(0f, 0f), Offset(size.width, 0f), 1.dp.toPx()) }
            .navigationBarsPadding()
            .padding(start = 16.dp, end = 16.dp, top = 10.dp, bottom = 8.dp)
    ) {
    AnimatedVisibility(visible = state.candidates.isNotEmpty() && focused, enter = fadeIn(), exit = fadeOut()) {
        Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp)).background(QS.panel)) {
            state.candidates.take(5).forEachIndexed { i, c ->
                if (i > 0) Box(Modifier.fillMaxWidth().padding(0.dp).background(QS.rowLine).heightIn(min = 1.dp, max = 1.dp))
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(12.dp),
                    modifier = Modifier
                        .fillMaxWidth()
                        .heightIn(min = 54.dp)
                        .quizPress {
                            focusManager.clearFocus()
                            viewModel.pick(c.songId)
                        }
                        .padding(horizontal = 12.dp)
                ) {
                    ImasArtwork(title = c.title, size = 40.dp, imageUrl = c.artworkUrl)
                    Column(Modifier.weight(1f)) {
                        Text(c.title, style = QS.text(15, FontWeight.Bold), color = QS.ink, maxLines = 1, overflow = TextOverflow.Ellipsis)
                        Text(c.detail, style = QS.text(11), color = QS.dim, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    }
                }
            }
        }
    }
    Row(
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(10.dp),
        modifier = Modifier
            .fillMaxWidth()
            .heightIn(min = 52.dp)
            .clip(RoundedCornerShape(14.dp))
            .background(QS.raised)
            .border(if (focused) 2.dp else 1.dp, if (focused) QS.ink else QS.line, RoundedCornerShape(14.dp))
            .padding(horizontal = 14.dp)
    ) {
        Icon(Icons.Filled.Search, null, tint = QS.dim, modifier = Modifier.size(18.dp))
        Box(Modifier.weight(1f)) {
            if (state.query.isEmpty()) {
                Text("曲名を入力 (ひらがなでも)", style = QS.text(17, FontWeight.Bold), color = QS.faint)
            }
            BasicTextField(
                value = state.query,
                onValueChange = { viewModel.setQuery(it) },
                singleLine = true,
                textStyle = QS.text(17, FontWeight.Bold).copy(color = QS.ink),
                cursorBrush = SolidColor(QS.ink),
                keyboardOptions = KeyboardOptions(imeAction = ImeAction.Done),
                keyboardActions = KeyboardActions(onDone = {
                    state.candidates.firstOrNull()?.let { viewModel.pick(it.songId) }
                }),
                modifier = Modifier
                    .fillMaxWidth()
                    .onFocusChanged { focused = it.isFocused }
                    .semantics { contentDescription = "曲名を入力" }
            )
        }
        if (state.query.isNotEmpty()) {
            Icon(
                Icons.Filled.Cancel, "入力を消す", tint = QS.faint,
                modifier = Modifier.size(20.dp).quizPress { viewModel.setQuery("") }
            )
        }
        if (state.isJudging) CircularProgressIndicator(Modifier.size(18.dp), color = QS.dim, strokeWidth = 2.dp)
    }

    }
}

/** 降参は押し間違えないよう長押しにする。 */
@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun GiveUpButton(onGiveUp: () -> Unit) {
    val haptics = rememberImasHaptics()
    Row(
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally),
        modifier = Modifier
            .fillMaxWidth()
            .padding(top = 8.dp)
            .heightIn(min = 50.dp)
            .border(1.dp, QS.line, RoundedCornerShape(16.dp))
            .combinedClickable(
                interactionSource = remember { MutableInteractionSource() }, indication = null,
                onClick = {}, onLongClick = { haptics.impactHeavy(); onGiveUp() }
            )
            .clearAndSetSemantics {
                contentDescription = "降参する"
                role = Role.Button
                onClick(label = null) { onGiveUp(); true }
            }
    ) {
        Icon(Icons.Filled.Flag, null, tint = QS.dim, modifier = Modifier.size(18.dp))
        Text("長押しで降参", style = QS.text(14, FontWeight.Bold), color = QS.dim)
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

    QuizTicket {
        Column(
            verticalArrangement = Arrangement.spacedBy(12.dp),
            modifier = Modifier.padding(start = 18.dp, end = 18.dp, top = 16.dp, bottom = 14.dp)
        ) {
            Text(
                if (state.solved) "${state.rows.size} 曲目で正解" else "正解は…",
                style = QS.mono(12, tracking = 1.2f), color = if (state.solved) QS.stamp else QS.paperSub
            )
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                ArtworkImage(
                    url = game.answerArtworkUrl, size = 84.dp, previewUrl = game.answerPreviewUrl,
                    songTitle = game.answerTitle, songId = game.answerSongId, play = play
                )
                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text(game.answerTitle, style = QS.text(22, FontWeight.Black), color = QS.paperInk, maxLines = 3)
                    if (game.answerDetail.isNotEmpty()) {
                        Text(game.answerDetail, style = QS.text(12, FontWeight.Bold), color = QS.paperSub, maxLines = 2)
                    }
                }
            }
        }
        QuizTicketNotch()
        Row(
            verticalAlignment = Alignment.CenterVertically,
            modifier = Modifier
                .fillMaxWidth()
                .heightIn(min = 48.dp)
                .quizPress { onSongClick(game.answerSongId) }
                .padding(horizontal = 18.dp)
        ) {
            Text("曲の詳細を見る", style = QS.text(15, FontWeight.Bold), color = QS.paperInk, modifier = Modifier.weight(1f))
            Icon(Icons.Filled.ChevronRight, null, tint = QS.paperInk)
        }
    }

    Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
        ImasStageStatTile(
            label = "獲得", modifier = Modifier.weight(1f),
            trailing = if (state.isNewBest) {
                {
                    ImasStageBadgeStamp(
                        title = "自己ベスト", detail = state.previousBest?.let { "$it → ${result.points}" }, appeared = appeared
                    )
                }
            } else null
        ) {
            Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                Text("${result.points}", style = QS.num(36), color = QS.ink)
                Text("/ ${result.maxPoints} pt", style = QS.text(12, FontWeight.Bold), color = QS.dim)
            }
        }
        ImasStageStatTile(label = "回答", modifier = Modifier.weight(1f)) {
            Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                Text("${state.rows.size}", style = QS.num(36), color = QS.ink)
                Text("曲", style = QS.text(12, FontWeight.Bold), color = QS.dim)
            }
        }
    }

    if (state.rows.isNotEmpty()) {
        // 回答の振り返り (遊んでいたときと同じ盤面。行をタップすると内訳が開く)。
        Text("回答の盤面", style = QS.text(12, FontWeight.Bold), color = QS.dim)
        SongGuessBoard(rows = state.rows, opening = game.opening)
    }

    Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.padding(top = 4.dp)) {
        QuizStageSecondaryButton("一覧へ", modifier = Modifier.weight(1f), onClick = onClose)
        QuizStagePrimaryButton("新しい問題", modifier = Modifier.weight(1.4f), icon = Icons.Filled.Refresh, onClick = onReplay)
    }
    ImasStageInfoRow(
        icon = Icons.Filled.Explore,
        title = "着想元: ${SongGuessCredit.TITLE}",
        detail = "${SongGuessCredit.AUTHOR}のクイズを参考に作りました",
        showsChevron = true,
        onClick = onCredit,
        modifier = Modifier.padding(top = 4.dp)
    )
    Spacer(Modifier.size(0.dp))
}
