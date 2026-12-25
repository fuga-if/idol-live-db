import SwiftUI

/// 自分の P名刺。91:55 の名刺 1 枚と、名刺に収まらない詳細 (ひとこと・担当・リンク) を下に並べる。
///
/// 名刺は交換するもの (誰で、どうつながれるか)。記録の数は名刺の下には出さず、裏 (紙の名刺の裏と同じ) と
/// SNS に貼る画像 (見せるもの) に載る。担当と記録の数はアプリの記録から毎回作る。
/// 出し方は 3 つ: 交換する (QR を見せる / 読む・名刺ファイル)・紙に刷る・SNS に貼る画像。それと名刺入れ。
struct MyProducerCardView: View {
    @Environment(\.openURL) private var openURL

    @State private var myCard: MyProducerCard?
    @State private var record: ProducerCardMyRecord?
    @State private var encoded: EncodedProducerCard?
    @State private var directory = ProducerCardDirectory()
    @State private var caseCount = 0
    @State private var loaded = false

    @State private var editing: MyProducerCard?
    /// 持っている名刺を取り込むところから編集を始める。
    @State private var editImportsFace = false
    @State private var showingExchange = false
    @State private var showingPrint = false
    @State private var showingCase = false
    @State private var showingImage = false
    /// P 活動報告の入口 (12 月・1 月はその年、それ以外は参加のある新しい年)。
    @State private var reportEntry: (year: Int, isOffer: Bool)?
    @State private var reportYear: ReportYear?
    @State private var qrMode: QRMode = .exchange
    @State private var portraitURL: URL?
    @State private var face: ProducerCardDisplay.Face?

    struct ReportYear: Identifiable { let id: Int }

    /// 名刺の画面で見せる QR。自分の QR を載せていなければ交換用だけ。
    enum QRMode: Hashable { case exchange, own }

