#if DEBUG
import SwiftUI

/// 曲の詳細を直接開く DEBUG 専用ハーネス (`SHOW_PAGE_PREVIEW` と同じ流儀)。
///
///     SIMCTL_CHILD_SONG_DETAIL_PREVIEW=765as_蒼い鳥 xcrun simctl launch booted com.fugaif.ImasLiveDB
///
/// `SETLIST_SHARE_IMAGE_DUMP=1` を一緒に渡すと、開いて数秒後の画面を
/// Documents/share_debug/song_<id>.png に書き出す (実機は外から画面を撮れないため)。
struct SongDetailPreviewHarness: View {
    static var envTarget: String? {
        ProcessInfo.processInfo.environment["SONG_DETAIL_PREVIEW"].flatMap { $0.isEmpty ? nil : $0 }
    }

    let songId: String
    @State private var song: Song?

    var body: some View {
        Group {
            if let song {
                DetailSheetView(destination: .song(song))
            } else {
                EmptyView()
            }
        }
        .task {
            song = try? await AppContainer.shared.songReading.song(id: songId)
            await ShowPagePreviewHarness.dumpWindow(name: "song_\(songId)", after: 4)
        }
    }
}
#endif
