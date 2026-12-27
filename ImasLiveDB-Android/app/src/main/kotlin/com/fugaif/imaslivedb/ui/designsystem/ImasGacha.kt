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
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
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
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.fugaif.imaslivedb.data.model.ImasUnit
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasColorsLight
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import com.fugaif.imaslivedb.ui.theme.LocalImasColors
import com.fugaif.imaslivedb.ui.theme.QS
import com.fugaif.imaslivedb.ui.theme.hexToColor
import com.fugaif.imaslivedb.ui.theme.imasPress
import kotlin.math.pow
import kotlin.math.roundToInt
import kotlin.math.sin
import uniffi.imas_core.GachaDrawButton
import uniffi.imas_core.GachaRarity
import uniffi.imas_core.GachaStage
import uniffi.imas_core.GachaTitleGroup
import uniffi.imas_core.GachaTitleRow
import uniffi.imas_core.gachaRarityLabel

// 称号ガチャの部品 (docs/DESIGN_SYSTEM.md §6.23)。iOS `ImasGacha.swift` の移植。
// 箔は縞で描く (ぼかしたグラデーション・光は使わない)。会場 (演出) は 3D で描いた動画 (ui/games/GachaVenue.kt)。
// ここは、その上に重ねる札だけ。

object GachaInk {
    val white = Color(0xFFF6F1E7)
    val gold = Color(0xFFF2D27A)
    val rainbow = listOf(0xFFFF6B8B, 0xFFFFB34D, 0xFFFFE24D, 0xFF6EE07A, 0xFF5EC8FF, 0xFF9A7BFF, 0xFFF28CE0).map { Color(it) }

    fun stage(s: GachaStage): List<Color> = when (s) {
        GachaStage.WHITE -> listOf(white)
        GachaStage.GOLD -> listOf(gold)
        GachaStage.RAINBOW -> rainbow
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
fun ImasGachaRarityChip(rarity: GachaRarity, modifier: Modifier = Modifier, size: Int = 13) {
    val shape = RoundedCornerShape((size * 0.3f).dp)
    Box(modifier.clip(shape)) {
        ImasGachaFoil(rarity, Modifier.matchParentSize())
        Text(
            gachaRarityLabel(rarity), style = QS.mono(size).copy(fontWeight = FontWeight.ExtraBold),
            color = GachaInk.chipInk(rarity), modifier = Modifier.padding(horizontal = (size * 0.54f).dp, vertical = 1.dp)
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

/** 種類ごとの割合の行 (種類・1 つあたり・割合)。 */
@Composable
fun ImasGachaKindRateRow(label: String, each: String?, rate: String) {
    Row(
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(10.dp),
        modifier = Modifier.fillMaxWidth().heightIn(min = 44.dp).padding(horizontal = DS.Space.rowH)
            .semantics(mergeDescendants = true) {}
    ) {
        Text(label, style = ImasTextRole.VALUE.style, color = DS.ink, modifier = if (each == null) Modifier.weight(1f) else Modifier)
        if (each != null) Text(each, style = ImasTextRole.NOTE.style, color = ImasTextRole.NOTE.color, modifier = Modifier.weight(1f))
        if (rate.isNotEmpty()) Text(rate, style = ImasTextRole.VALUE.style.copy(fontFeatureSettings = "tnum"), color = DS.ink)
    }
}

// MARK: ポイント・引くボタン

/** 題の右の、持っている pt。 */
@Composable
fun ImasGachaBalance(balance: Int, modifier: Modifier = Modifier) {
    Row(modifier.semantics(mergeDescendants = true) {}) {
        Text("$balance", style = QS.num(20), color = DS.ink, modifier = Modifier.alignByBaseline())
        Text("pt", style = QS.text(12), color = DS.ink2, modifier = Modifier.padding(start = 1.dp).alignByBaseline())
    }
}

/** 券の下に 2 つ並べる文字の入口 (値段と出る割合・集めた称号)。 */
@Composable
fun ImasGachaLink(title: String, modifier: Modifier = Modifier, count: Int? = null, onClick: () -> Unit) {
    Row(
        horizontalArrangement = Arrangement.spacedBy(6.dp, Alignment.CenterHorizontally),
        verticalAlignment = Alignment.CenterVertically,
        modifier = modifier.heightIn(min = 44.dp).imasPress(onClick = onClick)
    ) {
        Text(title, style = QS.text(14), color = DS.ink, maxLines = 1)
        if (count != null) Text("%,d".format(count), style = QS.num(16), color = DS.ink, maxLines = 1)
    }
}

@Composable
fun ImasGachaLinkDivider() {
    Box(Modifier.width(1.dp).height(24.dp).background(DS.sep))
}

enum class ImasGachaSurface { PAGE, STAGE }

/** 1 回引く・10 連引く (左は枠だけ、右は塗り)。 */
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
    val dark = LocalImasColors.current.dark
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
                // 塗りのボタンの値段。無料は金 (塗りが明るくなるダークでは墨)。
                val filledPrice = if (b.price > 0u) QS.dim else if (dark) bg else GachaInk.gold
                Text(b.priceLabel, style = QS.num(14, FontWeight.Bold), color = if (filled) filledPrice else sub)
            }
        }
    }
}

// MARK: 結果の札

/** 札に出す絵。ほかの画面と同じ部品で描く。 */
sealed interface ImasGachaArt {
    /** ジャケット (無ければブランドの色の面に曲名)。 */
    data class SongArt(val title: String, val brandId: String?, val url: String?) : ImasGachaArt

