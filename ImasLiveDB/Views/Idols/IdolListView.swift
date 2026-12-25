import os
import SwiftUI

enum IdolDisplayMode: String, CaseIterable {
    case idolName = "アイドル名"
    case cvName = "CV名"
}

enum IdolListMode: String, CaseIterable {
    case list
    case grid
}

struct IdolListView: View {
    @Environment(AppDatabase.self) private var database
    @Environment(CloudKitSyncEngine.self) private var syncEngine
    @AppStorage("defaultBrandId") private var defaultBrandId: String = ""
    @AppStorage("idol_list_mode") private var idolListModeRaw: String = IdolListMode.list.rawValue
    @State private var navPath = NavigationPath()
    @State private var vm = IdolListViewModel()
    @AppStorage("idol_display_mode") private var displayModeRaw: String = IdolDisplayMode.idolName.rawValue
    /// アイドル名表示中に CV 名を別行で併記するか。
    @AppStorage("idol_show_cv") private var showCV: Bool = false

    private var displayMode: IdolDisplayMode {
        IdolDisplayMode(rawValue: displayModeRaw) ?? .idolName
    }
    @State private var selectedBrandIds: Set<String> = []
    /// `selectedBrandIds` に一度でも変化があったか (デフォルトブランドの自動適用も含む)。
    /// true になった後は `onAppear` でのデフォルトブランド再適用を行わない
    /// (ユーザーが明示的にブランドフィルタを解除した状態で、タブ再訪時に無言で
    /// デフォルトが復活するのを防ぐため)。
    @State private var hasUserInteractedWithBrandFilter = false
    @State private var selectedAttribute: String? = nil
    /// 属性をさらに分けたサブ属性 (ミリシタ BATTLE OF THEATER)。属性を選んだときだけ選べる。
    @State private var selectedSubAttribute: String? = nil
    @AppStorage("idols_require_my_pick") private var requireMyPick: Bool = false
    @AppStorage("idols_require_favorite") private var requireFavorite: Bool = false
    @AppStorage("idols_require_note") private var requireNote: Bool = false
    /// 並び順。公式順以外はブランドの区切りを外した通し表示になる。
    @AppStorage("idols_sort_order") private var sortOrderRaw: String = IdolSortOrder.official.rawValue
    /// nil = sortOrder の既定方向、true=昇順、false=降順。
    @AppStorage("idols_sort_ascending") private var sortAscendingRaw: Int = 0
    @State private var collapsedBrands: Set<String> = []
    @State private var sheetIdol: Idol?
    @State private var showFilterSheet = false
    @State private var searchText = ""
    /// 検索欄の語をアイドル名 / CV 名のどちらとして引くか。
    @AppStorage("idols_search_target") private var searchTargetRaw: String = IdolSearchTarget.name.rawValue
    /// タブを跨いだ検索の引き継ぎ (「他のタブに N 件」の受け側)。
    @State private var crossTab = CrossTabSearch.shared
    /// 一覧タブ (0=アイドル, 1=ユニット)。
    @State private var listTab = 0
    /// ユニットタブの ViewModel。ここで hoist して `UnitListContent` に注入することで、
    /// タブ切替で `UnitListContent` が再生成されても検索語・ロード済みデータ・スクロール位置を保持する。
    @State private var unitVM = UnitListViewModel()

    private var searchTarget: IdolSearchTarget {
        IdolSearchTarget(rawValue: searchTargetRaw) ?? .name
    }

    private var idolListMode: IdolListMode {
        IdolListMode(rawValue: idolListModeRaw) ?? .list
    }

    private var sortOrder: IdolSortOrder {
        IdolSortOrder(rawValue: sortOrderRaw) ?? .official
    }

    /// AppStorage は Optional<Bool> を持てないので Int で三値を表す (0=既定 / 1=昇順 / 2=降順)。
    private var sortAscending: Bool? {
        switch sortAscendingRaw {
        case 1: return true
        case 2: return false
        default: return nil
        }
    }

