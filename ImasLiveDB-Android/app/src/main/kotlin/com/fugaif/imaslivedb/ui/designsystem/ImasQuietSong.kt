package com.fugaif.imaslivedb.ui.designsystem

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowLeft
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.filled.Remove
import androidx.compose.material.icons.filled.Replay
import androidx.compose.material.icons.filled.ThumbUp
import androidx.compose.material.icons.filled.Tune
import androidx.compose.material.icons.outlined.SmartDisplay
import androidx.compose.material.icons.outlined.StopCircle
import androidx.compose.material.icons.outlined.ThumbUp
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasType
import com.fugaif.imaslivedb.ui.theme.imasEnvTheme
import com.fugaif.imaslivedb.ui.theme.rememberImasHaptics

// 公演の画面から開く「1 曲ずつ振り返る画面」の部品。iOS `ImasQuietSong.swift` と対。
// docs/DESIGN_SYSTEM.md「公演の画面 (静かな一覧)」。
//
// セトリの 1 曲が全画面に広がり、横にめくって 1 曲ずつ見る。囲みも塗りも置かず、文字と記号だけで組む。
// 寸法は確定した見本 (2026-12-18) の値をそのまま持つ。画面の側はここの部品を並べるだけにする。

/** 1 曲ずつ振り返る画面の寸法 (iOS `ImasQuietSong`)。 */
object ImasQuietSong {
    /** 1 曲の左右。 */
    val inset = 24.dp
    /** ジャケットの 1 辺 (画面が狭いときは左右の余白を残して縮める)。 */
    val artwork = 300.dp
    /** 上のバーの高さと左右。 */
    val barHeight = 48.dp
    val barInset = 16.dp
    /** 歌った人の名前の前のアイコン。 */
    val avatar = 20.dp

    /** 画面の幅に収まるジャケットの 1 辺。 */
    fun artworkSide(pageWidth: Dp): Dp = minOf(artwork, pageWidth - inset * 2).coerceAtLeast(0.dp)
}

private fun songStyle(size: Int, weight: FontWeight = FontWeight.Normal, lineHeight: Int? = null): TextStyle {
    val base = ImasType.text(size.sp, weight).copy(fontFeatureSettings = "tnum")
    return if (lineHeight != null) base.copy(lineHeight = lineHeight.sp) else base
}

/** 上のバー: 左に「‹ セトリ」、中央に「1曲目 / 12曲」。 */
@Composable
fun ImasQuietSongBar(back: String, counter: String, onBack: () -> Unit, modifier: Modifier = Modifier) {
    val accent = imasEnvTheme.accent
    Box(modifier.fillMaxWidth().height(ImasQuietSong.barHeight).padding(horizontal = ImasQuietSong.barInset)) {
        Text(
            counter, style = songStyle(15, FontWeight.SemiBold), color = DS.ink,
            modifier = Modifier.align(Alignment.Center).semantics { heading() }
        )
        Row(
            Modifier
                .align(Alignment.CenterStart)
                .defaultMinSize(minHeight = 44.dp)
                .clickable(
                    interactionSource = remember { MutableInteractionSource() },
                    indication = null, role = Role.Button, onClick = onBack
                ),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(2.dp)
        ) {
            Icon(Icons.AutoMirrored.Filled.KeyboardArrowLeft, contentDescription = null, tint = accent, modifier = Modifier.size(22.dp))
            Text(back, style = songStyle(16), color = accent)
        }
    }
}

