import SwiftUI

/// アプリ唯一のアイドル選択画面。
///
/// 以前は用途ごとに 3 実装が並立し、品質に大差があった:
/// - 出演者選択用 (ブランド絞り込み・グリッド・ユニット一括追加あり)
/// - 楽曲フィルタ用 (395 人を素のリストに全部出すだけ。アバターも絞り込みも無し)
/// - 単一選択用 (どこからも未使用)
/// 同じ「アイドルを選ぶ」行為が別 UI になる理由が無いので、いちばん良かった実装に寄せて統合した。
///
/// - `mode` で単一選択 / 複数選択を切り替える (単一選択はタップ即確定)。
/// - 検索は名前・かな・CV名・別名を対象にする。
struct IdolPickerView: View {
    enum Mode { case single, multi }

    /// ナビバーのタイトル。ツールバー項目が最大 4 つ並ぶので **短く** すること
    /// (長いと iOS が「アイド…」のように省略する)。
    var title: String = String(localized: L10n.Idols.listTabIdols)
    var mode: Mode = .multi
    /// 呼び出し元が既に持っているアイドル配列。空なら自力でロードする。
    var idols: [Idol] = []
    let initialSelection: Set<String>
    /// ちょうどこの人数を選ぶ (ペアの投票は 2)。決まった人数のときは、それ以上は選べず、
    /// その人数になるまで「決定」を押せない。ユニットからの一括追加も出さない。
    var exactCount: Int? = nil
    let onCommit: (Set<String>) -> Void

    @Environment(AppDatabase.self) private var database
    @Environment(\.dismiss) private var dismiss

    @State private var selection: Set<String>
    @State private var query: String = ""
    @State private var selectedBrandIds: Set<String> = []
    @State private var brands: [Brand] = []
    @State private var loadedIdols: [Idol] = []
    @State private var showUnitPicker = false
    /// リスト/グリッド表示切替。人数が多いとき (全ブランド等) でも顔で見渡せるように。
    @AppStorage("idol_picker_mode") private var displayModeRaw: String = IdolListMode.grid.rawValue

    init(
        title: String = String(localized: L10n.Idols.listTabIdols),
        mode: Mode = .multi,
        idols: [Idol] = [],
        selected: Set<String> = [],
        exactCount: Int? = nil,
        onCommit: @escaping (Set<String>) -> Void
    ) {
        self.title = title
        self.mode = mode
        self.idols = idols
        self.initialSelection = selected
        self.exactCount = exactCount
        self.onCommit = onCommit
        self._selection = State(initialValue: selected)
    }

    private var displayMode: IdolListMode {
        IdolListMode(rawValue: displayModeRaw) ?? .grid
    }

    /// 表示に使うアイドル。呼び出し元の配列が空 (ロード未完/未指定) なら自力ロード分にフォールバック。
    private var sourceIdols: [Idol] { idols.isEmpty ? loadedIdols : idols }

    /// 絞り込み用の索引。`sourceIdols` が入れ替わった時だけ組み直す。
    ///
    /// 照合はコア (`domain/text_search_index.rs`) に一任する。ここで
    /// `lowercased().contains` を並べていた頃は、ひらがな↔カタカナを畳まないので
    /// アイドル一覧で当たる語がピッカーでは当たらない、という差になっていた。
    @State private var catalog: TextSearchCatalog?

    private func makeIdolCatalog() -> TextSearchCatalog {
        TextSearchCatalog(fieldsPerItem: sourceIdols.map { idol in
            [idol.name, idol.nameKana, idol.aliases,
             VoiceActorDirectory.shared.current(for: idol.id)]
        })
    }

