import os
import SwiftUI

/// 楽曲の絞り込みシート。
///
/// 上半分はモックの区画 (曲タイプ / サブスク / サービス / 名前で選ぶ)。ここで選んだものは
/// `sheetQuery` (コアの `SongSearchQuery`) に入り、一覧の検索欄の文から拾った条件と合わせて
/// 引かれる (札も同じものが検索欄の下に並び、どちらで外しても同じ)。
/// 下半分は従来の項目 (表示形式・マイマーク・歌詞・並び順・ブランド・隠すもの・KAMISABI)。
struct SongFilterView: View {
    @Environment(AppDatabase.self) private var database
    @Environment(\.dismiss) private var dismiss

    /// 一覧を絞り込む文。入力欄は一覧側にあり、ここではリセットのためだけに持つ。
    @Binding var nameFilter: String
    /// ブランドの選択 (ブランドだけを使う)。
    @Binding var filter: SongSearchFilter
    /// 曲タイプ・サブスク・サービス・歌唱・作家・CD・ライブ・会場の条件。
    @Binding var sheetQuery: SongSearchQuery
    /// 並び (`SongSearchSort` の鍵)。空 = おまかせ。
    @Binding var sortKey: String
    /// nil = その並びのデフォルト方向、 true=昇順、 false=降順
    @Binding var sortAscending: Bool?
    @Binding var listMode: SongListMode
    @Binding var collectFilter: SongCollectFilter
    @Binding var myMarkFilter: SongMyMarkFilter
    /// 「その他」(歌枠カバー等 brand_id='other') をブラウズ一覧に出すか。
    @Binding var showOtherBrand: Bool
    /// ライブ履歴のみのファントム曲を一覧から隠すか。
    @Binding var excludeLiveOnly: Bool
    /// コールガイド (歌詞行のコール・手拍子) が書き込まれている曲だけに絞るか。
    @Binding var callGuideOnly: Bool
    /// 歌詞のタイミング (行の再生位置) が記録されている曲だけに絞るか。
    @Binding var lyricTimingOnly: Bool
    @Binding var partsOnly: Bool
    /// 歌詞が登録 (公開) されている曲だけに絞るか。
    @Binding var lyricsOnly: Bool
    /// 音楽カードゲーム「KAMISABI」の収録曲だけに絞るか。
    @Binding var kamisabiOnly: Bool

    @State private var brands: [Brand] = []
    /// 曲のブランド欄だけは「合同」も選べる (CD・ライブの画面は `brands`)。
    @State private var songBrands: [Brand] = []
    @State private var idols: [Idol] = []
    @State private var venueDirectory: VenueDirectory = .empty

    /// シートの中で組んでいる条件 (✓ で `sheetQuery` に書き戻す。× なら捨てる)。
    @State private var local = songSearchDefaultQuery()
    @State private var localBrandIds: Set<String> = []
    /// CD・ライブの行に出す名前 (選んだときにピッカーが返した名前)。
    @State private var labels: [String: String] = [:]
    @State private var path: [Page] = []
    @State private var didRestore = false
    @State private var showIdolPicker = false

    /// シートの中で押し進む画面。
    enum Page: Hashable {
        case creators
        case cd
        case cdGroup(kind: CdPickerRowKind, value: String, title: String)
        case live
        case venue
    }

