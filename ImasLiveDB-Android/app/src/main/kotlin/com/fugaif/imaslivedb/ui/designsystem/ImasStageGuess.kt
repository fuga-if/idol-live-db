package com.fugaif.imaslivedb.ui.designsystem

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.spring
import androidx.compose.animation.expandVertically
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.shrinkVertically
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
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ArrowDownward
import androidx.compose.material.icons.filled.ArrowUpward
import androidx.compose.material.icons.filled.ChangeHistory
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.KeyboardArrowDown
import androidx.compose.material.icons.filled.Remove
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
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.fugaif.imaslivedb.ui.games.QuizPenlight
import com.fugaif.imaslivedb.ui.games.QuizPenlightRow
import com.fugaif.imaslivedb.ui.games.QSFitText
import com.fugaif.imaslivedb.ui.games.QuizTicket
import com.fugaif.imaslivedb.ui.games.QuizTicketHeading
import com.fugaif.imaslivedb.ui.games.QuizTicketNotch
import com.fugaif.imaslivedb.ui.games.dashedBorder
import com.fugaif.imaslivedb.ui.games.quizPress
import com.fugaif.imaslivedb.ui.theme.QS
import uniffi.imas_core.SongGuessClue
import uniffi.imas_core.SongGuessClueKind
import uniffi.imas_core.SongGuessDirection
import uniffi.imas_core.SongGuessNote
import uniffi.imas_core.SongGuessNoteState
import uniffi.imas_core.SongGuessRow
import uniffi.imas_core.SongGuessVerdict
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.filled.Cancel
import androidx.compose.material.icons.filled.ChevronRight
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.Timer
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.text.input.ImeAction
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.theme.rememberImasHaptics

// =============================================================================
// 曲当ての判定の印と、1 項目の内訳行。iOS SongGuessMarks.swift の移植。
// 盤面 (ImasStageGuessBoard) の行を開いたときに使う。
// 判定は色だけに頼らず、印の形と柄でも分ける:
//   一致 = 墨の塗りに ✓ / 一部一致 = 斜線の柄に △ / 外れ = 線だけに ✕ / 情報なし = 点線に −
// =============================================================================

private val MarkShape = RoundedCornerShape(6.dp)

/** 判定の印 (項目の左端の四角)。 */
@Composable
fun ImasStageGuessMark(verdict: SongGuessVerdict, size: Dp = 30.dp) {
    Box(contentAlignment = Alignment.Center, modifier = Modifier.size(size).clearAndSetSemantics { }) {
        when (verdict) {
            SongGuessVerdict.MATCH -> {
                Box(Modifier.matchParentSize().clip(MarkShape).background(QS.paperInk))
                Glyph(Icons.Filled.Check, QS.paper, size)
            }
            SongGuessVerdict.PARTIAL -> {
                ImasStageHatch(Modifier.matchParentSize().clip(MarkShape))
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
fun ImasStageHatch(modifier: Modifier = Modifier, color: Color = QS.paperInk) {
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
        SongGuessClueKind.BRAND -> L10n.Design.guessBrand.text()
        SongGuessClueKind.SINGERS -> L10n.Design.guessSingers.text()
        SongGuessClueKind.YEAR -> L10n.Design.guessYear.text()
        SongGuessClueKind.COMPOSER -> L10n.Design.guessComposer.text()
        SongGuessClueKind.LYRICIST -> L10n.Design.guessLyricist.text()
    }

internal val SongGuessVerdict.spokenLabel: String
    get() = when (this) {
        SongGuessVerdict.MATCH -> L10n.Design.guessMatchA11y.text()
        SongGuessVerdict.PARTIAL -> L10n.Design.guessPartialA11y.text()
        SongGuessVerdict.MISS -> L10n.Design.guessMissA11y.text()
        SongGuessVerdict.UNKNOWN -> L10n.Design.guessUnknownA11y.text()
    }

/** 1 項目の行 (印 + 項目名 + 回答した曲の値)。 */
@Composable
fun ImasStageGuessClueRow(clue: SongGuessClue) {
    val spoken = buildString {
        append("${clue.kind.label} ${clue.verdict.spokenLabel} ${clue.tokens.joinToString("、") { it.label }}")
        clue.direction?.let { append(" ").append((if (it == SongGuessDirection.LATER) L10n.Design.guessLater else L10n.Design.guessEarlier).resolve()) }
    }
    Row(
        horizontalArrangement = Arrangement.spacedBy(12.dp),
        modifier = Modifier
            .fillMaxWidth()
            .padding(vertical = 7.dp)
            .clearAndSetSemantics { contentDescription = spoken }
    ) {
        ImasStageGuessMark(clue.verdict)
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
                        if (direction == SongGuessDirection.LATER) L10n.Design.guessLater.resolve() else L10n.Design.guessEarlier.resolve(),
                        style = QS.text(12, FontWeight.Black), color = QS.stamp
                    )
                }
            }
        }
    }
}

