import SwiftUI

/// 集めた称号を、種類・ブランド・並べ方・名前で探す一覧。
/// 「集めた称号」と、付ける称号を選ぶ画面で同じものを使う。並びと絞り込みはコア (domain::gacha_titles)。
///
/// - `includesMissing`: 名前で探したとき、まだ持っていないものも出すか。
/// - `mark`: 絵に重ねる印 (「付けている」など)。無ければ nil。
/// - `top`: 検索欄の上に置くもの。
struct GachaTitleBrowser<Top: View>: View {
    var includesMissing = true
    let mark: (GachaTitleEntry) -> String?
    let onSelect: (GachaTitleEntry) -> Void
    @ViewBuilder let top: Top

    @State private var store = GachaStore.shared
    @State private var arts = GachaArtStore.shared
    @State private var kind: GachaItemKind?
    @State private var brand: Set<String> = []
    @State private var order: GachaTitleOrder = .rarity
    @State private var text = ""
    @State private var shelf: GachaTitleShelf?
    /// 下へ送っている間は、ブランドと並べ方を隠して一覧を広く見せる。
    @State private var hidesFilters = false
    /// 画面に出ている見出しの位置。レア度へ飛んだとき、着いたかを見る。
    @State private var tops = HeaderTops()
    @State private var jump: Task<Void, Never>?

    private let space = "gachaTitles"
    private var isSearching: Bool { !text.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        VStack(spacing: 0) {
            top
            if !store.titlesLoaded || (shelf == nil && !store.titles.isEmpty) {
                ImasLoadingState().frame(maxHeight: .infinity)
            } else if store.titles.isEmpty {
                ImasEmptyState(systemImage: "ticket", title: String(localized: L10n.Gacha.titlesEmpty),
                               message: String(localized: L10n.Gacha.titlesEmptyNote))
                    .frame(maxHeight: .infinity, alignment: .top)
            } else if let shelf {
                if shelf.showsTools { tools(shelf) }
                list(shelf)
            }
        }
        .background(DS.bg.ignoresSafeArea())
        .task {
            await arts.load()
            await store.refresh()
        }
        .task(id: Query(kind: kind, brand: brand, order: order, text: text, titles: store.titles)) {
            let query = GachaTitleQuery(kind: kind, brand: brand.first, order: order, text: text, today: GachaStore.today(),
                                        includesMissing: includesMissing)
            let next = try? await AppContainer.shared.gachaReading.titleShelf(titles: store.titleInputs, query: query)
            // 打っている途中の古い結果で上書きしない。
            if let next, !Task.isCancelled { shelf = next }
        }
    }

    private struct Query: Hashable {
        let kind: GachaItemKind?
        let brand: Set<String>
        let order: GachaTitleOrder
        let text: String
        let titles: [GachaOwnedTitle]
    }

    // MARK: - 探す

    @ViewBuilder
    private func tools(_ shelf: GachaTitleShelf) -> some View {
        ImasSearchField(prompt: String(localized: L10n.Gacha.titlesSearch), text: $text)
            .padding(.horizontal, DS.sp6).padding(.vertical, DS.sp3)
        ImasGachaKindTabs(options: shelf.tabs.map { .init(kind: $0.kind, label: $0.label, count: $0.count.formatted()) },
                          selection: $kind)
    }

    @ViewBuilder
    private func filters(_ shelf: GachaTitleShelf) -> some View {
        VStack(alignment: .leading, spacing: DS.sp3) {
            if shelf.showsTools {
                ImasBrandPicker(options: shelf.brands.map { .init(id: $0.id, label: $0.name, color: $0.color) }, selection: $brand,
                                allLabel: String(localized: L10n.Gacha.titlesAllBrands), allowsMultiple: false, layout: .row, inset: DS.sp6)
            }
            ImasSegmented(options: [GachaTitleOrder.rarity, .newest], selection: $order) {
                String(localized: $0 == .rarity ? L10n.Gacha.titlesOrderRarity : L10n.Gacha.titlesOrderNewest)
            }
            .frame(maxWidth: 220)
            .padding(.horizontal, DS.sp6)
        }
        .padding(.vertical, DS.sp3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DS.bg)
        .transition(.opacity)
    }

