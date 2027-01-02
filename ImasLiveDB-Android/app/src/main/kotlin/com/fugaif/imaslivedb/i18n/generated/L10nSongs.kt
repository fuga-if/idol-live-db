// 生成物: i18n/catalog/songs.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/songs.json の文言。L10n.Songs から引く (iOS の L10n.Songs と同じ名前)。 */
object L10nSongs {
    /** 曲を追加 — 楽曲の画面 */
    val add: DisplayText get() = DisplayText.Res(R.string.songs_add)
    /** 編曲 — 楽曲の画面 */
    val arranger: DisplayText get() = DisplayText.Res(R.string.songs_arranger)
    /** 手拍子を指定 — 読み上げ */
    val callClapSetA11y: DisplayText get() = DisplayText.Res(R.string.songs_call_clap_set_a11y)
    /** コール表の画像から下書き — ファンが作ったコール表の画像を読む */
    val callFromImage: DisplayText get() = DisplayText.Res(R.string.songs_call_from_image)
    /** 行末 — 行の終わりに付いたコールの札 */
    val callLineEnd: DisplayText get() = DisplayText.Res(R.string.songs_call_line_end)
    /** ペンライト — 曲の詳細 */
    val callPenlight: DisplayText get() = DisplayText.Res(R.string.songs_call_penlight)
    /** ズレ — 歌詞が変わって掛かる場所がずれたコールの札 */
    val callStaleBadge: DisplayText get() = DisplayText.Res(R.string.songs_call_stale_badge)
    /** コール — 曲の詳細 */
    val callTitle: DisplayText get() = DisplayText.Res(R.string.songs_call_title)
    /** 歌詞サイトや他のサービスから写した歌詞は、公開後でも削除します。 — 曲の詳細 */
    val colophonNote: DisplayText get() = DisplayText.Res(R.string.songs_colophon_note)
    /** 公開する — 曲の詳細 */
    val colophonPublish: DisplayText get() = DisplayText.Res(R.string.songs_colophon_publish)
    /** この歌詞を報告 — 曲の詳細 */
    val colophonReport: DisplayText get() = DisplayText.Res(R.string.songs_colophon_report)
    /** 運営が確認し、必要なら非公開にします。 — 曲の詳細 */
    val colophonReportMessage: DisplayText get() = DisplayText.Res(R.string.songs_colophon_report_message)
    /** 1 つ前の版に戻す — 曲の詳細 */
    val colophonRestore: DisplayText get() = DisplayText.Res(R.string.songs_colophon_restore)
    /** 送れませんでした — 失敗の見出し */
    val colophonSendFailed: DisplayText get() = DisplayText.Res(R.string.songs_colophon_send_failed)
    /** 報告を送りました — 曲の詳細 */
    val colophonSent: DisplayText get() = DisplayText.Res(R.string.songs_colophon_sent)
    /** ありがとうございます。運営が確認します。 — 曲の詳細 */
    val colophonSentMessage: DisplayText get() = DisplayText.Res(R.string.songs_colophon_sent_message)
    /** 非公開にする — 曲の詳細 */
    val colophonUnpublish: DisplayText get() = DisplayText.Res(R.string.songs_colophon_unpublish)
    /** タグ・動画・投票にはログインが必要です — 曲の詳細 */
    val communitySignIn: DisplayText get() = DisplayText.Res(R.string.songs_community_sign_in)
    /** この曲が好きな人にはこれも — 曲の詳細 */
    val communitySimilarTitle: DisplayText get() = DisplayText.Res(R.string.songs_community_similar_title)
    /** 「{tag}」の記事を読む — 読み上げ — 引数: tag (string) */
    fun communityTagArticleA11y(tag: String): DisplayText = DisplayText.Res(R.string.songs_community_tag_article_a11y, listOf(tag))
    /** 作曲 — 楽曲の画面 */
    val composer: DisplayText get() = DisplayText.Res(R.string.songs_composer)
    /** {count}曲 — 楽曲の画面 — 引数: count (count) */
    fun count(count: Int): DisplayText = DisplayText.Plural(R.plurals.songs_count, count, listOf(count))
    /** ブランド別の掲載率 — 曲の詳細 */
    val coverageByBrand: DisplayText get() = DisplayText.Res(R.string.songs_coverage_by_brand)
    /** 歌詞のある曲 / 投稿できる曲。ブランドを押すと、歌詞のある曲の一覧が開きます。 — 曲の詳細 */
    val coverageByBrandNote: DisplayText get() = DisplayText.Res(R.string.songs_coverage_by_brand_note)
    /** 投稿できる曲 — 曲の詳細 */
    val coverageEligible: DisplayText get() = DisplayText.Res(R.string.songs_coverage_eligible)
    /** 歌詞の投稿状況を取得できませんでした。 — 曲の詳細 */
    val coverageFailed: DisplayText get() = DisplayText.Res(R.string.songs_coverage_failed)
    /** 投稿できるのはアイドルマスターシリーズのオリジナル曲です (カバー曲と別バージョンは数えていません)。公開の反映は 30 分ほど遅れることがあります。 — 曲の詳細 */
    val coverageNoteEligible: DisplayText get() = DisplayText.Res(R.string.songs_coverage_note_eligible)
    /** 歌詞はみんなの投稿で増えています。曲の歌詞タブから、CD の歌詞カードなどを見て投稿できます。 — 曲の詳細 */
    val coverageNotePost: DisplayText get() = DisplayText.Res(R.string.songs_coverage_note_post)
    /** 掲載率 — 投稿できる曲のうち歌詞のある曲の割合 */
    val coverageRate: DisplayText get() = DisplayText.Res(R.string.songs_coverage_rate)
    /** 公開された歌詞の内訳 — 曲の詳細 */
    val coverageShare: DisplayText get() = DisplayText.Res(R.string.songs_coverage_share)
    /** 歌詞のある {total} 曲のうち、そのブランドの曲の割合 — 曲の詳細 — 引数: total (int) */
    fun coverageShareNote(total: Int): DisplayText = DisplayText.Res(R.string.songs_coverage_share_note, listOf(total))
    /** 歌詞のある曲 — 一覧の題 */
    val coverageSongs: DisplayText get() = DisplayText.Res(R.string.songs_coverage_songs)
    /** 歌詞のある曲（{brand}） — 一覧の題 — 引数: brand (string) */
    fun coverageSongsBrand(brand: String): DisplayText = DisplayText.Res(R.string.songs_coverage_songs_brand, listOf(brand))
    /** 歌詞の投稿状況 — 画面の題 */
    val coverageTitle: DisplayText get() = DisplayText.Res(R.string.songs_coverage_title)
    /** 歌詞あり — 曲の詳細 */
    val coverageWithLyrics: DisplayText get() = DisplayText.Res(R.string.songs_coverage_with_lyrics)
    /** カード所持 — KAMISABI のカードを持っている印。幅が狭い */
    val detailCard: DisplayText get() = DisplayText.Res(R.string.songs_detail_card)
    /** カード所持を記録 — 読み上げ */
    val detailCardAddA11y: DisplayText get() = DisplayText.Res(R.string.songs_detail_card_add_a11y)
    /** カード所持済み — 読み上げ */
    val detailCardOwnedA11y: DisplayText get() = DisplayText.Res(R.string.songs_detail_card_owned_a11y)
    /** この楽曲を編集 — 曲の詳細 */
    val detailEdit: DisplayText get() = DisplayText.Res(R.string.songs_detail_edit)
    /** Apple Musicで開く — 曲の詳細 */
    val detailOpenAppleMusic: DisplayText get() = DisplayText.Res(R.string.songs_detail_open_apple_music)
    /** 歌唱アイドル {count} 人を見る — 畳んだ名義を押したときの操作の読み上げ — 引数: count (count) */
    fun detailOpenSingersA11y(count: Int): DisplayText = DisplayText.Plural(R.plurals.songs_detail_open_singers_a11y, count, listOf(count))
    /** Spotifyで開く — 曲の詳細 */
    val detailOpenSpotify: DisplayText get() = DisplayText.Res(R.string.songs_detail_open_spotify)
    /** 試聴 {preview} 回 · フル {full} 回 — みんなが曲を鳴らした回数。数は桁区切り済み — 引数: preview (string), full (string) */
    fun detailPlayCountsLine(preview: String, full: String): DisplayText = DisplayText.Res(R.string.songs_detail_play_counts_line, listOf(preview, full))
    /** Spotifyで開けませんでした — 曲の詳細 */
    val detailSpotifyFailed: DisplayText get() = DisplayText.Res(R.string.songs_detail_spotify_failed)
    /** Spotify でこの曲が見つかりませんでした。 — 曲の詳細 */
    val detailSpotifyNotFound: DisplayText get() = DisplayText.Res(R.string.songs_detail_spotify_not_found)
    /** 情報・歌唱 — 曲詳細のタブ */
    val detailTabInfo: DisplayText get() = DisplayText.Res(R.string.songs_detail_tab_info)
    /** {label}は YYYY-MM-DD 形式で入力してください — label は項目の名前 — 引数: label (string) */
    fun editBadDate(label: String): DisplayText = DisplayText.Res(R.string.songs_edit_bad_date, listOf(label))
    /** 再生時間は秒数 (整数) で入力してください — 楽曲の画面 */
    val editBadDuration: DisplayText get() = DisplayText.Res(R.string.songs_edit_bad_duration)
    /** 基本情報 — 楽曲の画面 */
    val editBasic: DisplayText get() = DisplayText.Res(R.string.songs_edit_basic)
    /** CD 発売日 — 楽曲の画面 */
    val editCdDate: DisplayText get() = DisplayText.Res(R.string.songs_edit_cd_date)
    /** CD 発売日 (YYYY-MM-DD) — 入力欄 */
    val editCdDateField: DisplayText get() = DisplayText.Res(R.string.songs_edit_cd_date_field)
    /** CD / その他 — 楽曲の画面 */
    val editCdOther: DisplayText get() = DisplayText.Res(R.string.songs_edit_cd_other)
    /** Apple Music 関連を全て空にする — 楽曲の画面 */
    val editClearApple: DisplayText get() = DisplayText.Res(R.string.songs_edit_clear_apple)
    /** 誤紐付けで他の曲が再生されるときに使う。サブスク未配信の曲はクリアすべき。 — 楽曲の画面 */
    val editClearAppleFooter: DisplayText get() = DisplayText.Res(R.string.songs_edit_clear_apple_footer)
    /** 誤紐付けの修正 — 別の曲の Apple Music の情報が付いているときに消す欄の見出し */
    val editClearAppleHeader: DisplayText get() = DisplayText.Res(R.string.songs_edit_clear_apple_header)
    /** 制作情報 — 楽曲の画面 */
    val editCredits: DisplayText get() = DisplayText.Res(R.string.songs_edit_credits)
    /** 再生時間 (秒) — 楽曲の画面 */
    val editDuration: DisplayText get() = DisplayText.Res(R.string.songs_edit_duration)
    /** 初出 — 楽曲の画面 */
    val editFirstAppearance: DisplayText get() = DisplayText.Res(R.string.songs_edit_first_appearance)
    /** 初出 (YYYY-MM-DD) — 入力欄 */
    val editFirstAppearanceDate: DisplayText get() = DisplayText.Res(R.string.songs_edit_first_appearance_date)
    /** 初出の補足 (例: TVアニメ第14話 新OP) — 入力欄 */
    val editFirstAppearanceNoteField: DisplayText get() = DisplayText.Res(R.string.songs_edit_first_appearance_note_field)
    /** 歌詞 URL — 楽曲の画面 */
    val editLyricsUrl: DisplayText get() = DisplayText.Res(R.string.songs_edit_lyrics_url)
    /** Apple Music ID を設定する場合は artwork URL も必須です (一覧のジャケ写表示に使います) — 楽曲の画面 */
    val editNeedArtwork: DisplayText get() = DisplayText.Res(R.string.songs_edit_need_artwork)
    /** 歌唱アイドルを 1 名以上選択してください — 楽曲の画面 */
    val editNeedSinger: DisplayText get() = DisplayText.Res(R.string.songs_edit_need_singer)
    /** タイトルを入力してください — 楽曲の画面 */
    val editNeedTitle: DisplayText get() = DisplayText.Res(R.string.songs_edit_need_title)
    /** 補足 (例: ミリシタ 1 周年記念楽曲) — 入力欄 */
    val editNoteField: DisplayText get() = DisplayText.Res(R.string.songs_edit_note_field)
    /** 保存すると、この編集は「最近の編集」に記録されます。 — 画面の下の説明 */
    val editRecordedFooter: DisplayText get() = DisplayText.Res(R.string.songs_edit_recorded_footer)
    /** 曲編集 — 楽曲の画面 */
    val editScreen: DisplayText get() = DisplayText.Res(R.string.songs_edit_screen)
    /** 歌唱表記 (例: 春香・千早) — 入力欄 */
    val editSingerLabelField: DisplayText get() = DisplayText.Res(R.string.songs_edit_singer_label_field)
    /** 歌唱アイドル — 楽曲の画面 */
    val editSingers: DisplayText get() = DisplayText.Res(R.string.songs_edit_singers)
    /** 歌唱アイドル ({count}) — 選んだ人数を付けた入力欄の名前 — 引数: count (int) */
    fun editSingersCount(count: Int): DisplayText = DisplayText.Res(R.string.songs_edit_singers_count, listOf(count))
    /** 一覧でアイコンを出すために必要です。ソロ曲なら 1 名、ユニット曲なら全員を選んでください。 — 楽曲の画面 */
    val editSingersFooter: DisplayText get() = DisplayText.Res(R.string.songs_edit_singers_footer)
    /** 歌唱アイドルを選択 — まだ選んでいないときの表示 */
    val editSingersPick: DisplayText get() = DisplayText.Res(R.string.songs_edit_singers_pick)
    /** 配信開始日 — 楽曲の画面 */
    val editStreamingDate: DisplayText get() = DisplayText.Res(R.string.songs_edit_streaming_date)
    /** 配信開始日 (YYYY-MM-DD) — 入力欄 */
    val editStreamingDateField: DisplayText get() = DisplayText.Res(R.string.songs_edit_streaming_date_field)
    /** タイトル — 楽曲の画面 */
    val editTitle: DisplayText get() = DisplayText.Res(R.string.songs_edit_title)
    /** タイトル (カナ) — 楽曲の画面 */
    val editTitleKana: DisplayText get() = DisplayText.Res(R.string.songs_edit_title_kana)
    /** 種別 — 楽曲の画面 */
    val editType: DisplayText get() = DisplayText.Res(R.string.songs_edit_type)
    /** ユニット名 — 楽曲の画面 */
    val editUnitName: DisplayText get() = DisplayText.Res(R.string.songs_edit_unit_name)
    /** 未指定 — 楽曲の画面 */
    val editUnset: DisplayText get() = DisplayText.Res(R.string.songs_edit_unset)
    /** アルバム — 楽曲の画面 */
    val filterAlbums: DisplayText get() = DisplayText.Res(R.string.songs_filter_albums)
    /** すべて — 絞らない */
    val filterAll: DisplayText get() = DisplayText.Res(R.string.songs_filter_all)
    /** すべてのライブ — 楽曲の画面 */
    val filterAllLives: DisplayText get() = DisplayText.Res(R.string.songs_filter_all_lives)
    /** 昇順 — 楽曲の画面 */
    val filterAscending: DisplayText get() = DisplayText.Res(R.string.songs_filter_ascending)
    /** 配信中 — 楽曲の画面 */
    val filterAvailable: DisplayText get() = DisplayText.Res(R.string.songs_filter_available)
    /** フィルタに戻る — 絞り込みの中のページの戻るボタン */
    val filterBackA11y: DisplayText get() = DisplayText.Res(R.string.songs_filter_back_a11y)
    /** CDシリーズで絞る — 画面の題 */
    val filterByCd: DisplayText get() = DisplayText.Res(R.string.songs_filter_by_cd)
    /** ライブで絞る — 画面の題 */
    val filterByLive: DisplayText get() = DisplayText.Res(R.string.songs_filter_by_live)
    /** 名前で選ぶ — 楽曲の画面 */
    val filterByName: DisplayText get() = DisplayText.Res(R.string.songs_filter_by_name)
    /** タグで絞り込み — 楽曲の画面 */
    val filterByTag: DisplayText get() = DisplayText.Res(R.string.songs_filter_by_tag)
    /** CD名・シリーズ名 — 検索欄の薄い文字 */
    val filterCdPrompt: DisplayText get() = DisplayText.Res(R.string.songs_filter_cd_prompt)
    /** CDシリーズ — 楽曲の画面 */
    val filterCdSeries: DisplayText get() = DisplayText.Res(R.string.songs_filter_cd_series)
    /** 選択をすべて解除 — 選んだアイドルを全部外す行 */
    val filterClearSelection: DisplayText get() = DisplayText.Res(R.string.songs_filter_clear_selection)
    /** 作詞・作曲・編曲 — 楽曲の画面 */
    val filterCreators: DisplayText get() = DisplayText.Res(R.string.songs_filter_creators)
    /** 降順 — 楽曲の画面 */
    val filterDescending: DisplayText get() = DisplayText.Res(R.string.songs_filter_descending)
    /** 方向 — 楽曲の画面 */
    val filterDirection: DisplayText get() = DisplayText.Res(R.string.songs_filter_direction)
    /** 既定 — 並びの向き。昇順・降順 と並ぶ */
    val filterDirectionDefault: DisplayText get() = DisplayText.Res(R.string.songs_filter_direction_default)
    /** お気に入りのみ — 楽曲の画面 */
    val filterFavoriteOnly: DisplayText get() = DisplayText.Res(R.string.songs_filter_favorite_only)
    /** ライブ限定曲を隠す — 楽曲の画面 */
    val filterHideLiveOnly: DisplayText get() = DisplayText.Res(R.string.songs_filter_hide_live_only)
    /** セトリにしか無い曲(カバー等)を一覧から隠します。既定 ON — 楽曲の画面 */
    val filterHideLiveOnlyNote: DisplayText get() = DisplayText.Res(R.string.songs_filter_hide_live_only_note)
    /** アイドル名 / CV名で絞り込み — アイドルを探す欄の案内 */
    val filterIdolPrompt: DisplayText get() = DisplayText.Res(R.string.songs_filter_idol_prompt)
    /** KAMISABI収録のみ — 絞り込みの切り替え */
    val filterKamisabiIncluded: DisplayText get() = DisplayText.Res(R.string.songs_filter_kamisabi_included)
    /** 音楽カードゲーム KAMISABI にカードがある曲だけ表示 — 絞り込みの説明 */
    val filterKamisabiIncludedNote: DisplayText get() = DisplayText.Res(R.string.songs_filter_kamisabi_included_note)
    /** 表示形式 — 楽曲の画面 */
    val filterListMode: DisplayText get() = DisplayText.Res(R.string.songs_filter_list_mode)
    /** ライブ名・会場・年 — 検索欄の薄い文字 */
    val filterLivePrompt: DisplayText get() = DisplayText.Res(R.string.songs_filter_live_prompt)
    /** 歌詞がある曲のみ — 楽曲の画面 */
    val filterLyricsOnly: DisplayText get() = DisplayText.Res(R.string.songs_filter_lyrics_only)
    /** 歌詞が登録されている曲だけを表示します (通信が必要)。 — 絞り込みの説明 */
    val filterLyricsOnlyFooter: DisplayText get() = DisplayText.Res(R.string.songs_filter_lyrics_only_footer)
    /** マイマーク — 自分で付けた印 (担当・お気に入り・メモ) */
    val filterMyMarks: DisplayText get() = DisplayText.Res(R.string.songs_filter_my_marks)
    /** チェック ON で AND 条件絞り込み — 楽曲の画面 */
    val filterMyMarksFooter: DisplayText get() = DisplayText.Res(R.string.songs_filter_my_marks_footer)
    /** 担当アイドルの曲のみ — 楽曲の画面 */
    val filterMyPickOnly: DisplayText get() = DisplayText.Res(R.string.songs_filter_my_pick_only)
    /** 担当アイドルが歌唱者にいる曲だけ表示 — 絞り込みの説明 */
    val filterMyPickOnlyNote: DisplayText get() = DisplayText.Res(R.string.songs_filter_my_pick_only_note)
    /** 名前 — 楽曲の画面 */
    val filterName: DisplayText get() = DisplayText.Res(R.string.songs_filter_name)
    /** 名前を入力 — 楽曲の画面 */
    val filterNamePrompt: DisplayText get() = DisplayText.Res(R.string.songs_filter_name_prompt)
    /** {names} 他{count} — 選んだ名前の要約。2 つより多いとき — 引数: names (string), count (int) */
    fun filterNamesMore(names: String, count: Int): DisplayText = DisplayText.Res(R.string.songs_filter_names_more, listOf(names, count))
    /** なし — 絞らない */
    val filterNone: DisplayText get() = DisplayText.Res(R.string.songs_filter_none)
    /** メモがある曲のみ — 楽曲の画面 */
    val filterNoteOnly: DisplayText get() = DisplayText.Res(R.string.songs_filter_note_only)
    /** リミックスを含む — 絞り込みの切り替え */
    val filterRemixes: DisplayText get() = DisplayText.Res(R.string.songs_filter_remixes)
    /** アレンジ・リミックス曲を表示 — 絞り込みの説明 */
    val filterRemixesNote: DisplayText get() = DisplayText.Res(R.string.songs_filter_remixes_note)
    /** シリーズ — 楽曲の画面 */
    val filterSeries: DisplayText get() = DisplayText.Res(R.string.songs_filter_series)
    /** サービス — 楽曲の画面 */
    val filterService: DisplayText get() = DisplayText.Res(R.string.songs_filter_service)
    /** 「カバー・外部」を表示 — 楽曲の画面 */
    val filterShowOther: DisplayText get() = DisplayText.Res(R.string.songs_filter_show_other)
    /** カバーや、共演した作品の曲。既定では隠しています — 楽曲の画面 */
    val filterShowOtherNote: DisplayText get() = DisplayText.Res(R.string.songs_filter_show_other_note)
    /** 歌唱 — 楽曲の画面 */
    val filterSinger: DisplayText get() = DisplayText.Res(R.string.songs_filter_singer)
    /** アイドル ({count}) — 歌唱アイドルを選ぶページの題。count は選んだ数 — 引数: count (int) */
    fun filterSingersCount(count: Int): DisplayText = DisplayText.Res(R.string.songs_filter_singers_count, listOf(count))
    /** 並び順 — 楽曲の画面 */
    val filterSort: DisplayText get() = DisplayText.Res(R.string.songs_filter_sort)
    /** おまかせ — 楽曲の画面 */
    val filterSortAuto: DisplayText get() = DisplayText.Res(R.string.songs_filter_sort_auto)
    /** サブスク — Apple Music などで聴けるか */
    val filterStreaming: DisplayText get() = DisplayText.Res(R.string.songs_filter_streaming)
    /** 絞り込み — 画面の題 */
    val filterTitle: DisplayText get() = DisplayText.Res(R.string.songs_filter_title)
    /** 曲タイプ — 楽曲の画面 */
    val filterType: DisplayText get() = DisplayText.Res(R.string.songs_filter_type)
    /** 未解禁 — 楽曲の画面 */
    val filterUnreleased: DisplayText get() = DisplayText.Res(R.string.songs_filter_unreleased)
    /** 会場を絞り込み — 会場を探す欄の案内 */
    val filterVenuePrompt: DisplayText get() = DisplayText.Res(R.string.songs_filter_venue_prompt)
    /** 回収 — 現地で聴いた公演の数の見出し */
    val historyCollected: DisplayText get() = DisplayText.Res(R.string.songs_history_collected)
    /** 現地回収 — 曲の詳細 */
    val historyCollectedLive: DisplayText get() = DisplayText.Res(R.string.songs_history_collected_live)
    /** {count}回 — 曲の詳細 — 引数: count (count) */
    fun historyCount(count: Int): DisplayText = DisplayText.Plural(R.plurals.songs_history_count, count, listOf(count))
    /** この曲がライブで披露されると、ここに記録されます。 — 曲の詳細 */
    val historyEmptyMessage: DisplayText get() = DisplayText.Res(R.string.songs_history_empty_message)
    /** 披露履歴はまだありません — 曲の詳細 */
    val historyEmptyTitle: DisplayText get() = DisplayText.Res(R.string.songs_history_empty_title)
    /** 初披露 — 曲の詳細 */
    val historyFirst: DisplayText get() = DisplayText.Res(R.string.songs_history_first)
    /** 最終披露 — 曲の詳細 */
    val historyLast: DisplayText get() = DisplayText.Res(R.string.songs_history_last)
    /** ライブ披露履歴 — 曲の詳細 */
    val historyList: DisplayText get() = DisplayText.Res(R.string.songs_history_list)
    /** 披露 — ライブで歌われた回数の見出し */
    val historyPerformed: DisplayText get() = DisplayText.Res(R.string.songs_history_performed)
    /** 参加ライブを登録して現地回収 — 曲の詳細 */
    val historyRegister: DisplayText get() = DisplayText.Res(R.string.songs_history_register)
    /** 公演 — 回収した公演の数の後ろに付く単位 */
    val historyShowsUnit: DisplayText get() = DisplayText.Res(R.string.songs_history_shows_unit)
    /** {times}回 ／ 全{total}回 — 曲の詳細 — 引数: times (int), total (int) */
    fun historySingerTimes(times: Int, total: Int): DisplayText = DisplayText.Res(R.string.songs_history_singer_times, listOf(times, total))
    /** この曲を歌った人 — 曲の詳細 */
    val historySingers: DisplayText get() = DisplayText.Res(R.string.songs_history_singers)
    /** セトリに残っている歌唱の集計です。分母は上の「総披露」と同じ回数です。 — 曲の詳細 */
    val historySingersNote: DisplayText get() = DisplayText.Res(R.string.songs_history_singers_note)
    /** 披露回数 — 曲の詳細 */
    val historyTimes: DisplayText get() = DisplayText.Res(R.string.songs_history_times)
    /** 同じ公演で歌われた曲 — 曲の詳細 */
    val historyTogether: DisplayText get() = DisplayText.Res(R.string.songs_history_together)
    /** いっしょに{together}公演 ／ 全{total}公演 — 曲の詳細 — 引数: together (int), total (int) */
    fun historyTogetherCount(together: Int, total: Int): DisplayText = DisplayText.Res(R.string.songs_history_together_count, listOf(together, total))
    /** 同じ公演に両方あった公演数です (1 公演で 2 回歌っても 1 公演)。次のライブで一緒に来るとは限りません。 — 曲の詳細 */
    val historyTogetherNote: DisplayText get() = DisplayText.Res(R.string.songs_history_together_note)
    /** 総披露 — ライブで歌われた回数の合計 */
    val historyTotal: DisplayText get() = DisplayText.Res(R.string.songs_history_total)
    /** アーティスト — 曲の詳細 */
    val infoArtist: DisplayText get() = DisplayText.Res(R.string.songs_info_artist)
    /** BPM — 曲のテンポ。値は 172 や 120〜180 */
    val infoBpm: DisplayText get() = DisplayText.Res(R.string.songs_info_bpm)
    /** 収録 — 曲の情報の行。値は CD 名 */
    val infoCd: DisplayText get() = DisplayText.Res(R.string.songs_info_cd)
    /** 再生時間 — 曲の長さ */
    val infoDuration: DisplayText get() = DisplayText.Res(R.string.songs_info_duration)
    /** よみ — 曲名の読み */
    val infoKana: DisplayText get() = DisplayText.Res(R.string.songs_info_kana)
    /** ライブ歌唱歴 — ライブでこの曲を歌ったアイドル */
    val infoLiveSingers: DisplayText get() = DisplayText.Res(R.string.songs_info_live_singers)
    /** この曲の補足 — 曲の詳細 */
    val infoNote: DisplayText get() = DisplayText.Res(R.string.songs_info_note)
    /** 直す — 補足を直すボタン */
    val infoNoteFix: DisplayText get() = DisplayText.Res(R.string.songs_info_note_fix)
    /** 「◯周年記念楽曲」「アニメ◯話の挿入歌」など、この曲の由来を 1 文で — 曲の詳細 */
    val infoNotePrompt: DisplayText get() = DisplayText.Res(R.string.songs_info_note_prompt)
    /** 関連楽曲 — 曲の詳細 */
    val infoRelated: DisplayText get() = DisplayText.Res(R.string.songs_info_related)
    /** 楽曲情報 — 曲の詳細 */
    val infoTitle: DisplayText get() = DisplayText.Res(R.string.songs_info_title)
    /** タイプ — ソロ・ユニットなどの曲の種類 */
    val infoType: DisplayText get() = DisplayText.Res(R.string.songs_info_type)
    /** ここ好き — 歌詞の好きな行に付ける印 */
    val likeAdd: DisplayText get() = DisplayText.Res(R.string.songs_like_add)
    /** みんなのここ好き — 行ごとの「ここ好き」の多さを表す帯の見出し */
    val likeEveryone: DisplayText get() = DisplayText.Res(R.string.songs_like_everyone)
    /** 好きな行をダブルタップで「ここ好き」。長押しでその部分へのリンクを共有 — 曲の詳細 */
    val likeHint: DisplayText get() = DisplayText.Res(R.string.songs_like_hint)
    /** 楽曲の追加にはログインが必要です。 — ログインを促すダイアログの本文 */
    val listAddSignIn: DisplayText get() = DisplayText.Res(R.string.songs_list_add_sign_in)
    /** ChatGPTに聞く — 楽曲の画面 */
    val listAskChatgpt: DisplayText get() = DisplayText.Res(R.string.songs_list_ask_chatgpt)
    /** 歌詞のある曲の情報を取得できませんでした。表示中の一覧には歌詞の条件が反映されていません。 — 楽曲の画面 */
    val listFailedLyrics: DisplayText get() = DisplayText.Res(R.string.songs_list_failed_lyrics)
    /** タグ絞り込みの取得に失敗しました。表示中の一覧にはタグ条件が反映されていません。 — 楽曲の画面 */
    val listFailedTag: DisplayText get() = DisplayText.Res(R.string.songs_list_failed_tag)
    /** 絞り込みの条件を変えるか、札を外してください。 — 絞り込みで 0 曲のとき。札は検索欄の下の条件のチップ */
    val listFilterEmptyMessage: DisplayText get() = DisplayText.Res(R.string.songs_list_filter_empty_message)
    /** 条件に一致する楽曲がありません — 楽曲の画面 */
    val listFilterEmptyTitle: DisplayText get() = DisplayText.Res(R.string.songs_list_filter_empty_title)
    /** {filters} で絞っているため 0 曲です{rest} — rest は「(외すと N 曲)」か空 — 引数: filters (string), rest (string) */
    fun listNarrowedToZero(filters: String, rest: String): DisplayText = DisplayText.Res(R.string.songs_list_narrowed_to_zero, listOf(filters, rest))
    /** 近い曲 — 語の一部だけが当たった曲 */
    val listNear: DisplayText get() = DisplayText.Res(R.string.songs_list_near)
    /** アルバムが見つかりません — 楽曲の画面 */
    val listNoAlbum: DisplayText get() = DisplayText.Res(R.string.songs_list_no_album)
    /** シリーズが見つかりません — 楽曲の画面 */
    val listNoSeries: DisplayText get() = DisplayText.Res(R.string.songs_list_no_series)
    /** 絞り込みを外す — 楽曲の画面 */
    val listRemoveFilters: DisplayText get() = DisplayText.Res(R.string.songs_list_remove_filters)
    /** 「{query}」に一致する楽曲がありません — 楽曲の画面 — 引数: query (string) */
    fun listSearchEmpty(query: String): DisplayText = DisplayText.Res(R.string.songs_list_search_empty, listOf(query))
    /** （外すと {count} 曲） — 楽曲の画面 — 引数: count (count) */
    fun listWithoutFilters(count: Int): DisplayText = DisplayText.Plural(R.plurals.songs_list_without_filters, count, listOf(count))
    /** （外しても 0 曲） — 楽曲の画面 */
    val listWithoutFiltersZero: DisplayText get() = DisplayText.Res(R.string.songs_list_without_filters_zero)
    /** 歌詞の投稿は、アイドルマスターシリーズのオリジナル曲だけ受け付けています。 — 曲の詳細 */
    val lyricClosedMessage: DisplayText get() = DisplayText.Res(R.string.songs_lyric_closed_message)
    /** この曲は歌詞の投稿の対象外です — 曲の詳細 */
    val lyricClosedTitle: DisplayText get() = DisplayText.Res(R.string.songs_lyric_closed_title)
    /** 確認 — 見出し */
    val lyricConfirm: DisplayText get() = DisplayText.Res(R.string.songs_lyric_confirm)
    /** 投稿ガイドラインを読み、それに沿って入力しました — 楽曲の画面 */
    val lyricConfirmLabel: DisplayText get() = DisplayText.Res(R.string.songs_lyric_confirm_label)
    /** 投稿ガイドライン — 楽曲の画面 */
    val lyricGuideline: DisplayText get() = DisplayText.Res(R.string.songs_lyric_guideline)
    /** 投稿できるもの・できないもの — 楽曲の画面 */
    val lyricGuidelineDetail: DisplayText get() = DisplayText.Res(R.string.songs_lyric_guideline_detail)
    /** CD の歌詞カードなどを見て、この曲の歌詞を入力してください。送った歌詞はすぐに公開され、運営があとから確認します。 — 曲の詳細 */
    val lyricInviteMessage: DisplayText get() = DisplayText.Res(R.string.songs_lyric_invite_message)
    /** 歌詞を募集しています — 曲の詳細 */
    val lyricInviteTitle: DisplayText get() = DisplayText.Res(R.string.songs_lyric_invite_title)
    /** 直した行はすぐに公開され、運営があとから確認します。この行のタイミング・パート分け・コールはそのまま残ります。 — 楽曲の画面 */
    val lyricLineFooter: DisplayText get() = DisplayText.Res(R.string.songs_lyric_line_footer)
    /** この行を直す — 画面の題 */
    val lyricLineTitle: DisplayText get() = DisplayText.Res(R.string.songs_lyric_line_title)
    /** 1 行ずつ改行して入力してください — 楽曲の画面 */
    val lyricPlaceholder: DisplayText get() = DisplayText.Res(R.string.songs_lyric_placeholder)
    /** 見本 — 入力した歌詞の見え方 */
    val lyricPreview: DisplayText get() = DisplayText.Res(R.string.songs_lyric_preview)
    /** この曲には歌詞があるので、直しの提案として運営が確認します。ありがとうございました。 — 楽曲の画面 */
    val lyricProposed: DisplayText get() = DisplayText.Res(R.string.songs_lyric_proposed)
    /** 歌詞を公開しました。運営があとから確認します。ありがとうございました。 — 楽曲の画面 */
    val lyricPublished: DisplayText get() = DisplayText.Res(R.string.songs_lyric_published)
    /** この行を消す — 楽曲の画面 */
    val lyricRemoveLine: DisplayText get() = DisplayText.Res(R.string.songs_lyric_remove_line)
    /** 読み仮名 — 歌詞の漢字に付ける読み */
    val lyricRuby: DisplayText get() = DisplayText.Res(R.string.songs_lyric_ruby)
    /** 読み仮名を付ける — 楽曲の画面 */
    val lyricRubyAdd: DisplayText get() = DisplayText.Res(R.string.songs_lyric_ruby_add)
    /** 選んだ字に読み仮名を付ける — 楽曲の画面 */
    val lyricRubyAddSelected: DisplayText get() = DisplayText.Res(R.string.songs_lyric_ruby_add_selected)
    /** 付ける — 楽曲の画面 */
    val lyricRubyApply: DisplayText get() = DisplayText.Res(R.string.songs_lyric_ruby_apply)
    /** ルビを付ける — 選んだ字に読み仮名を付けるボタン */
    val lyricRubyButton: DisplayText get() = DisplayText.Res(R.string.songs_lyric_ruby_button)
    /** 歌詞カードに振られている読み仮名だけを付けてください。 — 楽曲の画面 */
    val lyricRubyFooter: DisplayText get() = DisplayText.Res(R.string.songs_lyric_ruby_footer)
    /** 歌詞に見つかりません — 楽曲の画面 */
    val lyricRubyMissing: DisplayText get() = DisplayText.Res(R.string.songs_lyric_ruby_missing)
    /** 歌詞カードに振られている読み — 楽曲の画面 */
    val lyricRubyPrompt: DisplayText get() = DisplayText.Res(R.string.songs_lyric_ruby_prompt)
    /** {text} の読み仮名を外す — 楽曲の画面 — 引数: text (string) */
    fun lyricRubyRemoveA11y(text: String): DisplayText = DisplayText.Res(R.string.songs_lyric_ruby_remove_a11y, listOf(text))
    /** 歌詞の字を選んでください — 楽曲の画面 */
    val lyricRubySelectFirst: DisplayText get() = DisplayText.Res(R.string.songs_lyric_ruby_select_first)
    /** ルビ — 本文の上の小さな読み */
    val lyricRubyShort: DisplayText get() = DisplayText.Res(R.string.songs_lyric_ruby_short)
    /** 写真から読んだ字は、形の似た別の字 (嵐→風 など) になっていることがあります。送る前に 1 行ずつ見直してください。 — 楽曲の画面 */
    val lyricScanCheck: DisplayText get() = DisplayText.Res(R.string.songs_lyric_scan_check)
    /** 文字を読み取れませんでした — 楽曲の画面 */
    val lyricScanFailed: DisplayText get() = DisplayText.Res(R.string.songs_lyric_scan_failed)
    /** 歌詞カードが画面いっぱいに写った、明るい写真を選んでください。 — 楽曲の画面 */
    val lyricScanFailedHint: DisplayText get() = DisplayText.Res(R.string.songs_lyric_scan_failed_hint)
    /** 写真から読む — 楽曲の画面 */
    val lyricScanPhoto: DisplayText get() = DisplayText.Res(R.string.songs_lyric_scan_photo)
    /** 文字の読み取りは端末の中だけで行い、映像や写真はどこにも送りません。 — 楽曲の画面 */
    val lyricScanPrivacy: DisplayText get() = DisplayText.Res(R.string.songs_lyric_scan_privacy)
    /** 文字の読み取りは端末の中だけで行い、写真はどこにも送りません。 — 歌詞カードの読み取りの説明 */
    val lyricScanPrivacyPhoto: DisplayText get() = DisplayText.Res(R.string.songs_lyric_scan_privacy_photo)
    /** 明るい所で、歌詞カードが画面いっぱいに写るように撮ってください。 — 歌詞カードの文字を読み取れなかったとき */
    val lyricScanTakeHint: DisplayText get() = DisplayText.Res(R.string.songs_lyric_scan_take_hint)
    /** 読み取りに自信の無い行があります。歌詞カードと見比べてください:\n{lines} — 写真から読んだ歌詞の注意。下に行を並べる — 引数: lines (string) */
    fun lyricScanUnsure(lines: String): DisplayText = DisplayText.Res(R.string.songs_lyric_scan_unsure, listOf(lines))
    /** 読み取った行 — 楽曲の画面 */
    val lyricScannedLines: DisplayText get() = DisplayText.Res(R.string.songs_lyric_scanned_lines)
    /** 読み取り中 — 楽曲の画面 */
    val lyricScanning: DisplayText get() = DisplayText.Res(R.string.songs_lyric_scanning)
    /** 歌詞を送りました — 楽曲の画面 */
    val lyricSent: DisplayText get() = DisplayText.Res(R.string.songs_lyric_sent)
    /** {lines} 行 · {chars} / {max} 字 — 楽曲の画面 — 引数: lines (int), chars (int), max (int) */
    fun lyricSize(lines: Int, chars: Int, max: Int): DisplayText = DisplayText.Res(R.string.songs_lyric_size, listOf(lines, chars, max))
    /** 送った歌詞はすぐに公開され、運営があとから確認します。歌詞サイトや他のサービスから写した歌詞は、公開後でも削除し、投稿した人のアカウントを止めることがあります。聴き取りの書き起こしも投稿できません。 — 楽曲の画面 */
    val lyricSubmitFooter: DisplayText get() = DisplayText.Res(R.string.songs_lyric_submit_footer)
    /** 歌詞を投稿 — 楽曲の画面 */
    val lyricSubmitTitle: DisplayText get() = DisplayText.Res(R.string.songs_lyric_submit_title)
    /** 歌詞カードを撮る — 歌詞カードをカメラで撮って読み取るボタン */
    val lyricTakePhoto: DisplayText get() = DisplayText.Res(R.string.songs_lyric_take_photo)
    /** この行 — 直す歌詞の行の見出し */
    val lyricThisLine: DisplayText get() = DisplayText.Res(R.string.songs_lyric_this_line)
    /** 作詞 — 楽曲の画面 */
    val lyricist: DisplayText get() = DisplayText.Res(R.string.songs_lyricist)
    /** 歌詞 — 楽曲の画面 */
    val lyrics: DisplayText get() = DisplayText.Res(R.string.songs_lyrics)
    /** 下書き（未公開）。この表示は管理者のみ — 曲の詳細 */
    val lyricsTabDraft: DisplayText get() = DisplayText.Res(R.string.songs_lyrics_tab_draft)
    /** この曲の歌詞はまだ登録されていません。 — 曲の詳細 */
    val lyricsTabEmptyMessage: DisplayText get() = DisplayText.Res(R.string.songs_lyrics_tab_empty_message)
    /** 歌詞はまだありません — 曲の詳細 */
    val lyricsTabEmptyTitle: DisplayText get() = DisplayText.Res(R.string.songs_lyrics_tab_empty_title)
    /** ここまで範囲を広げる — 曲の詳細 */
    val lyricsTabExtendShare: DisplayText get() = DisplayText.Res(R.string.songs_lyrics_tab_extend_share)
    /** 歌詞を表示できません — 曲の詳細 */
    val lyricsTabFailed: DisplayText get() = DisplayText.Res(R.string.songs_lyrics_tab_failed)
    /** クイズで出題された行 — 読み上げ */
    val lyricsTabQuizLineA11y: DisplayText get() = DisplayText.Res(R.string.songs_lyrics_tab_quiz_line_a11y)
    /** クイズで出題された箇所 — 曲の詳細 */
    val lyricsTabQuizPart: DisplayText get() = DisplayText.Res(R.string.songs_lyrics_tab_quiz_part)
    /** ここから選び直す — 共有する歌詞の行を長押しで選び直す操作の読み上げ */
    val lyricsTabReselectShare: DisplayText get() = DisplayText.Res(R.string.songs_lyrics_tab_reselect_share)
    /** この行へのリンクを共有 — 曲の詳細 */
    val lyricsTabShareLine: DisplayText get() = DisplayText.Res(R.string.songs_lyrics_tab_share_line)
    /** この部分へのリンク — 曲の詳細 */
    val lyricsTabShareLink: DisplayText get() = DisplayText.Res(R.string.songs_lyrics_tab_share_link)
    /** ほかの行をタップで範囲を広げる — 曲の詳細 */
    val lyricsTabShareMore: DisplayText get() = DisplayText.Res(R.string.songs_lyrics_tab_share_more)
    /** 歌詞の表示にはログインが必要です — 曲の詳細 */
    val lyricsTabSignIn: DisplayText get() = DisplayText.Res(R.string.songs_lyrics_tab_sign_in)
    /** ログインすると、登録済みの曲の歌詞を表示できます。 — 曲の詳細 */
    val lyricsTabSignInMessage: DisplayText get() = DisplayText.Res(R.string.songs_lyrics_tab_sign_in_message)
    /** 出典: {source} — 曲の詳細 — 引数: source (string) */
    fun lyricsTabSource(source: String): DisplayText = DisplayText.Res(R.string.songs_lyrics_tab_source, listOf(source))
    /** この曲の歌詞は Android ではまだ表示できません — 歌詞タブの案内 */
    val lyricsTabUnsupported: DisplayText get() = DisplayText.Res(R.string.songs_lyrics_tab_unsupported)
    /** 補足 — 見出し */
    val note: DisplayText get() = DisplayText.Res(R.string.songs_note)
    /** 例: ミリシタ 1 周年記念楽曲 — 楽曲の画面 */
    val noteExample: DisplayText get() = DisplayText.Res(R.string.songs_note_example)
    /** 補足を直す — 楽曲の画面 */
    val noteFix: DisplayText get() = DisplayText.Res(R.string.songs_note_fix)
    /** 由来や位置づけを 1 文で。曲詳細の曲名の下に表示されます。 — 楽曲の画面 */
    val noteFooter: DisplayText get() = DisplayText.Res(R.string.songs_note_footer)
    /** 補足を書く — 楽曲の画面 */
    val noteWrite: DisplayText get() = DisplayText.Res(R.string.songs_note_write)
    /** あなたが思うこの曲のペンライト色を投票しませんか？ — 曲の詳細 */
    val penlightEmptyMessage: DisplayText get() = DisplayText.Res(R.string.songs_penlight_empty_message)
    /** まだ投票がありません — 曲の詳細 */
    val penlightEmptyTitle: DisplayText get() = DisplayText.Res(R.string.songs_penlight_empty_title)
    /** 投票する — 曲の詳細 */
    val penlightVote: DisplayText get() = DisplayText.Res(R.string.songs_penlight_vote)
    /** 曲を選択 — 曲の詳細 */
    val pickerTitle: DisplayText get() = DisplayText.Res(R.string.songs_picker_title)
    /** プレイリストに追加 — 曲の詳細 */
    val playerAddToPlaylist: DisplayText get() = DisplayText.Res(R.string.songs_player_add_to_playlist)
    /** もう一度開く — サインインのページをブラウザでもう一度開くボタン */
    val playerAppleReopen: DisplayText get() = DisplayText.Res(R.string.songs_player_apple_reopen)
    /** サインイン — Apple Music へのサインインのボタン */
    val playerAppleSignIn: DisplayText get() = DisplayText.Res(R.string.songs_player_apple_sign_in)
    /** サインインすると、曲をフル尺で鳴らして歌詞を追いかけられます。 — 歌詞プレイヤーの案内 */
    val playerAppleSignInMessage: DisplayText get() = DisplayText.Res(R.string.songs_player_apple_sign_in_message)
    /** Apple Music にサインイン — 歌詞プレイヤーの案内の見出し */
    val playerAppleSignInTitle: DisplayText get() = DisplayText.Res(R.string.songs_player_apple_sign_in_title)
    /** サインインを終えてアプリに戻ると、再生が始まります。 — Apple Music のサインインの途中の案内 */
    val playerAppleSigningInMessage: DisplayText get() = DisplayText.Res(R.string.songs_player_apple_signing_in_message)
    /** ブラウザでサインインしています — Apple Music のサインインの途中の見出し */
    val playerAppleSigningInTitle: DisplayText get() = DisplayText.Res(R.string.songs_player_apple_signing_in_title)
    /** 10 秒戻す — 曲の詳細 */
    val playerBack10: DisplayText get() = DisplayText.Res(R.string.songs_player_back_10)
    /** 5 秒戻す — 曲の詳細 */
    val playerBack5: DisplayText get() = DisplayText.Res(R.string.songs_player_back_5)
    /** 10 秒進める — 曲の詳細 */
    val playerForward10: DisplayText get() = DisplayText.Res(R.string.songs_player_forward_10)
    /** 5 秒進める — 曲の詳細 */
    val playerForward5: DisplayText get() = DisplayText.Res(R.string.songs_player_forward_5)
    /** コールで震わせる: オフ — 曲の詳細 */
    val playerHapticsOff: DisplayText get() = DisplayText.Res(R.string.songs_player_haptics_off)
    /** コールで震わせる: オン — 曲の詳細 */
    val playerHapticsOn: DisplayText get() = DisplayText.Res(R.string.songs_player_haptics_on)
    /** 歌詞プレイヤー — 歌詞を曲に合わせて出す画面 */
    val playerLyrics: DisplayText get() = DisplayText.Res(R.string.songs_player_lyrics)
    /** 次の曲 — 曲の詳細 */
    val playerNext: DisplayText get() = DisplayText.Res(R.string.songs_player_next)
    /** この曲の歌詞はまだありません — 曲の詳細 */
    val playerNoLyrics: DisplayText get() = DisplayText.Res(R.string.songs_player_no_lyrics)
    /** この曲はまだ行の時刻が記録されていないので、追従できません。 — 曲の詳細 */
    val playerNoTiming: DisplayText get() = DisplayText.Res(R.string.songs_player_no_timing)
    /** 一時停止 — 曲の詳細 */
    val playerPause: DisplayText get() = DisplayText.Res(R.string.songs_player_pause)
    /** ピクチャ・イン・ピクチャで歌詞を出す — 曲の詳細 */
    val playerPipStart: DisplayText get() = DisplayText.Res(R.string.songs_player_pip_start)
    /** 再生 — 曲の詳細 */
    val playerPlay: DisplayText get() = DisplayText.Res(R.string.songs_player_play)
    /** 前の曲 — 曲の詳細 */
    val playerPrevious: DisplayText get() = DisplayText.Res(R.string.songs_player_previous)
    /** Spotify にもう一度ログイン — 歌詞プレイヤーの案内のボタン */
    val playerSpotifySignInAgain: DisplayText get() = DisplayText.Res(R.string.songs_player_spotify_sign_in_again)
    /** 停止 — 曲の詳細 */
    val playerStop: DisplayText get() = DisplayText.Res(R.string.songs_player_stop)
    /** 一緒に — 歌詞をそのまま一緒に歌うコール。小さい窓に出る */
    val playerTogether: DisplayText get() = DisplayText.Res(R.string.songs_player_together)
    /** 自動再生 — 曲の詳細 */
    val queueAutoplay: DisplayText get() = DisplayText.Res(R.string.songs_queue_autoplay)
    /** 自動再生: オフ — 曲の詳細 */
    val queueAutoplayOff: DisplayText get() = DisplayText.Res(R.string.songs_queue_autoplay_off)
    /** 積んだ曲で終わります — 曲の詳細 */
    val queueAutoplayOffNote: DisplayText get() = DisplayText.Res(R.string.songs_queue_autoplay_off_note)
    /** 自動再生: オン — 曲の詳細 */
    val queueAutoplayOn: DisplayText get() = DisplayText.Res(R.string.songs_queue_autoplay_on)
    /** 終わったら似た曲を続けて流します — 曲の詳細 */
    val queueAutoplayOnNote: DisplayText get() = DisplayText.Res(R.string.songs_queue_autoplay_on_note)
    /** 次に流れる曲 — 曲の詳細 */
    val queueTitle: DisplayText get() = DisplayText.Res(R.string.songs_queue_title)
    /** 保存 — 曲の詳細 */
    val save: DisplayText get() = DisplayText.Res(R.string.songs_save)
    /** 保存できませんでした — 失敗の見出し */
    val saveFailed: DisplayText get() = DisplayText.Res(R.string.songs_save_failed)
    /** こんな探し方も — 楽曲の画面 */
    val searchExamples: DisplayText get() = DisplayText.Res(R.string.songs_search_examples)
    /** 曲名・アイドル・会場・年 — 検索欄の案内 */
    val searchPrompt: DisplayText get() = DisplayText.Res(R.string.songs_search_prompt)
    /** 最近 — 楽曲の画面 */
    val searchRecent: DisplayText get() = DisplayText.Res(R.string.songs_search_recent)
    /** 曲 — 見出し・数の単位 */
    val song: DisplayText get() = DisplayText.Res(R.string.songs_song)
    /** 出典 — 楽曲の画面 */
    val source: DisplayText get() = DisplayText.Res(R.string.songs_source)
    /** 公式の告知や CD のクレジットなど、確かめられるものを書いてください。確認の目安にします。 — 楽曲の画面 */
    val sourceFooter: DisplayText get() = DisplayText.Res(R.string.songs_source_footer)
    /** 公式サイトの URL など — 楽曲の画面 */
    val sourcePrompt: DisplayText get() = DisplayText.Res(R.string.songs_source_prompt)
    /** 行の区切りを変えられませんでした — 歌詞の行の編集の失敗 */
    val structureFailed: DisplayText get() = DisplayText.Res(R.string.songs_structure_failed)
    /** 行の編集を終了 — 曲の詳細 */
    val structureFinish: DisplayText get() = DisplayText.Res(R.string.songs_structure_finish)
    /** 語をタップすると、その語の前で行を切り離します。行の右下の鎖のボタンで次の行とくっつけます。歌詞の文字は変わりません。 — 曲の詳細 */
    val structureHint: DisplayText get() = DisplayText.Res(R.string.songs_structure_hint)
    /** 次の行とくっつける — 曲の詳細 */
    val structureJoinNext: DisplayText get() = DisplayText.Res(R.string.songs_structure_join_next)
    /** {label} (いま) — ルビを振る字の候補。いま振っている字 — 引数: label (string) */
    fun structureRubyCurrent(label: String): DisplayText = DisplayText.Res(R.string.songs_structure_ruby_current, listOf(label))
    /** 「{reading}」をルビにしない — 読み仮名を普通の文字に戻す — 引数: reading (string) */
    fun structureRubyOff(reading: String): DisplayText = DisplayText.Res(R.string.songs_structure_ruby_off, listOf(reading))
    /** 「{reading}」をルビにする — 括弧の中の読みを漢字の上に出す — 引数: reading (string) */
    fun structureRubyOn(reading: String): DisplayText = DisplayText.Res(R.string.songs_structure_ruby_on, listOf(reading))
    /** 「{reading}」を振る字を選ぶ — 読み仮名を付ける漢字を選ぶ — 引数: reading (string) */
    fun structureRubyPick(reading: String): DisplayText = DisplayText.Res(R.string.songs_structure_ruby_pick, listOf(reading))
    /** 歌詞の行を直す・区切る — 曲の詳細 */
    val structureStart: DisplayText get() = DisplayText.Res(R.string.songs_structure_start)
    /** タグ — 楽曲の画面 */
    val tag: DisplayText get() = DisplayText.Res(R.string.songs_tag)
    /** 回 — 披露の回数の単位 */
    val timesUnit: DisplayText get() = DisplayText.Res(R.string.songs_times_unit)
    /** 全員を選ぶ — 曲の詳細 */
    val timingAllSingers: DisplayText get() = DisplayText.Res(R.string.songs_timing_all_singers)
    /** {name}で塗る — 読み上げ — 引数: name (string) */
    fun timingBrushA11y(name: String): DisplayText = DisplayText.Res(R.string.songs_timing_brush_a11y, listOf(name))
    /** 最後まで記録しました。行をタップすると、そこから押し直せます。 — 曲の詳細 */
    val timingCursorDone: DisplayText get() = DisplayText.Res(R.string.songs_timing_cursor_done)
    /** まだ時刻がありません — 曲の詳細 */
    val timingCursorEmpty: DisplayText get() = DisplayText.Res(R.string.songs_timing_cursor_empty)
    /** 次の行にする — 曲の詳細 */
    val timingCursorNext: DisplayText get() = DisplayText.Res(R.string.songs_timing_cursor_next)
    /** 記録済み・押すと上書き — 曲の詳細 */
    val timingCursorOverwrite: DisplayText get() = DisplayText.Res(R.string.songs_timing_cursor_overwrite)
    /** 前の行にする — 曲の詳細 */
    val timingCursorPrevious: DisplayText get() = DisplayText.Res(R.string.songs_timing_cursor_previous)
    /** 次に記録する行 — 曲の詳細 */
    val timingCursorTitle: DisplayText get() = DisplayText.Res(R.string.songs_timing_cursor_title)
    /** 保存せずに閉じる — 曲の詳細 */
    val timingDiscard: DisplayText get() = DisplayText.Res(R.string.songs_timing_discard)
    /** 保存せずに閉じますか？ — 曲の詳細 */
    val timingDiscardTitle: DisplayText get() = DisplayText.Res(R.string.songs_timing_discard_title)
    /** 最後まで記録しました — 曲の詳細 */
    val timingDone: DisplayText get() = DisplayText.Res(R.string.songs_timing_done)
    /** -0.1秒 — 曲の詳細 */
    val timingEarlier: DisplayText get() = DisplayText.Res(R.string.songs_timing_earlier)
    /** 括弧の中「{text}」を消す — パート分けの塗り。括弧の中を消すボタンの読み上げ — 引数: text (string) */
    fun timingEraseBracketA11y(text: String): DisplayText = DisplayText.Res(R.string.songs_timing_erase_bracket_a11y, listOf(text))
    /** コール「{call}」の所を消す — 読み上げ — 引数: call (string) */
    fun timingEraseCallA11y(call: String): DisplayText = DisplayText.Res(R.string.songs_timing_erase_call_a11y, listOf(call))
    /** 行まるごと消す — 曲の詳細 */
    val timingEraseLine: DisplayText get() = DisplayText.Res(R.string.songs_timing_erase_line)
    /** 消しゴム — 曲の詳細 */
    val timingEraser: DisplayText get() = DisplayText.Res(R.string.songs_timing_eraser)
    /** 帯をタップして選ぶと、前後に寄せられます。地をなぞって戻すと、そこから押し直せます。 — 曲の詳細 */
    val timingHintBand: DisplayText get() = DisplayText.Res(R.string.songs_timing_hint_band)
    /** コールをタップして選ぶと、前後に寄せられます。 — 曲の詳細 */
    val timingHintCalls: DisplayText get() = DisplayText.Res(R.string.songs_timing_hint_calls)
    /** 行をタップすると、その行から記録します。押すたびに次の行へ進みます。 — 曲の詳細 */
    val timingHintLines: DisplayText get() = DisplayText.Res(R.string.songs_timing_hint_lines)
    /** 行をタップして選び、語をタップ・なぞるか、括弧・コールの印か刷毛で塗ります。もう一度で外れます。 — 曲の詳細 */
    val timingHintPartsList: DisplayText get() = DisplayText.Res(R.string.songs_timing_hint_parts_list)
    /** いま歌っている行を塗ります。過ぎた行はタップするとそこへ戻って聴き直せます。語をタップ・なぞるか、括弧・コールの印か刷毛で塗ります。 — 曲の詳細 */
    val timingHintPartsLive: DisplayText get() = DisplayText.Res(R.string.songs_timing_hint_parts_live)
    /** 編集を続ける — 曲の詳細 */
    val timingKeepEditing: DisplayText get() = DisplayText.Res(R.string.songs_timing_keep_editing)
    /** パート — 誰が歌うかを塗る段 */
    val timingLaneParts: DisplayText get() = DisplayText.Res(R.string.songs_timing_lane_parts)
    /** +0.1秒 — 曲の詳細 */
    val timingLater: DisplayText get() = DisplayText.Res(R.string.songs_timing_later)
    /** リアルタイム — 再生に合わせて塗る見方 */
    val timingLive: DisplayText get() = DisplayText.Res(R.string.songs_timing_live)
    /** メインに戻す — 被せの行を主の行に戻す */
    val timingMain: DisplayText get() = DisplayText.Res(R.string.songs_timing_main)
    /** 次に記録 — 次に時刻を記録する行の印 */
    val timingNextMark: DisplayText get() = DisplayText.Res(R.string.songs_timing_next_mark)
    /** 1 人に戻す — 曲の詳細 */
    val timingOneSinger: DisplayText get() = DisplayText.Res(R.string.songs_timing_one_singer)
    /** 被せにする — 主の歌に重なって歌う行にする */
    val timingOverlay: DisplayText get() = DisplayText.Res(R.string.songs_timing_overlay)
    /** 括弧の中「{text}」を塗る — パート分けの塗り。括弧の中を塗るボタンの読み上げ — 引数: text (string) */
    fun timingPaintBracketA11y(text: String): DisplayText = DisplayText.Res(R.string.songs_timing_paint_bracket_a11y, listOf(text))
    /** コール「{call}」の所を塗る — 読み上げ — 引数: call (string) */
    fun timingPaintCallA11y(call: String): DisplayText = DisplayText.Res(R.string.songs_timing_paint_call_a11y, listOf(call))
    /** 行まるごと塗る — 曲の詳細 */
    val timingPaintLine: DisplayText get() = DisplayText.Res(R.string.songs_timing_paint_line)
    /** コールの頭で押す — 曲の詳細 */
    val timingPressCall: DisplayText get() = DisplayText.Res(R.string.songs_timing_press_call)
    /** コールの頭で押し直す — 曲の詳細 */
    val timingPressCallAgain: DisplayText get() = DisplayText.Res(R.string.songs_timing_press_call_again)
    /** 歌い出しで押す — 曲の詳細 */
    val timingPressLine: DisplayText get() = DisplayText.Res(R.string.songs_timing_press_line)
    /** 歌い出しで押し直す — 曲の詳細 */
    val timingPressLineAgain: DisplayText get() = DisplayText.Res(R.string.songs_timing_press_line_again)
    /** タイミングを記録する — 曲の詳細 */
    val timingRecord: DisplayText get() = DisplayText.Res(R.string.songs_timing_record)
    /** この行から記録する — タイミングの記録を始める行を選ぶ操作の読み上げ */
    val timingRecordFromHereA11y: DisplayText get() = DisplayText.Res(R.string.songs_timing_record_from_here_a11y)
    /** やり直す — 戻した操作をもう一度行う */
    val timingRedo: DisplayText get() = DisplayText.Res(R.string.songs_timing_redo)
    /** この行から再生して押し直す — 曲の詳細 */
    val timingRetake: DisplayText get() = DisplayText.Res(R.string.songs_timing_retake)
    /** 前の行と同じ人にする — 曲の詳細 */
    val timingSameAsPrevious: DisplayText get() = DisplayText.Res(R.string.songs_timing_same_as_previous)
    /** 一緒に歌う — 2 人以上で歌う所を塗る */
    val timingSingTogether: DisplayText get() = DisplayText.Res(R.string.songs_timing_sing_together)
    /** タイミング・パートを編集 — 曲の詳細 */
    val timingStart: DisplayText get() = DisplayText.Res(R.string.songs_timing_start)
    /** タイミング編集 — 曲の詳細 */
    val timingTitle: DisplayText get() = DisplayText.Res(R.string.songs_timing_title)
    /** 再生位置に合わせる — 曲の詳細 */
    val timingToPlayhead: DisplayText get() = DisplayText.Res(R.string.songs_timing_to_playhead)
    /** 一緒に歌う人に足す・外す — 読み上げ */
    val timingToggleSingerA11y: DisplayText get() = DisplayText.Res(R.string.songs_timing_toggle_singer_a11y)
    /** タイミングを記録できません — 曲の詳細 */
    val timingUnavailable: DisplayText get() = DisplayText.Res(R.string.songs_timing_unavailable)
    /** 取り消す — 直前の操作を 1 つ戻す */
    val timingUndo: DisplayText get() = DisplayText.Res(R.string.songs_timing_undo)
    /** 全体曲 — 全員で歌う曲 */
    val typeAll: DisplayText get() = DisplayText.Res(R.string.songs_type_all)
    /** カバー — 楽曲の画面 */
    val typeCover: DisplayText get() = DisplayText.Res(R.string.songs_type_cover)
    /** ソロ — 楽曲の画面 */
    val typeSolo: DisplayText get() = DisplayText.Res(R.string.songs_type_solo)
    /** タイアップ — 楽曲の画面 */
    val typeTieIn: DisplayText get() = DisplayText.Res(R.string.songs_type_tie_in)
    /** 参考動画を追加 — 編集の記録に残る題 */
    val videoAdd: DisplayText get() = DisplayText.Res(R.string.songs_video_add)
    /** 投稿者: {name} — 曲の詳細 — 引数: name (string) */
    fun videoAuthor(name: String): DisplayText = DisplayText.Res(R.string.songs_video_author, listOf(name))
    /** リンクをコピー — 曲の詳細 */
    val videoCopyLink: DisplayText get() = DisplayText.Res(R.string.songs_video_copy_link)
    /** 参考動画を編集 — 楽曲の画面 */
    val videoEdit: DisplayText get() = DisplayText.Res(R.string.songs_video_edit)
    /** ライブ映像などの参考動画を共有しませんか？ — 参考動画が無いときの案内 */
    val videoEmptyShare: DisplayText get() = DisplayText.Res(R.string.songs_video_empty_share)
    /** 参考動画はまだありません — 曲の詳細 */
    val videoEmptyTitle: DisplayText get() = DisplayText.Res(R.string.songs_video_empty_title)
    /** メモ (任意) — 楽曲の画面 */
    val videoNote: DisplayText get() = DisplayText.Res(R.string.songs_video_note)
    /** どの公演の映像かなどの補足。メモ {count}/{max} 文字 — 楽曲の画面 — 引数: count (int), max (int) */
    fun videoNoteFooter(count: Int, max: Int): DisplayText = DisplayText.Res(R.string.songs_video_note_footer, listOf(count, max))
    /** どの公演の映像かなどの補足 — メモの入力欄のヒント */
    val videoNotePrompt: DisplayText get() = DisplayText.Res(R.string.songs_video_note_prompt)
    /** 参考動画を投稿 — 楽曲の画面 */
    val videoPost: DisplayText get() = DisplayText.Res(R.string.songs_video_post)
    /** 動画タイトル (任意) — 入力欄 */
    val videoTitleField: DisplayText get() = DisplayText.Res(R.string.songs_video_title_field)
    /** YouTube の watch / youtu.be / shorts / embed URL に対応。 — 楽曲の画面 */
    val videoUrlFooter: DisplayText get() = DisplayText.Res(R.string.songs_video_url_footer)
    /** カード所持の記録 — 保存できなかった操作の名前 */
    val writeCard: DisplayText get() = DisplayText.Res(R.string.songs_write_card)
    /** お気に入りの切り替え — 保存できなかった操作の名前 */
    val writeFavorite: DisplayText get() = DisplayText.Res(R.string.songs_write_favorite)
    /** ブログ — 曲の詳細 */
    val writerBlog: DisplayText get() = DisplayText.Res(R.string.songs_writer_blog)
    /** 書き手の ID、{id} — 読み上げ — 引数: id (string) */
    fun writerCurrentA11y(id: String): DisplayText = DisplayText.Res(R.string.songs_writer_current_a11y, listOf(id))
    /** ID を決められませんでした — 曲の詳細 */
    val writerFailed: DisplayText get() = DisplayText.Res(R.string.songs_writer_failed)
    /** 書き手の ID — 曲の詳細 */
    val writerId: DisplayText get() = DisplayText.Res(R.string.songs_writer_id)
    /** ブログを書くと、あなたのページができます。そのページの住所になる ID です。 — 曲の詳細 */
    val writerMessage: DisplayText get() = DisplayText.Res(R.string.songs_writer_message)
    /** ブログを公開すると、あなたのページができます。そのページの住所になる ID を決めてください。 — 曲の詳細 */
    val writerMessagePublish: DisplayText get() = DisplayText.Res(R.string.songs_writer_message_publish)
    /** 書き手の ID はまだありません — 読み上げ */
    val writerNoneA11y: DisplayText get() = DisplayText.Res(R.string.songs_writer_none_a11y)
    /** 決めたあと 1 回はすぐに変えられます。そのあとは 30 日に 1 回です — 曲の詳細 */
    val writerPointChange: DisplayText get() = DisplayText.Res(R.string.songs_writer_point_change)
    /** あとで決めてもかまいません。ブログを初めて公開するときに、もう一度聞きます — 曲の詳細 */
    val writerPointLater: DisplayText get() = DisplayText.Res(R.string.songs_writer_point_later)
    /** あなたの書き手のページの住所 (URL) になり、ページの名前の下にも出ます — 曲の詳細 */
    val writerPointUrl: DisplayText get() = DisplayText.Res(R.string.songs_writer_point_url)
    /** 書き手の ID を決める — ブログを書く人の ID */
    val writerTitle: DisplayText get() = DisplayText.Res(R.string.songs_writer_title)
    /** 書き手の ID を変える — 曲の詳細 */
    val writerTitleChange: DisplayText get() = DisplayText.Res(R.string.songs_writer_title_change)
    /** 公開の前に ID を決める — 曲の詳細 */
    val writerTitlePublish: DisplayText get() = DisplayText.Res(R.string.songs_writer_title_publish)
}
