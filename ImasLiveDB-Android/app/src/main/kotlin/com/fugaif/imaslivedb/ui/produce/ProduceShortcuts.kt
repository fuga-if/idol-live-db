package com.fugaif.imaslivedb.ui.produce

import com.fugaif.imaslivedb.ui.settings.MeTopBarButton
import com.fugaif.imaslivedb.ui.articles.LocalArticleNavigator
import androidx.compose.material.icons.automirrored.outlined.MenuBook
import androidx.compose.runtime.remember
import com.fugaif.imaslivedb.ui.navigation.icon
import com.fugaif.imaslivedb.ui.navigation.LocalOpenDestination
import uniffi.imas_core.appNavigationSectionsWithTabs
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ListAlt
import androidx.compose.material.icons.automirrored.filled.QueueMusic
import androidx.compose.material.icons.filled.AttachMoney
import androidx.compose.material.icons.filled.Badge
import androidx.compose.material.icons.filled.Inbox
import androidx.compose.material.icons.filled.BarChart
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material.icons.filled.FormatListNumbered
import androidx.compose.material.icons.filled.HowToVote
import androidx.compose.material.icons.filled.History
import androidx.compose.material.icons.filled.LocalFireDepartment
import androidx.compose.material.icons.filled.Mic
import androidx.compose.material.icons.filled.MusicNote
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.Sell
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material.icons.filled.SportsEsports
import androidx.compose.material.icons.filled.Star
import androidx.compose.material.icons.filled.ThumbUp
import androidx.compose.material.icons.filled.Timeline
import androidx.compose.material.icons.filled.WorkspacePremium
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LifecycleEventEffect
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import com.fugaif.imaslivedb.data.games.GameKind
import com.fugaif.imaslivedb.data.games.QuizSuspended
import com.fugaif.imaslivedb.data.model.Idol
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.ui.designsystem.ImasAvatar
import com.fugaif.imaslivedb.ui.designsystem.ImasCard
import com.fugaif.imaslivedb.ui.designsystem.ImasCardList
import com.fugaif.imaslivedb.ui.designsystem.ImasCarousel
import com.fugaif.imaslivedb.ui.designsystem.ImasChip
import com.fugaif.imaslivedb.ui.designsystem.ImasChipFlow
import com.fugaif.imaslivedb.ui.designsystem.ImasChipStyle
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyState
import com.fugaif.imaslivedb.ui.designsystem.ImasErrorAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasFeatureAction
import com.fugaif.imaslivedb.ui.designsystem.ImasFeatureCard
import com.fugaif.imaslivedb.ui.designsystem.ImasPass
import com.fugaif.imaslivedb.ui.designsystem.ImasSection
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeaderStyle
import com.fugaif.imaslivedb.ui.designsystem.ImasShimmer
import com.fugaif.imaslivedb.ui.designsystem.ImasShortcutGroup
import androidx.compose.material.icons.filled.Campaign
import com.fugaif.imaslivedb.data.lyrics.LyricsFeature
import com.fugaif.imaslivedb.ui.designsystem.ImasShortcutTile
import com.fugaif.imaslivedb.ui.designsystem.ImasStatGrid
import com.fugaif.imaslivedb.ui.designsystem.ImasStatTile
import com.fugaif.imaslivedb.ui.designsystem.ImasEntryCard
import com.fugaif.imaslivedb.data.community.ContributionFeedbackService
import androidx.compose.material.icons.filled.Visibility
import androidx.compose.material.icons.filled.OndemandVideo
import androidx.compose.material.icons.filled.Album
import androidx.compose.material.icons.filled.FormatQuote
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.ui.designsystem.ImasTicket
import com.fugaif.imaslivedb.ui.designsystem.ImasTicketRow
import com.fugaif.imaslivedb.ui.designsystem.ImasButton
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonRole
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonSize
import com.fugaif.imaslivedb.ui.designsystem.ImasNavRow
import com.fugaif.imaslivedb.ui.designsystem.ImasPage
import com.fugaif.imaslivedb.ui.theme.AppPreferences
import com.fugaif.imaslivedb.ui.designsystem.ImasMeAvatar
import com.fugaif.imaslivedb.ui.theme.DS

