package com.fugaif.imaslivedb.ui.designsystem

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowForward
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.filled.Close
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.layout.positionInParent
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasTheme
import com.fugaif.imaslivedb.ui.theme.ImasType
import com.fugaif.imaslivedb.ui.theme.QS
import com.fugaif.imaslivedb.ui.theme.imasPress
import com.fugaif.imaslivedb.ui.theme.rememberImasHaptics
import uniffi.imas_core.GachaItemKind
import uniffi.imas_core.GachaRarity
import uniffi.imas_core.GachaTicket
import uniffi.imas_core.gachaRarityLabel
import java.text.NumberFormat

// 称号ガチャの画面と入口の部品 (docs/DESIGN_SYSTEM.md §6.23)。iOS `ImasGachaTicket.swift` の移植。
//
// - 横に並ぶ券 (ALL と各ブランド)。上がブランドの色の面に絵 12 枚、切り取り線の下がコンプリートまでの残り。
// - 出る称号・好きなSSRを選ぶ の格子のセル。
// - 入口 (Pデスクの上・開いたときの帯)。

private fun Int.grouped(): String = NumberFormat.getIntegerInstance().format(this)
private fun UInt.grouped(): String = toInt().grouped()

/** 1 行に入る大きさまで縮める文字 (iOS `minimumScaleFactor`)。 */
@Composable
private fun FitText(text: String, style: TextStyle, color: Color, modifier: Modifier = Modifier, minScale: Float = 0.6f) {
    val measurer = rememberTextMeasurer()
    BoxWithConstraints(modifier) {
        val width = constraints.maxWidth
        val density = LocalDensity.current
        val fitted = remember(text, style, width, density) {
            val full = measurer.measure(text, style, maxLines = 1, softWrap = false).size.width.coerceAtLeast(1)
            style.copy(fontSize = style.fontSize * (width.toFloat() / full).coerceIn(minScale, 1f))
        }
        Text(text, style = fitted, color = color, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}

// MARK: 絵

/** 正方形の枠いっぱいに称号の絵を置く。 */
@Composable
fun ImasGachaPicture(art: ImasGachaArt, modifier: Modifier = Modifier) {
    BoxWithConstraints(modifier.fillMaxWidth().aspectRatio(1f)) { ImasGachaArtView(art, maxWidth) }
}

// MARK: 券

/** 券のいちばん広い幅 (タブレットで広がりすぎないように)。 */
val ImasGachaTicketWidth = 380.dp

/** 横に並ぶ券 1 枚。 */
@Composable
fun ImasGachaTicketCard(ticket: GachaTicket, art: List<ImasGachaArt>, modifier: Modifier = Modifier, onContents: () -> Unit) {
    val isComplete = ticket.remaining == 0u && ticket.total > 0u
    val a11y = L10n.Gacha.ticketA11y(name = ticket.name).text()
    Column(
        modifier.fillMaxWidth().clip(RoundedCornerShape(18.dp)).background(DS.surface).semantics { contentDescription = a11y }
    ) {
        TicketTop(ticket, art)
        TicketNotch()
        Column(Modifier.padding(horizontal = 20.dp).padding(top = 4.dp)) {
            if (isComplete) CompleteRow(ticket) else RemainingRows(ticket)
            ProgressBar(ticket, isComplete, Modifier.padding(top = 8.dp, bottom = 12.dp))
            if (ticket.rarities.isEmpty()) KindCounts(ticket) else RarityCounts(ticket)
        }
        Column(Modifier.padding(horizontal = 20.dp).padding(top = 10.dp)) {
            Box(Modifier.fillMaxWidth().height(1.dp).background(DS.sep))
            Row(
                verticalAlignment = Alignment.CenterVertically,
                modifier = Modifier.fillMaxWidth().heightIn(min = 46.dp).imasPress(onClick = onContents)
            ) {
                Text(L10n.Gacha.ticketContents.resolve(), style = QS.text(15, FontWeight.Bold), color = DS.ink, modifier = Modifier.weight(1f))
                ImasRowChevron()
            }
        }
    }
}

@Composable
private fun TicketTop(ticket: GachaTicket, art: List<ImasGachaArt>) {
    val fill = GachaInk.hex(ticket.color, DS.board)
    Column(
        verticalArrangement = Arrangement.spacedBy(10.dp),
        modifier = Modifier.fillMaxWidth().background(fill).padding(start = 20.dp, end = 20.dp, top = 14.dp, bottom = 16.dp)
    ) {
        FitText(ticket.name, ImasType.heading(34.sp, FontWeight.Black), remember(fill) { ImasTheme.onColor(fill) },
            Modifier.fillMaxWidth().semantics { heading() })
        Column(Modifier.clearAndSetSemantics {}, verticalArrangement = Arrangement.spacedBy(7.dp)) {
            art.chunked(4).forEach { row ->
                Row(horizontalArrangement = Arrangement.spacedBy(7.dp)) {
                    row.forEach { ImasGachaPicture(it, Modifier.weight(1f)) }
                    repeat(4 - row.size) { Spacer(Modifier.weight(1f)) }
                }
            }
        }
    }
}

/** 切り取り線と、両端の半円の欠け。 */
@Composable
private fun TicketNotch() {
    Box(Modifier.fillMaxWidth().height(16.dp).clearAndSetSemantics {}, contentAlignment = Alignment.Center) {
        ImasPerforation(Modifier.padding(horizontal = 16.dp), lineWidth = 2.dp)
        Box(Modifier.align(Alignment.CenterStart).offset(x = (-8).dp).size(16.dp).background(DS.bg, CircleShape))
        Box(Modifier.align(Alignment.CenterEnd).offset(x = 8.dp).size(16.dp).background(DS.bg, CircleShape))
    }
}

@Composable
private fun RemainingRows(ticket: GachaTicket) {
    Column(Modifier.semantics(mergeDescendants = true) {}) {
        Row {
            Text(L10n.Gacha.ticketToComplete.resolve(), style = QS.text(13, FontWeight.Bold), color = DS.ink, maxLines = 1,
                modifier = Modifier.weight(1f).alignByBaseline())
            Text(ticket.owned.grouped(), style = QS.num(17), color = DS.ink, modifier = Modifier.alignByBaseline())
            Text("/ ${ticket.total.grouped()}", style = QS.num(14), color = DS.ink2, modifier = Modifier.padding(start = 3.dp).alignByBaseline())
        }
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            Text(L10n.Gacha.ticketLeft.resolve(), style = QS.text(15, FontWeight.Bold), color = DS.ink, modifier = Modifier.alignByBaseline())
            Text(ticket.remaining.grouped(), style = QS.num(40), color = DS.ink, maxLines = 1, modifier = Modifier.alignByBaseline())
        }
    }
}

@Composable
private fun CompleteRow(ticket: GachaTicket) {
    Row(
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp),
        modifier = Modifier.fillMaxWidth().heightIn(min = 58.dp).semantics(mergeDescendants = true) {}
    ) {
        Text(L10n.Gacha.ticketComplete.resolve(), style = ImasType.heading(22.sp, FontWeight.Black), color = DS.stamp, maxLines = 1,
            modifier = Modifier.weight(1f))
        Text((if (ticket.urRemaining == 0u) L10n.Gacha.ticketAllUr else L10n.Gacha.ticketToAllUr).resolve(),
            style = QS.text(13, FontWeight.Bold), color = DS.ink, maxLines = 1)
        if (ticket.urRemaining > 0u) Text(ticket.urRemaining.grouped(), style = QS.num(28), color = DS.ink, maxLines = 1)
    }
}

