import SwiftUI

/// 受け取りの確認。相手の名刺を見せ、受け取った公演を確かめて ✓ で名刺入れへ。
///
/// QR を読んだとき・名刺のリンク (Universal Link) を開いたとき・名刺ファイルを開いたときの共通の画面。
/// QR から来たときは近くの相手の iPhone から担当の画像が届くのを待つ (届かなくても保存できる)。
///
/// 名刺入れの名刺と同じ人か確かめる必要がある名刺 (名刺 id が同じで名前が違う・名前と担当が同じで中身が違う。
/// 決めるのはコアの `cardReceivePlan` / `cardSamePersonConfirm`) は、上に今ある名刺と届いた名刺の名前・リンクを並べ、
/// 「同じ人として更新」か「別の名刺として残す」を選ばせる (既定は別の名刺。黙って中身を差し替えない)。
/// 近くの端末から届いた名刺も、確かめる必要があればこの画面を通る。
struct ProducerCardReceiveView: View {
    @Environment(\.dismiss) private var dismiss

    let incoming: IncomingProducerCard
    /// 近くの相手から画像を受け取る口 (QR を読んだときだけ)。
    var nearby: NearbyCardExchange? = nil
    /// 終わったとき (しまえたら相手の名前と名刺入れの id、やめたら nil)。渡さなければ画面を閉じる。
    var onDone: (((name: String, id: String)?) -> Void)? = nil

    @State private var record: ProducerCardMyRecord?
    @State private var directory = ProducerCardDirectory()
    @State private var images: [CardFileImage] = []
    @State private var imageURLs: [String: URL] = [:]
    /// 届いた名刺の写真 (名刺ファイル・近くの iPhone から。QR だけなら無い)。
    @State private var portraitURL: URL?
    /// 届いた自作の名刺の画像 (名刺ファイル・近くの iPhone から。QR だけなら無いので入場証で描く)。
    @State private var face: ProducerCardDisplay.Face?
    /// 届いた素材 (置き方と一時ファイル)。
    @State private var stickers: [(sticker: CardSticker, url: URL)] = []
    @State private var show: ProducerCardShowInfo?
    @State private var showOptions: [LedgerShowOption] = []
    @State private var pickingShow = false
    @State private var isSaving = false
    @State private var error: String?
    /// 同じ人か確かめる画面 (要らなければ nil)。
    @State private var samePerson: CardSamePersonConfirm?
    @State private var samePersonChoice: CardSamePersonChoice = .separate

    private var card: ProducerCard? { decodeProducerCard(text: incoming.payload) }

    var body: some View {
        ImasPage {
            if let card {
                samePersonSection
                let display = ProducerCardDisplay.view(
                    card, directory: directory, sharedWith: Set(record?.oshiIds ?? []),
                    imageURL: { imageURLs[$0] }, portraitURL: portraitURL,
                    portraitSource: images.first { $0.kind == .photo }?.photoSource ?? .picked, face: face,
                    payload: incoming.payload, stickers: ProducerCardDisplay.stickers(stickers),
                    onOpenLink: nil, onOpenOshi: nil)
                display
                display.details
                commonSection(card)
                ImasFormCard {
                    ImasFormLink(label: String(localized: L10n.ProducerCard.receivedShow), imprint: "SHOW", systemImage: "ticket",
                                 value: show?.label, placeholder: String(localized: L10n.ProducerCard.receivedShowNone)) {
                        pickingShow = true
                    }
                }
                nearbyNote
            } else {
                ImasCard {
                    ImasEmptyState(.failed, title: String(localized: L10n.ProducerCard.receiveFailed),
                                   message: String(localized: L10n.ProducerCard.receiveFailedMessage))
                }
            }
        }
        .navigationTitle(String(localized: L10n.ProducerCard.receiveTitle))
        .navigationBarTitleDisplayMode(.inline)
        .imasSheetToolbar(.edit(canSave: card != nil && !isSaving, onCancel: { close() }, onSave: { Task { await save() } }))
        .imasSavingOverlay(isSaving, label: String(localized: L10n.Common.statusSaving))
        .imasErrorAlert(String(localized: L10n.ProducerCard.caseSaveFailed), message: $error)
        .sheet(isPresented: $pickingShow) {
            LedgerShowPicker(options: showOptions) { option in
                show = option.map { ProducerCardShowInfo(id: $0.id, eventId: $0.eventId, date: $0.date,
                                                         label: $0.label, venue: nil) }
                pickingShow = false
            }
        }
        .task { await load() }
        .onChange(of: nearby?.received) { _, contents in
            guard let contents, contents.payload == incoming.payload else { return }
            accept(contents.images)
        }
    }

    // MARK: - 共通点

    @ViewBuilder
    private func commonSection(_ card: ProducerCard) -> some View {
        if let record {
            let common = producerCardCommon(card: card, myOshiIds: record.oshiIds, myAttended: record.summary.attendedPast)
            let sharedNames = common.sharedOshiIds.compactMap { directory.idols[$0]?.name }
            if !sharedNames.isEmpty || !common.sharedShowIds.isEmpty {
                ImasSection(String(localized: L10n.ProducerCard.commonTitle), style: .small) {
                    ImasCardList {
                        if !sharedNames.isEmpty {
                            ImasValueRow(key: String(localized: L10n.ProducerCard.commonOshi), value: sharedNames.joined(separator: "・"))
                                .environment(\.imasRowPosition, .first)
                        }
                        if !common.sharedShowIds.isEmpty {
                            ImasValueRow(key: String(localized: L10n.ProducerCard.commonShows), value: String(localized: L10n.ProducerCard.commonTimes(count: common.sharedShowIds.count)), monospaced: true)
                                .environment(\.imasRowPosition, sharedNames.isEmpty ? .first : .following)
                        }
                    }
                }
            }
        }
    }

