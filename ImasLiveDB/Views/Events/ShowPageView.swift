import MusicKit
import os
import SwiftUI

/// 公演の画面。ライブ (公演) とセトリを 1 つの画面にまとめたもの。
///
/// 以前はライブの画面 (出演・日の一覧) とセトリの画面 (日ごと) に分かれていて、日を選ぶためだけに
/// 1 画面あり、出演を見るには 1 つ戻る必要があった。いまは日 (DAY1・DAY2) を頭の切り替えで行き来し、
/// タブはセットリスト・出演・公演情報・参加レポの 4 つ (これからの公演だけ「予想」が加わる)。
///
/// - セットリストは読むだけ。記録のボタン・印・入力は置かず、記録の前後で見た目を変えない。
/// - 自分の記録 (見た記録・座席・参戦レポ・折ったサイリウム) は「参加レポ」にまとめる。
/// - どのタブを出すか・名前の分け方・見た記録の読み方はコア (`domain/show_page.rs`)。
///   見た目は `ImasQuiet*` (docs/DESIGN_SYSTEM.md「公演の画面」)。
struct ShowPageView: View {

    /// カタログから 1 曲を引く。
    ///
    /// `MusicCatalogResourceRequest` は非 Sendable なので、@MainActor の View 側で作って
    /// await すると隔離境界を越えて Swift 6 の厳格チェックに引っかかる。
    /// nonisolated なここでリクエストを作り、Sendable な結果だけを返す。
    nonisolated static func fetchCatalogSong(id: MusicItemID) async throws -> MusicKit.Song? {
        let request = MusicCatalogResourceRequest<MusicKit.Song>(matching: \.id, equalTo: id)
        return try await request.response().items.first
    }

    @Environment(AppDatabase.self) private var database
    @Environment(\.colorScheme) private var scheme

    /// 入口。ライブから開いたとき (どの日を出すかは画面が決める) と、公演から開いたとき (その日で開く)。
    private let entryEvent: Event?
    private let entryShow: Show?
    /// DetailSheetView の NavigationStack 内に置かれた時に渡される push クロージャ。
    /// 非 nil なら遷移は自前 sheet ではなく共有 path への push にする (sheet の多重化を避ける)。
    var navigate: ((DetailDestination) -> Void)? = nil

    init(event: Event, navigate: ((DetailDestination) -> Void)? = nil) {
        self.entryEvent = event
        self.entryShow = nil
        self.navigate = navigate
        _selectedShowId = State(initialValue: "")
        _selectedTab = State(initialValue: .setlist)
    }

    /// `opensTab` は最初に開くタブ。その公演に無いタブなら先頭のタブになる。
    init(show: Show, navigate: ((DetailDestination) -> Void)? = nil, opensPrediction: Bool = false,
         opensTab: ShowPageTab = .setlist) {
        self.entryEvent = nil
        self.entryShow = show
        self.navigate = navigate
        _selectedShowId = State(initialValue: show.id)
        _selectedTab = State(initialValue: opensPrediction ? .prediction : opensTab)
    }

    // MARK: - 状態

    /// ライブ全体の読み込み (公演の並び・出演・数・チケット受付・衣装)。
    @State private var eventVM = EventDetailViewModel()
    /// 公演から開いたときに読んだライブ。
    @State private var loadedEvent: Event?
    /// バナーを全画面で見ている。
    @State private var showBannerFull = false
    /// 選んでいる日 (公演 id)。
    @State private var selectedShowId: String
    @State private var selectedTab: ShowPageTab
    /// 日ごとのセトリの読み込み。日を行き来しても読み直さないよう、日ごとに持つ。
    @State private var setlistModels: [String: SetlistViewModel] = [:]
    @State private var emptyModel = SetlistViewModel()
    /// 参加レポ (見た記録・参戦レポ・サイリウム) の状態と、そのシート。
    @State private var report = ShowReportController()
    /// 公演ページ末尾の奥付 (セトリ・歌唱者を入れた人。名前は本人が載せると選んだ人だけ)。
    @State private var creditLines: [ShowCreditLine] = []
    @State private var tabsScrolledPast = false
    /// ライブ全体を読み終えたか (公演が 1 つも無いライブの案内を、読み込み中に出さないため)。
    @State private var eventLoaded = false

    /// セトリの詳しさ (シンプル / 普通 / 詳細)。公演をまたいで保持したいので AppStorage。
    /// 保存値は文字列 (**序数で保存しない** — 並べ替えた瞬間に化ける)。
    @AppStorage("setlist_display_mode") private var displayModeRaw = ""
    /// 3 値にする前の保存値 (Bool)。**読むのは移行のためだけで、二度と書かない。**
    @AppStorage("setlist_simple_mode") private var legacySimpleMode = false
    /// 歌唱者をどの名前で出すか。マイページの設定と同じ鍵を読む。
    @AppStorage(PerformerNamePref.storageKey) private var performerNameRaw = PerformerNamePref.defaultRaw
    /// 「配信参加も回収に含める」設定。**回収の答えが変わる**ので、変わったら読み直す。
    @AppStorage(AppDatabase.collectionIncludeStreamKey) private var collectionIncludeStream = false

    /// セトリタブの見せ方 (一覧 / 歌唱表)。
    @State private var setlistView: ShowPageSetlistView = .list
    /// 歌唱表の中身 (画像と同じコアの答え)。歌唱表を開いたときに読む。
    @State private var singingMatrix: SetlistShareImageRecord?
    /// ライブ中のセトリのメモ (運営だけ)。
    @State private var showLiveMemo = false
    /// セトリ画像 (X 共有) のシート。
    @State private var showSetlistImage = false
    @State private var showPlaylistAlert = false
    @State private var playlistMessage = ""
    @State private var isCreatingPlaylist = false
    @State private var playlistProgress: (current: Int, total: Int) = (0, 0)
    @State private var prepDJ: PrepDJTarget?
    @State private var prepDJLabel: String?
    @State private var showSpotifyExport = false
    @State private var sheetDestination: DetailDestination?
    @State private var showEditSheet = false
    @State private var editEvent: Event?
    @State private var editShow: Show?
    @State private var showShowCreate = false
    /// 未ログイン時のログイン誘導。ログイン後に `pendingEdit` を再開する。
    @State private var showLoginPrompt = false
    @State private var pendingEdit: EditIntent?
    /// Good 投票で未ログインだった時のログイン誘導 (再開の副作用なし)。
    @State private var showVoteLoginPrompt = false
    /// 担当アイドル ID 集合。
    @State private var myPickIdolIds: Set<String> = []
    /// 予想セトリの「曲を追加」picker。安定した List 上で出すため親が保持する。
    @State private var songPicker: SongPickerRequest?
    /// 「この公演の披露で投票を作る」。
    @State private var showPollCreate = false
    @State private var showPollLogin = false
    /// 1 曲ずつ振り返る画面 (開く要求と、いま見ている曲の添字)。
    @State private var songPager: ShowSongPagerRequest?
    @State private var songPagerIndex = 0
    @Namespace private var songZoom