    private var activeFilterCount: Int {
        (selectedBrandIds.isEmpty ? 0 : 1)
        + (selectedAttribute != nil ? 1 : 0)
        + (selectedSubAttribute != nil ? 1 : 0)
        + (requireMyPick ? 1 : 0)
        + (requireFavorite ? 1 : 0)
        + (requireNote ? 1 : 0)
    }

    private var brandsKey: String {
        selectedBrandIds.isEmpty ? "" : selectedBrandIds.sorted().joined(separator: ",")
    }

    /// 絞り込み状態をまとめた識別子（task(id:) 用。selectedBrandIds 等の変化でのみ再計算）。
    /// 再計算 (`task(id:)`) のトリガーキー。並び順もここに含める
    /// (含め忘れると、フィルタシートで並び順を変えても一覧が旧い並びのまま残る)。
    private var filterKey: String {
        "\(brandsKey)_\(selectedAttribute ?? "")_\(selectedSubAttribute ?? "")_\(requireMyPick)_\(requireFavorite)_\(requireNote)_\(sortOrderRaw)_\(sortAscendingRaw)"
    }

    private var filterBadgeCount: Int {
        var count = activeFilterCount
        if displayMode != .idolName { count += 1 }
        return count
    }

    private var idolMenuActions: [ListToolbarAction] {
        var actions: [ListToolbarAction] = [
            ListToolbarAction(
                id: "grid",
                title: idolListMode == .grid ? String(localized: L10n.Units.listViewModeListA11y) : String(localized: L10n.Units.listViewModeGridA11y),
                systemImage: idolListMode == .grid ? "list.bullet" : "square.grid.3x2"
            ) {
                AppAnalytics.tap("idol_list.grid_toggle")
                idolListModeRaw = (idolListMode == .grid ? IdolListMode.list : .grid).rawValue
            }
        ]
        if filterBadgeCount > 0 {
            actions.append(ListToolbarAction(id: "clear", title: String(localized: L10n.Events.filterClear),
                                             systemImage: "xmark.circle", isDestructive: true) {
                AppAnalytics.tap("idol_list.filter_clear")
                clearAllFilters()
            })
        }
        return actions
    }

    /// 全フィルタを解除する。`activeFilterCount`/`filterBadgeCount` が数える全項目
    /// (ブランド/属性/表示形式 + 担当/お気に入り/メモ) を漏れなくリセットする。
    /// ユーザーの明示的な操作なので、以後 `onAppear` のデフォルトブランド再適用は行わない。
    private func clearAllFilters() {
        selectedBrandIds = []
        selectedAttribute = nil
        selectedSubAttribute = nil
        displayModeRaw = IdolDisplayMode.idolName.rawValue
        requireMyPick = false
        requireFavorite = false
        requireNote = false
    }

    var body: some View {
        NavigationStack(path: $navPath) {
            VStack(spacing: 0) {
                listTabBar
                Group {
                    if listTab == 0 {
                        idolBody
                    } else {
                        // ユニット側は自前でナビバーの絞り込み欄とツールバーを持つ
                        // (こちらの `standardListToolbar` は `idolBody` に付いていて、
                        // アイドルタブが表示されている間しか木に居ないため)。
                        UnitListContent(vm: unitVM)
                    }
                }
            }
        }
    }

    /// 一覧タブ (アイドル/ユニット)。ナビゲーションタイトル下・検索バー上に固定表示する。
    private var listTabBar: some View {
        ImasTabs(labels: [String(localized: L10n.Idols.listTabIdols), String(localized: L10n.Idols.listTabUnits)], selection: $listTab)
            .padding(.horizontal, DS.sp5)
            .padding(.top, DS.sp3)
            .padding(.bottom, DS.sp2)
    }