/** 入口の「しらべる」(統計・年表・用語辞典・コールガイド・歌詞の投稿状況・タグ・動き・タグ一覧)。横メニューの「しらべる」(iOS `ResearchShortcutGroup`)。 */
@Composable
internal fun ResearchShortcutGroup(
    pickSeed: String?,
    onNavigateToStats: () -> Unit,
    onNavigateToTimeline: () -> Unit,
    onNavigateToTagActivity: () -> Unit,
    onNavigateToEditHistory: () -> Unit,
    onNavigateToTagList: () -> Unit,
    onNavigateToCallGuide: () -> Unit,
    onNavigateToLyricCoverage: () -> Unit
) {
    val articleNavigator = LocalArticleNavigator.current
    ImasShortcutGroup(L10n.Produce.explore.resolve()) {
        ImasShortcutTile(Icons.Filled.BarChart, L10n.Produce.exploreStats.resolve(), seed = pickSeed, onClick = onNavigateToStats)
        // 年表は担当アイドルのブランドから開く (見たい歴史はたいてい担当の歴史)。
        ImasShortcutTile(Icons.Filled.Timeline, L10n.Produce.exploreTimeline.resolve(), seed = pickSeed, onClick = onNavigateToTimeline)
        if (articleNavigator != null) {
            ImasShortcutTile(Icons.AutoMirrored.Outlined.MenuBook, L10n.Produce.exploreGlossary.resolve(), seed = pickSeed, onClick = { articleNavigator.openGlossary() })
        }
        // 歌詞タブと同じ根拠 (JASRAC 許諾) で出し分ける。歌詞が出ないビルドでは
        // コールガイドを書く場所そのものが無いので、入口も出さない。
        if (LyricsFeature.isAvailable) {
            ImasShortcutTile(Icons.Filled.Campaign, L10n.Produce.exploreCallGuide.resolve(), seed = pickSeed, onClick = onNavigateToCallGuide)
        }
        if (LyricsFeature.acceptsSubmissions) {
            ImasShortcutTile(Icons.Filled.FormatQuote, L10n.Produce.exploreLyricCoverage.resolve(), seed = pickSeed, onClick = onNavigateToLyricCoverage)
        }
        ImasShortcutTile(Icons.Filled.LocalFireDepartment, L10n.Produce.exploreTags.resolve(), seed = pickSeed, onClick = onNavigateToTagActivity)
        ImasShortcutTile(Icons.Filled.History, L10n.Produce.shortcutEdits.resolve(), seed = pickSeed, onClick = onNavigateToEditHistory)
        // iOS のタグの行き先 (TagActivityView) から辿るタグ一覧。Android はここから開く。
        ImasShortcutTile(Icons.Filled.Sell, L10n.Produce.shortcutTags.resolve(), seed = pickSeed, onClick = onNavigateToTagList)
    }
}

/**
 * 「あなたの記録」。件数タイルを格子で並べ、押すとそれぞれの一覧へ。
 *
 * iOS はここに「予想」タイルも置くが、Android にはまだ「マイ予想」の一覧 (/me/predictions) が無い
 * (セトリ予想そのものは公演のセトリ画面にある)。常に 0 で行き先も無いタイルを出すと
 * 「壊れている」と読まれるので、一覧が入るまで出さない。
 */