    var body: some View {
        NavigationStack(path: $path) {
            List {
                if listMode == .songs {
                    ImasListSection(String(localized: L10n.Songs.filterType)) {
                        songTypeChips
                            .padding(.horizontal, DS.Space.rowH)
                            .padding(.vertical, DS.Space.gap)
                    }
                    ImasListSection(String(localized: L10n.Songs.filterStreaming)) {
                        ImasSegmented(options: [StreamingState.any, .available, .unreleased],
                                      selection: $local.streaming.state) { state in
                            switch state {
                            case .any: String(localized: L10n.Songs.filterAll)
                            case .available: String(localized: L10n.Songs.filterAvailable)
                            case .unreleased: String(localized: L10n.Songs.filterUnreleased)
                            }
                        }
                        .padding(.horizontal, DS.Space.rowH)
                        .padding(.vertical, DS.Space.gap)
                    }
                    ImasListSection(String(localized: L10n.Songs.filterService)) {
                        serviceChips
                            .padding(.horizontal, DS.Space.rowH)
                            .padding(.vertical, DS.Space.gap)
                    }
                    ImasListSection(String(localized: L10n.Songs.filterByName)) {
                        Button { showIdolPicker = true } label: {
                            ImasNavRow(title: String(localized: L10n.Songs.filterSinger), value: singerValue)
                        }
                        .buttonStyle(.imasRow)
                        NavigationLink(value: Page.creators) {
                            ImasNavRow(title: String(localized: L10n.Songs.filterCreators), value: creatorValue, showsChevron: false)
                        }
                        NavigationLink(value: Page.cd) {
                            ImasNavRow(title: String(localized: L10n.Songs.filterCdSeries), value: cdValue, showsChevron: false)
                        }
                        NavigationLink(value: Page.live) {
                            ImasNavRow(title: String(localized: L10n.Nav.destinationEvents), value: liveValue, showsChevron: false)
                        }
                        NavigationLink(value: Page.venue) {
                            ImasNavRow(title: String(localized: L10n.Events.infoVenue), value: venueValue, showsChevron: false)
                        }
                    }
                }

                ImasListSection(String(localized: L10n.Songs.filterListMode)) {
                    ImasSegmented(options: SongListMode.allCases, selection: $listMode) { mode in
                        switch mode {
                        case .songs: String(localized: L10n.Nav.destinationSongs)
                        case .albums: String(localized: L10n.Songs.filterAlbums)
                        case .series: String(localized: L10n.Songs.filterSeries)
                        }
                    }
                    .padding(.horizontal, DS.Space.rowH)
                    .padding(.vertical, DS.Space.gap)

                    if listMode == .songs {
                        ImasSegmented(options: SongCollectFilter.allCases, selection: $collectFilter) { $0.displayName }
                            .padding(.horizontal, DS.Space.rowH)
                            .padding(.vertical, DS.Space.gap)
                    }
                }

                if listMode == .songs {
                    ImasListSection(String(localized: L10n.Songs.filterMyMarks), footer: String(localized: L10n.Songs.filterMyMarksFooter)) {
                        ImasToggleRow(title: String(localized: L10n.Songs.filterMyPickOnly), systemImage: "heart.fill", isOn: $myMarkFilter.requireMyPick)
                        ImasToggleRow(title: String(localized: L10n.Songs.filterFavoriteOnly), systemImage: "star.fill", isOn: $myMarkFilter.requireFavorite)
                        ImasToggleRow(title: String(localized: L10n.Songs.filterNoteOnly), systemImage: "note.text", isOn: $myMarkFilter.requireNote)
                    }
                }

                if listMode == .songs, LyricsFeature.isAvailable {
                    ImasListSection(String(localized: L10n.Songs.lyrics),
                                    footer: String(localized: L10n.Songs.filterLyricsFooter)) {
                        ImasToggleRow(title: String(localized: L10n.Songs.filterLyricsOnly), systemImage: "text.quote", isOn: $lyricsOnly)
                        ImasToggleRow(title: String(localized: L10n.Songs.filterCallOnly), systemImage: "hands.clap.fill", isOn: $callGuideOnly)
                        ImasToggleRow(title: String(localized: L10n.Songs.filterTimingOnly), systemImage: "metronome", isOn: $lyricTimingOnly)
                        ImasToggleRow(title: String(localized: L10n.Songs.filterPartsOnly), systemImage: "person.2.fill", isOn: $partsOnly)
                    }
                }

                ImasListSection(String(localized: L10n.Songs.filterSort)) {
                    ImasMenuRow(title: String(localized: L10n.Songs.filterSort), options: [""] + Self.sortOptions.map(\.key), selection: $sortKey) { key in
                        key.isEmpty ? String(localized: L10n.Songs.filterSortAuto) : (Self.sortOptions.first { $0.key == key }?.label ?? key)
                    }
                    if !sortKey.isEmpty { sortDirectionRow }
                }

                BrandFilterSection(brands: songBrands, selectedBrandIds: $localBrandIds)

                ImasListSection {
                    ImasToggleRow(title: String(localized: L10n.Songs.filterHideLiveOnly),
                                 subtitle: String(localized: L10n.Songs.filterHideLiveOnlyNote),
                                 isOn: $excludeLiveOnly)
                    ImasToggleRow(title: String(localized: L10n.Songs.filterShowOther),
                                 subtitle: String(localized: L10n.Songs.filterShowOtherNote),
                                 isOn: $showOtherBrand)
                }

                if listMode == .songs {
                    ImasListSection("KAMISABI",
                                    footer: String(localized: L10n.Songs.filterKamisabiFooter)) {
                        // 収録はカタログの事実、所持 (UserMarkKind.owned) はユーザーのマーク。
                        // 別物なので同じ記号 (shippingbox) を流用しない。
                        ImasToggleRow(title: String(localized: L10n.Songs.filterKamisabiOnly), systemImage: "suit.club.fill", isOn: $kamisabiOnly)
                    }
                }

                if hasActiveFilters {
                    ImasListSection {
                        ImasActionRow(title: String(localized: L10n.Songs.filterReset), systemImage: "arrow.counterclockwise", kind: .destructive) {
                            resetAll()
                        }
                    }
                }
            }
            .imasFilterSheetChrome(title: String(localized: L10n.Songs.filterTitle))
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        AppAnalytics.tap("song_filter.close")
                        dismiss()
                    } label: { Image(systemName: "xmark") }
                    .accessibilityLabel(String(localized: L10n.Common.actionClose))
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        AppAnalytics.tap("song_filter.apply")
                        applyFilter()
                        dismiss()
                    } label: { Image(systemName: "checkmark").fontWeight(.bold) }
                    .accessibilityLabel(String(localized: L10n.Common.actionApply))
                }
            }
            .navigationDestination(for: Page.self) { page in
                destination(page)
            }
            .sheet(isPresented: $showIdolPicker) {
                IdolPickerView(
                    title: String(localized: L10n.Songs.filterSinger),
                    idols: idols,
                    selected: Set(local.singers.map(\.id))
                ) { ids in
                    local.singers = ids.sorted().map { SingerCondition(id: $0, role: .original) }
                }
                .environment(database)
                .presentationDetents([.large])
            }
            .task { await loadData() }
            .trackScreen("song_filter")
        }
    }

    // MARK: - 押し進む画面

    @ViewBuilder
    private func destination(_ page: Page) -> some View {
        switch page {
        case .creators:
            SongCreatorFilterPage(creators: $local.creators)
        case .cd:
            CdSeriesPickerView(brands: brands, initialBrandId: initialBrandId,
                               onOpen: { path.append(.cdGroup(kind: $0, value: $1, title: $2)) },
                               onPick: pickCd)
        case let .cdGroup(kind, value, title):
            CdSeriesGroupView(brandIds: [], kind: kind, value: value, title: title, onPick: pickCd)
        case .live:
            LivePickerView(brands: brands, initialBrandId: initialBrandId,
                           selected: performed.lives.first) { live in
                setPerformed { $0.lives = live.map { [$0.eventId] } ?? [] }
                if let live { labels[live.eventId] = live.name }
                path = []
            }
        case .venue:
            VenuePickerView(directory: venueDirectory, selected: Binding(
                get: { venueDirectory.venues.first { performed.venues.contains($0.name) }?.id },
                set: { id in
                    let name = venueDirectory.venues.first { $0.id == id }?.name
                    setPerformed { $0.venues = name.map { [$0] } ?? [] }
                }))
        }
    }

    /// CD ピッカーで選んだもの。シリーズ丸ごとなら `seriesGroups`、CD なら `cdSeries`。
    private func pickCd(_ pick: CdPick) {
        switch pick {
        case let .cd(value, title):
            local.cdSeries = [value]
            local.seriesGroups = []
            labels[value] = title
        case let .series(name):
            local.seriesGroups = [name]
            local.cdSeries = []
        case let .cds(values, title):
            local.cdSeries = values
            local.seriesGroups = []
            if let first = values.first { labels[first] = title }
        case .none:
            local.cdSeries = []
            local.seriesGroups = []
        }
        path = []
    }

    // MARK: - 曲タイプ・サービス

    /// 曲タイプは 1 つ選ぶ (「すべて」= 絞らない)。
    private var songTypeChips: some View {
        ImasChipRow {
            ImasFilterChip(text: String(localized: L10n.Songs.filterAll), isSelected: local.songTypes.isEmpty) { local.songTypes = [] }
            ForEach([SongTypeFilter.solo, .unit, .all], id: \.self) { type in
                ImasFilterChip(text: Self.songTypeLabel(type), isSelected: local.songTypes == [type]) {
                    local.songTypes = local.songTypes == [type] ? [] : [type]
                }
            }
        }
    }

    private static func songTypeLabel(_ type: SongTypeFilter) -> String {
        switch type {
        case .solo: String(localized: L10n.Songs.typeSolo)
        case .unit: String(localized: L10n.Idols.listTabUnits)
        case .all: String(localized: L10n.Songs.typeAll)
        case .cover: String(localized: L10n.Songs.typeCover)
        case .tieIn: String(localized: L10n.Songs.typeTieIn)
        }
    }

    /// サービスは複数選べる。
    private var serviceChips: some View {
        ImasChipFlow {
            ForEach(Self.services, id: \.service) { item in
                ImasFilterChip(text: item.label, isSelected: local.streaming.services.contains(item.service)) {
                    if let i = local.streaming.services.firstIndex(of: item.service) {
                        local.streaming.services.remove(at: i)
                    } else {
                        local.streaming.services.append(item.service)
                    }
                }
            }
        }
    }

    private static let services: [(service: StreamingService, label: String)] = [
        (.appleMusic, "Apple Music"), (.spotify, "Spotify"), (.youtubeMusic, "YouTube Music"),
        (.amazonMusic, "Amazon Music"), (.lineMusic, "LINE MUSIC"),
    ]

    private static var sortOptions: [SongSearchSortOption] { sortOptionsByLanguage.value }
    private static let sortOptionsByLanguage = PerLanguage { songSearchSortOptions(withUserMarks: true) }

    // MARK: - 名前で選ぶの値

    private var performed: PerformedCondition {
        local.performed.first ?? PerformedCondition(lives: [], venues: [], by: [], when: nil, joint: false, firstTime: false)
    }

    /// シートで選ぶ披露の条件は 1 つ (ライブと会場)。空になったら外す。
    private func setPerformed(_ change: (inout PerformedCondition) -> Void) {
        var p = performed
        change(&p)
        let empty = p.lives.isEmpty && p.venues.isEmpty && p.by.isEmpty && p.when == nil && !p.joint && !p.firstTime
        if local.performed.isEmpty {
            if !empty { local.performed = [p] }
        } else if empty {
            local.performed.removeFirst()
        } else {
            local.performed[0] = p
        }
    }

    private var singerValue: String {
        let names = local.singers.compactMap { s in idols.first { $0.id == s.id }?.name }
        return names.isEmpty ? String(localized: L10n.Songs.filterNone) : names.joined(separator: "・")
    }

    private var creatorValue: String {
        local.creators.isEmpty ? String(localized: L10n.Songs.filterNone) : local.creators.map(\.name).joined(separator: "・")
    }

    private var cdValue: String {
        if let g = local.seriesGroups.first { return g }
        guard let first = local.cdSeries.first else { return String(localized: L10n.Songs.filterNone) }
        let name = labels[first] ?? first
        return local.cdSeries.count > 1 ? String(localized: L10n.Songs.filterAndMore(name: name)) : name
    }

    private var liveValue: String {
        guard let id = performed.lives.first else { return String(localized: L10n.Songs.filterNone) }
        return labels[id] ?? id
    }

    private var venueValue: String {
        performed.venues.first ?? String(localized: L10n.Songs.filterNone)
    }

    /// いま一覧で 1 つだけ選んでいるブランド (CD・ライブのピッカーで最初から選んでおく)。
    private var initialBrandId: String? {
        localBrandIds.count == 1 ? localBrandIds.first : nil
    }

    private var sortDirectionRow: some View {
        HStack {
            Text(String(localized: L10n.Songs.filterDirection)).imasText(.rowLabel)
            Spacer(minLength: DS.Space.gap)
            ImasSegmented(options: [true, false], selection: Binding(
                get: { sortAscending ?? (Self.sortOptions.first { $0.key == sortKey }?.defaultAscending ?? false) },
                set: { sortAscending = $0 }
            )) { $0 ? String(localized: L10n.Songs.filterAscending) : String(localized: L10n.Songs.filterDescending) }
        }
        .padding(.horizontal, DS.Space.rowH)
        .padding(.vertical, DS.Space.rowVCompact)
        .frame(minHeight: DS.Size.touch)
    }

    // MARK: - Helpers

    private var hasActiveFilters: Bool {
        !nameFilter.isEmpty || !localBrandIds.isEmpty || local != songSearchDefaultQuery()
    }

    private func resetAll() {
        nameFilter = ""
        localBrandIds = []
        local = songSearchDefaultQuery()
    }

    private func applyFilter() {
        filter = SongSearchFilter(brandIds: localBrandIds)
        sheetQuery = local
    }

    private func loadData() async {
        do {
            brands = try await AppContainer.shared.brandReading.eventBrands()
            songBrands = try await AppContainer.shared.brandReading.songBrands()
            idols = try await AppContainer.shared.idolReading.idols(brandId: nil)
            venueDirectory = try await AppContainer.shared.showReading.venueDirectory()
        } catch {
            Logger.database.error("load_failed SongFilterView: \(error.localizedDescription)")
        }
        // 既存の条件から状態を復元 (初回のみ。押し進んだ画面から戻るたびに `.task` が走る)。
        guard !didRestore else { return }
        localBrandIds = filter.brandIds
        local = sheetQuery
        didRestore = true
        #if DEBUG
        // 撮影用 (`INITIAL_SONG_FILTER`): シートの中の画面を開いた状態にする。
        // `cd` / `cd_group:<シリーズ名>` / `live`。CD の検索語は `INITIAL_CD_QUERY`。
        switch ProcessInfo.processInfo.environment["INITIAL_SONG_FILTER"] ?? "" {
        case "cd": path = [.cd]
        case "live": path = [.live]
        case let v where v.hasPrefix("cd_group:"):
            let name = String(v.dropFirst("cd_group:".count))
            path = [.cd, .cdGroup(kind: .series, value: name, title: name)]
        default: break
        }
        #endif
    }
}

