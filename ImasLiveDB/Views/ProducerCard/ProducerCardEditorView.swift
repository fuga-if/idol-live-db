import PhotosUI
import SwiftUI

/// 自分の P名刺を作る・直す。書くのは名前・ひとこと・P歴・リンク・名刺のデザイン・名刺の写真・自分の QR・
/// 好きな曲で、担当と記録の数はアプリの記録から入る (載せたくない項目はここで外す)。担当ブランドはアプリ全体の
/// 設定へ行く。好きな曲と担当ブランドは名刺 (QR) には入らず、P名刺の画像 (SNS に貼る画像) に載る。
/// 上に名刺の見本を置き、変えたものはその場で見本に出る。
///
/// デザインは 4 つ (入場証・かしこまった名刺・ポップ・担当を大きく) と「自作の画像」から選ぶだけ (細かい見た目は選ばせない)。
/// 自作の画像は写真から選んだ名刺の画像 (表・任意で裏) を、紙の名刺の取り込みと同じく四隅を見つけて平らにし、
/// 画像の QR があれば自分の QR に入れる。名刺の写真は X のアイコンからも取れる。
///
/// 入力の検査・リンクと QR の URL の正規化・デザインの一覧・X のアイコンの規則はコア
/// (`validateProducerCard` / `normalizeCardLink` / `normalizeCardQrUrl` / `cardDesigns` / `cardXAvatarHandle`)。
struct ProducerCardEditorView: View {
    @Environment(\.dismiss) private var dismiss
    let card: MyProducerCard
    let record: ProducerCardMyRecord?
    let onSave: (MyProducerCard) async throws -> Void

    @State private var name: String
    @State private var message: String
    @State private var sinceYear: Int?
    @State private var links: [EditableLink]
    @State private var hidden: Set<ProducerCardField>
    /// アプリの担当のアイドル (名刺に載せる担当を選ぶ材料。行に写真か判子を出す)。
    @State private var oshiIdols: [String: Idol] = [:]
    /// 名刺に載せる担当の選択 (idol id、載せる順。nil はまだ選んでいない)。
    @State private var oshiChoice: [String]?
    /// 名刺用の担当の画像の書きかけ (担当の id → 見本の一時ファイル。nil はアプリの画像に戻す)。✓ で端末に書く。
    @State private var oshiImageDraft: [String: URL?] = [:]
    /// 名刺用の画像を選んでいる担当。
    @State private var oshiImageTarget: String?
    @State private var oshiImagePick: PhotosPickerItem?
    @State private var showingOshiImagePicker = false
    @State private var oshiImageMenuTarget: Idol?
    /// 表に重ねる素材 (置き方の並び) と、見本に出す画像 (端末の画像か書きかけの一時ファイル)。✓ で端末に書く。
    @State private var stickers: [CardSticker] = ProducerCardFiles.myStickers
    @State private var stickerImages: [String: URL] = Dictionary(
        uniqueKeysWithValues: ProducerCardFiles.myStickers.compactMap { s in ProducerCardFiles.myStickerURL(id: s.id).map { (s.id, $0) } }
    )
    @State private var stickerNewData: [String: Data] = [:]
    @State private var stickerPick: PhotosPickerItem?
    @State private var stickerSource: StickerSource?
    @State private var placingStickers = false
    @State private var brands: [String: Brand] = [:]
    @State private var isSaving = false
    @State private var error: String?
    @State private var confirmDiscard = false

    @State private var design: String
    /// 刷る色 (nil は先頭の担当の色。選べるのはコアの `cardInkChoices`)。
    @State private var ink: CardInk?
    @State private var qrUrl: String
    @State private var qrPick: PhotosPickerItem?
    @State private var qrNotice: String?

    /// 名刺の写真 (切り抜く前) と切り抜き。変えたら ✓ のときに書く。
    @State private var photoSource: UIImage?
    @State private var crop = ImasPortraitCrop()
    /// 名刺の写真の出どころ (X のアイコンは丸く出す。切り方はコアの `cardPhotoShape`)。
    @State private var photoOrigin: CardPhotoSource = .picked
    @State private var photoDirty = false
    @State private var photoPick: PhotosPickerItem?
    @State private var cropping: CropDraft?
    /// 見本に出す切り抜き済みの写真 (✓ の前は一時ファイル)。
    @State private var previewPortrait: URL?
    @State private var directory = ProducerCardDirectory()

    /// 自作の名刺の画像 (平らにした後)。変えた面だけ ✓ のときに書く (nil は外した)。
    @State private var faceImages: [ProducerCardFiles.Side: UIImage] = [:]
    /// 写真から選んだ元と見つけた四隅 (四隅を直すとき用。この編集で選んだ面だけ)。
    @State private var faceSources: [ProducerCardFiles.Side: PaperPhotoSource] = [:]
    /// 見本に出す画像 (保存済みのファイルか、✓ の前の一時ファイル)。
    @State private var facePreview: [ProducerCardFiles.Side: URL] = [:]
    @State private var faceDirty: Set<ProducerCardFiles.Side> = []
    @State private var faceFrontPick: PhotosPickerItem?
    @State private var faceBackPick: PhotosPickerItem?
    @State private var faceCorners: FaceCornerDraft?
    @State private var faceNotice: String?
    @State private var isReadingFace = false

    /// 作り直した名刺 id (✓ で保存する。nil は作り直していない)。
    @State private var renewedCardId: String?
    @State private var confirmRenewCardId = false

    @State private var isFetchingAvatar = false
    @State private var avatarNotice: String?

    /// 好きな曲 (お気に入りから選んだ曲 id、載せる順。nil はまだ選んでいない)。
    @State private var songs: [String]?
    @State private var favorites: [ProfileSongInput] = []
    /// 担当ブランドの設定の要約 (「メイン 765AS / 担当 シャイニーカラーズ」)。
    @State private var brandRoleSummary = ""

    private let limits = producerCardLimits()
    private let kinds = cardLinkKinds()
    private let designs = cardDesigns()

    /// 切り抜きのシートに渡すもの。
    struct CropDraft: Identifiable {
        let id = UUID()
        let image: UIImage
        let crop: ImasPortraitCrop
        let origin: CardPhotoSource
    }

    /// 自作の名刺の画像の四隅を直すシートに渡すもの。
    struct FaceCornerDraft: Identifiable {
        let id = UUID()
        let side: ProducerCardFiles.Side
        let source: PaperPhotoSource
    }

