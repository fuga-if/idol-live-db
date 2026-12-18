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

    /// セトリの表示 (`SHOW_PAGE_DISPLAY=simple|normal|detailed`)。保存してある設定は書き換えない。
    static var displayOverride: String? {
        guard envTarget != nil else { return nil }
        return ProcessInfo.processInfo.environment["SHOW_PAGE_DISPLAY"].flatMap { $0.isEmpty ? nil : $0 }
    }

    /// 参戦レポの見本 (`SHOW_PAGE_FAKE_NOTES=others` でみんなの分だけ、`mine` で自分の分も)。
    /// 指定が無ければ nil (本物の API を読む)。
    static var sampleNotes: (mine: NoteService.Item?, others: [NoteService.Item])? {
        guard let mode = ProcessInfo.processInfo.environment["SHOW_PAGE_FAKE_NOTES"], !mode.isEmpty else { return nil }
        func note(_ id: String, _ title: String, _ preview: String, _ name: String, _ date: String, _ likes: Int) -> NoteService.Item {
            NoteService.Item(
                id: id, kind: ShowReportController.reportKind, title: title, preview: preview, charCount: nil,
                showId: nil, showIds: nil, likeCount: likes, publishedAt: date, updatedAt: nil,
                author: .init(name: name, handle: nil, avatarUrl: nil), status: "published")
        }
        let others = [
            note("s1", "標がピアノから始まった夜", "1曲目の標がピアノから始まって、イントロの時点でもう泣いてた。13人そろって歌うと音が厚い。", "あお", "2026-11-08 22:10:00", 24),
            note("s2", "luna say maybe の照明の話", "照明が青一色になって、会場の空気が一気に変わった。", "みつ", "2026-11-09 09:30:00", 9),
            note("s3", "FINAL を見届けた", "ツアーの最後を見届けられてよかった。", "ゆう", "2026-11-10 20:00:00", 3),
        ]
        let mine = mode == "mine"
            ? note("s0", "標から始まった Kアリーナの夜", "開演前の影ナレからもう駄目だった。1曲目のイントロで、ピアノの音が会場に広がって…", "ふが", "2026-11-08 23:00:00", 12)
            : nil
        return (mine, others)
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
