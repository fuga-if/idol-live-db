import os
import SwiftUI

struct FilteredEventsView: View {
    @Environment(AppDatabase.self) private var database
    let criterion: EventFilterCriterion
    /// 共有 NavigationStack の path へ push するクロージャ (兄弟 Filtered*View と同様)。
    let navigate: (DetailDestination) -> Void

    @State private var eventsWithDate: [EventWithDate] = []
    @State private var isLoading = true

    var body: some View {
        Group {
            if isLoading {
                ImasLoadingState()
            } else if eventsWithDate.isEmpty {
                ImasEmptyState(
                    systemImage: "music.mic",
                    title: String(localized: L10n.Components.filteredNoEvents)
                )
            } else {
                List {
                    ImasListSummary(count: eventsWithDate.count, unit: String(localized: L10n.Components.unitItems))
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(DS.bg)
                        .listRowSeparator(.hidden)
                    ForEach(Array(eventsWithDate.enumerated()), id: \.element.id) { index, ew in
                        Button { navigate(.event(ew.event)) } label: {
                            // 種別は生の内部値ではなくラベルで出す。未分類なら日付だけ。
                            // 行の日付欄 (`date:`) は年を持たないので、副題には年の分かる
                            // 日付 (コアの開催期間表示、無ければ初日) を添えて重ねる。
                            ImasEventRow(
                                event: ew.event,
                                date: ew.firstDate,
                                lastDate: ew.lastDate,
                                subtitle: [
                                    EventType(rawValue: ew.event.eventType)?.displayLabel,
                                    ew.dateRange ?? ew.firstDate,
                                ].compactMap { $0 }.joined(separator: "  "),
                                banner: EventBannerService.shared.bannerURL(for: ew.event.id),
                                rainbow: !ew.event.jointBrandIdList.isEmpty,
                                showsChevron: true
                            )
                        }
                        .buttonStyle(.plain)
                        .imasStubListRow(index: index, count: eventsWithDate.count)
                    }
                }
                .imasList()
            }
        }
        .navigationTitle(criterion.navigationTitle)
        .navigationBarTitleDisplayMode(.inline)
        .task { await loadEvents() }
        .trackScreen("filtered_events")
    }

    private func loadEvents() async {
        isLoading = true
        do {
            eventsWithDate = try await AppContainer.shared.eventReading.eventsWithDate(criterion: criterion, includeEmpty: true)
        } catch {
            Logger.database.error("load_failed filtered_events: \(error.localizedDescription)")
            eventsWithDate = []
        }
        isLoading = false
    }
}
