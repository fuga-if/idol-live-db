package com.fugaif.imaslivedb.ui.polls

import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import com.fugaif.imaslivedb.data.community.CommunityApi
import com.fugaif.imaslivedb.ui.designsystem.ImasEventPickCard
import com.fugaif.imaslivedb.ui.designsystem.ImasEventPickDay
import com.fugaif.imaslivedb.ui.designsystem.ImasEventPickTrailing
import com.fugaif.imaslivedb.ui.designsystem.ImasPage
import com.fugaif.imaslivedb.ui.designsystem.ImasPickState
import com.fugaif.imaslivedb.ui.theme.ImasLiveDBTheme
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import uniffi.imas_core.PollCardTarget

/** 候補を公演で決めた披露のお題: ランキングに出すもの・公演を選ぶカード・作る画面の候補。 */
@RunWith(RobolectricTestRunner::class)
@Config(qualifiers = "ja-w400dp-h1600dp-xhdpi")
class PollLivePickTest {
    @get:Rule
    val compose = createComposeRule()

    private fun detail(entries: List<CommunityApi.PollEntry>, hidden: Boolean = false) = CommunityApi.PollDetail(
        id = "p", title = "ベスト披露は？", targetType = "performance", totalVotes = entries.sumOf { it.voteCount },
        entries = entries, status = "active", candidateScope = CommunityApi.PollCandidateScope.MANUAL, votesHidden = hidden
    )

    private val entries = listOf(
        CommunityApi.PollEntry("d1|a", 2, mine = false), CommunityApi.PollEntry("d1|b", 1, mine = true),
        CommunityApi.PollEntry("d2|a", 0, mine = false), CommunityApi.PollEntry("d2|c", 0, mine = false)
    )

    @Test
    fun showsPollRanksOnlyVotedEntries() {
        val open = detail(entries)
        assertTrue(open.isGroupedByShow)
        assertEquals(listOf("d1|a", "d1|b"), open.rankedEntries().map { it.entityId })
        assertEquals(listOf("d1|b"), detail(entries.map { it.copy(voteCount = 0) }, hidden = true).rankedEntries().map { it.entityId })

        // 「候補の公演」に出せない候補は、票が無くても並べる。
        assertEquals(listOf("d1|a", "d1|b", "d2|c"), open.rankedEntries(setOf("d2|c")).map { it.entityId })

        // 1 曲を公演ごとに比べるお題は、票の無い候補も並べたまま。
        val oneSong = detail(listOf("d1|a", "d2|a", "d3|a").map { CommunityApi.PollEntry(it, 0, mine = false) })
        assertFalse(oneSong.isGroupedByShow)
        assertEquals(3, oneSong.rankedEntries().size)
    }

    @Test
    fun hiddenShowsPollListsMyVotesWithNote() {
        val hidden = detail(entries.map { it.copy(voteCount = 0) }, hidden = true)
        compose.setContent {
            ImasLiveDBTheme {
                ImasPage {
                    RankingSection(
                        hidden, PollDetailUiState(isLoading = false, detail = hidden), canVote = true, remaining = 2,
                        onToggle = {}, onOpen = {}, banners = emptyMap()
                    )
                }
            }
        }
        compose.onNodeWithText("あなたの投票", substring = true).assertIsDisplayed()
        compose.onNodeWithText("伏せてあります", substring = true).assertIsDisplayed()
    }

    @Test
    fun cardTogglesWholeLiveOrOneDayAndRemoves() {
        val tapped = mutableListOf<String>()
        compose.setContent {
            ImasLiveDBTheme {
                ImasPage {
                    ImasEventPickCard(
                        title = "14thLIVE", banner = null, detail = "2公演 · 59曲", onClick = { tapped += "live" },
                        trailing = ImasEventPickTrailing.Check(ImasPickState.of(30, 59)),
                        days = listOf(
                            ImasEventPickDay("DAY1", "11/7（土）", "30曲", ImasPickState.ON) { tapped += "day1" },
                            ImasEventPickDay("DAY2", "11/8（日）", "29曲", ImasPickState.OFF) { tapped += "day2" }
                        )
                    )
                    ImasEventPickCard(
                        title = "8th LIVE", banner = null, detail = "DAY1 · 30曲", onClick = { tapped += "edit" },
                        trailing = ImasEventPickTrailing.Remove("外す") { tapped += "remove" }
                    )
                }
            }
        }
        compose.onNodeWithText("14thLIVE").performClick()
        compose.onNodeWithText("DAY2").performClick()
        compose.onNodeWithText("8th LIVE").performClick()
        compose.onNodeWithContentDescription("外す").performClick()
        assertEquals(listOf("live", "day2", "edit", "remove"), tapped)
    }

    @Test
    fun performancePollSendsItsOwnIds() {
        val state = PollCreateUiState(performanceIds = listOf("d1|a", "d1|b"))
        assertEquals(listOf("d1|a", "d1|b"), state.manualIds(PollCardTarget.PERFORMANCE))
        assertEquals(emptyList<String>(), state.manualIds(PollCardTarget.SONG))
    }
}
