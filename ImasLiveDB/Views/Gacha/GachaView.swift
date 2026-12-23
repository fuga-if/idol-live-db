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
            ImasSetupHeader(systemImage: "ticket", title: "称号ガチャ")
            if auth.isSignedIn {
                ImasGachaPointPanel(dateLabel: Self.dateLabel(), balance: store.points?.balance,
                                    today: store.points?.today, dailyCap: store.dailyCap,
                                    titleCount: store.titlesLoaded ? store.titles.count : nil)
            } else {
                ImasSignInPrompt(message: "ガチャを引くにはログインが必要です")
            }
            ImasSection("ブランド", style: .small) {
                ImasBrandPicker(brands: brands, selection: $selection, allLabel: "すべて", allowsMultiple: false)
            }
            ImasCandidateCount(count: pool.map { Int($0.total) }, unit: "件", label: "当たる候補",
                               isLoading: pool == nil, loadingText: "数えています…")
            ImasCardList {
                NavigationLink { GachaTitlesView() } label: {
                    ImasNavRow(title: "集めた称号", value: store.titlesLoaded ? "\(store.titles.count)" : nil, showsChevron: false)
                }
                .buttonStyle(ImasRowButtonStyle())
                ImasRowDivider()
                Button { sheet = .rates } label: { ImasNavRow(title: "値段と出る割合") }
                    .buttonStyle(ImasRowButtonStyle())
                ImasRowDivider()
                Button { sheet = .points } label: { ImasNavRow(title: "ポイントがつくこと") }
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
        .navigationTitle("称号ガチャ")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $sheet) { kind in
            switch kind {
            case .rates: GachaRatesSheetView(cost: store.cost)
            case .points: GachaPointsSheetView(sheet: store.pointsSheet)
            }
        }
        .fullScreenCover(item: $show) { req in
            GachaShowView(request: req, brand: brand) { next in
                show = nil
                if let next { Task { await draw(next) } }
            }
        }
        .imasErrorAlert("うまくいきませんでした", message: Binding(get: { store.errorMessage }, set: { store.errorMessage = $0 }))
        .task {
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
            show = GachaShowRequest(response: r)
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
    let id = UUID()
    let response: GachaDrawResponse
}

// MARK: - 値段と出る割合

struct GachaRatesSheetView: View {
    let cost: GachaCost
    @Environment(\.dismiss) private var dismiss
    private let sheet = gachaRatesSheet()

    var body: some View {
        NavigationStack {
            ImasPage {
                ImasSection("1回の値段", style: .small) {
                    ImasCardList {
                        ImasValueRow(key: "すべて", value: "\(cost.all)pt　10回 \(cost.all * 10)pt", monospaced: true)
                        ImasRowDivider()
                        ImasValueRow(key: "ブランドを選ぶ", value: "\(cost.brand)pt　10回 \(cost.brand * 10)pt", monospaced: true)
                    }
                }
                ImasSection("レア度", style: .small) {
                    ImasCardList {
                        ForEach(Array(sheet.rarities.enumerated()), id: \.offset) { i, r in
                            if i > 0 { ImasRowDivider() }
                            ImasGachaRateRow(rarity: r.rarity, note: r.note, rate: r.rate)
                        }
                    }
                }
                ImasSection("出るもの", style: .small, footer: sheet.footnote) {
                    ImasCardList {
                        ForEach(Array(sheet.kinds.enumerated()), id: \.offset) { i, k in
                            if i > 0 { ImasRowDivider() }
                            ImasValueRow(key: k.label, value: k.rate, monospaced: true)
                        }
                    }
                }
            }
            .navigationTitle("値段と出る割合")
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
            .navigationTitle("ポイントがつくこと")
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.read(onClose: { dismiss() }))
        }
        .presentationDetents([.medium, .large])
    }
}
