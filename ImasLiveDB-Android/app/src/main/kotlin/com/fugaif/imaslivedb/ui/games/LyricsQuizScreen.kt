package com.fugaif.imaslivedb.ui.games

import android.app.Application
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.FormatQuote
import androidx.compose.material.icons.filled.WifiOff
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewModelScope
import androidx.lifecycle.viewmodel.compose.viewModel
import com.fugaif.imaslivedb.data.games.GameKind
import com.fugaif.imaslivedb.data.games.QuizStagePlay
import com.fugaif.imaslivedb.data.games.QuizSuspended
import com.fugaif.imaslivedb.data.games.answeredCaption
import com.fugaif.imaslivedb.data.games.longestStreak
import com.fugaif.imaslivedb.data.games.streak
import com.fugaif.imaslivedb.data.games.streakBrokeAt
import com.fugaif.imaslivedb.data.lyrics.LyricLineKind
import com.fugaif.imaslivedb.data.lyrics.LyricsFeature
import com.fugaif.imaslivedb.data.lyrics.LyricsFocusRequest
import com.fugaif.imaslivedb.data.lyrics.LyricsResult
import com.fugaif.imaslivedb.data.model.SongWithArtists
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.components.ArtworkImage
import com.fugaif.imaslivedb.ui.components.LyricsLicenseNotice
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyState
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyStateKind
import com.fugaif.imaslivedb.ui.designsystem.ImasInlineLoading
import com.fugaif.imaslivedb.ui.designsystem.ImasStageInfoRow
import com.fugaif.imaslivedb.ui.theme.QS
import com.fugaif.imaslivedb.ui.theme.QSLyric
import kotlin.random.Random
import kotlinx.coroutines.Deferred
import kotlinx.coroutines.async
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import uniffi.imas_core.LyricsQuizExcerpt
import uniffi.imas_core.LyricsQuizHintKind
import uniffi.imas_core.LyricsQuizHintState
import uniffi.imas_core.LyricsQuizLine
import uniffi.imas_core.LyricsQuizMode
import uniffi.imas_core.LyricsQuizQuestion
import uniffi.imas_core.QuizSessionResult
import uniffi.imas_core.QuizTally
import uniffi.imas_core.compactSingerLabel
import uniffi.imas_core.lyricsQuizAnswer
import uniffi.imas_core.lyricsQuizExcerpt
import uniffi.imas_core.lyricsQuizHintState
import uniffi.imas_core.lyricsQuizSession
import uniffi.imas_core.lyricsQuizSessionResult

// =============================================================================
// 歌詞クイズ (曲名当て / 続きはどれ)。iOS LyricsQuizView の移植。
// ヒント式段階採点はソロ曲クイズと同じ。
//
// 出題順・曲名当ての 4 択・歌詞のどこを出すか・続きはどれの 4 択・採点は imas-core の
// `domain/lyrics_quiz.rs` にあり、iOS と同じ実装を共有する。
// ここに残すのは描画・歌詞の取得・シード調達だけ。
//
// ⚠️ JASRAC 許諾の条件 (一括ダウンロードできない形式) を守るため:
// - 歌詞は**出題のたびに 1 曲ずつ**取る。先読みは「次の 1 問」まで。
// - 歌詞の断片は表示中の問題 (と先読みした 1 問) にだけ持つ。振り返り・リザルト・シェア・
//   途中経過の保存は曲名だけで組み、歌詞を載せない。
// - 解答後に歌詞全体を見たい人には、曲の歌詞タブを**押したときだけ**開く。持ち回すのは行 id だけ。
// =============================================================================

/** 歌詞が届いて出題できる状態になった 1 問。 */
data class LyricsQuizPrepared(
    /** 出題順の中の位置 (次の曲を探す起点)。 */
    val cursor: Int,
    val question: LyricsQuizQuestion,
    val excerpt: LyricsQuizExcerpt,
    /** 歌詞タブで示す行の id (出題行、続きはどれは正解の行も)。本文は持たない。 */
    val focusLineIds: List<String>,
    val answerSong: SongWithArtists,
    /** 4 択。id は採点に渡すキー (曲名当て = 曲 id / 続きはどれ = 位置)。 */
    val choices: List<QuizStageChoice>
)

