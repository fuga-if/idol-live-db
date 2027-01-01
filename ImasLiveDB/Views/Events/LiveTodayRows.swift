import os
import SwiftUI

/// 本日開催のタブが要る読み物 (セトリ・出演・会場)。公演ごとに持ち、出ている公演のぶんだけ読む。
@MainActor
@Observable
final class LiveTodayModel {
    private(set) var setlists: [String: SetlistViewModel] = [:]
    private(set) var cast: [String: [Idol]] = [:]
    private(set) var venues: VenueDirectory = .empty

    /// 盤面に出ている公演のうち、まだ読んでいないものを読む。
    func load(_ boards: [TodayLiveBoard], shows: [String: Show], nameMode: PerformerNameMode) async {
        guard !boards.isEmpty else { return }
        let reading = AppContainer.shared.showReading
        if venues.venues.isEmpty { venues = (try? await reading.venueDirectory()) ?? .empty }
        for board in boards {
            if let id = board.castShowId, cast[id] == nil {
                do {
                    cast[id] = try await reading.showCastIdols(showId: id)
                } catch {
                    Logger.database.error("load_failed today_cast: \(error.localizedDescription)")
                }
            }
            for id in [board.setlist?.showId, board.swapped?.showId].compactMap({ $0 }) where setlists[id] == nil {
                guard let show = shows[id] else { continue }
                let model = SetlistViewModel()
                await model.load(show: show)
                await model.loadRowMeta(showId: id, nameMode: nameMode, displayMode: .normal)
                setlists[id] = model
            }
        }
    }
}

/// 本日開催の 1 まとまり (`List` の行の並び)。何を出すか・文はコア (`TodayLiveBoard`)。
struct LiveTodayRows: View {
    /// 押した先。
    enum Action {
        case event
        case show(Show, ShowPageTab)
        case banner(URL)
        case idol(Idol)
        case reveal(showId: String)
        case login
    }

    let board: TodayLiveBoard
    let event: Event?
    /// パンくずの 1 段目 (合同ライブでは nil)。
    let brandName: String?
    let shows: [String: Show]
    let model: LiveTodayModel
    let report: ShowReportController
    /// 「見ていない」を押した公演 (記録としては「付けていない」と同じ。押したことが分かるよう画面だけで覚える)。
    @Binding var declinedShowIds: Set<String>
    let performerName: PerformerNameMode
    let onAction: (Action) -> Void

    @Environment(\.openURL) private var openURL
    @State private var imageService = CustomImageService.shared

    var body: some View {
        header
        ForEach(board.tickets, id: \.showId) { ticket in
            Button { open(ticket.showId) } label: { dayTicket(ticket) }
                .buttonStyle(.plain)
                .padding(.horizontal, ImasQuiet.groupInset)
                .quietRow(top: ticket.showId == board.tickets.first?.showId ? ImasQuiet.groupTop : DS.Space.gap)
        }
        recordRow
        setlistRows
        swappedRows
        castRow
        preparationRows
        reportRow
        ticketRows
        Color.clear.frame(height: DS.Space.section).quietRow()
    }

    // MARK: - 頭

    @ViewBuilder
    private var header: some View {
        if let banner = EventBannerService.shared.bannerURL(for: board.eventId) {
            Button { onAction(.banner(banner)) } label: { ImasTodayBanner(url: banner) }
                .buttonStyle(.plain)
                .quietRow(top: ImasQuiet.recordTop)
        }
        VStack(alignment: .leading, spacing: ImasQuiet.titleTop) {
            ImasQuietBreadcrumb(crumbs: crumbs)
            Button { onAction(.event) } label: { ImasQuietHeadline(title: board.title) }
                .buttonStyle(.borderless)
        }
        .padding(.horizontal, ImasQuiet.headInset)
        .quietRow(top: ImasQuiet.headTop)
    }

    private var crumbs: [ImasQuietBreadcrumb.Crumb] {
        var result: [ImasQuietBreadcrumb.Crumb] = []
        if let brand = brandName {
            result.append(.init(id: "brand", label: brand) { onAction(.event) })
        }
        if let tour = board.tour {
            result.append(.init(id: "tour", label: tour) { onAction(.event) })
        }
        return result
    }

    private func dayTicket(_ ticket: TodayShowTicket) -> some View {
        ImasDayTicket(
            title: ticket.title, line: ticket.line,
            stub: ticket.stub.map { .init(prefix: $0.prefix, value: $0.value, unit: $0.unit) },
            isUsed: ticket.state == .ended)
    }

