import SwiftUI

/// 歌詞の引用: 曲の歌詞から続いた行を選んで、ブログに差し込む (`::lyrics[曲id]{from to}`)。
///
/// 歌詞はアプリの歌詞画面と同じ経路 (`LyricsAPI`、ディスクに残さない) で取る。ブログの本文には
/// 曲と行の範囲だけが入り、歌詞の文字は入らない。書く画面で選んだ行を見せるのはアプリの中だけ。
/// 行の数え方・選び方・上限はコア (`notes.rs`)。
struct NoteLyricsQuoteSheet: View {
    let song: Song
    let onInsert: (String) -> Void

    private static let maxLines = noteLyricMaxLines()

    @Environment(\.dismiss) private var dismiss
    @State private var lines: [String] = []
    @State private var range: NoteLyricRange?
    @State private var phase = Phase.loading

    private enum Phase: Equatable {
        case loading, ready, empty, failed
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle(song.title)
                .navigationBarTitleDisplayMode(.inline)
                .imasSheetToolbar(.select(canFinish: range != nil, onCancel: { dismiss() }, onFinish: insert))
        }
        .task { await load() }
        .trackScreen("note_lyrics_quote")
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .loading:
            ImasLoadingState(title: String(localized: L10n.Notes.lyricsLoading))
        case .empty:
            ImasEmptyState(systemImage: "text.quote", title: String(localized: L10n.Notes.lyricsEmptyTitle),
                           message: String(localized: L10n.Notes.lyricsEmptyMessage))
        case .failed:
            ImasEmptyState(systemImage: "wifi.exclamationmark", title: String(localized: L10n.Notes.lyricsFailedTitle),
                           message: String(localized: L10n.Notes.lyricsFailedMessage))
        case .ready:
            ImasFormPage {
                ImasSectionHeader(title: selectionLine, tight: true)
                ImasCardList {
                    ForEach(Array(lines.enumerated()), id: \.offset) { index, text in
                        let number = UInt32(index + 1)
                        ImasSelectableRow(title: text, isSelected: isSelected(number)) {
                            range = noteLyricSelect(current: range, tapped: number)
                        }
                    }
                }
                ImasNote(String(localized: L10n.Notes.lyricsNote(max: Int(Self.maxLines))))
            }
        }
    }

    private var selectionLine: String {
        guard let range else { return String(localized: L10n.Notes.lyricsPick) }
        return String(localized: L10n.Notes.lyricsPicked(lines: Int(range.to - range.from + 1), max: Int(Self.maxLines)))
    }

    private func isSelected(_ number: UInt32) -> Bool {
        guard let range else { return false }
        return number >= range.from && number <= range.to
    }

    private func load() async {
        do {
            guard let lyrics = try await LyricsAPI.shared.lyrics(songId: song.id) else {
                phase = .empty
                return
            }
            lines = noteLyricQuoteLines(lines: lyrics.lines.map { NoteLyricSourceLine(kind: $0.kind.rawValue, text: $0.text) })
            phase = lines.isEmpty ? .empty : .ready
        } catch {
            phase = .failed
        }
    }

    private func insert() {
        guard let range else { return }
        let picked = Array(lines[Int(range.from - 1)..<Int(range.to)])
        AppAnalytics.tap("note_editor.lyrics_quote")
        onInsert(noteLyricsBlockJson(songId: song.id, range: range, songTitle: song.title, lines: picked))
        dismiss()
    }
}
