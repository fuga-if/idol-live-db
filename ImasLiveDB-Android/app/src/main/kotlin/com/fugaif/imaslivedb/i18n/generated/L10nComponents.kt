// 生成物: i18n/catalog/components.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/components.json の文言。L10n.Components から引く (iOS の L10n.Components と同じ名前)。 */
object L10nComponents {
    /** 全て — 絞らない */
    val all: DisplayText get() = DisplayText.Res(R.string.components_all)
    /** 参加を登録 — スワイプのボタン */
    val attendanceAdd: DisplayText get() = DisplayText.Res(R.string.components_attendance_add)
    /** {kind}で参加 — kind は参加の形 (現地・配信など)。読み上げ — 引数: kind (string) */
    fun attendanceAddKindA11y(kind: String): DisplayText = DisplayText.Res(R.string.components_attendance_add_kind_a11y, listOf(kind))
    /** 参加を取り消す — 参加の記録を消すボタン */
    val attendanceCancel: DisplayText get() = DisplayText.Res(R.string.components_attendance_cancel)
    /** {kinds}で参加中 — 公演の行を引いたときのボタン。kinds は 現地・配信 など — 引数: kinds (string) */
    fun attendanceCurrent(kinds: String): DisplayText = DisplayText.Res(R.string.components_attendance_current, listOf(kinds))
    /** 参加形態を選ぶ (現地と配信のように複数付けられます) — 参加形態を選ぶシートの説明 */
    val attendanceSheetNote: DisplayText get() = DisplayText.Res(R.string.components_attendance_sheet_note)
    /** この公演への参加 — 参加形態を選ぶシートの題 (公演名が無いとき) */
    val attendanceSheetTitle: DisplayText get() = DisplayText.Res(R.string.components_attendance_sheet_title)
    /** コピー — 長押しメニュー */
    val copy: DisplayText get() = DisplayText.Res(R.string.components_copy)
    /** 参加状態 — 共通の部品 */
    val filterAttendance: DisplayText get() = DisplayText.Res(R.string.components_filter_attendance)
    /** 属性 — アイドルの属性 (キュートなど) */
    val filterAttribute: DisplayText get() = DisplayText.Res(R.string.components_filter_attribute)
    /** カテゴリ — タグの分類 */
    val filterCategory: DisplayText get() = DisplayText.Res(R.string.components_filter_category)
    /** 表示設定 — 共通の部品 */
    val filterDisplay: DisplayText get() = DisplayText.Res(R.string.components_filter_display)
    /** メモがあるアイドルのみ — 共通の部品 */
    val filterIdolNoteOnly: DisplayText get() = DisplayText.Res(R.string.components_filter_idol_note_only)
    /** 全て表示中 — 共通の部品 */
    val filterKindsAll: DisplayText get() = DisplayText.Res(R.string.components_filter_kinds_all)
    /** 担当のみ — 共通の部品 */
    val filterMyPickOnly: DisplayText get() = DisplayText.Res(R.string.components_filter_my_pick_only)
    /** ブランドの区切りを外して通しで並べます — 共通の部品 */
    val filterNoBrandGroups: DisplayText get() = DisplayText.Res(R.string.components_filter_no_brand_groups)
    /** CV名を併記 — 共通の部品 */
    val filterShowCv: DisplayText get() = DisplayText.Res(R.string.components_filter_show_cv)
    /** ライブが見つかりません — 共通の部品 */
    val filteredNoEvents: DisplayText get() = DisplayText.Res(R.string.components_filtered_no_events)
    /** アイドルが見つかりません — 共通の部品 */
    val filteredNoIdols: DisplayText get() = DisplayText.Res(R.string.components_filtered_no_idols)
    /** 公演が見つかりません — 共通の部品 */
    val filteredNoShows: DisplayText get() = DisplayText.Res(R.string.components_filtered_no_shows)
    /** 楽曲が見つかりません — 共通の部品 */
    val filteredNoSongs: DisplayText get() = DisplayText.Res(R.string.components_filtered_no_songs)
    /** 並び順 — 編集履歴の項目の名前 */
    val historyFieldSortOrder: DisplayText get() = DisplayText.Res(R.string.components_history_field_sort_order)
    /** 編集履歴 — 共通の部品 */
    val historyTitle: DisplayText get() = DisplayText.Res(R.string.components_history_title)
    /** アイドル名 / CV名で検索 — 検索欄の薄い文字 */
    val idolPickerSearchPrompt: DisplayText get() = DisplayText.Res(R.string.components_idol_picker_search_prompt)
    /** タグ・動画・投票にはログインが必要です。 — ログインを促すダイアログの本文 */
    val loginCommunityMessage: DisplayText get() = DisplayText.Res(R.string.components_login_community_message)
    /** ログインできませんでした。時間をおいてもう一度お試しください — ログインに失敗したときの一言 */
    val loginFailed: DisplayText get() = DisplayText.Res(R.string.components_login_failed)
    /** Googleでログイン — ログインを促すダイアログのボタン */
    val loginGoogle: DisplayText get() = DisplayText.Res(R.string.components_login_google)
    /** 未設定 — 習熟度を付けていない状態に戻すボタン */
    val masteryUnset: DisplayText get() = DisplayText.Res(R.string.components_mastery_unset)
    /** メモ — 見出し・ボタン */
    val note: DisplayText get() = DisplayText.Res(R.string.components_note)
    /** 決定 — 選んだものを決めるボタン */
    val pickerCommit: DisplayText get() = DisplayText.Res(R.string.components_picker_commit)
    /** Spotify で鳴らせませんでした — 共通の部品 */
    val spotifyFailed: DisplayText get() = DisplayText.Res(R.string.components_spotify_failed)
    /** Spotify を開く — 共通の部品 */
    val spotifyOpen: DisplayText get() = DisplayText.Res(R.string.components_spotify_open)
    /** 人 — 数の後ろに付く単位 */
    val unitPeople: DisplayText get() = DisplayText.Res(R.string.components_unit_people)
    /** ユニット名で検索 — 検索欄の薄い文字 */
    val unitPickerSearchPrompt: DisplayText get() = DisplayText.Res(R.string.components_unit_picker_search_prompt)
    /** ユニットを選択 — 共通の部品 */
    val unitPickerTitle: DisplayText get() = DisplayText.Res(R.string.components_unit_picker_title)
    /** 旧: {name} — 会場の前の名前 — 引数: name (string) */
    fun venuePickerFormer(name: String): DisplayText = DisplayText.Res(R.string.components_venue_picker_former, listOf(name))
    /** 「{query}」に一致する会場がありません — 共通の部品 — 引数: query (string) */
    fun venuePickerNoMatch(query: String): DisplayText = DisplayText.Res(R.string.components_venue_picker_no_match, listOf(query))
    /** 小窓を閉じる — 読み上げ */
    val videoCloseA11y: DisplayText get() = DisplayText.Res(R.string.components_video_close_a11y)
    /** YouTube で開く — 共通の部品 */
    val videoOpenYoutube: DisplayText get() = DisplayText.Res(R.string.components_video_open_youtube)
    /** 大きさを切り替える — 小窓の大きさ。読み上げ */
    val videoResizeA11y: DisplayText get() = DisplayText.Res(R.string.components_video_resize_a11y)
    /** 参考動画 — 見出し・題の無い動画の名前 */
    val videoTitle: DisplayText get() = DisplayText.Res(R.string.components_video_title)
    /** マークの切り替え — 保存に失敗したときの知らせに入る操作の名前 */
    val writeMark: DisplayText get() = DisplayText.Res(R.string.components_write_mark)
    /** 習熟度の記録 — 保存できなかった操作の名前 */
    val writeMastery: DisplayText get() = DisplayText.Res(R.string.components_write_mastery)
}
