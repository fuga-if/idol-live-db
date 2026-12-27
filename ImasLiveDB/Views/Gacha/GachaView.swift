import SwiftUI

/// 称号ガチャ。Pポイントで引き、曲・アイドル・ユニット・公演の称号が当たる。
///
/// 見た目の正本はキャンバス「Pポイントと楽曲ガチャ」の「称号ガチャ」。
/// 値段・ボタン・候補の数はコア (domain::gacha)。引く・当たりはサーバー。
struct GachaView: View {
    @State private var store = GachaStore.shared
    @State private var auth = AuthService.shared
    @State private var brands: [Brand] = []
    @State private var selection: Set<String> = []
    @State private var pool: GachaPoolCount?
    @State private var sheet: SheetKind?
    @State private var show: GachaShowRequest?
    @State private var isDrawing = false

    private enum SheetKind: String, Identifiable {
        case rates, points
        var id: String { rawValue }
    }

    private var brand: String? { selection.first }

    var body: some View {
        ImasPage {
            ImasSetupHeader(systemImage: "ticket", title: String(localized: L10n.Gacha.title))
            if auth.isSignedIn {
                ImasGachaPointPanel(dateLabel: Self.dateLabel(), balance: store.points?.balance,
                                    today: store.points?.today, dailyCap: store.dailyCap,
                                    titleCount: store.titlesLoaded ? store.titles.count : nil)
            } else {
                ImasSignInPrompt(message: String(localized: L10n.Gacha.signIn))
            }
            ImasSection(String(localized: L10n.Gacha.poolBrand), style: .small) {
                ImasBrandPicker(brands: brands, selection: $selection, allLabel: String(localized: L10n.Gacha.poolAll), allowsMultiple: false)
            }
            ImasCandidateCount(count: pool.map { Int($0.total) }, unit: String(localized: L10n.Gacha.poolUnit), label: String(localized: L10n.Gacha.poolCount),
                               isLoading: pool == nil, loadingText: String(localized: L10n.Gacha.poolCounting))
            ImasCardList {
                NavigationLink { GachaTitlesView() } label: {
                    ImasNavRow(title: String(localized: L10n.Gacha.titlesCollected), value: store.titlesLoaded ? "\(store.titles.count)" : nil, showsChevron: false)
                }
                .buttonStyle(ImasRowButtonStyle())
                ImasRowDivider()
                Button { sheet = .rates } label: { ImasNavRow(title: String(localized: L10n.Gacha.ratesTitle)) }
                    .buttonStyle(ImasRowButtonStyle())
                ImasRowDivider()
                Button { sheet = .points } label: { ImasNavRow(title: String(localized: L10n.Gacha.pointsTitle)) }
                    .buttonStyle(ImasRowButtonStyle())
            }
        }
        .safeAreaInset(edge: .bottom) {
            ImasGachaDrawButtons(buttons: store.drawButtons(brandSelected: brand != nil),
                                 disabled: !auth.isSignedIn || isDrawing || store.points == nil) { b in
                Task { await draw(b) }
            }
            .padding(.horizontal, DS.sp6).padding(.top, DS.sp4).padding(.bottom, DS.sp3)
            .background(DS.bg)
        }
        .navigationTitle(String(localized: L10n.Gacha.title))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $sheet) { kind in
            switch kind {
            case .rates: GachaRatesSheetView(cost: store.cost)
            case .points: GachaPointsSheetView(sheet: store.pointsSheet)
            }
        }
        .fullScreenCover(item: $show) { req in
            GachaShowView(request: req, brand: brand) { next in
                if let next { Task { await draw(next) } } else { show = nil }
            }
            // 続けて引いたら、場面も絵も新しい回のものに作り直す。
            .id(req.draw)
        }
        .imasErrorAlert(String(localized: L10n.Gacha.errorTitle), message: Binding(get: { store.errorMessage }, set: { store.errorMessage = $0 }))
        .task {
            #if DEBUG
            if show == nil, let r = GachaDemo.draw() { show = GachaShowRequest(response: r) }
            #endif
            brands = ((try? await AppContainer.shared.brandReading.brands()) ?? [])
                .filter { gachaBrandIds().contains($0.id) }
                .sorted { (gachaBrandIds().firstIndex(of: $0.id) ?? 99) < (gachaBrandIds().firstIndex(of: $1.id) ?? 99) }
            await countPool()
            await store.refresh()
        }
        .onChange(of: selection) { _, _ in Task { await countPool() } }
        .onChange(of: auth.isSignedIn) { _, signedIn in
            if signedIn { Task { await store.refresh() } } else { store.signedOut() }
        }
        .trackScreen("gacha")
    }

    private func countPool() async {
        pool = nil
        pool = try? await AppContainer.shared.gachaReading.poolCount(brand: brand)
    }

    private func draw(_ button: GachaDrawButton) async {
        guard !isDrawing else { return }
        isDrawing = true
        defer { isDrawing = false }
        AppAnalytics.tap("gacha.draw_\(button.count)\(brand == nil ? "" : "_brand")")
        if let r = await store.draw(count: Int(button.count), brand: brand) {
            show = GachaShowRequest(response: r, id: show?.id ?? UUID())
        } else {
            show = nil
        }
    }

    private static func dateLabel() -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ja_JP")
        f.timeZone = TimeZone(identifier: "Asia/Tokyo")
        f.dateFormat = "yyyy.MM.dd"
        return f.string(from: Date())
    }
}

/// 演出を開くときに渡すもの。
struct GachaShowRequest: Identifiable {
    let response: GachaDrawResponse
    /// 開いている演出の画面。続けて引いても画面は閉じないので、前の回のものを引き継ぐ。
    var id = UUID()
    /// 何回目の抽選か。同じ画面の中でも、回ごとに必ず違う。
    let draw = UUID()
}

// MARK: - 値段と出る割合

struct GachaRatesSheetView: View {
    let cost: GachaCost
    @Environment(\.dismiss) private var dismiss
    private let sheet = gachaRatesSheet()

    var body: some View {
        NavigationStack {
            ImasPage {
                ImasSection(String(localized: L10n.Gacha.ratesCost), style: .small) {
                    ImasCardList {
                        ImasValueRow(key: String(localized: L10n.Gacha.poolAll), value: String(localized: L10n.Gacha.ratesCostValue(one: Int(cost.all), ten: Int(cost.all) * 10)), monospaced: true)
                        ImasRowDivider()
                        ImasValueRow(key: String(localized: L10n.Gacha.ratesByBrand), value: String(localized: L10n.Gacha.ratesCostValue(one: Int(cost.brand), ten: Int(cost.brand) * 10)), monospaced: true)
                    }
                }
                ImasSection(String(localized: L10n.Gacha.ratesRarity), style: .small) {
                    ImasCardList {
                        ForEach(Array(sheet.rarities.enumerated()), id: \.offset) { i, r in
                            if i > 0 { ImasRowDivider() }
                            ImasGachaRateRow(rarity: r.rarity, note: r.note, rate: r.rate)
                        }
                    }
                }
                ImasSection(String(localized: L10n.Gacha.ratesKinds), style: .small, footer: sheet.footnote) {
                    ImasCardList {
                        ForEach(Array(sheet.kinds.enumerated()), id: \.offset) { i, k in
                            if i > 0 { ImasRowDivider() }
                            ImasValueRow(key: k.label, value: k.rate, monospaced: true)
                        }
                    }
                }
            }
            .navigationTitle(String(localized: L10n.Gacha.ratesTitle))
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.read(onClose: { dismiss() }))
        }
        .presentationDetents([.large])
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