/** 折った本数の記号 (ペンライトの線画。色は付けない)。折っていれば灯りを塗り、光の線を添える。 */
@Composable
fun ImasPenlightIcon(isLit: Boolean, tint: Color, modifier: Modifier = Modifier, size: Dp = 20.dp) {
    Canvas(modifier.size(size).clearAndSetSemantics {}) {
        val unit = this.size.width / 24f
        val stroke = Stroke(width = 1.7f * unit, cap = StrokeCap.Round, join = StrokeJoin.Round)
        rotate(40f) {
            val topLeft = Offset(9f * unit, 0.8f * unit)
            val lightSize = Size(6f * unit, 13.2f * unit)
            val radius = CornerRadius(3f * unit)
            if (isLit) drawRoundRect(tint, topLeft, lightSize, radius)
            drawRoundRect(tint, topLeft, lightSize, radius, style = stroke)
            val grip = Path().apply {
                moveTo(10.2f * unit, 14f * unit)
                lineTo(10.2f * unit, 20.6f * unit)
                // 握りの底の丸み (左から右へ、下回り)。
                arcTo(
                    androidx.compose.ui.geometry.Rect(10.2f * unit, 18.8f * unit, 13.8f * unit, 22.4f * unit),
                    startAngleDegrees = 180f, sweepAngleDegrees = -180f, forceMoveTo = false
                )
                lineTo(13.8f * unit, 14f * unit)
            }
            drawPath(grip, tint, style = stroke)
        }
        if (isLit) {
            listOf(
                (4.3f to 9.2f) to (-2.0f to -0.4f),
                (6.2f to 5.6f) to (-1.4f to -1.5f),
                (9.6f to 3.6f) to (-0.3f to -2.0f)
            ).forEach { (from, by) ->
                drawLine(
                    tint,
                    Offset(from.first * unit, from.second * unit),
                    Offset((from.first + by.first) * unit, (from.second + by.second) * unit),
                    strokeWidth = 1.7f * unit, cap = StrokeCap.Round
                )
            }
        }
    }
}

/** 歌った人 1 人 (名前の前にアイコンを置く)。 */
class ImasQuietSinger(val id: String, val name: String, val avatar: @Composable () -> Unit)

/** 「披露」「回収」の 1 行。 */
data class ImasQuietSongFact(
    val label: String,
    val value: String,
    val emphasis: Emphasis = Emphasis.NORMAL,
    /** `前回から1か月ぶり`。 */
    val since: String? = null
) {
    enum class Emphasis { NORMAL, STRONG, MUTED }
}

/** 折った本数のボタン。押すと 1 本足す。減らす・0 本に戻す・色ごとに直すは長押しのメニュー。 */
class ImasQuietSongGlowstick(
    val count: Int,
    val accessibilityLabel: String,
    val onAdd: () -> Unit,
    val lessTitle: String,
    val onLess: () -> Unit,
    val clearTitle: String,
    val onClear: () -> Unit,
    val editTitle: String,
    val onEdit: () -> Unit
)

/** 前の曲・次の曲。 */
class ImasQuietSongNeighbor(
    /** `前の曲` / `次の曲`。 */
    val caption: String,
    val title: String,
    val onClick: () -> Unit
)

/**
 * 1 曲ぶんの中身 (ジャケットから下)。めくる器と前後の曲への移動は画面の側が置く。iOS `ImasQuietSongPage` と対。
 *
 * @param section 区切りの名前 (`本編` / `アンコール`)。
 * @param titleNote 曲名の右の添え書き (`Piano ver.`)。
 * @param pickLine 担当が歌った曲の 1 行。担当が歌っていなければ null。
 * @param unitLine ユニット名とオリメン (`ゆめぱしー・オリメン`)。
 * @param singersLine 1 人ずつ並べないときの歌唱者の 1 行 (`全員（13人）`)。
 * @param previewTitle `試聴`。音源が無ければ null。
 */
