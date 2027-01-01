import os
import SwiftUI

struct CalendarView: View {
    @Environment(AppDatabase.self) private var database
    @Environment(CloudKitSyncEngine.self) private var syncEngine

    @AppStorage("calendar_show_shows") private var showShows = true
    @AppStorage("calendar_show_releases") private var showReleases = true
    @AppStorage("calendar_show_birthdays") private var showBirthdays = false
    /// 事務員 (音無小鳥・千川ちひろ・青羽美咲 等) の誕生日。アイドル誕生日とは別チップ。
    @AppStorage("calendar_show_staff_birthdays") private var showStaffBirthdays = false
    /// ブランド/アプリ記念日 (サービス開始・アニメ放映 等)。N周年表示。
    @AppStorage("calendar_show_anniversaries") private var showAnniversaries = true
    @AppStorage("calendar_show_tickets") private var showTickets = true
    /// 端末カレンダーのマイ予定オーバーレイ (オプトイン、デフォルト OFF)
    @AppStorage("calendar_show_personal") private var showPersonal = false
    /// 0 = 月表示, 1 = 週表示
    @AppStorage("calendar_display_mode") private var displayMode = 0

    @State private var selectedDate: Date = Calendar.current.startOfDay(for: Date())
    @State private var visibleMonth: Date = {
        let cal = Calendar.current
        let comps = cal.dateComponents([.year, .month], from: Date())
        return cal.date(from: comps) ?? Date()
    }()
    @State private var allEntriesByDate: [Date: [CalendarEntry]] = [:]
    /// 端末カレンダー由来のマイ予定 (DB エントリとは別管理、表示時にマージ)
    @State private var personalEntriesByDate: [Date: [CalendarEntry]] = [:]
    @State private var filteredEntriesByDate: [Date: [CalendarEntry]] = [:]
    @State private var sheetDestination: DetailDestination?
    /// 「今日の1曲」シート。ゲームからスケジュールタブへ導線を移設。
    @State private var showDailySong = false
    /// チケットの画面 (受付中・これから受付・結果待ち・見られるアーカイブをまとめた一覧)。
    @State private var showTicketBoard = false
    @State private var showYearReport = false
    /// P 活動報告の入口を出す年 (12 月・1 月だけ。参加の無い年は出さない)。
    @State private var reportOfferYear: Int?
    @State private var daySheet: DaySheet?
    /// 「今日は何の日？」シート。予定の見出しの右から開く (日付は選んでいる日)。
    @State private var onThisDayDate: OnThisDayDate?
    @State private var showFilter = false
    /// マイ予定の簡易詳細シート (DetailDestination を持たないため別経路で表示)
    @State private var personalDetail: PersonalCalendarEvent?
    @State private var isLoading = false

    private let calendar = Calendar.current

    private var kinds: CalendarKinds {
        CalendarKinds(
            shows: showShows, releases: showReleases, birthdays: showBirthdays, staffBirthdays: showStaffBirthdays,
            anniversaries: showAnniversaries, tickets: showTickets, personal: showPersonal
        )
    }

    private func rebuildFiltered() {
        var result = allEntriesByDate.mapValues { entries in
            entries.filter { entry in
                switch entry {
                case .show: return showShows
                case .release: return showReleases
                case .birthday: return showBirthdays
                case .staffBirthday: return showStaffBirthdays
                case .anniversary: return showAnniversaries
                case .ticket: return showTickets
                case .personal: return false  // マイ予定は personalEntriesByDate 側で管理
                }
            }
        }
        if showPersonal {
            for (day, entries) in personalEntriesByDate {
                result[day, default: []].append(contentsOf: entries)
            }
        }
        filteredEntriesByDate = result
    }

