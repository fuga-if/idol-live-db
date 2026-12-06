import os
import SwiftUI

/// Pデスクの中身と既読。タブの未読の印 (ContentView) と画面 (PDeskView) が同じものを見るので 1 つだけ持つ。
/// 材料を集めてコア (`p_desk.rs`) に渡すだけで、何をどの順に出すか・未読かどうかはコアが決める。
/// 既読は端末に持ち、ログイン中は API (`/me/desk-reads`) と足し合わせて端末をまたいで揃える。
@MainActor
@Observable
final class PDeskModel {
    static let shared = PDeskModel()

    private(set) var desk: PDesk?
    private(set) var nextLive: NextLive?
    private(set) var pickIdols: [Idol] = []
    private(set) var brandsById: [String: Brand] = [:]
    private(set) var isLoadingMore = false
    var filter: PDeskFilter = .all {
        didSet { if filter != oldValue { Task { await rebuild() } } }
    }
    /// タブの印に出す未読の数。
    private(set) var unreadCount = 0
    /// ブランドの絞り込みに並べるブランド。
    private(set) var brandOptions: [PDeskBrandOption] = []
    /// 自分で選んだブランド (nil = 設定の担当ブランドに合わせる)。端末に保存。
    private(set) var chosenBrandIds: [String]? = UserDefaults.standard.stringArray(forKey: brandsKey)
    private static let brandsKey = "p_desk.brands.v1"

    /// いま絞っているブランド (空 = すべて)。既定は設定の担当ブランド (コア)。
    var brandIds: [String] {
        chosenBrandIds ?? pDeskDefaultBrandIds(brandRolesJson: BrandRoleStore.json, options: brandOptions)
    }

    /// ブランドを 1 つ足す・外す。
    func toggleBrand(_ id: String) {
        var ids = brandIds
        if let i = ids.firstIndex(of: id) { ids.remove(at: i) } else { ids.append(id) }
        setBrands(ids)
    }

    /// すべてのブランド ([]) / 担当ブランドに戻す (nil)。
    func setBrands(_ ids: [String]?) {
        chosenBrandIds = ids
        if let ids { UserDefaults.standard.set(ids, forKey: Self.brandsKey) } else { UserDefaults.standard.removeObject(forKey: Self.brandsKey) }
        Task { await rebuild() }
    }

    private var days: UInt32 = pDeskFirstDays()
    private var deskJSON: String?
    private var notes: [PDeskNoteInput] = []
    private var personal = PDeskPersonal(
        pickIdolIds: [], attendedShowIds: [], plannedEventIds: [], pinnedShowId: nil,
        votedPollIds: [], newMyLyrics: 0, newMyGoods: 0, readIds: [], readBeforeMs: 0, seenBeforeMs: nil)
    private var reads = Reads.load()
    /// この画面を開いたときの「前に見た時刻」(開いている間は動かさない = 線が動かない)。
    private var seenBeforeThisVisit: Int64?
    private var pushTask: Task<Void, Never>?
    private var pendingPush = Reads.Delta()

    // MARK: - 読み込み

    func load() async {
        if reads.initialized != true {
            // 初めて開いたときは今日の分だけを未読にする (いきなり 2 週間ぶんを未読にしない。時刻はコア)。
            reads.readBefore = max(reads.readBefore, pDeskFirstReadBeforeMs(nowEpochSeconds: JSTDay.nowEpochSeconds()))
            reads.initialized = true
            reads.save()
        }
        async let json = DeskService.desk(days: days)
        async let noteInputs = Self.loadNotes()
        async let serverReads = DeskService.reads()
        await loadLocal()
        brandOptions = (try? await Self.brandOptions(snapshot: AppContainer.shared.coreSnapshot)) ?? brandOptions
        await loadNextLive()
        await ContributionFeedbackStore.shared.refresh()
        let feedback = ContributionFeedbackStore.shared
        personal.newMyLyrics = UInt32(max(0, feedback.newLyricsCount))
        personal.newMyGoods = UInt32(max(0, feedback.newGoodTotal))
        personal.votedPollIds = LocalPollVoteLog.shared.pollIds
        if let fetched = await json { deskJSON = fetched }
        notes = await noteInputs
        if let server = await serverReads { merge(server) }
        await rebuild()
    }

    func loadMore(days next: UInt32) async {
        isLoadingMore = true
        defer { isLoadingMore = false }
        guard let json = await DeskService.desk(days: next) else { return }
        days = next
        deskJSON = json
        await rebuild()
    }

