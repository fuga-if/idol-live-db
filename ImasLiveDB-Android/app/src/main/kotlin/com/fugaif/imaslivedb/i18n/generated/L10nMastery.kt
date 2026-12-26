// 生成物: i18n/catalog/mastery.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/mastery.json の文言。L10n.Mastery から引く (iOS の L10n.Mastery と同じ名前)。 */
object L10nMastery {
    /** 全部に段階が付いています — 習熟度の要約。未設定の曲が無いとき */
    val allSet: DisplayText get() = DisplayText.Res(R.string.mastery_all_set)
    /** CDシリーズ — 習熟度の画面 */
    val axisCdSeries: DisplayText get() = DisplayText.Res(R.string.mastery_axis_cd_series)
    /** 年代 — 曲のリリース年代 */
    val axisEra: DisplayText get() = DisplayText.Res(R.string.mastery_axis_era)
    /** ユニット — 習熟度の画面 */
    val axisUnit: DisplayText get() = DisplayText.Res(R.string.mastery_axis_unit)
    /** {count}枚 — CD の枚数 — 引数: count (count) */
    fun discCount(count: Int): DisplayText = DisplayText.Plural(R.plurals.mastery_disc_count, count, listOf(count))
    /** 絞り込みを緩めてください。 — 習熟度の画面 */
    val emptyMessage: DisplayText get() = DisplayText.Res(R.string.mastery_empty_message)
    /** 該当するグループがありません — 習熟度の画面 */
    val emptyTitle: DisplayText get() = DisplayText.Res(R.string.mastery_empty_title)
    /** フィルタ — 習熟度の画面 */
    val filterA11y: DisplayText get() = DisplayText.Res(R.string.mastery_filter_a11y)
    /** 全て — ブランドで絞らない */
    val filterAllBrands: DisplayText get() = DisplayText.Res(R.string.mastery_filter_all_brands)
    /** まとめて変える — 習熟度の画面 */
    val groupBulkA11y: DisplayText get() = DisplayText.Res(R.string.mastery_group_bulk_a11y)
    /** この {count} 曲すべて — メニューの見出し — 引数: count (count) */
    fun groupBulkAll(count: Int): DisplayText = DisplayText.Plural(R.plurals.mastery_group_bulk_all, count, listOf(count))
    /** 未設定に戻す — 習熟度の画面 */
    val groupBulkClear: DisplayText get() = DisplayText.Res(R.string.mastery_group_bulk_clear)
    /** まとめて付ける — グループの行を右スワイプしたときのボタン */
    val groupBulkSet: DisplayText get() = DisplayText.Res(R.string.mastery_group_bulk_set)
    /** 未設定の {count} 曲だけ — メニューの見出し — 引数: count (count) */
    fun groupBulkUnset(count: Int): DisplayText = DisplayText.Plural(R.plurals.mastery_group_bulk_unset, count, listOf(count))
    /** 該当する曲がありません — 習熟度の画面 */
    val groupEmptyTitle: DisplayText get() = DisplayText.Res(R.string.mastery_group_empty_title)
    /** {shown} / {count}曲 — 絞り込み中の曲数 / 全部の曲数 — 引数: shown (int), count (count) */
    fun groupShownCount(shown: Int, count: Int): DisplayText = DisplayText.Plural(R.plurals.mastery_group_shown_count, count, listOf(shown, count))
    /** 収録曲 — 習熟度の画面 */
    val groupSongs: DisplayText get() = DisplayText.Res(R.string.mastery_group_songs)
    /** このグループの習熟度 — 習熟度の画面 */
    val groupSummary: DisplayText get() = DisplayText.Res(R.string.mastery_group_summary)
    /** {count}曲を「{level}」に — まとめて変えたあとの知らせ — 引数: count (count), level (string) */
    fun groupUndoLabel(count: Int, level: String): DisplayText = DisplayText.Plural(R.plurals.mastery_group_undo_label, count, listOf(count, level))
    /** グループ別 — 習熟度の画面 */
    val groups: DisplayText get() = DisplayText.Res(R.string.mastery_groups)
    /** {n} 件 — グループの数。Android は桁区切りを付けずに出す — 引数: n (int) */
    fun groupsCountPlain(n: Int): DisplayText = DisplayText.Res(R.string.mastery_groups_count_plain, listOf(n))
    /** 現地で聴いた — 習熟度の画面 */
    val heardA11y: DisplayText get() = DisplayText.Res(R.string.mastery_heard_a11y)
    /** 聴いた {count} — 現地で聴いた曲の数 — 引数: count (int) */
    fun heardCount(count: Int): DisplayText = DisplayText.Res(R.string.mastery_heard_count, listOf(count))
    /** 聴いたのに未設定 {count} — 現地で聴いたのに段階を付けていない曲の数 — 引数: count (int) */
    fun heardUnsetCount(count: Int): DisplayText = DisplayText.Res(R.string.mastery_heard_unset_count, listOf(count))
    /** {level} {n} 曲 — level はいちばん上の段の名前 (利用者が決める)。Android は桁区切りを付けずに出す — 引数: level (string), n (int) */
    fun levelCountPlain(level: String, n: Int): DisplayText = DisplayText.Res(R.string.mastery_level_count_plain, listOf(level, n))
    /** {axis}名で絞り込み — axis は CDシリーズ・ユニット・年代 — 引数: axis (string) */
    fun nameFilter(axis: String): DisplayText = DisplayText.Res(R.string.mastery_name_filter, listOf(axis))
    /** / {n}曲 — 左に付けた曲数が大きく出る。Android は桁区切りを付けずに出す — 引数: n (int) */
    fun ofTotalPlain(n: Int): DisplayText = DisplayText.Res(R.string.mastery_of_total_plain, listOf(n))
    /** 進み具合 — 習熟度の画面 */
    val progress: DisplayText get() = DisplayText.Res(R.string.mastery_progress)
    /** すべて — 進み具合で絞らない */
    val progressAll: DisplayText get() = DisplayText.Res(R.string.mastery_progress_all)
    /** 完了 — 習熟度の画面 */
    val progressComplete: DisplayText get() = DisplayText.Res(R.string.mastery_progress_complete)
    /** 未設定あり — 習熟度の画面 */
    val progressHasUnset: DisplayText get() = DisplayText.Res(R.string.mastery_progress_has_unset)
    /** 聴いたのに未設定 — 習熟度の画面 */
    val progressHeardUnset: DisplayText get() = DisplayText.Res(R.string.mastery_progress_heard_unset)
    /** 手つかず — 習熟度の画面 */
    val progressUntouched: DisplayText get() = DisplayText.Res(R.string.mastery_progress_untouched)
    /** 段を追加 — 習熟度の画面 */
    val scaleAdd: DisplayText get() = DisplayText.Res(R.string.mastery_scale_add)
    /** この段階にする — 習熟度の画面 */
    val scaleApply: DisplayText get() = DisplayText.Res(R.string.mastery_scale_apply)
    /** {count} 曲が「{level}」に移ります。記録は消えません。 — 段を減らすときの注意 — 引数: count (count), level (string) */
    fun scaleShrinkWarning(count: Int, level: String): DisplayText = DisplayText.Plural(R.plurals.mastery_scale_shrink_warning, count, listOf(count, level))
    /** 最上段 — 段の名前が引けないときの代わり */
    val scaleTop: DisplayText get() = DisplayText.Res(R.string.mastery_scale_top)
    /** 段階を付けた曲 — 習熟度の画面 */
    val setSongs: DisplayText get() = DisplayText.Res(R.string.mastery_set_songs)
    /** {count}曲 — 習熟度の画面 — 引数: count (count) */
    fun songCount(count: Int): DisplayText = DisplayText.Plural(R.plurals.mastery_song_count, count, listOf(count))
    /** 並び — 習熟度の画面 */
    val sort: DisplayText get() = DisplayText.Res(R.string.mastery_sort)
    /** 名前順 — 習熟度の画面 */
    val sortName: DisplayText get() = DisplayText.Res(R.string.mastery_sort_name)
    /** 進み具合が低い順 — 習熟度の画面 */
    val sortProgressAsc: DisplayText get() = DisplayText.Res(R.string.mastery_sort_progress_asc)
    /** 進み具合が高い順 — 習熟度の画面 */
    val sortProgressDesc: DisplayText get() = DisplayText.Res(R.string.mastery_sort_progress_desc)
    /** 曲数順 — 習熟度の画面 */
    val sortSongCount: DisplayText get() = DisplayText.Res(R.string.mastery_sort_song_count)
    /** あなたの習熟度 — 習熟度の画面 */
    val summary: DisplayText get() = DisplayText.Res(R.string.mastery_summary)
    /** 習熟度 — 習熟度の画面 */
    val title: DisplayText get() = DisplayText.Res(R.string.mastery_title)
    /** 未設定 {count} — グループの行の下の段 — 引数: count (int) */
    fun unsetCount(count: Int): DisplayText = DisplayText.Res(R.string.mastery_unset_count, listOf(count))
    /** 習熟度の記録 — 失敗の知らせに入る操作の名前 */
    val writeSet: DisplayText get() = DisplayText.Res(R.string.mastery_write_set)
    /** 習熟度の取り消し — 失敗の知らせに入る操作の名前 */
    val writeUndo: DisplayText get() = DisplayText.Res(R.string.mastery_write_undo)
}