    private enum EditIntent: Equatable {
        case setlist, event, show, createShow
    }

    // MARK: - 導出

    private var event: Event? { entryEvent ?? loadedEvent }

    private var shows: [Show] {
        if !eventVM.shows.isEmpty { return eventVM.shows }
        return entryShow.map { [$0] } ?? []
    }

    /// 選んでいる日の公演。
    private var show: Show? {
        shows.first { $0.id == selectedShowId } ?? entryShow ?? shows.first
    }

    private var model: SetlistViewModel {
        show.flatMap { setlistModels[$0.id] } ?? emptyModel
    }

    private var setlist: [SetlistRow] { model.setlist }
    private var isJoint: Bool { !(event?.jointBrandIdList.isEmpty ?? true) }
    /// 画面がまとう色。合同ライブは中立。
    private var brandSeed: String? { eventVM.brand?.color ?? model.showBrandHex }
    private var seed: String? { isJoint ? nil : brandSeed }

    private var displayMode: SetlistDisplayMode {
        #if DEBUG
        // 撮るためのハーネスだけ、保存してある設定を書き換えずに表示を指定できる。
        if let raw = ShowPagePreviewHarness.displayOverride {
            return setlistDisplayModeFromStored(raw: raw, legacySimpleMode: false)
        }
        #endif
        return setlistDisplayModeFromStored(
            raw: displayModeRaw.isEmpty ? nil : displayModeRaw,
            legacySimpleMode: legacySimpleMode
        )
    }

    /// 曲名と歌唱者だけに絞る形か (スクリーンショット向け)。頭とセトリだけを出す。
    private var simpleMode: Bool { setlistDisplayModeIsCompact(mode: displayMode) }
    private var performerName: PerformerNameMode { PerformerNamePref.mode(performerNameRaw) }

    /// 公演が未来か (今日も含む)。「今日」は JST 固定 (`JSTDay`)。
    private var isFutureShow: Bool { show.map { JSTDay.isTodayOrLater($0.date) } ?? false }

    /// ライブ中のセトリのメモを書けるか (運営・セトリ無し・公演の日を迎えた。決めるのはコア)。
    private var canLiveMemo: Bool {
        guard let show else { return false }
        var isAdmin = AuthService.shared.isAdmin
        #if DEBUG
        if ShowPagePreviewHarness.forcesLiveMemo { isAdmin = true }
        #endif
        return liveMemoAvailable(showDate: show.date, today: JSTDay.today(), hasSetlist: !setlist.isEmpty, isAdmin: isAdmin)
    }

    /// 出すタブ (並びと言葉はコア)。
    private var tabs: [ShowPageTabItem] {
        liveMemoShowTabs(isUpcoming: isFutureShow, hasSetlist: !setlist.isEmpty, memoAvailable: canLiveMemo)
    }

    /// いま中身を出すタブ。選んでいたタブが出せないとき (日を替えたら予想が無い等) は先頭。
    private var currentTab: ShowPageTab {
        if simpleMode {
            let readable = tabs.map(\.tab).filter { $0 == .setlist || $0 == .prediction }
            return readable.contains(selectedTab) ? selectedTab : (readable.first ?? .setlist)
        }
        let all = tabs.map(\.tab)
        return all.contains(selectedTab) ? selectedTab : (all.first ?? .setlist)
    }

    private var tabSelection: Binding<Int> {
        Binding(
            get: { tabs.firstIndex { $0.tab == currentTab } ?? 0 },
            set: { index in
                if tabs.indices.contains(index) {
                    AppAnalytics.tap("show_page.tab.\(tabs[index].label)")
                    selectedTab = tabs[index].tab
                }
            }
        )
    }

    /// 頭の名前 (ツアー名・公演名・添え書き。分け方はコア)。
    private var titleParts: ShowPageTitle {
        showPageTitle(eventName: event?.name ?? show?.name ?? "")
    }

    private var venueLine: String {
        guard let show else { return "" }
        return showPageVenueLine(
            qualifier: titleParts.qualifier,
            venue: model.venueDirectory.displayName(for: show) ?? show.venue,
            // 日が 1 つだけなら切り替えを出さないので、日付はここに添える。
            singleDate: shows.count > 1 ? nil : dateLabel(date: show.date, today: JSTDay.today()))
    }

    private var dayItems: [ImasQuietDays.Item] {
        shows.map { ImasQuietDays.Item(id: $0.id, label: $0.name, date: showPageDayDate(date: $0.date)) }
    }

    private var daySelection: Binding<String> {
        Binding(
            get: { show?.id ?? selectedShowId },
            set: { id in
                AppAnalytics.tap("show_page.day")
                selectedShowId = id
            }
        )
    }

    /// 感想カードとプレイリストに載せる名前。ライブ名と公演名を重ねる (同じ言葉を 2 度書かない)。
    private var shareName: String {
        guard let show else { return event?.name ?? "" }
        if let name = event?.name, !show.name.contains(name) { return "\(name) \(show.name)" }
        return show.name
    }

    /// シェア文。曲目を何曲で畳むかも、公演名とライブ名の重ね方も、コアが決める。
    private var shareText: String {
        guard let show else { return event.map { shareEventText(eventId: $0.id, eventName: $0.name) } ?? "" }
        return shareSetlistText(input: SetlistShareInput(
            showId: show.id,
            showName: show.name,
            eventName: event?.name,
            date: show.date,
            venue: model.venueDirectory.displayName(for: show) ?? show.venue,
            songTitles: setlist.map(\.songTitle)))
    }

