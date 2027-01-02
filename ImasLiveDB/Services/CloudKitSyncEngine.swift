import Foundation
import CloudKit
import Observation
import OSLog
import UIKit

private let logger = Logger(subsystem: "com.fugaif.ImasLiveDB", category: "CloudKitSync")

extension Notification.Name {
    /// CloudKit の差分取り込みが完了し、ローカルのマスタ DB (master.sqlite) が実際に変わった。
    /// 共有コア (imas-core) のスナップショット再ロードなど「ローカルマスタ由来のキャッシュ」の
    /// 無効化フックとして使う。発行はこのエンジンのみ (0 件同期では発行しない)。
    /// なお sync を通らないローカル編集 (モデレーター .applied 経路等) の無効化は、この通知では
    /// なく `SnapshotInvalidating*Writing` デコレータ (CoreSnapshotManager.swift) が担う。
    static let masterDataDidSync = Notification.Name("masterDataDidSync")
}

/// CloudKitとローカルGRDB間の同期を管理
@Observable
final class CloudKitSyncEngine: @unchecked Sendable {

    // MARK: - Types

    enum SyncState: Sendable, Equatable {
        case idle
        case syncing(String)
        case completed(Date)
        case error(String)

        var description: String {
            switch self {
            case .idle:
                return String(localized: L10n.Models.syncIdle)
            case .syncing(let type):
                return String(localized: L10n.Models.syncRunning(name: type))
            case .completed(let date):
                let formatter = DateFormatter()
                formatter.locale = DisplayLocale.current.formattingLocale
                formatter.dateStyle = .short
                formatter.timeStyle = .short
                return String(localized: L10n.Models.syncLast(date: formatter.string(from: date)))
            case .error(let message):
                return String(localized: L10n.Errors.generic(reason: message))
            }
        }

        /// 全件再同期が必要なことを示すエラー状態
        static let requiresFullResync = SyncState.error(String(localized: L10n.Models.syncFullResyncNeeded))
    }

    // MARK: - Properties

    var state: SyncState = .idle

    /// 同期中の進捗 (0..1)。現在のステップ位置 / 全ステップ数。syncing 以外では nil。
    var syncProgress: Double? {
        guard case .syncing(let name) = state,
              let idx = syncSteps.firstIndex(where: { $0.displayName == name }) else { return nil }
        return Double(idx + 1) / Double(syncSteps.count)
    }

    /// 同期中か。
    var isSyncing: Bool {
        if case .syncing = state { return true }
        return false
    }

    /// 直近の同期サマリ (UI 診断用)。差分同期で何件取れたかを各 recordType 単位で記録。
    var lastSyncSummary: SyncSummary?

    struct SyncSummary: Sendable, Equatable {
        let modifiedSince: Date?
        let fetchedByType: [String: Int]
        let totalFetched: Int
        let completedAt: Date

        var modifiedSinceLabel: String {
            modifiedSince?.ISO8601Format() ?? "(full sync)"
        }
    }

    private static let maxRetries = 3

    /// 同期の再入防止 (フォアグラウンド復帰トリガと起動 sync が重ならないように)。
    /// OSAllocatedUnfairLock でcheck-and-setをatomicにし、複数の同期起点 (起動時 /
    /// フォアグラウンド復帰 / 手動更新) がほぼ同時に呼ばれても二重同期にならないようにする
    /// (非アトミックなBoolだと両方が `running == false` を見て通過しうる)。
    /// クラス自体はMainActor隔離しない(重いGRDB書き込みをメインに載せないため)ので、
    /// ロックはグローバルActor分離とは独立した単純な排他制御として使う。
    private let runningLock = OSAllocatedUnfairLock(initialState: false)

    /// 再入防止の atomic な取得。既に走っていれば false (この呼び出しはスキップすべき)。
    private func beginRunningIfIdle() -> Bool {
        runningLock.withLock { running in
            if running { return false }
            running = true
            return true
        }
    }

    private func endRunning() {
        runningLock.withLock { running in running = false }
    }

    // フルsyncの途中再開用。中断 (バックグラウンド suspend 等) されても、
    // 完了済みステップを覚えておき、次回は残りのステップだけ取得する。
    private let pendingFullStartKey = "sync_pending_full_start"   // Double (epoch秒)
    private let pendingFullDoneKey = "sync_pending_full_done"     // [String] recordType

