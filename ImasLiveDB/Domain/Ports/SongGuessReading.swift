import Foundation

/// 曲当ての読み取りポート (driven port)。
///
/// 出題する曲・項目の比べ方・候補の探し方はすべて imas-core の `domain/song_guess.rs` が持つ。
/// ここは 1 操作ごとにコアの答えを受け取るだけ。実装は `Adapters/Persistence/CoreSongGuessRepository`。
///
/// ⚠️ Domain 規約: このファイルは `SwiftUI` / `GRDB` / `CloudKit` を import しない。
protocol SongGuessReading: Sendable {
    /// 正解に選べる曲数。`brandIds` 空 = 全ブランド。
    func poolEstimate(brandIds: [String]) async throws -> SongGuessPoolEstimate
    /// 1 ゲームを始める (正解と 0 曲目)。候補が足りなければ nil。
    func start(brandIds: [String], seed: UInt64) async throws -> SongGuessGame?
    /// 回答欄の候補 (もう答えた曲は除く)。
    func candidates(query: String, excludeSongIds: [String]) async throws -> [SongGuessCandidate]
    /// 回答した曲の判定。
    func judge(answerSongId: String, guessSongId: String) async throws -> SongGuessRow?
    /// まだ答えの候補として残っている曲の数。`guessedSongIds` は 0 曲目を含む全回答。
    func remainingCount(brandIds: [String], answerSongId: String, guessedSongIds: [String]) async throws -> UInt32
    /// 真剣モードの時間切れで答えたことにする曲。
    func timeoutPick(answerSongId: String, excludeSongIds: [String], seed: UInt64) async throws -> String?
}
