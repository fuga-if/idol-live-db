import SwiftUI

/// 横メニューの区分から開く一覧の画面 (タブとは別の画面)。中身の入口はプロデュースと同じ部品。
/// 遊ぶ = GamesHubView、記録 = RecordsHubView、しらべる = ResearchHubView、みんな = CommunityHubView。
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
            .navigationTitle("記録")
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
            .navigationTitle("しらべる")
            .imasSheetToolbar(.read(onClose: { dismiss() }))
            .sheet(item: $sheetDestination) { DetailSheetView(destination: $0).environment(database) }
            .trackScreen("menu_research")
        }
    }
}

struct CommunityHubView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ImasPage {
                CommunityShortcutGroup(seed: nil)
            }
            .navigationTitle("みんな")
            // お題の一覧から詳細へ (プロデュースと同じく親の 1 スタックに積む)。
            .navigationDestination(for: PollRoute.self) { PollRouteView(route: $0) }
            .imasSheetToolbar(.read(onClose: { dismiss() }))
            .trackScreen("menu_community")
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
