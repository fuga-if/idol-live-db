package com.fugaif.imaslivedb.ui.designsystem

import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.Stop
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import com.fugaif.imaslivedb.ui.theme.QS
import com.fugaif.imaslivedb.ui.theme.hexToColor
import uniffi.imas_core.GachaDrawButton
import uniffi.imas_core.GachaPillarColor
import uniffi.imas_core.GachaRarity
import uniffi.imas_core.GachaStage
import uniffi.imas_core.GachaTitleGroup
import uniffi.imas_core.GachaTitleRow
import uniffi.imas_core.gachaRarityLabel
import kotlin.math.sin

// 称号ガチャの部品 (docs/DESIGN_SYSTEM.md §6.23)。iOS `ImasGacha.swift` の移植。
// 箔は縞で描く (ぼかしたグラデーション・光は使わない)。演出の時間割はコア (gachaEffectPlan)。

object GachaInk {
    val venue = QS.bg
    val wall = Color(0xFF1F1C28)
    val floor = Color(0xFF24212E)
    val rig = Color(0xFF3A3547)
    val monitor = Color(0xFF0E0C13)
    val curtain = Color(0xFF9E1B2C)
    val curtainFold = Color(0xFF7C1322)
    val theaterYellow = Color(0xFFFFC30B)
    val sky = Color(0xFF8DBBFF)
    val skyHigh = Color(0xFFBFD8FF)
    val unlit = Color(0xFF3A3547)
    val glass = Color(0xFFBFE6FF)
    val white = Color(0xFFF6F1E7)
    val gold = Color(0xFFF2D27A)
    val blue = Color(0xFF6FA8FF)
    val rainbow = listOf(0xFFFF6B8B, 0xFFFFB34D, 0xFFFFE24D, 0xFF6EE07A, 0xFF5EC8FF, 0xFF9A7BFF, 0xFFF28CE0).map { Color(it) }

    fun stage(s: GachaStage): List<Color> = when (s) {
        GachaStage.WHITE -> listOf(white)
        GachaStage.GOLD -> listOf(gold)
        GachaStage.RAINBOW -> rainbow
    }

    fun pillar(p: GachaPillarColor): List<Color> = when (p) {
        GachaPillarColor.WHITE -> listOf(white)
        GachaPillarColor.BLUE -> listOf(blue)
        GachaPillarColor.GOLD -> listOf(gold)
        GachaPillarColor.RAINBOW, GachaPillarColor.ULTRA_RAINBOW -> rainbow
    }

    fun foil(r: GachaRarity): List<Color> = when (r) {
        GachaRarity.N -> listOf(Color(0xFFE4DCCD))
        GachaRarity.R -> listOf(0xFFA9ACB6, 0xFFECEDF1, 0xFFC9CBD3, 0xFFECEDF1, 0xFFA9ACB6).map { Color(it) }
        GachaRarity.SR, GachaRarity.UR -> listOf(0xFFA87F1F, 0xFFF2D27A, 0xFFC9A227, 0xFFF2D27A, 0xFFB8912A).map { Color(it) }
        GachaRarity.SSR -> listOf(0xFFF2A7C6, 0xFFA7D3F2, 0xFFBFF0A7, 0xFFF2E2A7, 0xFFCFA7F2).map { Color(it) }
    }

    fun chipInk(r: GachaRarity): Color = when (r) {
        GachaRarity.N -> Color(0xFF6B6478)
        GachaRarity.R -> Color(0xFF3E4150)
        GachaRarity.SR -> Color(0xFF4A3608)
        GachaRarity.SSR, GachaRarity.UR -> Color(0xFF1B1822)
    }

    data class Paper(val bg: Color, val ink: Color, val sub: Color)

    fun paper(r: GachaRarity) = if (r == GachaRarity.UR) Paper(Color(0xFF1B1822), QS.ink, QS.dim) else Paper(QS.paper, QS.paperInk, QS.paperSub)

    fun edge(r: GachaRarity): Color? = when (r) {
        GachaRarity.SSR -> Color(0xFFCFA7F2)
        GachaRarity.UR -> Color(0xFFC9A227)
        else -> null
    }

    fun hex(hex: String?, fallback: Color): Color = hex?.takeIf { it.isNotBlank() }?.let(::hexToColor) ?: fallback
}

