#if DEBUG
import SwiftUI

/// 公演の画面を直接開いて撮る DEBUG 専用ハーネス (記録は書かない。開くだけ)。
///
///     SIMCTL_CHILD_SCREENSHOT_MODE=1 SIMCTL_CHILD_SHOW_PAGE_PREVIEW=event:<ライブ id> \
///     xcrun simctl launch <udid> com.fugaif.ImasLiveDB
///
/// 値: `event:<id>` (ライブから開く) / `show:<id>` (公演から開く) /
///     `attended` (参加を付けた公演のうち、いちばん新しい開催済みのもの。記録したあとの参加レポを見る)
///
/// 画面はライブのタブに積む (タブバーは出したまま、戻るでライブの一覧へ)。全画面で重ねていた頃は
/// 閉じる手が無く、実機でこの起動のまま使うとタブバーごと動線が消えて抜けられなかった。
struct ShowPagePreviewHarness: View {
    static var envTarget: String? {
        ProcessInfo.processInfo.environment["SHOW_PAGE_PREVIEW"].flatMap { $0.isEmpty ? nil : $0 }
    }

    /// ライブのタブの `NavigationStack` に積む値。
    struct Route: Hashable {
        let target: String
    }

    /// 起動して最初にライブの一覧が出たとき 1 度だけ積む (戻ったあとにまた積まない)。
    @MainActor private static var launchRouteTaken = false

    @MainActor static func takeLaunchRoute() -> Route? {
        guard !launchRouteTaken, let envTarget else { return nil }
        launchRouteTaken = true
        return Route(target: envTarget)
    }

    /// セトリの表示 (`SHOW_PAGE_DISPLAY=simple|normal|detailed`)。保存してある設定は書き換えない。
    static var displayOverride: String? {
        guard envTarget != nil else { return nil }
        return ProcessInfo.processInfo.environment["SHOW_PAGE_DISPLAY"].flatMap { $0.isEmpty ? nil : $0 }
    }

    /// セトリ画像のシートを開いた状態で撮る (`SHOW_PAGE_SHARE_IMAGE=1`)。
    static var opensShareImage: Bool {
        envTarget != nil && ProcessInfo.processInfo.environment["SHOW_PAGE_SHARE_IMAGE"] == "1"
    }

    /// ライブ中のメモを運営でなくても出す (`SHOW_PAGE_LIVE_MEMO=1` で入口、`=open` でメモを開いた状態)。
    /// このときは確認の「まとめて反映する」を押しても本番に送らない (`LiveMemoReviewView.submit`)。
    static var forcesLiveMemo: Bool {
        envTarget != nil && ["1", "open"].contains(ProcessInfo.processInfo.environment["SHOW_PAGE_LIVE_MEMO"] ?? "")
    }

    static var opensLiveMemo: Bool {
        envTarget != nil && ProcessInfo.processInfo.environment["SHOW_PAGE_LIVE_MEMO"] == "open"
    }

    /// セトリタブの見せ方 (`SHOW_PAGE_SETLIST_VIEW=matrix` で歌唱表)。
    static var setlistViewOverride: ShowPageSetlistView? {
        guard envTarget != nil else { return nil }
        return ProcessInfo.processInfo.environment["SHOW_PAGE_SETLIST_VIEW"].flatMap(ShowPageSetlistView.init(rawValue:))
    }

    /// 焼いたセトリ画像を Documents/share_debug/ に PNG で書き出す (`SETLIST_SHARE_IMAGE_DUMP=1`)。
    /// 実機で焼いた画像を `devicectl device copy from` で取り出して確かめるため。
    static func dumpShareImages(_ images: [String: UIImage]) {
        guard ProcessInfo.processInfo.environment["SETLIST_SHARE_IMAGE_DUMP"] == "1",
              let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
        let dir = docs.appendingPathComponent("share_debug", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for (name, image) in images {
            try? image.pngData()?.write(to: dir.appendingPathComponent("\(name).png"))
        }
    }

    /// 画面そのものを Documents/share_debug/<name>.png に書き出す (`SETLIST_SHARE_IMAGE_DUMP=1`)。
    /// iOS 17 以降の実機は外から画面を撮れないので、アプリが自分の窓を描いて残す。
    @MainActor
    static func dumpWindow(name: String, after seconds: Double) async {
        guard ProcessInfo.processInfo.environment["SETLIST_SHARE_IMAGE_DUMP"] == "1" else { return }
        try? await Task.sleep(for: .seconds(seconds))
        guard let window = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene }).flatMap(\.windows).first(where: \.isKeyWindow) else { return }
        let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        dumpShareImages([name: image])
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
        Group {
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