    /// 画面を開いた (「ここまで読んだ」の位置をこの時点の前回の時刻に決める)。
    func beginVisit() {
        if seenBeforeThisVisit == nil { seenBeforeThisVisit = reads.lastSeen > 0 ? reads.lastSeen : nil }
    }

    /// 画面を離れた (いまを「最後に見た時刻」にする。次に開いたときの線の位置)。
    func endVisit() {
        let now = Self.nowMs()
        reads.lastSeen = max(reads.lastSeen, now)
        pendingPush.lastSeen = reads.lastSeen
        reads.save()
        seenBeforeThisVisit = nil
        schedulePush()
    }

    // MARK: - 既読

    func isUnread(_ item: PDeskItem) -> Bool {
        item.isUnread && !(item.marksReadOnView && reads.idSet.contains(item.id))
    }

    /// 行を読んだ (押した・しばらく見えていた)。投票の依頼は既読にしない (投票するまで未読)。
    func markRead(_ item: PDeskItem) {
        guard item.marksReadOnView, !reads.idSet.contains(item.id) else { return }
        let wasUnread = isUnread(item)
        reads.add([item.id])
        pendingPush.ids.append(item.id)
        reads.save()
        if wasUnread { unreadCount = max(0, unreadCount - 1) }
        schedulePush()
    }

    /// すべて既読 (投票の依頼は残る)。
    func markAllRead() async {
        let all = (try? await Self.build(request(filter: .all), snapshot: AppContainer.shared.coreSnapshot))
        let ids = all?.days.flatMap(\.items).filter(\.marksReadOnView).map(\.id) ?? []
        reads.add(ids)
        reads.readBefore = max(reads.readBefore, Self.nowMs())
        pendingPush.ids += ids
        pendingPush.readBefore = reads.readBefore
        reads.save()
        schedulePush()
        await rebuild()
    }

    private func merge(_ server: DeskService.Reads) {
        reads.add(server.readIds)
        reads.readBefore = max(reads.readBefore, server.readBefore)
        reads.lastSeen = max(reads.lastSeen, server.lastSeen)
        reads.save()
    }

