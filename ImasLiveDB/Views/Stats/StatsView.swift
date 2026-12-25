import os
import SwiftUI

struct StatsView: View {
    /// タブのルートとして出すとき (左上に自分のアイコン・左端から払うと横メニュー)。
    var isTabRoot = false
    @Environment(AppDatabase.self) private var database

    @State private var brandCounts: [BrandSongCount] = []
    @State private var songPlayCounts: [SongPlayCount] = []
    @State private var castShowCounts: [CastShowCount] = []
    @State private var yearlyShowCounts: [YearlyShowCount] = []
    @State private var latestShow: Show?
    @State private var latestShowBrandColor: String?
    @State private var latestShowSongCount: Int = 0
    @State private var rankingKind: CommunityRankingKind = .popular
    @State private var favoriteBrandId: String? = nil
    @State private var brands: [Brand] = []
    @State private var selectedSong: Song?
    @State private var selectedShow: Show?
    /// 回収率シェアカードの sheet 表示。
    @State private var showCollectionShare = false

    // MARK: 回収ダッシュボード state

    /// 全体の回収進捗 (原曲単位。全曲と披露済み)。
    @State private var overall = CollectionProgress(collected: 0, total: 0, performedCollected: 0, performedTotal: 0)
    /// ブランド別回収進捗。
    @State private var brandProgress: [BrandCollectionProgress] = []
    /// 未回収曲一覧 (スコープ依存)。
    @State private var uncollectedSongs: [UncollectedSong] = []
    /// 担当オリ曲の回収状況 (担当スコープのサマリ表示用)。
    @State private var myPickCollected = 0
    @State private var myPickTotal = 0
    /// 未来公演の「聴けるかも」候補。
    @State private var catchChances: [UpcomingCatchChance] = []
    /// 未回収リストのスコープ (担当オリ曲 / 全体)。
    @State private var uncollectedScope: UncollectedScope = .myPick
    @State private var isLoadingDashboard = false
    /// 担当/全体スコープのキャッシュ。 セグメント切替時は再クエリせずキャッシュから差し替える。
    @State private var pickUncollectedCache: [UncollectedSong] = []
    @State private var allUncollectedCache: [UncollectedSong] = []

    private enum UncollectedScope: Int { case myPick, all }
    /// DEBUG の `INITIAL_UNCOLLECTED_BRAND` で開くブランドの未回収一覧 (シミュレータで撮るため)。
    @State private var debugBrandList: BrandCollectionProgress?
    /// これまでに折ったサイリウムの本数 (記録が無ければ nil で区画ごと出さない)。集計はコア。
    @State private var glowstickStats: GlowstickStats?
    /// 「イベント名を省略」の設定 (既定 ON)。省略した名前はコアが返す。
    @AppStorage(eventNameAbbreviateKey) private var abbreviateEventNames = true

    var body: some View {
        NavigationStack {
            ImasPage {
                collectionSummarySection
                brandProgressSection
                catchChanceSection
                uncollectedSection
                glowstickSection
                latestSection
                heatSection
                songPlayRankingSection
                castShowRankingSection
                brandSongSection
            }
            .sideMenuRoot(isTabRoot)
            .navigationTitle(String(localized: L10n.Stats.title))
            .navigationDestination(item: $debugBrandList) { item in
                UncollectedSongsView(scope: .brand(id: item.brandId, name: item.shortName, color: item.color))
            }
            .perfShown("research.stats", when: overall.total > 0)
            .task { await loadStats() }
            .task(id: UserMarkService.shared.changeToken) {
                glowstickStats = try? await AppContainer.shared.statsReading.glowstickStats(
                    marks: UserMarkService.shared.glowstickMarks(), topLimit: 10)
            }
            .sheet(item: $selectedSong) { song in
                DetailSheetView(destination: .song(song))
                    .environment(database)
            }
            .sheet(item: $selectedShow) { show in
                DetailSheetView(destination: .show(show))
                    .environment(database)
            }
            .sheet(isPresented: $showCollectionShare) {
                CollectionShareSheet()
                    .environment(database)
            }
        }
        .trackScreen("stats")
    }

