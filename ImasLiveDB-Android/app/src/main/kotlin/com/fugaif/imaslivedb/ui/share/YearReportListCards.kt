package com.fugaif.imaslivedb.ui.share

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.text.TextMeasurer
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.drawText
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import uniffi.imas_core.YearOverviewRow
import uniffi.imas_core.YearOverviewSong
import uniffi.imas_core.YearReport
import uniffi.imas_core.YearReportCollectedGroup
import uniffi.imas_core.YearReportComeback
import uniffi.imas_core.YearShareCard
import uniffi.imas_core.YearSongLine
import uniffi.imas_core.yearCollectedLayout
import uniffi.imas_core.yearOverviewSections

// =============================================================================
// P 活動報告の画像のうち、公演と曲名を紙いっぱいに並べる物 (4:5 = 1080×1350px)。
// iOS `YearReportListCards.swift` の移植。
//
// YearOverviewCard   「〈年〉 年のぜんぶ」: 参加した公演・初披露を見た曲・久しぶりに歌われた曲
// YearSongNamesCard  「はじめて回収した曲」「初披露を生で見た曲」: 公演ごとの曲名
// YearComebackCard   「久しぶりに歌われた曲」: 何年ぶりか・前はいつか
//
// 中身はコア (`yearReport`)、どの曲を何行目に置くかもコア (`yearOverviewSections` / `yearCollectedLayout`)。
// ここは曲名の幅を測って渡し、返ってきた基線に書くだけ。座標は 540×675 の画布の単位。
// =============================================================================

private const val LEFT = 28f
private const val RIGHT = 512f
private const val WIDTH = RIGHT - LEFT
private const val CANVAS_WIDTH = 540f

/** 画布に基線の高さで文字を置く筆。書く物を先に全部並べておき、描くときは並べた物を置くだけにする。 */
private class YearCardPen(private val measurer: TextMeasurer, private val density: Float) {
    private val marks = mutableListOf<DrawScope.() -> Unit>()

    private fun layout(string: String, size: Float, weight: FontWeight, color: Color = Color.Unspecified): TextLayoutResult =
        measurer.measure(string, TextStyle(fontSize = size.sp, fontWeight = weight, color = color), softWrap = false, maxLines = 1)

    private fun TextLayoutResult.units(): Float = (getLineRight(0) - getLineLeft(0)) / density

    fun width(string: String, size: Float, weight: FontWeight = FontWeight.Bold): Float = layout(string, size, weight).units()

    /** 文字を置き、使った幅を返す。[maxWidth] を超えるなら [minScale] まで縮め、それでも入らなければ末尾を省く。 */
    fun text(
        string: String,
        x: Float,
        y: Float,
        size: Float,
        weight: FontWeight = FontWeight.Bold,
        color: Color = YearShareInk.ink,
        trailing: Boolean = false,
        maxWidth: Float = Float.MAX_VALUE,
        minScale: Float = 0.86f
    ): Float {
        var shown = string
        var fontSize = size
        var used = width(shown, fontSize, weight)
        if (used > maxWidth) {
            fontSize *= maxOf(minScale, maxWidth / used)
            used = width(shown, fontSize, weight)
        }
        if (used > maxWidth + 0.5f) {
            var kept = string.take((string.length * maxWidth / used).toInt() + 2)
            do {
                kept = kept.dropLast(1)
                shown = kept.trim() + "…"
                used = width(shown, fontSize, weight)
            } while (used > maxWidth && kept.isNotEmpty())
        }
        val text = layout(shown, fontSize, weight, color)
        val left = if (trailing) x - used else x
        val at = Offset(left * density, y * density - text.firstBaseline)
        marks.add { drawText(text, topLeft = at) }
        return used
    }

    fun fill(x: Float, y: Float, width: Float, height: Float, color: Color) {
        val at = Offset(x * density, y * density)
        val size = Size(width.coerceAtLeast(0f) * density, height * density)
        marks.add { drawRect(color, topLeft = at, size = size) }
    }

    fun box(x: Float, y: Float, width: Float, height: Float, color: Color) {
        val at = Offset(x * density, y * density)
        val size = Size(width * density, height * density)
        marks.add { drawRoundRect(color, topLeft = at, size = size, cornerRadius = CornerRadius(2f * density), style = Stroke(0.8f * density)) }
    }

    fun draw(scope: DrawScope) = marks.forEach { scope.it() }

