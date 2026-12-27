import SwiftUI

/// SNS に貼る P名刺の画像: 自分の P名刺と記録を、P履歴書の様式の 1 枚絵にする (P名刺の 3 つ目の出し方)。
///
/// 開くとすぐできあがりの見本が上に固定で見え、そのまま書き出せる (簡単に作れる)。こだわるなら大きさ (4:5 / 9:16)、
/// 載せる項目の付け外し (見出しごと)、好きな曲と思い出の公演を自分で選べる。
/// 中身はすべて P名刺とアプリの記録から入る: 名前・P歴・写真・リンク・自分の QR・好きな曲は P名刺
/// (直すのは P名刺の編集)、担当ブランドの丸はアプリ全体の設定 (`BrandRoleStore`)、参加した公演・回収は記録。
/// 名刺 (交換するもの) に載せない記録の数も、ここ (見せるもの) には載る。
/// 選んだものはその場で自分の名刺の行に保存する。欄の一覧と値・付け外しはコア
/// (`profileAutoFieldRows` / `profileToggleField`、組みは `profileSheetLayout`)。
struct ProducerCardImageView: View {
    @State private var card: MyProducerCard?
    @State private var materials = ProfileSheetMaterials.empty
    @State private var loaded = false
    @State private var showingBrandSetup = false
    @State private var saveError: String?
    @State private var exportError: String?
    @State private var pendingSave: Task<Void, Never>?
    @State private var saveGeneration = 0
    /// この画面で好きな曲を選び直したか (選び直していなければ、保存のときに P名刺の編集で選んだ最新を使う)。
    @State private var songsTouched = false
    @State private var showingUnitPicker = false

    private let sizes = profileSheetSizes()