    // MARK: - 回収サマリー (全体リング + シェア導線)

    private var collectionSummarySection: some View {
        ImasSection(String(localized: L10n.Stats.collection), style: .small) {
            ImasCard {
                VStack(alignment: .leading, spacing: DS.Space.gap) {
                    HStack(spacing: DS.Space.card) {
                        ImasProgressRing(fraction: overall.fraction, size: 92)
                        VStack(alignment: .leading, spacing: DS.Space.gap) {
                            ImasBoard(cells: [
                                .init(value: "\(overall.collected) / \(overall.total)", unit: String(localized: L10n.Stats.unitSongs), label: String(localized: L10n.Stats.collectionHeard)),
                            ])
                            Button {
                                showCollectionShare = true
                            } label: {
                                ImasChip(text: String(localized: L10n.Stats.collectionShare), systemImage: "square.and.arrow.up", style: .selected)
                            }
                            .buttonStyle(.plain)
                        }
                        Spacer(minLength: 0)
                    }
                    // 披露済みの曲 (ライブで 1 回以上演られた原曲) のうち何割回収したか。
                    ImasStatBar(
                        label: String(localized: L10n.Stats.collectionPerformed),
                        value: "\(overall.performedCollected)/\(overall.performedTotal)",
                        percent: overall.performedFraction * 100,
                        valueWidth: 84,
                        note: String(localized: L10n.Stats.collectionPerformedNote(percent: Int((overall.performedFraction * 100).rounded())))
                    )
                }
            }
        }
    }

    // MARK: - ブランド別回収率

