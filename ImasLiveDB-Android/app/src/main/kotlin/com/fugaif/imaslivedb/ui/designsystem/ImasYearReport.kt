package com.fugaif.imaslivedb.ui.designsystem

import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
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
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasAlwaysDark
import com.fugaif.imaslivedb.ui.theme.ImasType
import com.fugaif.imaslivedb.ui.theme.imasPress
import kotlinx.coroutines.delay
import kotlin.math.roundToInt

// =============================================================================
// 今年の P 活動報告 (1 年の記録をめくって見せる物語) の部品。iOS `ImasYearReport.swift` の移植。
//
// 地は客席の闇 (電光掲示板と同じ暗い板)。「ぜんぶ」は暗い板の上の明るい紙。
// 動きは `animate` が真になったときに 1 回だけ。動きを減らす設定 (端末のアニメーション 0 倍) では
// 動かさず、最後の形をそのまま出す。
//
// ImasStoryProgress        上の細い進み具合 (ページ数ぶんの棒)
// ImasYearCountUp          数え上がる大きな数
// ImasYearStubRow          ① 参加した公演の半券の行 (同じライブの DAY はまとめた 1 行)
// ImasYearStubRoll         ① 半券の行が下から流れてくる束 (入りきらなければその中だけスクロール)
// ImasYearJacketGrid       回収した曲のジャケットの格子
// ImasYearBoardRow         暗い板の上の名前と数の 1 行 (使った金額の費目)
// ImasJapanTileMap         ③ 都道府県の升の地図 (行った県が順に灯る)
// ImasJacketFlip           ④ ジャケットが裏返って出てくる
// ImasYearShareTile        ⑤ シェアする画像を選ぶ格子のます (画像そのものは ui/share/YearReportShareCard)
// ImasYearLedgerSheet      「〈年〉 年のぜんぶ」の明るい紙 (+ ImasYearLedgerHeading / ImasYearLedgerRow)
// ImasYearReportBoard      物語のページの地 (暗い板)
// ImasYearImprint / ImasYearTitle / ImasYearNote  暗い板の上の刻印・題・添え書き
// =============================================================================

object ImasYearReportStyle {
    val title = ImasType.heading(24.sp, FontWeight.ExtraBold)
    val big = ImasType.numeral(96.sp, FontWeight.SemiBold)
    val mid = ImasType.numeral(60.sp, FontWeight.SemiBold)
}

/** 上の進み具合。今のページは [progress] (0〜1) まで埋まる。 */
@Composable
fun ImasStoryProgress(count: Int, index: Int, progress: Float, modifier: Modifier = Modifier) {
    val ink = DS.boardInk
    Row(
        modifier
            .fillMaxWidth()
            .semantics { contentDescription = L10n.Design.pageA11y(total = count, page = index + 1).text() },
        horizontalArrangement = Arrangement.spacedBy(DS.Space.gapTight)
    ) {
        repeat(count) { i ->
            val fill = when {
                i < index -> 1f
                i == index -> progress.coerceIn(0f, 1f)
                else -> 0f
            }
            Box(
                Modifier
                    .weight(1f)
                    .height(DS.Space.gapTight)
                    .clip(CircleShape)
                    .background(DS.boardLine)
                    .drawBehind { drawRect(ink, size = Size(size.width * fill, size.height)) }
            )
        }
    }
}

/** 数え上がる大きな数 (動きを減らす設定では最初から最後の数)。 */
@Composable
fun ImasYearCountUp(
    value: Int,
    animate: Boolean,
    modifier: Modifier = Modifier,
    style: androidx.compose.ui.text.TextStyle = ImasYearReportStyle.mid
) {
    val reduce = rememberReduceMotion()
    val shown = remember { Animatable(0f) }
    LaunchedEffect(animate, value) {
        if (!animate || reduce) {
            shown.snapTo(value.toFloat())
        } else {
            shown.snapTo(0f)
            shown.animateTo(value.toFloat(), tween(900, easing = FastOutSlowInEasing))
        }
    }
    Text(
        "${shown.value.roundToInt()}",
        style = style,
        color = DS.boardInk,
        modifier = modifier.semantics { contentDescription = "$value" }
    )
}

