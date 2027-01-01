package com.fugaif.imaslivedb.ui.games

import android.content.Context
import android.graphics.Matrix
import android.opengl.GLSurfaceView
import android.os.Build
import android.os.SystemClock
import android.provider.Settings
import android.view.WindowManager
import androidx.compose.animation.core.withInfiniteAnimationFrameMillis
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.graphics.drawscope.drawIntoCanvas
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.coerceAtLeast
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.compose.ui.window.DialogWindowProvider
import androidx.core.view.WindowCompat
import com.fugaif.imaslivedb.data.gacha.GachaDrawResult
import com.fugaif.imaslivedb.data.gacha.GachaDrawnItem
import com.fugaif.imaslivedb.data.model.Song
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.player.AudioPreviewManager
import com.fugaif.imaslivedb.player.GachaSoundPlayer
import com.fugaif.imaslivedb.ui.designsystem.GachaStageSize
import com.fugaif.imaslivedb.ui.designsystem.ImasFullScreenDialog
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaArt
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaBoard
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaBoardSize
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaCueText
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaDrawButtons
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaPreviewBar
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaRankUp
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaResultBar
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaResultRow
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaSurface
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaTicketModel
import com.fugaif.imaslivedb.ui.designsystem.ImasStubDate
import com.fugaif.imaslivedb.ui.designsystem.gachaEase
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.QS
import com.fugaif.imaslivedb.ui.theme.imasPress
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import uniffi.imas_core.GachaCardBeats
import uniffi.imas_core.GachaClip
import uniffi.imas_core.GachaDrawButton
import uniffi.imas_core.GachaEffectInput
import uniffi.imas_core.GachaRarity
import uniffi.imas_core.GachaShowScript
import uniffi.imas_core.GachaTapAction
import uniffi.imas_core.gachaKindTag
import uniffi.imas_core.gachaParseRarity
import uniffi.imas_core.gachaRarityLabel
import uniffi.imas_core.gachaRepeatBadge
import kotlin.math.pow
import kotlin.math.sin

// =============================================================================
// 称号ガチャの演出 → 1 枚ずつ → リザルト (1 回・10 回)。iOS `GachaShowView` の移植。
// 時間割・光の色・鳴らす音・タップの受け方はコア (GachaShowScript)。ここは場面を進めて重ねるだけ。
// =============================================================================

private sealed interface Phase {
    data object Waiting : Phase
    data object Venue : Phase
    data class Reveal(val index: Int) : Phase
    data object Result : Phase
}

/** 今の場面と、それが始まった時刻。[shownCard] はリザルトに入る直前まで出ていた札。描くスレッドからも読むので、2 つを 1 つの値で差し替える。 */
private data class Scene(val phase: Phase, val since: Long, val shownCard: Int? = null)

private fun now() = SystemClock.uptimeMillis()

/**
 * 演出の進み具合。場面を変えるのは [enter] だけ。変えるたびに、前の場面の予約と音を必ず止める。
 *
 * @param startAtResult 詳細から戻ったとき。演出をやり直さずリザルトから始める。
 */
