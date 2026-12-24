import XCTest
@testable import ImasLiveDB

/// SwiftUI の `ForEach` は id が重複すると描画が破綻する (実機で恒久フリーズになりうる)。
/// ライブ一覧は年の見出しと行 (レグ) を 1 本の ForEach に並べるので、両方の id 一意性を実データで守る。
final class EventGroupIdentityTests: XCTestCase {

    /// 実データのスナップショット越しの読み取り。ロードできなければここで失敗させる
    /// (読み取りはロードを待つので、待つ処理は要らない)。
    private func loadedCore() async throws -> any EventReading {
        _ = try await AppContainer.shared.coreSnapshot.loadedStore()
        return AppContainer.shared.eventReading
    }

    func testNoDuplicateIdsInEventListForEach() async throws {
        let reading = try await loadedCore()
        let events = try await reading.eventsWithFirstDate(
            brandId: nil, includeEmpty: true, liveOnly: false, kinds: EventKind.allCases)

        // 実機で固まる条件 (検索「初」) を含む複数の検索語で確かめる
        for term in ["", "初", "ライブ", "学園", "THE"] {
            var filter = EventFilterContext()
            filter.searchText = term
            let filtered = filterEvents(events, filter)

            let ids = filtered.map(\.event.id)
            let lists = try await reading.liveLists(
                LiveListQuery(eventIds: ids, candidateEventIds: ids,
                              marks: LiveMarks(attended: [], watched: [], applications: []),
                              revealedShowIds: [], simulatesClock: false),
                nowEpochSeconds: JSTDay.nowEpochSeconds())

            for (tab, groups) in [("今後", lists.upcoming), ("開催済み", lists.past)] {
                let itemIds = groups.flatMap { group in ["year_\(group.year)"] + group.rows.map(\.id) }
                let dup = Dictionary(grouping: itemIds, by: { $0 }).filter { $0.value.count > 1 }
                XCTAssertTrue(dup.isEmpty, "行 id が重複 term=\(term) tab=\(tab) 重複=\(dup.keys.sorted())")
            }
            // どのライブも、どれかのタブに出る。
            let shown = Set((lists.upcoming + lists.past).flatMap { $0.rows.map(\.eventId) } + lists.today.map(\.eventId))
            XCTAssertEqual(shown, Set(ids), "抜けたライブがある term=\(term)")
        }
    }
}
