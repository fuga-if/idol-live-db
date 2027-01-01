package com.fugaif.imaslivedb.ui.designsystem

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/** ティアー表の札 (幅 60dp・10sp) で、氏名の行が切れずに入る倍率になること。 */
class TierNameScaleTest {
    @Test
    fun namesUpToFiveCharactersKeepTheirSize() {
        assertEquals(1f, tierNameScale(null), 0f)
        assertEquals(1f, tierNameScale(listOf("天海春香")), 0f)
        assertEquals(1f, tierNameScale(listOf("미야모토", "프레데리카")), 0f)
        assertEquals(1f, tierNameScale(listOf("Haruka", "Amami")), 0f)
    }

    @Test
    fun longLinesShrinkToTheChipWidth() {
        for (lines in listOf(listOf("エミリー", "スチュアート"), listOf("アスラン=ベル", "ゼビュートⅡ世"), listOf("아슬란=벨제뷔트", "2세"))) {
            val scale = tierNameScale(lines)
            assertTrue(scale in 0.6f..1f)
            assertTrue(lines.maxOf { it.length } * 10f * scale <= 62f)
        }
    }

    /** 端末の文字を大きくしていても、札の幅に入る。 */
    @Test
    fun largeTextStillFits() {
        for (lines in listOf(listOf("미야모토", "프레데리카"), listOf("アスラン=ベル", "ゼビュートⅡ世"))) {
            assertTrue(lines.maxOf { it.length } * 10f * 1.5f * tierNameScale(lines, fontScale = 1.5f) <= 62f)
        }
    }
}
