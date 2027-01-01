import SwiftUI

struct EventListView: View {
    @Environment(AppDatabase.self) private var database
    @Environment(CloudKitSyncEngine.self) private var syncEngine
    @AppStorage("events_show_empty") private var showEmptyEvents = false
    /// ライブ一覧をバナーのカードで並べる (マイページの表示の設定)。
    @AppStorage("events_banner_cards") private var bannerCards = false
    /// 除外する kind の rawValue を CSV で保存。デフォルトは全種類表示 (空文字列)。
    @AppStorage("events_excluded_kinds") private var excludedKindsRaw: String = ""
    /// 参加状態フィルタ ("all" / "attended" / "not_attended")
    @AppStorage("events_attendance_filter") private var attendanceFilter: String = "all"
    @AppStorage("events_require_favorite") private var requireFavorite: Bool = false
    @AppStorage("events_require_note") private var requireNote: Bool = false
    /// 会場絞り込み (venue_id。空 = 絞り込みなし)。会場は show 単位なので VM 側で event_id に逆引きされる。
    /// 名前ではなく ID で持つので、会場が改名しても絞り込みが外れない。
    @AppStorage("events_venue_id") private var venueFilter: String = ""
    /// 会場チップに現行名を出すためのマスタ。
    @State private var venueDirectory: VenueDirectory = .empty
    /// 0=今後の予定 / 1=開催済み。本日開催は保存しない (翌日に無いタブを選んだ状態になるため)。
    @AppStorage("events_time_filter") private var timeFilter: Int = 0
    /// 本日開催を選んでいるか。
    @State private var showsToday = false
    /// 起動して最初のタブを決めたか (本日開催がある日は本日開催から。その後に人が選んだタブは変えない)。
    @State private var didChooseTab = false
    /// 本日開催で「曲名を見る」を押した公演 (公演 id の改行区切り。この端末で開いたままにする)。
    @AppStorage("live_today_revealed_shows") private var revealedShowsRaw = ""
    #if DEBUG || LIVE_CLOCK_PREVIEW
    /// 差し替えた日時 (設定 › 開発者向け)。変わったら一覧を組み直す。
    @AppStorage(LiveClock.storageKey) private var clockOverride = ""
    #endif

    @State private var navPath = NavigationPath()
    @State private var vm = EventListViewModel()
    @State private var selectedBrandIds: Set<String> = []
    @State private var showFilterSheet = false
    @State private var searchText = EventListView.initialSearchText()
    /// タブを跨いだ検索の引き継ぎ (「他のタブに N 件」の受け側)。
    @State private var crossTab = CrossTabSearch.shared
    /// 絞り込みに実際に使う検索語 (searchText を落ち着いてから反映する)。
    ///
    /// 日本語 IME の変換中は 1 打鍵ごとに未確定文字が差し替わり、そのたびに
    /// 一覧が「全件 ⇄ 0 件 ⇄ 数件」と作り直される。年グループ (見出し + カード) を
    /// 伴うこの一覧はその振動で描画が破綻し、スクロールすると主スレッドが戻らなくなる。
    /// 変換が落ち着くまで作り直しを待たせてこの振動自体を消す。
    @State private var appliedSearchText = ""
    /// 受付中のチケットの欄を全部開いているか (畳んでいるときは締切の近い数件だけ)。
    @State private var openSalesExpanded = false
    /// 見られるアーカイブの欄を全部開いているか。
    @State private var openArchivesExpanded = false
    @State private var todayModel = LiveTodayModel()
    /// 見た記録の書き込み (公演の画面の参加レポと同じもの)。
    @State private var report = ShowReportController()
    @State private var declinedShowIds: Set<String> = []
    @State private var bannerViewer: BannerTarget?
    @State private var sheetDestination: DetailDestination?
    /// 見た公演のますの長押しから開く、参加の記録のシート。
    @State private var attendanceTarget: AttendanceTarget?
    @State private var showVoteLogin = false
    /// 開催済みで、いま見えている年 (年の帯で太くする)。
    @State private var currentYear: String?
    @State private var listHeight: CGFloat = 0
    /// 一覧の中の年の帯が上へ流れたか (流れたら上に貼り付ける)。
    @State private var yearStripPassed = false
    @AppStorage(PerformerNamePref.storageKey) private var performerNameRaw = PerformerNamePref.defaultRaw
    @Environment(\.scenePhase) private var scenePhase
    /// 新規イベント作成 sheet。
    @State private var showEventCreate = false
    /// 未ログイン時のログイン誘導 sheet。ログイン後に新規作成を再開する。
    @State private var showLoginPrompt = false

    private var excludedKinds: Set<EventKind> {
        Set(excludedKindsRaw.split(separator: ",")
            .compactMap { EventKind(rawValue: String($0)) })
    }

    private var activeFilterCount: Int {
        (selectedBrandIds.isEmpty ? 0 : 1)
        + (excludedKinds.isEmpty ? 0 : 1)
        + (attendanceFilter == "all" ? 0 : 1)
        + (requireFavorite ? 1 : 0)
        + (requireNote ? 1 : 0)
        + (venueFilter.isEmpty ? 0 : 1)
    }

    private var brandsKey: String {
        selectedBrandIds.isEmpty ? "all" : selectedBrandIds.sorted().joined(separator: ",")
    }

