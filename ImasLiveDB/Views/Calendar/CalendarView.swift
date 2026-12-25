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
    /// 「今日は何の日？」シート。選択日の見出しから開く。
    @State private var onThisDayDate: OnThisDayDate?
    /// マイ予定の簡易詳細シート (DetailDestination を持たないため別経路で表示)
    @State private var personalDetail: PersonalCalendarEvent?
    @State private var isLoading = false
    @State private var showPersonalPermissionAlert = false
    @State private var personalErrorMessage: String?

    private let calendar = Calendar.current
    private let today = Calendar.current.startOfDay(for: Date())

    /// 月表示の縦空間配分。グリッドはフィット型なので、ここで決めた高さに必ず収まる。
    private enum MonthLayout {
        /// 月グリッド (月送りヘッダ + 曜日ヘッダ込み) に割り当てる縦空間の割合
        static let gridFraction: CGFloat = 0.62
        /// iPad 等の大画面でグリッドだけが間延びしないための上限
        static let maxGridHeight: CGFloat = 520
    }

    private var selectedDayEntries: [CalendarEntry] {
        entries(on: selectedDate)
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
            // カテゴリ chip + 月/週 切替
            topBar

            if displayMode == 0 {
                // 月グリッド + 選択日の予定リスト。
                // GeometryReader で利用可能高を測り、月グリッドには固定割合を割り付ける
                // (グリッド側はフィット型なので、与えた高さに 6 行が必ず収まる)。
                // 残りは選択日リストが取り、リストは内部スクロールするためあふれない。
                GeometryReader { geo in
                    VStack(spacing: 0) {
                        MonthCalendarView(
                            visibleMonth: $visibleMonth,
                            selectedDate: $selectedDate,
                            entriesByDate: filteredEntriesByDate
                        )
                        .padding(.horizontal, DS.sp5)
                        .padding(.top, DS.sp2)
                        .frame(height: min(geo.size.height * MonthLayout.gridFraction, MonthLayout.maxGridHeight))

                        // 選択日の小見出し
                        selectedDayHeader
                            .padding(.horizontal, DS.sp5)
                            .padding(.top, DS.sp4)
                            .padding(.bottom, DS.sp2)

                        // 選択日の予定リスト（この領域のみ内部スクロール）
                        selectedDayList
                    }
                }
            } else {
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
            .navigationBarTitleDisplayMode(.large)
            .toolbar { toolbarItems }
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
                await loadEntries(for: visibleMonth)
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
            .perfShown("tab.schedule", when: !allEntriesByDate.isEmpty)
            .onChange(of: visibleMonth) { _, newMonth in
                Task { await loadEntries(for: newMonth) }
            }
            .onChange(of: selectedDate) { _, newDate in
                // 週モードで月をまたいだ場合はデータを追加ロード
                if displayMode == 1, monthStart(of: newDate) != monthStart(of: visibleMonth) {
                    visibleMonth = monthStart(of: newDate)
                }
            }
            .onChange(of: showShows) { _, _ in rebuildFiltered() }
            .onChange(of: showReleases) { _, _ in rebuildFiltered() }
            .onChange(of: showBirthdays) { _, _ in rebuildFiltered() }
            .onChange(of: showStaffBirthdays) { _, _ in rebuildFiltered() }
            .onChange(of: showAnniversaries) { _, _ in rebuildFiltered() }
            .onChange(of: showTickets) { _, _ in rebuildFiltered() }
            .onChange(of: showPersonal) { _, isOn in
                if isOn {
                    Task { await enablePersonalOverlay() }
                } else {
                    rebuildFiltered()
                }
            }
    }

    var body: some View {
        NavigationStack {
            contentWithReloads
                // マイ予定: 権限拒否 → 設定アプリ誘導
                .alert(String(localized: L10n.Calendar.personalDeniedTitle), isPresented: $showPersonalPermissionAlert) {
                    Button(String(localized: L10n.Common.actionOpenSettings)) {
                        if let url = CalendarImportService.shared.settingsURL {
                            UIApplication.shared.open(url)
                        }
                    }
                    Button(String(localized: L10n.Common.actionCancel), role: .cancel) {}
                } message: {
                    Text(String(localized: L10n.Calendar.personalDeniedMessage))
                }
                // マイ予定: 権限リクエスト等のエラー表示
                .alert(
                    String(localized: L10n.Calendar.personalLoadFailed),
                    isPresented: Binding(
                        get: { personalErrorMessage != nil },
                        set: { if !$0 { personalErrorMessage = nil } }
                    )
                ) {
                    Button("OK", role: .cancel) {}
                } message: {
                    Text(personalErrorMessage ?? "")
                }
                .trackScreen("calendar")
        }
    }

    // MARK: - マイ予定 (端末カレンダー取り込み)

    /// chip ON 時のフロー: 権限確認 (必要ならリクエスト) → 取得 → マージ。
    /// 拒否されたら chip を OFF に戻して設定誘導アラートを出す。
    private func enablePersonalOverlay() async {
        do {
            let granted = try await CalendarImportService.shared.ensureFullAccess()
            guard granted else {
                showPersonal = false
                showPersonalPermissionAlert = true
                return
            }
            loadPersonalEvents()
            rebuildFiltered()
        } catch {
            showPersonal = false
            personalErrorMessage = error.localizedDescription
        }
    }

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

    // MARK: - トップバー（カテゴリ chip + 月/週 切替）

    private var topBar: some View {
        HStack(spacing: DS.sp3) {
            // カテゴリ chip (収まらない分は横スクロール + エッジフェードで「続きがある」ことを示す)。
            // `ImasChipRow` 自身が左右の画面マージンを持つので、ここでは外側の水平 padding を敷かない。
            chipScroller
            Spacer(minLength: DS.sp2)
            // 月/週 切替
            ImasSegmented(labels: [String(localized: L10n.Calendar.modeMonth), String(localized: L10n.Calendar.modeWeek)], selection: $displayMode)
                .frame(width: 80)
                .padding(.trailing, DS.Space.screen)
        }
        .padding(.vertical, DS.sp3)
    }

    /// chip 列の横スクロール。隠れている側だけグラデーションでフェードして「続きがある」ことを示す
    /// (`ImasChipRow(fades: true)`)。先頭にいる時は leading フェードを消すので、
    /// 初期表示で先頭 chip が欠けて見えることはない。
    private var chipScroller: some View {
        ImasChipRow(fades: true) {
            CalendarFilterChip(label: String(localized: L10n.Calendar.filterShow), systemImage: "music.mic", seed: CalendarEntry.ThemeSeed.show, isOn: $showShows)
            CalendarFilterChip(label: String(localized: L10n.Calendar.filterRelease), systemImage: "opticaldisc", color: DS.warning, isOn: $showReleases)
            CalendarFilterChip(label: String(localized: L10n.Calendar.filterBirthday), systemImage: "gift", color: DS.pick, isOn: $showBirthdays)
            CalendarFilterChip(label: String(localized: L10n.Calendar.filterStaff), systemImage: "person.text.rectangle", color: DS.pick, isOn: $showStaffBirthdays)
            CalendarFilterChip(label: String(localized: L10n.Calendar.filterAnniversary), systemImage: "sparkles", color: DS.sys, isOn: $showAnniversaries)
            CalendarFilterChip(label: String(localized: L10n.Calendar.ticketTitle), systemImage: "ticket", color: DS.danger, isOn: $showTickets)
            CalendarFilterChip(label: String(localized: L10n.Calendar.filterPersonal), systemImage: "person.crop.circle", color: DS.sys, isOn: $showPersonal)
        }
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

    // MARK: - 選択日の見出し

    private var selectedDayHeader: some View {
        let isToday = calendar.isDate(selectedDate, inSameDayAs: today)
        let dateText = selectedDate.formatted(.dateTime.month().day().weekday(.short))
        let suffix = isToday ? String(localized: L10n.Calendar.todaySuffix) : ""
        let countText = String(localized: L10n.Calendar.count(count: selectedDayEntries.count))
        // 「何の日？」は選んだ日と同じ月日の過去の記念日・ライブ・リリース (既定の選択日は今日)。
        return ImasSectionHeader(
            "\(dateText)\(suffix) ・ \(countText)",
            style: .small,
            actionTitle: String(localized: L10n.Calendar.onThisDayAction),
            actionSystemImage: "clock.arrow.circlepath",
            onAction: {
                AppAnalytics.tap("calendar.on_this_day")
                onThisDayDate = OnThisDayDate(date: selectedDate)
            }
        )
        // 同じ View に .sheet を重ねると後ろの 1 つしか効かないことがあるので、見出しに付ける。
        .sheet(item: $onThisDayDate) { item in
            OnThisDaySheet(date: item.date)
                .environment(database)
        }
    }

    // MARK: - 選択日のリスト（内部スクロールのみ）

    @ViewBuilder
    private var selectedDayList: some View {
        let entries = selectedDayEntries
        if entries.isEmpty {
            VStack {
                ImasEmptyState(
                    systemImage: "calendar",
                    title: String(localized: L10n.Calendar.selectedEmptyTitle),
                    message: String(localized: L10n.Calendar.dayEmptyMessage)
                )
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity)
        } else {
            List {
                ForEach(entries) { entry in
                    Group {
                        if case .show(let row) = entry {
                            // 公演行だけ参加登録のスワイプを付ける (CalendarDayDetailView と同じ規則)。
                            DayEntryRow(
                                entry: entry,
                                onSelect: { dest in sheetDestination = dest },
                                onSelectPersonal: { event in personalDetail = event },
                                displayDate: selectedDate
                            )
                            .environment(database)
                            .attendanceSwipe(show: row.show)
                        } else {
                            DayEntryRow(
                                entry: entry,
                                onSelect: { dest in sheetDestination = dest },
                                onSelectPersonal: { event in personalDetail = event },
                                displayDate: selectedDate
                            )
                            .environment(database)
                        }
                    }
                    .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                    .listRowBackground(DS.surface)
                    .listRowSeparatorTint(DS.sep)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(DS.bg)
            .environment(\.defaultMinListRowHeight, 0)
            .refreshable {
                await syncEngine.performIncrementalSync(database: database)
                await loadEntries(for: visibleMonth)
            }
        }
    }

    // MARK: - Loading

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

// MARK: - CalendarFilterChip

private struct CalendarFilterChip: View {
    let label: String
    let systemImage: String
    var color: Color? = nil
    var seed: String? = nil
    @Binding var isOn: Bool

    var body: some View {
        ImasFilterChip(
            text: label,
            systemImage: systemImage,
            isSelected: isOn,
            seed: seed,
            color: color
        ) { isOn.toggle() }
        .accessibilityLabel(label)
        .accessibilityValue(isOn ? String(localized: L10n.Calendar.filterOnA11y) : String(localized: L10n.Calendar.filterOffA11y))
    }
}