// =============================================================================
// 曲当ての盤面と推理メモ。iOS ImasStageGuessBoard.swift の移植。
//
// 盤面は会場の電光掲示板: 1 回答 = 1 行、5 項目は横並びのマスで、新しい行はマスが
// 1 枚ずつパタパタめくれて点く。名前の内訳は行をタップしたときだけ開く。
// 推理メモは「答えの曲」の札。分かったことはコア (`song_guess_notes`) がまとめる。
// マスは色に頼らず形でも分ける: 一致 = 生成りで塗る / 一部一致 = 斜線 / 外れ = 暗い / 情報なし = 点線
// =============================================================================

private val TileShape = RoundedCornerShape(6.dp)
private val BoardColumns: List<String> get() = listOf(L10n.Design.guessBrand.text(), L10n.Design.guessSingers.text(), L10n.Design.guessYear.text(), L10n.Design.guessComposer.text(), L10n.Design.guessLyricist.text())

/** 盤面の 1 マス。[delayMs] だけ待ってからめくれて点く。 */
@Composable
private fun ImasStageGuessTile(clue: SongGuessClue, delayMs: Int, modifier: Modifier = Modifier) {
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
            ImasStageHatch(Modifier.matchParentSize().alpha(0.55f), color = QS.ink)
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
private fun ImasStageGuessRow(row: SongGuessRow, number: String, isOpen: Boolean, onToggle: () -> Unit) {
    val spoken = L10n.Design.guessRowA11y(
        title = if (row.isCorrect) L10n.Design.guessCorrectTitleA11y(title = row.title).resolve() else row.title,
        clues = row.clues.joinToString("、") { "${it.kind.label} ${it.verdict.spokenLabel} ${it.summary}" }
    ).resolve()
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
                        L10n.Design.guessCorrect.resolve(), style = QS.text(11, FontWeight.Black), color = QS.bg,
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
                    ImasStageGuessTile(clue, delayMs = i * 90, modifier = Modifier.weight(1f))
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
                    ImasStageGuessClueRow(clue)
                }
            }
        }
    }
}

/** 盤面 (列の見出し + 行)。行は新しい順で、最後に 0 曲目。 */
@Composable
fun ImasStageGuessBoard(rows: List<SongGuessRow>, opening: SongGuessRow?) {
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
                    ImasStageGuessRow(row, number, isOpen = openId == row.songId) {
                        openId = if (openId == row.songId) null else row.songId
                    }
                }
            }
        }
    }
}

/** 推理メモ (答えの曲の札)。分かったことを項目ごとに 1 行で。 */
@Composable
fun ImasStageGuessMemo(notes: List<SongGuessNote>, remaining: Int?) {
    QuizTicket {
        Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth()) {
            Box(Modifier.weight(1f)) { QuizTicketHeading(label = "MEMO", question = L10n.Design.guessAnswerIs.resolve()) }
            // まだ答えの候補として残っている曲の数 (数えている間は「—」)。
            Column(
                horizontalAlignment = Alignment.End,
                modifier = Modifier
                    .padding(end = 18.dp)
                    .clearAndSetSemantics {
                        contentDescription = remaining?.let { L10n.Design.guessRemainingA11y(number = it).text() } ?: L10n.Design.guessCountingA11y.text()
                    }
            ) {
                Text(L10n.Design.guessRemaining.resolve(), style = QS.mono(11, tracking = 1.2f), color = QS.paperSub)
                Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(3.dp)) {
                    Text(remaining?.let { "%,d".format(it) } ?: "—", style = QS.num(30), color = QS.paperInk)
                    Text(L10n.Design.unitSongs.resolve(), style = QS.text(12, FontWeight.Bold), color = QS.paperSub, modifier = Modifier.padding(bottom = 4.dp))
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
                        SongGuessNoteState.CONFIRMED -> ImasStageGuessMark(SongGuessVerdict.MATCH, size = 20.dp)
                        SongGuessNoteState.NARROWED -> ImasStageGuessMark(SongGuessVerdict.PARTIAL, size = 20.dp)
                        SongGuessNoteState.UNKNOWN -> Unit
                    }
                }
            }
        }
    }
}

