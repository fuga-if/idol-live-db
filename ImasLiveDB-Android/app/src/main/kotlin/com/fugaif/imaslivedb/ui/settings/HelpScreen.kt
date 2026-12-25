package com.fugaif.imaslivedb.ui.settings

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.AttachMoney
import androidx.compose.material.icons.filled.BarChart
import androidx.compose.material.icons.filled.Bookmark
import androidx.compose.material.icons.filled.CalendarMonth
import androidx.compose.material.icons.filled.CloudSync
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.filled.FormatListNumbered
import androidx.compose.material.icons.filled.Groups
import androidx.compose.material.icons.filled.Mic
import androidx.compose.material.icons.filled.Palette
import androidx.compose.material.icons.filled.PhotoLibrary
import androidx.compose.material.icons.filled.QueueMusic
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.Sell
import androidx.compose.material.icons.filled.SportsEsports
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import com.fugaif.imaslivedb.i18n.DisplayText
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.ui.designsystem.ImasDisclosureRow
import com.fugaif.imaslivedb.ui.designsystem.ImasFormBackdrop
import com.fugaif.imaslivedb.ui.designsystem.ImasIconTileTone
import com.fugaif.imaslivedb.ui.designsystem.ImasListSection
import com.fugaif.imaslivedb.ui.designsystem.ImasNavRow
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import com.fugaif.imaslivedb.ui.theme.DS

/**
 * ヘルプ (使い方カタログ)。iOS `Views/Help/HelpView.swift` の移植。
 *
 * 文面は iOS の `HelpCatalog.sections` から**機械的に変換**したもので、書き起こしていない。
 * 両 OS で説明が食い違うと「アプリによって出来ることが違う」と読めてしまうため、
 * 文言を片方だけ直さないこと (直すときは両方)。
 *
 * **ただし、実際に出来ることが違う項目はこちらの実装に合わせて書き換える。**
 * 機械変換した初版は「Apple Music に契約していればフル再生 OK」「Sign in with Apple」
 * 「マイページ → 画像インポート」のように、Android に無い機能や違う場所を案内していた。
 * 揃えるべきは文言ではなく「読んだ人が実際にたどり着けること」。
 *
 * アイコンだけは SF Symbol → Material Icons の対応を人が決めている。
 * 色 (tint) は iOS と同じ hex を渡し、`ImasTheme.derive` で両 OS 同じトークンに導出する。
 *
 * iOS は各カテゴリを別画面へ遷移して見せるが、Android は戻る操作が増えるので
 * その場で開閉する形にしている (既存の意図的な差。押し戻さない)。
 */
data class HelpSection(
    val icon: ImageVector,
    /** カテゴリ識別用の装飾テーマ seed (hex)。iOS と同じ値。 */
    val tint: String,
    val title: DisplayText,
    val summary: DisplayText,
    val body: List<HelpItem>
)

data class HelpItem(val label: DisplayText, val detail: DisplayText)

