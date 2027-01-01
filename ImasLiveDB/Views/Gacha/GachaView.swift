import SwiftUI

/// 称号ガチャ。Pポイントで引き、曲・アイドル・ユニット・公演の称号が当たる。
///
/// 見た目の正本はキャンバス「称号ガチャの入口と画面」。ALL・楽曲・各ブランドの券が横に並び、送るとそのガチャになる。
/// 中身・コンプリートまでの残り・値段のボタンはコア (domain::gacha / gacha_collection)。引く・当たりはサーバー。
struct GachaView: View {
    /// シートで開いたときの × 。押して入ったときは戻るボタンがあるので nil。
    var onClose: (() -> Void)? = nil

    @State private var store = GachaStore.shared
    @State private var arts = GachaArtStore.shared
    @State private var auth = AuthService.shared
    @State private var tickets: [GachaTicket] = []
    /// いま真ん中にある券。
    @State private var page: Int? = 0
    @State private var sheet: SheetKind?
    @State private var contents: Contents?
    @State private var show: GachaShowRequest?
    @State private var isDrawing = false

    private enum SheetKind: String, Identifiable {
        case rates, points, pick
        var id: String { rawValue }
    }

    private struct Contents: Hashable { let brand: String?; let name: String }

    private var ticket: GachaTicket? {
        tickets.indices.contains(page ?? 0) ? tickets[page ?? 0] : tickets.first
    }

    var body: some View {
        VStack(spacing: 0) {
            if tickets.isEmpty {
                ImasLoadingState().frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ImasGachaTabs(names: tickets.map(\.name), selection: $page)
                ScrollView {
                    VStack(spacing: 0) {
                        pager
                        links
                    }
                    .padding(.vertical, DS.sp4)
                }
                .scrollBounceBehavior(.basedOnSize)
                bottom
            }
        }
        .background(DS.bg.ignoresSafeArea())
        .navigationTitle(String(localized: L10n.Gacha.title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let onClose {
                ToolbarItem(placement: .cancellationAction) {
                    Button(action: onClose) { Image(systemName: "xmark") }
                        .accessibilityLabel(String(localized: L10n.Common.actionClose))
                }
            }
            if let balance = store.points?.balance {
                ToolbarItem(placement: .primaryAction) {
                    Button { sheet = .points } label: { ImasGachaBalance(balance: balance) }
                        .accessibilityHint(String(localized: L10n.Gacha.pointsTitle))
                }
            }
        }
        .navigationDestination(item: $contents) { GachaContentsView(brand: $0.brand, name: $0.name) }
        .sheet(item: $sheet) { kind in
            switch kind {
            case .rates: GachaRatesSheetView(cost: store.cost, brand: ticket?.brand, name: ticket?.name ?? "")
            case .points: GachaPointsSheetView(sheet: store.pointsSheet)
            case .pick: GachaPickView()
            }
        }
        .fullScreenCover(item: $show) { req in
            GachaShowView(request: req, brand: req.brand) { next in
                if let next { Task { await draw(next, brand: req.brand) } } else { show = nil }
            }
            // 続けて引いたら、場面も絵も新しい回のものに作り直す。
            .id(req.draw)
        }
        .imasErrorAlert(String(localized: L10n.Gacha.errorTitle), message: Binding(get: { store.errorMessage }, set: { store.errorMessage = $0 }))
        .task {
            #if DEBUG
            if show == nil, let r = GachaDemo.draw() { show = GachaShowRequest(response: r) }
            #endif
            await arts.load()
            if store.titlesLoaded || !auth.isSignedIn { await count() }
            await store.refresh()
            await count()
        }
        .onChange(of: store.titles) { _, _ in Task { await count() } }
        .onChange(of: auth.isSignedIn) { _, signedIn in
            if signedIn { Task { await store.refresh() } } else { store.signedOut() }
        }
        .trackScreen("gacha")
    }

    /// 横に並ぶ券。真ん中に 1 枚、両脇に隣の券の端が見える。
    private var pager: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: DS.sp4) {
                ForEach(tickets.indices, id: \.self) { i in
                    let t = tickets[i]
                    ImasGachaTicketCard(ticket: t, art: t.art.map(arts.art)) {
                        contents = Contents(brand: t.brand, name: t.name)
                    }
                    .containerRelativeFrame(.horizontal) { width, _ in min(width, 380) }
                }
            }
            .scrollTargetLayout()
        }
        .safeAreaPadding(.horizontal, DS.sp8)
        .scrollTargetBehavior(.viewAligned)
        .scrollPosition(id: $page, anchor: .center)
    }

    private var links: some View {
        VStack(spacing: 0) {
            // UR がもう一度出て、まだ選んでいない分。選ぶ前に閉じても、ここから選べる。
            if !store.picks.isEmpty {
                ImasCardList {
                    Button { sheet = .pick } label: {
                        ImasNavRow(title: String(localized: L10n.Gacha.pickTitle), value: "\(store.picks.count)")
                    }
                    .buttonStyle(ImasRowButtonStyle())
                }
                .padding(.horizontal, DS.sp8).padding(.top, DS.sp4)
            }
            HStack(spacing: 0) {
                Button { sheet = .rates } label: { ImasGachaLink(title: String(localized: L10n.Gacha.ratesTitle)) }
                    .buttonStyle(.plain)
                ImasGachaLinkDivider()
                NavigationLink { GachaTitlesView() } label: {
                    ImasGachaLink(title: String(localized: L10n.Gacha.titlesCollected),
                                  count: store.titlesLoaded ? store.titles.count : nil)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, DS.sp8).padding(.top, DS.sp3)
        }
    }

    @ViewBuilder
    private var bottom: some View {
        if auth.isSignedIn {
            VStack(spacing: DS.sp3) {
                Text(gachaDrawNote(brand: ticket?.brand, complete: ticket?.remaining == 0)).imasText(.meta, color: DS.ink2)
                    .multilineTextAlignment(.center)
                ImasGachaDrawButtons(buttons: store.drawButtons(brand: ticket?.brand),
                                     disabled: isDrawing || store.points == nil || ticket?.urRemaining == 0) { b in
                    Task { await draw(b, brand: ticket?.brand) }
                }
            }
            .padding(.horizontal, DS.sp6).padding(.top, DS.sp3).padding(.bottom, DS.sp4)
        } else {
            ImasSignInPrompt(message: String(localized: L10n.Gacha.signIn))
                .padding(.horizontal, DS.sp6).padding(.vertical, DS.sp4)
        }
    }

    private func count() async {
        if let t = try? await AppContainer.shared.gachaReading.tickets(titles: store.titleInputs, seed: GachaArtStore.seed) {
            // 楽曲のガチャをまだ知らないサーバーなら、楽曲の券は出さない。
            tickets = store.cost.song == nil ? t.filter { $0.brand != gachaSongsId() } : t
        }
    }

    private func draw(_ button: GachaDrawButton, brand: String?) async {
        guard !isDrawing else { return }
        isDrawing = true
        defer { isDrawing = false }
        AppAnalytics.tap("gacha.draw_\(button.count)\(brand.map { $0 == gachaSongsId() ? "_song" : "_brand" } ?? "")")
        if let r = await store.draw(count: Int(button.count), brand: brand) {
            show = GachaShowRequest(response: r, brand: brand, id: show?.id ?? UUID())
        } else {
            show = nil
        }
    }
}

