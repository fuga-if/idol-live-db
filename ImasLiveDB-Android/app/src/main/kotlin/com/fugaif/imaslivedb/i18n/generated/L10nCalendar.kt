// 生成物: i18n/catalog/calendar.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/calendar.json の文言。L10n.Calendar から引く (iOS の L10n.Calendar と同じ名前)。 */
object L10nCalendar {
    /** 終日 — 時刻の無い予定 */
    val allDay: DisplayText get() = DisplayText.Res(R.string.calendar_all_day)
    /** カレンダー — 端末のカレンダーのこと (横に払うボタン・予定の項目名) */
    val calendarLabel: DisplayText get() = DisplayText.Res(R.string.calendar_calendar_label)
    /** {count}件 — 予定や記録の数 — 引数: count (count) */
    fun count(count: Int): DisplayText = DisplayText.Plural(R.plurals.calendar_count, count, listOf(count))
    /** セトリ — 公演の行を横に払うと出るボタン。その公演のセトリを開く */
    val dayActionSetlist: DisplayText get() = DisplayText.Res(R.string.calendar_day_action_setlist)
    /** {label} (初日) — 記念日の行。始まった年の当日 — 引数: label (string) */
    fun dayAnniversaryFirst(label: String): DisplayText = DisplayText.Res(R.string.calendar_day_anniversary_first, listOf(label))
    /** {year} 起点 — 記念日の行の 2 行目。year は始まった年 — 引数: year (string) */
    fun dayAnniversaryOrigin(year: String): DisplayText = DisplayText.Res(R.string.calendar_day_anniversary_origin, listOf(year))
    /** {years}周年 ・ {label} — 記念日の行 — 引数: years (int), label (string) */
    fun dayAnniversaryYears(years: Int, label: String): DisplayText = DisplayText.Res(R.string.calendar_day_anniversary_years, listOf(years, label))
    /** {name} 誕生日 — 誕生日の行。name はアイドル・事務員の名前 — 引数: name (string) */
    fun dayBirthday(name: String): DisplayText = DisplayText.Res(R.string.calendar_day_birthday, listOf(name))
    /** この日はライブ・リリース・誕生日の記録がありません — 選んだ日に何も無いときの説明 */
    val dayEmptyMessage: DisplayText get() = DisplayText.Res(R.string.calendar_day_empty_message)
    /** イベントなし — 選んだ日に何も無いとき */
    val dayEmptyTitle: DisplayText get() = DisplayText.Res(R.string.calendar_day_empty_title)
    /** {count}件のイベント — 選んだ日の見出しの下の数 — 引数: count (count) */
    fun dayEventCount(count: Int): DisplayText = DisplayText.Plural(R.plurals.calendar_day_event_count, count, listOf(count))
    /** 見逃し配信アーカイブ — 配信の名前の下の説明 */
    val dayTicketArchiveNote: DisplayText get() = DisplayText.Res(R.string.calendar_day_ticket_archive_note)
    /** チケット申込の締切 — 受付の名前の下の説明 */
    val dayTicketDeadlineNote: DisplayText get() = DisplayText.Res(R.string.calendar_day_ticket_deadline_note)
    /** チケット当落発表 — 受付の名前の下の説明 */
    val dayTicketLotteryNote: DisplayText get() = DisplayText.Res(R.string.calendar_day_ticket_lottery_note)
    /** カレンダーに追加 — 公演を端末のカレンダーへ足す確認の見出し */
    val exportTitle: DisplayText get() = DisplayText.Res(R.string.calendar_export_title)
    /** 記念日 — 絞り込みの名前、「何の日」の見出し */
    val filterAnniversary: DisplayText get() = DisplayText.Res(R.string.calendar_filter_anniversary)
    /** 誕生日 — 絞り込みの名前、「何の日」の見出し */
    val filterBirthday: DisplayText get() = DisplayText.Res(R.string.calendar_filter_birthday)
    /** リリース — 絞り込みの名前、曲名が無いときの帯の文字 */
    val filterRelease: DisplayText get() = DisplayText.Res(R.string.calendar_filter_release)
    /** 公演 — 絞り込みの名前 */
    val filterShow: DisplayText get() = DisplayText.Res(R.string.calendar_filter_show)
    /** 事務員 — 絞り込みの名前。事務員の誕生日 */
    val filterStaff: DisplayText get() = DisplayText.Res(R.string.calendar_filter_staff)
    /** {year}年{month}月{day}日 — 記念日が始まった日。month は月の数か名前 (monthLabel) — 引数: year (string), month (string), day (int) */
    fun fullDate(year: String, month: String, day: Int): DisplayText = DisplayText.Res(R.string.calendar_full_date, listOf(year, month, day))
    /** 月 — 月と週の切り替え */
    val modeMonth: DisplayText get() = DisplayText.Res(R.string.calendar_mode_month)
    /** 週 — 月と週の切り替え */
    val modeWeek: DisplayText get() = DisplayText.Res(R.string.calendar_mode_week)
    /** {year}年 {month}月 — 月のカレンダーの見出し。month は月の数か名前 (monthLabel) — 引数: year (string), month (string) */
    fun monthTitle(year: String, month: String): DisplayText = DisplayText.Res(R.string.calendar_month_title, listOf(year, month))
    /** 次の日 — 読み上げ */
    val nextDay: DisplayText get() = DisplayText.Res(R.string.calendar_next_day)
    /** 次の月 — 読み上げ */
    val nextMonth: DisplayText get() = DisplayText.Res(R.string.calendar_next_month)
    /** 次の週 — 読み上げ */
    val nextWeek: DisplayText get() = DisplayText.Res(R.string.calendar_next_week)
    /** 何の日？ — 選んだ日の過去の出来事を開くボタン */
    val onThisDayAction: DisplayText get() = DisplayText.Res(R.string.calendar_on_this_day_action)
    /** この日にあった記念日・ライブ・リリースはまだ記録がありません — 「何の日」に何も無いときの説明 */
    val onThisDayEmptyMessage: DisplayText get() = DisplayText.Res(R.string.calendar_on_this_day_empty_message)
    /** 記録なし — 「何の日」に何も無いとき */
    val onThisDayEmptyTitle: DisplayText get() = DisplayText.Res(R.string.calendar_on_this_day_empty_title)
    /** この日をシェア — 共有のボタンの読み上げ */
    val onThisDayShareA11y: DisplayText get() = DisplayText.Res(R.string.calendar_on_this_day_share_a11y)
    /** 画像を付けてシェア — 共有のメニュー */
    val onThisDayShareWithImage: DisplayText get() = DisplayText.Res(R.string.calendar_on_this_day_share_with_image)
    /** 何の日 — 画面の題 */
    val onThisDayTitle: DisplayText get() = DisplayText.Res(R.string.calendar_on_this_day_title)
    /** {count}人 — 誕生日のアイドルの数 — 引数: count (count) */
    fun peopleCount(count: Int): DisplayText = DisplayText.Plural(R.plurals.calendar_people_count, count, listOf(count))
    /** 前の日 — 読み上げ */
    val previousDay: DisplayText get() = DisplayText.Res(R.string.calendar_previous_day)
    /** 前の月 — 読み上げ */
    val previousMonth: DisplayText get() = DisplayText.Res(R.string.calendar_previous_month)
    /** 前の週 — 読み上げ */
    val previousWeek: DisplayText get() = DisplayText.Res(R.string.calendar_previous_week)
    /** この日の記録はありません — 選んだ日に何もないとき */
    val selectedNoEntries: DisplayText get() = DisplayText.Res(R.string.calendar_selected_no_entries)
    /** この日の詳細 — 日付の行を押したときの動作の読み上げ */
    val selectedOpenA11y: DisplayText get() = DisplayText.Res(R.string.calendar_selected_open_a11y)
    /** {count}曲 — この日に出た曲の数 — 引数: count (count) */
    fun songCount(count: Int): DisplayText = DisplayText.Plural(R.plurals.calendar_song_count, count, listOf(count))
    /** 見られるアーカイブ — 見出し。配信の見逃しを見られる公演 */
    val ticketArchives: DisplayText get() = DisplayText.Res(R.string.calendar_ticket_archives)
    /** 結果待ち — 見出し */
    val ticketAwaiting: DisplayText get() = DisplayText.Res(R.string.calendar_ticket_awaiting)
    /** いま受付中・これから受付・結果待ち・見られるアーカイブのいずれもありません。 — チケットの一覧が空のとき */
    val ticketNoneMessage: DisplayText get() = DisplayText.Res(R.string.calendar_ticket_none_message)
    /** チケットの予定はありません — チケットの一覧が空のとき */
    val ticketNoneTitle: DisplayText get() = DisplayText.Res(R.string.calendar_ticket_none_title)
    /** 受付中 — 見出し */
    val ticketOpen: DisplayText get() = DisplayText.Res(R.string.calendar_ticket_open)
    /** チケット — チケットの一覧の題、絞り込みの名前 */
    val ticketTitle: DisplayText get() = DisplayText.Res(R.string.calendar_ticket_title)
    /** これから受付 — 見出し */
    val ticketUpcoming: DisplayText get() = DisplayText.Res(R.string.calendar_ticket_upcoming)
    /** {year} 年の P 活動報告 — 右上のボタンの読み上げ。year は西暦 — 引数: year (string) */
    fun yearReportA11y(year: String): DisplayText = DisplayText.Res(R.string.calendar_year_report_a11y, listOf(year))
    /** {year}年 ・ {years}年前 — 「何の日」の行。year は西暦 — 引数: year (string), years (int) */
    fun yearsAgo(year: String, years: Int): DisplayText = DisplayText.Res(R.string.calendar_years_ago, listOf(year, years))
}
