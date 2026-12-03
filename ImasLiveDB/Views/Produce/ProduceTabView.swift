import os
import SwiftUI

/// プロデュース (tab4・担当ダッシュボード)。
/// 次のライブ → 投票受付中 → 入口 (あそぶ・みんな・しらべる) →
/// あなたの記録 → 最近見た の縦 1 枚構成。予定と新しい機能の入口を上に置き、
/// 記録 (タイル) から先は奥の画面で見る。同じ行き先の入口は 1 か所にする
/// (マイ予想・投票一覧・参加ライブ一覧はタイル / お題見出しから行く)。
/// 担当アイドル・P名刺・アカウントと設定は左上の自分のアイコンから出る横メニュー (SideMenuView) に置く。
/// 記録はここに残す (毎日触る数の入口なので、シートの奥に入れずタブから 1 タップで行けるようにする)。
struct ProduceTabView: View {
    @Environment(AppDatabase.self) private var database
    @Environment(CloudKitSyncEngine.self) private var syncEngine

    // 担当アイドル (マイピック)。記録・入口の色と年表の初期ブランドに使う (一覧は「自分」の画面)。
    @State private var pickIdols: [Idol] = []
    /// brandId → Brand。ヒーローのブランド名・色フォールバックに使う。
    @State private var brandsById: [String: Brand] = [:]

    /// 参加予定 / お気に入りの直近の未来公演。無ければカードを出さない。
    @State private var nextLive: NextLive?
    @State private var resumeStore = QuizResumeStore.shared

    /// 「最近見た」タップ時の詳細遷移先。
    @State private var sheetDestination: DetailDestination?
    @State private var navPath = NavigationPath()
    /// プロデュース先頭に出す「開催中のお題」。起動直後は前回出したものを手元から出し
    /// (読み込みを待たずに場所と中身が出る)、読み直しで最新の票数に差し替える。
    @State private var activePoll: Poll? = FeaturedPollCache.load()
    /// お題の読み込みの状態。カードを出せないときに何を書くか (読み込み中・投票済み・無し・失敗) を決める。
    @State private var pollPhase: FeaturedPollPhase = .loading
    @State private var showInbox = false
    @State private var inboxStore = AnnouncementStore.shared
    /// タブバーの並び (外した画面は「そのほか」に出す)。
    @AppStorage(TabBarSettings.storageKey) private var tabBarOrder: String = ""
    /// 「そのほか」から開いた画面。
    @State private var otherDestination: AppDestination?

    /// タブバーから外した主な画面と AI チャット (並べ方はコア)。
    private var otherItems: [NavItem] {
        TabBarSettings.sections(tabBarOrder).first { $0.title == "そのほか" }?.items ?? []
    }

