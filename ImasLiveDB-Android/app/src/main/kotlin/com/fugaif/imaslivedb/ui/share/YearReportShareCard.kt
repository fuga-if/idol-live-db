package com.fugaif.imaslivedb.ui.share

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.fugaif.imaslivedb.ui.designsystem.ImasJapanTileMap
import com.fugaif.imaslivedb.ui.designsystem.ImasPerforation
import com.fugaif.imaslivedb.ui.designsystem.ImasTicketShape
import com.fugaif.imaslivedb.ui.theme.BrandColors
import com.fugaif.imaslivedb.ui.theme.hexToColor
import uniffi.imas_core.YearReport
import uniffi.imas_core.YearShareCard
import uniffi.imas_core.YearShareCardKind

// =============================================================================
// P 活動報告の SNS に貼る画像 (4:5 = 1080×1350px)。iOS `YearReportShareCard.swift` の移植。
//
// 「〈年〉 年のぜんぶ」と曲の 3 枚 (回収・初披露・久しぶり) は、紙いっぱいに公演と曲名を並べる
// (YearReportListCards.kt)。ここにあるのは遠征・折った UO・使った金額の 1 枚: 暗い地に紙のチケット、
// 上にその年に参加したブランドの色の帯、見出しと大きな数の下に切り欠きと点線、その下に短い一覧。
// 見出し・数・行はコア (`yearReport` の `shareCards` と各一覧)。ここは並べるだけ。
//
// 焼き込む固定キャンバスなので、色は固定色・文字は固定 sp (1 単位 = iOS の 1pt)。グラデ・ぼかし・光りものは使わない。
// =============================================================================

/** 画像と「ぜんぶ」の画面に使うブランドの色。 */
class YearReportShareAssets(report: YearReport) {
    /** ブランド id → 色。 */
    private val brandColors: Map<String, Color> = buildSet {
        addAll(report.brandIds)
        report.songs.forEach { it.brandId?.let(::add) }
        report.cardShows.forEach { it.brandId?.let(::add) }
        report.collectedSongs.forEach { it.brandId?.let(::add) }
        report.overview.debuts.forEach { it.brandId?.let(::add) }
        report.comebacks.forEach { it.brandId?.let(::add) }
    }.mapNotNull { id -> BrandColors.hex(id)?.let { id to hexToColor(it) } }.toMap()

    fun brandColor(id: String?): Color = id?.let { brandColors[it] } ?: YearShareInk.sub
}

/** 画像の固定色 (紙・墨・地)。 */
object YearShareInk {
    val ground = ShareInk.nearBlack
    val paper = Color(0xFFF4F0E6)
    val ink = Color(0xFF1B1822)
    val sub = Color(0xFF6B6478)
    val rule = Color(0xFFDFD8CB)
    val dash = Color(0xFFCEC3B0)
    val tile = Color(0xFFDFD7C7)
    val footer = Color(0xFFA7A1B5)

    /** 名前だけの画像の、ライブ名から右へ伸びる線。 */
    val leader = Color(0xFFBDB4A4)

    /** 名前だけの画像の、下の帯の右の文字。 */
    val footerSub = Color(0xFFCFC8D8)

    /** UO の色 (コアのサイリウムの定義と同じ値)。 */
    val uo = Color(0xFFFF6A00)
}

private val Mono = FontFamily.Monospace

/** P 活動報告の画像 1 枚。 */
@Composable
fun YearReportShareCard(
    report: YearReport,
    card: YearShareCard,
    assets: YearReportShareAssets,
    modifier: Modifier = Modifier,
    size: ShareCardSize = ShareCardRatio.PORTRAIT.size
) {
    when (card.kind) {
        YearShareCardKind.OVERVIEW -> YearOverviewCard(report, assets, modifier)
        YearShareCardKind.COLLECTED -> YearSongNamesCard(report, card, report.collectedGroups, assets, modifier)
        YearShareCardKind.DEBUTS -> YearSongNamesCard(report, card, report.debutGroups, assets, modifier)
        YearShareCardKind.COMEBACKS -> YearComebackCard(report, card, assets, modifier)
        YearShareCardKind.TRAVEL, YearShareCardKind.GLOWSTICKS, YearShareCardKind.MONEY ->
            YearNumberCard(report, card, assets, modifier, size)
    }
}

