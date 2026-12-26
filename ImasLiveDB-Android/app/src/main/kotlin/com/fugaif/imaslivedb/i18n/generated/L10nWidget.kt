// 生成物: i18n/catalog/widget.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/widget.json の文言。L10n.Widget から引く (iOS の L10n.Widget と同じ名前)。 */
object L10nWidget {
    /** あと{days}日 — 次のライブまでの残り — 引数: days (int) */
    fun nextLiveDaysLeft(days: Int): DisplayText = DisplayText.Res(R.string.widget_next_live_days_left, listOf(days))
    /** 次のライブ情報なし — 次のライブが無いとき */
    val nextLiveEmpty: DisplayText get() = DisplayText.Res(R.string.widget_next_live_empty)
    /** 次のライブ — 次のライブのウィジェットの名前と見出し */
    val nextLiveTitle: DisplayText get() = DisplayText.Res(R.string.widget_next_live_title)
    /** 今日 — 次のライブまでの残り (当日。Android) */
    val nextLiveTodayShort: DisplayText get() = DisplayText.Res(R.string.widget_next_live_today_short)
    /** アプリで画像を追加 — 担当の画像のウィジェットに画像が無いとき */
    val oshiAddImage: DisplayText get() = DisplayText.Res(R.string.widget_oshi_add_image)
    /** アイドル詳細から取り込めます — 担当の画像のウィジェットに画像が無いとき */
    val oshiAddImageHint: DisplayText get() = DisplayText.Res(R.string.widget_oshi_add_image_hint)
    /** アプリのアイドル詳細から画像を取り込むと、ここに並びます。 — 担当の画像のウィジェットの設定画面 (Android) */
    val oshiConfigureEmptyMessage: DisplayText get() = DisplayText.Res(R.string.widget_oshi_configure_empty_message)
    /** 表示できるアイドルがいません。 — 担当の画像のウィジェットの設定画面 (Android) */
    val oshiConfigureEmptyTitle: DisplayText get() = DisplayText.Res(R.string.widget_oshi_configure_empty_title)
    /** ウィジェットに出すアイドルを選びます。画像を取り込んであるアイドルが並びます。 — 担当の画像のウィジェットの設定画面 (Android) */
    val oshiConfigureNote: DisplayText get() = DisplayText.Res(R.string.widget_oshi_configure_note)
    /** 名前・ブランドで絞り込む — 担当の画像のウィジェットの設定画面 (Android) */
    val oshiConfigureSearch: DisplayText get() = DisplayText.Res(R.string.widget_oshi_configure_search)
    /** 担当を選ぶ — 担当の画像のウィジェットの設定画面 (Android) */
    val oshiConfigureTitle: DisplayText get() = DisplayText.Res(R.string.widget_oshi_configure_title)
    /** 締切近いチケットなし — チケット締切のウィジェットに出すものが無いとき */
    val ticketEmpty: DisplayText get() = DisplayText.Res(R.string.widget_ticket_empty)
    /** チケット締切 — チケット締切のウィジェットの名前と見出し */
    val ticketTitle: DisplayText get() = DisplayText.Res(R.string.widget_ticket_title)
    /** 今日の1曲を準備中 — まだ曲が決まっていないとき */
    val todaySongPreparing: DisplayText get() = DisplayText.Res(R.string.widget_today_song_preparing)
    /** データの取得が終わると出ます — 今日の1曲がまだ無いときの説明 */
    val todaySongPreparingHint: DisplayText get() = DisplayText.Res(R.string.widget_today_song_preparing_hint)
    /** 今日の1曲 — 今日の1曲のウィジェットの名前と見出し */
    val todaySongTitle: DisplayText get() = DisplayText.Res(R.string.widget_today_song_title)
}