enum class LyricsQuizPhase { LOADING, PLAYING, FAILED, EXHAUSTED, NEEDS_LOGIN }

data class LyricsQuizUiState(
    val phase: LyricsQuizPhase = LyricsQuizPhase.LOADING,
    val current: LyricsQuizPrepared? = null,
    val selectedKey: String? = null,
    /** この問題で開いたヒントの枚数 (ヒントは順番に開く)。 */
    val revealed: Int = 0,
    val hint: LyricsQuizHintState = LyricsQuizHintState(currentValue = 0u, shown = emptyList(), nextHint = null),
    /** ヒントの段階ごとの獲得点 (0 枚 / 1 枚 / …)。メーターの元値とタイルの「−n」に使う。 */
    val stageValues: List<Int> = emptyList(),
    val tally: QuizTally = QuizTally(asked = 0u, correct = 0u, points = 0u),
    val isLastQuestion: Boolean = false,
    /** 各問の記録 (ペンライト・連続正解・見直す)。歌詞は持たない。 */
    val plays: List<QuizStagePlay> = emptyList(),
    val verdict: QuizVerdict? = null,
    val scoreBefore: Int = 0,
    val result: QuizSessionResult? = null,
    val isNewBest: Boolean = false,
    val previousBest: Int? = null,
    /** 遊んだ曲のジャケット (シェア画像の背景)。遊んだ順・重複なし。 */
    val artworkUrls: List<String> = emptyList()
)