    private func open(_ showId: String, tab: ShowPageTab = .setlist) {
        if let show = shows[showId] { onAction(.show(show, tab)) }
    }

    // MARK: - 見た記録

    @ViewBuilder
    private var recordRow: some View {
        if let ask = board.record, let show = shows[ask.showId] {
            ImasQuietGroup {
                ImasQuietChoice(
                    question: ask.question,
                    options: [.init(id: "venue", title: String(localized: L10n.Events.todayRecordVenue)), .init(id: "remote", title: String(localized: L10n.Events.todayRecordRemote)),
                              .init(id: "none", title: String(localized: L10n.Events.todayRecordNone))],
                    selection: selection(ask)
                ) { record($0, show: show) }
            }
            .quietRow(top: ImasQuiet.recordTop)
        }
    }

    private func selection(_ ask: TodayRecordAsk) -> String? {
        switch ask.selected {
        case .venue: return "venue"
        case .remote: return "remote"
        case nil: return declinedShowIds.contains(ask.showId) ? "none" : nil
        }
    }

    private func record(_ choice: String, show: Show) {
        AppAnalytics.tap("live_today.record_\(choice)")
        declinedShowIds.remove(show.id)
        switch choice {
        case "venue":
            // `recordVenue` は座席の下書きも書くので、先に今の座席を入れておく (空で上書きしない)。
            report.seatDraft = UserMarkService.shared.seat(entity: .show, id: show.id) ?? ""
            report.recordVenue(show: show)
        case "remote":
            report.recordRemote(show: show, event: event)
        default:
            report.clearRecord(show: show)
            declinedShowIds.insert(show.id)
        }
    }

    // MARK: - セトリ

    @ViewBuilder
    private var setlistRows: some View {
        if let panel = board.setlist {
            ImasQuietSectionHeader(
                panel.heading,
                actionTitle: panel.showId == nil ? nil : String(localized: L10n.Events.todayOpenShow),
                action: { panel.showId.map { open($0) } }
            )
            .quietRow(top: ImasQuiet.sectionTop, bottom: ImasQuiet.captionGap)
            if let notice = panel.notice {
                ImasQuietGroup {
                    if panel.isHidden, let showId = panel.showId {
                        ImasQuietVeil(message: notice, actionTitle: String(localized: L10n.Events.todayReveal)) {
                            AppAnalytics.tap("live_today.reveal_setlist")
                            onAction(.reveal(showId: showId))
                        }
                    } else {
                        ImasQuietNoteCell(text: notice)
                    }
                }
                .quietRow()
            } else if let showId = panel.showId, let show = shows[showId], let setlist = model.setlists[showId] {
                songRows(setlist.setlist, all: setlist.setlist, model: setlist, show: show, showsLike: true)
            }
        }
    }

    @ViewBuilder
    private var swappedRows: some View {
        if let swapped = board.swapped, let show = shows[swapped.showId], let setlist = model.setlists[swapped.showId] {
            let ids = Set(swapped.setlistItemIds)
            ImasQuietSectionHeader(swapped.heading, actionTitle: swapped.action, action: { open(swapped.showId) })
                .quietRow(top: ImasQuiet.sectionTop, bottom: ImasQuiet.captionGap)
            songRows(setlist.setlist.filter { ids.contains($0.id) }, all: setlist.setlist,
                     model: setlist, show: show, showsLike: false)
        }
    }

