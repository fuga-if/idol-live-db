import SwiftUI

/// P名刺に付ける称号を選ぶ (「付けない」と、集めた称号をレア度ごとに)。
struct GachaTitlePickerView: View {
    @State private var store = GachaStore.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ImasPage {
            ImasCardList {
                ImasSelectableRow(title: "付けない", isSelected: store.worn == nil) {
                    Task { await store.wear(nil); dismiss() }
                }
            }
            if store.titlesLoaded && store.titles.isEmpty {
                ImasEmptyState(systemImage: "ticket", title: "まだ称号がありません",
                               message: "ガチャを引くと、曲・アイドル・ユニット・公演の称号が当たります")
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
        .navigationTitle("称号")
        .navigationBarTitleDisplayMode(.inline)
        .task { await store.refresh() }
        .imasErrorAlert(message: Binding(get: { store.errorMessage }, set: { store.errorMessage = $0 }))
    }
}