/** 集まり具合の棒。コンプリートした後は、全部 UR までの金の棒。 */
@Composable
private fun ProgressBar(ticket: GachaTicket, isComplete: Boolean, modifier: Modifier) {
    val total = ticket.total.toInt().coerceAtLeast(1)
    val value = if (isComplete) (ticket.total - ticket.urRemaining).toInt() else ticket.owned.toInt()
    val fill = if (isComplete) GachaInk.foil(GachaRarity.SR)[2] else DS.ink
    val track = DS.sep
    Canvas(modifier.fillMaxWidth().height(8.dp)) {
        val r = CornerRadius(size.height / 2)
        drawRoundRect(track, cornerRadius = r)
        if (value > 0) drawRoundRect(fill, size = Size(maxOf(size.height, size.width * value / total), size.height), cornerRadius = r)
    }
}

@Composable
private fun KindCounts(ticket: GachaTicket) {
    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
        ticket.kinds.forEach { k ->
            Column(Modifier.semantics(mergeDescendants = true) {}) {
                Text(k.label, style = QS.text(12), color = DS.ink2, maxLines = 1)
                Row {
                    Text("${k.owned}", style = QS.num(17), color = DS.ink, modifier = Modifier.alignByBaseline())
                    Text("/${k.total.grouped()}", style = QS.num(12), color = DS.ink2, modifier = Modifier.alignByBaseline())
                }
            }
        }
    }
}

