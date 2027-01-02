import SwiftUI

/// お題作成・投票でユニットを複数選択する picker。
/// IdolPickerView と同じ感覚で、ブランドフィルタ + 検索 + リスト/グリッド切替に対応する。
struct UnitMultiPickerView: View {
    let initialSelection: Set<String>
    let units: [Unit]
    /// ナビバーのタイトル (選んだ数が後ろに付く)。短く。
    let title: String
    let onCommit: (Set<String>) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var selection: Set<String>
    @State private var query: String = ""
    @State private var selectedBrandIds: Set<String> = []
    @State private var brands: [Brand] = []
    /// 呼び出し元が units を渡さなかった (空) 場合に自力ロードした全ユニット。
    @State private var loadedUnits: [Unit] = []
    /// リスト/グリッド表示切替。
    @State private var displayMode: IdolListMode = .grid

    init(
        selected: Set<String>,
        units: [Unit],
        title: String = String(localized: L10n.Components.unitPickerTitle),
        onCommit: @escaping (Set<String>) -> Void
    ) {
        self.initialSelection = selected
        self.units = units
        self.title = title
        self.onCommit = onCommit
        self._selection = State(initialValue: selected)
    }

    /// 表示に使うユニット。呼び出し元の配列が空 (ロード未完/失敗) なら自力ロード分にフォールバック。
    private var sourceUnits: [Unit] { units.isEmpty ? loadedUnits : units }

    /// 絞り込み用の索引 (`IdolPickerView` と同じくコアに寄せる)。
    @State private var catalog: TextSearchCatalog?

    private var filtered: [Unit] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        var result = trimmed.isEmpty
            ? sourceUnits
            : (catalog?.filter(sourceUnits, needle: trimmed) ?? sourceUnits)
        if !selectedBrandIds.isEmpty {
            result = result.filter { selectedBrandIds.contains($0.brandId) }
        }
        return result
    }

    private var grouped: [(brand: Brand, units: [Unit])] {
        let byBrand = Dictionary(grouping: filtered) { $0.brandId }
        return brands.compactMap { brand in
            guard let list = byBrand[brand.id], !list.isEmpty else { return nil }
            return (brand: brand, units: list)
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                brandFilterBar
                if displayMode == .grid {
                    unitGrid
                } else {
                    unitList
                }
            }
            .navigationTitle("\(title) (\(selection.count))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(localized: L10n.Common.actionCancel)) { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        AppAnalytics.tap("unit_multi_picker.display_mode_toggle")
                        displayMode = displayMode == .grid ? .list : .grid
                    } label: {
                        Image(systemName: displayMode == .grid ? "list.bullet" : "square.grid.3x2")
                    }
                    .accessibilityLabel(displayMode == .grid ? String(localized: L10n.Units.listViewModeListA11y) : String(localized: L10n.Units.listViewModeGridA11y))
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: L10n.Components.pickerCommit)) {
                        AppAnalytics.tap("unit_multi_picker.commit")
                        onCommit(selection)
                        dismiss()
                    }
                }
            }
            .searchable(text: $query, prompt: String(localized: L10n.Components.unitPickerSearchPrompt))
            .task {
                brands = (try? await AppContainer.shared.brandReading.eventBrands()) ?? []
                if units.isEmpty {
                    // 呼び出し元は全ユニットを渡す。空のまま呼ばれた場合のフォールバックも同じ母集団。
                    loadedUnits = (try? await AppContainer.shared.unitReading.allUnits()) ?? []
                }
            }
            .onChange(of: sourceUnits.map(\.id), initial: true) { _, _ in
                catalog = TextSearchCatalog(fieldsPerItem: sourceUnits.map { [$0.name, $0.nameAlt, $0.nameKana] })
            }
            .trackScreen("unit_multi_picker")
        }
    }

    @ViewBuilder
    private var brandFilterBar: some View {
        if !brands.isEmpty {
            ImasBrandPicker(brands: brands, selection: $selectedBrandIds, layout: .row)
                .padding(.vertical, DS.sp3)
                .background(.regularMaterial)
        }
    }

    @ViewBuilder
    private var unitList: some View {
        List {
            ForEach(grouped, id: \.brand.id) { section in
                ImasListSection(section.brand.shortName) {
                    ForEach(section.units) { unit in
                        unitRow(unit)
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(DS.bg)
    }

    @ViewBuilder
    private func unitRow(_ unit: Unit) -> some View {
        let isSelected = selection.contains(unit.id)
        ImasSelectableRow(
            title: unit.displayName,
            leading: .custom(AnyView(ImasUnitAvatar(unit: unit, size: 40)), width: 40),
            isSelected: isSelected,
            brand: BrandColors.hex(for: unit.brandId),
            action: { toggle(unit) }
        )
    }

    private func toggle(_ unit: Unit) {
        AppAnalytics.tap("unit_multi_picker.toggle_unit")
        if selection.contains(unit.id) {
            selection.remove(unit.id)
        } else {
            selection.insert(unit.id)
        }
    }

    // MARK: - Grid

    private var unitGrid: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: DS.sp5) {
                ForEach(grouped, id: \.brand.id) { section in
                    VStack(alignment: .leading, spacing: DS.sp3) {
                        BrandSectionHeader(brand: section.brand, count: section.units.count)
                            .padding(.horizontal, DS.sp5)
                        LazyVGrid(columns: gridColumns, spacing: DS.sp4) {
                            ForEach(section.units) { unit in
                                gridCell(unit)
                            }
                        }
                        .padding(.horizontal, DS.sp4)
                    }
                }
            }
            .padding(.top, DS.sp3)
            .padding(.bottom, DS.sp7)
        }
        .background(DS.bg)
    }

    private var gridColumns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: DS.sp3), count: 4)
    }

    private func gridCell(_ unit: Unit) -> some View {
        let isSelected = selection.contains(unit.id)
        return ImasUnitCell(unit: unit, isSelected: isSelected)
            .contentShape(Rectangle())
            .onTapGesture { toggle(unit) }
    }
}