// MARK: 箔・札

@Composable
fun ImasGachaFoil(rarity: GachaRarity, modifier: Modifier = Modifier, vertical: Boolean = false) {
    val colors = GachaInk.foil(rarity)
    if (vertical) {
        Column(modifier.clearAndSetSemantics {}) { colors.forEach { Box(Modifier.weight(1f).fillMaxWidth().background(it)) } }
    } else {
        Row(modifier.clearAndSetSemantics {}) { colors.forEach { Box(Modifier.weight(1f).fillMaxHeight().background(it)) } }
    }
}

@Composable
fun ImasGachaRarityChip(rarity: GachaRarity, modifier: Modifier = Modifier) {
    val shape = RoundedCornerShape(4.dp)
    Box(modifier.clip(shape)) {
        ImasGachaFoil(rarity, Modifier.matchParentSize())
        Text(
            gachaRarityLabel(rarity), style = QS.mono(13).copy(fontWeight = FontWeight.ExtraBold),
            color = GachaInk.chipInk(rarity), modifier = Modifier.padding(horizontal = 7.dp, vertical = 1.dp)
        )
    }
}

@Composable
fun ImasGachaKindTag(text: String, color: Color = QS.paperSub) {
    Text(text, style = QS.mono(12, tracking = 1.2f), color = color)
}

@Composable
fun ImasGachaNewBadge() {
    Text(
        "NEW", style = QS.mono(10, tracking = 0.8f), color = QS.ink,
        modifier = Modifier.background(QS.stamp, RoundedCornerShape(4.dp)).padding(horizontal = 5.dp, vertical = 1.dp)
    )
}

/** 値段と出る割合のレア度の行。 */
@Composable
fun ImasGachaRateRow(rarity: GachaRarity, note: String, rate: String) {
    Row(
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
        modifier = Modifier.fillMaxWidth().heightIn(min = 48.dp).padding(horizontal = DS.Space.rowH)
            .semantics(mergeDescendants = true) {}
    ) {
        Box(Modifier.width(52.dp)) { ImasGachaRarityChip(rarity) }
        Text(note, style = ImasTextRole.VALUE.style, color = DS.ink, modifier = Modifier.weight(1f))
        Text(rate, style = ImasTextRole.VALUE.style.copy(fontFeatureSettings = "tnum"), color = DS.ink)
    }
}

// MARK: ポイント・引くボタン

/** ガチャ画面の頭の暗い欄 (持っている pt / 今日 x/100 / 称号)。 */
@Composable
fun ImasGachaPointPanel(dateLabel: String, balance: Int?, today: Int?, dailyCap: Int, titleCount: Int?) {
    Column(
        verticalArrangement = Arrangement.spacedBy(10.dp),
        modifier = Modifier.fillMaxWidth().background(QS.panel, RoundedCornerShape(18.dp))
            .padding(start = 18.dp, end = 18.dp, top = 14.dp, bottom = 16.dp)
    ) {
        Text("P POINT · $dateLabel", style = QS.mono(10, tracking = 1.5f), color = QS.dim)
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            PointCell(L10n.Design.gachaBalance.resolve(), balance?.toString(), "pt", Modifier.weight(1f))
            PointCell(L10n.Design.gachaToday.resolve(), today?.toString(), "/$dailyCap", Modifier.weight(1f))
            PointCell(L10n.Design.gachaTitles.resolve(), titleCount?.toString(), null, Modifier.weight(1f))
        }
    }
}

@Composable
private fun PointCell(label: String, value: String?, unit: String?, modifier: Modifier) {
    Column(modifier.semantics(mergeDescendants = true) {}, verticalArrangement = Arrangement.spacedBy(2.dp)) {
        Text(label, style = QS.text(11), color = QS.dim)
        Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(value ?: "—", style = QS.num(34), color = QS.ink, maxLines = 1)
            if (unit != null && value != null) Text(unit, style = QS.text(13, FontWeight.Bold), color = QS.dim, modifier = Modifier.padding(bottom = 4.dp))
        }
    }
}

enum class ImasGachaSurface { PAGE, STAGE }

