import SwiftUI

/// 集めた称号。押すと、その称号の中身と「名刺に付ける・外す」を下から出す。
struct GachaTitlesView: View {
    @State private var store = GachaStore.shared
    @State private var selected: Selection?

    private struct Selection: Identifiable {
        let title: GachaTitleEntry
        var id: String { title.key }
    }

    var body: some View {
        GachaTitleBrowser(mark: { store.isWorn(kind: $0.entry.kind, id: $0.entry.id) ? String(localized: L10n.Design.gachaWorn) : nil },
                          onSelect: { selected = Selection(title: $0) })
            .navigationTitle(String(localized: L10n.Gacha.titlesCollected))
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: $selected) { GachaTitleSheet(title: $0.title) }
            .trackScreen("gacha_titles")
    }
}

/// 称号 1 つの中身。
private struct GachaTitleSheet: View {
    let title: GachaTitleEntry

    @State private var store = GachaStore.shared
    @State private var detail: String?
    @State private var sending = false
    @Environment(\.dismiss) private var dismiss

    private var entry: GachaEntry { title.entry }
    private var isWorn: Bool { store.isWorn(kind: entry.kind, id: entry.id) }

    var body: some View {
        VStack(spacing: DS.sp6) {
            ImasGachaTitleSummary(
                title: entry.title, rarity: entry.rarity, art: GachaArtStore.shared.art(entry), detail: detail,
                note: String(localized: entry.rarity == nil ? L10n.Gacha.titlesMissing : L10n.Gacha.titlesCopies(count: Int(title.count)))
            )
            if let owned = store.owned(kind: entry.kind, id: entry.id) {
                ImasButton(title: String(localized: isWorn ? L10n.Gacha.titlesTakeOff : L10n.Gacha.titlesWear),
                           role: isWorn ? .secondary : .primary, fillsWidth: true, isLoading: sending) {
                    Task {
                        sending = true
                        await store.wear(isWorn ? nil : owned)
                        sending = false
                        if store.errorMessage == nil { dismiss() }
                    }
                }
            }
        }
        .padding(.horizontal, DS.sp6).padding(.top, DS.sp8).padding(.bottom, DS.sp6)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(DS.bg.ignoresSafeArea())
        .presentationDetents([.height(entry.rarity == nil ? 180 : 250), .medium])
        .presentationDragIndicator(.visible)
        .imasErrorAlert(message: Binding(get: { store.errorMessage }, set: { store.errorMessage = $0 }))
        .task {
            detail = try? await AppContainer.shared.gachaReading.itemDetail(kind: gachaKindId(kind: entry.kind), id: entry.id)
        }
    }
}
