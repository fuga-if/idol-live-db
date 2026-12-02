package com.fugaif.imaslivedb.ui.games

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ArrowDownward
import androidx.compose.material.icons.filled.ArrowUpward
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.ChangeHistory
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.Remove
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.fugaif.imaslivedb.ui.designsystem.ImasArtwork
import com.fugaif.imaslivedb.ui.theme.QS
import uniffi.imas_core.SongGuessClue
import uniffi.imas_core.SongGuessClueKind
import uniffi.imas_core.SongGuessDirection
import uniffi.imas_core.SongGuessRow
import uniffi.imas_core.SongGuessVerdict

// =============================================================================
// 曲当ての回答チケット。iOS SongGuessTicket.swift の移植。
// 1 回答 = 生成りのチケット 1 枚で、5 項目の判定を縦に並べる。
// 判定は色だけに頼らず、印の形と柄でも分ける:
//   一致 = 墨の塗りに ✓ / 一部一致 = 斜線の柄に △ / 外れ = 線だけに ✕ / 情報なし = 点線に −
// =============================================================================

private val MarkShape = RoundedCornerShape(6.dp)

/** 判定の印 (項目の左端の四角)。 */
@Composable
fun SongGuessMark(verdict: SongGuessVerdict, size: Dp = 30.dp) {
    Box(contentAlignment = Alignment.Center, modifier = Modifier.size(size).clearAndSetSemantics { }) {
        when (verdict) {
            SongGuessVerdict.MATCH -> {
                Box(Modifier.matchParentSize().clip(MarkShape).background(QS.paperInk))
                Glyph(Icons.Filled.Check, QS.paper, size)
            }
            SongGuessVerdict.PARTIAL -> {
                SongGuessHatch(Modifier.matchParentSize().clip(MarkShape))
                Box(Modifier.matchParentSize().border(1.5.dp, QS.paperInk, MarkShape))
                Box(Modifier.clip(CircleShape).background(QS.paper).padding(3.dp)) {
                    Glyph(Icons.Filled.ChangeHistory, QS.paperInk, size)
                }
            }
            SongGuessVerdict.MISS -> {
                Box(Modifier.matchParentSize().border(1.5.dp, QS.paperDash, MarkShape))
                Glyph(Icons.Filled.Close, QS.paperMuted, size)
            }
            SongGuessVerdict.UNKNOWN -> {
                Box(Modifier.matchParentSize().dashedBorder(QS.paperDash, 1.5.dp, 6.dp, dash = 3.dp, gap = 3.dp))
                Glyph(Icons.Filled.Remove, QS.paperMuted, size)
            }
        }
    }
}

@Composable
private fun Glyph(icon: ImageVector, color: Color, size: Dp) {
    Icon(icon, contentDescription = null, tint = color, modifier = Modifier.size(size * 0.5f))
}

/** 一部一致の斜線の柄。 */
@Composable
fun SongGuessHatch(modifier: Modifier = Modifier, color: Color = QS.paperInk) {
    Canvas(modifier) {
        val step = 5.dp.toPx()
        var x = -size.height
        while (x < size.width) {
            drawLine(
                color = color.copy(alpha = 0.45f),
                start = Offset(x, size.height), end = Offset(x + size.height, 0f),
                strokeWidth = 1.5.dp.toPx()
            )
            x += step
        }
    }
}

val SongGuessClueKind.label: String
    get() = when (this) {
        SongGuessClueKind.BRAND -> "ブランド"
        SongGuessClueKind.SINGERS -> "歌唱"
        SongGuessClueKind.YEAR -> "初出年"
        SongGuessClueKind.COMPOSER -> "作曲"
        SongGuessClueKind.LYRICIST -> "作詞"
    }

private val SongGuessVerdict.spokenLabel: String
    get() = when (this) {
        SongGuessVerdict.MATCH -> "一致"
        SongGuessVerdict.PARTIAL -> "一部一致"
        SongGuessVerdict.MISS -> "不一致"
        SongGuessVerdict.UNKNOWN -> "情報なし"
    }

