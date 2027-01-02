package com.fugaif.imaslivedb.ui.polls

import android.graphics.Bitmap
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.ui.test.assertHeightIsAtLeast
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.unit.dp
import com.fugaif.imaslivedb.data.community.CommunityApi
import com.fugaif.imaslivedb.data.model.Event
import com.fugaif.imaslivedb.ui.designsystem.ImasPage
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasLiveDBTheme
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import java.io.File

/**
 * ライブのお題の候補と結果を、取り込んだバナーで出す。
 * 1 枚も取り込んでいない端末では、今までの半券の行と表彰台のまま。
 */
@RunWith(RobolectricTestRunner::class)
@Config(qualifiers = "ja-w400dp-h2400dp-xhdpi")
class PollBannerRowsTest {
    @get:Rule
    val compose = createComposeRule()

    private data class Live(val id: String, val name: String, val date: String, val period: String, val brand: String, val votes: Int)

    private val lives = listOf(
        Live("ev_a", "LIVE TOUR -標- Kアリーナ横浜公演 (FINAL)", "2026-11-07", "2026-11-07 (土) 〜 2026-11-08 (日)", "gakuen", 42),
        Live("ev_b", "14thLIVE", "2026-09-19", "2026-09-19 (土) 〜 2026-09-20 (日)", "ml", 35),
        Live("ev_c", "4th STAGE 〜TRE@SURE GATE〜", "2019-05-11", "2019-05-11 (土) 〜 2019-05-12 (日)", "sidem", 28),
        Live("ev_d", "8th LIVE iと夢", "2026-04-25", "2026-04-25 (土) 〜 2026-04-26 (日)", "sc", 21),
    )

    private val candidates = lives.associate {
        val event = Event(id = it.id, brandId = it.brand, name = it.name, eventType = "live", isStreaming = false)
        it.id to PollCandidate(it.id, it.name, it.period, it.brand, PollFace.EventFace(event, it.date), PollDestination.Event(it.id))
    }

    private val banner: File by lazy {
        File.createTempFile("banner", ".png").apply {
            deleteOnExit()
            val bitmap = Bitmap.createBitmap(1200, 630, Bitmap.Config.ARGB_8888).apply { eraseColor(0xFFF39800.toInt()) }
            outputStream().use { bitmap.compress(Bitmap.CompressFormat.PNG, 100, it) }
        }
    }

    private fun banners(vararg ids: String) = ids.associateWith { banner }

    private fun show(active: Boolean, banners: Map<String, File>, opened: MutableList<PollDestination> = mutableListOf()) {
        val detail = CommunityApi.PollDetail(
            id = "live", title = "もう一度行きたいライブは？", targetType = "event", totalVotes = lives.sumOf { it.votes },
            entries = lives.map { CommunityApi.PollEntry(it.id, it.votes, mine = it.id == "ev_b") },
            status = if (active) "active" else "ended"
        )
        val state = PollDetailUiState(isLoading = false, detail = detail, candidates = candidates)
        compose.setContent {
            ImasLiveDBTheme {
                ImasPage {
                    Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gapLoose)) {
                        if (!active) ResultBoard(detail, state, totalVoters = null, onOpen = { opened += it }, banners = banners)
                        RankingSection(detail, state, canVote = active, remaining = 2, onToggle = {}, onOpen = { opened += it }, banners = banners)
                    }
                }
            }
        }
        compose.waitForIdle()
    }

    @Test
    fun votingRowsKeepPeriodAndVotesWithBanner() {
        val opened = mutableListOf<PollDestination>()
        show(active = true, banners("ev_a", "ev_b", "ev_d"), opened)
        // 半券の日付の欄は出ない。
        compose.onNodeWithText("07").assertDoesNotExist()
        // バナーの無いライブ (ev_c) も同じ形の行で、期間と票数が残る。
        lives.forEach { compose.onNodeWithText(it.period).assertIsDisplayed() }
        compose.onNodeWithText(lives[2].name).performClick()
        assertEquals(listOf<PollDestination>(PollDestination.Event("ev_c")), opened)
    }

    @Test
    fun podiumShowsWideFirstPlace() {
        val opened = mutableListOf<PollDestination>()
        show(active = false, banners("ev_a"), opened)
        // 1 位は幅いっぱいのバナー。枠が縮んでいれば、この高さに届かない。
        val first = compose.onNodeWithContentDescription(lives[0].name, substring = true)
        first.assertHeightIsAtLeast(230.dp)
        first.performClick()
        assertEquals(listOf<PollDestination>(PollDestination.Event("ev_a")), opened)
    }

    @Test
    fun withoutAnyBannerStubRowsStay() {
        show(active = true, emptyMap())
        // 半券の行は日付の欄 (日) を持つ。バナーの行には無い。
        compose.onNodeWithText("07").assertIsDisplayed()
    }
}
