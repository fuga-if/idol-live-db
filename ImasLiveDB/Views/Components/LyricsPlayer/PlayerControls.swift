import SwiftUI

/// 再生画面の下: 再生位置の帯・経過と残り・操作の段。
struct PlayerControls: View {
    let item: PlayerView.Item
    let clock: PlayerClock
    let playback: LyricsPlayback
    /// みんなの「ここ好き」の人数 (付け外しの後の値)。無い行は歌詞に入っている数を使う。
    let likeCounts: [String: Int]
    let onPlay: () -> Void

    /// 曲の長さ。鳴らす前・読めないときは曲の情報か、最後の行から見積もる。
    private var durationMs: Int {
        if let duration = clock.durationMs, duration > 0 { return duration }
        if playback.isPreview { return 30_000 }
        let lastStart = item.lyrics?.lines.compactMap(\.startMs).max() ?? 0
        return item.song.durationSec.map { $0 * 1000 } ?? max(1, lastStart + 8000)
    }

    private var isLoaded: Bool { playback.isFullLoaded || playback.isPreview }

    var body: some View {
        let duration = max(1, durationMs)
        let position = clock.positionMs ?? 0
        VStack(spacing: DS.sp2) {
            seekBar(duration: duration, position: position)
            ImasPlayerTimes(positionMs: position, durationMs: duration,
                            mark: playback.isPreview ? String(localized: L10n.Songs.playerPreviewMark) : nil)
            buttons(duration: duration, position: position)
        }
    }

    private func seekBar(duration: Int, position: Int) -> some View {
        let heat = heat(duration: duration)
        return ImasLikeHeatSeekBar(
            levels: heat.levels,
            progress: isLoaded ? Double(position) / Double(duration) : nil,
            peak: heat.peakMs.map { Double($0) / Double(duration) },
            seed: item.seed,
            loop: clock.loopRange,
            allowsScrub: true
        ) { fraction in
            AppAnalytics.tap("lyrics_player.heat_seek")
            clock.followPausedUntil = .distantPast
            Task { await playback.playFrom(Int(fraction * Double(duration))) }
        }
    }

    /// ここ好きの山。歌詞が無い曲と試聴は平らな帯。
    private func heat(duration: Int) -> LyricLikeHeat {
        guard !playback.isPreview, let lyrics = item.lyrics, lyrics.hasTiming else {
            return LyricLikeHeat(levels: [], peakMs: nil)
        }
        return lyricLikeHeat(starts: lyrics.lines.map { $0.startMs.map(Int64.init) },
                             counts: lyrics.lines.map { UInt32(max(0, likeCounts[$0.id] ?? $0.likeCount)) },
                             durationMs: Int64(duration), buckets: 60)
    }

    private func buttons(duration: Int, position: Int) -> some View {
        HStack(spacing: 0) {
            if playback.hasQueue {
                ImasIconButton(systemImage: "backward.fill", label: String(localized: L10n.Songs.playerPrevious), style: .plain) {
                    AppAnalytics.tap("lyrics_player.skip_previous")
                    playback.skipPrevious()
                }
                Spacer(minLength: 0)
            }
            ImasIconButton(systemImage: "gobackward.10", label: String(localized: L10n.Songs.playerBack10), style: .plain) {
                clock.followPausedUntil = .distantPast
                playback.seek(max(0, position - 10_000))
            }
            .disabled(!isLoaded)
            Spacer(minLength: 0)
            ImasIconButton(systemImage: playback.isPlaying ? "pause.fill" : "play.fill",
                           label: playback.isPlaying ? String(localized: L10n.Songs.playerPause) : String(localized: L10n.Songs.playerPlay),
                           size: .hero, style: .filled, action: onPlay)
            Spacer(minLength: 0)
            ImasIconButton(systemImage: "goforward.10", label: String(localized: L10n.Songs.playerForward10), style: .plain) {
                clock.followPausedUntil = .distantPast
                playback.seek(min(duration, position + 10_000))
            }
            .disabled(!isLoaded)
            if playback.hasQueue {
                Spacer(minLength: 0)
                ImasIconButton(systemImage: "forward.fill", label: String(localized: L10n.Songs.playerNext), style: .plain) {
                    AppAnalytics.tap("lyrics_player.skip_next")
                    playback.skipNext()
                }
                .disabled(!playback.canSkipNext)
            }
        }
        .padding(.horizontal, playback.hasQueue ? 0 : DS.sp8)
    }
}

/// 区切りの段: 今の区切りの名前・くり返す・今の行の ♥。
struct PlayerSectionRow: View {
    let song: Song
    let lyrics: Lyrics
    let clock: PlayerClock
    let playback: LyricsPlayback
    let onLike: (LyricLine) -> Void

    /// ♥ を付ける先 (今の行)。歌が無いところでは nil。
    private var line: LyricLine? {
        lyrics.lines.first { $0.id == clock.activeLineId && $0.kind == .lyric }
    }

    private var name: String? {
        guard let index = clock.loopIndex ?? clock.sectionIndex, clock.sections.indices.contains(index) else { return nil }
        let marker = Int(clock.sections[index].marker)
        return lyrics.lines.indices.contains(marker) ? lyrics.lines[marker].text : nil
    }

    var body: some View {
        let line = line
        let isLiked = line.map { UserMarkService.shared.lyricLikes(songId: song.id).contains($0.id) } ?? false
        let isLooping = clock.loopIndex != nil
        let canLoop = playback.isFullLoaded && (isLooping || clock.loopableIndex != nil)
        ImasPlayerSection(
            name: name,
            isLooping: canLoop ? isLooping : nil,
            loopTitle: isLooping ? String(localized: L10n.Songs.playerRepeating) : String(localized: L10n.Songs.playerRepeat),
            isLiked: isLiked,
            likeLabel: isLiked ? String(localized: L10n.Songs.likeRemove) : String(localized: L10n.Songs.likeAdd),
            canLike: line != nil,
            onLoop: {
                AppAnalytics.tap("lyrics_player.toggle_repeat")
                clock.toggleLoop()
            },
            onLike: { if let line { onLike(line) } }
        )
    }
}
