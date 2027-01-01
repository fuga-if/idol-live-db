// 生成物: i18n/catalog/calendar.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/calendar.json の文言 (表 Calendar)
    enum Calendar {
        /// これからの予定 — 月のカレンダーの下の、日ごとに続く予定の見出し
        static var agendaTitle: LocalizedStringResource {
            LocalizedStringResource("calendar.agenda_title", defaultValue: "これからの予定", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 今日 — 予定の左の日付の下 (曜日の代わり)
        static var agendaToday: LocalizedStringResource {
            LocalizedStringResource("calendar.agenda_today", defaultValue: "今日", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 終日 — 時刻の無い予定
        static var allDay: LocalizedStringResource {
            LocalizedStringResource("calendar.all_day", defaultValue: "終日", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// カレンダー — 端末のカレンダーのこと (横に払うボタン・予定の項目名)
        static var calendarLabel: LocalizedStringResource {
            LocalizedStringResource("calendar.calendar_label", defaultValue: "カレンダー", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 締切 — 月のますに出す小さい文字。受付の締切がある日
        static var cellDeadline: LocalizedStringResource {
            LocalizedStringResource("calendar.cell.deadline", defaultValue: "締切", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 締切あり — 月のますの読み上げ
        static var cellDeadlineA11y: LocalizedStringResource {
            LocalizedStringResource("calendar.cell.deadline.a11y", defaultValue: "締切あり", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}件 — 予定や記録の数 — 引数: count (count)
        static func count(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("calendar.count", defaultValue: "\(count)件", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 各ブランドの日替わりピックにタグを付けて投票します — 右上のボタンの読み上げの説明
        static var dailyPickHint: LocalizedStringResource {
            LocalizedStringResource("calendar.daily_pick.hint", defaultValue: "各ブランドの日替わりピックにタグを付けて投票します", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セトリ — 公演の行を横に払うと出るボタン。その公演のセトリを開く
        static var dayActionSetlist: LocalizedStringResource {
            LocalizedStringResource("calendar.day.action.setlist", defaultValue: "セトリ", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {label} (初日) — 記念日の行。始まった年の当日 — 引数: label (string)
        static func dayAnniversaryFirst(label: String) -> LocalizedStringResource {
            LocalizedStringResource("calendar.day.anniversary_first", defaultValue: "\(label) (初日)", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {year} 起点 — 記念日の行の 2 行目。year は始まった年 — 引数: year (string)
        static func dayAnniversaryOrigin(year: String) -> LocalizedStringResource {
            LocalizedStringResource("calendar.day.anniversary_origin", defaultValue: "\(year) 起点", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {years}周年 ・ {label} — 記念日の行 — 引数: years (int), label (string)
        static func dayAnniversaryYears(years: Int, label: String) -> LocalizedStringResource {
            LocalizedStringResource("calendar.day.anniversary_years", defaultValue: "\(String(years))周年 ・ \(label)", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name} 誕生日 — 誕生日の行。name はアイドル・事務員の名前 — 引数: name (string)
        static func dayBirthday(name: String) -> LocalizedStringResource {
            LocalizedStringResource("calendar.day.birthday", defaultValue: "\(name) 誕生日", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この日はライブ・リリース・誕生日の記録がありません — 選んだ日に何も無いときの説明
        static var dayEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("calendar.day.empty.message", defaultValue: "この日はライブ・リリース・誕生日の記録がありません", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// イベントなし — 選んだ日に何も無いとき
        static var dayEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("calendar.day.empty.title", defaultValue: "イベントなし", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}件のイベント — 選んだ日の見出しの下の数 — 引数: count (count)
        static func dayEventCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("calendar.day.event_count", defaultValue: "\(count)件のイベント", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// CDリリース — リリースの行の 2 行目
        static var dayReleaseKind: LocalizedStringResource {
            LocalizedStringResource("calendar.day.release_kind", defaultValue: "CDリリース", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}曲リリース: {title} 他 — 同じ日に出た曲の行。title は 1 曲目の曲名 — 引数: count (count), title (string)
        static func dayReleaseMany(count: Int, title: String) -> LocalizedStringResource {
            LocalizedStringResource("calendar.day.release_many", defaultValue: "\(count)曲リリース: \(title) 他", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name} ・ 申込締切 — チケットの行の 2 行目。name は受付の名前 — 引数: name (string)
        static func dayTicketDeadline(name: String) -> LocalizedStringResource {
            LocalizedStringResource("calendar.day.ticket_deadline", defaultValue: "\(name) ・ 申込締切", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name} ・ 当落発表 — チケットの行の 2 行目。name は受付の名前 — 引数: name (string)
        static func dayTicketLottery(name: String) -> LocalizedStringResource {
            LocalizedStringResource("calendar.day.ticket_lottery", defaultValue: "\(name) ・ 当落発表", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{name}」を追加する — 端末のカレンダーへ足すボタン。name はライブの名前 — 引数: name (string)
        static func exportActionAdd(name: String) -> LocalizedStringResource {
            LocalizedStringResource("calendar.export.action.add", defaultValue: "「\(name)」を追加する", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// もう一度追加 — もう足してある公演を、もう一度足すボタン
        static var exportActionAddAgain: LocalizedStringResource {
            LocalizedStringResource("calendar.export.action.add_again", defaultValue: "もう一度追加", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{name}」をカレンダーに追加しました。 — name はライブの名前 — 引数: name (string)
        static func exportAddedMessage(name: String) -> LocalizedStringResource {
            LocalizedStringResource("calendar.export.added.message", defaultValue: "「\(name)」をカレンダーに追加しました。", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 追加しました — 端末のカレンダーへ足し終えたとき
        static var exportAddedTitle: LocalizedStringResource {
            LocalizedStringResource("calendar.export.added.title", defaultValue: "追加しました", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{name}」はすでにカレンダーに追加されています。 — name はライブの名前 — 引数: name (string)
        static func exportAlreadyMessage(name: String) -> LocalizedStringResource {
            LocalizedStringResource("calendar.export.already.message", defaultValue: "「\(name)」はすでにカレンダーに追加されています。", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 追加済み — もう端末のカレンダーに足してあるとき
        static var exportAlreadyTitle: LocalizedStringResource {
            LocalizedStringResource("calendar.export.already.title", defaultValue: "追加済み", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブの予定をカレンダーに追加するには、設定アプリでカレンダーへのアクセスを許可してください。 — カレンダーの権限が無いときの説明
        static var exportDeniedMessage: LocalizedStringResource {
            LocalizedStringResource("calendar.export.denied.message", defaultValue: "ライブの予定をカレンダーに追加するには、設定アプリでカレンダーへのアクセスを許可してください。", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// カレンダーへのアクセスが拒否されています — カレンダーの権限が無いとき
        static var exportDeniedTitle: LocalizedStringResource {
            LocalizedStringResource("calendar.export.denied.title", defaultValue: "カレンダーへのアクセスが拒否されています", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// イベント情報の取得に失敗しました。 — 公演を足そうとして、ライブの情報を読めなかったとき
        static var exportLoadFailed: LocalizedStringResource {
            LocalizedStringResource("calendar.export.load_failed", defaultValue: "イベント情報の取得に失敗しました。", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{name}」をデバイスのカレンダーに追加します。 — 端末のカレンダーへ足す確認。name はライブの名前 — 引数: name (string)
        static func exportMessage(name: String) -> LocalizedStringResource {
            LocalizedStringResource("calendar.export.message", defaultValue: "「\(name)」をデバイスのカレンダーに追加します。", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// カレンダーに追加 — 公演を端末のカレンダーへ足す確認の見出し
        static var exportTitle: LocalizedStringResource {
            LocalizedStringResource("calendar.export.title", defaultValue: "カレンダーに追加", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 記念日 — 絞り込みの名前、「何の日」の見出し
        static var filterAnniversary: LocalizedStringResource {
            LocalizedStringResource("calendar.filter.anniversary", defaultValue: "記念日", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 誕生日 — 絞り込みの名前、「何の日」の見出し
        static var filterBirthday: LocalizedStringResource {
            LocalizedStringResource("calendar.filter.birthday", defaultValue: "誕生日", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// マイ予定 — 絞り込みの名前。端末のカレンダーの予定
        static var filterPersonal: LocalizedStringResource {
            LocalizedStringResource("calendar.filter.personal", defaultValue: "マイ予定", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この端末のカレンダーの予定 — 絞り込みのマイ予定の説明
        static var filterPersonalNote: LocalizedStringResource {
            LocalizedStringResource("calendar.filter.personal_note", defaultValue: "この端末のカレンダーの予定", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// リリース — 絞り込みの名前、曲名が無いときの帯の文字
        static var filterRelease: LocalizedStringResource {
            LocalizedStringResource("calendar.filter.release", defaultValue: "リリース", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演 — 絞り込みの名前
        static var filterShow: LocalizedStringResource {
            LocalizedStringResource("calendar.filter.show", defaultValue: "公演", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 事務員 — 絞り込みの名前。事務員の誕生日
        static var filterStaff: LocalizedStringResource {
            LocalizedStringResource("calendar.filter.staff", defaultValue: "事務員", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {year}年{month}月{day}日 — 記念日が始まった日。month は月の数か名前 (monthLabel) — 引数: year (string), month (string), day (int)
        static func fullDate(year: String, month: String, day: Int) -> LocalizedStringResource {
            LocalizedStringResource("calendar.full_date", defaultValue: "\(year)年\(month)月\(String(day))日", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 月 — 月と週の切り替え
        static var modeMonth: LocalizedStringResource {
            LocalizedStringResource("calendar.mode.month", defaultValue: "月", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 週 — 月と週の切り替え
        static var modeWeek: LocalizedStringResource {
            LocalizedStringResource("calendar.mode.week", defaultValue: "週", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {month}月 — 月のカレンダーの大きな見出し。month は月の数か名前 (monthLabel) — 引数: month (string)
        static func monthHead(month: String) -> LocalizedStringResource {
            LocalizedStringResource("calendar.month_head", defaultValue: "\(month)月", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {year}年 {month}月 — 月のカレンダーの見出し。month は月の数か名前 (monthLabel) — 引数: year (string), month (string)
        static func monthTitle(year: String, month: String) -> LocalizedStringResource {
            LocalizedStringResource("calendar.month_title", defaultValue: "\(year)年 \(month)月", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 次の日 — 読み上げ
        static var nextDay: LocalizedStringResource {
            LocalizedStringResource("calendar.next_day", defaultValue: "次の日", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 次の月 — 読み上げ
        static var nextMonth: LocalizedStringResource {
            LocalizedStringResource("calendar.next_month", defaultValue: "次の月", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 次の週 — 読み上げ
        static var nextWeek: LocalizedStringResource {
            LocalizedStringResource("calendar.next_week", defaultValue: "次の週", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 何の日？ — 選んだ日の過去の出来事を開くボタン
        static var onThisDayAction: LocalizedStringResource {
            LocalizedStringResource("calendar.on_this_day.action", defaultValue: "何の日？", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この日にあった記念日・ライブ・リリースはまだ記録がありません — 「何の日」に何も無いときの説明
        static var onThisDayEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("calendar.on_this_day.empty.message", defaultValue: "この日にあった記念日・ライブ・リリースはまだ記録がありません", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 記録なし — 「何の日」に何も無いとき
        static var onThisDayEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("calendar.on_this_day.empty.title", defaultValue: "記録なし", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この日をシェア — 共有のボタンの読み上げ
        static var onThisDayShareA11y: LocalizedStringResource {
            LocalizedStringResource("calendar.on_this_day.share.a11y", defaultValue: "この日をシェア", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像を付けてシェア — 共有のメニュー
        static var onThisDayShareWithImage: LocalizedStringResource {
            LocalizedStringResource("calendar.on_this_day.share_with_image", defaultValue: "画像を付けてシェア", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 何の日 — 画面の題
        static var onThisDayTitle: LocalizedStringResource {
            LocalizedStringResource("calendar.on_this_day.title", defaultValue: "何の日", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}人 — 誕生日のアイドルの数 — 引数: count (count)
        static func peopleCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("calendar.people_count", defaultValue: "\(count)人", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {date} 終日 — 1 日の予定の日時 — 引数: date (string)
        static func personalAllDay(date: String) -> LocalizedStringResource {
            LocalizedStringResource("calendar.personal.all_day", defaultValue: "\(date) 終日", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {from} 〜 {to} 終日 — 何日か続く予定の日時 — 引数: from (string), to (string)
        static func personalAllDayRange(from: String, to: String) -> LocalizedStringResource {
            LocalizedStringResource("calendar.personal.all_day_range", defaultValue: "\(from) 〜 \(to) 終日", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 日時 — 予定の項目名
        static var personalDate: LocalizedStringResource {
            LocalizedStringResource("calendar.personal.date", defaultValue: "日時", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// マイ予定を重ねて表示するには、設定アプリでカレンダーへの「フルアクセス」を許可してください。 — 自分の予定を重ねるとき、権限が無いときの説明
        static var personalDeniedMessage: LocalizedStringResource {
            LocalizedStringResource("calendar.personal.denied.message", defaultValue: "マイ予定を重ねて表示するには、設定アプリでカレンダーへの「フルアクセス」を許可してください。", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// カレンダーへのアクセスが必要です — 自分の予定を重ねるとき、権限が無い
        static var personalDeniedTitle: LocalizedStringResource {
            LocalizedStringResource("calendar.personal.denied.title", defaultValue: "カレンダーへのアクセスが必要です", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// マイ予定を読み込めませんでした — 端末のカレンダーを読めなかったとき
        static var personalLoadFailed: LocalizedStringResource {
            LocalizedStringResource("calendar.personal.load_failed", defaultValue: "マイ予定を読み込めませんでした", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 場所 — 予定の項目名
        static var personalPlace: LocalizedStringResource {
            LocalizedStringResource("calendar.personal.place", defaultValue: "場所", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 前の日 — 読み上げ
        static var previousDay: LocalizedStringResource {
            LocalizedStringResource("calendar.previous_day", defaultValue: "前の日", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 前の月 — 読み上げ
        static var previousMonth: LocalizedStringResource {
            LocalizedStringResource("calendar.previous_month", defaultValue: "前の月", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 前の週 — 読み上げ
        static var previousWeek: LocalizedStringResource {
            LocalizedStringResource("calendar.previous_week", defaultValue: "前の週", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 予定なし — カレンダーの下の、選んだ日に何も無いとき
        static var selectedEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("calendar.selected.empty.title", defaultValue: "予定なし", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}曲 — この日に出た曲の数 — 引数: count (count)
        static func songCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("calendar.song_count", defaultValue: "\(count)曲", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 見られるアーカイブ — 見出し。配信の見逃しを見られる公演
        static var ticketArchives: LocalizedStringResource {
            LocalizedStringResource("calendar.ticket.archives", defaultValue: "見られるアーカイブ", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 結果待ち — 見出し
        static var ticketAwaiting: LocalizedStringResource {
            LocalizedStringResource("calendar.ticket.awaiting", defaultValue: "結果待ち", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 受付中・これから受付・結果待ち・見られるアーカイブのいずれもありません — チケットの一覧に何も無いときの説明
        static var ticketEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("calendar.ticket.empty.message", defaultValue: "受付中・これから受付・結果待ち・見られるアーカイブのいずれもありません", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// チケットなし — チケットの一覧に何も無いとき
        static var ticketEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("calendar.ticket.empty.title", defaultValue: "チケットなし", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 受付中 — 見出し
        static var ticketOpen: LocalizedStringResource {
            LocalizedStringResource("calendar.ticket.open", defaultValue: "受付中", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// チケット — チケットの一覧の題、絞り込みの名前
        static var ticketTitle: LocalizedStringResource {
            LocalizedStringResource("calendar.ticket.title", defaultValue: "チケット", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// これから受付 — 見出し
        static var ticketUpcoming: LocalizedStringResource {
            LocalizedStringResource("calendar.ticket.upcoming", defaultValue: "これから受付", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {year} 年の P 活動報告 — 右上のボタンの読み上げ。year は西暦 — 引数: year (string)
        static func yearReportA11y(year: String) -> LocalizedStringResource {
            LocalizedStringResource("calendar.year_report.a11y", defaultValue: "\(year) 年の P 活動報告", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {year}年 ・ {years}年前 — 「何の日」の行。year は西暦 — 引数: year (string), years (int)
        static func yearsAgo(year: String, years: Int) -> LocalizedStringResource {
            LocalizedStringResource("calendar.years_ago", defaultValue: "\(year)年 ・ \(String(years))年前", table: "Calendar", locale: L10n.locale, bundle: L10n.bundle)
        }
    }
}