// =============================================================================
// 曲名で答えるゲームの入力まわりと結果の部品 (曲当てが最初の使い手)。iOS ImasStageGuess.swift の移植。
//
// ImasStageTurnMeter     残り回数のペンライト + 「あと N 回」+ 持ち時間
// ImasStageSearchField   ステージの検索欄 (記号・消す・判定中のくるくる)
// ImasStageCandidateList 検索欄の候補 (ジャケ + 題 + 補足)
// ImasStageDock          画面の下に固定する欄の器 (上に細い線)
// ImasStageHoldButton    長押しで実行する枠だけのボタン
// ImasStageRevealTicket  答えを明かすチケット (ジャケ・題・補足・下の行の操作)
// ImasStageStatValue     ImasStageStatTile に入れる「大きな数字 + 単位」
// ImasStageCaption       ステージ上の小さな見出し
// =============================================================================

/** 残り回数 (ペンライト) と持ち時間。[total] が null なら回数の上限なし。 */
@Composable
fun ImasStageTurnMeter(used: Int, total: Int?, secondsLeft: Int? = null, timeLimit: Int? = null) {
    val urgent = (secondsLeft ?: Int.MAX_VALUE) <= 10
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        if (total != null) {
            QuizPenlightRow(
                slots = (0 until total).map { i ->
                    when {
                        i < used -> QuizPenlight.Miss
                        i == used -> QuizPenlight.Now
                        else -> QuizPenlight.Next
                    }
                }
            )
        }
        Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth()) {
            Text(
                when {
                    total != null -> L10n.Design.guessTurnsLeft(count = maxOf(0, total - used)).resolve()
                    used == 0 -> L10n.Design.guessNoLimit.resolve()
                    else -> L10n.Design.guessAnswered(count = used).resolve()
                },
                style = QS.text(12, FontWeight.Bold), color = QS.dim, modifier = Modifier.weight(1f)
            )
            if (secondsLeft != null && timeLimit != null) {
                val tint = if (urgent) QS.stamp else QS.dim
                Icon(Icons.Filled.Timer, null, tint = tint, modifier = Modifier.size(14.dp))
                Text(" $secondsLeft", style = QS.num(15), color = tint)
                Text(L10n.Design.unitSeconds.resolve(), style = QS.text(12, FontWeight.Bold), color = tint)
            }
        }
        if (secondsLeft != null && timeLimit != null) {
            ImasStageProgressBar(fraction = secondsLeft.toDouble() / timeLimit, isUrgent = urgent)
        }
    }
}

/** ステージの検索欄。[onFocusChange] で欄に入っているかを返す (候補の出し分けに使う)。 */
@Composable
fun ImasStageSearchField(
    text: String,
    onTextChange: (String) -> Unit,
    prompt: String,
    isBusy: Boolean = false,
    onFocusChange: (Boolean) -> Unit = {},
    onSubmit: () -> Unit
) {
    var focused by remember { mutableStateOf(false) }
    val shape = RoundedCornerShape(14.dp)
    Row(
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(10.dp),
        modifier = Modifier
            .fillMaxWidth()
            .heightIn(min = 52.dp)
            .clip(shape)
            .background(QS.raised)
            .border(if (focused) 2.dp else 1.dp, if (focused) QS.ink else QS.line, shape)
            .padding(horizontal = 14.dp)
    ) {
        Icon(Icons.Filled.Search, null, tint = QS.dim, modifier = Modifier.size(18.dp))
        Box(Modifier.weight(1f)) {
            if (text.isEmpty()) Text(prompt, style = QS.text(17, FontWeight.Bold), color = QS.faint)
            BasicTextField(
                value = text,
                onValueChange = onTextChange,
                singleLine = true,
                textStyle = QS.text(17, FontWeight.Bold).copy(color = QS.ink),
                cursorBrush = SolidColor(QS.ink),
                keyboardOptions = KeyboardOptions(imeAction = ImeAction.Done),
                keyboardActions = KeyboardActions(onDone = { onSubmit() }),
                modifier = Modifier
                    .fillMaxWidth()
                    .onFocusChanged { focused = it.isFocused; onFocusChange(it.isFocused) }
                    .semantics { contentDescription = prompt }
            )
        }
        if (text.isNotEmpty()) {
            Icon(
                Icons.Filled.Cancel, L10n.Design.clearInputA11y.resolve(), tint = QS.faint,
                modifier = Modifier.size(20.dp).quizPress { onTextChange("") }
            )
        }
        if (isBusy) CircularProgressIndicator(Modifier.size(18.dp), color = QS.dim, strokeWidth = 2.dp)
    }
}

/** 検索欄の候補 1 件。 */
data class ImasStageCandidate(val id: String, val title: String, val detail: String, val artworkUrl: String?)

