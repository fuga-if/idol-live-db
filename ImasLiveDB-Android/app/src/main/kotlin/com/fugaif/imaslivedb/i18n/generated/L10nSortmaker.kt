// 生成物: i18n/catalog/sortmaker.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/sortmaker.json の文言。L10n.Sortmaker から引く (iOS の L10n.Sortmaker と同じ名前)。 */
object L10nSortmaker {
    /** 削除 — ソートメーカー・ティアー表 */
    val boardsDelete: DisplayText get() = DisplayText.Res(R.string.sortmaker_boards_delete)
    /** 「{title}」を削除しますか？ — title はティアー表の名前 — 引数: title (string) */
    fun boardsDeleteConfirm(title: String): DisplayText = DisplayText.Res(R.string.sortmaker_boards_delete_confirm, listOf(title))
    /** 長押しで削除できます。 — ソートメーカー・ティアー表 */
    val boardsDeleteNote: DisplayText get() = DisplayText.Res(R.string.sortmaker_boards_delete_note)
    /** {placed} / {total} 振り分け済み · {date} — date は保存した日時 — 引数: placed (int), total (int), date (string) */
    fun boardsSummary(placed: Int, total: Int, date: String): DisplayText = DisplayText.Res(R.string.sortmaker_boards_summary, listOf(placed, total, date))
    /** 保存したティアー表 — ソートメーカー・ティアー表 */
    val boardsTitle: DisplayText get() = DisplayText.Res(R.string.sortmaker_boards_title)
    /** 全順位 — ソートメーカー・ティアー表 */
    val depthAll: DisplayText get() = DisplayText.Res(R.string.sortmaker_depth_all)
    /** ベスト10 — ソートメーカー・ティアー表 */
    val depthTop10: DisplayText get() = DisplayText.Res(R.string.sortmaker_depth_top10)
    /** 段を追加 — ソートメーカー・ティアー表 */
    val editAddTier: DisplayText get() = DisplayText.Res(R.string.sortmaker_edit_add_tier)
    /** 表の名前 — 見出し */
    val editName: DisplayText get() = DisplayText.Res(R.string.sortmaker_edit_name)
    /** 画像の見出しになります。空にすると「{title}」に戻ります。 — title は既定の表の名前 — 引数: title (string) */
    fun editNameNote(title: String): DisplayText = DisplayText.Res(R.string.sortmaker_edit_name_note, listOf(title))
    /** 削除する段にいる {count} 件は未分類に戻ります。 — ソートメーカー・ティアー表 — 引数: count (int) */
    fun editRemovedNote(count: Int): DisplayText = DisplayText.Res(R.string.sortmaker_edit_removed_note, listOf(count))
    /** 保存 — ソートメーカー・ティアー表 */
    val editSave: DisplayText get() = DisplayText.Res(R.string.sortmaker_edit_save)
    /** 段の名前 — ソートメーカー・ティアー表 */
    val editTierName: DisplayText get() = DisplayText.Res(R.string.sortmaker_edit_tier_name)
    /** 段 ({count} / {max}) — 見出し。今の段の数 / 上限 — 引数: count (count), max (int) */
    fun editTiers(count: Int, max: Int): DisplayText = DisplayText.Plural(R.plurals.sortmaker_edit_tiers, count, listOf(count, max))
    /** 色の札をタップすると色が変わります。名前は{max}文字まで (「神」「沼」「好き」など)。上下の矢印で並べ替え、ゴミ箱で削除できます。 — 段の編集の下の説明 — 引数: max (int) */
    fun editTiersNoteAndroid(max: Int): DisplayText = DisplayText.Res(R.string.sortmaker_edit_tiers_note_android, listOf(max))
    /** 画像を作っています… — ソートメーカー・ティアー表 */
    val exportRendering: DisplayText get() = DisplayText.Res(R.string.sortmaker_export_rendering)
    /** 写真に保存 — ソートメーカー・ティアー表 */
    val exportSave: DisplayText get() = DisplayText.Res(R.string.sortmaker_export_save)
    /** 保存できませんでした。もう一度試してください。 — ソートメーカー・ティアー表 */
    val exportSaveFailed: DisplayText get() = DisplayText.Res(R.string.sortmaker_export_save_failed)
    /** 写真に保存しました — ソートメーカー・ティアー表 */
    val exportSaved: DisplayText get() = DisplayText.Res(R.string.sortmaker_export_saved)
    /** シェア — ソートメーカー・ティアー表 */
    val exportShare: DisplayText get() = DisplayText.Res(R.string.sortmaker_export_share)
    /** 画像にする — ソートメーカー・ティアー表 */
    val exportTitle: DisplayText get() = DisplayText.Res(R.string.sortmaker_export_title)
    /** 未分類の {count} 件は画像に入りません。 — ソートメーカー・ティアー表 — 引数: count (int) */
    fun exportUnplacedNote(count: Int): DisplayText = DisplayText.Res(R.string.sortmaker_export_unplaced_note, listOf(count))
    /** （見つかりません） — データから無くなった曲・アイドルの名前の代わり */
    val missing: DisplayText get() = DisplayText.Res(R.string.sortmaker_missing)
    /** 対象のうち {count} 件がデータの更新で見つからなくなりました。気になるときは設定から作り直してください。 — ソートメーカー・ティアー表 — 引数: count (count) */
    fun playMissingNote(count: Int): DisplayText = DisplayText.Plural(R.plurals.sortmaker_play_missing_note, count, listOf(count))
    /** 試聴 — ソートメーカー・ティアー表 */
    val playPreview: DisplayText get() = DisplayText.Res(R.string.sortmaker_play_preview)
    /** 停止 — 試聴を止めるボタン */
    val playPreviewStop: DisplayText get() = DisplayText.Res(R.string.sortmaker_play_preview_stop)
    /** いまの順位 — ソートメーカー・ティアー表 */
    val playProvisional: DisplayText get() = DisplayText.Res(R.string.sortmaker_play_provisional)
    /** ここまでの対戦で並んだ分だけの暫定順位です。 — ソートメーカー・ティアー表 */
    val playProvisionalNote: DisplayText get() = DisplayText.Res(R.string.sortmaker_play_provisional_note)
    /** どっちが好き？ — ソートメーカー・ティアー表 */
    val playQuestion: DisplayText get() = DisplayText.Res(R.string.sortmaker_play_question)
    /** 残り約{count}戦 · {percent}% — ソートメーカー・ティアー表 — 引数: count (count), percent (int) */
    fun playRemaining(count: Int, percent: Int): DisplayText = DisplayText.Plural(R.plurals.sortmaker_play_remaining, count, listOf(count, percent))
    /** 第{count}戦 — ソートメーカー・ティアー表 — 引数: count (count) */
    fun playRound(count: Int): DisplayText = DisplayText.Plural(R.plurals.sortmaker_play_round, count, listOf(count))
    /** 引き分け — ソートメーカー・ティアー表 */
    val playTie: DisplayText get() = DisplayText.Res(R.string.sortmaker_play_tie)
    /** 1つ戻る — 直前の答えを取り消すボタン */
    val playUndo: DisplayText get() = DisplayText.Res(R.string.sortmaker_play_undo)
    /** もう一度 — ソートメーカー・ティアー表 */
    val resultAgain: DisplayText get() = DisplayText.Res(R.string.sortmaker_result_again)
    /** まだ順位はありません — ソートメーカー・ティアー表 */
    val resultEmpty: DisplayText get() = DisplayText.Res(R.string.sortmaker_result_empty)
    /** あなたの好きなアイドルランキング — ソートメーカー・ティアー表 */
    val resultIdolTitle: DisplayText get() = DisplayText.Res(R.string.sortmaker_result_idol_title)
    /** 設定に戻ってやり直す — ソートメーカー・ティアー表 */
    val resultRestart: DisplayText get() = DisplayText.Res(R.string.sortmaker_result_restart)
    /** この結果を消して、同じ対象でやり直しますか？ — ソートメーカー・ティアー表 */
    val resultRestartConfirm: DisplayText get() = DisplayText.Res(R.string.sortmaker_result_restart_confirm)
    /** 結果をシェア — ソートメーカー・ティアー表 */
    val resultShare: DisplayText get() = DisplayText.Res(R.string.sortmaker_result_share)
    /** あなたの好きな曲ランキング — ソートメーカー・ティアー表 */
    val resultSongTitle: DisplayText get() = DisplayText.Res(R.string.sortmaker_result_song_title)
    /** {scope} · {count}戦で決定 — scope は対象の説明 — 引数: scope (string), count (count) */
    fun resultSummary(scope: String, count: Int): DisplayText = DisplayText.Plural(R.plurals.sortmaker_result_summary, count, listOf(scope, count))
    /** この順位でティアー表をつくる — ソートメーカー・ティアー表 */
    val resultToTier: DisplayText get() = DisplayText.Res(R.string.sortmaker_result_to_tier)
    /** 最後の1戦をやり直す — ソートメーカー・ティアー表 */
    val resultUndoLast: DisplayText get() = DisplayText.Res(R.string.sortmaker_result_undo_last)
    /** {scope}から全順位 — 対象の説明。scope は「シャイニーカラーズ・ソロ曲 28曲」 — 引数: scope (string) */
    fun scopeAll(scope: String): DisplayText = DisplayText.Res(R.string.sortmaker_scope_all, listOf(scope))
    /** 全ブランド — 対象の説明の部品 */
    val scopeAllBrands: DisplayText get() = DisplayText.Res(R.string.sortmaker_scope_all_brands)
    /** {name}ほか — 対象の説明の部品。3 人以上を選んだとき、1 人目の名前 — 引数: name (string) */
    fun scopeAndMore(name: String): DisplayText = DisplayText.Res(R.string.sortmaker_scope_and_more, listOf(name))
    /** ・ — 対象の説明の部品をつなぐ記号 (「シャイニーカラーズ・ソロ曲」) */
    val scopeSeparator: DisplayText get() = DisplayText.Res(R.string.sortmaker_scope_separator)
    /** {scope}からベスト10 — 対象の説明。scope は「シャイニーカラーズ・ソロ曲 28曲」 — 引数: scope (string) */
    fun scopeTop10(scope: String): DisplayText = DisplayText.Res(R.string.sortmaker_scope_top10, listOf(scope))
    /** 約{number} — 対戦の回数の目安。右に単位が付く — 引数: number (int) */
    fun setupAbout(number: Int): DisplayText = DisplayText.Res(R.string.sortmaker_setup_about, listOf(number))
    /** 対戦の目安 — ソートメーカー・ティアー表 */
    val setupBattles: DisplayText get() = DisplayText.Res(R.string.sortmaker_setup_battles)
    /** ブランド — ソートメーカー・ティアー表 */
    val setupBrands: DisplayText get() = DisplayText.Res(R.string.sortmaker_setup_brands)
    /** 複数選択可 · 空=全ブランド — ソートメーカー・ティアー表 */
    val setupBrandsNote: DisplayText get() = DisplayText.Res(R.string.sortmaker_setup_brands_note)
    /** 歌っているアイドルで絞る — ソートメーカー・ティアー表 */
    val setupBySinger: DisplayText get() = DisplayText.Res(R.string.sortmaker_setup_by_singer)
    /** 決める順位 — 見出し */
    val setupDepth: DisplayText get() = DisplayText.Res(R.string.sortmaker_setup_depth)
    /** 全部に順位をつけます — ソートメーカー・ティアー表 */
    val setupDepthAllNote: DisplayText get() = DisplayText.Res(R.string.sortmaker_setup_depth_all_note)
    /** 上位だけ決めるので対戦が少なく済みます — ソートメーカー・ティアー表 */
    val setupDepthTopNote: DisplayText get() = DisplayText.Res(R.string.sortmaker_setup_depth_top_note)
    /** 前回の結果 — ソートメーカー・ティアー表 */
    val setupLastResult: DisplayText get() = DisplayText.Res(R.string.sortmaker_setup_last_result)
    /** 長めです。途中保存されるので、少しずつ進めても大丈夫です。 — ソートメーカー・ティアー表 */
    val setupLong: DisplayText get() = DisplayText.Res(R.string.sortmaker_setup_long)
    /** 未分類は名前で絞り込めるので、全人からでも探して振り分けられます。 — ソートメーカー・ティアー表 */
    val setupManyIdols: DisplayText get() = DisplayText.Res(R.string.sortmaker_setup_many_idols)
    /** 未分類は名前で絞り込めるので、全曲からでも探して振り分けられます。 — ソートメーカー・ティアー表 */
    val setupManySongs: DisplayText get() = DisplayText.Res(R.string.sortmaker_setup_many_songs)
    /** 見る — 前回の結果を開くボタン */
    val setupOpenResult: DisplayText get() = DisplayText.Res(R.string.sortmaker_setup_open_result)
    /** {percent}% · {count}戦 済み — ソートメーカー・ティアー表 — 引数: percent (int), count (count) */
    fun setupProgress(percent: Int, count: Int): DisplayText = DisplayText.Plural(R.plurals.sortmaker_setup_progress, count, listOf(percent, count))
    /** リミックス・別バージョンも入れる — ソートメーカー・ティアー表 */
    val setupRemixes: DisplayText get() = DisplayText.Res(R.string.sortmaker_setup_remixes)
    /** 最初から始める — ソートメーカー・ティアー表 */
    val setupRestart: DisplayText get() = DisplayText.Res(R.string.sortmaker_setup_restart)
    /** 前回の結果を消して新しく始めますか？ — ソートメーカー・ティアー表 */
    val setupRestartFinished: DisplayText get() = DisplayText.Res(R.string.sortmaker_setup_restart_finished)
    /** 前回の続きを消して最初から始めますか？ — ソートメーカー・ティアー表 */
    val setupRestartUnfinished: DisplayText get() = DisplayText.Res(R.string.sortmaker_setup_restart_unfinished)
    /** 再開 — 途中のものを続けるボタン */
    val setupResume: DisplayText get() = DisplayText.Res(R.string.sortmaker_setup_resume)
    /** つづきから — ソートメーカー・ティアー表 */
    val setupResumeLabel: DisplayText get() = DisplayText.Res(R.string.sortmaker_setup_resume_label)
    /** アイドルの指定を外す — ソートメーカー・ティアー表 */
    val setupSingerClear: DisplayText get() = DisplayText.Res(R.string.sortmaker_setup_singer_clear)
    /** 指定なし — ソートメーカー・ティアー表 */
    val setupSingerNone: DisplayText get() = DisplayText.Res(R.string.sortmaker_setup_singer_none)
    /** 対戦を重ねると、あなたの好きなアイドルランキングができあがります。途中でやめても続きから遊べます。 — ソートメーカー・ティアー表 */
    val setupSortIdolsLead: DisplayText get() = DisplayText.Res(R.string.sortmaker_setup_sort_idols_lead)
    /** 対戦を重ねると、あなたの好きな曲ランキングができあがります。途中でやめても続きから遊べます。 — ソートメーカー・ティアー表 */
    val setupSortSongsLead: DisplayText get() = DisplayText.Res(R.string.sortmaker_setup_sort_songs_lead)
    /** 2つから好きな方を選ぶだけ — ソートメーカー・ティアー表 */
    val setupSortTitle: DisplayText get() = DisplayText.Res(R.string.sortmaker_setup_sort_title)
    /** はじめる — ソートメーカー・ティアー表 */
    val setupStart: DisplayText get() = DisplayText.Res(R.string.sortmaker_setup_start)
    /** ティアー表をつくる — ソートメーカー・ティアー表 */
    val setupStartTier: DisplayText get() = DisplayText.Res(R.string.sortmaker_setup_start_tier)
    /** 対象 — 対象の数の見出し */
    val setupTarget: DisplayText get() = DisplayText.Res(R.string.sortmaker_setup_target)
    /** 選んだ対象がぜんぶ未分類に並びます。段の数・名前・色は自由に変えられ、何枚でも端末に保存できます。 — ソートメーカー・ティアー表 */
    val setupTierLead: DisplayText get() = DisplayText.Res(R.string.sortmaker_setup_tier_lead)
    /** 段に振り分けて1枚の画像に — ソートメーカー・ティアー表 */
    val setupTierTitle: DisplayText get() = DisplayText.Res(R.string.sortmaker_setup_tier_title)
    /** 2{unit}以上になるように絞り込みをゆるめてください。 — unit は 曲 / 人 — 引数: unit (string) */
    fun setupTooFew(unit: String): DisplayText = DisplayText.Res(R.string.sortmaker_setup_too_few, listOf(unit))
    /** 1位 {name} — name は曲名かアイドル名 — 引数: name (string) */
    fun setupTopName(name: String): DisplayText = DisplayText.Res(R.string.sortmaker_setup_top_name, listOf(name))
    /** 曲の種類 — ソートメーカー・ティアー表 */
    val setupType: DisplayText get() = DisplayText.Res(R.string.sortmaker_setup_type)
    /** かなり長くなります。ブランドを絞るか「ベスト10」がおすすめです。途中保存されるので少しずつでも大丈夫です。 — ソートメーカー・ティアー表 */
    val setupVeryLong: DisplayText get() = DisplayText.Res(R.string.sortmaker_setup_very_long)
    /** テキストでシェア — ソートメーカー・ティアー表 */
    val shareText: DisplayText get() = DisplayText.Res(R.string.sortmaker_share_text)
    /** 全部振り分けました — ソートメーカー・ティアー表 */
    val tierAllPlaced: DisplayText get() = DisplayText.Res(R.string.sortmaker_tier_all_placed)
    /** 全部を未分類に戻す — ソートメーカー・ティアー表 */
    val tierClear: DisplayText get() = DisplayText.Res(R.string.sortmaker_tier_clear)
    /** 未分類に戻す — ソートメーカー・ティアー表 */
    val tierClearAction: DisplayText get() = DisplayText.Res(R.string.sortmaker_tier_clear_action)
    /** 全部を未分類に戻しますか？ — ソートメーカー・ティアー表 */
    val tierClearConfirm: DisplayText get() = DisplayText.Res(R.string.sortmaker_tier_clear_confirm)
    /** ここへ移す — ソートメーカー・ティアー表 */
    val tierDropHere: DisplayText get() = DisplayText.Res(R.string.sortmaker_tier_drop_here)
    /** 名前と段を編集 — ソートメーカー・ティアー表 */
    val tierEdit: DisplayText get() = DisplayText.Res(R.string.sortmaker_tier_edit)
    /** 段を編集 — ソートメーカー・ティアー表 */
    val tierEditTiers: DisplayText get() = DisplayText.Res(R.string.sortmaker_tier_edit_tiers)
    /** 名前で絞り込み — 入力欄の薄い文字 */
    val tierFilterIdols: DisplayText get() = DisplayText.Res(R.string.sortmaker_tier_filter_idols)
    /** 曲名・歌唱で絞り込み — 入力欄の薄い文字 */
    val tierFilterSongs: DisplayText get() = DisplayText.Res(R.string.sortmaker_tier_filter_songs)
    /** タップで選んで下のボタンで段を選ぶか、長押しでつかんで段まで運んでください。段の中の札の上に落とすと、その左に入ります。変えるたびに端末に保存されます。 — ソートメーカー・ティアー表 */
    val tierHowTo: DisplayText get() = DisplayText.Res(R.string.sortmaker_tier_how_to)
    /** 好きなアイドルティアー表 — 名前を付けていない表の名前 */
    val tierIdolDefault: DisplayText get() = DisplayText.Res(R.string.sortmaker_tier_idol_default)
    /** アイドルのティアー表 — ソートメーカー・ティアー表 */
    val tierIdolTitle: DisplayText get() = DisplayText.Res(R.string.sortmaker_tier_idol_title)
    /** その他 — メニューのボタンの読み上げ */
    val tierMoreA11y: DisplayText get() = DisplayText.Res(R.string.sortmaker_tier_more_a11y)
    /** 「{title}」をどこへ？ — title は曲名かアイドル名 — 引数: title (string) */
    fun tierMoveTitle(title: String): DisplayText = DisplayText.Res(R.string.sortmaker_tier_move_title, listOf(title))
    /** 当てはまるものがありません — ソートメーカー・ティアー表 */
    val tierNoMatch: DisplayText get() = DisplayText.Res(R.string.sortmaker_tier_no_match)
    /** ソート結果のたたき台に戻す — ソートメーカー・ティアー表 */
    val tierResetToSort: DisplayText get() = DisplayText.Res(R.string.sortmaker_tier_reset_to_sort)
    /** {name} {count}件 — name は段の名前 — 引数: name (string), count (int) */
    fun tierRowA11y(name: String, count: Int): DisplayText = DisplayText.Res(R.string.sortmaker_tier_row_a11y, listOf(name, count))
    /** 好きな曲ティアー表 — 名前を付けていない表の名前 */
    val tierSongDefault: DisplayText get() = DisplayText.Res(R.string.sortmaker_tier_song_default)
    /** 曲のティアー表 — ソートメーカー・ティアー表 */
    val tierSongTitle: DisplayText get() = DisplayText.Res(R.string.sortmaker_tier_song_title)
    /** {scope} · {placed} / {total} 振り分け済み — scope は対象の説明 — 引数: scope (string), placed (int), total (int) */
    fun tierSummary(scope: String, placed: Int, total: Int): DisplayText = DisplayText.Res(R.string.sortmaker_tier_summary, listOf(scope, placed, total))
    /** 未分類 — まだ段に入れていないもの */
    val tierUnplaced: DisplayText get() = DisplayText.Res(R.string.sortmaker_tier_unplaced)
    /** 好きなアイドルソート — 機能名。2 人ずつ選んで好きな順に並べる */
    val titleIdol: DisplayText get() = DisplayText.Res(R.string.sortmaker_title_idol)
    /** 好きな曲ソート — 機能名。2 曲ずつ選んで好きな順に並べる */
    val titleSong: DisplayText get() = DisplayText.Res(R.string.sortmaker_title_song)
    /** 全体曲 — 曲の種類の絞り込み。全員で歌う曲 */
    val typeAll: DisplayText get() = DisplayText.Res(R.string.sortmaker_type_all)
    /** すべて — 曲の種類の絞り込み */
    val typeAny: DisplayText get() = DisplayText.Res(R.string.sortmaker_type_any)
    /** ソロ曲 — 曲の種類の絞り込み */
    val typeSolo: DisplayText get() = DisplayText.Res(R.string.sortmaker_type_solo)
    /** ユニット曲 — 曲の種類の絞り込み */
    val typeUnit: DisplayText get() = DisplayText.Res(R.string.sortmaker_type_unit)
    /** 戦 — 対戦の回数に付く単位 */
    val unitBattles: DisplayText get() = DisplayText.Res(R.string.sortmaker_unit_battles)
    /** 人 — 数の横に付く単位 */
    val unitPeople: DisplayText get() = DisplayText.Res(R.string.sortmaker_unit_people)
    /** 曲 — 数の横に付く単位 */
    val unitSongs: DisplayText get() = DisplayText.Res(R.string.sortmaker_unit_songs)
    /** 不明 — データから無くなった曲・アイドルの読み上げ */
    val unknownA11y: DisplayText get() = DisplayText.Res(R.string.sortmaker_unknown_a11y)
}