/** 1 回引く・10 回引く (左は枠だけ、右は塗り)。 */
@Composable
fun ImasGachaDrawButtons(
    buttons: List<GachaDrawButton>,
    modifier: Modifier = Modifier,
    surface: ImasGachaSurface = ImasGachaSurface.PAGE,
    again: Boolean = false,
    disabled: Boolean = false,
    onDraw: (GachaDrawButton) -> Unit
) {
    val ink = if (surface == ImasGachaSurface.PAGE) DS.ink else QS.ink
    val sub = if (surface == ImasGachaSurface.PAGE) DS.ink2 else QS.dim
    val line = if (surface == ImasGachaSurface.PAGE) DS.ink else QS.line
    val bg = DS.bg
    Row(modifier, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
        buttons.forEachIndexed { i, b ->
            val filled = i == buttons.lastIndex && surface == ImasGachaSurface.PAGE
            val enabled = !disabled && b.affordable
            val title = if (again) (if (b.count == 1u) L10n.Design.gachaAgain.resolve() else L10n.Design.gachaAgainCount(count = b.count.toInt()).resolve()) else b.title
            val shape = RoundedCornerShape(12.dp)
            Column(
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.Center,
                modifier = Modifier
                    .weight(if (i == buttons.lastIndex) 1.4f else 1f)
                    .heightIn(min = 58.dp)
                    .alpha(if (enabled) 1f else 0.45f)
                    .clip(shape)
                    .then(if (filled) Modifier.background(DS.ink, shape) else Modifier.border(BorderStroke(1.5.dp, line), shape))
                    .clickable(enabled = enabled, onClickLabel = "${title} ${b.priceLabel}") { onDraw(b) }
            ) {
                Text(title, style = QS.text(16, FontWeight.Bold), color = if (filled) bg else ink)
                Row {
                    Text(b.priceLabel, style = QS.num(13, FontWeight.Bold), color = if (filled) QS.dim else sub)
                    val note = b.note
                    if (note != null && !again) Text("・$note", style = QS.text(11), color = if (filled) QS.dim else sub)
                }
            }
        }
    }
}

// MARK: 結果の札

@Immutable
data class ImasGachaTicketModel(
    val rarity: GachaRarity,
    val kindTag: String,
    val title: String,
    val detail: String?,
    val color: String?,
    val brandColor: String?,
    val isNew: Boolean,
    val dupBadge: String?,
    val avatarLabel: String?
)

/** 試聴の帯。 */
@Composable
fun ImasGachaPreviewBar(title: String, isPlaying: Boolean, onToggle: () -> Unit) {
    Row(
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(10.dp),
        modifier = Modifier.fillMaxWidth().height(44.dp).background(QS.paperTile, RoundedCornerShape(10.dp))
            .padding(start = 12.dp, end = 2.dp)
    ) {
        ImasGachaEqualizer(isPlaying)
        Text(title, style = QS.text(14, FontWeight.Bold), color = QS.paperInk, maxLines = 1, overflow = TextOverflow.Ellipsis,
            modifier = Modifier.weight(1f, fill = false))
        Text(L10n.Design.previewLabel.resolve(), style = QS.text(12), color = QS.paperSub)
        Spacer(Modifier.weight(1f))
        Box(
            contentAlignment = Alignment.Center,
            modifier = Modifier.size(44.dp).clickable(onClickLabel = if (isPlaying) L10n.Design.previewStopA11y.resolve() else L10n.Design.previewPlayA11y.resolve()) { onToggle() }
        ) {
            Box(Modifier.size(32.dp).background(QS.paperInk, CircleShape), contentAlignment = Alignment.Center) {
                Icon(if (isPlaying) Icons.Filled.Stop else Icons.Filled.PlayArrow, null, tint = QS.paper, modifier = Modifier.size(16.dp))
            }
        }
    }
}

@Composable
fun ImasGachaEqualizer(isPlaying: Boolean) {
    val t by rememberInfiniteTransition(label = "eq").animateFloat(
        initialValue = 0f, targetValue = (Math.PI * 2).toFloat(),
        animationSpec = infiniteRepeatable(tween(900)),
        label = "eq"
    )
    Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(2.dp),
        modifier = Modifier.height(18.dp).clearAndSetSemantics {}) {
        listOf(9, 15, 11, 17).forEachIndexed { i, base ->
            val k = if (isPlaying) 0.4f + 0.6f * (0.5f + 0.5f * sin(t + i * 1.1f)) else 0.5f
            Box(Modifier.width(3.dp).height((base * k).dp).background(QS.paperInk, RoundedCornerShape(1.dp)))
        }
    }
}

