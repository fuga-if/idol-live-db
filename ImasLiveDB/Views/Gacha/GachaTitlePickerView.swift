import SwiftUI

/// P名刺に付ける称号を選ぶ (「付けない」と、集めた称号をレア度ごとに)。
struct GachaTitlePickerView: View {
    @State private var store = GachaStore.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ImasPage {
            ImasCardList {
                ImasSelectableRow(title: String(localized: L10n.Gacha.titlesNone), isSelected: store.worn == nil) {
                    Task { await store.wear(nil); dismiss() }
                }
            }
            if store.titlesLoaded && store.titles.isEmpty {
                ImasEmptyState(systemImage: "ticket", title: String(localized: L10n.Gacha.titlesEmpty),
                               message: String(localized: L10n.Gacha.titlesEmptyNote))
            }
            ForEach(store.titleGroups, id: \.rarity) { group in
                ImasGachaTitleGroupCard(group: group) { row in
                    guard let t = store.titles.first(where: {
                        $0.id == row.id && $0.rarity == gachaRarityLabel(rarity: row.rarity)
                            && gachaKindTag(kind: $0.kind) == row.kindTag
                    }) else { return }
                    Task { await store.wear(t); dismiss() }
                }
            }
        }
        .navigationTitle(String(localized: L10n.Gacha.titlesTitle))
        .navigationBarTitleDisplayMode(.inline)
        .task { await store.refresh() }
        .imasErrorAlert(message: Binding(get: { store.errorMessage }, set: { store.errorMessage = $0 }))
    }
}
