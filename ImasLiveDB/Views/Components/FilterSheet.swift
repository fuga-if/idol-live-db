import os
import SwiftUI

// MARK: - Brand Filter Section (shared across filter sheets)

/// ブランド絞り込みの区画。見た目は `ImasBrandPicker` (ブランドの判子の格子)。
struct BrandFilterSection: View {
    let brands: [Brand]
    /// 空集合 = 全ブランド対象。 複数選択は OR (= IN) で結合される。
    @Binding var selectedBrandIds: Set<String>

    var body: some View {
        ImasListSection("ブランド", footer: "複数選択可能") {
            ImasBrandPicker(brands: brands, selection: $selectedBrandIds, allLabel: "全て")
                .padding(.horizontal, DS.Space.rowH)
                .padding(.vertical, DS.Space.gap)
        }
    }
}

// MARK: - Event Filter Sheet

struct EventFilterSheet: View {
    @Environment(AppDatabase.self) private var database
    @Environment(\.dismiss) private var dismiss

    /// 会場絞り込み (venue_id。空 = 絞り込みなし)。
    /// 名前ではなく ID で持つので、会場が改名しても絞り込みが外れない。
    @Binding var venue: String
    @Binding var selectedBrandIds: Set<String>
    /// 除外する EventKind の rawValue を CSV で保持
    @Binding var excludedKindsRaw: String
    @Binding var showEmptyEvents: Bool
    /// 参加状態フィルタ ("all" / "attended" / "not_attended")
    @Binding var attendanceFilter: String
    @Binding var requireFavorite: Bool
    @Binding var requireNote: Bool

    @State private var brands: [Brand] = []
    @State private var venueDirectory: VenueDirectory = .empty
    /// 選択中の会場 (venue_id)。nil = 未選択。
    @State private var localVenue: String?
    @State private var localBrandIds: Set<String> = []
    @State private var localExcluded: Set<EventKind> = []
    @State private var localShowEmpty: Bool = false
    @State private var localAttendance: String = "all"
    @State private var localFavorite: Bool = false
    @State private var localNote: Bool = false
    /// `.task` での初期値復元が済んだか。会場ピッカーを push → pop すると `.task` が
    /// 再実行され、選んだばかりの localVenue を「適用前の venue (空)」で上書きして
    /// 選択が消える。復元は 1 度きりにする (IdolFilterSheet の didRestore と同じ対策)。
    @State private var didRestore = false

