import SwiftUI

/// 出る称号。そのガチャに入っている曲・アイドル・ユニット・公演を並べ、持っているものにはレア度を付ける。
/// 楽曲の券は曲だけなので、種類の代わりにブランドで絞り込む。
/// 並びと絞り込みはコア (domain::gacha_collection)。
struct GachaContentsView: View {
    let brand: String?
    let name: String

    @State private var store = GachaStore.shared
    @State private var arts = GachaArtStore.shared
    @State private var kind: GachaItemKind = .song
    @State private var filter: GachaOwnedFilter = .all
    /// 楽曲の券の中で選んでいるブランド (空は全部)。
    @State private var within: Set<String> = []
    @State private var ticket: GachaTicket?
    @State private var entries: [GachaEntry]?
    @State private var showsRates = false

    private var isSongs: Bool { brand == gachaSongsId() }

    var body: some View {
        VStack(spacing: 0) {
            if isSongs {
                ImasBrandPicker(options: (ticket?.brands ?? []).map { .init(id: $0.id, label: $0.name, color: $0.color) }, selection: $within,
                                allLabel: String(localized: L10n.Gacha.titlesAllBrands), allowsMultiple: false, layout: .row, inset: DS.sp6)
                    .padding(.top, DS.sp3)
            } else {
                ImasGachaKindTabs(options: (ticket?.kinds ?? []).map { .init(kind: $0.kind, label: $0.label, count: "\($0.owned)/\($0.total)") },
                                  selection: $kind)
            }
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
                    .id(Face(kind: kind, within: within))
                }
            } else {
                ImasLoadingState().frame(maxHeight: .infinity)
            }
        }
        .background(DS.bg.ignoresSafeArea())
        .navigationTitle(String(localized: L10n.Gacha.contentsTitle(name: name)))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // 種類のタブが無いので、持っている数はここに出す。
            if let ticket, isSongs {
                ToolbarItem(placement: .primaryAction) {
                    Text("\(ticket.owned.formatted())/\(ticket.total.formatted())").font(QS.num(15)).foregroundStyle(DS.ink2)
                        .fixedSize()
                }
            }
        }
        .sheet(isPresented: $showsRates) { GachaRatesSheetView(cost: store.cost, brand: brand, name: name) }
        .task {
            await arts.load()
            let tickets = (try? await AppContainer.shared.gachaReading.tickets(titles: store.titleInputs, seed: 0)) ?? []
            ticket = tickets.first { $0.brand == brand }
        }
        .task(id: Query(face: Face(kind: kind, within: within), filter: filter)) {
            entries = (try? await AppContainer.shared.gachaReading.contents(brand: brand, kind: kind, within: within.first, filter: filter, titles: store.titleInputs)) ?? []
        }
        .trackScreen("gacha_contents")
    }

    private struct Face: Hashable { let kind: GachaItemKind; let within: Set<String> }
    private struct Query: Hashable { let face: Face; let filter: GachaOwnedFilter }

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
