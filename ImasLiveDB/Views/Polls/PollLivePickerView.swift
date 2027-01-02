import SwiftUI

/// みんなの投票でライブか公演を 1 つ選ぶ画面 (選択シート。選んだ瞬間に閉じる)。
///
/// 参加したライブ・公演を先頭に、その下にすべて (新しい順)。名前・会場で絞る (照合はコアの `TextSearchCatalog`)。
/// 候補・主役・投票の 3 か所で同じものを使う (ライブと公演の選択はこれが唯一)。
struct PollLivePickerView: View {
    enum Mode { case event, show }

    let mode: Mode
    /// ブランド限定のお題のときの許可ブランド (nil なら全部)。
    var restrictedBrandIds: Set<String>? = nil
    /// もう選んである id (印を付けて出す)。
    var selectedIds: Set<String> = []
    let onPick: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var items: [Item] = []
    @State private var attendedIds: Set<String> = []
    @State private var catalog: TextSearchCatalog?
    @State private var query = ""
    @State private var isLoading = true

    struct Item: Identifiable {
        let id: String
        let title: String
        let subtitle: String?
        let date: String?
        let brandId: String?
        let event: Event?
    }

    var body: some View {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        let shown = trimmed.isEmpty ? items : (catalog?.filter(items, needle: trimmed) ?? items)
        let attended = shown.filter { attendedIds.contains($0.id) }
        NavigationStack {
            Group {
                if isLoading {
                    ImasLoadingState()
                } else if shown.isEmpty {
                    ImasEmptyState(.noResults, title: String(localized: L10n.Polls.liveNoResults))
                } else {
                    List {
                        if !attended.isEmpty {
                            ImasListSection(mode == .event ? String(localized: L10n.Polls.liveAttendedEvents) : String(localized: L10n.Polls.liveAttendedShows), count: "\(attended.count)") {
                                ForEach(Array(attended.enumerated()), id: \.element.id) { index, item in
                                    row(item).imasStubListRow(index: index, count: attended.count)
                                }
                            }
                        }
                        ImasListSection(mode == .event ? String(localized: L10n.Polls.liveAllEvents) : String(localized: L10n.Polls.liveAllShows), count: "\(shown.count)") {
                            ForEach(Array(shown.enumerated()), id: \.element.id) { index, item in
                                row(item).imasStubListRow(index: index, count: shown.count)
                            }
                        }
                    }
                    .imasList()
                }
            }
            .background(DS.bg)
            .navigationTitle(mode == .event ? String(localized: L10n.Polls.liveEvents) : String(localized: L10n.Polls.liveShows))
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, prompt: mode == .event ? String(localized: L10n.Polls.liveSearchEvents) : String(localized: L10n.Polls.liveSearchShows))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    ImasToolbarButton(systemImage: "xmark", label: String(localized: L10n.Common.actionCancel)) { dismiss() }
                }
            }
            .task { await load() }
            .trackScreen("poll_live_picker")
        }
    }

    @ViewBuilder
    private func row(_ item: Item) -> some View {
        let badges = selectedIds.contains(item.id) ? [ImasBadgeSpec(text: String(localized: L10n.Polls.selected), kind: .positive)] : []
        Button {
            AppAnalytics.tap("poll_live_picker.pick")
            onPick(item.id)
            dismiss()
        } label: {
            switch mode {
            case .event:
                if let event = item.event {
                    ImasEventRow(event: event, date: item.date, subtitle: item.subtitle, badges: badges)
                }
            case .show:
                ImasShowRow(date: item.date ?? "", title: item.title, subtitle: item.subtitle,
                            brandHex: BrandColors.hex(for: item.brandId), badges: badges, subtitleLineLimit: 2)
            }
        }
        .buttonStyle(.plain)
    }

    private func load() async {
        defer { isLoading = false }
        let c = AppContainer.shared
        let events = (try? await c.eventReading.eventsWithFirstDate(brandId: nil, includeEmpty: false, liveOnly: true, kinds: nil)) ?? []
        let allowed: (String?) -> Bool = { brand in
            guard let restrictedBrandIds else { return true }
            return brand.map(restrictedBrandIds.contains) ?? false
        }
        switch mode {
        case .event:
            attendedIds = Set(((try? await c.eventReading.attendedEventsWithDate()) ?? []).map(\.event.id))
            items = events
                .filter { allowed($0.event.brandId) }
                .sorted { ($0.firstDate ?? "") > ($1.firstDate ?? "") }
                .map { Item(id: $0.event.id, title: eventDisplayName($0.event.name), subtitle: $0.dateRange,
                            date: $0.firstDate, brandId: $0.event.brandId, event: $0.event) }
        case .show:
            let brandByEvent = Dictionary(events.map { ($0.event.id, $0.event.brandId) }, uniquingKeysWith: { a, _ in a })
            attendedIds = Set(UserMarkService.shared.allMarked(kind: .attended, entity: .show))
            items = ((try? await c.showReading.allShows(limit: 20_000)) ?? [])
                .filter { allowed(brandByEvent[$0.eventId] ?? nil) }
                .sorted { $0.date > $1.date }
                .map { show in
                    Item(id: show.id, title: show.name,
                         subtitle: [eventDisplayName(show.eventName), show.venue].compactMap { $0 }.joined(separator: " · "),
                         date: show.date, brandId: brandByEvent[show.eventId] ?? nil, event: nil)
                }
        }
        catalog = TextSearchCatalog(fieldsPerItem: items.map { [$0.title, $0.subtitle] })
    }
}

/// 披露 (公演 × 曲) を選ぶ 2 段目: 選んだ曲の披露の一覧。1 段目の曲は `SongSearchPickerView` で選ぶ
/// (曲のピッカーは閉じると自分を閉じるので、呼び出し側が「曲 → 披露」の 2 枚のシートをつなぐ)。
/// 決めた披露の候補 id はコアの `pollPerformanceKey` で組む。
struct PollPerformancePickerView: View {
    let song: Song
    let onPick: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var history: [PerformanceHistoryRow] = []
    @State private var isLoading = true

    var body: some View {
        NavigationStack {
            Group {
                if isLoading {
                    ImasLoadingState()
                } else if history.isEmpty {
                    ImasEmptyState(.empty, title: String(localized: L10n.Polls.performanceEmpty))
                } else {
                    List {
                        ImasListSection(String(localized: L10n.Polls.performanceSection(title: song.title)), count: "\(history.count)") {
                            ForEach(Array(history.enumerated()), id: \.element.showId) { index, row in
                                Button {
                                    AppAnalytics.tap("poll_performance_picker.pick")
                                    onPick(pollPerformanceKey(showId: row.showId, songId: song.id))
                                    dismiss()
                                } label: {
                                    ImasShowRow(date: row.date, title: row.showName,
                                                subtitle: "\(eventDisplayName(row.eventName)) · M\(row.position)",
                                                brandHex: BrandColors.hex(for: song.brandId), subtitleLineLimit: 2)
                                }
                                .buttonStyle(.plain)
                                .imasStubListRow(index: index, count: history.count)
                            }
                        }
                    }
                    .imasList()
                }
            }
            .background(DS.bg)
            .navigationTitle(String(localized: L10n.Polls.performanceTitle))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    ImasToolbarButton(systemImage: "xmark", label: String(localized: L10n.Common.actionCancel)) { dismiss() }
                }
            }
            .task(id: song.id) {
                history = ((try? await AppContainer.shared.songReading.songPerformanceHistory(songId: song.id)) ?? [])
                    .sorted { $0.date > $1.date }
                isLoading = false
            }
            .trackScreen("poll_performance_picker")
        }
    }
}
