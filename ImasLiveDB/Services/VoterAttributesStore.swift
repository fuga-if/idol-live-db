import Foundation
import Observation
import os

/// 投票に添える属性 (性別・年代・P歴・担当ブランドを添えるか)。
///
/// 正はログインしたアカウント (サーバの `users.voter_attrs`、`/users/me/voter-attributes`)。
/// 端末には写しを持ち、通信できないときもその値で投票に添える。一度答えれば以後の投票すべてに添え、
/// 聞くのははじめての投票の 1 度だけ (別の端末でも聞き直さない)。
///
/// 本文の組み立て・応答の読み取り・前の版の端末の値を移すかはコア (`voterAttributesAccountBody` /
/// `voterAttributesFromAccount` / `voterAttributesAccountSync`)。何を送るか (`voterAttrsPayload`) もコア。
/// 担当ブランドは設定 (`BrandRoleStore`) のメインをそのまま添える (ここでは添えるかのスイッチだけ持つ)。
@MainActor
@Observable
final class VoterAttributesStore {
    static let shared = VoterAttributesStore()
    /// 前の版 (端末にだけ持っていた頃) の保存。アカウントへ移したら消す。
    nonisolated static let legacyKey = "poll_voter_attributes_json"
    /// アカウントの値の写し。サインアウトで捨てる。
    nonisolated static let cacheKey = "poll_voter_attributes_account_json"
    /// アカウントへまだ送れていない変更があるか。
    nonisolated static let unsentKey = "poll_voter_attributes_unsent"

    private static let path = "/users/me/voter-attributes"
    private static let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "ImasLiveDB", category: "voter-attributes")

    /// 保存の形 (バックアップに載せる)。アカウントの写しが無ければ前の版の値。どちらも無ければ空。
    nonisolated static var json: String {
        let d = UserDefaults.standard
        return d.string(forKey: cacheKey) ?? d.string(forKey: legacyKey) ?? ""
    }

    private(set) var attributes: VoterAttributes
    /// このセッションでアカウントの値を読んだ (または送れた) か。
    private(set) var isLoaded = false
    private var loading: Task<Void, Never>?

    private init() {
        attributes = voterAttributesFromJson(json: Self.json)
    }

    /// はじめての投票で聞くシートをまだ出していないか (`ensureLoaded` のあとに見る)。
    var needsFirstPrompt: Bool { !attributes.prompted }

    /// アカウントの値を読む (セッションで 1 度)。送れていない変更があれば先に送る。
    /// 前の版の端末の値は、アカウントに無いときだけ移す。通信できなければ写しのまま。
    func ensureLoaded() async {
        guard AuthService.shared.isSignedIn, !isLoaded else { return }
        if let loading { return await loading.value }
        let task = Task { await load() }
        loading = task
        await task.value
        loading = nil
    }

    private func load() async {
        if UserDefaults.standard.bool(forKey: Self.unsentKey) {
            if await upload(attributes) { isLoaded = true }
            return
        }
        do {
            let data = try await APIClient.shared.requestData("GET", path: Self.path, authorized: true)
            let account = voterAttributesFromAccount(body: String(decoding: data, as: UTF8.self))
            let legacy = UserDefaults.standard.string(forKey: Self.legacyKey) ?? ""
            switch voterAttributesAccountSync(account: account, legacyJson: legacy) {
            case .adopt(let attrs):
                adopt(attrs)
                isLoaded = true
            case .uploadLegacy(let attrs):
                attributes = attrs
                if await upload(attrs) { isLoaded = true }
            case .empty:
                adopt(VoterAttributes(gender: nil, age: nil, careerStartYear: nil, shareBrands: false, prompted: false))
                isLoaded = true
            }
        } catch {
            Self.logger.warning("voter_attrs_load_failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// 保存する。写しをすぐ変え、アカウントへ送る (送れなければ次に読むときに送る)。
    func save(_ next: VoterAttributes) {
        attributes = next
        let d = UserDefaults.standard
        d.set(voterAttributesToJson(attrs: next), forKey: Self.cacheKey)
        d.set(true, forKey: Self.unsentKey)
        Task { await upload(next) }
    }

    /// バックアップから戻す (保存の形のまま)。サインインしていなければ前の版の値として置き、次のサインインで移す。
    func restore(json: String) {
        guard !json.isEmpty else { return }
        if AuthService.shared.isSignedIn {
            save(voterAttributesFromJson(json: json))
        } else {
            UserDefaults.standard.set(json, forKey: Self.legacyKey)
            attributes = voterAttributesFromJson(json: json)
        }
    }

    /// サインアウト。アカウントの写しを捨てる (別のアカウントに前の人の属性を添えない)。
    func resetForSignOut() {
        let d = UserDefaults.standard
        d.removeObject(forKey: Self.cacheKey)
        d.removeObject(forKey: Self.unsentKey)
        isLoaded = false
        loading = nil
        attributes = voterAttributesFromJson(json: Self.json)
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

    /// アカウントへ送り、受け付けた値を写す。
    @discardableResult
    private func upload(_ attrs: VoterAttributes) async -> Bool {
        do {
            let data = try await APIClient.shared.requestKeepingRejection(
                "PUT", path: Self.path, queryItems: nil,
                jsonBody: voterAttributesAccountBody(attrs: attrs), authorized: true)
            // 送っている間に次の変更が来ていたら、そちらを残す (その送信が写しを確定する)。
            guard attrs == attributes else { return true }
            adopt(voterAttributesFromAccount(body: String(decoding: data, as: UTF8.self)) ?? attrs)
            return true
        } catch {
            Self.logger.warning("voter_attrs_upload_failed: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    /// アカウントの値を写しにする (送れていない変更は無くなる・前の版の値はもう要らない)。
    private func adopt(_ attrs: VoterAttributes) {
        attributes = attrs
        let d = UserDefaults.standard
        d.set(voterAttributesToJson(attrs: attrs), forKey: Self.cacheKey)
        d.removeObject(forKey: Self.unsentKey)
        d.removeObject(forKey: Self.legacyKey)
    }
}
