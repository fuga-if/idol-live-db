@testable import ImasLiveDB

/// 偽の `IdolReading` を書くテストで、使わない口を埋める既定 (アプリ側には置かない)。
extension IdolReading {
    func idolLiveBoard(idolId: String, marks: LiveMarks, nowEpochSeconds: Int64) async throws -> IdolLiveBoard {
        IdolLiveBoard(nextShowId: nil, upcoming: [], years: [], pastCount: 0)
    }

    func idolHomeUnitId(idolId: String) async throws -> String? { nil }
}