object HelpCatalog {
    val sections: List<HelpSection> = listOf(
    HelpSection(
        icon = Icons.Filled.Mic,
        tint = "#FF2D55",
        title = L10n.Help.liveTitle,
        summary = L10n.Help.liveSummary,
        body = listOf(
            HelpItem(L10n.Help.liveYearsLabel, L10n.Help.liveYearsDetail),
            HelpItem(L10n.Help.liveBrandLabel, L10n.Help.liveBrandDetail),
            HelpItem(L10n.Help.liveKindLabel, L10n.Help.liveKindDetail),
            HelpItem(L10n.Help.liveShowLabel, L10n.Help.liveShowDetail),
            HelpItem(L10n.Help.liveAttendLabel, L10n.Help.liveAttendDetailAndroid),
            HelpItem(L10n.Help.liveCostumeLabel, L10n.Help.liveCostumeDetail),
            HelpItem(L10n.Help.livePredictionLabel, L10n.Help.livePredictionDetail),
        )
    ),
    HelpSection(
        icon = Icons.Filled.FormatListNumbered,
        tint = "#FF6B3D",
        title = L10n.Help.setlistTitle,
        summary = L10n.Help.setlistSummary,
        body = listOf(
            HelpItem(L10n.Help.setlistDensityLabel, L10n.Help.setlistDensityDetailAndroid),
            HelpItem(L10n.Help.setlistIntervalLabel, L10n.Help.setlistIntervalDetail),
            HelpItem(L10n.Help.setlistCollectLabel, L10n.Help.setlistCollectDetail),
            HelpItem(L10n.Help.setlistOriginalLabel, L10n.Help.setlistOriginalDetail),
            HelpItem(L10n.Help.setlistExcludedLabel, L10n.Help.setlistExcludedDetail),
        )
    ),
    HelpSection(
        icon = Icons.Filled.QueueMusic,
        tint = "#5856D6",
        title = L10n.Help.songTitle,
        summary = L10n.Help.songSummary,
        body = listOf(
            HelpItem(L10n.Help.songModeLabel, L10n.Help.songModeDetail),
            HelpItem(L10n.Help.songPreviewLabel, L10n.Help.songPreviewDetail),
            HelpItem(L10n.Help.songHistoryLabel, L10n.Help.songHistoryDetail),
            HelpItem(L10n.Help.songSpotifyLabel, L10n.Help.songSpotifyDetailAndroid),
            HelpItem(L10n.Help.songOriginalLabel, L10n.Help.songOriginalDetail),
            HelpItem(L10n.Help.songCollectedLabel, L10n.Help.songCollectedDetail),
            HelpItem(L10n.Help.songSortLabel, L10n.Help.songSortDetail),
            HelpItem(L10n.Help.songNoteLabel, L10n.Help.songNoteDetail),
            HelpItem(L10n.Help.songKamisabiLabel, L10n.Help.songKamisabiDetail),
        )
    ),
    HelpSection(
        icon = Icons.Filled.Groups,
        tint = "#FF9500",
        title = L10n.Help.idolTitle,
        summary = L10n.Help.idolSummary,
        body = listOf(
            HelpItem(L10n.Help.idolLayoutLabel, L10n.Help.idolLayoutDetail),
            HelpItem(L10n.Help.idolNameLabel, L10n.Help.idolNameDetail),
            HelpItem(L10n.Help.idolAttributeLabel, L10n.Help.idolAttributeDetail),
            HelpItem(L10n.Help.idolShowLabel, L10n.Help.idolShowDetail),
            HelpItem(L10n.Help.idolAliasLabel, L10n.Help.idolAliasDetail),
        )
    ),
    HelpSection(
        icon = Icons.Filled.Bookmark,
        tint = "#FF3B30",
        title = L10n.Help.markTitle,
        summary = L10n.Help.markSummary,
        body = listOf(
            HelpItem(L10n.Mypage.oshiTitle, L10n.Help.markPickDetail),
            HelpItem(L10n.Help.markCollectedLabel, L10n.Help.markCollectedDetail),
            HelpItem(L10n.Help.markAttendedLabel, L10n.Help.markAttendedDetail),
            HelpItem(L10n.Help.markLocalLabel, L10n.Help.markLocalDetailAndroid),
        )
    ),
    HelpSection(
        icon = Icons.Filled.AttachMoney,
        tint = "#16A34A",
        title = L10n.Help.ledgerTitle,
        summary = L10n.Help.ledgerSummary,
        body = listOf(
            HelpItem(L10n.Help.ledgerOpenLabel, L10n.Help.ledgerOpenDetail),
            HelpItem(L10n.Help.ledgerLinkLabel, L10n.Help.ledgerLinkDetail),
            HelpItem(L10n.Help.ledgerTicketLabel, L10n.Help.ledgerTicketDetail),
            HelpItem(L10n.Help.ledgerLocalLabel, L10n.Help.ledgerLocalDetail),
        )
    ),
    HelpSection(
        icon = Icons.Filled.BarChart,
        tint = "#0EA5E9",
        title = L10n.Mypage.masteryTitle,
        summary = L10n.Help.masterySummary,
        body = listOf(
            HelpItem(L10n.Help.masteryOpenLabel, L10n.Help.masteryOpenDetail),
            HelpItem(L10n.Help.masteryStepLabel, L10n.Help.masteryStepDetailAndroid),
            HelpItem(L10n.Help.masteryLevelsLabel, L10n.Help.masteryLevelsDetailAndroid),
        )
    ),
    HelpSection(
        icon = Icons.Filled.Edit,
        tint = "#007AFF",
        title = L10n.Help.editTitle,
        summary = L10n.Help.editSummary,
        body = listOf(
            HelpItem(L10n.Help.editDirectLabel, L10n.Help.editDirectDetail),
            HelpItem(L10n.Help.editSignInLabelAndroid, L10n.Help.editSignInDetailAndroid),
            HelpItem(L10n.Help.editHistoryLabel, L10n.Help.editHistoryDetail),
            HelpItem(L10n.Help.editThanksLabel, L10n.Help.editThanksDetail),
            HelpItem(L10n.Help.editRevertLabel, L10n.Help.editRevertDetail),
            HelpItem(L10n.Help.editContributionLabel, L10n.Help.editContributionDetail),
        )
    ),
    HelpSection(
        icon = Icons.Filled.Sell,
        tint = "#30B0C7",
        title = L10n.Songs.tag,
        summary = L10n.Help.tagSummary,
        body = listOf(
            HelpItem(L10n.Help.tagAddLabel, L10n.Help.tagAddDetail),
            HelpItem(L10n.Help.tagBrowseLabel, L10n.Help.tagBrowseDetail),
            HelpItem(L10n.Help.tagDescriptionLabel, L10n.Help.tagDescriptionDetail),
        )
    ),
    HelpSection(
        icon = Icons.Filled.Palette,
        tint = "#AF52DE",
        title = L10n.Help.penlightTitle,
        summary = L10n.Help.penlightSummary,
        body = listOf(
            HelpItem(L10n.Help.penlightVoteLabel, L10n.Help.penlightVoteDetail),
            HelpItem(L10n.Help.penlightResultLabel, L10n.Help.penlightResultDetail),
            HelpItem(L10n.Help.penlightOnceLabel, L10n.Help.penlightOnceDetail),
        )
    ),
    HelpSection(
        icon = Icons.Filled.SportsEsports,
        tint = "#FF2D55",
        title = L10n.Nav.destinationGames,
        summary = L10n.Help.gameSummaryAndroid,
        body = listOf(
            HelpItem(L10n.Help.gameKindsLabelAndroid, L10n.Help.gameKindsDetailAndroid),
            HelpItem(L10n.Help.gameSetlistLabel, L10n.Help.gameSetlistDetail),
            HelpItem(L10n.Help.gamePointsLabel, L10n.Help.gamePointsDetail),
            HelpItem(L10n.Help.gameIntroLabelAndroid, L10n.Help.gameIntroDetailAndroid),
            HelpItem(L10n.Help.gameLevelLabel, L10n.Help.gameLevelDetailAndroid),
        )
    ),
    HelpSection(
        icon = Icons.Filled.Search,
        tint = "#8E8E93",
        title = L10n.Help.searchTitle,
        summary = L10n.Help.searchSummary,
        body = listOf(
            HelpItem(L10n.Help.searchListLabel, L10n.Help.searchListDetail),
            HelpItem(L10n.Help.searchTargetLabel, L10n.Help.searchTargetDetailAndroid),
            HelpItem(L10n.Help.searchCrossLabel, L10n.Help.searchCrossDetail),
            HelpItem(L10n.Help.searchAliasLabel, L10n.Help.searchAliasDetail),
        )
    ),
    HelpSection(
        icon = Icons.Filled.CalendarMonth,
        tint = "#34C759",
        title = L10n.Calendar.calendarLabel,
        summary = L10n.Help.calendarSummary,
        body = listOf(
            HelpItem(L10n.Help.calendarOpenLabelAndroid, L10n.Help.calendarOpenDetail),
            HelpItem(L10n.Help.calendarColorLabel, L10n.Help.calendarColorDetail),
        )
    ),
    HelpSection(
        icon = Icons.Filled.PhotoLibrary,
        tint = "#00C7BE",
        title = L10n.Help.imageTitle,
        summary = L10n.Help.imageSummary,
        body = listOf(
            HelpItem(L10n.Help.imageOpenLabelAndroid, L10n.Help.imageOpenDetail),
            HelpItem(L10n.Help.imageTemplateLabel, L10n.Help.imageTemplateDetail),
            HelpItem(L10n.Help.searchAliasLabel, L10n.Help.imageAliasDetail),
            HelpItem(L10n.Help.imageResetLabel, L10n.Help.imageResetDetail),
        )
    ),
    HelpSection(
        icon = Icons.Filled.CloudSync,
        tint = "#32ADE6",
        title = L10n.Help.accountTitle,
        summary = L10n.Help.accountSummary,
        body = listOf(
            HelpItem(L10n.Help.accountSyncLabel, L10n.Help.accountSyncDetail),
            HelpItem(L10n.Help.accountSignInLabelAndroid, L10n.Help.accountSignInDetail),
            HelpItem(L10n.Help.accountDeleteLabel, L10n.Help.accountDeleteDetail),
        )
    ),
    )
}