    private var filtered: [Idol] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        // 索引は `sourceIdols` 全体で組んであるので、**先に語で絞ってから**ブランドで絞る。
        // 並びは入力順のままなので、どちらを先にしても結果は同じ。
        // 索引が無い間は語で絞らない (黙って 0 件にする方が悪い)。
        var result = trimmed.isEmpty
            ? sourceIdols
            : (catalog?.filter(sourceIdols, needle: trimmed) ?? sourceIdols)
        if !selectedBrandIds.isEmpty {
            result = result.filter { selectedBrandIds.contains($0.brandId) }
        }
        return result
    }

    private var grouped: [(brand: Brand, idols: [Idol])] {
        let byBrand = Dictionary(grouping: filtered) { $0.brandId }
        return brands.compactMap { brand in
            guard let list = byBrand[brand.id], !list.isEmpty else { return nil }
            return (brand: brand, idols: list)
        }
    }

    /// 決まった人数 (ペアの 2 人) のときは「ペア (1/2)」と上限まで出す。
    /// 出さないと、何人でも選べそうに見える (3 人目は押しても入らない)。
    private var navigationTitle: String {
        guard mode == .multi else { return title }
        if let exactCount { return "\(title) (\(selection.count)/\(exactCount))" }
        return "\(title) (\(selection.count))"
    }

    /// 決まった人数を選び切った。残りのアイドルは押しても入らないので薄くする。
    private var isFull: Bool {
        exactCount.map { selection.count >= $0 } ?? false
    }

    private var selectedIdols: [Idol] {
        sourceIdols.filter { selection.contains($0.id) }
    }

    /// 絞り込みの条件 (ブランド・語)。一覧の `.id` に使い、変わったら一覧を作り直して先頭から見せる。
    ///
    /// 作り直さないと、全ブランドで下の方までスクロールしてから 1 ブランドに絞ったとき、
    /// スクロール位置だけが残って中身の無い所に放り出される (ScrollView も List も、
    /// 中身が縮んでも位置を詰め直さない)。`scrollTo` で先頭の行へ寄せる手は、
    /// List の上に貼り付くブランドの見出しが先頭の行に被るので使わない。
    private var filterKey: String {
        Self.filterKey(brandIds: selectedBrandIds, query: query)
    }

    fileprivate static func filterKey(brandIds: Set<String>, query: String) -> String {
        brandIds.sorted().joined(separator: ",") + "|" + query.trimmingCharacters(in: .whitespaces)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                brandFilterBar
                if filtered.isEmpty {
                    emptyState
                } else if displayMode == .grid {
                    idolGrid
                } else {
                    idolList
                }
                // 複数選択では、いま何を選んでいるかを常に見えるようにする
                // (スクロールで選択済みが視界から消えるため)。
                if mode == .multi, !selection.isEmpty {
                    ImasRowDivider()
                    selectedBar
                }
            }
            // 行/セルのアバターと選択マークはアイドル色からテーマを引く。1 件ずつ導出させると
            // 人数ぶん FFI 境界を跨ぐので、母集団ぶんを 1 回で温める (絞り込みは常にこの部分集合)。
            //
            // 母集団の識別子に件数を使えるのは、`sourceIdols` が「呼び出し元がくれた配列
            // (このシートが開いている間は不変)」か「自力ロード分 (空 → 全件の 1 回だけ)」の
            // どちらかで、入れ替わるときは必ず件数も変わるから。検索語では変わらないので、
            // 打鍵のたびに人数ぶんの配列を組み直すことにならない。
            .imasThemePrewarm(population: sourceIdols.count, colorSeeds: { sourceIdols.map(\.color) })
            .background(DS.bg)
            .navigationTitle(navigationTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
            .searchable(text: $query, prompt: String(localized: L10n.Components.idolPickerSearchPrompt))
            .sheet(isPresented: $showUnitPicker) {
                UnitMemberAddPicker { addedIdolIds in
                    selection.formUnion(addedIdolIds)
                }
                .environment(database)
            }
            .task {
                brands = (try? await AppContainer.shared.brandReading.brands()) ?? []
                if idols.isEmpty {
                    loadedIdols = (try? await AppContainer.shared.idolReading.idols(brandId: nil)) ?? []
                }
            }
            .onChange(of: sourceIdols.map(\.id), initial: true) { _, _ in catalog = makeIdolCatalog() }
            .trackScreen("idol_picker")
        }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button(String(localized: L10n.Common.actionCancel)) { dismiss() }
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                AppAnalytics.tap("idol_picker.display_mode_toggle")
                displayModeRaw = (displayMode == .grid ? IdolListMode.list : .grid).rawValue
            } label: {
                Image(systemName: displayMode == .grid ? "list.bullet" : "square.grid.3x2")
            }
            .accessibilityLabel(displayMode == .grid ? String(localized: L10n.Units.listViewModeListA11y) : String(localized: L10n.Units.listViewModeGridA11y))
        }
        if mode == .multi {
            if exactCount == nil {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showUnitPicker = true
                    } label: {
                        Image(systemName: "person.3.fill")
                    }
                    .accessibilityLabel(String(localized: L10n.Components.idolPickerAddFromUnit))
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(String(localized: L10n.Components.pickerCommit)) {
                    AppAnalytics.tap("idol_picker.commit")
                    onCommit(selection)
                    dismiss()
                }
                .fontWeight(.bold)
                .disabled(exactCount.map { selection.count != $0 } ?? false)
            }
        }
    }

    private var emptyState: some View {
        VStack {
            Spacer()
            ImasEmptyState(
                systemImage: "magnifyingglass",
                title: String(localized: L10n.Components.pickerEmpty),
                message: query.isEmpty
                    ? String(localized: L10n.Components.idolPickerEmptyBrand)
                    : String(localized: L10n.Idols.listSearchEmpty(query: query))
            )
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DS.bg)
    }

    // MARK: - ブランド絞り込み

    @ViewBuilder
    private var brandFilterBar: some View {
        if !brands.isEmpty {
            ImasBrandPicker(brands: brands, selection: $selectedBrandIds, layout: .row)
                .padding(.vertical, DS.sp3)
                .background(DS.surface)
            ImasRowDivider()
        }
    }

    // MARK: - リスト

    private var idolList: some View {
        List {
            ForEach(grouped, id: \.brand.id) { section in
                ImasListSection(section.brand.shortName) {
                    ForEach(section.idols) { idol in
                        idolRow(idol)
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(DS.bg)
        .id(filterKey)
    }

    private func idolRow(_ idol: Idol) -> some View {
        let isSelected = selection.contains(idol.id)
        return ImasSelectableRow(
            title: idol.name,
            subtitle: VoiceActorDirectory.shared.current(for: idol.id),
            leading: .avatar(label: idol.shortName, seed: idol.color,
                             imageURL: CustomImageService.shared.imageURL(for: idol.id)),
            isSelected: isSelected,
            seed: idol.color,
            action: { toggle(idol) }
        )
        .opacity(isFull && !isSelected ? 0.4 : 1)
        .accessibilityLabel(idol.name)
    }

    // MARK: - グリッド

    private var idolGrid: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: DS.sp5) {
                ForEach(grouped, id: \.brand.id) { section in
                    VStack(alignment: .leading, spacing: DS.sp3) {
                        BrandSectionHeader(brand: section.brand, count: section.idols.count)
                            .padding(.horizontal, DS.sp5)
                        LazyVGrid(columns: gridColumns, spacing: DS.sp4) {
                            ForEach(section.idols) { idol in
                                gridCell(idol)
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
        .id(filterKey)
    }

    private var gridColumns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: DS.sp3), count: 4)
    }

    private func gridCell(_ idol: Idol) -> some View {
        let isSelected = selection.contains(idol.id)
        return ImasIdolCell(idol: idol, isPick: false, isSelected: isSelected)
            .opacity(isFull && !isSelected ? 0.4 : 1)
            .contentShape(Rectangle())
            .onTapGesture { toggle(idol) }
            .accessibilityLabel(idol.name)
    }

    // MARK: - 選択中バー

    private var selectedBar: some View {
        ImasSelectionTray(items: selectedIdols, title: { $0.name }, seed: { $0.color }) { idol in
            withAnimation(.imasStandard) { toggle(idol) }
        }
    }

    // MARK: - 選択

    private func toggle(_ idol: Idol) {
        AppAnalytics.tap("idol_picker.toggle_idol")
        switch mode {
        case .single:
            // 単一選択はタップで即確定。「決定」を押させる意味がない。
            onCommit([idol.id])
            dismiss()
        case .multi:
            if selection.contains(idol.id) {
                selection.remove(idol.id)
            } else if exactCount.map({ selection.count < $0 }) ?? true {
                selection.insert(idol.id)
            }
        }
    }
}

// MARK: - ユニットから一括追加

/// ユニット選択 → メンバー一括追加用 sub-picker。
private struct UnitMemberAddPicker: View {
    let onAdd: (Set<String>) -> Void

    @Environment(AppDatabase.self) private var database
    @Environment(\.dismiss) private var dismiss

    @State private var units: [Unit] = []
    @State private var query: String = ""
    @State private var brands: [Brand] = []
    @State private var selectedBrandIds: Set<String> = []

    /// 絞り込み用の索引 (アイドル側と同じ理由でコアに寄せる)。
    @State private var catalog: TextSearchCatalog?

    private var filtered: [Unit] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        var result = trimmed.isEmpty
            ? units
            : (catalog?.filter(units, needle: trimmed) ?? units)
        if !selectedBrandIds.isEmpty {
            result = result.filter { selectedBrandIds.contains($0.brandId) }
        }
        return result
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if !brands.isEmpty {
                    ImasBrandPicker(brands: brands, selection: $selectedBrandIds, layout: .row)
                        .padding(.vertical, DS.sp3)
                        .background(DS.surface)
                    ImasRowDivider()
                }
                List(filtered) { unit in
                    Button {
                        AppAnalytics.tap("idol_picker.add_unit")
                        Task {
                            if let members = try? await AppContainer.shared.unitReading.unitMembers(unitId: unit.id) {
                                onAdd(Set(members.map(\.id)))
                                dismiss()
                            }
                        }
                    } label: {
                        ImasRow(
                            title: unit.name,
                            subtitle: DisplayLocale.current.languageTag == "ja" ? unit.nameAlt : nil,
                            leading: .icon("person.3.fill", tone: .neutral),
                            trailing: .custom(AnyView(Image(systemName: "plus.circle").imasText(.value)))
                        )
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(DS.surface)
                    .listRowSeparatorTint(DS.sep)
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .background(DS.bg)
                // アイドルの側と同じ理由で、絞り込みを変えたら先頭から見せる。
                .id(IdolPickerView.filterKey(brandIds: selectedBrandIds, query: query))
            }
            .navigationTitle(String(localized: L10n.Components.idolPickerAddFromUnit))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(localized: L10n.Common.actionCancel)) { dismiss() }
                }
            }
            .searchable(text: $query, prompt: String(localized: L10n.Components.unitPickerSearchPrompt))
            .task {
                brands = (try? await AppContainer.shared.brandReading.brands()) ?? []
                units = (try? await AppContainer.shared.unitReading.allUnits()) ?? []
                catalog = TextSearchCatalog(fieldsPerItem: units.map { [$0.name, $0.nameAlt, $0.nameKana] })
            }
        }
    }
}