/** 検索欄の候補 (上から最大 [limit] 件)。 */
@Composable
fun ImasStageCandidateList(items: List<ImasStageCandidate>, limit: Int = 5, onPick: (ImasStageCandidate) -> Unit) {
    Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp)).background(QS.panel)) {
        items.take(limit).forEachIndexed { i, item ->
            if (i > 0) Box(Modifier.fillMaxWidth().height(1.dp).background(QS.rowLine))
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(12.dp),
                modifier = Modifier
                    .fillMaxWidth()
                    .heightIn(min = 54.dp)
                    .quizPress { onPick(item) }
                    .padding(horizontal = 12.dp)
            ) {
                ImasArtwork(title = item.title, size = 40.dp, imageUrl = item.artworkUrl)
                Column(Modifier.weight(1f)) {
                    Text(item.title, style = QS.text(15, FontWeight.Bold), color = QS.ink, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    Text(item.detail, style = QS.text(11), color = QS.dim, maxLines = 1, overflow = TextOverflow.Ellipsis)
                }
            }
        }
    }
}

/** 画面の下に固定する欄の器 (QuizStageScaffold の bottomBar に入れる)。 */
@Composable
fun ImasStageDock(content: @Composable ColumnScope.() -> Unit) {
    Column(
        verticalArrangement = Arrangement.spacedBy(8.dp),
        modifier = Modifier
            .fillMaxWidth()
            .background(QS.bg)
            .drawBehind { drawLine(QS.rowLine, Offset(0f, 0f), Offset(size.width, 0f), 1.dp.toPx()) }
            .navigationBarsPadding()
            .padding(start = 16.dp, end = 16.dp, top = 10.dp, bottom = 8.dp),
        content = content
    )
}

/** 長押しで実行する枠だけのボタン (押し間違えたくない操作)。[accessibilityTitle] は操作そのものの名前。 */
@OptIn(ExperimentalFoundationApi::class)
@Composable
fun ImasStageHoldButton(title: String, icon: ImageVector, accessibilityTitle: String, onHold: () -> Unit) {
    val haptics = rememberImasHaptics()
    Row(
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally),
        modifier = Modifier
            .fillMaxWidth()
            .padding(top = 8.dp)
            .heightIn(min = 50.dp)
            .border(1.dp, QS.line, RoundedCornerShape(16.dp))
            .combinedClickable(
                interactionSource = remember { MutableInteractionSource() }, indication = null,
                onClick = {}, onLongClick = { haptics.impactHeavy(); onHold() }
            )
            .clearAndSetSemantics {
                contentDescription = accessibilityTitle
                role = Role.Button
                onClick(label = null) { onHold(); true }
            }
    ) {
        Icon(icon, null, tint = QS.dim, modifier = Modifier.size(18.dp))
        Text(title, style = QS.text(14, FontWeight.Bold), color = QS.dim)
    }
}

/**
 * 答えを明かすチケット。[artwork] にジャケ (試聴つきの `ArtworkImage` など) を渡す。
 * [actionTitle] があれば切り取り線の下に押せる行を出す。
 */
@Composable
fun ImasStageRevealTicket(
    caption: String,
    captionHighlighted: Boolean,
    title: String,
    detail: String,
    artwork: @Composable () -> Unit,
    actionTitle: String? = null,
    onAction: (() -> Unit)? = null
) {
    QuizTicket {
        Column(
            verticalArrangement = Arrangement.spacedBy(12.dp),
            modifier = Modifier.padding(start = 18.dp, end = 18.dp, top = 16.dp, bottom = 14.dp)
        ) {
            Text(caption, style = QS.mono(12, tracking = 1.2f), color = if (captionHighlighted) QS.stamp else QS.paperSub)
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                artwork()
                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text(title, style = QS.text(22, FontWeight.Black), color = QS.paperInk, maxLines = 3)
                    if (detail.isNotEmpty()) {
                        Text(detail, style = QS.text(12, FontWeight.Bold), color = QS.paperSub, maxLines = 2)
                    }
                }
            }
        }
        if (actionTitle != null && onAction != null) {
            QuizTicketNotch()
            Row(
                verticalAlignment = Alignment.CenterVertically,
                modifier = Modifier
                    .fillMaxWidth()
                    .heightIn(min = 48.dp)
                    .quizPress(onClick = onAction)
                    .padding(horizontal = 18.dp)
            ) {
                Text(actionTitle, style = QS.text(15, FontWeight.Bold), color = QS.paperInk, modifier = Modifier.weight(1f))
                Icon(Icons.Filled.ChevronRight, null, tint = QS.paperInk)
            }
        }
    }
}

/** [ImasStageStatTile] に入れる「大きな数字 + 単位」。 */
@Composable
fun ImasStageStatValue(number: String, unit: String) {
    Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
        Text(number, style = QS.num(36), color = QS.ink)
        Text(unit, style = QS.text(12, FontWeight.Bold), color = QS.dim)
    }
}

/** ステージ上の小さな見出し。 */
@Composable
fun ImasStageCaption(text: String) {
    Text(text, style = QS.text(12, FontWeight.Bold), color = QS.dim)
}
