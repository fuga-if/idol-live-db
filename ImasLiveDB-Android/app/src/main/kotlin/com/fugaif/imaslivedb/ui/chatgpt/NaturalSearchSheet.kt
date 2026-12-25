package com.fugaif.imaslivedb.ui.chatgpt

import android.util.Log
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.imePadding
import androidx.compose.material.icons.filled.FilterList
import androidx.compose.runtime.mutableStateListOf
import com.fugaif.imaslivedb.ui.designsystem.ImasChatBubble
import com.fugaif.imaslivedb.ui.designsystem.ImasChatComposer
import com.fugaif.imaslivedb.ui.designsystem.ImasChatContextChip
import com.fugaif.imaslivedb.ui.designsystem.ImasChatSender
import com.fugaif.imaslivedb.ui.designsystem.ImasChatStepDone
import com.fugaif.imaslivedb.ui.designsystem.ImasChatThinking
import com.fugaif.imaslivedb.ui.navigation.TopLevelTab
import com.fugaif.imaslivedb.ui.search.CrossTabSearch
import uniffi.imas_core.NaturalSearchTurn
import uniffi.imas_core.PickedSongs
import uniffi.imas_core.SearchChip
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.Search
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import com.fugaif.imaslivedb.data.model.EventWithDateRange
import com.fugaif.imaslivedb.data.model.Idol
import com.fugaif.imaslivedb.data.model.Song
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.player.PlaylistPlayback
import com.fugaif.imaslivedb.ui.components.ImasSongRow
import com.fugaif.imaslivedb.ui.designsystem.ImasButton
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonRole
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonSize
import com.fugaif.imaslivedb.ui.designsystem.ImasCardList
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyState
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyStateKind
import com.fugaif.imaslivedb.ui.designsystem.ImasEventRow
import com.fugaif.imaslivedb.ui.designsystem.ImasFormBackdrop
import com.fugaif.imaslivedb.ui.designsystem.ImasIconTileTone
import com.fugaif.imaslivedb.ui.designsystem.ImasIdolRow
import com.fugaif.imaslivedb.ui.designsystem.ImasNavRow
import com.fugaif.imaslivedb.ui.designsystem.ImasNote
import com.fugaif.imaslivedb.ui.designsystem.ImasRowTrailing
import com.fugaif.imaslivedb.ui.designsystem.ImasSection
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeaderStyle
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbar
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbarKind
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasText
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Job
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.launch
import uniffi.imas_core.NaturalSearchAnswer
import uniffi.imas_core.naturalSearchAccepts
import uniffi.imas_core.naturalSearchExamples

/** 結果の行から開く先 (アプリの本体の詳細画面。開く経路は AppNavigation が拾う)。 */
/** SHOW / UNIT は文で探すの結果には出ず、チャットの「開く」だけが使う。 */
enum class NaturalSearchKind { SONG, IDOL, EVENT, SHOW, UNIT }

data class NaturalSearchTarget(val kind: NaturalSearchKind, val id: String)

/**
 * 結果の行を押したときの「詳細を開いて」の依頼。iOS はシートの中に詳細を積むが、Android のシートは
 * ナビゲーションの外にあるので、シートを閉じて本体の側で開く (`CrossTabSearch` と同じ受け渡し)。
 */
object NaturalSearchOpen {
    private var _pending by mutableStateOf<NaturalSearchTarget?>(null)
    val pending: NaturalSearchTarget? get() = _pending

    fun request(kind: NaturalSearchKind, id: String) {
        _pending = NaturalSearchTarget(kind, id)
    }

    fun consume() {
        _pending = null
    }
}

/**
 * チャットの「画面を開く」(P名刺・収支など) の依頼。[NaturalSearchOpen] と同じ受け渡しで、
 * 本体のナビがプロデュースのタブの中で開く。iOS はシートの中に積む。
 */
