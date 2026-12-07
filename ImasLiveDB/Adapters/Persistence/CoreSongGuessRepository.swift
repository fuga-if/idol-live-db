import Foundation

/// `SongGuessReading` のコア実装。判定も候補もスナップショットからコアが作る。
struct CoreSongGuessRepository: SongGuessReading {
    let snapshot: CoreSnapshotManager

    func poolEstimate(brandIds: [String]) async throws -> SongGuessPoolEstimate {
        try await snapshot.withStore { try $0.songGuessPoolEstimate(brandIds: brandIds) }
    }

    func start(brandIds: [String], seed: UInt64) async throws -> SongGuessGame? {
        try await snapshot.withStore { try $0.songGuessStart(brandIds: brandIds, seed: seed) }
    }

    func candidates(query: String, excludeSongIds: [String]) async throws -> [SongGuessCandidate] {
        try await snapshot.withStore { try $0.songGuessCandidates(query: query, excludeSongIds: excludeSongIds) }
    }

    func judge(answerSongId: String, guessSongId: String) async throws -> SongGuessRow? {
        try await snapshot.withStore { try $0.songGuessJudge(answerSongId: answerSongId, guessSongId: guessSongId) }
    }

    func remainingCount(brandIds: [String], answerSongId: String, guessedSongIds: [String]) async throws -> UInt32 {
        try await snapshot.withStore {
            try $0.songGuessRemainingCount(brandIds: brandIds, answerSongId: answerSongId, guessedSongIds: guessedSongIds)
        }
    }

    func timeoutPick(answerSongId: String, excludeSongIds: [String], seed: UInt64) async throws -> String? {
        try await snapshot.withStore {
            try $0.songGuessTimeoutPick(answerSongId: answerSongId, excludeSongIds: excludeSongIds, seed: seed)
        }
    }
}