/** 半券の行の下の点線。 */
private fun Modifier.boardDash(line: Color): Modifier = drawBehind {
    drawLine(
        line, Offset(0f, size.height), Offset(size.width, size.height),
        strokeWidth = 1.dp.toPx(),
        pathEffect = PathEffect.dashPathEffect(floatArrayOf(3.dp.toPx(), 3.dp.toPx()))
    )
}

/** ① 半券の 1 行 (日付・公演・会場・配信の札)。日付は「4/25」「4/25–26」。 */
@Composable
fun ImasYearStubRow(
    dateLabel: String,
    title: String,
    venue: String?,
    /** 「配信」「一部配信」。全部現地なら無し。 */
    streamLabel: String?,
    modifier: Modifier = Modifier
) {
    Row(
        modifier
            .fillMaxWidth()
            .boardDash(DS.boardLine)
            .padding(vertical = DS.Space.gapTight + 2.dp)
            .semantics(mergeDescendants = true) {},
        horizontalArrangement = Arrangement.spacedBy(DS.Space.gap),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Text(
            dateLabel, style = ImasType.numeral(14.sp, FontWeight.SemiBold), color = DS.boardInk,
            maxLines = 1, softWrap = false, modifier = Modifier.width(66.dp)
        )
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(1.dp)) {
            Row(horizontalArrangement = Arrangement.spacedBy(DS.Space.gapTight), verticalAlignment = Alignment.CenterVertically) {
                Text(
                    title, style = ImasType.text(12.sp, FontWeight.Bold), color = DS.boardInk,
                    maxLines = 2, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f, fill = false)
                )
                if (streamLabel != null) {
                    Text(
                        streamLabel, style = ImasType.mono(9.sp), color = DS.lamp, maxLines = 1, softWrap = false,
                        modifier = Modifier
                            .border(1.dp, DS.lamp, RoundedCornerShape(3.dp))
                            .padding(horizontal = 3.dp)
                    )
                }
            }
            if (venue != null) {
                Text(venue, style = ImasType.text(11.sp), color = DS.boardDim, maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
        }
    }
}

/**
 * ① 半券の束。下から流れて上がってくる (動きを減らす設定では止まったまま)。
 * 行が入りきらないときはこの中だけスクロールできる (下の行が切れて見えない形にしない)。
 */
@Composable
fun ImasYearStubRoll(
    count: Int,
    animate: Boolean,
    modifier: Modifier = Modifier,
    /** 指でスクロールしている間だけ真 (読んでいる間はページを進めないため)。 */
    onScrolling: (Boolean) -> Unit = {},
    row: @Composable (Int) -> Unit
) {
    val reduce = rememberReduceMotion()
    val offset = remember { Animatable(0f) }
    val scroll = rememberScrollState()
    LaunchedEffect(scroll.isScrollInProgress) { onScrolling(scroll.isScrollInProgress) }
    BoxWithConstraints(
        modifier
            .fillMaxWidth()
            .clipToBounds()
    ) {
        val heightPx = with(LocalDensity.current) { maxHeight.toPx() }
        LaunchedEffect(animate, heightPx, count) {
            if (!animate || reduce) {
                offset.snapTo(0f)
            } else {
                offset.snapTo(heightPx)
                offset.animateTo(
                    0f,
                    tween(
                        (minOf(3.0, 1.0 + count * 0.15) * 1000).toInt(),
                        easing = CubicBezierEasing(0.25f, 0.1f, 0.25f, 1f)
                    )
                )
            }
        }
        Column(
            Modifier
                .fillMaxSize()
                .verticalScroll(scroll)
                .offset { IntOffset(0, offset.value.roundToInt()) }
                .padding(bottom = DS.Space.gap)
        ) {
            repeat(count) { row(it) }
        }
    }
}

