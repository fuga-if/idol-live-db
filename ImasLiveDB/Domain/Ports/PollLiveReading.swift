import Foundation

/// 披露のお題を、ライブ → セトリの順に選ぶための読み取り (driven port)。
/// 何が選べるか・公演の名前・並びは共有コア (`poll_live_pick`) が決める。
protocol PollLiveReading: Sendable {
    /// 選べるライブ (歌った曲の記録がある公演を持つもの、新しい順)。`brandIds` は曲のブランドの限定 (nil なら全部)。
    func pollLives(brandIds: Set<String>?) async throws -> [PollLive]
    /// 指定候補の id を、ライブ → 公演にまとめる。
    func candidateLives(entityIds: [String]) async throws -> [PollLive]
    /// 候補の曲の行 (セトリの順)。
    func songs(entityIds: [String]) async throws -> [PollLiveSong]
}
