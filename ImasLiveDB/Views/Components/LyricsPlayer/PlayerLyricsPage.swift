import SwiftUI

/// 再生画面の真ん中: 流れる歌詞。
///
/// - 行をタップ … その行の歌い出しへ飛ぶ (時刻のある行だけ)
/// - 行をダブルタップ … ここ好き
/// - 指でスクロール … 数秒は追従を止める
///
/// ⚠️ 歌詞の本文にテキスト選択・コピー・共有の口を付けないこと (`SongLyricsTab` 冒頭)。
struct PlayerLyricsPage: View {
    let item: PlayerView.Item
    let lyrics: Lyrics
    let playback: LyricsPlayback
    let clock: PlayerClock
    /// フル尺で鳴らし始められなかった。
    let startFailed: Bool
    let onLike: (LyricLine) -> Void
    let onEditTimings: () -> Void
    let onDismiss: () -> Void

    @Environment(\.colorScheme) private var scheme

    private var hasTiming: Bool { lyrics.hasTiming }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: DS.sp5) {
                    if !hasTiming { noTimingNote }
                    if startFailed {
                        // 鳴らそうとしたサービスの名前で言う (Spotify なのに「Apple Music で」と出さない)。文はコア。
                        ImasNote(fullPlaybackFailedNote(service: MusicKitService.shared.fullPlaybackService, need: .listen),
                                 systemImage: "music.note")
                    }
                    let likes = UserMarkService.shared.lyricLikes(songId: item.song.id)
                    let cues = item.cast.nameCues(lyrics.lines)
                    ForEach(Array(lyrics.lines.enumerated()), id: \.element.id) { index, line in
                        row(line, cue: index < cues.count ? cues[index] : .hidden, isLiked: likes.contains(line.id))
                            .id(line.id)
                    }
                }
                .padding(.horizontal, DS.sp6)
                .padding(.vertical, DS.sp8)
            }
            .onChange(of: clock.activeLineId) { _, id in
                guard let id, Date() >= clock.followPausedUntil else { return }
                withAnimation(.spring(response: 0.45, dampingFraction: 0.9)) { scroll(proxy, to: id) }
            }
            // ジャケットや次の曲から戻ったとき、今の行を出す。
            .onAppear { if let id = clock.activeLineId { scroll(proxy, to: id) } }
            .modifier(PausesLyricsFollow(until: Binding(get: { clock.followPausedUntil },
                                                        set: { clock.followPausedUntil = $0 })))
            .modifier(OverscrollDismiss { onDismiss() })
        }
    }

    private func scroll(_ proxy: ScrollViewProxy, to id: String) {
        proxy.scrollTo(id, anchor: UnitPoint(x: 0.5, y: 0.38))
    }

    private var noTimingNote: some View {
        VStack(alignment: .leading, spacing: DS.sp3) {
            ImasNote(String(localized: L10n.Songs.playerNoTiming), systemImage: "metronome")
            if AuthService.shared.isSignedIn {
                ImasButton(title: String(localized: L10n.Songs.timingRecord), systemImage: "metronome", role: .secondary, size: .small) {
                    onEditTimings()
                }
            }
        }
    }

    @ViewBuilder
    private func row(_ line: LyricLine, cue: LyricPartNameCue, isLiked: Bool) -> some View {
        switch line.kind {
        case .blank:
            Color.clear.frame(height: DS.sp2)
        case .lyric, .marker:
            PlayerLyricRow(line: line, cue: cue, cast: item.cast, seed: item.seed, isLiked: isLiked,
                           isCurrent: !hasTiming || line.id == (line.isOverlay ? clock.activeOverlayId : clock.activeLineId),
                           activeCallId: clock.activeCallId)
                .contentShape(Rectangle())
                .onTapGesture(count: 2) { if line.kind == .lyric { onLike(line) } }
                .onTapGesture {
                    guard let start = line.startMs else { return }
                    AppAnalytics.tap("lyrics_player.seek_line")
                    clock.followPausedUntil = .distantPast
                    Task { await playback.playFrom(start) }
                }
                .accessibilityAction(named: isLiked ? String(localized: L10n.Songs.likeRemove) : String(localized: L10n.Songs.likeAdd)) {
                    if line.kind == .lyric { onLike(line) }
                }
        }
    }
}

