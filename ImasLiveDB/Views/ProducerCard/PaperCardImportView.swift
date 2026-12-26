import PhotosUI
import SwiftUI

/// 紙の名刺を取り込む。表と裏を撮り (名刺の形に切り抜かれる)、刷られた QR を読む。
/// 写真ライブラリから選んだ写真も、名刺の四隅を見つけて真上から撮ったように平らにして切り抜く
/// (`PaperCardRectifier`)。四隅は指で直せる。見つからなければ写真のまま。
///
/// - アプリの名刺の QR が刷られていれば、その名刺をそのまま入れる (写真も添える)。
/// - X などのリンクの QR なら、名刺のリンクにする。
/// - 文字は読まない (名前は自分で入れる方が速くて確実)。担当は既存のアイドル選択で付ける。
///
/// 紙の名刺もコアで P名刺の形 (`producerCardPayload`) にして、同じ名刺入れに入れる。
/// 写真は端末の中だけ。
struct PaperCardImportView: View {
    @Environment(AppDatabase.self) private var database
    @Environment(\.dismiss) private var dismiss

    @State private var photos: [UIImage] = []
    /// 写真ライブラリから選んだ写真の元と四隅 (書類カメラで撮ったものは nil)。`photos` と同じ並び。
    @State private var sources: [PaperPhotoSource?] = []
    @State private var adjusting: CornerDraft?
    @State private var photoPicks: [PhotosPickerItem] = []
    @State private var showingCamera = false
    @State private var isReading = false

    /// 刷られていたアプリの名刺。
    @State private var appCard: (payload: String, card: ProducerCard)?
    @State private var links: [CardLink] = []
    @State private var otherCodes: [String] = []

    @State private var name = ""
    @State private var oshiIds: [String] = []
    @State private var oshiIdols: [Idol] = []
    @State private var brands: [String: Brand] = [:]
    @State private var pickingOshi = false

    @State private var show: ProducerCardShowInfo?
    @State private var showOptions: [LedgerShowOption] = []
    @State private var pickingShow = false
    @State private var memo = ""

    @State private var isSaving = false
    @State private var error: String?

    private let limits = producerCardLimits()

