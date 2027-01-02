import Foundation

/// `PollLiveReading` のコア実装。
struct CorePollLiveRepository: PollLiveReading {
    let snapshot: CoreSnapshotManager

    func pollLives(brandIds: Set<String>?) async throws -> [PollLive] {
        try await snapshot.withStore { try $0.pollLives(brandIds: brandIds.map { $0.sorted() }) }
    }

    func candidateLives(entityIds: [String]) async throws -> [PollLive] {
        try await snapshot.withStore { try $0.pollCandidateLives(entityIds: entityIds) }
    }

    func songs(entityIds: [String]) async throws -> [PollLiveSong] {
        try await snapshot.withStore { try $0.pollLiveSongs(entityIds: entityIds) }
    }
}