    @ViewBuilder
    private var idolBody: some View {
        VStack(spacing: 0) {
            searchTargetBar
            // 同じ語が曲・ライブに何件あるか (虫眼鏡を畳んだ代わりの導線)。
            CrossTabCountChips(query: searchText, from: .idols)
            if vm.isLoading {
                ScrollView {
                    if idolListMode == .grid {
                        ImasGridSkeleton(columns: 4, count: 16)
                    } else {
                        ImasListSkeleton(rows: 12, thumb: .circle).padding(.top, DS.sp3)
                    }
                }
                .scrollDisabled(true)
            } else if !searchText.isEmpty && vm.filteredIdols.isEmpty {
                Spacer()
                if let other = otherSearchTarget, count(for: other) > 0 {
                    // もう片方でなら当たる。分けたせいで引けなくなったように見せない。
                    ImasEmptyState(
                        systemImage: "line.3.horizontal.decrease",
                        title: String(localized: L10n.Idols.listTargetEmptyTitle(target: searchTarget.displayName)),
                        message: String(localized: L10n.Idols.listTargetEmptyMessage(query: searchText, target: other.displayName, count: count(for: other))),
                        actionTitle: String(localized: L10n.Idols.listTargetEmptyAction(target: other.displayName)),
                        action: { selectSearchTarget(other) }
                    )
                } else {
                    ImasEmptyState(
                        systemImage: "line.3.horizontal.decrease",
                        title: String(localized: L10n.Events.listSearchEmptyTitle),
                        message: String(localized: L10n.Idols.listSearchEmpty(query: searchText)),
                        actionTitle: String(localized: L10n.Events.listSearchEmptyAction),
                        action: { searchText = "" }
                    )
                }
                Spacer()
            } else if vm.filteredIdols.isEmpty {
                Spacer()
                ImasEmptyState(
                    systemImage: "line.3.horizontal.decrease.circle",
                    title: String(localized: L10n.Idols.listFilterEmpty),
                    message: String(localized: L10n.Common.filterEmptyMessage),
                    actionTitle: activeFilterCount > 0 ? String(localized: L10n.Events.filterClear) : nil,
                    action: activeFilterCount > 0 ? {
                        AppAnalytics.tap("idol_list.filter_clear")
                        clearAllFilters()
                    } : nil
                )
                Spacer()
            } else if idolListMode == .grid {
                IdolGridView(
                    idols: vm.filteredIdols,
                    brands: vm.visibleBrands,
                    pickIds: vm.pickIds,
                    metricLabels: vm.metricLabels,
                    flatHeader: sortOrder.keepsBrandGrouping
                        ? nil
                        : String(localized: L10n.Idols.listSortedCount(order: sortOrder.displayName, count: vm.filteredIdols.count))
                ) { idol in
                    sheetIdol = idol
                }
            } else {
                listBody
            }
        }
        // 行/セルが引くテーマは、一覧が組まれる前にここで 1 回の FFI にまとめて温める。
        // リスト表示とグリッド表示のどちらに切り替わってもここを通るので、温めは所有者である
        // この画面が持ち、下の `IdolGridView`/`listBody` 側では行わない。
        .imasThemePrewarm(population: vm.dataVersion, seeds: rowThemeSeeds)
        .background(DS.bg.ignoresSafeArea())
        // 絞り込み欄がナビバーの中にあるので `.searchable` のキャンセルボタンが無い。
        // スクロールでキーボードを閉じられないと、打った後に一覧が半分隠れたままになる。
        .scrollDismissesKeyboard(.immediately)
        .navigationTitle(String(localized: L10n.Nav.destinationIdols))
        // 絞り込みフィールドはナビバーの中 (standardListToolbar の principal)。
        // 大タイトルを出すと 2 行になってしまうので inline 固定。
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: searchText) { _, _ in
            vm.rebuild(filter: filterContext, sortOrder: sortOrder, ascending: sortAscending)
        }
        .onChange(of: searchTargetRaw) { _, _ in
            vm.rebuild(filter: filterContext, sortOrder: sortOrder, ascending: sortAscending)
        }
        // 「他のタブに N 件」から飛んで来たら、その語で絞り込む。
        .onChange(of: crossTab.target, initial: true) { _, _ in
            if let handed = crossTab.take(for: .idols) { searchText = handed }
        }
        .imasSideMenuEdge { SideMenuState.shared.open() }
        .toolbar {
            // 検索は一覧そのものを絞る。虫眼鏡のシートは結果がそこで完結してしまい、
            // ブランド絞り込みや並び順と合わせられなかった。
            standardListToolbar(
                filterBadge: filterBadgeCount,
                onFilter: {
                    AppAnalytics.tap("idol_list.filter")
                    showFilterSheet = true
                },
                menuActions: idolMenuActions
            ) {
                ImasSearchField(prompt: String(localized: L10n.Idols.listSearchPrompt), text: $searchText)
            }
        }
        .navigationDestination(for: Idol.self) { idol in
            IdolDetailView(idol: idol)
        }
        .sheet(item: $sheetIdol) { idol in
            DetailSheetView(destination: .idol(idol))
                .environment(database)
        }
        .sheet(isPresented: $showFilterSheet) {
            IdolFilterSheet(
                sortOrder: Binding(
                    get: { sortOrder },
                    set: { sortOrderRaw = $0.rawValue }
                ),
                sortAscending: Binding(
                    get: { sortAscending },
                    set: { sortAscendingRaw = $0 == nil ? 0 : ($0! ? 1 : 2) }
                ),
                selectedBrandIds: $selectedBrandIds,
                selectedAttribute: $selectedAttribute,
                selectedSubAttribute: $selectedSubAttribute,
                displayMode: Binding(
                    get: { displayMode },
                    set: { displayModeRaw = $0.rawValue }
                ),
                showCV: $showCV,
                requireMyPick: $requireMyPick,
                requireFavorite: $requireFavorite,
                requireNote: $requireNote
            )
            .environment(database)
            .presentationDetents([.medium, .large])
        }
        .perfShown("tab.idols", when: !vm.isLoading && !vm.idols.isEmpty)
        .task { await vm.loadData(filter: filterContext, sortOrder: sortOrder, ascending: sortAscending) }
        // フィルタ変化時のみ再計算
        .task(id: filterKey) {
            vm.refreshPickIds()
            vm.rebuild(filter: filterContext, sortOrder: sortOrder, ascending: sortAscending)
        }
        .onChange(of: selectedBrandIds) { _, _ in
            hasUserInteractedWithBrandFilter = true
        }
        .onAppear {
            if !defaultBrandId.isEmpty && selectedBrandIds.isEmpty && !hasUserInteractedWithBrandFilter {
                selectedBrandIds = [defaultBrandId]
            }
            vm.refreshPickIds()
        }
        .trackScreen("idol_list")
    }

    /// 公式順以外の並びで使う「ブランドの区切りを外した通しリスト」。
    ///
    /// 身長順・年齢順はブランドを跨いで初めて意味を持つ指標なので、セクションで割らない。
    /// 各行には並び替えのキー値を併記して、何順に並んでいるか行から読めるようにする。
    private var flatListSection: some View {
        VStack(alignment: .leading, spacing: DS.sp3) {
            ImasSectionHeader(String(localized: L10n.Idols.listSorted(order: sortOrder.displayName)), count: String(localized: L10n.Calendar.peopleCount(count: vm.filteredIdols.count)), style: .small)
                .padding(.horizontal, DS.sp2)

            ImasCardList {
                ForEach(Array(vm.filteredIdols.enumerated()), id: \.element.id) { index, idol in
                    if index > 0 { ImasRowDivider(inset: 69) }
                    NavigationLink(value: idol) {
                        // 通しリストにはブランド別セクションが無いので、行ごとに引く。
                        idolRow(idol, brandColor: vm.brandColor(for: idol))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, DS.sp5)
    }

    /// 行が引くテーマのシード一式。リードバーは brand フォールバック付き、
    /// アバターと指標バッジはアイドル色単独で導出するので、両方の組を挙げる。
    /// 行に導出させると人数ぶん FFI 境界を跨ぐため、一覧を組む前に 1 回で温める。
    ///
    /// 絞り込み後ではなく **全件** を挙げるのは、絞り込み結果が常にその部分集合だから。
    /// 絞り込み後を渡すと母集団が打鍵のたびに変わり、既に温め済みのものを毎回数え直すことになる。
    private func rowThemeSeeds() -> [ThemeSeedRequest] {
        vm.idols.flatMap { idol in
            [ThemeSeedRequest(seed: idol.color, brand: vm.brandColor(for: idol)),
             ThemeSeedRequest(seed: idol.color, brand: nil)]
        }
    }

    // MARK: - List Body (ブランド別・inset grouped 風)

    private var listBody: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: DS.sp6, pinnedViews: []) {
                if !sortOrder.keepsBrandGrouping {
                    flatListSection
                }
                ForEach(vm.visibleBrands) { brand in
                    let group = vm.groupedByBrand[brand.id] ?? []
                    VStack(alignment: .leading, spacing: DS.sp3) {
                        brandSectionHeader(brand, count: group.count)
                            .padding(.horizontal, DS.sp2)

                        if !collapsedBrands.contains(brand.id) {
                            ImasCardList {
                                ForEach(Array(group.enumerated()), id: \.element.id) { index, idol in
                                    // IdolAvatarView の外形フレームは isPick に関わらず一定 (担当リング込み
                                    // サイズ) になったため、テキスト開始位置は常に旧・担当時相当分右へ寄る。
                                    // 旧インセット (58) にリング分の増分 (+11) を足して追従させる。
                                    if index > 0 { ImasRowDivider(inset: 69) }
                                    NavigationLink(value: idol) {
                                        idolRow(idol, brandColor: brand.color)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, DS.sp5)
                }
            }
            .padding(.top, DS.sp3)
            .padding(.bottom, DS.sp7)
        }
        .refreshable {
            await syncEngine.performIncrementalSync(database: database)
            await vm.loadData(filter: filterContext, sortOrder: sortOrder, ascending: sortAscending)
        }
    }

    // MARK: - Section Header

    private func brandSectionHeader(_ brand: Brand, count: Int) -> some View {
        Button {
            toggleBrand(brand.id)
        } label: {
            HStack(spacing: DS.sp3) {
                BrandSectionHeader(brand: brand, count: count)
                ImasRowChevron()
                    .rotationEffect(.degrees(collapsedBrands.contains(brand.id) ? 0 : 90))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func toggleBrand(_ brandId: String) {
        if collapsedBrands.contains(brandId) {
            collapsedBrands.remove(brandId)
        } else {
            collapsedBrands.insert(brandId)
        }
    }

    // MARK: - Search Target

    /// 検索語を打っている間だけ出す「アイドル名 / CV名」の切替。件数を添えて、
    /// 今の切替で 0 件でももう片方に居ることが一目で分かるようにする。
    @ViewBuilder
    private var searchTargetBar: some View {
        if !searchText.isEmpty, vm.searchCounts != nil {
            ImasTabs(
                options: IdolSearchTarget.allCases,
                selection: Binding(get: { searchTarget }, set: { selectSearchTarget($0) })
            ) { target in "\(target.displayName) \(count(for: target))" }
                .padding(.horizontal, DS.sp5)
                .padding(.vertical, DS.sp2)
        }
    }

    private var otherSearchTarget: IdolSearchTarget? {
        IdolSearchTarget.allCases.first { $0 != searchTarget }
    }

    private func count(for target: IdolSearchTarget) -> Int {
        guard let counts = vm.searchCounts else { return 0 }
        return Int(target == .name ? counts.name : counts.voiceActor)
    }

    private func selectSearchTarget(_ target: IdolSearchTarget) {
        AppAnalytics.tap("idol_list.search_target")
        searchTargetRaw = target.rawValue
    }

    // MARK: - Filter Context

    /// View 側の選択状態 + マーク集合 (UserMarkService 参照は @Observable 観測のため View 文脈) を
    /// 純粋 UseCase 用の条件オブジェクトへまとめる。castNames は VM 側で補完するので渡さない。
    private var filterContext: IdolFilterContext {
        let markService = UserMarkService.shared
        var ctx = IdolFilterContext(
            selectedBrandIds: selectedBrandIds,
            selectedAttribute: selectedAttribute,
            selectedSubAttribute: selectedSubAttribute,
            searchText: searchText,
            searchTarget: searchTarget)
        if requireMyPick {
            ctx.requireMyPick = true
            ctx.myPickIds = Set(markService.allMarked(kind: .myPick, entity: .idol))
        }
        if requireFavorite {
            ctx.requireFavorite = true
            ctx.favoriteIds = Set(markService.allMarked(kind: .favorite, entity: .idol))
        }
        if requireNote {
            ctx.requireNote = true
            ctx.noteIds = Set(markService.allMarked(kind: .note, entity: .idol))
        }
        return ctx
    }

    // MARK: - Row Text

    private func displayName(for idol: Idol) -> String {
        displayMode == .cvName ? (vm.castNames[idol.id] ?? idol.name) : idol.name
    }

    /// 2 行目 (読み or アイドル名)。CV 表示中はタイトルが CV 名なので副題はアイドル名、
    /// それ以外は読み (旧実装は CV 表示でも読みがアイドルのままだった不整合を解消)。
    private func secondaryText(for idol: Idol) -> String? {
        displayMode == .cvName ? idol.name : idol.nameKana
    }

    /// 3 行目の CV 行 (別行)。CV 併記 ON かつアイドル名表示中のみ
    /// (CV 表示中は CV がタイトルなので併記不要)。読みと連結せず独立行で出して途中改行を防ぐ。
    private func cvText(for idol: Idol) -> String? {
        guard showCV, displayMode == .idolName, let cv = vm.castNames[idol.id] else { return nil }
        return "CV: \(cv)"
    }

    // MARK: - Row

    /// アイドル行。表示形式 (アイドル名/CV名) で主題が入れ替わるため `ImasIdolRow` ではなく
    /// `ImasRow` を直接組む (題を常にアイドル名に固定する `ImasIdolRow` では表現できない)。
    /// アイコン (写真 / 無ければ判子) + 名前 + 副題 (よみ or CV) + CV 併記行 + 並べ替えの根拠 + 担当の印 + 矢印。
    private func idolRow(_ idol: Idol, brandColor: String?) -> some View {
        ImasRow(
            title: displayName(for: idol),
            subtitle: secondaryText(for: idol),
            leading: .avatar(label: idol.shortName, seed: idol.color, brand: brandColor,
                             imageURL: CustomImageService.shared.imageURL(for: idol.id),
                             isPick: vm.pickIds.contains(idol.id)),
            trailing: .custom(AnyView(
                HStack(spacing: DS.Space.gap) {
                    // 何順で並んでいるか行から読めるようにする並べ替えの根拠 (公式順/五十音順では nil)。
                    if let metric = vm.metricLabels[idol.id] {
                        ImasMetric(value: metric, size: .medium)
                    }
                    MyPickToggleButton(id: idol.id, seed: idol.color, brand: brandColor)
                    ImasRowChevron()
                }
            )),
            titleLineLimit: 1
        ) {
            if let cvLine = cvText(for: idol) {
                Text(cvLine).imasText(.meta)
            }
        }
    }
}
