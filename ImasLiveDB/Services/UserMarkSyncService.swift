import Foundation
import OSLog

/// 自分の記録 (参加・お気に入り・回収・所有・メモ・担当・座席・習熟度…) を、ログイン中のアカウントで
/// 同期する (`POST /me/marks/sync`)。Android と Web も同じ口を使うので、同じアカウントなら同じ記録が出る。
///
/// - 端末の DB (user_marks) が手元の正。ログインしていなければ何もしない (端末だけで動く)。
/// - 何を送るか・受けた行を書くか・時刻の形・JSON はコア (`markSync*`)。ここは通信と保存だけ。
/// - 呼ぶのは: 記録を付け外ししたあと (少し待ってまとめる)・アプリに戻ったとき・ログインしたとき・
///   バックアップから戻したとき (`resendAll`。戻した行は時刻が古く、印より前なので送られないため)。
/// - 送った印 (watermark) と読んだ位置 (cursor) はアカウントごと。別のアカウントに入ったら最初から
///   (端末の記録をそのアカウントに足す。消しはしない)。
/// - 同時には 1 本だけ走る。走っている間に頼まれたら、終わってからもう 1 周だけ回す。
/// - DB の読み書きはメインスレッドの外で (記録の多い人の初回でも画面を止めない)。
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
    private var loop: Task<Void, Never>?
    private var again = false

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

    /// 端末の行を全部送り直す (バックアップから戻したあと)。
    func resendAll() {
        defaults.removeObject(forKey: watermarkKey)
        scheduleSync()
    }

    /// すぐ同期する (アプリに戻ったとき・ログインしたとき)。走っている途中なら、それが終わってからもう 1 周。
    func syncNow() async {
        if let loop {
            again = true
            await loop.value
            return
        }
        let task = Task {
            repeat {
                again = false
                await run()
            } while again
        }
        loop = task
        await task.value
        loop = nil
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
            // 設定を同期に載せる前から「配信参加も回収に含める」をオンにしていた端末の分。
            if defaults.bool(forKey: AppDatabase.collectionIncludeStreamKey) {
                try db.saveCollectionIncludeStreamMark(true, onlyIfAbsent: true)
            }
            // 送る: 前回の印より後の行 (多ければ 500 行ずつ)。受け取るのは応答と一緒に、
            // 多ければ page で続きを読む。送り残しがあれば読み終えてからもう 1 周。
            var watermark = defaults.string(forKey: watermarkKey)
            var since = defaults.object(forKey: cursorKey) as? Int64
            var morePush = true
            outer: while morePush {
                let mark = watermark
                let (rows, plan) = try await Task.detached {
                    let rows = try db.allUserMarks().map(\.backupRecord)
                    return (rows, markSyncRowsToPush(rows: rows, watermark: mark))
                }.value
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
                    let marks = res.marks
                    applied += try await Task.detached { try db.applySyncedUserMarks(marks) }.value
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
            // ほかの端末で変えた「配信参加も回収に含める」を、この端末の設定に写す。
            if let on = try? db.collectionIncludeStreamMarkValue(),
               on != defaults.bool(forKey: AppDatabase.collectionIncludeStreamKey) {
                defaults.set(on, forKey: AppDatabase.collectionIncludeStreamKey)
            }
            UserMarkService.shared.reloadAfterExternalWrite()
        }
    }
}