    /** 設定した写真か判子。 */
    data class IdolArt(val id: String, val label: String, val color: String?) : ImasGachaArt
    data class UnitArt(val unit: ImasUnit?) : ImasGachaArt

    /** 初日の日付 (画像が無いので、ライブの一覧と同じ半券の日付)。 */
    data class EventArt(val date: ImasStubDate?) : ImasGachaArt
}

/** 札は紙の色の上に出すので、端末が暗い表示でも明るい側の色で描く。 */
@Composable
private fun OnPaper(content: @Composable () -> Unit) =
    CompositionLocalProvider(LocalImasColors provides ImasColorsLight, content = content)

@Composable
fun ImasGachaArtView(art: ImasGachaArt, size: Dp) = OnPaper {
    when (art) {
        is ImasGachaArt.SongArt -> ImasArtwork(title = art.title, brand = art.brandId, size = size, imageUrl = art.url)
        is ImasGachaArt.IdolArt -> ImasAvatar(label = art.label, seed = art.color, size = size, entityId = art.id, reservesPickRing = false)
        is ImasGachaArt.UnitArt -> if (art.unit != null) ImasUnitAvatar(art.unit, size = size) else StubArt(null, size)
        is ImasGachaArt.EventArt -> StubArt(art.date, size)
    }
}

@Composable
private fun StubArt(date: ImasStubDate?, size: Dp) {
    val shape = RoundedCornerShape((size.value * 0.08f).coerceIn(3f, 10f).dp)
    val s = size.value
    Column(
        Modifier.size(size).background(QS.paper, shape).border(1.dp, QS.paperLine, shape).clearAndSetSemantics {},
        horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center
    ) {
        if (date != null) {
            val small = QS.mono((s * 0.14f).roundToInt().coerceAtLeast(5), tracking = s * 0.011f)
            if (date.top.isNotEmpty()) Text(date.top, style = small, color = QS.paperInk, maxLines = 1)
            val big = if (date.big.length > 3) 0.3f else 0.44f
            Text(date.big, style = QS.num((s * big).roundToInt()), color = QS.paperInk, maxLines = 1)
            if (s > 50 && date.bottom.isNotEmpty()) Text(date.bottom, style = small, color = date.weekdayColor, maxLines = 1)
        }
    }
}

/** 結果の札 1 枚に出すもの。 */
data class ImasGachaTicketModel(
    val rarity: GachaRarity,
    val kindTag: String,
    val title: String,
    val detail: String?,
    val color: String?,
    val isNew: Boolean,
    val dupBadge: String?,
    val art: ImasGachaArt
)

/** 演出とリザルトの画面の左右の余白。 */
object GachaStageSize {
    val side = 20.dp
}

object ImasGachaBoardSize {
    val width = 360.dp
    val height = 206.dp
}

private val BoardInk = Color(0xFF10131A)

fun gachaEase(v: Float): Float { val u = v.coerceIn(0f, 1f); return u * u * (3 - 2 * u) }

/**
 * 吊りモニターに出す札。大きさは決め打ち (呼び出し側でモニターの形に合わせて変形する)。
 *
 * @param rarity いま見せるレア度 (昇格の前は 1 つ下)。
 * @param name 称号の出方 (0→1)。
 * @param pop レア度の札の弾み。
 * @param showsChevron 押すと詳細が開く札に付ける矢印。
 */
@Composable
fun ImasGachaBoard(model: ImasGachaTicketModel, rarity: GachaRarity, name: Float = 1f, pop: Float = 1f, showsChevron: Boolean = false) {
    val density = LocalDensity.current
    // 絵の中の文字なので、文字の大きさの設定では変えない。
    CompositionLocalProvider(LocalDensity provides Density(density.density, 1f)) {
        val slide = gachaEase(name / 0.5f)
        val show = ((name - 0.4f) / 0.6f).coerceIn(0f, 1f)
        Row(
            Modifier.size(ImasGachaBoardSize.width, ImasGachaBoardSize.height).padding(start = 16.dp, end = if (showsChevron) 12.dp else 14.dp),
            verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            Box(Modifier.graphicsLayer {
                val k = if (show > 0f) 1 + 2.5f * (show - 1).pow(3) + 1.5f * (show - 1).pow(2) else 0f
                scaleX = k; scaleY = k; alpha = if (show > 0f) 1f else 0f
            }) { ImasGachaArtView(model.art, 104.dp) }
            Column(Modifier.weight(1f)) {
                Row(
                    Modifier.graphicsLayer { translationX = (1 - slide) * -50.dp.toPx(); translationY = (1 - slide) * 36.dp.toPx() },
                    verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    ImasGachaRarityChip(rarity, Modifier.graphicsLayer { scaleX = pop; scaleY = pop }, size = 22)
                    ImasGachaKindTag(model.kindTag, BoardInk)
                    if (model.isNew) ImasGachaNewBadge() else model.dupBadge?.let { Text(it, style = QS.text(12, FontWeight.Bold), color = BoardInk) }
                }
                Column(
                    Modifier.padding(top = 8.dp).graphicsLayer {
                        alpha = (show * 2.5f).coerceAtMost(1f)
                        val k = 1.18f - 0.18f * (1 - (1 - show).pow(3))
                        scaleX = k; scaleY = k; transformOrigin = TransformOrigin(0f, 0.5f)
                    },
                    verticalArrangement = Arrangement.spacedBy(4.dp)
                ) {
                    val size = boardTitleSize(model, showsChevron)
                    Text(model.title, style = QS.text(size, FontWeight.ExtraBold).copy(lineHeight = (size * 1.14f).sp), color = BoardInk,
                        maxLines = 3, overflow = TextOverflow.Ellipsis)
                    model.detail?.let { Text(it, style = QS.text(15, FontWeight.Bold), color = BoardInk, maxLines = 1, overflow = TextOverflow.Ellipsis) }
                }
            }
            if (showsChevron) Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null, tint = BoardInk.copy(alpha = 0.6f), modifier = Modifier.size(24.dp))
        }
    }
}

