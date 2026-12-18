#if DEBUG
import SwiftUI

/// 公演の画面を直接開いて撮る DEBUG 専用ハーネス (記録は書かない。開くだけ)。
///
///     SIMCTL_CHILD_SCREENSHOT_MODE=1 SIMCTL_CHILD_SHOW_PAGE_PREVIEW=event:<ライブ id> \
///     xcrun simctl launch <udid> com.fugaif.ImasLiveDB
///
/// 値: `event:<id>` (ライブから開く) / `show:<id>` (公演から開く) /
///     `attended` (参加を付けた公演のうち、いちばん新しい開催済みのもの。記録したあとの参加レポを見る)
struct ShowPagePreviewHarness: View {
    static var envTarget: String? {
        ProcessInfo.processInfo.environment["SHOW_PAGE_PREVIEW"].flatMap { $0.isEmpty ? nil : $0 }
    }

    let target: String
    @State private var event: Event?
    @State private var show: Show?
    @State private var missing = false

    var body: some View {
        NavigationStack {
            if let show {
                ShowPageView(show: show)
            } else if let event {
                ShowPageView(event: event)
            } else if missing {
                ImasEmptyState(systemImage: "questionmark.circle", title: "開く公演が見つかりません", message: target)
            } else {
                ImasLoadingState()
            }
        }
        .task { await resolve() }
    }

    private func resolve() async {
        if let id = target.split(separator: ":", maxSplits: 1).dropFirst().first.map(String.init) {
            if target.hasPrefix("event:") {
                event = try? await AppContainer.shared.eventReading.event(id: id)
            } else if target.hasPrefix("show:") {
                show = try? await AppContainer.shared.showReading.show(id: id)
            }
        } else if target == "attended" {
            let today = JSTDay.today()
            let options = (try? await AppDatabase.shared.attendedShowOptionsAsync()) ?? []
            for option in options where option.date <= today {
                if let found = try? await AppContainer.shared.showReading.show(id: option.id) {
                    show = found
                    break
                }
            }
        }
        missing = event == nil && show == nil
    }
}
#endif