/** 1 回の結果の大きい札。 */
@Composable
fun ImasGachaResultTicket(
    model: ImasGachaTicketModel,
    modifier: Modifier = Modifier,
    wearLabel: String = L10n.Design.gachaWear.resolve(),
    preview: (@Composable () -> Unit)? = null,
    onWear: (() -> Unit)?
) {
    val p = GachaInk.paper(model.rarity)
    val shape = RoundedCornerShape(20.dp)
    Column(
        modifier.fillMaxWidth().clip(shape).background(p.bg)
            .then(GachaInk.edge(model.rarity)?.let { Modifier.border(2.dp, it, shape) } ?: Modifier)
    ) {
        ImasGachaFoil(model.rarity, Modifier.fillMaxWidth().height(8.dp))
        Column(Modifier.padding(horizontal = 18.dp, vertical = 14.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                ImasGachaRarityChip(model.rarity)
                ImasGachaKindTag(model.kindTag, p.sub)
                Spacer(Modifier.weight(1f))
                model.dupBadge?.let { Text(it, style = QS.text(11, FontWeight.Bold), color = p.sub) }
                if (model.isNew) ImasGachaNewBadge()
            }
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                model.avatarLabel?.let {
                    ImasAvatar(label = it, seed = model.color, brand = model.brandColor, size = 84.dp, reservesPickRing = false)
                }
                Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text(model.title, style = QS.text(22, FontWeight.ExtraBold), color = p.ink)
                    model.detail?.let { Text(it, style = QS.text(12, FontWeight.Bold), color = p.sub) }
                }
            }
        }
        if (preview != null) Box(Modifier.padding(start = 18.dp, end = 18.dp, bottom = 14.dp)) { preview() }
        if (onWear != null) {
            com.fugaif.imaslivedb.ui.games.QuizTicketNotch(cut = QS.bg)
            Row(
                verticalAlignment = Alignment.CenterVertically,
                modifier = Modifier.fillMaxWidth().heightIn(min = 48.dp).clickable { onWear() }.padding(horizontal = 18.dp)
            ) {
                Text(wearLabel, style = QS.text(15, FontWeight.Bold), color = p.ink, modifier = Modifier.weight(1f))
                Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null, tint = p.ink)
            }
        }
    }
}

/** 10 回の結果の 1 行 (半券の形)。 */
@Composable
fun ImasGachaResultRow(model: ImasGachaTicketModel, modifier: Modifier = Modifier) {
    val p = GachaInk.paper(model.rarity)
    val shape = RoundedCornerShape(10.dp)
    Row(
        verticalAlignment = Alignment.CenterVertically,
        modifier = modifier.fillMaxWidth().heightIn(min = 50.dp).clip(shape).background(p.bg)
            .then(GachaInk.edge(model.rarity)?.let { Modifier.border(1.5.dp, it, shape) } ?: Modifier)
            .semantics(mergeDescendants = true) {}
    ) {
        ImasGachaFoil(model.rarity, Modifier.width(6.dp).height(50.dp))
        Box(Modifier.width(4.dp).height(50.dp).background(GachaInk.hex(model.color, QS.faint)))
        Row(
            verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp),
            modifier = Modifier.padding(horizontal = 10.dp)
        ) {
            Box(Modifier.widthIn(min = 40.dp)) { ImasGachaRarityChip(model.rarity) }
            Column(Modifier.weight(1f)) {
                Text(model.title, style = QS.text(14, FontWeight.Bold), color = p.ink, maxLines = 1, overflow = TextOverflow.Ellipsis)
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    ImasGachaKindTag(model.kindTag, p.sub)
                    model.detail?.let { Text(it, style = QS.text(11), color = p.sub, maxLines = 1, overflow = TextOverflow.Ellipsis) }
                }
            }
            model.dupBadge?.let { Text(it, style = QS.text(11, FontWeight.Bold), color = p.sub) }
            if (model.isNew) ImasGachaNewBadge()
        }
    }
}