    /// フルsyncが途中 (未完了) で保留されているか。
    var hasPendingFullSync: Bool {
        UserDefaults.standard.object(forKey: pendingFullStartKey) != nil
    }

    /// 同期順序 (外部キー依存関係を考慮)。
    ///
    /// 並びはコア (imas-core `domain/sync_planning.rs` の `STEPS_IN_FK_ORDER`) が持つ。
    /// ここに写しを置くと、片方だけステップを足したときに静かにずれる
    /// (順序が崩れると、親未着の子行が FK 違反で 1 件ずつ捨てられ、次のフル同期まで
    /// 復活しない)。空を渡すと全ステップが FK 依存順で返る。
    private let syncSteps: [SyncStep] = syncStepsInOrder(availableRecordTypes: [])
    // MARK: - Public Methods

    /// フルSync — 全データをダウンロード（初回 or 強制リフレッシュ）
    func performFullSync(database: AppDatabase) async {
        let bgTask = await UIApplication.shared.beginBackgroundTask(withName: "cloudkit_full_sync")
        defer {
            Task { @MainActor in
                UIApplication.shared.endBackgroundTask(bgTask)
            }
        }
        // 人が頼んだ全データ同期は、続き位置を使わず全部の型を epoch から取り直す (最後の手段)。
        await performSync(database: database, modifiedSince: nil, forceEpoch: true)
    }

    /// 差分Sync — 前回同期以降の変更のみ
    ///
    /// 引っ張って更新 (`.refreshable`) から呼ばれる。SwiftUI は引っ張りの task を画面の作り直しなどで
    /// 取り消すことがあり、そのまま CloudKit の問い合わせに取り消しが伝わると、最初の型 (ブランド) で
    /// 「ブランドの同期に失敗」と出ていた (2026-12-11、Pデスク)。同期は呼び手の取り消しと切り離して最後まで走らせる。
    func performIncrementalSync(database: AppDatabase) async {
        await Task { await self.runIncrementalSync(database: database) }.value
    }

    private func runIncrementalSync(database: AppDatabase) async {
        let bgTask = await UIApplication.shared.beginBackgroundTask(withName: "cloudkit_incremental_sync")
        defer {
            Task { @MainActor in
                UIApplication.shared.endBackgroundTask(bgTask)
            }
        }
        do {
            let lastSync = try database.lastSyncDate()
            await performSync(database: database, modifiedSince: lastSync)
        } catch {
            logger.error("lastSyncDate取得失敗: \(error.localizedDescription)")
            await MainActor.run {
                state = .requiresFullResync
            }
        }
    }

    /// このプロセスで最後に同期を取り切った時刻 (前面復帰の間引き用)。
    /// 起動直後は nil なので、起動時の同期は必ず走る。
    private let lastCompletedLock = OSAllocatedUnfairLock<Date?>(initialState: nil)

    /// 前面に戻ったときの Sync。直近に取り切っていれば何もしない。
    ///
    /// 差分同期は変更が 0 件でもレコードタイプの数だけ CloudKit に問い合わせるので、
    /// 復帰のたびに走らせない。走らせるかどうかの規則はコア (`sync_planning::foreground_resync_due`)。
    /// 手動更新 (`performIncrementalSync` / `performFullSync`) はここを通らない。
    func performForegroundSync(database: AppDatabase) async {
        let last = lastCompletedLock.withLock { $0 }
        let due = syncForegroundResyncDue(
            hasPendingFullSync: hasPendingFullSync,
            lastCompletedEpoch: last?.timeIntervalSince1970,
            nowEpoch: Date().timeIntervalSince1970
        )
        guard due else {
            logger.info("[Sync] foreground → skip (recently completed)")
            return
        }
        await performStartupSync(database: database)
    }