/** 使い方の特集 (図つきの手順の画面)。 */
private enum class HelpFeature { SPOTIFY, SPOTIFY_SETTINGS }

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun HelpScreen(onBack: () -> Unit) {
    var feature by remember { mutableStateOf<HelpFeature?>(null) }
    when (feature) {
        HelpFeature.SPOTIFY -> {
            SpotifyHowToScreen(onBack = { feature = null }, onOpenSettings = { feature = HelpFeature.SPOTIFY_SETTINGS })
            return
        }
        HelpFeature.SPOTIFY_SETTINGS -> {
            SpotifySettingsScreen(onBack = { feature = HelpFeature.SPOTIFY })
            return
        }
        null -> Unit
    }
    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(L10n.Mypage.howToTitle.resolve()) },
                navigationIcon = {
                    IconButton(onClick = onBack) {
                        Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = L10n.Common.actionBack.resolve())
                    }
                }
            )
        }
    ) { padding ->
        ImasFormBackdrop(modifier = Modifier.fillMaxSize().padding(padding)) {
            Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) {
                ImasListSection {
                    Column(
                        Modifier.padding(vertical = DS.Space.gapTight),
                        verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight)
                    ) {
                        Text(L10n.Help.topTitle.resolve(), style = ImasTextRole.CARD_TITLE.style, color = ImasTextRole.CARD_TITLE.color)
                        Text(
                            L10n.Help.topLead.resolve(),
                            style = ImasTextRole.ROW_SUBTITLE.style,
                            color = ImasTextRole.ROW_SUBTITLE.color
                        )
                    }
                }
                ImasListSection(L10n.Help.topFeatured.resolve()) {
                    ImasNavRow(
                        title = L10n.Help.spotifyTitle.resolve(),
                        subtitle = L10n.Help.spotifyRowDetail.resolve(),
                        subtitleLineLimit = 2,
                        icon = Icons.Filled.QueueMusic,
                        onClick = { feature = HelpFeature.SPOTIFY },
                    )
                }
                ImasListSection(L10n.Help.topCategories.resolve()) {
                    HelpCatalog.sections.forEach { section -> HelpSectionDisclosure(section) }
                }
            }
        }
    }
}