/** 欄の幅に 1 行で入る大きさ。長いものは折り返す。 */
private fun boardTitleSize(model: ImasGachaTicketModel, chevron: Boolean): Int {
    if (model.art is ImasGachaArt.EventArt) return if (model.title.length > 34) 18 else 23
    val em = model.title.sumOf { if (it.code < 128) 0.6 else 1.0 }
    val fit = ((if (chevron) 186 else 206) / maxOf(em, 1.0)).toInt()
    return if (em > 22) 19 else fit.coerceIn(24, 44)
}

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

/** 1 回の結果で、モニターの下に出す紙 (試聴と「名刺に付ける」)。 */
@Composable
fun ImasGachaResultBar(
    rarity: GachaRarity,
    modifier: Modifier = Modifier,
    wearLabel: String = L10n.Design.gachaWear.resolve(),
    preview: (@Composable () -> Unit)? = null,
    onWear: () -> Unit
) {
    val p = GachaInk.paper(rarity)
    Column(modifier.fillMaxWidth().clip(RoundedCornerShape(20.dp)).background(p.bg)) {
        ImasGachaFoil(rarity, Modifier.fillMaxWidth().height(8.dp))
        if (preview != null) Box(Modifier.padding(horizontal = 18.dp, vertical = 14.dp)) { preview() }
        if (preview != null) Canvas(Modifier.fillMaxWidth().height(1.5.dp)) {
            drawLine(QS.paperDash, Offset(0f, size.height / 2), Offset(size.width, size.height / 2), size.height,
                pathEffect = PathEffect.dashPathEffect(floatArrayOf(5.dp.toPx(), 4.dp.toPx())))
        }
        Row(
            verticalAlignment = Alignment.CenterVertically,
            modifier = Modifier.fillMaxWidth().heightIn(min = 48.dp).clickable { onWear() }.padding(horizontal = 18.dp)
        ) {
            Text(wearLabel, style = QS.text(15, FontWeight.Bold), color = p.ink, modifier = Modifier.weight(1f))
            Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null, tint = p.ink)
        }
    }
}