    // MARK: - 一覧

    private func list(_ shelf: GachaTitleShelf) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                if shelf.sections.isEmpty {
                    ImasEmptyState(systemImage: isSearching ? "magnifyingglass" : "ticket",
                                   title: String(localized: isSearching ? L10n.Gacha.titlesNotFound : L10n.Gacha.contentsEmptyOwned))
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: ImasGachaGridSize.minimum(isIdol: kind == .idol, besideJump: shelf.showsJump)), spacing: DS.sp4, alignment: .top)],
                          spacing: DS.sp5, pinnedViews: [.sectionHeaders]) {
                    ForEach(shelf.sections, id: \.id) { s in
                        Section {
                            ForEach(s.entries, id: \.key) { cell($0) }
                        } header: {
                            ImasGachaTitleSectionHeader(rarity: s.rarity, label: s.label, count: s.entries.count)
                                .background { topReader(s.id) }
                        }
                    }
                }
                .padding(.leading, DS.sp6)
                .padding(.trailing, shelf.showsJump ? ImasGachaRarityJump.width + DS.sp4 : DS.sp6)
                .padding(.bottom, DS.sp8)
                .imasHidesOnScrollDown(in: space, $hidesFilters)
            }
            .coordinateSpace(name: space)
            .scrollDismissesKeyboard(.immediately)
            // 一覧の上に重ねる (高さを変えると、いちばん下で出たり消えたりする)。見出しはこの下に貼り付く。
            .safeAreaInset(edge: .top, spacing: 0) {
                if !isSearching && !hidesFilters { filters(shelf) }
            }
            .animation(.imasStandard, value: hidesFilters)
            // 絞り込みを変えたら先頭から見せる。文字を打つ間は、打つたびに作り直さない。
            .id(Face(kind: kind, brand: brand, order: order, isSearching: isSearching))
            .overlay(alignment: .trailing) {
                if shelf.showsJump {
                    ImasGachaRarityJump(rarities: shelf.sections.compactMap(\.rarity)) { r in
                        guard let to = shelf.sections.first(where: { $0.rarity == r }) else { return }
                        go(to.id, proxy)
                    }
                    .padding(.trailing, DS.sp1)
                }
            }
        }
    }

    /// 離れた段までは、まだ描いていない行の高さが見積もりになり、1 回では手前で止まる。見出しが上に来るまで合わせ直す。
    private func go(_ id: String, _ proxy: ScrollViewProxy) {
        jump?.cancel()
        jump = Task { @MainActor in
            var last: CGFloat?
            for _ in 0..<20 {
                proxy.scrollTo(id, anchor: .top)
                try? await Task.sleep(for: .milliseconds(40))
                if Task.isCancelled { return }
                let y = tops.y[id]
                // 2 回続けて同じ所にあれば着いている。
                if let y, let last, abs(y - last) < 1 { return }
                last = y
            }
        }
    }

    private func topReader(_ id: String) -> some View {
        GeometryReader { g in
            Color.clear
                .onChange(of: g.frame(in: .named(space)).minY, initial: true) { _, y in tops.y[id] = y }
                .onDisappear { tops.y[id] = nil }
        }
    }

    /// 書いても画面を作り直さない入れ物。
    private final class HeaderTops { var y: [String: CGFloat] = [:] }

    private struct Face: Hashable {
        let kind: GachaItemKind?
        let brand: Set<String>
        let order: GachaTitleOrder
        let isSearching: Bool
    }

    private func cell(_ e: GachaTitleEntry) -> some View {
        Button { onSelect(e) } label: {
            ImasGachaEntryCell(kind: e.entry.kind, title: e.entry.title, rarity: e.entry.rarity, art: arts.art(e.entry), mark: mark(e))
        }
        .buttonStyle(.plain)
    }
}

extension GachaTitleBrowser where Top == EmptyView {
    init(includesMissing: Bool = true, mark: @escaping (GachaTitleEntry) -> String?, onSelect: @escaping (GachaTitleEntry) -> Void) {
        self.init(includesMissing: includesMissing, mark: mark, onSelect: onSelect) { EmptyView() }
    }
}