    /// アプリ起動時 Sync。 lastFullSyncDate が 24 時間以上前 (or 未設定) なら fullSync、
    /// それ以外は incremental。 差分が大きいテーブル (SongArtist ~20k) で incremental の取りこぼし
    /// が起きないよう、 1 日 1 回は必ず全件取り直す。
    func performStartupSync(database: AppDatabase) async {
        let bgTask = await UIApplication.shared.beginBackgroundTask(withName: "cloudkit_startup_sync")
        defer {
            Task { @MainActor in
                UIApplication.shared.endBackgroundTask(bgTask)
            }
        }
        let shouldFull: Bool
        if hasPendingFullSync {
            // 前回のフルsyncが途中で中断されている → 残りを再開 (フル扱い)。
            shouldFull = true
        } else if let last = (try? database.lastFullSyncDate()) ?? nil {
            shouldFull = Date().timeIntervalSince(last) > 24 * 3600
        } else {
            shouldFull = true
        }
        if shouldFull {
            logger.info("[Sync] startup → full (last full sync stale or absent)")
            await performSync(database: database, modifiedSince: nil)
            try? database.updateLastFullSyncDate(Date())
        } else {
            logger.info("[Sync] startup → incremental")
            do {
                let lastSync = try database.lastSyncDate()
                await performSync(database: database, modifiedSince: lastSync, useManifest: true)
            } catch {
                logger.error("lastSyncDate取得失敗: \(error.localizedDescription)")
                await MainActor.run { state = .requiresFullResync }
            }
        }
    }


    // MARK: - Private

    /// - Parameter useManifest: 目録 (Worker `GET /sync/manifest`) を先に読み、動いていない型の
    ///   問い合わせを省くか。自動の同期 (起動時・前面復帰) だけ true にする。目録はエッジで
    ///   60 秒共有されるので、手動更新や自分の編集の直後に使うと「今入れた変更」がまだ
    ///   載っておらず、取りに行かないことがある。そちらは従来どおり全部の型を問い合わせる。
    /// - Parameter forceEpoch: フル同期で、型ごとの続き位置を無視して全部 epoch から取るか。
    private func performSync(
        database: AppDatabase, modifiedSince: Date?, useManifest: Bool = false, forceEpoch: Bool = false
    ) async {
        // 再入防止 (atomic): MainActor で check-and-set し、既に走っていればスキップ。
        // 重い DB 書き込み (GRDB DatabaseQueue の blocking write) を MainActor に載せないため、
        // ガードだけ MainActor に隔離し、本体は非隔離のまま実行する。
        guard beginRunningIfIdle() else {
            logger.info("[Sync] skip: already running")
            return
        }
        await performSyncBody(
            database: database, modifiedSince: modifiedSince, useManifest: useManifest, forceEpoch: forceEpoch
        )
        endRunning()
    }