/// 演出を開くときに渡すもの。
struct GachaShowRequest: Identifiable {
    let response: GachaDrawResponse
    /// 引いたガチャ (nil は ALL)。
    var brand: String? = nil
    /// 開いている演出の画面。続けて引いても画面は閉じないので、前の回のものを引き継ぐ。
    var id = UUID()
    /// 何回目の抽選か。同じ画面の中でも、回ごとに必ず違う。
    let draw = UUID()
}

// MARK: - 値段と出る割合

struct GachaRatesSheetView: View {
    let cost: GachaCost
    let brand: String?
    let name: String
    @Environment(\.dismiss) private var dismiss
    @State private var sheet = gachaRatesSheet(pool: nil)

    var body: some View {
        NavigationStack {
            ImasPage {
                ImasSection(String(localized: L10n.Gacha.ratesCost), style: .small, footer: sheet.priceNote) {
                    ImasCardList {
                        ImasValueRow(key: "ALL", value: price(cost.all), monospaced: true)
                        ImasRowDivider()
                        if let song = cost.song {
                            ImasValueRow(key: String(localized: L10n.Gacha.poolSongs), value: price(song), monospaced: true)
                            ImasRowDivider()
                        }
                        ImasValueRow(key: String(localized: L10n.Gacha.poolBrand), value: price(cost.brand), monospaced: true)
                    }
                }
                ImasSection(String(localized: L10n.Gacha.ratesRarity), style: .small, footer: sheet.rarityNote) {
                    ImasCardList {
                        ForEach(Array(sheet.rarities.enumerated()), id: \.offset) { i, r in
                            if i > 0 { ImasRowDivider() }
                            ImasGachaRateRow(rarity: r.rarity, note: r.note, rate: r.rate)
                        }
                    }
                }
                ImasSection(String(localized: L10n.Gacha.ratesKinds(name: name)), style: .small) {
                    ImasCardList {
                        ForEach(Array(sheet.kinds.enumerated()), id: \.offset) { i, k in
                            if i > 0 { ImasRowDivider() }
                            ImasGachaKindRateRow(label: k.label, each: k.each, rate: k.rate)
                        }
                    }
                }
                ImasSection(String(localized: L10n.Gacha.ratesRepeat), style: .small) {
                    ImasCardList {
                        ForEach(Array(sheet.repeats.enumerated()), id: \.offset) { i, text in
                            if i > 0 { ImasRowDivider() }
                            ImasGachaKindRateRow(label: text, each: nil, rate: "")
                        }
                    }
                }
            }
            .navigationTitle(String(localized: L10n.Gacha.ratesTitle))
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.read(onClose: { dismiss() }))
        }
        .presentationDetents([.large])
        .task {
            let pool = try? await AppContainer.shared.gachaReading.poolCount(brand: brand)
            sheet = gachaRatesSheet(pool: pool)
        }
    }

    private func price(_ one: UInt32) -> String {
        String(localized: L10n.Gacha.ratesCostValue(one: Int(one), ten: Int(one) * 10))
    }
}

// MARK: - ポイントがつくこと

struct GachaPointsSheetView: View {
    let sheet: GachaPointsSheet
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ImasPage {
                ImasSection(footer: sheet.footnote) {
                    ImasCardList {
                        ForEach(Array(sheet.rows.enumerated()), id: \.offset) { i, r in
                            if i > 0 { ImasRowDivider() }
                            ImasValueRow(key: r.label, value: "\(r.points)pt", monospaced: true)
                        }
                    }
                }
            }
            .navigationTitle(String(localized: L10n.Gacha.pointsTitle))
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.read(onClose: { dismiss() }))
        }
        .presentationDetents([.medium, .large])
    }
}
