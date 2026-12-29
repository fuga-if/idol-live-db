import SwiftUI

// MARK: - EventSearchPickerView

struct EventSearchPickerView: View {
    @Environment(\.dismiss) private var dismiss
    let onSelect: (Event) -> Void

    @State private var query = ""
    @State private var results: [Event] = []
    /// 検索デバウンス用の世代 ID (SongSearchPickerView.scheduleLoad と同方式)。
    @State private var searchToken = 0

    var body: some View {
        NavigationStack {
            List {
                if results.isEmpty && !query.isEmpty {
                    ImasEmptyState(
                        systemImage: "magnifyingglass",
                        title: String(localized: L10n.Community.pickerNoResults),
                        message: String(localized: L10n.Community.pickerNoEvent(query: query))
                    )
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                } else if results.isEmpty && query.isEmpty {
                    ImasEmptyState(
                        systemImage: "calendar",
                        title: String(localized: L10n.Community.pickerSearchEvent),
                        message: String(localized: L10n.Community.pickerSearchEventHint)
                    )
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }

                ForEach(Array(results.enumerated()), id: \.element.id) { index, event in
                    Button {
                        AppAnalytics.tap("event_search_picker.select")
                        onSelect(event)
                        dismiss()
                    } label: {
                        // Button の中なので矢印は自前で出す (NavigationLink と違い OS が出さない)。
                        ImasEventRow(event: event, subtitle: event.brandId, showsChevron: true)
                    }
                    .buttonStyle(.plain)
                    .imasStubListRow(index: index, count: results.count)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(DS.bg)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: String(localized: L10n.Community.pickerEventPrompt))
            .navigationTitle(String(localized: L10n.Community.pickerEventTitle))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel(String(localized: L10n.Common.actionCancel))
                }
            }
            .onChange(of: query) { _, newValue in
                scheduleSearch(query: newValue)
            }
            .task {
                results = (try? await AppContainer.shared.eventReading.events(brandId: nil)) ?? []
            }
            .trackScreen("event_search_picker")
        }
    }

    /// 入力中の連打を抑える簡易デバウンス + 古い検索結果が新しい入力を上書きしないための
    /// 世代ガード。
    private func scheduleSearch(query: String) {
        searchToken += 1
        let token = searchToken
        Task {
            try? await Task.sleep(nanoseconds: 200_000_000)
            guard token == searchToken else { return }
            await performSearch(query: query)
        }
    }

    private func performSearch(query: String) async {
        if query.isEmpty {
            results = (try? await AppContainer.shared.eventReading.events(brandId: nil)) ?? []
            return
        }
        results = (try? await AppContainer.shared.eventReading.searchEventsByNameOrVenue(query: query, limit: 100)) ?? []
    }
}