/**
 * 10 回の結果の 1 行 (半券の形)。押すと詳細が開く。
 *
 * @param showsChevron 詳細を開けるか。手元のマスタにまだ無いものには矢印を付けない。
 */
@Composable
fun ImasGachaResultRow(model: ImasGachaTicketModel, modifier: Modifier = Modifier, showsChevron: Boolean = true) {
    val p = GachaInk.paper(model.rarity)
    val shape = RoundedCornerShape(10.dp)
    Row(
        verticalAlignment = Alignment.CenterVertically,
        modifier = modifier.fillMaxWidth().height(IntrinsicSize.Min).heightIn(min = 44.dp).clip(shape).background(p.bg)
            .then(GachaInk.edge(model.rarity)?.let { Modifier.border(1.5.dp, it, shape) } ?: Modifier)
            .semantics(mergeDescendants = true) {}
    ) {
        ImasGachaFoil(model.rarity, Modifier.width(6.dp).fillMaxHeight())
        Box(Modifier.width(4.dp).fillMaxHeight().background(GachaInk.hex(model.color, QS.faint)))
        Row(
            verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp),
            modifier = Modifier.padding(horizontal = 10.dp, vertical = 5.dp)
        ) {
            Box(Modifier.widthIn(min = 40.dp)) { ImasGachaRarityChip(model.rarity) }
            ImasGachaArtView(model.art, 34.dp)
            Column(Modifier.weight(1f)) {
                Text(model.title, style = QS.text(14, FontWeight.Bold), color = p.ink, maxLines = 1, overflow = TextOverflow.Ellipsis)
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    ImasGachaKindTag(model.kindTag, p.sub)
                    model.detail?.let { Text(it, style = QS.text(11), color = p.sub, maxLines = 1, overflow = TextOverflow.Ellipsis) }
                }
            }
            model.dupBadge?.let { Text(it, style = QS.text(11, FontWeight.Bold), color = p.sub) }
            if (model.isNew) ImasGachaNewBadge()
            Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null, tint = if (showsChevron) p.sub else Color.Transparent, modifier = Modifier.size(18.dp))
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

/** 「タップで開演」。合図の色で予告する (虹は 1 字ずつ違う色)。 */
@Composable
fun ImasGachaCueText(text: String, cue: GachaStage, modifier: Modifier = Modifier) {
    val colors = GachaInk.stage(cue)
    Row(modifier.clearAndSetSemantics { contentDescription = text }) {
        text.forEachIndexed { i, ch -> Text(ch.toString(), style = QS.text(20, FontWeight.ExtraBold), color = colors[i % colors.size]) }
    }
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
