import SwiftUI

/// セトリの曲を選んで、1 曲ずつブログに差し込む (`::setlist[公演id]{from=n to=n}` を曲の数だけ)。
///
/// 感想を曲の間に挟めるように、選んだ曲は 1 曲 1 枚のカードで入る (間に何も書かなければ
/// つながった 1 つの表に見える)。並べ方・2 行目の書き方・差し込む JSON はコア (`notes.rs`)。
struct NoteSetlistSongPicker: View {
    let showId: String
    /// 札の名前 (曲のカードで見せるので、ふつうは見えない)。
    let showName: String
    /// 差し込みのブロックの配列 (JSON)。
    let onInsert: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var songs: [NoteSetlistSong] = []
    @State private var sections: [NoteSetlistPickSection] = []
    @State private var picked: Set<UInt32> = []
    @State private var phase = Phase.loading

    private enum Phase: Equatable {
        case loading, ready, empty
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("差し込む曲")
                .navigationBarTitleDisplayMode(.inline)
                .imasSheetToolbar(.select(canFinish: !picked.isEmpty, onCancel: { dismiss() }, onFinish: insert))
        }
        .task { await load() }
        .trackScreen("note_setlist_songs")
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .loading:
            ImasLoadingState(title: "セトリを読み込んでいます")
        case .empty:
            ImasEmptyState(systemImage: "list.number", title: "セトリがまだありません",
                           message: "この公演はセトリが登録されていないので、曲を差し込めません。")
        case .ready:
            ImasFormPage {
                let allPicked = picked.count == songs.count
                ImasSectionHeader(picked.isEmpty ? showName : "\(picked.count) 曲を選んでいます", style: .small,
                                  actionTitle: allPicked ? "全部外す" : "全部選ぶ",
                                  actionSystemImage: allPicked ? "circle" : "checkmark.circle") {
                    picked = allPicked ? [] : Set(songs.map(\.position))
                }
                ForEach(sections, id: \.self) { section in
                    sectionView(section)
                }
                ImasNote("選んだ曲は 1 曲ずつのカードで入ります。カードの間に感想を書けます。何も書かなければ、つながった 1 つの表に見えます。")
            }
        }
    }

    @ViewBuilder
    private func sectionView(_ section: NoteSetlistPickSection) -> some View {
        let positions = section.songs.map(\.position)
        let all = positions.allSatisfy(picked.contains)
        if !section.title.isEmpty {
            ImasSectionHeader(section.title, style: .small, actionTitle: all ? "外す" : "まとめて選ぶ") {
                if all { picked.subtract(positions) } else { picked.formUnion(positions) }
            }
        }
        ImasCardList {
            ForEach(section.songs, id: \.position) { song in
                ImasSelectableRow(title: song.title, subtitle: song.sub.isEmpty ? nil : song.sub,
                                  leading: .number("M\(song.position)"), isSelected: picked.contains(song.position)) {
                    if picked.contains(song.position) { picked.remove(song.position) } else { picked.insert(song.position) }
                }
            }
        }
    }

    private func load() async {
        songs = await Self.songs(showId: showId)
        sections = noteSetlistPickSections(songs: songs)
        phase = songs.isEmpty ? .empty : .ready
    }

    /// 公演のセトリを、選ぶ画面と曲のカードの形で (コア `noteSetlistSongs`)。曲順は歌った行だけを
    /// 1 から数えた番号で、読む側 (Web) と同じ数え方。DB の position を画面で詰め替えないこと。
    static func songs(showId: String) async -> [NoteSetlistSong] {
        guard let store = try? await AppContainer.shared.coreSnapshot.loadedStore() else { return [] }
        return (try? store.noteSetlistSongs(showId: showId)) ?? []
    }

    private func insert() {
        AppAnalytics.tap("note_editor.setlist_songs")
        onInsert(noteSetlistSongBlocksJson(songs: songs, positions: Array(picked), showName: showName))
        dismiss()
    }
}
