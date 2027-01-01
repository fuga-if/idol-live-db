import Foundation
import os

/// 絞り込みのシートで選ぶ、予定の種類。
struct CalendarKinds: Equatable {
    var shows = true
    var releases = true
    var birthdays = false
    var staffBirthdays = false
    var anniversaries = true
    var tickets = true
    var personal = false

    /// 最初の値から変えてある数 (絞り込みの記号に付ける印)。
    var changedCount: Int {
        let initial = CalendarKinds()
        return [
            shows != initial.shows, releases != initial.releases, birthdays != initial.birthdays,
            staffBirthdays != initial.staffBirthdays, anniversaries != initial.anniversaries,
            tickets != initial.tickets, personal != initial.personal,
        ].filter { $0 }.count
    }
}

/// 暦の日 (`yyyy-MM-dd`) と `Date` の行き来。年号の設定の端末でも西暦で数える。
enum CalendarDay {
    static let calendar = Calendar(identifier: .gregorian)

    static func key(_ date: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func date(_ key: String) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    static func monthStart(_ date: Date) -> Date {
        calendar.date(from: calendar.dateComponents([.year, .month], from: date)) ?? date
    }

    static func adding(_ value: Int, _ unit: Calendar.Component, to date: Date) -> Date {
        calendar.date(byAdding: unit, value: value, to: date) ?? date
    }

    /// 月の最後の日。
    static func monthEnd(_ date: Date) -> Date {
        adding(-1, .day, to: adding(1, .month, to: monthStart(date)))
    }

    /// 0 = 日曜。
    static func weekday(_ date: Date) -> Int { calendar.component(.weekday, from: date) - 1 }

    /// 月のます。日曜始まりで、その月が収まる週だけ (4〜6 週)。
    static func grid(month: Date) -> [Date] {
        let first = monthStart(month)
        let lead = weekday(first)
        let days = calendar.range(of: .day, in: .month, for: first)?.count ?? 30
        let count = (lead + days + 6) / 7 * 7
        return (0..<count).map { adding($0 - lead, .day, to: first) }
    }
}

/// 月表示の中身: 月のますの印と、日ごとに続く予定。
///
/// 並び・まとめ方・印はコアが決める。ここは読む範囲 (今日から先を月ごとに足す・過去の日を押したら
/// その月の初めから) と、端末のカレンダーのマイ予定を各日の最後に足すことだけを持つ。
@MainActor
@Observable
final class CalendarAgendaModel {
    enum RowKind: Sendable {
        case core(CalendarAgendaRow)
        case personal(PersonalCalendarEvent)
    }

    /// 一覧の 1 行。`List` の中で `ForEach` を入れ子にしないよう、日をまたいで 1 列に並べておく。
    struct Entry: Identifiable, Sendable {
        enum Content: Sendable {
            case month(Date)
            case row(RowKind, isFirst: Bool, isLast: Bool)
        }

        let id: String
        /// `yyyy-MM-dd`。
        let day: String
        let content: Content
    }

    private(set) var entries: [Entry] = []
    private(set) var digest = CalendarAgendaDigest()
    private(set) var marks: [String: CalendarDayMark] = [:]
    /// マイ予定のある日。
    private(set) var personalDays: [String: Int] = [:]
    private(set) var isLoaded = false
    /// 読んだ範囲の最後の日。まだ先があるか調べる行の目印にも使う。
    private(set) var endDay = ""
    private(set) var hasMore = true

    @ObservationIgnored private var startDay = ""
    @ObservationIgnored private var kinds = CalendarKinds()
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var marksGeneration = 0
    @ObservationIgnored private var isExtending = false

    private let reading: any CalendarReading
    private let applicationsNow: @MainActor @Sendable () -> [LiveApplicationMark]
    private let personalEvents: @MainActor @Sendable (DateInterval) -> [PersonalCalendarEvent]
    private let now: @Sendable () -> Date

    nonisolated init(
        reading: any CalendarReading = AppContainer.shared.calendarReading,
        applicationsNow: @escaping @MainActor @Sendable () -> [LiveApplicationMark] = {
            UserMarkService.shared.liveMarks().applications
        },
        personalEvents: @escaping @MainActor @Sendable (DateInterval) -> [PersonalCalendarEvent] = {
            CalendarImportService.shared.events(in: $0)
        },
        now: @escaping @Sendable () -> Date = { LiveClock.now }
    ) {
        self.reading = reading
        self.applicationsNow = applicationsNow
        self.personalEvents = personalEvents
        self.now = now
    }

    var today: String { JSTDay.today(now: now()) }

    static func rowId(_ day: String, _ index: Int = 0) -> String { "\(day)#\(index)" }

    /// 一覧をその日へ動かすときの行。月の見出しがあれば見出しから見せる。
    func scrollId(of day: String) -> String { entries.first { $0.day == day }?.id ?? Self.rowId(day) }

