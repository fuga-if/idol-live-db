package com.fugaif.imaslivedb.ui.share

import android.content.Context
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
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
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.fugaif.imaslivedb.data.image.GalleryKind
import com.fugaif.imaslivedb.data.producercard.ProducerCardFiles
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.ui.designsystem.ImasJapanTileMap
import com.fugaif.imaslivedb.ui.designsystem.ImasPerforation
import com.fugaif.imaslivedb.ui.designsystem.ImasTicketShape
import com.fugaif.imaslivedb.ui.theme.BrandColors
import com.fugaif.imaslivedb.ui.theme.hexToColor
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.withContext
import uniffi.imas_core.YearReport
import uniffi.imas_core.YearReportIdol
import uniffi.imas_core.YearShareCard
import uniffi.imas_core.YearShareCardKind

// =============================================================================
// P 活動報告の SNS に貼る画像 (1 枚に 1 テーマ、4:5 = 1080×1350px)。iOS `YearReportShareCard.swift` の移植。
//
// 暗い地に紙のチケット。上にその年に参加したブランドの色の帯、見出しと大きな数の下に左右の切り欠きと
// 点線、その下に短い一覧。地の下に「♪ #アイドルライブDB / IDOL LIVE DATABASE」。
// 見出し・数・行はコア (`yearReport` の `shareCards` と各一覧)。ここは並べるだけ。
//
// 焼き込む固定キャンバスなので、色は固定色・文字は固定 sp (1 単位 = iOS の 1pt)。画像は読み込み済みの
// ImageBitmap を [YearReportShareAssets] で渡す (カードの中で読み込まない)。グラデ・ぼかし・光りものは使わない。
// =============================================================================