/** 大きな数と短い一覧の 1 枚 (遠征・折った UO・使った金額)。 */
@Composable
private fun YearNumberCard(
    report: YearReport,
    card: YearShareCard,
    assets: YearReportShareAssets,
    modifier: Modifier,
    size: ShareCardSize
) {
    // 紙の上端から切り取り線まで (帯・頭・見出し・数の高さの合計に揃える)。
    val cutFromTop = 250
    YearShareTicket(
        brandColors = report.brandIds.map { assets.brandColor(it) },
        cut = cutFromTop.dp,
        size = size,
        modifier = modifier
    ) {
        Box(Modifier.fillMaxSize().padding(horizontal = 24.dp)) {
            Column(Modifier.padding(top = 26.dp)) {
                Header(report)
                Text(
                    card.title, fontSize = 32.sp, fontWeight = FontWeight.ExtraBold, color = YearShareInk.ink,
                    maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.padding(top = 14.dp)
                )
                Box(Modifier.padding(top = 16.dp).fillMaxWidth().height(120.dp)) {
                    BigNumber(card, if (card.value.length >= 6) 92 else 104)
                }
            }
            // 一覧は切り取り線の下から (帯の 8 を引いた位置)。
            Box(Modifier.padding(top = (cutFromTop - 8 + 18).dp)) { ListBody(report, card) }
        }
    }
}

// MARK: 頭

@Composable
private fun Header(report: YearReport) {
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.Bottom) {
        Text(
            report.imprint, fontSize = 11.sp, fontWeight = FontWeight.Medium, fontFamily = Mono,
            letterSpacing = 2.6.sp, color = YearShareInk.sub
        )
        Box(Modifier.weight(1f))
        report.name?.let {
            Text(
                it, fontSize = 11.sp, fontWeight = FontWeight.SemiBold, letterSpacing = 1.6.sp,
                color = YearShareInk.sub, maxLines = 1, overflow = TextOverflow.Ellipsis,
                modifier = Modifier.padding(start = 8.dp)
            )
        }
    }
}

@Composable
private fun BigNumber(card: YearShareCard, size: Int) {
    Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
        Text(
            card.value, fontSize = size.sp, fontWeight = FontWeight.Black, letterSpacing = (-2).sp,
            color = YearShareInk.ink, maxLines = 1, softWrap = false, modifier = Modifier.alignByBaseline()
        )
        Text(card.unit, fontSize = 18.sp, color = YearShareInk.sub, modifier = Modifier.alignByBaseline())
    }
}

// MARK: 下の一覧

private data class ListRow(val rank: UInt?, val bar: Color?, val title: String, val trailing: String)

@Composable
private fun ListBody(report: YearReport, card: YearShareCard) {
    when (card.kind) {
        YearShareCardKind.GLOWSTICKS -> Rows(
            report.glowstickCardSongs.map { ListRow(it.rank, YearShareInk.uo, it.title, "${it.count}") }, height = 53.dp
        )
        YearShareCardKind.MONEY -> {
            val lines = report.expenses
            Rows(
                lines.map { ListRow(null, null, it.label, it.amountLabel) },
                height = if (lines.size > 5) (300f / lines.size).dp else 53.dp
            )
        }
        YearShareCardKind.TRAVEL -> TileMap(report)
        YearShareCardKind.OVERVIEW, YearShareCardKind.COLLECTED,
        YearShareCardKind.DEBUTS, YearShareCardKind.COMEBACKS -> Unit
    }
}