@OptIn(ExperimentalLayoutApi::class, ExperimentalFoundationApi::class)
@Composable
fun ImasQuietSongPage(
    section: String,
    title: String,
    songPageTitle: String,
    onSongPage: () -> Unit,
    modifier: Modifier = Modifier,
    titleNote: String? = null,
    pickLine: String? = null,
    unitLine: String? = null,
    singers: List<ImasQuietSinger> = emptyList(),
    singersLine: String? = null,
    facts: List<ImasQuietSongFact> = emptyList(),
    previewTitle: String? = null,
    isPreviewing: Boolean = false,
    onPreview: () -> Unit = {},
    likeCount: Int = 0,
    isLiked: Boolean = false,
    likeBusy: Boolean = false,
    onLike: () -> Unit = {},
    glowstick: ImasQuietSongGlowstick? = null,
    previous: ImasQuietSongNeighbor? = null,
    next: ImasQuietSongNeighbor? = null,
    /** 1 画面の高さ。中身が短い曲でも、前の曲・次の曲を画面の下に置く。 */
    minHeight: Dp = 0.dp,
    artwork: @Composable () -> Unit
) {
    val accent = imasEnvTheme.accent
    val haptics = rememberImasHaptics()
    val line = DS.line
    Column(
        modifier.fillMaxWidth().heightIn(min = minHeight).padding(start = ImasQuietSong.inset, end = ImasQuietSong.inset, top = 4.dp),
        verticalArrangement = Arrangement.SpaceBetween
    ) {
      Column {
        Box(Modifier.fillMaxWidth().padding(top = 6.dp), contentAlignment = Alignment.Center) { artwork() }
        Text(section, style = songStyle(13, FontWeight.SemiBold), color = DS.ink, modifier = Modifier.padding(top = 22.dp))
        val ink = DS.ink
        val ink3 = DS.ink3
        Text(
            text = buildAnnotatedString {
                withStyle(SpanStyle(color = ink, fontWeight = FontWeight.Bold, fontSize = 24.sp)) { append(title) }
                if (!titleNote.isNullOrEmpty()) {
                    withStyle(SpanStyle(color = ink3, fontSize = 14.sp)) { append("  $titleNote") }
                }
            },
            style = songStyle(24, FontWeight.Bold, lineHeight = 33),
            modifier = Modifier.padding(top = 4.dp).semantics { heading() }
        )
        if (pickLine != null) {
            Row(
                Modifier.padding(top = 6.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(6.dp)
            ) {
                Box(Modifier.size(width = 3.dp, height = 12.dp).clip(RoundedCornerShape(2.dp)).background(DS.pick))
                Text(pickLine, style = songStyle(12), color = DS.ink2)
            }
        }
        if (unitLine != null) {
            Text(unitLine, style = songStyle(13), color = DS.ink2, modifier = Modifier.padding(top = 8.dp))
        }
        if (singers.isNotEmpty()) {
            FlowRow(
                Modifier.padding(top = 10.dp),
                horizontalArrangement = Arrangement.spacedBy(14.dp),
                verticalArrangement = Arrangement.spacedBy(6.dp)
            ) {
                singers.forEach { singer ->
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        singer.avatar()
                        Text(singer.name, style = songStyle(14), color = DS.ink2, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    }
                }
            }
        } else if (!singersLine.isNullOrEmpty()) {
            Text(singersLine, style = songStyle(14), color = DS.ink2, modifier = Modifier.padding(top = 10.dp))
        }

        if (facts.isNotEmpty()) {
            Column(
                Modifier
                    .padding(top = 18.dp)
                    .fillMaxWidth()
                    .topHairline(line)
                    .padding(top = 14.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                facts.forEach { fact ->
                    Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        Text(fact.label, style = songStyle(14, lineHeight = 20), color = DS.ink3, modifier = Modifier.alignByBaseline().width(77.dp))
                        Text(
                            fact.value,
                            style = songStyle(14, if (fact.emphasis == ImasQuietSongFact.Emphasis.STRONG) FontWeight.SemiBold else FontWeight.Normal, lineHeight = 20),
                            color = when (fact.emphasis) {
                                ImasQuietSongFact.Emphasis.NORMAL -> DS.ink
                                ImasQuietSongFact.Emphasis.STRONG -> accent
                                ImasQuietSongFact.Emphasis.MUTED -> DS.ink3
                            },
                            modifier = Modifier.alignByBaseline()
                        )
                        if (fact.since != null) {
                            Text(
                                fact.since, style = songStyle(14, lineHeight = 20), color = DS.ink3,
                                maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.alignByBaseline()
                            )
                        }
                    }
                }
            }
        }

        // 試聴・Good・折った本数。枠も塗りも置かず、記号と文字だけを並べる。
        Row(Modifier.padding(top = 8.dp).fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            if (previewTitle != null) {
                SongAction(
                    icon = if (isPreviewing) Icons.Outlined.StopCircle else Icons.Outlined.SmartDisplay,
                    text = previewTitle,
                    color = if (isPreviewing) DS.ink else DS.ink2,
                    label = if (isPreviewing) L10n.Design.previewStopTitleA11y(title = previewTitle).resolve() else previewTitle,
                    onClick = onPreview
                )
                Spacer(Modifier.width(26.dp))
            }
            SongAction(
                icon = if (isLiked) Icons.Filled.ThumbUp else Icons.Outlined.ThumbUp,
                text = "$likeCount",
                color = if (isLiked) DS.pick else DS.ink2,
                label = if (isLiked) L10n.Design.goodOffA11y.resolve() else L10n.Design.goodOnA11y.resolve(),
                enabled = !likeBusy,
                onClick = { haptics.impactLight(); onLike() }
            )
            Spacer(Modifier.weight(1f))
            if (glowstick != null) {
                var menuOpen by remember { mutableStateOf(false) }
                val tint = if (glowstick.count > 0) DS.ink else DS.ink2
                Box {
                    Row(
                        Modifier
                            .defaultMinSize(minWidth = 44.dp, minHeight = 44.dp)
                            .combinedClickable(
                                interactionSource = remember { MutableInteractionSource() },
                                indication = null, role = Role.Button, onClickLabel = L10n.Design.penlightAddHintA11y.resolve(),
                                onClick = { haptics.impactLight(); glowstick.onAdd() },
                                onLongClick = { menuOpen = true }
                            )
                            .semantics {
                                contentDescription = glowstick.accessibilityLabel
                                stateDescription = L10n.Design.penlightCountA11y(count = glowstick.count).text()
                            },
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(7.dp, Alignment.End)
                    ) {
                        ImasPenlightIcon(isLit = glowstick.count > 0, tint = tint)
                        Text("${glowstick.count}", style = songStyle(14, FontWeight.Medium), color = tint)
                    }
                    DropdownMenu(expanded = menuOpen, onDismissRequest = { menuOpen = false }) {
                        @Composable
                        fun entry(title: String, icon: ImageVector, action: () -> Unit) {
                            DropdownMenuItem(
                                text = { Text(title, color = DS.ink) },
                                leadingIcon = { Icon(icon, contentDescription = null, tint = DS.ink) },
                                onClick = { menuOpen = false; action() }
                            )
                        }
                        if (glowstick.count > 0) {
                            entry(glowstick.lessTitle, Icons.Filled.Remove, glowstick.onLess)
                            entry(glowstick.clearTitle, Icons.Filled.Replay, glowstick.onClear)
                        }
                        entry(glowstick.editTitle, Icons.Filled.Tune, glowstick.onEdit)
                    }
                }
            }
        }

        Row(
            Modifier
                .padding(top = 4.dp)
                .heightIn(min = 44.dp)
                .clickable(
                    interactionSource = remember { MutableInteractionSource() },
                    indication = null, role = Role.Button, onClick = onSongPage
                ),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(4.dp)
        ) {
            Text(songPageTitle, style = songStyle(14), color = accent)
            Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, contentDescription = null, tint = accent, modifier = Modifier.size(14.dp))
        }

      }

        // 前の曲・次の曲。曲名が見えるので、次に何が来るか分かる。
        Row(
            Modifier.padding(top = 12.dp).fillMaxWidth().topHairline(line).padding(top = 14.dp, bottom = 16.dp),
            horizontalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            Neighbor(previous, isLeading = true, modifier = Modifier.weight(1f))
            Neighbor(next, isLeading = false, modifier = Modifier.weight(1f))
        }
    }
}