/// 再生画面の歌詞 1 行と、その下のコール。歌詞の面と、ジャケットの下の 1 行で同じものを使う。
struct PlayerLyricRow: View {
    let line: LyricLine
    let cue: LyricPartNameCue
    let cast: LyricPartCast
    let seed: String?
    let isLiked: Bool
    let isCurrent: Bool
    let activeCallId: String?

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: DS.sp1) {
            names
            if line.isOverlay {
                // 行まるごとの被せ。メインとは別に、自分の時刻で光る 2 段目。
                let overlay = lyricOverlaySplit(text: line.text).overlay
                ImasPlayerOverlayLine(text: overlay ?? line.text, isCurrent: isCurrent,
                                      echoes: overlayEchoes(mapped: overlay != nil), look: .player, seed: seed)
            } else {
                // 行の中の括弧 (追いかけ) は本文から外して、すぐ下に 2 段目として重ねる。
                let split = lyricOverlaySplit(text: line.text)
                let mainText = split.main.isEmpty ? line.text : split.main
                ImasPlayerLyricLine(text: mainText, isCurrent: isCurrent,
                                    isMarker: line.kind == .marker, isLiked: isLiked,
                                    echoes: line.calls.filter { line.echoes($0) }.compactMap { call in
                                        // 被せを外したメインの行の中の位置に置き直す (被せに掛かるものは印を付けない)。
                                        lyricMainRange(text: line.text, start: UInt32(call.start), end: UInt32(call.end))
                                            .map { .init(start: Int($0.start), end: Int($0.end)) }
                                    },
                                    // 歌う人は字の下に担当色の線で (被せを外した本文の位置に置き直す)。
                                    parts: cast.marks(line, scheme: scheme, mapRange: mainText == line.text ? nil : { start, end in
                                        lyricMainRange(text: line.text, start: UInt32(start), end: UInt32(end))
                                            .map { (Int($0.start), Int($0.end)) }
                                    }),
                                    look: .player, seed: seed)
                if let overlay = split.overlay, !split.main.isEmpty {
                    ImasPlayerOverlayLine(text: overlay, isCurrent: isCurrent,
                                          echoes: overlayEchoes(mapped: true), look: .player, seed: seed)
                }
            }
            // 歌詞と同じ文字のコールは行に出さず、上の歌詞に印を付ける。
            ForEach(line.calls.filter { !line.echoes($0) }) { call in
                PlayerCallRow(call: call, cast: cast, seed: seed, isActive: call.id == activeCallId)
            }
        }
    }

    @ViewBuilder
    private var names: some View {
        switch cue {
        case .hidden: EmptyView()
        case .names: ImasPartNames(groups: cast.groups(line), inPlayer: true)
        case .everyone: ImasPartNames(names: [String(localized: L10n.Songs.lyricsTabEveryone)], inPlayer: true)
        }
    }

    /// 被せの段に引く同時コールの印 (括弧の中の位置を被せの段の位置に置き直す。規則はコア)。
    private func overlayEchoes(mapped: Bool) -> [ImasPlayerLyricLine.Echo] {
        line.calls.filter { line.echoes($0) }.compactMap { call in
            let range = mapped
                ? lyricOverlayRange(text: line.text, start: UInt32(call.start), end: UInt32(call.end))
                    .map { (Int($0.start), Int($0.end)) }
                : (call.start, call.end)
            return range.map { .init(start: $0.0, end: $0.1) }
        }
    }
}

/// 歌詞の下に流すコール 1 つ。ペンライトは文言でなく、色の棒とメモで出す。
struct PlayerCallRow: View {
    let call: LyricCall
    let cast: LyricPartCast
    let seed: String?
    let isActive: Bool

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let marker = call.hasAnchor ? "↳" : "»"
        if let penlight = call.penlight {
            let look = PenlightLook(penlight: penlight, cast: cast)
            ImasPlayerPenlightLine(marker: marker, fill: look.fill, note: penlight.note,
                                   description: look.description, isActive: isActive, look: .player)
        } else {
            ImasPlayerCallLine(marker: marker, text: call.text,
                               color: call.emphasis.color(accent: ImasTheme.derive(seed: seed, scheme: scheme).accent),
                               isActive: isActive, look: .player)
        }
    }
}