    /** 上の帯 (その年に参加したブランドの色)。 */
    fun band(report: YearReport, assets: YearReportShareAssets) {
        val colors = report.brandIds.map { assets.brandColor(it) }.ifEmpty { listOf(YearShareInk.ink) }
        val each = CANVAS_WIDTH / colors.size
        colors.forEachIndexed { i, color -> fill(i * each, 0f, each + 1f, 10f, color) }
    }

    /** 題と、右に大きな数。下に墨の線。 */
    fun head(card: YearShareCard) {
        val unit = text(card.unit, RIGHT, 53f, 13f, color = YearShareInk.sub, trailing = true)
        val count = text(card.value, RIGHT - unit - 4f, 54f, 36f, FontWeight.ExtraBold, trailing = true)
        text(card.title, LEFT, 54f, 30f, FontWeight.ExtraBold, maxWidth = WIDTH - unit - count - 18f, minScale = 0.5f)
        fill(LEFT, 68f, WIDTH, 2f, YearShareInk.ink)
    }

    /** 下の帯 (アプリ名とハッシュタグ)。 */
    fun footer(trailing: String) {
        fill(0f, 638f, CANVAS_WIDTH, 37f, YearShareInk.ink)
        val app = text("アイドルライブDB", LEFT, 661f, 15f, FontWeight.ExtraBold, YearShareInk.paper)
        text(trailing, RIGHT, 660.5f, 12.5f, color = YearShareInk.footerSub, trailing = true, maxWidth = WIDTH - app - 16f)
    }
}

/** 画布 1 枚 (紙の地に描く)。 */
@Composable
private fun YearCardCanvas(label: String, key: YearReport, modifier: Modifier, write: YearCardPen.() -> Unit) {
    val measurer = rememberTextMeasurer(cacheSize = 0)
    val density = LocalDensity.current.density
    val pen = remember(key, density) { YearCardPen(measurer, density).apply(write) }
    val size = ShareCardRatio.PORTRAIT.size
    Canvas(
        modifier
            .size(size.widthUnits.dp, size.heightUnits.dp)
            .background(YearShareInk.paper)
            .semantics { contentDescription = label }
    ) { pen.draw(this) }
}

// MARK: - 「〈年〉 年のぜんぶ」

/** 1 年を 1 枚にまとめた画像。公演は省かずに並べ、残りを初披露と久しぶりの曲で埋める。 */
@Composable
fun YearOverviewCard(report: YearReport, assets: YearReportShareAssets, modifier: Modifier = Modifier) {
    YearCardCanvas(report.detailTitle, report, modifier) {
        band(report, assets)
        overviewHead(report)
        overviewRows(report, assets)
        overviewSongs(report, assets)
        footer(report.hashtag)
    }
}

private fun YearCardPen.overviewHead(report: YearReport) {
    var room = WIDTH
    report.name?.let {
        room -= text(it, RIGHT, 57f, 15f, color = YearShareInk.sub, trailing = true, maxWidth = 160f) + 14f
    }
    text(report.detailTitle, LEFT, 58f, 36f, FontWeight.ExtraBold, maxWidth = room, minScale = 0.5f)

    // 数。長い言語では全体を縮める。
    fun line(scale: Float, draws: Boolean): Float {
        var x = LEFT
        fun put(string: String, size: Float, weight: FontWeight, color: Color, gap: Float) {
            val scaled = size * scale
            x += (if (draws) text(string, x, 92f, scaled, weight, color) else width(string, scaled, weight)) + gap * scale
        }
        report.overview.figures.forEach { figure ->
            figure.label?.let { put(it, 12f, FontWeight.Bold, YearShareInk.sub, 4f) }
            put(figure.value, 24f, FontWeight.ExtraBold, YearShareInk.ink, 2f)
            put(figure.unit, 12f, FontWeight.Bold, YearShareInk.sub, 15f)
        }
        return x - LEFT - 15f * scale
    }
    val used = line(scale = 1f, draws = false)
    line(scale = minOf(1f, WIDTH / maxOf(used, 1f)), draws = true)
    fill(LEFT, 104f, WIDTH, 2f, YearShareInk.ink)
}

private fun YearCardPen.overviewRows(report: YearReport, assets: YearReportShareAssets) {
    val layout = report.overview.layout
    val columns = layout.columns.toInt()
    val perColumn = layout.rowsPerColumn.toInt()
    if (columns == 0 || perColumn == 0) return
    val gap = 18f
    val columnWidth = (WIDTH - gap * (columns - 1)) / columns
    val height = layout.rowHeight.toFloat()
    report.overview.rows.forEachIndexed { i, row ->
        overviewRow(report, assets, row, LEFT + (i / perColumn) * (columnWidth + gap), 106f + (i % perColumn) * height, columnWidth)
    }
}