/** レア度 1 つ分の称号の束。 */
@Composable
fun ImasGachaTitleGroupCard(group: GachaTitleGroup, onSelect: (GachaTitleRow) -> Unit) {
    val p = GachaInk.paper(group.rarity)
    val shape = RoundedCornerShape(16.dp)
    Column(Modifier.fillMaxWidth().clip(shape).background(p.bg).border(1.dp, GachaInk.edge(group.rarity) ?: DS.line, shape)) {
        ImasGachaFoil(group.rarity, Modifier.fillMaxWidth().height(6.dp))
        Row(
            verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp),
            modifier = Modifier.padding(start = 16.dp, end = 16.dp, top = 12.dp, bottom = 6.dp)
        ) {
            ImasGachaRarityChip(group.rarity)
            Text("${group.rows.size}", style = QS.num(15, FontWeight.Bold), color = p.sub)
        }
        group.rows.forEachIndexed { i, row ->
            if (i > 0) Box(Modifier.padding(start = 16.dp).fillMaxWidth().height(1.dp).background(if (group.rarity == GachaRarity.UR) QS.rowLine else QS.paperLine))
            Row(
                verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp),
                modifier = Modifier.fillMaxWidth().heightIn(min = 44.dp).clickable(
                    onClickLabel = if (row.isWorn) L10n.Design.gachaWornRowA11y(title = row.title, rarity = gachaRarityLabel(row.rarity)).resolve()
                    else L10n.Design.gachaRowA11y(title = row.title, rarity = gachaRarityLabel(row.rarity)).resolve()
                ) { onSelect(row) }.padding(horizontal = 16.dp)
            ) {
                Box(Modifier.width(4.dp).height(22.dp).background(GachaInk.hex(row.color, QS.faint)))
                Text(row.title, style = QS.text(15, if (row.isWorn) FontWeight.Bold else FontWeight.Normal), color = p.ink,
                    maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f))
                if (row.isWorn) Text(L10n.Design.gachaWorn.resolve(), style = QS.text(11, FontWeight.Bold), color = QS.paper,
                    modifier = Modifier.background(QS.paperInk, RoundedCornerShape(4.dp)).padding(horizontal = 6.dp, vertical = 1.dp))
                row.dupLabel?.let { Text(it, style = QS.text(12), color = p.sub) }
                ImasGachaKindTag(row.kindTag, p.sub)
            }
        }
        Spacer(Modifier.height(6.dp))
    }
}

/** 結果の札の上に並ぶ客席のペンライト。 */
@Composable
fun ImasGachaStickRow(color: Color, count: Int = 12) {
    Row(Modifier.fillMaxWidth().padding(horizontal = 4.dp).clearAndSetSemantics {}, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        repeat(count) {
            Column(Modifier.weight(1f), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(2.dp)) {
                Box(Modifier.fillMaxWidth().height(26.dp).background(color, RoundedCornerShape(6.dp, 6.dp, 3.dp, 3.dp)))
                Box(Modifier.width(10.dp).height(6.dp).background(QS.line, RoundedCornerShape(0.dp, 0.dp, 3.dp, 3.dp)))
            }
        }
    }
}

/** 「タップで開演」。合図の色で予告する (虹は 1 字ずつ違う色)。 */
@Composable
fun ImasGachaCueText(text: String, cue: GachaStage, modifier: Modifier = Modifier) {
    val colors = GachaInk.stage(cue)
    Row(modifier.clearAndSetSemantics { contentDescription = text }) {
        text.forEachIndexed { i, ch -> Text(ch.toString(), style = QS.text(20, FontWeight.ExtraBold), color = colors[i % colors.size]) }
    }
}

// MARK: 会場

sealed interface GachaMonitor {
    data object Blank : GachaMonitor
    data class Silhouette(val color: Color) : GachaMonitor
    data class Clock(val progress: Float) : GachaMonitor
    data object GlassShoe : GachaMonitor
    data class Feathers(val progress: Float, val sky: Boolean) : GachaMonitor
}

@Immutable
data class GachaVenueState(
    val penlights: List<Color> = emptyList(),
    val penlightWave: Float = 0f,
    val waveColors: List<Color> = emptyList(),
    val stageLight: List<Color>? = null,
    val zoom: Int = 0,
    val pan: Float = 0f,
    val monitor: GachaMonitor = GachaMonitor.Blank,
    val curtain: Float? = null,
    val blackout: Boolean = false,
    val puchunLine: Float? = null
)

