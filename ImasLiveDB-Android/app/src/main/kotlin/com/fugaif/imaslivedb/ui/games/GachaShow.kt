package com.fugaif.imaslivedb.ui.games

import android.provider.Settings
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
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
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.fugaif.imaslivedb.data.gacha.GachaDrawResult
import com.fugaif.imaslivedb.data.gacha.GachaDrawnItem
import com.fugaif.imaslivedb.data.model.Song
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.player.AudioPreviewManager
import com.fugaif.imaslivedb.player.GachaSoundPlayer
import com.fugaif.imaslivedb.player.GachaSoundPlayer.Sound
import com.fugaif.imaslivedb.ui.designsystem.GachaInk
import com.fugaif.imaslivedb.ui.designsystem.GachaMonitor
import com.fugaif.imaslivedb.ui.designsystem.GachaVenueState
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaCueText
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaDrawButtons
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaPillarState
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaPreviewBar
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaResultRow
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaResultTicket
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaStickRow
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaSurface
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaTicketModel
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaVenue
import com.fugaif.imaslivedb.ui.theme.BrandColors
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.QS
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import uniffi.imas_core.GachaDrawButton
import uniffi.imas_core.GachaEffectInput
import uniffi.imas_core.GachaEffectStep
import uniffi.imas_core.GachaEffectStepKind
import uniffi.imas_core.GachaRarity
import uniffi.imas_core.GachaStage
import uniffi.imas_core.GachaUrEgg
import uniffi.imas_core.gachaAs765Colors
import uniffi.imas_core.gachaDupBadge
import uniffi.imas_core.gachaEffectPlan
import uniffi.imas_core.gachaKindTag
import uniffi.imas_core.gachaParseRarity
import uniffi.imas_core.gachaRevealSequence

// =============================================================================
// 称号ガチャの演出 → めくる → 結果。iOS `GachaShowView` の移植。
// 1. 会場を回る → 2. タップで開演 (文字の色が合図) → 3. ステージに 3 回寄る → プチュン → 当たりの色
// (UR はその前にブランドの小ネタ) → 4. アイドルならモニターにシルエット → 5. 引いた数の光の柱 → めくって結果へ。
// 時間割はコア (gachaEffectPlan)。ここは時間割どおりに会場の状態を書き換えるだけ。
// =============================================================================

private enum class Phase { TOUR, RUNNING, PILLARS, RESULT }

