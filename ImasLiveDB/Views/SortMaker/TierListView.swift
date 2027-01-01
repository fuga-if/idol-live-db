import SwiftUI

/// ティアー表の編集画面。
///
/// 動かし方は 2 通り: ①タップで選ぶ → 下のバーで段を押す ②長押しでつかんで段へドラッグ。
/// 片手でも確実に動かせる①を主にして、②は慣れた人向けの近道。
/// 段の中の左右は、札の上に落とす (または選んだまま別の札をタップする) とその左に入る。
/// 1 回動かすたびに端末へ保存する (一覧から何枚でも開き直せる)。
struct TierListView: View {
    let subject: SortMakerSubject

    @State private var store = TierListStore.shared
    @State private var board: TierListBoard
    @State private var items: [String: SortMakerItem] = [:]
    @State private var selectedId: String?
    @State private var detail: DetailDestination?
    @State private var showExport = false
    @State private var showEdit = false
    @State private var confirmReset = false
    @State private var moveFeedback = 0
    /// ドラッグ中、その左に入る札 (段の中の並べ替えの印を出す)。
    @State private var dropBeforeId: String?
    /// 未分類の絞り込み (全曲を入れても探せるように)。
    @State private var unplacedQuery = ""
    /// 未分類の検索用カタログ。照合規則はコア (`text_search_index`)。項目を読み込んだ時に 1 回組む。
    @State private var catalog: TextSearchCatalog?