/// 作詞・作曲・編曲の名前で絞る画面。
private struct SongCreatorFilterPage: View {
    @Binding var creators: [CreatorCondition]
    @State private var name = ""
    @State private var role: CreatorRole = .any

    var body: some View {
        List {
            ImasListSection(footer: String(localized: L10n.Songs.filterCreatorFooter)) {
                ImasTextFieldRow(title: String(localized: L10n.Songs.filterName), text: $name, prompt: String(localized: L10n.Songs.filterNamePrompt))
                ImasSegmented(options: [CreatorRole.any, .lyricist, .composer, .arranger], selection: $role) { r in
                    switch r {
                    case .any: String(localized: L10n.Songs.filterAll)
                    case .lyricist: String(localized: L10n.Songs.lyricist)
                    case .composer: String(localized: L10n.Songs.composer)
                    case .arranger: String(localized: L10n.Songs.arranger)
                    }
                }
                .padding(.horizontal, DS.Space.rowH)
                .padding(.vertical, DS.Space.gap)
            }
        }
        .imasFilterSheetChrome(title: String(localized: L10n.Songs.filterCreators))
        .onAppear {
            name = creators.first?.name ?? ""
            role = creators.first?.role ?? .any
        }
        .onChange(of: name) { _, _ in commit() }
        .onChange(of: role) { _, _ in commit() }
    }

    private func commit() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        creators = trimmed.isEmpty ? [] : [CreatorCondition(name: trimmed, role: role)]
    }
}