    /// フィルタ状態をまとめた識別子（task(id:) 用）
    /// 再計算のトリガーキー。絞り込み条件を足したらここにも必ず含める
    /// (含め忘れると、シートで条件を変えても一覧が旧い結果のまま残る)。
    private var filterKey: String {
        "\(brandsKey)_\(excludedKindsRaw)_\(showEmptyEvents)_\(appliedSearchText)_\(attendanceFilter)_\(requireFavorite)_\(requireNote)_\(venueFilter)_\(revealedShowsRaw)_\(UserMarkService.shared.liveListToken)"
    }

    /// 公演の画面を、タブを選んで開く。
    private struct ShowRoute: Hashable {
        let show: Show
        let tab: ShowPageTab
    }

    private struct BannerTarget: Identifiable {
        let url: URL
        var id: String { url.path }
    }

    private struct AttendanceTarget: Identifiable {
        let event: Event
        let shows: [Show]
        var id: String { event.id }
    }

    /// 出すタブ。本日開催は今日の公演がある日だけ。
    private var tabs: [LiveTab] { vm.hasToday ? [.today, .upcoming, .past] : [.upcoming, .past] }

    private var currentTab: LiveTab {
        if showsToday && vm.hasToday { return .today }
        return timeFilter == 1 ? .past : .upcoming
    }

    private func select(_ tab: LiveTab) {
        showsToday = tab == .today
        switch tab {
        case .today: break
        case .upcoming: timeFilter = 0
        case .past: timeFilter = 1
        }
    }

    private static func label(_ tab: LiveTab) -> String {
        switch tab {
        case .today: return String(localized: L10n.Events.listToday)
        case .upcoming: return String(localized: L10n.Events.listUpcoming)
        case .past: return String(localized: L10n.Events.listPast)
        }
    }

    private var tabSelection: Binding<Int> {
        Binding(
            get: { tabs.firstIndex(of: currentTab) ?? 0 },
            set: { index in
                guard tabs.indices.contains(index) else { return }
                AppAnalytics.tap("event_list.tab.\(tabs[index])")
                didChooseTab = true
                select(tabs[index])
            }
        )
    }

    /// 起動して最初に開いたとき、本日開催がある日は本日開催を選ぶ。
    private func chooseInitialTab() {
        guard !didChooseTab, !vm.isLoading else { return }
        didChooseTab = true
        showsToday = vm.hasToday
    }

    /// 「見た公演」を選んでいるか。絞り込みシートの参加の条件と同じ値を読み書きする。
    private var showsSeenOnly: Bool { attendanceFilter == "attended" }

    /// 一覧の 1 行ぶんの表示単位。見出しと行を 1 本の `ForEach` に平らに並べる。
    ///
    /// 以前は `ForEach(年グループ) { VStack { 見出し; ImasCardList { ForEach(行) } } }` と
    /// 入れ子にしていたが、この構造だと実機で一覧をスクロールした瞬間に主スレッドが
    /// 戻らなくなった (角丸クリップ付きコンテナに包まれた入れ子 `ForEach` の高さ計算が破綻する)。
    /// 楽曲・アイドル一覧が平坦な `ForEach` で無事だったこと、見出しを外すと再現しなくなることの
    /// 両方から特定した。面は行ごとに角を描き分けて (`imasStubListRow`) 1 つに見せる。
    private enum ListItem: Identifiable {
        case year(String)
        case row(LiveListRow, index: Int, count: Int)
        case tiles(LiveListRow, LiveListRow?)

        var id: String {
            switch self {
            case .year(let year): "year_\(year)"
            case .row(let row, _, _): row.id
            case .tiles(let left, _): "tile_\(left.id)"
            }
        }
    }

    private func rowItems(_ groups: [LiveYearGroup]) -> [ListItem] {
        var items: [ListItem] = []
        for group in groups {
            items.append(.year(group.year))
            for (index, row) in group.rows.enumerated() {
                items.append(.row(row, index: index, count: group.rows.count))
            }
        }
        return items
    }

    /// 見た公演のます (1 行に 2 つ)。
    private var seenGroups: [LiveYearGroup] {
        vm.lists.past.compactMap { group in
            let rows = group.rows.filter { $0.seen != nil }
            return rows.isEmpty ? nil : LiveYearGroup(year: group.year, rows: rows)
        }
    }

    private func tileItems(_ groups: [LiveYearGroup]) -> [ListItem] {
        var items: [ListItem] = []
        for group in groups {
            items.append(.year(group.year))
            for i in stride(from: 0, to: group.rows.count, by: 2) {
                let right: LiveListRow? = i + 1 < group.rows.count ? group.rows[i + 1] : nil
                items.append(.tiles(group.rows[i], right))
            }
        }
        return items
    }

    /// brand_id → ブランドカラー hex / 表示名の引き当て表。
    ///
    /// ⚠️ 計算プロパティのままだと `ForEach` の中から引くたびに全ブランドから辞書を
    /// 作り直す (= 行数ぶん再構築されてスクロールが重くなる)。`vm.brands` が変わった
    /// ときだけ作り直すよう 1 つにまとめてキャッシュする。
    private struct BrandLookup {
        var color: [String: String] = [:]
        var name: [String: String] = [:]
    }
    @State private var brandLookup = BrandLookup()