@Composable
fun GachaShow(
    result: GachaDrawResult,
    brandSelected: Boolean,
    onClose: (GachaDrawButton?) -> Unit,
    onOpenTitles: () -> Unit
) {
    val context = LocalContext.current
    val module = remember(context) { AppModule.from(context) }
    val repo = module.gachaRepository
    val worn by repo.worn.collectAsState()
    val sounds = remember(context) { GachaSoundPlayer(context) }
    DisposableEffect(Unit) {
        onDispose {
            sounds.release()
            AudioPreviewManager.stop()
        }
    }
    val reduceMotion = remember(context) {
        Settings.Global.getFloat(context.contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f
    }
    val items = result.items
    val plan = remember(result) {
        gachaEffectPlan(
            GachaEffectInput(result.effect.cue, result.effect.closeups, result.effect.puchun, result.effect.urBrand),
            items.map { it.coreInput }
        )
    }
    val scope = rememberCoroutineScope()
    var phase by remember { mutableStateOf(Phase.TOUR) }
    var venue by remember { mutableStateOf(GachaVenueState(penlights = listOf(GachaInk.unlit))) }
    var pillars by remember { mutableStateOf(listOf<ImasGachaPillarState>()) }
    val revealed = remember { mutableStateMapOf<Int, GachaRarity>() }
    var lastRevealed by remember { mutableStateOf<Int?>(null) }
    val details = remember { mutableStateMapOf<String, String>() }
    val idolLabels = remember { mutableStateMapOf<String, String>() }
    var previewSong by remember { mutableStateOf<Song?>(null) }
    var runJob by remember { mutableStateOf<Job?>(null) }
    val playback by AudioPreviewManager.playbackState.collectAsState()

    // 0→1 を時間をかけて動かす (動きを減らす設定ならすぐ終わりの値)。
    fun tweenTo(seconds: Double, update: (Float) -> Unit) {
        if (reduceMotion) { update(1f); return }
        scope.launch {
            val a = Animatable(0f)
            a.animateTo(1f, tween((seconds * 1000).toInt())) { update(value) }
        }
    }

    fun later(seconds: Double, body: () -> Unit) {
        scope.launch { delay((seconds * 1000).toLong()); if (runJob?.isCancelled != true) body() }
    }

    fun playPreview() {
        val song = previewSong ?: return
        val url = song.previewUrl ?: return
        if (!playback.isPlaying(song.id)) AudioPreviewManager.togglePreview(url, song.id, countsAsPlay = false)
    }

    fun puchun() {
        sounds.play(Sound.PUCHUN)
        venue = venue.copy(blackout = true, puchunLine = 0f)
        tweenTo(0.3) { venue = venue.copy(puchunLine = it) }
        later(0.32) { venue = venue.copy(puchunLine = null) }
    }

    fun playEgg(egg: GachaUrEgg, seconds: Double) {
        val dark = venue.copy(blackout = false, penlights = listOf(GachaInk.unlit), stageLight = null)
        when (egg) {
            GachaUrEgg.MILLION -> {
                sounds.play(Sound.EGG_MILLION)
                venue = dark.copy(curtain = 0f)
                tweenTo(seconds * 0.6) { venue = venue.copy(curtain = it) }
                later(seconds * 0.55) { venue = venue.copy(stageLight = listOf(GachaInk.theaterYellow)) }
            }
            GachaUrEgg.CINDERELLA -> {
                venue = dark.copy(monitor = GachaMonitor.Clock(0f))
                tweenTo(0.5) { venue = venue.copy(monitor = GachaMonitor.Clock(it)) }
                later(0.5) { sounds.play(Sound.EGG_CINDERELLA_BELL) }
                later(minOf(1.3, seconds * 0.75)) {
                    sounds.play(Sound.EGG_CINDERELLA_GLASS)
                    venue = venue.copy(monitor = GachaMonitor.GlassShoe)
                }
            }
            GachaUrEgg.GAKUEN -> sounds.play(Sound.EGG_GAKUEN) // 暗いままチャイムの音だけ。
            GachaUrEgg.AS765 -> {
                sounds.play(Sound.EGG_765)
                venue = dark.copy(waveColors = gachaAs765Colors().map { GachaInk.hex(it, GachaInk.white) }, penlightWave = 0f)
                tweenTo(seconds * 0.6) { venue = venue.copy(penlightWave = it) }
            }
            GachaUrEgg.SHINY_COLORS -> {
                sounds.play(Sound.EGG_SHINY_COLORS)
                venue = dark.copy(monitor = GachaMonitor.Feathers(0f, sky = false))
                tweenTo(seconds * 0.5) { venue = venue.copy(monitor = GachaMonitor.Feathers(it, sky = false)) }
                later(seconds * 0.5) { venue = venue.copy(monitor = GachaMonitor.Feathers(1f, sky = true)) }
            }
        }
    }

    fun apply(step: GachaEffectStep) {
        val sec = step.durationMs.toDouble() / 1000
        when (val k = step.kind) {
            is GachaEffectStepKind.Closeup -> {
                sounds.play(Sound.CLOSEUP)
                val c = GachaInk.stage(k.stage)
                venue = venue.copy(zoom = k.index.toInt(), stageLight = c, penlights = c)
            }
            GachaEffectStepKind.Puchun -> puchun()
            is GachaEffectStepKind.Egg -> { puchun(); later(0.3) { playEgg(k.egg, sec - 0.3) } }
            is GachaEffectStepKind.Hit -> {
                sounds.play(if (k.stage == GachaStage.RAINBOW) Sound.HIT_RAINBOW else Sound.HIT)
                val c = GachaInk.stage(k.stage)
                venue = venue.copy(
                    blackout = false, puchunLine = null, curtain = null, waveColors = emptyList(), penlightWave = 0f,
                    monitor = GachaMonitor.Blank, penlights = if (k.isUr) GachaInk.rainbow.shuffled() else c, stageLight = c, zoom = 3
                )
            }
            is GachaEffectStepKind.Spotlight -> {
                val c = GachaInk.hex(k.color, GachaInk.white)
                venue = venue.copy(monitor = GachaMonitor.Silhouette(c), penlights = listOf(c), stageLight = listOf(c))
                if (items.size == 1) playPreview()
            }
            GachaEffectStepKind.Pillars -> {
                sounds.play(Sound.PILLAR)
                venue = venue.copy(zoom = 0)
                pillars = plan.pillars.map { p -> ImasGachaPillarState(GachaInk.pillar(p.to), p.from?.let(GachaInk::pillar)) }
                tweenTo(sec * 0.8) { v -> pillars = pillars.map { it.copy(rise = v) } }
            }
        }
    }

    fun start() {
        if (phase != Phase.TOUR) return
        phase = Phase.RUNNING
        sounds.play(Sound.OPEN)
        runJob = scope.launch {
            val t0 = System.currentTimeMillis()
            for (step in plan.steps) {
                val wait = step.startMs.toLong() - (System.currentTimeMillis() - t0)
                if (wait > 0) delay(wait)
                apply(step)
            }
            delay(maxOf(0L, plan.totalMs.toLong() - (System.currentTimeMillis() - t0)))
            phase = Phase.PILLARS
        }
    }

    fun showResult() {
        if (phase == Phase.RESULT) return
        venue = venue.copy(blackout = false)
        phase = Phase.RESULT
    }

    suspend fun flip(i: Int) {
        if (phase != Phase.PILLARS || i !in pillars.indices || pillars[i].flipped) return
        val seq = gachaRevealSequence(items[i].rarity, items[i].from)
        sounds.play(Sound.FLIP)
        revealed[i] = seq.first()
        lastRevealed = i
        if (seq.size > 1) {
            delay(450)
            sounds.play(Sound.PROMOTE)
            tweenTo(0.4) { v -> pillars = pillars.toMutableList().also { it[i] = it[i].copy(promote = v) } }
            revealed[i] = seq.last()
            delay(400)
        }
        pillars = pillars.toMutableList().also { it[i] = it[i].copy(flipped = true) }
        if (pillars.all { it.flipped }) { delay(700); showResult() }
    }

    fun rarity(item: GachaDrawnItem) = gachaParseRarity(item.rarity) ?: GachaRarity.N

    fun model(item: GachaDrawnItem, r: GachaRarity) = ImasGachaTicketModel(
        rarity = r, kindTag = gachaKindTag(item.kind), title = item.title,
        detail = details["${item.kind}:${item.id}"] ?: item.brand,
        color = item.color, brandColor = BrandColors.hex(item.brandId),
        isNew = item.isNew, dupBadge = gachaDupBadge(item.count.coerceAtLeast(0).toUInt()),
        avatarLabel = if (item.kind == "idol") idolLabels[item.id] ?: item.title.take(2) else null
    )

    LaunchedEffect(result) {
        for (item in items) {
            runCatching { module.snapshotStoreProvider.query { it.gachaItemDetail(item.kind, item.id) } }.getOrNull()
                ?.let { details["${item.kind}:${item.id}"] = it }
            if (item.kind == "idol") runCatching { module.idolRepository.fetchIdol(item.id) }.getOrNull()?.let { idolLabels[item.id] = it.shortName }
        }
        if (items.size == 1) {
            val item = items.first()
            val songId = if (item.kind == "song") item.id else item.previewSongId
            if (songId != null) previewSong = runCatching { module.songRepository.fetchSong(songId) }.getOrNull()
        }
        // 1. 会場を回る (タップの前)。
        if (!reduceMotion) {
            venue = venue.copy(pan = -1f)
            val a = Animatable(-1f)
            a.animateTo(0f, tween(plan.tourMs.toInt())) { venue = venue.copy(pan = value) }
        }
    }

    Box(Modifier.fillMaxSize().background(QS.bg)) {
        if (phase != Phase.RESULT) {
            ImasGachaVenue(
                state = venue, pillars = pillars,
                modifier = Modifier.clickable(
                    interactionSource = remember { MutableInteractionSource() }, indication = null,
                    enabled = phase == Phase.TOUR, onClickLabel = L10n.Gacha.showStartA11y.text()
                ) { start() },
                onTapPillar = if (phase == Phase.PILLARS) ({ i -> scope.launch { flip(i) } }) else null
            )
            Column(Modifier.fillMaxSize().safeDrawingPadding()) {
                Row(Modifier.fillMaxWidth().padding(horizontal = DS.Space.screen), verticalAlignment = Alignment.CenterVertically) {
                    QuizStageRoundButton(icon = Icons.Filled.Close, label = L10n.Common.actionClose.text()) { runJob?.cancel(); onClose(null) }
                    Spacer(Modifier.weight(1f))
                    Text(if (items.size == 1) L10n.Gacha.title.text() else "${items.size} DRAW", style = QS.mono(12, tracking = 1.4f), color = QS.dim)
                    Spacer(Modifier.weight(1f))
                    Box(
                        contentAlignment = Alignment.Center,
                        modifier = Modifier.heightIn(min = 44.dp).widthIn(min = 44.dp).clickable { runJob?.cancel(); showResult() }
                    ) { Text(L10n.Gacha.showSkip.text(), style = QS.text(14, FontWeight.Bold), color = QS.dim) }
                }
                Spacer(Modifier.weight(1f))
                if (phase == Phase.TOUR) {
                    ImasGachaCueText(L10n.Gacha.showTapToStart.text(), plan.cue, Modifier.align(Alignment.CenterHorizontally).padding(bottom = DS.Space.section))
                }
                if (phase == Phase.PILLARS) {
                    val i = lastRevealed
                    val r = i?.let { revealed[it] }
                    AnimatedVisibility(visible = i != null && r != null) {
                        if (i != null && r != null) {
                            ImasGachaResultRow(model(items[i], r), Modifier.padding(horizontal = DS.Space.screen, vertical = DS.Space.gap))
                        }
                    }
                    QuizStagePrimaryButton(
                        title = if (items.size == 1) L10n.Gacha.showFlip.text() else L10n.Gacha.showFlipCount(count = items.size).text(),
                        modifier = Modifier.padding(horizontal = DS.Space.screen, vertical = DS.Space.screen)
                    ) {
                        scope.launch { for (j in pillars.indices) if (!pillars[j].flipped) { flip(j); delay(120) } }
                    }
                }
            }
        } else {
            val buttons = repo.drawButtons(brandSelected)
            val again = buttons.firstOrNull { it.count.toInt() == items.size }
            Column(
                Modifier.fillMaxSize().safeDrawingPadding().padding(horizontal = DS.Space.screen, vertical = DS.Space.gap),
                verticalArrangement = Arrangement.spacedBy(DS.Space.screen)
            ) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    QuizStageRoundButton(icon = Icons.Filled.Close, label = L10n.Common.actionClose.text()) { onClose(null) }
                    Spacer(Modifier.weight(1f))
                    Text(L10n.Gacha.title.text(), style = QS.text(15, FontWeight.Bold), color = QS.ink)
                    Spacer(Modifier.weight(1f))
                    Box(Modifier.size(DS.Size.touch))
                }
                if (items.size == 1) {
                    val item = items.first()
                    Spacer(Modifier.weight(1f))
                    ImasGachaStickRow(GachaInk.hex(item.color, QS.ink))
                    val song = previewSong
                    ImasGachaResultTicket(
                        model = model(item, rarity(item)),
                        preview = if (song?.previewUrl != null) ({
                            ImasGachaPreviewBar(song.title, playback.isPlaying(song.id)) {
                                AudioPreviewManager.togglePreview(song.previewUrl!!, song.id, countsAsPlay = false)
                            }
                        }) else null,
                        onWear = { scope.launch { repo.wear(item.owned) } }
                    )
                    Spacer(Modifier.weight(1f))
                } else {
                    Column(Modifier.weight(1f).verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
                        items.forEach { ImasGachaResultRow(model(it, rarity(it))) }
                    }
                }
                Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
                    Row(horizontalArrangement = Arrangement.spacedBy(DS.Space.gapLoose)) {
                        if (items.size == 1 && again != null) {
                            ImasGachaDrawButtons(listOf(again), Modifier.weight(1f), ImasGachaSurface.STAGE, again = true) { onClose(it) }
                        }
                        QuizStageSecondaryButton(L10n.Gacha.showSeeTitles.text(), Modifier.weight(1f)) { AudioPreviewManager.stop(); onOpenTitles() }
                        if (items.size != 1 && again != null) {
                            ImasGachaDrawButtons(listOf(again), Modifier.weight(1f), ImasGachaSurface.STAGE, again = true) { onClose(it) }
                        }
                    }
                    Text(
                        if (items.size == 1) L10n.Gacha.showBalanceOne(count = result.balance).text() else L10n.Gacha.showBalanceMany(count = result.balance).text(),
                        style = QS.text(12), color = QS.dim
                    )
                    if (items.size == 1 && worn?.sameAs(items.first().owned) == true) {
                        Text(L10n.Gacha.showWorn.text(), style = QS.text(12, FontWeight.Bold), color = QS.ink)
                    }
                }
            }
        }
    }
}
