import SwiftUI

/// ユニットにタグを付ける picker。IdolTagPicker と同じ見た目・操作感だが、タグは曲/アイドルとは
/// 別プール (unit_tag_master) から検索・作成する。付与したらそのまま閉じる。
struct UnitTagPicker: View {
    @Environment(\.dismiss) private var dismiss
    /// タグ色なしチップの背景 .accentColor (= 推しカラー tint) を実色解決するために保持。
    let unit: Unit
    var onApplied: (() -> Void)?

    @State private var vm: UnitTagPickerViewModel
    @State private var searchText = ""
    @State private var selectedTagIds: Set<String> = []
    /// 選択された CommunityTag の実体辞書。検索で tags が差し替わっても選択済みを保持する。
    @State private var selectedTagsById: [String: CommunityTag] = [:]
    @State private var showCreateSheet = false

    init(unit: Unit, onApplied: (() -> Void)? = nil) {
        self.unit = unit
        self.onApplied = onApplied
        _vm = State(initialValue: UnitTagPickerViewModel(unitId: unit.id))
    }

    private var trimmedSearch: String { searchText.trimmingCharacters(in: .whitespaces) }
    private var exactMatchExists: Bool { vm.pool.containsName(trimmedSearch) }
    private var candidates: [CommunityTag] { vm.pool.matching(trimmedSearch) }

    var body: some View {
        NavigationStack {
            ImasFormPage {
                // 対象ユニットを明示する見出し行。
                ImasCardList {
                    ImasRow(
                        title: unit.displayName,
                        leading: .custom(AnyView(UnitAvatarView(unit: unit, size: 40)), width: 40),
                        density: .compact
                    )
                }

                // 検索語をそのまま新規タグ名にできる導線。
                if !trimmedSearch.isEmpty && !exactMatchExists {
                    ImasCardList {
                        ImasActionRow(title: String(localized: L10n.Tags.pickerCreateNamed(name: trimmedSearch)), systemImage: "plus.circle.fill") {
                            AppAnalytics.tap("unit_tag_picker.create_from_search")
                            showCreateSheet = true
                        }
                    }
                }

                VStack(alignment: .leading, spacing: DS.Space.header) {
                    ImasSectionHeader(trimmedSearch.isEmpty ? String(localized: L10n.Tags.pickerPopular) : String(localized: L10n.Tags.pickerCandidates), style: .small)
                    if vm.isLoading {
                        ImasInlineLoading()
                    } else if candidates.isEmpty {
                        ImasNote(String(localized: L10n.Tags.pickerNoResults))
                    } else {
                        ImasChipFlow {
                            ForEach(candidates) { tag in tagChip(tag) }
                        }
                    }
                }

                ImasActionRow(title: String(localized: L10n.Tags.pickerCreateFull), systemImage: "plus") {
                    AppAnalytics.tap("unit_tag_picker.create_full")
                    showCreateSheet = true
                }
            }
            .navigationTitle(String(localized: L10n.Tags.pickerTitle))
            .navigationBarTitleDisplayMode(.inline)
            .trackScreen("unit_tag_picker")
            .searchable(text: $searchText, prompt: String(localized: L10n.Tags.pickerSearch))
            .imasSheetToolbar(.submit(canSubmit: !selectedTagIds.isEmpty && !vm.isApplying, onCancel: { dismiss() }, onSubmit: {
                guard !vm.isApplying else { return }
                AppAnalytics.tap("unit_tag_picker.apply")
                Task {
                    if await vm.applyTags(selectedTagIds) {
                        onApplied?()
                        dismiss()
                    }
                }
            }))
            .sheet(isPresented: $showCreateSheet) {
                TagCreateSheet(domain: .unit, onCreated: { newTag in
                    vm.insertCreated(newTag)
                    selectedTagIds.insert(newTag.id)
                    selectedTagsById[newTag.id] = newTag
                }, initialName: trimmedSearch)
            }
            .alert(String(localized: L10n.Tags.pickerFailed), isPresented: Binding(get: { vm.applyError != nil }, set: { if !$0 { vm.applyError = nil } })) {
                Button("OK") { vm.applyError = nil }
            } message: {
                Text(vm.applyError ?? "")
            }
            .task { await vm.loadData() }
        }
    }

    @ViewBuilder
    private func tagChip(_ tag: CommunityTag) -> some View {
        TagSelectChip(
            tag: tag,
            isApplied: vm.myTagIds.contains(tag.id),
            isSelected: selectedTagIds.contains(tag.id)
        ) {
            if selectedTagIds.contains(tag.id) {
                selectedTagIds.remove(tag.id)
                selectedTagsById.removeValue(forKey: tag.id)
            } else {
                selectedTagIds.insert(tag.id)
                selectedTagsById[tag.id] = tag
            }
        }
    }

}
