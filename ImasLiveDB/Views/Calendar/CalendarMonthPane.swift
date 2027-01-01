import SwiftUI

/// スケジュールの月表示。上に月のます、下に「これからの予定」を日ごとに続けて出す。
///
/// 日付を押すと、下の予定がその日 (無ければ次に予定のある日) へ動く。予定を送って月を越えたら、
/// 上の月も替わる。
struct CalendarMonthPane: View {
    @Binding var visibleMonth: Date
    @Binding var selectedDate: Date
    @Binding var displayMode: Int
    let kinds: CalendarKinds
    let onSelect: (DetailDestination) -> Void
    let onSelectPersonal: (PersonalCalendarEvent) -> Void
    let onOnThisDay: () -> Void
    let onRefresh: () async -> Void

    @Environment(AppDatabase.self) private var database
    @State private var model = CalendarAgendaModel()
    @State private var follow = AgendaFollow()
    /// 一覧を送って替わった月 (このときは一覧を動かし直さない)。
    @State private var monthFromScroll: Date?
    @State private var picker: AgendaPicker?

    private struct LoadKey: Equatable {
        let kinds: CalendarKinds
        let applications: [LiveApplicationMark]
    }

    private static let bottomId = "agenda_bottom"

    var body: some View {
        ScrollViewReader { proxy in
            VStack(spacing: 0) {
                head
                MonthCalendarView(
                    visibleMonth: visibleMonth, selectedDate: selectedDate, today: model.today,
                    marks: model.marks, personalDays: model.personalDays,
                    onPick: { pick($0, proxy: proxy) },
                    onAdvance: advance
                )
                .padding(.top, DS.sp2)
                ImasQuietSectionHeader(
                    String(localized: L10n.Calendar.agendaTitle),
                    actionTitle: String(localized: L10n.Calendar.onThisDayAction),
                    action: onOnThisDay
                )
                // 見出しは予定の日付の列に揃える (面の外の文字より左)。
                .padding(.horizontal, -DS.sp4)
                .padding(.vertical, DS.sp3)
                .imasQuietDivider()
                agenda
            }
            .onChange(of: visibleMonth) { _, month in
                let scrolled = monthFromScroll == month
                monthFromScroll = nil
                Task {
                    await model.loadMarks(month: month)
                    guard !scrolled else { return }
                    let isCurrent = CalendarDay.key(month).prefix(7) == model.today.prefix(7)
                    await scroll(to: isCurrent ? model.today : CalendarDay.key(CalendarDay.monthStart(month)), proxy: proxy)
                }
            }
        }
        // 申込の記録を付けると、出す当落発表が変わる。
        .task(id: LoadKey(kinds: kinds, applications: UserMarkService.shared.liveMarks().applications)) { await reload() }
        .sheet(item: $picker) { picker in
            AgendaPickerSheet(picker: picker) { destination in
                self.picker = nil
                // 二重にシートを出せないので、閉じ切ってから次を開く。
                Task {
                    try? await Task.sleep(for: .milliseconds(350))
                    onSelect(destination)
                }
            }
            .environment(database)
        }
    }

    // MARK: - 頭

    private var head: some View {
        let year = String(CalendarDay.calendar.component(.year, from: visibleMonth))
        let month = monthLabel(month: Int32(CalendarDay.calendar.component(.month, from: visibleMonth)))
        return ImasMonthHead(
            month: String(localized: L10n.Calendar.monthHead(month: month)),
            year: year,
            spoken: String(localized: L10n.Calendar.monthTitle(year: year, month: month)),
            previousLabel: String(localized: L10n.Calendar.previousMonth),
            nextLabel: String(localized: L10n.Calendar.nextMonth),
            onPrevious: { advance(-1) },
            onNext: { advance(1) }
        ) {
            CalendarModeSwitch(displayMode: $displayMode)
        }
    }

    private func advance(_ delta: Int) {
        // 送りの余勢で、月が元へ引き戻されないようにする。
        follow.isUserScrolling = false
        visibleMonth = CalendarDay.adding(delta, .month, to: CalendarDay.monthStart(visibleMonth))
    }

    // MARK: - 一覧の位置

    private func reload() async {
        await model.load(kinds: kinds, month: visibleMonth)
    }

    private func pick(_ date: Date, proxy: ScrollViewProxy) {
        selectedDate = CalendarDay.calendar.startOfDay(for: date)
        Task {
            guard let day = await scroll(to: CalendarDay.key(date), proxy: proxy) else { return }
            show(monthOf: day)
        }
    }

    @discardableResult
    private func scroll(to day: String, proxy: ScrollViewProxy) async -> String? {
        follow.isUserScrolling = false
        follow.request += 1
        let mine = follow.request
        guard let target = await model.reveal(day) else { return nil }
        // 足した行が一覧に入ってから動かす。遠くまで動きながら送ると途中で止まるので、動きは付けず、
        // 行の高さが決まったあとにもう一度合わせる。
        for delay in [60, 180] {
            try? await Task.sleep(for: .milliseconds(delay))
            // 続けて月を送ったら、後から押した方だけを通す。
            guard !follow.isUserScrolling, mine == follow.request else { return nil }
            proxy.scrollTo(model.scrollId(of: target), anchor: .top)
        }
        return target
    }

    /// いちばん上に来た行の日に、上の月を合わせる (人が送っているときだけ)。
    private func reached(_ day: String) {
        guard follow.isUserScrolling else { return }
        show(monthOf: day)
    }

