package com.fugaif.imaslivedb.ui.designsystem

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.MusicNote
import androidx.compose.material.icons.filled.Star
import androidx.compose.material.icons.filled.Visibility
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithTag
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasLiveDBTheme
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

/**
 * 崩れの検知 (ImasLayoutAudit)。部品を [ImasPage] に組み、伏せた要素に出た崩れを読む。
 * 規則そのものは imas-core `layout_audit.rs` のテストが見る。ここは「部品が報告し、ページが集める」配線。
 *
 * 題材は 2026-12-02 のプロデュース画面「あなたの記録」(9 枚を 4 列・面が間 0 で積まれていた)。
 */
@RunWith(RobolectricTestRunner::class)
@Config(qualifiers = "ja-w400dp-h2000dp")
class ImasLayoutAuditTest {
    @get:Rule
    val compose = createComposeRule()

    @Before
    fun enable() {
        ImasLayoutAudit.enabled = true
    }

    @After
    fun disable() {
        ImasLayoutAudit.enabled = false
    }

    private fun reported(): List<String> {
        compose.waitForIdle()
        val node = compose.onNodeWithTag(ImasLayoutAudit.TEST_TAG, useUnmergedTree = true).fetchSemanticsNode()
        return node.config.getOrElse(SemanticsProperties.ContentDescription) { emptyList() }
            .flatMap { it.split("\n") }
            .filter { it.isNotBlank() }
    }

    @Test
    fun brokenRecordSectionIsReported() {
        compose.setContent {
            ImasLiveDBTheme {
                ImasPage {
                    ImasSection("あなたの記録") {
                        ImasStatGrid(columns = 4) {
                            repeat(9) { ImasStatTile(Icons.Filled.Star, "$it", "数$it") }
                        }
                        ImasEntryCard(Icons.Filled.Visibility, "先週のセトリ")
                    }
                }
            }
        }
        val found = reported()
        assertTrue(found.joinToString("\n"), found.any { it.contains("最後の段が 1 枚だけ") })
        assertTrue(found.joinToString("\n"), found.any { it.contains("ImasEntryCard「先週のセトリ」") && it.contains("しかない") })
    }

    @Test
    fun fixedRecordSectionIsClean() {
        compose.setContent {
            ImasLiveDBTheme {
                ImasPage {
                    ImasSection("あなたの記録") {
                        Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
                            ImasStatGrid(columns = 4) {
                                repeat(8) { ImasStatTile(Icons.Filled.Star, "$it", "数$it") }
                            }
                            ImasEntryCard(Icons.Filled.Visibility, "先週のセトリ")
                            ImasCardList {
                                ImasNavRow(title = "プレイリスト", icon = Icons.Filled.MusicNote, onClick = {})
                            }
                        }
                    }
                }
            }
        }
        assertEquals(emptyList<String>(), reported())
    }

    @Test
    fun shrunkAmountKeepsRowHeight() {
        // 金額が入りきらずに縮んでも、同じ段のマスと背丈が揃う (縮んだ分だけ低くならない)。
        compose.setContent {
            ImasLiveDBTheme {
                ImasPage {
                    ImasStatGrid(columns = 4) {
                        ImasStatTile(Icons.Filled.Star, "14", "習熟度")
                        ImasStatTile(Icons.Filled.Star, "¥9,966,520", "収支")
                        ImasStatTile(Icons.Filled.Star, "0", "名刺入れ")
                        ImasStatTile(Icons.Filled.Star, "45", "参加ライブ")
                    }
                }
            }
        }
        assertEquals(emptyList<String>(), reported())
    }
}