class LyricsQuizViewModel(
    app: Application,
    private val mode: LyricsQuizMode,
    private val selectedBrandIds: Set<String>,
    /** つづきから。最初の 1 回だけ使う (「もう一度」は新しいセッション)。 */
    private var resume: QuizSuspended? = null
) : AndroidViewModel(app) {
    private val songRepository = AppModule.from(app).songRepository
    private val lyricsApi = AppModule.from(app).lyricsApi
    private val progressStore = AppModule.from(app).gameProgressStore
    private val resumeStore = AppModule.from(app).quizResumeStore

    private val _uiState = MutableStateFlow(LyricsQuizUiState())
    val uiState: StateFlow<LyricsQuizUiState> = _uiState.asStateFlow()

    /** 同梱 SQLite の曲 (出題の index 参照元)。コアが返す index はこの配列の位置を指す。 */
    private var songs: List<SongWithArtists> = emptyList()
    private var publishedIds: List<String>? = null
    private var questions: List<LyricsQuizQuestion> = emptyList()
    private var seed: ULong = 0u
    /** このセッションの最初の問題を探し始める位置 (つづきからは続きの位置)。 */
    private var firstIndex = 0
    /** 次の 1 問の先読み (解答中に取っておき、「次の問題」で待たせない)。 */
    private var prefetch: Deferred<Prepare>? = null

    private sealed interface Prepare {
        data class Ready(val prepared: LyricsQuizPrepared) : Prepare
        /** 出題できる曲が残っていない。 */
        data object Exhausted : Prepare
        data object Failed : Prepare
        data object NeedsLogin : Prepare
    }

    init { loadAndStart() }

    private fun loadAndStart() {
        viewModelScope.launch {
            _uiState.value = _uiState.value.copy(phase = LyricsQuizPhase.LOADING)
            if (songs.isEmpty()) songs = runCatching { songRepository.fetchSongs() }.getOrDefault(emptyList())
            publishedIds = lyricsApi.publishedSongIds()?.toList()
            if (publishedIds == null) {
                _uiState.value = _uiState.value.copy(phase = LyricsQuizPhase.FAILED)
            } else {
                startSession()
            }
        }
    }

    private fun startSession() {
        prefetch?.cancel()
        prefetch = null
        // つづきからは保存したシードで同じ出題順を作り直し、続きの位置から歌詞を取りに行く。
        val saved = resume
        resume = null
        if (saved != null) {
            seed = saved.seed
        } else {
            seed = Random.Default.nextLong().toULong()
            resumeStore.clear(GameKind.lyricsQuiz)
        }
        questions = lyricsQuizSession(
            songs = lyricsQuizSongRefs(songs),
            publishedSongIds = publishedIds.orEmpty(),
            selectedBrandIds = selectedBrandIds.toList(),
            seed = seed
        )
        firstIndex = saved?.nextIndex ?: 0
        _uiState.value = LyricsQuizUiState(
            tally = saved?.tally ?: QuizTally(asked = 0u, correct = 0u, points = 0u),
            plays = saved?.plays.orEmpty()
        )
        loadFirst(resuming = saved != null)
    }

    private fun loadFirst(resuming: Boolean = false) {
        _uiState.value = _uiState.value.copy(phase = LyricsQuizPhase.LOADING)
        viewModelScope.launch {
            when (val p = prepare(firstIndex)) {
                is Prepare.Ready -> show(p.prepared)
                // 続きの曲が残っていない (最後まで答えてから閉じていた)。ここまでの成績で結果へ。
                Prepare.Exhausted ->
                    if (resuming && _uiState.value.tally.asked > 0u) finish()
                    else _uiState.value = _uiState.value.copy(phase = LyricsQuizPhase.EXHAUSTED)
                Prepare.Failed -> _uiState.value = _uiState.value.copy(phase = LyricsQuizPhase.FAILED)
                Prepare.NeedsLogin -> _uiState.value = _uiState.value.copy(phase = LyricsQuizPhase.NEEDS_LOGIN)
            }
        }
    }

    fun retry() {
        val current = _uiState.value.current
        when {
            publishedIds == null -> loadAndStart()
            // 次の問題の取得で失敗した。解答済みの画面に戻して先読みをやり直す。
            current != null -> {
                _uiState.value = _uiState.value.copy(phase = LyricsQuizPhase.PLAYING)
                startPrefetch(current.cursor)
            }
            else -> loadFirst()
        }
    }

    private fun startPrefetch(after: Int) {
        prefetch?.cancel()
        prefetch = viewModelScope.async { prepare(after + 1) }
    }

    /**
     * [start] 以降の曲を順に試し、出題できる最初の 1 問を返す。
     * 歌詞が無い・出題に向かない曲は飛ばす。取得は 1 リクエスト 1 曲。
     */
    private suspend fun prepare(start: Int): Prepare {
        var cursor = start
        while (cursor < questions.size) {
            val q = questions[cursor]
            val s = songs.getOrNull(q.song.toInt())
            if (s != null) {
                when (val r = lyricsApi.lyrics(s.song.id)) {
                    is LyricsResult.Loaded -> {
                        val lines = r.lyrics.lines
                        val excerpt = lyricsQuizExcerpt(
                            lines = lines.map { LyricsQuizLine(text = it.text, isLyric = it.kind == LyricLineKind.LYRIC) },
                            songTitle = s.song.title,
                            hasSinger = singerSource(s).isNotEmpty(),
                            mode = mode,
                            seed = Random.Default.nextLong().toULong()
                        )
                        if (excerpt != null) {
                            return Prepare.Ready(
                                LyricsQuizPrepared(
                                    cursor = cursor, question = q, excerpt = excerpt,
                                    focusLineIds = excerpt.focusLines.mapNotNull { lines.getOrNull(it.toInt())?.id },
                                    answerSong = s, choices = choices(q, excerpt)
                                )
                            )
                        }
                    }
                    LyricsResult.NeedsLogin -> return Prepare.NeedsLogin
                    is LyricsResult.Failed -> return Prepare.Failed
                    // 歌詞が無い・出せない曲は飛ばす。
                    LyricsResult.NotFound, LyricsResult.NotLicensed -> Unit
                }
            }
            cursor += 1
        }
        return Prepare.Exhausted
    }

    private fun choices(q: LyricsQuizQuestion, excerpt: LyricsQuizExcerpt): List<QuizStageChoice> = when (mode) {
        LyricsQuizMode.TITLE -> q.choices.mapNotNull { i ->
            songs.getOrNull(i.toInt())?.let { QuizStageChoice(it.song.id, it.song.title) }
        }
        LyricsQuizMode.NEXT_LINE -> excerpt.choices.mapIndexed { i, text -> QuizStageChoice(i.toString(), text) }
    }

    private fun answerKey(p: LyricsQuizPrepared): String = when (mode) {
        LyricsQuizMode.TITLE -> p.answerSong.song.id
        LyricsQuizMode.NEXT_LINE -> p.excerpt.answer.toString()
    }

    private fun show(p: LyricsQuizPrepared) {
        _uiState.value = withHint(
            _uiState.value.copy(
                current = p, selectedKey = null, verdict = null, revealed = 0, phase = LyricsQuizPhase.PLAYING
            )
        )
    }

    private fun withHint(state: LyricsQuizUiState): LyricsQuizUiState {
        val hints = state.current?.excerpt?.hints.orEmpty()
        return state.copy(
            hint = lyricsQuizHintState(hints, state.revealed.toUInt(), state.selectedKey != null),
            stageValues = (0..hints.size).map {
                lyricsQuizHintState(hints, it.toUInt(), false).currentValue.toInt()
            }
        )
    }

    /** 次のヒントを開く (順番に開く。段階はコアが持つ)。 */
    fun openHint() {
        val s = _uiState.value
        val hints = s.current?.excerpt?.hints ?: return
        if (s.selectedKey != null || s.revealed >= hints.size) return
        _uiState.value = withHint(s.copy(revealed = s.revealed + 1))
    }

    fun pick(choice: QuizStageChoice) {
        val s = _uiState.value
        val p = s.current ?: return
        if (s.selectedKey != null) return
        val outcome = lyricsQuizAnswer(
            revealed = s.revealed.toUInt(), picked = choice.id, answer = answerKey(p), before = s.tally
        )
        val song = p.answerSong.song
        val number = s.plays.size + 1
        // 振り返り・結果は曲名だけで組む (歌詞は載せない)。続きはどれの正しい行は、
        // いま表示中の問題の判定カードにだけ出す。
        val correctLine = if (mode == LyricsQuizMode.NEXT_LINE) p.excerpt.choices.getOrNull(p.excerpt.answer.toInt()) else null
        val picked = if (mode == LyricsQuizMode.TITLE && !outcome.isCorrect) choice.title else null
        _uiState.value = withHint(
            s.copy(
                selectedKey = choice.id,
                tally = outcome.tally,
                isLastQuestion = outcome.isLastQuestion,
                scoreBefore = s.tally.points.toInt(),
                plays = s.plays + QuizStagePlay(
                    number = number, isCorrect = outcome.isCorrect,
                    answerName = song.title, answerHex = null, pickedName = picked
                ),
                verdict = QuizVerdict(
                    isCorrect = outcome.isCorrect, number = number,
                    answerName = song.title, answerHex = null,
                    earned = outcome.earnedPoints.toInt(), base = s.stageValues.firstOrNull() ?: 0,
                    hints = outcome.revealedHints.toInt(), pickedName = picked,
                    detail = correctLine?.let { L10n.Games.lyricsNextLine(line = it).text() } ?: singerText(p.answerSong)
                ),
                artworkUrls = (s.artworkUrls + listOfNotNull(song.artworkUrl?.takeIf { it.isNotEmpty() })).distinct()
            )
        )
        if (!outcome.isLastQuestion) startPrefetch(p.cursor)
        // 1 問答えるたびに途中経過を残す。保存するのは出題順の位置と曲名だけ (歌詞は残さない)。
        val after = _uiState.value
        resumeStore.save(
            QuizSuspended(
                kind = GameKind.lyricsQuiz, seed = seed, brandIds = selectedBrandIds.toList(),
                nextIndex = p.cursor + 1, asked = after.tally.asked.toInt(), correct = after.tally.correct.toInt(),
                points = after.tally.points.toInt(), plays = after.plays, total = QUIZ_SESSION_LENGTH,
                lyricsMode = LyricsQuizModeSetting.entries.first { it.core == mode }.raw
            )
        )
    }

    fun nextQuestion() {
        val pending = prefetch ?: return
        _uiState.value = _uiState.value.copy(phase = LyricsQuizPhase.LOADING)
        viewModelScope.launch {
            val next = pending.await()
            if (prefetch === pending) prefetch = null
            when (next) {
                is Prepare.Ready -> show(next.prepared)
                // 予備の曲も尽きた。ここまでの成績で結果へ。
                Prepare.Exhausted -> {
                    _uiState.value = _uiState.value.copy(phase = LyricsQuizPhase.EXHAUSTED)
                    finish()
                }
                Prepare.Failed -> _uiState.value = _uiState.value.copy(phase = LyricsQuizPhase.FAILED)
                Prepare.NeedsLogin -> _uiState.value = _uiState.value.copy(phase = LyricsQuizPhase.NEEDS_LOGIN)
            }
        }
    }

    fun finish() {
        prefetch?.cancel()
        prefetch = null
        val s = _uiState.value
        val result = lyricsQuizSessionResult(s.tally)
        resumeStore.clear(GameKind.lyricsQuiz)
        val previousBest = progressStore.previousBestScore(GameKind.lyricsQuiz)
        val isNewBest = s.tally.asked > 0u && progressStore.recordResult(
            GameKind.lyricsQuiz, score = result.points.toInt(), outOf = result.outOf.toInt()
        ).isNewBest
        _uiState.value = s.copy(result = result, verdict = null, isNewBest = isNewBest, previousBest = previousBest)
    }

    fun restart() = startSession()

    /** 「歌詞で出題箇所を見る」。曲の画面に、歌詞タブで開いて印を付ける行 id を預ける。 */
    fun requestLyricsFocus(p: LyricsQuizPrepared) = LyricsFocusRequest.set(p.answerSong.song.id, p.focusLineIds)

    override fun onCleared() {
        prefetch?.cancel()
    }

    class Factory(
        private val app: Application,
        private val mode: LyricsQuizMode,
        private val selectedBrandIds: Set<String>,
        private val resume: QuizSuspended? = null
    ) : ViewModelProvider.Factory {
        @Suppress("UNCHECKED_CAST")
        override fun <T : androidx.lifecycle.ViewModel> create(modelClass: Class<T>): T =
            LyricsQuizViewModel(app, mode, selectedBrandIds, resume) as T
    }
}

