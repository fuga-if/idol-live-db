package com.fugaif.imaslivedb.data.applink

import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue

/** アプリの外から開かれた公演・イベント・曲のリンク (iOS `Deeplink.event` / `.show` / `.song` と対)。 */
sealed interface DetailLink {
    data class Event(val eventId: String) : DetailLink
    data class Show(val showId: String) : DetailLink
    /** 曲の詳細。いまはウィジェット「今日の1曲」から (`imaslivedb://songs/{id}`)。 */
    data class Song(val songId: String) : DetailLink
}

/**
 * Intent から公演・イベント・曲のリンクを拾う。iOS `DeeplinkRouter.parse` と同じ形を受ける
 * (AndroidManifest の intent-filter と対):
 * - `imaslivedb://events/{id}` / `imaslivedb://shows/{id}` (公開サイト・着地ページの「アプリで開く」)
 * - `imaslivedb://songs/{id}` (ウィジェット。MainActivity 宛ての明示 Intent なので intent-filter は要らない)
 * - `https://imas-live-api.tokata3011.workers.dev/app/{events,shows}/{id}` (アプリの共有リンク。App Links)
 *
 * `Uri.pathSegments` は percent-decode 済みなので、`sh_…` などの TEXT の id がそのまま得られる。
 */
object DetailLinks {
    private const val SCHEME = "imaslivedb"
    private const val API_HOST = "imas-live-api.tokata3011.workers.dev"

    fun parse(intent: Intent?): DetailLink? {
        if (intent?.action != Intent.ACTION_VIEW) return null
        val data = intent.data ?: return null
        val (kind, id) = when {
            data.scheme == SCHEME -> {
                val segments = data.pathSegments
                if (segments.size != 1) return null
                (data.host ?: return null) to segments[0]
            }
            data.scheme == "https" && data.host == API_HOST -> {
                val segments = data.pathSegments
                if (segments.size != 3 || segments[0] != "app") return null
                segments[1] to segments[2]
            }
            else -> return null
        }
        if (id.isEmpty()) return null
        return when (kind) {
            "events" -> DetailLink.Event(id)
            "shows" -> DetailLink.Show(id)
            // 曲はアプリのスキームだけ (共有リンクの形は無い)。
            "songs" -> if (data.scheme == SCHEME) DetailLink.Song(id) else null
            else -> null
        }
    }

    /**
     * ウィジェットから詳細を開く Intent (iOS `widgetDeeplink`)。[parse] がそのまま読める形
     * (`imaslivedb://{events,songs}/{id}`) を、MainActivity 宛てに明示して作る。
     * id はパスの 1 段として percent-encode される (日本語・記号の id でも壊れない)。
     */
    fun widgetIntent(context: Context, link: DetailLink): Intent {
        val (kind, id) = when (link) {
            is DetailLink.Event -> "events" to link.eventId
            is DetailLink.Show -> "shows" to link.showId
            is DetailLink.Song -> "songs" to link.songId
        }
        val uri = Uri.Builder().scheme(SCHEME).authority(kind).appendPath(id).build()
        return Intent(Intent.ACTION_VIEW, uri)
            .setClassName(context, "com.fugaif.imaslivedb.MainActivity")
            // 開いているアプリにも届くように (singleTop の onNewIntent で受ける)。
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
    }
}

/**
 * 外から届いた公演・イベントのリンクの受け渡し口。MainActivity が置き、アプリのナビゲーションが
 * 画面を開いたら [consume] する ([PollLinkIncoming] と同じ)。
 */
object DetailLinkIncoming {
    var pending by mutableStateOf<DetailLink?>(null)
        private set

    fun present(link: DetailLink) {
        pending = link
    }

    fun consume() {
        pending = null
    }
}
