import os
import SwiftUI

/// 公演の画面の「公演情報」タブ。
///
/// その日の公演のこと (会場・キャパ・配信・日付・チケットの価格) と、ライブ全体のこと
/// (記事・数・チケット受付・投票・衣装・円盤・ブランドと年度) を 1 枚に並べる。
/// 以前はセトリの画面の「情報」とライブの画面の「情報」に分かれていた。
struct ShowPageInfoPanel: View {
    let event: Event
    let show: Show
    let eventVM: EventDetailViewModel
    /// その公演の券種 (マスタ)。
    let tickets: [ShowTicket]
    let venueDirectory: VenueDirectory
    var seed: String?
    var brandSeed: String?
    /// 遷移の単一窓口 (親が sheet か push かを決める)。
    let go: (DetailDestination) -> Void

    @Environment(\.colorScheme) private var scheme
    /// チケット受付の編集対象 (nil = 非表示)。
    @State private var editTicketSale: TicketSale?
    @State private var showTicketSaleCreate = false
    /// 未ログイン時のログイン誘導。ログイン後に `pendingIntent` を再開する。
    @State private var showLoginPrompt = false
    @State private var pendingIntent: EditIntent?

    private enum EditIntent: Equatable {
        case editTicketSale(TicketSale)
        case createTicketSale
    }

    private var isFutureEvent: Bool { eventVM.hero?.isUpcoming ?? false }

    /// イベントの年 (最初の公演日から)。
    private var firstShowYear: Int? {
        guard let first = eventVM.shows.first, first.date.count >= 4 else { return nil }
        return Int(first.date.prefix(4))
    }