/** 種類が 1 つの券 (楽曲) は、種類の代わりにレア度ごとの数。 */
@Composable
private fun RarityCounts(ticket: GachaTicket) {
    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
        ticket.rarities.forEach { r ->
            Column(Modifier.semantics(mergeDescendants = true) {}) {
                Text(gachaRarityLabel(r.rarity), style = QS.text(12), color = DS.ink2, maxLines = 1)
                Text(r.count.grouped(), style = QS.num(17), color = DS.ink, maxLines = 1)
            }
        }
    }
}

// MARK: ブランドの切り替え

private fun Modifier.underline(color: Color, height: Dp): Modifier = drawBehind {
    val h = height.toPx()
    drawRect(color, topLeft = Offset(0f, size.height - h), size = Size(size.width, h))
}

/** 券の上の切り替え。券を横に送ると、下線と並びが付いてくる。 */
@Composable
fun ImasGachaTabs(names: List<String>, selection: Int, onSelect: (Int) -> Unit, modifier: Modifier = Modifier) {
    val scroll = rememberScrollState()
    val haptics = rememberImasHaptics()
    val centers = remember { mutableStateMapOf<Int, Int>() }
    var width by remember { mutableIntStateOf(0) }
    var last by remember { mutableIntStateOf(selection) }
    LaunchedEffect(selection, width, centers[selection]) {
        if (selection != last) { last = selection; haptics.selection() }
        centers[selection]?.let { scroll.animateScrollTo((it - width / 2).coerceAtLeast(0)) }
    }
    Box(modifier.fillMaxWidth().background(DS.bg).underline(DS.sep, 1.dp).onSizeChanged { width = it.width }) {
        Row(Modifier.horizontalScroll(scroll).padding(horizontal = 20.dp), horizontalArrangement = Arrangement.spacedBy(20.dp)) {
            names.forEachIndexed { i, name ->
                val on = i == selection
                Box(
                    contentAlignment = Alignment.Center,
                    modifier = Modifier.heightIn(min = 44.dp).underline(if (on) DS.ink else Color.Transparent, 3.dp)
                        .onGloballyPositioned { centers[i] = (it.positionInParent().x + it.size.width / 2).toInt() }
                        .selectable(selected = on, role = Role.Tab) { onSelect(i) }
                ) { Text(name, style = ImasType.heading(14.sp), color = if (on) DS.ink else DS.ink2, maxLines = 1) }
            }
        }
    }
}

/** 種類の切り替えの 1 つ。[count] は「84/459」(候補を選ぶ画面では、選べる数)。 */
data class ImasGachaKindTab<K : GachaItemKind?>(val kind: K, val label: String, val count: String)

/** 種類の切り替え (名前と、持っている数/全部の数)。集めた称号は先頭に「すべて」(null) がある。 */
@Composable
fun <K : GachaItemKind?> ImasGachaKindTabs(options: List<ImasGachaKindTab<K>>, selection: K, onSelect: (K) -> Unit) {
    val haptics = rememberImasHaptics()
    Row(Modifier.fillMaxWidth().background(DS.bg).underline(DS.sep, 1.dp).padding(horizontal = 12.dp)) {
        options.forEach { o ->
            val on = o.kind == selection
            val color = if (on) DS.ink else DS.ink2
            Column(
                horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center,
                modifier = Modifier.weight(1f).heightIn(min = 56.dp).underline(if (on) DS.ink else Color.Transparent, 3.dp)
                    .selectable(selected = on, role = Role.Tab) { if (!on) haptics.selection(); onSelect(o.kind) }
            ) {
                Text(o.label, style = ImasType.heading(14.sp), color = color, maxLines = 1, overflow = TextOverflow.Ellipsis)
                Text(o.count, style = QS.num(14), color = color, maxLines = 1)
            }
        }
    }
}

// MARK: 格子のセル

