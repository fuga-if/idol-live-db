package com.fugaif.imaslivedb.ui.games

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.spring
import androidx.compose.animation.expandVertically
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.shrinkVertically
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ArrowDownward
import androidx.compose.material.icons.filled.ArrowUpward
import androidx.compose.material.icons.filled.KeyboardArrowDown
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.fugaif.imaslivedb.ui.designsystem.ImasArtwork
import com.fugaif.imaslivedb.ui.theme.QS
import uniffi.imas_core.SongGuessClue
import uniffi.imas_core.SongGuessDirection
import uniffi.imas_core.SongGuessNote
import uniffi.imas_core.SongGuessNoteState
import uniffi.imas_core.SongGuessRow
import uniffi.imas_core.SongGuessVerdict

// =============================================================================
// 曲当ての盤面と推理メモ。iOS SongGuessBoard.swift の移植。
//
// 盤面は会場の電光掲示板: 1 回答 = 1 行、5 項目は横並びのマスで、新しい行はマスが
// 1 枚ずつパタパタめくれて点く。名前の内訳は行をタップしたときだけ開く。
// 推理メモは「答えの曲」の札。分かったことはコア (`song_guess_notes`) がまとめる。
// マスは色に頼らず形でも分ける: 一致 = 生成りで塗る / 一部一致 = 斜線 / 外れ = 暗い / 情報なし = 点線
// =============================================================================

private val TileShape = RoundedCornerShape(6.dp)
private val BoardColumns = listOf("ブランド", "歌唱", "初出年", "作曲", "作詞")

/** 盤面の 1 マス。[delayMs] だけ待ってからめくれて点く。 */
@Composable
private fun SongGuessBoardTile(clue: SongGuessClue, delayMs: Int, modifier: Modifier = Modifier) {
    val flip = remember { Animatable(0f) }
    val reduceMotion = isReduceMotion()
    LaunchedEffect(Unit) {
        if (reduceMotion) flip.snapTo(1f) else {
            kotlinx.coroutines.delay(delayMs.toLong())
            flip.animateTo(1f, spring(dampingRatio = 0.7f, stiffness = 300f))
        }
    }
    val textColor = when (clue.verdict) {
        SongGuessVerdict.MATCH -> QS.bg
        SongGuessVerdict.PARTIAL -> QS.ink
        else -> QS.faint
    }
    Box(
        contentAlignment = Alignment.Center,
        modifier = modifier
            .heightIn(min = 40.dp)
            .graphicsLayer {
                transformOrigin = TransformOrigin(0.5f, 0f)
                rotationX = -90f * (1f - flip.value)
                alpha = flip.value
                cameraDistance = 12f * density
            }
            .then(
                when (clue.verdict) {
                    SongGuessVerdict.MATCH -> Modifier.clip(TileShape).background(QS.ink)
                    SongGuessVerdict.PARTIAL -> Modifier.clip(TileShape).background(QS.raised)
                    SongGuessVerdict.MISS -> Modifier.clip(TileShape).background(QS.missFill)
                    SongGuessVerdict.UNKNOWN -> Modifier.dashedBorder(QS.line, 1.5.dp, 6.dp, dash = 3.dp, gap = 3.dp)
                }
            )
    ) {
        if (clue.verdict == SongGuessVerdict.PARTIAL) {
            SongGuessHatch(Modifier.matchParentSize().alpha(0.55f), color = QS.ink)
            Box(Modifier.matchParentSize().border(1.5.dp, QS.ink, TileShape))
        }
        Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(2.dp, Alignment.CenterHorizontally),
            modifier = Modifier.padding(horizontal = 4.dp)
        ) {
            // iOS の minimumScaleFactor と同じく、収まらない名前は縮めて出す (途中で切らない)。
            QSFitText(
                clue.summary,
                style = QS.text(
                    12,
                    if (clue.verdict == SongGuessVerdict.MATCH || clue.verdict == SongGuessVerdict.PARTIAL) FontWeight.Black
                    else FontWeight.Bold
                ),
                color = textColor, minScale = 0.55f, textAlign = TextAlign.Center,
                modifier = Modifier.weight(1f, fill = false)
            )
            clue.direction?.let {
                Icon(
                    if (it == SongGuessDirection.LATER) Icons.Filled.ArrowUpward else Icons.Filled.ArrowDownward,
                    contentDescription = null, tint = textColor, modifier = Modifier.size(11.dp)
                )
            }
        }
    }
}

