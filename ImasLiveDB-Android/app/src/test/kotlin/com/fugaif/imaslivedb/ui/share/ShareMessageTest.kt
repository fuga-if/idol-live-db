package com.fugaif.imaslivedb.ui.share

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import uniffi.imas_core.sharePollInvitePayload
import uniffi.imas_core.sharePollUrl

/**
 * 共有の包み ([ShareMessage]) がコアの答えをそのまま返すことのスモークテスト。
 * 文面と URL の規則はコア (share_text) のテストが持つ。
 */
class ShareMessageTest {

    /** 共有シートで X を選んだときだけ「Xに投稿済み」を自動で付ける。 */
    @Test
    fun onlyXCountsAsSharedToX() {
        assertTrue(SocialShare.isX("com.twitter.android"))
        assertFalse(SocialShare.isX("com.discord"))
        assertFalse(SocialShare.isX(null))
    }

    @Test
    fun pollInviteIsTheCoreAnswerWithTheLinkToThePoll() {
        val payload = ShareMessage.pollInvitePayload("poll 1", "推し曲", "投票してね", endsAtMs = Long.MAX_VALUE, isActive = true)

        // 締切が未知 (Long.MAX_VALUE) の値は「締切なし」として渡る。
        assertEquals(sharePollInvitePayload("poll 1", "推し曲", "投票してね", null, true, 0, null), payload)
        assertEquals(sharePollUrl("poll 1"), payload.url)
        assertTrue(payload.message.contains("推し曲"))
        assertTrue(payload.message.contains("投票してね"))
    }
}