    /// 円盤を持っている印 (ライブに付ける)。始まったライブだけ出す (規則はコア)。
    private var ownsDisc: Binding<Bool> {
        Binding(
            get: { UserMarkService.shared.bool(.owned, entity: .event, id: event.id) },
            set: { value in
                AppAnalytics.tap("show_page.disc_owned")
                do {
                    try UserMarkService.shared.setBool(.owned, entity: .event, id: event.id, value: value)
                } catch {
                    LocalWriteFailure.report(error, action: String(localized: L10n.Events.writeOwnedDisc))
                }
            }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.screen) {
            showSection

            if !tickets.isEmpty {
                VStack(alignment: .leading, spacing: DS.Space.gapTight) {
                    ImasSectionHeader(String(localized: L10n.Calendar.ticketTitle), style: .small)
                    ImasPriceList(rows: priceRows)
                }
                .padding(.horizontal, DS.Space.screen)
            }

            ArticleReadingSection(targetType: "event", targetId: event.id, title: event.name, navigate: go)
                .padding(.horizontal, DS.Space.screen)

            if let stats = eventVM.stats {
                ImasStatGrid(columns: 2) {
                    ImasStatTile(systemImage: "music.mic", value: "\(stats.showCount)", label: String(localized: L10n.Calendar.filterShow), seed: seed, brand: brandSeed)
                    ImasStatTile(systemImage: "music.note.list", value: "\(stats.totalSongs)", label: String(localized: L10n.Events.infoTotalSongs), seed: seed, brand: brandSeed)
                    ImasStatTile(systemImage: "music.note", value: "\(stats.uniqueSongs)", label: String(localized: L10n.Events.infoUniqueSongs), seed: seed, brand: brandSeed)
                    ImasStatTile(systemImage: "person.2", value: "\(stats.castCount)", label: String(localized: L10n.Events.infoCast), seed: seed, brand: brandSeed)
                }
                .padding(.horizontal, DS.Space.screen)
            }

            ticketInfoSection

            // このライブ (と各公演) が主役のみんなの投票。
            PollSubjectSection(subjects: [PollSubject(kind: .event, id: event.id)]
                               + eventVM.shows.map { PollSubject(kind: .show, id: $0.id) })
                .padding(.horizontal, DS.Space.screen)

            // 衣装。行は衣装単位で、押すとイベントをまたいだ着用公演へ。
            if let costumes = eventVM.costumes {
                EventCostumesSection(costumes: costumes, seed: seed, brand: brandSeed) {
                    go(.costume($0))
                }
            }

            // 映像円盤 (BD/DVD)。円盤 1 タイトルの表があるライブはその一覧、無くてもライブ単位の印は付けられる。
            EventReleasesSection(eventId: event.id, seed: seed, brand: brandSeed)
            if eventVM.offersViewingMarks {
                ImasCardList {
                    ImasToggleRow(title: String(localized: L10n.Events.infoOwnsDisc), systemImage: "opticaldisc", isOn: ownsDisc)
                }
                .padding(.horizontal, DS.Space.screen)
            }

            // ブランド / 年度
            ImasCardList {
                if let brand = eventVM.brand {
                    Button {
                        go(.filteredEvents(.brand(id: brand.id, label: brand.shortName)))
                    } label: {
                        ImasValueRow(key: String(localized: L10n.Events.infoBrand), value: brand.shortName, isLink: true)
                    }
                    .buttonStyle(.plain)
                }
                if let year = firstShowYear {
                    Button {
                        go(.filteredEvents(.year(year)))
                    } label: {
                        ImasValueRow(key: String(localized: L10n.Events.infoYear), value: String(localized: L10n.Events.infoYearValue(year: String(year))), isLink: true)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, DS.Space.screen)
        }
        .sheet(item: $editTicketSale, onDismiss: { Task { await eventVM.reloadTicketSales(eventId: event.id) } }) { sale in
            TicketSaleEditView(ticketSale: sale, eventShows: eventVM.shows)
        }
        .sheet(isPresented: $showTicketSaleCreate, onDismiss: { Task { await eventVM.reloadTicketSales(eventId: event.id) } }) {
            TicketSaleEditView(newSaleEventId: event.id, eventShows: eventVM.shows, suggestedSortOrder: eventVM.ticketSales.count)
        }
        .sheet(isPresented: $showLoginPrompt) {
            LoginToEditSheet(onSignedIn: { resumePendingIntent() })
        }
    }

    // MARK: - その日の公演

    /// 会場・キャパ・配信・日付。
    private var showSection: some View {
        ImasCardList {
            // 会場は ID で持つ。表示は公演日時点の名前 (改名前の公演は当時名)。
            if let venueLabel = venueDirectory.displayName(for: show) {
                if let vid = show.venueId {
                    Button { go(.filteredShows(.venue(vid))) } label: {
                        ImasValueRow(key: String(localized: L10n.Events.infoVenue), value: venueLabel, isLink: true)
                    }
                    .buttonStyle(.plain)
                } else {
                    ImasValueRow(key: String(localized: L10n.Events.infoVenue), value: venueLabel)
                }
                ImasRowDivider(inset: DS.Space.rowH)
            }
            // キャパが分かる会場では規模も出す (ホール指定があればホール側を優先)。
            if let cap = venueDirectory.capacity(for: show) {
                ImasValueRow(key: String(localized: L10n.Events.infoCapacity), value: String(localized: L10n.Events.infoCapacityValue(count: cap.formatted(.number.grouping(.automatic)))), monospaced: true)
                ImasRowDivider(inset: DS.Space.rowH)
            }
            if let stream = show.streamPlatform, !stream.isEmpty {
                ImasValueRow(key: String(localized: L10n.Events.infoStream), value: stream)
                ImasRowDivider(inset: DS.Space.rowH)
            }
            Button { go(.filteredShows(.date(show.date))) } label: {
                ImasValueRow(key: String(localized: L10n.Events.infoDate), value: show.date, isLink: true)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, DS.Space.screen)
    }

    /// チケット価格の表。価格帯 (複数券種) は内訳行を従える。並びと価格帯の作り方は
    /// コア (`domain/ticket_prices.rs`) 一本、ここは `ImasPriceList.Row` に写すだけ。
    private var priceRows: [ImasPriceList.Row] {
        var rows: [ImasPriceList.Row] = []
        for range in ticketPriceRanges(tickets: tickets) {
            if range.count > 1 {
                rows.append(ImasPriceList.Row(
                    id: "range-\(range.kind)",
                    label: ticketKindLabel(kind: range.kind),
                    amount: range.label,
                    note: range.hasEstimate ? String(localized: L10n.Events.infoPriceEstimated) : nil
                ))
            }
            for ticket in ticketsForKind(tickets: tickets, kind: range.kind) {
                let label = range.count > 1
                    ? (ticket.isEstimate ? String(localized: L10n.Events.infoTicketEstimated(name: ticket.name)) : ticket.name)
                    : "\(ticketKindLabel(kind: range.kind))・\(ticket.name)"
                // 配信の視聴期間の注記 (公開中/終了などの判定と文言はコア)。
                let archive = ticketArchive(ticket: ticket, nowEpochSeconds: Int64(Date().timeIntervalSince1970))
                rows.append(ImasPriceList.Row(
                    id: ticket.id, label: label, amount: formatYen(amount: ticket.price),
                    note: archive?.note,
                    indented: range.count > 1
                ))
            }
        }
        return rows
    }

    // MARK: - チケット受付

    /// チケット情報セクション: 受付 (`ticket_sales`) の一覧 + イベント全体の案内 URL。
    /// 受付の判定・並び・表示文字列はすべて共有コアの `TicketSale` (射影) が決め切って返す。
    @ViewBuilder
    private var ticketInfoSection: some View {
        let hasGuideUrl = URL.safeHTTP(string: event.ticketUrl) != nil
        if !eventVM.ticketSales.isEmpty || hasGuideUrl || isFutureEvent {
            VStack(alignment: .leading, spacing: DS.Space.gapTight) {
                ImasSectionHeader(String(localized: L10n.Events.infoSales), style: .small)
                    .padding(.horizontal, DS.Space.screen)

                if eventVM.ticketSales.isEmpty {
                    ImasCardList {
                        ImasNote(String(localized: L10n.Events.infoSalesEmpty))
                            .padding(.horizontal, DS.Space.rowH)
                            .padding(.vertical, DS.Space.rowVCompact)
                    }
                    .padding(.horizontal, DS.Space.screen)
                } else {
                    ImasCardList {
                        ForEach(Array(eventVM.ticketSales.enumerated()), id: \.element.id) { index, sale in
                            if index > 0 { ImasRowDivider(inset: DS.Space.rowH) }
                            ticketSaleRow(sale)
                        }
                    }
                    .padding(.horizontal, DS.Space.screen)

                    if EditPermission.showEditAffordance {
                        ImasActionRow(title: String(localized: L10n.Events.infoSalesAdd), systemImage: "plus.circle") {
                            start(.createTicketSale)
                        }
                        .padding(.horizontal, DS.Space.screen)
                    }
                }
                if eventVM.ticketSales.isEmpty, EditPermission.showEditAffordance {
                    ImasActionRow(title: String(localized: L10n.Events.infoSalesAdd), systemImage: "plus.circle") {
                        start(.createTicketSale)
                    }
                    .padding(.horizontal, DS.Space.screen)
                }

                if let url = URL.safeHTTP(string: event.ticketUrl) {
                    Link(destination: url) {
                        ImasNavRow(title: String(localized: L10n.Events.infoOpenOfficialTicket), systemImage: "ticket", iconTone: .themed)
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, DS.Space.screen)
                }
            }
        }
    }

    /// 受付 1 件ぶんの行: 段階の札 + 受付名・種別 + 期間/当落 + 対象公演 + 申込リンク。
    ///
    /// M8: 以前は行全体が `Button` で、その `label` の中に申込リンクの `Link` が入れ子に
    /// なっていた。SwiftUI では外側の `Button` がタップを取ってしまい、申込リンクが実質
    /// 押せなくなる。編集への導線は行末の別ボタン (chevron) に分け、`Link` は
    /// どの `Button` の外にも置く。
    @ViewBuilder
    private func ticketSaleRow(_ sale: TicketSale) -> some View {
        let application = UserMarkService.shared.ticketApplication(saleId: sale.id)
        VStack(alignment: .leading, spacing: DS.Space.gapTight) {
            HStack(alignment: .firstTextBaseline, spacing: DS.Space.gapTight) {
                ImasBadge(text: sale.stageLabel, kind: stageBadgeKind(sale.stage))
                if let application {
                    ImasBadge(text: ticketApplicationLabel(kind: sale.kind, application: application),
                              kind: ticketApplicationBadgeKind(application))
                }
                Text(sale.kindLabel).imasText(.meta)
                Spacer()
                if EditPermission.showEditAffordance {
                    Button {
                        start(.editTicketSale(sale))
                    } label: {
                        ImasRowChevron()
                    }
                    .buttonStyle(.plain)
                }
            }
            Text(sale.name).imasText(.rowTitle)
            if let period = sale.periodLabel {
                Text(period).imasText(.note)
            }
            if let result = sale.resultLabel {
                Text(String(localized: L10n.Events.infoLotteryResult(date: result))).imasText(.note)
            }
            if !sale.showLabels.isEmpty {
                Text(String(localized: L10n.Events.infoSaleTarget(shows: sale.showLabels.joined(separator: "・")))).imasText(.meta)
            }
            if let url = URL.safeHTTP(string: sale.url) {
                Link(destination: url) {
                    HStack(spacing: DS.Space.gapTight) {
                        Image(systemName: "arrow.up.right.square").font(ImasTextRole.note.font)
                        Text(String(localized: L10n.Events.infoOpenSale))
                    }
                    .imasText(.note, color: seedAccent)
                }
            }
            ticketApplicationMenu(sale, current: application)
        }
        .padding(.horizontal, DS.Space.rowH)
        .padding(.vertical, DS.Space.gap)
        .contentShape(Rectangle())
    }

    /// 自分の申込の記録を付ける口。選べる段階 (当選・落選は当落発表の日から) はコアが決める。
    /// 端末にだけ残る本人の記録なので、ログインは要らない。
    private func ticketApplicationMenu(_ sale: TicketSale, current: TicketApplication?) -> some View {
        let choices = ticketApplicationChoices(
            kind: sale.kind, stage: sale.stage, resultAt: sale.resultAt, nowEpochSeconds: JSTDay.nowEpochSeconds()
        )
        return Menu {
            ForEach(choices, id: \.self) { choice in
                Button {
                    setTicketApplication(sale, choice)
                } label: {
                    if choice == current {
                        Label(ticketApplicationLabel(kind: sale.kind, application: choice), systemImage: "checkmark")
                    } else {
                        Text(ticketApplicationLabel(kind: sale.kind, application: choice))
                    }
                }
            }
            if current != nil {
                Button(String(localized: L10n.Events.infoRecordRemove), role: .destructive) { setTicketApplication(sale, nil) }
            }
        } label: {
            HStack(spacing: DS.Space.gapTight) {
                Image(systemName: current == nil ? "ticket" : "ticket.fill").font(ImasTextRole.note.font)
                Text(current == nil ? String(localized: L10n.Events.infoRecordAdd) : String(localized: L10n.Events.infoRecordChange))
            }
            .imasText(.note, color: seedAccent)
        }
        .sensoryFeedback(.selection, trigger: current)
    }

    private func setTicketApplication(_ sale: TicketSale, _ application: TicketApplication?) {
        do {
            try UserMarkService.shared.setTicketApplication(saleId: sale.id, application)
        } catch {
            Logger.database.error("save_failed ticket_application: \(error.localizedDescription)")
        }
    }

    /// 申込の記録の札。当選は自分の記録の塗り (§10.1 `.positive` が当選を例示)、落選は薄字、
    /// 申込済みは結果を待つ灰の線。
    private func ticketApplicationBadgeKind(_ application: TicketApplication) -> ImasBadge.Kind {
        switch application {
        case .applied: return .guest
        case .won: return .positive
        case .lost: return .negative
        }
    }

    /// 段階の札の種類。受付中/結果待ちは「墨の線」(§10.1 `.attention` が受付中を例示)、
    /// 受付前/終了は「灰」(`.neutral` が終了・未定を例示)。色の数を増やさない。
    private func stageBadgeKind(_ stage: TicketSaleStage) -> ImasBadge.Kind {
        switch stage {
        case .open, .awaitingResult: return .attention
        case .upcoming, .ended: return .neutral
        }
    }

    private var seedAccent: Color {
        ImasTheme.derive(seed: seed, brand: brandSeed, scheme: scheme).accent
    }

    // MARK: - Intent

    /// 編集 / 作成を始める。ログイン済みなら即 sheet、未ログインならログイン誘導 → ログイン後に再開。
    private func start(_ intent: EditIntent) {
        guard EditPermission.canEdit else {
            pendingIntent = intent
            showLoginPrompt = true
            return
        }
        present(intent)
    }

    private func resumePendingIntent() {
        guard let intent = pendingIntent, EditPermission.canEdit else {
            pendingIntent = nil
            return
        }
        pendingIntent = nil
        present(intent)
    }

    private func present(_ intent: EditIntent) {
        switch intent {
        case .editTicketSale(let sale): editTicketSale = sale
        case .createTicketSale: showTicketSaleCreate = true
        }
    }
}
