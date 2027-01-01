import SwiftUI

// MARK: - ShowSearchPickerView

struct ShowSearchPickerView: View {
    @Environment(\.dismiss) private var dismiss
    let onSelect: (ShowWithEventName) -> Void

    @State private var query = ""
    @State private var results: [ShowWithEventName] = []
    /// 検索デバウンス用の世代 ID (SongSearchPickerView.scheduleLoad と同方式)。
    @State private var searchToken = 0

    var body: some View {
        NavigationStack {
            List {
                if results.isEmpty && !query.isEmpty {
                    ImasEmptyState(
                        systemImage: "magnifyingglass",
                        title: String(localized: L10n.Community.pickerNoResults),
                        message: String(localized: L10n.Community.pickerNoShow(query: query))
                    )
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                } else if results.isEmpty && query.isEmpty {
                    ImasEmptyState(
                        systemImage: "ticket",
                        title: String(localized: L10n.Community.pickerSearchShow),
                        message: String(localized: L10n.Community.pickerSearchShowHint)
                    )
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }

                ForEach(Array(results.enumerated()), id: \.element.id) { index, show in
                    Button {
                        AppAnalytics.tap("show_search_picker.select")
                        onSelect(show)
                        dismiss()
                    } label: {
                        // Button の中なので矢印は自前で出す。ライブ名 (副題) は前どおり
                        // 行数の制限なしで全文 (1 行に切ると長いライブ名が消える)。
                        ImasShowRow(date: String(show.date.prefix(10)), title: show.name,
                                   subtitle: eventDisplayName(show.eventName),
                                   showsChevron: true, subtitleLineLimit: Int.max)
                    }
                    .buttonStyle(.plain)
                    .imasStubListRow(index: index, count: results.count)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(DS.bg)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: String(localized: L10n.Community.pickerShowPrompt))
            .navigationTitle(String(localized: L10n.Community.pickerShowTitle))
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
                results = (try? await AppContainer.shared.showReading.allShows(limit: 50)) ?? []
            }
            .trackScreen("show_search_picker")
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
            results = (try? await AppContainer.shared.showReading.allShows(limit: 50)) ?? []
            return
        }
        results = (try? await AppContainer.shared.showReading.searchShows(query: query, limit: 30)) ?? []
    }
}
