import os
import SwiftUI

struct FilteredSongsView: View {
    @Environment(AppDatabase.self) private var database
    let criterion: SongFilterCriterion
    let navigate: (DetailDestination) -> Void

    @State private var songs: [SongWithArtists] = []
    @State private var songsWithRoles: [SongWithRoles] = []
    @State private var isLoading = true
    @State private var marks = SongRowMarks()
    /// 行の頭に重ねる歌唱者のアイコン (song_id → アイドル)。楽曲タブの一覧と同じく一覧ぶんを 1 回で引く。
    @State private var performers: [String: [Idol]] = [:]
    @State private var playlistTarget: Song?

    var body: some View {
        Group {
            if isLoading {
                ImasLoadingState()
            } else {
                switch criterion {
                case .creator:
                    if songsWithRoles.isEmpty {
                        ImasEmptyState(systemImage: "music.note.list", title: "楽曲が見つかりません")
                    } else {
                        creatorList
                    }
                default:
                    if songs.isEmpty {
                        ImasEmptyState(systemImage: "music.note.list", title: "楽曲が見つかりません")
                    } else {
                        standardList
                    }
                }
            }
        }
        .navigationTitle(criterion.navigationTitle)
        .navigationBarTitleDisplayMode(.inline)
        .task { await loadSongs() }
        .sheet(item: $playlistTarget) { AddToPlaylistSheet(song: $0) }
        .trackScreen("filtered_songs")
    }

    // 楽曲タブの一覧と同じ見た目にする (行の置き方・印・スワイプ・件数の行)。
    // 一覧を開いた場所で行の組み方が変わると、同じ曲の一覧なのに別物に見える。

    private var standardList: some View {
        VStack(spacing: 0) {
            summary(count: songs.count)
            List {
                ForEach(songs) { songRow($0) }
            }
            .songListContainer()
        }
    }

    private var creatorList: some View {
        VStack(spacing: 0) {
            summary(count: songsWithRoles.count)
            List {
                ForEach(songsWithRoles) { item in
                    songRow(SongWithArtists(song: item.song, artistNames: item.song.singerLabel ?? ""),
                            roles: item.rolesLabel)
                }
            }
            .songListContainer()
        }
    }

    private func summary(count: Int) -> some View {
        ImasListSummary(count: count, unit: "曲")
            .frame(maxWidth: DS.readableContentWidth)
            .frame(maxWidth: .infinity)
            .background(DS.bg)
    }

    /// 行全体のタップは onTapGesture で受ける (Button に包むとジャケの試聴ボタンと
    /// タップを取り合い、List の既定の余白も足される。楽曲タブの行と同じ受け方)。
    private func songRow(_ base: SongWithArtists, roles: String? = nil) -> some View {
        let song = base.song
        var item = base
        item.performerIdols = performers[song.id] ?? base.performerIdols
        return VStack(alignment: .leading, spacing: 0) {
            SongRowView(
                item: item,
                collectedCount: marks.collectedCounts[song.id],
                isMyPick: marks.myPickSongIds.contains(song.id),
                hasNote: marks.notedSongIds.contains(song.id),
                masteryLevel: UserMarkService.shared.mastery(songId: song.id),
                onCollectedTap: { navigate(.songHistory(song)) }
            )
            if let roles {
                Text(roles)
                    .font(.imasCaption2)
                    .foregroundStyle(DS.ink2)
                    // 曲名の左端に揃える (行の余白 + 帯 + ジャケ 48 と、それぞれの間)。
                    .padding(.leading, DS.Space.rowH + DS.Size.leadBar + 48 + DS.Space.rowGap * 2)
                    .padding(.trailing, DS.Space.rowH)
                    .padding(.bottom, DS.sp3)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { navigate(.song(song)) }
        .masterySwipe(songId: song.id) { playlistTarget = song }
        .songListRow()
    }

    private func loadSongs() async {
        isLoading = true
        defer { isLoading = false }
        let reading = AppContainer.shared.songReading
        marks = await SongRowMarks.load(songReading: reading)
        do {
            if case .creator(let name) = criterion {
                songsWithRoles = try await reading.songsByCreator(name)
            } else {
                songs = try await reading.songs(criterion: criterion)
            }
            let ids = songs.map(\.song.id) + songsWithRoles.map(\.song.id)
            performers = (try? await reading.songPerformerIdolsMap(songIds: ids)) ?? [:]
        } catch {
            Logger.database.error("load_failed filtered_songs: \(error.localizedDescription)")
            songs = []
            songsWithRoles = []
        }
    }
}
