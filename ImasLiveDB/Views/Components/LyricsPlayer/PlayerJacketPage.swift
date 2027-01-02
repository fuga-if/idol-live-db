import SwiftUI

/// 再生画面の真ん中: ジャケット。下に今の行を 1 つだけ。歌詞が無い曲はそのことと投稿の入口。
///
/// ⚠️ 今の行にもテキスト選択・コピー・共有の口を付けないこと (`SongLyricsTab` 冒頭)。
struct PlayerJacketPage: View {
    enum LyricsState {
        case ready(Lyrics)
        /// 歌詞が用意されていないと分かった。
        case absent(canSubmit: Bool)
        case needsSignIn
        /// まだ分からない (読み込み中・取れなかった・試聴)。何も言わない。
        case unknown
    }

    let item: PlayerView.Item
    let clock: PlayerClock
    let lyricsState: LyricsState
    let onOpenLyrics: () -> Void
    let onSubmitLyrics: () -> Void

    var body: some View {
        ImasPlayerJacket(title: item.song.title, subtitle: item.artistLine, seed: item.seed,
                         imageURL: item.artworkURL, source: AnyView(LyricsPiPSource())) {
            PlayerFavoriteButton(song: item.song)
        } below: {
            below
        }
    }

    @ViewBuilder
    private var below: some View {
        switch lyricsState {
        case .ready(let lyrics):
            if let line = lyrics.lines.first(where: { $0.id == clock.activeLineId }), line.kind == .lyric {
                Button(action: onOpenLyrics) { currentLine(line) }
                    .buttonStyle(.imasPress)
            }
        case .absent(let canSubmit):
            HStack(spacing: DS.sp3) {
                Text(String(localized: L10n.Songs.lyricsTabEmptyTitle)).imasQuiet(15, color: DS.ink2)
                if canSubmit {
                    ImasButton(title: String(localized: L10n.Songs.lyricSubmitTitle), role: .secondary, size: .small) {
                        onSubmitLyrics()
                    }
                }
            }
        case .needsSignIn:
            Text(String(localized: L10n.Songs.lyricsTabSignIn)).imasQuiet(15, color: DS.ink2)
        case .unknown:
            EmptyView()
        }
    }

    /// 今の行と、いまのコール (その行の最初のコール)。1 行ずつ。
    private func currentLine(_ line: LyricLine) -> some View {
        let listed = line.calls.filter { !line.echoes($0) }
        let call = listed.first { $0.id == clock.activeCallId } ?? listed.first
        return VStack(alignment: .leading, spacing: DS.sp1) {
            Text(ImasRubyText.plain(line.text)).imasQuiet(17, .semibold, lineHeight: 24).lineLimit(1)
            if let call {
                PlayerCallRow(call: call, cast: item.cast, seed: item.seed, isActive: call.id == clock.activeCallId)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}