@Composable
private fun Rows(rows: List<ListRow>, height: Dp) {
    Column(Modifier.fillMaxWidth()) {
        rows.forEachIndexed { i, row ->
            Box(Modifier.fillMaxWidth().height(height)) {
                Row(Modifier.fillMaxSize(), horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
                    row.rank?.let {
                        Text(
                            "$it", fontSize = 18.sp, fontWeight = FontWeight.ExtraBold, color = YearShareInk.sub,
                            textAlign = TextAlign.End, maxLines = 1, modifier = Modifier.width(26.dp)
                        )
                    }
                    row.bar?.let { Box(Modifier.width(3.5.dp).height(16.dp).background(it)) }
                    Text(row.title, fontSize = 16.sp, color = YearShareInk.ink, maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f))
                    Text(row.trailing, fontSize = 18.sp, fontWeight = FontWeight.Black, color = YearShareInk.ink, maxLines = 1)
                }
                if (i < rows.size - 1) {
                    Box(Modifier.align(Alignment.BottomCenter).fillMaxWidth().height(0.75.dp).background(YearShareInk.rule))
                }
            }
        }
    }
}

/** 都道府県の升の地図 (行った所を墨で塗る)。升の位置は [ImasJapanTileMap.tiles]。 */
@Composable
private fun TileMap(report: YearReport) {
    val lit = report.prefectures.map { it.code.toInt() }.toSet()
    val cell = 22.dp
    Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.TopCenter) {
        Box(Modifier.size(cell * 13)) {
            ImasJapanTileMap.tiles.keys.sorted().forEach { code ->
                val (c, r) = ImasJapanTileMap.tiles.getValue(code)
                Box(
                    Modifier
                        .offset(cell * c, cell * r)
                        .size(cell - 2.dp)
                        .background(if (code in lit) YearShareInk.ink else YearShareInk.tile)
                )
            }
        }
    }
}

/** 画像の骨格: 暗い地に紙のチケット (上にブランドの色の帯、[cut] の高さに切り欠きと点線)、下に流入の印字。 */
@Composable
fun YearShareTicket(
    brandColors: List<Color>,
    /** 紙の上端から切り取り線までの高さ。 */
    cut: Dp,
    modifier: Modifier = Modifier,
    size: ShareCardSize = ShareCardRatio.PORTRAIT.size,
    content: @Composable () -> Unit
) {
    val margin = 28.dp
    val footerHeight = 78.dp
    val paperWidth = size.widthUnits.dp - margin * 2
    val paperHeight = size.heightUnits.dp - margin - footerHeight
    val shape = ImasTicketShape(9.dp, ImasTicketShape.Cut.Horizontal(cut), notchRadius = 11.dp)
    Column(
        modifier.size(size.widthUnits.dp, size.heightUnits.dp).background(YearShareInk.ground),
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        Box(
            Modifier
                .padding(top = margin)
                .size(paperWidth, paperHeight)
                .clip(shape)
                .background(YearShareInk.paper)
        ) {
            Column(Modifier.fillMaxSize()) {
                Row(Modifier.fillMaxWidth().height(8.dp)) {
                    if (brandColors.isEmpty()) {
                        Box(Modifier.weight(1f).fillMaxSize().background(YearShareInk.ink))
                    } else {
                        brandColors.forEach { Box(Modifier.weight(1f).fillMaxSize().background(it)) }
                    }
                }
                Box(Modifier.weight(1f).fillMaxWidth()) { content() }
            }
            ImasPerforation(
                Modifier.padding(horizontal = 12.dp).offset(y = cut),
                color = YearShareInk.dash, lineWidth = 1.dp
            )
        }
        Row(
            Modifier.size(paperWidth - 8.dp, footerHeight),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text("♪ #アイドルライブDB", fontSize = 16.sp, fontWeight = FontWeight.Bold, color = YearShareInk.footer)
            Box(Modifier.weight(1f))
            Text(
                "IDOL LIVE DATABASE", fontSize = 10.sp, fontWeight = FontWeight.Medium, fontFamily = Mono,
                letterSpacing = 4.sp, color = YearShareInk.footer
            )
        }
    }
}

/** 焼く倍率。曲名を小さい字で全部並べる 2 枚 (回収・初披露) だけ、広げて読めるよう 4 倍 (2160×2700px)。 */
val YearShareCardKind.imageScale: Float
    get() = if (this == YearShareCardKind.COLLECTED || this == YearShareCardKind.DEBUTS) 4f else SHARE_CARD_SCALE