@Immutable
data class ImasGachaPillarState(
    val colors: List<Color>,
    val fromColors: List<Color>? = null,
    val rise: Float = 0f,
    val promote: Float = 0f,
    val flipped: Boolean = false
)

/** 会場の絵 (暗い客席とステージ・吊りモニター・客席のペンライト・光の柱)。 */
@Composable
fun ImasGachaVenue(
    state: GachaVenueState,
    modifier: Modifier = Modifier,
    pillars: List<ImasGachaPillarState> = emptyList(),
    zoomScale: Float = listOf(1f, 1.18f, 1.36f, 1.56f)[state.zoom.coerceIn(0, 3)],
    onTapPillar: ((Int) -> Unit)? = null
) {
    BoxWithConstraints(modifier.fillMaxSize().background(GachaInk.venue).clearAndSetSemantics {}) {
        val w = maxWidth
        val h = maxHeight
        Canvas(
            Modifier.fillMaxSize().graphicsLayer {
                scaleX = zoomScale; scaleY = zoomScale
                translationX = state.pan * size.width * 0.06f
                transformOrigin = TransformOrigin(0.5f, 0.34f)
            }
        ) { drawStage(state); drawCrowd(state) }
        if (pillars.isNotEmpty()) {
            Box(Modifier.offset(y = h * 0.27f).height(h * 0.5f).fillMaxWidth()) {
                ImasGachaPillars(pillars, onTapPillar)
            }
        }
        if (state.blackout) Box(Modifier.fillMaxSize().background(Color.Black.copy(alpha = 0.94f)))
        state.puchunLine?.let { line ->
            Canvas(Modifier.fillMaxSize()) {
                val lw = size.width * (1 - line * 0.6f)
                drawRect(GachaInk.white.copy(alpha = 1 - line), Offset((size.width - lw) / 2, size.height * 0.4f),
                    Size(lw, maxOf(1f, 4.dp.toPx() * (1 - line))))
            }
        }
    }
}

private fun DrawScope.drawStage(s: GachaVenueState) {
    val w = size.width
    val h = size.height
    val top = h * 0.14f
    val bottom = h * 0.56f
    drawRect(GachaInk.wall, Offset(-w * 0.1f, top), Size(w * 1.2f, bottom - top))
    val floor = Path().apply {
        moveTo(w * 0.12f, bottom - h * 0.06f); lineTo(w * 0.88f, bottom - h * 0.06f)
        lineTo(w * 1.05f, bottom + h * 0.02f); lineTo(-w * 0.05f, bottom + h * 0.02f); close()
    }
    drawPath(floor, GachaInk.floor)
    s.stageLight?.let { light ->
        for (i in 0 until 5) {
            val x = w * (0.18f + 0.16f * i)
            val c = light[i % light.size]
            val beam = Path().apply {
                moveTo(x - 6.dp.toPx(), top); lineTo(x + 6.dp.toPx(), top)
                lineTo(x + 34.dp.toPx(), bottom - h * 0.05f); lineTo(x - 34.dp.toPx(), bottom - h * 0.05f); close()
            }
            drawPath(beam, c.copy(alpha = 0.22f))
            drawOval(c.copy(alpha = 0.35f), Offset(x - 35.dp.toPx(), bottom - h * 0.05f - 6.dp.toPx()), Size(70.dp.toPx(), 12.dp.toPx()))
        }
    }
    drawRect(GachaInk.rig, Offset(-w * 0.1f, top), Size(w * 1.2f, 4.dp.toPx()))
    val mw = w * 0.42f
    val mh = mw * 0.56f
    val mTop = top + h * 0.03f
    for (sgn in listOf(-1f, 1f)) {
        drawRect(GachaInk.rig, Offset(w / 2 + sgn * mw * 0.35f, top), Size(1.5.dp.toPx(), mTop - top))
    }
    val mLeft = (w - mw) / 2
    drawRect(GachaInk.monitor, Offset(mLeft, mTop), Size(mw, mh))
    drawMonitor(s.monitor, Offset(mLeft, mTop), Size(mw, mh))
    drawRect(GachaInk.rig, Offset(mLeft, mTop), Size(mw, mh), style = Stroke(3.dp.toPx()))
    s.curtain?.let { up ->
        val ch = bottom - top
        drawRect(GachaInk.theaterYellow.copy(alpha = 0.5f * up), Offset(-w * 0.1f, top), Size(w * 1.2f, ch))
        val stripe = w * 1.2f / 12
        for (i in 0 until 12) {
            drawRect(if (i % 2 == 0) GachaInk.curtain else GachaInk.curtainFold, Offset(-w * 0.1f + stripe * i, top), Size(stripe, ch * (1 - up)))
        }
    }
}

