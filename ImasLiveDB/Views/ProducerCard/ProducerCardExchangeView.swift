import SwiftUI
import UIKit

/// 名刺交換。「見せる / 読む」の 2 択だけ。見せる側からは名刺ファイル (AirDrop 等) でも送れる。
///
/// - 見せる: 自分の名刺の QR を明るい画面で出し、近くの iPhone に名乗る (読んだ相手に担当の画像を送り、
///   相手の名刺を受け取る)。
/// - 読む: 相手の QR をカメラで読み、受け取りの確認へ。近くに相手の iPhone がいれば担当の画像も届き、
///   自分の名刺を送り返す (1 回のスキャンで双方向)。見つからなければ QR の中身だけで保存できる。
struct ProducerCardExchangeView: View {
    enum Mode: Hashable { case show, read }

    @Environment(\.dismiss) private var dismiss

    /// 自分の名刺。まだ作っていなければ nil (読むだけはできる。相手には送り返さない)。
    let myCard: EncodedProducerCard?

    /// 開いている交換の画面の数。開いている間に名刺のリンク・名刺ファイルが届いたら、
    /// ルートのシートを重ねずにこの画面の中で受け取りの確認を開く。
    static var openCount = 0

    init(myCard: EncodedProducerCard?, initialMode: Mode = .show) {
        self.myCard = myCard
        _mode = State(initialValue: initialMode)
    }

    @State private var mode: Mode
    @State private var nearby = NearbyCardExchange()
    @State private var myFile: Data?
    @State private var path: [IncomingProducerCard] = []
    @State private var scanNotice: String?
    @State private var lastReceived: String?
    @State private var savedNotice: String?
    /// 確認で ✓ を押した名刺 (中身 → 名刺入れの id)。✓ の後に近くの相手から画像が届いたら足す。
    @State private var savedIds: [String: String] = [:]
    @State private var previousBrightness: CGFloat?
    @State private var shareError: String?