/** 1 項目の行 (印 + 項目名 + 回答した曲の値)。 */
@Composable
fun SongGuessClueRow(clue: SongGuessClue) {
    val spoken = buildString {
        append("${clue.kind.label} ${clue.verdict.spokenLabel} ${clue.tokens.joinToString("、") { it.label }}")
        clue.direction?.let { append(if (it == SongGuessDirection.LATER) " 正解はもっと後" else " 正解はもっと前") }
    }
    Row(
        horizontalArrangement = Arrangement.spacedBy(12.dp),
        modifier = Modifier
            .fillMaxWidth()
            .padding(vertical = 7.dp)
            .clearAndSetSemantics { contentDescription = spoken }
    ) {
        SongGuessMark(clue.verdict)
        Column(verticalArrangement = Arrangement.spacedBy(2.dp), modifier = Modifier.weight(1f)) {
            Text(clue.kind.label, style = QS.text(11, FontWeight.Bold), color = QS.paperSub)
            // 正解と重なった名前は ✓ を付けて墨の太字、それ以外は灰。
            val text = buildAnnotatedString {
                clue.tokens.forEachIndexed { i, token ->
                    if (i > 0) withStyle(SpanStyle(color = QS.paperMuted)) { append("、") }
                    val shared = token.isShared && clue.verdict == SongGuessVerdict.PARTIAL
                    val color = if (clue.verdict == SongGuessVerdict.MATCH || shared) QS.paperInk else QS.paperSub
                    withStyle(SpanStyle(color = color, fontWeight = if (shared) FontWeight.Black else null)) {
                        append((if (shared) "✓" else "") + token.label)
                    }
                }
            }
            Text(text, style = QS.text(15, FontWeight.Bold))
            clue.direction?.let { direction ->
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                    Icon(
                        if (direction == SongGuessDirection.LATER) Icons.Filled.ArrowUpward else Icons.Filled.ArrowDownward,
                        contentDescription = null, tint = QS.stamp, modifier = Modifier.size(14.dp)
                    )
                    Text(
                        if (direction == SongGuessDirection.LATER) "正解はもっと後" else "正解はもっと前",
                        style = QS.text(12, FontWeight.Black), color = QS.stamp
                    )
                }
            }
        }
    }
}

/** 回答 1 回ぶんのチケット。[label] は「#03」「0曲目」のような見出しの印字。 */
@Composable
fun SongGuessTicket(row: SongGuessRow, label: String) {
    run {
        QuizTicket {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(12.dp),
                modifier = Modifier.padding(start = 16.dp, end = 16.dp, top = 14.dp, bottom = 10.dp)
            ) {
                ImasArtwork(title = row.title, size = 44.dp, imageUrl = row.artworkUrl)
                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(1.dp)) {
                    Text(label, style = QS.mono(11, tracking = 1.2f), color = QS.paperSub)
                    Text(row.title, style = QS.text(18, FontWeight.Black), color = QS.paperInk, maxLines = 2)
                }
                if (row.isCorrect) {
                    Text(
                        "正解", style = QS.text(13, FontWeight.Black), color = QS.stamp,
                        modifier = Modifier
                            .rotate(-6f)
                            .border(2.dp, QS.stamp, RoundedCornerShape(4.dp))
                            .padding(horizontal = 8.dp, vertical = 3.dp)
                    )
                }
            }
            QuizTicketNotch()
            Column(Modifier.padding(start = 16.dp, end = 16.dp, bottom = 8.dp)) {
                row.clues.forEachIndexed { i, clue ->
                    if (i > 0) Box(Modifier.fillMaxWidth().height(1.dp).background(QS.paperLine))
                    SongGuessClueRow(clue)
                }
            }
        }
    }
}

/** 印の見方 (ゲーム画面の上に 1 行)。 */
@Composable
fun SongGuessLegend() {
    Row(
        horizontalArrangement = Arrangement.spacedBy(14.dp),
        verticalAlignment = Alignment.CenterVertically,
        modifier = Modifier
            .fillMaxWidth()
            .clearAndSetSemantics { contentDescription = "印の見方: 塗りは一致、斜線は一部一致、線だけは不一致" }
    ) {
        listOf(SongGuessVerdict.MATCH to "一致", SongGuessVerdict.PARTIAL to "一部一致", SongGuessVerdict.MISS to "不一致")
            .forEach { (verdict, text) ->
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    Box(Modifier.clip(RoundedCornerShape(7.dp)).background(QS.paper).padding(3.dp)) {
                        SongGuessMark(verdict, size = 20.dp)
                    }
                    Text(text, style = QS.text(12, FontWeight.Bold), color = QS.dim)
                }
            }
        Spacer(Modifier.weight(1f))
    }
}