    /// 遷移の単一窓口。sheet 内 (navigate 非 nil) は共有 path に push、standalone は自前 sheet。
    private func go(_ dest: DetailDestination) {
        if let navigate { navigate(dest) } else { sheetDestination = dest }
    }

    private func brandHex(for item: SetlistRow) -> String? {
        if let bid = item.songBrandId, let hex = model.brandHexById[bid] { return hex }
        return model.showBrandHex ?? brandSeed
    }

    /// 区切りの塊。どこで切るか・見出しはコア (`SetlistRowMetaRecord.startsSection` / `sectionHeading`)。
    private var sections: [ShowPageSetlistSection] {
        var result: [ShowPageSetlistSection] = []
        for item in setlist {
            let meta = model.rowMetaByItemId[item.id]
            if let last = result.indices.last, meta?.startsSection != true {
                result[last].items.append(item)
            } else {
                result.append(ShowPageSetlistSection(
                    id: item.position, name: meta?.sectionHeading ?? String(localized: L10n.Events.setlistMainSection), items: [item]))
            }
        }
        return result
    }

    // MARK: - body

    var body: some View {
        ScrollViewReader { proxy in
            List {
                headRows
                if !simpleMode, show != nil {
                    ImasQuietTabs(labels: tabs.map(\.label), selection: tabSelection)
                        .id("show_tabs")
                        .imasTracksScrolledPast(in: "show_scroll", $tabsScrolledPast)
                        .quietRow(top: ImasQuiet.tabsTop)
                }
                tabRows
            }
            .coordinateSpace(name: "show_scroll")
            // 前のタブで下まで流していたら、次のタブは頭 (タブの下) から見せる。
            .onChange(of: selectedTab) { _, _ in
                if tabsScrolledPast { proxy.scrollTo("show_tabs", anchor: .top) }
            }
            // 1 曲ずつ振り返る画面でめくったら、下の一覧もその曲の行へ送っておく (閉じたとき同じ曲に戻る)。
            .onChange(of: songPagerIndex) { _, index in
                if songPager != nil, setlist.indices.contains(index) {
                    proxy.scrollTo(Self.rowScrollId(setlist[index]), anchor: .center)
                }
            }
        }
        .listStyle(.plain)
        .environment(\.defaultMinListRowHeight, 0)
        .scrollContentBackground(.hidden)
        .background(DS.bg)
        .modifier(ShowReportPresentations(report: report, show: show))
        .fullScreenCover(item: $songPager) { _ in songPagerCover }
        .fullScreenCover(isPresented: $showBannerFull) {
            if let banner = EventBannerService.shared.bannerURL(for: event?.id) {
                ImasEventBannerViewer(url: banner) { showBannerFull = false }
            }
        }
        .fullScreenCover(isPresented: $showLiveMemo) {
            if let show {
                LiveMemoView(
                    show: show,
                    subtitle: [show.name, model.venueDirectory.displayName(for: show) ?? show.venue]
                        .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: "・")
                ) {
                    Task { await reloadSetlist() }
                }
                .environment(database)
                .imasTheme(seed: seed, brand: brandSeed)
            }
        }
        .sheet(isPresented: $showSetlistImage) {
            if let show {
                SetlistShareImageSheet(
                    showId: show.id,
                    venue: model.venueDirectory.displayName(for: show) ?? show.venue
                )
            }
        }
        .imasTheme(seed: seed, brand: brandSeed)
        .navigationTitle(event?.name ?? show?.name ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbarItems }
        .modifier(sheets)
        .imasSavingOverlay(
            isCreatingPlaylist,
            label: playlistProgress.total > 0
                ? String(localized: L10n.Events.playlistProgress(done: playlistProgress.current, all: playlistProgress.total))
                : String(localized: L10n.Events.playlistCreating)
        )
        .imasLoadAfterTransition { await loadEvent() }
        .task(id: show?.id) {
            await loadShow()
            #if DEBUG
            if let view = ShowPagePreviewHarness.setlistViewOverride { setlistView = view }
            if ShowPagePreviewHarness.opensShareImage, !setlist.isEmpty { showSetlistImage = true }
            if ShowPagePreviewHarness.opensLiveMemo, canLiveMemo { showLiveMemo = true }
            if ShowPagePreviewHarness.envTarget != nil {
                await ShowPagePreviewHarness.dumpWindow(
                    name: ShowPagePreviewHarness.opensShareImage ? "screen_sheet" : "screen_\(setlistView.rawValue)",
                    after: 4)
            }
            #endif
        }
        // 歌唱者の表示名・表示モード・見た記録・「配信も回収に含める」で行の添え物と回収の要約が変わる。
        .task(
            id: "\(show?.id ?? "")|\(performerNameRaw)|\(displayModeRaw)|\(legacySimpleMode)|\(report.recordVersion)|\(collectionIncludeStream)"
        ) {
            await loadRowMeta()
        }
        .task(id: "\(show?.id ?? "")|\(UserMarkService.shared.changeToken)") {
            if let show { await report.loadGlowsticks(showId: show.id) }
        }
        .trackScreen("show_page")
    }

    @ViewBuilder
    private var songPagerCover: some View {
        if let show {
            ShowPageSongPager(
                show: show,
                items: setlist,
                model: model,
                index: $songPagerIndex,
                performerName: performerName,
                myPickIdolIds: myPickIdolIds,
                brandHex: { brandHex(for: $0) }
            )
            .environment(database)
            .imasTheme(seed: seed, brand: brandSeed)
            .imasZoomTransition(sourceID: songPagerItemId, in: songZoom)
        }
    }

    private var sheets: ShowPageSheets {
        ShowPageSheets(
            database: database, show: show, event: event, shows: shows, setlist: setlist,
            prepDJ: $prepDJ, showPollCreate: $showPollCreate, showPollLogin: $showPollLogin,
            showSpotifyExport: $showSpotifyExport, showPlaylistAlert: $showPlaylistAlert,
            playlistMessage: playlistMessage, sheetDestination: $sheetDestination,
            showEditSheet: $showEditSheet, editEvent: $editEvent, editShow: $editShow,
            showShowCreate: $showShowCreate, showLoginPrompt: $showLoginPrompt,
            showVoteLoginPrompt: $showVoteLoginPrompt, songPicker: $songPicker,
            onSetlistEdited: { Task { await reloadSetlist() } },
            onShowsEdited: { Task { if let event { await eventVM.loadData(event: event) } } },
            onSignedIn: { resumePendingEdit() }
        )
    }

    // MARK: - 頭

    /// パンくず (ブランド › ツアー)・公演名とお気に入りの星・会場の行・日の切り替え。
    @ViewBuilder
    private var headRows: some View {
        // 利用者がバナーを取り込んでいれば、頭の上に切らずに出す (押すと全画面)。
        if let banner = EventBannerService.shared.bannerURL(for: event?.id) {
            Button {
                AppAnalytics.tap("show_page.banner")
                showBannerFull = true
            } label: {
                ImasEventBanner(url: banner, maxPointSize: 900)
            }
            .buttonStyle(.plain)
            .quietRow()
        }

        VStack(alignment: .leading, spacing: 0) {
            if !crumbs.isEmpty {
                ImasQuietBreadcrumb(crumbs: crumbs)
            }
            ImasQuietTitle(
                title: titleParts.title,
                isFavorite: event.map { UserMarkService.shared.bool(.favorite, entity: .event, id: $0.id) } ?? false,
                onToggleFavorite: toggleFavorite
            )
            .padding(.top, ImasQuiet.titleTop)
            .imasCopyable(event?.name ?? titleParts.title, label: String(localized: L10n.Events.menuCopyName), key: "event_name")
            if !venueLine.isEmpty {
                ImasQuietMeta(text: venueLine).padding(.top, ImasQuiet.metaTop)
            }
            if let page = officialPageURL {
                ImasQuietLink(title: String(localized: L10n.Events.menuOpenOfficial), url: page)
                    .padding(.top, ImasQuiet.daysTop)
            }
        }
        .padding(.horizontal, ImasQuiet.headInset)
        .quietRow(top: ImasQuiet.headTop)

        if shows.count > 1 {
            ImasQuietDays(items: dayItems, selection: daySelection)
                .quietRow(top: ImasQuiet.daysTop)
        }
    }

    /// 公式ページ。取り込んだバナーの JSON にあればそれ、無ければライブに登録された案内の URL。
    private var officialPageURL: URL? {
        EventBannerService.shared.pageURL(for: event?.id) ?? URL.safeHTTP(string: event?.ticketUrl)
    }

    private var crumbs: [ImasQuietBreadcrumb.Crumb] {
        var result: [ImasQuietBreadcrumb.Crumb] = []
        if !isJoint, let brand = eventVM.brand {
            result.append(.init(id: "brand", label: brand.shortName) {
                AppAnalytics.tap("show_page.breadcrumb.brand")
                go(.filteredEvents(.brand(id: brand.id, label: brand.shortName)))
            })
        }
        if let tour = titleParts.tour {
            let brandId = event?.brandId
            result.append(.init(id: "tour", label: tour) {
                AppAnalytics.tap("show_page.breadcrumb.tour")
                go(.filteredEvents(.tour(name: tour, brandId: brandId)))
            })
        }
        return result
    }

    private func toggleFavorite() {
        guard let event else { return }
        AppAnalytics.tap("show_page.favorite")
        do {
            try UserMarkService.shared.toggle(.favorite, entity: .event, id: event.id)
        } catch {
            LocalWriteFailure.report(error, action: String(localized: L10n.Events.writeFavorite))
        }
    }

    // MARK: - タブの中身

    @ViewBuilder
    private var tabRows: some View {
        if show == nil {
            // 公演がまだ 1 つも無いライブ (登録したばかり)。読み込み中は何も出さない。
            if eventLoaded {
                ImasEmptyState(
                    systemImage: "music.mic",
                    title: String(localized: L10n.Events.pageNoShowTitle),
                    message: EditPermission.showEditAffordance ? String(localized: L10n.Events.pageNoShowMessage) : nil,
                    actionTitle: EditPermission.showEditAffordance ? String(localized: L10n.Events.menuAddShow) : nil,
                    action: EditPermission.showEditAffordance ? { start(.createShow) } : nil,
                    seed: seed, brand: brandSeed
                )
                .quietRow(top: ImasQuiet.groupTop)
            }
        } else {
            showTabRows
        }
    }

    @ViewBuilder
    private var showTabRows: some View {
        switch currentTab {
        case .setlist: setlistRows
        case .prediction: predictionRows
        case .cast: castRow
        case .info: infoRow
        case .report:
            if let show {
                ShowPageReportRows(show: show, event: event, setlist: setlist,
                                   collection: model.collectionSummary, report: report)
            }
        }
    }

    // MARK: セットリスト

    @ViewBuilder
    private var setlistRows: some View {
        if setlist.isEmpty, canLiveMemo {
            let texts = LiveMemoModel.texts
            ImasLiveMemoEntry(
                title: texts.entryTitle,
                message: texts.entryMessage,
                buttonTitle: show.map { LiveMemoStore.exists(showId: $0.id) } == true ? texts.entryResumeButton : texts.entryButton
            ) {
                AppAnalytics.tap("show_page.live_memo.open")
                showLiveMemo = true
            }
            .quietRow(top: ImasQuiet.groupTop)
        } else if setlist.isEmpty {
            ImasEmptyState(
                systemImage: "music.note.list",
                title: String(localized: L10n.Events.pageNoSetlistTitle),
                message: String(localized: L10n.Events.pageNoSetlistMessage),
                actionTitle: EditPermission.showEditAffordance ? String(localized: L10n.Events.pageAddSetlist) : nil,
                action: EditPermission.showEditAffordance ? { start(.setlist) } : nil,
                seed: seed, brand: brandSeed
            )
            .quietRow(top: ImasQuiet.groupTop)
        } else {
            if !simpleMode {
                ImasSegmented(options: ShowPageSetlistView.allCases, selection: setlistViewBinding) { $0.label }
                    .frame(maxWidth: 200)
                    .padding(.horizontal, DS.Space.screen)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .quietRow(top: ImasQuiet.groupTop)
            }
            if !simpleMode, setlistView == .matrix {
                singingMatrixRows
            } else {
                setlistListRows
            }
        }
    }

    private var setlistViewBinding: Binding<ShowPageSetlistView> {
        Binding(
            get: { setlistView },
            set: { view in
                AppAnalytics.tap("show_page.setlist_view.\(view.rawValue)")
                setlistView = view
            }
        )
    }

    /// 歌唱表。中身はコアの答え (公演・名前の出し方が変わったら読み直す)。
    @ViewBuilder
    private var singingMatrixRows: some View {
        Group {
            if let singingMatrix {
                ImasQuietSingingMatrix(record: singingMatrix) { itemId in
                    openSongPager(at: setlist.first { $0.id == itemId })
                }
            } else {
                ImasInlineLoading().frame(maxWidth: .infinity, minHeight: 160)
            }
        }
        .quietRow(top: ImasQuiet.sectionTop)
        .task(id: "\(show?.id ?? "")|\(performerNameRaw)|\(setlist.count)") { await loadSingingMatrix() }
        Color.clear.frame(height: DS.Space.section).quietRow()
    }

    private func loadSingingMatrix() async {
        guard let show else { return }
        do {
            singingMatrix = try await AppContainer.shared.showReading.setlistShareImage(
                showId: show.id, nameMode: performerName, venue: nil)
        } catch {
            Logger.database.error("load_failed singing_matrix: \(error.localizedDescription)")
        }
    }

    @ViewBuilder
    private var setlistListRows: some View {
        Group {
            ForEach(Array(sections.enumerated()), id: \.element.id) { sectionIndex, section in
                // 最初の見出しの右に「1曲ずつ見る」(1 曲目から開く)。シンプル表示は撮るための形なので置かない。
                ImasQuietSectionHeader(
                    section.name,
                    actionTitle: sectionIndex == 0 && !simpleMode ? Self.pagerTexts.enter : nil,
                    action: { openSongPager(at: nil) }
                )
                .quietRow(top: ImasQuiet.sectionTop, bottom: ImasQuiet.captionGap)
                // 曲ごとに List の行を分ける (`imasQuietSegment`)。全曲を 1 つの行に入れると、
                // 行ごとの長押しのメニューが囲み全体に掛かってどの曲も 1 曲目になる。
                let lastIndex = section.items.count - 1
                ForEach(Array(section.items.enumerated()), id: \.element.id) { index, item in
                    setlistRow(item: item, index: index)
                        .imasZoomSource(id: item.id, in: songZoom)
                        .id(Self.rowScrollId(item))
                        .imasQuietDivider(index > 0, leading: simpleMode ? ImasQuiet.cellInset : ImasQuiet.songDividerInset)
                        .imasQuietSegment(isFirst: index == 0, isLast: index == lastIndex)
                        .quietRow()
                }
            }
            if !simpleMode { creditsRows }
            Color.clear.frame(height: DS.Space.section).quietRow()
        }
    }

    private static var pagerTexts: SongPagerTexts { pagerTextsByLanguage.value }
    private static let pagerTextsByLanguage = PerLanguage { songPagerTexts() }

    private static func rowScrollId(_ item: SetlistRow) -> String { "song_\(item.id)" }

    /// 1 曲ずつ振り返る画面を開く。押した行があればその曲から、無ければ 1 曲目から (位置を決めるのはコア)。
    private func openSongPager(at item: SetlistRow?) {
        guard !setlist.isEmpty else { return }
        AppAnalytics.tap(item == nil ? "show_page.song_pager.enter" : "show_page.song_pager.row")
        songPagerIndex = Int(songPagerStartIndex(itemIds: setlist.map(\.id), tappedItemId: item?.id))
        songPager = ShowSongPagerRequest()
    }

    /// いま見ている曲の行の id (閉じるとき、その行へ縮んで戻る)。
    private var songPagerItemId: String {
        setlist.indices.contains(songPagerIndex) ? setlist[songPagerIndex].id : ""
    }

    /// セトリ 1 行。普通は読むだけの静かな行、シンプルは曲名と歌唱者だけ、詳細は札と履歴のついた行。
    @ViewBuilder
    private func setlistRow(item: SetlistRow, index: Int) -> some View {
        let performers = model.performersByItemId[item.id] ?? []
        let meta = model.rowMetaByItemId[item.id]
        if let show {
            if simpleMode {
                SetlistSimpleRowView(
                    item: item,
                    displayNumber: index + 1,
                    performerLabel: meta?.performerLabel ?? "",
                    brandHex: brandHex(for: item)
                )
                .onTapGesture {
                    Task {
                        if let song = try? await AppContainer.shared.songReading.song(id: item.songId) {
                            go(.song(song))
                        }
                    }
                }
            } else {
                ShowPageSongRow(
                    item: item,
                    displayNumber: index + 1,
                    performers: performers,
                    meta: meta,
                    isDetailed: displayMode == .detailed,
                    performerName: performerName,
                    isCharacterLive: show.isCharacterLive,
                    myPickIdolIds: myPickIdolIds,
                    showId: show.id,
                    showName: shareName,
                    showDate: show.date,
                    likeEntry: model.likesBySongId[item.songId],
                    onToggleLike: { entry in
                        model.setLike(songId: item.songId, likeCount: entry.likeCount, hasUserLiked: entry.liked)
                    },
                    brandHex: brandHex(for: item),
                    navigate: navigate,
                    onRequireLogin: { showVoteLoginPrompt = true },
                    onOpen: { openSongPager(at: item) }
                )
            }
        }
    }

    /// 奥付。このセトリを入れた人を末尾に載せる。誰も関わっていなければ出さない。
    @ViewBuilder
    private var creditsRows: some View {
        if !creditLines.isEmpty {
            ImasQuietSectionHeader(String(localized: L10n.Events.creditTitle)).quietRow(top: ImasQuiet.sectionTop, bottom: ImasQuiet.captionGap)
            ImasQuietGroup {
                ForEach(Array(creditLines.enumerated()), id: \.offset) { index, line in
                    ImasValueRow(key: Self.creditRoleLabel(line.role), value: Self.creditNames(line))
                        .imasQuietDivider(index > 0)
                }
            }
            .quietRow()
            ImasQuietFootnote(text: String(localized: L10n.Events.creditFooter))
                .quietRow(top: ImasQuiet.captionGap)
        }
    }

    private static func creditRoleLabel(_ role: ShowCreditRole) -> String {
        switch role {
        case .setlist: String(localized: L10n.Events.creditRoleSetlist)
        case .performers: String(localized: L10n.Events.creditRolePerformers)
        case .lyrics: String(localized: L10n.Events.creditRoleLyrics)
        }
    }

    /// 「A・B ほか 2 人」。名前を載せる人がいなければ「3 人」。
    private static func creditNames(_ line: ShowCreditLine) -> String {
        let names = line.names.joined(separator: "・")
        if line.unnamedCount == 0 { return names }
        return names.isEmpty ? String(localized: L10n.Events.creditUnnamed(count: Int(line.unnamedCount))) : String(localized: L10n.Events.creditNamesAnd(names: names, count: Int(line.unnamedCount)))
    }

    // MARK: 予想

    /// これからの公演の予想。セトリがまだ無ければ「公演前です」も添える。
    @ViewBuilder
    private var predictionRows: some View {
        if let show {
            SetlistPredictionView(
                showId: show.id,
                showName: show.name,
                seed: model.showBrandHex ?? brandSeed,
                presentSongPicker: { onSelect in
                    songPicker = SongPickerRequest(showId: show.id, onSelect: onSelect)
                }
            )
            .environment(database)

            if setlist.isEmpty {
                ImasEmptyState(
                    systemImage: "calendar.badge.clock",
                    title: String(localized: L10n.Events.pageBeforeShowTitle),
                    message: String(localized: L10n.Events.pageBeforeShowMessage),
                    seed: seed, brand: brandSeed
                )
                .quietRow()
            }
        }
    }

    // MARK: 出演

    @ViewBuilder
    private var castRow: some View {
        Group {
            if let attendance = eventVM.attendance, !attendance.brandIdols.isEmpty {
                EventCastPanel(
                    attendance: attendance,
                    unitIndex: eventVM.unitIndex,
                    seed: seed,
                    brandSeed: brandSeed,
                    focusShowId: shows.count > 1 ? show?.id : nil,
                    navigate: { go($0) }
                )
            } else {
                ImasCardList {
                    ImasEmptyState(
                        systemImage: "person.2",
                        title: String(localized: L10n.Events.pageNoCastTitle),
                        message: String(localized: L10n.Events.pageNoCastMessage),
                        seed: seed, brand: brandSeed
                    )
                }
            }
        }
        .padding(.horizontal, DS.Space.screen)
        .padding(.bottom, DS.Space.section)
        .quietRow(top: ImasQuiet.groupTop)
    }

    // MARK: 公演情報

    @ViewBuilder
    private var infoRow: some View {
        if let event, let show {
            ShowPageInfoPanel(
                event: event, show: show, eventVM: eventVM,
                tickets: model.tickets, venueDirectory: model.venueDirectory,
                seed: seed, brandSeed: brandSeed,
                go: { go($0) }
            )
            .padding(.bottom, DS.Space.section)
            .quietRow(top: ImasQuiet.groupTop)
        }
    }

    // MARK: - ツールバー

    @ToolbarContentBuilder
    private var toolbarItems: some ToolbarContent {
        // 頭に公演名を大きく出しているので、バーの 1 行の題は重ねない。
        // navigationTitle 自体は戻るボタンの長押し履歴と VoiceOver のために残す。
        ToolbarItem(placement: .principal) { Text("").accessibilityHidden(true) }
        ToolbarItem(placement: .topBarTrailing) {
            if setlist.isEmpty {
                // SNS シェア (Universal Links)。リンクを踏むとこの公演に直接着地する。
                ShareLink(item: shareText) {
                    Image(systemName: "square.and.arrow.up")
                }
                .accessibilityLabel(String(localized: L10n.Events.menuShareShow))
            } else {
                Menu {
                    Button {
                        AppAnalytics.tap("show_page.share.setlist_image")
                        showSetlistImage = true
                    } label: {
                        Label(String(localized: L10n.Events.menuSetlistImage), systemImage: "photo.on.rectangle")
                    }
                    ShareLink(item: shareText) {
                        Label(String(localized: L10n.Events.menuShareLink), systemImage: "link")
                    }
                } label: {
                    Image(systemName: "square.and.arrow.up")
                }
                .accessibilityLabel(String(localized: L10n.Events.menuShareShow))
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                // 並びも文言も imas-core (`setlistDisplayModes`) が持つ。
                Picker(String(localized: L10n.Events.menuDisplay), selection: displayModeBinding) {
                    ForEach(setlistDisplayModes(), id: \.raw) { option in
                        Text(option.label).tag(option.raw)
                    }
                }
                .pickerStyle(.inline)

                if EditPermission.showEditAffordance {
                    Button { start(.setlist) } label: { Label(String(localized: L10n.Events.menuEditSetlist), systemImage: "pencil") }
                    Button { start(.show) } label: { Label(String(localized: L10n.Events.menuEditShow), systemImage: "calendar.badge.clock") }
                    Button { start(.createShow) } label: { Label(String(localized: L10n.Events.menuAddShow), systemImage: "plus.circle") }
                    Button { start(.event) } label: { Label(String(localized: L10n.Events.menuEditEvent), systemImage: "square.and.pencil") }
                }
                Button {
                    AppAnalytics.tap("show_page.create_performance_poll")
                    if AuthService.shared.isSignedIn { showPollCreate = true } else { showPollLogin = true }
                } label: {
                    Label(String(localized: L10n.Events.menuMakePoll), systemImage: "chart.bar.doc.horizontal")
                }
                // セトリ編集は show 単位スナップショット (ShowSetlist) として履歴化される。
                if let show {
                    NavigationLink {
                        EditHistoryView(recordType: "ShowSetlist", recordName: show.id, title: show.name)
                    } label: {
                        Label(String(localized: L10n.Events.menuSetlistHistory), systemImage: "clock.arrow.circlepath")
                    }
                }
                if let event {
                    NavigationLink {
                        EditHistoryView(recordType: "Event", recordName: event.id, title: event.name)
                    } label: {
                        Label(String(localized: L10n.Events.menuEventHistory), systemImage: "clock.arrow.circlepath")
                    }
                }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                // 開催前は予測の上位を流れに並べ (予習)、セトリがあれば披露順に流す (復習)。
                if let prepDJLabel, let show {
                    Button {
                        AppAnalytics.tap("prep_dj.open")
                        prepDJ = PrepDJTarget(showId: show.id)
                    } label: {
                        Label(prepDJLabel, systemImage: "waveform")
                    }
                }
                Button {
                    Task { await addToAppleMusicPlaylist() }
                } label: {
                    Label(String(localized: L10n.Events.menuAppleMusic), systemImage: "music.note.list")
                }
                Button {
                    showSpotifyExport = true
                } label: {
                    Label(String(localized: L10n.Events.menuSpotify), systemImage: "square.and.arrow.up")
                }
                .disabled(setlist.isEmpty)

                Button {
                    Task { await playAllPreview() }
                } label: {
                    Label(String(localized: L10n.Events.menuPlayPreviews), systemImage: "play.fill")
                }

                if MusicKitService.shared.isPlaying {
                    Button {
                        MusicKitService.shared.stop()
                    } label: {
                        Label(String(localized: L10n.Events.menuStop), systemImage: "stop.fill")
                    }
                }
            } label: {
                Image(systemName: "music.note.list")
            }
        }
    }

    /// 表示モードのピッカーに渡す束縛。選ばれた保存値をそのまま書く (解釈はコア)。
    private var displayModeBinding: Binding<String> {
        Binding(
            get: { setlistDisplayModes().first { $0.mode == displayMode }?.raw ?? "" },
            set: { raw in
                AppAnalytics.tap("setlist.display_mode.\(raw)")
                withAnimation(.easeInOut(duration: 0.15)) { displayModeRaw = raw }
            }
        )
    }

    // MARK: - 編集

    /// 編集を始める。ログイン済みなら即 sheet、未ログインならログイン誘導 → ログイン後に再開。
    private func start(_ intent: EditIntent) {
        guard EditPermission.canEdit else {
            pendingEdit = intent
            showLoginPrompt = true
            return
        }
        present(intent)
    }

    private func resumePendingEdit() {
        guard let intent = pendingEdit, EditPermission.canEdit else {
            pendingEdit = nil
            return
        }
        pendingEdit = nil
        present(intent)
    }

    private func present(_ intent: EditIntent) {
        switch intent {
        case .setlist: showEditSheet = true
        case .event: editEvent = event
        case .show: editShow = show
        case .createShow: showShowCreate = true
        }
    }

    // MARK: - 読み込み

    /// ライブ全体を読む。公演から開いたときは、まず親のライブを引く。
    private func loadEvent() async {
        var target = entryEvent
        if target == nil, let entryShow {
            do {
                target = try await AppContainer.shared.eventReading.event(id: entryShow.eventId)
            } catch {
                Logger.database.error("load_failed show_page_event: \(error.localizedDescription)")
            }
            loadedEvent = target
        }
        guard let target else {
            eventLoaded = true
            return
        }
        RecentsService.shared.record(kind: .event, id: target.id, name: target.name)
        await eventVM.loadData(event: target)
        eventLoaded = true
        // ライブから開いたときに出す日 (今日以降の最初の公演。全部終わっていれば最初。決め方はコア)。
        if selectedShowId.isEmpty,
           let index = showPageDefaultShowIndex(dates: eventVM.shows.map(\.date), today: JSTDay.today()),
           eventVM.shows.indices.contains(Int(index)) {
            selectedShowId = eventVM.shows[Int(index)].id
        }
    }

    /// 選んだ日のセトリと、その日に付くもの (参戦レポ・予習 DJ・奥付) を読む。
    private func loadShow() async {
        guard let show else { return }
        if setlistModels[show.id] == nil {
            let fresh = SetlistViewModel()
            setlistModels[show.id] = fresh
            await fresh.load(show: show)
            await fresh.loadVenueDirectory()
        }
        myPickIdolIds = Set(UserMarkService.shared.allMarked(kind: .myPick, entity: .idol))
        await loadRowMeta()
        prepDJLabel = await PrepDJRunner.entryLabel(showId: show.id)
        creditLines = await ContributionFeedbackStore.shared.creditLines(showId: show.id)
        await ContributionFeedbackStore.shared.reportShowView(showId: show.id)
        await report.load(showId: show.id)
    }

    private func reloadSetlist() async {
        guard let show, let current = setlistModels[show.id] else { return }
        await current.load(show: show)
        await loadRowMeta()
        prepDJLabel = await PrepDJRunner.entryLabel(showId: show.id)
        await report.load(showId: show.id)
    }

    private func loadRowMeta() async {
        guard let show, let current = setlistModels[show.id] else { return }
        await current.loadRowMeta(showId: show.id, nameMode: performerName, displayMode: displayMode)
    }

    // MARK: - プレイリスト

    /// Apple Music にプレイリストを作成してセトリの曲を追加
    private func addToAppleMusicPlaylist() async {
        // 認可は起動時に取らないので、使う直前に取る (契約の有無もここで読み直す)。
        await MusicKitService.shared.requestAuthorization()
        guard MusicKitService.shared.hasAppleMusicSubscription else {
            playlistMessage = String(localized: L10n.Events.playlistNeedSubscription)
            showPlaylistAlert = true
            return
        }

        let songIds: [MusicItemID] = setlist.compactMap { item in
            guard let amId = item.appleMusicId, !amId.isEmpty else { return nil }
            return MusicItemID(rawValue: amId)
        }

        guard !songIds.isEmpty else {
            playlistMessage = String(localized: L10n.Events.playlistNoSongs)
            showPlaylistAlert = true
            return
        }

        let name = shareName
        isCreatingPlaylist = true
        playlistProgress = (0, songIds.count)
        defer { isCreatingPlaylist = false }

        do {
            var songs: [MusicKit.Song] = []
            for (index, id) in songIds.enumerated() {
                if let song = try await Self.fetchCatalogSong(id: id) {
                    songs.append(song)
                }
                playlistProgress = (index + 1, songIds.count)
            }

            playlistProgress = (0, songs.count)
            let playlist = try await MusicLibrary.shared.createPlaylist(
                name: name,
                description: String(localized: L10n.Events.playlistDescription)
            )
            for (index, song) in songs.enumerated() {
                try await MusicLibrary.shared.add(song, to: playlist)
                playlistProgress = (index + 1, songs.count)
            }

            playlistMessage = String(localized: L10n.Events.playlistCreated(name: name, count: songs.count))
            showPlaylistAlert = true
        } catch {
            playlistMessage = String(localized: L10n.Events.playlistFailed(reason: error.localizedDescription))
            showPlaylistAlert = true
        }
    }

    /// 全曲プレビューを順番に再生
    private func playAllPreview() async {
        for item in setlist {
            let info = await MusicKitService.shared.fetchSongInfo(appleMusicId: item.appleMusicId)
            if let previewURL = info?.previewURL {
                MusicKitService.shared.togglePreview(url: previewURL, songId: item.songId)
                // プレビューは約30秒、次の曲まで待つ
                try? await Task.sleep(for: .seconds(32))
                if !MusicKitService.shared.isPlaying { break } // 手動停止された
            }
        }
    }
}