/** 格子の列の最小の幅 (アイドルの丸 4 列・ジャケットなど 3 列。広い画面では列が増える)。 */
object ImasGachaGridSize {
    val idol = 72.dp
    val picture = 100.dp

    /** 右端にレア度へ飛ぶ印を並べるときは、その分だけ狭くして、列の数を変えない。 */
    fun minimum(isIdol: Boolean, besideJump: Boolean): Dp =
        if (isIdol) (if (besideJump) 62.dp else idol) else (if (besideJump) 88.dp else picture)
}

/** 出る称号・好きなSSRを選ぶ の 1 つ。持っていないものは破線の枠に名前。 */
@Composable
fun ImasGachaEntryCell(
    kind: GachaItemKind, title: String, rarity: GachaRarity?, art: ImasGachaArt, modifier: Modifier = Modifier, isSelected: Boolean = false,
    /** 絵の右上に重ねる印 (「付けている」「メイン」「サブ」)。 */
    mark: String? = null
) {
    val isRound = kind == GachaItemKind.IDOL
    val shape = if (isRound) CircleShape else RoundedCornerShape(7.dp)
    val strong = rarity != null || isSelected
    val a11y = (if (rarity != null) L10n.Gacha.contentsOwnedA11y(title = title, rarity = gachaRarityLabel(rarity)) else L10n.Gacha.contentsMissingA11y(title = title)).text()
    Column(
        modifier.clearAndSetSemantics { contentDescription = if (mark != null) "$a11y $mark" else a11y; selected = isSelected },
        verticalArrangement = Arrangement.spacedBy(if (isRound) 9.dp else 5.dp)
    ) {
        val stamp = DS.stamp
        Box(
            if (isSelected) Modifier.drawBehind {
                val w = 3.dp.toPx()
                val at = Offset(-w, -w)
                val s = Size(size.width + w * 2, size.height + w * 2)
                drawRoundRect(stamp, at, s, CornerRadius(if (isRound) s.width / 2 else 9.dp.toPx()), Stroke(w))
            } else Modifier
        ) {
            if (strong) ImasGachaPicture(art) else MissingPlate(title, isRound)
            if (rarity != null) {
                ImasGachaRarityChip(
                    rarity, size = if (isRound) 10 else 11,
                    modifier = if (isRound) Modifier.align(Alignment.BottomCenter).offset(y = 5.dp) else Modifier.align(Alignment.BottomStart).padding(5.dp)
                )
            }
            if (mark != null) {
                Text(
                    mark, style = QS.text(11, FontWeight.Bold), color = DS.onSys, maxLines = 1,
                    modifier = Modifier.align(Alignment.TopEnd).padding(if (isRound) 0.dp else 4.dp)
                        .background(DS.sys, RoundedCornerShape(5.dp)).padding(horizontal = 6.dp, vertical = 2.dp)
                )
            }
        }
        Text(
            title, style = QS.text(12, if (strong) FontWeight.Bold else FontWeight.Normal), color = if (strong) DS.ink else DS.ink2,
            minLines = if (isRound) 1 else 2, maxLines = if (isRound) 1 else 2, overflow = TextOverflow.Ellipsis,
            textAlign = if (isRound) TextAlign.Center else TextAlign.Start, modifier = Modifier.fillMaxWidth()
        )
    }
}

@Composable
private fun MissingPlate(title: String, isRound: Boolean) {
    val line = DS.perforation
    Box(
        contentAlignment = Alignment.Center,
        modifier = Modifier.fillMaxWidth().aspectRatio(1f).drawBehind {
            val w = 1.5.dp.toPx()
            val r = if (isRound) size.width / 2 else 7.dp.toPx()
            drawRoundRect(
                line, Offset(w / 2, w / 2), Size(size.width - w, size.height - w), CornerRadius(r),
                Stroke(w, pathEffect = PathEffect.dashPathEffect(floatArrayOf(5.dp.toPx(), 4.dp.toPx())))
            )
        }.padding(8.dp)
    ) {
        Text(title, style = QS.text(if (isRound) 11 else 13, FontWeight.Bold), color = DS.ink3, textAlign = TextAlign.Center,
            maxLines = 3, overflow = TextOverflow.Ellipsis)
    }
}

