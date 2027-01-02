import CryptoKit
import Foundation
import Observation
import UIKit

/// ライブ (event) ごとのバナー画像。利用者が指定した外部 JSON の URL から取り、端末内にだけ置く。
///
/// アプリにバナーの画像は同梱しない (CONTRIBUTING §2)。アイドル画像の一括インポートと同じく、
/// 利用者が「ライブのバナー」の JSON の URL を決めて「読み込む」を押すと、その中の画像を端末へ取り込む。
/// 欄には `defaultSourceURL` をはじめから入れておくが、押すまでは読みに行かない。
/// アイドル画像と違って新しいライブの分が後から足されるので、URL を覚えておき、アプリが
/// 前面に来たときに (前回から 20 時間以上たっていれば) 読み直して、増えた分・変わった分だけ取る。
///
/// JSON は `{event_id: 値}`。値は次のどちらでもよい。
/// - 画像の URL の文字列 (`"https://…/banner.jpeg"`)
/// - `{"banner": 画像の URL, "page": 公式ページの URL}` (公式ページはライブ画面のリンクに使う)
///
/// 置き場所は `Documents/event_banners/`。ファイル名は event_id のハッシュ (日本語や記号を含む
/// id をそのままファイル名にしない)。どの id がどのファイルかは `index.json` に持つ。
@Observable @MainActor
final class EventBannerService {
    static let shared = EventBannerService()

    struct Entry: Codable, Equatable {
        /// `Documents/event_banners/` 内のファイル名。
        var file: String
        /// 取り込んだ元の画像 URL。JSON の値が変わったら取り直す。
        var source: String
        /// 公式ページの URL (JSON にあれば)。
        var page: String?
    }

    /// JSON 1 件分。
    struct Item: Equatable {
        var banner: String
        var page: String?
    }

    private(set) var entries: [String: Entry] = [:]
    private(set) var isSyncing = false
    /// 最後の読み込みの結果 (設定画面に出す)。
    private(set) var statusMessage = ""
    /// 取り込み元の JSON の URL (未設定なら空)。
    private(set) var sourceURL: String = UserDefaults.standard.string(forKey: "event_banner_source_url") ?? ""
    private(set) var lastSyncAt: Date? = UserDefaults.standard.object(forKey: "event_banner_last_sync") as? Date

    /// 「ライブのバナーを読み込む」の欄にはじめから入れておく URL。Android `EventBannerStore.DEFAULT_SOURCE_URL` と同じ値。
    nonisolated static let defaultSourceURL =
        "https://gist.githubusercontent.com/fuga-if/17071b96fc42e1f6abba823d8bc01ed4/raw/event_banners.json"

    private static let sourceKey = "event_banner_source_url"
    private static let lastSyncKey = "event_banner_last_sync"
    /// 自動で読み直す間隔。毎晩の更新に合わせて 1 日 1 回程度。
    private static let autoInterval: TimeInterval = 20 * 60 * 60

    private let directory: URL
    private var indexURL: URL { directory.appendingPathComponent("index.json") }

    private init() {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        directory = documents.appendingPathComponent("event_banners", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        if let data = try? Data(contentsOf: indexURL),
           let saved = try? JSONDecoder().decode([String: Entry].self, from: data) {
            // ファイルが消えている分は落とす (次の読み込みで取り直す)。
            entries = saved.filter { FileManager.default.fileExists(atPath: directory.appendingPathComponent($0.value.file).path) }
        }
    }

    // MARK: - 読む


    func bannerURL(for eventId: String?) -> URL? {
        guard let eventId, let entry = entries[eventId] else { return nil }
        return directory.appendingPathComponent(entry.file)
    }

    func pageURL(for eventId: String?) -> URL? {
        guard let eventId else { return nil }
        return URL.safeHTTP(string: entries[eventId]?.page)
    }

    // MARK: - 取り込み

    /// URL の欄に出す値。利用者が決めた URL があればそれを、無ければはじめから入れておく URL を出す。
    nonisolated static func inputURL(saved: String) -> String {
        saved.isEmpty ? defaultSourceURL : saved
    }

    /// 利用者が URL の欄で「読み込む」を押したとき。URL を覚えて、すぐに読み込む。
    func setSource(_ urlString: String) async {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard URL.safeHTTP(string: trimmed) != nil else {
            statusMessage = String(localized: L10n.Errors.bannerBadUrl)
            return
        }
        UserDefaults.standard.set(trimmed, forKey: Self.sourceKey)
        sourceURL = trimmed
        await sync(force: true)
    }

    /// アプリが前面に来たときに呼ぶ。URL が設定されていて、前回から間が空いていれば読み直す。
    func syncIfDue() async {
        await sync(force: false)
    }

    func sync(force: Bool) async {
        guard !isSyncing, let url = URL.safeHTTP(string: sourceURL) else { return }
        if !force, let last = lastSyncAt, Date().timeIntervalSince(last) < Self.autoInterval { return }
        isSyncing = true
        defer { isSyncing = false }
        if force { statusMessage = String(localized: L10n.Models.bannerLoading) }

        let remote: [String: Item]
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                statusMessage = String(localized: L10n.Errors.bannerHttp(status: http.statusCode))
                return
            }
            guard let parsed = Self.parse(data) else {
                statusMessage = String(localized: L10n.Errors.bannerBadJson)
                return
            }
            remote = parsed
        } catch {
            statusMessage = String(localized: L10n.Errors.bannerFailed(reason: error.localizedDescription))
            return
        }