/**
 * 1 機能カテゴリ。見出しをタップで開閉する (§5.15 `ImasDisclosureRow`)。
 * iOS は遷移だが、Android は戻る操作が増えるのでその場の開閉にしている (既存の意図的な差)。
 */
@Composable
private fun HelpSectionDisclosure(section: HelpSection) {
    var expanded by remember { mutableStateOf(false) }
    Column(Modifier.fillMaxSize()) {
        ImasDisclosureRow(
            title = section.title.resolve(),
            subtitle = section.summary.resolve(),
            subtitleLineLimit = Int.MAX_VALUE,
            icon = section.icon,
            iconTone = ImasIconTileTone.THEMED,
            seed = section.tint,
            isExpanded = expanded,
            onToggle = { expanded = !expanded }
        )
        if (expanded) {
            Column(
                Modifier
                    .clickable { expanded = !expanded }
                    .padding(start = DS.Space.rowH, end = DS.Space.rowH, bottom = DS.Space.rowV),
                verticalArrangement = Arrangement.spacedBy(DS.Space.gap)
            ) {
                section.body.forEach { item ->
                    Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight)) {
                        Text(item.label.resolve(), style = ImasTextRole.ROW_TITLE.style, color = ImasTextRole.ROW_TITLE.color)
                        Text(item.detail.resolve(), style = ImasTextRole.ROW_SUBTITLE.style, color = ImasTextRole.ROW_SUBTITLE.color)
                    }
                }
            }
        }
    }
}
