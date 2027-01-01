import XCTest
@testable import ImasLiveDB

/// スケジュールの月表示の、読む範囲と並べ方 (`CalendarAgendaModel`)。
/// 1 日の中の順やまとめ方はコアのテスト (`calendar_agenda.rs`) が見る。
@MainActor
final class CalendarAgendaModelTests: XCTestCase {
    private struct FakeReading: CalendarReading {
        /// 予定のある日。
        var days: [String]

        func calendarEntries(in interval: DateInterval) async throws -> [CalendarEntry] { [] }
        func onThisDay(_ date: Date) async throws -> OnThisDayDigest { throw CancellationError() }

        func agenda(_ query: CalendarAgendaQuery, nowEpochSeconds: Int64) async throws -> CalendarAgendaDigest {
            CalendarAgendaDigest(days: days.filter { $0 >= query.startDay && $0 <= query.endDay }.map {
                CalendarAgendaDay(date: $0, rows: [.release(songIds: ["s"])])
            })
        }

        func dayMarks(_ query: CalendarAgendaQuery, nowEpochSeconds: Int64) async throws -> [CalendarDayMark] { [] }
    }

    private func date(_ key: String, hour: Int = 12) -> Date {
        CalendarDay.adding(hour, .hour, to: CalendarDay.date(key)!)
    }

    private func makeModel(days: [String], personal: [PersonalCalendarEvent] = []) -> CalendarAgendaModel {
        let now = JSTDay.date("2026-12-24")!.addingTimeInterval(12 * 3600)
        return CalendarAgendaModel(
            reading: FakeReading(days: days), applicationsNow: { [] }, personalEvents: { _ in personal }, now: { now })
    }

    func testStartsFromTodayAndAddsLaterMonths() async {
        let model = makeModel(days: ["2026-12-20", "2026-12-26", "2027-01-05", "2027-03-10"])
        await model.load(kinds: CalendarKinds(), month: date("2026-12-01"))
        XCTAssertEqual(model.entries.map(\.id), ["2026-12-26#0"], "過ぎた日は出さない")

        await model.loadMore()
        XCTAssertEqual(model.entries.map(\.id), ["2026-12-26#0", "month_2027-01", "2027-01-05#0"])

        await model.loadMore()
        XCTAssertEqual(model.entries.last?.day, "2027-03-10", "予定の無い 2 月は飛ばして読む")

        await model.loadMore()
        XCTAssertFalse(model.hasMore)
    }

    func testPastDayReadsFromTheHeadOfItsMonth() async {
        let model = makeModel(days: ["2026-11-30", "2026-12-04", "2026-12-20", "2026-12-26"])
        await model.load(kinds: CalendarKinds(), month: date("2026-12-01"))
        let target = await model.reveal("2026-12-10")
        XCTAssertEqual(target, "2026-12-20", "予定の無い日なら次に予定のある日")
        XCTAssertEqual(model.entries.first?.day, "2026-12-04")
    }

    func testRevealBeyondTheLastPlanStaysAtTheEnd() async {
        let model = makeModel(days: ["2026-12-26"])
        await model.load(kinds: CalendarKinds(), month: date("2026-12-01"))
        let target = await model.reveal("2026-12-30")
        XCTAssertEqual(target, "2026-12-26")
    }

    func testPersonalEventsComeLastOnEachOfTheirDays() async {
        let trip = PersonalCalendarEvent(
            id: "trip", title: "旅行", calendarTitle: "家族", start: date("2026-12-26", hour: 20), end: date("2026-12-27", hour: 9),
            isAllDay: false, location: nil, color: .blue)
        let model = makeModel(days: ["2026-12-26"], personal: [trip])
        await model.load(kinds: CalendarKinds(personal: true), month: date("2026-12-01"))
        XCTAssertEqual(model.entries.map(\.id), ["2026-12-26#0", "2026-12-26#1", "2026-12-27#0"])
        guard case .row(.personal, let isFirst, let isLast) = model.entries[1].content else { return XCTFail() }
        XCTAssertFalse(isFirst)
        XCTAssertTrue(isLast)
        XCTAssertEqual(model.personalDays, ["2026-12-26": 1, "2026-12-27": 1])
    }

    func testGridHoldsOnlyTheWeeksOfTheMonth() {
        XCTAssertEqual(CalendarDay.grid(month: date("2026-12-24")).count, 35)
        XCTAssertEqual(CalendarDay.key(CalendarDay.grid(month: date("2026-12-24"))[0]), "2026-11-29")
        // 2026 年 2 月は日曜始まりの 28 日でちょうど 4 週、8 月は 6 週。
        XCTAssertEqual(CalendarDay.grid(month: date("2026-02-10")).count, 28)
        XCTAssertEqual(CalendarDay.grid(month: date("2026-08-10")).count, 42)
    }

    func testChangedCountIsZeroAtTheInitialValues() {
        XCTAssertEqual(CalendarKinds().changedCount, 0)
        XCTAssertEqual(CalendarKinds(releases: false, birthdays: true).changedCount, 2)
    }
}
