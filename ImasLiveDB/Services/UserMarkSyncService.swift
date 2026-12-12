import Foundation
import OSLog

/// 自分の記録 (参加・お気に入り・回収・所有・メモ・担当・座席・習熟度…) を、ログイン中のアカウントで
/// 同期する (`POST /me/marks/sync`)。Android と Web も同じ口を使うので、同じアカウントなら同じ記録が出る。
///
/// - 端末の DB (user_marks) が手元の正。ログインしていなければ何もしない (端末だけで動く)。
/// - 何を送るか・受けた行を書くか・時刻の形・JSON はコア (`markSync*`)。ここは通信と保存だけ。
/// - 呼ぶのは: 記録を付け外ししたあと (少し待ってまとめる)・アプリに戻ったとき・ログインしたとき。
/// - 送った印 (watermark) と読んだ位置 (cursor) はアカウントごと。別のアカウントに入ったら最初から
///   (端末の記録をそのアカウントに足す。消しはしない)。
/// - 収支は端末だけに置く方針なので、user_marks 以外は送らない。
@MainActor
final class UserMarkSyncService {
    static let shared = UserMarkSyncService()

    private let logger = Logger(subsystem: "com.fugaif.ImasLiveDB", category: "mark_sync")
    private let defaults = UserDefaults.standard
    private let accountKey = "mark_sync.account"
    private let cursorKey = "mark_sync.cursor"
    private let watermarkKey = "mark_sync.watermark"
    private var pending: Task<Void, Never>?
    private var running: Task<Void, Never>?

    private init() {}

    /// 記録を書き換えたあとに呼ぶ。続けて押しても 3 秒待って 1 回にまとめる。
    func scheduleSync() {
        pending?.cancel()
        pending = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            await self?.syncNow()
        }
    }

    /// すぐ同期する (アプリに戻ったとき・ログインしたとき)。走っている途中なら、それが終わってからもう 1 回。
    func syncNow() async {
        if let running {
            await running.value
        }
        let task = Task { await self.run() }
        running = task
        await task.value
        running = nil
    }

    private func run() async {
        let auth = AuthService.shared
        guard auth.isSignedIn, let account = auth.userId else { return }
        if defaults.string(forKey: accountKey) != account {
            defaults.set(account, forKey: accountKey)
            defaults.removeObject(forKey: cursorKey)
            defaults.removeObject(forKey: watermarkKey)
        }
        let db = AppDatabase.shared
        var applied = 0
        do {
            // 送る: 前回の印より後に書き換わった行 (多ければ 500 行ずつ)。受け取るのは応答と一緒に、
            // 多ければ page で続きを読む。送り残しがあれば読み終えてからもう 1 周。
            var watermark = defaults.string(forKey: watermarkKey)
            var since = defaults.object(forKey: cursorKey) as? Int64
            var morePush = true
            outer: while morePush {
                let rows = try db.allUserMarks().map(\.backupRecord)
                let plan = markSyncRowsToPush(rows: rows, watermark: watermark)
                morePush = plan.more
                var page: String?
                var changes = plan.indices.map { rows[Int($0)] }
                repeat {
                    let body = markSyncRequestJson(changes: changes, since: since, page: page)
                    let data = try await APIClient.shared.requestKeepingRejection(
                        "POST", path: "/me/marks/sync", queryItems: nil, jsonBody: body, authorized: true)
                    guard let res = markSyncParseResponse(json: String(decoding: data, as: UTF8.self)) else { break outer }
                    if !changes.isEmpty {
                        watermark = plan.watermark
                        defaults.set(watermark, forKey: watermarkKey)
                        changes = []
                    }
                    applied += try db.applySyncedUserMarks(res.marks)
                    page = res.next
                    if page == nil, let cursor = res.cursor {
                        since = cursor
                        defaults.set(cursor, forKey: cursorKey)
                    }
                } while page != nil
            }
        } catch {
            // 通信できない・ログインが切れた等。端末の記録はそのまま、次の機会にもう一度。
            logger.info("mark sync skipped: \(error.localizedDescription)")
        }
        if applied > 0 {
            logger.info("mark sync applied \(applied) rows")
            UserMarkService.shared.reloadAfterExternalWrite()
        }
    }
}
