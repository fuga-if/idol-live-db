import SwiftUI

/// Pデスク (tab4)。日ごとの見出しで新しい順のフィード (次のライブも予定の行として流す)
/// (公式ニュース・動画・予定・ノート・アプリの更新・投票の依頼・担当の誕生日)。
/// 中身と既読は `PDeskModel` (タブの未読の印と同じもの)。何をどの順に出すか・未読かはコア (`p_desk.rs`)。
/// 担当・P名刺・記録・遊ぶ・しらべる・みんな は左上の自分のアイコンから出る横メニュー (SideMenuView)。
struct PDeskView: View {
    @Environment(AppDatabase.self) private var database
    @Environment(CloudKitSyncEngine.self) private var syncEngine
    @Environment(\.openURL) private var openURL

    @State private var model = PDeskModel.shared
    @State private var gacha = GachaStore.shared
    @State private var gachaArts = GachaArtStore.shared
    /// いま画面に見えている行 (しばらく見えていたら既読にする)。
    @State private var visibleIds: Set<String> = []

    @State private var sheetDestination: DetailDestination?
    @State private var navPath = NavigationPath()
    @State private var showInbox = false
    @State private var inboxStore = AnnouncementStore.shared

    var body: some View {
        NavigationStack(path: $navPath) {
            // 種類の切り替えとブランドの行は、流しても上に残す (紙の地に下端の細い罫線。ぼかしやガラスは敷かない)。
            // 一覧 (スクロール) の外に縦に積む。safeAreaInset に入れると、帯の中の横スクロール (切り替え) が
            // 上の安全域の分だけ中身を下げてしまい、実機で切り替えが一覧の上に重なった (2026-12-07)。
            VStack(spacing: 0) {
                pinnedHeader
                ImasPage {
                    gachaEntry
                    feedSection
                }
            }
            .background(DS.bg.ignoresSafeArea())
            .sideMenuRoot()
            .navigationTitle(String(localized: L10n.Produce.title))
            // 頭を固定したので大きい題は畳む (大きい題と固定の帯が並ぶと題が出なくなる)。
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        AppAnalytics.tap("p_desk.open_inbox")
                        showInbox = true
                    } label: {
                        Image(systemName: inboxStore.unreadCount > 0 ? "bell.badge.fill" : "bell")
                            .symbolRenderingMode(inboxStore.unreadCount > 0 ? .multicolor : .monochrome)
                    }
                    .accessibilityLabel(inboxStore.unreadCount > 0 ? String(localized: L10n.Produce.inboxUnreadA11y(count: inboxStore.unreadCount)) : String(localized: L10n.Produce.inboxA11y))
                    Menu {
                        Button {
                            AppAnalytics.tap("p_desk.read_all")
                            Task { await model.markAllRead() }
                        } label: {
                            Label(String(localized: L10n.Produce.readAll), systemImage: "checkmark.circle")
                        }
                        .disabled(model.unreadCount == 0)
                    } label: {
                        Image(systemName: "ellipsis")
                    }
                    .accessibilityLabel(String(localized: L10n.Produce.menuA11y))
                }
            }
            .sheet(isPresented: $showInbox) { InboxView() }
            .navigationDestination(for: MyRecordRoute.self) { route in
                MyRecordDestination(route: route) { sheetDestination = $0 }
            }
            // お題 (PollListView) は自前スタックを持たないので、ここ (親の 1 スタック) に行き先を登録する。
            .navigationDestination(for: PollRoute.self) { PollRouteView(route: $0) }
            .sheet(item: $sheetDestination) { dest in
                DetailSheetView(destination: dest).environment(database)
            }
            .refreshable {
                await syncEngine.performIncrementalSync(database: database)
                await model.load()
            }
            .task { await model.load() }
            .task {
                await gachaArts.loadEntry()
                await gacha.refreshEntry()
            }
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

    // MARK: - 固定の頭 (種類の切り替え・ブランド)

    private var pinnedHeader: some View {
        VStack(alignment: .leading, spacing: DS.Space.gapTight) {
            ImasTabs(options: pDeskFilterOptions().map(\.filter), selection: $model.filter) { f in
                pDeskFilterOptions().first { $0.filter == f }?.label ?? ""
            }
            brandMenu
        }
        .padding(.horizontal, DS.Space.screen)
        .padding(.bottom, DS.Space.gapTight)
        .background(DS.bg)
        .overlay(alignment: .bottom) { ImasRowDivider() }
    }

    // MARK: - 称号ガチャ

    /// いちばん上の称号ガチャの入口。種類を絞っているときは出さない。
    @ViewBuilder
    private var gachaEntry: some View {
        if model.filter == .all {
            ImasGachaEntryCard(art: gachaArts.entry.prefix(8).map(gachaArts.art), isFree: gacha.dailyFree,
                               balance: gacha.points?.balance) {
                AppAnalytics.tap("p_desk.gacha")
                SideMenuState.shared.destination = .gacha
            }
        }
    }

    // MARK: - フィード

    private var feedSection: some View {
        VStack(alignment: .leading, spacing: DS.Space.gap) {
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
                        Text(model.isLoadingMore ? String(localized: L10n.Produce.loading) : String(localized: L10n.Produce.loadMore)).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.imas(.secondary, size: .medium))
                    .disabled(model.isLoadingMore)
                }
            } else {
                ImasLoadingState().padding(.vertical, DS.Space.section)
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
            Section {
                Button(String(localized: L10n.Produce.filterAllBrands)) { model.setBrands([]) }
                Button(String(localized: L10n.Produce.filterMyBrands)) { model.setBrands(nil) }
            }
        } label: {
            ImasDeskBrandFilterLabel(brands: chosen.map { .init(id: $0.id, label: $0.label, hex: $0.color) })
        }
        .accessibilityLabel(String(localized: L10n.Produce.filterA11y))
        .accessibilityValue(chosen.isEmpty ? String(localized: L10n.Produce.filterAllA11y) : chosen.map(\.label).joined(separator: "、"))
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
}