private fun DrawScope.drawMonitor(m: GachaMonitor, o: Offset, sz: Size) {
    val w = sz.width
    val h = sz.height
    when (m) {
        GachaMonitor.Blank -> Unit
        is GachaMonitor.Silhouette -> {
            drawRect(m.color.copy(alpha = 0.35f), o, sz)
            drawCircle(Color.Black, h * 0.17f, Offset(o.x + w / 2, o.y + h * 0.43f))
            drawRoundRect(Color.Black, Offset(o.x + w / 2 - h * 0.31f, o.y + h * 0.64f), Size(h * 0.62f, h * 0.36f), CornerRadius(h * 0.25f))
        }
        is GachaMonitor.Clock -> {
            val c = Offset(o.x + w / 2, o.y + h / 2)
            drawCircle(GachaInk.white, h * 0.4f, c, style = Stroke(2.dp.toPx()))
            for (i in 0 until 12) rotate(i * 30f, c) { drawRect(GachaInk.white, Offset(c.x - 0.75f, c.y - h * 0.37f), Size(1.5.dp.toPx(), h * 0.06f)) }
            rotate(-360f * (1 - m.progress), c) { drawRect(GachaInk.white, Offset(c.x - 1.dp.toPx(), c.y - h * 0.32f), Size(2.dp.toPx(), h * 0.32f)) }
            rotate(-30f * (1 - m.progress), c) { drawRect(GachaInk.white, Offset(c.x - 1.75.dp.toPx(), c.y - h * 0.22f), Size(3.5.dp.toPx(), h * 0.22f)) }
        }
        GachaMonitor.GlassShoe -> {
            // 片方だけのガラスの靴 (かかとの高い靴の形)。
            val shoe = Path().apply {
                moveTo(o.x + w * 0.3f, o.y + h * 0.7f)
                lineTo(o.x + w * 0.68f, o.y + h * 0.7f)
                quadraticTo(o.x + w * 0.72f, o.y + h * 0.58f, o.x + w * 0.58f, o.y + h * 0.55f)
                lineTo(o.x + w * 0.42f, o.y + h * 0.35f)
                lineTo(o.x + w * 0.34f, o.y + h * 0.38f)
                lineTo(o.x + w * 0.34f, o.y + h * 0.7f)
                close()
            }
            drawPath(shoe, GachaInk.glass)
        }
        is GachaMonitor.Feathers -> {
            if (m.sky) {
                drawRect(GachaInk.skyHigh, o, Size(w, h / 2))
                drawRect(GachaInk.sky, Offset(o.x, o.y + h / 2), Size(w, h / 2))
            }
            val n = if (m.sky) 9 else 5
            for (i in 0 until n) {
                val fx = o.x + w * (0.12f + 0.1f * i)
                val fy = o.y + h * (1.1f - m.progress * (0.8f + 0.08f * (i % 4)))
                if (fy in o.y..(o.y + h)) {
                    rotate(i * 37f + m.progress * 90f, Offset(fx, fy)) {
                        drawOval(GachaInk.white, Offset(fx - 4.dp.toPx(), fy - 9.dp.toPx()), Size(8.dp.toPx(), 18.dp.toPx()))
                    }
                }
            }
        }
    }
}

