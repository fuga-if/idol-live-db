// 生成物: i18n/catalog/produce.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/produce.json の文言。L10n.Produce から引く (iOS の L10n.Produce と同じ名前)。 */
object L10nProduce {
    /** ライブに「参加」を付けると、そのセトリの曲がここに集まります。 — 回収した曲の一覧が空のとき */
    val collectedEmptyMessage: DisplayText get() = DisplayText.Res(R.string.produce_collected_empty_message)
    /** まだ回収した楽曲がありません — 回収した曲の一覧が空のとき */
    val collectedEmptyTitle: DisplayText get() = DisplayText.Res(R.string.produce_collected_empty_title)
    /** 回収した楽曲 — 一覧の題 */
    val collectedSongs: DisplayText get() = DisplayText.Res(R.string.produce_collected_songs)
    /** ブランドを絞る: {brands} — Pデスクのブランドの札の読み上げ — 引数: brands (string) */
    fun deskBrandFilterA11y(brands: String): DisplayText = DisplayText.Res(R.string.produce_desk_brand_filter_a11y, listOf(brands))
    /** ライブの画面の「円盤」で記録できます。 — P デスクの画面 */
    val discEmptyMessage: DisplayText get() = DisplayText.Res(R.string.produce_disc_empty_message)
    /** 円盤の記録はまだありません — P デスクの画面 */
    val discEmptyTitle: DisplayText get() = DisplayText.Res(R.string.produce_disc_empty_title)
    /** Blu-ray・DVD を持っているライブ — P デスクの画面 */
    val discSubtitle: DisplayText get() = DisplayText.Res(R.string.produce_disc_subtitle)
    /** 円盤を持っているライブ — ライブの Blu-ray / DVD を持っているライブ */
    val discTitle: DisplayText get() = DisplayText.Res(R.string.produce_disc_title)
    /** Discord のロールを受け取る — サーバのロール */
    val discordLink: DisplayText get() = DisplayText.Res(R.string.produce_discord_link)
    /** 編集の協力者のロール — P デスクの画面 */
    val discordLinkDetail: DisplayText get() = DisplayText.Res(R.string.produce_discord_link_detail)
    /** Discord と連携できませんでした — P デスクの画面 */
    val discordLinkFailed: DisplayText get() = DisplayText.Res(R.string.produce_discord_link_failed)
    /** Discord を開いています — P デスクの画面 */
    val discordLinking: DisplayText get() = DisplayText.Res(R.string.produce_discord_linking)
    /** しらべる — 見出し。統計や年表などの入口 */
    val explore: DisplayText get() = DisplayText.Res(R.string.produce_explore)
    /** コールガイド — P デスクの画面 */
    val exploreCallGuide: DisplayText get() = DisplayText.Res(R.string.produce_explore_call_guide)
    /** 用語辞典 — P デスクの画面 */
    val exploreGlossary: DisplayText get() = DisplayText.Res(R.string.produce_explore_glossary)
    /** 歌詞の投稿状況 — 曲ごとに歌詞が投稿されているか */
    val exploreLyricCoverage: DisplayText get() = DisplayText.Res(R.string.produce_explore_lyric_coverage)
    /** 統計 — P デスクの画面 */
    val exploreStats: DisplayText get() = DisplayText.Res(R.string.produce_explore_stats)
    /** タグ — P デスクの画面 */
    val exploreTags: DisplayText get() = DisplayText.Res(R.string.produce_explore_tags)
    /** 年表 — P デスクの画面 */
    val exploreTimeline: DisplayText get() = DisplayText.Res(R.string.produce_explore_timeline)
    /** あなたの編集に Good が {count} 件届きました — Good は編集への「いいね」の名前 — 引数: count (count) */
    fun feedbackGoods(count: Int): DisplayText = DisplayText.Plural(R.plurals.produce_feedback_goods, count, listOf(count))
    /** ここ好き {count} — 歌詞の好きな所に付ける印 (ここ好き) の合計 — 引数: count (int) */
    fun feedbackLyricLikes(count: Int): DisplayText = DisplayText.Res(R.string.produce_feedback_lyric_likes, listOf(count))
    /** あなたが投稿した歌詞が {count} 曲公開されました — お知らせのカードの題 — 引数: count (count) */
    fun feedbackLyricsPublished(count: Int): DisplayText = DisplayText.Plural(R.plurals.produce_feedback_lyrics_published, count, listOf(count))
    /** {count} 公演のセトリ — P デスクの画面 — 引数: count (count) */
    fun feedbackSetlistShows(count: Int): DisplayText = DisplayText.Plural(R.plurals.produce_feedback_setlist_shows, count, listOf(count))
    /** 先週、あなたが入れたセトリが のべ {n} 人に見られました — P デスクの画面。Android は桁区切りを付けずに出す — 引数: n (int) */
    fun feedbackSetlistViewersPlain(n: Int): DisplayText = DisplayText.Res(R.string.produce_feedback_setlist_viewers_plain, listOf(n))
    /** すべて — 絞っていないときの値の読み上げ */
    val filterAllA11y: DisplayText get() = DisplayText.Res(R.string.produce_filter_all_a11y)
    /** すべてのブランド — P デスクの画面 */
    val filterAllBrands: DisplayText get() = DisplayText.Res(R.string.produce_filter_all_brands)
    /** 担当ブランドに合わせる — P デスクの画面 */
    val filterMyBrands: DisplayText get() = DisplayText.Res(R.string.produce_filter_my_brands)
    /** もっと前を見る — さかのぼって読み込むボタン */
    val loadMore: DisplayText get() = DisplayText.Res(R.string.produce_load_more)
    /** 読み込んでいます — P デスクの画面 */
    val loading: DisplayText get() = DisplayText.Res(R.string.produce_loading)
    /** Pデスクのメニュー — P デスクの画面 */
    val menuA11y: DisplayText get() = DisplayText.Res(R.string.produce_menu_a11y)
    /** プレイリスト — P デスクの画面 */
    val playlists: DisplayText get() = DisplayText.Res(R.string.produce_playlists)
    /** 曲を並べて Apple Music で続けて聴く — P デスクの画面 */
    val playlistsSubtitle: DisplayText get() = DisplayText.Res(R.string.produce_playlists_subtitle)
    /** 結果や締め切ったお題は一覧から見られます — お題のカード */
    val pollAllVotedSubtitle: DisplayText get() = DisplayText.Res(R.string.produce_poll_all_voted_subtitle)
    /** 開催中のお題はすべて投票済みです — お題のカード */
    val pollAllVotedTitle: DisplayText get() = DisplayText.Res(R.string.produce_poll_all_voted_title)
    /** 画面を開き直すと読み直します — お題のカード */
    val pollFailedSubtitle: DisplayText get() = DisplayText.Res(R.string.produce_poll_failed_subtitle)
    /** お題を読み込めませんでした — お題のカード */
    val pollFailedTitle: DisplayText get() = DisplayText.Res(R.string.produce_poll_failed_title)
    /** — 票 · — 候補 — お題のカード。読み込み中 (数はまだ無い) */
    val pollLoadingSubtitle: DisplayText get() = DisplayText.Res(R.string.produce_poll_loading_subtitle)
    /** お題を読み込んでいます — お題のカード。読み込み中 */
    val pollLoadingTitle: DisplayText get() = DisplayText.Res(R.string.produce_poll_loading_title)
    /** 締め切ったお題の結果や、新しいお題づくりは一覧から — お題のカード */
    val pollNoneSubtitle: DisplayText get() = DisplayText.Res(R.string.produce_poll_none_subtitle)
    /** いま開催中のお題はありません — お題のカード */
    val pollNoneTitle: DisplayText get() = DisplayText.Res(R.string.produce_poll_none_title)
    /** すべて既読にする — P デスクの画面 */
    val readAll: DisplayText get() = DisplayText.Res(R.string.produce_read_all)
    /** あなたの記録 — プロデュースのタブの節の見出し */
    val records: DisplayText get() = DisplayText.Res(R.string.produce_records)
    /** 参加ライブ — 記録のタイルの名前。上に数が出る */
    val recordsAttended: DisplayText get() = DisplayText.Res(R.string.produce_records_attended)
    /** 名刺入れ — 記録のタイルの名前。受け取った P名刺 */
    val recordsCardCase: DisplayText get() = DisplayText.Res(R.string.produce_records_card_case)
    /** 回収 — 記録のタイルの名前。ライブで生で聴いた曲 */
    val recordsCollected: DisplayText get() = DisplayText.Res(R.string.produce_records_collected)
    /** 投稿 — 記録のタイルの名前。自分が投稿・編集したもの */
    val recordsContributions: DisplayText get() = DisplayText.Res(R.string.produce_records_contributions)
    /** お気に入り — 記録のタイルの名前 */
    val recordsFavorites: DisplayText get() = DisplayText.Res(R.string.produce_records_favorites)
    /** 収支 — 記録のタイルの名前。上に使った額が出る */
    val recordsLedger: DisplayText get() = DisplayText.Res(R.string.produce_records_ledger)
    /** 習熟度 — 記録のタイルの名前 */
    val recordsMastery: DisplayText get() = DisplayText.Res(R.string.produce_records_mastery)
    /** 投票 — 記録のタイルの名前 */
    val recordsVotes: DisplayText get() = DisplayText.Res(R.string.produce_records_votes)
    /** 動き — みんなの編集の履歴を開く札 */
    val shortcutEdits: DisplayText get() = DisplayText.Res(R.string.produce_shortcut_edits)
    /** タグ一覧 — タグの一覧を開く札 */
    val shortcutTags: DisplayText get() = DisplayText.Res(R.string.produce_shortcut_tags)
    /** Pデスク — タブの画面の題 */
    val title: DisplayText get() = DisplayText.Res(R.string.produce_title)
    /** 公演の画面の「視聴」で記録できます。アーカイブ・円盤・レンタル、見た手段は問いません。 — P デスクの画面 */
    val watchedEmptyMessage: DisplayText get() = DisplayText.Res(R.string.produce_watched_empty_message)
    /** 視聴したライブはまだありません — P デスクの画面 */
    val watchedEmptyTitle: DisplayText get() = DisplayText.Res(R.string.produce_watched_empty_title)
    /** アーカイブ・円盤・レンタルで見たライブ — P デスクの画面 */
    val watchedSubtitle: DisplayText get() = DisplayText.Res(R.string.produce_watched_subtitle)
    /** 視聴したライブ — アーカイブなどで見たライブ */
    val watchedTitle: DisplayText get() = DisplayText.Res(R.string.produce_watched_title)
}