    /// 書き込みはまとめて少し遅らせる (流し読みで 1 行ずつ送らない)。ログイン中だけ。
    private func schedulePush() {
        guard AuthService.shared.isSignedIn else { pendingPush = .init(); return }
        pushTask?.cancel()
        pushTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            guard let self, !Task.isCancelled else { return }
            let delta = self.pendingPush
            self.pendingPush = .init()
            if let merged = await DeskService.putReads(delta) { self.merge(merged) }
        }
    }

    // MARK: - 組み立て

    private func request(filter: PDeskFilter) -> PDeskRequest {
        var p = personal
        p.readIds = reads.ids
        p.readBeforeMs = reads.readBefore
        p.seenBeforeMs = seenBeforeThisVisit
        return PDeskRequest(nowEpochSeconds: JSTDay.nowEpochSeconds(), filter: filter, days: days,
                            deskJson: deskJSON, notes: notes, personal: p, brandIds: brandIds)
    }

    func rebuild() async {
        do {
            let built = try await Self.build(request(filter: filter), snapshot: AppContainer.shared.coreSnapshot)
            desk = built
            unreadCount = Int(built.unreadCount)
        } catch {
            Logger.database.error("load_failed p_desk: \(error.localizedDescription)")
        }
    }

    nonisolated private static func brandOptions(snapshot: CoreSnapshotManager) async throws -> [PDeskBrandOption] {
        try await snapshot.withStore { try $0.pDeskBrandOptions() }
    }

    nonisolated private static func build(_ request: PDeskRequest, snapshot: CoreSnapshotManager) async throws -> PDesk {
        try await snapshot.withStore { try $0.pDesk(request: request) }
    }

    private static func nowMs() -> Int64 { Int64(Date().timeIntervalSince1970 * 1000) }

    /// フォロー中の書き手のノート。誰もフォローしていない (か未ログイン) なら人気のノートを少し。
    private static func loadNotes() async -> [PDeskNoteInput] {
        func input(_ n: NoteService.Item, following: Bool) -> PDeskNoteInput {
            PDeskNoteInput(id: n.id, title: n.title, authorName: n.author.name, authorAvatarUrl: n.author.avatarUrl,
                           likeCount: UInt32(max(0, n.likeCount ?? 0)), publishedAt: n.publishedAt, following: following)
        }
        if AuthService.shared.isSignedIn, let following = try? await NoteService.following(), !following.isEmpty {
            return following.map { input($0, following: true) }
        }
        return ((try? await NoteService.popular()) ?? []).map { input($0, following: false) }
    }

    /// 担当・ブランド。
    private func loadLocal() async {
        do {
            let brands = try await AppContainer.shared.brandReading.brands()
            brandsById = Dictionary(uniqueKeysWithValues: brands.map { ($0.id, $0) })
            let pickIds = try await AppContainer.shared.markReading.markedEntityIds(entity: .idol, kind: .myPick)
            pickIdols = try await AppContainer.shared.idolReading.idols(ids: pickIds)
            personal.pickIdolIds = pickIds
        } catch {
            Logger.database.error("load_failed p_desk_local: \(error.localizedDescription)")
        }
    }

    /// 参加予定 (公演 / イベントの参加マーク) かお気に入りのイベントのうち、今日以降でいちばん早い公演を 1 件。
    /// 「今日以降でいちばん早い」はコア (`nextShowIndex`)。参加・お気に入りの印はフィードの予定にも渡す。
    private func loadNextLive() async {
        let c = AppContainer.shared
        let today = JSTDay.today()
        do {
            let attendedShowIds = Set(try await c.markReading.markedEntityIds(entity: .show, kind: .attended))
            let attendedEventIds = Set(try await c.markReading.markedEntityIds(entity: .event, kind: .attended))
            let wholeEventIds = attendedEventIds.union(try await c.markReading.markedEntityIds(entity: .event, kind: .favorite))
            personal.attendedShowIds = Array(attendedShowIds)
            personal.plannedEventIds = Array(wholeEventIds)
            let showEventIds = try await c.showReading.eventIds(forShows: Array(attendedShowIds))
            // 過去のイベントの公演は読まない (参加済みが数百あっても未来のものだけ開く)。
            let events = try await c.eventReading.eventsByIds(Array(wholeEventIds.union(showEventIds)))
                .filter { nextShowIndex(dates: [$0.lastDate ?? $0.firstDate ?? ""], todayKey: today) != nil }
            var candidates: [(show: Show, event: Event)] = []
            for ew in events {
                let whole = wholeEventIds.contains(ew.event.id)
                for show in try await c.showReading.shows(eventId: ew.event.id)
                where whole || attendedShowIds.contains(show.id) {
                    candidates.append((show, ew.event))
                }
            }
            guard let i = nextShowIndex(dates: candidates.map(\.show.date), todayKey: today) else {
                nextLive = nil
                personal.pinnedShowId = nil
                return
            }
            let (show, event) = candidates[Int(i)]
            let planned = attendedShowIds.contains(show.id) || attendedEventIds.contains(event.id)
            // 何日後かはコア (`attendanceStatus`)。お気に入りだけなら参加予定とは言わない。
            let status = attendanceStatus(attendedShowDates: [show.date], eventShowDates: [], eventMarked: false, today: today)
            nextLive = NextLive(show: show, event: event, isPlanned: planned, daysUntil: status.daysUntil)
            personal.pinnedShowId = show.id
        } catch {
            Logger.database.error("load_failed p_desk_next_live: \(error.localizedDescription)")
        }
    }

    // MARK: - 端末の既読

    struct Reads: Codable {
        var ids: [String] = []
        var readBefore: Int64 = 0
        var lastSeen: Int64 = 0
        /// 初めて開いたときの既定 (今日の分だけを未読にする) を入れたか。
        var initialized: Bool? = nil
        var idSet: Set<String> { Set(ids) }

        /// API に送る分 (足すだけ)。
        struct Delta {
            var ids: [String] = []
            var readBefore: Int64 = 0
            var lastSeen: Int64 = 0
        }

        private static let key = "p_desk.reads.v1"

        static func load() -> Reads {
            guard let data = UserDefaults.standard.data(forKey: key),
                  let r = try? JSONDecoder().decode(Reads.self, from: data) else { return Reads() }
            return r
        }

        func save() {
            if let data = try? JSONEncoder().encode(self) { UserDefaults.standard.set(data, forKey: Self.key) }
        }

        /// 足し方 (重複・上限) はコア (API と同じ)。
        mutating func add(_ more: [String]) {
            guard !more.isEmpty else { return }
            ids = pDeskMergeReadIds(readIds: ids, add: more)
        }
    }
}

/// 「次のライブ」の札に出す 1 公演。
struct NextLive: Equatable {
    let show: Show
    let event: Event
    /// 参加予定 (公演 / イベントの参加マーク)。false ならお気に入りのライブ。
    let isPlanned: Bool
    /// 公演まで何日か (0 = 今日)。日付が年・月までしか無い公演では nil。
    let daysUntil: UInt32?
}