/** もう一度出た UR (好きなSSRを選ぶ の頭)。 */
@Composable
fun ImasGachaAgainPlate(art: ImasGachaArt, text: String, modifier: Modifier = Modifier) {
    Row(
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp),
        modifier = modifier.fillMaxWidth().background(DS.board, RoundedCornerShape(14.dp)).padding(horizontal = 14.dp, vertical = 12.dp)
            .semantics(mergeDescendants = true) {}
    ) {
        ImasGachaArtView(art, 52.dp)
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
            ImasGachaRarityChip(GachaRarity.UR, size = 12)
            Text(text, style = QS.text(14, FontWeight.Bold), color = DS.boardInk, maxLines = 2, overflow = TextOverflow.Ellipsis)
        }
    }
}

// MARK: 昇格

/** 1 枚ずつの場面で、もう一度出て上がったときに札の上へ出す「昇格」と、前と後のレア度。 */
@Composable
fun ImasGachaRankUp(from: GachaRarity, to: GachaRarity, modifier: Modifier = Modifier) {
    val a11y = "${L10n.Gacha.showRankUp.text()} ${gachaRarityLabel(from)} → ${gachaRarityLabel(to)}"
    // 演出の絵の中の文字なので、文字の大きさの設定では変えない。
    CompositionLocalProvider(LocalDensity provides Density(LocalDensity.current.density, 1f)) {
        Column(
            modifier.clearAndSetSemantics { contentDescription = a11y },
            horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            Text(L10n.Gacha.showRankUp.text(), style = ImasType.heading(34.sp, FontWeight.Black), color = QS.ink)
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                ImasGachaRarityChip(from, Modifier.alpha(0.6f), size = 17)
                Icon(Icons.AutoMirrored.Filled.ArrowForward, null, tint = GachaInk.gold, modifier = Modifier.size(20.dp))
                ImasGachaRarityChip(to, size = 22)
            }
        }
    }
}

// MARK: 入口

/**
 * Pデスクの上に置く入口。絵の列・名前・今日の無料・持っている pt。
 *
 * @param isFree 今日の無料が残っているか。使った後は名前と pt だけ。
 */
@Composable
fun ImasGachaEntryCard(art: List<ImasGachaArt>, isFree: Boolean, balance: Int?, modifier: Modifier = Modifier, onClick: () -> Unit) {
    Column(
        modifier.fillMaxWidth().imasPress(onClick = onClick).clip(RoundedCornerShape(18.dp)).background(DS.board)
            .semantics(mergeDescendants = true) {}
    ) {
        Row(
            horizontalArrangement = Arrangement.spacedBy(6.dp),
            modifier = Modifier.fillMaxWidth().clipToBounds().horizontalScroll(rememberScrollState(), enabled = false)
                .padding(start = 16.dp, top = 14.dp).heightIn(min = 52.dp).clearAndSetSemantics {}
        ) { art.forEach { ImasGachaArtView(it, 52.dp) } }
        Row(
            verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp),
            modifier = Modifier.fillMaxWidth().padding(start = 16.dp, end = 16.dp, top = 10.dp, bottom = 13.dp)
        ) {
            Column(Modifier.weight(1f)) {
                Text(L10n.Gacha.title.resolve(), style = ImasType.heading(18.sp, FontWeight.Black), color = DS.boardInk, maxLines = 1)
                if (isFree) Text(L10n.Gacha.entryFree.resolve(), style = QS.text(15, FontWeight.Bold), color = GachaInk.gold, maxLines = 1)
            }
            if (balance != null) {
                Row {
                    Text("$balance", style = QS.num(22), color = DS.boardInk, modifier = Modifier.alignByBaseline())
                    Text("pt", style = QS.text(12, FontWeight.Bold), color = DS.boardDim, modifier = Modifier.padding(start = 1.dp).alignByBaseline())
                }
            }
            Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null, tint = DS.boardDim, modifier = Modifier.size(18.dp))
        }
    }
}

