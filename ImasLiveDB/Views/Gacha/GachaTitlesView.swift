import SwiftUI

/// 集めた称号 (レア度ごと、UR から)。押すと P名刺に付ける・外す。
struct GachaTitlesView: View {
    @State private var store = GachaStore.shared
    @State private var target: GachaTitleRow?

    var body: some View {
        ImasPage {
            ImasSetupHeader(systemImage: "rosette", title: String(localized: L10n.Gacha.titlesTitle))
            if !store.titlesLoaded {
                ImasLoadingState()
            } else if store.titles.isEmpty {
                ImasEmptyState(systemImage: "ticket", title: String(localized: L10n.Gacha.titlesEmpty),
                               message: String(localized: L10n.Gacha.titlesEmptyNote))
            } else {
                ForEach(store.titleGroups, id: \.rarity) { group in
                    ImasGachaTitleGroupCard(group: group) { target = $0 }
                }
            }
        }
        .navigationTitle(String(localized: L10n.Gacha.titlesTitle))
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(target?.title ?? "", isPresented: Binding(get: { target != nil }, set: { if !$0 { target = nil } }),
                            titleVisibility: .visible, presenting: target) { row in
            if row.isWorn {
                Button(String(localized: L10n.Gacha.titlesTakeOff), role: .destructive) { Task { await store.wear(nil) } }
            } else {
                Button(String(localized: L10n.Gacha.titlesWear)) {
                    guard let t = owned(row) else { return }
                    Task { await store.wear(t) }
                }
            }
            Button(String(localized: L10n.Gacha.titlesCancel), role: .cancel) {}
        }
        .imasErrorAlert(message: Binding(get: { store.errorMessage }, set: { store.errorMessage = $0 }))
        .task { await store.refresh() }
        .trackScreen("gacha_titles")
    }

    private func owned(_ row: GachaTitleRow) -> GachaOwnedTitle? {
        let label = gachaRarityLabel(rarity: row.rarity)
        return store.titles.first { $0.id == row.id && $0.rarity == label && gachaKindTag(kind: $0.kind) == row.kindTag }
    }
}