    var body: some View {
        Group {
            if !loaded {
                ImasLoadingState()
            } else if let card {
                chooser(card)
            } else {
                ImasPage {
                    ImasCard {
                        ImasEmptyState(
                            systemImage: "person.text.rectangle",
                            title: String(localized: L10n.ProducerCard.mineEmptyTitle),
                            message: String(localized: L10n.ProducerCard.imageEmptyMessage)
                        )
                    }
                }
            }
        }
        .navigationTitle(String(localized: L10n.ProducerCard.imageTitle))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let card {
                ToolbarItem(placement: .topBarTrailing) {
                    ImasToolbarButton(systemImage: "square.and.arrow.up", label: String(localized: L10n.ProducerCard.imageExport)) {
                        export(card.profile)
                    }
                }
            }
        }
        .sheet(isPresented: $showingBrandSetup) {
            BrandRoleSetupSheet()
        }
        .sheet(isPresented: $showingUnitPicker) {
            UnitMultiPickerView(selected: Set(card?.profile.units ?? []), units: materials.units) { ids in
                guard var next = card?.profile else { return }
                // 選んだ順を保つ: 残したものはそのまま、新しく選んだものを後ろに (上限はコアで切る)。
                let kept = next.units.filter { ids.contains($0) }
                let added = materials.units.map(\.id).filter { ids.contains($0) && !kept.contains($0) }
                next.units = profileUnitsNormalize(ids: kept + added)
                materials.record.units = ProfileSheetMaterials.unitInputs(ids: next.units, units: materials.units)
                update(next)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .brandRolesChanged)) { _ in
            materials.record.brandRolesJson = BrandRoleStore.json
        }
        .imasErrorAlert(String(localized: L10n.ProducerCard.imageSaveFailed), message: $saveError)
        .imasErrorAlert(String(localized: L10n.ProducerCard.imageExportFailed), message: $exportError)
        .task {
            guard !loaded else { return }
            await load()
            // 担当ブランドをまだ決めていなければ、はじめて開いたときに 1 度だけ確かめてもらう (画像に丸が付く)。
            if card != nil, BrandRoleStore.shouldPrompt {
                BrandRoleStore.markPrompted()
                showingBrandSetup = true
            }
        }
        .trackScreen("producer_card_image")
    }

    // MARK: - 見本と選ぶもの

    private func chooser(_ card: MyProducerCard) -> some View {
        let sheet = card.profile
        let layout = profileSheetLayout(sheet: sheet, record: materials.record)
        let groups = profileAutoFieldGroups(sheet: sheet, record: materials.record)
        return List {
            ImasListSection(String(localized: L10n.ProducerCard.imageSize)) {
                ImasSegmented(options: sizes.map(\.size), selection: sizeBinding) { size in
                    sizes.first { $0.size == size }.map { "\($0.label) \($0.caption)" } ?? ""
                }
            }
            ForEach(Array(groups.enumerated()), id: \.element.title) { i, group in
                ImasListSection(group.title,
                                footer: i == groups.count - 1
                                    ? String(localized: L10n.ProducerCard.imageFooter)
                                    : nil) {
                    ForEach(group.rows, id: \.key) { row in
                        ImasToggleRow(title: row.label, subtitle: subtitle(row),
                                      isOn: Binding(get: { row.shown }, set: { _ in toggleField(row.field) }))
                        if row.pickable && row.shown {
                            picker(row.field, sheet: sheet)
                        }
                    }
                }
            }
            Section {
                ImasButton(title: String(localized: L10n.ProducerCard.imageExport), systemImage: "square.and.arrow.up", role: .primary, size: .large) {
                    export(sheet)
                }
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
        }
        .imasForm()
        .imasPinnedPreview {
            ShareCardPreview(size: ProfileSheetInk.size(sheet.size)) {
                ProfileSheetCard(layout: layout, materials: materials)
            }
            .accessibilityElement()
            .accessibilityLabel(String(localized: L10n.ProducerCard.imagePreviewA11y(title: layout.title)))
        }
    }

    /// 好きな曲・思い出の公演を自分で選ぶ画面への入口 (付けている欄の下に)。
    @ViewBuilder private func picker(_ field: ProfileAutoField, sheet: ProfileSheet) -> some View {
        switch field {
        case .songs:
            NavigationLink {
                FavoriteSongPickerView(chosen: sheet.songs) { ids in
                    guard var next = card?.profile else { return }
                    next.songs = ids
                    songsTouched = true
                    update(next)
                }
            } label: {
                ImasNavRow(title: String(localized: L10n.ProducerCard.songsPick), systemImage: "music.note.list", iconTone: .neutral,
                           showsChevron: false)
            }
        case .memories:
            NavigationLink {
                MemoryShowPickerView(sheet: sheet, record: materials.record) { next in
                    // 選んだ公演だけを今の選択に移す (ほかの欄はこの画面の最新のまま)。
                    guard var current = card?.profile else { return }
                    current.memories = next.memories
                    update(current)
                }
            } label: {
                ImasNavRow(title: String(localized: L10n.ProducerCard.imagePickShows), systemImage: "ticket", iconTone: .neutral,
                           showsChevron: false)
            }
        case .units:
            Button {
                showingUnitPicker = true
            } label: {
                ImasNavRow(title: String(localized: L10n.ProducerCard.imagePickUnits(max: Int(profileUnitsMax()))), systemImage: "person.3",
                           iconTone: .neutral, showsChevron: false)
            }
            .buttonStyle(.plain)
        default:
            EmptyView()
        }
    }

    /// 行の副題: 中身の出どころ (P名刺・設定) と今の値。
    private func subtitle(_ row: ProfileAutoFieldRow) -> String? {
        let from: String? = switch row.field {
        case .brands: String(localized: L10n.ProducerCard.imageFromSettings)
        default: row.fromCard ? String(localized: L10n.ProducerCard.imageFromCard) : nil
        }
        let parts = [from, row.value.isEmpty ? nil : row.value].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private var sizeBinding: Binding<ProfileSheetSize> {
        Binding(
            get: { (card?.profile ?? profileSheetDefault()).size },
            set: { size in
                guard var sheet = card?.profile else { return }
                sheet.size = size
                update(sheet)
            }
        )
    }

    private func export(_ sheet: ProfileSheet) {
        let layout = profileSheetLayout(sheet: sheet, record: materials.record)
        guard let image = ProfileSheetAssembler.render(layout: layout, materials: materials) else {
            exportError = String(localized: L10n.ProducerCard.imageRetryHint)
            return
        }
        AppAnalytics.tap("producer_card_image.export")
        // 投稿文の候補 (ハッシュタグ) を画像と一緒に渡す (X などで本文に入る)。
        SystemShare.present(items: [ShareCardImageSource(image), profileSheetShareText()])
    }

    // MARK: - 保存

    private func toggleField(_ field: ProfileAutoField) {
        guard let current = card?.profile else { return }
        update(profileToggleField(sheet: current, field: field))
    }

    /// 選んだらその場で保存する。続けて変えても保存は順に 1 本ずつ流し (古い選択が後から書かれないように)、
    /// 失敗したときは最後に変えた分だけ前の選択に戻す。
    private func update(_ sheet: ProfileSheet) {
        guard let previous = card?.profile else { return }
        card?.profile = sheet
        saveGeneration += 1
        let generation = saveGeneration
        let prior = pendingSave
        pendingSave = Task {
            await prior?.value
            do {
                try await persist(sheet)
            } catch {
                guard generation == saveGeneration else { return }
                card?.profile = previous
                saveError = error.localizedDescription
            }
        }
    }

    /// 自分の名刺の行に画像の選択 (大きさ・載せる項目・思い出の公演) を書く。名刺のほかの欄は DB の最新を使い、
    /// 好きな曲もこの画面で選び直していなければ DB の最新 (P名刺の編集で直したもの) を使う
    /// (ここで開いた時の古い選択で戻さない)。
    private func persist(_ sheet: ProfileSheet) async throws {
        guard let card else { return }
        var saved = (try await AppContainer.shared.producerCards.myCard()) ?? card
        var next = sheet
        if !songsTouched { next.songs = saved.profile.songs }
        saved.profile = next
        try await AppContainer.shared.producerCards.saveMyCard(saved)
        NotificationCenter.default.post(name: .myProducerCardChanged, object: nil)
    }

    private func load() async {
        let mine = try? await AppContainer.shared.producerCards.myCard()
        // 材料を読み終えてから名刺を入れる (読み込み中に空の材料で並べない)。
        if let mine {
            materials = await ProfileSheetAssembler.load(card: mine)
        }
        card = mine
        loaded = true
    }
}
