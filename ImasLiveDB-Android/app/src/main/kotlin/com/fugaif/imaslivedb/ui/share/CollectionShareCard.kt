package com.fugaif.imaslivedb.ui.share

import android.content.Context
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextMeasurer
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.unit.dp
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.ui.theme.ImasType
import com.fugaif.imaslivedb.ui.theme.hexToColor
import uniffi.imas_core.CollectionShareLayout
import uniffi.imas_core.UncollectedListRecord
import uniffi.imas_core.collectionShareFonts
import uniffi.imas_core.collectionShareLayout
import java.util.Locale

// =============================================================================
// 回収率と未回収の一覧のシェア画像 (4:5 = 1080×1350px)。
// iOS ImasLiveDB/Views/Share/CollectionShareCard.swift の移植。
//
// CollectionRateCard    回収率: 全体・ブランド別・担当のオリ曲
// UncollectedListCard   未回収の曲名の一覧。1 枚に収まらなければコアが 3 枚まで分ける
//
// 数え方はコア (`collectionDashboard`)、どの曲をどこに置くかもコア (`collectionShareLayout`)。
// ここは文字の幅を測って渡し、返ってきた所に書くだけ。座標は 540×675 の画布の単位。
// =============================================================================

private const val LEFT = 28f
private const val RIGHT = 512f
private const val CANVAS_WIDTH = 540f

/** 見本で決めた紙の白と、棒の地 (P 活動報告の紙より明るい)。 */
private val PAPER = Color(0xFFFFFDF8)
private val TRACK = Color(0xFFECE5D8)

/** 画像に載せる回収率。 */
@Immutable
data class CollectionShareStats(
    val collected: Int,
    val total: Int,
    val performedCollected: Int,
    val performedTotal: Int,
    /** 曲のあるブランド (表示順)。 */
    val brands: List<Line>,
    /** 担当のオリ曲 (先頭 4 人まで)。 */
    val picks: List<Line>,
    /** 配信の参加も数える設定か (題の言い方が変わる)。 */
    val includesStream: Boolean
) {
    @Immutable
    data class Line(val id: String, val name: String, val color: String?, val collected: Int, val total: Int)

    /** 上の帯の色。「その他」は出さない。 */
    val bandColors: List<String?> get() = brands.filter { it.id != "other" }.map { it.color }

    companion object {
        suspend fun load(context: Context): CollectionShareStats {
            val module = AppModule.from(context)
            val idols = module.userMarkRepository.pickedIdols()
            val d = module.statsRepository.fetchCollectionDashboard(
                module.songRepository.fetchCollectedSongIds(), idols.map { it.id }.toSet()
            )
            val progress = d.pickProgress.associateBy { it.idolId }
            return CollectionShareStats(
                collected = d.overallCollected.toInt(),
                total = d.overallTotal.toInt(),
                performedCollected = d.overallPerformedCollected.toInt(),
                performedTotal = d.overallPerformedTotal.toInt(),
                brands = d.brandProgress.filter { it.total > 0u }.map {
                    Line(it.brandId, it.shortName, it.color, it.collected.toInt(), it.total.toInt())
                },
                picks = idols.take(4).map { idol ->
                    val p = progress[idol.id]
                    Line(idol.id, idol.name, idol.color, p?.collected?.toInt() ?: 0, p?.total?.toInt() ?: 0)
                },
                includesStream = module.userMarkRepository.includeStreamInCollection
            )
        }
    }
}

private fun fraction(value: Int, total: Int): Float = if (total > 0) value.toFloat() / total else 0f

private fun percentText(value: Int, total: Int): String = "${Math.round(fraction(value, total) * 100)}%"

private fun lineColor(hex: String?): Color = hex?.let { hexToColor(it) } ?: YearShareInk.ink

/** 画布 1 枚 (紙の地)。上の帯と下の帯、題と右の一言は 2 種類で同じ。 */
@Composable
private fun CollectionCanvas(title: String, note: String, bandColors: List<String?>, key: Any, write: YearCardPen.() -> Unit) {
    val measurer = rememberTextMeasurer(cacheSize = 0)
    val density = LocalDensity.current.density
    val pen = remember(title, note, key, density) {
        YearCardPen(measurer, density).apply {
            val colors = bandColors.map(::lineColor).ifEmpty { listOf(YearShareInk.ink) }
            val each = CANVAS_WIDTH / colors.size
            colors.forEachIndexed { i, color -> fill(i * each, 0f, each + 0.5f, 10f, color) }
            val used = text(note, RIGHT, 56f, 13f, color = YearShareInk.sub, trailing = true, maxWidth = 230f)
            text(title, LEFT, 57f, 27f, FontWeight.ExtraBold, maxWidth = RIGHT - LEFT - used - 14f, minScale = 0.5f)
            write()
            footer("#アイドルライブDB")
        }
    }
    val size = ShareCardRatio.PORTRAIT.size
    Canvas(
        Modifier
            .size(size.widthUnits.dp, size.heightUnits.dp)
            .background(PAPER)
            .semantics { contentDescription = title }
    ) { pen.draw(this) }
}