    // body を 1 つの式にすると、CI の Xcode 26.3 が型を決めきれずに止まる。
    // 中身・シート・読み直し・アラートの順に、同じ修飾子を同じ順で重ねている。
    private var content: some View {
        VStack(spacing: 0) {
            if displayMode == 0 {
                CalendarMonthPane(
                    visibleMonth: $visibleMonth,
                    selectedDate: $selectedDate,
                    displayMode: $displayMode,
                    kinds: kinds,
                    onSelect: { sheetDestination = $0 },
                    onSelectPersonal: { personalDetail = $0 },
                    onOnThisDay: {
                        AppAnalytics.tap("calendar.on_this_day")
                        onThisDayDate = OnThisDayDate(date: selectedDate)
                    },
                    onRefresh: { await syncEngine.performIncrementalSync(database: database) }
                )
            } else {
                HStack {
                    Spacer(minLength: 0)
                    CalendarModeSwitch(displayMode: $displayMode)
                }
                .padding(.horizontal, DS.Space.screen)
                .padding(.vertical, DS.sp2)
                // 時間グリッド週ビュー（Google カレンダー風、画面いっぱい）
                WeekTimeGridView(
                    selectedDate: $selectedDate,
                    entriesByDate: filteredEntriesByDate,
                    onSelectEntry: { openEntryDetail($0) },
                    onShowDay: { daySheet = DaySheet(date: $0) }
                )
                .padding(.horizontal, DS.sp3)
                .padding(.top, DS.sp2)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    @ToolbarContentBuilder
    private var toolbarItems: some ToolbarContent {
        // 月の名前が画面の見出しなので、バーの中央には何も出さない。
        ToolbarItem(placement: .principal) { Text(verbatim: "").accessibilityHidden(true) }
        ToolbarItem(placement: .topBarTrailing) {
            FilterBarButton(activeCount: kinds.changedCount) {
                AppAnalytics.tap("calendar.filter")
                showFilter = true
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                AppAnalytics.tap("calendar.daily_pick")
                showDailySong = true
            } label: {
                // その日どちらが出るかはコアが決める。押す前に分かるよう見た目も揃える。
                Image(systemName: DailyPickSheet.symbol(for: DailyPickSheet.defaultKind()))
            }
            .accessibilityLabel(DailyPickSheet.title(for: DailyPickSheet.defaultKind()))
            .accessibilityHint(String(localized: L10n.Calendar.dailyPickHint))
        }
        if let reportOfferYear {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    AppAnalytics.tap("calendar.year_report")
                    showYearReport = true
                } label: {
                    Image(systemName: "book.pages")
                }
                .accessibilityLabel(String(localized: L10n.Calendar.yearReportA11y(year: String(reportOfferYear))))
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                AppAnalytics.tap("calendar.ticket_board")
                showTicketBoard = true
            } label: {
                Image(systemName: "ticket")
            }
            .accessibilityLabel(String(localized: L10n.Calendar.ticketTitle))
        }
    }

    private var contentWithSheets: some View {
        content
            .background(DS.bg)
            .sideMenuRoot()
            .navigationTitle(String(localized: L10n.Nav.destinationSchedule))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarItems }
            .sheet(isPresented: $showFilter) { CalendarFilterSheet() }
            .sheet(item: $onThisDayDate) { item in
                OnThisDaySheet(date: item.date)
                    .environment(database)
            }
            .sheet(isPresented: $showDailySong) {
                DailyPickSheet().environment(database)
            }
            .fullScreenCover(isPresented: $showYearReport) {
                if let reportOfferYear { YearReportView(initialYear: reportOfferYear) }
            }
            .task { reportOfferYear = await YearReportSource.offerYear() }
            .sheet(isPresented: $showTicketBoard) {
                TicketBoardView()
                    .environment(database)
            }
            .sheet(item: $sheetDestination) { dest in
                DetailSheetView(destination: dest)
                    .environment(database)
            }
            .sheet(item: $daySheet) { sheet in
                CalendarDayDetailView(
                    entries: entries(on: sheet.date),
                    selectedDate: sheet.date,
                    // 二重 sheet 不可のため、日詳細を閉じてから次の sheet を開く
                    onSelect: { dest in dismissDaySheetThen { sheetDestination = dest } },
                    onSelectPersonal: { event in dismissDaySheetThen { personalDetail = event } }
                )
                .environment(database)
                .presentationDetents([.medium, .large])
            }
            // マイ予定の簡易詳細 (表示のみ・編集不可)
            .sheet(item: $personalDetail) { event in
                PersonalEventDetailView(event: event)
                    .presentationDetents([.medium])
            }
    }

