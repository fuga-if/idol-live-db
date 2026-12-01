import Foundation
import Observation

/// 投票に添える属性 (性別・年代・P歴・担当ブランドを添えるか) の端末保存。
///
/// 保存の形はコアの `voterAttributesToJson` の文字列 1 つ (UserDefaults)。何を送るか
/// (`voterAttrsPayload`)・年代を見直す時期 (`voterAgeReviewDue`) もコアが決める。
/// 担当ブランドは設定 (`BrandRoleStore`) のメインをそのまま添える (ここでは添えるかのスイッチだけ持つ)。
@MainActor
@Observable
final class VoterAttributesStore {
    static let shared = VoterAttributesStore()
    nonisolated static let key = "poll_voter_attributes_json"

    /// 保存の形 (バックアップに載せる)。まだ一度も保存していなければ空。
    nonisolated static var json: String { UserDefaults.standard.string(forKey: key) ?? "" }

    private(set) var attributes: VoterAttributes

    private init() {
        attributes = voterAttributesFromJson(json: Self.json)
    }

    func save(_ next: VoterAttributes) {
        attributes = next
        UserDefaults.standard.set(voterAttributesToJson(attrs: next), forKey: Self.key)
    }

    /// バックアップから戻す (保存の形のまま)。
    func restore(json: String) {
        guard !json.isEmpty else { return }
        save(voterAttributesFromJson(json: json))
    }

    /// はじめての投票で聞くシートをまだ出していないか。
    var needsFirstPrompt: Bool { !attributes.prompted }

    /// 年代の見直しを聞く時期か (コア)。
    func ageReviewDue(now: Date = Date()) -> Bool {
        voterAgeReviewDue(attrs: attributes, nowEpoch: Int64(now.timeIntervalSince1970))
    }

    /// 投票の本文に添える `attrs` の JSON (何も答えていなければ nil)。
    func payload(now: Date = Date()) async -> String? {
        let mainBrandIds: [String]
        if attributes.shareBrands {
            mainBrandIds = await BrandRoleStore.load().rows.filter { $0.role == .main }.map(\.brandId)
        } else {
            mainBrandIds = []
        }
        let year = UInt32(Calendar(identifier: .gregorian).component(.year, from: now))
        return voterAttrsPayload(attrs: attributes, mainBrandIds: mainBrandIds, currentYear: year)
    }
}
