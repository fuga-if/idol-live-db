import SwiftUI

/// 横メニューの区分から開く一覧の画面 (タブとは別の画面)。中身の入口はプロデュースと同じ部品。
/// 遊ぶ = GamesHubView、記録 = RecordsHubView、しらべる = ResearchHubView、お題 = PollsHubView。
struct RecordsHubView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppDatabase.self) private var database
    @State private var navPath = NavigationPath()
    @State private var sheetDestination: DetailDestination?

    var body: some View {
        NavigationStack(path: $navPath) {
            ImasPage {
                MyRecordsSection(seed: nil) { navPath.append($0) }
            }
            .navigationTitle(String(localized: L10n.Mypage.menuRecords))
            .navigationDestination(for: MyRecordRoute.self) { route in
                MyRecordDestination(route: route) { sheetDestination = $0 }
            }
            .imasSheetToolbar(.read(onClose: { dismiss() }))
            .sheet(item: $sheetDestination) { DetailSheetView(destination: $0).environment(database) }
            .task { await MyRecordsModel.shared.load() }
            .trackScreen("menu_records")
        }
    }
}

struct ResearchHubView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppDatabase.self) private var database
    @State private var sheetDestination: DetailDestination?

    var body: some View {
        NavigationStack {
            ImasPage {
                ResearchShortcutGroup(seed: nil, timelineBrandId: nil) { sheetDestination = .glossaryIndex }
            }
            .navigationTitle(String(localized: L10n.Mypage.menuResearch))
            .imasSheetToolbar(.read(onClose: { dismiss() }))
            .sheet(item: $sheetDestination) { DetailSheetView(destination: $0).environment(database) }
            .trackScreen("menu_research")
        }
    }
}

/// 横メニューの「お題」。一覧から詳細へは値 (PollRoute) で積む (PollListView は自前のスタックを持たない)。
struct PollsHubView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            PollListView()
                .navigationDestination(for: PollRoute.self) { PollRouteView(route: $0) }
                .imasSheetToolbar(.read(onClose: { dismiss() }))
                .trackScreen("menu_polls")
        }
    }
}

struct PlayHubView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            GamesHubView()
                .imasSheetToolbar(.read(onClose: { dismiss() }))
        }
    }
}
