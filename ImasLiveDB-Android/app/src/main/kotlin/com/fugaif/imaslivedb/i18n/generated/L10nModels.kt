// 生成物: i18n/catalog/models.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/models.json の文言。L10n.Models から引く (iOS の L10n.Models と同じ名前)。 */
object L10nModels {
    /** 匿名 — 書いた人の名前が無いとき (ノート・コールガイドの編集) */
    val authorAnonymous: DisplayText get() = DisplayText.Res(R.string.models_author_anonymous)
    /** {total} 件 — ライブのバナーの取り込みの結果 — 引数: total (int) */
    fun bannerDone(total: Int): DisplayText = DisplayText.Res(R.string.models_banner_done, listOf(total))
    /** {total} 件 (新しく {added} 件) — ライブのバナーの取り込みの結果 — 引数: total (int), added (int) */
    fun bannerDoneAdded(total: Int, added: Int): DisplayText = DisplayText.Res(R.string.models_banner_done_added, listOf(total, added))
    /** {total} 件 (新しく {added} 件)・取り込めなかった {failed} 件 — ライブのバナーの取り込みの結果 — 引数: total (int), added (int), failed (int) */
    fun bannerDoneAddedFailed(total: Int, added: Int, failed: Int): DisplayText = DisplayText.Res(R.string.models_banner_done_added_failed, listOf(total, added, failed))
    /** {total} 件・取り込めなかった {failed} 件 — ライブのバナーの取り込みの結果 — 引数: total (int), failed (int) */
    fun bannerDoneFailed(total: Int, failed: Int): DisplayText = DisplayText.Res(R.string.models_banner_done_failed, listOf(total, failed))
    /** 読み込み中… — ライブのバナーの取り込みの状態 */
    val bannerLoading: DisplayText get() = DisplayText.Res(R.string.models_banner_loading)
    /** {month}月{day}日 — アイドルの誕生日。month は月の数か名前 (monthLabel) — 引数: month (string), day (int) */
    fun birthday(month: String, day: Int): DisplayText = DisplayText.Res(R.string.models_birthday, listOf(month, day))
    /** 通常 — コールの強さ */
    val callEmphasisNormal: DisplayText get() = DisplayText.Res(R.string.models_call_emphasis_normal)
    /** おこのみで — コールの強さ */
    val callEmphasisOptional: DisplayText get() = DisplayText.Res(R.string.models_call_emphasis_optional)
    /** 演者要望 — コールの強さ */
    val callEmphasisPerformerRequest: DisplayText get() = DisplayText.Res(R.string.models_call_emphasis_performer_request)
    /** 画像の字を確かめています… — コール表の画像を読んでいる間 */
    val callSheetChecking: DisplayText get() = DisplayText.Res(R.string.models_call_sheet_checking)
    /** ChatGPT が書き写しています… — コール表の画像を読んでいる間 */
    val callSheetTranscribing: DisplayText get() = DisplayText.Res(R.string.models_call_sheet_transcribing)
    /** 追っかけ — コールのタイミング */
    val callTimingAfter: DisplayText get() = DisplayText.Res(R.string.models_call_timing_after)
    /** 同時 — コールのタイミング */
    val callTimingOver: DisplayText get() = DisplayText.Res(R.string.models_call_timing_over)
    /** 参加した公演の一覧 — P名刺に載せる項目 */
    val cardFieldAttended: DisplayText get() = DisplayText.Res(R.string.models_card_field_attended)
    /** ブランド名 — P名刺に載せる項目 */
    val cardFieldBrandLabels: DisplayText get() = DisplayText.Res(R.string.models_card_field_brand_labels)
    /** リンク — P名刺に載せる項目 */
    val cardFieldLinks: DisplayText get() = DisplayText.Res(R.string.models_card_field_links)
    /** ひとこと — P名刺に載せる項目 */
    val cardFieldMessage: DisplayText get() = DisplayText.Res(R.string.models_card_field_message)
    /** 次の現場 — P名刺に載せる項目 (次に行く公演) */
    val cardFieldNext: DisplayText get() = DisplayText.Res(R.string.models_card_field_next)
    /** 参加公演数 — P名刺に載せる項目 */
    val cardFieldShowCount: DisplayText get() = DisplayText.Res(R.string.models_card_field_show_count)
    /** P歴 — P名刺に載せる項目 (プロデューサー歴) */
    val cardFieldSince: DisplayText get() = DisplayText.Res(R.string.models_card_field_since)
    /** 回収曲数 — P名刺に載せる項目 */
    val cardFieldSongCount: DisplayText get() = DisplayText.Res(R.string.models_card_field_song_count)
    /** 裏拍 — コールガイドの手拍子 */
    val clapBackBeat: DisplayText get() = DisplayText.Res(R.string.models_clap_back_beat)
    /** 4つ打ち — コールガイドの手拍子 */
    val clapFourOnFloor: DisplayText get() = DisplayText.Res(R.string.models_clap_four_on_floor)
    /** コールなし — コールガイドの手拍子 (声を出さない所) */
    val clapNoCall: DisplayText get() = DisplayText.Res(R.string.models_clap_no_call)
    /** 回収済のみ — 楽曲の絞り込みの「現地回収」 */
    val collectFilterCollected: DisplayText get() = DisplayText.Res(R.string.models_collect_filter_collected)
    /** 未回収のみ — 楽曲の絞り込みの「現地回収」 */
    val collectFilterUncollected: DisplayText get() = DisplayText.Res(R.string.models_collect_filter_uncollected)
    /** 披露済み {collected}/{total}（{percent}%） — ライブで披露された曲のうち回収した数 — 引数: collected (int), total (int), percent (int) */
    fun collectionPerformed(collected: Int, total: Int, percent: Int): DisplayText = DisplayText.Res(R.string.models_collection_performed, listOf(collected, total, percent))
    /** 名無しのプロデューサー — 編集した人の表示名が無いとき */
    val editAnonymous: DisplayText get() = DisplayText.Res(R.string.models_edit_anonymous)
    /** {label}のライブ — 絞り込んだ一覧の題。label はブランド — 引数: label (string) */
    fun filterTitleEvents(label: String): DisplayText = DisplayText.Res(R.string.models_filter_title_events, listOf(label))
    /** {year}年のライブ — 絞り込んだ一覧の題 — 引数: year (int) */
    fun filterTitleEventsYear(year: Int): DisplayText = DisplayText.Res(R.string.models_filter_title_events_year, listOf(year))
    /** {label}のアイドル — 絞り込んだ一覧の題。label はブランド・星座・属性・髪型 — 引数: label (string) */
    fun filterTitleIdols(label: String): DisplayText = DisplayText.Res(R.string.models_filter_title_idols, listOf(label))
    /** {type}型のアイドル — 絞り込んだ一覧の題 (血液型) — 引数: type (string) */
    fun filterTitleIdolsBlood(type: String): DisplayText = DisplayText.Res(R.string.models_filter_title_idols_blood, listOf(type))
    /** {month}月生まれのアイドル — 絞り込んだ一覧の題。month は月の数か名前 (monthLabel) — 引数: month (string) */
    fun filterTitleIdolsMonth(month: String): DisplayText = DisplayText.Res(R.string.models_filter_title_idols_month, listOf(month))
    /** {place}出身のアイドル — 絞り込んだ一覧の題 — 引数: place (string) */
    fun filterTitleIdolsPlace(place: String): DisplayText = DisplayText.Res(R.string.models_filter_title_idols_place, listOf(place))
    /** {date}の公演 — 絞り込んだ一覧の題 — 引数: date (string) */
    fun filterTitleShowsDate(date: String): DisplayText = DisplayText.Res(R.string.models_filter_title_shows_date, listOf(date))
    /** {venue}での公演 — 絞り込んだ一覧の題 — 引数: venue (string) */
    fun filterTitleShowsVenue(venue: String): DisplayText = DisplayText.Res(R.string.models_filter_title_shows_venue, listOf(venue))
    /** {label}の楽曲 — 絞り込んだ一覧の題。label はブランド・曲の種類 — 引数: label (string) */
    fun filterTitleSongs(label: String): DisplayText = DisplayText.Res(R.string.models_filter_title_songs, listOf(label))
    /** {name}が関わった楽曲 — 絞り込んだ一覧の題。name は作詞・作曲・編曲した人 — 引数: name (string) */
    fun filterTitleSongsCreator(name: String): DisplayText = DisplayText.Res(R.string.models_filter_title_songs_creator, listOf(name))
    /** {year}年リリースの楽曲 — 絞り込んだ一覧の題 — 引数: year (string) */
    fun filterTitleSongsYear(year: String): DisplayText = DisplayText.Res(R.string.models_filter_title_songs_year, listOf(year))
    /** ブランド — 画像の一括取り込みの対象の種類 */
    val imageImportBrand: DisplayText get() = DisplayText.Res(R.string.models_image_import_brand)
    /** カスタム画像を全削除しました — 画像の一括取り込みの状態 */
    val imageImportCleared: DisplayText get() = DisplayText.Res(R.string.models_image_import_cleared)
    /** データ取得中... — 画像の一括取り込みの状態 */
    val imageImportFetching: DisplayText get() = DisplayText.Res(R.string.models_image_import_fetching)
    /** 完了: {imported}件成功, {failed}件失敗 — 画像の一括取り込みの結果 — 引数: imported (int), failed (int) */
    fun imageImportFinished(imported: Int, failed: Int): DisplayText = DisplayText.Res(R.string.models_image_import_finished, listOf(imported, failed))
    /** 完了: {imported}件成功, {failed}件失敗, {kept}件は今の画像のまま — 画像の一括取り込みの結果。自分で入れた画像があって取り込まなかったアイドルがいるとき — 引数: imported (int), failed (int), kept (int) */
    fun imageImportFinishedKept(imported: Int, failed: Int, kept: Int): DisplayText = DisplayText.Res(R.string.models_image_import_finished_kept, listOf(imported, failed, kept))
    /** アイドル — 画像の一括取り込みの対象の種類 */
    val imageImportIdol: DisplayText get() = DisplayText.Res(R.string.models_image_import_idol)
    /** {imported}/{total} ダウンロード中... — 画像の一括取り込みの状態 — 引数: imported (int), total (int) */
    fun imageImportProgress(imported: Int, total: Int): DisplayText = DisplayText.Res(R.string.models_image_import_progress, listOf(imported, total))
    /** ユニット — 画像の一括取り込みの対象の種類 */
    val imageImportUnit: DisplayText get() = DisplayText.Res(R.string.models_image_import_unit)
    /** 全角空白でくっつける — 歌詞の 2 行をつなぐときのメニュー */
    val lyricJoinerFull: DisplayText get() = DisplayText.Res(R.string.models_lyric_joiner_full)
    /** 半角空白でくっつける — 歌詞の 2 行をつなぐときのメニュー */
    val lyricJoinerHalf: DisplayText get() = DisplayText.Res(R.string.models_lyric_joiner_half)
    /** 空白なしでくっつける — 歌詞の 2 行をつなぐときのメニュー */
    val lyricJoinerNone: DisplayText get() = DisplayText.Res(R.string.models_lyric_joiner_none)
    /** 歌詞サイト・他サービスからの転載 — 歌詞を報告する理由 */
    val lyricsReportCopied: DisplayText get() = DisplayText.Res(R.string.models_lyrics_report_copied)
    /** その他 — 歌詞を報告する理由 */
    val lyricsReportOther: DisplayText get() = DisplayText.Res(R.string.models_lyrics_report_other)
    /** 権利者としての削除の求め — 歌詞を報告する理由 */
    val lyricsReportRights: DisplayText get() = DisplayText.Res(R.string.models_lyrics_report_rights)
    /** 歌詞の誤り — 歌詞を報告する理由 */
    val lyricsReportWrong: DisplayText get() = DisplayText.Res(R.string.models_lyrics_report_wrong)
    /** お気に入り — 自分の記録の印 */
    val markFavorite: DisplayText get() = DisplayText.Res(R.string.models_mark_favorite)
    /** メモ — 自分の記録の印 */
    val markNote: DisplayText get() = DisplayText.Res(R.string.models_mark_note)
    /** 座席 — 自分の記録の印 */
    val markSeat: DisplayText get() = DisplayText.Res(R.string.models_mark_seat)
    /** 聞いた — 習熟度の段の名前 (4 文字以内) */
    val masteryHeard: DisplayText get() = DisplayText.Res(R.string.models_mastery_heard)
    /** 覚えた — 習熟度の段の名前 (4 文字以内) */
    val masteryLearned: DisplayText get() = DisplayText.Res(R.string.models_mastery_learned)
    /** だいたい — 習熟度の段の名前 (4 文字以内) */
    val masteryMostly: DisplayText get() = DisplayText.Res(R.string.models_mastery_mostly)
    /** 完璧 — 習熟度の段の名前 (4 文字以内) */
    val masteryPerfect: DisplayText get() = DisplayText.Res(R.string.models_mastery_perfect)
    /** {steps}段 — 習熟度の段数を選ぶボタン — 引数: steps (int) */
    fun masteryPreset(steps: Int): DisplayText = DisplayText.Res(R.string.models_mastery_preset, listOf(steps))
    /** 未設定 — 習熟度の段が付いていない */
    val masteryUnset: DisplayText get() = DisplayText.Res(R.string.models_mastery_unset)
    /** 第{rank}位 — お題の順位 — 引数: rank (int) */
    fun pollRankPlace(rank: Int): DisplayText = DisplayText.Res(R.string.models_poll_rank_place, listOf(rank))
    /** 優勝 — お題の順位 */
    val pollRankWinner: DisplayText get() = DisplayText.Res(R.string.models_poll_rank_winner)
    /** 作成日順 — お題の一覧の並び */
    val pollSortCreated: DisplayText get() = DisplayText.Res(R.string.models_poll_sort_created)
    /** 締切日順 — お題の一覧の並び */
    val pollSortDeadline: DisplayText get() = DisplayText.Res(R.string.models_poll_sort_deadline)
    /** 急上昇 — お題の一覧の並び。この 2 日で投票した人が多い順 */
    val pollSortHot: DisplayText get() = DisplayText.Res(R.string.models_poll_sort_hot)
    /** 票数順 — お題の一覧の並び */
    val pollSortVotes: DisplayText get() = DisplayText.Res(R.string.models_poll_sort_votes)
    /** 失敗: {detail} — マイページの診断の「reseed 結果」 — 引数: detail (string) */
    fun reseedFailed(detail: String): DisplayText = DisplayText.Res(R.string.models_reseed_failed, listOf(detail))
    /** スキップ (revert 済み) — 編集の差戻しの結果 */
    val revertAlready: DisplayText get() = DisplayText.Res(R.string.models_revert_already)
    /** スキップ (後続編集あり) — 編集の差戻しの結果 */
    val revertConflict: DisplayText get() = DisplayText.Res(R.string.models_revert_conflict)
    /** 失敗 — 編集の差戻しの結果 */
    val revertFailed: DisplayText get() = DisplayText.Res(R.string.models_revert_failed)
    /** 権限なし — 編集の差戻しの結果 */
    val revertForbidden: DisplayText get() = DisplayText.Res(R.string.models_revert_forbidden)
    /** 未適用 — 編集の差戻しの結果 */
    val revertNotApplied: DisplayText get() = DisplayText.Res(R.string.models_revert_not_applied)
    /** 対象なし — 編集の差戻しの結果 */
    val revertNotFound: DisplayText get() = DisplayText.Res(R.string.models_revert_not_found)
    /** 巻き戻し済み — 編集の差戻しの結果 */
    val revertReverted: DisplayText get() = DisplayText.Res(R.string.models_revert_reverted)
    /** {cds}枚 / {songs}曲 — CD シリーズの枚数と曲数 — 引数: cds (int), songs (int) */
    fun seriesCounts(cds: Int, songs: Int): DisplayText = DisplayText.Res(R.string.models_series_counts, listOf(cds, songs))
    /** 待機中 — データの同期の状態 */
    val syncIdle: DisplayText get() = DisplayText.Res(R.string.models_sync_idle)
    /** アーカイブ終了 — 配信アーカイブを見られる最後の日 */
    val ticketDateArchiveEnd: DisplayText get() = DisplayText.Res(R.string.models_ticket_date_archive_end)
    /** ライブ — 年表の段の名前 */
    val timelineLaneLive: DisplayText get() = DisplayText.Res(R.string.models_timeline_lane_live)
    /** 節目 — 年表の段の名前 (サービス開始・アニメ放送など) */
    val timelineLaneMilestone: DisplayText get() = DisplayText.Res(R.string.models_timeline_lane_milestone)
    /** 楽曲 — 年表の段の名前 */
    val timelineLaneMusic: DisplayText get() = DisplayText.Res(R.string.models_timeline_lane_music)
    /** その他 — 年表の段の名前 (リリイベ・ラジオ・配信番組など) */
    val timelineLaneOther: DisplayText get() = DisplayText.Res(R.string.models_timeline_lane_other)
    /** マイタグの追加 — 書き込みに失敗した操作の名前 */
    val writeAddTag: DisplayText get() = DisplayText.Res(R.string.models_write_add_tag)
    /** マイタグの削除 — 書き込みに失敗した操作の名前 */
    val writeRemoveTag: DisplayText get() = DisplayText.Res(R.string.models_write_remove_tag)
}
