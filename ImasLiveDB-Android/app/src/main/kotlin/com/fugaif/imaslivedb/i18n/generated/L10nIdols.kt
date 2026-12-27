// 生成物: i18n/catalog/idols.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/idols.json の文言。L10n.Idols から引く (iOS の L10n.Idols と同じ名前)。 */
object L10nIdols {
    /** 両方 — アイドルの画面 */
    val callsBoth: DisplayText get() = DisplayText.Res(R.string.idols_calls_both)
    /** 呼び方をコピー — アイドルの画面 */
    val callsCopy: DisplayText get() = DisplayText.Res(R.string.idols_calls_copy)
    /** 呼び方はニコニコ大百科の呼称表・im@sparql (MIT License) などから。場面や時期で変わる呼び方は「／」で並べています。 — アイドルの画面 */
    val callsCredit: DisplayText get() = DisplayText.Res(R.string.idols_calls_credit)
    /** この向きの呼び方はまだ登録されていません。 — アイドルの画面 */
    val callsEmptyMessage: DisplayText get() = DisplayText.Res(R.string.idols_calls_empty_message)
    /** 呼び方がありません — アイドルの画面 */
    val callsEmptyTitle: DisplayText get() = DisplayText.Res(R.string.idols_calls_empty_title)
    /** {name}を呼ぶ — 向きの切り替え。相手がその人を呼ぶ — 引数: name (string) */
    fun callsIncoming(name: String): DisplayText = DisplayText.Res(R.string.idols_calls_incoming, listOf(name))
    /** 相手 → {name} — 列の題 — 引数: name (string) */
    fun callsIncomingHeader(name: String): DisplayText = DisplayText.Res(R.string.idols_calls_incoming_header, listOf(name))
    /** {name}を見る — アイドルの画面 — 引数: name (string) */
    fun callsOpen(name: String): DisplayText = DisplayText.Res(R.string.idols_calls_open, listOf(name))
    /** {name}が呼ぶ — 向きの切り替え。その人が相手を呼ぶ — 引数: name (string) */
    fun callsOutgoing(name: String): DisplayText = DisplayText.Res(R.string.idols_calls_outgoing, listOf(name))
    /** {name} → 相手 — 列の題 — 引数: name (string) */
    fun callsOutgoingHeader(name: String): DisplayText = DisplayText.Res(R.string.idols_calls_outgoing_header, listOf(name))
    /** {name}の呼び方 — アイドルの画面 — 引数: name (string) */
    fun callsScreenTitle(name: String): DisplayText = DisplayText.Res(R.string.idols_calls_screen_title, listOf(name))
    /** 名前・読み・呼び方を変えてみてください。 — アイドルの画面 */
    val callsSearchEmptyMessage: DisplayText get() = DisplayText.Res(R.string.idols_calls_search_empty_message)
    /** 見つかりません — アイドルの画面 */
    val callsSearchEmptyTitle: DisplayText get() = DisplayText.Res(R.string.idols_calls_search_empty_title)
    /** 名前・呼び方で探す — アイドルの画面 */
    val callsSearchPrompt: DisplayText get() = DisplayText.Res(R.string.idols_calls_search_prompt)
    /** 全員 — 呼び方の一覧を開くボタン */
    val callsSeeAll: DisplayText get() = DisplayText.Res(R.string.idols_calls_see_all)
    /** 呼び方 — アイドルの画面 */
    val callsTitle: DisplayText get() = DisplayText.Res(R.string.idols_calls_title)
    /** よみをコピー — アイドルの画面 */
    val copyKana: DisplayText get() = DisplayText.Res(R.string.idols_copy_kana)
    /** アイドル名をコピー — アイドルの画面 */
    val copyName: DisplayText get() = DisplayText.Res(R.string.idols_copy_name)
    /** その他 — アイドルの詳細の右上の ⋮ の読み上げ */
    val detailMoreA11y: DisplayText get() = DisplayText.Res(R.string.idols_detail_more_a11y)
    /** 別名 (カンマ区切り) — アイドルの画面 */
    val editAliases: DisplayText get() = DisplayText.Res(R.string.idols_edit_aliases)
    /** 属性 (cute/cool/passion 等) — アイドルの画面 */
    val editAttribute: DisplayText get() = DisplayText.Res(R.string.idols_edit_attribute)
    /** 出身地 — アイドルの画面 */
    val editBirthPlace: DisplayText get() = DisplayText.Res(R.string.idols_edit_birth_place)
    /** 誕生日 (MM-DD) — アイドルの画面 */
    val editBirthday: DisplayText get() = DisplayText.Res(R.string.idols_edit_birthday)
    /** 血液型 — アイドルの画面 */
    val editBloodType: DisplayText get() = DisplayText.Res(R.string.idols_edit_blood_type)
    /** 分類 — アイドルの画面 */
    val editCategory: DisplayText get() = DisplayText.Res(R.string.idols_edit_category)
    /** カラー (#hex) — アイドルの画面 */
    val editColor: DisplayText get() = DisplayText.Res(R.string.idols_edit_color)
    /** カラーは #RRGGBB。# を省いても保存時に補います。 — 入力欄の下の説明 */
    val editColorFooter: DisplayText get() = DisplayText.Res(R.string.idols_edit_color_footer)
    /** 実装日 (YYYY-MM-DD) — ゲームに登場した日 */
    val editDebutDate: DisplayText get() = DisplayText.Res(R.string.idols_edit_debut_date)
    /** カナ — アイドルの画面 */
    val editKana: DisplayText get() = DisplayText.Res(R.string.idols_edit_kana)
    /** 名前 — 編集画面の見出しと入力欄 */
    val editName: DisplayText get() = DisplayText.Res(R.string.idols_edit_name)
    /** ローマ字 — アイドルの画面 */
    val editRomaji: DisplayText get() = DisplayText.Res(R.string.idols_edit_romaji)
    /** アイドル編集 — アイドルの画面 */
    val editScreen: DisplayText get() = DisplayText.Res(R.string.idols_edit_screen)
    /** アイドル名表示中、CV名を別行で表示する — 「CV名を併記」の説明 */
    val filterShowCvNote: DisplayText get() = DisplayText.Res(R.string.idols_filter_show_cv_note)
    /** 追加 — ギャラリーの見出し右の、画像を選んで足すボタン */
    val galleryActionAdd: DisplayText get() = DisplayText.Res(R.string.idols_gallery_action_add)
    /** 削除 — ギャラリーの画像の長押しメニュー。画像を消す */
    val galleryActionDelete: DisplayText get() = DisplayText.Res(R.string.idols_gallery_action_delete)
    /** アイコンにする — ギャラリーの画像の長押しのメニュー */
    val galleryActionSetIcon: DisplayText get() = DisplayText.Res(R.string.idols_gallery_action_set_icon)
    /** 画像を追加すると、先頭の1枚がアイコンになります。画像はこの端末の中だけに保存され、どこにも送信されません。 — ギャラリーが空のときの説明 */
    val galleryEmptyHintLocal: DisplayText get() = DisplayText.Res(R.string.idols_gallery_empty_hint_local)
    /** ギャラリー — 取り込んだ画像のギャラリーの節の見出し (右に枚数) */
    val galleryHeader: DisplayText get() = DisplayText.Res(R.string.idols_gallery_header)
    /** 長押しでアイコン設定・ウィジェットのスライドショー対象・削除を切り替えられます。 — ギャラリーの下の説明 */
    val galleryLongPressHintAll: DisplayText get() = DisplayText.Res(R.string.idols_gallery_long_press_hint_all)
    /** アイコン — ギャラリーの先頭の画像に付くバッジ (その画像がアイコンになる)。iOS の GallerySectionView では呼称 (entityLabel) の既定値にも使う */
    val galleryPrimaryBadge: DisplayText get() = DisplayText.Res(R.string.idols_gallery_primary_badge)
    /** スライドショーに入れる — ギャラリーの画像の長押しメニュー。ウィジェットのスライドショーに出す */
    val gallerySlideshowAdd: DisplayText get() = DisplayText.Res(R.string.idols_gallery_slideshow_add)
    /** スライドショーから外す — ギャラリーの画像の長押しメニュー。ウィジェットのスライドショーに出さない */
    val gallerySlideshowRemove: DisplayText get() = DisplayText.Res(R.string.idols_gallery_slideshow_remove)
    /** 出演履歴 — アイドルの画面 */
    val history: DisplayText get() = DisplayText.Res(R.string.idols_history)
    /** アイコン写真を変更 — 顔のアイコンを押すと写真を選べることの読み上げ */
    val iconChangeA11y: DisplayText get() = DisplayText.Res(R.string.idols_icon_change_a11y)
    /** 該当するアイドルがいません — アイドルの画面 */
    val listFilterEmpty: DisplayText get() = DisplayText.Res(R.string.idols_list_filter_empty)
    /** 「{query}」に一致するアイドルはいません。 — 名前で絞り込んだ結果が空のとき — 引数: query (string) */
    fun listFilterNoMatch(query: String): DisplayText = DisplayText.Res(R.string.idols_list_filter_no_match, listOf(query))
    /** アイドル・CV名で絞り込み — アイドル一覧の名前の欄の薄い字 */
    val listFilterPrompt: DisplayText get() = DisplayText.Res(R.string.idols_list_filter_prompt)
    /** {order}順 ・ {count}人 — order は「年齢」「身長」など — 引数: order (string), count (count) */
    fun listSortedCount(order: String, count: Int): DisplayText = DisplayText.Plural(R.plurals.idols_list_sorted_count, count, listOf(order, count))
    /** アイドル — 一覧の上の切り替え (アイドル / ユニット) */
    val listTabIdols: DisplayText get() = DisplayText.Res(R.string.idols_list_tab_idols)
    /** ユニット — 一覧の上の切り替え (アイドル / ユニット) */
    val listTabUnits: DisplayText get() = DisplayText.Res(R.string.idols_list_tab_units)
    /** {target}で探す — アイドルの画面 — 引数: target (string) */
    fun listTargetEmptyAction(target: String): DisplayText = DisplayText.Res(R.string.idols_list_target_empty_action, listOf(target))
    /** 「{query}」は{target}で {count} 人見つかります — アイドルの画面 — 引数: query (string), target (string), count (count) */
    fun listTargetEmptyMessage(query: String, target: String, count: Int): DisplayText = DisplayText.Plural(R.plurals.idols_list_target_empty_message, count, listOf(query, target, count))
    /** {target}には見つかりません — target は「アイドル名」か「CV名」 — 引数: target (string) */
    fun listTargetEmptyTitle(target: String): DisplayText = DisplayText.Res(R.string.idols_list_target_empty_title, listOf(target))
    /** このアイドルのライブ出演・歌唱記録はまだ登録されていません。 — アイドルの画面 */
    val liveEmptyMessage: DisplayText get() = DisplayText.Res(R.string.idols_live_empty_message)
    /** ライブ記録はまだありません — アイドルの詳細のライブのタブが空のとき */
    val liveEmptyTitleRecords: DisplayText get() = DisplayText.Res(R.string.idols_live_empty_title_records)
    /** ライブ歌唱曲 — アイドルの画面 */
    val liveSongs: DisplayText get() = DisplayText.Res(R.string.idols_live_songs)
    /** 見た目 — アイドルの画面 */
    val look: DisplayText get() = DisplayText.Res(R.string.idols_look)
    /** {label}の髪型 — label は衣装や時期の名前 — 引数: label (string) */
    fun lookHairstyle(label: String): DisplayText = DisplayText.Res(R.string.idols_look_hairstyle, listOf(label))
    /** 次の出演 — アイドルの画面 */
    val nextShow: DisplayText get() = DisplayText.Res(R.string.idols_next_show)
    /** アイドル名で検索 — 検索欄のヒント */
    val pickerSearchPrompt: DisplayText get() = DisplayText.Res(R.string.idols_picker_search_prompt)
    /** {place}出身 — 同じ出身地のアイドルを探す札。place は出身地の名前 (データ) — 引数: place (string) */
    fun profileBirthPlace(place: String): DisplayText = DisplayText.Res(R.string.idols_profile_birth_place, listOf(place))
    /** {type}型 — 同じ血液型のアイドルを探す札 — 引数: type (string) */
    fun profileBloodType(type: String): DisplayText = DisplayText.Res(R.string.idols_profile_blood_type, listOf(type))
    /** 同じプロフィールのアイドル — 出身地・血液型などが同じアイドルを探す札の見出し */
    val profileSame: DisplayText get() = DisplayText.Res(R.string.idols_profile_same)
    /** タグが似ているアイドル — アイドルの画面 */
    val similarTitle: DisplayText get() = DisplayText.Res(R.string.idols_similar_title)
    /** {name} による「{title}」の披露記録はありません — アイドルの画面 — 引数: name (string), title (string) */
    fun songHistoryEmptyMessage(name: String, title: String): DisplayText = DisplayText.Res(R.string.idols_song_history_empty_message, listOf(name, title))
    /** 披露履歴がありません — アイドルの画面 */
    val songHistoryEmptyTitle: DisplayText get() = DisplayText.Res(R.string.idols_song_history_empty_title)
    /** 披露履歴 — アイドルの画面 */
    val songHistoryTitle: DisplayText get() = DisplayText.Res(R.string.idols_song_history_title)
    /** 原曲・所属ユニットの情報はまだ登録されていません。 — アイドルの詳細の楽曲・ユニットのタブが空のとき */
    val songsEmptyMessageUnits: DisplayText get() = DisplayText.Res(R.string.idols_songs_empty_message_units)
    /** 楽曲・ユニットがありません — アイドルの詳細の楽曲・ユニットのタブが空のとき */
    val songsEmptyTitleUnits: DisplayText get() = DisplayText.Res(R.string.idols_songs_empty_title_units)
    /** Pの呼び方 — アイドルの画面 */
    val speechProducer: DisplayText get() = DisplayText.Res(R.string.idols_speech_producer)
    /** 話し方 — アイドルの画面 */
    val speechTitle: DisplayText get() = DisplayText.Res(R.string.idols_speech_title)
    /** 出演 — 数の札 */
    val statsAppearances: DisplayText get() = DisplayText.Res(R.string.idols_stats_appearances)
    /** 歌唱曲 — 数の札 */
    val statsSongs: DisplayText get() = DisplayText.Res(R.string.idols_stats_songs)
    /** プロフィール — アイドルの画面 */
    val tabProfile: DisplayText get() = DisplayText.Res(R.string.idols_tab_profile)
    /** 楽曲・ユニット — アイドルの詳細のタブ */
    val tabSongsUnits: DisplayText get() = DisplayText.Res(R.string.idols_tab_songs_units)
    /** タグを追加 — アイドルの画面 */
    val tagsAdd: DisplayText get() = DisplayText.Res(R.string.idols_tags_add)
    /** タグはまだありません — アイドルの画面 */
    val tagsEmptyTitle: DisplayText get() = DisplayText.Res(R.string.idols_tags_empty_title)
    /** タグ付け・投票にはログインが必要です — アイドルの画面 */
    val tagsSignIn: DisplayText get() = DisplayText.Res(R.string.idols_tags_sign_in)
    /** CV名 — 一覧の検索と表示で、アイドルの名前と声優の名前のどちらを使うか */
    val targetCv: DisplayText get() = DisplayText.Res(R.string.idols_target_cv)
    /** アイドル名 — 一覧の検索と表示で、アイドルの名前と声優の名前のどちらを使うか */
    val targetName: DisplayText get() = DisplayText.Res(R.string.idols_target_name)
    /** 所属ユニット — アイドルの画面 */
    val units: DisplayText get() = DisplayText.Res(R.string.idols_units)
    /** 曲なしユニット — アイドルの画面 */
    val unitsWithoutSongs: DisplayText get() = DisplayText.Res(R.string.idols_units_without_songs)
    /** 担当の切り替え — 保存に失敗したときの「〇〇に失敗しました」に入る名前 */
    val writeMyPick: DisplayText get() = DisplayText.Res(R.string.idols_write_my_pick)
}
