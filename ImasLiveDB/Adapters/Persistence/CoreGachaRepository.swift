import Foundation

/// `GachaReading` のコア実装。
struct CoreGachaRepository: GachaReading {
    let snapshot: CoreSnapshotManager

    func tickets(titles: [GachaTitleInput], seed: UInt32) async throws -> [GachaTicket] {
        try await snapshot.withStore { try $0.gachaTickets(titles: titles, seed: seed) }
    }

    func contents(brand: String?, kind: GachaItemKind, within: String?, filter: GachaOwnedFilter, titles: [GachaTitleInput]) async throws -> [GachaEntry] {
        try await snapshot.withStore { try $0.gachaContents(brand: brand, kind: kind, within: within, filter: filter, titles: titles) }
    }

    func pickSheet(brand: String?, titles: [GachaTitleInput]) async throws -> GachaPickSheet {
        try await snapshot.withStore { try $0.gachaPickSheet(brand: brand, titles: titles) }
    }

    func titleShelf(titles: [GachaTitleInput], query: GachaTitleQuery) async throws -> GachaTitleShelf {
        try await snapshot.withStore { try $0.gachaTitleShelf(titles: titles, query: query) }
    }

    func poolCount(brand: String?) async throws -> GachaPoolCount {
        try await snapshot.withStore { try $0.gachaPoolCount(brand: brand) }
    }

    func itemDetail(kind: String, id: String) async throws -> String? {
        try await snapshot.withStore { try $0.gachaItemDetail(kind: kind, id: id) }
    }
}