private struct ShowPageSetlistSection: Identifiable {
    var id: Int
    var name: String
    var items: [SetlistRow]
}

/// 公演の画面が出すシート (参加レポのものは `ShowReportPresentations`)。
private struct ShowPageSheets: ViewModifier {
    let database: AppDatabase
    let show: Show?
    let event: Event?
    let shows: [Show]
    let setlist: [SetlistRow]
    @Binding var prepDJ: PrepDJTarget?
    @Binding var showPollCreate: Bool
    @Binding var showPollLogin: Bool
    @Binding var showSpotifyExport: Bool
    @Binding var showPlaylistAlert: Bool
    let playlistMessage: String
    @Binding var sheetDestination: DetailDestination?
    @Binding var showEditSheet: Bool
    @Binding var editEvent: Event?
    @Binding var editShow: Show?
    @Binding var showShowCreate: Bool
    @Binding var showLoginPrompt: Bool
    @Binding var showVoteLoginPrompt: Bool
    @Binding var songPicker: SongPickerRequest?
    let onSetlistEdited: () -> Void
    let onShowsEdited: () -> Void
    let onSignedIn: () -> Void

    func body(content: Content) -> some View {
        content
            .sheet(item: $prepDJ) { PrepDJSheet(showId: $0.showId) }
            .sheet(isPresented: $showPollCreate) {
                if let show {
                    PollCreateSheet(initialSubject: PollSubject(kind: .show, id: show.id), initialTarget: .performance) { _ in }
                        .environment(database)
                }
            }
            .sheet(isPresented: $showPollLogin) {
                LoginToEditSheet(onSignedIn: { showPollCreate = true })
            }
            .sheet(isPresented: $showSpotifyExport) {
                SpotifyExportSheet(name: show?.name ?? "", songs: setlist.map { ($0.songId, $0.songTitle) })
            }
            .alert(String(localized: L10n.Events.playlistTitle), isPresented: $showPlaylistAlert) {
                Button("OK") {}
            } message: {
                Text(playlistMessage)
            }
            .sheet(item: $sheetDestination) { dest in
                DetailSheetView(destination: dest)
                    .environment(database)
            }
            .modifier(ShowPageEditSheets(
                database: database, show: show, event: event, shows: shows,
                showEditSheet: $showEditSheet, editEvent: $editEvent, editShow: $editShow,
                showShowCreate: $showShowCreate, showLoginPrompt: $showLoginPrompt,
                showVoteLoginPrompt: $showVoteLoginPrompt, songPicker: $songPicker,
                onSetlistEdited: onSetlistEdited, onShowsEdited: onShowsEdited, onSignedIn: onSignedIn))
    }
}