    private func show(monthOf day: String) {
        guard let date = CalendarDay.date(day) else { return }
        let month = CalendarDay.monthStart(date)
        guard month != CalendarDay.monthStart(visibleMonth) else { return }
        monthFromScroll = month
        visibleMonth = month
    }

    // MARK: - 予定

    private var agenda: some View {
        List {
            if model.isLoaded, model.entries.isEmpty, !model.hasMore {
                ImasEmptyState(systemImage: "calendar", title: String(localized: L10n.Calendar.selectedEmptyTitle))
                    .agendaListRow()
            }
            ForEach(model.entries) { entry in
                row(entry)
                    .agendaListRow()
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                        if follow.isAtTop(frame) { reached(entry.day) }
                    }
            }
            if model.isLoaded, model.hasMore {
                // 下の端まで来たら先の月を足す。足すたびに id を替えて、また出たことが分かるようにする。
                Color.clear.frame(height: 1)
                    .id(Self.bottomId + model.endDay)
                    .agendaListRow()
                    .onAppear { Task { await model.loadMore() } }
            }
        }
        .imasList()
        .environment(\.defaultMinListRowHeight, 0)
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { follow.top = $0 }
        .modifier(NoticesUserScroll { follow.isUserScrolling = true })
        .refreshable {
            await onRefresh()
            await reload()
        }
    }

    @ViewBuilder
    private func row(_ entry: CalendarAgendaModel.Entry) -> some View {
        switch entry.content {
        case .month(let date):
            ImasAgendaMonth(title: String(localized: L10n.Calendar.monthTitle(
                year: String(CalendarDay.calendar.component(.year, from: date)),
                month: monthLabel(month: Int32(CalendarDay.calendar.component(.month, from: date))))))
        case .row(let kind, let isFirst, let isLast):
            let line = ImasAgendaRow(date: isFirst ? dateLabel(entry.day) : nil, isFirst: isFirst, isLast: isLast) {
                CalendarAgendaCell(kind: kind, day: entry.day, digest: model.digest,
                                   onSelect: onSelect, onSelectPersonal: onSelectPersonal, onPick: { picker = $0 })
            }
            if case .core(.show(let eventId, _, _, _, let shows, _, _)) = kind {
                line.modifier(AgendaShowSwipe(
                    show: shows.count == 1 ? shows.first.flatMap { model.digest.shows[$0.showId] } : nil,
                    event: model.digest.events[eventId],
                    onSetlist: { openSetlist(shows) }
                ))
            } else {
                line
            }
        }
    }

    private func openSetlist(_ shows: [SongLiveShow]) {
        let found = shows.compactMap { item in model.digest.shows[item.showId].map { (item.label, $0) } }
        if found.count == 1, let show = found.first?.1 {
            onSelect(.show(show))
        } else if !found.isEmpty {
            picker = .shows(found.map { AgendaPicker.ShowItem(label: $0.0, show: $0.1) })
        }
    }

    private func dateLabel(_ day: String) -> ImasAgendaDate? {
        guard let date = CalendarDay.date(day) else { return nil }
        let weekday = CalendarDay.weekday(date)
        return ImasAgendaDate(
            day: CalendarDay.calendar.component(.day, from: date),
            sub: day == model.today ? String(localized: L10n.Calendar.agendaToday)
                : DisplayLocale.current.shortWeekdaySymbols[weekday],
            weekday: weekday
        )
    }
}

// MARK: - 月/週 の切り替え

struct CalendarModeSwitch: View {
    @Binding var displayMode: Int

    @ScaledMetric(relativeTo: .subheadline) private var width: CGFloat = 92

    var body: some View {
        ImasSegmented(labels: [String(localized: L10n.Calendar.modeMonth), String(localized: L10n.Calendar.modeWeek)],
                      selection: $displayMode)
            .frame(width: min(width, 120))
    }
}

// MARK: - 送った月を追う

/// 予定の一覧の上端と、人が送っているかの置き場。描き直しを起こさないよう、観測の対象にしない。
@MainActor
private final class AgendaFollow {
    /// 一覧の上端 (画面の中の位置)。
    var top: CGFloat = 0
    /// 人が一覧を送っている (日付や月送りで動かしたら、次に指で送るまで false)。
    var isUserScrolling = false
    /// 動かす頼みの通し番号。
    var request = 0

    nonisolated init() {}

    func isAtTop(_ frame: CGRect) -> Bool { frame.minY <= top + 1 && frame.maxY > top + 1 }
}

/// 指で一覧を送り始めたことを知らせる。
private struct NoticesUserScroll: ViewModifier {
    let onScroll: () -> Void

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.onScrollPhaseChange { _, phase in
                if phase == .interacting { onScroll() }
            }
        } else {
            content.simultaneousGesture(DragGesture(minimumDistance: 24).onChanged { _ in onScroll() })
        }
    }
}

private extension View {
    func agendaListRow() -> some View {
        listRowInsets(EdgeInsets())
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }
}

/// 公演の行をずらすと出る操作。参加の記録 (公演が 2 つ以上なら選ぶシート) と、セトリ。
private struct AgendaShowSwipe: ViewModifier {
    let show: Show?
    let event: Event?
    let onSetlist: () -> Void

    func body(content: Content) -> some View {
        Group {
            if let show {
                content.attendanceSwipe(show: show, event: event)
            } else if let event {
                content.eventAttendanceSwipe(event: event)
            } else {
                content
            }
        }
        .swipeActions(edge: .leading, allowsFullSwipe: false) {
            Button(action: onSetlist) {
                Label(String(localized: L10n.Calendar.dayActionSetlist), systemImage: "music.note.list")
            }
            .tint(DS.sys)
        }
    }
}