        var next = entries
        var added = 0
        var failed = 0
        // JSON から消えたライブは、端末からも消す (取り込み元が「出さない」と決めた分)。
        for eventId in Array(next.keys) where remote[eventId] == nil {
            if let entry = next.removeValue(forKey: eventId) {
                try? FileManager.default.removeItem(at: directory.appendingPathComponent(entry.file))
            }
        }
        for (eventId, item) in remote.sorted(by: { $0.key < $1.key }) {
            if var current = next[eventId], current.source == item.banner {
                current.page = item.page
                next[eventId] = current
                continue
            }
            guard let imageURL = URL.safeHTTP(string: item.banner) else {
                failed += 1
                continue
            }
            do {
                let (data, response) = try await URLSession.shared.data(from: imageURL)
                if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                    failed += 1
                    continue
                }
                guard UIImage(data: data) != nil else {
                    failed += 1
                    continue
                }
                let file = Self.fileName(for: eventId, data: data)
                if let old = next[eventId], old.file != file {
                    try? FileManager.default.removeItem(at: directory.appendingPathComponent(old.file))
                }
                try data.write(to: directory.appendingPathComponent(file), options: .atomic)
                next[eventId] = Entry(file: file, source: item.banner, page: item.page)
                added += 1
            } catch {
                failed += 1
            }
            // 取り込み元のサーバに続けて投げすぎない。
            try? await Task.sleep(for: .milliseconds(50))
        }

        entries = next
        saveIndex()
        let now = Date()
        UserDefaults.standard.set(now, forKey: Self.lastSyncKey)
        lastSyncAt = now
        let total = entries.count
        statusMessage = switch (added > 0, failed > 0) {
        case (false, false): String(localized: L10n.Models.bannerDone(total: total))
        case (true, false): String(localized: L10n.Models.bannerDoneAdded(total: total, added: added))
        case (false, true): String(localized: L10n.Models.bannerDoneFailed(total: total, failed: failed))
        case (true, true): String(localized: L10n.Models.bannerDoneAddedFailed(total: total, added: added, failed: failed))
        }
    }

    /// バナーを全部消し、取り込み元の URL も外す (次から自動で読み直さない)。
    func clearAll() {
        for entry in entries.values {
            try? FileManager.default.removeItem(at: directory.appendingPathComponent(entry.file))
        }
        entries = [:]
        saveIndex()
        UserDefaults.standard.removeObject(forKey: Self.sourceKey)
        UserDefaults.standard.removeObject(forKey: Self.lastSyncKey)
        sourceURL = ""
        lastSyncAt = nil
        statusMessage = ""
    }

    // MARK: - 中身

    private func saveIndex() {
        guard let data = try? JSONEncoder().encode(entries) else { return }
        try? data.write(to: indexURL, options: .atomic)
    }

    /// `{id: "url"}` と `{id: {"banner": "url", "page": "url"}}` のどちらも読む。
    /// 読めない値の件は飛ばす (1 件の書き間違いで全部を捨てない)。
    nonisolated static func parse(_ data: Data) -> [String: Item]? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        var out: [String: Item] = [:]
        for (key, value) in object {
            if let banner = value as? String {
                let trimmed = banner.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty { out[key] = Item(banner: trimmed, page: nil) }
            } else if let dict = value as? [String: Any], let banner = dict["banner"] as? String {
                let trimmed = banner.trimmingCharacters(in: .whitespacesAndNewlines)
                let page = (dict["page"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty { out[key] = Item(banner: trimmed, page: page?.isEmpty == false ? page : nil) }
            }
        }
        return out
    }

    /// event_id のハッシュ + 画像の形式に合う拡張子。
    nonisolated static func fileName(for eventId: String, data: Data) -> String {
        let digest = SHA256.hash(data: Data(eventId.utf8)).map { String(format: "%02x", $0) }.joined()
        let isPNG = data.starts(with: [0x89, 0x50, 0x4E, 0x47])
        return "\(digest.prefix(32)).\(isPNG ? "png" : "jpg")"
    }
}
