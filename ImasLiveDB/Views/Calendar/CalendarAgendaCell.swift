import SwiftUI

/// 1 行に 2 つ以上あるとき、開く相手を選んでもらう中身。
enum AgendaPicker: Identifiable {
    struct ShowItem: Identifiable {
        let label: String
        let show: Show
        var id: String { show.id }
    }

    case songs([Song])
    case people([Idol], [Staff])
    case shows([ShowItem])

    var id: String {
        switch self {
        case .songs(let songs): return "songs" + songs.map(\.id).joined()
        case .people(let idols, let staff): return "people" + idols.map(\.id).joined() + staff.map(\.id).joined()
        case .shows(let shows): return "shows" + shows.map(\.id).joined()
        }
    }
}

/// 「これからの予定」の 1 行の中身。
struct CalendarAgendaCell: View {
    let kind: CalendarAgendaModel.RowKind
    /// `yyyy-MM-dd`。
    let day: String
    let digest: CalendarAgendaDigest
    let onSelect: (DetailDestination) -> Void
    let onSelectPersonal: (PersonalCalendarEvent) -> Void
    let onPick: (AgendaPicker) -> Void

    var body: some View {
        switch kind {
        case .core(let row): core(row)
        case .personal(let event): personal(event)
        }
    }

    @ViewBuilder
    private func core(_ row: CalendarAgendaRow) -> some View {
        switch row {
        case .show(let eventId, let eventName, let name, let lines, _, let brandColor, let isJoint):
            Button { openEvent(eventId) } label: {
                ImasAgendaLiveCell(
                    title: [eventDisplayName(eventName), name].compactMap { $0 }.joined(separator: " "),
                    lines: lines, seed: brandColor, rainbow: isJoint,
                    banner: EventBannerService.shared.bannerURL(for: eventId)
                )
            }
            .buttonStyle(.imasRow)
        case .ticket(let eventId, let eventName, _, let detail, let due, let isUrgent):
            Button { openEvent(eventId) } label: {
                ImasAgendaInfoCell(title: eventDisplayName(eventName), detail: detail, due: due, isUrgent: isUrgent)
            }
            .buttonStyle(.imasRow)
        case .release(let ids):
            release(ids.compactMap { digest.songs[$0] })
        case .anniversary(let id):
            if let anniversary = digest.anniversaries[id] {
                ImasAgendaInfoCell(title: title(of: anniversary), detail: String(localized: L10n.Calendar.filterAnniversary))
            }
        case .birthdays(let idolIds, let staffIds):
            birthdays(idolIds.compactMap { digest.idols[$0] }, staffIds.compactMap { digest.staff[$0] })
        }
    }

    @ViewBuilder
    private func release(_ songs: [Song]) -> some View {
        if let first = songs.first {
            Button {
                if songs.count == 1 { onSelect(.song(first)) } else { onPick(.songs(songs)) }
            } label: {
                ImasAgendaInfoCell(
                    title: songs.count == 1
                        ? first.title
                        : String(localized: L10n.Calendar.dayReleaseMany(count: songs.count, title: first.title)),
                    detail: String(localized: L10n.Calendar.dayReleaseKind)
                )
            }
            .buttonStyle(.imasRow)
        }
    }

    @ViewBuilder
    private func birthdays(_ idols: [Idol], _ staff: [Staff]) -> some View {
        let people = idols.map {
            ImasPerformer(id: $0.id, name: $0.name, color: $0.color, iconLabel: $0.shortName,
                          imageURL: CustomImageService.shared.imageURL(for: $0.id))
        } + staff.map { ImasPerformer(id: $0.id, name: $0.name) }
        if !people.isEmpty {
            let cell = ImasAgendaPeopleCell(people: people, detail: String(localized: L10n.Calendar.filterBirthday))
            // 事務員だけの日は、開く画面が無いので押せない。
            if idols.isEmpty {
                cell
            } else {
                Button {
                    if people.count == 1, let idol = idols.first { onSelect(.idol(idol)) } else { onPick(.people(idols, staff)) }
                } label: { cell }
                    .buttonStyle(.imasRow)
            }
        }
    }

    private func personal(_ event: PersonalCalendarEvent) -> some View {
        Button { onSelectPersonal(event) } label: {
            ImasAgendaInfoCell(
                title: event.title,
                detail: event.calendarTitle,
                due: event.isAllDay ? String(localized: L10n.Calendar.allDay)
                    : event.start.displayFormatted(date: .omitted, time: .shortened)
            )
        }
        .buttonStyle(.imasRow)
    }

    /// 「21周年 ・ アーケード版稼働」。起点の年は「(初日)」。
    private func title(of anniversary: Anniversary) -> String {
        guard let years = Int(day.prefix(4)).flatMap(anniversary.anniversaryYears(in:)) else { return anniversary.label }
        return years == 0
            ? String(localized: L10n.Calendar.dayAnniversaryFirst(label: anniversary.label))
            : String(localized: L10n.Calendar.dayAnniversaryYears(years: years, label: anniversary.label))
    }

    private func openEvent(_ id: String) {
        if let event = digest.events[id] { return onSelect(.event(event)) }
        Task {
            if let event = try? await AppContainer.shared.eventReading.event(id: id) { onSelect(.event(event)) }
        }
    }
}

/// 曲・誕生日の人・公演から 1 つ選ぶシート。
struct AgendaPickerSheet: View {
    let picker: AgendaPicker
    let onSelect: (DetailDestination) -> Void

    @Environment(\.dismiss) private var dismiss

    private struct Item: Identifiable {
        let id: String
        let title: String
        let subtitle: String?
        let destination: DetailDestination?
    }

    private var title: String {
        switch picker {
        case .songs: return String(localized: L10n.Calendar.dayReleaseKind)
        case .people: return String(localized: L10n.Calendar.filterBirthday)
        case .shows: return String(localized: L10n.Calendar.dayActionSetlist)
        }
    }

    private var items: [Item] {
        switch picker {
        case .songs(let songs):
            return songs.map { Item(id: $0.id, title: $0.title, subtitle: nil, destination: .song($0)) }
        case .people(let idols, let staff):
            return idols.map { Item(id: $0.id, title: $0.name, subtitle: nil, destination: .idol($0)) }
                + staff.map { Item(id: $0.id, title: $0.name, subtitle: $0.role, destination: nil) }
        case .shows(let shows):
            return shows.map { Item(id: $0.id, title: $0.label, subtitle: nil, destination: .show($0.show)) }
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                ImasQuietGroup {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        cell(item).imasQuietDivider(index > 0, leading: ImasQuiet.cellInset)
                    }
                }
                .padding(.vertical, DS.sp5)
            }
            .background(DS.bg)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.read(onClose: { dismiss() }))
        }
        .presentationDetents([.medium, .large])
    }

    @ViewBuilder
    private func cell(_ item: Item) -> some View {
        if let destination = item.destination {
            ImasQuietNavCell(title: item.title) { onSelect(destination) }
        } else {
            ImasAgendaInfoCell(title: item.title, detail: item.subtitle ?? "")
        }
    }
}
