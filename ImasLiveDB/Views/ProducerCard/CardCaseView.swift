import SwiftUI

/// 名刺入れ。受け取った名刺を、受け取った公演ごと (公演の半券の下) に束ねて新しい順に並べる。
///
/// 束ね方・並び順はコア (`cardCaseSections`)。同じ人と何度か会っていれば、会った記録ごとにその公演の束に出る
/// (公演ごとに誰と会ったかが分かるように。名刺の中身は 1 枚で、いちばん新しいもの)。行頭の帯は相手の担当の色、
/// 自分と担当が同じなら朱の札「担当被り」。会場で交換した記録は朱の線の札「会場で交換」、2 回目からは「2回目」
/// (札と回数はコアの `cardMeetingViews`)。行は右に引くとメモ、左に引くと削除。
/// 一番上 (名刺が無くても) にすれちがいモードの行 (様子の文言はコアの `streetpassStatus`、右にオン/オフ)。
///
/// ⚠️ 行のスワイプを効かせるため **List** で組む。
struct CardCaseView: View {
    @Environment(\.dismiss) private var dismiss
    /// 自分の名刺の画面から来た。すれちがいの行から自分の名刺へは、積み直さずに戻る。
    var openedFromMyCard = false

    @State private var cards: [ReceivedProducerCard] = []
    @State private var decoded: [String: ProducerCard] = [:]
    @State private var sections: [CardCaseSection] = []
    /// 束の行 (会った記録の id) → 会った記録。記録の無い名刺は名刺の id のまま (記録は nil)。
    @State private var meetings: [String: CardMeetingView] = [:]
    @State private var directory = ProducerCardDirectory()
    @State private var myOshi: Set<String> = []
    @State private var myCard: EncodedProducerCard?
    @State private var loaded = false

    @State private var openCard: ReceivedProducerCard?
    @State private var memoTarget: ReceivedProducerCard?
    @State private var showingExchange = false
    @State private var showingPaper = false
    @State private var showingMyCard = false
    @State private var streetPass = AppContainer.shared.streetPass
    @State private var error: String?