/** 回収した曲のジャケットを格子に並べる (5 列、順に出てくる)。 */
@Composable
fun ImasYearJacketGrid(
    items: List<ImasYearJacket>,
    animate: Boolean,
    modifier: Modifier = Modifier,
    seed: String? = null
) {
    val reduce = rememberReduceMotion()
    val shown = remember { Animatable(0f) }
    LaunchedEffect(animate) {
        if (!animate || reduce) {
            shown.snapTo(items.size.toFloat())
        } else {
            shown.snapTo(0f)
            shown.animateTo(items.size.toFloat(), tween(items.size * 60 + 400))
        }
    }
    BoxWithConstraints(
        modifier
            .fillMaxWidth()
            .semantics { contentDescription = items.joinToString("、") { it.title } }
    ) {
        val columns = 5
        val side = (maxWidth - DS.Space.gap * (columns - 1)) / columns
        Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
            items.chunked(columns).forEachIndexed { r, rowItems ->
                Row(horizontalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
                    rowItems.forEachIndexed { c, item ->
                        val i = r * columns + c
                        Box(
                            Modifier.graphicsLayer {
                                val t = (shown.value - i).coerceIn(0f, 1f)
                                alpha = t
                                scaleX = 0.6f + 0.4f * t
                                scaleY = 0.6f + 0.4f * t
                            }
                        ) {
                            ImasArtwork(title = item.title, seed = seed, size = side, imageUrl = item.imageUrl)
                        }
                    }
                }
            }
        }
    }
}

/** [ImasYearJacketGrid] の 1 枚。 */
data class ImasYearJacket(val id: String, val title: String, val imageUrl: String?)

/** 暗い板の上の名前と数の 1 行 (使った金額の費目)。 */
@Composable
fun ImasYearBoardRow(title: String, trailing: String, modifier: Modifier = Modifier) {
    Row(
        modifier
            .fillMaxWidth()
            .boardDash(DS.boardLine)
            .padding(vertical = DS.Space.gap)
            .semantics(mergeDescendants = true) {},
        verticalAlignment = Alignment.CenterVertically
    ) {
        Text(title, style = ImasType.text(12.sp, FontWeight.Bold), color = DS.boardInk, modifier = Modifier.weight(1f))
        Text(trailing, style = ImasType.numeral(16.sp, FontWeight.SemiBold), color = DS.boardInk, maxLines = 1)
    }
}

/** ③ 都道府県の升の地図 (JIS コードの位置に升を置く。行った県を初めて行った順に灯す)。 */
object ImasJapanTileMap {
    /** JIS コード → (列, 行)。13 列 × 13 行の升に日本の形を寄せて置く。 */
    val tiles: Map<Int, Pair<Int, Int>> = mapOf(
        1 to (12 to 0),
        2 to (12 to 2), 5 to (11 to 3), 3 to (12 to 3), 6 to (11 to 4), 4 to (12 to 4),
        17 to (9 to 5), 16 to (10 to 5), 15 to (11 to 5), 7 to (12 to 5),
        32 to (4 to 6), 31 to (5 to 6), 28 to (6 to 6), 26 to (7 to 6), 18 to (8 to 6), 21 to (9 to 6), 20 to (10 to 6), 10 to (11 to 6), 9 to (12 to 6),
        40 to (2 to 7), 35 to (3 to 7), 34 to (4 to 7), 33 to (5 to 7), 27 to (6 to 7), 29 to (7 to 7), 25 to (8 to 7), 23 to (9 to 7), 19 to (10 to 7), 11 to (11 to 7), 8 to (12 to 7),
        42 to (0 to 8), 41 to (1 to 8), 44 to (2 to 8), 30 to (6 to 8), 24 to (7 to 8), 22 to (9 to 8), 14 to (10 to 8), 13 to (11 to 8), 12 to (12 to 8),
        43 to (1 to 9), 45 to (2 to 9), 38 to (4 to 9), 37 to (5 to 9), 36 to (6 to 9),
        46 to (1 to 10), 39 to (5 to 10),
        47 to (0 to 12)
    )
}

