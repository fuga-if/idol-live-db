// 生成物: i18n/catalog/nav.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/nav.json の文言。L10n.Nav から引く (iOS の L10n.Nav と同じ名前)。 */
object L10nNav {
    /** コールガイド — 下のタブ・行き先の名前。imas-core の AppDestination::label と同じ文言にする (テストが見る) */
    val destinationCallGuide: DisplayText get() = DisplayText.Res(R.string.nav_destination_call_guide)
    /** チャット — 下のタブ・行き先の名前。imas-core の AppDestination::label と同じ文言にする (テストが見る) */
    val destinationChat: DisplayText get() = DisplayText.Res(R.string.nav_destination_chat)
    /** みんなの動き — 下のタブ・行き先の名前。imas-core の AppDestination::label と同じ文言にする (テストが見る) */
    val destinationCommunityActivity: DisplayText get() = DisplayText.Res(R.string.nav_destination_community_activity)
    /** ライブ — 下のタブ・行き先の名前。imas-core の AppDestination::label と同じ文言にする (テストが見る) */
    val destinationEvents: DisplayText get() = DisplayText.Res(R.string.nav_destination_events)
    /** クイズ・ゲーム — 下のタブ・行き先の名前。imas-core の AppDestination::label と同じ文言にする (テストが見る) */
    val destinationGames: DisplayText get() = DisplayText.Res(R.string.nav_destination_games)
    /** アイドル — 下のタブ・行き先の名前。imas-core の AppDestination::label と同じ文言にする (テストが見る) */
    val destinationIdols: DisplayText get() = DisplayText.Res(R.string.nav_destination_idols)
    /** みんなの投票 — 下のタブ・行き先の名前。imas-core の AppDestination::label と同じ文言にする (テストが見る) */
    val destinationPolls: DisplayText get() = DisplayText.Res(R.string.nav_destination_polls)
    /** Pデスク — 下のタブ・行き先の名前。imas-core の AppDestination::label と同じ文言にする (テストが見る)。P = プロデューサー */
    val destinationProduce: DisplayText get() = DisplayText.Res(R.string.nav_destination_produce)
    /** スケジュール — 下のタブ・行き先の名前。imas-core の AppDestination::label と同じ文言にする (テストが見る) */
    val destinationSchedule: DisplayText get() = DisplayText.Res(R.string.nav_destination_schedule)
    /** 楽曲 — 下のタブ・行き先の名前。imas-core の AppDestination::label と同じ文言にする (テストが見る) */
    val destinationSongs: DisplayText get() = DisplayText.Res(R.string.nav_destination_songs)
    /** 調べる — 下のタブ・行き先の名前。imas-core の AppDestination::label と同じ文言にする (テストが見る) */
    val destinationStats: DisplayText get() = DisplayText.Res(R.string.nav_destination_stats)
    /** タグの動き — 下のタブ・行き先の名前。imas-core の AppDestination::label と同じ文言にする (テストが見る) */
    val destinationTagActivity: DisplayText get() = DisplayText.Res(R.string.nav_destination_tag_activity)
    /** 年表 — 下のタブ・行き先の名前。imas-core の AppDestination::label と同じ文言にする (テストが見る) */
    val destinationTimeline: DisplayText get() = DisplayText.Res(R.string.nav_destination_timeline)
    /** {label} (未読 {count} 件) — 下のタブの未読の数の読み上げ。label はタブの名前 — 引数: label (string), count (int) */
    fun unreadA11y(label: String, count: Int): DisplayText = DisplayText.Res(R.string.nav_unread_a11y, listOf(label, count))
}