private class GachaShowState(
    context: Context,
    result: GachaDrawResult,
    private val scope: CoroutineScope,
    val reduceMotion: Boolean,
    private val startAtResult: Boolean,
    private val onResult: () -> Unit
) {
    val items = result.items
    val script = GachaShowScript(
        GachaEffectInput(result.effect.cue, result.effect.closeups, result.effect.puchun), items.map { it.coreInput }
    )
    val plan = script.plan()
    val isSingle = items.size == 1
    val top = plan.topIndex.toInt()
    val renderer = GachaVenueRenderer(context, items.size)
    val sounds = GachaSoundPlayer(context)
    private val opened = now()
    private var timeline: Job? = null
    var scene by mutableStateOf(Scene(if (startAtResult) Phase.Result else Phase.Waiting, if (startAtResult) opened - 60_000 else opened))
        private set

    fun open() {
        if (startAtResult) return
        renderer.prepare(GachaClip.TOUR)
        renderer.prepare(GachaClip.WAIT)
        renderer.prepare(GachaClip.RUN, hasPillars = plan.clips.size == 1)
        sounds.prepare()
        sounds.play(CROWD, loops = true, fadeIn = 0.15)
    }

    fun close() {
        timeline?.cancel()
        renderer.stop()
        sounds.release()
        script.destroy()
    }

    fun enter(next: Phase) {
        timeline?.cancel()
        sounds.fadeOut(except = if (next is Phase.Reveal) setOf(CROWD) else emptySet())
        val before = scene
        val shown = (before.phase as? Phase.Reveal)?.index?.takeIf { now() - before.since >= plan.cards[it].doneMs.toLong() }
        scene = Scene(next, now(), shown)
        when (next) {
            Phase.Waiting -> Unit
            Phase.Venue -> {
                renderer.release(listOf(GachaClip.TOUR, GachaClip.WAIT))
                plan.clips.forEach { renderer.prepare(it) }
                sounds.play(plan.venueSound)
                schedule(listOf(plan.venueMs.toLong() to { enter(Phase.Reveal(0)) }))
            }
            is Phase.Reveal -> {
                val b = plan.cards[next.index]
                // ざわめきは 1 枚目から敷き、大当たりの間だけ少し上げる。
                val level = if (b.lockMs > plan.venueLockMs) 0.99f else 0.71f
                if (next.index == 0) sounds.play(CROWD, level, loops = true, fadeIn = 0.3) else sounds.setVolume(CROWD, level, 0.4)
                val beats = b.cues.map { cue -> cue.atMs.toLong() to { sounds.play(cue.sound) } }
                // 1 回のときは、出し切ったらそのままリザルトへ。
                schedule(if (isSingle) beats + ((b.doneMs.toLong() + 400) to { enter(Phase.Result) }) else beats)
            }
            Phase.Result -> {
                renderer.release(GachaClip.entries)
                onResult()
                schedule(buildList {
                    if (!isSingle) add(0L to { sounds.play("gacha_flip", 0.79f) })
                    add(50L to { sounds.play("gacha_result_in") })
                    add(850L to { sounds.play("gacha_result_loop", loops = true, fadeIn = 0.12) })
                })
            }
        }
    }

    private fun schedule(beats: List<Pair<Long, () -> Unit>>) {
        val start = scene.since
        timeline = scope.launch {
            for ((ms, action) in beats) {
                delay((start + ms - now()).coerceAtLeast(0))
                action()
            }
        }
    }

    fun tap() {
        val s = scene
        val ms = (now() - s.since).toUInt()
        when (val p = s.phase) {
            Phase.Waiting -> enter(if (reduceMotion) Phase.Reveal(0) else Phase.Venue)
            Phase.Venue -> if (ms >= plan.venueLockMs) enter(Phase.Reveal(0))
            is Phase.Reveal -> when (script.cardTap(p.index.toUInt(), ms)) {
                GachaTapAction.IGNORE -> Unit
                GachaTapAction.FINISH -> finish(p.index)
                GachaTapAction.NEXT -> enter(if (p.index + 1 < items.size) Phase.Reveal(p.index + 1) else Phase.Result)
            }
            Phase.Result -> Unit
        }
    }

    /** 出し切る。決めの音だけは鳴らす。 */
    private fun finish(i: Int) {
        timeline?.cancel()
        val b = plan.cards[i]
        sounds.fadeOut(except = setOf(CROWD))
        scene = Scene(Phase.Reveal(i), now() - b.doneMs.toLong())
        b.cues.lastOrNull()?.let { sounds.play(it.sound) }
        if (isSingle) schedule(listOf((b.doneMs.toLong() + 400) to { enter(Phase.Result) }))
    }

    /** ほかの画面を開く前・試聴の前に、リザルトの音を下げる。 */
    fun quiet() {
        timeline?.cancel()
        sounds.fadeOut(0.4)
    }

    fun settle(ms: Long): Float = if (reduceMotion) 1f else gachaEase(ms / 400f)

    /** 今の時刻に描く会場 (GL のスレッドから)。 */
    fun layers(stage: Stage): List<GachaVenueLayer> {
        val s = scene
        val t = now()
        val ms = (t - s.since).coerceAtLeast(0)
        val clock = if (reduceMotion) 0u else (t - opened).toUInt()
        return when (val p = s.phase) {
            Phase.Waiting -> listOf(GachaVenueLayer(false, script.waitingLight(if (reduceMotion) 1000u else ms.toUInt()), stage.clip))
            Phase.Venue -> listOf(GachaVenueLayer(false, script.venueLight(ms.toUInt()), stage.clip))
            is Phase.Reveal -> {
                val u = if (p.index == 0 && !reduceMotion) gachaEase(ms / 300f) else 1f
                val board = GachaVenueLayer(true, script.cardLight(p.index.toUInt(), ms.toUInt(), clock), stage.board(0f), u)
                if (u < 1f) listOf(GachaVenueLayer(false, script.venueLight(plan.venueMs), stage.clip), board) else listOf(board)
            }
            Phase.Result -> listOf(GachaVenueLayer(true, script.resultLight(ms.toUInt(), clock), stage.board(settle(ms))))
        }
    }

    private companion object {
        const val CROWD = "gacha_crowd_loop"
    }
}