private fun singerSource(s: SongWithArtists): String = s.song.singerLabel?.takeIf { it.isNotEmpty() } ?: s.artistNames

/** 歌唱の名義。全体曲は全員の名前を抱えているので畳む (コアの規則)。 */
private fun singerText(s: SongWithArtists): String = compactSingerLabel(singerSource(s))

@Composable
fun LyricsQuizScreen(
    mode: LyricsQuizModeSetting,
    selectedBrandIds: Set<String>,
    onBack: () -> Unit,
    onOpenSong: (String) -> Unit,
    resume: QuizSuspended? = null,
    viewModel: LyricsQuizViewModel = viewModel(
        factory = LyricsQuizViewModel.Factory(
            LocalContext.current.applicationContext as Application, mode.core, selectedBrandIds, resume
        )
    )
) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()
    val result = state.result
    val verdict = state.verdict
    val current = state.current
    val header = when {
        result != null -> QuizStageHeader.Result(result.questions.toInt())
        current == null -> QuizStageHeader.None
        else -> QuizStageHeader.Question(
            current = minOf(state.plays.size + if (verdict == null) 1 else 0, QUIZ_SESSION_LENGTH),
            total = QUIZ_SESSION_LENGTH, points = state.tally.points.toInt()
        )
    }

    QuizStageScaffold(
        title = if (mode == LyricsQuizModeSetting.TITLE) L10n.Games.lyricsTitle.resolve() else L10n.Games.lyricsNextTitle.resolve(),
        header = header,
        onClose = onBack,
        scrollKey = state.plays.size to (verdict == null),
        trailing = {
            if (result != null) {
                // 画像にも文面にも歌詞は載せない (曲名と正誤だけ)。
                QuizStageShareButton(
                    cardTitle = L10n.Games.lyricsTitle.resolve(), shareName = QuizShareName.lyricsQuiz(mode), result = result,
                    plays = state.plays, isNewBest = state.isNewBest, fileNamePrefix = "lyrics_quiz",
                    subtitle = mode.label, artworkUrls = state.artworkUrls
                )
            }
        }
    ) {
        when {
            result != null -> QuizStageResultView(
                result = result, isNewBest = state.isNewBest, previousBest = state.previousBest,
                slots = state.plays.penlights(total = result.questions.toInt(), answering = false),
                longestStreak = state.plays.longestStreak, misses = state.plays.misses,
                onReplay = { viewModel.restart() }, onClose = onBack
            )
            state.phase == LyricsQuizPhase.LOADING && current == null -> ImasInlineLoading(tint = QS.ink)
            state.phase == LyricsQuizPhase.FAILED -> ImasEmptyState(
                icon = Icons.Filled.WifiOff, title = L10n.Games.lyricsFetchFailed.resolve(),
                message = L10n.Games.lyricsFetchFailedNote.resolve(),
                actionTitle = L10n.Common.actionRetry.resolve(), onAction = { viewModel.retry() }
            )
            state.phase == LyricsQuizPhase.NEEDS_LOGIN -> ImasEmptyState(
                ImasEmptyStateKind.SIGN_IN_REQUIRED, title = L10n.Songs.lyricsTabSignIn.resolve(),
                message = L10n.Games.lyricsSignInNote.resolve()
            )
            state.phase == LyricsQuizPhase.EXHAUSTED && current == null ->
                ImasEmptyState(Icons.Filled.FormatQuote, L10n.Games.lyricsEmpty.resolve())
            current != null -> {
                QuizStageProgress(
                    slots = state.plays.penlights(total = QUIZ_SESSION_LENGTH, answering = verdict == null),
                    caption = state.plays.answeredCaption(QUIZ_SESSION_LENGTH),
                    streak = state.plays.streak, streakBrokeAt = state.plays.streakBrokeAt
                )
                if (verdict != null) {
                    QuizVerdictCard(verdict)
                    QuizVerdictStats(before = state.scoreBefore, after = state.tally.points.toInt(), streak = state.plays.streak)
                    if (LyricsFeature.isAvailable && current.focusLineIds.isNotEmpty()) {
                        // 「どこの歌詞だったか」を確かめる入口。押したときだけ歌詞を取りに行く。
                        ImasStageInfoRow(
                            icon = Icons.Filled.FormatQuote, title = L10n.Games.lyricsOpen.resolve(),
                            detail = L10n.Games.lyricsOpenNote.resolve(), showsChevron = true
                        ) {
                            viewModel.requestLyricsFocus(current)
                            onOpenSong(current.answerSong.song.id)
                        }
                    }
                    if (!verdict.isCorrect) QuizVerdictFootnote()
                    if (state.phase == LyricsQuizPhase.LOADING) {
                        // 次の曲の歌詞がまだ届いていない (先読みが間に合わなかった)。
                        ImasStageInfoRow(icon = Icons.Filled.FormatQuote, title = L10n.Games.lyricsLoadingNext.resolve(), isLoading = true)
                    } else {
                        QuizStageNextButton(
                            isLastQuestion = state.isLastQuestion || state.phase == LyricsQuizPhase.EXHAUSTED,
                            onNext = { viewModel.nextQuestion() }, onFinish = { viewModel.finish() }
                        )
                    }
                } else {
                    LyricTicket(mode, current, state) { viewModel.openHint() }
                    val hidden = if (LyricsQuizHintKind.FIFTY_FIFTY in state.hint.shown) {
                        current.excerpt.fiftyFiftyHidden.map { it.toString() }.toSet()
                    } else {
                        emptySet()
                    }
                    QuizStageChoiceGrid(
                        choices = current.choices,
                        columns = if (mode == LyricsQuizModeSetting.NEXT_LINE) 1 else 2,
                        eliminated = hidden
                    ) { viewModel.pick(it) }
                }
            }
        }
        LyricsLicenseNotice()
    }
}

