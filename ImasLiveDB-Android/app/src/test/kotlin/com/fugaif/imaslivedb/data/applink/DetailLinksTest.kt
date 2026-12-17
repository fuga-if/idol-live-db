package com.fugaif.imaslivedb.data.applink

import android.content.Intent
import android.net.Uri
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

/** 公演・イベントのリンクを Intent から拾う (iOS DeeplinkRouter と同じ形)。 */
@RunWith(RobolectricTestRunner::class)
class DetailLinksTest {
    private fun view(url: String) = Intent(Intent.ACTION_VIEW, Uri.parse(url))

    @Test
    fun アプリのスキームは公演とイベント() {
        assertEquals(DetailLink.Show("sh_x_01"), DetailLinks.parse(view("imaslivedb://shows/sh_x_01")))
        assertEquals(DetailLink.Event("ev_x"), DetailLinks.parse(view("imaslivedb://events/ev_x")))
    }

    @Test
    fun 共有リンクはidをデコードして受ける() {
        assertEquals(
            DetailLink.Show("sh_あ_01"),
            DetailLinks.parse(view("https://imas-live-api.tokata3011.workers.dev/app/shows/sh_%E3%81%82_01"))
        )
        assertEquals(
            DetailLink.Event("ev_x"),
            DetailLinks.parse(view("https://imas-live-api.tokata3011.workers.dev/app/events/ev_x"))
        )
    }

    @Test
    fun 公演とイベントでないものは拾わない() {
        assertNull(DetailLinks.parse(view("imaslivedb://polls/p1")))
        assertNull(DetailLinks.parse(view("imaslivedb://shows/")))
        assertNull(DetailLinks.parse(view("imaslivedb://shows/a/b")))
        assertNull(DetailLinks.parse(view("https://imas-live-api.tokata3011.workers.dev/app/polls/p1")))
        // 曲はアプリのスキームだけ。共有リンクの形では受けない。
        assertNull(DetailLinks.parse(view("https://imas-live-api.tokata3011.workers.dev/app/songs/s1")))
        assertNull(DetailLinks.parse(view("https://example.com/app/shows/sh_x_01")))
        assertNull(DetailLinks.parse(Intent(Intent.ACTION_SEND)))
        assertNull(DetailLinks.parse(null))
    }

    @Test
    fun ウィジェットのIntentはそのまま読める() {
        val context = org.robolectric.RuntimeEnvironment.getApplication()
        for (link in listOf(
            DetailLink.Song("cg_お願い！シンデレラ"),
            DetailLink.Event("ev_the_idolm@ster_×_ふたご"),
            DetailLink.Show("sh_x_01"),
        )) {
            val intent = DetailLinks.widgetIntent(context, link)
            assertNotNull(intent.component)
            assertEquals(link, DetailLinks.parse(intent))
        }
    }

    @Test
    fun 公開サイトの詳細ページはページの住所を持って受ける() {
        val event = "https://idollivedb.fugaapp.site/events/ev_x/"
        assertEquals(DetailLink.Event("ev_x", webUrl = event), DetailLinks.parse(view(event)))
        val show = "https://idollivedb.fugaapp.site/shows/sh_%E3%81%82_01/"
        assertEquals(DetailLink.Show("sh_あ_01", webUrl = show), DetailLinks.parse(view(show)))
        val song = "https://idollivedb.fugaapp.site/songs/song_the_idolm%40ster/"
        assertEquals(DetailLink.Song("song_the_idolm@ster", webUrl = song), DetailLinks.parse(view(song)))
        assertNull(DetailLinks.webPageToReturn(view(event)))
    }

    @Test
    fun 公開サイトの一覧や歌詞の範囲はブラウザに返す() {
        for (url in listOf(
            "https://idollivedb.fugaapp.site/events/upcoming/",
            "https://idollivedb.fugaapp.site/events/past/2024/",
            "https://idollivedb.fugaapp.site/songs/all/",
            "https://idollivedb.fugaapp.site/songs/song_abc/#lyric-12.3-14.8",
        )) {
            assertNull(url, DetailLinks.parse(view(url)))
            assertEquals(url, DetailLinks.webPageToReturn(view(url)))
        }
        // App Links で受けていないページ・別のホストは返さない (そもそも届かない)。
        assertNull(DetailLinks.webPageToReturn(view("https://idollivedb.fugaapp.site/polls/#poll-p1")))
        assertNull(DetailLinks.webPageToReturn(view("https://example.com/events/upcoming/")))
        assertNull(DetailLinks.webPageToReturn(view("imaslivedb://events/ev_x")))
    }
}
