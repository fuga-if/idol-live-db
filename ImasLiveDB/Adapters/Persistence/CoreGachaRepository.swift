import Foundation

/// `GachaReading` のコア実装。
struct CoreGachaRepository: GachaReading {
    let snapshot: CoreSnapshotManager

    func poolCount(brand: String?) async throws -> GachaPoolCount {
        try await snapshot.withStore { try $0.gachaPoolCount(brand: brand) }
    }

    func itemDetail(kind: String, id: String) async throws -> String? {
        try await snapshot.withStore { try $0.gachaItemDetail(kind: kind, id: id) }
    }
}
