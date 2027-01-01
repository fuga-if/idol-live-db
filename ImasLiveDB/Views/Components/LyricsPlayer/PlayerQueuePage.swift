import SwiftUI

/// 再生画面の真ん中: 次に流れる曲。
///
/// どの行を押してもその曲へ移る。並びの入れ替えと外すのは Apple Music だけ
/// (この再生の並びだけを変える。プレイリスト自体は変えない)。
struct PlayerQueuePage: View {
    @State private var songs: [String: Loaded] = [:]
    @State private var changeToken = 0

    private struct Loaded {
        let song: Song
        let artistLine: String?
    }

    /// 1 行。同じ曲が 2 回入っていても別の行として扱う (`id` は曲と、並びの中で何回目か)。
    private struct Row: Identifiable, Equatable {
        let id: String
        let songId: String
        /// 並び全体の中の位置。
        let index: Int
    }

    private var player: MusicKitService { MusicKitService.shared }

    /// いまの曲より後ろに積んである曲。
    private var upcoming: [Row] {
        guard let current = player.queueIndex else { return [] }
        var seen: [String: Int] = [:]
        return player.queueSongIds.enumerated().compactMap { index, songId in
            let count = seen[songId, default: 0]
            seen[songId] = count + 1
            return index > current ? Row(id: "\(songId)#\(count)", songId: songId, index: index) : nil
        }
    }

    var body: some View {
        let rows = upcoming
        let canEdit = player.canEditQueue
        List {
            Group {
                // Spotify では曲を足さないので、切り替えごと出さない。
                if canEdit { autoplay }
                if rows.isEmpty {
                    Text(String(localized: L10n.Songs.queueEmpty)).imasQuiet(15, color: DS.ink2)
                        .padding(.vertical, DS.sp5)
                }
                ForEach(rows) { row($0, count: rows.count, canEdit: canEdit) }
                    .onMove(perform: canEdit ? { move(rows, from: $0, to: $1) } : nil)
            }
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .sensoryFeedback(.selection, trigger: changeToken)
        .task(id: rows.map(\.songId)) { await load(rows) }
    }

    private var autoplay: some View {
        ImasToggleRow(title: String(localized: L10n.Songs.queueAutoplaySimilar), systemImage: "infinity",
                      isOn: Binding(get: { player.autoplayNext }, set: { on in
                          AppAnalytics.tap("lyrics_player.toggle_autoplay")
                          player.autoplayNext = on
                      }))
    }

    private func row(_ row: Row, count: Int, canEdit: Bool) -> some View {
        let loaded = songs[row.songId]
        let title = loaded?.song.title ?? ""
        // 似た曲として足したものは、その理由を出す。
        let subtitle = player.recommendedLabels[row.songId] ?? loaded?.artistLine
        let offset = row.index - (player.queueIndex ?? 0) - 1
        return ImasPlayerTrack(title: title, subtitle: subtitle, seed: BrandColors.hex(for: loaded?.song.brandId),
                               imageURL: loaded?.song.artworkUrl.flatMap(URL.init(string:)),
                               onRemove: canEdit ? { remove(row) } : nil)
            .onTapGesture { jump(row) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel([title, subtitle].compactMap { $0 }.joined(separator: "、"))
            .accessibilityHint(String(localized: L10n.Songs.queueSkipToA11y))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { jump(row) }
            .accessibilityActions {
                if canEdit {
                    if offset > 0 {
                        Button(String(localized: L10n.Songs.queueMoveUpA11y)) { shift(row, by: -1) }
                    }
                    if offset < count - 1 {
                        Button(String(localized: L10n.Songs.queueMoveDownA11y)) { shift(row, by: 1) }
                    }
                    Button(String(localized: L10n.Design.queueRemoveA11y)) { remove(row) }
                }
            }
    }

    private func jump(_ row: Row) {
        AppAnalytics.tap("lyrics_player.up_next")
        player.jumpInQueue(to: row.index)
    }

    private func remove(_ row: Row) {
        AppAnalytics.tap("lyrics_player.queue_remove")
        changeToken += 1
        withAnimation { player.removeFromQueue(at: row.index) }
    }

    private func shift(_ row: Row, by delta: Int) {
        changeToken += 1
        withAnimation { player.moveInQueue(from: row.index, to: row.index + delta) }
    }

    /// `List` の並べ替え。`target` は「その行の前に入れる」位置なので、動かし終わった後の位置に直す。
    private func move(_ rows: [Row], from source: IndexSet, to target: Int) {
        guard let from = source.first, rows.indices.contains(from), let first = rows.first else { return }
        let to = target > from ? target - 1 : target
        guard to != from else { return }
        AppAnalytics.tap("lyrics_player.queue_move")
        player.moveInQueue(from: first.index + from, to: first.index + to)
    }

    private func load(_ rows: [Row]) async {
        let reading = AppContainer.shared.songReading
        for id in rows.map(\.songId) where songs[id] == nil {
            guard !Task.isCancelled, let song = try? await reading.song(id: id) else { continue }
            let artists = (try? await reading.songArtists(songId: id, role: "original")) ?? []
            songs[id] = Loaded(song: song, artistLine: songArtistLine(
                unitName: song.unitName, singerLabel: song.singerLabel, artistNames: artists.map(\.name))?.text)
        }
    }
}