private fun YearCardPen.overviewRow(
    report: YearReport, assets: YearReportShareAssets, row: YearOverviewRow, x: Float, y: Float, rowWidth: Float
) {
    val layout = report.overview.layout
    val height = layout.rowHeight.toFloat()
    val font = layout.rowFont.toFloat()
    val venue = row.venue.takeIf { layout.showsVenue }
    val base = y + height / 2 + font * 0.36f - if (venue == null) 0f else font * 0.62f
    val dateWidth = if (layout.columns == 1u) 62f else 50f
    text(row.dateLabel, x, base, font * 0.86f, color = YearShareInk.sub, maxWidth = dateWidth - 5f, minScale = 0.6f)
    fill(x + dateWidth, y + height * 0.2f, 3.5f, height * 0.6f, assets.brandColor(row.brandId))

    var right = x + rowWidth
    row.streamLabel?.let { stream ->
        val size = font * 0.72f
        val w = width(stream, size)
        box(right - w - 6f, base - font * 0.82f, w + 6f, font * 1.02f, YearShareInk.sub)
        text(stream, right - w - 3f, base - font * 0.08f, size, color = YearShareInk.sub)
        right -= w + 11f
    }
    row.dayLabel?.takeIf { layout.showsDay }?.let { day ->
        right -= text(day, right, base, font * 0.8f, color = YearShareInk.sub, trailing = true) + 7f
    }
    val titleX = x + dateWidth + 9f
    text(row.title, titleX, base, font, maxWidth = right - titleX)
    if (venue != null) {
        text(venue, titleX, base + font * 1.25f, font * 0.76f, FontWeight.Normal, YearShareInk.sub, maxWidth = x + rowWidth - titleX)
    }
    fill(x, y + height - 0.6f, rowWidth, 0.6f, YearShareInk.rule)
}

private fun YearCardPen.overviewSongs(report: YearReport, assets: YearReportShareAssets) {
    val overview = report.overview
    val size = overview.layout.songFont.toFloat()
    val collectedSize = 13f
    val sections = yearOverviewSections(
        layout = overview.layout,
        debutWidths = overview.debuts.map { width(it.title, size).toDouble() },
        debutOrder = overview.debutOrder,
        comebacks = overview.comebacks.size.toUInt(),
        collectedWidths = overview.collected.map { width(it.title, collectedSize).toDouble() }
    )
    sections.debutY?.let { y ->
        overviewHeading(overview.debutTitle, overview.debuts.size, overview.songUnit, y.toFloat())
        overviewFlow(overview.debuts, sections.debutLines, size, assets)
    }
    sections.comebackY?.let { y ->
        overviewHeading(overview.comebackTitle, null, overview.songUnit, y.toFloat())
        overview.comebacks.forEachIndexed { i, song ->
            val base = y.toFloat() + 25f + i * 22f
            fill(LEFT, base - 11.5f, 3.5f, 13.5f, assets.brandColor(song.brandId))
            val note = text(song.note.orEmpty(), RIGHT, base, 15.5f, FontWeight.ExtraBold, trailing = true)
            text(song.title, LEFT + 9f, base, 15f, maxWidth = WIDTH - note - 24f)
        }
    }
    sections.collectedY?.let { y ->
        overviewHeading(report.collectedTitle, report.collectedSongCount.toInt(), overview.songUnit, y.toFloat())
        overviewFlow(overview.collected, sections.collectedLines, collectedSize, assets)
    }
}

private fun YearCardPen.overviewHeading(title: String, count: Int?, unit: String, y: Float) {
    var room = WIDTH
    if (count != null) {
        val unitWidth = text(unit, RIGHT, y, 11f, color = YearShareInk.sub, trailing = true)
        val number = text("$count", RIGHT - unitWidth - 3f, y, 21f, FontWeight.ExtraBold, trailing = true)
        room -= unitWidth + number + 14f
    }
    text(title, LEFT, y, 16f, FontWeight.ExtraBold, maxWidth = room, minScale = 0.6f)
}

/** 曲名をブランドの色の印つきで並べる。 */
private fun YearCardPen.overviewFlow(
    songs: List<YearOverviewSong>, lines: List<YearSongLine>, size: Float, assets: YearReportShareAssets
) {
    lines.forEach { line ->
        val y = line.y.toFloat()
        var x = LEFT
        line.songs.forEach { index ->
            val song = songs[index.toInt()]
            fill(x, y - size * 0.82f, 3f, size * 0.95f, assets.brandColor(song.brandId))
            x += text(song.title, x + 6.5f, y, size, maxWidth = WIDTH - 9f, minScale = 1f) + 18f
        }
    }
}