    /// 起動時に入れておく検索語 (撮影用。DEBUG の `INITIAL_EVENT_SEARCH`)。通常は空。
    static func initialSearchText() -> String {
        #if DEBUG
        return ProcessInfo.processInfo.environment["INITIAL_EVENT_SEARCH"] ?? ""
        #else
        return ""
        #endif
    }

    private var brandColorMap: [String: String] { brandLookup.color }
    private var brandNameMap: [String: String] { brandLookup.name }

    private func rebuildBrandLookup() {
        brandLookup = BrandLookup(
            color: Dictionary(uniqueKeysWithValues: vm.brands.compactMap { b in
                b.color.map { (b.id, $0) }
            }),
            name: Dictionary(uniqueKeysWithValues: vm.brands.map { ($0.id, $0.shortName) }))
    }

    /// View 側の選択状態 + マーク集合 (UserMarkService 参照は @Observable 観測のため View 文脈) を
    /// 純粋 UseCase 用の絞り込み条件へまとめる。
    private var filterContext: EventFilterContext {
        let markService = UserMarkService.shared
        var ctx = EventFilterContext(
            selectedBrandIds: selectedBrandIds,
            excludedKinds: excludedKinds,
            searchText: appliedSearchText,
            attendanceFilter: attendanceFilter)
        // attendedEventIds は VM.rebuild が show→event 逆引きで非同期解決するため、ここでは設定しない。
        if requireFavorite {
            ctx.requireFavorite = true
            ctx.favoriteIds = Set(markService.allMarked(kind: .favorite, entity: .event))
        }
        if requireNote {
            ctx.requireNote = true
            ctx.noteIds = Set(markService.allMarked(kind: .note, entity: .event))
        }
        // venueEventIds は VM.rebuild が show→event 逆引きで非同期解決するため、ここでは名前だけ渡す。
        ctx.venue = venueFilter
        return ctx
    }

    /// VM へ渡す問い合わせ条件 (絞り込み + 端末の印)。
    private var listQuery: EventListQuery {
        EventListQuery(filter: filterContext, marks: UserMarkService.shared.liveMarks(),
                       revealedShowIds: revealedShowsRaw.split(separator: "\n").map(String.init))
    }

    /// 畳んだときに出す受付中の件数。
    private static let openSalesCollapsedLimit = 3

    // MARK: - 今後の予定

    @ViewBuilder
    private var upcomingRows: some View {
        if let next = vm.lists.nextPlanned, let event = vm.event(id: next.eventId) {
            ImasTicket(
                label: String(localized: L10n.Events.listNextPlanned), imprint: nil,
                title: rowTitle(event, leg: next.legName),
                meta: [next.dateLine, next.venue].compactMap { $0 }.joined(separator: "\n"),
                brand: BrandColors.hex(for: event.brandId),
                countdown: next.daysLeft.map { .init(value: "\($0)", unit: String(localized: $0 == 1 ? L10n.Events.listDaysUnitOne : L10n.Events.listDaysUnit)) },
                banner: EventBannerService.shared.bannerURL(for: event.id)
            ) { openShow(id: next.showId) }
            .padding(.horizontal, ImasQuiet.groupInset)
            .quietRow(top: ImasQuiet.groupTop)
        }
        openSalesRows
        if vm.lists.upcoming.isEmpty {
            emptyState.quietRow()
        } else {
            listRows(rowItems(vm.lists.upcoming))
        }
        openArchivesRows
    }

    /// 受付中のチケット: 全ライブ横断の「いま申し込める」受付を締切の近い順に。
    /// 押すとそのライブの詳細へ (受付の詳細・申込リンクはそこにある)。
    @ViewBuilder
    private var openSalesRows: some View {
        let sales = vm.openSales
        if !sales.isEmpty {
            let shown = openSalesExpanded ? sales : Array(sales.prefix(Self.openSalesCollapsedLimit))
            let hasMore = sales.count > Self.openSalesCollapsedLimit
            ImasQuietSectionHeader(String(localized: L10n.Events.listOpenSales), trailing: Text(display: .key(L10n.Events.count(count: sales.count))))
                .quietRow(top: ImasQuiet.sectionTop, bottom: ImasQuiet.captionGap)
            ForEach(Array(shown.enumerated()), id: \.element.sale.id) { index, open in
                let application = firstApplication(saleIds: open.saleIds)
                Button { openEvent(id: open.sale.eventId) } label: {
                    ImasQuietInfoCell(
                        title: eventDisplayName(open.sale.eventName),
                        lines: [saleLine(open, application), open.showDaysLabel].compactMap { $0 },
                        // 申し込み済みなら締切より当落発表を見せる (もう急ぐ必要がない)。
                        due: application == nil ? open.dueLabel : open.resultDayLabel.map { String(localized: L10n.Events.listResultDue(date: $0)) },
                        isUrgent: application == nil && open.isUrgent)
                }
                .buttonStyle(.plain)
                .imasQuietDivider(index > 0, leading: ImasQuiet.cellInset)
                .imasQuietSegment(isFirst: index == 0, isLast: !hasMore && index == shown.count - 1)
                .quietRow()
            }
            if hasMore {
                ImasDisclosureRow(
                    title: openSalesExpanded ? String(localized: L10n.Events.listCollapse) : String(localized: L10n.Events.listMoreSales),
                    count: openSalesExpanded ? nil : String(localized: L10n.Events.count(count: sales.count - Self.openSalesCollapsedLimit)),
                    isExpanded: $openSalesExpanded
                )
                .imasQuietDivider(leading: ImasQuiet.cellInset)
                .imasQuietSegment(isFirst: false, isLast: true)
                .quietRow()
            }
        }
    }

