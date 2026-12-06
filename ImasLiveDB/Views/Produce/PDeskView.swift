import SwiftUI

/// Pデスク (tab4)。いちばん上に次のライブの札を固定し、その下に日ごとの見出しで新しい順のフィード
/// (公式ニュース・動画・予定・ノート・アプリの更新・投票の依頼・担当の誕生日)。
/// 中身と既読は `PDeskModel` (タブの未読の印と同じもの)。何をどの順に出すか・未読かはコア (`p_desk.rs`)。
/// 担当・P名刺・記録・遊ぶ・しらべる・みんな は左上の自分のアイコンから出る横メニュー (SideMenuView)。
struct PDeskView: View {
    @Environment(AppDatabase.self) private var database
    @Environment(CloudKitSyncEngine.self) private var syncEngine
    @Environment(\.openURL) private var openURL

    @State private var model = PDeskModel.shared
    /// いま画面に見えている行 (しばらく見えていたら既読にする)。
    @State private var visibleIds: Set<String> = []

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
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        AppAnalytics.tap("p_desk.open_inbox")
                        showInbox = true
                    } label: {
                        Image(systemName: inboxStore.unreadCount > 0 ? "bell.badge.fill" : "bell")
                            .symbolRenderingMode(inboxStore.unreadCount > 0 ? .multicolor : .monochrome)
                    }
                    .accessibilityLabel(inboxStore.unreadCount > 0 ? "お知らせ (未読\(inboxStore.unreadCount)件)" : "お知らせ")
                    Menu {
                        Button {
                            AppAnalytics.tap("p_desk.read_all")
                            Task { await model.markAllRead() }
                        } label: {
                            Label("すべて既読にする", systemImage: "checkmark.circle")
                        }
                        .disabled(model.unreadCount == 0)
                    } label: {
                        Image(systemName: "ellipsis")
                    }
                    .accessibilityLabel("Pデスクのメニュー")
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
                await model.load()
            }
            .task { await model.load() }
            .onAppear { model.beginVisit() }
            // 設定の担当ブランドが変わったら、絞り込みの既定も変わる。
            .onReceive(NotificationCenter.default.publisher(for: .brandRolesChanged)) { _ in
                Task { await model.rebuild() }
            }
            .onDisappear { model.endVisit() }
            .onChange(of: syncEngine.state) {
                if case .completed = syncEngine.state { Task { await model.load() } }
            }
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
        if let next = model.nextLive {
            VStack(alignment: .leading, spacing: DS.Space.gap) {
                ImasTicket(
                    label: next.isPlanned ? "参加予定" : "お気に入り",
                    imprint: next.isPlanned ? "ADMIT ONE" : nil,
                    title: eventDisplayName(next.event.name),
                    metaImprint: dateLabel(date: next.show.date, today: JSTDay.today()),
                    meta: (!next.show.name.isEmpty && next.show.name != next.event.name) ? next.show.name : nil,
                    seed: next.event.brandId.flatMap { model.brandsById[$0]?.color } ?? pickBrandSeed,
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
            ImasTabs(options: pDeskFilterOptions().map(\.filter), selection: $model.filter) { f in
                pDeskFilterOptions().first { $0.filter == f }?.label ?? ""
            }
            brandMenu
            if let desk = model.desk {
                if desk.days.isEmpty {
                    ImasCard {
                        Text(desk.emptyMessage ?? "").imasText(.note).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                ForEach(desk.days, id: \.title) { day in
                    ImasDeskDayHeader(title: day.title, sub: day.sub)
                    ImasCardList {
                        ForEach(Array(day.items.enumerated()), id: \.element.id) { index, item in
                            if item.markerAbove { ImasReadMarker() }
                            Group {
                                if item.kind == .video, case .artwork(let url, _, _) = item.leading {
                                    ImasDeskVideoRow(
                                        kicker: item.kicker, title: item.title,
                                        thumbnailURL: url.flatMap(URL.init(string:)),
                                        showsDivider: index > 0 && !item.markerAbove,
                                        isUnread: model.isUnread(item),
                                        action: { open(item) }
                                    )
                                } else {
                                ImasDeskRow(
                                    kicker: item.kicker, accentHex: item.accentColor, title: item.title,
                                    detail: item.detail, showsDivider: index > 0 && !item.markerAbove,
                                    isUnread: model.isUnread(item),
                                    action: { open(item) }
                                ) {
                                    leading(item)
                                }
                                }
                            }
                            .onAppear { sawRow(item) }
                            .onDisappear { visibleIds.remove(item.id) }
                        }
                    }
                }
                if let more = desk.moreDays, !desk.days.isEmpty {
                    Button {
                        AppAnalytics.tap("p_desk.more")
                        Task { await model.loadMore(days: more) }
                    } label: {
                        Text(model.isLoadingMore ? "読み込んでいます" : "もっと前を見る").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.imas(.secondary, size: .medium))
                    .disabled(model.isLoadingMore)
                }
            } else {
                ProgressView().frame(maxWidth: .infinity).padding(.vertical, DS.Space.section)
            }
        }
    }

    /// ブランドの絞り込み (選んでいるブランドの色の棒と短い名前。押すと選ぶメニュー)。
    private var brandMenu: some View {
        let chosen = model.brandOptions.filter { model.brandIds.contains($0.id) }
        return Menu {
            ForEach(model.brandOptions, id: \.id) { b in
                Button {
                    AppAnalytics.tap("p_desk.brand")
                    model.toggleBrand(b.id)
                } label: {
                    if model.brandIds.contains(b.id) { Label(b.label, systemImage: "checkmark") } else { Text(b.label) }
                }
            }
            Divider()
            Button("すべてのブランド") { model.setBrands([]) }
            Button("担当ブランドに合わせる") { model.setBrands(nil) }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "line.3.horizontal.decrease").font(.imasScaled(13, weight: .semibold)).foregroundStyle(DS.ink2)
                if chosen.isEmpty {
                    Text("すべてのブランド").imasText(.meta, color: DS.ink2)
                } else {
                    ForEach(chosen, id: \.id) { b in
                        HStack(spacing: 4) {
                            Rectangle().fill(Color(hexString: b.color, default: DS.ink)).frame(width: 3, height: 11)
                            Text(b.label).imasText(.meta, color: DS.ink)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .lineLimit(1)
            .padding(.horizontal, 4)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("ブランドを絞る")
        .accessibilityValue(chosen.isEmpty ? "すべて" : chosen.map(\.label).joined(separator: "、"))
    }

    /// 行が見えた。しばらく見えたままなら既読 (流し読みで既読になり、素通りでは既読にならない)。
    private func sawRow(_ item: PDeskItem) {
        guard item.marksReadOnView, model.isUnread(item) else { return }
        visibleIds.insert(item.id)
        Task {
            try? await Task.sleep(for: .seconds(pDeskReadAfterSeconds()))
            if visibleIds.contains(item.id) { model.markRead(item) }
        }
    }

    @ViewBuilder
    private func leading(_ item: PDeskItem) -> some View {
        switch item.leading {
        case .news:
            ImasNewsPlate()
        case .idol(let idolId):
            if let idol = model.pickIdols.first(where: { $0.id == idolId }) {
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
        case .radio: "radio"
        case .stream: "play.tv"
        case .game: "gamecontroller"
        case .goods: "bag"
        case .calendar: "calendar"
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
        model.markRead(item)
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

    private var pickBrandSeed: String? {
        model.pickIdols.first?.color ?? model.brandsById[model.pickIdols.first?.brandId ?? ""]?.color
    }
}