/** 絵と札の置き場所 (px)。見本の画面 (393×852) を基準に、画面へ合わせて拡大する。 */
private class Stage(val width: Float, val height: Float, private val single: Boolean) {
    /** 横長や低い画面。モニターの下に一覧を置く高さが無い。 */
    val isShort = height < width * 1.25f
    val scale = maxOf(minOf(width / 393f, height / (if (isShort) 300f else 852f)), width / 540f)

    /** 会場の動画: 画面いっぱい。 */
    val clip: FloatArray = run {
        val k = maxOf(width / 1080f, height / 2340f)
        val w = 1080 * k
        val h = 2340 * k
        floatArrayOf((width - w) / 2, (height - h) / 2, (width + w) / 2, (height + h) / 2)
    }

    /** 1 枚ずつの場面 (settle 0) からリザルト (settle 1) への寄り。 */
    fun board(settle: Float): FloatArray {
        val zoom = (if (single) 0.52f else 0.52f - 0.06f * settle) * scale
        val y = (if (single) -216f else -144f - 128f * settle) * scale
        val top = if (isShort) height * 0.55f - 997 * zoom else y
        val left = width / 2 - 538 * zoom
        return floatArrayOf(left, top, left + 1080 * zoom, top + 2340 * zoom)
    }

    /** 吊りモニターの 4 隅へ札 (w×h) を貼る変形。 */
    fun monitor(settle: Float, w: Float, h: Float): Matrix {
        val r = board(settle)
        val k = (r[2] - r[0]) / 1080
        val to = floatArrayOf(212f, 803f, 864f, 832f, 880f, 1184f, 195f, 1171f)
        for (i in to.indices) to[i] = to[i] * k + r[i % 2]
        return Matrix().apply { setPolyToPoly(floatArrayOf(0f, 0f, w, 0f, w, h, 0f, h), 0, to, 0, 4) }
    }

    /** モニターの外枠 (押せる範囲)。左・上・幅・高さ。 */
    fun monitorBounds(settle: Float): FloatArray {
        val r = board(settle)
        val k = (r[2] - r[0]) / 1080
        return floatArrayOf(195 * k + r[0], 803 * k + r[1], 685 * k, 381 * k)
    }

    fun y(v: Float): Float = v * scale
}