    /// `最速先行　申込済み`。
    private func saleLine(_ open: OpenTicketSale, _ application: TicketApplication?) -> String {
        guard let application else { return open.nameLabel }
        return "\(open.nameLabel)\u{3000}\(ticketApplicationLabel(kind: open.sale.kind, application: application))"
    }

    /// 見られるアーカイブ: 全ライブ横断の「いま見逃し配信が見られる」公演を終わりの近い順に。
    /// 押すとそのライブの詳細へ (公演の価格の行に期間と配信の券種がある)。
    @ViewBuilder
    private var openArchivesRows: some View {
        let archives = vm.openArchives
        if !archives.isEmpty {
            let shown = openArchivesExpanded ? archives : Array(archives.prefix(Self.openSalesCollapsedLimit))
            let hasMore = archives.count > Self.openSalesCollapsedLimit
            ImasQuietSectionHeader(String(localized: L10n.Calendar.ticketArchives), trailing: Text(display: .key(L10n.Events.count(count: archives.count))))
                .quietRow(top: ImasQuiet.sectionTop, bottom: ImasQuiet.captionGap)
            ForEach(Array(shown.enumerated()), id: \.element.showIds) { index, archive in
                Button { openEvent(id: archive.eventId) } label: {
                    ImasQuietInfoCell(
                        title: eventDisplayName(archive.eventName),
                        lines: [archive.showLabels.joined(separator: "・")].filter { !$0.isEmpty },
                        due: archive.dueLabel, isUrgent: archive.isUrgent)
                }
                .buttonStyle(.plain)
                .imasQuietDivider(index > 0, leading: ImasQuiet.cellInset)
                .imasQuietSegment(isFirst: index == 0, isLast: !hasMore && index == shown.count - 1)
                .quietRow()
            }
            if hasMore {
                ImasDisclosureRow(
                    title: openArchivesExpanded ? String(localized: L10n.Events.listCollapse) : String(localized: L10n.Events.listMoreArchives),
                    count: openArchivesExpanded ? nil : String(localized: L10n.Events.count(count: archives.count - Self.openSalesCollapsedLimit)),
                    isExpanded: $openArchivesExpanded
                )
                .imasQuietDivider(leading: ImasQuiet.cellInset)
                .imasQuietSegment(isFirst: false, isLast: true)
                .quietRow()
            }
        }
    }

    /// まとめた受付 id 群のうち、最初に見つかった申込記録。
    private func firstApplication(saleIds: [String]) -> TicketApplication? {
        for id in saleIds {
            if let application = UserMarkService.shared.ticketApplication(saleId: id) {
                return application
            }
        }
        return nil
    }

    // MARK: - 開催済み

    nonisolated private static let listSpace = "live_list"
    /// 年の見出しを、上に貼り付いた年の帯 (高さ 48) のすぐ下に止めるときの、見出しの行の上端の位置。
    nonisolated private static let yearHeaderStop: CGFloat = 26
    /// 年の見出しの行の高さの目安 (上の余白を含む)。
    nonisolated private static let yearHeaderHeight: CGFloat = 50

    @ViewBuilder
    private func pastRows(proxy: ScrollViewProxy) -> some View {
        ImasSegmented(options: [false, true], selection: Binding(
            get: { showsSeenOnly },
            set: { seen in
                AppAnalytics.tap("event_list.past_\(seen ? "seen" : "all")")
                attendanceFilter = seen ? "attended" : "all"
            }
        )) { $0 ? String(localized: L10n.Events.listSeen) : String(localized: L10n.Events.listAll) }
            .padding(.horizontal, ImasQuiet.headInset)
            .quietRow(top: ImasQuiet.recordTop)
        let groups = pastGroups
        if groups.isEmpty {
            emptyState.quietRow()
        } else {
            yearStrip(groups, proxy: proxy)
                .imasTracksScrolledPast(in: Self.listSpace, $yearStripPassed)
                .quietRow(top: DS.Space.note)
            listRows(showsSeenOnly ? tileItems(groups) : rowItems(groups))
        }
    }

    private var pastGroups: [LiveYearGroup] { showsSeenOnly ? seenGroups : vm.lists.past }

    private func yearStrip(_ groups: [LiveYearGroup], proxy: ScrollViewProxy) -> some View {
        let years = groups.map(\.year)
        return ImasYearStrip(years: years, current: currentYear.flatMap { years.contains($0) ? $0 : nil } ?? years.first) { year in
            AppAnalytics.tap("event_list.year")
            currentYear = year
            // `scrollTo` の anchor は割合でしか渡せないので、止めたい高さから割り戻す。
            let y = Self.yearHeaderStop / max(listHeight - Self.yearHeaderHeight, 1)
            proxy.scrollTo("year_\(year)", anchor: UnitPoint(x: 0, y: y))
        }
    }