    /// 曲の行。番号は抜き出したときも、その公演の曲順のまま。
    private func songRows(_ items: [SetlistRow], all: [SetlistRow], model setlist: SetlistViewModel,
                          show: Show, showsLike: Bool) -> some View {
        let numbers = Dictionary(all.enumerated().map { ($0.element.id, $0.offset + 1) }, uniquingKeysWith: { a, _ in a })
        return ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
            ShowPageSongRow(
                item: item,
                displayNumber: numbers[item.id] ?? index + 1,
                performers: setlist.performersByItemId[item.id] ?? [],
                meta: setlist.rowMetaByItemId[item.id],
                performerName: performerName,
                isCharacterLive: show.isCharacterLive,
                showId: show.id,
                showName: show.name,
                showDate: show.date,
                likeEntry: setlist.likesBySongId[item.songId],
                onToggleLike: { setlist.setLike(songId: item.songId, likeCount: $0.likeCount, hasUserLiked: $0.liked) },
                brandHex: item.songBrandId.flatMap { setlist.brandHexById[$0] } ?? setlist.showBrandHex,
                onRequireLogin: { onAction(.login) },
                showsLike: showsLike
            )
            .imasQuietDivider(index > 0, leading: ImasQuiet.songDividerInset)
            .imasQuietSegment(isFirst: index == 0, isLast: index == items.count - 1)
            .quietRow()
        }
    }

    // MARK: - 出演・開演までに・見終わったら

    @ViewBuilder
    private var castRow: some View {
        if let id = board.castShowId, let idols = model.cast[id], !idols.isEmpty {
            let picks = Set(UserMarkService.shared.allMarked(kind: .myPick, entity: .idol))
            ImasQuietSectionHeader(String(localized: L10n.Events.todayCast)).quietRow(top: ImasQuiet.sectionTop, bottom: ImasQuiet.captionGap)
            ImasQuietGroup {
                ImasQuietCastGrid(members: idols.map {
                    .init(id: $0.id, name: $0.name, label: $0.shortName, seed: $0.color,
                          brand: BrandColors.hex(for: $0.brandId), isPick: picks.contains($0.id),
                          imageURL: imageService.imageURL(for: $0.id))
                }) { idolId in
                    if let idol = idols.first(where: { $0.id == idolId }) { onAction(.idol(idol)) }
                }
            }
            .quietRow()
        }
    }

    @ViewBuilder
    private var preparationRows: some View {
        if let prep = board.preparation, let show = shows[prep.showId] {
            ImasQuietSectionHeader(prep.heading).quietRow(top: ImasQuiet.sectionTop, bottom: ImasQuiet.captionGap)
            ImasQuietGroup {
                Button { onAction(.show(show, .prediction)) } label: {
                    ImasQuietInfoCell(title: prep.predictTitle, lines: [String(localized: L10n.Events.todayPredictDetail)], showsChevron: true)
                }
                .buttonStyle(.borderless)
                if prep.showsMap, let place = mapPlace(show) {
                    Button { openURL(place.url) } label: {
                        ImasQuietInfoCell(title: place.name, lines: [place.line], showsChevron: true)
                    }
                    .buttonStyle(.borderless)
                    .imasQuietDivider(leading: ImasQuiet.cellInset)
                    .accessibilityHint(String(localized: L10n.Events.todayMapA11y))
                }
            }
            .quietRow()
        }
    }

    /// 会場の名前・住所のある所・地図の URL。会場が分からない公演では出さない。
    private func mapPlace(_ show: Show) -> (name: String, line: String, url: URL)? {
        guard let name = model.venues.displayName(for: show) ?? show.venue, !name.isEmpty,
              let venue = model.venues.venue(id: show.venueId) else { return nil }
        let area = [venue.prefecture, venue.city].compactMap { $0 }.joined()
        var components = URLComponents(string: "https://maps.apple.com/")
        components?.queryItems = [URLQueryItem(name: "q", value: [area, venue.name].filter { !$0.isEmpty }.joined(separator: " "))]
        guard let url = components?.url else { return nil }
        return (name, [area, String(localized: L10n.Events.todayMap)].filter { !$0.isEmpty }.joined(separator: "\u{3000}"), url)
    }

    @ViewBuilder
    private var reportRow: some View {
        if let id = board.reportShowId, let show = shows[id] {
            ImasQuietSectionHeader(String(localized: L10n.Events.todayAfter)).quietRow(top: ImasQuiet.sectionTop, bottom: ImasQuiet.captionGap)
            ImasQuietGroup {
                Button { onAction(.show(show, .report)) } label: {
                    ImasQuietInfoCell(title: String(localized: L10n.Events.todayReport), lines: [String(localized: L10n.Events.todayReportDetail)], showsChevron: true)
                }
                .buttonStyle(.borderless)
            }
            .quietRow()
        }
    }

    // MARK: - 配信

    @ViewBuilder
    private var ticketRows: some View {
        if !board.ticketLines.isEmpty {
            ImasQuietSectionHeader(board.ticketsHeading).quietRow(top: ImasQuiet.sectionTop, bottom: ImasQuiet.captionGap)
            ForEach(Array(board.ticketLines.enumerated()), id: \.element.id) { index, line in
                Button { onAction(.event) } label: {
                    ImasQuietInfoCell(title: line.title, lines: [line.subtitle].compactMap { $0 }, due: line.due)
                }
                .buttonStyle(.plain)
                .imasQuietDivider(index > 0, leading: ImasQuiet.cellInset)
                .imasQuietSegment(isFirst: index == 0, isLast: index == board.ticketLines.count - 1)
                .quietRow()
            }
        }
    }
}
