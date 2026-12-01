package com.fugaif.imaslivedb.ui.mypage

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.EditNote
import androidx.compose.material.icons.filled.Palette
import com.fugaif.imaslivedb.ui.designsystem.ImasNavRow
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
import uniffi.imas_core.relativeTimes

/**
 * 自分の投稿累計の内訳画面。プロデュースタブ「投稿」タイル → ここに飛ぶ。
 * 件数と内訳はサーバ (`GET /users/me/badges`) の値をそのまま出す。端末には持たない (iOS MyContributionsView の移植)。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun MyContributionsScreen(onBack: () -> Unit, onNavigateToMyFanart: () -> Unit = {}) {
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
                title = { Text("マイ投稿") },
                navigationIcon = {
                    IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "戻る") }
                }
            )
        }
    ) { padding ->
        ImasPage(modifier = Modifier.padding(padding)) {
            ImasStatTile(
                icon = Icons.Filled.EditNote,
                value = "${badges?.editCount ?: 0}",
                unit = "件",
                label = "コミュニティへの投稿累計"
            )

            feedback?.let { FeedbackSections(it, lyricTitles) }

            if (breakdown.isNotEmpty()) {
                ImasSection(
                    "内訳",
                    style = ImasSectionHeaderStyle.SMALL,
                    footer = "1 回の編集がいくつもの種類にまたがるときは、それぞれに数えます。"
                ) {
                    ImasStatGrid(columns = 2) {
                        breakdown.forEach { (type, count) ->
                            ImasStatTile(
                                icon = EditFeedFormat.recordTypeIcon(type),
                                value = "$count",
                                unit = "件",
                                label = EditFeedFormat.recordTypeLabel(type)
                            )
                        }
                    }
                }
            }

            ImasCardList {
                ImasNavRow(
                    title = "自分のファンアート",
                    subtitle = "投稿した絵・作者登録・見ないようにしている作者",
                    icon = Icons.Filled.Palette,
                    onClick = onNavigateToMyFanart
                )
            }

            ImasNote("アプリから入れた編集の件数です。取り消された編集も数えます。")
        }
    }
}

/** 届いた Good と、先週セトリが見られた数 (iOS MyContributionsView.feedbackSections)。 */
@Composable
private fun FeedbackSections(feedback: ContributionFeedbackService.Feedback, lyricTitles: Map<String, String>) {
    val lyrics = feedback.lyrics
    if (lyrics != null && lyrics.published.isNotEmpty()) {
        ImasSection(
            "公開された歌詞",
            style = ImasSectionHeaderStyle.SMALL,
            footer = "あなたの投稿で公開された歌詞と、いまの「ここ好き」の数です。"
        ) {
            ImasCardList {
                lyrics.published.forEachIndexed { index, item ->
                    if (index > 0) ImasRowDivider()
                    ImasRecordRow(
                        title = lyricTitles[item.songId] ?: "曲",
                        icon = Icons.Filled.FormatQuote,
                        tone = ImasIconTileTone.THEMED,
                        subtitle = "ここ好き ${item.likeCount}",
                        badges = if (item.isNew) listOf(ImasBadgeSpec("NEW", ImasBadgeKind.NEW)) else emptyList()
                    )
                }
            }
        }
    }
    val reach = feedback.setlistReach
    if (reach.viewers > 0) {
        ImasSection(
            "先週の反響",
            style = ImasSectionHeaderStyle.SMALL,
            footer = "あなたが入れたセトリの公演ページを見た人の数です。公演ごとに 1 人 1 回で数え、いくつも見た人はその数だけ数えます (のべ人数)。"
        ) {
            ImasStatGrid(columns = 2) {
                ImasStatTile(icon = Icons.Filled.Visibility, value = "${reach.viewers}", unit = "人", label = "セトリを見た人 (のべ)")
                ImasStatTile(icon = Icons.Filled.QueueMusic, value = "${reach.shows}", unit = "公演", label = "見られた公演")
            }
        }
    }
    if (feedback.goods.isNotEmpty()) {
        val times = remember(feedback.goods) {
            relativeTimes(feedback.goods.map { it.latestGoodAt }, System.currentTimeMillis())
        }
        ImasSection("届いた Good", style = ImasSectionHeaderStyle.SMALL) {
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
