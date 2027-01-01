import SwiftUI

/// 「視聴したライブ」「円盤を持っているライブ」の一覧 (公演日の新しい順)。
/// 参加したライブ (`AttendedEventsListView`) とは別の記録で、回収には数えない。
struct MarkedEventsListView: View {
    let title: String
    let events: [EventWithDate]
    let emptyIcon: String
    let emptyTitle: String
    let emptyMessage: String
    let screenName: String

    var body: some View {
        List {
            ImasListSection(String(localized: L10n.Mypage.itemCount(count: events.count))) {
                ForEach(Array(events.enumerated()), id: \.element.id) { index, ew in
                    ImasEventRow(event: ew.event, date: ew.firstDate, lastDate: ew.lastDate, subtitle: ew.dateRange,
                                 banner: EventBannerService.shared.bannerURL(for: ew.event.id),
                                 rainbow: !ew.event.jointBrandIdList.isEmpty)
                        .imasStubListRow(index: index, count: events.count)
                        .imasRowLink(value: ew.event)
                }
            }
        }
        .listStyle(.plain)
        .imasForm()
        .overlay {
            if events.isEmpty {
                ImasEmptyState(systemImage: emptyIcon, title: emptyTitle, message: emptyMessage)
            }
        }
        .background(DS.bg)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .trackScreen(screenName)
        // navigationDestination(for: Event.self) は親に登録済み (AttendedEventsListView と同じ理由で置かない)。
    }
}