/// 編集のシート (セトリ・公演・ライブ) とログインの案内。
private struct ShowPageEditSheets: ViewModifier {
    let database: AppDatabase
    let show: Show?
    let event: Event?
    let shows: [Show]
    @Binding var showEditSheet: Bool
    @Binding var editEvent: Event?
    @Binding var editShow: Show?
    @Binding var showShowCreate: Bool
    @Binding var showLoginPrompt: Bool
    @Binding var showVoteLoginPrompt: Bool
    @Binding var songPicker: SongPickerRequest?
    let onSetlistEdited: () -> Void
    let onShowsEdited: () -> Void
    let onSignedIn: () -> Void

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $showEditSheet, onDismiss: onSetlistEdited) {
                if let show {
                    SetlistEditView(show: show)
                        .environment(database)
                }
            }
            .sheet(item: $editEvent) { ev in
                EventEditView(event: ev).environment(database)
            }
            .sheet(item: $editShow, onDismiss: onShowsEdited) { sh in
                ShowEditView(show: sh).environment(database)
            }
            .sheet(isPresented: $showShowCreate, onDismiss: onShowsEdited) {
                if let event {
                    ShowEditView(newShowEventId: event.id, suggestedSortOrder: shows.count)
                        .environment(database)
                }
            }
            .sheet(isPresented: $showLoginPrompt) {
                LoginToEditSheet(onSignedIn: onSignedIn)
            }
            .sheet(isPresented: $showVoteLoginPrompt) {
                LoginToEditSheet()
            }
            .sheet(item: $songPicker) { req in
                SongSearchPickerView(showId: req.showId) { songs in req.onSelect(songs) }
                    .environment(database)
            }
    }
}

/// 予想セトリの曲追加 picker presentation 要求。`.sheet(item:)` 用に Identifiable。
/// タップごとに新インスタンス (新 id) を生成して presentation をトリガする。
struct SongPickerRequest: Identifiable {
    let id = UUID()
    /// 「出演者のオリ曲のみ」トグルの対象公演。 nil なら絞り込みトグルを出さない。
    let showId: String?
    let onSelect: ([Song]) -> Void
}
