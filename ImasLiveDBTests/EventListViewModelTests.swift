import XCTest
@testable import ImasLiveDB

/// `EventListViewModel` のオーケストレーション (ポート取得 → 絞り込み → 3 つのタブに分ける) の単体テスト。
/// 絞り込みは `filterEvents`、分け方はコア (`live_list.rs`) でテスト済み。
/// ここでは VM が絞り込んだライブと端末の印をコアへ渡し、答えを持つ配線を検証する。
@MainActor
final class EventListViewModelTests: XCTestCase {

    private enum FakeError: Error { case notUsed }

    // MARK: - Fakes

    private struct FakeEventReading: EventReading {
        var eventsToReturn: [EventWithDate] = []

        func eventsWithFirstDate(brandId: String?, includeEmpty: Bool, liveOnly: Bool, kinds: [EventKind]?) async throws -> [EventWithDate] {
            eventsToReturn
        }

        // 未使用メソッドは呼ばれない (このテストの load 経路では eventsWithFirstDate のみ)。
        func events(brandId: String?) async throws -> [Event] { [] }
        func event(id: String) async throws -> Event? { nil }
        func searchEventsByNameOrVenue(query: String, limit: Int) async throws -> [Event] { [] }
        func eventStats(eventId: String) async throws -> EventStats { throw FakeError.notUsed }
        func eventAttendance(eventId: String) async throws -> EventAttendance? { nil }
        func eventHero(eventId: String, attendedShowIds: [String], eventMarked: Bool, today: String) async throws -> EventHeroRecord? { nil }
        func eventsWithDate(criterion: EventFilterCriterion, includeEmpty: Bool) async throws -> [EventWithDate] { [] }
        func eventNames() async throws -> [String] { [] }
        func attendedEventsWithDate() async throws -> [EventWithDate] { [] }
        func watchedEventsWithDate() async throws -> [EventWithDate] { [] }
        func discOwnedEventsWithDate() async throws -> [EventWithDate] { [] }
        func attendedEventTypeSets() async throws -> (live: Set<String>, stream: Set<String>, liveViewing: Set<String>) {
            ([], [], [])
        }
        func eventsByIds(_ ids: [String]) async throws -> [EventWithDate] { [] }
        func eventReleases(eventId: String) async throws -> [EventRelease] { [] }
        func ticketSales(eventId: String) async throws -> [TicketSale] { [] }
        func openTicketSales(nowEpochSeconds: Int64) async throws -> [OpenTicketSale] { [] }
        func openArchives(nowEpochSeconds: Int64) async throws -> [OpenArchive] { [] }
        /// 渡された問い合わせをそのまま写して返す (絞ったライブが past、印の付いた公演が showIds)。
        func liveLists(_ query: LiveListQuery, nowEpochSeconds: Int64) async throws -> LiveLists {
            let rows = query.eventIds.map {
                LiveListRow(id: $0, eventId: $0, showIds: query.marks.attended.map(\.showId), legName: nil,
                            date: RowDate(main: "", sub: "", weekdayKind: .unknown), period: nil, venue: nil, status: nil,
                            seen: nil, seenCaption: "")
            }
            return LiveLists(liveDay: "2026-06-18", hasToday: query.candidateEventIds.contains("today"), today: [],
                             nextPlanned: nil, upcoming: [], past: [LiveYearGroup(year: "2025", rows: rows)])
        }
        func ticketBoard() async throws -> TicketBoard { TicketBoard(open: [], upcoming: [], awaiting: [], archives: []) }
        func ticketSaleSpotlight(eventId: String) async throws -> TicketSale? { nil }
    }

    private struct FakeBrandReading: BrandReading {
        var brandsToReturn: [Brand] = []
        func brands() async throws -> [Brand] { brandsToReturn }
    }

    // MARK: - Fixtures

    private func makeEW(_ id: String, date: String?, brandId: String? = nil, name: String = "") -> EventWithDate {
        let event = Event(
            id: id, brandId: brandId, name: name.isEmpty ? "E\(id)" : name, eventType: "",
            isStreaming: false, isSolo: false, kind: "live",
            ticketOpenDate: nil, ticketDeadline: nil, ticketLotteryDate: nil,
            ticketUrl: nil, jointBrandIds: nil)
        return EventWithDate(event: event, firstDate: date, lastDate: date)
    }

    private func makeBrand(_ id: String) -> Brand {
        Brand(id: id, name: id, shortName: id, color: nil, sortOrder: 0, iconUrl: nil)
    }

    private func makeVM(events: [EventWithDate], brands: [Brand] = []) -> EventListViewModel {
        EventListViewModel(
            eventReading: FakeEventReading(eventsToReturn: events),
            brandReading: FakeBrandReading(brandsToReturn: brands))
    }

    private func ids(_ vm: EventListViewModel) -> [String] {
        vm.lists.past.flatMap { $0.rows.map(\.eventId) }
    }

    // MARK: - Tests

    func testLoadPassesEventsAndMarksToCore() async {
        let vm = makeVM(events: [makeEW("a", date: "2025-03-01"), makeEW("today", date: "2026-06-18")])
        let marks = LiveMarks(attended: [LiveAttendanceMark(showId: "sh1", text: "live")], watched: [], applications: [])

        await vm.loadData(includeEmpty: false, query: EventListQuery(filter: EventFilterContext(), marks: marks))

        XCTAssertFalse(vm.isLoading)
        XCTAssertEqual(ids(vm), ["a", "today"])
        XCTAssertEqual(vm.lists.past.first?.rows.first?.showIds, ["sh1"])
        XCTAssertEqual(vm.event(id: "a")?.id, "a")
    }

    /// 絞り込みは読み直さずに効き、本日開催のタブは絞っても消えない。
    func testRebuildAppliesBrandFilterWithoutRefetch() async {
        let vm = makeVM(events: [makeEW("today", date: "2026-06-18", brandId: "cg"), makeEW("b", date: "2025-04-01", brandId: "ml")])
        await vm.loadData(includeEmpty: false, query: EventListQuery(filter: EventFilterContext()))
        XCTAssertEqual(ids(vm), ["today", "b"])

        var filter = EventFilterContext()
        filter.selectedBrandIds = ["ml"]
        await vm.rebuild(query: EventListQuery(filter: filter))

        XCTAssertEqual(ids(vm), ["b"])
        XCTAssertTrue(vm.hasToday)
    }

    #if DEBUG
    /// 差し替えた日時は JST で読む。空なら本当の「今」。
    func testLiveClockOverride() {
        let defaults = UserDefaults.standard
        let saved = defaults.string(forKey: LiveClock.storageKey)
        defer { defaults.set(saved, forKey: LiveClock.storageKey) }

        defaults.set("2026-11-08 04:59", forKey: LiveClock.storageKey)
        XCTAssertTrue(LiveClock.isSimulated)
        XCTAssertEqual(liveDayKey(nowEpochSeconds: LiveClock.nowEpochSeconds), "2026-11-07")

        defaults.set("", forKey: LiveClock.storageKey)
        XCTAssertFalse(LiveClock.isSimulated)
        XCTAssertLessThan(abs(LiveClock.now.timeIntervalSinceNow), 5)
    }
    #endif
}
