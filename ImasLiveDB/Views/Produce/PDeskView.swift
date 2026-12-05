import os
import SwiftUI

/// Pデスク (tab4)。いちばん上に次のライブの札を固定し、その下に日ごとの見出しで新しい順のフィード
/// (公式ニュース・予定・フォロー中のノート・アプリの更新・担当の誕生日)。
/// 何を出すか・言葉・並べ方 (自分に関係あるものを先に) はコア (`p_desk.rs`)、ここは材料を集めて描くだけ。
/// 材料: `GET /desk` (ニュース・アプリの更新・お題)、ノート (フォロー中 / 人気)、手応え、端末の印。
/// 担当・P名刺・記録・遊ぶ・しらべる・みんな は左上の自分のアイコンから出る横メニュー (SideMenuView)。
struct PDeskView: View {
    @Environment(AppDatabase.self) private var database
    @Environment(CloudKitSyncEngine.self) private var syncEngine
    @Environment(\.openURL) private var openURL

    /// 担当アイドル。誕生日の行の頭 (写真か判子) と、次のライブにブランドの色が無いときの色。
    @State private var pickIdols: [Idol] = []
    @State private var brandsById: [String: Brand] = [:]
    /// 参加予定 / お気に入りの直近の未来公演。無ければ札を出さない。
    @State private var nextLive: NextLive?

    @State private var filter: PDeskFilter = .all
    @State private var days: UInt32 = pDeskFirstDays()
    @State private var desk: PDesk?
    /// コアに渡す材料 (切り替えのたびに読み直さない)。
    @State private var deskJSON: String?
    @State private var notes: [PDeskNoteInput] = []
    @State private var personal = PDeskPersonal(
        pickIdolIds: [], attendedShowIds: [], plannedEventIds: [], pinnedShowId: nil,
        votedPollIds: [], newMyLyrics: 0, newMyGoods: 0)
    @State private var isLoadingMore = false

    @State private var sheetDestination: DetailDestination?
    @State private var navPath = NavigationPath()
    @State private var showInbox = false
    @State private var inboxStore = AnnouncementStore.shared
    /// タブバーの並び (外した画面は「そのほか」に出す)。
    @AppStorage(TabBarSettings.storageKey) private var tabBarOrder: String = ""
    @State private var otherDestination: AppDestination?

    private var otherItems: [NavItem] {
        TabBarSettings.sections(tabBarOrder).first { $0.title == "そのほか" }?.items ?? []
    }

