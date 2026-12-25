// 生成物: i18n/catalog/events.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/events.json の文言。L10n.Events から引く (iOS の L10n.Events と同じ名前)。 */
object L10nEvents {
    /** 参加した公演 — シートの題 */
    val attendanceTitle: DisplayText get() = DisplayText.Res(R.string.events_attendance_title)
    /** 開催中のお題がありません — シェアする画像の画面 */
    val pollImageEmpty: DisplayText get() = DisplayText.Res(R.string.events_poll_image_empty)
    /** 画像を準備中… — ボタン */
    val sharePreparing: DisplayText get() = DisplayText.Res(R.string.events_share_preparing)
    /** シェア画像の生成に失敗しました — 失敗の題 */
    val shareRenderFailedTitle: DisplayText get() = DisplayText.Res(R.string.events_share_render_failed_title)
}
