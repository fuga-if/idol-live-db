package com.fugaif.imaslivedb.ui.mypage

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.EditNote
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import com.fugaif.imaslivedb.data.community.BadgeService
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.ui.designsystem.ImasNote
import com.fugaif.imaslivedb.ui.designsystem.ImasPage
import com.fugaif.imaslivedb.ui.designsystem.ImasSection
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeaderStyle
import com.fugaif.imaslivedb.ui.designsystem.ImasStatGrid
import com.fugaif.imaslivedb.ui.designsystem.ImasStatTile
import com.fugaif.imaslivedb.ui.designsystem.ImasBadgeKind
import com.fugaif.imaslivedb.ui.designsystem.ImasBadgeSpec
import com.fugaif.imaslivedb.ui.designsystem.ImasCardList
import com.fugaif.imaslivedb.ui.designsystem.ImasIconTileTone
import com.fugaif.imaslivedb.ui.designsystem.ImasRecordRow
import com.fugaif.imaslivedb.ui.designsystem.ImasRowDivider
import com.fugaif.imaslivedb.data.community.ContributionFeedbackService
import com.fugaif.imaslivedb.ui.edit.EditFeedFormat
import androidx.compose.material.icons.filled.Visibility
import androidx.compose.material.icons.filled.FormatQuote
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.material.icons.filled.QueueMusic
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import uniffi.imas_core.relativeTimes

/**
 * 自分の投稿累計の内訳画面。プロデュースタブ「投稿」タイル → ここに飛ぶ。
 * 件数と内訳はサーバ (`GET /users/me/badges`) の値をそのまま出す。端末には持たない (iOS MyContributionsView の移植)。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun MyContributionsScreen(onBack: () -> Unit) {
    val context = LocalContext.current
    var badges by remember { mutableStateOf<BadgeService.Badges?>(null) }
    LaunchedEffect(Unit) { badges = AppModule.from(context).badgeService.myBadges(force = true) }
    // 種類別の件数。多い順、同数は種類名の順。
    val breakdown = badges?.categories.orEmpty()
        .filterValues { it > 0 }
        .entries
        .sortedWith(compareByDescending<Map.Entry<String, Int>> { it.value }.thenBy { it.key })
    val feedbackService = remember { AppModule.from(context).contributionFeedbackService }
    val feedback by feedbackService.feedback.collectAsState()
    var lyricTitles by remember { mutableStateOf<Map<String, String>>(emptyMap()) }
    LaunchedEffect(Unit) { feedbackService.refresh(force = true) }
    // 公開された歌詞の曲名 (端末のマスタから引く)。
    LaunchedEffect(feedback?.lyrics?.published?.map { it.songId }) {
        val ids = feedback?.lyrics?.published?.map { it.songId }.orEmpty()
        if (ids.isNotEmpty()) {
            lyricTitles = AppModule.from(context).songRepository.fetchSongsByIds(ids).associate { it.id to it.title }
        }
    }
    // 開いている間は NEW を見せたまま、閉じたときに既読にする。
    DisposableEffect(Unit) { onDispose { feedbackService.markGoodsSeen() } }

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(L10n.Mypage.contributionsTitle.resolve()) },
                navigationIcon = {
                    IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = L10n.Common.actionBack.resolve()) }
                }
            )
        }
    ) { padding ->
        ImasPage(modifier = Modifier.padding(padding)) {
            ImasStatTile(
                icon = Icons.Filled.EditNote,
                value = "${badges?.editCount ?: 0}",
                unit = L10n.Mypage.unitItems.resolve(),
                label = L10n.Mypage.contributionsTotal.resolve()
            )

            feedback?.let { FeedbackSections(it, lyricTitles) }

            if (breakdown.isNotEmpty()) {
                ImasSection(
                    L10n.Mypage.contributionsBreakdown.resolve(),
                    style = ImasSectionHeaderStyle.SMALL,
                    footer = L10n.Mypage.contributionsBreakdownNote.resolve()
                ) {
                    ImasStatGrid(columns = 2) {
                        breakdown.forEach { (type, count) ->
                            ImasStatTile(
                                icon = EditFeedFormat.recordTypeIcon(type),
                                value = "$count",
                                unit = L10n.Mypage.unitItems.resolve(),
                                label = EditFeedFormat.recordTypeLabel(type)
                            )
                        }
                    }
                }
            }

            ImasNote(L10n.Mypage.contributionsTotalNote.resolve())
        }
    }
}

/** 届いた Good と、先週セトリが見られた数 (iOS MyContributionsView.feedbackSections)。 */
@Composable
private fun FeedbackSections(feedback: ContributionFeedbackService.Feedback, lyricTitles: Map<String, String>) {
    val lyrics = feedback.lyrics
    if (lyrics != null && lyrics.published.isNotEmpty()) {
        ImasSection(
            L10n.Mypage.contributionsLyrics.resolve(),
            style = ImasSectionHeaderStyle.SMALL,
            footer = L10n.Mypage.contributionsLyricsNote.resolve()
        ) {
            ImasCardList {
                lyrics.published.forEachIndexed { index, item ->
                    if (index > 0) ImasRowDivider()
                    ImasRecordRow(
                        title = lyricTitles[item.songId] ?: L10n.Mypage.favoritesSongs.resolve(),
                        icon = Icons.Filled.FormatQuote,
                        tone = ImasIconTileTone.THEMED,
                        subtitle = L10n.Mypage.contributionsLineLikes(number = item.likeCount).resolve(),
                        badges = if (item.isNew) listOf(ImasBadgeSpec("NEW", ImasBadgeKind.NEW)) else emptyList()
                    )
                }
            }
        }
    }
    val reach = feedback.setlistReach
    if (reach.viewers > 0) {
        ImasSection(
            L10n.Mypage.contributionsLastWeek.resolve(),
            style = ImasSectionHeaderStyle.SMALL,
            footer = L10n.Mypage.contributionsLastWeekNote.resolve()
        ) {
            ImasStatGrid(columns = 2) {
                ImasStatTile(icon = Icons.Filled.Visibility, value = "${reach.viewers}", unit = L10n.Mypage.unitPeople.resolve(), label = L10n.Mypage.contributionsViewers.resolve())
                ImasStatTile(icon = Icons.Filled.QueueMusic, value = "${reach.shows}", unit = L10n.Mypage.unitShows.resolve(), label = L10n.Mypage.contributionsViewedShows.resolve())
            }
        }
    }
    if (feedback.goods.isNotEmpty()) {
        val times = remember(feedback.goods) {
            relativeTimes(feedback.goods.map { it.latestGoodAt }, System.currentTimeMillis())
        }
        ImasSection(L10n.Mypage.contributionsGoods.resolve(), style = ImasSectionHeaderStyle.SMALL) {
            ImasCardList {
                feedback.goods.forEachIndexed { index, good ->
                    if (index > 0) ImasRowDivider()
                    val type = good.recordType ?: ""
                    ImasRecordRow(
                        title = good.summary ?: EditFeedFormat.recordTypeLabel(type),
                        icon = EditFeedFormat.recordTypeIcon(type),
                        tone = ImasIconTileTone.THEMED,
                        subtitle = "Good ${good.goodCount} ・ ${times.getOrElse(index) { "" }}",
                        badges = if (good.newGoodCount > 0) {
                            listOf(ImasBadgeSpec("NEW +${good.newGoodCount}", ImasBadgeKind.NEW))
                        } else emptyList()
                    )
                }
            }
        }
    }
}