/** 歌詞の 1 節を大きく載せたチケット。ヒントで前後の行が開く。 */
@Composable
private fun LyricTicket(
    mode: LyricsQuizModeSetting,
    p: LyricsQuizPrepared,
    state: LyricsQuizUiState,
    onOpenHint: () -> Unit
) {
    val shown = state.hint.shown
    val song = p.answerSong.song
    QuizTicket {
        QuizTicketTitleBlock(
            label = "LYRIC",
            question = if (mode == LyricsQuizModeSetting.TITLE) L10n.Games.lyricsQuestionTitle.resolve() else L10n.Games.lyricsQuestionNext.resolve(),
            value = state.hint.currentValue.toInt(), base = state.stageValues.firstOrNull() ?: 0
        ) {
            // 続きはどれは曲を明かして出題する (知っている曲の続きを当てる遊び)。
            if (mode == LyricsQuizModeSetting.NEXT_LINE) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(QSLyric.artworkGap)
                ) {
                    ArtworkImage(url = song.artworkUrl, size = QSLyric.artwork, songTitle = song.title, songId = song.id)
                    Text(
                        song.title, style = QS.text(15, FontWeight.Black), color = QS.paperInk,
                        maxLines = 2, overflow = TextOverflow.Ellipsis
                    )
                }
            }
            Row(
                horizontalArrangement = Arrangement.spacedBy(QSLyric.quoteGap),
                modifier = Modifier.padding(vertical = QSLyric.blockInset)
            ) {
                Text(
                    "“", style = QS.num(56, FontWeight.Black), color = QS.paperDash,
                    modifier = Modifier.height(QSLyric.quoteHeight).clearAndSetSemantics { }
                )
                Column(
                    verticalArrangement = Arrangement.spacedBy(QSLyric.lineGap),
                    modifier = Modifier.weight(1f).padding(top = QSLyric.blockInset)
                ) {
                    val context = p.excerpt.contextLine
                    if (mode == LyricsQuizModeSetting.NEXT_LINE && LyricsQuizHintKind.PREVIOUS_LINE in shown && context != null) {
                        LyricLineText(context, emphasized = false)
                    }
                    LyricLineText(p.excerpt.prompt, emphasized = true)
                    if (mode == LyricsQuizModeSetting.TITLE && LyricsQuizHintKind.NEXT_LINE in shown && context != null) {
                        LyricLineText(context, emphasized = false)
                    }
                    if (mode == LyricsQuizModeSetting.NEXT_LINE) {
                        Text("？？？", style = QS.text(20, FontWeight.Black), color = QS.paperMuted)
                    }
                }
            }
        }
        val hints = p.excerpt.hints
        if (hints.isNotEmpty()) {
            QuizTicketNotch()
            QuizTicketHintTiles(
                tiles = hints.mapIndexed { i, kind ->
                    // ヒントは順番に開く。開いたもの / 次に開けるもの / まだ開けないもの。
                    val cost = (state.stageValues.getOrNull(i) ?: 0) - (state.stageValues.getOrNull(i + 1) ?: 0)
                    val phase = when {
                        i < state.revealed -> QuizHintPhase.Open(
                            when (kind) {
                                LyricsQuizHintKind.SINGER -> singerText(p.answerSong).ifEmpty { "—" }
                                LyricsQuizHintKind.FIFTY_FIFTY -> L10n.Games.lyricsHintFiftyOpen.resolve()
                                LyricsQuizHintKind.NEXT_LINE, LyricsQuizHintKind.PREVIOUS_LINE -> L10n.Games.hintShown.resolve()
                            }
                        )
                        i == state.revealed -> QuizHintPhase.Available(cost, onOpenHint)
                        else -> QuizHintPhase.Locked(cost)
                    }
                    QuizHintTileSpec(key = kind.name, title = kind.title(), phase = phase)
                }
            )
        }
    }
}

/** 歌詞 1 行。出題行は大きく、ヒントで開いた行は控えめに出す。 */
@Composable
private fun LyricLineText(text: String, emphasized: Boolean) {
    Text(
        text,
        style = QS.text(if (emphasized) 22 else 16, if (emphasized) FontWeight.Black else FontWeight.Bold),
        color = if (emphasized) QS.paperInk else QS.paperSub,
        modifier = Modifier.fillMaxWidth()
    )
}

private fun LyricsQuizHintKind.title(): String = when (this) {
    LyricsQuizHintKind.NEXT_LINE -> L10n.Games.lyricsHintNext.text()
    LyricsQuizHintKind.SINGER -> L10n.Games.lyricsHintSinger.text()
    LyricsQuizHintKind.PREVIOUS_LINE -> L10n.Games.lyricsHintPrevious.text()
    LyricsQuizHintKind.FIFTY_FIFTY -> L10n.Games.lyricsHintFifty.text()
}