    init(board: TierListBoard) {
        self.subject = board.subject
        _board = State(initialValue: board)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.sp4) {
                titleHeader
                ImasTierBoard {
                    ForEach(board.tiers) { tier in
                        tierRow(tier)
                    }
                }
                ImasButton(title: String(localized: L10n.Sortmaker.tierEditTiers), systemImage: "slider.horizontal.3", role: .secondary, size: .medium, fillsWidth: true) {
                    showEdit = true
                }
                unplacedSection
                Text(String(localized: L10n.Sortmaker.tierHowTo))
                    .imasText(.meta)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(DS.sp5)
            .padding(.bottom, selectedId == nil ? 0 : 120)
        }
        .background(DS.bg.ignoresSafeArea())
        .scrollContentBackground(.hidden)
        .safeAreaInset(edge: .bottom) {
            if let id = selectedId, let item = items[id] {
                moveBar(item)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.85), value: selectedId)
        .navigationTitle(subject.tierTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    AppAnalytics.tap("tier_list.export")
                    selectedId = nil
                    showExport = true
                } label: {
                    Image(systemName: "square.and.arrow.up")
                }
                .accessibilityLabel(String(localized: L10n.Sortmaker.exportTitle))
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button(String(localized: L10n.Sortmaker.tierEdit), systemImage: "pencil") { showEdit = true }
                    if board.suggested != nil {
                        Button(String(localized: L10n.Sortmaker.tierResetToSort), systemImage: "arrow.counterclockwise") {
                            update {
                                $0.placements = $0.suggested ?? [:]
                                $0.order = nil
                            }
                        }
                    }
                    Button(String(localized: L10n.Sortmaker.tierClear), systemImage: "tray", role: .destructive) { confirmReset = true }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel(String(localized: L10n.Sortmaker.tierMoreA11y))
            }
        }
        .confirmationDialog(String(localized: L10n.Sortmaker.tierClearConfirm), isPresented: $confirmReset, titleVisibility: .visible) {
            Button(String(localized: L10n.Sortmaker.tierClearAction), role: .destructive) {
                update {
                    $0.placements = [:]
                    $0.order = nil
                }
            }
        }
        .sheet(item: $detail) { DetailSheetView(destination: $0) }
        .sheet(isPresented: $showExport) {
            TierListExportSheet(board: board, items: items)
        }
        .sheet(isPresented: $showEdit) {
            TierListEditSheet(board: board) { title, tiers in
                update {
                    $0.title = title
                    $0.tiers = tiers
                    // 消した段にいたものは未分類へ。
                    let ids = Set(tiers.map(\.id))
                    $0.placements = $0.placements.filter { ids.contains($0.value) }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: moveFeedback)
        .task {
            let loaded = await SortMakerCandidates.load(subject, ids: board.itemIds)
            items = Dictionary(loaded.compactMap { $0.map { ($0.id, $0) } }, uniquingKeysWith: { a, _ in a })
            catalog = TextSearchCatalog(fieldsPerItem: board.itemIds.map { id in
                switch items[id] {
                case .song(let s): return [s.title, s.titleKana, s.singerLabel, s.unitName]
                case .idol(let i): return [i.name, i.nameKana, i.aliases]
                case nil: return []
                }
            })
        }
        .trackScreen("tier_list")
    }

    private var titleHeader: some View {
        ImasTierHeader(
            title: board.displayTitle,
            subtitle: String(localized: L10n.Sortmaker.tierSummary(scope: board.scopeLabel, placed: board.placedCount, total: board.itemIds.count))
        ) {
            showEdit = true
        }
        .accessibilityHint(String(localized: L10n.Sortmaker.tierEdit))
    }

    // MARK: - 段

    private func tierRow(_ tier: TierDef) -> some View {
        let ids = board.ids(inTier: tier.id)
        return ImasTierRow(
            label: tier.label,
            seed: tier.colorSeed,
            isTarget: selectedId != nil,
            accessibilityLabel: String(localized: L10n.Sortmaker.tierRowA11y(name: tier.label, count: ids.count))
        ) {
            if let id = selectedId { move(id, to: tier.id) }
        } content: {
            ImasTierItems(ids: ids, layout: .flow, emptyText: selectedId == nil ? nil : String(localized: L10n.Sortmaker.tierDropHere)) { chip($0, inTier: true) }
        }
        .dropDestination(for: String.self) { dropped, _ in
            // 他のアプリから運ばれた文字列は受けない。
            guard let id = dropped.first, board.itemIds.contains(id) else { return false }
            move(id, to: tier.id)
            return true
        }
    }

    /// 未分類のうち、絞り込みに当たるもの (並びは対象の並びのまま)。
    private var visibleUnplacedIds: [String] {
        let unplaced = board.unplacedIds
        let needle = unplacedQuery.trimmingCharacters(in: .whitespaces)
        guard !needle.isEmpty, let catalog else { return unplaced }
        let hits = Set(catalog.filter(board.itemIds, needle: needle))
        return unplaced.filter { hits.contains($0) }
    }

    private var unplacedSection: some View {
        let total = board.unplacedIds.count
        let ids = visibleUnplacedIds
        return VStack(alignment: .leading, spacing: DS.sp3) {
            ImasSectionHeader(String(localized: L10n.Sortmaker.tierUnplaced), count: unplacedQuery.isEmpty ? "\(total)" : "\(ids.count) / \(total)", style: .small)
            if total > 12 {
                ImasNameFilterField(prompt: subject == .song ? String(localized: L10n.Sortmaker.tierFilterSongs) : String(localized: L10n.Sortmaker.tierFilterIdols), text: $unplacedQuery)
            }
            ImasCard(padding: 0) {
                ImasTierItems(ids: ids, layout: .grid,
                              emptyText: total == 0 ? String(localized: L10n.Sortmaker.tierAllPlaced) : (ids.isEmpty ? String(localized: L10n.Sortmaker.tierNoMatch) : nil)) { chip($0, inTier: false) }
                    .frame(maxWidth: .infinity, minHeight: 72, alignment: .topLeading)
            }
            .contentShape(Rectangle())
            .onTapGesture { if let id = selectedId { move(id, to: nil) } }
            .dropDestination(for: String.self) { dropped, _ in
                guard let id = dropped.first, board.itemIds.contains(id) else { return false }
                move(id, to: nil)
                return true
            }
        }
    }

    /// 段の中の札は「この左へ入れる」の落とし先にもなる。未分類の札は対象の並びのままなので受けない
    /// (受け口を付けると未分類の枠へ落とせなくなる)。
    @ViewBuilder
    private func chip(_ id: String, inTier: Bool) -> some View {
        if inTier {
            baseChip(id, inTier: true)
                .dropDestination(for: String.self) { dropped, _ in
                    guard let dragged = dropped.first, board.itemIds.contains(dragged) else { return false }
                    dropBeforeId = nil
                    move(dragged, to: board.placements[id], before: id)
                    return true
                } isTargeted: { targeted in
                    if targeted { dropBeforeId = id } else if dropBeforeId == id { dropBeforeId = nil }
                }
        } else {
            baseChip(id, inTier: false)
        }
    }

    private func baseChip(_ id: String, inTier: Bool) -> some View {
        TierListChip(item: items[id], isSelected: selectedId == id, showsInsertMark: dropBeforeId == id)
            .onTapGesture { tapChip(id) }
            .accessibilityAddTraits(.isButton)
            .accessibilityHint(selectedId == nil || selectedId == id ? String(localized: L10n.Sortmaker.tierSelectA11y)
                               : (inTier ? String(localized: L10n.Sortmaker.tierInsertLeftA11y) : String(localized: L10n.Sortmaker.tierUnplaceA11y)))
            .draggable(id) {
                TierListChip(item: items[id], isSelected: true)
            }
            .contextMenu {
                if let item = items[id] {
                    Button(String(localized: L10n.Sortmaker.tierOpenDetail), systemImage: "info.circle") { detail = item.detail }
                }
            }
    }

    // MARK: - 移すバー

    private func moveBar(_ item: SortMakerItem) -> some View {
        ImasTierMoveBar(
            title: String(localized: L10n.Sortmaker.tierMoveTitle(title: item.title)),
            tiers: board.tiers.map { .init(id: $0.id, label: $0.label, seed: $0.colorSeed) },
            onCancel: { selectedId = nil },
            onMove: { move(item.id, to: $0) },
            onUnplace: { move(item.id, to: nil) }
        )
    }

    /// チップのタップ。何か選んでいて別のチップを押したら、そのチップの段のその左へ移す
    /// (段の中はチップで埋まるので、行の余白を押せと言っても押せない)。
    private func tapChip(_ id: String) {
        if let selected = selectedId, selected != id {
            move(selected, to: board.placements[id], before: id)
        } else {
            selectedId = selectedId == id ? nil : id
        }
    }

    // MARK: - 更新

    private func move(_ id: String, to tierId: String?, before: String? = nil) {
        moveFeedback += 1
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            update { $0.move(id, to: tierId, before: before) }
            selectedId = nil
        }
    }

    private func update(_ change: (inout TierListBoard) -> Void) {
        change(&board)
        board.savedAt = Date()
        store.save(board)
    }
}