/** 画像に焼く絵と色 (表示の前に読み込んでおく)。 */
class YearReportShareAssets(
    /** ブランド id → 色。 */
    val brandColors: Map<String, Color> = emptyMap(),
    /** 曲 id → ジャケット。 */
    val artworks: Map<String, ImageBitmap> = emptyMap(),
    /** アイドル id → 設定した写真。 */
    val idolPhotos: Map<String, ImageBitmap> = emptyMap()
) {
    fun brandColor(id: String?): Color = id?.let { brandColors[it] } ?: YearShareInk.sub

    companion object {
        /** 画像に要る絵を読む (ジャケットと写真。焼き込みは読み込みを待たないので ImageBitmap にしておく)。 */
        suspend fun load(context: Context, report: YearReport): YearReportShareAssets {
            val brandIds = buildSet {
                addAll(report.brandIds)
                report.songs.forEach { it.brandId?.let(::add) }
                report.glowstickSongs.forEach { it.brandId?.let(::add) }
                report.cardShows.forEach { it.brandId?.let(::add) }
                report.idols.forEach { it.brandId?.let(::add) }
                report.collectedSongs.forEach { it.brandId?.let(::add) }
                report.showRows.forEach { it.brandId?.let(::add) }
            }
            val colors = brandIds.mapNotNull { id -> BrandColors.hex(id)?.let { id to hexToColor(it) } }.toMap()
            val jackets = report.collectedJackets.map { it.songId to it.artworkUrl } +
                listOfNotNull(report.topSong?.let { it.songId to it.artworkUrl })
            val artworks = coroutineScope {
                jackets.map { (id, url) -> async { ShareCardArtwork.load(context, url)?.let { id to it } } }
                    .awaitAll().filterNotNull().toMap()
            }
            // 写真を焼くのは画像に載る 1 位と 2 位から下だけ。
            val store = AppModule.from(context).customImageStore
            val photos = withContext(Dispatchers.IO) {
                (report.idols.take(1) + report.idolRunnersUp).mapNotNull { idol ->
                    store.primaryImageFile(idol.idolId, GalleryKind.IDOL)
                        ?.let { ProducerCardFiles.decodeBounded(it, maxPixels = 600) }
                        ?.let { idol.idolId to it.asImageBitmap() }
                }.toMap()
            }
            return YearReportShareAssets(colors, artworks, photos)
        }
    }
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
    val isRanking = card.kind == YearShareCardKind.SONGS || card.kind == YearShareCardKind.IDOLS
    // 見出しの下から切り取り線までの高さ。
    val heroHeight = if (isRanking) 165 else 120
    // 紙の上端から切り取り線まで (帯・頭・見出し・数の高さの合計に揃える)。
    val cutFromTop = if (isRanking) 320 else 250
    val inset = 24.dp

    YearShareTicket(
        brandColors = report.brandIds.map { assets.brandColor(it) },
        cut = cutFromTop.dp,
        size = size,
        modifier = modifier
    ) {
        Box(Modifier.fillMaxSize().padding(horizontal = inset)) {
            Column(Modifier.padding(top = 26.dp)) {
                Header(report)
                Text(
                    card.title, fontSize = 32.sp, fontWeight = FontWeight.ExtraBold, color = YearShareInk.ink,
                    maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.padding(top = 14.dp)
                )
                Box(Modifier.padding(top = 16.dp).fillMaxWidth().height(heroHeight.dp)) {
                    Hero(report, card, assets)
                }
            }
            // 一覧は切り取り線の下から (帯の 8 を引いた位置)。
            Box(Modifier.padding(top = (cutFromTop - 8 + 18).dp)) {
                ListBody(report, card, assets, size, inset)
            }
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

// MARK: 大きな数 / 1 位

@Composable
private fun Hero(report: YearReport, card: YearShareCard, assets: YearReportShareAssets) {
    when (card.kind) {
        YearShareCardKind.SONGS -> report.topSong?.let { song ->
            RankHero(card, song.title, isOshi = false) { Jacket(assets, song.songId, song.title, 165.dp) }
        }
        YearShareCardKind.IDOLS -> report.idols.firstOrNull()?.let { idol ->
            RankHero(card, idol.name, isOshi = idol.isOshi) { IdolVisual(assets, idol, 165.dp, square = true) }
        }
        else -> BigNumber(card, if (card.value.length >= 6) 92 else 104)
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

@Composable
private fun RankHero(card: YearShareCard, name: String, isOshi: Boolean, visual: @Composable () -> Unit) {
    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(18.dp), verticalAlignment = Alignment.CenterVertically) {
        visual()
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                Text(
                    L10n.Events.shareRankFirst.resolve(), fontSize = 12.sp, fontWeight = FontWeight.ExtraBold, color = YearShareInk.paper,
                    modifier = Modifier
                        .background(YearShareInk.ink, RoundedCornerShape(2.dp))
                        .padding(horizontal = 8.dp, vertical = 3.dp)
                )
                if (isOshi) {
                    Text(
                        L10n.ProducerCard.oshi.resolve(), fontSize = 11.sp, fontWeight = FontWeight.ExtraBold, color = YearShareInk.ink,
                        modifier = Modifier
                            .border(1.2.dp, YearShareInk.ink, RoundedCornerShape(2.dp))
                            .padding(horizontal = 6.dp, vertical = 2.dp)
                    )
                }
            }
            Text(
                name, fontSize = 28.sp, fontWeight = FontWeight.ExtraBold, color = YearShareInk.ink,
                maxLines = 2, overflow = TextOverflow.Ellipsis, lineHeight = 32.sp
            )
            Row(horizontalArrangement = Arrangement.spacedBy(3.dp)) {
                Text(card.value, fontSize = 46.sp, fontWeight = FontWeight.Black, color = YearShareInk.ink, modifier = Modifier.alignByBaseline())
                Text(card.unit, fontSize = 14.sp, color = YearShareInk.sub, modifier = Modifier.alignByBaseline())
            }
        }
    }
}

// MARK: 下の一覧

private sealed interface Lead {
    data class Rank(val rank: UInt) : Lead
    data class Date(val label: String) : Lead
}

private data class ListRow(
    val lead: Lead?,
    val bar: Color?,
    val title: String,
    val count: UInt?,
    val trailing: String? = null
)

@Composable
private fun ListBody(report: YearReport, card: YearShareCard, assets: YearReportShareAssets, size: ShareCardSize, inset: Dp) {
    when (card.kind) {
        YearShareCardKind.SHOWS -> Rows(
            report.recentShowRows.map { ListRow(Lead.Date(it.dateLabel), assets.brandColor(it.brandId), it.title, null) },
            height = 35.dp, titleSize = 14.5f
        )
        YearShareCardKind.SONGS -> Rows(
            report.songRunnersUp.map { ListRow(Lead.Rank(it.rank), assets.brandColor(it.brandId), it.title, it.count) },
            height = 44.dp, titleSize = 16f
        )
        YearShareCardKind.IDOLS -> Column(Modifier.fillMaxWidth()) {
            report.idolRunnersUp.forEachIndexed { i, idol ->
                Box(Modifier.fillMaxWidth().height(44.dp)) {
                    Row(Modifier.fillMaxSize(), horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
                        RankText(idol.rank)
                        IdolVisual(assets, idol, 24.dp, square = false)
                        Text(idol.name, fontSize = 16.sp, color = YearShareInk.ink, maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f))
                        CountText(idol.count)
                    }
                    if (i < report.idolRunnersUp.size - 1) RuleLine(Modifier.align(Alignment.BottomCenter))
                }
            }
        }
        YearShareCardKind.COLLECTED -> JacketGrid(report, assets, size, inset)
        YearShareCardKind.MONEY -> {
            val lines = report.expenses
            Rows(
                lines.map { ListRow(null, null, it.label, null, trailing = it.amountLabel) },
                height = if (lines.size > 5) (300f / lines.size).dp else 53.dp, titleSize = 16f
            )
        }
        YearShareCardKind.TRAVEL -> TileMap(report)
        YearShareCardKind.GLOWSTICKS -> Rows(
            report.glowstickCardSongs.map { ListRow(Lead.Rank(it.rank), YearShareInk.uo, it.title, it.count) },
            height = 53.dp, titleSize = 16f
        )
        YearShareCardKind.CARDS -> Rows(
            report.cardShowsCard.map { ListRow(null, null, it.title, it.count) },
            height = 53.dp, titleSize = 16f
        )
    }
}

@Composable
private fun Rows(rows: List<ListRow>, height: Dp, titleSize: Float) {
    Column(Modifier.fillMaxWidth()) {
        rows.forEachIndexed { i, row ->
            Box(Modifier.fillMaxWidth().height(height)) {
                Row(Modifier.fillMaxSize(), horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
                    when (val lead = row.lead) {
                        is Lead.Rank -> RankText(lead.rank)
                        is Lead.Date -> Text(
                            lead.label, fontSize = 13.sp, fontWeight = FontWeight.SemiBold, fontFamily = Mono,
                            color = YearShareInk.sub, maxLines = 1, softWrap = false, modifier = Modifier.width(66.dp)
                        )
                        null -> Unit
                    }
                    row.bar?.let { Box(Modifier.width(3.5.dp).height(16.dp).background(it)) }
                    Text(row.title, fontSize = titleSize.sp, color = YearShareInk.ink, maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f))
                    row.count?.let { CountText(it) }
                    row.trailing?.let {
                        Text(it, fontSize = 18.sp, fontWeight = FontWeight.Black, color = YearShareInk.ink, maxLines = 1)
                    }
                }
                if (i < rows.size - 1) RuleLine(Modifier.align(Alignment.BottomCenter))
            }
        }
    }
}

