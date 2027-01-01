import SwiftUI

/// 担当ブランドの並び (ブランドごとに なし / 担当 / メイン の段のついたスライダー)。
/// 設定の画面とはじめの案内で同じ中身。段・既定・保存の形はコア (`brandRoleSettings` / `brandRoleSet`)。
struct BrandRoleSection: View {
    @Binding var rows: [BrandRoleRow]
    var footer: String? = nil

    private let steps = brandRoleSteps()

    var body: some View {
        ImasListSection(String(localized: L10n.Mypage.brandRolesTitle), footer: footer) {
            ForEach(rows, id: \.brandId) { row in
                ImasStepSliderRow(
                    title: row.label,
                    steps: steps.map(\.label),
                    index: Binding(
                        get: { Int(brandRoleStep(role: row.role).index) },
                        set: { rows = brandRoleSet(rows: rows, brandId: row.brandId,
                                                   role: brandRoleFromIndex(index: Int64($0))) }
                    ),
                    brand: row.color
                )
                .listRowInsets(EdgeInsets())
            }
        }
    }

    static var note: String { String(localized: L10n.Mypage.brandRolesNote) }
}

/// 設定の「担当ブランド」。動かしたらその場で保存する (設定の画面の決まり)。
struct BrandRoleSettingsView: View {
    @State private var rows: [BrandRoleRow] = []
    @State private var configured = true
    @State private var loaded = false

    var body: some View {
        List {
            if loaded {
                BrandRoleSection(
                    rows: Binding(get: { rows }, set: { next in
                        rows = next
                        configured = true
                        BrandRoleStore.save(next)
                    }),
                    footer: configured
                        ? BrandRoleSection.note
                        : String(localized: L10n.Mypage.brandRolesNoteEstimated)
                )
            } else {
                ImasInlineLoading()
            }
        }
        .imasForm()
        .navigationTitle(String(localized: L10n.Mypage.brandRolesTitle))
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .trackScreen("brand_roles")
    }

    private func load() async {
        let settings = await BrandRoleStore.load()
        rows = settings.rows
        configured = settings.configured
        loaded = true
    }
}

/// はじめの案内: 担当ブランドを選ぶ (初回起動の案内の後と、まだ決めていない人が P名刺の画像を
/// はじめて開いたときに 1 度だけ)。記録から組んだ見立てを並べて確かめてもらう。× で飛ばせる。
struct BrandRoleSetupSheet: View {
    @Environment(\.dismiss) private var dismiss
    var onSaved: () -> Void = {}

    @State private var rows: [BrandRoleRow] = []
    @State private var loaded = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ImasNote(String(localized: L10n.Mypage.brandRolesPrompt))
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
                if loaded {
                    BrandRoleSection(rows: $rows, footer: BrandRoleSection.note)
                } else {
                    ImasInlineLoading()
                }
            }
            .imasForm()
            .navigationTitle(String(localized: L10n.Mypage.brandRolesTitle))
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.edit(canSave: loaded, onCancel: skip, onSave: save))
        }
        .task {
            // 出したら 1 度きり (× でも下へ引いて閉じても、もう案内しない)。
            BrandRoleStore.markPrompted()
            rows = await BrandRoleStore.load().rows
            loaded = true
        }
        .trackScreen("brand_roles_setup")
    }

    private func skip() {
        dismiss()
    }

    private func save() {
        BrandRoleStore.save(rows)
        AppAnalytics.tap("brand_roles.setup_save")
        onSaved()
        dismiss()
    }
}