    @ViewBuilder
    private var brandProgressSection: some View {
        let rows = brandProgress.filter { $0.total > 0 }
        if !rows.isEmpty {
            ImasSection(String(localized: L10n.Stats.byBrand), style: .small,
                        footer: String(localized: L10n.Stats.byBrandFooter)) {
                ImasCard {
                    VStack(spacing: 0) {
                        ForEach(rows) { item in
                            NavigationLink {
                                UncollectedSongsView(scope: .brand(id: item.brandId, name: item.shortName, color: item.color))
                            } label: {
                                ImasStatBar(
                                    label: item.shortName,
                                    value: "\(item.collected)/\(item.total)",
                                    percent: item.fraction * 100,
                                    seed: item.color,
                                    tappable: true,
                                    note: item.progress.performedText
                                )
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint(String(localized: L10n.Stats.byBrandOpenA11y(brand: item.shortName)))
                        }
                    }
                }
            }
        }
    }

    // MARK: - この公演で未回収が聴けるかも

    @ViewBuilder
    private var catchChanceSection: some View {
        if !catchChances.isEmpty {
            ImasSection(String(localized: L10n.Stats.chance), style: .small) {
                VStack(spacing: DS.Space.gap) {
                    ForEach(catchChances) { chance in
                        ImasTicket(
                            label: "\(dateLabel(date: chance.show.date, today: JSTDay.today())) ・ "
                                + (abbreviateEventNames ? chance.eventShortName : chance.eventName),
                            imprint: nil,
                            title: chance.show.name,
                            meta: (chance.show.venue?.isEmpty == false) ? chance.show.venue : nil,
                            metaIcon: "mappin.and.ellipse",
                            brand: chance.brandColor,
                            // 回収する根拠 (何回披露された曲が) まで読めるように。
                            countdown: .init(prefix: String(localized: L10n.Stats.chancePrefix), value: "\(chance.likelyCount)", unit: String(localized: L10n.Stats.unitSongs)),
                            onOpen: { selectedShow = chance.show }
                        )
                    }
                }
            }
        }
    }

    // MARK: - 未回収曲

    @ViewBuilder
    private var uncollectedSection: some View {
        ImasSection(
            String(localized: L10n.Stats.uncollected),
            count: (uncollectedScope == .myPick && myPickTotal > 0) ? String(localized: L10n.Stats.uncollectedMyPickCount(collected: myPickCollected, total: myPickTotal)) : nil,
            style: .small
        ) {
            VStack(alignment: .leading, spacing: DS.Space.gap) {
                scopePicker
                    .onChange(of: uncollectedScope) { _, _ in applyUncollectedScope() }

                if isLoadingDashboard {
                    ImasInlineLoading()
                } else if uncollectedSongs.isEmpty {
                    ImasCard {
                        ImasEmptyState(
                            systemImage: "checkmark.seal",
                            title: uncollectedScope == .myPick ? String(localized: L10n.Stats.uncollectedCompleteMyPick) : String(localized: L10n.Stats.uncollectedNone),
                            message: uncollectedScope == .myPick
                                ? String(localized: L10n.Stats.uncollectedHintMyPick)
                                : String(localized: L10n.Stats.uncollectedHintAll)
                        )
                    }
                } else {
                    let shown = Array(uncollectedSongs.prefix(Self.uncollectedPreviewLimit))
                    ImasCardList(shown) { item in
                        Button {
                            selectedSong = item.song
                        } label: {
                            ImasSongRow(
                                song: item.song,
                                subtitle: uncollectedSubtitle(item),
                                playsPreview: false,
                                trailing: .custom(AnyView(UncollectedFrequencyBadge(item: item)))
                            )
                        }
                        .buttonStyle(.imasRow)
                    }
                    ImasCardList {
                        NavigationLink {
                            UncollectedSongsView(scope: uncollectedScope == .myPick ? .myPick : .all)
                        } label: {
                            ImasNavRow(title: String(localized: L10n.Stats.seeAll), value: String(localized: L10n.Stats.songCount(songs: uncollectedSongs.count)))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var scopePicker: some View {
        let binding = Binding(
            get: { uncollectedScope.rawValue },
            set: { uncollectedScope = UncollectedScope(rawValue: $0) ?? .myPick }
        )
        return ImasSegmented(labels: [String(localized: L10n.Stats.scopeMyPick), String(localized: L10n.Stats.scopeAll)], selection: binding)
    }

    /// 未回収の行の副題: ブランド名 (+ ver違いの数)。
    private func uncollectedSubtitle(_ item: UncollectedSong) -> String? {
        let parts = [brandShortName(for: item.song.brandId), item.variants.isEmpty ? nil : String(localized: L10n.Stats.variantsCount(count: item.variants.count))]
        let line = parts.compactMap { $0 }.joined(separator: " ・ ")
        return line.isEmpty ? nil : line
    }

    /// ダッシュボードに並べる未回収曲の数 (残りは「すべて見る」の先)。
    private static let uncollectedPreviewLimit = 30

    // MARK: - 最新の動き

    @ViewBuilder
    private var latestSection: some View {
        if let show = latestShow {
            ImasSection(String(localized: L10n.Stats.latest), style: .small) {
                NavigationLink {
                    SetlistView(show: show)
                } label: {
                    latestCard(show)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func latestCard(_ show: Show) -> some View {
        let venueLine: String = {
            var parts: [String] = []
            if let venue = show.venue, !venue.isEmpty { parts.append(venue) }
            if latestShowSongCount > 0 { parts.append(String(localized: L10n.Stats.latestSetlistCount(count: latestShowSongCount))) }
            return parts.joined(separator: " ・ ")
        }()
        return ImasShowRow(
            date: show.date,
            title: show.name,
            subtitle: venueLine.isEmpty ? nil : venueLine,
            brandHex: latestShowBrandColor,
            badges: [ImasBadgeSpec(text: String(localized: L10n.Stats.latestBadge), kind: .neutral)],
            detailAccessibilityLabel: String(localized: L10n.Stats.latestOpenSetlist),
            subtitleLineLimit: 2
        ) {
            ImasChip(text: String(localized: L10n.Stats.latestOpenSetlist), systemImage: "music.note.list", style: .themed, seed: latestShowBrandColor)
        }
    }

    // MARK: - コミュニティの熱量 (人気・急上昇・お気に入り・試聴・フル再生)

    @ViewBuilder
    private var heatSection: some View {
        ImasSection(String(localized: L10n.Stats.heat), style: .small) {
            VStack(alignment: .leading, spacing: DS.Space.gap) {
                ImasTabs(options: CommunityRankingKind.allCases, selection: $rankingKind) { $0.label }
                CommunityBrandChips(brands: brands, selection: $favoriteBrandId)
                CommunityRankingList(kind: rankingKind, brandId: favoriteBrandId, limit: 10, brands: brands) { songId in
                    Task { selectedSong = try? await AppContainer.shared.songReading.song(id: songId) }
                }
                NavigationLink {
                    CommunityRankingView(kind: rankingKind, brandId: favoriteBrandId)
                } label: {
                    ImasNavRow(title: String(localized: L10n.Stats.seeAll))
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - 折ったサイリウム

    @ViewBuilder
    private var glowstickSection: some View {
        if let stats = glowstickStats {
            ImasSection(stats.heading, style: .small) {
                VStack(alignment: .leading, spacing: DS.Space.gap) {
                    ImasCard {
                        VStack(alignment: .leading, spacing: DS.Space.gap) {
                            ImasBoard(cells: [.init(value: "\(stats.tally.total)", unit: String(localized: L10n.Stats.unitGlowsticks), label: stats.detail)])
                            ImasGlowstickTally(counts: stats.tally.counts,
                                               accessibilityLabel: stats.tally.accessibilityLabel, size: .large)
                        }
                    }
                    ImasCardList {
                        ForEach(Array(stats.topSongs.enumerated()), id: \.element.songId) { index, item in
                            Button {
                                Task { selectedSong = try? await AppContainer.shared.songReading.song(id: item.songId) }
                            } label: {
                                ImasRankingRow(
                                    rank: index + 1,
                                    lead: .artwork(title: item.title, imageURL: artworkURL(item.artworkUrl)),
                                    title: item.title,
                                    sub: item.tally.label,
                                    metric: "\(item.tally.total)",
                                    unit: String(localized: L10n.Stats.unitGlowsticks),
                                    brand: brandHex(for: item.brandId)
                                )
                            }
                            .buttonStyle(.imasRow)
                            if index < stats.topSongs.count - 1 {
                                ImasRowDivider(inset: 52)
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - 活動量 ・ 披露回数 (曲)

    @ViewBuilder
    private var songPlayRankingSection: some View {
        if !songPlayCounts.isEmpty {
            ImasSection(String(localized: L10n.Stats.activitySongs), style: .small) {
                ImasCardList {
                    ForEach(Array(songPlayCounts.enumerated()), id: \.offset) { index, item in
                        ImasRankingRow(
                            rank: index + 1,
                            lead: .artwork(title: item.title, imageURL: artworkURL(item.artworkUrl)),
                            title: item.title,
                            sub: brandShortName(for: item.brandId),
                            metric: "\(item.playCount)",
                            unit: String(localized: L10n.Stats.unitTimes),
                            brand: brandHex(for: item.brandId)
                        )
                        if index < songPlayCounts.count - 1 {
                            ImasRowDivider(inset: 52)
                        }
                    }
                }
            }
        }
    }

    // MARK: - 活動量 ・ 出演回数 (公演)

    @ViewBuilder
    private var castShowRankingSection: some View {
        if !castShowCounts.isEmpty {
            ImasSection(String(localized: L10n.Stats.activityCast), style: .small) {
                ImasCardList {
                    ForEach(Array(castShowCounts.enumerated()), id: \.offset) { index, item in
                        ImasRankingRow(
                            rank: index + 1,
                            // アイコンは写真か判子 (担当色)。ほかの画面と同じ。
                            lead: .avatar(label: item.shortName ?? item.name,
                                          imageURL: CustomImageService.shared.imageURL(for: item.id)),
                            title: item.name,
                            metric: "\(item.showCount)",
                            unit: String(localized: L10n.Stats.unitShows),
                            seed: item.color
                        )
                        if index < castShowCounts.count - 1 {
                            ImasRowDivider(inset: 52)
                        }
                    }
                }
            }
        }
    }

    // MARK: - マスタ規模 ・ ブランド別楽曲数

    @ViewBuilder
    private var brandSongSection: some View {
        if !brandCounts.isEmpty {
            let maxCount = brandCounts.map(\.songCount).max() ?? 1
            ImasSection(String(localized: L10n.Stats.scaleBrandSongs), style: .small) {
                ImasCard {
                    VStack(spacing: 0) {
                        ForEach(brandCounts) { item in
                            ImasStatBar(
                                label: item.shortName,
                                value: "\(item.songCount)",
                                percent: maxCount > 0 ? Double(item.songCount) / Double(maxCount) * 100 : 0,
                                seed: item.color
                            )
                        }
                    }
                }
            }
        }
    }

    // MARK: - Helpers

    private func brandHex(for brandId: String?) -> String? {
        guard let brandId else { return nil }
        return brands.first(where: { $0.id == brandId })?.color
    }

    private func brandShortName(for brandId: String?) -> String? {
        guard let brandId else { return nil }
        return brands.first(where: { $0.id == brandId })?.shortName
    }

    private func artworkURL(_ raw: String?) -> URL? {
        guard let raw, !raw.isEmpty else { return nil }
        return URL(string: raw)
    }

    // MARK: - Loading

    private func loadStats() async {
        do {
            let statsReading = AppContainer.shared.statsReading
            brandCounts = try await statsReading.brandSongCounts()
            songPlayCounts = try await statsReading.songPlayCountRanking(limit: 20)
            castShowCounts = try await statsReading.castShowCountRanking(limit: 20)
            yearlyShowCounts = try await statsReading.yearlyShowCounts()
            brands = (try? await AppContainer.shared.brandReading.brands()) ?? []

            let show = try await AppContainer.shared.showReading.latestShow()
            latestShow = show
            if let show {
                // DJ・BGM などの音源再生の行は曲数に数えない (判定はコア)。
                latestShowSongCount = (try? await AppContainer.shared.showReading.setlist(showId: show.id)
                    .filter(\.isSung).count) ?? 0
                let event = try? await AppContainer.shared.eventReading.event(id: show.eventId)
                latestShowBrandColor = brandHex(for: event?.brandId)
            }
        } catch {
            Logger.database.error("load_failed stats: \(error.localizedDescription)")
        }
        await loadDashboard()
    }

    /// 回収ダッシュボード。組み立てはコア (`collection_dashboard`) が 1 回で行う。
    /// 回収済みの曲と担当は端末ローカルの印 (UserMarkService) から渡す。
    private func loadDashboard() async {
        isLoadingDashboard = true
        defer { isLoadingDashboard = false }
        do {
            let dashboard = try await AppContainer.shared.statsReading.collectionDashboard(
                collectedSongIds: UserMarkService.shared.autoCollectedSongIds(),
                pickIdolIds: Set(UserMarkService.shared.allMarked(kind: .myPick, entity: .idol)),
                today: JSTDay.today(),
                chanceLimit: Self.catchChanceLimit)
            overall = dashboard.overall
            brandProgress = dashboard.brandProgress
            pickUncollectedCache = dashboard.pickUncollected
            allUncollectedCache = dashboard.allUncollected
            myPickCollected = dashboard.myPickCollected
            myPickTotal = dashboard.myPickTotal
            catchChances = dashboard.catchChances
            applyUncollectedScope()
            #if DEBUG
            if let id = ProcessInfo.processInfo.environment["INITIAL_UNCOLLECTED_BRAND"], debugBrandList == nil {
                debugBrandList = brandProgress.first { $0.brandId == id }
            }
            #endif
        } catch {
            Logger.database.error("load_failed dashboard: \(error.localizedDescription)")
        }
    }

    /// 「この公演で聴けるかも」に並べる公演の数。
    private static let catchChanceLimit = 8

    private func applyUncollectedScope() {
        uncollectedSongs = uncollectedScope == .myPick ? pickUncollectedCache : allUncollectedCache
    }
}
