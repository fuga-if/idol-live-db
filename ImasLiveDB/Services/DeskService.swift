import Foundation

/// Pデスクの材料 (`imas-live-api/src/routes/desk.ts`)。
/// `GET /desk` の応答はそのままコア (`p_desk.rs`) に渡す (読み方・並べ方はコア)。ここは通信だけ。
enum DeskService {
    /// 読めなければ nil (端末のもの = 予定・誕生日だけで並べる)。
    static func desk(days: UInt32) async -> String? {
        guard let data = try? await APIClient.shared.requestKeepingRejection(
            "GET", path: "/desk", queryItems: [URLQueryItem(name: "days", value: String(days))],
            jsonBody: nil, authorized: false
        ) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    /// 自分が投票して締め切られたお題と投票先の順位 (`GET /me/poll-results`。ログイン中だけ)。
    /// 応答はそのままコアに渡す。読めなければ nil (コアは端末の投票の記録から結果の行を作る)。
    static func pollResults(days: UInt32) async -> String? {
        guard await AuthService.shared.isSignedIn else { return nil }
        guard let data = try? await APIClient.shared.requestKeepingRejection(
            "GET", path: "/me/poll-results", queryItems: [URLQueryItem(name: "days", value: String(days))],
            jsonBody: nil, authorized: true
        ) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    /// 端末をまたいで揃える既読 (ログイン中だけ)。
    struct Reads: Codable, Sendable {
        let readIds: [String]
        let readBefore: Int64
        let lastSeen: Int64
    }

    private struct ReadsBody: Encodable {
        let readIds: [String]
        let readBefore: Int64
        let lastSeen: Int64
    }

    static func reads() async -> Reads? {
        guard await AuthService.shared.isSignedIn else { return nil }
        return try? await APIClient.shared.request("GET", path: "/me/desk-reads", authorized: true)
    }

    /// 足すだけ (未読に戻す操作は無い)。合わせた結果が返る。
    static func putReads(_ delta: PDeskModel.Reads.Delta) async -> Reads? {
        try? await APIClient.shared.request(
            "PUT", path: "/me/desk-reads",
            body: ReadsBody(readIds: delta.ids, readBefore: delta.readBefore, lastSeen: delta.lastSeen),
            authorized: true)
    }
}