    // MARK: - 同じ人の確認

    @ViewBuilder
    private var samePersonSection: some View {
        if let samePerson {
            ImasSection(samePerson.title, style: .small) {
                VStack(alignment: .leading, spacing: DS.Space.gap) {
                    ImasNote(samePerson.reason)
                    ImasCardList {
                        samePersonSide(samePerson.before, first: true)
                        samePersonSide(samePerson.after, first: false)
                    }
                    ImasCardList {
                        ImasSelectableRow(title: samePerson.separateLabel, isSelected: samePersonChoice == .separate, isSingle: true) {
                            samePersonChoice = .separate
                        }
                        .environment(\.imasRowPosition, .first)
                        ImasSelectableRow(title: samePerson.samePersonLabel, isSelected: samePersonChoice == .samePerson, isSingle: true) {
                            samePersonChoice = .samePerson
                        }
                        .environment(\.imasRowPosition, .following)
                    }
                    // 選んだ方の説明 (行の副題では切れるので下に出す)。
                    ImasNote(samePersonChoice == .samePerson ? samePerson.samePersonNote : samePerson.separateNote)
                }
            }
        }
    }

    @ViewBuilder
    private func samePersonSide(_ side: CardSamePersonSide, first: Bool) -> some View {
        ImasValueRow(key: side.label, value: side.name)
            .environment(\.imasRowPosition, first ? .first : .following)
        ForEach(Array(side.links.enumerated()), id: \.offset) { _, link in
            ImasValueRow(key: link.label, value: link.display)
                .environment(\.imasRowPosition, .following)
        }
    }

    @ViewBuilder
    private var nearbyNote: some View {
        if let nearby, incoming.via == .cameraQr {
            switch nearby.phase {
            case .searching, .connected, .waiting:
                ImasNote(String(localized: L10n.ProducerCard.receiveNearbyReceiving))
            case .received:
                ImasNote(images.isEmpty ? String(localized: L10n.ProducerCard.receiveNearbyReceivedPlain) : String(localized: L10n.ProducerCard.receiveNearbyReceived))
            case .notFound, .idle:
                ImasNote(String(localized: L10n.ProducerCard.receiveNearbyNotFound))
            }
        }
    }

    // MARK: - 読み書き

    private func load() async {
        accept(incoming.images)
        if let current = nearby?.received, current.payload == incoming.payload { accept(current.images) }
        samePerson = await ProducerCardInbox.samePersonConfirm(payload: incoming.payload)
        let rec = try? await ProducerCardAssembler.loadMyRecord()
        record = rec
        showOptions = (try? await AppContainer.shared.ledgerReading.attendedShowOptions()) ?? []
        let candidate = rec.flatMap { ProducerCardInbox.exchangeShowCandidates(record: $0).first }
        let idols = (card?.oshiIdolIds ?? []) + (rec?.oshiIds ?? [])
        directory = await ProducerCardDirectory.load(
            idolIds: idols, showIds: [candidate, card?.nextShowId].compactMap { $0 })
        if show == nil, let candidate { show = directory.shows[candidate] }
    }

    /// 届いた画像をプレビューできるよう一時フォルダに書く (しまうときは名刺入れの置き場へ)。
    private func accept(_ new: [CardFileImage]) {
        guard !new.isEmpty else { return }
        images = new
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("producer_card_incoming", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        var urls: [String: URL] = [:]
        var portrait: URL?
        var front: URL?
        var back: URL?
        var placed: [(sticker: CardSticker, url: URL)] = []
        for (i, image) in new.enumerated() {
            let url = dir.appendingPathComponent("\(i).img")
            guard (try? image.jpeg.write(to: url, options: .atomic)) != nil else { continue }
            switch image.kind {
            case .oshi: urls[image.idolId] = url
            case .photo: portrait = url
            case .faceFront: front = url
            case .faceBack: back = url
            case .sticker: if let s = image.sticker { placed.append((s, url)) }
            }
        }
        stickers = placed
        imageURLs = urls
        portraitURL = portrait
        face = front.map { ProducerCardDisplay.Face(front: $0, back: back) }
    }

    private func save() async {
        guard let card else { return }
        isSaving = true
        defer { isSaving = false }
        do {
            let saved = try await ProducerCardInbox.store(payload: incoming.payload, images: images,
                                                          source: .app, via: incoming.via, show: show,
                                                          choice: samePerson == nil ? .undecided : samePersonChoice)
            AppAnalytics.tap("producer_card.receive")
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            if let onDone { onDone((card.name, saved.id)) } else { dismiss() }
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func close() {
        if let onDone { onDone(nil) } else { dismiss() }
    }
}

/// 名刺のリンク・名刺ファイルを開いたときのシート (アプリのどこからでも)。
struct ProducerCardReceiveSheet: View {
    let incoming: IncomingProducerCard

    var body: some View {
        NavigationStack {
            ProducerCardReceiveView(incoming: incoming)
        }
    }
}