    var body: some View {
        NavigationStack {
            List {
                ImasListSection("会場", footer: "その会場で公演があったライブに絞ります") {
                    NavigationLink {
                        VenuePickerView(directory: venueDirectory, selected: $localVenue)
                    } label: {
                        ImasNavRow(title: "会場", value: selectedVenueLabel, showsChevron: false)
                    }
                }

                BrandFilterSection(brands: brands, selectedBrandIds: $localBrandIds)

                ImasListSection("種別", footer: localExcluded.isEmpty
                                ? "全て表示中"
                                : "除外: \(localExcluded.map(\.displayLabel).sorted().joined(separator: " / "))") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 88), spacing: DS.sp3)], spacing: DS.sp3) {
                        ForEach(EventKind.allCases, id: \.rawValue) { kind in
                            EventKindChip(
                                kind: kind,
                                isOn: !localExcluded.contains(kind)
                            ) {
                                if localExcluded.contains(kind) {
                                    localExcluded.remove(kind)
                                } else {
                                    localExcluded.insert(kind)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, DS.Space.rowH)
                    .padding(.vertical, DS.Space.gap)
                }

                ImasListSection("参加状態") {
                    ImasSegmented(options: ["all", "attended", "not_attended"], selection: $localAttendance) {
                        switch $0 {
                        case "attended": "参加済み"
                        case "not_attended": "未参加"
                        default: "すべて"
                        }
                    }
                    .padding(.horizontal, DS.Space.rowH)
                    .padding(.vertical, DS.Space.gap)
                }

                ImasListSection("マイマーク") {
                    ImasToggleRow(title: "お気に入りのみ", systemImage: "star.fill", isOn: $localFavorite)
                    ImasToggleRow(title: "メモがあるイベントのみ", systemImage: "note.text", isOn: $localNote)
                }

                ImasListSection("表示設定") {
                    ImasToggleRow(title: "セトリ情報がないイベントも表示", isOn: $localShowEmpty)
                }
            }
            .imasFilterSheetChrome()
            .toolbar {
                filterSheetToolbar(
                    analyticsPrefix: "event_filter",
                    canReset: hasActiveFilters,
                    onReset: reset,
                    onApply: apply
                )
            }
            .task {
                do {
                    brands = try await AppContainer.shared.brandReading.brands()
                } catch {
                    Logger.database.error("load_failed brands (FilterSheet/event): \(error.localizedDescription)")
                }
                venueDirectory = (try? await AppContainer.shared.showReading.venueDirectory()) ?? .empty
                guard !didRestore else { return }
                localVenue = venue.isEmpty ? nil : venue
                localBrandIds = selectedBrandIds
                localExcluded = Set(excludedKindsRaw.split(separator: ",")
                    .compactMap { EventKind(rawValue: String($0)) })
                localShowEmpty = showEmptyEvents
                localAttendance = attendanceFilter
                localFavorite = requireFavorite
                localNote = requireNote
                didRestore = true
            }
            .trackScreen("event_filter_sheet")
        }
    }

    /// 選択中の会場ラベル。ID から現行名 + 都道府県を引く。
    private var selectedVenueLabel: String {
        guard let localVenue, let v = venueDirectory.venue(id: localVenue) else { return "選択なし" }
        return v.displayNameWithArea
    }

    private var hasActiveFilters: Bool {
        localVenue != nil
            || !localBrandIds.isEmpty || !localExcluded.isEmpty || localShowEmpty
            || localAttendance != "all" || localFavorite || localNote
    }

    private func reset() {
        localVenue = nil
        localBrandIds = []
        localExcluded = []
        localShowEmpty = false
        localAttendance = "all"
        localFavorite = false
        localNote = false
    }

    private func apply() {
        venue = localVenue ?? ""
        selectedBrandIds = localBrandIds
        excludedKindsRaw = localExcluded.map(\.rawValue).sorted().joined(separator: ",")
        showEmptyEvents = localShowEmpty
        attendanceFilter = localAttendance
        requireFavorite = localFavorite
        requireNote = localNote
        dismiss()
    }
}

/// 種別 (EventKind) の on/off chip。
struct EventKindChip: View {
    let kind: EventKind
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        ImasFilterChip(
            text: kind.displayLabel,
            systemImage: kind.iconName,
            isSelected: isOn,
            fillsWidth: true,
            action: action
        )
        .accessibilityLabel("\(kind.displayLabel) \(isOn ? "表示" : "除外")")
    }
}

// MARK: - Idol Filter Sheet

struct IdolFilterSheet: View {
    @Environment(AppDatabase.self) private var database
    @Environment(\.dismiss) private var dismiss

    @Binding var sortOrder: IdolSortOrder
    /// nil = sortOrder の既定方向、true=昇順、false=降順。
    @Binding var sortAscending: Bool?
    @Binding var selectedBrandIds: Set<String>
    @Binding var selectedAttribute: String?
    @Binding var selectedSubAttribute: String?
    @Binding var displayMode: IdolDisplayMode
    @Binding var showCV: Bool
    @Binding var requireMyPick: Bool
    @Binding var requireFavorite: Bool
    @Binding var requireNote: Bool

    @State private var brands: [Brand] = []
    @State private var localSortOrder: IdolSortOrder = .official
    @State private var localSortAscending: Bool?
    @State private var localBrandIds: Set<String> = []
    @State private var localAttribute: String?
    @State private var localSubAttribute: String?
    @State private var localDisplayMode: IdolDisplayMode = .idolName
    @State private var localShowCV: Bool = false
    @State private var localMyPick: Bool = false
    @State private var localFavorite: Bool = false
    @State private var localNote: Bool = false
    /// `.task` での初期値復元が完了するまでは true。復元中の localBrandIds 代入で
    /// onChange(of: localBrandIds) が誤発火し、復元直後の localAttribute を
    /// リセットしてしまうのを防ぐためのガード。
    @State private var didRestore = false

