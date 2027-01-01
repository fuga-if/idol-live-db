import Foundation

// 称号ガチャの API (imas-live-api/src/routes/gacha.ts)。
//
//   GET  /me/points   残高・今日ついた点・上限・値段・今日の 10 連が無料か・選べる SSR の残り・ポイントがつくこと
//   POST /gacha/draw  { count: 1 | 10, brand? } (brand は "ml" など。楽曲のガチャは "song") → 201 { draw, effect, items } / 409 not_enough_points・all_ur
//   POST /gacha/pick  { pickId, kind, id } → 201 { item, picks }  UR がもう一度出たとき、好きな SSR をもらう
//   GET  /me/titles   持っている称号と付けている称号
//   PUT  /me/title    付ける { kind, id, rarity } / 外す { kind: null }
//
// 見せ方 (値段のボタン・演出の時間割・称号の並べ方) はコア (domain::gacha) が決める。ここは運ぶだけ。

struct GachaPointsResponse: Decodable, Sendable {
    /// `song` は楽曲のガチャ。まだ知らないサーバーは返さない。
    struct Cost: Decodable, Sendable { let all: Int; let brand: Int; var song: Int? = nil }
    struct Rule: Decodable, Sendable { let kind: String; let points: Int }
    struct DailyFree: Decodable, Sendable { let count: Int; var available: Bool }
    var balance: Int
    let today: Int
    let dailyCap: Int
    let cost: Cost
    let rules: [Rule]
    /// ALL の 10 連の、1 日 1 回の無料。
    var dailyFree: DailyFree?
    /// まだ選んでいない SSR。
    var picks: [GachaPick]?
}

/// UR がもう一度出たときに、好きな SSR を 1 つ選べる 1 回分。
struct GachaPick: Decodable, Sendable, Identifiable, Hashable {
    let id: String
    /// 引いたガチャ (nil は ALL)。選べるのは同じガチャに入っているものだけ。
    let brand: String?
    let kind: String
    let itemId: String
    let title: String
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
    /// もう一度出て上がったとき、持っていたレア度。
    var promotedFrom: String? = nil
    /// UR がもう一度出たとき、好きな SSR を選ぶための id。
    var pickId: String? = nil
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
    /// はじめて出た日時 (ISO 8601)。
    var firstDrawnAt: String? = nil
}

struct GachaTitlesResponse: Decodable, Sendable {
    let titles: [GachaOwnedTitle]
    let worn: GachaOwnedTitle?
}

struct GachaPickResponse: Decodable, Sendable {
    let item: GachaDrawnItem
    let picks: [GachaPick]
}

private struct GachaWornResponse: Decodable, Sendable { let worn: GachaOwnedTitle? }

enum GachaAPIError: Error, Sendable {
    /// ポイントが足りない (409)。
    case notEnoughPoints(balance: Int, cost: Int)
    /// 中身が全部 UR になっていて、もう引けない (409)。
    case allUR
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
            struct Body: Decodable { let error: String?; let balance: Int?; let cost: Int? }
            let b = try? JSONDecoder().decode(Body.self, from: Data(rejection.body.utf8))
            if b?.error == "all_ur" { throw GachaAPIError.allUR }
            throw GachaAPIError.notEnoughPoints(balance: b?.balance ?? 0, cost: b?.cost ?? 0)
        }
    }

    /// 好きな SSR をもらう。
    static func pick(_ pick: GachaPick, kind: String, id: String) async throws -> GachaPickResponse {
        let body = ["pickId": pick.id, "kind": kind, "id": id]
        let json = String(decoding: try JSONSerialization.data(withJSONObject: body), as: UTF8.self)
        let data = try await APIClient.shared.requestKeepingRejection(
            "POST", path: "/gacha/pick", queryItems: nil, jsonBody: json, authorized: true)
        return try JSONDecoder().decode(GachaPickResponse.self, from: data)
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
        GachaTitleInput(kind: kind, id: id, rarity: rarity, title: title, brandId: brandId, color: color,
                        count: UInt32(clamping: count), firstDrawnAt: firstDrawnAt)
    }
}

extension GachaOwnedTitle {
    /// P名刺に刷る形。
    var cardTitle: CardTitle { CardTitle(kind: kind, label: title, rarity: rarity) }
}