/** アプリを開いたとき、タブバーの上に出す帯。 */
@Composable
fun ImasGachaBand(art: List<ImasGachaArt>, onDraw: () -> Unit, onClose: () -> Unit, modifier: Modifier = Modifier) {
    Row(
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp),
        modifier = modifier.padding(start = 12.dp, end = 12.dp, bottom = 10.dp).widthIn(max = 520.dp).fillMaxWidth()
            .heightIn(min = 62.dp).background(DS.board, RoundedCornerShape(14.dp)).padding(start = 12.dp)
    ) {
        Row(Modifier.clearAndSetSemantics {}, horizontalArrangement = Arrangement.spacedBy(5.dp)) {
            art.forEach { ImasGachaArtView(it, 38.dp) }
        }
        Column(Modifier.weight(1f).semantics(mergeDescendants = true) {}) {
            Text(L10n.Gacha.title.resolve(), style = QS.text(14, FontWeight.Bold), color = DS.boardInk, maxLines = 1)
            Text(L10n.Gacha.entryFree.resolve(), style = QS.text(13, FontWeight.Bold), color = GachaInk.gold, maxLines = 1)
        }
        Box(
            contentAlignment = Alignment.Center,
            modifier = Modifier.imasPress(onClick = onDraw).heightIn(min = 44.dp).background(DS.boardInk, RoundedCornerShape(10.dp)).padding(horizontal = 18.dp)
        ) { Text(L10n.Gacha.entryDraw.resolve(), style = QS.text(15, FontWeight.Bold), color = DS.board) }
        val close = L10n.Common.actionClose.text()
        Box(
            contentAlignment = Alignment.Center,
            modifier = Modifier.size(width = 40.dp, height = 44.dp).imasPress(onClick = onClose).semantics { contentDescription = close }
        ) { Icon(Icons.Filled.Close, null, tint = DS.boardDim, modifier = Modifier.size(16.dp)) }
    }
}

// MARK: 集めた称号

/** 集めた称号の区切りの見出し (レア度の札か「今日」と、その数)。 */
@Composable
fun ImasGachaTitleSectionHeader(rarity: GachaRarity?, label: String, count: Int, modifier: Modifier = Modifier) {
    Row(
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp),
        modifier = modifier.fillMaxWidth().background(DS.bg).heightIn(min = 36.dp).semantics(mergeDescendants = true) { heading() }
    ) {
        if (rarity != null) ImasGachaRarityChip(rarity) else Text(label, style = ImasType.heading(14.sp), color = DS.ink, maxLines = 1)
        Text("$count", style = QS.num(15, FontWeight.Bold), color = DS.ink2)
    }
}

/** [ImasGachaRarityJump] の幅。格子はこの分だけ右を空ける。 */
val ImasGachaRarityJumpWidth = 38.dp

/** 右端に縦に並べる、レア度へ飛ぶ印。 */
@Composable
fun ImasGachaRarityJump(rarities: List<GachaRarity>, modifier: Modifier = Modifier, onJump: (GachaRarity) -> Unit) {
    val shape = RoundedCornerShape(10.dp)
    Column(modifier.background(DS.surface.copy(alpha = 0.94f), shape).border(1.dp, DS.sep, shape)) {
        rarities.forEach { r ->
            val a11y = L10n.Gacha.titlesJumpA11y(rarity = gachaRarityLabel(r)).text()
            Box(
                contentAlignment = Alignment.Center,
                modifier = Modifier.size(width = ImasGachaRarityJumpWidth, height = 44.dp).clickable(role = Role.Button) { onJump(r) }
                    .clearAndSetSemantics { contentDescription = a11y; role = Role.Button; onClick { onJump(r); true } }
            ) { ImasGachaRarityChip(r, size = 11) }
        }
    }
}

/**
 * 集めた称号を 1 つ押したときに、下から出す中身 (絵・名前・レア度・枚数)。
 *
 * @param detail 「ミリオン・出演 115公演」。
 * @param note 「2枚」「まだ持っていません」。
 */
@Composable
fun ImasGachaTitleSummary(title: String, rarity: GachaRarity?, art: ImasGachaArt, detail: String?, note: String) {
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp), modifier = Modifier.fillMaxWidth()) {
        ImasGachaArtView(art, 84.dp)
        Column(verticalArrangement = Arrangement.spacedBy(4.dp), modifier = Modifier.weight(1f)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                if (rarity != null) ImasGachaRarityChip(rarity)
                Text(note, style = QS.text(13), color = DS.ink2)
            }
            Text(title, style = ImasType.heading(18.sp), color = DS.ink, maxLines = 3, overflow = TextOverflow.Ellipsis)
            if (detail != null) Text(detail, style = QS.text(13), color = DS.ink2, maxLines = 2, overflow = TextOverflow.Ellipsis)
        }
    }
}
