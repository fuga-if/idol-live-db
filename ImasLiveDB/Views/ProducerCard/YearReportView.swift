import SwiftUI

/// 今年の P 活動報告。1 年の記録を 1 枚ずつめくって見せる物語 (全画面)。
///
/// 画面の右を押すと次、左で前、長押しで止める。ページは数秒で次へ進み、最後のシェアのページで止まる。
/// シェアのページは 1 年を 1 枚にまとめた「〈年〉 年のぜんぶ」を大きく出し、最初から選んでおく。ほかの画像は
/// 下に並べ、✓ で足して 4 枚までまとめて投稿できる。画像を押すとその 1 枚を開いて保存・シェアできる。下の「〈年〉 年のぜんぶ」で 1 年の記録を省かず全部見る。
/// 中身 (数・題・載せる行・どのページを出すか) はコア (`yearReport`)、部品は DS (`ImasYearReport`)。
/// 動きを減らす設定では動かさず、最後の形をそのまま出す。
struct YearReportView: View {
    let initialYear: Int

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var loaded: YearReportSource.Loaded?
    @State private var isLoading = true
    @State private var year: Int
    @State private var index = 0
    @State private var progress = 0.0
    /// 長押しの間だけ真 (指を離すと必ず戻る)。
    @GestureState private var holding = false
    /// 公演の一覧をスクロールしている間・曲や会場の一覧を読み始めた後 (読んでいる間はページを進めない)。
    @State private var scrolling = false
    private var paused: Bool { holding || scrolling }
    @State private var shareError: String?
    /// シェアのページで選んだ画像 (コアの並び順で投稿する)。
    @State private var selected: Set<YearShareCardKind> = []
    /// 1 枚だけ開いた画像。
    @State private var openedCard: OpenedCard?
    @State private var showsDetail = false

    private struct OpenedCard: Identifiable {
        let card: YearShareCard
        var id: YearShareCardKind { card.kind }
    }

    /// 1 ページを見せる長さ (秒)。
    private static let pageSeconds = 6.0

    init(initialYear: Int) {
        self.initialYear = initialYear
        _year = State(initialValue: initialYear)
    }

    var body: some View {
        ImasYearReportBoard {
            if let loaded, !loaded.report.isEmpty {
                let pages = loaded.report.pages
                topBar(loaded, pages: pages)
                page(pages[min(index, pages.count - 1)], loaded: loaded)
                    .id("\(year)-\(index)")
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .contentShape(Rectangle())
                    .gesture(paging(pages: pages))
            } else if isLoading {
                Spacer()
                ImasInlineLoading().frame(maxWidth: .infinity)
                Spacer()
            } else {
                topBarClose
                Spacer()
                Text(String(localized: L10n.ProducerCard.reportEmptyTitle(year: String(year)))).imasYearTitle()
                Text(String(localized: L10n.ProducerCard.reportEmptyMessage)).imasYearNote()
                Spacer()
            }
        }
        .task(id: year) { await load() }
        .task(id: "\(year)-\(index)-\(paused)-\(loaded != nil)") { await tick() }
        .imasErrorAlert(String(localized: L10n.ProducerCard.reportShareFailed), message: $shareError)
        .sheet(item: $openedCard) { opened in
            if let loaded {
                ShareCardSheet(title: opened.card.title, screenName: "year_report_card") {
                    ShareCardActionPane(card: { size in
                        YearReportShareCard(report: loaded.report, card: opened.card, assets: loaded.assets, size: size)
                    }, shareText: loaded.report.shareText, imageScale: opened.card.kind.imageScale)
                }
            }
        }
        .fullScreenCover(isPresented: $showsDetail) {
            if let loaded { YearReportDetailView(report: loaded.report, assets: loaded.assets) }
        }
        .statusBarHidden()
        .trackScreen("year_report")
    }

    // MARK: - 上

    private func topBar(_ loaded: YearReportSource.Loaded, pages: [YearReportPage]) -> some View {
        VStack(spacing: DS.Space.gap) {
            ImasStoryProgress(count: pages.count, index: index, progress: progress)
            HStack {
                if loaded.years.count > 1 {
                    Menu {
                        ForEach(loaded.years, id: \.self) { y in
                            Button(String(localized: L10n.ProducerCard.reportYear(year: String(y)))) { year = y }
                        }
                    } label: {
                        Text(String(localized: L10n.ProducerCard.reportYearMenu(year: String(year)))).imasYearImprint()
                    }
                    .accessibilityLabel(String(localized: L10n.ProducerCard.reportYearMenuA11y))
                } else {
                    Text(String(localized: L10n.ProducerCard.reportYear(year: String(year)))).imasYearImprint()
                }
                Spacer()
                closeButton
            }
        }
        .padding(.top, DS.Space.gap)
        .padding(.bottom, DS.Space.gapLoose)
    }