    /// performSync の本体。再入ガード取得後にのみ呼ばれる。内部の早期 return はここから返り、
    /// 呼び出し元 performSync が確実に endRunning() を実行する (ガードのリークを防ぐ)。
    private func performSyncBody(
        database: AppDatabase, modifiedSince: Date?, useManifest: Bool, forceEpoch: Bool
    ) async {
        // iCloudアカウント確認
        do {
            let status = try await CloudKitService.shared.accountStatus()
            guard status == .available else {
                await MainActor.run {
                    state = .error(String(localized: L10n.Errors.syncIcloudUnavailable))
                }
                return
            }
        } catch {
            await MainActor.run {
                state = .error(String(localized: L10n.Errors.syncIcloudStatus(reason: error.localizedDescription)))
            }
            return
        }

        let syncStartDate = Date()
        let isFullSync = (modifiedSince == nil)

        // フルsyncは途中再開対応: 中断 (バックグラウンド suspend 等) されても、
        // 開始時刻と完了ステップを永続化しておき、再開時は残りステップだけ取得する。
        let ud = UserDefaults.standard
        let effectiveStart: Date
        var doneSteps: Set<String> = []
        if isFullSync {
            if let saved = ud.object(forKey: pendingFullStartKey) as? Double {
                effectiveStart = Date(timeIntervalSince1970: saved)
                doneSteps = Set(ud.stringArray(forKey: pendingFullDoneKey) ?? [])
                logger.info("[Sync] full RESUME: \(doneSteps.count)/\(self.syncSteps.count) steps already done")
            } else {
                effectiveStart = syncStartDate
                ud.set(syncStartDate.timeIntervalSince1970, forKey: pendingFullStartKey)
                ud.set([String](), forKey: pendingFullDoneKey)
                logger.info("[Sync] full start (modifiedSince=nil)")
            }
        } else {
            effectiveStart = syncStartDate
            logger.info("[Sync] incremental start: modifiedSince=\(modifiedSince!.ISO8601Format())")
        }

        // 目録で「前回の同期以降、何も動いていない」と分かった型は問い合わせない。
        // 何を省くか・完了時に何を last_sync にするかはコア (`sync_planning::manifest_plan`)。
        // 目録が取れない・読めない・古いときは何も省かず、従来どおり全部問い合わせる。
        var skipTypes: Set<String> = []
        var manifestLastSync: Date?
        if useManifest, let since = modifiedSince, let manifestJson = await fetchSyncManifest() {
            let recordTypes = syncSteps.map(\.recordType)
            let plan = syncManifestPlan(
                manifestJson: manifestJson,
                recordTypes: recordTypes,
                checkpointedRecordTypes: recordTypes.filter { ud.object(forKey: "sync_ckpt_\($0)") != nil },
                modifiedSinceEpoch: since.timeIntervalSince1970,
                nowEpoch: syncStartDate.timeIntervalSince1970
            )
            skipTypes = Set(plan.skipRecordTypes)
            manifestLastSync = plan.lastSyncEpochToSave.map { Date(timeIntervalSince1970: $0) }
            logger.info("[Sync] manifest usable=\(plan.usable), skip \(skipTypes.count)/\(recordTypes.count) types")
        }

        // フル同期: 各型をどこから取るかはコア (`sync_planning::full_step_plans`)。
        // 単一 PK の型は孤児掃除のため毎回 epoch から。複合 PK の型 (行数の大半) は、
        // サーバ時刻で持つ続き位置から取り、目録で動いていないと分かれば問い合わせも省く。
        var fullPlans: [String: SyncFullStepPlan] = [:]
        var typeCursors: [String: SyncTypeCursor] = [:]
        if isFullSync {
            let recordTypes = syncSteps.map(\.recordType)
            if !forceEpoch {
                typeCursors = (try? database.syncTypeCursors(recordTypes: recordTypes)) ?? [:]
            }
            // 目録とダイジェストを読むのは、続き位置から取れる型があるときだけ
            // (無ければ省ける型も無い)。
            let hasCursor = typeCursors.values.contains { $0.cursorEpoch != nil }
            let manifestJson = hasCursor ? await fetchSyncManifest() : nil
            // 単一 PK の型は、手元の ID 一覧がサーバ (日次の CloudKit 書き出し) の ID 一覧と
            // 一致したものだけ、全件取得 (孤児掃除) を省く。一致の判定はコア。
            var verified: [String] = []
            if hasCursor, let digestsJson = await fetchText(from: syncDigestUrl()),
               let local = try? database.syncLocalDigests() {
                verified = syncVerifiedTypes(digestsJson: digestsJson, local: local)
            }
            let plans = syncFullStepPlans(
                recordTypes: recordTypes,
                cursors: Array(typeCursors.values),
                verifiedRecordTypes: verified,
                manifestJson: manifestJson,
                nowEpoch: syncStartDate.timeIntervalSince1970
            )
            fullPlans = Dictionary(uniqueKeysWithValues: plans.map { ($0.recordType, $0) })
            let resumed = plans.filter { !$0.startedFromEpoch }.count
            let skipped = plans.filter(\.skip).count
            logger.info("[Sync] full plan: \(resumed) types from cursor (\(skipped) skipped), \(plans.count - resumed) from epoch")
        }

        var totalFetched = 0
        var fetchedByType: [String: Int] = [:]
        // 2026-09-06 に廃止した SongCall の途中再開キーが残っている端末がある。一度だけ捨てる。
        ud.removeObject(forKey: "sync_ckpt_SongCall")
        for step in syncSteps {
            // フルsync再開: 完了済みステップはスキップ。
            if isFullSync && doneSteps.contains(step.recordType) { continue }
            if skipTypes.contains(step.recordType) { continue }
            await MainActor.run {
                state = .syncing(step.displayName)
            }

            let ckptKey = "sync_ckpt_\(step.recordType)"
            // そのチェックポイントが「epoch からの全件取得」の途中のものか。再開して取り切ったら
            // epoch からの完走として数える (印が無いと、中断のたびに毎日 epoch からやり直す)。
            let ckptFromEpochKey = "sync_ckpt_epoch_\(step.recordType)"
            let fullPlan = fullPlans[step.recordType]
            let hasCheckpoint = ud.object(forKey: ckptKey) != nil
            if let fullPlan, fullPlan.skip, !hasCheckpoint {
                // 続き位置より後に何も動いていない → 問い合わせずに完了扱い。
                doneSteps.insert(step.recordType)
                ud.set(Array(doneSteps), forKey: pendingFullDoneKey)
                continue
            }
            do {
                // ステップ内チャンクループ: バッチ毎に upsert + チェックポイント保存。
                // 巨大ステップ (SongArtist ~20k 等) が途中中断されても、保存した modifiedAt
                // から再開できる (= 全件取り直さない)。
                // このステップを epoch から全件取得するか (= フルsync かつ checkpoint 途中再開でない)。
                // orphan 掃除は「完走した全件パス」でのみ安全に行える (途中再開だと seen が不完全)。
                let stepStartedFromEpoch = isFullSync && !hasCheckpoint && (fullPlan?.startedFromEpoch ?? true)
                if stepStartedFromEpoch { ud.set(true, forKey: ckptFromEpochKey) }
                let coversFromEpoch = stepStartedFromEpoch || (hasCheckpoint && ud.bool(forKey: ckptFromEpochKey))
                var start = (ud.object(forKey: ckptKey) as? Double).map { Date(timeIntervalSince1970: $0) }
                    ?? fullPlan.map { Date(timeIntervalSince1970: $0.startEpoch) }
                    ?? modifiedSince ?? Date(timeIntervalSince1970: 0)
                // このステップ全体で見た最大 modifiedAt (続き位置の更新用)。
                var maxDateInStep: Date?
                var seen = Set<String>()
                // 現在のクエリ (modifiedAt > start) を cursor で読み切るためのカーソル。
                var cursor: CKQueryOperation.Cursor?
                // 「今の start で張り直したクエリ」で見た新規件数と最大 modifiedAt。
                // cursor を跨いで累積し、クエリを読み切った時点で判定する。
                var addedSinceRestart = 0
                var maxDateSinceRestart: Date?
                while true {
                    let (records, nextCursor) = try await fetchChunkWithRetry(
                        type: step.recordType, after: start, continuing: cursor
                    )

                    let before = seen.count
                    for r in records { seen.insert(r.recordID.recordName) }
                    addedSinceRestart += seen.count - before

                    if !records.isEmpty {
                        // deletedAt フィールドで生存/削除を分割
                        let deleted = records.filter { CKRecordMapper.deletedAt(from: $0) != nil }
                        let alive = records.filter { CKRecordMapper.deletedAt(from: $0) == nil }
                        if !alive.isEmpty {
                            try upsertRecords(alive, type: step.recordType, database: database)
                        }
                        // 削除伝搬は soft delete (deletedAt) 経由のみ。
                        if !deleted.isEmpty {
                            let ids = deleted.map { $0.recordID.recordName }
                            try database.deleteRecords(recordType: step.recordType, ids: ids)
                        }
                        totalFetched += records.count
                        fetchedByType[step.recordType, default: 0] += records.count

                        if let maxDate = records.compactMap({ $0["modifiedAt"] as? Date }).max() {
                            maxDateSinceRestart = max(maxDateSinceRestart ?? maxDate, maxDate)
                            maxDateInStep = max(maxDateInStep ?? maxDate, maxDate)
                            ud.set(maxDate.timeIntervalSince1970, forKey: ckptKey)   // 途中チェックポイント
                        }
                    }

                    if let nextCursor {
                        // クエリにまだ続きがある → 同じ cursor で読み切る。
                        // (単一 modifiedAt がチャンク超でも取りこぼさない。start 張り直しでは
                        //  同じ先頭チャンクを再取得して新規ゼロで打ち切られ欠落するのを防ぐ。)
                        cursor = nextCursor
                        continue
                    }

                    // このクエリ (modifiedAt > start) を完全に読み切った。
                    guard let maxDate = maxDateSinceRestart else { break }  // 1件も取れなかった = 完了
                    if addedSinceRestart == 0 { break }                    // 張り直しても新規ゼロ = 全件取得済み
                    // 境界 (同一 modifiedAt) を取りこぼさないよう -1ms して再クエリ。重複は seen で dedup。
                    cursor = nil
                    start = maxDate.addingTimeInterval(-0.001)
                    addedSinceRestart = 0
                    maxDateSinceRestart = nil
                }

                // フル再取得 (epoch から全件) を完走したステップに限り、CloudKit 側で
                // tombstone 無しに物理削除されたレコードをローカルからも掃除する (safety net)。
                // deleteOrphans は単一 PK ("id") テーブルのみ・validIds 空なら no-op。seen には
                // alive/deleted 双方の recordName が入っており、deleted は別途物理削除済みなので
                // valid 扱いでも害はない。掃除対象は「CloudKit から消えたのにローカルに残る」孤児のみ。
                if stepStartedFromEpoch {
                    do {
                        try database.deleteOrphans(recordType: step.recordType, validIds: seen)
                    } catch {
                        logger.error("[Sync] deleteOrphans(\(step.recordType)) failed: \(error.localizedDescription)")
                    }
                }

                // ステップ完了: チェックポイント削除 + (フルsync) 完了ステップを記録。
                // チェックポイントから再開した場合、中断前に見た分は maxDateInStep に入っていない
                // ので、チェックポイント自身 (= 中断前に取り込んだ最大 modifiedAt) も足す。
                let checkpointDate = (ud.object(forKey: ckptKey) as? Double).map { Date(timeIntervalSince1970: $0) }
                ud.removeObject(forKey: ckptKey)
                ud.removeObject(forKey: ckptFromEpochKey)
                if isFullSync {
                    // 続き位置を進めるのはフル同期だけ (差分の起点は端末の時計で、取りこぼしが
                    // ありうる。その先まで進めると取りに行かなくなる)。
                    let seen = [maxDateInStep, checkpointDate].compactMap { $0 }.max()
                    let previous = typeCursors[step.recordType]
                    let cursor = syncNextTypeCursor(
                        previousEpoch: previous?.cursorEpoch,
                        maxSeenEpoch: seen?.timeIntervalSince1970
                    )
                    try? database.saveSyncTypeCursor(
                        recordType: step.recordType,
                        cursorEpoch: cursor,
                        lastEpochPassEpoch: coversFromEpoch
                            ? Date().timeIntervalSince1970 : previous?.lastEpochPassEpoch
                    )
                    doneSteps.insert(step.recordType)
                    ud.set(Array(doneSteps), forKey: pendingFullDoneKey)
                }
            } catch where Self.isCancellation(error) {
                // 取り消し (アプリが裏に回った等) は失敗ではない。続き位置は保存済みなので次の同期で続きから。
                logger.info("[Sync] cancelled at \(step.recordType)")
                await MainActor.run { state = .idle }
                return
            } catch let ckError as CKError {
                switch ckError.code {
                case .unknownItem:
                    // レコードタイプ未作成 → スキップ
                    continue
                case .invalidArguments:
                    // "Field '...' is not queryable" 等、スキーマ側のインデックス未設定
                    let msg = ckError.localizedDescription
                    let isIndexError = msg.contains("not queryable") || msg.contains("not sortable")
                    if isIndexError {
                        logger.error("[Sync] CloudKit スキーマ未設定 (\(step.recordType)): \(msg)")
                        await MainActor.run {
                            state = .error(
                                String(localized: L10n.Errors.syncSchema(type: step.recordType))
                            )
                        }
                    } else {
                        await MainActor.run {
                            state = .error(String(localized: L10n.Errors.syncStepFailed(name: step.displayName, reason: msg)))
                        }
                    }
                    return
                default:
                    await MainActor.run {
                        state = .error(String(localized: L10n.Errors.syncStepFailed(name: step.displayName, reason: ckError.localizedDescription)))
                    }
                    return
                }
            } catch {
                AppAnalytics.event("sync_error")
                await MainActor.run {
                    state = .error(String(localized: L10n.Errors.syncStepFailed(name: step.displayName, reason: error.localizedDescription)))
                }
                return
            }
        }

        // メタデータ更新。フルsyncは「開始時刻 (再開なら元の開始時刻)」を lastSync にして、
        // 長時間同期の最中に変わったレコードを次回の差分syncで拾えるようにする。
        // 目録を使った差分は、目録が確かに見ていた時点までしか進めない (コアが決めた値)。
        let lastSyncToSave = isFullSync ? effectiveStart : (manifestLastSync ?? syncStartDate)
        do {
            try database.updateLastSyncDate(lastSyncToSave)
        } catch {
            await MainActor.run {
                state = .error(String(localized: L10n.Errors.syncSaveDate(reason: error.localizedDescription)))
            }
            return
        }

        // フルsync完了: 途中再開用の保留状態をクリア。
        if isFullSync {
            ud.removeObject(forKey: pendingFullStartKey)
            ud.removeObject(forKey: pendingFullDoneKey)
        }

        lastCompletedLock.withLock { $0 = Date() }

        logger.info("[Sync] complete: total fetched=\(totalFetched), lastSync→\(lastSyncToSave.ISO8601Format())")

        let summary = SyncSummary(
            modifiedSince: modifiedSince,
            fetchedByType: fetchedByType,
            totalFetched: totalFetched,
            completedAt: Date()
        )
        await MainActor.run {
            lastSyncSummary = summary
            state = .completed(syncStartDate)
        }

        // マスタが実際に変わった時だけ、共有コア (imas-core) のスナップショット再ロード等を促す。
        // 0 件の差分 sync (フォアグラウンド復帰のたびに走る) で毎回 DB 全読みが走るのを避ける。
        // エラー中断時は発行しない: 取り込み済みの断片はあり得るが、次に成功した sync が拾い直す。
        if totalFetched > 0 {
            NotificationCenter.default.post(name: .masterDataDidSync, object: nil)
        }
    }

