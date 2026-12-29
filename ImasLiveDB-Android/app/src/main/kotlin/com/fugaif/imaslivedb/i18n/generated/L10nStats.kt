// 生成物: i18n/catalog/stats.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/stats.json の文言。L10n.Stats から引く (iOS の L10n.Stats と同じ名前)。 */
object L10nStats {
    /** 活動量 ・ 出演回数 — 統計 (回収) の画面 */
    val activityCast: DisplayText get() = DisplayText.Res(R.string.stats_activity_cast)
    /** 活動量 ・ 披露回数 — 統計 (回収) の画面 */
    val activitySongs: DisplayText get() = DisplayText.Res(R.string.stats_activity_songs)
    /** ブランド別の回収率 — 統計 (回収) の画面 */
    val byBrand: DisplayText get() = DisplayText.Res(R.string.stats_by_brand)
    /** ver違いは原曲にまとめて数えています。バーを押すと未回収の曲が見られます。 — 統計 (回収) の画面 */
    val byBrandFooter: DisplayText get() = DisplayText.Res(R.string.stats_by_brand_footer)
    /** この公演で聴けるかも — 統計 (回収) の画面 */
    val chance: DisplayText get() = DisplayText.Res(R.string.stats_chance)
    /** 過去に披露 — このあとに「12」「곡」と続く。その公演の出演者が過去に披露した未回収の曲 */
    val chancePrefix: DisplayText get() = DisplayText.Res(R.string.stats_chance_prefix)
    /** あなたの回収率 — 統計 (回収) の画面 */
    val collection: DisplayText get() = DisplayText.Res(R.string.stats_collection)
    /** 現地ライブで聴けた曲 — 統計 (回収) の画面 */
    val collectionHeard: DisplayText get() = DisplayText.Res(R.string.stats_collection_heard)
    /** 披露済みの曲 — ライブで歌われたことのある曲 */
    val collectionPerformed: DisplayText get() = DisplayText.Res(R.string.stats_collection_performed)
    /** ライブで披露された曲のうち {percent}% を回収 — 統計 (回収) の画面 — 引数: percent (int) */
    fun collectionPerformedNote(percent: Int): DisplayText = DisplayText.Res(R.string.stats_collection_performed_note, listOf(percent))
    /** カードでシェア — 統計 (回収) の画面 */
    val collectionShare: DisplayText get() = DisplayText.Res(R.string.stats_collection_share)
    /** イベント — データの件数の札 */
    val dbEvents: DisplayText get() = DisplayText.Res(R.string.stats_db_events)
    /** 年別 公演数 — 年ごとの公演の数の見出し */
    val dbShowsByYear: DisplayText get() = DisplayText.Res(R.string.stats_db_shows_by_year)
    /** コミュニティの熱量 — 見出し。人気・急上昇などの順位 */
    val heat: DisplayText get() = DisplayText.Res(R.string.stats_heat)
    /** 最新の動き — 統計 (回収) の画面 */
    val latest: DisplayText get() = DisplayText.Res(R.string.stats_latest)
    /** 最新公演 — 統計 (回収) の画面 */
    val latestBadge: DisplayText get() = DisplayText.Res(R.string.stats_latest_badge)
    /** セトリを見る — 統計 (回収) の画面 */
    val latestOpenSetlist: DisplayText get() = DisplayText.Res(R.string.stats_latest_open_setlist)
    /** セトリ {count}曲 — 統計 (回収) の画面 — 引数: count (count) */
    fun latestSetlistCount(count: Int): DisplayText = DisplayText.Plural(R.plurals.stats_latest_setlist_count, count, listOf(count))
    /** まだデータがありません — 統計 (回収) の画面 */
    val rankingEmpty: DisplayText get() = DisplayText.Res(R.string.stats_ranking_empty)
    /** お気に入りや再生が増えるとここにランキングが表示されます。 — みんなの曲ランキングが空のとき */
    val rankingEmptyMessageShort: DisplayText get() = DisplayText.Res(R.string.stats_ranking_empty_message_short)
    /** ランキングを取得できませんでした。通信を確かめてもう一度開いてください。 — みんなの曲ランキング */
    val rankingFailedCombined: DisplayText get() = DisplayText.Res(R.string.stats_ranking_failed_combined)
    /** お気に入り — 統計 (回収) の画面 */
    val rankingFavorites: DisplayText get() = DisplayText.Res(R.string.stats_ranking_favorites)
    /** フル再生 — 曲を最後まで再生した回数 */
    val rankingFull: DisplayText get() = DisplayText.Res(R.string.stats_ranking_full)
    /** 人気 — 統計 (回収) の画面 */
    val rankingPopular: DisplayText get() = DisplayText.Res(R.string.stats_ranking_popular)
    /** 試聴 — 統計 (回収) の画面 */
    val rankingPreview: DisplayText get() = DisplayText.Res(R.string.stats_ranking_preview)
    /** 曲のランキング — みんなの曲ランキングの画面の見出し */
    val rankingSection: DisplayText get() = DisplayText.Res(R.string.stats_ranking_section)
    /** {year}年{month}月{day}日から集計 — 統計 (回収) の画面 — 引数: year (string), month (int), day (int) */
    fun rankingSince(year: String, month: Int, day: Int): DisplayText = DisplayText.Res(R.string.stats_ranking_since, listOf(year, month, day))
    /** 今週 — 急上昇の行の下の段 */
    val rankingThisWeek: DisplayText get() = DisplayText.Res(R.string.stats_ranking_this_week)
    /** みんなの曲ランキング — 統計 (回収) の画面 */
    val rankingTitle: DisplayText get() = DisplayText.Res(R.string.stats_ranking_title)
    /** 急上昇 — 統計 (回収) の画面 */
    val rankingTrending: DisplayText get() = DisplayText.Res(R.string.stats_ranking_trending)
    /** マスタ規模 ・ ブランド別楽曲数 — 統計 (回収) の画面 */
    val scaleBrandSongs: DisplayText get() = DisplayText.Res(R.string.stats_scale_brand_songs)
    /** 全体 — 統計 (回収) の画面 */
    val scopeAll: DisplayText get() = DisplayText.Res(R.string.stats_scope_all)
    /** 全ブランド — 統計 (回収) の画面 */
    val scopeAllBrands: DisplayText get() = DisplayText.Res(R.string.stats_scope_all_brands)
    /** 担当のオリ曲 — 統計 (回収) の画面 */
    val scopeMyPick: DisplayText get() = DisplayText.Res(R.string.stats_scope_my_pick)
    /** すべて見る — 統計 (回収) の画面 */
    val seeAll: DisplayText get() = DisplayText.Res(R.string.stats_see_all)
    /** 画像{count}枚とリンクをシェア — 回収をシェアする画面のボタン — 引数: count (count) */
    fun shareActionBoth(count: Int): DisplayText = DisplayText.Plural(R.plurals.stats_share_action_both, count, listOf(count))
    /** 画像{count}枚をシェア — 回収をシェアする画面のボタン — 引数: count (count) */
    fun shareActionImages(count: Int): DisplayText = DisplayText.Plural(R.plurals.stats_share_action_images, count, listOf(count))
    /** リンクをシェア — 回収をシェアする画面のボタン */
    val shareActionLink: DisplayText get() = DisplayText.Res(R.string.stats_share_action_link)
    /** 全曲 — シェアの画像の中の文字 */
    val shareImageAll: DisplayText get() = DisplayText.Res(R.string.stats_share_image_all)
    /** 現地で聴けた曲 — シェアの画像の中の文字 */
    val shareImageHeard: DisplayText get() = DisplayText.Res(R.string.stats_share_image_heard)
    /** ライブで聴けた曲 — シェアの画像の中の文字。配信の参加も数える設定のとき */
    val shareImageHeardAny: DisplayText get() = DisplayText.Res(R.string.stats_share_image_heard_any)
    /** 回収できる曲　{count}曲 — シェアの画像の中の文字 — 引数: count (count) */
    fun shareImageList(count: Int): DisplayText = DisplayText.Plural(R.plurals.stats_share_image_list, count, listOf(count))
    /** 回収できる曲　{all}曲のうち、披露の多い{shown}曲 — シェアの画像の中の文字。全部は載らないとき — 引数: all (int), shown (int) */
    fun shareImageListPart(all: Int, shown: Int): DisplayText = DisplayText.Res(R.string.stats_share_image_list_part, listOf(all, shown))
    /** 披露済み — シェアの画像の中の文字 */
    val shareImagePerformed: DisplayText get() = DisplayText.Res(R.string.stats_share_image_performed)
    /** 回収率の画像 — 回収をシェアする画面の画像の読み上げ */
    val shareImageRate: DisplayText get() = DisplayText.Res(R.string.stats_share_image_rate)
    /** {name}の未回収 — シェアの画像の中の文字の題。name はブランドの名前など — 引数: name (string) */
    fun shareImageUncollected(name: String): DisplayText = DisplayText.Res(R.string.stats_share_image_uncollected, listOf(name))
    /** リンクも付ける — 回収をシェアする画面 */
    val shareLink: DisplayText get() = DisplayText.Res(R.string.stats_share_link)
    /** リンクを知っている人は、Webで未回収の曲を全部見られます。参加した公演は出ません。 — 回収をシェアする画面。リンクを付けると誰に何が見えるか */
    val shareLinkNote: DisplayText get() = DisplayText.Res(R.string.stats_share_link_note)
    /** ログインすると、リンクも付けられます。 — 回収をシェアする画面。ログインしていないとき */
    val shareLinkSignedOut: DisplayText get() = DisplayText.Res(R.string.stats_share_link_signed_out)
    /** リンクを作れませんでした。少し時間をおいてもう一度試してください。 — 回収をシェアする画面 */
    val shareLinkFailed: DisplayText get() = DisplayText.Res(R.string.stats_share_link_failed)
    /** 置けるリンクの数がいっぱいです。使っていないリンクを消してください。 — 回収をシェアする画面 */
    val shareLinkFull: DisplayText get() = DisplayText.Res(R.string.stats_share_link_full)
    /** シェアしたリンク — 回収をシェアする画面。作ったリンクの一覧 */
    val shareLinks: DisplayText get() = DisplayText.Res(R.string.stats_share_links)
    /** {count}件 — 回収をシェアする画面 — 引数: count (count) */
    fun shareLinksCount(count: Int): DisplayText = DisplayText.Plural(R.plurals.stats_share_links_count, count, listOf(count))
    /** 消す — 回収をシェアする画面 */
    val shareLinksDelete: DisplayText get() = DisplayText.Res(R.string.stats_share_links_delete)
    /** 消せませんでした。少し時間をおいてもう一度試してください。 — 回収をシェアする画面 */
    val shareLinksDeleteFailed: DisplayText get() = DisplayText.Res(R.string.stats_share_links_delete_failed)
    /** シェアしたリンクはありません — 回収をシェアする画面 */
    val shareLinksEmpty: DisplayText get() = DisplayText.Res(R.string.stats_share_links_empty)
    /** リンクを読み込めませんでした。通信を確かめてもう一度開いてください。 — 回収をシェアする画面 */
    val shareLinksFailed: DisplayText get() = DisplayText.Res(R.string.stats_share_links_failed)
    /** 名前あり — 回収をシェアする画面。名前を出しているリンク */
    val shareLinksNamed: DisplayText get() = DisplayText.Res(R.string.stats_share_links_named)
    /** 消すと、リンクを開いても見られなくなります。反映まで1分ほどかかることがあります。 — 回収をシェアする画面 */
    val shareLinksNote: DisplayText get() = DisplayText.Res(R.string.stats_share_links_note)
    /** 名前を出す — 回収をシェアする画面 */
    val shareName: DisplayText get() = DisplayText.Res(R.string.stats_share_name)
    /** ブログの名前を、画像とリンク先に出します。 — 回収をシェアする画面 */
    val shareNameNote: DisplayText get() = DisplayText.Res(R.string.stats_share_name_note)
    /** 未回収の曲の範囲 — 回収をシェアする画面 */
    val shareScope: DisplayText get() = DisplayText.Res(R.string.stats_share_scope)
    /** 回収をシェア — 回収をシェアする画面の題 */
    val shareTitle: DisplayText get() = DisplayText.Res(R.string.stats_share_title)
    /** {songs}曲 — 未回収の曲の数 — 引数: songs (int) */
    fun songCount(songs: Int): DisplayText = DisplayText.Res(R.string.stats_song_count, listOf(songs))
    /** 回収ダッシュボード — 画面の題 */
    val title: DisplayText get() = DisplayText.Res(R.string.stats_title)
    /** まだ生で聴けていない曲 — 統計 (回収) の画面 */
    val uncollected: DisplayText get() = DisplayText.Res(R.string.stats_uncollected)
    /** 全曲（{percent}%） — 回収率 — 引数: percent (int) */
    fun uncollectedAllPercent(percent: Int): DisplayText = DisplayText.Res(R.string.stats_uncollected_all_percent, listOf(percent))
    /** コンプリート！ — 統計 (回収) の画面 */
    val uncollectedComplete: DisplayText get() = DisplayText.Res(R.string.stats_uncollected_complete)
    /** ここにある曲はすべて生で聴けています。 — 統計 (回収) の画面 */
    val uncollectedCompleteMessage: DisplayText get() = DisplayText.Res(R.string.stats_uncollected_complete_message)
    /** 担当曲はコンプリート！ — 統計 (回収) の画面 */
    val uncollectedCompleteMyPick: DisplayText get() = DisplayText.Res(R.string.stats_uncollected_complete_my_pick)
    /** 未回収曲を読み込めませんでした — 統計 (回収) の画面 */
    val uncollectedFailed: DisplayText get() = DisplayText.Res(R.string.stats_uncollected_failed)
    /** もう一度開いてください。 — 統計 (回収) の画面 */
    val uncollectedFailedMessage: DisplayText get() = DisplayText.Res(R.string.stats_uncollected_failed_message)
    /** 参加ライブを記録すると、未回収曲がここに並びます。 — 統計 (回収) の画面 */
    val uncollectedHintAll: DisplayText get() = DisplayText.Res(R.string.stats_uncollected_hint_all)
    /** 参加ライブを記録すると、担当のオリ曲の回収状況がここに出ます。 — 統計 (回収) の画面 */
    val uncollectedHintMyPick: DisplayText get() = DisplayText.Res(R.string.stats_uncollected_hint_my_pick)
    /** 担当 {collected}/{total} — 担当の曲の回収した数/全部の数 — 引数: collected (int), total (int) */
    fun uncollectedMyPickCount(collected: Int, total: Int): DisplayText = DisplayText.Res(R.string.stats_uncollected_my_pick_count, listOf(collected, total))
    /** 担当がその曲の原曲を歌っているものを数えます。ソロVer. などの ver 違いだけで歌っている曲は入りません。 — 統計 (回収) の画面 */
    val uncollectedMyPickNote: DisplayText get() = DisplayText.Res(R.string.stats_uncollected_my_pick_note)
    /** 未回収曲はありません — 統計 (回収) の画面 */
    val uncollectedNone: DisplayText get() = DisplayText.Res(R.string.stats_uncollected_none)
    /** 回収できる曲 — 統計 (回収) の画面 */
    val uncollectedPerformed: DisplayText get() = DisplayText.Res(R.string.stats_uncollected_performed)
    /** ライブで披露されたことのある曲です。披露の多い順。 — 統計 (回収) の画面 */
    val uncollectedPerformedFooter: DisplayText get() = DisplayText.Res(R.string.stats_uncollected_performed_footer)
    /** 披露済み（{percent}%） — 回収率 — 引数: percent (int) */
    fun uncollectedPerformedPercent(percent: Int): DisplayText = DisplayText.Res(R.string.stats_uncollected_performed_percent, listOf(percent))
    /** {name}の未回収 — name はブランドの名前など — 引数: name (string) */
    fun uncollectedTitle(name: String): DisplayText = DisplayText.Res(R.string.stats_uncollected_title, listOf(name))
    /** {name}の未回収 {count}曲 — name はブランドの名前など — 引数: name (string), count (int) */
    fun uncollectedTitleCount(name: String, count: Int): DisplayText = DisplayText.Res(R.string.stats_uncollected_title_count, listOf(name, count))
    /** まだ披露されていない曲 — 統計 (回収) の画面 */
    val uncollectedUnperformed: DisplayText get() = DisplayText.Res(R.string.stats_uncollected_unperformed)
    /** リアルライブでまだ一度も披露されていない曲です。 — 統計 (回収) の画面 */
    val uncollectedUnperformedFooter: DisplayText get() = DisplayText.Res(R.string.stats_uncollected_unperformed_footer)
    /** ユニットVer.・Game Size などの ver 違いは原曲にまとめて数えます。どれか 1 つを生で聴けば回収です。 — 統計 (回収) の画面 */
    val uncollectedVariantsNote: DisplayText get() = DisplayText.Res(R.string.stats_uncollected_variants_note)
    /** 本 — 折ったサイリウムの本数の単位 */
    val unitGlowsticks: DisplayText get() = DisplayText.Res(R.string.stats_unit_glowsticks)
    /** 回披露 — 披露回数の単位 */
    val unitPerformed: DisplayText get() = DisplayText.Res(R.string.stats_unit_performed)
    /** 公演 — 出演した公演の数の単位 */
    val unitShows: DisplayText get() = DisplayText.Res(R.string.stats_unit_shows)
    /** 曲 — 数の単位 */
    val unitSongs: DisplayText get() = DisplayText.Res(R.string.stats_unit_songs)
    /** 回 — 数の単位 */
    val unitTimes: DisplayText get() = DisplayText.Res(R.string.stats_unit_times)
    /** 未披露 — 一度も披露されていない曲の札 */
    val unperformed: DisplayText get() = DisplayText.Res(R.string.stats_unperformed)
    /** ver違い — ソロVer. など、同じ原曲の別バージョン */
    val variants: DisplayText get() = DisplayText.Res(R.string.stats_variants)
    /** ver違い {count} — ソロVer. など、同じ原曲の別バージョンの数 — 引数: count (int) */
    fun variantsCount(count: Int): DisplayText = DisplayText.Res(R.string.stats_variants_count, listOf(count))
    /** {count}曲・すべて未回収 — 統計 (回収) の画面 — 引数: count (count) */
    fun variantsUncollected(count: Int): DisplayText = DisplayText.Plural(R.plurals.stats_variants_uncollected, count, listOf(count))
}