/** 端末の「アニメーションを減らす」(アニメーションの速度 0)。 */
@Composable
private fun isReduceMotion(): Boolean {
    val resolver = LocalContext.current.contentResolver
    return android.provider.Settings.Global.getFloat(resolver, android.provider.Settings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f
}

/** 盤面の 1 行 (番号・ジャケ・曲名 + 5 マス)。タップで名前の内訳を開く。 */
@Composable
private fun SongGuessBoardRow(row: SongGuessRow, number: String, isOpen: Boolean, onToggle: () -> Unit) {
    val spoken = "${row.title}${if (row.isCorrect) " 正解" else ""}。" +
        row.clues.joinToString("、") { "${it.kind.label} ${it.verdict.spokenLabel} ${it.summary}" }
    Column(Modifier.fillMaxWidth().padding(vertical = 8.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Column(
            verticalArrangement = Arrangement.spacedBy(6.dp),
            modifier = Modifier
                .fillMaxWidth()
                .quizPress(onClick = onToggle)
                .semantics(mergeDescendants = true) { }
                .clearAndSetSemantics { contentDescription = spoken }
        ) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Text(number, style = QS.mono(11), color = QS.faint, modifier = Modifier.width(20.dp))
                ImasArtwork(title = row.title, size = 24.dp, imageUrl = row.artworkUrl)
                Text(
                    row.title, style = QS.text(14, FontWeight.Bold), color = QS.ink,
                    maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f)
                )
                if (row.isCorrect) {
                    Text(
                        "正解", style = QS.text(11, FontWeight.Black), color = QS.bg,
                        modifier = Modifier.clip(RoundedCornerShape(4.dp)).background(QS.ink)
                            .padding(horizontal = 6.dp, vertical = 2.dp)
                    )
                }
                Icon(
                    Icons.Filled.KeyboardArrowDown, contentDescription = null, tint = QS.faint,
                    modifier = Modifier.size(16.dp).rotate(if (isOpen) 180f else 0f)
                )
            }
            Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                row.clues.forEachIndexed { i, clue ->
                    SongGuessBoardTile(clue, delayMs = i * 90, modifier = Modifier.weight(1f))
                }
            }
        }
        AnimatedVisibility(visible = isOpen, enter = fadeIn() + expandVertically(), exit = fadeOut() + shrinkVertically()) {
            Column(
                Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp)).background(QS.paper)
                    .padding(horizontal = 12.dp, vertical = 4.dp)
            ) {
                row.clues.forEachIndexed { i, clue ->
                    if (i > 0) Box(Modifier.fillMaxWidth().height(1.dp).background(QS.paperLine))
                    SongGuessClueRow(clue)
                }
            }
        }
    }
}

/** 盤面 (列の見出し + 行)。行は新しい順で、最後に 0 曲目。 */
@Composable
fun SongGuessBoard(rows: List<SongGuessRow>, opening: SongGuessRow?) {
    var openId by rememberSaveable { mutableStateOf<String?>(null) }
    Column(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(16.dp)).background(QS.panel)
            .padding(start = 12.dp, end = 12.dp, top = 12.dp, bottom = 4.dp)
    ) {
        Row(horizontalArrangement = Arrangement.spacedBy(4.dp), modifier = Modifier.padding(bottom = 2.dp).clearAndSetSemantics { }) {
            BoardColumns.forEach {
                Text(it, style = QS.text(10, FontWeight.Bold), color = QS.dim, textAlign = TextAlign.Center, modifier = Modifier.weight(1f))
            }
        }
        val lines = rows.withIndex().reversed().map { (i, r) -> r to "%02d".format(i + 1) } +
            listOfNotNull(opening?.let { it to "00" })
        lines.forEachIndexed { i, (row, number) ->
            if (i > 0) Box(Modifier.fillMaxWidth().height(1.dp).background(QS.rowLine))
            Box(Modifier.alpha(if (number == "00") 0.85f else 1f)) {
                // 行ごとに出たときのめくれを 1 回だけ流すため、曲 id で区切る。
                androidx.compose.runtime.key(row.songId) {
                    SongGuessBoardRow(row, number, isOpen = openId == row.songId) {
                        openId = if (openId == row.songId) null else row.songId
                    }
                }
            }
        }
    }
}

/** 推理メモ (答えの曲の札)。分かったことを項目ごとに 1 行で。 */
@Composable
fun SongGuessNotesCard(notes: List<SongGuessNote>, remaining: Int?) {
    QuizTicket {
        Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth()) {
            Box(Modifier.weight(1f)) { QuizTicketHeading(label = "MEMO", question = "答えの曲は…") }
            // まだ答えの候補として残っている曲の数 (数えている間は「—」)。
            Column(
                horizontalAlignment = Alignment.End,
                modifier = Modifier
                    .padding(end = 18.dp)
                    .clearAndSetSemantics {
                        contentDescription = remaining?.let { "候補は残り${it}曲" } ?: "候補を数えています"
                    }
            ) {
                Text("残り", style = QS.mono(11, tracking = 1.2f), color = QS.paperSub)
                Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(3.dp)) {
                    Text(remaining?.let { "%,d".format(it) } ?: "—", style = QS.num(30), color = QS.paperInk)
                    Text("曲", style = QS.text(12, FontWeight.Bold), color = QS.paperSub, modifier = Modifier.padding(bottom = 4.dp))
                }
            }
        }
        QuizTicketNotch()
        Column(Modifier.padding(start = 18.dp, end = 18.dp, bottom = 8.dp)) {
            notes.forEachIndexed { i, note ->
                if (i > 0) Box(Modifier.fillMaxWidth().height(1.dp).background(QS.paperLine))
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(12.dp),
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(vertical = 8.dp)
                        .clearAndSetSemantics { contentDescription = "${note.kind.label} ${note.value}" }
                ) {
                    Text(note.kind.label, style = QS.text(12, FontWeight.Bold), color = QS.paperSub, modifier = Modifier.width(56.dp))
                    Text(
                        note.value,
                        style = QS.text(15, if (note.state == SongGuessNoteState.CONFIRMED) FontWeight.Black else FontWeight.Bold),
                        color = if (note.state == SongGuessNoteState.UNKNOWN) QS.paperMuted else QS.paperInk,
                        modifier = Modifier.weight(1f)
                    )
                    when (note.state) {
                        SongGuessNoteState.CONFIRMED -> SongGuessMark(SongGuessVerdict.MATCH, size = 20.dp)
                        SongGuessNoteState.NARROWED -> SongGuessMark(SongGuessVerdict.PARTIAL, size = 20.dp)
                        SongGuessNoteState.UNKNOWN -> Unit
                    }
                }
            }
        }
    }
}