/// ティアー表の 1 枚 (ジャケ / アイコン + 名前)。項目のモデルから `ImasTierChip` を組む。
struct TierListChip: View {
    let item: SortMakerItem?
    let isSelected: Bool
    var showsInsertMark = false

    var body: some View {
        ImasTierChip(title: item?.title ?? "", titleLines: item?.titleLines, seed: item?.seed, brand: BrandColors.hex(for: item?.brandId),
                     isSelected: isSelected, showsInsertMark: showsInsertMark,
                     accessibilityTitle: item == nil ? String(localized: L10n.Sortmaker.unknownA11y) : nil) { size in
            switch item {
            case .song(let song):
                ArtworkImageView(url: song.artworkUrl.flatMap(URL.safeHTTP(string:)), size: size,
                                 songTitle: song.title, songId: song.id)
                    .allowsHitTesting(false)
            case .idol(let idol):
                IdolAvatarView(idol: idol, size: size, reservesPickRing: false)
            case nil:
                ImasArtwork(title: "?", size: size)
            }
        }
    }
}

/// 表の名前と段 (名前・色・並び・数) を編集するシート。保存を押すまで表は変わらない。
struct TierListEditSheet: View {
    let board: TierListBoard
    let onSave: (_ title: String?, _ tiers: [TierDef]) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var tiers: [TierDef]