/** ③ 都道府県の升の地図。[lit] は初めて行った順の JIS コード。 */
@Composable
fun ImasJapanTileMap(lit: List<Int>, accent: Color, animate: Boolean, modifier: Modifier = Modifier) {
    val reduce = rememberReduceMotion()
    var on by remember { mutableStateOf(false) }
    LaunchedEffect(animate) {
        on = false
        if (animate || reduce) {
            delay(16)
            on = true
        }
    }
    BoxWithConstraints(
        modifier
            .fillMaxWidth()
            .aspectRatio(1f)
            .semantics { contentDescription = L10n.Design.prefectureMapA11y(number = lit.size).text() }
    ) {
        val cell = maxWidth / 13
        ImasJapanTileMap.tiles.keys.sorted().forEach { code ->
            val (c, r) = ImasJapanTileMap.tiles.getValue(code)
            val order = lit.indexOf(code).takeIf { it >= 0 }
            val color by animateColorAsState(
                if (order != null && on) accent else DS.boardLine,
                if (reduce || order == null) tween(0) else tween(400, delayMillis = order * 150),
                label = "tile"
            )
            Box(
                Modifier
                    .offset(cell * c, cell * r)
                    .size(cell - 3.dp)
                    .background(color, RoundedCornerShape(3.dp))
            )
        }
    }
}

/** ④ ジャケットが裏返って出てくる。 */
@Composable
fun ImasJacketFlip(
    title: String,
    imageUrl: String?,
    animate: Boolean,
    modifier: Modifier = Modifier,
    seed: String? = null,
    side: Dp = 180.dp
) {
    val reduce = rememberReduceMotion()
    val turn = remember { Animatable(180f) }
    LaunchedEffect(animate) {
        if (!animate || reduce) {
            turn.snapTo(0f)
        } else {
            turn.snapTo(180f)
            turn.animateTo(0f, spring(dampingRatio = 0.7f, stiffness = Spring.StiffnessLow))
        }
    }
    Box(
        modifier
            .size(side)
            .graphicsLayer {
                rotationY = turn.value
                cameraDistance = 12f * density
            }
            .semantics { contentDescription = title }
    ) {
        if (turn.value > 90f) {
            // 裏 (? の札)。裏返っている間は鏡像なので打ち消す。
            Box(
                Modifier
                    .fillMaxSize()
                    .graphicsLayer { rotationY = 180f }
                    .background(DS.boardLine, RoundedCornerShape(6.dp)),
                contentAlignment = Alignment.Center
            ) {
                Text("?", style = ImasType.mono(14.sp), color = DS.boardDim)
            }
        } else {
            ImasArtwork(title = title, seed = seed, size = side, imageUrl = imageUrl)
        }
    }
}

/**
 * ⑤ シェアする画像の 1 枚 (選ぶ格子のます)。[card] に画像そのもの (縮めて見せる固定キャンバス) を渡す。
 * 右下 (画像の地の暗い所) に選択の印。印を押すと選ぶ / 外す、画像を押すとその 1 枚を大きく開く (1 枚だけ保存・シェア)。
 */