    private var contentWithReloads: some View {
        contentWithSheets
            .task {
                await loadWeekEntries()
                // 過去に ON にしたまま起動した場合: 権限が生きていれば静かに復元、
                // 設定で剥奪されていれば chip を OFF に戻す (アラートは出さない)
                if showPersonal {
                    if CalendarImportService.shared.hasReadAccess {
                        loadPersonalEvents()
                        rebuildFiltered()
                    } else {
                        showPersonal = false
                    }
                }
            }
            .onChange(of: visibleMonth) { _, _ in Task { await loadWeekEntries() } }
            .onChange(of: displayMode) { _, _ in
                // 週の表は選んでいる日の週を出すので、月もその日に合わせてから読む。
                if displayMode == 1 { visibleMonth = monthStart(of: selectedDate) }
                Task { await loadWeekEntries() }
            }
            .onChange(of: selectedDate) { _, newDate in
                // 週モードで月をまたいだ場合はデータを追加ロード
                if displayMode == 1, monthStart(of: newDate) != monthStart(of: visibleMonth) {
                    visibleMonth = monthStart(of: newDate)
                }
            }
            .onChange(of: kinds) { old, new in
                if new.personal, !old.personal { loadPersonalEvents() }
                rebuildFiltered()
            }
    }

    var body: some View {
        NavigationStack {
            contentWithReloads
                .trackScreen("calendar")
        }
    }

    // MARK: - マイ予定 (端末カレンダー取り込み)

    /// 表示中レンジ (月グリッドの 42 日間 = 週ビューの範囲も内包) のマイ予定を取得。
    private func loadPersonalEvents() {
        let interval = monthGridInterval(for: visibleMonth)
        let events = CalendarImportService.shared.events(in: interval)
        personalEntriesByDate = groupPersonalByDate(events, in: interval)
    }

    /// 日をまたぐ予定は該当する各日に展開する (表示レンジでクリップ)。
    private func groupPersonalByDate(_ events: [PersonalCalendarEvent], in interval: DateInterval) -> [Date: [CalendarEntry]] {
        var result: [Date: [CalendarEntry]] = [:]
        for event in events {
            var day = calendar.startOfDay(for: max(event.start, interval.start))
            let lastDay = calendar.startOfDay(for: min(event.end, interval.end))
            repeat {
                result[day, default: []].append(.personal(event))
                guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
                day = next
            } while day < lastDay || (day == lastDay && event.end > lastDay)
        }
        return result
    }

    // MARK: - エントリ → 詳細遷移

    /// 週グリッドのブロック/帯タップから既存の詳細シートへ。
    /// DayEntryRow と同じ解決ロジック (show は親イベント詳細へ)。
    private func openEntryDetail(_ entry: CalendarEntry) {
        switch entry {
        case .show(let row):
            Task {
                if let event = try? await AppContainer.shared.eventReading.event(id: row.show.eventId) {
                    sheetDestination = .event(event)
                }
            }
        case .release(let dateStr, let songs):
            // 単曲 → 曲詳細 / 複数曲 → その日の日詳細シートで一覧から選ばせる
            if songs.count == 1, let song = songs.first {
                sheetDestination = .song(song)
            } else if let date = JSTDay.date(dateStr) {
                daySheet = DaySheet(date: calendar.startOfDay(for: date))
            } else if let first = songs.first {
                sheetDestination = .song(first)
            }
        case .birthday(let idol, _):
            sheetDestination = .idol(idol)
        case .staffBirthday:
            // 事務員はアイドル詳細を持たないため、その日の日詳細シートを開く。
            daySheet = DaySheet(date: calendar.startOfDay(for: selectedDate))
        case .anniversary:
            // 記念日もブランド詳細導線は今は持たないため日詳細へ。
            daySheet = DaySheet(date: calendar.startOfDay(for: selectedDate))
        case .personal(let event):
            personalDetail = event
        case .ticket(let row):
            Task {
                if let event = try? await AppContainer.shared.eventReading.event(id: row.eventId) {
                    sheetDestination = .event(event)
                }
            }
        }
    }