object AssistantScreenOpen {
    private var _pending by mutableStateOf<com.fugaif.imaslivedb.data.chatgpt.AssistantScreen?>(null)
    val pending: com.fugaif.imaslivedb.data.chatgpt.AssistantScreen? get() = _pending

    fun request(screen: com.fugaif.imaslivedb.data.chatgpt.AssistantScreen) {
        _pending = screen
    }

    fun consume() {
        _pending = null
    }
}

/**
 * 楽曲一覧の検索欄から来たときの読み取り (最初の発言の下に小さく出す札)。
 * [chips] は拾えた札 (実線)、[unmatchedWords] は札にできなかった語 (点線)。
 */
data class NaturalSearchListContext(val chips: List<SearchChip>, val unmatchedWords: List<String>)

/** 「一覧で見る」の受け渡し (楽曲一覧の外から開いたとき)。楽曲のタブが受け取って札にする。 */
object NaturalSearchPicked {
    private var _pending by mutableStateOf<PickedSongs?>(null)
    val pending: PickedSongs? get() = _pending

    fun request(picked: PickedSongs) {
        _pending = picked
        // 楽曲のタブへ移る (検索欄の文は空にする)。
        CrossTabSearch.hand("", TopLevelTab.Songs)
    }

    fun consume(): PickedSongs? = _pending.also { _pending = null }
}

private sealed interface TurnState {
    /** 調べている途中。[steps] は届いた一言の順 (最後が今の一言)。 */
    data class Running(val steps: List<String>) : TurnState
    data class Done(val results: Results) : TurnState
    data class Failed(val message: String) : TurnState
}

private data class Turn(val id: Int, val question: String, val state: TurnState)

/** 実体化まで済んだ結果。並びはコアが返した id の順。 */
private data class Results(
    val interpretation: String,
    val songIds: List<String>,
    val songs: List<Song>,
    val idols: List<Idol>,
    val events: List<EventWithDateRange>,
    val unreadable: Boolean,
    /** 答えの下の入力欄に添える例 (コア)。 */
    val followUpHint: String?,
) {
    val isEmpty: Boolean get() = songs.isEmpty() && idols.isEmpty() && events.isEmpty()
}

