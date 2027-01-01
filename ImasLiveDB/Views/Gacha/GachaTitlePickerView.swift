import SwiftUI

/// P名刺に付ける称号を選ぶ (「付けない」と、集めた称号)。
struct GachaTitlePickerView: View {
    @State private var store = GachaStore.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        GachaTitleBrowser(includesMissing: false,
                          mark: { store.isWorn(kind: $0.entry.kind, id: $0.entry.id) ? String(localized: L10n.Design.gachaWorn) : nil },
                          onSelect: { e in
                              guard let t = store.owned(kind: e.entry.kind, id: e.entry.id) else { return }
                              wear(t)
                          }, top: {
                              ImasCardList {
                                  ImasSelectableRow(title: String(localized: L10n.Gacha.titlesNone), isSelected: store.worn == nil) { wear(nil) }
                              }
                              .padding(.horizontal, DS.sp6).padding(.vertical, DS.sp3)
                          })
            .navigationTitle(String(localized: L10n.Gacha.titlesTitle))
            .navigationBarTitleDisplayMode(.inline)
            .imasErrorAlert(message: Binding(get: { store.errorMessage }, set: { store.errorMessage = $0 }))
    }

    private func wear(_ title: GachaOwnedTitle?) {
        Task {
            await store.wear(title)
            if store.errorMessage == nil { dismiss() }
        }
    }
}