/** @param startAtResult 詳細から戻ったとき true。 */
@Composable
fun GachaShow(
    result: GachaDrawResult,
    /** 引いたガチャ (null は ALL)。 */
    brand: String?,
    startAtResult: Boolean,
    onResult: () -> Unit,
    onClose: (GachaDrawButton?) -> Unit,
    onOpenTitles: () -> Unit,
    onOpenItem: (kind: String, id: String) -> Unit
) {
    val context = LocalContext.current
    val module = remember(context) { AppModule.from(context) }
    val repo = module.gachaRepository
    val worn by repo.worn.collectAsState()
    val picks by repo.picks.collectAsState()
    var showsPick by remember { mutableStateOf(false) }
    FillWholeScreen()
    val scope = rememberCoroutineScope()
    val state = remember(result) {
        val still = Settings.Global.getFloat(context.contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f
        GachaShowState(context.applicationContext, result, scope, still, startAtResult, onResult)
    }
    DisposableEffect(state) {
        state.open()
        onDispose {
            state.close()
            AudioPreviewManager.stop()
        }
    }
    val items = state.items
    val details = remember(result) { mutableStateMapOf<Int, String>() }
    val arts = remember(result) { mutableStateMapOf<Int, ImasGachaArt>() }
    val openable = remember(result) { mutableStateMapOf<Int, Boolean>() }
    var previewSong by remember(result) { mutableStateOf<Song?>(null) }
    val playback by AudioPreviewManager.playbackState.collectAsState()

    LaunchedEffect(result) {
        items.forEachIndexed { i, item ->
            withContext(Dispatchers.IO) {
                runCatching { module.snapshotStoreProvider.query { it.gachaItemDetail(item.kind, item.id) } }.getOrNull()
            }?.let { details[i] = it }
            loadArt(module, item)?.let { arts[i] = it; openable[i] = true }
        }
        if (items.size == 1) {
            val songId = if (items[0].kind == "song") items[0].id else items[0].previewSongId
            if (songId != null) previewSong = runCatching { module.songRepository.fetchSong(songId) }.getOrNull()
        }
    }

    fun model(i: Int): ImasGachaTicketModel {
        val item = items[i]
        return ImasGachaTicketModel(
            rarity = state.plan.cards[i].rarity, kindTag = gachaKindTag(item.kind), title = item.title,
            detail = details[i] ?: item.brand, color = item.color, isNew = item.isNew,
            dupBadge = gachaRepeatBadge(item.rarity, item.promotedFrom, item.pickId != null, item.count.coerceAtLeast(0).toUInt()),
            art = arts[i] ?: fallbackArt(item)
        )
    }

    fun close(next: GachaDrawButton?) { state.quiet(); onClose(next) }
    fun open(i: Int) {
        if (openable[i] != true) return
        state.quiet()
        AudioPreviewManager.stop()
        onOpenItem(items[i].kind, items[i].id)
    }

    // 札の動きは時刻から決めるので、コマごとに今の時刻だけを配る。
    var tick by remember { mutableLongStateOf(now()) }
    LaunchedEffect(state) { while (true) withInfiniteAnimationFrameMillis { tick = now() } }

    BoxWithConstraints(Modifier.fillMaxSize().background(QS.bg)) {
        val density = LocalDensity.current
        val stage = remember(constraints) { Stage(constraints.maxWidth.toFloat(), constraints.maxHeight.toFloat(), state.isSingle) }
        val topInset = with(density) { WindowInsets.safeDrawing.getTop(this).toDp() }.coerceAtLeast(DS.Space.gap)
        val bottomInset = with(density) { WindowInsets.safeDrawing.getBottom(this).toDp() }
        val phase = state.scene.phase
        val short = stage.isShort && phase == Phase.Result
        if (!short) {
            SideEffect { state.renderer.layers = { w, h -> state.layers(Stage(w.toFloat(), h.toFloat(), state.isSingle)) } }
            AndroidView(
                factory = {
                    GLSurfaceView(it).apply {
                        setEGLContextClientVersion(3)
                        setRenderer(state.renderer)
                        renderMode = GLSurfaceView.RENDERMODE_CONTINUOUSLY
                    }
                },
                onRelease = { it.onPause() },
                modifier = Modifier.fillMaxSize().clearAndSetSemantics {}
            )
        }
        when (phase) {
            Phase.Waiting, Phase.Venue -> {
                TapArea(L10n.Gacha.showStartA11y.text()) { state.tap() }
                Header(
                    if (state.isSingle) L10n.Gacha.title.text() else "${items.size} DRAW", false, topInset,
                    onClose = { close(null) }, onSkip = { state.enter(Phase.Result) }
                )
                if (phase == Phase.Waiting) {
                    ImasGachaCueText(
                        L10n.Gacha.showTapToStart.text(), state.plan.cue,
                        Modifier.align(Alignment.BottomCenter).padding(bottom = bottomInset.coerceAtLeast(GachaStageSize.side) + DS.Size.touch)
                    )
                }
            }
            is Phase.Reveal -> {
                val i = phase.index
                val at = (tick - state.scene.since).coerceAtLeast(0)
                val ms = at.toFloat()
                val shot = state.script.cardBoard(i.toUInt(), at.toUInt())
                val shown = shot.index.toInt()
                val b = state.plan.cards[i]
                val isUp = b.upMs?.let { ms >= it.toFloat() } ?: true
                // 札は必ず 1 枚だけ置く。替わるときに前の札の絵を持ち越さないよう、札ごとに作り直す。
                val isCurrent = shown == i
                key(shown) {
                    Board(
                        model(shown), if (isCurrent && !isUp) b.low ?: b.rarity else state.plan.cards[shown].rarity,
                        if (isCurrent) (ms - b.nameMs.toFloat()) / 250 else 1f, if (isCurrent) pop(b, ms) else 1f, shot.fold, 0f, false, stage
                    )
                    // もう一度出て上がった札は、上がった瞬間に「昇格」を上へ出す。
                    val from = items[i].promotedFrom?.let(::gachaParseRarity)
                    val up = b.upMs?.toFloat()
                    if (!stage.isShort && from != null && up != null && ms > up) {
                        val u = gachaEase((ms - up) / 180)
                        ImasGachaRankUp(
                            from, b.rarity,
                            Modifier.align(Alignment.TopCenter).padding(top = with(density) { stage.y(140f).toDp() }).graphicsLayer {
                                alpha = u
                                val k = if (state.reduceMotion) 1f else 1.25f - 0.25f * u
                                scaleX = k; scaleY = k
                            }
                        )
                    }
                }
                TapArea("${gachaRarityLabel(state.plan.cards[i].rarity)} ${items[i].title}") { state.tap() }
                Header(
                    if (state.isSingle) L10n.Gacha.title.text() else "${i + 1} / ${items.size}", !state.isSingle, topInset,
                    onClose = { close(null) }, onSkip = { state.enter(Phase.Result) }
                )
            }
            Phase.Result -> {
                val ms = (tick - state.scene.since).coerceAtLeast(0)
                val u = state.settle(ms)
                val top = state.top
                val shot = state.script.resultBoard(state.scene.shownCard?.toUInt(), ms.toUInt())
                val shown = shot.index.toInt()
                if (!short) {
                    if (!state.isSingle) {
                        Box(
                            Modifier.fillMaxSize().padding(top = with(density) { stage.y(272f).toDp() })
                                .graphicsLayer { alpha = 0.55f * u }.background(QS.bg)
                        )
                    }
                    // いちばんの当たりをモニターに。押すと詳細。
                    if (shown != top) {
                        Board(model(shown), state.plan.cards[shown].rarity, 1f, 1f, shot.fold, u, false, stage)
                    } else {
                        val r = stage.monitorBounds(u)
                        Box(
                            Modifier.fillMaxSize()
                        ) {
                            Board(model(top), state.plan.cards[top].rarity, 1f, 1f, shot.fold, u, openable[top] == true, stage)
                            with(density) {
                                Box(
                                    Modifier.offset(r[0].toDp(), r[1].toDp()).size(r[2].toDp(), r[3].toDp())
                                        .semantics { contentDescription = "${gachaRarityLabel(state.plan.cards[top].rarity)} ${items[top].title}" }
                                        .imasPress(enabled = openable[top] == true) { open(top) }
                                )
                            }
                        }
                    }
                }
                Column(Modifier.fillMaxSize().graphicsLayer { alpha = if (state.isSingle && !short) u else 1f }) {
                    ResultHeader(topInset) { close(null) }
                    val listTop = (with(density) { stage.y(if (state.isSingle) 520f else 288f).toDp() } - topInset - DS.Size.touch).coerceAtLeast(DS.Space.none)
                    val song = previewSong
                    val bar: @Composable () -> Unit = {
                        ImasGachaResultBar(
                            rarity = state.plan.cards[0].rarity,
                            preview = if (song?.previewUrl != null) ({
                                ImasGachaPreviewBar(song.title, playback.isPlaying(song.id)) {
                                    state.quiet()
                                    AudioPreviewManager.togglePreview(song.previewUrl, song.id, countsAsPlay = false)
                                }
                            }) else null,
                            onWear = { scope.launch { repo.wear(items[0].owned) } }
                        )
                    }
                    if (state.isSingle && !short) {
                        Box(Modifier.padding(start = GachaStageSize.side, end = GachaStageSize.side, top = listTop)) { bar() }
                        Spacer(Modifier.weight(1f))
                    } else {
                        Column(
                            Modifier.weight(1f).padding(top = if (short) DS.Space.gap else listTop).verticalScroll(rememberScrollState())
                                .padding(horizontal = GachaStageSize.side).padding(bottom = DS.Space.gap),
                            verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight)
                        ) {
                            items.indices.filter { short || it != top }.forEachIndexed { n, i ->
                                val a = if (short || state.reduceMotion) 1f else 1 - (1 - ((ms / 1000f - 0.35f - n * 0.05f) / 0.25f).coerceIn(0f, 1f)).pow(3)
                                ImasGachaResultRow(
                                    model(i),
                                    Modifier.graphicsLayer { alpha = a; translationY = (1 - a) * 14.dp.toPx() }
                                        .imasPress(enabled = openable[i] == true) { open(i) },
                                    showsChevron = openable[i] == true
                                )
                            }
                            if (state.isSingle) bar()
                        }
                    }
                    Column(
                        Modifier.fillMaxWidth().background(QS.bg).padding(start = GachaStageSize.side, end = GachaStageSize.side, top = DS.Space.gapLoose, bottom = bottomInset.coerceAtLeast(DS.Space.gapLoose)),
                        horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(DS.Space.gap)
                    ) {
                        // UR がもう一度出た分。選ぶ前に閉じても、ガチャの画面から選べる。
                        if (items.any { i -> picks.any { it.id == i.pickId } }) {
                            QuizStagePrimaryButton(L10n.Gacha.pickTitle.text(), Modifier.fillMaxWidth()) { showsPick = true }
                        }
                        val again = repo.drawButtons(brand).firstOrNull { it.count.toInt() == items.size }
                        Row(horizontalArrangement = Arrangement.spacedBy(DS.Space.gapLoose)) {
                            if (state.isSingle && again != null) {
                                ImasGachaDrawButtons(listOf(again), Modifier.weight(1f), ImasGachaSurface.STAGE, again = true) { close(it) }
                            }
                            QuizStageSecondaryButton(L10n.Gacha.showSeeTitles.text(), Modifier.weight(1f)) {
                                state.quiet(); AudioPreviewManager.stop(); onOpenTitles()
                            }
                            if (!state.isSingle && again != null) {
                                ImasGachaDrawButtons(listOf(again), Modifier.weight(1f), ImasGachaSurface.STAGE, again = true) { close(it) }
                            }
                        }
                        Text(
                            if (state.isSingle) L10n.Gacha.showBalanceOne(count = result.balance).text() else L10n.Gacha.showBalanceMany(count = result.balance).text(),
                            style = QS.text(12), color = QS.dim
                        )
                        if (state.isSingle && worn?.sameAs(items[0].owned) == true) {
                            Text(L10n.Gacha.showWorn.text(), style = QS.text(12, FontWeight.Bold), color = QS.ink)
                        }
                    }
                }
            }
        }
    }
    if (showsPick) ImasFullScreenDialog(onDismissRequest = { showsPick = false }) { GachaPickScreen(onClose = { showsPick = false }) }
}

