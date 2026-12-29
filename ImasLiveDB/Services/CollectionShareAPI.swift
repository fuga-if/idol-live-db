import Foundation

/// 回収率と未回収の一覧のシェアのリンク (`imas-live-api/src/routes/collection_shares.ts`)。
/// 送る中身と応答の読み方はコア (`collection_share.rs`)。ここは通信だけ。
enum CollectionShareAPI {
    enum Failure: Error {
        /// 置ける数がいっぱい。
        case full
        case unreadable
    }

    static func create(json: String) async throws -> CollectionShareLink {
        do {
            let data = try await APIClient.shared.requestKeepingRejection(
                "POST", path: "/me/collection-shares", queryItems: nil, jsonBody: json, authorized: true)
            guard let link = collectionShareParseLink(json: String(decoding: data, as: UTF8.self)) else { throw Failure.unreadable }
            return link
        } catch let rejection as APIRejection where rejection.status == 409 {
            throw Failure.full
        }
    }

    static func mine() async throws -> [CollectionShareLink] {
        let data = try await APIClient.shared.requestKeepingRejection(
            "GET", path: "/me/collection-shares", queryItems: nil, jsonBody: nil, authorized: true)
        guard let links = collectionShareParseLinks(json: String(decoding: data, as: UTF8.self)) else { throw Failure.unreadable }
        return links
    }

    static func delete(id: String) async throws {
        do {
            _ = try await APIClient.shared.requestKeepingRejection(
                "DELETE", path: "/me/collection-shares/\(id)", queryItems: nil, jsonBody: nil, authorized: true)
        } catch let rejection as APIRejection where rejection.status == 404 {
            // もう消えている。
        }
    }
}

extension CollectionShareLink: Identifiable {}