    /// 年の見出しが帯の下端をまたいだら、いまの年を替える (下へ送ればその年、戻せば 1 つ前の年)。
    private func trackYear(_ year: String, passed: Bool) {
        guard currentTab == .past else { return }
        if passed {
            currentYear = year
        } else if currentYear == year {
            let years = pastGroups.map(\.year)
            if let index = years.firstIndex(of: year), index > 0 { currentYear = years[index - 1] }
        }
    }

    // MARK: - 行

    private func rowTitle(_ event: Event, leg: String?) -> String {
        [eventDisplayName(event.name), leg].compactMap { $0 }.joined(separator: " ")
    }

    @ViewBuilder
    private func listRows(_ items: [ListItem]) -> some View {
        ForEach(items) { item in
            switch item {
            case .year(let year):
                ImasQuietSectionHeader(year)
                    .padding(.top, ImasQuiet.sectionTop)
                    .padding(.bottom, ImasQuiet.captionGap)
                    .onGeometryChange(for: Bool.self) { $0.frame(in: .named(Self.listSpace)).minY < Self.yearHeaderStop + 4 } action: {
                        trackYear(year, passed: $0)
                    }
                    .quietRow()
            case .row(let row, let index, let count):
                if let event = vm.event(id: row.eventId) {
                    eventRow(row, event: event, index: index, count: count)
                }
            case .tiles(let left, let right):
                ImasSeenTileRow {
                    tile(left)
                } right: {
                    if let right { tile(right) } else { Color.clear.frame(height: 0) }
                }
                .quietRow()
            }
        }
    }

    @ViewBuilder
    private func eventRow(_ row: LiveListRow, event: Event, index: Int, count: Int) -> some View {
        let banner = EventBannerService.shared.bannerURL(for: event.id)
        Button { openEvent(id: event.id) } label: {
            // 「ライブ一覧をバナーで並べる」では 1 件ずつのカードにする。バナーの無いライブも同じ形。
            if bannerCards {
                ImasEventBannerCard(
                    title: rowTitle(event, leg: row.legName), banner: banner, period: row.period,
                    brand: BrandColors.hex(for: event.brandId), rainbow: !event.jointBrandIdList.isEmpty)
            } else {
                stubRow(row, event: event, banner: banner).imasStubListRow(index: index, count: count)
            }
        }
        .buttonStyle(.plain)
        .listRowInsets(bannerCards
            ? EdgeInsets(top: 5, leading: ImasQuiet.groupInset, bottom: 5, trailing: ImasQuiet.groupInset) : EdgeInsets())
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
        // イベントは公演 (show) を複数束ねることがあり、参加は show 単位でしか
        // 保存できない。ここで「1 公演なら直接登録」等の判定を新設すると
        // 出し分け規則の二重管理になるので、公演ごとの参加管理は既存の
        // `EventAttendanceSheet` (EventDetailView と共有) にそのまま委ねる。
        .eventAttendanceSwipe(event: event, seed: brandColorMap[event.brandId ?? ""])
    }

    private func stubRow(_ row: LiveListRow, event: Event, banner: URL?) -> some View {
        ImasStubRow(
            date: ImasStubDate(row.date),
            title: rowTitle(event, leg: row.legName),
            subtitle: row.venue,
            brand: BrandColors.hex(for: event.brandId),
            status: row.status.map { ImasStubStatus(text: $0.text, isUrgent: $0.isUrgent) },
            seen: row.seen,
            banner: banner,
            rainbow: !event.jointBrandIdList.isEmpty
        )
    }