/** ダイアログの窓を、時計の帯と下の帯の裏まで広げる (会場を画面の端まで描く)。帯の記号は暗い絵に合わせて明るくする。 */
@Composable
private fun FillWholeScreen() {
    val view = LocalView.current
    DisposableEffect(view) {
        (view.parent as? DialogWindowProvider)?.window?.let { w ->
            w.setLayout(WindowManager.LayoutParams.MATCH_PARENT, WindowManager.LayoutParams.MATCH_PARENT)
            w.setDimAmount(0f)
            w.attributes = w.attributes.apply {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) fitInsetsTypes = 0
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                    layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
                }
            }
            WindowCompat.getInsetsController(w, view).apply {
                isAppearanceLightStatusBars = false
                isAppearanceLightNavigationBars = false
            }
        }
        onDispose { }
    }
}

/** レア度の札の弾み。昇格の前は少しずつふくらんで震え、変わった瞬間に弾む。 */
private fun pop(b: GachaCardBeats, ms: Float): Float {
    val promote = b.promoteMs?.toFloat() ?: return 1f
    val up = b.upMs?.toFloat() ?: return 1f
    return when {
        ms <= promote -> 1f
        ms >= up -> 1 + 0.45f * (1 - ((ms - up) / 280).coerceAtMost(1f)).pow(3)
        else -> 1 + 0.10f * gachaEase((ms - promote) / (up - promote)) + 0.02f * sin((ms - promote) * 0.07f)
    }
}

