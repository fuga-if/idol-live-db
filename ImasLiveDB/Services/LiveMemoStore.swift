import Foundation
import os

/// ライブ中のセトリのメモを端末に保存する (公演ごとに 1 つの JSON)。
///
/// 押すたびに書く。電波の無い会場でも書けるよう、サーバには何も送らない
/// (送るのは確認画面の「まとめて反映する」だけ)。反映できたら消す。
/// 置き場は Application Support/live_memo/ (iCloud バックアップの対象。機種変更でも消えない)。
enum LiveMemoStore {
    private struct Document: Codable {
        var showId: String
        var entries: [Entry]
        var updatedAt: Date
    }

    private struct Entry: Codable {
        var kind: String
        var songId: String?
        /// 補足 (後から足した項目。古いメモには無い)。
        var note: String?
        /// 決めた歌った人 (無ければ元の歌唱メンバー)。
        var singerIds: [String]?
    }

    private static var directory: URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("live_memo", isDirectory: true)
    }

    private static func url(showId: String) -> URL? {
        // 公演 id には `/` や記号が入りうるので、ファイル名に使える字だけにする。
        let name = showId.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? showId
        return directory?.appendingPathComponent("\(name).json")
    }

    static func exists(showId: String) -> Bool {
        guard let url = url(showId: showId) else { return false }
        return FileManager.default.fileExists(atPath: url.path)
    }

    static func load(showId: String) -> [LiveMemoEntry] {
        guard let url = url(showId: showId), let data = try? Data(contentsOf: url) else { return [] }
        do {
            return try JSONDecoder().decode(Document.self, from: data).entries.compactMap { entry in
                kind(entry.kind).map {
                    LiveMemoEntry(kind: $0, songId: entry.songId, note: entry.note, singerIds: entry.singerIds)
                }
            }
        } catch {
            Logger.database.error("live_memo_load_failed: \(error.localizedDescription)")
            return []
        }
    }

    static func save(showId: String, entries: [LiveMemoEntry]) throws {
        guard let directory, let url = url(showId: showId) else { return }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let document = Document(
            showId: showId,
            entries: entries.map { Entry(kind: raw($0.kind), songId: $0.songId, note: $0.note, singerIds: $0.singerIds) },
            updatedAt: Date())
        try JSONEncoder().encode(document).write(to: url, options: .atomic)
    }

    static func delete(showId: String) {
        guard let url = url(showId: showId) else { return }
        try? FileManager.default.removeItem(at: url)
    }

    private static func raw(_ kind: LiveMemoEntryKind) -> String {
        switch kind {
        case .song: "song"
        case .mc: "mc"
        case .encore: "encore"
        case .announcement: "announcement"
        case .costumeChange: "costume_change"
        }
    }

    private static func kind(_ raw: String) -> LiveMemoEntryKind? {
        switch raw {
        case "song": .song
        case "mc": .mc
        case "encore": .encore
        case "announcement": .announcement
        case "costume_change": .costumeChange
        default: nil
        }
    }
}