    /// 最初の読み込みと、絞り込み・同期のあとの読み直し。範囲はそのまま。
    func load(kinds: CalendarKinds, month: Date) async {
        self.kinds = kinds
        if startDay.isEmpty {
            startDay = today
            endDay = CalendarDay.key(CalendarDay.monthEnd(CalendarDay.date(today) ?? now()))
        }
        hasMore = true
        await rebuild()
        await loadMarks(month: month)
        isLoaded = true
    }

    /// 月のますの印。
    func loadMarks(month: Date) async {
        marksGeneration += 1
        let mine = marksGeneration
        let grid = CalendarDay.grid(month: month)
        guard let first = grid.first, let last = grid.last else { return }
        do {
            let loaded = try await reading.dayMarks(query(CalendarDay.key(first), CalendarDay.key(last)),
                                                    nowEpochSeconds: JSTDay.nowEpochSeconds(now: now()))
            guard mine == marksGeneration else { return }
            marks = Dictionary(loaded.map { ($0.date, $0) }, uniquingKeysWith: { first, _ in first })
            personalDays = personalByDay(from: first, to: last).mapValues(\.count)
        } catch {
            Logger.database.error("load_failed calendar_marks: \(error.localizedDescription)")
        }
    }

    /// 先の月を足す。何も増えない月は、1 年先まで続けて読む。
    func loadMore() async {
        guard hasMore, !isExtending else { return }
        isExtending = true
        defer { isExtending = false }
        let last = entries.last?.day
        for months in [1, 2, 9] {
            guard let end = CalendarDay.date(endDay) else { return }
            endDay = CalendarDay.key(CalendarDay.monthEnd(CalendarDay.adding(months, .month, to: CalendarDay.monthStart(end))))
            await rebuild()
            if entries.last?.day != last { return }
        }
        hasMore = false
    }

    /// その日 (予定が無ければ次に予定のある日) まで読んで、日付を返す。
    func reveal(_ day: String) async -> String? {
        if day < startDay, let date = CalendarDay.date(day) {
            startDay = CalendarDay.key(CalendarDay.monthStart(date))
            await rebuild()
        }
        if day > endDay, let date = CalendarDay.date(day) {
            endDay = CalendarDay.key(CalendarDay.monthEnd(date))
            await rebuild()
        }
        if let hit = firstDay(onOrAfter: day) { return hit }
        await loadMore()
        return firstDay(onOrAfter: day) ?? entries.last?.day
    }

    private func firstDay(onOrAfter day: String) -> String? {
        entries.first { $0.day >= day }?.day
    }

    private func query(_ start: String, _ end: String) -> CalendarAgendaQuery {
        CalendarAgendaQuery(
            startDay: start, endDay: end,
            shows: kinds.shows, releases: kinds.releases, birthdays: kinds.birthdays,
            staffBirthdays: kinds.staffBirthdays, anniversaries: kinds.anniversaries, tickets: kinds.tickets,
            applications: applicationsNow()
        )
    }

    private func rebuild() async {
        generation += 1
        let mine = generation
        do {
            let loaded = try await reading.agenda(query(startDay, endDay), nowEpochSeconds: JSTDay.nowEpochSeconds(now: now()))
            // 続けて読み直したら、後から始めた方だけを出す。
            guard mine == generation else { return }
            digest = loaded
            entries = makeEntries(loaded.days)
        } catch {
            Logger.database.error("load_failed calendar_agenda: \(error.localizedDescription)")
        }
    }

    private func makeEntries(_ days: [CalendarAgendaDay]) -> [Entry] {
        var rows: [String: [RowKind]] = [:]
        for day in days { rows[day.date] = day.rows.map(RowKind.core) }
        if let from = CalendarDay.date(startDay), let to = CalendarDay.date(endDay) {
            for (day, events) in personalByDay(from: from, to: to) {
                rows[day, default: []] += events.map(RowKind.personal)
            }
        }
        var out: [Entry] = []
        // 表示の頭の月には見出しを付けない (月の頭が上に出ている)。
        var month = String(today.prefix(7))
        for day in rows.keys.sorted() {
            if day.prefix(7) != month {
                month = String(day.prefix(7))
                if let date = CalendarDay.date(day) {
                    out.append(Entry(id: "month_\(month)", day: day, content: .month(date)))
                }
            }
            let list = rows[day] ?? []
            for (index, row) in list.enumerated() {
                out.append(Entry(id: Self.rowId(day, index), day: day,
                                 content: .row(row, isFirst: index == 0, isLast: index == list.count - 1)))
            }
        }
        return out
    }

    /// マイ予定を日ごとに分ける。日をまたぐ予定は、かかる日の全部に入れる。
    private func personalByDay(from: Date, to: Date) -> [String: [PersonalCalendarEvent]] {
        guard kinds.personal else { return [:] }
        let end = CalendarDay.adding(1, .day, to: to)
        var out: [String: [PersonalCalendarEvent]] = [:]
        for event in personalEvents(DateInterval(start: from, end: end)) {
            var day = CalendarDay.calendar.startOfDay(for: max(event.start, from))
            repeat {
                out[CalendarDay.key(day), default: []].append(event)
                day = CalendarDay.adding(1, .day, to: day)
            } while day < min(event.end, end)
        }
        return out
    }
}
