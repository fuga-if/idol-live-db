package com.fugaif.imaslivedb.ui.producercard

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.fugaif.imaslivedb.ui.designsystem.ImasAvatar
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbar
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbarKind
import com.fugaif.imaslivedb.ui.designsystem.ImasYearLedgerHeading
import com.fugaif.imaslivedb.ui.designsystem.ImasYearLedgerLead
import com.fugaif.imaslivedb.ui.designsystem.ImasYearLedgerRow
import com.fugaif.imaslivedb.ui.designsystem.ImasYearLedgerSheet
import com.fugaif.imaslivedb.ui.share.YearReportShareAssets
import com.fugaif.imaslivedb.ui.share.YearShareInk
import com.fugaif.imaslivedb.ui.theme.ImasAlwaysDark
import com.fugaif.imaslivedb.ui.theme.DS
import uniffi.imas_core.YearDetailKind
import uniffi.imas_core.YearReport

/**
 * 「〈年〉 年のぜんぶ」。1 年の記録を省かずに縦に並べる (公演全件・参加した公演で歌われた曲・現地の公演で歌ったアイドル・
 * 使った金額の内訳・会場ごとの回数・UO の曲順位・交換した名刺・はじめて回収した曲の全曲名)。
 * iOS `YearReportDetailView` の移植。節と並びはコア (`yearReport` の `detailSections` と各一覧)、
 * 部品は DS (`ImasYearLedger*`)。
 */
@Composable
fun YearReportDetailScreen(report: YearReport, assets: YearReportShareAssets, onDismiss: () -> Unit) {
    Dialog(
        onDismissRequest = onDismiss,
        properties = DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false)
    ) {
        ImasAlwaysDark {
            Column(Modifier.fillMaxSize().background(DS.board).statusBarsPadding().navigationBarsPadding()) {
                ImasSheetToolbar(ImasSheetToolbarKind.Read(onClose = onDismiss), title = report.detailTitle)
                Column(
                    Modifier
                        .fillMaxSize()
                        .verticalScroll(rememberScrollState())
                        .padding(DS.Space.screen)
                ) {
                    ImasYearLedgerSheet(
                        imprint = report.imprint,
                        name = report.name,
                        title = report.detailTitle,
                        bandColors = report.brandIds.map { assets.brandColor(it) }
                    ) {
                        report.detailSections.forEachIndexed { i, section ->
                            ImasYearLedgerHeading(section.title, section.value, section.unit, isFirst = i == 0)
                            Rows(report, assets, section.kind)
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun Rows(report: YearReport, assets: YearReportShareAssets, kind: YearDetailKind) {
    when (kind) {
        YearDetailKind.SHOWS -> report.showRows.forEach { show ->
            ImasYearLedgerRow(
                title = show.title, lead = ImasYearLedgerLead.Date(show.dateLabel),
                bar = assets.brandColor(show.brandId),
                note = listOfNotNull(show.venue, show.streamLabel).joinToString(" · ").ifEmpty { null }
            )
        }
        YearDetailKind.SONGS -> report.songs.forEach { song ->
            ImasYearLedgerRow(
                title = song.title, lead = ImasYearLedgerLead.Rank(song.rank.toInt()),
                bar = assets.brandColor(song.brandId), trailing = song.countLabel
            )
        }
        YearDetailKind.IDOLS -> report.idols.forEach { idol ->
            ImasYearLedgerRow(
                title = idol.name, lead = ImasYearLedgerLead.Rank(idol.rank.toInt()), trailing = idol.countLabel,
                icon = {
                    ImasAvatar(
                        label = idol.shortName, seed = idol.color, brand = idol.brandId, size = 24.dp,
                        isPick = idol.isOshi, entityId = idol.idolId, reservesPickRing = false
                    )
                }
            )
        }
        YearDetailKind.MONEY -> report.expenses.forEach { line ->
            ImasYearLedgerRow(title = line.label, trailing = line.amountLabel)
        }
        YearDetailKind.VENUES -> report.venues.forEach { venue ->
            ImasYearLedgerRow(
                title = venue.name, lead = ImasYearLedgerLead.Rank(venue.rank.toInt()),
                note = venue.prefecture, trailing = "${venue.count}"
            )
        }
        YearDetailKind.GLOWSTICKS -> report.glowstickSongs.forEach { song ->
            ImasYearLedgerRow(
                title = song.title, lead = ImasYearLedgerLead.Rank(song.rank.toInt()),
                bar = YearShareInk.uo, trailing = "${song.count}"
            )
        }
        YearDetailKind.CARDS -> report.cardShows.forEach { show ->
            ImasYearLedgerRow(
                title = show.title, lead = ImasYearLedgerLead.Rank(show.rank.toInt()),
                bar = assets.brandColor(show.brandId), trailing = "${show.count}"
            )
        }
        YearDetailKind.COLLECTED -> report.collectedSongs.forEach { song ->
            ImasYearLedgerRow(title = song.title, bar = assets.brandColor(song.brandId))
        }
    }
}
