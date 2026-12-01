package com.fugaif.imaslivedb.ui.designsystem

import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.LinkAnnotation
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.unit.dp
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import uniffi.imas_core.ArticleBlockView
import uniffi.imas_core.ArticleRunView

// ImasArticleProse — 記事 (用語辞典) の本文。小見出し・段落・箇条書きと、アプリ内リンク。iOS `ImasArticleProse` の移植。
//
// 百科事典の読み物の形: 面に入れず紙面に刷り、小見出しは墨の太い罫で区切って行間を広く取る。
// 本文の読み方はコア (`articleBlocks`) が決め、ここは描くだけ。リンクは色を付けず、
// 墨の点線の下線で示す (色はペンライトの用途に取っておく。DESIGN_SYSTEM §1-3)。
// 押されたリンクは `onLink(kind, id, text)` で呼び出し側へ返す。

@Composable
fun ImasArticleProse(
    blocks: List<ArticleBlockView>,
    modifier: Modifier = Modifier,
    onLink: (kind: String, id: String, text: String) -> Unit
) {
    Column(modifier, verticalArrangement = Arrangement.spacedBy(DS.Space.gapLoose)) {
        blocks.forEach { block ->
            when (block) {
                // 百科事典の小見出し: 太字の下に墨の太い罫 (本文の区切りがひと目で分かる)。
                is ArticleBlockView.Heading -> Column(
                    Modifier.padding(top = DS.Space.gapLoose),
                    verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight)
                ) {
                    Text(
                        block.text,
                        style = ImasTextRole.CARD_TITLE.style,
                        color = DS.ink,
                        modifier = Modifier.semantics { heading() }
                    )
                    Box(Modifier.fillMaxWidth().height(2.dp).background(DS.ink))
                }
                is ArticleBlockView.Paragraph -> SelectionContainer { ProseRuns(block.runs, onLink) }
                is ArticleBlockView.Bullets -> Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight)) {
                    block.items.forEach { item ->
                        Row(horizontalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
                            Text("・", style = ImasTextRole.BODY.style, color = DS.ink)
                            ProseRuns(item, onLink, Modifier.weight(1f))
                        }
                    }
                }
            }
        }
    }
}

/** 段落 1 つ。リンクの範囲に墨の点線の下線を引く (Compose の下線は実線しかないので自分で描く)。 */
@Composable
private fun ProseRuns(
    runs: List<ArticleRunView>,
    onLink: (kind: String, id: String, text: String) -> Unit,
    modifier: Modifier = Modifier
) {
    val currentOnLink by rememberUpdatedState(onLink)
    val (text, ranges) = remember(runs) { annotate(runs) { k, i, t -> currentOnLink(k, i, t) } }
    var layout by remember { mutableStateOf<TextLayoutResult?>(null) }
    val line = DS.ink3
    val density = LocalDensity.current
    val dash = with(density) { floatArrayOf(1.5.dp.toPx(), 2.dp.toPx()) }
    val stroke = with(density) { 1.dp.toPx() }
    val drop = with(density) { 3.dp.toPx() }
    Text(
        text,
        style = ImasTextRole.BODY.style.copy(lineHeight = ImasTextRole.BODY.style.fontSize * 1.75),
        color = DS.ink,
        onTextLayout = { layout = it },
        modifier = modifier.drawBehind {
            val l = layout ?: return@drawBehind
            ranges.forEach { r -> dottedUnderline(l, r, line, dash, stroke, drop) }
        }
    )
}

private fun androidx.compose.ui.graphics.drawscope.DrawScope.dottedUnderline(
    l: TextLayoutResult,
    r: IntRange,
    color: Color,
    dash: FloatArray,
    stroke: Float,
    drop: Float
) {
    if (r.isEmpty()) return
    val first = l.getLineForOffset(r.first)
    val last = l.getLineForOffset(r.last)
    for (ln in first..last) {
        val x0 = if (ln == first) l.getHorizontalPosition(r.first, true) else l.getLineLeft(ln)
        val x1 = if (ln == last) l.getHorizontalPosition(r.last + 1, true) else l.getLineRight(ln)
        val y = l.getLineBaseline(ln) + drop
        drawLine(color, Offset(minOf(x0, x1), y), Offset(maxOf(x0, x1), y), stroke, pathEffect = PathEffect.dashPathEffect(dash))
    }
}

private fun annotate(
    runs: List<ArticleRunView>,
    onLink: (String, String, String) -> Unit
): Pair<AnnotatedString, List<IntRange>> {
    val ranges = mutableListOf<IntRange>()
    val text = buildAnnotatedString {
        runs.forEach { run ->
            val kind = run.linkKind
            val id = run.linkId
            val start = length
            append(run.text)
            if (kind != null && id != null && run.text.isNotEmpty()) {
                addLink(LinkAnnotation.Clickable("$kind:$id") { onLink(kind, id, run.text) }, start, length)
                ranges += start until length
            }
        }
    }
    return text to ranges
}