    private var topBarClose: some View {
        HStack { Spacer(); closeButton }.padding(.top, DS.Space.gap)
    }

    private var closeButton: some View {
        ImasToolbarButton(systemImage: "xmark", label: String(localized: L10n.Common.actionClose)) { dismiss() }
    }

    // MARK: - ページ

    @ViewBuilder
    private func page(_ page: YearReportPage, loaded: YearReportSource.Loaded) -> some View {
        let r = loaded.report
        switch page {
        case .shows:
            VStack(alignment: .leading, spacing: DS.Space.gap) {
                Text(r.showsTitle).imasYearTitle()
                HStack(alignment: .firstTextBaseline, spacing: DS.Space.gap) {
                    ImasYearCountUp(value: Int(r.showCount), animate: true)
                    Text(r.showsCaption).imasYearNote()
                }
                ImasYearStubRoll(count: r.showRows.count, animate: true,
                                 onScrolling: { scrolling = $0 }) { i in
                    let s = r.showRows[i]
                    ImasYearStubRow(dateLabel: s.dateLabel, title: s.title, venue: s.venue,
                                    streamLabel: s.streamLabel)
                }
            }
        case .travel:
            VStack(alignment: .leading, spacing: DS.Space.gap) {
                Text(r.travelTitle).imasYearTitle()
                ImasYearPageScroll(onTouch: { scrolling = true }) {
                    ImasJapanTileMap(lit: r.prefectures.map { Int($0.code) }, accent: accent(loaded, onBoard: true),
                                     animate: true)
                        .frame(maxWidth: 228)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, DS.Space.gapLoose)
                    ForEach(r.venues, id: \.rank) { venue in
                        ImasYearVenueRow(prefecture: venue.prefectureLabel, name: venue.name,
                                         showsLabel: venue.showsLabel, countLabel: venue.countLabel)
                    }
                }
            }
        case .debuts:
            VStack(alignment: .leading, spacing: DS.Space.gap) {
                ImasYearHeadline(title: r.overview.debutTitle, value: Int(r.debutCount), unit: r.overview.songUnit)
                ImasYearNameGroups(groups: r.debutGroups.map { nameGroup($0, assets: loaded.assets) },
                                   onTouch: { scrolling = true })
            }
        case .comebacks:
            VStack(alignment: .leading, spacing: DS.Space.gap) {
                ImasYearHeadline(title: r.overview.comebackTitle)
                ImasYearPageScroll(onTouch: { scrolling = true }) {
                    ForEach(r.comebacks, id: \.songId) { song in
                        ImasYearComebackRow(title: song.title, showLabel: song.showLabel, sinceLabel: song.sinceLabel,
                                            previousLabel: song.previousLabel,
                                            bar: loaded.assets.brandColor(song.brandId))
                    }
                }
            }
        case .collected:
            VStack(alignment: .leading, spacing: DS.Space.gap) {
                ImasYearHeadline(title: r.collectedTitle, value: Int(r.collectedSongCount),
                                 unit: r.overview.songUnit, note: r.collectedNote)
                ImasYearSongGroups(groups: r.collectedGroups.map { songGroup($0, assets: loaded.assets) },
                                   seed: loaded.accentSeed, onTouch: { scrolling = true })
            }
        case .money:
            VStack(alignment: .leading, spacing: DS.Space.gap) {
                Text(String(localized: L10n.ProducerCard.reportMoneyTitle)).imasYearTitle()
                if let total = r.expenseTotalLabel {
                    HStack(alignment: .firstTextBaseline, spacing: DS.Space.gap) {
                        Text(total).font(ImasYearReportStyle.mid).monospacedDigit().foregroundStyle(DS.boardInk)
                            .lineLimit(1).minimumScaleFactor(0.5)
                        Text(String(localized: L10n.ProducerCard.reportYen)).imasYearNote()
                    }
                }
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(r.expenses, id: \.label) { line in
                            ImasYearBoardRow(title: line.label, trailing: line.amountLabel)
                        }
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        case .share:
            sharePage(loaded)
        }
    }

