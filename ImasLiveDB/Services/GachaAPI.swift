import Foundation

// 称号ガチャの API (imas-live-api/src/routes/gacha.ts)。
//
//   GET  /me/points   残高・今日ついた点・上限・はじめの 1 回が無料か・値段・ポイントがつくこと
//   POST /gacha/draw  { count: 1 | 10, brand? } → 201 { draw, effect, items } / 409 not_enough_points
//   GET  /me/titles   持っている称号と付けている称号
//   PUT  /me/title    付ける { kind, id, rarity } / 外す { kind: null }
//
// 見せ方 (値段のボタン・演出の時間割・称号の並べ方) はコア (domain::gacha) が決める。ここは運ぶだけ。

struct GachaPointsResponse: Decodable, Sendable {
    struct Cost: Decodable, Sendable { let all: Int; let brand: Int }
    struct Rule: Decodable, Sendable { let kind: String; let points: Int }
    let balance: Int
    let today: Int
    let dailyCap: Int
    let firstDrawFree: Bool
    let cost: Cost
    let rules: [Rule]
}

struct GachaDrawnItem: Decodable, Sendable, Identifiable, Hashable {
    let kind: String
    let id: String
    let title: String
    let brand: String?
    let brandId: String?
    let color: String?
    let rarity: String
    let from: String?
    let isNew: Bool
    let count: Int
    let previewSongId: String?
}

struct GachaDrawResponse: Decodable, Sendable {
    struct Draw: Decodable, Sendable { let id: String; let cost: Int; let balance: Int }
    struct Effect: Decodable, Sendable {
        let cue: String
        let closeups: [String]
        let puchun: Bool
        let urBrand: String?
    }
    let draw: Draw
    let effect: Effect
    let items: [GachaDrawnItem]
}

struct GachaOwnedTitle: Decodable, Sendable, Hashable {
    let kind: String
    let id: String
    let rarity: String
    let title: String
    let brandId: String?
    let color: String?
    let count: Int
}

struct GachaTitlesResponse: Decodable, Sendable {
    let titles: [GachaOwnedTitle]
    let worn: GachaOwnedTitle?
}

private struct GachaWornResponse: Decodable, Sendable { let worn: GachaOwnedTitle? }

enum GachaAPIError: Error, Sendable {
    /// ポイントが足りない (409)。
    case notEnoughPoints(balance: Int, cost: Int)
    case other(Error)
}

enum GachaAPI {
    static func points() async throws -> GachaPointsResponse {
        try await APIClient.shared.request("GET", path: "/me/points", authorized: true)
    }

    static func draw(count: Int, brand: String?) async throws -> GachaDrawResponse {
        var body: [String: Any] = ["count": count]
        if let brand { body["brand"] = brand }
        do {
            let json = String(decoding: try JSONSerialization.data(withJSONObject: body), as: UTF8.self)
            let data = try await APIClient.shared.requestKeepingRejection(
                "POST", path: "/gacha/draw", queryItems: nil, jsonBody: json, authorized: true)
            return try JSONDecoder().decode(GachaDrawResponse.self, from: data)
        } catch let rejection as APIRejection where rejection.status == 409 {
            struct Body: Decodable { let balance: Int?; let cost: Int? }
            let b = try? JSONDecoder().decode(Body.self, from: Data(rejection.body.utf8))
            throw GachaAPIError.notEnoughPoints(balance: b?.balance ?? 0, cost: b?.cost ?? 0)
        }
    }

    static func titles() async throws -> GachaTitlesResponse {
        try await APIClient.shared.request("GET", path: "/me/titles", authorized: true)
    }

    /// 名刺に付ける。`title` が nil なら外す。付けたあとの称号を返す。
    @discardableResult
    static func wear(_ title: GachaOwnedTitle?) async throws -> GachaOwnedTitle? {
        let body: [String: Any] = title.map { ["kind": $0.kind, "id": $0.id, "rarity": $0.rarity] } ?? ["kind": NSNull()]
        let json = String(decoding: try JSONSerialization.data(withJSONObject: body), as: UTF8.self)
        let data = try await APIClient.shared.requestKeepingRejection(
            "PUT", path: "/me/title", queryItems: nil, jsonBody: json, authorized: true)
        return try JSONDecoder().decode(GachaWornResponse.self, from: data).worn
    }
}

extension GachaDrawnItem {
    /// コアの演出に渡す形。
    var coreInput: GachaItemInput {
        GachaItemInput(kind: kind, id: id, rarity: rarity, from: from, color: color, previewSongId: previewSongId)
    }

    /// 称号として付けるときの形。
    var ownedTitle: GachaOwnedTitle {
        GachaOwnedTitle(kind: kind, id: id, rarity: rarity, title: title, brandId: brandId, color: color, count: count)
    }
}

extension GachaOwnedTitle {
    var coreInput: GachaTitleInput {
        GachaTitleInput(kind: kind, id: id, rarity: rarity, title: title, color: color, count: UInt32(clamping: count))
    }
}

extension GachaOwnedTitle {
    /// P名刺に刷る形。
    var cardTitle: CardTitle { CardTitle(kind: kind, label: title, rarity: rarity) }
}