@Composable
private fun RuleLine(modifier: Modifier = Modifier) {
    Box(modifier.fillMaxWidth().height(0.75.dp).background(YearShareInk.rule))
}

@Composable
private fun RankText(rank: UInt) {
    Text(
        "$rank", fontSize = 18.sp, fontWeight = FontWeight.ExtraBold, color = YearShareInk.sub,
        textAlign = TextAlign.End, maxLines = 1, modifier = Modifier.width(26.dp)
    )
}

@Composable
private fun CountText(count: UInt) {
    Text("$count", fontSize = 18.sp, fontWeight = FontWeight.Black, color = YearShareInk.ink)
}

// MARK: 絵

@Composable
private fun Jacket(assets: YearReportShareAssets, songId: String, title: String, side: Dp) {
    val shape = RoundedCornerShape(if (side > 100.dp) 4.dp else 2.dp)
    val image = assets.artworks[songId]
    Box(Modifier.size(side).clip(shape), contentAlignment = Alignment.Center) {
        if (image != null) {
            Image(image, contentDescription = null, contentScale = ContentScale.Crop, modifier = Modifier.fillMaxSize())
        } else {
            Box(Modifier.fillMaxSize().background(YearShareInk.tile), contentAlignment = Alignment.Center) {
                Text(
                    title, fontSize = maxOf(9f, side.value * 0.09f).sp, fontWeight = FontWeight.Bold, color = YearShareInk.sub,
                    textAlign = TextAlign.Center, maxLines = 3, overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.padding(side * 0.08f)
                )
            }
        }
    }
}

/** アイドルの写真 (設定していれば)。無ければ判子 (紙の白の丸に担当色の輪と短い名前)。 */
@Composable
private fun IdolVisual(assets: YearReportShareAssets, idol: YearReportIdol, side: Dp, square: Boolean) {
    val color = (idol.color ?: BrandColors.hex(idol.brandId))?.let { hexToColor(it) } ?: YearShareInk.sub
    val photo = assets.idolPhotos[idol.idolId]
    if (photo != null) {
        Image(
            photo, contentDescription = null, contentScale = ContentScale.Crop, alignment = Alignment.TopCenter,
            modifier = Modifier.size(side).clip(if (square) RoundedCornerShape(4.dp) else CircleShape)
        )
    } else {
        val ring = maxOf(1.25f, side.value * 0.022f).dp
        Box(
            Modifier.size(side).background(Color.White, CircleShape).border(ring, color, CircleShape),
            contentAlignment = Alignment.Center
        ) {
            if (idol.isOshi && square) {
                Box(Modifier.fillMaxSize().padding(ring * 3).border(ring, color, CircleShape))
            }
            val chars = idol.shortName.length
            val scale = when {
                chars >= 5 -> 0.6f
                chars == 4 -> 0.75f
                chars == 3 -> 0.9f
                else -> 1f
            }
            Text(
                idol.shortName, fontSize = (side.value * 0.3f * scale).sp, fontWeight = FontWeight.Bold, color = color,
                maxLines = 1, softWrap = false, modifier = Modifier.padding(horizontal = side * 0.12f)
            )
        }
    }
}

@Composable
private fun JacketGrid(report: YearReport, assets: YearReportShareAssets, size: ShareCardSize, inset: Dp) {
    val columns = 5
    val gap = 9.dp
    val side = (size.widthUnits.dp - 28.dp * 2 - inset * 2 - gap * (columns - 1)) / columns
    Column(verticalArrangement = Arrangement.spacedBy(gap)) {
        report.collectedJackets.chunked(columns).forEach { rowItems ->
            Row(horizontalArrangement = Arrangement.spacedBy(gap)) {
                rowItems.forEach { Jacket(assets, it.songId, it.title, side) }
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