    var body: some View {
        NavigationStack(path: $navPath) {
            ImasPage {
                nextLiveSection
                othersSection
                feedSection
            }
            .sideMenuRoot()
            .navigationTitle("Pデスク")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        AppAnalytics.tap("p_desk.open_inbox")
                        showInbox = true
                    } label: {
                        Image(systemName: inboxStore.unreadCount > 0 ? "bell.badge.fill" : "bell")
                            .symbolRenderingMode(inboxStore.unreadCount > 0 ? .multicolor : .monochrome)
                    }
                    .accessibilityLabel(inboxStore.unreadCount > 0 ? "お知らせ (未読\(inboxStore.unreadCount)件)" : "お知らせ")
                }
            }
            .sheet(isPresented: $showInbox) { InboxView() }
            .navigationDestination(for: MyRecordRoute.self) { route in
                MyRecordDestination(route: route) { sheetDestination = $0 }
            }
            .navigationDestination(for: NextLiveRoute.self) { route in
                switch route {
                case .prediction(let show): SetlistView(show: show, opensPrediction: true)
                case .callGuide: CallGuideDashboardView()
                }
            }
            // お題 (PollListView) は自前スタックを持たないので、ここ (親の 1 スタック) に行き先を登録する。
            .navigationDestination(for: PollRoute.self) { PollRouteView(route: $0) }
            .sheet(item: $otherDestination) { dest in DestinationScreen(destination: dest) }
            .sheet(item: $sheetDestination) { dest in
                DetailSheetView(destination: dest).environment(database)
            }
            .refreshable {
                await syncEngine.performIncrementalSync(database: database)
                await loadAll()
            }
            .task { await loadAll() }
            .onChange(of: syncEngine.state) {
                if case .completed = syncEngine.state { Task { await loadAll() } }
            }
            .onChange(of: filter) { Task { await rebuild() } }
            .trackScreen("p_desk")
        }
    }

    // MARK: - 次のライブ (いちばん上に固定)

    enum NextLiveRoute: Hashable {
        case prediction(Show)
        case callGuide
    }

    @ViewBuilder
    private var nextLiveSection: some View {
        if let next = nextLive {
            VStack(alignment: .leading, spacing: DS.Space.gap) {
                ImasTicket(
                    label: next.isPlanned ? "参加予定" : "お気に入り",
                    imprint: next.isPlanned ? "ADMIT ONE" : nil,
                    title: eventDisplayName(next.event.name),
                    metaImprint: dateLabel(date: next.show.date, today: JSTDay.today()),
                    meta: (!next.show.name.isEmpty && next.show.name != next.event.name) ? next.show.name : nil,
                    seed: next.event.brandId.flatMap { brandsById[$0]?.color } ?? pickBrandSeed,
                    countdown: next.daysUntil.map {
                        $0 == 0 ? .init(prefix: "", value: "今日", unit: "") : .init(value: "\($0)", unit: "DAYS")
                    },
                    onOpen: {
                        if NavThrottle.allow() { navPath.append(NextLiveRoute.prediction(next.show)) }
                    }
                )
                HStack(spacing: DS.Space.gap) {
                    Button {
                        AppAnalytics.tap("p_desk.next_live_predict")
                        if NavThrottle.allow() { navPath.append(NextLiveRoute.prediction(next.show)) }
                    } label: {
                        Label("セトリを予想する", systemImage: "sparkles")
                    }
                    .buttonStyle(.imas(.primary, size: .medium))
                    if LyricsFeature.isAvailable {
                        Button {
                            if NavThrottle.allow() { navPath.append(NextLiveRoute.callGuide) }
                        } label: {
                            Label("コールを見る", systemImage: "hands.clap")
                        }
                        .buttonStyle(.imas(.secondary, size: .medium))
                    }
                }
            }
        }
    }

    /// タブバーから外した画面の入口 (外していなければ出さない)。
    @ViewBuilder
    private var othersSection: some View {
        if !otherItems.isEmpty {
            ImasShortcutGroup("そのほか") {
                ForEach(otherItems, id: \.analyticsKey) { item in
                    Button { otherDestination = item.destination } label: {
                        ImasShortcutTile(systemImage: item.destination.systemImage, label: item.label, seed: pickBrandSeed)
                    }
                }
            }
        }
    }

    // MARK: - フィード

    private var feedSection: some View {
        VStack(alignment: .leading, spacing: DS.Space.gap) {
            ImasTabs(options: pDeskFilterOptions().map(\.filter), selection: $filter) { f in
                pDeskFilterOptions().first { $0.filter == f }?.label ?? ""
            }
            if let desk {
                if desk.days.isEmpty {
                    ImasCard {
                        Text(desk.emptyMessage ?? "").imasText(.note).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                ForEach(desk.days, id: \.title) { day in
                    ImasDeskDayHeader(title: day.title, sub: day.sub)
                    ImasCardList {
                        ForEach(Array(day.items.enumerated()), id: \.element.id) { index, item in
                            ImasDeskRow(
                                kicker: item.kicker, accentHex: item.accentColor, title: item.title,
                                detail: item.detail, showsDivider: index > 0,
                                action: { open(item) }
                            ) {
                                leading(item)
                            }
                        }
                    }
                }
                if let more = desk.moreDays, !desk.days.isEmpty {
                    Button {
                        AppAnalytics.tap("p_desk.more")
                        Task { await loadMore(days: more) }
                    } label: {
                        Text(isLoadingMore ? "読み込んでいます" : "もっと前を見る").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.imas(.secondary, size: .medium))
                    .disabled(isLoadingMore)
                }
            } else {
                ProgressView().frame(maxWidth: .infinity).padding(.vertical, DS.Space.section)
            }
        }
    }

    @ViewBuilder
    private func leading(_ item: PDeskItem) -> some View {
        switch item.leading {
        case .news:
            ImasNewsPlate()
        case .idol(let idolId):
            if let idol = pickIdols.first(where: { $0.id == idolId }) {
                IdolAvatarView(idol: idol, size: 36, reservesPickRing: false)
            } else {
                ImasIconTile(systemImage: "birthday.cake", size: .s36, seed: item.accentColor)
            }
        case .artwork(let url, let color, let title):
            ImasArtwork(title: title, seed: color, size: 40, imageURL: url.flatMap(URL.init(string:)))
        case .person(let url, let monogram):
            ImasMeAvatar(monogram: monogram, imageURL: url.flatMap(URL.init(string:)), size: 36)
        case .symbol(let symbol):
            ImasIconTile(systemImage: Self.systemImage(symbol), size: .s36, seed: item.accentColor)
        }
    }

    private static func systemImage(_ symbol: PDeskSymbol) -> String {
        switch symbol {
        case .setlist: "list.number"
        case .lyrics: "text.quote"
        case .ticket: "ticket"
        case .poll: "chart.bar.doc.horizontal"
        case .live: "music.mic"
        case .good: "hand.thumbsup"
        }
    }

    private func open(_ item: PDeskItem) {
        guard NavThrottle.allow() else { return }
        AppAnalytics.tap("p_desk.open.\(String(describing: item.kind))")
        let c = AppContainer.shared
        switch item.link {
        case .url(let url):
            if let u = URL(string: url) { openURL(u) }
        case .note(let noteId):
            if let u = URL(string: noteWebUrlFor(id: noteId)) { openURL(u) }
        case .poll(let pollId):
            navPath.append(PollRoute.detail(pollId))
        case .myContributions:
            navPath.append(MyRecordRoute.myContributions)
        case .songs(let ids, let title):
            sheetDestination = .filteredSongs(.songIds(ids, title: title))
        case .show(let showId):
            Task { if let s = try? await c.showReading.show(id: showId) { sheetDestination = .show(s) } }
        case .event(let eventId):
            Task { if let e = try? await c.eventReading.event(id: eventId) { sheetDestination = .event(e) } }
        case .idol(let idolId):
            Task { if let i = try? await c.idolReading.idol(id: idolId) { sheetDestination = .idol(i) } }
        case .song(let songId):
            Task { if let s = try? await c.songReading.song(id: songId) { sheetDestination = .song(s) } }
        }
    }

    // MARK: - Derived

    private var pickBrandSeed: String? { pickIdols.first?.color ?? brandsById[pickIdols.first?.brandId ?? ""]?.color }

    // MARK: - 読み込み

    private func loadAll() async {
        async let json = DeskService.desk(days: days)
        async let noteInputs = loadNotes()
        await loadLocal()
        await loadNextLive()
        await ContributionFeedbackStore.shared.refresh()
        let feedback = ContributionFeedbackStore.shared
        personal.newMyLyrics = UInt32(max(0, feedback.newLyricsCount))
        personal.newMyGoods = UInt32(max(0, feedback.newGoodTotal))
        personal.votedPollIds = LocalPollVoteLog.shared.pollIds
        let fetched = await json
        // 読めなかったときは前の材料で並べ直す (ネットが切れても消さない)。
        if fetched != nil { deskJSON = fetched }
        notes = await noteInputs
        await rebuild()
    }

    private func loadMore(days next: UInt32) async {
        isLoadingMore = true
        defer { isLoadingMore = false }
        guard let json = await DeskService.desk(days: next) else { return }
        days = next
        deskJSON = json
        await rebuild()
    }

    /// フォロー中の書き手のノート。誰もフォローしていない (か未ログイン) なら人気のノートを少し。
    private func loadNotes() async -> [PDeskNoteInput] {
        func input(_ n: NoteService.Item, following: Bool) -> PDeskNoteInput {
            PDeskNoteInput(id: n.id, title: n.title, authorName: n.author.name, authorAvatarUrl: n.author.avatarUrl,
                           likeCount: UInt32(max(0, n.likeCount ?? 0)), publishedAt: n.publishedAt, following: following)
        }
        if AuthService.shared.isSignedIn, let following = try? await NoteService.following(), !following.isEmpty {
            return following.map { input($0, following: true) }
        }
        return ((try? await NoteService.popular()) ?? []).map { input($0, following: false) }
    }

    private func rebuild() async {
        let request = PDeskRequest(
            nowEpochSeconds: JSTDay.nowEpochSeconds(), filter: filter, days: days,
            deskJson: deskJSON, notes: notes, personal: personal)
        do {
            desk = try await Self.build(request, snapshot: AppContainer.shared.coreSnapshot)
        } catch {
            Logger.database.error("load_failed p_desk: \(error.localizedDescription)")
        }
    }

    nonisolated private static func build(_ request: PDeskRequest, snapshot: CoreSnapshotManager) async throws -> PDesk {
        try await snapshot.withStore { try $0.pDesk(request: request) }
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
}

// MARK: - 次のライブ

/// 「次のライブ」の札に出す 1 公演。
struct NextLive: Equatable {
    let show: Show
    let event: Event
    /// 参加予定 (公演 / イベントの参加マーク)。false ならお気に入りのライブ。
    let isPlanned: Bool
    /// 公演まで何日か (0 = 今日)。日付が年・月までしか無い公演では nil。
    let daysUntil: UInt32?
}