    /// 属性チップは「単一ブランドが選択されている」場合のみ表示。
    /// 0 件 or 複数ブランドではブランド共通のサブ属性が無いので空。
    /// 選択肢と表示名は共有コアが持つ (`idolAttributeOptions`)。
    private var attributesForBrand: [IdolAttributeOption] {
        guard localBrandIds.count == 1, let bid = localBrandIds.first else { return [] }
        return idolAttributeOptions(brandId: bid)
    }

    /// 選んだ属性をさらに分けたサブ属性 (ミリシタ BATTLE OF THEATER)。属性が未選択なら空。
    private var subAttributesForAttribute: [IdolAttributeOption] {
        guard let attribute = localAttribute else { return [] }
        return idolSubAttributeOptions(attribute: attribute)
    }

    var body: some View {
        NavigationStack {
            List {
                ImasListSection("表示形式") {
                    ImasSegmented(options: IdolDisplayMode.allCases, selection: $localDisplayMode) { $0.displayName }
                        .padding(.horizontal, DS.Space.rowH)
                        .padding(.vertical, DS.Space.gap)

                    // アイドル名表示のとき、CV 名を別行で併記するか。CV 名表示中は CV がタイトルなので無効。
                    ImasToggleRow(title: "CV名を併記", isOn: $localShowCV)
                        .disabled(localDisplayMode == .cvName)
                }

                ImasListSection("並び順", footer: localSortOrder.keepsBrandGrouping
                                ? nil : "ブランドの区切りを外して通しで並べます") {
                    ImasMenuRow(title: "並び順", options: IdolSortOrder.allCases, selection: $localSortOrder) {
                        $0.displayName
                    }
                    sortDirectionRow
                }

                BrandFilterSection(brands: brands, selectedBrandIds: $localBrandIds)
                    .onChange(of: localBrandIds) { _, _ in
                        // ブランド変更時は属性絞り込みリセット。
                        // ただし .task による初期値復元中はスキップ (復元した
                        // localAttribute を巻き添えで消してしまうため)。
                        guard didRestore else { return }
                        localAttribute = nil
                        localSubAttribute = nil
                    }

                if !attributesForBrand.isEmpty {
                    ImasListSection("属性") {
                        ImasChipRow {
                            attributeChip(value: nil, label: "全て")
                            ForEach(attributesForBrand, id: \.value) { item in
                                attributeChip(value: item.value, label: item.label)
                            }
                        }
                        // 属性を選ぶと、その属性を 2 つに分けたサブ属性で更に絞れる。
                        if !subAttributesForAttribute.isEmpty {
                            ImasChipRow {
                                subAttributeChip(value: nil, label: "全て")
                                ForEach(subAttributesForAttribute, id: \.value) { item in
                                    subAttributeChip(value: item.value, label: item.label)
                                }
                            }
                        }
                    }
                }

                ImasListSection("マイマーク") {
                    ImasToggleRow(title: "担当のみ", systemImage: "heart.fill", isOn: $localMyPick)
                    ImasToggleRow(title: "お気に入りのみ", systemImage: "star.fill", isOn: $localFavorite)
                    ImasToggleRow(title: "メモがあるアイドルのみ", systemImage: "note.text", isOn: $localNote)
                }
            }
            .imasFilterSheetChrome()
            .toolbar {
                filterSheetToolbar(
                    analyticsPrefix: "idol_filter",
                    canReset: hasActiveFilters,
                    onReset: reset,
                    onApply: apply
                )
            }
            .task {
                do {
                    brands = try await AppContainer.shared.brandReading.brands()
                } catch {
                    Logger.database.error("load_failed brands (FilterSheet/idol): \(error.localizedDescription)")
                }
                localSortOrder = sortOrder
                localSortAscending = sortAscending
                localBrandIds = selectedBrandIds
                localAttribute = selectedAttribute
                localSubAttribute = selectedSubAttribute
                localDisplayMode = displayMode
                localShowCV = showCV
                localMyPick = requireMyPick
                localFavorite = requireFavorite
                localNote = requireNote
                didRestore = true
            }
            .trackScreen("idol_filter_sheet")
        }
    }

