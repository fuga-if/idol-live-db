import SwiftUI

/// 好きなSSRを選ぶ。UR がもう一度出たときに、同じガチャの中から 1 つ SSR でもらう。
/// 何回分かあるときは、もらうたびに次の分へ移る。候補はコア (domain::gacha_collection)、もらうのはサーバー。
struct GachaPickView: View {
    @State private var store = GachaStore.shared
    @State private var arts = GachaArtStore.shared
    @State private var kind: GachaItemKind = .song
    @State private var sheet: GachaPickSheet?
    @State private var chosen: GachaEntry?
    @State private var isSending = false
    @Environment(\.dismiss) private var dismiss

    private var pick: GachaPick? { store.picks.first }
    private var kinds: [GachaItemKind] {
        [.song, .idol, .unit, .event].filter { k in sheet?.entries.contains { $0.kind == k } ?? false }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if let pick, let sheet {
                    ImasGachaAgainPlate(art: arts.art(again(pick)), text: String(localized: L10n.Gacha.pickAgain(title: pick.title)))
                        .padding(.horizontal, DS.sp6).padding(.vertical, DS.sp3)
                    ImasGachaKindTabs(options: kinds.map { k in
                        .init(kind: k, label: gachaKindLabel(kind: k), count: "\(sheet.entries.filter { $0.kind == k }.count)")
                    }, selection: $kind)
                    ScrollView {
                        GachaEntryGrid(kind: kind, entries: sheet.entries.filter { $0.kind == kind }, arts: arts,
                                       selectedId: chosen?.kind == kind ? chosen?.id : nil) { chosen = $0 }
                            .padding(.horizontal, DS.sp6).padding(.vertical, DS.sp5)
                    }
                    .id(kind)
                    send(pick, sheet)
                } else {
                    ImasLoadingState().frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .background(DS.bg.ignoresSafeArea())
            .navigationTitle(String(localized: sheet?.rarity == .ur ? L10n.Gacha.pickTitleUr : L10n.Gacha.pickTitle))
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.read(onClose: { dismiss() }))
            .imasErrorAlert(String(localized: L10n.Gacha.errorTitle), message: Binding(get: { store.errorMessage }, set: { store.errorMessage = $0 }))
        }
        .task(id: pick?.id) { await load() }
        .trackScreen("gacha_pick")
    }

    private func send(_ pick: GachaPick, _ sheet: GachaPickSheet) -> some View {
        Button {
            guard let chosen else { return }
            Task { await get(pick, chosen) }
        } label: {
            Text(chosen.map {
                String(localized: sheet.rarity == .ur ? L10n.Gacha.pickGetUr(title: $0.title) : L10n.Gacha.pickGet(title: $0.title))
            } ?? String(localized: sheet.rarity == .ur ? L10n.Gacha.pickTitleUr : L10n.Gacha.pickTitle))
                .lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity)
        }
        .buttonStyle(.imas(.primary))
        .disabled(chosen == nil || isSending)
        .padding(.horizontal, DS.sp6).padding(.vertical, DS.sp4)
        .overlay(alignment: .top) { ImasRowDivider() }
    }

    /// もう一度出た UR の絵。候補には入っていないので、引いたときの名前から作る。
    private func again(_ pick: GachaPick) -> GachaEntry {
        GachaEntry(kind: gachaParseKind(kind: pick.kind) ?? .song, id: pick.itemId, title: pick.title,
                   brandId: pick.brand == gachaSongsId() ? nil : pick.brand, color: nil, artworkUrl: artwork, date: nil, rarity: .ur)
    }

    @State private var artwork: String?

    private func load() async {
        guard let pick else {
            dismiss()
            return
        }
        let app = AppContainer.shared
        await arts.load()
        artwork = pick.kind == "song" ? (try? await app.songReading.song(id: pick.itemId))?.artworkUrl : nil
        sheet = try? await app.gachaReading.pickSheet(brand: pick.brand, titles: store.titleInputs)
        chosen = nil
        if let first = kinds.first, !kinds.contains(kind) { kind = first }
    }

    private func get(_ pick: GachaPick, _ entry: GachaEntry) async {
        guard !isSending else { return }
        isSending = true
        defer { isSending = false }
        AppAnalytics.tap("gacha.pick")
        _ = await store.pick(pick, entry: entry)
    }
}
