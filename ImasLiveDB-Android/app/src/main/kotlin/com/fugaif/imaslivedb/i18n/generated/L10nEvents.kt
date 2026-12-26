// 生成物: i18n/catalog/events.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/events.json の文言。L10n.Events から引く (iOS の L10n.Events と同じ名前)。 */
object L10nEvents {
    /** 全公演に現地参加 — 全公演にまとめて現地参加を付ける行 */
    val attendanceAllLive: DisplayText get() = DisplayText.Res(R.string.events_attendance_all_live)
    /** 公演ごとに参加形態を選べます。現地と配信のように複数付けられます。回収率には現地参加だけが数えられます。 — 参加の記録のシートの説明 */
    val attendanceFooterShort: DisplayText get() = DisplayText.Res(R.string.events_attendance_footer_short)
    /** 参加した公演 — シートの題 */
    val attendanceTitle: DisplayText get() = DisplayText.Res(R.string.events_attendance_title)
    /** {count}名 — 人数 — 引数: count (count) */
    fun castCount(count: Int): DisplayText = DisplayText.Plural(R.plurals.events_cast_count, count, listOf(count))
    /** 全員集合！ — ブランドの全員が出演したとき */
    val castFull: DisplayText get() = DisplayText.Res(R.string.events_cast_full)
    /** ゲスト — 出演者の役割 */
    val castGuest: DisplayText get() = DisplayText.Res(R.string.events_cast_guest)
    /** 主演 — 出演者の役割 */
    val castLead: DisplayText get() = DisplayText.Res(R.string.events_cast_lead)
    /** {present}/{all} 名 — 出演した人数/ブランドの人数 — 引数: present (int), all (int) */
    fun castRatio(present: Int, all: Int): DisplayText = DisplayText.Res(R.string.events_cast_ratio, listOf(present, all))
    /** {count} 着 — 衣装の数 — 引数: count (count) */
    fun costumeCount(count: Int): DisplayText = DisplayText.Plural(R.plurals.events_costume_count, count, listOf(count))
    /** 衣装 — 見出し */
    val costumeHeader: DisplayText get() = DisplayText.Res(R.string.events_costume_header)
    /** 個別衣装 — 1 人だけの衣装をまとめた行 */
    val costumeIndividual: DisplayText get() = DisplayText.Res(R.string.events_costume_individual)
    /** {count} 公演で着用 — 衣装を着た公演の数 — 引数: count (count) */
    fun costumeShowCount(count: Int): DisplayText = DisplayText.Plural(R.plurals.events_costume_show_count, count, listOf(count))
    /** {count}件 — 件数 — 引数: count (count) */
    fun count(count: Int): DisplayText = DisplayText.Plural(R.plurals.events_count, count, listOf(count))
    /** 名前は、入れた人が設定で「公演ページに名前を載せる」を選んだときだけ出ます。 — セトリを入れた人の一覧の下の説明 */
    val creditFooterSettings: DisplayText get() = DisplayText.Res(R.string.events_credit_footer_settings)
    /** {names} ほか {count} 人 — 名前を載せる人と、載せない人の数 — 引数: names (string), count (count) */
    fun creditNamesAnd(names: String, count: Int): DisplayText = DisplayText.Plural(R.plurals.events_credit_names_and, count, listOf(names, count))
    /** 歌詞入力 — 公演ページの、セトリを入れた人の節 */
    val creditRoleLyrics: DisplayText get() = DisplayText.Res(R.string.events_credit_role_lyrics)
    /** 歌唱者 — 公演ページの、セトリを入れた人の節 */
    val creditRolePerformers: DisplayText get() = DisplayText.Res(R.string.events_credit_role_performers)
    /** セトリ入力 — 公演ページの、セトリを入れた人の節 */
    val creditRoleSetlist: DisplayText get() = DisplayText.Res(R.string.events_credit_role_setlist)
    /** このセトリを入れた人 — 見出し */
    val creditTitle: DisplayText get() = DisplayText.Res(R.string.events_credit_title)
    /** {count} 人 — 名前を載せない人だけのとき — 引数: count (count) */
    fun creditUnnamed(count: Int): DisplayText = DisplayText.Plural(R.plurals.events_credit_unnamed, count, listOf(count))
    /** 日付は YYYY-MM-DD 形式で入力してください — 保存できない理由 */
    val editBadDate: DisplayText get() = DisplayText.Res(R.string.events_edit_bad_date)
    /** 基本情報 — 編集画面の見出し */
    val editBasic: DisplayText get() = DisplayText.Res(R.string.events_edit_basic)
    /** 削除する — 確かめのボタン */
    val editDelete: DisplayText get() = DisplayText.Res(R.string.events_edit_delete)
    /** イベント名 — 入力欄 */
    val editEventName: DisplayText get() = DisplayText.Res(R.string.events_edit_event_name)
    /** 入力エラー — 誤りのある入力欄の読み上げ */
    val editInputErrorA11y: DisplayText get() = DisplayText.Res(R.string.events_edit_input_error_a11y)
    /** 合同ブランド (カンマ区切り) — 入力欄 */
    val editJointBrands: DisplayText get() = DisplayText.Res(R.string.events_edit_joint_brands)
    /** 合同ブランドはブランド ID をカンマ区切りで (例: 315,283)。 — 入力欄の下の説明 */
    val editJointBrandsFooter: DisplayText get() = DisplayText.Res(R.string.events_edit_joint_brands_footer)
    /** 変更しない ({kind}) — kind はサーバの種別の値 — 引数: kind (string) */
    fun editKeepKind(kind: String): DisplayText = DisplayText.Res(R.string.events_edit_keep_kind, listOf(kind))
    /** 種別 — 入力欄 */
    val editKind: DisplayText get() = DisplayText.Res(R.string.events_edit_kind)
    /** ライブを追加 — 画面の題・編集の種類 */
    val editLiveCreate: DisplayText get() = DisplayText.Res(R.string.events_edit_live_create)
    /** ライブ編集 — 画面の題 */
    val editLiveUpdate: DisplayText get() = DisplayText.Res(R.string.events_edit_live_update)
    /** イベント名を入力してください — 保存できない理由 */
    val editNeedEventName: DisplayText get() = DisplayText.Res(R.string.events_edit_need_event_name)
    /** 公演名と日付は必須です — 保存できない理由 */
    val editNeedShowFields: DisplayText get() = DisplayText.Res(R.string.events_edit_need_show_fields)
    /** 保存に失敗しました (ID 未確定) — 保存の失敗 */
    val editNoId: DisplayText get() = DisplayText.Res(R.string.events_edit_no_id)
    /** 公式チケットページ URL — 入力欄 */
    val editOfficialTicketUrl: DisplayText get() = DisplayText.Res(R.string.events_edit_official_ticket_url)
    /** 出演形態 — 入力欄 */
    val editPerformerType: DisplayText get() = DisplayText.Res(R.string.events_edit_performer_type)
    /** 受付は未登録です — チケット受付の一覧が空のとき */
    val editSalesEmpty: DisplayText get() = DisplayText.Res(R.string.events_edit_sales_empty)
    /** 受付ごとの日程・当落・申込リンクは各行から編集します。 — チケット受付の一覧の下の説明 */
    val editSalesFooter: DisplayText get() = DisplayText.Res(R.string.events_edit_sales_footer)
    /** 保存中… — 保存している間の覆い */
    val editSaving: DisplayText get() = DisplayText.Res(R.string.events_edit_saving)
    /** 日付 (YYYY-MM-DD) — 入力欄 */
    val editShowDate: DisplayText get() = DisplayText.Res(R.string.events_edit_show_date)
    /** 公演名 — 入力欄 */
    val editShowName: DisplayText get() = DisplayText.Res(R.string.events_edit_show_name)
    /** 公演編集 — 画面の題 */
    val editShowUpdate: DisplayText get() = DisplayText.Res(R.string.events_edit_show_update)
    /** 並び順 — 並べる順番の数字 */
    val editSortOrder: DisplayText get() = DisplayText.Res(R.string.events_edit_sort_order)
    /** 開演時刻 (HH:mm) — 入力欄 */
    val editStartTime: DisplayText get() = DisplayText.Res(R.string.events_edit_start_time)
    /** チケット — 見出し */
    val editTicket: DisplayText get() = DisplayText.Res(R.string.events_edit_ticket)
    /** 未指定 — 選んでいないとき */
    val editUnset: DisplayText get() = DisplayText.Res(R.string.events_edit_unset)
    /** 会場所在地 — 入力欄 */
    val editVenueCity: DisplayText get() = DisplayText.Res(R.string.events_edit_venue_city)
    /** 会場の形態 — 入力欄 */
    val editVenueMode: DisplayText get() = DisplayText.Res(R.string.events_edit_venue_mode)
    /** 参加済み — 絞り込みの札 */
    val filterAttended: DisplayText get() = DisplayText.Res(R.string.events_filter_attended)
    /** フィルタを解除 — 絞り込みを全部外すボタン */
    val filterClear: DisplayText get() = DisplayText.Res(R.string.events_filter_clear)
    /** 除外: {kind} — 絞り込みの札。kind は種類の名前 — 引数: kind (string) */
    fun filterExcluded(kind: String): DisplayText = DisplayText.Res(R.string.events_filter_excluded, listOf(kind))
    /** お気に入り — 絞り込みの札 */
    val filterFavorite: DisplayText get() = DisplayText.Res(R.string.events_filter_favorite)
    /** メモあり — 絞り込みの札 */
    val filterHasNote: DisplayText get() = DisplayText.Res(R.string.events_filter_has_note)
    /** 配信を除く — 絞り込みのスイッチと札 */
    val filterHideStream: DisplayText get() = DisplayText.Res(R.string.events_filter_hide_stream)
    /** 配信・番組だけのイベント (公演として開かれていないもの) を一覧から隠す — スイッチの説明 */
    val filterHideStreamDetail: DisplayText get() = DisplayText.Res(R.string.events_filter_hide_stream_detail)
    /** 未参加 — 絞り込みの札 */
    val filterNotAttended: DisplayText get() = DisplayText.Res(R.string.events_filter_not_attended)
    /** メモがあるライブのみ — 絞り込みのスイッチ */
    val filterNoteOnly: DisplayText get() = DisplayText.Res(R.string.events_filter_note_only)
    /** セトリ情報がないライブも表示 — 絞り込みのスイッチ */
    val filterShowEmpty: DisplayText get() = DisplayText.Res(R.string.events_filter_show_empty)
    /** 空イベントも表示 — 効いている絞り込みの札 */
    val filterShowEmptyChip: DisplayText get() = DisplayText.Res(R.string.events_filter_show_empty_chip)
    /** 公演がまだ登録されていないライブを一覧に出す — スイッチの説明 */
    val filterShowEmptyDetail: DisplayText get() = DisplayText.Res(R.string.events_filter_show_empty_detail)
    /** このセトリの「{title}」で折った本数です。この端末の中だけに残ります。 — サイリウムの本数を直すシートの説明 — 引数: title (string) */
    fun glowstickFooter(title: String): DisplayText = DisplayText.Res(R.string.events_glowstick_footer, listOf(title))
    /** 本 — サイリウムの本数の単位 (数字の横) */
    val glowstickUnit: DisplayText get() = DisplayText.Res(R.string.events_glowstick_unit)
    /** まだ編集されていません — セトリの編集履歴が空のとき */
    val historyEmpty: DisplayText get() = DisplayText.Res(R.string.events_history_empty)
    /** ブランド — 項目名 */
    val infoBrand: DisplayText get() = DisplayText.Res(R.string.events_info_brand)
    /** キャパ — 項目名 */
    val infoCapacity: DisplayText get() = DisplayText.Res(R.string.events_info_capacity)
    /** {count}人 — 会場に入る人数 (桁区切り済み) — 引数: count (string) */
    fun infoCapacityValue(count: String): DisplayText = DisplayText.Res(R.string.events_info_capacity_value, listOf(count))
    /** キャスト — 数の札 */
    val infoCast: DisplayText get() = DisplayText.Res(R.string.events_info_cast)
    /** 日付 — 項目名 */
    val infoDate: DisplayText get() = DisplayText.Res(R.string.events_info_date)
    /** 当落発表 {date} — date は日時 — 引数: date (string) */
    fun infoLotteryResult(date: String): DisplayText = DisplayText.Res(R.string.events_info_lottery_result, listOf(date))
    /** 公式チケットページを開く — 公演ページの公演情報 */
    val infoOpenOfficialTicket: DisplayText get() = DisplayText.Res(R.string.events_info_open_official_ticket)
    /** 申込ページを開く — 公演ページの公演情報 */
    val infoOpenSale: DisplayText get() = DisplayText.Res(R.string.events_info_open_sale)
    /** このライブの円盤を持っている — 印を付ける行 */
    val infoOwnsDisc: DisplayText get() = DisplayText.Res(R.string.events_info_owns_disc)
    /** 推定含む — 価格の注記 */
    val infoPriceEstimated: DisplayText get() = DisplayText.Res(R.string.events_info_price_estimated)
    /** 申込を記録 — 公演ページの公演情報 */
    val infoRecordAdd: DisplayText get() = DisplayText.Res(R.string.events_info_record_add)
    /** 記録を変える — 公演ページの公演情報 */
    val infoRecordChange: DisplayText get() = DisplayText.Res(R.string.events_info_record_change)
    /** 記録を外す — 公演ページの公演情報 */
    val infoRecordRemove: DisplayText get() = DisplayText.Res(R.string.events_info_record_remove)
    /** チケット受付 — 見出し */
    val infoSales: DisplayText get() = DisplayText.Res(R.string.events_info_sales)
    /** 受付を追加 — 公演ページの公演情報 */
    val infoSalesAdd: DisplayText get() = DisplayText.Res(R.string.events_info_sales_add)
    /** チケット受付は未登録です — 公演ページの公演情報 */
    val infoSalesEmpty: DisplayText get() = DisplayText.Res(R.string.events_info_sales_empty)
    /** 配信 — 項目名 */
    val infoStream: DisplayText get() = DisplayText.Res(R.string.events_info_stream)
    /** {name} (推定) — name は券の名前 — 引数: name (string) */
    fun infoTicketEstimated(name: String): DisplayText = DisplayText.Res(R.string.events_info_ticket_estimated, listOf(name))
    /** 曲（延べ） — 数の札 */
    val infoTotalSongs: DisplayText get() = DisplayText.Res(R.string.events_info_total_songs)
    /** ユニーク曲 — 数の札。重なりを除いた曲数 */
    val infoUniqueSongs: DisplayText get() = DisplayText.Res(R.string.events_info_unique_songs)
    /** 会場 — 項目名 */
    val infoVenue: DisplayText get() = DisplayText.Res(R.string.events_info_venue)
    /** 年度 — 項目名 */
    val infoYear: DisplayText get() = DisplayText.Res(R.string.events_info_year)
    /** {year}年 — 公演ページの公演情報 — 引数: year (string) */
    fun infoYearValue(year: String): DisplayText = DisplayText.Res(R.string.events_info_year_value, listOf(year))
    /** 会場絞り込みを解除 — 会場の札の × の読み上げ */
    val listClearVenueA11y: DisplayText get() = DisplayText.Res(R.string.events_list_clear_venue_a11y)
    /** 畳む — 広げた一覧を戻す行 */
    val listCollapse: DisplayText get() = DisplayText.Res(R.string.events_list_collapse)
    /** ほかのアーカイブ — 隠れているアーカイブを広げる行 */
    val listMoreArchives: DisplayText get() = DisplayText.Res(R.string.events_list_more_archives)
    /** ほかの受付 — 隠れている受付を広げる行 */
    val listMoreSales: DisplayText get() = DisplayText.Res(R.string.events_list_more_sales)
    /** ライブ名で絞り込み — 一覧を絞る欄のヒント */
    val listNamePrompt: DisplayText get() = DisplayText.Res(R.string.events_list_name_prompt)
    /** 受付中のチケット — 見出し */
    val listOpenSales: DisplayText get() = DisplayText.Res(R.string.events_list_open_sales)
    /** 開催済み — ライブの一覧の切り替え */
    val listPast: DisplayText get() = DisplayText.Res(R.string.events_list_past)
    /** 開催済みのライブはまだ登録されていません。 — ライブの一覧 */
    val listPastEmptyMessage: DisplayText get() = DisplayText.Res(R.string.events_list_past_empty_message)
    /** 開催済みのライブがありません — ライブの一覧 */
    val listPastEmptyTitle: DisplayText get() = DisplayText.Res(R.string.events_list_past_empty_title)
    /** 絞り込み結果がありません — 検索で 1 件も残らなかったとき */
    val listSearchEmptyTitle: DisplayText get() = DisplayText.Res(R.string.events_list_search_empty_title)
    /** ライブ — 画面の題 */
    val listTitle: DisplayText get() = DisplayText.Res(R.string.events_list_title)
    /** 今後の予定 — ライブの一覧の切り替え */
    val listUpcoming: DisplayText get() = DisplayText.Res(R.string.events_list_upcoming)
    /** 現在、登録されている今後のライブはありません。「開催済み」タブもご確認ください。 — ライブの一覧 */
    val listUpcomingEmptyMessage: DisplayText get() = DisplayText.Res(R.string.events_list_upcoming_empty_message)
    /** 今後の予定はありません — ライブの一覧 */
    val listUpcomingEmptyTitle: DisplayText get() = DisplayText.Res(R.string.events_list_upcoming_empty_title)
    /** 会場を絞り込み — 会場を選ぶシートの検索欄のヒント */
    val listVenuePrompt: DisplayText get() = DisplayText.Res(R.string.events_list_venue_prompt)
    /** この公演の思い出・持ち物・同行者など — メモの入力欄のヒント */
    val markNotePlaceholder: DisplayText get() = DisplayText.Res(R.string.events_mark_note_placeholder)
    /** 例: アリーナ A6 ブロック 12番 — 座席の入力欄のヒント */
    val markSeatPlaceholder: DisplayText get() = DisplayText.Res(R.string.events_mark_seat_placeholder)
    /** 視聴 — 配信を見た印 */
    val markWatched: DisplayText get() = DisplayText.Res(R.string.events_mark_watched)
    /** 公演を追加 — 公演ページの右上のメニュー */
    val menuAddShow: DisplayText get() = DisplayText.Res(R.string.events_menu_add_show)
    /** ライブ名をコピー — 公演ページの右上のメニュー */
    val menuCopyName: DisplayText get() = DisplayText.Res(R.string.events_menu_copy_name)
    /** ライブを編集 — 公演ページの右上のメニュー */
    val menuEditEvent: DisplayText get() = DisplayText.Res(R.string.events_menu_edit_event)
    /** セトリを編集 — 公演ページの右上のメニュー */
    val menuEditSetlist: DisplayText get() = DisplayText.Res(R.string.events_menu_edit_setlist)
    /** 公演を編集 — 公演ページの右上のメニュー */
    val menuEditShow: DisplayText get() = DisplayText.Res(R.string.events_menu_edit_show)
    /** ライブの編集履歴 — 公演ページの右上のメニュー */
    val menuEventHistory: DisplayText get() = DisplayText.Res(R.string.events_menu_event_history)
    /** この公演の披露で投票を作る — 公演ページの右上のメニュー */
    val menuMakePoll: DisplayText get() = DisplayText.Res(R.string.events_menu_make_poll)
    /** その他 — 右上のメニューのボタンの読み上げ */
    val menuMoreA11y: DisplayText get() = DisplayText.Res(R.string.events_menu_more_a11y)
    /** 公式ページを開く — 公演ページの右上のメニュー */
    val menuOpenOfficial: DisplayText get() = DisplayText.Res(R.string.events_menu_open_official)
    /** セトリの編集履歴 — 公演ページの右上のメニュー */
    val menuSetlistHistory: DisplayText get() = DisplayText.Res(R.string.events_menu_setlist_history)
    /** この公演をシェア — 公演ページの右上のメニュー */
    val menuShareShow: DisplayText get() = DisplayText.Res(R.string.events_menu_share_show)
    /** Spotifyプレイリストに追加 — 公演ページの右上のメニュー */
    val menuSpotify: DisplayText get() = DisplayText.Res(R.string.events_menu_spotify)
    /** セトリを追加 — 公演ページで、まだ登録が無いとき */
    val pageAddSetlist: DisplayText get() = DisplayText.Res(R.string.events_page_add_setlist)
    /** 全画面で見る — バナー画像を押したときの動作の読み上げ */
    val pageBannerFullA11y: DisplayText get() = DisplayText.Res(R.string.events_page_banner_full_a11y)
    /** セトリは公演後に登録されます — 公演ページで、まだ登録が無いとき */
    val pageBeforeShowMessage: DisplayText get() = DisplayText.Res(R.string.events_page_before_show_message)
    /** 公演前です — 公演ページで、まだ登録が無いとき */
    val pageBeforeShowTitle: DisplayText get() = DisplayText.Res(R.string.events_page_before_show_title)
    /** セトリ・出演者が登録されると表示されます — 公演ページで、まだ登録が無いとき */
    val pageNoCastMessage: DisplayText get() = DisplayText.Res(R.string.events_page_no_cast_message)
    /** 出演情報がありません — 公演ページで、まだ登録が無いとき */
    val pageNoCastTitle: DisplayText get() = DisplayText.Res(R.string.events_page_no_cast_title)
    /** このライブのセトリはまだ登録されていません。ログインして編集に参加できます — 公演ページで、まだ登録が無いとき */
    val pageNoSetlistMessage: DisplayText get() = DisplayText.Res(R.string.events_page_no_setlist_message)
    /** セトリ未登録 — 公演ページで、まだ登録が無いとき */
    val pageNoSetlistTitle: DisplayText get() = DisplayText.Res(R.string.events_page_no_setlist_title)
    /** 「追加」から公演を登録できます — 公演ページで、まだ登録が無いとき */
    val pageNoShowMessage: DisplayText get() = DisplayText.Res(R.string.events_page_no_show_message)
    /** 公演がまだありません — 公演ページで、まだ登録が無いとき */
    val pageNoShowTitle: DisplayText get() = DisplayText.Res(R.string.events_page_no_show_title)
    /** 編集や 👍 での投票にはログインが必要です。 — ログインを促すダイアログの本文 */
    val pageSignInRequired: DisplayText get() = DisplayText.Res(R.string.events_page_sign_in_required)
    /** プレイリスト — 知らせの見出し */
    val playlistTitle: DisplayText get() = DisplayText.Res(R.string.events_playlist_title)
    /** 予想を追加 — ボタン */
    val predictionAdd: DisplayText get() = DisplayText.Res(R.string.events_prediction_add)
    /** {count}曲の追加に失敗しました — 投票の失敗 — 引数: count (count) */
    fun predictionAddFailed(count: Int): DisplayText = DisplayText.Plural(R.plurals.events_prediction_add_failed, count, listOf(count))
    /** 「予想を追加」から、来そうな曲に投票しよう — 空の画面の説明。「予想を追加」は events.prediction.add */
    val predictionEmptyMessage: DisplayText get() = DisplayText.Res(R.string.events_prediction_empty_message)
    /** まだ予想がありません — 空の画面の題 */
    val predictionEmptyTitle: DisplayText get() = DisplayText.Res(R.string.events_prediction_empty_title)
    /** 残り{left}/{max} — 残りの票/上限 — 引数: left (int), max (int) */
    fun predictionLeft(left: Int, max: Int): DisplayText = DisplayText.Res(R.string.events_prediction_left, listOf(left, max))
    /** 機械予測 — 見出し */
    val predictionMachine: DisplayText get() = DisplayText.Res(R.string.events_prediction_machine)
    /** 過去のセトリから推定 — 機械予測の説明 */
    val predictionMachineNote: DisplayText get() = DisplayText.Res(R.string.events_prediction_machine_note)
    /** 1公演{max}票までなので、{count}曲は投票できませんでした — 票の上限を超えた — 引数: max (int), count (count) */
    fun predictionOverLimit(max: Int, count: Int): DisplayText = DisplayText.Plural(R.plurals.events_prediction_over_limit, count, listOf(max, count))
    /** 予想に入れる — 機械予測の曲を自分の予想に加えるボタン */
    val predictionPromote: DisplayText get() = DisplayText.Res(R.string.events_prediction_promote)
    /** {name}を予想に入れる — 機械予測の曲を自分の予想に加えるボタンの読み上げ — 引数: name (string) */
    fun predictionPromoteA11y(name: String): DisplayText = DisplayText.Res(R.string.events_prediction_promote_a11y, listOf(name))
    /** ログインが必要です — 空の画面の題 */
    val predictionSignInTitle: DisplayText get() = DisplayText.Res(R.string.events_prediction_sign_in_title)
    /** セトリ予想の投票にはログインが必要です — ログインの案内 */
    val predictionSignInPrompt: DisplayText get() = DisplayText.Res(R.string.events_prediction_sign_in_prompt)
    /** セトリ予想の投票にはログインが必要です。 — ログインを促すダイアログの本文 */
    val predictionSignInRequired: DisplayText get() = DisplayText.Res(R.string.events_prediction_sign_in_required)
    /** セトリ予想 — 見出し */
    val predictionTitle: DisplayText get() = DisplayText.Res(R.string.events_prediction_title)
    /** 予想 — 投票するボタン。せまい */
    val predictionVote: DisplayText get() = DisplayText.Res(R.string.events_prediction_vote)
    /** 投票を取り消す — 投票のボタンの読み上げ */
    val predictionVoteCancelA11y: DisplayText get() = DisplayText.Res(R.string.events_prediction_vote_cancel_a11y)
    /** この曲に投票 — 投票のボタンの読み上げ */
    val predictionVoteSongA11y: DisplayText get() = DisplayText.Res(R.string.events_prediction_vote_song_a11y)
    /** 投票済 — 投票したあとのボタン */
    val predictionVoted: DisplayText get() = DisplayText.Res(R.string.events_prediction_voted)
    /** {count}票 — 票数 — 引数: count (count) */
    fun predictionVotes(count: Int): DisplayText = DisplayText.Plural(R.plurals.events_prediction_votes, count, listOf(count))
    /** あなたの予想 {voted}/{max} — 自分が入れた票の数/上限 — 引数: voted (int), max (int) */
    fun predictionYours(voted: Int, max: Int): DisplayText = DisplayText.Res(R.string.events_prediction_yours, listOf(voted, max))
    /** 直す — 公演ページの参戦レポ */
    val reportEdit: DisplayText get() = DisplayText.Res(R.string.events_report_edit)
    /** 自分の参戦レポ — 見出し */
    val reportMine: DisplayText get() = DisplayText.Res(R.string.events_report_mine)
    /** 開けませんでした — 公演ページの参戦レポ */
    val reportOpenFailed: DisplayText get() = DisplayText.Res(R.string.events_report_open_failed)
    /** みんなの参戦レポ — 見出し・画面の題 */
    val reportOthers: DisplayText get() = DisplayText.Res(R.string.events_report_others)
    /** ブログを読む — 参戦レポの行を押したときの動作の読み上げ */
    val reportReadNoteA11y: DisplayText get() = DisplayText.Res(R.string.events_report_read_note_a11y)
    /** すべて見る — 公演ページの参戦レポ */
    val reportShowAll: DisplayText get() = DisplayText.Res(R.string.events_report_show_all)
    /** ブログを書く・通報するにはログインが必要です。 — ログインを促すダイアログの本文 */
    val reportSignInRequired: DisplayText get() = DisplayText.Res(R.string.events_report_sign_in_required)
    /** 参戦レポを書く — 公演ページの参戦レポ */
    val reportWrite: DisplayText get() = DisplayText.Res(R.string.events_report_write)
    /** 選択が無ければ全公演が対象になります。 — 対象公演の説明 */
    val saleEditAllShowsFooter: DisplayText get() = DisplayText.Res(R.string.events_sale_edit_all_shows_footer)
    /** 日程 — 見出し */
    val saleEditDates: DisplayText get() = DisplayText.Res(R.string.events_sale_edit_dates)
    /** YYYY-MM-DD または YYYY-MM-DD HH:MM で入力してください。 — 日程の説明 */
    val saleEditDatesFormat: DisplayText get() = DisplayText.Res(R.string.events_sale_edit_dates_format)
    /** この受付を削除 — ボタン */
    val saleEditDelete: DisplayText get() = DisplayText.Res(R.string.events_sale_edit_delete)
    /** この操作は取り消せません。 — 確認の本文 */
    val saleEditDeleteAskMessage: DisplayText get() = DisplayText.Res(R.string.events_sale_edit_delete_ask_message)
    /** 受付を削除しますか？ — 確認の題 */
    val saleEditDeleteAskTitle: DisplayText get() = DisplayText.Res(R.string.events_sale_edit_delete_ask_title)
    /** 申込締切 — 入力欄 */
    val saleEditEnds: DisplayText get() = DisplayText.Res(R.string.events_sale_edit_ends)
    /** 受付名 (例: 先行抽選) — 入力欄 */
    val saleEditNameField: DisplayText get() = DisplayText.Res(R.string.events_sale_edit_name_field)
    /** 当落発表 (抽選のみ) — 入力欄 */
    val saleEditResultField: DisplayText get() = DisplayText.Res(R.string.events_sale_edit_result_field)
    /** 対象公演 — 見出し */
    val saleEditShows: DisplayText get() = DisplayText.Res(R.string.events_sale_edit_shows)
    /** この公演の一覧を読み込めませんでした — 対象公演の一覧が出せないとき */
    val saleEditShowsFailed: DisplayText get() = DisplayText.Res(R.string.events_sale_edit_shows_failed)
    /** 出典 URL (必須) — 入力欄 */
    val saleEditSourceUrl: DisplayText get() = DisplayText.Res(R.string.events_sale_edit_source_url)
    /** 受付開始 — 入力欄 */
    val saleEditStarts: DisplayText get() = DisplayText.Res(R.string.events_sale_edit_starts)
    /** 受付を編集 — 画面の題 */
    val saleEditUpdate: DisplayText get() = DisplayText.Res(R.string.events_sale_edit_update)
    /** 申込 URL — 入力欄 */
    val saleEditUrl: DisplayText get() = DisplayText.Res(R.string.events_sale_edit_url)
    /** ダブルアンコール — セトリの区切り */
    val setlistDoubleEncore: DisplayText get() = DisplayText.Res(R.string.events_setlist_double_encore)
    /** アンコール — セトリの区切り */
    val setlistEncore: DisplayText get() = DisplayText.Res(R.string.events_setlist_encore)
    /** 本編 — アンコールの前の部 */
    val setlistMainSection: DisplayText get() = DisplayText.Res(R.string.events_setlist_main_section)
    /** 感想カードを作る — セトリの行 */
    val setlistMakeCard: DisplayText get() = DisplayText.Res(R.string.events_setlist_make_card)
    /** 一覧 — セトリの見せ方の切り替え */
    val setlistViewList: DisplayText get() = DisplayText.Res(R.string.events_setlist_view_list)
    /** 曲を追加 — 行を足すボタン */
    val setlistEditAddSong: DisplayText get() = DisplayText.Res(R.string.events_setlist_edit_add_song)
    /** セトリを全削除しますか? — 確かめの題 */
    val setlistEditClearTitle: DisplayText get() = DisplayText.Res(R.string.events_setlist_edit_clear_title)
    /** この公演のセトリ {count} 件をすべて削除します。この操作は取り消せません。 — 確認の本文 — 引数: count (count) */
    fun setlistEditClearAllMessage(count: Int): DisplayText = DisplayText.Plural(R.plurals.events_setlist_edit_clear_all_message, count, listOf(count))
    /** セトリ読み込み失敗: {reason} — reason は OS のエラー文 — 引数: reason (string) */
    fun setlistEditLoadFailed(reason: String): DisplayText = DisplayText.Res(R.string.events_setlist_edit_load_failed, listOf(reason))
    /** (出演者なし — タップで追加) — 出演者をまだ選んでいない行 */
    val setlistEditNoPerformers: DisplayText get() = DisplayText.Res(R.string.events_setlist_edit_no_performers)
    /** 出演者を選択 — セトリの 1 行の出演者を選ぶシートの題。後ろに (人数) が付く */
    val setlistEditPickPerformers: DisplayText get() = DisplayText.Res(R.string.events_setlist_edit_pick_performers)
    /** (曲を選択) — 曲をまだ選んでいない行 */
    val setlistEditPickSong: DisplayText get() = DisplayText.Res(R.string.events_setlist_edit_pick_song)
    /** セトリ編集 — 画面の題 */
    val setlistEditTitle: DisplayText get() = DisplayText.Res(R.string.events_setlist_edit_title)
    /** 曲が未選択の行があります — 保存できない理由 */
    val setlistEditUnselectedRows: DisplayText get() = DisplayText.Res(R.string.events_setlist_edit_unselected_rows)
    /** シェアする — ボタン */
    val shareAction: DisplayText get() = DisplayText.Res(R.string.events_share_action)
    /** シェア — シェアのボタンの読み上げ */
    val shareButtonA11y: DisplayText get() = DisplayText.Res(R.string.events_share_button_a11y)
    /** 読み取るとアプリの名刺入れに入ります。アプリが無ければ Web で開きます。 — 紙の P名刺の裏、QR の横に刷る案内 */
    val shareCardPrintNote: DisplayText get() = DisplayText.Res(R.string.events_share_card_print_note)
    /** 楽曲回収率 — 回収率カードの札 */
    val shareCollectionBadge: DisplayText get() = DisplayText.Res(R.string.events_share_collection_badge)
    /** ライブで聴けた曲 — 回収率カードの見出し */
    val shareCollectionHeading: DisplayText get() = DisplayText.Res(R.string.events_share_collection_heading)
    /** {collected}/{all}曲 — 回収率カードの担当の行 — 引数: collected (int), all (int) */
    fun shareCollectionIdol(collected: Int, all: Int): DisplayText = DisplayText.Res(R.string.events_share_collection_idol, listOf(collected, all))
    /** 回収率をシェア — シートの題 */
    val shareCollectionTitle: DisplayText get() = DisplayText.Res(R.string.events_share_collection_title)
    /** {collected} / {all} 曲を回収 — 回収率カード — 引数: collected (int), all (int) */
    fun shareCollectionTotal(collected: Int, all: Int): DisplayText = DisplayText.Res(R.string.events_share_collection_total, listOf(collected, all))
    /** セトリの感想 — 感想カードの見出し */
    val shareCommentEyebrow: DisplayText get() = DisplayText.Res(R.string.events_share_comment_eyebrow)
    /** この曲の感想 — 入力欄の見出し */
    val shareCommentHeading: DisplayText get() = DisplayText.Res(R.string.events_share_comment_heading)
    /** 最高だった！ 泣いた…など — 入力欄の例 */
    val shareCommentPlaceholder: DisplayText get() = DisplayText.Res(R.string.events_share_comment_placeholder)
    /** ここに感想が入ります — 感想を書く前のカードの見本 */
    val shareCommentSample: DisplayText get() = DisplayText.Res(R.string.events_share_comment_sample)
    /** もっと遊ぶなら 本家アプリ — 姉妹アプリの案内 */
    val shareIntroApp: DisplayText get() = DisplayText.Res(R.string.events_share_intro_app)
    /** Google Playで「イントロクイズ」 — 姉妹アプリの案内。「イントロクイズ」はストアでの検索語なので訳さない */
    val shareIntroAppSearch: DisplayText get() = DisplayText.Res(R.string.events_share_intro_app_search)
    /** 最大コンボ — イントロドンの結果の画像 */
    val shareIntroCombo: DisplayText get() = DisplayText.Res(R.string.events_share_intro_combo)
    /** もう少し！ — 4 割以上の評価 */
    val shareIntroGradeClose: DisplayText get() = DisplayText.Res(R.string.events_share_intro_grade_close)
    /** なかなか！ — 6 割以上の評価 */
    val shareIntroGradeGood: DisplayText get() = DisplayText.Res(R.string.events_share_intro_grade_good)
    /** すごい！ — 8 割以上の評価 */
    val shareIntroGradeGreat: DisplayText get() = DisplayText.Res(R.string.events_share_intro_grade_great)
    /** パーフェクト！ — 全問正解の評価 */
    val shareIntroGradePerfect: DisplayText get() = DisplayText.Res(R.string.events_share_intro_grade_perfect)
    /** 練習あるのみ！ — 4 割未満の評価 */
    val shareIntroGradePractice: DisplayText get() = DisplayText.Res(R.string.events_share_intro_grade_practice)
    /** ほか {count}曲 — 載せきれなかった曲の数 — 引数: count (count) */
    fun shareIntroMore(count: Int): DisplayText = DisplayText.Plural(R.plurals.events_share_intro_more, count, listOf(count))
    /** 正解率 — イントロドンの結果の画像 */
    val shareIntroRate: DisplayText get() = DisplayText.Res(R.string.events_share_intro_rate)
    /** その他でシェア — メニュー */
    val shareOther: DisplayText get() = DisplayText.Res(R.string.events_share_other)
    /** X にポスト — メニュー */
    val sharePostToX: DisplayText get() = DisplayText.Res(R.string.events_share_post_to_x)
    /** 画像を準備中… — ボタン */
    val sharePreparing: DisplayText get() = DisplayText.Res(R.string.events_share_preparing)
    /** P歴 — P名刺の画像の欄の名前。幅が狭い */
    val shareProfileCareer: DisplayText get() = DisplayText.Res(R.string.events_share_profile_career)
    /** 連絡先 — P名刺の画像の欄の名前。幅が狭い */
    val shareProfileContact: DisplayText get() = DisplayText.Res(R.string.events_share_profile_contact)
    /** 月 — P名刺の画像の表の頭 */
    val shareProfileMonth: DisplayText get() = DisplayText.Res(R.string.events_share_profile_month)
    /** 氏名 — P名刺の画像 (履歴書の様式) の欄の名前。幅が狭い */
    val shareProfileName: DisplayText get() = DisplayText.Res(R.string.events_share_profile_name)
    /** 写真をはる位置 — 証明写真の枠の中 */
    val shareProfilePhoto: DisplayText get() = DisplayText.Res(R.string.events_share_profile_photo)
    /** 縦 36〜40mm\n横 24〜30mm — 証明写真の枠の中 */
    val shareProfilePhotoSize: DisplayText get() = DisplayText.Res(R.string.events_share_profile_photo_size)
    /** 年 — P名刺の画像の表の頭 */
    val shareProfileYear: DisplayText get() = DisplayText.Res(R.string.events_share_profile_year)
    /** 1 位 — 年まとめの札 */
    val shareRankFirst: DisplayText get() = DisplayText.Res(R.string.events_share_rank_first)
    /** 縦長 — 画像の形 */
    val shareRatioPortrait: DisplayText get() = DisplayText.Res(R.string.events_share_ratio_portrait)
    /** 正方形 — 画像の形 */
    val shareRatioSquare: DisplayText get() = DisplayText.Res(R.string.events_share_ratio_square)
    /** ストーリーズ — 画像の形 */
    val shareRatioStory: DisplayText get() = DisplayText.Res(R.string.events_share_ratio_story)
    /** シェア画像の生成に失敗しました — 失敗の題 */
    val shareRenderFailedTitle: DisplayText get() = DisplayText.Res(R.string.events_share_render_failed_title)
    /** 保存に失敗しました — 画像の保存の失敗 */
    val shareSaveError: DisplayText get() = DisplayText.Res(R.string.events_share_save_error)
    /** 画像を保存しました — 選んだ場所に画像を保存したとき */
    val shareSavedFile: DisplayText get() = DisplayText.Res(R.string.events_share_saved_file)
    /** ピクチャに保存しました — 端末の Pictures フォルダに画像を保存したとき */
    val shareSavedPictures: DisplayText get() = DisplayText.Res(R.string.events_share_saved_pictures)
    /** タグを追加しました！ — カードの見出し */
    val shareTagAdded: DisplayText get() = DisplayText.Res(R.string.events_share_tag_added)
    /** タグを付けました！ — タグを付け終えた画面 */
    val shareTagDone: DisplayText get() = DisplayText.Res(R.string.events_share_tag_done)
    /** せっかくなのでカードでシェアしませんか？ — シェアする画像の画面 */
    val shareTagPrompt: DisplayText get() = DisplayText.Res(R.string.events_share_tag_prompt)
    /** {count}公演 — 公演の数 — 引数: count (count) */
    fun showCount(count: Int): DisplayText = DisplayText.Plural(R.plurals.events_show_count, count, listOf(count))
    /** 参加の記録 — 保存に失敗したときの「〇〇に失敗しました」に入る名前 */
    val writeAttendance: DisplayText get() = DisplayText.Res(R.string.events_write_attendance)
    /** お気に入りの記録 — 同上 */
    val writeFavorite: DisplayText get() = DisplayText.Res(R.string.events_write_favorite)
    /** サイリウムの記録 — 保存に失敗したときの「何の記録か」 */
    val writeGlowsticks: DisplayText get() = DisplayText.Res(R.string.events_write_glowsticks)
    /** 円盤の記録 — 同上 */
    val writeOwnedDisc: DisplayText get() = DisplayText.Res(R.string.events_write_owned_disc)
    /** 座席の記録 — 同上 */
    val writeSeat: DisplayText get() = DisplayText.Res(R.string.events_write_seat)
    /** 見た記録 — 同上。会場や配信で見た記録 */
    val writeSeen: DisplayText get() = DisplayText.Res(R.string.events_write_seen)
}