/**
 * ChatGPTに聞く。利用者の ChatGPT プランでモデルに DB を引かせ、当たったものをいつもの行で出す。iOS `NaturalSearchSheet`。
 *
 * 会話の形: 利用者の文は右の紙片、返事は地の文。続けて聞くと前のやり取り (質問・読み取り・曲) をコアが積む。
 * 出すのはコアが「DB に実在する」と確かめた id の曲・アイドル・ライブだけで、行を押せばいつもの詳細へ進む。
 *
 * @param listContext 楽曲一覧から来たときの読み取り (最初の発言の下に札を出す)。他から開いたときは null。
 * @param onShowInList 「一覧で見る」。既定は楽曲のタブへ渡す ([NaturalSearchPicked])。
 * @param onOpen 行を押したとき。既定は [NaturalSearchOpen] へ依頼してシートを閉じる。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun NaturalSearchSheet(
    initialQuery: String,
    onDismiss: () -> Unit,
    onOpen: (NaturalSearchKind, String) -> Unit = { kind, id -> NaturalSearchOpen.request(kind, id) },
    listContext: NaturalSearchListContext? = null,
    onShowInList: (PickedSongs) -> Unit = { NaturalSearchPicked.request(it) },
) {
    val context = LocalContext.current
    val module = remember { AppModule.from(context) }
    val session by module.chatGptPlanService.state.collectAsState()
    val scope = rememberCoroutineScope()
    val autoRuns = remember { session.canUsePlan && naturalSearchAccepts(initialQuery) }
    var text by remember { mutableStateOf(if (autoRuns) "" else initialQuery) }
    val turns = remember { mutableStateListOf<Turn>() }
    var runJob by remember { mutableStateOf<Job?>(null) }
    var playFailed by remember { mutableStateOf(false) }
    val scroll = rememberScrollState()
    val isRunning = turns.lastOrNull()?.state is TurnState.Running

    fun update(id: Int, state: TurnState) {
        val index = turns.indexOfFirst { it.id == id }
        if (index >= 0) turns[index] = turns[index].copy(state = state)
    }

    fun ask(query: String) {
        if (!session.canUsePlan || !naturalSearchAccepts(query)) return
        runJob?.cancel()
        // 前のやり取り (答えが出たものだけ) を古い順に積む。
        val history = turns.mapNotNull { turn ->
            (turn.state as? TurnState.Done)?.let {
                NaturalSearchTurn(question = turn.question, interpretation = it.results.interpretation, songIds = it.results.songIds)
            }
        }
        // 失敗・止めた番は残さない (聞き直すと同じ文が並ぶため)。
        turns.removeAll { it.state !is TurnState.Done }
        val id = (turns.maxOfOrNull { it.id } ?: 0) + 1
        turns.add(Turn(id, query, TurnState.Running(emptyList())))
        text = ""
        runJob = scope.launch {
            try {
                val answer = module.naturalSearchRunner.run(query, history) { label ->
                    val steps = (turns.firstOrNull { it.id == id }?.state as? TurnState.Running)?.steps.orEmpty()
                    if (steps.lastOrNull() != label) update(id, TurnState.Running(steps + label))
                }
                update(id, TurnState.Done(materialize(module, answer)))
            } catch (e: CancellationException) {
                // 止めた・聞き直した。表示は呼んだ側が切り替えている。
                throw e
            } catch (e: Exception) {
                Log.e("NaturalSearch", "natural_search_failed: ${e.message}")
                update(id, TurnState.Failed(e.message ?: ""))
            }
        }
    }

    fun stop() {
        runJob?.cancel()
        runJob = null
        val running = turns.lastOrNull()?.takeIf { it.state is TurnState.Running } ?: return
        turns.remove(running)
        // 止めた文は入力欄に戻す (言い直せるように)。
        text = running.question
    }

    LaunchedEffect(Unit) { if (autoRuns) ask(initialQuery) }
    DisposableEffect(Unit) { onDispose { runJob?.cancel() } }
    LaunchedEffect(turns.size, turns.lastOrNull()?.state) { scroll.animateScrollTo(scroll.maxValue) }

    fun close() {
        runJob?.cancel()
        onDismiss()
    }

    val lastDone = (turns.lastOrNull()?.state as? TurnState.Done)?.results
    val composerPrompt = lastDone?.followUpHint?.let { L10n.Assistant.searchFollowUpExample(example = it).resolve() } ?: L10n.Assistant.searchFollowUp.resolve()

    ModalBottomSheet(
        onDismissRequest = { close() },
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = DS.bg,
    ) {
        ImasFormBackdrop(Modifier.fillMaxSize().imePadding()) {
            Column(Modifier.fillMaxSize()) {
                ImasSheetToolbar(ImasSheetToolbarKind.Read(onClose = { close() }), title = L10n.Songs.listAskChatgpt.resolve())
                Column(
                    Modifier
                        .weight(1f)
                        .fillMaxWidth()
                        .verticalScroll(scroll)
                        .padding(horizontal = DS.Space.screen)
                        .padding(bottom = DS.Space.section),
                    verticalArrangement = Arrangement.spacedBy(DS.Space.section),
                ) {
                    when {
                        !session.canUsePlan -> ImasEmptyState(
                            icon = Icons.Filled.Search,
                            title = L10n.Assistant.needConnectTitle.resolve(),
                            message = L10n.Assistant.needConnectMessage.resolve(),
                        )
                        turns.isEmpty() -> Examples(onExample = { ask(it) })
                        else -> turns.forEachIndexed { index, turn ->
                            TurnView(
                                turn = turn,
                                listContext = if (index == 0) listContext else null,
                                onRetry = { ask(turn.question) },
                                onOpen = { kind, id -> close(); onOpen(kind, id) },
                                playFailed = playFailed,
                                onPlayAll = { songs ->
                                    scope.launch { playFailed = !PlaylistPlayback.play(module.lyricsPlayback, songs) }
                                },
                                onShowInList = { results ->
                                    val label = results.interpretation.ifBlank { turn.question }
                                    close()
                                    onShowInList(PickedSongs(label = label, songIds = results.songs.map { it.id }))
                                },
                            )
                        }
                    }
                }
                if (session.canUsePlan) {
                    ImasChatComposer(
                        prompt = composerPrompt,
                        text = text,
                        onTextChange = { text = it },
                        canSend = !isRunning && naturalSearchAccepts(text),
                        onSend = { ask(text) },
                        isRunning = isRunning,
                        onStop = { stop() },
                    )
                }
            }
        }
    }
}

@Composable
private fun TurnView(
    turn: Turn,
    listContext: NaturalSearchListContext?,
    onRetry: () -> Unit,
    onOpen: (NaturalSearchKind, String) -> Unit,
    playFailed: Boolean,
    onPlayAll: (List<Song>) -> Unit,
    onShowInList: (Results) -> Unit,
) {
    Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(DS.Space.gapLoose)) {
        Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.End, verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
            ImasChatBubble(turn.question)
            if (listContext != null) ListContextChips(listContext)
        }
        when (val state = turn.state) {
            is TurnState.Running -> Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
                ImasChatSender("ChatGPT")
                state.steps.dropLast(1).forEach { ImasChatStepDone(it) }
                ImasChatThinking(state.steps.lastOrNull() ?: L10n.Assistant.searchSearching.resolve())
            }
            is TurnState.Done -> Answer(state.results, onOpen, playFailed, onPlayAll, onShowInList)
            is TurnState.Failed -> ImasEmptyState(
                kind = ImasEmptyStateKind.FAILED,
                title = L10n.Assistant.searchFailed.resolve(),
                message = state.message,
                actionTitle = L10n.Assistant.retry.resolve(),
                onAction = onRetry,
            )
        }
    }
}

/** 楽曲一覧から渡した札 (拾えた札は実線、拾えなかった語は点線) と断り書き。 */
@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun ListContextChips(listContext: NaturalSearchListContext) {
    if (listContext.chips.isEmpty() && listContext.unmatchedWords.isEmpty()) return
    FlowRow(
        horizontalArrangement = Arrangement.spacedBy(DS.Space.gap, Alignment.End),
        verticalArrangement = Arrangement.spacedBy(DS.Space.gap),
    ) {
        listContext.chips.forEach { chip ->
            ImasChatContextChip(listOf(chip.kind, chip.name).filter { it.isNotEmpty() }.joinToString(" "), matched = true)
        }
        listContext.unmatchedWords.forEach { word -> ImasChatContextChip(word, matched = false) }
    }
    ImasText(L10n.Assistant.searchContext.resolve(), role = ImasTextRole.META, color = DS.ink3)
}