    struct EditableLink: Identifiable, Hashable {
        let id = UUID()
        var kind: CardLinkKind
        var value: String
    }

    /// 持っている名刺を取り込むところから始める (デザインを自作の画像にして、開いたら表の画像を選ぶ)。
    private let importsFace: Bool
    @State private var showingFaceImport = false

    init(card: MyProducerCard, record: ProducerCardMyRecord?, importsFace: Bool = false,
         onSave: @escaping (MyProducerCard) async throws -> Void) {
        self.card = card
        self.record = record
        self.importsFace = importsFace
        self.onSave = onSave
        _name = State(initialValue: card.name)
        _message = State(initialValue: card.message)
        _sinceYear = State(initialValue: card.sinceYear)
        _links = State(initialValue: card.links.map { EditableLink(kind: $0.kind, value: $0.value) })
        _hidden = State(initialValue: card.hidden)
        _design = State(initialValue: cardDesignKey(design: importsFace ? .custom : card.cardDesign))
        _ink = State(initialValue: card.cardInk)
        _qrUrl = State(initialValue: card.qrUrl ?? "")
        _songs = State(initialValue: card.profile.songs)
        _oshiChoice = State(initialValue: card.cardOshiChoice)
    }

    var body: some View {
        NavigationStack {
          ScrollViewReader { proxy in
            ImasFormPage {
                ImasFormCard {
                    ImasFormTextField(label: "名前", imprint: "NAME", text: $name, prompt: "ふがP",
                                      error: name.count > Int(limits.maxNameChars) ? "\(limits.maxNameChars)文字までです" : nil,
                                      isTitle: true)
                    ImasFormTextArea(label: "ひとこと", imprint: "MESSAGE", systemImage: nil, text: $message,
                                     prompt: "現地派・ライブ皆勤目指してます", limit: Int(limits.maxMessageChars))
                    ImasFormField(label: "P歴の始まり", imprint: "SINCE") {
                        Picker("P歴の始まり", selection: $sinceYear) {
                            Text("載せない").tag(Int?.none)
                            ForEach(Self.years, id: \.self) { year in
                                Text(verbatim: "\(year)年").tag(Int?.some(year))
                            }
                        }
                        .pickerStyle(.menu)
                        .tint(DS.ink)
                    }
                }

                designCard.id("look")
                titleCard
                photoCard
                oshiCard.id("oshi")
                linksCard.id("links")
                qrCard.id("qr")
                recordCard
                imageCard.id("image")

                if let error {
                    Text(error).imasText(.note, color: DS.danger)
                } else if validation == .tooLong {
                    Text(producerCardInputErrorMessage(error: .tooLong)).imasText(.note, color: DS.danger)
                }
                if producerCardEmbedsCardId() {
                    cardIdCard
                    ImasNote("名刺には同じ人と分かる名刺 id が入るので、古い版のアプリでは読めません (相手にアプリを最新にしてもらうと読めます)。")
                } else if design != designs[0].key || ink != nil || !qrUrl.trimmingCharacters(in: .whitespaces).isEmpty {
                    ImasNote("デザインや自分の QR を載せた名刺は、古い版のアプリでは読めません (相手にアプリを最新にしてもらうと読めます)。")
                }
                ImasNote("名刺の中身は QR に全部入ります。サーバには何も置かないので、圏外の会場でも交換できます。後から名刺を直したら、もう一度交換すると相手の名刺入れの名刺も新しくなります。")
            }
            #if DEBUG
            .onAppear {
                // シミュレータでの見た目確認 (PRODUCER_CARD_SCROLL=look|oshi|qr|image)。
                if ProcessInfo.processInfo.environment["PRODUCER_CARD_PLACE"] == "1" {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1) { placingStickers = true }
                }
                if let target = ProcessInfo.processInfo.environment["PRODUCER_CARD_SCROLL"] {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1) { proxy.scrollTo(target, anchor: .top) }
                }
            }
            #endif
            .imasPinnedPreview { preview }
            .navigationTitle(card.name.isEmpty ? "P名刺を作る" : "P名刺を編集")
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.edit(canSave: canSave, onCancel: cancel, onSave: { Task { await save() } }))
            .imasSavingOverlay(isSaving || isReadingFace, label: isReadingFace ? "画像を整えています" : "保存中")
            .imasDiscardConfirmation(isPresented: $confirmDiscard) { dismiss() }
            .imasConfirmDestructive("名刺 id を作り直しますか？", isPresented: $confirmRenewCardId, actionTitle: "作り直す",
                                    message: Self.renewCardIdNote) {
                renewedCardId = producerCardNewId(seed: UUID().uuidString)
            }
            .interactiveDismissDisabled(isDirty)
            .sheet(item: $cropping) { draft in
                CardPhotoCropSheet(image: draft.image, crop: draft.crop,
                                   round: cardPhotoShape(source: draft.origin) == .round) { result in
                    Task { await applyCrop(image: draft.image, crop: result, origin: draft.origin) }
                }
            }
            .onChange(of: stickerPick) { _, item in
                guard let item else { return }
                stickerPick = nil
                Task {
                    guard let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) else {
                        error = "画像を読み込めませんでした。"
                        return
                    }
                    stickerSource = StickerSource(image: image)
                }
            }
            .sheet(item: $stickerSource) { source in
                StickerPrepSheet(image: source.image) { png in addSticker(png) }
            }
            .fullScreenCover(isPresented: $placingStickers) {
                StickerPlacementView(card: stickerBaseCard, images: stickerImages, stickers: $stickers)
            }
            .photosPicker(isPresented: $showingOshiImagePicker, selection: $oshiImagePick, matching: .images)
            .onChange(of: oshiImagePick) { _, item in
                guard let item, let id = oshiImageTarget else { return }
                oshiImagePick = nil
                Task { await loadOshiImage(item, idolId: id) }
            }
            .confirmationDialog(oshiImageMenuTarget.map { "\($0.name)の名刺用の画像" } ?? "",
                                isPresented: Binding(get: { oshiImageMenuTarget != nil },
                                                     set: { if !$0 { oshiImageMenuTarget = nil } }),
                                titleVisibility: .visible, presenting: oshiImageMenuTarget) { idol in
                Button("画像を選び直す") { pickOshiImage(idol.id) }
                Button("アプリの担当の画像に戻す", role: .destructive) { oshiImageDraft[idol.id] = .some(nil) }
            }
            .onChange(of: photoPick) { _, item in
                guard let item else { return }
                photoPick = nil
                Task { await loadPhoto(item) }
            }
            .onChange(of: qrPick) { _, item in
                guard let item else { return }
                qrPick = nil
                Task { await readQR(item) }
            }
            .photosPicker(isPresented: $showingFaceImport, selection: $faceFrontPick, matching: .images)
            .onChange(of: faceFrontPick) { _, item in
                guard let item else { return }
                faceFrontPick = nil
                Task { await loadFace(item, side: .front) }
            }
            .onChange(of: faceBackPick) { _, item in
                guard let item else { return }
                faceBackPick = nil
                Task { await loadFace(item, side: .back) }
            }
            .sheet(item: $faceCorners) { draft in
                PaperCardCornerSheet(image: draft.source.original,
                                     corners: draft.source.corners ?? PaperCardRectifier.defaultCorners) { corners in
                    Task { await applyFaceCorners(side: draft.side, source: draft.source, corners: corners) }
                }
            }
          }
        }
        .task {
            await loadOshi()
            loadPhoto()
            loadFaces()
            if importsFace && facePreview[.front] == nil { showingFaceImport = true }
            await loadImageMaterials()
        }
        .onReceive(NotificationCenter.default.publisher(for: .brandRolesChanged)) { _ in
            Task { await loadBrandRoles() }
        }
    }

    // MARK: - 見本

    /// 今の入力で組んだ名刺の表 (保存前でもその場で見た目に出す)。名刺は 91:55 の紙 1 枚なので、
    /// 入力で背が変わらない (名刺の下の詳細は出さない・返さない)。
    private var preview: some View {
        var display = previewCard(withStickers: true)
        display.isFlippable = false
        return display
            .accessibilityLabel("名刺の見本")
    }

    /// 今の入力で組んだ名刺。
    private func previewCard(withStickers: Bool) -> ImasProducerCard {
        let rec = record ?? ProducerCardMyRecord(oshiIds: [], attended: [], songCount: 0)
        var sample = draft
        if sample.name.isEmpty { sample.name = "名前" }
        let card = encodeProducerCard(input: ProducerCardAssembler.input(card: sample, record: rec)).card
        let placed = withStickers ? stickers.compactMap { s in stickerImages[s.id].map { (sticker: s, url: $0) } } : []
        return ProducerCardDisplay.view(
            card, directory: directory,
            imageURL: { oshiImageURL($0) },
            portraitURL: previewPortrait,
            portraitSource: photoOrigin,
            face: previewFace,
            stickers: ProducerCardDisplay.stickers(placed),
            onOpenLink: nil, onOpenOshi: nil
        )
    }

    // MARK: - 称号

    /// 付けている称号 (称号ガチャ)。付け外しはガチャのサーバー (PUT /me/title) に置く。
    @ViewBuilder
    private var titleCard: some View {
        if AuthService.shared.isSignedIn {
            ImasFormCard {
                ImasFormField(label: "称号", imprint: "TITLE") {
                    NavigationLink { GachaTitlePickerView() } label: {
                        ImasNavRow(title: GachaStore.shared.worn?.title ?? "付けない",
                                   subtitle: GachaStore.shared.worn.map { "\($0.rarity) · 称号ガチャで当てた称号" }
                                       ?? "称号ガチャで当てた称号を名刺に付けられます",
                                   systemImage: "rosette", subtitleLineLimit: 2)
                    }
                    .buttonStyle(.plain)
                }
            }
            .task { await GachaStore.shared.refresh() }
        }
    }

    // MARK: - デザイン

    private var selectedDesign: CardDesignInfo {
        designs.first { $0.key == design } ?? designs[0]
    }

    private var previewFace: ProducerCardDisplay.Face? {
        facePreview[.front].map { ProducerCardDisplay.Face(front: $0, back: facePreview[.back]) }
    }

    private var designCard: some View {
        // 見本の札も刷る色で (墨なら色なし)。
        let lead: Idol? = switch cardInkNormalize(ink: ink, oshiIdolIds: oshi.map(\.id)) {
        case .sumi: nil
        case let .oshi(idolId): oshi.first { $0.id == idolId } ?? oshi.first
        case nil: oshi.first
        }
        return ImasFormCard {
            ImasFormField(label: "名刺のデザイン", imprint: "DESIGN") {
                ImasCardDesignPicker(
                    options: designs.map { info in
                        .init(id: info.key, label: info.label, look: look(info.design),
                              postScriptName: info.font.postscriptName)
                    },
                    selection: $design,
                    sample: name.trimmingCharacters(in: .whitespacesAndNewlines),
                    seed: lead?.color, brand: lead.flatMap { brands[$0.brandId]?.color }
                )
            }
            if selectedDesign.usesFaceImage {
                faceField
            } else {
                inkField
                stickerField
            }
        }
    }

    /// 素材: 表に重ねる好きな画像 (背景を切り抜いた透過の画像も)。3 枚まで。
    private var stickerField: some View {
        let max = Int(cardStickersMax())
        return ImasFormField(label: "素材", imprint: "STICKER") {
            VStack(alignment: .leading, spacing: DS.Space.gap) {
                if !stickers.isEmpty {
                    HStack(spacing: DS.Space.gap) {
                        ForEach(stickers, id: \.id) { s in
                            if let url = stickerImages[s.id] { ImasStickerThumb(url: url) }
                        }
                    }
                    Button { placingStickers = true } label: {
                        ImasNavRow(title: "素材を置く", subtitle: "名刺の上で動かす・大きさ・傾き・重なり",
                                   systemImage: "hand.draw")
                    }
                    .buttonStyle(.plain)
                }
                if stickers.count < max {
                    PhotosPicker(selection: $stickerPick, matching: .images) {
                        ImasNavRow(title: "素材を足す", subtitle: "写真から選んで、背景を切り抜くこともできます",
                                   systemImage: "plus.square.on.square", showsChevron: false, subtitleLineLimit: 2)
                    }
                    .buttonStyle(.plain)
                } else {
                    Text("素材は \(max) 枚までです。").imasText(.note)
                }
                Text("素材は名刺ファイルと近くの端末で渡した相手に届きます。QR だけで受け取った人と Web では出ません。")
                    .imasText(.note)
            }
        }
    }

    /// 刷る色: 名刺に載せる担当の誰の色で帯・罫・判子を刷るか、墨一色か (既定は先頭の担当)。
    private var inkField: some View {
        let byId = Dictionary(oshi.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let choices = cardInkChoices(ink: ink, oshiIdolIds: oshi.map(\.id))
        return ImasFormField(label: "刷る色", imprint: "INK") {
            ImasInkSwatches(items: choices.enumerated().map { i, choice in
                let idol = choice.idolId.flatMap { byId[$0] }
                return ImasInkSwatches.Item(
                    id: "\(i)", name: idol?.name ?? choice.label, stamp: idol?.shortName, seed: idol?.color,
                    brand: idol.flatMap { brands[$0.brandId]?.color }, isSelected: choice.selected,
                    accessibilityLabel: idol.map { "\($0.name)の色" } ?? "墨一色")
            }) { item in
                if let i = Int(item.id) { ink = choices[i].ink }
            }
        }
    }

    private func look(_ design: CardDesign) -> ImasCardDesignPicker.Option.Look {
        switch design {
        case .pass: return .pass
        case .ticket: return .ticket
        case .formal: return .formal
        case .vertical: return .vertical
        case .pop: return .pop
        case .sumi: return .sumi
        case .night: return .night
        case .cheki: return .cheki
        case .trading: return .trading
        case .stripes: return .stripes
        case .oshi: return .oshi(oshi.first.flatMap { oshiImageURL($0.id) })
        case .custom: return .face(facePreview[.front])
        }
    }

    /// 自作の名刺の画像 (表・裏)。
    private var faceField: some View {
        ImasFormField(label: "自作の画像", imprint: "FACE",
                      error: facePreview[.front] == nil ? "表の画像を選んでください" : nil) {
            VStack(alignment: .leading, spacing: DS.Space.gapLoose) {
                HStack(alignment: .top, spacing: DS.Space.gapLoose) {
                    faceSlot(.front, title: "表", pick: $faceFrontPick)
                    faceSlot(.back, title: "裏 (なくてもよい)", pick: $faceBackPick)
                }
                Text("自分で作った名刺の画像がそのまま名刺の顔になります (91:55 の比が基本、違う比率でも切りません)。紙の名刺を撮った写真なら、四隅を見つけて平らにします。画像の QR は自分の QR に入ります。")
                    .imasText(.note)
                if let faceNotice {
                    Text(faceNotice).imasText(.note, color: DS.ink)
                }
            }
        }
    }

    private func faceSlot(_ side: ProducerCardFiles.Side, title: String, pick: Binding<PhotosPickerItem?>) -> some View {
        // PhotosPicker の label は古い SDK で Sendable な closure なので、状態は外で読んでおく。
        let pickTitle = facePreview[side] == nil ? "画像を選ぶ" : "選び直す"
        return VStack(alignment: .leading, spacing: DS.Space.gap) {
            Text(title).imasText(.rowLabel, color: DS.ink2)
            if let url = facePreview[side] {
                ImasCardFace(front: url, label: "自作の名刺の\(title)")
            }
            PhotosPicker(selection: pick, matching: .images) {
                CardEditorActionLabel(title: pickTitle, systemImage: "photo.on.rectangle")
            }
            .buttonStyle(.plain)
            if let source = faceSources[side] {
                Button { faceCorners = FaceCornerDraft(side: side, source: source) } label: {
                    CardEditorActionLabel(title: "四隅を直す", systemImage: "crop")
                }
                .buttonStyle(.plain)
            }
            if facePreview[side] != nil {
                Button(role: .destructive) { removeFace(side) } label: {
                    CardEditorActionLabel(title: "外す", systemImage: "minus.circle")
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - 名刺の写真

    private var photoCard: some View {
        let pickTitle = photoSource == nil ? "写真を選ぶ" : "写真を変える"
        let handle = cardXAvatarHandle(links: draft.links)
        return ImasFormCard {
            ImasFormField(label: "名刺の写真", imprint: "PHOTO") {
                HStack(alignment: .top, spacing: DS.Space.gapLoose) {
                    if let previewPortrait {
                        ImasCardPortrait(url: previewPortrait, round: cardPhotoShape(source: photoOrigin) == .round)
                            .frame(width: thumbnailWidth)
                    }
                    VStack(alignment: .leading, spacing: DS.Space.gap) {
                        PhotosPicker(selection: $photoPick, matching: .images) {
                            CardEditorActionLabel(title: pickTitle, systemImage: "photo")
                        }
                        .buttonStyle(.plain)
                        if let handle {
                            Button { Task { await useXAvatar(handle) } } label: {
                                CardEditorActionLabel(
                                    title: isFetchingAvatar ? "X のアイコンを取っています…" : "X のアイコンを使う (@\(handle))",
                                    systemImage: "person.crop.circle")
                            }
                            .buttonStyle(.plain)
                            .disabled(isFetchingAvatar)
                        }
                        if let photoSource {
                            Button { cropping = CropDraft(image: photoSource, crop: crop, origin: photoOrigin) } label: {
                                CardEditorActionLabel(title: "位置を直す", systemImage: "crop")
                            }
                            .buttonStyle(.plain)
                            Button(role: .destructive) { removePhoto() } label: {
                                CardEditorActionLabel(title: "写真を外す", systemImage: "minus.circle")
                            }
                            .buttonStyle(.plain)
                        }
                        if let avatarNotice {
                            Text(avatarNotice).imasText(.note, color: DS.danger)
                        } else if photoSource == nil {
                            Text("名前の横に正方形で載ります (X のアイコンは丸く)。担当の画像とは別です。").imasText(.note)
                        }
                    }
                }
            }
        }
    }

    @ScaledMetric(relativeTo: .body) private var thumbnailWidth: CGFloat = 60

    // MARK: - 自分の QR

    private var qrCard: some View {
        ImasFormCard {
            ImasFormField(label: "自分の QR", imprint: "QR", error: qrInvalid ? qrErrorMessage : nil) {
                VStack(alignment: .leading, spacing: DS.Space.gap) {
                    HStack(spacing: DS.Space.gap) {
                        TextField("https://lit.link/…", text: $qrUrl)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.URL)
                            .imasText(.value)
                        if !qrUrl.isEmpty {
                            Button { qrUrl = "" } label: {
                                Image(systemName: "minus.circle").foregroundStyle(DS.ink3)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("自分の QR を外す")
                        }
                    }
                    let linkViews = draft.links.map { cardLinkView(link: $0) }
                    if !linkViews.isEmpty {
                        Menu {
                            ForEach(linkViews, id: \.url) { view in
                                Button("\(view.label) \(view.display)") { qrUrl = view.url }
                            }
                        } label: {
                            CardEditorActionLabel(title: "名刺のリンクから選ぶ", systemImage: "link")
                        }
                    }
                    PhotosPicker(selection: $qrPick, matching: .images) {
                        CardEditorActionLabel(title: "写真の QR を読む", systemImage: "qrcode.viewfinder")
                    }
                    .buttonStyle(.plain)
                    if let qrNotice {
                        Text(qrNotice).imasText(.note, color: DS.danger)
                    }
                }
            }
        }
    }

    private var qrInvalid: Bool {
        !qrUrl.trimmingCharacters(in: .whitespaces).isEmpty && normalizeCardQrUrl(raw: qrUrl) == nil
    }

    private var qrErrorMessage: String { producerCardInputErrorMessage(error: .qrUrlInvalid) }

    // MARK: - 担当

    /// アプリの担当の名前とブランド (選び方の材料)。
    private var oshiEntries: [CardOshiEntry] { record?.oshiEntries ?? [] }

    /// 名刺に載せる担当 (本人の選択。まだ選んでいなければ自動の選び方。規則はコア)。
    private var oshi: [Idol] {
        (record?.cardOshiIds(choice: oshiChoice) ?? []).compactMap { oshiIdols[$0] }
    }

    private var oshiCard: some View {
        let byHand = producerCardOshiPicks(chosen: oshiChoice, oshi: oshiEntries).chosenByHand
        return ImasFormCard {
            ImasFormField(label: "担当 · アプリから", imprint: "OSHI") {
                if oshi.isEmpty {
                    Text("アイドル詳細で「担当」を付けると、ここに入ります").imasText(.note)
                } else {
                    VStack(alignment: .leading, spacing: DS.Space.gap) {
                        ForEach(oshi) { idol in
                            HStack(spacing: DS.Space.gap) {
                                ImasAvatar(label: idol.shortName, seed: idol.color, brand: brands[idol.brandId]?.color,
                                           size: 26, isPick: true, imageURL: oshiImageURL(idol.id))
                                VStack(alignment: .leading, spacing: 0) {
                                    Text(idol.name).imasText(.rowTitle)
                                    if hasCardOshiImage(idol.id) {
                                        Text("名刺用の画像").imasText(.note)
                                    }
                                }
                                Spacer(minLength: 0)
                                ImasIconButton(systemImage: "photo", label: "\(idol.name)の名刺用の画像", size: .small) {
                                    if hasCardOshiImage(idol.id) {
                                        oshiImageMenuTarget = idol
                                    } else {
                                        pickOshiImage(idol.id)
                                    }
                                }
                            }
                        }
                        NavigationLink {
                            CardOshiPickerView(chosen: oshiChoice, oshi: oshiEntries, idols: oshiIdols,
                                               brands: brands) { oshiChoice = $0 }
                        } label: {
                            ImasNavRow(title: "名刺に載せる担当を選ぶ",
                                       subtitle: byHand ? "選んだ \(oshi.count) 人 (この順に載ります)"
                                                        : "おまかせ (ブランドごとに 1 人)",
                                       systemImage: "person.crop.rectangle.stack", subtitleLineLimit: 2)
                        }
                        .buttonStyle(.plain)
                        Text("画像の印から、名刺だけに使う担当の画像を選べます (アプリの担当の画像はそのまま)。")
                            .imasText(.note)
                    }
                }
            }
            toggle(.oshi, title: "担当を載せる")
            toggle(.brandLabels, title: "判子の下にブランド名を刷る")
        }
    }

    // MARK: - リンク

    private var linksCard: some View {
        ImasFormCard {
            ImasFormField(label: "リンク", imprint: "LINKS") {
                VStack(alignment: .leading, spacing: DS.Space.gapLoose) {
                    ForEach($links) { $link in
                        linkEditor($link)
                    }
                    if links.count < Int(limits.maxLinks) {
                        Menu {
                            ForEach(kinds, id: \.label) { info in
                                Button(info.label) { links.append(EditableLink(kind: info.kind, value: "")) }
                            }
                        } label: {
                            Label("リンクを足す", systemImage: "plus")
                                .imasText(.rowLabel, color: DS.ink)
                        }
                    }
                }
            }
            toggle(.links, title: "リンクを載せる")
        }
    }

    private func linkEditor(_ link: Binding<EditableLink>) -> some View {
        let info = kinds.first { $0.kind == link.wrappedValue.kind }
        let invalid = !link.wrappedValue.value.trimmingCharacters(in: .whitespaces).isEmpty
            && normalizeCardLink(link: CardLink(kind: link.wrappedValue.kind, value: link.wrappedValue.value)) == nil
        return VStack(alignment: .leading, spacing: DS.Space.gapTight) {
            HStack(spacing: DS.Space.gap) {
                Text(info?.label ?? "").imasText(.value, color: DS.ink2)
                TextField(info?.placeholder ?? "", text: link.value)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .imasText(.value)
                Button {
                    links.removeAll { $0.id == link.wrappedValue.id }
                } label: {
                    Image(systemName: "minus.circle")
                        .foregroundStyle(DS.ink3)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(info?.label ?? "リンク")を外す")
            }
            if invalid {
                Text("リンクの書き方を確かめてください").imasText(.note, color: DS.danger)
            }
        }
    }

    // MARK: - 記録

    private var recordCard: some View {
        let summary = record?.summary
        return ImasFormCard {
            toggle(.showCount, title: "参加公演数", value: summary.map { "\($0.showCount.formatted()) 公演" })
            toggle(.songCount, title: "回収曲数", value: record.map { "\($0.songCount.formatted()) 曲" })
            toggle(.next, title: "次の現場", value: summary?.nextShowId == nil ? "参加予定なし" : nil)
            toggle(.attended, title: "参加した公演の一覧", value: "共通点を出すのに使う")
        }
    }

    private func toggle(_ field: ProducerCardField, title: String, value: String? = nil) -> some View {
        ImasFormToggle(
            label: value.map { "\(field.label) · \($0)" } ?? field.label,
            title: title,
            isOn: Binding(
                get: { !hidden.contains(field) },
                set: { on in if on { hidden.remove(field) } else { hidden.insert(field) } }
            )
        )
    }

    // MARK: - 名刺 id

    private static let renewCardIdNote = "作り直すと、相手の名刺入れではあなたの名刺が別の人の名刺になります (今までの会った記録とはつながりません)。"

    /// 名刺 id を作り直す (名刺 id を名刺に載せている間だけ出す。コアの `producerCardEmbedsCardId`)。
    private var cardIdCard: some View {
        VStack(alignment: .leading, spacing: DS.Space.gap) {
            ImasCardList {
                ImasActionRow(title: renewedCardId == nil ? "名刺 id を作り直す" : "名刺 id を作り直しました (✓ で保存)",
                              systemImage: "arrow.triangle.2.circlepath") {
                    confirmRenewCardId = true
                }
            }
            ImasNote(Self.renewCardIdNote)
        }
    }

    // MARK: - P名刺の画像に載るもの

    /// 好きな曲と担当ブランド。名刺 (QR) には入らず、P名刺の画像 (SNS に貼る画像) に載る。
    private var imageCard: some View {
        ImasFormCard {
            ImasFormField(label: "好きな曲 · お気に入りから", imprint: "SONGS") {
                VStack(alignment: .leading, spacing: DS.Space.gap) {
                    NavigationLink {
                        FavoriteSongPickerView(chosen: songs) { songs = $0 }
                    } label: {
                        ImasNavRow(title: "載せる曲を選ぶ", subtitle: songsSummary,
                                   systemImage: "music.note.list", subtitleLineLimit: 2)
                    }
                    .buttonStyle(.plain)
                    Text("好きな曲と担当ブランドは名刺の QR には入らず、SNS に貼る画像に載ります。")
                        .imasText(.note)
                }
            }
            ImasFormField(label: "担当ブランド · アプリ全体の設定", imprint: "BRANDS") {
                NavigationLink {
                    BrandRoleSettingsView()
                } label: {
                    ImasNavRow(title: "担当ブランドを選ぶ", subtitle: brandRoleSummary,
                               systemImage: "circle.circle", subtitleLineLimit: 2)
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// 選んだ曲の題 (まだ選んでいなければお気に入りの新しい順。並べ方はコア)。
    private var songsSummary: String {
        guard !favorites.isEmpty else { return "お気に入りの曲がありません" }
        let picks = favoriteSongPicks(chosen: songs, favorites: favorites)
        let titles = picks.picked.map { "「\($0.title)」" }.joined()
        if titles.isEmpty { return "載せない" }
        return picks.chosenByHand ? titles : "おまかせ (お気に入りの新しい順)  \(titles)"
    }

    private func loadImageMaterials() async {
        favorites = await FavoriteSongSource.load().map(\.input)
        await loadBrandRoles()
    }

    private func loadBrandRoles() async {
        let rows = await BrandRoleStore.load().rows
        let main = rows.filter { $0.role == .main }.map(\.label)
        let oshi = rows.filter { $0.role == .oshi }.map(\.label)
        var parts: [String] = []
        if !main.isEmpty { parts.append("メイン \(main.joined(separator: "・"))") }
        if !oshi.isEmpty { parts.append("担当 \(oshi.joined(separator: "・"))") }
        brandRoleSummary = parts.isEmpty ? "まだありません" : parts.joined(separator: " / ")
    }

    // MARK: - 保存

    private static var years: [Int] {
        let now = Calendar(identifier: .gregorian).component(.year, from: Date())
        return Array((2005...max(2005, now)).reversed())
    }

    private var draft: MyProducerCard {
        var out = card
        out.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        out.message = message.trimmingCharacters(in: .whitespacesAndNewlines)
        out.sinceYear = sinceYear
        out.links = links
            .filter { !$0.value.trimmingCharacters(in: .whitespaces).isEmpty }
            .compactMap { normalizeCardLink(link: CardLink(kind: $0.kind, value: $0.value)) }
        out.hidden = hidden
        out.design = design
        out.cardInk = ink
        out.qrUrl = normalizeCardQrUrl(raw: qrUrl)
        out.profile.songs = songs
        out.cardOshiChoice = oshiChoice
        if let renewedCardId { out.cardId = renewedCardId }
        return out
    }

    /// 検査は名刺に載る中身 (担当・記録の数・書体も) で組んだ入力に、書きかけのリンクと QR の URL を
    /// そのまま入れて渡す。載る中身を抜くと QR に収まるかの見積もりが実物より短くなり、
    /// 保存できても相手が読めない名刺になる。
    private var validation: ProducerCardInputError? {
        let filled = links.filter { !$0.value.trimmingCharacters(in: .whitespaces).isEmpty }
        let rec = record ?? ProducerCardMyRecord(oshiIds: [], attended: [], songCount: 0)
        var input = ProducerCardAssembler.input(card: draft, record: rec)
        input.name = name
        input.message = message
        input.links = filled.map { CardLink(kind: $0.kind, value: $0.value) }
        input.qrUrl = qrUrl
        return validateProducerCard(input: input)
    }

    /// 自作の画像のデザインは表の画像が要る (無いと入場証になってしまう)。
    private var canSave: Bool {
        validation == nil && !isSaving && !(selectedDesign.usesFaceImage && facePreview[.front] == nil)
    }

    private var isDirty: Bool {
        name != card.name || message != card.message || sinceYear != card.sinceYear
            || hidden != card.hidden || draft.linksJson != card.linksJson
            || draft.cardDesign != card.cardDesign || draft.ink != card.ink || draft.qrUrl != card.qrUrl || photoDirty || !faceDirty.isEmpty
            || songs != card.profile.songs || oshiChoice != card.cardOshiChoice || renewedCardId != nil
            || !oshiImageDraft.isEmpty || stickers != ProducerCardFiles.myStickers || !stickerNewData.isEmpty
    }

    private func cancel() {
        if isDirty { confirmDiscard = true } else { dismiss() }
    }

    private func save() async {
        if let validation {
            error = producerCardInputErrorMessage(error: validation)
            return
        }
        isSaving = true
        defer { isSaving = false }
        do {
            try await onSave(draft)
            // 名刺を保存できてから写真を書く (保存に失敗して編集をやめたとき、写真だけ変わらないように)。
            if photoDirty {
                if let photoSource {
                    try ProducerCardFiles.saveMyPhoto(source: photoSource, crop: crop, origin: photoOrigin)
                } else {
                    ProducerCardFiles.deleteMyPhoto()
                }
            }
            if stickers != ProducerCardFiles.myStickers || !stickerNewData.isEmpty {
                try ProducerCardFiles.saveMyStickers(stickers, newImages: stickerNewData)
            }
            for (id, url) in oshiImageDraft {
                if let url, let image = UIImage(contentsOfFile: url.path) {
                    try ProducerCardFiles.saveMyOshiImage(image, idolId: id)
                } else {
                    ProducerCardFiles.deleteMyOshiImage(idolId: id)
                }
            }
            for side in faceDirty {
                if let image = faceImages[side] {
                    try ProducerCardFiles.saveMyFace(image, side: side)
                } else {
                    ProducerCardFiles.deleteMyFace(side)
                }
            }
            AppAnalytics.tap("producer_card.save")
            dismiss()
        } catch {
            self.error = "保存できませんでした。\(error.localizedDescription)"
        }
    }

    // MARK: - 素材

    /// 素材にする元の画像 (整える画面に渡す)。
    struct StickerSource: Identifiable {
        let id = UUID()
        let image: UIImage
    }

    /// 整えた素材を足す (見本には一時ファイルで出し、✓ で端末に書く)。
    private func addSticker(_ png: Data) {
        let id = String(UUID().uuidString.prefix(8)).lowercased()
        let dir = Self.previewFolder
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("sticker-\(id).png")
        guard (try? png.write(to: url, options: .atomic)) != nil else { return }
        let next = cardStickersAdd(stickers: stickers, id: id)
        guard next.count > stickers.count else { return }
        stickers = next
        stickerImages[id] = url
        stickerNewData[id] = png
        placingStickers = true
    }

    /// 素材を置く画面の下敷き (今の入力で組んだ名刺、素材は重ねない)。
    private var stickerBaseCard: ImasProducerCard {
        var display = previewCard(withStickers: false)
        display.isFlippable = false
        return display
    }

    // MARK: - 名刺用の担当の画像

    /// 名刺に出す担当の画像 (書きかけ → 名刺用に選んだ画像 → アプリの担当の画像)。
    private func oshiImageURL(_ id: String) -> URL? {
        if let draft = oshiImageDraft[id] { return draft ?? CustomImageService.shared.imageURL(for: id) }
        return ProducerCardFiles.cardOshiImageURL(idolId: id)
    }

    private func hasCardOshiImage(_ id: String) -> Bool {
        if let draft = oshiImageDraft[id] { return draft != nil }
        return ProducerCardFiles.myOshiImageURL(idolId: id) != nil
    }

    private func pickOshiImage(_ id: String) {
        oshiImageTarget = id
        showingOshiImagePicker = true
    }

    /// 選んだ画像を見本の一時ファイルにする (✓ で端末に書く)。
    private func loadOshiImage(_ item: PhotosPickerItem, idolId: String) async {
        guard let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data),
              let jpeg = ProducerCardFiles.jpeg(PaperCardRectifier.upright(image), maxPixels: 2000) else {
            error = "画像を読み込めませんでした。"
            return
        }
        let dir = Self.previewFolder
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("oshi-\(UUID().uuidString).jpg")
        guard (try? jpeg.write(to: url, options: .atomic)) != nil else { return }
        oshiImageDraft[idolId] = .some(url)
    }

    // MARK: - 写真

    private func loadPhoto() {
        guard !photoDirty else { return }
        // 前に開いたときの見本の一時ファイルを片付ける。
        try? FileManager.default.removeItem(at: Self.previewFolder)
        photoSource = ProducerCardFiles.myPhotoSourceURL.flatMap { UIImage(contentsOfFile: $0.path) }
        crop = ProducerCardFiles.myPhotoCrop ?? ImasPortraitCrop()
        photoOrigin = ProducerCardFiles.myPhotoSource
        previewPortrait = photoSource == nil ? nil : ProducerCardFiles.myPhotoURL
    }

    private func loadPhoto(_ item: PhotosPickerItem) async {
        guard let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) else {
            error = "写真を読み込めませんでした。"
            return
        }
        let upright = PaperCardRectifier.upright(image)
        cropping = CropDraft(image: upright, crop: ImasPortraitCrop(), origin: .picked)
    }

    /// 切り抜きを決めた。見本には一時ファイルで出し、✓ で端末に書く。
    private func applyCrop(image: UIImage, crop: ImasPortraitCrop, origin: CardPhotoSource) async {
        avatarNotice = nil
        guard let rendered = crop.render(image, frame: .card), let jpeg = ProducerCardFiles.jpeg(rendered) else { return }
        let dir = Self.previewFolder
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("\(UUID().uuidString).jpg")
        guard (try? jpeg.write(to: url, options: .atomic)) != nil else { return }
        photoSource = image
        self.crop = crop
        photoOrigin = origin
        previewPortrait = url
        photoDirty = true
    }

    /// 見本に出す切り抜き済みの写真の一時置き場。
    private static var previewFolder: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("producer_card_edit", isDirectory: true)
    }

    private func removePhoto() {
        avatarNotice = nil
        photoSource = nil
        previewPortrait = nil
        photoDirty = true
    }

    // MARK: - X のアイコン

    /// 名刺のリンクの X の ID からアイコンを取り、名刺の写真の枠に合わせる。取れなければ案内を出す
    /// (写真から選ぶ形のまま)。
    private func useXAvatar(_ handle: String) async {
        avatarNotice = nil
        isFetchingAvatar = true
        let outcome = await XAvatarFetcher.fetch(handle: handle)
        isFetchingAvatar = false
        switch outcome {
        case .image(let image):
            AppAnalytics.tap("producer_card.x_avatar")
            cropping = CropDraft(image: PaperCardRectifier.upright(image), crop: ImasPortraitCrop(), origin: .xIcon)
        case .failed(let message):
            avatarNotice = message
        }
    }

    // MARK: - 自作の名刺の画像

    private func loadFaces() {
        guard faceDirty.isEmpty else { return }
        try? FileManager.default.removeItem(at: Self.faceFolder)
        for side in ProducerCardFiles.Side.allCases {
            facePreview[side] = ProducerCardFiles.myFaceURL(side)
        }
    }

    /// 写真から選んだ名刺の画像。紙の名刺を撮った写真なら四隅を見つけて平らにする (見つからなければ
    /// 画像のまま)。画像の QR は自分の QR に入れる。
    private func loadFace(_ item: PhotosPickerItem, side: ProducerCardFiles.Side) async {
        faceNotice = nil
        guard let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) else {
            faceNotice = "画像を読み込めませんでした。"
            return
        }
        isReadingFace = true
        defer { isReadingFace = false }
        let result = await PaperCardRectifier.rectify(image)
        // 画面で作った画像は四隅が画像の縁なので見つからない。代わりに画像の中の小さな四角 (写真の枠など)
        // を拾うことがあるので、画像の半分に満たない四角では切り抜かない (四隅を直す で選び直せる)。
        let corners = result.corners.flatMap { Self.area(of: $0) >= 0.5 ? $0 : nil }
        faceSources[side] = PaperPhotoSource(original: result.original, corners: corners)
        await setFace(corners == nil ? result.original : result.image, side: side)
    }

    /// 四隅で囲んだ面積 (写真全体を 1 として)。
    private static func area(of quad: [CGPoint]) -> CGFloat {
        var sum: CGFloat = 0
        for i in quad.indices {
            let a = quad[i], b = quad[(i + 1) % quad.count]
            sum += a.x * b.y - b.x * a.y
        }
        return abs(sum) / 2
    }

    private func applyFaceCorners(side: ProducerCardFiles.Side, source: PaperPhotoSource, corners: [CGPoint]) async {
        isReadingFace = true
        defer { isReadingFace = false }
        let flat = PaperCardRectifier.correct(source.original, corners: corners) ?? source.original
        faceSources[side] = PaperPhotoSource(original: source.original, corners: corners)
        await setFace(flat, side: side)
    }

    /// 見本には一時ファイルで出し、✓ で端末に書く。
    private func setFace(_ image: UIImage, side: ProducerCardFiles.Side) async {
        guard let jpeg = ProducerCardFiles.jpeg(image, maxPixels: 2000, quality: 0.9) else { return }
        let dir = Self.faceFolder
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("\(side.rawValue)-\(UUID().uuidString).jpg")
        guard (try? jpeg.write(to: url, options: .atomic)) != nil else { return }
        faceImages[side] = image
        facePreview[side] = url
        faceDirty.insert(side)
        await readFaceQR(image)
    }

    private func removeFace(_ side: ProducerCardFiles.Side) {
        faceImages[side] = nil
        faceSources[side] = nil
        facePreview[side] = nil
        faceDirty.insert(side)
    }

    /// 画像に刷られた QR を読み、URL なら自分の QR に入れる (分け方はコア)。アプリの名刺の QR
    /// (自分の交換用の QR) は名刺に初めから入っているので入れない。
    private func readFaceQR(_ image: UIImage) async {
        for code in await PaperCardCodeReader.codes(in: [image]) {
            guard case .link(let url, _) = classifyScannedCode(text: code),
                  let normalized = normalizeCardQrUrl(raw: url) else { continue }
            if normalizeCardQrUrl(raw: qrUrl) != normalized {
                qrUrl = normalized
                faceNotice = "画像の QR (\(cardQrLinkView(url: normalized).display)) を自分の QR に入れました。"
            }
            return
        }
    }

    /// 自作の名刺の画像の一時置き場。
    private static var faceFolder: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("producer_card_face_edit", isDirectory: true)
    }

    // MARK: - 写真の QR

    /// 写真に写った QR を読み、URL なら自分の QR に入れる (分け方はコア)。
    private func readQR(_ item: PhotosPickerItem) async {
        qrNotice = nil
        guard let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) else {
            qrNotice = "写真を読み込めませんでした。"
            return
        }
        guard let code = await PhotoQRReader.firstCode(in: image) else {
            qrNotice = "写真に QR が見つかりませんでした。"
            return
        }
        switch classifyScannedCode(text: code) {
        case .link(let url, _):
            if normalizeCardQrUrl(raw: url) != nil {
                qrUrl = url
            } else {
                qrNotice = "この QR の URL は自分の QR にできません。"
            }
        case .card:
            qrNotice = "アプリの P名刺の QR です。交換用の QR は名刺に初めから入っています。"
        case .text:
            qrNotice = "URL の QR ではありません。"
        }
    }

    /// アプリの担当すべてを引く (どの人を選んでも見本に出せるように)。
    private func loadOshi() async {
        guard let ids = record?.oshiIds, !ids.isEmpty else { return }
        directory = await ProducerCardDirectory.load(idolIds: ids, showIds: [])
        oshiIdols = directory.idols
        brands = directory.brands
    }
}

/// 編集画面の小さな操作 (写真を選ぶ・位置を直す・リンクから選ぶ)。
/// PhotosPicker の label は MainActor の外で組まれるので View に包む。
private struct CardEditorActionLabel: View {
    let title: String
    let systemImage: String

    var body: some View {
        Label(title, systemImage: systemImage)
            .imasText(.rowLabel, color: DS.ink)
    }
}

/// 名刺の写真を枠に合わせるシート。引いて動かし、つまんで広げ、✓ で決める。
struct CardPhotoCropSheet: View {
    @Environment(\.dismiss) private var dismiss

    let image: UIImage
    /// 丸く切る写真 (X のアイコン)。
    var round = false
    let onDone: (ImasPortraitCrop) -> Void
    @State private var crop: ImasPortraitCrop

    init(image: UIImage, crop: ImasPortraitCrop, round: Bool = false, onDone: @escaping (ImasPortraitCrop) -> Void) {
        self.image = image
        self.round = round
        self.onDone = onDone
        _crop = State(initialValue: crop)
    }

    var body: some View {
        NavigationStack {
            ImasFormPage {
                ImasPortraitCropper(image: image, crop: $crop, frame: .card, round: round)
                ImasNote("引いて動かし、2 本の指で広げると、名刺の写真の枠に合わせられます。写真は端末の中と、名刺ファイル・近くの iPhone で渡した相手にだけ届きます (QR には入りません)。")
            }
            .navigationTitle("写真の位置")
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.edit(onCancel: { dismiss() }, onSave: {
                onDone(crop)
                dismiss()
            }))
        }
    }
}
