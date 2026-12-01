import Foundation
import os

/// 古い版を締め出す下限 (最低バージョン)。下限より古ければアプリを開けなくし、
/// App Store への導線だけを出す (`ForceUpdateView`)。
///
/// **最後の手段。** 古い版のまま動かすと共有のデータを壊す (編集・同期の約束が変わった)
/// ときだけ使う。直した版を知らせるだけなら `UpdateCheckService` の閉じられる案内で足りる。
///
/// - 値は API の `GET /minimum-version` (wrangler.jsonc の vars)。手順は docs/MINIMUM_VERSION.md
/// - 比べ方・応答の読み方はコア (`app_version_gate.rs`)。**読めない値・空は誰も締め出さない**
/// - 前回取れた値を覚えておき、次の起動では取りに行く前から効かせる (締め出した版が一瞬開けない)
/// - 取れなかったら覚えている値のまま (圏外で締め出しが外れない / 新たに締め出しもしない)
@Observable @MainActor
final class MinimumVersionGate {
    static let shared = MinimumVersionGate()

    private static let minimumKey = "minimumVersion.ios"
    private static let fetchedAtKey = "minimumVersion.fetchedAt"
    private static let logger = Logger(subsystem: "com.fugaif.ImasLiveDB", category: "MinimumVersion")

    /// 覚えている下限 (空 = 下限なし)。
    private(set) var minimum: String
    private var fetching = false

    private init() {
        minimum = UserDefaults.standard.string(forKey: Self.minimumKey) ?? ""
    }

    private static var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    }

    /// この版のままでは開けない。
    var requiresUpdate: Bool {
        appRequiresUpdate(current: Self.currentVersion, minimum: minimum)
    }

    /// 下限を取り直す。`force` でなければ前回から取り直し間隔 (コア) が経つまで取りに行かない。
    func refresh(force: Bool) async {
        guard !fetching else { return }
        let defaults = UserDefaults.standard
        let elapsed = Date().timeIntervalSince1970 - defaults.double(forKey: Self.fetchedAtKey)
        // 時計が巻き戻っていたら (経過が負) 取り直す。
        if !force, elapsed >= 0, elapsed < TimeInterval(appMinimumVersionRefreshSeconds()) { return }
        fetching = true
        defer { fetching = false }

        let url = APIEndpoints.baseURL.appending(path: appMinimumVersionPath())
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard (response as? HTTPURLResponse)?.statusCode == 200,
                  let json = String(data: data, encoding: .utf8),
                  let fetched = appMinimumVersionFromJson(json: json, platform: .ios)
            else { return }
            defaults.set(Date().timeIntervalSince1970, forKey: Self.fetchedAtKey)
            defaults.set(fetched, forKey: Self.minimumKey)
            minimum = fetched
            if requiresUpdate {
                Self.logger.notice(
                    "更新が必要 current=\(Self.currentVersion, privacy: .public) minimum=\(fetched, privacy: .public)")
            }
        } catch {
            // 圏外などは覚えている値のまま (次の起動・前面復帰で取り直す)。
        }
    }
}