private fun Modifier.topHairline(color: Color): Modifier = drawWithContent {
    drawContent()
    val y = ImasQuiet.hairline.toPx() / 2
    drawLine(color, Offset(0f, y), Offset(size.width, y), strokeWidth = ImasQuiet.hairline.toPx())
}

@Composable
private fun SongAction(icon: ImageVector, text: String, color: Color, label: String, onClick: () -> Unit, enabled: Boolean = true) {
    Row(
        Modifier
            .defaultMinSize(minHeight = 44.dp)
            .clickable(
                enabled = enabled,
                interactionSource = remember { MutableInteractionSource() },
                indication = null, role = Role.Button, onClickLabel = label, onClick = onClick
            ),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(7.dp)
    ) {
        Icon(icon, contentDescription = label, tint = color, modifier = Modifier.size(20.dp))
        Text(text, style = songStyle(14, FontWeight.Medium), color = color)
    }
}

@Composable
private fun Neighbor(item: ImasQuietSongNeighbor?, isLeading: Boolean, modifier: Modifier = Modifier) {
    if (item == null) {
        Spacer(modifier.height(1.dp))
        return
    }
    Column(
        modifier
            .clickable(
                interactionSource = remember { MutableInteractionSource() },
                indication = null, role = Role.Button, onClick = item.onClick
            )
            .semantics(mergeDescendants = true) { contentDescription = "${item.caption} ${item.title}" },
        horizontalAlignment = if (isLeading) Alignment.Start else Alignment.End,
        verticalArrangement = Arrangement.spacedBy(3.dp)
    ) {
        Text(if (isLeading) "‹  ${item.caption}" else "${item.caption}  ›", style = songStyle(12), color = DS.ink3)
        Text(
            item.title, style = songStyle(14, FontWeight.SemiBold), color = DS.ink2, maxLines = 1,
            overflow = TextOverflow.Ellipsis, textAlign = if (isLeading) TextAlign.Start else TextAlign.End
        )
    }
}