@Composable
internal fun ActivitySection(
    state: ProduceUiState,
    onAttendedClick: () -> Unit,
    onFavoritesClick: () -> Unit,
    onContributionsClick: () -> Unit,
    feedback: ContributionFeedbackService.Feedback?,
    onVotesClick: () -> Unit,
    onCollectedClick: () -> Unit,
    onMasteryClick: () -> Unit,
    onLedgerClick: () -> Unit,
    onCardCaseClick: () -> Unit,
    onPlaylistsClick: () -> Unit,
    onWatchedClick: () -> Unit,
    onDiscOwnedClick: () -> Unit
) {
    val tiles = listOf(
        ActivityTile(Icons.Filled.Mic, "${state.attendedCount}", L10n.Produce.recordsAttended.resolve(), onAttendedClick),
        ActivityTile(Icons.Filled.Star, "${state.favoriteCount}", L10n.Produce.recordsFavorites.resolve(), onFavoritesClick),
        ActivityTile(Icons.AutoMirrored.Filled.ListAlt, "${state.contributionCount}", L10n.Produce.recordsContributions.resolve(), onContributionsClick),
        ActivityTile(Icons.Filled.HowToVote, "${state.voteCount}", L10n.Produce.recordsVotes.resolve(), onVotesClick),
        ActivityTile(Icons.Filled.MusicNote, "${state.collectedCount}", L10n.Produce.recordsCollected.resolve(), onCollectedClick),
        ActivityTile(Icons.Filled.BarChart, "${state.masteryCount}", L10n.Produce.recordsMastery.resolve(), onMasteryClick),
        // 件数ではなく金額を出す — 「いくら使ったか」は件数では読めない。
        ActivityTile(Icons.Filled.AttachMoney, state.ledgerTotalLabel, L10n.Produce.recordsLedger.resolve(), onLedgerClick),
        ActivityTile(Icons.Filled.Inbox, "${state.cardCaseCount}", L10n.Produce.recordsCardCase.resolve(), onCardCaseClick)
    )
    ImasSection(L10n.Produce.records.resolve(), style = ImasSectionHeaderStyle.SMALL) {
        // 数の格子・手応えのカード・プレイリストの行は、どれも角丸の面 1 枚ずつ。面どうしは同じ間隔で積む
        // (ImasSection は中身を詰めて重ねるので、ここで間を取らないと面がくっついて見える)。
        Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
            ImasStatGrid(columns = 4) {
                tiles.forEach { tile ->
                    ImasStatTile(
                        icon = tile.icon,
                        value = tile.value,
                        label = tile.label,
                        seed = state.pickSeed,
                        tappable = true,
                        onClick = tile.onClick
                    )
                }
            }
            // 自分の編集への手応え。Good の新着と、先週セトリが見られた数 (どちらも 0 なら出さない)。
            // 押すと「マイ投稿」へ (そこで新着を既読にする)。
            val lyrics = feedback?.lyrics
            if (lyrics != null && lyrics.newPublishedCount > 0) {
                ImasEntryCard(
                    icon = Icons.Filled.FormatQuote,
                    title = L10n.Produce.feedbackLyricsPublished(count = lyrics.newPublishedCount).resolve(),
                    preview = if (lyrics.likeTotal > 0) L10n.Produce.feedbackLyricLikes(count = lyrics.likeTotal).resolve() else null,
                    seed = state.pickSeed,
                    onClick = onContributionsClick
                )
            }
            if (feedback != null && feedback.newGoodTotal > 0) {
                ImasEntryCard(
                    icon = Icons.Filled.ThumbUp,
                    title = L10n.Produce.feedbackGoods(count = feedback.newGoodTotal).resolve(),
                    preview = feedback.goods.firstOrNull { it.newGoodCount > 0 }?.summary,
                    seed = state.pickSeed,
                    onClick = onContributionsClick
                )
            }
            val reach = feedback?.setlistReach
            if (reach != null && reach.viewers > 0) {
                ImasEntryCard(
                    icon = Icons.Filled.Visibility,
                    title = L10n.Produce.feedbackSetlistViewersPlain(n = reach.viewers).resolve(),
                    preview = L10n.Produce.feedbackSetlistShows(count = reach.shows).resolve(),
                    seed = state.pickSeed,
                    onClick = onContributionsClick
                )
            }
            // 行は面を持たないので、ほかの面と同じ角丸の面に入れる。
            ImasCardList {
                // 視聴・円盤は参加 (回収) と別の記録なので、数の格子には混ぜず行で並べる (iOS と同じ)。
                ImasNavRow(
                    title = L10n.Produce.watchedTitle.resolve(),
                    subtitle = L10n.Produce.watchedSubtitle.resolve(),
                    icon = Icons.Filled.OndemandVideo,
                    seed = state.pickSeed,
                    value = "${state.watchedCount}",
                    onClick = onWatchedClick
                )
                ImasNavRow(
                    title = L10n.Produce.discTitle.resolve(),
                    subtitle = L10n.Produce.discSubtitle.resolve(),
                    icon = Icons.Filled.Album,
                    seed = state.pickSeed,
                    value = "${state.discOwnedCount}",
                    onClick = onDiscOwnedClick
                )
                ImasNavRow(
                    title = L10n.Produce.playlists.resolve(),
                    subtitle = L10n.Produce.playlistsSubtitle.resolve(),
                    icon = Icons.Filled.MusicNote,
                    seed = state.pickSeed,
                    onClick = onPlaylistsClick
                )
            }
        }
    }
}

private data class ActivityTile(
    val icon: ImageVector,
    val value: String,
    val label: String,
    val onClick: () -> Unit
)