@Composable
fun ImasYearShareTile(
    title: String,
    isSelected: Boolean,
    onToggle: () -> Unit,
    onOpen: () -> Unit,
    modifier: Modifier = Modifier,
    /** 選べる数に達していて、まだ選んでいない (印を薄くする)。 */
    isSelectable: Boolean = true,
    card: @Composable () -> Unit
) {
    val shape = RoundedCornerShape(DS.rSM)
    Box(modifier) {
        Box(
            Modifier
                .fillMaxWidth()
                .clip(shape)
                .border(if (isSelected) 2.dp else 1.dp, if (isSelected) DS.boardInk else DS.boardLine, shape)
                .clickable(onClickLabel = L10n.Design.openImageA11y(title = title).resolve(), onClick = onOpen)
        ) { card() }
        Box(
            Modifier
                .align(Alignment.BottomEnd)
                .padding(DS.Space.gapTight)
                .graphicsLayer { alpha = if (isSelectable || isSelected) 1f else 0.35f }
                .size(DS.Size.touch)
                .clearAndSetSemantics {
                    contentDescription = title
                    stateDescription = if (isSelected) L10n.Design.selectedA11y.text() else L10n.Design.unselectedA11y.text()
                    selected = isSelected
                }
                .imasPress(onClick = onToggle),
            contentAlignment = Alignment.BottomEnd
        ) {
            // 画像の地の暗い所 (右下) に置き、印の下に板の色を敷いて紙の上でも読めるようにする。
            Box(Modifier.background(DS.board, CircleShape)) {
                ImasSelectionMark(isSelected = isSelected, color = DS.boardInk, size = 24.dp)
            }
        }
    }
}

// MARK: - 「〈年〉 年のぜんぶ」

/** 「ぜんぶ」の紙。上にその年のブランドの色の帯、題と下線、その下に節を縦に流す (暗い板の上の明るい紙)。 */
@Composable
fun ImasYearLedgerSheet(
    imprint: String,
    title: String,
    bandColors: List<Color>,
    modifier: Modifier = Modifier,
    name: String? = null,
    content: @Composable ColumnScope.() -> Unit
) {
    Column(
        modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(DS.rSM))
            .background(DS.ticket)
    ) {
        Row(Modifier.fillMaxWidth().height(DS.Space.gap)) {
            if (bandColors.isEmpty()) {
                Box(Modifier.weight(1f).fillMaxSize().background(DS.ticketInk))
            } else {
                bandColors.forEach { Box(Modifier.weight(1f).fillMaxSize().background(it)) }
            }
        }
        Column(
            Modifier
                .padding(horizontal = DS.Space.card)
                .padding(top = DS.Space.card, bottom = DS.Space.section)
        ) {
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.Bottom) {
                Text(imprint, style = ImasType.mono(11.sp).copy(letterSpacing = 2.sp), color = DS.ticketSub)
                Box(Modifier.weight(1f))
                if (name != null) {
                    Text(
                        name, style = ImasType.text(11.sp, FontWeight.SemiBold), color = DS.ticketSub,
                        maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.padding(start = DS.Space.gap)
                    )
                }
            }
            Text(
                title, style = ImasType.heading(28.sp, FontWeight.ExtraBold), color = DS.ticketInk,
                modifier = Modifier.padding(top = DS.Space.gap, bottom = DS.Space.gapLoose)
            )
            Box(Modifier.fillMaxWidth().height(2.dp).background(DS.ticketInk))
            content()
        }
    }
}

/** 「ぜんぶ」の節の頭 (「参加した公演 ……… 19 公演」)。節の間は墨の細線で区切る。 */
@Composable
fun ImasYearLedgerHeading(title: String, value: String, unit: String, modifier: Modifier = Modifier, isFirst: Boolean = false) {
    Column(modifier.semantics(mergeDescendants = true) {}) {
        if (!isFirst) {
            Box(Modifier.padding(top = DS.Space.section).fillMaxWidth().height(1.5.dp).background(DS.ticketInk))
        }
        Row(
            Modifier.fillMaxWidth().padding(top = DS.Space.gapLoose, bottom = DS.Space.gap),
            verticalAlignment = Alignment.Bottom,
            horizontalArrangement = Arrangement.spacedBy(DS.Space.gapTight)
        ) {
            Text(
                title, style = ImasType.heading(19.sp, FontWeight.ExtraBold), color = DS.ticketInk,
                modifier = Modifier.weight(1f).alignByBaseline()
            )
            Text(value, style = ImasType.numeral(30.sp, FontWeight.Bold), color = DS.ticketInk, modifier = Modifier.alignByBaseline())
            Text(unit, style = ImasType.text(12.sp), color = DS.ticketSub, modifier = Modifier.alignByBaseline())
        }
    }
}