private fun DrawScope.drawCrowd(s: GachaVenueState) {
    val w = size.width
    val h = size.height
    for (r in 0 until 5) {
        val perRow = 13 - r
        val stick = (10 + r * 3).dp.toPx()
        val y = h * (0.62f + 0.075f * r)
        for (c in 0 until perRow) {
            val x = w * (c + if (r % 2 == 0) 0.5f else 0.8f) / perRow
            val idx = r * 13 + c
            val color = when {
                s.waveColors.isNotEmpty() && c.toFloat() / maxOf(perRow - 1, 1) <= s.penlightWave -> s.waveColors[c % s.waveColors.size]
                s.penlights.isEmpty() -> GachaInk.unlit
                else -> s.penlights[idx % s.penlights.size]
            }
            val yy = y + ((c * 7 + r * 3) % 5)
            rotate(-8f, Offset(x, yy)) {
                drawRoundRect(color, Offset(x - stick * 0.21f, yy - stick), Size(stick * 0.42f, stick * 1.6f), CornerRadius(stick * 0.25f))
                drawRoundRect(GachaInk.rig, Offset(x - stick * 0.15f, yy + stick * 0.65f), Size(stick * 0.3f, stick * 0.5f), CornerRadius(2f))
            }
        }
    }
}

/** 床から立つ光の柱。1 本でも 10 本のときと同じ幅。 */
@Composable
fun ImasGachaPillars(pillars: List<ImasGachaPillarState>, onTap: ((Int) -> Unit)?) {
    BoxWithConstraints(Modifier.fillMaxSize()) {
        val slot = maxWidth / 10.5f
        val pw = slot * 0.62f
        val h = maxHeight
        Row(Modifier.align(Alignment.Center).fillMaxHeight(), verticalAlignment = Alignment.Bottom) {
            pillars.forEachIndexed { i, p ->
                Box(
                    contentAlignment = Alignment.BottomCenter,
                    modifier = Modifier.width(slot).fillMaxHeight()
                        .clickable(enabled = onTap != null && !p.flipped, onClickLabel = L10n.Design.gachaFlipA11y(number = i + 1).resolve()) { onTap?.invoke(i) }
                ) {
                    val ph = h * p.rise
                    Box(Modifier.width(pw * 2).height(8.dp).offset(y = 4.dp).background(p.colors.first().copy(alpha = 0.5f), CircleShape))
                    Box(Modifier.width(pw).height(ph).alpha(if (p.flipped) 0.25f else 0.88f)) {
                        PillarStripes(p.fromColors ?: p.colors, i, Modifier.fillMaxSize())
                        if (p.fromColors != null) PillarStripes(p.colors, i, Modifier.fillMaxWidth().height(ph * p.promote))
                    }
                }
            }
        }
    }
}

@Composable
private fun PillarStripes(colors: List<Color>, index: Int, modifier: Modifier) {
    Column(modifier) { colors.indices.forEach { k -> Box(Modifier.weight(1f).fillMaxWidth().background(colors[(k + index) % colors.size])) } }
}

/** P名刺の表の右上に刷る称号の札 (「♪ Thank You!」と SR の箔)。 */
@Composable
fun ImasMeishiTitlePlate(
    label: String,
    rarity: String,
    paper: Color,
    ink: Color,
    line: Color,
    scale: Float = 1f
) {
    val r = uniffi.imas_core.gachaParseRarity(rarity) ?: GachaRarity.N
    val shape = RoundedCornerShape((3 * scale).dp)
    Row(
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy((3 * scale).dp),
        modifier = Modifier.widthIn(max = (170 * scale).dp).background(paper, shape).border((0.5f * scale).dp, line, shape)
            .padding(horizontal = (5 * scale).dp, vertical = (2 * scale).dp)
            .clearAndSetSemantics { contentDescription = L10n.Design.cardTitleA11y(title = label, rarity = rarity).text() }
    ) {
        Text("♪", fontSize = (7 * scale).sp, color = ink)
        Text(label, fontSize = (7.5f * scale).sp, fontWeight = FontWeight.Bold, color = ink, maxLines = 1, overflow = TextOverflow.Ellipsis,
            modifier = Modifier.weight(1f, fill = false))
        Box(Modifier.clip(RoundedCornerShape((2 * scale).dp))) {
            ImasGachaFoil(r, Modifier.matchParentSize())
            Text(rarity, fontSize = (6.5f * scale).sp, fontWeight = FontWeight.ExtraBold, color = GachaInk.chipInk(r),
                modifier = Modifier.padding(horizontal = (3 * scale).dp))
        }
    }
}