    var body: some View {
        ImasPage {
            if !loaded {
                ImasInlineLoading()
            } else if let encoded {
                let card = cardView(encoded)
                cardSection(encoded, card: card)
                card.details
                if let own = encoded.card.qrUrl {
                    qrSection(encoded, own: own)
                }
                if let reportEntry {
                    reportSection(reportEntry)
                }
                actionsSection
            } else {
                ImasCard {
                    ImasEmptyState(
                        systemImage: "person.text.rectangle",
                        title: String(localized: L10n.ProducerCard.mineEmptyTitle),
                        message: String(localized: L10n.ProducerCard.mineEmptyMessage),
                        actionTitle: String(localized: L10n.ProducerCard.mineCreate),
                        action: {
                            editImportsFace = false
                            editing = myCard ?? .empty()
                        }
                    )
                }
                // 自分で作った名刺 (画像・紙に刷った名刺) を持っている人は、そのまま P名刺にできる。
                ImasCard {
                    Button {
                        editImportsFace = true
                        editing = myCard ?? .empty()
                    } label: {
                        ImasNavRow(title: String(localized: L10n.ProducerCard.mineImport),
                                   subtitle: String(localized: L10n.ProducerCard.mineImportDetail),
                                   systemImage: "square.and.arrow.down", subtitleLineLimit: 2)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .navigationTitle(String(localized: L10n.ProducerCard.title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if encoded != nil {
                ToolbarItem(placement: .topBarTrailing) {
                    ImasToolbarButton(systemImage: "pencil", label: String(localized: L10n.ProducerCard.mineEdit)) {
                        editImportsFace = false
                        editing = myCard ?? .empty()
                    }
                }
            }
        }
        .sheet(item: $editing) { card in
            ProducerCardEditorView(card: card, record: record, importsFace: editImportsFace) { saved in
                // 画像の選択 (大きさ・載せる項目) は画像の画面で書くので、開いた時の古い中身で戻さない。
                let latest = try await AppContainer.shared.producerCards.myCard()
                try await AppContainer.shared.producerCards.saveMyCard(saved.applyingEdit(onto: latest))
                NotificationCenter.default.post(name: .myProducerCardChanged, object: nil)
                await load()
            }
        }
        .sheet(isPresented: $showingExchange) {
            if let encoded {
                ProducerCardExchangeView(myCard: encoded)
            }
        }
        .sheet(isPresented: $showingPrint) {
            if let encoded {
                ProducerCardPrintView(card: encoded, directory: directory)
            }
        }
        .navigationDestination(isPresented: $showingCase) { CardCaseView(openedFromMyCard: true) }
        .navigationDestination(isPresented: $showingImage) { ProducerCardImageView() }
        .task { await load() }
        .task { await loadReportEntry() }
        .fullScreenCover(item: $reportYear) { y in
            YearReportView(initialYear: y.id)
        }
        .onReceive(NotificationCenter.default.publisher(for: .producerCardsChanged)) { _ in
            Task { caseCount = (try? await AppContainer.shared.producerCards.receivedCount()) ?? caseCount }
        }
        .trackScreen("producer_card")
    }

    /// 名刺 1 枚。裏の QR は下の切り替え (交換用の QR / 自分の QR) と同じものを刷る。
    private func cardView(_ encoded: EncodedProducerCard) -> ImasProducerCard {
        let own = qrMode == .own ? encoded.card.qrUrl : nil
        // 称号は QR に載せない間も、自分の名刺の表には出す (`producerCardTitleToEmbed`)。
        var shown = encoded.card
        if shown.title == nil { shown.title = GachaStore.shared.worn?.cardTitle }
        return ProducerCardDisplay.view(
            shown, directory: directory,
            imageURL: { ProducerCardFiles.cardOshiImageURL(idolId: $0) },
            portraitURL: portraitURL,
            portraitSource: ProducerCardFiles.myPhotoSource,
            face: face,
            back: own.map { ProducerCardDisplay.ownQRBack(encoded.card, url: $0) }
                ?? ImasProducerCard.Back(qr: encoded.url, showCount: encoded.card.showCount,
                                         songCount: encoded.card.songCount,
                                         issuedLabel: cardIssuedLabel(issuedOn: encoded.card.issuedOn)),
            showsRecord: false,
            stickers: ProducerCardDisplay.myStickers(),
            onOpenLink: { link in if let url = URL(string: link.url) { openURL(url) } },
            onOpenOshi: nil
        )
    }

    private func cardSection(_ encoded: EncodedProducerCard, card: ImasProducerCard) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.gapLoose) {
            card
            if encoded.card.design == .custom {
                ImasNote(String(localized: L10n.ProducerCard.mineCustomNote))
            }
            if encoded.droppedShows > 0 {
                ImasNote(String(localized: L10n.ProducerCard.mineDroppedShows(count: Int(encoded.droppedShows))))
            }
        }
    }

    /// 交換用の QR (アプリの名刺) と自分の QR を切り替えて見せる。
    private func qrSection(_ encoded: EncodedProducerCard, own: String) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.gapLoose) {
            ImasTabs(options: [QRMode.exchange, .own], selection: $qrMode) {
                $0 == .exchange ? String(localized: L10n.ProducerCard.qrExchange) : String(localized: L10n.ProducerCard.qrOwn)
            }
            switch qrMode {
            case .exchange:
                ImasQRCode(text: encoded.url, caption: String(localized: L10n.ProducerCard.qrExchangeCaption))
            case .own:
                ImasQRCode(text: own, caption: cardQrLinkView(url: own).display, label: String(localized: L10n.ProducerCard.qrOwnCode))
            }
        }
    }

    private func reportSection(_ entry: (year: Int, isOffer: Bool)) -> some View {
        ImasCard {
            Button {
                AppAnalytics.tap("producer_card.year_report")
                reportYear = ReportYear(id: entry.year)
            } label: {
                ImasNavRow(title: entry.isOffer ? String(localized: L10n.ProducerCard.reportLinkYear(year: String(entry.year))) : String(localized: L10n.ProducerCard.reportLink),
                           subtitle: entry.isOffer ? String(localized: L10n.ProducerCard.reportLinkDetail)
                                                   : String(localized: L10n.ProducerCard.reportLinkDetailPast),
                           systemImage: "book.pages")
            }
            .buttonStyle(.plain)
        }
    }

    private func loadReportEntry() async {
        if let offer = await YearReportSource.offerYear() {
            reportEntry = (offer, true)
        } else if let latest = await YearReportSource.years().first {
            reportEntry = (latest, false)
        }
    }

    private var actionsSection: some View {
        ImasSection(String(localized: L10n.ProducerCard.mineActions)) {
            ImasCardList {
                Button {
                    AppAnalytics.tap("producer_card.exchange")
                    showingExchange = true
                } label: {
                    ImasNavRow(title: String(localized: L10n.ProducerCard.mineExchange), subtitle: String(localized: L10n.ProducerCard.mineExchangeDetail),
                               systemImage: "qrcode")
                }
                .buttonStyle(.imasRow)
                .environment(\.imasRowPosition, .first)
                Button { showingPrint = true } label: {
                    ImasNavRow(title: String(localized: L10n.ProducerCard.printTitle), subtitle: String(localized: L10n.ProducerCard.minePrintDetail),
                               systemImage: "printer")
                }
                .buttonStyle(.imasRow)
                .environment(\.imasRowPosition, .following)
                Button { showingImage = true } label: {
                    ImasNavRow(title: String(localized: L10n.ProducerCard.imageTitle), subtitle: String(localized: L10n.ProducerCard.mineImageDetail),
                               systemImage: "doc.richtext")
                }
                .buttonStyle(.imasRow)
                .environment(\.imasRowPosition, .following)
                Button { showingCase = true } label: {
                    ImasNavRow(title: String(localized: L10n.ProducerCard.caseTitle), subtitle: String(localized: L10n.ProducerCard.mineCaseDetail),
                               systemImage: "tray.full", value: String(localized: L10n.ProducerCard.count(count: caseCount)))
                }
                .buttonStyle(.imasRow)
                .environment(\.imasRowPosition, .following)
            }
        }
    }

    private func load() async {
        let store = AppContainer.shared.producerCards
        myCard = try? await store.myCard()
        caseCount = (try? await store.receivedCount()) ?? 0
        if let rec = try? await ProducerCardAssembler.loadMyRecord() {
            record = rec
        }
        ProducerCardFiles.removeLegacyProfileSheetPhoto()
        portraitURL = ProducerCardFiles.myPhotoURL
        face = ProducerCardDisplay.myFace()
        if let myCard, let record, let enc = ProducerCardAssembler.encode(card: myCard, record: record) {
            encoded = enc
            directory = await ProducerCardDirectory.load(
                idolIds: enc.card.oshiIdolIds, showIds: [enc.card.nextShowId].compactMap { $0 })
        } else {
            encoded = nil
        }
        loaded = true
    }
}

extension MyProducerCard: Identifiable {}