    var body: some View {
        List {
            if loaded {
                streetPassRow
            }
            if !loaded {
                ImasInlineLoading().padding(.vertical, DS.Space.section).plainRow(background: DS.bg)
            } else if cards.isEmpty {
                ImasEmptyState(
                    systemImage: "tray",
                    title: String(localized: L10n.ProducerCard.caseEmptyTitle),
                    message: String(localized: L10n.ProducerCard.caseEmptyMessage),
                    actionTitle: String(localized: L10n.ProducerCard.actionScanQr),
                    action: { showingExchange = true }
                )
                .plainRow(background: DS.bg)
            } else {
                ImasListSummary(count: cards.count, unit: String(localized: L10n.ProducerCard.caseUnit))
                    .plainRow(background: DS.bg)
                ForEach(sections, id: \.self) { section in
                    sectionHeader(section)
                    ForEach(section.entryIds, id: \.self) { id in
                        let meeting = meetings[id]
                        if let card = cards.first(where: { $0.id == (meeting?.cardId ?? id) }) {
                            row(card, meeting: meeting)
                        }
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(DS.bg.ignoresSafeArea())
        .navigationTitle(String(localized: L10n.ProducerCard.caseTitle))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button { showingExchange = true } label: { Label(String(localized: L10n.ProducerCard.actionScanQr), systemImage: "qrcode.viewfinder") }
                    Button { showingPaper = true } label: { Label(String(localized: L10n.ProducerCard.caseImportPaper), systemImage: "camera") }
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel(String(localized: L10n.ProducerCard.caseAddA11y))
            }
        }
        .navigationDestination(item: $openCard) { card in
            ReceivedCardDetailView(cardId: card.id)
        }
        .navigationDestination(isPresented: $showingMyCard) { MyProducerCardView() }
        .sheet(item: $memoTarget) { card in
            CardMemoEditorView(card: card)
        }
        .sheet(isPresented: $showingExchange) {
            ProducerCardExchangeView(myCard: myCard, initialMode: .read)
        }
        .sheet(isPresented: $showingPaper) {
            PaperCardImportView()
        }
        .imasErrorAlert(String(localized: L10n.ProducerCard.caseDeleteFailed), message: $error)
        .task { await load() }
        .onReceive(NotificationCenter.default.publisher(for: .producerCardsChanged)) { _ in
            Task { await load() }
        }
        .trackScreen("card_case")
    }

    // MARK: - すれちがい

    /// すれちがいモードの行。自分の名刺が無いときは切替を出さず、押すと自分の名刺の画面へ。
    @ViewBuilder
    private var streetPassRow: some View {
        let status = streetPass.status
        let row = ImasRow(
            title: status.title,
            subtitle: status.detail,
            leading: .icon("dot.radiowaves.left.and.right", tone: .solid),
            trailing: streetPass.hasCard ? .toggle(streetPassToggle) : .none,
            subtitleLineLimit: 3
        ) {
            if let hint = status.hint {
                Text(hint).imasText(.note)
            }
        }
        Group {
            if streetPass.hasCard {
                row
            } else {
                Button {
                    if openedFromMyCard { dismiss() } else { showingMyCard = true }
                } label: { row }
                    .buttonStyle(.imasRow)
            }
        }
        .listRowInsets(EdgeInsets(top: 0, leading: DS.Space.screen, bottom: 0, trailing: DS.Space.screen))
        .listRowBackground(DS.surface)
        .listRowSeparatorTint(DS.sep)
    }

    private var streetPassToggle: Binding<Bool> {
        Binding(
            get: { streetPass.isOn },
            set: { on in
                AppAnalytics.tap(on ? "producer_card.streetpass_on" : "producer_card.streetpass_off")
                if on {
                    Task { await streetPass.turnOn() }
                } else {
                    streetPass.turnOff()
                }
            }
        )
    }

    // MARK: - 束の頭 (公演の半券)

    @ViewBuilder
    private func sectionHeader(_ section: CardCaseSection) -> some View {
        let show = section.showId.flatMap { directory.shows[$0] }
        let count = String(localized: L10n.ProducerCard.count(count: section.entryIds.count))
        ImasStubRow(
            date: ImasStubDate(section.date),
            title: show?.label ?? String(localized: L10n.ProducerCard.caseNoShow),
            subtitle: [show?.venue, count].compactMap { $0 }.joined(separator: " · ")
        )
        .imasStubListRow(index: 0, count: 1)
        .padding(.top, DS.Space.gapLoose)
        .accessibilityAddTraits(.isHeader)
    }

    // MARK: - 行

    private func row(_ card: ReceivedProducerCard, meeting: CardMeetingView?) -> some View {
        let content = decoded[card.id]
        let lead = content?.oshiIdolIds.compactMap { directory.idols[$0] }.first
        let brand = lead.flatMap { directory.brands[$0.brandId] }
        let shared = content.map { !Set($0.oshiIdolIds).isDisjoint(with: myOshi) } ?? false
        let oshiIcon = lead.map {
            ImasRowPortraitOshi(label: $0.shortName, seed: $0.color, brand: brand?.color,
                                imageURL: ProducerCardFiles.oshiImageURL(cardId: card.id, idolId: $0.id))
        }
        // 自作の名刺の画像があればその小さな見本、名刺の写真があれば証明写真の枠 (どちらも右下に
        // 担当のアイコンを重ねる)、無ければ担当のアイコン。
        let leading: ImasRowLeading
        if let content, let face = ProducerCardDisplay.receivedFace(cardId: card.id),
           ProducerCardDisplay.design(content, face: face).usesFaceImage {
            leading = .cardFace(face.front, oshi: oshiIcon)
        } else if let portrait = ProducerCardFiles.cardPhotoURL(cardId: card.id) {
            leading = .portrait(portrait, round: ProducerCardFiles.cardPhotoRound(cardId: card.id), oshi: oshiIcon)
        } else if let oshiIcon {
            leading = .avatar(label: oshiIcon.label, seed: oshiIcon.seed, brand: oshiIcon.brand,
                              imageURL: oshiIcon.imageURL, isPick: true)
        } else {
            leading = .icon(card.sourceValue == .paper ? "doc.text.image" : "person.text.rectangle", tone: .neutral)
        }
        var subtitle = content.map { ProducerCardDisplay.summaryLine($0, directory: directory) } ?? ""
        if card.sourceValue == .paper { subtitle = subtitle.isEmpty ? String(localized: L10n.ProducerCard.paper) : String(localized: L10n.ProducerCard.casePaperWithSummary(summary: subtitle)) }
        return Button {
            openCard = card
        } label: {
            ImasRow(
                title: content?.name ?? String(localized: L10n.ProducerCard.caseUnreadable),
                subtitle: subtitle.isEmpty ? nil : subtitle,
                leading: leading,
                leadBar: lead.map { ImasRowLeadBar(seed: $0.color, brand: brand?.color) },
                trailing: shared ? .badge(ImasBadge(text: String(localized: L10n.ProducerCard.caseSharedOshi), kind: .new)) : .none
            ) {
                if meeting?.badge != nil || meeting?.ordinalLabel != nil {
                    HStack(spacing: DS.Space.gapTight) {
                        if let badge = meeting?.badge { ImasBadge(text: badge, kind: .positive) }
                        if let ordinal = meeting?.ordinalLabel { ImasBadge(text: ordinal) }
                    }
                }
                if let memo = card.memo, !memo.isEmpty {
                    Text(memo).imasText(.note).lineLimit(1)
                }
            }
        }
        .buttonStyle(.imasRow)
        .listRowInsets(EdgeInsets(top: 0, leading: DS.Space.screen, bottom: 0, trailing: DS.Space.screen))
        .listRowBackground(DS.surface)
        .listRowSeparatorTint(DS.sep)
        .imasSwipe(
            leading: [ImasSwipeAction(.memo, title: String(localized: L10n.ProducerCard.memo)) { memoTarget = card }],
            trailing: [ImasSwipeAction(.delete, title: String(localized: L10n.ProducerCard.actionDelete)) { Task { await delete(card) } }]
        )
    }

    // MARK: - 読み書き

    private func load() async {
        let store = AppContainer.shared.producerCards
        let all = (try? await store.receivedCards()) ?? []
        var map: [String: ProducerCard] = [:]
        for card in all { if let c = card.card { map[card.id] = c } }
        // 束の行は会った記録ごと (記録の無い名刺は名刺の行から)。
        let views = cardMeetingViews(meetings: ((try? await store.meetings(cardId: nil)) ?? []).map(\.record))
        let met = Set(views.map(\.cardId))
        let entries = views.map {
            CardCaseEntry(id: $0.id, showId: $0.showId, showDate: $0.showDate, receivedAt: $0.metAt)
        } + all.filter { !met.contains($0.id) }.map {
            CardCaseEntry(id: $0.id, showId: $0.showId, showDate: $0.showDate, receivedAt: $0.receivedAt)
        }
        let record = try? await ProducerCardAssembler.loadMyRecord()
        await streetPass.refresh()
        let built = cardCaseSections(entries: entries)
        let idolIds = map.values.flatMap(\.oshiIdolIds)
        directory = await ProducerCardDirectory.load(idolIds: idolIds, showIds: built.compactMap(\.showId))
        myOshi = Set(record?.oshiIds ?? [])
        if myCard == nil, let mine = try? await store.myCard(), let record {
            myCard = ProducerCardAssembler.encode(card: mine, record: record)
        }
        cards = all
        meetings = Dictionary(views.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        decoded = map
        sections = built
        loaded = true
    }

    private func delete(_ card: ReceivedProducerCard) async {
        do {
            try await ProducerCardInbox.delete(card)
        } catch {
            self.error = error.localizedDescription
        }
    }
}

/// 受け取った名刺のメモ。
struct CardMemoEditorView: View {
    @Environment(\.dismiss) private var dismiss
    let card: ReceivedProducerCard

    @State private var memo: String
    @State private var isSaving = false
    @State private var error: String?

    init(card: ReceivedProducerCard) {
        self.card = card
        _memo = State(initialValue: card.memo ?? "")
    }

    var body: some View {
        NavigationStack {
            ImasFormPage {
                ImasFormCard {
                    ImasFormTextArea(label: String(localized: L10n.ProducerCard.memo), text: $memo, prompt: String(localized: L10n.ProducerCard.memoPrompt), autofocus: true)
                }
                ImasNote(String(localized: L10n.ProducerCard.memoPrivateNote))
            }
            .navigationTitle(card.card?.name ?? String(localized: L10n.ProducerCard.memo))
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.edit(canSave: !isSaving, onCancel: { dismiss() }, onSave: { Task { await save() } }))
            .imasSavingOverlay(isSaving, label: String(localized: L10n.Common.statusSaving))
            .imasErrorAlert(String(localized: L10n.ProducerCard.memoSaveFailed), message: $error)
        }
    }

    private func save() async {
        isSaving = true
        defer { isSaving = false }
        var updated = card
        let trimmed = memo.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.memo = trimmed.isEmpty ? nil : trimmed
        do {
            try await ProducerCardInbox.update(updated)
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