    /// 同期の目録 (型ごとの最新 modifiedAt) の本文を取る。取れなければ nil。
    ///
    /// 誰が呼んでも同じ値なので、ログインの有無に関わらず認証ヘッダを付けない。
    /// 待つのは短く切る: 目録は往復を省くためのもので、遅いなら無いものとして進めた方が速い。
    private func fetchSyncManifest() async -> String? {
        await fetchText(from: APIEndpoints.baseURL.appendingPathComponent("sync/manifest").absoluteString)
    }

    /// 同期の補助情報 (目録・ダイジェスト) の本文を取る。取れなければ nil。
    /// 認証ヘッダは付けない。待つのは短く切る (無ければ従来どおり全部取りに行くだけ)。
    private func fetchText(from urlString: String) async -> String? {
        guard let url = URL(string: urlString) else { return nil }
        var request = URLRequest(url: url)
        request.timeoutInterval = 4
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            return String(data: data, encoding: .utf8)
        } catch {
            logger.info("[Sync] \(url.lastPathComponent) unavailable: \(error.localizedDescription)")
            return nil
        }
    }

    /// リトライ付きチャンク fetch (modifiedAt > after を最大数ページ分)。途中再開ループで使う。
    /// `continuing` に前回 cursor を渡すと同じクエリの続きを取得する (単一 modifiedAt がチャンク超でも
    /// 取りこぼさない)。戻り cursor が非 nil ならまだ続きがある。
    /// 取り消されただけか (Swift の取り消し・CloudKit の取り消し・URL の取り消し)。
    static func isCancellation(_ error: Error) -> Bool {
        if error is CancellationError { return true }
        if let ck = error as? CKError, ck.code == .operationCancelled { return true }
        if let url = error as? URLError, url.code == .cancelled { return true }
        return false
    }

    private func fetchChunkWithRetry(
        type: String,
        after startDate: Date,
        continuing cursor: CKQueryOperation.Cursor? = nil
    ) async throws -> (records: [CKRecord], cursor: CKQueryOperation.Cursor?) {
        var lastError: Error?
        for attempt in 0..<Self.maxRetries {
            do {
                return try await CloudKitService.shared.fetchChunk(type: type, after: startDate, continuing: cursor)
            } catch let ckError as CKError {
                switch ckError.code {
                case .networkUnavailable, .networkFailure, .serviceUnavailable, .zoneBusy, .requestRateLimited:
                    lastError = ckError
                    let retryAfter = ckError.retryAfterSeconds ?? Double(2 << attempt)
                    logger.warning("[Sync] \(type) chunk attempt \(attempt + 1) failed (\(ckError.code.rawValue)), retry after \(retryAfter)s")
                    try await Task.sleep(nanoseconds: UInt64(retryAfter * 1_000_000_000))
                default:
                    throw ckError
                }
            }
        }
        throw lastError!
    }

    /// CKRecordをモデルに変換してDBにupsert。無効レコードはcompactMapでスキップ。
    private func upsertRecords(_ records: [CKRecord], type: String, database: AppDatabase) throws {
        func mapped<T>(_ transform: (CKRecord) -> T?) -> [T] {
            records.compactMap { record in
                let result = transform(record)
                if result == nil {
                    logger.warning("ckrecord_invalid type=\(type) recordName=\(record.recordID.recordName)")
                }
                return result
            }
        }
        switch type {
        case "Brand":
            try database.upsertBrands(mapped(CKRecordMapper.brand))
        case "Idol":
            try database.upsertIdols(mapped(CKRecordMapper.idol))
        case "IdolFacet":
            try database.upsertIdolFacets(mapped(CKRecordMapper.idolFacet))
        case "IdolHairstyle":
            try database.upsertIdolHairstyles(mapped(CKRecordMapper.idolHairstyle))
        case "CastMember":
            // Cast テーブル廃止: 旧 CK レコードは無視。
            break
        case "Event":
            try database.upsertEvents(mapped(CKRecordMapper.event))
        case "ImasUnit":
            try database.upsertUnits(mapped(CKRecordMapper.unit))
        case "IdolCast":
            // IdolCast 廃止: voiceActors に統合済み。
            break
        case "IdolBrand":
            try database.upsertIdolBrands(mapped(CKRecordMapper.idolBrand))
        case "Venue":
            try database.upsertVenues(mapped(CKRecordMapper.venue))
        case "Creator":
            try database.upsertCreators(mapped(CKRecordMapper.creator))
        case "UnitVersion":
            try database.upsertUnitVersions(mapped(CKRecordMapper.unitVersion))
        case "Costume":
            try database.upsertCostumes(mapped(CKRecordMapper.costume))
        case "CostumeWear":
            try database.upsertCostumeWears(mapped(CKRecordMapper.costumeWear))
        case "ShowTicket":
            try database.upsertShowTickets(mapped(CKRecordMapper.showTicket))
        case "TicketSale":
            try database.upsertTicketSales(mapped(CKRecordMapper.ticketSale))
        case "SongStream":
            try database.upsertSongStreams(mapped(CKRecordMapper.songStream))
        case "SongFacet":
            try database.upsertSongFacets(mapped(CKRecordMapper.songFacet))
        case "VenueName":
            try database.upsertVenueNames(mapped(CKRecordMapper.venueName))
        case "VenueHall":
            try database.upsertVenueHalls(mapped(CKRecordMapper.venueHall))
        case "Show":
            try database.upsertShows(mapped(CKRecordMapper.show))
        case "Song":
            try database.upsertSongs(mapped(CKRecordMapper.song))
        case "UnitMember":
            try database.upsertUnitMembers(mapped(CKRecordMapper.unitMember))
        case "SongArtist":
            try database.upsertSongArtists(mapped(CKRecordMapper.songArtist))
        case "ShowCast":
            try database.upsertShowCasts(mapped(CKRecordMapper.showCast))
        case "SetlistItem":
            try database.upsertSetlistItems(mapped(CKRecordMapper.setlistItem))
        case "SetlistPerformer":
            try database.upsertSetlistPerformers(mapped(CKRecordMapper.setlistPerformer))
        case "SongVideo":
            try database.upsertSongVideos(mapped(CKRecordMapper.songVideo))
        default:
            break
        }
    }
}
