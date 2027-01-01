#if DEBUG
import SwiftUI

/// 再生画面の撮影用 (確認用の枝だけ。develop へ入れない)。歌詞はダミー。
struct PlayerShotHarness: View {
    static var mode: String? { ProcessInfo.processInfo.environment["PLAYER_SHOT"] }
    static let ids = ["765as_colorful_days", "765as_蒼い鳥", "765as_ready", "765as_go_my_way", "765as_蒼い鳥"]

    @State private var entry: LyricsSession.Entry?
    @State private var startedAt = Date()
    @State private var isReady = false

    var body: some View {
        Group {
            if let entry {
                PlayerView(opening: .init(entry: entry, playback: playback), onEditTimings: { _ in }, onOpenSong: { _ in })
            } else if isReady {
                PlayerView(onEditTimings: { _ in }, onOpenSong: { _ in })
            } else {
                DS.bg
            }
        }
        .task { await load() }
    }

    private var playback: LyricsPlayback {
        let startedAt = startedAt
        return .init(isFullLoaded: true, isPlaying: true,
                     positionMs: { 20_000 + Int(Date().timeIntervalSince(startedAt) * 300) },
                     startFull: { true }, durationMs: { 200_000 }, hasQueue: true, canSkipNext: true)
    }

    private func load() async {
        let reading = AppContainer.shared.songReading
        MusicKitService.shared.debugPretend(ids: Self.ids, index: 0, full: Self.mode != "preview")
        await NowPlayingModel.shared.refresh()
        guard Self.mode == "lyrics", let song = try? await reading.song(id: Self.ids[0]),
              let base = try? await FakeLyricsReading().lyrics(songId: song.id) else { isReady = true; return }
        let artists = (try? await reading.songArtists(songId: song.id, role: "original")) ?? []
        var n = 0
        let lines = base.lines.enumerated().map { i, l -> LyricLine in
            var line = LyricLine(id: l.id, ord: l.ord, kind: l.kind, text: l.kind == .lyric && i % 7 == 3 ? l.text + "（追いかけ）" : l.text,
                                 section: l.section, startMs: l.kind == .blank ? nil : i * 4000, clap: l.clap,
                                 calls: l.calls.enumerated().map { k, c in
                                     var call = c
                                     call.startMs = i * 4000 + 1500 + k * 500
                                     return call
                                 },
                                 likeCount: [0, 1, 2, 5, 9, 4, 1, 0, 3, 6][i % 10])
            if line.kind == .lyric, !artists.isEmpty {
                line.singers = n % 5 == 4 ? artists.map(\.id) : [artists[(n / 2) % artists.count].id]
                n += 1
            }
            return line
        }
        entry = .init(song: song, seed: BrandColors.hex(for: song.brandId), artistLine: artists.map(\.name).joined(separator: "、"),
                      artworkURL: song.artworkUrl.flatMap(URL.init(string:)),
                      lyrics: Lyrics(songId: song.id, source: nil, updatedAt: base.updatedAt, lines: lines, status: base.status),
                      cast: LyricPartCast(artists: artists))
    }
}
#endif
