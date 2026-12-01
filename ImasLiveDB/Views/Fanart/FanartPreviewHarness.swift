#if DEBUG
import SwiftUI

/// ファンアートの画面をシミュレータで撮る DEBUG 専用ハーネス (`PROFILE_PARTS_PREVIEW` と同じ流儀)。
///
///     SIMCTL_CHILD_SCREENSHOT_MODE=1 SIMCTL_CHILD_FAKE_FANART=1 SIMCTL_CHILD_FANART_PREVIEW=list \
///     xcrun simctl launch <udid> com.fugaif.ImasLiveDB
///
/// `idol` (アイドル詳細の段)・`list`・`detail`・`artist`・`post` (`FANART_POST_STEP=0〜2`)・`mine`。
struct FanartPreviewHarness: View {
    enum Mode: String { case idol, list, detail, artist, post, mine }

    static var envMode: Mode? {
        ProcessInfo.processInfo.environment["FANART_PREVIEW"].flatMap(Mode.init(rawValue:))
    }

    let mode: Mode
    @State private var path: [DetailDestination] = []
    @State private var idol: Idol?
    private let idolName = ProcessInfo.processInfo.environment["PREVIEW_IDOL"] ?? "天海春香"

    var body: some View {
        switch mode {
        case .post:
            FanartPostView(prefill: FanartPrefill(idolIds: ["765as_天海春香", "765as_如月千早"], songIds: ["765as_ready"]),
                           previewStep: Int(ProcessInfo.processInfo.environment["FANART_POST_STEP"] ?? "0") ?? 0,
                           previewImage: FakeFanartGallery.sampleImage())
        default:
            NavigationStack(path: $path) {
                root
                    .navigationDestination(for: DetailDestination.self) { DetailContentView(destination: $0) { path.append($0) } }
            }
            .task {
                idol = try? await AppContainer.shared.idolReading.searchIdols(query: idolName, limit: 5).first { $0.name == idolName }
            }
        }
    }

    @ViewBuilder
    private var root: some View {
        let push: (DetailDestination) -> Void = { path.append($0) }
        switch mode {
        case .idol:
            if let idol { IdolDetailView(idol: idol, navigate: push, initialSegment: 2) } else { ImasLoadingState() }
        case .list, .post:
            FanartListView(target: FanartListTarget(scope: .idol("765as_天海春香"), title: "天海春香のファンアート",
                                                    prefill: FanartPrefill(idolIds: ["765as_天海春香"])), navigate: push)
        case .detail:
            FanartDetailView(fanartId: "f0", navigate: push)
        case .artist:
            FanartArtistView(artistId: "a_haru", navigate: push)
        case .mine:
            MyFanartView()
        }
    }
}
#endif