    /// 見た公演のます。押すとライブへ、長押しで参加の記録。
    /// (`List` の 1 行に 2 つ入るので、行全体に掛かる `contextMenu` ではなく `Menu` にする)
    @ViewBuilder
    private func tile(_ row: LiveListRow) -> some View {
        if let event = vm.event(id: row.eventId) {
            Menu {
                Button { openAttendance(event) } label: {
                    Label(String(localized: L10n.Components.attendanceAdd), systemImage: UserMarkKind.attended.icon)
                }
            } label: {
                ImasSeenTile(
                    title: rowTitle(event, leg: row.legName), caption: row.seenCaption,
                    brand: BrandColors.hex(for: event.brandId), rainbow: !event.jointBrandIdList.isEmpty,
                    banner: EventBannerService.shared.bannerURL(for: event.id))
            } primaryAction: {
                openEvent(id: event.id)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - 移る

    private func openEvent(id: String) {
        if let event = vm.event(id: id) { navPath.append(event) }
    }

    private func openShow(id: String) {
        Task {
            if let show = try? await AppContainer.shared.showReading.show(id: id) {
                navPath.append(ShowRoute(show: show, tab: .setlist))
            }
        }
    }

    private func openAttendance(_ event: Event) {
        AppAnalytics.tap("event_list.tile_attendance")
        Task {
            let shows = (try? await AppContainer.shared.showReading.shows(eventId: event.id)) ?? []
            attendanceTarget = AttendanceTarget(event: event, shows: shows)
        }
    }

    private func handle(_ action: LiveTodayRows.Action, board: TodayLiveBoard) {
        switch action {
        case .event: openEvent(id: board.eventId)
        case .show(let show, let tab): navPath.append(ShowRoute(show: show, tab: tab))
        case .banner(let url): bannerViewer = BannerTarget(url: url)
        case .idol(let idol): sheetDestination = .idol(idol)
        case .reveal(let showId): revealedShowsRaw = (revealedShowsRaw.split(separator: "\n").map(String.init) + [showId]).joined(separator: "\n")
        case .login: showVoteLogin = true
        }
    }

    // MARK: - 本日開催

    @ViewBuilder
    private var todayRows: some View {
        if vm.lists.today.isEmpty {
            ImasEmptyState(systemImage: "music.mic", title: String(localized: L10n.Events.listTodayEmpty))
                .padding(.top, DS.Space.section)
                .quietRow()
        } else {
            ForEach(vm.lists.today, id: \.id) { board in
                let event = vm.event(id: board.eventId)
                LiveTodayRows(
                    board: board, event: event,
                    brandName: event.flatMap { $0.jointBrandIdList.isEmpty ? brandNameMap[$0.brandId ?? ""] : nil },
                    shows: vm.showsById, model: todayModel, report: report,
                    declinedShowIds: $declinedShowIds,
                    performerName: PerformerNamePref.mode(performerNameRaw)
                ) { handle($0, board: board) }
            }
        }
    }

    /// 本日開催の読み物を読み直す鍵。
    private var todayKey: String {
        vm.lists.today.map { "\($0.id)|\($0.castShowId ?? "")|\($0.setlist?.showId ?? "")|\($0.swapped?.showId ?? "")" }
            .joined(separator: ",") + performerNameRaw
    }

    /// 日時を差し替えているか (DEBUG)。
    private var clockKey: String {
        #if DEBUG || LIVE_CLOCK_PREVIEW
        return clockOverride
        #else
        return ""
        #endif
    }

    // MARK: - body

    private var liveList: some View {
        ScrollViewReader { proxy in
            // ⚠️ ここは **List でなければならない**。公演行のスワイプ参加登録
            // (`eventAttendanceSwipe`) は List の行にしか効かず、ScrollView + LazyVStack
            // に付けても無言で消える (習熟度画面で一度踏んだ罠と同じ)。
            List {
                ImasQuietTabs(labels: tabs.map(Self.label), selection: tabSelection)
                    .quietRow(top: ImasQuiet.recordTop)

                #if DEBUG || LIVE_CLOCK_PREVIEW
                if LiveClock.isSimulated {
                    ImasQuietFootnote(text: "日時を差し替えて表示しています: \(LiveClock.override)")
                        .quietRow(top: ImasQuiet.captionGap)
                }
                #endif

                if hasActiveFilterChips { activeFilterChips.quietRow() }

                if vm.isLoading {
                    ImasListSkeleton(rows: 10, thumb: .none)
                        .padding(.horizontal, DS.Space.screen)
                        .quietRow(top: DS.Space.gap)
                } else {
                    switch currentTab {
                    case .today: todayRows
                    case .upcoming: upcomingRows
                    case .past: pastRows(proxy: proxy)
                    }
                }

                Color.clear.frame(height: DS.Space.section).quietRow()
            }
            .coordinateSpace(name: Self.listSpace)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { listHeight = $0 }
            // 年の帯は、一覧の中の帯が上へ流れたら上に貼り付ける。
            .overlay(alignment: .top) {
                if currentTab == .past, yearStripPassed, !pastGroups.isEmpty {
                    yearStrip(pastGroups, proxy: proxy)
                }
            }
        }
        .imasList()
        .readableContentMargins()
        .environment(\.defaultMinListRowHeight, 0)
        .scrollDismissesKeyboard(.immediately)
        .refreshable {
            await syncEngine.performIncrementalSync(database: database)
            await vm.loadData(includeEmpty: showEmptyEvents, query: listQuery)
        }
    }

    var body: some View {
        NavigationStack(path: $navPath) {
            VStack(spacing: 0) {
                // 同じ語が曲・アイドルに何件あるか (虫眼鏡を畳んだ代わりの導線)。
                CrossTabCountChips(query: appliedSearchText, from: .events)
                liveList
            }
            .navigationTitle(String(localized: L10n.Nav.destinationEvents))
            // 絞り込みフィールドはナビバーの中 (standardListToolbar の principal)。
            // 大タイトルを出すと 2 行になってしまうので inline 固定。
            .navigationBarTitleDisplayMode(.inline)
            .imasSideMenuEdge { SideMenuState.shared.open() }
            .toolbar {
                // 検索は一覧そのものを絞る (虫眼鏡のシートだと結果がそこで完結してしまい、
                // ブランド絞り込みや期間フィルタと合わせられなかった)。
                standardListToolbar(
                    filterBadge: activeFilterCount,
                    onFilter: {
                        AppAnalytics.tap("event_list.filter")
                        showFilterSheet = true
                    },
                    menuActions: eventMenuActions
                ) {
                    // 虫眼鏡アイコンが用途を示すので、文言は対象だけ。
                    // 「〜で絞り込み」まで書くと狭い欄で末尾が切れる。
                    ImasSearchField(prompt: String(localized: L10n.Events.listSearchPrompt), text: $searchText)
                }
            }
            // 「他のタブに N 件」から飛んで来たら、その語で絞り込む。
            // 当たりのいちばん多いタブへ着地する。件数を見せて誘って
            // おいて 0 件の画面を出すのは、この導線の趣旨に反する。
            .onChange(of: crossTab.target, initial: true) { _, _ in
                guard let handed = crossTab.take(for: .events) else { return }
                searchText = handed
                appliedSearchText = handed
                Task {
                    let tab = try? await AppContainer.shared.globalSearchReading
                        .landingLiveTab(query: handed, liveDay: liveDayKey(nowEpochSeconds: LiveClock.nowEpochSeconds))
                    if let tab {
                        didChooseTab = true
                        select(tab)
                    }
                }
            }
            .navigationDestination(for: Event.self) { event in
                EventDetailView(event: event)
            }
            .navigationDestination(for: ShowRoute.self) { route in
                ShowPageView(show: route.show, opensTab: route.tab)
            }
            .modifier(LiveListPresentations(
                bannerURL: Binding(get: { bannerViewer?.url }, set: { bannerViewer = $0.map { BannerTarget(url: $0) } }),
                destination: $sheetDestination, showLogin: $showVoteLogin, database: database))
            .sheet(item: $attendanceTarget) { target in
                EventAttendanceSheet(shows: target.shows, event: target.event,
                                     seed: brandColorMap[target.event.brandId ?? ""]) {}
            }
            #if DEBUG
            // 公演の画面を直接開く起動 (SHOW_PAGE_PREVIEW)。タブバーを残したまま、このタブに積む。
            .navigationDestination(for: ShowPagePreviewHarness.Route.self) { route in
                ShowPagePreviewHarness(target: route.target)
            }
            .task {
                if let route = ShowPagePreviewHarness.takeLaunchRoute() { navPath.append(route) }
            }
            #endif
            .sheet(isPresented: $showFilterSheet) {
                EventFilterSheet(
                    venue: $venueFilter,
                    selectedBrandIds: $selectedBrandIds,
                    excludedKindsRaw: $excludedKindsRaw,
                    showEmptyEvents: $showEmptyEvents,
                    attendanceFilter: $attendanceFilter,
                    requireFavorite: $requireFavorite,
                    requireNote: $requireNote
                )
                .environment(database)
                .presentationDetents([.medium, .large])
                .onDisappear { Task { await vm.loadData(includeEmpty: showEmptyEvents, query: listQuery) } }
            }
            .sheet(isPresented: $showEventCreate, onDismiss: { Task { await vm.loadData(includeEmpty: showEmptyEvents, query: listQuery) } }) {
                EventEditView(newEventBrandId: selectedBrandIds.count == 1 ? selectedBrandIds.first : nil)
                    .environment(database)
            }
            .sheet(isPresented: $showLoginPrompt) {
                LoginToEditSheet(onSignedIn: { if EditPermission.canEdit { showEventCreate = true } })
            }
            .task {
                await vm.loadData(includeEmpty: showEmptyEvents, query: listQuery)
                rebuildBrandLookup()
                chooseInitialTab()
            }
            .task(id: todayKey) {
                await todayModel.load(vm.lists.today, shows: vm.showsById, nameMode: PerformerNamePref.mode(performerNameRaw))
            }
            // 日時を差し替えたら、最初に開いたときと同じようにタブを選び直す (DEBUG)。
            .onChange(of: clockKey) { _, _ in
                Task {
                    await vm.refreshClock(query: listQuery)
                    didChooseTab = false
                    chooseInitialTab()
                }
            }
            // 開演までの残り・開演中・朝 5 時の切り替えに付いていく。
            .task(id: scenePhase) {
                guard scenePhase == .active else { return }
                while !Task.isCancelled {
                    if vm.hasToday || vm.lists.liveDay != liveDayKey(nowEpochSeconds: LiveClock.nowEpochSeconds) {
                        await vm.refreshClock(query: listQuery)
                    }
                    try? await Task.sleep(for: .seconds(60))
                }
            }
            // 変換中の未確定文字で一覧を作り直さない。打鍵が止まってから反映する。
            .task(id: searchText) {
                if searchText.isEmpty {
                    appliedSearchText = ""   // 消したときは即座に全件へ戻す
                    return
                }
                try? await Task.sleep(for: .milliseconds(280))
                guard !Task.isCancelled else { return }
                appliedSearchText = searchText
            }
            // フィルタ変化時のみ再計算
            .task(id: filterKey) {
                await vm.rebuild(query: listQuery)
            }
            .task {
                venueDirectory = (try? await AppContainer.shared.showReading.venueDirectory()) ?? .empty
            }
            .trackScreen("event_list")
        }
    }

    // MARK: - Active filter chips (removable)

    /// アクティブなフィルタを `ImasFilterBar` で表示。各チップのタップでそのフィルタだけを
    /// 即時解除する (既存 AppStorage ロジックに配線)。2 つ以上効いていれば「すべて解除」も出す。
    private var hasActiveFilterChips: Bool { activeFilterCount > 0 }

    private var activeFilterItems: [ImasFilterBar.Item] {
        var items: [ImasFilterBar.Item] = []
        for bid in selectedBrandIds.sorted() {
            items.append(ImasFilterBar.Item(id: "brand_\(bid)", title: brandNameMap[bid] ?? bid, seed: brandColorMap[bid]) {
                selectedBrandIds.remove(bid)
            })
        }
        for kind in Array(excludedKinds).sorted(by: { $0.rawValue < $1.rawValue }) {
            items.append(ImasFilterBar.Item(id: "kind_\(kind.rawValue)", title: String(localized: L10n.Events.filterExcluded(kind: kind.displayLabel))) {
                removeExcludedKind(kind)
            })
        }
        if attendanceFilter == "attended" {
            items.append(ImasFilterBar.Item(id: "attendance", title: String(localized: L10n.Events.filterAttended)) { attendanceFilter = "all" })
        } else if attendanceFilter == "not_attended" {
            items.append(ImasFilterBar.Item(id: "attendance", title: String(localized: L10n.Events.filterNotAttended)) { attendanceFilter = "all" })
        }
        if requireFavorite {
            items.append(ImasFilterBar.Item(id: "favorite", title: String(localized: L10n.Events.filterFavorite)) { requireFavorite = false })
        }
        if requireNote {
            items.append(ImasFilterBar.Item(id: "note", title: String(localized: L10n.Events.filterHasNote)) { requireNote = false })
        }
        if !venueFilter.isEmpty {
            items.append(ImasFilterBar.Item(id: "venue", title: venueDirectory.venue(id: venueFilter)?.name ?? venueFilter) {
                venueFilter = ""
            })
        }
        return items
    }

    @ViewBuilder private var activeFilterChips: some View {
        // 「すべて解除」は出さない: チップに出ない「空のイベントも表示」まで一緒に消えてしまうため
        // (外せるのはチップに見えているものだけ、が前からの決まり)。
        ImasFilterBar(items: activeFilterItems)
    }

    /// 新規イベント作成導線。ログイン済みなら作成 sheet、未ログインならログイン誘導。
    private func startCreate() {
        if EditPermission.canEdit {
            showEventCreate = true
        } else {
            showLoginPrompt = true
        }
    }

    private var eventMenuActions: [ListToolbarAction] {
        var actions: [ListToolbarAction] = []
        if EditPermission.showEditAffordance {
            actions.append(ListToolbarAction(id: "add", title: String(localized: L10n.Events.listAdd), systemImage: "plus") {
                AppAnalytics.tap("event_list.add")
                startCreate()
            })
        }
        if activeFilterCount > 0 {
            actions.append(ListToolbarAction(id: "clear", title: String(localized: L10n.Events.filterClear),
                                             systemImage: "xmark.circle", isDestructive: true) {
                AppAnalytics.tap("event_list.filter_clear")
                clearAllFilters()
            })
        }
        return actions
    }

    private func clearAllFilters() {
        selectedBrandIds = []
        excludedKindsRaw = ""
        attendanceFilter = "all"
        showEmptyEvents = false
        requireFavorite = false
        requireNote = false
        venueFilter = ""
    }

    /// 除外 kind 集合から 1 件だけ外す (CSV へ書き戻す)。
    private func removeExcludedKind(_ kind: EventKind) {
        var set = excludedKinds
        set.remove(kind)
        excludedKindsRaw = set.map(\.rawValue).sorted().joined(separator: ",")
    }

    // MARK: - Empty state

    @ViewBuilder private var emptyState: some View {
        if !appliedSearchText.isEmpty {
            ImasEmptyState(
                systemImage: "line.3.horizontal.decrease",
                title: String(localized: L10n.Events.listSearchEmptyTitle),
                message: String(localized: L10n.Events.listSearchEmptyMessage(query: appliedSearchText)),
                actionTitle: String(localized: L10n.Events.listSearchEmptyAction),
                action: { searchText = ""; appliedSearchText = "" }
            )
            .padding(.top, DS.Space.section)
        } else {
            ImasEmptyState(
                systemImage: "music.mic",
                title: currentTab == .upcoming ? String(localized: L10n.Events.listUpcomingEmptyTitle) : String(localized: L10n.Events.listPastEmptyTitle),
                message: activeFilterCount > 0
                    ? String(localized: L10n.Events.listFilterEmptyMessage)
                    : (currentTab == .upcoming
                        ? String(localized: L10n.Events.listUpcomingEmptyMessage)
                        : String(localized: L10n.Events.listPastEmptyMessage)),
                actionTitle: activeFilterCount > 0 ? String(localized: L10n.Events.filterClear) : nil,
                action: activeFilterCount > 0 ? { clearAllFilters() } : nil
            )
            .padding(.top, DS.Space.section)
        }
    }

}

/// ライブの一覧が出すシート (バナーの全画面・詳細・Good のログイン)。
private struct LiveListPresentations: ViewModifier {
    @Binding var bannerURL: URL?
    @Binding var destination: DetailDestination?
    @Binding var showLogin: Bool
    let database: AppDatabase

    func body(content: Content) -> some View {
        content
            .fullScreenCover(isPresented: Binding(get: { bannerURL != nil }, set: { if !$0 { bannerURL = nil } })) {
                if let bannerURL { ImasEventBannerViewer(url: bannerURL) { self.bannerURL = nil } }
            }
            .sheet(item: $destination) { DetailSheetView(destination: $0).environment(database) }
            .sheet(isPresented: $showLogin) { LoginToEditSheet() }
    }
}