    /// 並び順の方向 (昇順・降順)。軸ごとに文言が違う (「高い順」「低い順」等) ので
    /// 軸の既定文言をそのままセグメントのラベルに使う。
    private var sortDirectionRow: some View {
        HStack {
            Text("方向").imasText(.rowLabel)
            Spacer(minLength: DS.Space.gap)
            ImasSegmented(options: [true, false], selection: Binding(
                get: { localSortAscending ?? localSortOrder.defaultAscending },
                set: { localSortAscending = $0 }
            )) { $0 ? localSortOrder.ascendingLabel : localSortOrder.descendingLabel }
        }
        .padding(.horizontal, DS.Space.rowH)
        .padding(.vertical, DS.Space.rowVCompact)
        .frame(minHeight: DS.Size.touch)
    }

    private var hasActiveFilters: Bool {
        localSortOrder != .official || localSortAscending != nil
            || !localBrandIds.isEmpty || localAttribute != nil || localSubAttribute != nil || localDisplayMode != .idolName
            || localShowCV || localMyPick || localFavorite || localNote
    }

    private func reset() {
        localSortOrder = .official
        localSortAscending = nil
        localBrandIds = []
        localAttribute = nil
        localSubAttribute = nil
        localDisplayMode = .idolName
        localShowCV = false
        localMyPick = false
        localFavorite = false
        localNote = false
    }

    private func apply() {
        sortOrder = localSortOrder
        sortAscending = localSortAscending
        selectedBrandIds = localBrandIds
        selectedAttribute = localAttribute
        selectedSubAttribute = localSubAttribute
        displayMode = localDisplayMode
        showCV = localShowCV
        requireMyPick = localMyPick
        requireFavorite = localFavorite
        requireNote = localNote
        dismiss()
    }

    private func attributeChip(value: String?, label: String) -> some View {
        ImasFilterChip(text: label, isSelected: localAttribute == value) {
            // 属性を変えたらサブ属性は外す (別の属性のサブ属性は選べない)。
            if localAttribute != value { localSubAttribute = nil }
            localAttribute = value
        }
    }

    private func subAttributeChip(value: String?, label: String) -> some View {
        ImasFilterChip(text: label, isSelected: localSubAttribute == value) {
            localSubAttribute = value
        }
    }
}

// MARK: - Tag Filter Sheet

struct TagFilterSheet: View {
    @Environment(\.dismiss) private var dismiss

    let categories: [(value: String, label: String)]
    let sortOptions: [(value: String, label: String)]

    @Binding var selectedCategory: String
    @Binding var selectedSort: String

    @State private var localCategory: String = ""
    @State private var localSort: String = "popular"

    var activeFilterCount: Int {
        (selectedCategory.isEmpty ? 0 : 1)
    }

    var body: some View {
        NavigationStack {
            List {
                ImasListSection("カテゴリ") {
                    ImasChipRow {
                        ForEach(categories, id: \.value) { cat in
                            categoryChip(value: cat.value, label: cat.label)
                        }
                    }
                }

                ImasListSection("並び順") {
                    ImasSegmented(options: sortOptions.map(\.value), selection: $localSort) { value in
                        sortOptions.first { $0.value == value }?.label ?? value
                    }
                    .padding(.horizontal, DS.Space.rowH)
                    .padding(.vertical, DS.Space.gap)
                }
            }
            .imasFilterSheetChrome()
            .toolbar {
                filterSheetToolbar(
                    analyticsPrefix: "tag_filter",
                    canReset: hasActiveFilters,
                    onReset: reset,
                    onApply: apply
                )
            }
            .onAppear {
                localCategory = selectedCategory
                localSort = selectedSort
            }
            .trackScreen("tag_filter_sheet")
        }
    }

    private var hasActiveFilters: Bool {
        !localCategory.isEmpty || localSort != "popular"
    }

    private func reset() {
        localCategory = ""
        localSort = "popular"
    }

    private func apply() {
        selectedCategory = localCategory
        selectedSort = localSort
        dismiss()
    }

    private func categoryChip(value: String, label: String) -> some View {
        ImasFilterChip(text: label, isSelected: localCategory == value) {
            localCategory = value
        }
    }
}

// MARK: - Filter Badge Button

/// ナビバーのフィルタアイコン。効いている絞り込みがあれば記号を塗り、数の札を付ける。
struct FilterBarButton: View {
    let activeCount: Int
    let action: () -> Void

    var body: some View {
        ImasToolbarButton(
            systemImage: activeCount > 0 ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle",
            label: "絞り込み",
            badge: activeCount,
            action: action
        )
    }
}