    private func songGroup(_ group: YearReportCollectedGroup, assets: YearReportShareAssets) -> ImasYearSongGroups.Group {
        .init(id: group.eventId, dateLabel: group.dateLabel, title: group.title, countLabel: group.countLabel,
              bar: assets.brandColor(group.brandId),
              albums: group.jackets.map { jacket in
                  .init(imageURL: jacket.artworkUrl.flatMap(URL.safeHTTP(string:)),
                        songs: jacket.songs.map { index in
                            let song = group.songs[Int(index)]
                            return .init(id: song.songId, title: song.title, note: song.note)
                        })
              })
    }

    private func nameGroup(_ group: YearReportCollectedGroup, assets: YearReportShareAssets) -> ImasYearNameGroups.Group {
        .init(id: group.eventId, dateLabel: group.dateLabel, title: group.title, countLabel: group.countLabel,
              songs: group.songs.map { .init(id: $0.songId, title: $0.title, mark: assets.brandColor($0.brandId)) })
    }

    private func accent(_ loaded: YearReportSource.Loaded, onBoard: Bool) -> Color {
        let ink = ImasMeishiInk.screen(seed: loaded.accentSeed, brand: loaded.accentBrand)
        return onBoard ? (ink.nightAccent ?? DS.boardInk) : ink.accent
    }

    // MARK: - シェア

    private func sharePage(_ loaded: YearReportSource.Loaded) -> some View {
        let r = loaded.report
        let limit = Int(r.shareMaxCards)
        return VStack(alignment: .leading, spacing: DS.Space.gap) {
            ImasYearHeadline(title: String(localized: L10n.ProducerCard.reportShareTitle))
            ScrollView {
                VStack(spacing: DS.Space.gapLoose) {
                    if let hero = r.shareCards.first {
                        shareTile(hero, loaded: loaded, limit: limit, marksCorner: true).frame(maxWidth: 300)
                    }
                    if r.shareCards.count > 1 {
                        ScrollView(.horizontal) {
                            HStack(spacing: DS.Space.gapLoose) {
                                ForEach(r.shareCards.dropFirst(), id: \.kind) { card in
                                    shareTile(card, loaded: loaded, limit: limit).frame(width: 112)
                                }
                            }
                        }
                        .scrollBounceBehavior(.basedOnSize)
                    }
                    Button { showsDetail = true } label: {
                        ImasNavRow(title: r.detailTitle, subtitle: String(localized: L10n.ProducerCard.reportDetailSubtitle), systemImage: "list.bullet")
                    }
                    .buttonStyle(.imasRow)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, DS.Space.gapTight)
            }
            .scrollIndicators(.hidden)
            ImasButton(title: selected.isEmpty ? String(localized: L10n.ProducerCard.reportPickImage)
                           : String(localized: L10n.ProducerCard.reportShareCount(count: selected.count)),
                       systemImage: selected.isEmpty ? nil : "square.and.arrow.up",
                       role: .primary, size: .large) {
                shareSelected(loaded)
            }
            .disabled(selected.isEmpty)
            .padding(.bottom, DS.Space.gap)
        }
        .onAppear {
            // 「〈年〉 年のぜんぶ」だけを選んでおく。
            if selected.isEmpty { selected = Set(r.shareCards.prefix(1).map(\.kind)) }
        }
    }

    private func shareTile(_ card: YearShareCard, loaded: YearReportSource.Loaded, limit: Int,
                           marksCorner: Bool = false) -> some View {
        ImasYearShareTile(
            title: card.title,
            isSelected: selected.contains(card.kind),
            isSelectable: selected.count < limit,
            marksCorner: marksCorner,
            canvas: CGSize(width: ShareCard.portrait.width, height: ShareCard.portrait.height),
            onToggle: { toggle(card.kind, limit: limit) },
            onOpen: { openedCard = OpenedCard(card: card) }
        ) {
            YearReportShareCard(report: loaded.report, card: card, assets: loaded.assets)
        }
    }

    private func toggle(_ kind: YearShareCardKind, limit: Int) {
        if selected.contains(kind) {
            selected.remove(kind)
        } else if selected.count < limit {
            selected.insert(kind)
        }
    }

    private func shareSelected(_ loaded: YearReportSource.Loaded) {
        let cards = loaded.report.shareCards.filter { selected.contains($0.kind) }
        let images = cards.compactMap { card in
            ShareCardRenderer.render(YearReportShareCard(report: loaded.report, card: card, assets: loaded.assets),
                                     scale: card.kind.imageScale)
        }
        guard images.count == cards.count, !images.isEmpty else {
            shareError = String(localized: L10n.ProducerCard.imageRetryHint)
            return
        }
        AppAnalytics.tap("year_report.share")
        SystemShare.present(items: images.map { ShareCardImageSource($0) } + [loaded.report.shareText])
    }