    var body: some View {
        NavigationStack(path: $navPath) {
            ImasPage {
                nextLiveSection
                featuredPollSection
                shortcutSection
                activitySection
                recentsSection
            }
            .sideMenuRoot()
            .navigationTitle("プロデュース")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        AppAnalytics.tap("produce_tab.open_inbox")
                        showInbox = true
                    } label: {
                        Image(systemName: inboxStore.unreadCount > 0 ? "bell.badge.fill" : "bell")
                            .symbolRenderingMode(inboxStore.unreadCount > 0 ? .multicolor : .monochrome)
                    }
                    .accessibilityLabel(inboxStore.unreadCount > 0 ? "お知らせ (未読\(inboxStore.unreadCount)件)" : "お知らせ")
                }
            }
            .sheet(isPresented: $showInbox) {
                InboxView()
            }
            .navigationDestination(for: Idol.self) { idol in
                IdolDetailView(idol: idol)
            }
            .navigationDestination(for: Event.self) { event in
                EventDetailView(event: event)
            }
            .navigationDestination(for: MyRecordRoute.self) { route in
                MyRecordDestination(route: route) { sheetDestination = $0 }
            }
            .navigationDestination(for: NextLiveRoute.self) { route in
                switch route {
                case .prediction(let show): SetlistView(show: show, opensPrediction: true)
                case .callGuide: CallGuideDashboardView()
                }
            }
            // みんなの投票 (PollListView) は自前スタックを持たず、ここ(親の1スタック)に
            // 遷移先を登録する。これで「一覧→詳細」の2階層目を同じスタック上に push できる。
            .navigationDestination(for: PollRoute.self) { PollRouteView(route: $0) }
            // タブバーから外した画面はシートで開く (画面ごと自前のナビゲーションを持つため、押し込まない)。
            .sheet(item: $otherDestination) { dest in
                DestinationScreen(destination: dest)
            }
            .sheet(item: $sheetDestination) { dest in
                DetailSheetView(destination: dest)
                    .environment(database)
            }
            .refreshable {
                await syncEngine.performIncrementalSync(database: database)
                await loadAll()
            }
            .task { await loadAll() }
            .onChange(of: syncEngine.state) {
                if case .completed = syncEngine.state {
                    Task { await loadAll() }
                }
            }
            .trackScreen("produce_tab")
        }
    }

    // MARK: - 開催中のお題 (投票導線)

    /// お題のカードは場所を常に取っておく。読み込み中・投票済み・開催中が無い・読めなかった、
    /// のどれでも同じ位置に 1 枚出して、「ほかのお題」(一覧) へはいつでも行ける。
    @ViewBuilder
    private var featuredPollSection: some View {
        let openList = ImasFeatureCard<EmptyView>.Action(title: "ほかのお題", systemImage: "list.bullet") {
            if NavThrottle.allow() { navPath.append(PollRoute.list) }
        }
        if let poll = activePoll {
            // 投票一覧は値ベース (PollRoute.list) で push する。クロージャで PollListView() を
            // 直接 push すると中の値ベース NavigationLink(value: PollRoute.detail) と混ざり、
            // 詳細へ進むたびに PollList が二重 push される。
            ImasFeatureCard(
                eyebrow: "お題",
                title: poll.title,
                subtitle: "\(poll.totalVotes ?? 0)票 · \(poll.entryCount ?? 0)候補",
                metric: pollRemaining(poll.endsAt),
                primary: .init(title: "投票する", systemImage: "hand.thumbsup") {
                    if NavThrottle.allow() { navPath.append(PollRoute.detail(poll.id)) }
                },
                secondary: openList
            )
        } else if pollPhase == .loading {
            // 出す物と同じ形 (題・副題・行 2 本) で場所を取る。読み込めたら中身だけ替わり、下が動かない。
            ImasFeatureCard(
                eyebrow: "お題",
                title: "お題を読み込んでいます",
                subtitle: "— 票 · — 候補",
                // 右上の「あと N 日」も同じ高さで取っておく (無いと読み込み後に下が 22pt ずれる)。
                metric: .init(prefix: "あと", value: "—", unit: "日"),
                primary: .init(title: "投票する", systemImage: "hand.thumbsup") {
                    if NavThrottle.allow() { navPath.append(PollRoute.list) }
                },
                secondary: openList
            )
            .imasShimmer()
            .accessibilityLabel("お題を読み込んでいます")
        } else {
            ImasFeatureCard(
                eyebrow: "お題",
                title: pollPhase.emptyTitle,
                subtitle: pollPhase.emptySubtitle,
                primary: .init(title: "みんなの投票を見る", systemImage: "chart.bar.doc.horizontal") {
                    if NavThrottle.allow() { navPath.append(PollRoute.list) }
                }
            )
        }
    }

    /// お題の残り時間 (カードの右上の数)。
    private func pollRemaining(_ endsAt: Date) -> ImasFeatureCard<EmptyView>.Metric {
        let secs = endsAt.timeIntervalSinceNow
        let days = Int(secs / 86400)
        if days >= 1 { return .init(prefix: "あと", value: "\(days)", unit: "日") }
        let hours = Int(secs / 3600)
        if hours >= 1 { return .init(prefix: "あと", value: "\(hours)", unit: "時間") }
        return .init(prefix: "まもなく終了", value: "")
    }

    // MARK: - あなたの記録 (横メニューの「記録」と同じもの)

    private var activitySection: some View {
        ImasSection("あなたの記録") {
            MyRecordsSection(seed: pickBrandSeed) { navPath.append($0) }
        }
    }

    // MARK: - 最近見た (RecentsService)

    @ViewBuilder
    private var recentsSection: some View {
        let recents = RecentsService.shared.items
        if !recents.isEmpty {
            ImasSection("最近見た") {
                ImasChipFlow {
                    ForEach(recents) { item in
                        Button { Task { await openRecent(item) } } label: {
                            ImasChip(text: item.name, systemImage: recentIcon(item.kind), style: .outlined)
                        }
                        .buttonStyle(.imasPress)
                    }
                }
            }
        }
    }

    private func recentIcon(_ kind: RecentKind) -> String {
        switch kind {
        case .event: return "music.mic"
        case .song: return "music.note"
        case .idol: return "person.fill"
        }
    }

    // MARK: - 次のライブ (参加予定 / お気に入りの直近公演)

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
                        AppAnalytics.tap("produce_tab.next_live_predict")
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

    // MARK: - 入口 (あそぶ / みんな / しらべる)

    private var shortcutSection: some View {
        VStack(spacing: DS.Space.section) {
            if !otherItems.isEmpty {
                ImasShortcutGroup("そのほか") {
                    ForEach(otherItems, id: \.analyticsKey) { item in
                        Button { otherDestination = item.destination } label: {
                            ImasShortcutTile(systemImage: item.destination.systemImage, label: item.label, seed: pickBrandSeed)
                        }
                    }
                }
            }

            ImasShortcutGroup("あそぶ") {
                if let s = resumeStore.latest {
                    NavigationLink {
                        QuizResumeDestination(suspended: s)
                    } label: {
                        ImasShortcutTile(
                            systemImage: "play.fill", label: "つづきから",
                            detail: "\(gameTitle(s.kind)) " + String(format: "Q.%02d", min(s.plays.count + 1, s.total)),
                            seed: pickBrandSeed
                        )
                    }
                }
                NavigationLink { IntroDonHomeView() } label: {
                    ImasShortcutTile(systemImage: "music.note.list", label: "イントロドン", seed: pickBrandSeed)
                }
                if LyricsFeature.isAvailable {
                    NavigationLink { LyricsQuizSetupView() } label: {
                        ImasShortcutTile(systemImage: "text.quote", label: "歌詞クイズ", seed: pickBrandSeed)
                    }
                }
                NavigationLink { SetlistQuizSetupView() } label: {
                    ImasShortcutTile(systemImage: "list.number", label: "セトリ当て", seed: pickBrandSeed)
                }
                NavigationLink { GamesHubView() } label: {
                    ImasShortcutTile(systemImage: "gamecontroller", label: "すべてのゲーム", seed: pickBrandSeed)
                }
            }

            CommunityShortcutGroup(seed: pickBrandSeed)
            ResearchShortcutGroup(seed: pickBrandSeed, timelineBrandId: pickIdols.first?.brandId) {
                sheetDestination = .glossaryIndex
            }
        }
    }

    /// つづきからの見出しに出すゲーム名 (ゲーム一覧と同じ呼び方)。
    private func gameTitle(_ kind: GameKind) -> String {
        switch kind {
        case .idolQuiz: "アイドル当て"
        case .songSingerQuiz: "ソロ曲クイズ"
        case .lyricsQuiz: "歌詞クイズ"
        case .setlistQuiz: "セトリ当て"
        case .songGuess: "曲当て"
        case .introDon: "イントロドン"
        case .colorMatch: "メンバーカラー合わせ"
        }
    }

    // MARK: - Derived

    /// 担当アイドルの代表色 (記録・入口の記号と、次のライブにブランドの色が無いときのペンライト)。
    private var pickBrandSeed: String? { pickIdols.first?.color ?? brandsById[pickIdols.first?.brandId ?? ""]?.color }

    // MARK: - Helpers


    /// 最近見た項目を local カタログから解決して詳細シートを開く。見つからなければ何もしない。
    private func openRecent(_ item: RecentItem) async {
        switch item.kind {
        case .event:
            if let event = try? await AppContainer.shared.eventReading.event(id: item.entityId) { sheetDestination = .event(event) }
        case .song:
            if let song = try? await AppContainer.shared.songReading.song(id: item.entityId) { sheetDestination = .song(song) }
        case .idol:
            if let idol = try? await AppContainer.shared.idolReading.idol(id: item.entityId) { sheetDestination = .idol(idol) }
        }
    }

    // MARK: - Data Loading

    private func loadAll() async {
        // お題は通信の待ちが長いので、ほかの読み込みを待たせない (並べて走らせる)。
        async let poll: Void = loadActivePoll()
        await loadLocal()
        await loadNextLive()
        await loadServerActivity()
        await poll
    }

    /// 開催中のお題から1件を先頭カードに出す (誰でも閲覧可)。
    /// ユーザーがまだ投票していないお題を優先し、その中からランダムで選ぶ
    /// (毎回違うお題に触れてもらう導線)。全部投票済み/匿名なら全体からランダム。
    /// 今出しているお題がまだ出せるなら替えない (読み直しのたびにカードが入れ替わらない)。
    /// 読めなかったときは今のカードをそのまま残す。
    private func loadActivePoll() async {
        guard let polls = try? await AppContainer.shared.communityVoting.polls(status: "active") else {
            if activePoll == nil { pollPhase = .failed }
            return
        }
        // 票を使い切ったお題は出さず、未投票を優先してその中からランダム。出すものが無ければ nil。
        // 選び方の規則はコア (`featuredPollIndex`)。匿名は myVoteCount=nil=0 扱いなので常に対象。
        let current = activePoll.flatMap { cur in polls.firstIndex { $0.id == cur.id } }.map { UInt32($0) }
        let picked = featuredPollIndex(
            myVoteCounts: polls.map { UInt32(max(0, $0.myVoteCount ?? 0)) },
            current: current,
            seed: UInt64.random(in: .min ... .max))
        activePoll = picked.flatMap { polls.indices.contains(Int($0)) ? polls[Int($0)] : nil }
        pollPhase = polls.isEmpty ? .none : .allVoted
        FeaturedPollCache.save(activePoll)
    }

    /// ローカル DB から担当を読む (記録の数は MyRecordsModel)。
    private func loadLocal() async {
        do {
            let brands = try await AppContainer.shared.brandReading.brands()
            brandsById = Dictionary(uniqueKeysWithValues: brands.map { ($0.id, $0) })

            let mark = AppContainer.shared.markReading
            let pickIds = try await mark.markedEntityIds(entity: .idol, kind: .myPick)
            pickIdols = try await AppContainer.shared.idolReading.idols(ids: pickIds)

        } catch {
            Logger.database.error("load_failed produce_local: \(error.localizedDescription)")
        }
    }

    /// 参加予定 (公演 / イベントの参加マーク) かお気に入りのイベントのうち、
    /// 今日以降でいちばん早い公演を 1 件。「今日以降でいちばん早い」はコア (`nextShowIndex`)。
    private func loadNextLive() async {
        let c = AppContainer.shared
        let today = JSTDay.today()
        do {
            let attendedShowIds = Set(try await c.markReading.markedEntityIds(entity: .show, kind: .attended))
            let attendedEventIds = Set(try await c.markReading.markedEntityIds(entity: .event, kind: .attended))
            let wholeEventIds = attendedEventIds.union(try await c.markReading.markedEntityIds(entity: .event, kind: .favorite))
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
                return
            }
            let (show, event) = candidates[Int(i)]
            let planned = attendedShowIds.contains(show.id) || attendedEventIds.contains(event.id)
            // 何日後かはコア (`attendanceStatus`)。お気に入りだけなら参加予定とは言わない。
            let status = attendanceStatus(attendedShowDates: [show.date], eventShowDates: [], eventMarked: false, today: today)
            nextLive = NextLive(show: show, event: event, isPlanned: planned, daysUntil: status.daysUntil)
        } catch {
            Logger.database.error("load_failed produce_next_live: \(error.localizedDescription)")
        }
    }

    /// 記録の数 (ローカルとサーバー)。
    private func loadServerActivity() async {
        await MyRecordsModel.shared.load()
    }
}