    var body: some View {
        NavigationStack(path: $path) {
            ImasPage {
                ImasTabs(options: [Mode.show, .read], selection: $mode) { $0 == .show ? String(localized: L10n.ProducerCard.exchangeShow) : String(localized: L10n.ProducerCard.exchangeRead) }
                switch mode {
                case .show: showSection
                case .read: readSection
                }
            }
            .navigationTitle(String(localized: L10n.ProducerCard.exchangeTitle))
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.read(onClose: { dismiss() }))
            .navigationDestination(for: IncomingProducerCard.self) { incoming in
                ProducerCardReceiveView(incoming: incoming, nearby: incoming.via == .cameraQr ? nearby : nil) { saved in
                    if let saved {
                        savedNotice = String(localized: L10n.ProducerCard.exchangeSaved(name: saved.name))
                        // 近くの相手との受け渡しは、画像が届くか待ち時間が過ぎるまで続ける。
                        savedIds[incoming.payload] = saved.id
                        if incoming.via == .cameraQr { nearby.allowSending() }
                    } else if incoming.via == .cameraQr {
                        nearby.stop()
                    }
                    path = []
                }
            }
        }
        .task {
            myFile = myCard.flatMap(ProducerCardAssembler.myCardFile)
            apply(mode)
        }
        .onChange(of: mode) { _, new in apply(new) }
        .onAppear { Self.openCount += 1 }
        .onDisappear {
            Self.openCount -= 1
            nearby.stop()
            restoreBrightness()
        }
        // 開いている間に届いた名刺のリンク・名刺ファイルは、この画面の中で受け取る。
        .imasErrorAlert(String(localized: L10n.ProducerCard.exchangeFileFailed), message: $shareError)
        .onReceive(NotificationCenter.default.publisher(for: .producerCardIncoming)) { note in
            guard let incoming = note.object as? IncomingProducerCard else { return }
            path = [incoming]
        }
    }

    // MARK: - 見せる

    @ViewBuilder
    private var showSection: some View {
        if let myCard {
            VStack(alignment: .leading, spacing: DS.Space.gapLoose) {
                ImasQRCode(text: myCard.url, caption: caption(myCard))
                if let lastReceived {
                    ImasNotice(kind: .success, title: String(localized: L10n.ProducerCard.exchangeReceived(name: lastReceived)),
                               message: String(localized: L10n.ProducerCard.exchangeReceivedMessage))
                }
                ImasNote(String(localized: L10n.ProducerCard.exchangeNote))
                ImasCardList {
                    Button { shareCardFile(myCard) } label: {
                        ImasNavRow(title: String(localized: L10n.ProducerCard.exchangeSendFile), subtitle: String(localized: L10n.ProducerCard.exchangeSendFileDetail),
                                   systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(.imasRow)
                    .environment(\.imasRowPosition, .first)
                }
            }
        } else {
            ImasCard {
                ImasEmptyState(systemImage: "person.text.rectangle", title: String(localized: L10n.ProducerCard.mineEmptyTitle),
                               message: String(localized: L10n.ProducerCard.exchangeNoCard))
            }
        }
    }

    private func shareCardFile(_ myCard: EncodedProducerCard) {
        guard let data = myFile ?? ProducerCardAssembler.myCardFile(myCard) else {
            shareError = String(localized: L10n.ProducerCard.exchangeBuildFailed)
            return
        }
        do {
            let url = try ProducerCardAssembler.writeShareFile(data, card: myCard.card)
            AppAnalytics.tap("producer_card.share_file")
            SystemShare.present(items: [url])
        } catch {
            shareError = error.localizedDescription
        }
    }

    private func caption(_ myCard: EncodedProducerCard) -> String {
        var parts = [myCard.card.name]
        if !myCard.card.oshiIdolIds.isEmpty { parts.append(String(localized: L10n.ProducerCard.exchangeOshiCount(count: myCard.card.oshiIdolIds.count))) }
        if let shows = myCard.card.showCount { parts.append(String(localized: L10n.ProducerCard.statShowsValue(shows: shows.formatted()))) }
        return parts.joined(separator: " · ")
    }

    // MARK: - 読む

    @ViewBuilder
    private var readSection: some View {
        VStack(alignment: .leading, spacing: DS.Space.gapLoose) {
            if CardQRScanner.isAvailable {
                ImasCameraFrame {
                    CardQRScanner { text in handleScan(text) }
                }
                ImasNote(String(localized: L10n.ProducerCard.exchangeScanNote))
            } else {
                ImasCard {
                    ImasEmptyState(systemImage: "camera", title: String(localized: L10n.ProducerCard.exchangeNoCamera),
                                   message: String(localized: L10n.ProducerCard.exchangeNoCameraMessage))
                }
            }
            if let scanNotice {
                ImasNotice(kind: .info, title: scanNotice)
            }
            if let savedNotice {
                ImasNotice(kind: .success, title: savedNotice)
            }
        }
    }

    private func handleScan(_ text: String) {
        guard path.isEmpty else { return }
        switch classifyScannedCode(text: text) {
        case .card(_, let payload):
            scanNotice = nil
            savedNotice = nil
            AppAnalytics.tap("producer_card.scan")
            nearby.startReading(payload: payload, file: myFile)
            // ✓ の後に届いた画像は、しまった名刺に足す (✓ の前は確認の画面が受け取る)。
            nearby.onReceive = { contents in
                if let id = savedIds[contents.payload] {
                    ProducerCardInbox.attachImages(cardId: id, images: contents.images)
                }
            }
            path = [IncomingProducerCard(payload: payload, images: [], via: .cameraQr)]
        case .link:
            scanNotice = String(localized: L10n.ProducerCard.exchangeNotCardLink)
        case .text:
            scanNotice = String(localized: L10n.ProducerCard.exchangeNotCard)
        }
    }

    // MARK: - 切り替え

    private func apply(_ mode: Mode) {
        nearby.stop()
        switch mode {
        case .show:
            guard let myCard else { return }
            raiseBrightness()
            if let myFile {
                nearby.onReceive = { contents in Task { await storeFromReader(contents) } }
                nearby.startShowing(payload: ProducerCardAssembler.payload(of: myCard), file: myFile)
            }
        case .read:
            restoreBrightness()
        }
    }

    /// 読んだ相手が送り返してきた名刺を名刺入れへ (受け取った公演は今日の参加公演)。
    /// 名刺入れの名刺と同じ人か確かめる必要があれば、黙ってしまわず受け取りの確認を開く。
    private func storeFromReader(_ contents: CardFileContents) async {
        if await ProducerCardInbox.samePersonConfirm(payload: contents.payload) != nil {
            if path.isEmpty {
                path = [IncomingProducerCard(payload: contents.payload, images: contents.images, via: .nearby)]
            }
            return
        }
        let record = try? await ProducerCardAssembler.loadMyRecord()
        let showId = record.flatMap { ProducerCardInbox.exchangeShowCandidates(record: $0).first }
        let infos = (try? await AppContainer.shared.producerCards.showInfos(ids: [showId].compactMap { $0 })) ?? [:]
        guard (try? await ProducerCardInbox.store(payload: contents.payload, images: contents.images, source: .app,
                                                  via: .nearby, show: showId.flatMap { infos[$0] })) != nil else { return }
        lastReceived = contents.card.name
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    // MARK: - 画面の明るさ (QR を読みやすく)

    private var screen: UIScreen? {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first?.screen
    }

    private func raiseBrightness() {
        guard let screen, previousBrightness == nil else { return }
        previousBrightness = screen.brightness
        screen.brightness = 1
    }

    private func restoreBrightness() {
        guard let screen, let previous = previousBrightness else { return }
        screen.brightness = previous
        previousBrightness = nil
    }
}

extension Notification.Name {
    /// 交換の画面が開いている間に名刺のリンク・名刺ファイルが届いた (object は `IncomingProducerCard`)。
    static let producerCardIncoming = Notification.Name("producerCardIncoming")
}

/// 受け取りの確認に渡す名刺 (QR・リンク・名刺ファイルのどれから来たか)。
struct IncomingProducerCard: Hashable, Identifiable {

    var id: String { payload }
    let payload: String
    /// 名刺ファイルに入っていた担当の画像。
    let images: [CardFileImage]
    /// 受け取り方 (カメラの QR・リンク・名刺ファイル。近くの端末は同じ人か確かめるときだけ)。
    let via: CardReceiveVia
}