    // MARK: - 操作

    /// 右を押すと次、左で前。長押しの間は止める。
    ///
    /// 止める印は `@GestureState` で持つ。`LongPressGesture.onChanged` で立てて `onEnded` で戻す形だと、
    /// 短く押した (長押しにならなかった) ときに `onEnded` が来ず止まったままになり、
    /// 進み具合が満ちずにシェアのページで最後の棒が空のまま残っていた。
    private func paging(pages: [YearReportPage]) -> some Gesture {
        SpatialTapGesture()
            .onEnded { value in
                // シェアのページは画像を選べるよう、めくりは左 (前へ) だけ。
                let onShare = pages[min(index, pages.count - 1)] == .share
                if value.location.x < 120 {
                    go(index - 1, pages: pages)
                } else if !onShare {
                    go(index + 1, pages: pages)
                }
            }
            .simultaneously(with: LongPressGesture(minimumDuration: 0.3)
                .sequenced(before: DragGesture(minimumDistance: 0))
                .updating($holding) { value, state, _ in
                    if case .second(true, _) = value { state = true }
                })
    }

    private func go(_ next: Int, pages: [YearReportPage]) {
        guard next >= 0, next < pages.count else { return }
        progress = 0
        scrolling = false
        index = next
    }

    /// 今のページの進み具合を進め、満ちたら次へ。止めている間・シェアのページでは進めない。
    private func tick() async {
        guard let pages = loaded?.report.pages, !pages.isEmpty else { return }
        // シェアのページは最後の棒まで満たして止める (止めている間でも)。
        if pages[min(index, pages.count - 1)] == .share {
            progress = 1
            return
        }
        if ProcessInfo.processInfo.environment["YEAR_REPORT_PAGE"] != nil { return }
        guard !paused else { return }
        let start = index
        let step = 0.05
        while !Task.isCancelled, progress < 1 {
            try? await Task.sleep(for: .seconds(step))
            if Task.isCancelled || paused { return }
            progress = min(1, progress + step / Self.pageSeconds)
        }
        // めくりが重なって 1 ページ飛ばさないよう、このページのままのときだけ次へ。
        if !Task.isCancelled, index == start { go(start + 1, pages: pages) }
    }

    private func load() async {
        isLoading = true
        let next = await YearReportSource.load(year: year)
        index = 0
        progress = 0
        loaded = next
        selected = []
        isLoading = false
        if next != nil { AppAnalytics.tap("year_report.open") }
        #if DEBUG
        // 撮るためのハーネス (`ProducerCardPreviewHarness` の yearReport)。
        let env = ProcessInfo.processInfo.environment
        if let pages = next?.report.pages, let at = pages.firstIndex(where: { "\($0)" == env["YEAR_REPORT_PAGE"] }) { index = at }
        if env["YEAR_REPORT_DETAIL"] == "1" { showsDetail = true }
        if let loaded, let kind = env["YEAR_REPORT_EXPORT"] { Self.exportCards(loaded, only: kind) }
        #endif
    }
}

#if DEBUG
extension YearReportView {
    /// 画像を Documents/year_report_exports/ に書き出す (`YEAR_REPORT_EXPORT=all` か種類の名前)。
    @MainActor
    static func exportCards(_ loaded: YearReportSource.Loaded, only kind: String) {
        let dir = URL.documentsDirectory.appending(path: "year_report_exports")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for (i, card) in loaded.report.shareCards.enumerated() {
            let name = "\(card.kind)"
            guard kind == "all" || kind == name else { continue }
            let view = YearReportShareCard(report: loaded.report, card: card, assets: loaded.assets)
            if let data = ShareCardRenderer.render(view, scale: card.kind.imageScale)?.pngData() {
                try? data.write(to: dir.appending(path: "\(i + 1)_\(name).png"))
            }
        }
        // 「ぜんぶ」は長すぎて 1 枚に焼けないので節ごとに。
        let detail = YearReportDetailView(report: loaded.report, assets: loaded.assets)
        for i in loaded.report.detailSections.indices {
            let view = detail.ledger(only: i).frame(width: 390).background(DS.board)
            if let data = ShareCardRenderer.renderTall(view, width: 390, maxPixelHeight: 8_000)?.pngData() {
                try? data.write(to: dir.appending(path: "detail_\(i + 1).png"))
            }
        }
    }
}
#endif