/** 「ぜんぶ」の行の頭 (順位か日付)。 */
sealed interface ImasYearLedgerLead {
    data class Rank(val rank: Int) : ImasYearLedgerLead
    data class Date(val label: String) : ImasYearLedgerLead
}

/** 「ぜんぶ」の 1 行。頭 (順位か日付)・色の棒・アイコン・名前・添え (会場)・右の数。 */
@Composable
fun ImasYearLedgerRow(
    title: String,
    modifier: Modifier = Modifier,
    lead: ImasYearLedgerLead? = null,
    /** 行の色の棒 (ブランド・UO の色)。無ければ出さない。 */
    bar: Color? = null,
    /** 名前の下に薄く (会場・都道府県)。 */
    note: String? = null,
    /** 右の数・金額。 */
    trailing: String? = null,
    icon: (@Composable () -> Unit)? = null
) {
    val dash = DS.ticketDash
    Row(
        modifier
            .fillMaxWidth()
            .drawBehind { drawRect(dash, Offset(0f, size.height - 0.5.dp.toPx()), Size(size.width, 0.5.dp.toPx())) }
            .padding(vertical = DS.Space.rowVCompact)
            .semantics(mergeDescendants = true) {},
        horizontalArrangement = Arrangement.spacedBy(DS.Space.gap),
        verticalAlignment = Alignment.CenterVertically
    ) {
        when (lead) {
            is ImasYearLedgerLead.Rank -> Text(
                "${lead.rank}", style = ImasType.numeral(13.sp, FontWeight.Bold), color = DS.ticketSub,
                textAlign = TextAlign.End, maxLines = 1, modifier = Modifier.widthIn(min = ImasRankNumberWidth)
            )
            is ImasYearLedgerLead.Date -> Text(lead.label, style = ImasType.mono(11.sp), color = DS.ticketSub, maxLines = 1)
            null -> Unit
        }
        if (bar != null) Box(Modifier.width(DS.Size.leadBar).height(14.dp).background(bar))
        icon?.invoke()
        // 「ぜんぶ」なので名前は省かない (折り返す)。添えは名前の下に。
        Column(Modifier.weight(1f)) {
            Text(title, style = ImasType.text(15.sp), color = DS.ticketInk)
            if (note != null) Text(note, style = ImasType.text(11.sp), color = DS.ticketSub)
        }
        if (trailing != null) {
            Text(trailing, style = ImasType.numeral(15.sp, FontWeight.Bold), color = DS.ticketInk, maxLines = 1)
        }
    }
}

/** 物語のページの地 (暗い板)。上に進み具合、下に中身。 */
@Composable
fun ImasYearReportBoard(modifier: Modifier = Modifier, content: @Composable ColumnScope.() -> Unit) {
    ImasAlwaysDark {
        Column(
            modifier
                .fillMaxSize()
                .background(DS.board)
                .statusBarsPadding()
                .navigationBarsPadding()
                .padding(horizontal = DS.Space.screen),
            content = content
        )
    }
}

/** 物語のページの刻印 (「2026 · 参加公演」)。 */
@Composable
fun ImasYearImprint(text: String, modifier: Modifier = Modifier) {
    Text(text, style = ImasType.mono(11.sp).copy(letterSpacing = 1.5.sp), color = DS.boardDim, modifier = modifier)
}

/** 物語のページの題。 */
@Composable
fun ImasYearTitle(text: String, modifier: Modifier = Modifier, textAlign: TextAlign? = null) {
    Text(text, style = ImasYearReportStyle.title, color = DS.boardInk, textAlign = textAlign, modifier = modifier)
}

/** 暗い板の上の添え書き。 */
@Composable
fun ImasYearNote(text: String, modifier: Modifier = Modifier, textAlign: TextAlign? = null) {
    Text(text, style = ImasType.text(13.sp), color = DS.boardDim, textAlign = textAlign, modifier = modifier)
}
