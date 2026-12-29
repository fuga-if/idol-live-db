import Foundation

/// `GlobalSearchReading` ポートの共有コア (imas-core インメモリスナップショット) アダプタ。
/// スナップショットがまだなら、ロードを待ってから答える (`CoreSnapshotManager.withStore`)。
struct CoreGlobalSearchRepository: GlobalSearchReading {
    let snapshot: CoreSnapshotManager

    func counts(query: String) async throws -> CrossTabSearchCounts? {
        try await snapshot.withStore { store in
            let c = try store.searchCounts(query: query)
            return CrossTabSearchCounts(
                songs: Int(c.songs), idols: Int(c.idols), events: Int(c.events))
        }
    }

    func landingLiveTab(query: String, liveDay: String) async throws -> LiveTab? {
        try await snapshot.withStore { store in
            let s = try store.eventSearchSides(query: query, todayKey: liveDay)
            return ImasLiveDB.landingLiveTab(today: s.today, upcoming: s.upcoming, past: s.past)
        }
    }
}
