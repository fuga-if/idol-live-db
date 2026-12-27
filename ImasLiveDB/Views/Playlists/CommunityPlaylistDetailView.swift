import SwiftUI

/// みんなのプレイリスト 1 つ。そのまま再生するか、自分のプレイリストとして保存する。
/// 自分が公開したもの・モデレーターは取り下げられる。
struct CommunityPlaylistDetailView: View {
    /// 一覧で取った分 (曲は先頭だけ)。開いたら全曲を取り直す。
    let summary: CommunityPlaylist
    @Environment(\.dismiss) private var dismiss
    @State private var playlist: CommunityPlaylist?
    @State private var songs: [Song] = []
    @State private var loaded = false
    @State private var playFailed = false
    @State private var message: String?
    @State private var sheetDestination: DetailDestination?
    @State private var isOwn = false

    private var api: any CommunityPlaylistStoring { AppContainer.shared.communityPlaylists }
    private var current: CommunityPlaylist { playlist ?? summary }

    var body: some View {
        List {
            Section {
                header.listRowBackground(Color.clear).listRowSeparator(.hidden)
            }
            if loaded {
                ImasListSection(String(localized: L10n.Playlists.songs(n: songs.count))) {
                    ForEach(Array(songs.enumerated()), id: \.element.id) { index, song in
                        ImasSongRow(song: song, trailing: PlaylistPlayback.skips(song) ? .value(String(localized: L10n.Playlists.songUnplayable)) : .none,
                                        density: .compact, emphasis: PlaylistPlayback.skips(song) ? .dimmed : .normal)
                            .contentShape(Rectangle())
                            .onTapGesture { play(from: index) }
                            .swipeActions(edge: .leading) {
                                Button(String(localized: L10n.Playlists.songDetail)) { sheetDestination = .song(song) }
                            }
                    }
                }
            }
        }
        .listStyle(.plain)
        .imasForm()
        .background(DS.bg.ignoresSafeArea())
        .navigationTitle(current.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button(String(localized: L10n.Playlists.communitySaveCopy), systemImage: "square.and.arrow.down") {
                        Task { await saveCopy() }
                    }
                    if isOwn || AuthService.shared.isAdmin {
                        Button(isOwn ? String(localized: L10n.Playlists.publishStop) : String(localized: L10n.Playlists.communityHide), systemImage: "eye.slash",
                               role: .destructive) { Task { await remove() } }
                    }
                } label: {
                    Image(systemName: "ellipsis")
                }
                .accessibilityLabel(String(localized: L10n.Playlists.more))
            }
        }
        .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK", role: .cancel) {}
        }
        .sheet(item: $sheetDestination) { DetailSheetView(destination: $0) }
        .task { await load() }
        .task(id: songs.map(\.id)) { await PlaylistPlayback.checkStreamable(songs) }
        .trackScreen("community_playlist_detail")
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: DS.sp3) {
            if let description = current.description, !description.isEmpty {
                Text(description).imasText(.body).fixedSize(horizontal: false, vertical: true)
            }
            ImasButton(title: String(localized: L10n.Playlists.play), systemImage: "play.fill", role: .primary, size: .large) {
                AppAnalytics.tap("community_playlist.play_all")
                play(from: 0)
            }
            .disabled(songs.isEmpty)
            if playFailed {
                ImasNote(String(localized: L10n.Playlists.playNeedSubscription), systemImage: "music.note")
            }
            let unplayable = PlaylistPlayback.unplayableCount(songs)
            if unplayable > 0 {
                ImasNote(String(localized: L10n.Playlists.playSkips(count: unplayable)), systemImage: "forward.end")
            }
            let unknown = current.songCount - songs.count
            if loaded && unknown > 0 {
                // 端末のカタログにまだ無い曲 (新曲の取り込み待ち) は出せない。
                ImasNote(String(localized: L10n.Playlists.communityMissing(count: unknown)), systemImage: "arrow.down.circle")
            }
        }
    }

    private func load() async {
        let full = (try? await api.playlist(id: summary.id)) ?? summary
        playlist = full
        let found = (try? await AppContainer.shared.songReading.songs(ids: full.songIds)) ?? []
        let byId = Dictionary(found.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        songs = full.songIds.compactMap { byId[$0] }
        loaded = true
        if AuthService.shared.isSignedIn, let mine = try? await api.mine() {
            isOwn = mine.contains { $0.id == summary.id }
        }
    }

    private func play(from index: Int) {
        Task { playFailed = !(await PlaylistPlayback.play(songs, startAt: index)) }
    }

    private func saveCopy() async {
        AppAnalytics.tap("community_playlist.save_copy")
        do {
            _ = try await AppContainer.shared.playlists.saveCopy(of: current)
            message = String(localized: L10n.Playlists.communitySaved)
        } catch {
            LocalWriteFailure.report(error, action: String(localized: L10n.Playlists.writeSave))
        }
    }

    private func remove() async {
        do {
            try await api.remove(id: summary.id)
            dismiss()
        } catch {
            message = String(localized: L10n.Playlists.communityRemoveFailed(reason: (error as? LocalizedError)?.errorDescription ?? error.localizedDescription))
        }
    }
}