    private func entries(on date: Date) -> [CalendarEntry] {
        let key = calendar.startOfDay(for: date)
        return (filteredEntriesByDate[key] ?? []).sorted { $0.sortOrder < $1.sortOrder }
    }

    /// 日詳細 sheet を閉じ、閉じ切るのを待ってから次の sheet 提示を実行する。
    /// SwiftUI は二重 sheet を提示できないため、dismiss アニメーション分だけ遅延させる。
    private func dismissDaySheetThen(_ present: @escaping () -> Void) {
        daySheet = nil
        Task {
            try? await Task.sleep(nanoseconds: 350_000_000)
            present()
        }
    }

    // MARK: - Loading

    /// 週の表の中身。月表示は自分で読む (`CalendarMonthPane`)。
    private func loadWeekEntries() async {
        guard displayMode == 1 else { return }
        await loadEntries(for: visibleMonth)
    }

    private func loadEntries(for month: Date) async {
        let interval = monthGridInterval(for: month)
        isLoading = true
        defer { isLoading = false }

        do {
            let entries = try await AppContainer.shared.calendarReading.calendarEntries(in: interval)
            allEntriesByDate = groupByDate(entries, in: interval)
            // 月送り/週送りでレンジが変わったらマイ予定も追従して再取得
            if showPersonal && CalendarImportService.shared.hasReadAccess {
                loadPersonalEvents()
            }
            rebuildFiltered()
        } catch {
            Logger.database.error("load_failed calendar: \(error.localizedDescription)")
        }
    }

    /// 指定日が属する月の 1 日 0:00。
    private func monthStart(of date: Date) -> Date {
        calendar.date(from: calendar.dateComponents([.year, .month], from: date)) ?? date
    }

    private func monthGridInterval(for month: Date) -> DateInterval {
        let firstOfMonth = monthStart(of: month)
        let weekdayOfFirst = calendar.component(.weekday, from: firstOfMonth) - 1  // 0=Sun
        let gridStart = calendar.date(byAdding: .day, value: -weekdayOfFirst, to: firstOfMonth) ?? firstOfMonth
        let gridEnd = calendar.date(byAdding: .day, value: 42, to: gridStart) ?? gridStart
        return DateInterval(start: gridStart, end: gridEnd)
    }

    private func groupByDate(_ entries: [CalendarEntry], in interval: DateInterval) -> [Date: [CalendarEntry]] {
        var result: [Date: [CalendarEntry]] = [:]
        for entry in entries {
            guard let date = entryDate(entry, in: interval) else { continue }
            let key = calendar.startOfDay(for: date)
            result[key, default: []].append(entry)
        }
        return result
    }

    private func entryDate(_ entry: CalendarEntry, in interval: DateInterval) -> Date? {
        switch entry {
        case .show(let row):
            return JSTDay.date(row.show.date)
        case .release(let dateStr, _):
            return JSTDay.date(dateStr)
        case .birthday(_, let occursOn), .staffBirthday(_, let occursOn), .anniversary(_, let occursOn):
            // 月日の展開 (非閏年の 2/29 は 2/28・起点より前の年は出さない) はコアが済ませている。
            return JSTDay.date(occursOn)
        case .personal(let event):
            // マイ予定は groupPersonalByDate で別管理 (ここには通常来ない)
            return event.start
        case .ticket(let row):
            return JSTDay.date(row.date)
        }
    }
}

// MARK: - DaySheet

/// 日詳細シートのプレゼン用ラッパー (Date を Identifiable にする)。
private struct DaySheet: Identifiable {
    let date: Date
    var id: Date { date }
}

/// 「何の日」シートのプレゼン用ラッパー。
private struct OnThisDayDate: Identifiable {
    let date: Date
    var id: Date { date }
}