    var body: some View {
        NavigationStack {
            ImasFormPage {
                photoCard
                if !photos.isEmpty {
                    foundCard
                    if appCard == nil { manualCard }
                    ImasFormCard {
                        ImasFormLink(label: String(localized: L10n.ProducerCard.receivedShow), imprint: "SHOW", systemImage: "ticket",
                                     value: show?.label, placeholder: String(localized: L10n.ProducerCard.receivedShowNone)) { pickingShow = true }
                        ImasFormTextArea(label: String(localized: L10n.ProducerCard.memo), text: $memo, prompt: String(localized: L10n.ProducerCard.paperMemoPrompt))
                    }
                }
                ImasNote(String(localized: L10n.ProducerCard.paperNote))
            }
            .navigationTitle(String(localized: L10n.ProducerCard.paper))
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.edit(canSave: canSave, onCancel: { dismiss() }, onSave: { Task { await save() } }))
            .imasSavingOverlay(isSaving || isReading, label: isReading ? String(localized: L10n.ProducerCard.paperReading) : String(localized: L10n.Common.statusSaving))
            .imasErrorAlert(String(localized: L10n.ProducerCard.caseSaveFailed), message: $error)
            .fullScreenCover(isPresented: $showingCamera) {
                PaperCardCamera(onFinish: { images in
                    showingCamera = false
                    sources = images.map { _ in nil }
                    Task { await accept(images) }
                }, onCancel: { showingCamera = false })
                .ignoresSafeArea()
            }
            .sheet(isPresented: $pickingOshi) {
                IdolPickerView(title: String(localized: L10n.ProducerCard.oshi), mode: .multi, selected: Set(oshiIds)) { picked in
                    // 選んだ順は持てないので、前からいた人を先に、増えた人を後ろに足す。
                    let kept = oshiIds.filter(picked.contains)
                    let added = picked.subtracting(kept).sorted()
                    oshiIds = Array((kept + added).prefix(Int(limits.maxOshi)))
                    Task { await loadOshi() }
                }
                .environment(database)
            }
            .sheet(isPresented: $pickingShow) {
                LedgerShowPicker(options: showOptions) { option in
                    show = option.map { ProducerCardShowInfo(id: $0.id, eventId: $0.eventId, date: $0.date,
                                                             label: $0.label, venue: nil) }
                    pickingShow = false
                }
            }
            .onChange(of: photoPicks) { _, picks in
                Task { await loadPicks(picks) }
            }
            .sheet(item: $adjusting) { draft in
                PaperCardCornerSheet(image: draft.source.original,
                                     corners: draft.source.corners ?? PaperCardRectifier.defaultCorners) { corners in
                    Task { await applyCorners(index: draft.index, corners: corners) }
                }
            }
            .task { await loadDefaults() }
        }
    }

    // MARK: - 写真

    private var photoCard: some View {
        ImasFormCard {
            ImasFormField(label: String(localized: L10n.ProducerCard.paperSides), imprint: "PHOTO") {
                VStack(alignment: .leading, spacing: DS.Space.gapLoose) {
                    if !photos.isEmpty {
                        HStack(alignment: .top, spacing: DS.Space.gap) {
                            ForEach(Array(photos.enumerated()), id: \.offset) { index, image in
                                VStack(alignment: .leading, spacing: DS.Space.gapTight) {
                                    ImasCard(style: .inset, padding: 0) {
                                        Image(uiImage: image).resizable().scaledToFit()
                                    }
                                    .accessibilityLabel(index == 0 ? String(localized: L10n.ProducerCard.paperFrontA11y) : String(localized: L10n.ProducerCard.paperBackA11y))
                                    if let source = source(at: index) {
                                        Button {
                                            adjusting = CornerDraft(index: index, source: source)
                                        } label: {
                                            Label(String(localized: L10n.ProducerCard.cornersTitle), systemImage: "crop")
                                                .imasText(.rowLabel, color: DS.ink)
                                        }
                                        .buttonStyle(.plain)
                                        if source.corners == nil {
                                            Text(String(localized: L10n.ProducerCard.paperNoCorners)).imasText(.note)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    if PaperCardCamera.isAvailable {
                        Button { showingCamera = true } label: {
                            Label(photos.isEmpty ? String(localized: L10n.ProducerCard.paperShoot) : String(localized: L10n.ProducerCard.paperReshoot), systemImage: "camera")
                                .imasText(.rowLabel, color: DS.ink)
                        }
                        .buttonStyle(.plain)
                    }
                    PhotosPicker(selection: $photoPicks, maxSelectionCount: 2, matching: .images) {
                        PaperCardPickLabel()
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - 読み取れたもの

    private var foundCard: some View {
        ImasFormCard {
            ImasFormField(label: String(localized: L10n.ProducerCard.paperFound), imprint: "FOUND") {
                VStack(alignment: .leading, spacing: DS.Space.gapTight) {
                    if let appCard {
                        Text(String(localized: L10n.ProducerCard.paperFoundCard(name: appCard.card.name))).imasText(.value)
                    }
                    ForEach(links, id: \.self) { link in
                        let view = cardLinkView(link: link)
                        Text("\(view.label) \(view.display)").imasText(.value)
                    }
                    ForEach(otherCodes, id: \.self) { text in
                        Text(text).imasText(.note).lineLimit(2)
                    }
                    if appCard == nil, links.isEmpty, otherCodes.isEmpty {
                        Text(String(localized: L10n.ProducerCard.paperNoQr)).imasText(.note)
                    }
                }
            }
        }
    }

    // MARK: - 手で入れる (アプリの名刺でないとき)

    private var manualCard: some View {
        ImasFormCard {
            ImasFormTextField(label: String(localized: L10n.ProducerCard.name), imprint: "NAME", text: $name, prompt: String(localized: L10n.ProducerCard.paperNamePrompt),
                              error: name.count > Int(limits.maxNameChars) ? String(localized: L10n.ProducerCard.nameTooLong(max: Int(limits.maxNameChars))) : nil)
            ImasFormField(label: String(localized: L10n.ProducerCard.oshi), imprint: "OSHI") {
                VStack(alignment: .leading, spacing: DS.Space.gap) {
                    ForEach(oshiIdols) { idol in
                        HStack(spacing: DS.Space.gap) {
                            ImasAvatar(label: idol.shortName, seed: idol.color, brand: brands[idol.brandId]?.color,
                                       size: 26, isPick: true)
                            Text(idol.name).imasText(.rowTitle)
                        }
                    }
                    Button { pickingOshi = true } label: {
                        Label(oshiIdols.isEmpty ? String(localized: L10n.ProducerCard.paperAddOshi) : String(localized: L10n.ProducerCard.paperChangeOshi), systemImage: "plus")
                            .imasText(.rowLabel, color: DS.ink)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - 読み書き

    private var canSave: Bool {
        guard !photos.isEmpty, !isSaving else { return false }
        if appCard != nil { return true }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmed.isEmpty && trimmed.count <= Int(limits.maxNameChars)
    }

    private func loadDefaults() async {
        showOptions = (try? await AppContainer.shared.ledgerReading.attendedShowOptions()) ?? []
        if let record = try? await ProducerCardAssembler.loadMyRecord(),
           let candidate = ProducerCardInbox.exchangeShowCandidates(record: record).first,
           let option = showOptions.first(where: { $0.id == candidate }) {
            show = ProducerCardShowInfo(id: option.id, eventId: option.eventId, date: option.date,
                                        label: option.label, venue: nil)
        }
        if let all = try? await AppContainer.shared.brandReading.brands() {
            brands = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        }
    }

    /// 写真ライブラリから選んだ写真。名刺の四隅を見つけて平らにしてから読む。
    private func loadPicks(_ picks: [PhotosPickerItem]) async {
        guard !picks.isEmpty else { return }
        isReading = true
        var images: [UIImage] = []
        var found: [PaperPhotoSource?] = []
        for pick in picks.prefix(2) {
            if let data = try? await pick.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                let result = await PaperCardRectifier.rectify(image)
                images.append(result.image)
                found.append(PaperPhotoSource(original: result.original, corners: result.corners))
            }
        }
        isReading = false
        photoPicks = []
        guard !images.isEmpty else { return }
        sources = found
        await accept(images)
    }

    private func source(at index: Int) -> PaperPhotoSource? {
        sources.indices.contains(index) ? sources[index] : nil
    }

    /// 四隅を直した。平らにし直して、QR を読み直す。
    private func applyCorners(index: Int, corners: [CGPoint]) async {
        guard let source = source(at: index), photos.indices.contains(index) else { return }
        var images = photos
        images[index] = PaperCardRectifier.correct(source.original, corners: corners) ?? source.original
        sources[index] = PaperPhotoSource(original: source.original, corners: corners)
        await accept(images)
    }

    /// 撮った写真から QR を拾い、名刺 / リンク / それ以外に分ける (分け方はコア)。
    private func accept(_ images: [UIImage]) async {
        guard !images.isEmpty else { return }
        photos = Array(images.prefix(2))
        isReading = true
        let codes = await PaperCardCodeReader.codes(in: photos)
        isReading = false
        appCard = nil
        links = []
        otherCodes = []
        for code in codes {
            switch classifyScannedCode(text: code) {
            case .card(let card, let payload):
                if appCard == nil { appCard = (payload, card) }
            case .link(let url, let link):
                if let link, !links.contains(link), links.count < Int(limits.maxLinks) {
                    links.append(link)
                } else if link == nil {
                    otherCodes.append(url)
                }
            case .text(let text):
                otherCodes.append(text)
            }
        }
    }

    private func loadOshi() async {
        let idols = (try? await AppContainer.shared.idolReading.idols(ids: oshiIds)) ?? []
        let byId = Dictionary(idols.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        oshiIdols = oshiIds.compactMap { byId[$0] }
    }

    private func save() async {
        isSaving = true
        defer { isSaving = false }
        let payload: String
        if let appCard {
            payload = appCard.payload
        } else {
            let card = ProducerCard(
                name: name.trimmingCharacters(in: .whitespacesAndNewlines), message: "", sinceYear: nil,
                oshiIdolIds: oshiIds, links: links, showCount: nil, songCount: nil, nextShowId: nil,
                attended: [], attendedTruncated: false, issuedOn: JSTDay.today())
            payload = producerCardPayload(card: card)
        }
        do {
            // QR の無い紙の名刺は名前だけで中身を作るので、同じ名前の別人と重ねない (常に新しく足す)。
            var saved = try await ProducerCardInbox.store(payload: payload, images: [], source: .paper, via: .paper, show: show,
                                                          dedupe: appCard != nil)
            let trimmed = memo.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty, saved.memo == nil {
                saved.memo = trimmed
                try await ProducerCardInbox.update(saved)
            }
            for (image, side) in zip(photos, ProducerCardFiles.Side.allCases) {
                try ProducerCardFiles.savePhoto(image, cardId: saved.id, side: side)
            }
            NotificationCenter.default.post(name: .producerCardsChanged, object: nil)
            AppAnalytics.tap("producer_card.paper_import")
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}

/// 写真ライブラリから選んだ写真の元と見つけた四隅。
struct PaperPhotoSource {
    let original: UIImage
    let corners: [CGPoint]?
}

/// 四隅を直すシートに渡すもの。
private struct CornerDraft: Identifiable {
    let id = UUID()
    let index: Int
    let source: PaperPhotoSource
}

/// 紙の名刺の四隅を指で直すシート。✓ で平らにし直す。
struct PaperCardCornerSheet: View {
    @Environment(\.dismiss) private var dismiss

    let image: UIImage
    let onDone: ([CGPoint]) -> Void
    @State private var corners: [CGPoint]

    init(image: UIImage, corners: [CGPoint], onDone: @escaping ([CGPoint]) -> Void) {
        self.image = image
        self.onDone = onDone
        _corners = State(initialValue: corners)
    }

    var body: some View {
        NavigationStack {
            ImasFormPage {
                ImasCornerAdjuster(image: image, corners: $corners)
                ImasNote(String(localized: L10n.ProducerCard.cornersNote))
            }
            .navigationTitle(String(localized: L10n.ProducerCard.cornersTitle))
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.edit(onCancel: { dismiss() }, onSave: {
                onDone(corners)
                dismiss()
            }))
        }
    }
}

/// 写真から選ぶボタンの文言 (PhotosPicker の label は MainActor の外で組まれるので View に包む)。
private struct PaperCardPickLabel: View {
    var body: some View {
        Label(String(localized: L10n.ProducerCard.paperPickPhoto), systemImage: "photo.on.rectangle")
            .imasText(.rowLabel, color: DS.ink)
    }
}