@Composable
private fun Examples(onExample: (String) -> Unit) {
    val examples = remember { naturalSearchExamples() }
    ImasSection(L10n.Assistant.examples.resolve(), style = ImasSectionHeaderStyle.SMALL) {
        ImasCardList {
            examples.forEach { example ->
                ImasNavRow(title = example, icon = Icons.Filled.Search, iconTone = ImasIconTileTone.NEUTRAL, onClick = { onExample(example) })
            }
        }
    }
}

@Composable
private fun Answer(
    results: Results,
    onOpen: (NaturalSearchKind, String) -> Unit,
    playFailed: Boolean,
    onPlayAll: (List<Song>) -> Unit,
    onShowInList: (Results) -> Unit,
) {
    Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(DS.Space.gapLoose)) {
        ImasChatSender("ChatGPT")
        if (results.interpretation.isNotEmpty()) {
            Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
                ImasText(results.interpretation, role = ImasTextRole.CARD_TITLE, modifier = Modifier.weight(1f, fill = false))
                if (results.songs.isNotEmpty()) ImasText(L10n.Assistant.searchSongCount(count = results.songs.size).resolve(), role = ImasTextRole.NOTE, color = DS.ink3)
            }
        }
        if (results.isEmpty) {
            ImasEmptyState(
                kind = ImasEmptyStateKind.NO_RESULTS,
                title = if (results.unreadable) L10n.Assistant.searchUnreadableTitle.resolve() else L10n.Assistant.searchEmptyTitle.resolve(),
                message = L10n.Assistant.searchHint.resolve(),
            )
        }
        if (results.songs.isNotEmpty()) {
            ImasCardList {
                results.songs.forEach { song ->
                    ImasSongRow(song = song, trailing = ImasRowTrailing.Chevron, onClick = { onOpen(NaturalSearchKind.SONG, song.id) })
                }
            }
            if (playFailed) ImasNote(L10n.Playlists.playNeedSubscription.resolve())
            Row(horizontalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
                // 当たった曲はそのまま続けて流せる (並びはコアが返した順)。
                ImasButton(title = L10n.Assistant.playAll.resolve(), onClick = { onPlayAll(results.songs) }, icon = Icons.Filled.PlayArrow, size = ImasButtonSize.SMALL)
                ImasButton(
                    title = L10n.Assistant.searchShowInList.resolve(),
                    onClick = { onShowInList(results) },
                    icon = Icons.Filled.FilterList,
                    role = ImasButtonRole.SECONDARY,
                    size = ImasButtonSize.SMALL,
                )
            }
            ImasText(L10n.Assistant.searchShowInListNote.resolve(), role = ImasTextRole.META, color = DS.ink3)
        }
        if (results.idols.isNotEmpty()) {
            ImasSection(L10n.Assistant.searchIdols.resolve(), count = L10n.Assistant.searchIdolCount(count = results.idols.size).resolve()) {
                ImasCardList {
                    results.idols.forEach { idol ->
                        ImasIdolRow(idol = idol, trailing = ImasRowTrailing.Chevron, onClick = { onOpen(NaturalSearchKind.IDOL, idol.id) })
                    }
                }
            }
        }
        if (results.events.isNotEmpty()) {
            ImasSection(L10n.Assistant.searchEvents.resolve(), count = L10n.Assistant.count(count = results.events.size).resolve()) {
                ImasCardList {
                    results.events.forEach { item ->
                        ImasEventRow(
                            event = item.event,
                            date = item.firstDate,
                            subtitle = item.dateRange,
                            showsChevron = true,
                            onClick = { onOpen(NaturalSearchKind.EVENT, item.event.id) },
                        )
                    }
                }
            }
        }
    }
}

/** id 列を行に出す実体にする。並びは id 列のまま。 */
private suspend fun materialize(module: AppModule, answer: NaturalSearchAnswer): Results = coroutineScope {
    val songs = async { module.songRepository.fetchSongsByIds(answer.songIds) }
    val idols = async { module.idolRepository.fetchIdolsByIds(answer.idolIds) }
    val events = async { module.eventRepository.fetchEventsWithDateByIds(answer.eventIds) }
    val hint = async { runCatching { module.songRepository.naturalSearchFollowUpHint(answer.songIds) }.getOrNull() }
    Results(
        interpretation = answer.interpretation,
        songIds = answer.songIds,
        songs = ordered(songs.await(), answer.songIds) { it.id },
        idols = ordered(idols.await(), answer.idolIds) { it.id },
        events = ordered(events.await(), answer.eventIds) { it.event.id },
        unreadable = answer.unreadable,
        followUpHint = if (answer.songIds.isEmpty()) null else hint.await(),
    )
}

/** 読み取りの口が返した並びに依らず、id 列の順に並べる。 */
private fun <T> ordered(items: List<T>, ids: List<String>, id: (T) -> String): List<T> {
    val byId = items.associateBy(id)
    return ids.mapNotNull { byId[it] }
}