/** 札を吊りモニターの形に変形して出す。 */
@Composable
private fun Board(
    model: ImasGachaTicketModel, rarity: GachaRarity, name: Float, pop: Float, fold: Float, settle: Float, showsChevron: Boolean, stage: Stage
) {
    if (fold <= 0f) return
    Box(
        Modifier.size(ImasGachaBoardSize.width, ImasGachaBoardSize.height).clearAndSetSemantics {}.drawWithContent {
            drawIntoCanvas { c ->
                val n = c.nativeCanvas
                val at = n.save()
                n.concat(stage.monitor(settle, size.width, size.height))
                n.scale(1f, fold.coerceAtLeast(0.001f), size.width / 2, size.height / 2)
                drawContent()
                n.restoreToCount(at)
            }
        }
    ) { ImasGachaBoard(model, rarity, name, pop, showsChevron) }
}

@Composable
private fun TapArea(label: String, onTap: () -> Unit) {
    Box(
        Modifier.fillMaxSize().semantics { contentDescription = label }
            .clickable(interactionSource = remember { MutableInteractionSource() }, indication = null, onClick = onTap)
    )
}

@Composable
private fun BoxScope.Header(text: String, large: Boolean, top: Dp, onClose: () -> Unit, onSkip: () -> Unit) {
    Box(Modifier.align(Alignment.TopCenter).fillMaxWidth().padding(start = GachaStageSize.side, end = GachaStageSize.side, top = top)) {
        Text(text, style = QS.mono(if (large) 17 else 12, tracking = 1.4f), color = if (large) QS.ink else QS.dim, modifier = Modifier.align(Alignment.Center))
        Box(Modifier.align(Alignment.CenterStart)) { QuizStageRoundButton(icon = Icons.Filled.Close, label = L10n.Common.actionClose.text()) { onClose() } }
        Box(
            contentAlignment = Alignment.Center,
            modifier = Modifier.align(Alignment.CenterEnd).heightIn(min = DS.Size.touch).widthIn(min = DS.Size.touch).clickable { onSkip() }
        ) { Text(L10n.Gacha.showSkip.text(), style = QS.text(14, FontWeight.Bold), color = QS.ink) }
    }
}