// MARK: - 次のライブ

/// 「次のライブ」カードに出す 1 公演。
struct NextLive: Equatable {
    let show: Show
    let event: Event
    /// 参加予定 (公演 / イベントの参加マーク)。false ならお気に入りのライブ。
    let isPlanned: Bool
    /// 公演まで何日か (0 = 今日)。日付が年・月までしか無い公演では nil。
    let daysUntil: UInt32?
}

// MARK: - お題のカードの状態と手元の控え

/// お題のカードを出せないときの状態 (出せるときは `activePoll` があるので見ない)。
private enum FeaturedPollPhase {
    case loading, allVoted, none, failed

    var emptyTitle: String {
        switch self {
        case .allVoted: "開催中のお題はすべて投票済みです"
        case .failed: "お題を読み込めませんでした"
        case .loading, .none: "いま開催中のお題はありません"
        }
    }

    var emptySubtitle: String {
        switch self {
        case .allVoted: "結果や締め切ったお題は一覧から見られます"
        case .failed: "下に引っぱると読み直します"
        case .loading, .none: "締め切ったお題の結果や、新しいお題づくりは一覧から"
        }
    }
}

/// 先頭のお題を手元に 1 件だけ控える。起動直後に読み込みを待たずカードを出すため。
/// 締め切りを過ぎた控えは出さない。
private enum FeaturedPollCache {
    private static let key = "produce.featuredPoll.v1"

    static func load() -> Poll? {
        guard let data = UserDefaults.standard.data(forKey: key),
              let poll = try? JSONDecoder().decode(Poll.self, from: data),
              poll.endsAt > Date() else { return nil }
        return poll
    }

    static func save(_ poll: Poll?) {
        if let poll, let data = try? JSONEncoder().encode(poll) {
            UserDefaults.standard.set(data, forKey: key)
        } else {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }
}
