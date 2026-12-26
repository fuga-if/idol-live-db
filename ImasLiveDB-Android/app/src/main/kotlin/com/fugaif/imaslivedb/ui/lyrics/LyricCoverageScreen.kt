package com.fugaif.imaslivedb.ui.lyrics

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.QueueMusic
import androidx.compose.material.icons.filled.BarChart
import androidx.compose.material.icons.filled.FormatQuote
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.designsystem.ImasCard
import com.fugaif.imaslivedb.ui.designsystem.ImasInlineLoading
import com.fugaif.imaslivedb.ui.designsystem.ImasNotice
import com.fugaif.imaslivedb.ui.designsystem.ImasNoticeKind
import com.fugaif.imaslivedb.ui.designsystem.ImasPage
import com.fugaif.imaslivedb.ui.designsystem.ImasSection
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeaderStyle
import com.fugaif.imaslivedb.ui.designsystem.ImasStatBar
import com.fugaif.imaslivedb.ui.designsystem.ImasStatGrid
import com.fugaif.imaslivedb.ui.designsystem.ImasStatTile
import com.fugaif.imaslivedb.ui.settings.BackOrMeButton
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import kotlinx.coroutines.launch
import uniffi.imas_core.BrandLyricCoverageRecord
import uniffi.imas_core.LyricCoverageRecord

// =============================================================================
// 歌詞の投稿状況 (しらべる → 歌詞の投稿状況)。iOS LyricCoverageView の移植。
//
// 歌詞が公開された曲が、投稿できる曲のうち何曲あるかを全体とブランド別に出して、投稿を呼びかける。
// どの曲に歌詞があるかは端末に無いので、サーバの公開曲 id (GET /lyrics/published、本文なし) を取り、
// 数えるのはコア (`lyric_coverage`) に任せる。
//
// 「歌詞あり」の数とブランドの行を押すと、その歌詞のある曲の一覧が開く (一覧の母集合もコアの
// `lyric_song_ids` で、出ている数と行数が一致する)。
// =============================================================================

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun LyricCoverageScreen(
    onBack: (() -> Unit)?,
    /** 歌詞のある曲の一覧を開く (題, 曲 id)。 */
    onOpenSongs: (String, List<String>) -> Unit
) {
    val module = AppModule.from(LocalContext.current)
    val scope = rememberCoroutineScope()
    var coverage by remember { mutableStateOf<LyricCoverageRecord?>(null) }
    // 直近に取れた公開曲 id。一覧を開くときに取り直さない。
    var publishedIds by remember { mutableStateOf<List<String>>(emptyList()) }
    var loadFailed by remember { mutableStateOf(false) }
    var isLoading by remember { mutableStateOf(true) }
    var reloadToken by remember { mutableStateOf(0) }

    LaunchedEffect(reloadToken) {
        isLoading = true
        val ids = module.lyricsApi.publishedSongIds()?.toList()
        val loaded = ids?.let { runCatching { module.songRepository.lyricCoverage(it) }.getOrNull() }
        if (ids != null && loaded != null) {
            coverage = loaded
            publishedIds = ids
            loadFailed = false
        } else {
            loadFailed = true
        }
        isLoading = false
    }

    // 歌詞のある曲の一覧を開く。brand が null なら全ブランド (並びは 50 音)。
    fun openSongs(brand: BrandLyricCoverageRecord?) {
        scope.launch {
            val ids = runCatching { module.songRepository.lyricSongIds(publishedIds, brand?.brandId) }.getOrNull()
            if (ids.isNullOrEmpty()) return@launch
            onOpenSongs(if (brand == null) L10n.Songs.coverageSongs.text() else L10n.Songs.coverageSongsBrand(brand = brand.shortName).text(), ids)
        }
    }

    Scaffold(
        topBar = { TopAppBar(title = { Text(L10n.Songs.coverageTitle.resolve()) }, navigationIcon = { BackOrMeButton(onBack) }) }
    ) { padding ->
        ImasPage(modifier = Modifier.padding(padding)) {
            val c = coverage
            if (isLoading && c == null) {
                ImasInlineLoading()
            } else if (c != null) {
                Summary(c) { openSongs(null) }
                ImasSection(
                    title = L10n.Songs.coverageByBrand.resolve(), style = ImasSectionHeaderStyle.SMALL,
                    footer = L10n.Songs.coverageByBrandNote.resolve()
                ) {
                    ImasCard {
                        c.brands.forEach { b ->
                            ImasStatBar(
                                label = b.shortName, value = "${b.published}/${b.eligible}",
                                percent = b.coverage * 100, seed = b.color, valueWidth = DS.Space.statValueWide,
                                contentPadding = DS.Space.statBarInCard,
                                onClick = if (b.published > 0u) ({ openSongs(b) }) else null
                            )
                        }
                    }
                }
                if (c.published > 0u) {
                    ImasSection(
                        title = L10n.Songs.coverageShare.resolve(), style = ImasSectionHeaderStyle.SMALL,
                        footer = L10n.Songs.coverageShareNote(total = c.published.toInt()).resolve()
                    ) {
                        ImasCard {
                            c.brands.filter { it.published > 0u }.forEach { b ->
                                ImasStatBar(
                                    label = b.shortName, value = percent(b.share),
                                    percent = b.share * 100, seed = b.color, valueWidth = DS.Space.statValueWide,
                                    contentPadding = DS.Space.statBarInCard
                                )
                            }
                        }
                    }
                }
            }
            if (!isLoading && loadFailed) {
                ImasNotice(
                    kind = ImasNoticeKind.ERROR, message = L10n.Songs.coverageFailed.resolve(),
                    actionTitle = L10n.Common.actionRetry.resolve(), actionIcon = Icons.Filled.Refresh, onAction = { reloadToken++ }
                )
            }
        }
    }
}

@Composable
private fun Summary(c: LyricCoverageRecord, onOpenAll: () -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
        ImasStatGrid(columns = 3) {
            ImasStatTile(
                icon = Icons.Filled.FormatQuote, value = "${c.published}", unit = L10n.Songs.song.resolve(), label = L10n.Songs.coverageWithLyrics.resolve(),
                onClick = if (c.published > 0u) onOpenAll else null
            )
            ImasStatTile(icon = Icons.AutoMirrored.Filled.QueueMusic, value = "${c.eligible}", unit = L10n.Songs.song.resolve(), label = L10n.Songs.coverageEligible.resolve())
            ImasStatTile(icon = Icons.Filled.BarChart, value = percent(c.coverage), label = L10n.Songs.coverageRate.resolve())
        }
        Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight)) {
            MetaText(L10n.Songs.coverageNotePost.resolve())
            MetaText(L10n.Songs.coverageNoteEligible.resolve())
        }
    }
}

@Composable
internal fun MetaText(text: String) {
    Text(text, style = ImasTextRole.META.style, color = ImasTextRole.META.color)
}

private fun percent(ratio: Double): String = "%.1f%%".format(ratio * 100)
