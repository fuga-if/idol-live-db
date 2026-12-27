import SwiftUI

/// 出る称号。そのガチャに入っている曲・アイドル・ユニット・公演を並べ、持っているものにはレア度を付ける。
/// 並びと絞り込みはコア (domain::gacha_collection)。
struct GachaContentsView: View {
    let brand: String?
    let name: String

    @State private var store = GachaStore.shared
    @State private var arts = GachaArtStore.shared
    @State private var kind: GachaItemKind = .song
    @State private var filter: GachaOwnedFilter = .all
    @State private var progress: [GachaKindProgress] = []
    @State private var entries: [GachaEntry]?
    @State private var showsRates = false

    var body: some View {
        VStack(spacing: 0) {
            ImasGachaKindTabs(options: progress.map { .init(kind: $0.kind, label: $0.label, count: "\($0.owned)/\($0.total)") },
                              selection: $kind)
            HStack {
                ImasSegmented(options: [GachaOwnedFilter.all, .owned, .missing], selection: $filter, label: label)
                    .frame(maxWidth: 220)
                Spacer()
                Button { showsRates = true } label: {
                    HStack(spacing: DS.sp2) {
                        Text(String(localized: L10n.Gacha.contentsRates)).imasText(.value, color: DS.ink2)
                        ImasRowChevron()
                    }
                    .frame(minHeight: DS.sp9)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, DS.sp6).padding(.vertical, DS.sp3)
            if let entries {
                if entries.isEmpty {
                    ImasEmptyState(systemImage: "ticket", title: String(localized: filter == .missing ? L10n.Gacha.contentsEmptyMissing : L10n.Gacha.contentsEmptyOwned))
                        .frame(maxHeight: .infinity, alignment: .top)
                } else {
                    ScrollView {
                        GachaEntryGrid(kind: kind, entries: entries, arts: arts)
                            .padding(.horizontal, DS.sp6).padding(.top, DS.sp3).padding(.bottom, DS.sp8)
                    }
                    .id(kind)
                }
            } else {
                ImasLoadingState().frame(maxHeight: .infinity)
            }
        }
        .background(DS.bg.ignoresSafeArea())
        .navigationTitle(String(localized: L10n.Gacha.contentsTitle(name: name)))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showsRates) { GachaRatesSheetView(cost: store.cost, brand: brand, name: name) }
        .task {
            await arts.load()
            let tickets = (try? await AppContainer.shared.gachaReading.tickets(titles: store.titleInputs, seed: 0)) ?? []
            progress = tickets.first { $0.brand == brand }?.kinds ?? []
        }
        .task(id: Query(kind: kind, filter: filter)) {
            entries = (try? await AppContainer.shared.gachaReading.contents(brand: brand, kind: kind, filter: filter, titles: store.titleInputs)) ?? []
        }
        .trackScreen("gacha_contents")
    }

    private struct Query: Hashable { let kind: GachaItemKind; let filter: GachaOwnedFilter }

    private func label(_ f: GachaOwnedFilter) -> String {
        switch f {
        case .all: String(localized: L10n.Gacha.contentsFilterAll)
        case .owned: String(localized: L10n.Gacha.contentsFilterOwned)
        case .missing: String(localized: L10n.Gacha.contentsFilterMissing)
        }
    }
}

/// 称号の格子。アイドルは丸いアイコンを 4 列、ほかはジャケットなどを 3 列 (広い画面では増える)。
struct GachaEntryGrid: View {
    let kind: GachaItemKind
    let entries: [GachaEntry]
    let arts: GachaArtStore
    /// 選んでいるもの (選ぶ画面だけ)。
    var selectedId: String? = nil
    var onSelect: ((GachaEntry) -> Void)? = nil

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: ImasGachaGridSize.minimum(isIdol: kind == .idol)), spacing: DS.sp4, alignment: .top)], spacing: DS.sp5) {
            ForEach(entries, id: \.id) { e in
                let cell = ImasGachaEntryCell(kind: e.kind, title: e.title, rarity: e.rarity, art: arts.art(e), isSelected: e.id == selectedId)
                if let onSelect {
                    Button { onSelect(e) } label: { cell }.buttonStyle(.plain)
                } else {
                    cell
                }
            }
        }
    }
}