@Composable
private fun ResultHeader(top: Dp, onClose: () -> Unit) {
    Box(Modifier.fillMaxWidth().padding(start = GachaStageSize.side, end = GachaStageSize.side, top = top).height(DS.Size.touch)) {
        Text(L10n.Gacha.title.text(), style = QS.text(15, FontWeight.Bold), color = QS.ink, modifier = Modifier.align(Alignment.Center))
        Box(Modifier.align(Alignment.CenterStart)) { QuizStageRoundButton(icon = Icons.Filled.Close, label = L10n.Common.actionClose.text()) { onClose() } }
    }
}

/** マスタから引けるまで (引けなければずっと) の絵。 */
private fun fallbackArt(item: GachaDrawnItem): ImasGachaArt = when (item.kind) {
    "idol" -> ImasGachaArt.IdolArt(item.id, item.title.take(2), item.color)
    "unit" -> ImasGachaArt.UnitArt(null)
    "event" -> ImasGachaArt.EventArt(null)
    else -> ImasGachaArt.SongArt(item.title, item.brandId, null)
}

/** マスタから絵を引く。居ないもの (詳細を開けない) は null。 */
private suspend fun loadArt(module: AppModule, item: GachaDrawnItem): ImasGachaArt? = runCatching {
    when (item.kind) {
        "song" -> module.songRepository.fetchSong(item.id)?.let { ImasGachaArt.SongArt(it.title, item.brandId, it.artworkUrl) }
        "idol" -> module.idolRepository.fetchIdol(item.id)?.let { ImasGachaArt.IdolArt(it.id, it.shortName, item.color) }
        "unit" -> module.unitRepository.fetchUnit(item.id)?.let { ImasGachaArt.UnitArt(it) }
        "event" -> module.eventRepository.fetchShows(item.id).minOfOrNull { it.date }?.let { ImasGachaArt.EventArt(ImasStubDate(it)) }
        else -> null
    }
}.getOrNull()