/** 名前とハッシュタグ (題に名前の無い画像の下の帯)。 */
private fun signature(report: YearReport) = listOfNotNull(report.name, report.hashtag).joinToString("  ")

// MARK: - 「はじめて回収した曲」「初披露を生で見た曲」

/** 曲名の幅を測る文字の大きさ (大きさに比べた幅にして渡す)。 */
private const val MEASURING_SIZE = 10f

/** 曲の名前を公演ごとに全部並べた画像。曲が多い年は文字を小さくして入れる。 */
@Composable
fun YearSongNamesCard(
    report: YearReport,
    card: YearShareCard,
    groups: List<YearReportCollectedGroup>,
    assets: YearReportShareAssets,
    modifier: Modifier = Modifier
) {
    YearCardCanvas(card.title, report, modifier) {
        band(report, assets)
        head(card)
        songNames(groups, assets)
        footer(signature(report))
    }
}

private fun YearCardPen.songNames(groups: List<YearReportCollectedGroup>, assets: YearReportShareAssets) {
    fun place(size: Float) = yearCollectedLayout(
        songCounts = groups.map { it.songs.size.toUInt() },
        unitWidths = groups.flatMap { it.songs }.map { (width(it.title, size) / size).toDouble() }
    )
    // 小さい文字ほど字の間が広がる書体があるので、決まった大きさで測り直してもう一度割り付ける。
    val layout = place(place(MEASURING_SIZE).font.toFloat())
    val font = layout.font.toFloat()
    groups.zip(layout.groups).forEach { (group, placed) ->
        val headingSize = font * 0.95f
        val headingY = placed.headingY.toFloat()
        val titleX = LEFT + text(group.dateLabel, LEFT, headingY, headingSize, FontWeight.ExtraBold) + 5f
        val title = text(group.title, titleX, headingY, headingSize, FontWeight.ExtraBold, maxWidth = WIDTH * 0.62f, minScale = 1f)
        val lineX = titleX + title + 7f
        fill(lineX, headingY - headingSize * 0.34f, RIGHT - lineX, 0.7f, YearShareInk.leader)
        placed.lines.forEach { line ->
            val y = line.y.toFloat()
            var x = LEFT
            line.songs.forEach { index ->
                val song = group.songs[index.toInt()]
                fill(x, y - font * 0.82f, font * 0.22f, font * 0.95f, assets.brandColor(song.brandId))
                x += text(song.title, x + font * 0.5f, y, font, maxWidth = WIDTH - font * 0.62f, minScale = 1f) + font * 1.22f
            }
        }
    }
}

// MARK: - 「久しぶりに歌われた曲」

/** 1 曲の行の高さ (9 曲で下の帯の上まで埋まる)。 */
private const val COMEBACK_ROW = 61.7f

/** 間隔の長い順に並べた画像 (載せる曲はコアの `comebackCardSongs`)。 */
@Composable
fun YearComebackCard(report: YearReport, card: YearShareCard, assets: YearReportShareAssets, modifier: Modifier = Modifier) {
    YearCardCanvas(card.title, report, modifier) {
        band(report, assets)
        head(card)
        val songs = report.comebackCardSongs
        songs.forEachIndexed { i, song -> comebackRow(song, 74f + i * COMEBACK_ROW, isLast = i == songs.lastIndex, assets) }
        footer(signature(report))
    }
}

private fun YearCardPen.comebackRow(song: YearReportComeback, y: Float, isLast: Boolean, assets: YearReportShareAssets) {
    val base = y + 29f
    val textX = LEFT + 13f
    fill(LEFT, y + 11f, 4f, COMEBACK_ROW - 20f, assets.brandColor(song.brandId))
    val since = text(song.sinceLabel, RIGHT, base, 20f, FontWeight.ExtraBold, trailing = true)
    text(song.title, textX, base, 18f, maxWidth = WIDTH - 13f - since - 14f)
    val previous = text(song.previousLabel, textX, base + 18f, 12.5f, color = YearShareInk.sub)
    text(
        song.showLabel, RIGHT, base + 18f, 12.5f, color = YearShareInk.sub, trailing = true,
        maxWidth = WIDTH - 13f - previous - 14f
    )
    if (!isLast) fill(LEFT, y + COMEBACK_ROW - 0.5f, WIDTH, 0.6f, YearShareInk.rule)
}