/** 回収率の 1 枚。[note] は右上の一言 (名前・日付)。 */
@Composable
fun CollectionRateCard(stats: CollectionShareStats, note: String) {
    val title = if (stats.includesStream) L10n.Stats.shareImageHeardAny.resolve() else L10n.Stats.shareImageHeard.resolve()
    val all = L10n.Stats.shareImageAll.resolve()
    val performed = L10n.Stats.shareImagePerformed.resolve()
    val myPick = L10n.Stats.scopeMyPick.resolve()
    val songs = L10n.Stats.unitSongs.resolve()
    CollectionCanvas(title, note, stats.bandColors, stats) {
        val numeral = ImasType.condensedFamily
        fill(LEFT, 70f, RIGHT - LEFT, 2f, YearShareInk.ink)
        val rate = String.format(Locale.US, "%.1f", fraction(stats.collected, stats.total) * 100)
        var x = LEFT + text(rate, LEFT, 168f, 104f, FontWeight.Black, maxWidth = 230f, minScale = 0.5f, family = numeral)
        x += 3f + text("%", x + 3f, 168f, 42f, FontWeight.ExtraBold, family = numeral) + 20f
        fun figure(label: String, value: Int, total: Int, y: Float, tail: String) {
            val at = x + text(label, x, y, 14f, maxWidth = 90f, minScale = 0.6f) + 6f
            val end = at + text("$value/$total", at, y, 20f, FontWeight.ExtraBold, family = numeral) + 7f
            text(tail, end - 3f, y, 13f, maxWidth = RIGHT - end + 3f, minScale = 0.6f)
        }
        figure(all, stats.collected, stats.total, 142f, songs)
        figure(performed, stats.performedCollected, stats.performedTotal, 168f, "$songs（${percentText(stats.performedCollected, stats.performedTotal)}）")

        val rows = stats.brands.size + stats.picks.size + if (stats.picks.isEmpty()) 0f else 1.2f
        val height = minOf(30f, (626f - 190f) / maxOf(1f, rows))
        var y = 190f
        fun bar(line: CollectionShareStats.Line) {
            val base = y + height * 0.66f
            val middle = y + height / 2
            text(line.name, LEFT, base, 14f, maxWidth = 130f, minScale = 0.6f)
            fill(164f, middle - 4.5f, 214f, 9f, TRACK)
            fill(164f, middle - 4.5f, 214f * fraction(line.collected, line.total).coerceAtMost(1f), 9f, lineColor(line.color))
            text("${line.collected}/${line.total}", 460f, base, 17f, FontWeight.ExtraBold, trailing = true, family = numeral)
            text(percentText(line.collected, line.total), RIGHT, base, 15f, color = YearShareInk.sub, trailing = true, family = numeral)
            y += height
        }
        stats.brands.forEach(::bar)
        if (stats.picks.isNotEmpty()) {
            y += height * 0.2f
            text(myPick, LEFT, y + height * 0.66f, 14f, FontWeight.ExtraBold)
            y += height
            stats.picks.forEach(::bar)
        }
    }
}

/** 未回収の一覧の画像の中身。 */
@Immutable
data class UncollectedShareList(val colors: List<String?>, val record: UncollectedListRecord, val layout: CollectionShareLayout) {
    companion object {
        /** 画布 ([YearCardPen]) と同じ書体で曲名の幅を測り、コアに割り付けてもらう。曲が多いので画面のスレッドの外で呼ぶ。 */
        fun measure(measurer: TextMeasurer, density: Float, colors: List<String?>, record: UncollectedListRecord): UncollectedShareList {
            val pen = YearCardPen(measurer, density)
            val widths = collectionShareFonts().map { font ->
                record.performed.map {
                    (pen.width(it.song.title, font.title.toFloat()) + 3f +
                        pen.width("${it.playCount}", font.count.toFloat(), family = ImasType.condensedFamily)).toDouble()
                }
            }
            return UncollectedShareList(colors, record, collectionShareLayout(widths.first(), widths.last()))
        }
    }
}

/** 未回収の一覧の 1 枚。 */
@Composable
fun UncollectedListCard(name: String, list: UncollectedShareList, pageIndex: Int, note: String) {
    val pages = list.layout.pages
    val page = pages[pageIndex]
    val record = list.record
    val corner = if (pages.size > 1) "$note　${pageIndex + 1} / ${pages.size}" else note
    val all = L10n.Stats.shareImageAll.resolve()
    val performed = L10n.Stats.shareImagePerformed.resolve()
    val songs = record.performed.size
    val shown = list.layout.shown.toInt()
    val heading = if (shown == songs) L10n.Stats.shareImageList(count = songs).resolve()
    else L10n.Stats.shareImageListPart(all = songs, shown = shown).resolve()
    CollectionCanvas(L10n.Stats.shareImageUncollected(name = name).resolve(), corner, list.colors, list to pageIndex) {
        val numeral = ImasType.condensedFamily
        var x = LEFT
        fun figure(label: String, value: Int, total: Int) {
            x += text(label, x, 88f, 13f, color = YearShareInk.sub) + 5f
            x += text("$value/$total", x, 88f, 20f, FontWeight.ExtraBold, family = numeral) + 5f
            x += text("（${percentText(value, total)}）", x - 2f, 88f, 13f, color = YearShareInk.sub) + 10f
        }
        figure(all, record.collected.toInt(), record.total.toInt())
        figure(performed, record.performedCollected.toInt(), record.performedTotal.toInt())
        fill(LEFT, 98f, RIGHT - LEFT, 2f, YearShareInk.ink)
        page.headingY?.let {
            text(heading, LEFT, it.toFloat(), 14f, FontWeight.ExtraBold, maxWidth = RIGHT - LEFT)
            fill(LEFT, it.toFloat() + 6f, RIGHT - LEFT, 1f, YearShareInk.rule)
        }
        val font = list.layout.font
        page.items.forEach { item ->
            val row = record.performed[item.index.toInt()]
            val count = "${row.playCount}"
            val countWidth = width(count, font.count.toFloat(), family = numeral)
            val used = text(
                row.song.title, item.x.toFloat(), item.y.toFloat(), font.title.toFloat(),
                maxWidth = item.width.toFloat() - countWidth - 2f, minScale = 0.7f
            )
            text(count, item.x.toFloat() + used + 3f, item.y.toFloat(), font.count.toFloat(), color = YearShareInk.sub, family = numeral)
        }
    }
}