    private let titleMax = Int(tierListTitleMaxChars())
    private let labelMax = Int(tierListTierLabelMaxChars())
    private let minTiers = Int(tierListMinTiers())
    private let maxTiers = Int(tierListMaxTiers())

    init(board: TierListBoard, onSave: @escaping (String?, [TierDef]) -> Void) {
        self.board = board
        self.onSave = onSave
        _title = State(initialValue: board.title ?? "")
        _tiers = State(initialValue: board.tiers)
    }

    private var removedWithItems: Int {
        let kept = Set(tiers.map(\.id))
        return board.placements.values.filter { !kept.contains($0) }.count
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TextField(board.defaultTitle, text: $title)
                        .onChange(of: title) { _, v in if v.count > titleMax { title = String(v.prefix(titleMax)) } }
                } header: {
                    Text(String(localized: L10n.Sortmaker.editName))
                } footer: {
                    Text(String(localized: L10n.Sortmaker.editNameNote(title: board.defaultTitle)))
                }

                Section {
                    ForEach($tiers) { $tier in
                        HStack(spacing: DS.sp3) {
                            Button {
                                tier.colorSeed = tierListCycleColor(current: tier.colorSeed)
                            } label: {
                                ImasTierLabel(label: tier.label.isEmpty ? "?" : tier.label, seed: tier.colorSeed, style: .swatch)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(String(localized: L10n.Sortmaker.editColorA11y))
                            TextField(String(localized: L10n.Sortmaker.editTierName), text: $tier.label)
                                .onChange(of: tier.label) { _, v in
                                    if v.count > labelMax { tier.label = String(v.prefix(labelMax)) }
                                }
                        }
                    }
                    .onMove { tiers.move(fromOffsets: $0, toOffset: $1) }
                    .onDelete { offsets in
                        guard tiers.count - offsets.count >= minTiers else { return }
                        tiers.remove(atOffsets: offsets)
                    }
                    .deleteDisabled(tiers.count <= minTiers)

                    Button {
                        let tier = tierListNewTier(index: UInt32(tiers.count), existingColorSeeds: tiers.map(\.colorSeed))
                        tiers.append(TierDef(label: tier.label, colorSeed: tier.colorSeed))
                    } label: {
                        Label(String(localized: L10n.Sortmaker.editAddTier), systemImage: "plus.circle.fill")
                    }
                    .disabled(tiers.count >= maxTiers)
                } header: {
                    Text(String(localized: L10n.Sortmaker.editTiers(count: tiers.count, max: maxTiers)))
                } footer: {
                    Text(footer)
                }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle(String(localized: L10n.Sortmaker.tierEdit))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(String(localized: L10n.Common.actionCancel)) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: L10n.Sortmaker.editSave)) { save() }.fontWeight(.semibold)
                }
            }
        }
    }

    private var footer: String {
        var text = String(localized: L10n.Sortmaker.editTiersNote(max: labelMax))
        if removedWithItems > 0 {
            text += "\n" + String(localized: L10n.Sortmaker.editRemovedNote(count: removedWithItems))
        }
        return text
    }

    private func save() {
        // 名前の整え方 (空白・改行・上限) はコアの規則。空の段名はその位置の既定名にする。
        let cleaned = tiers.enumerated().map { i, t in
            var t = t
            t.label = tierListNormalizeTierLabel(input: t.label)
                ?? tierListNewTier(index: UInt32(i), existingColorSeeds: []).label
            return t
        }
        onSave(tierListNormalizeTitle(input: title), cleaned)
        dismiss()
    }
}
