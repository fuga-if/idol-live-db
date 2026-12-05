import Foundation

/// Pデスクの材料 (`imas-live-api/src/routes/desk.ts` の `GET /desk`)。
/// 応答はそのままコア (`p_desk.rs`) に渡す (読み方・並べ方はコア)。ここは通信だけ。
enum DeskService {
    /// 読めなければ nil (端末のもの = 予定・誕生日だけで並べる)。
    static func desk(days: UInt32) async -> String? {
        guard let data = try? await APIClient.shared.requestKeepingRejection(
            "GET", path: "/desk", queryItems: [URLQueryItem(name: "days", value: String(days))],
            jsonBody: nil, authorized: false
        ) else { return nil }
        return String(data: data, encoding: .utf8)
    }
}
