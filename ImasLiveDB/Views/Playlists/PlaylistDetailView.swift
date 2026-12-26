import SwiftUI

/// プレイリスト 1 つ。上から順に Apple Music で鳴らす。並べ替え・外すは編集で。
/// 曲は「曲を足す」で検索して足す。そのほかから「みんなのプレイリスト」に公開できる。
struct PlaylistDetailView: View {
    @Environment(AppDatabase.self) private var database
    @State var playlist: Playlist
    @State private var songs: [Song] = []
    @State private var loaded = false
    @State private var isRenaming = false
    @State private var renameText = ""
    @State private var playFailed = false
    @State private var sheetDestination: DetailDestination?
    @State private var showsPicker = false
    @State private var showsSpotifyExport = false
    @State private var isPublishing = false
    @State private var publishTitle = ""
    @State private var publishDescription = ""
    @State private var showsLoginPrompt = false
    @State private var publishMessage: String?

    private var store: any PlaylistStoring { AppContainer.shared.playlists }

    var body: some View {
        Group {
            if loaded && songs.isEmpty {
                VStack(spacing: DS.sp5) {
                    Spacer()
                    ImasEmptyState(systemImage: "music.note", title: String(localized: L10n.Playlists.detailEmptyTitle),
                                   message: String(localized: L10n.Playlists.detailEmptyMessage))
                    ImasButton(title: String(localized: L10n.Playlists.detailAddSong), systemImage: "plus", role: .primary) { showsPicker = true }
                    Spacer()
                }
                .padding(.horizontal, DS.Space.screen)
            } else {
                List {
                    Section {
                        header.listRowBackground(Color.clear).listRowSeparator(.hidden)
                    }
                    Section {
                        Button { showsPicker = true } label: {
                            ImasNavRow(title: String(localized: L10n.Playlists.detailAddSong), systemImage: "plus", showsChevron: false)
                        }
                        .buttonStyle(.imasRow)
                    }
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
                        .onMove(perform: move)
                        .onDelete(perform: remove)
                    }
                }
                .listStyle(.plain)
                .imasForm()
            }
        }
        .background(DS.bg.ignoresSafeArea())
        .navigationTitle(playlist.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if !songs.isEmpty { EditButton() }
                Menu {
                    Button(String(localized: L10n.Playlists.renameTitle), systemImage: "pencil") {
                        renameText = playlist.name
                        isRenaming = true
                    }
                    if !songs.isEmpty {
                        Button(String(localized: L10n.Playlists.spotifyTitle), systemImage: "square.and.arrow.up") { showsSpotifyExport = true }
                    }
                    if !songs.isEmpty {
                        Button(playlist.publishedId == nil ? String(localized: L10n.Playlists.publishStart) : String(localized: L10n.Playlists.publishUpdate),
                               systemImage: "person.2") { beginPublish() }
                    }
                    if playlist.publishedId != nil {
                        Button(String(localized: L10n.Playlists.publishStop), systemImage: "eye.slash", role: .destructive) {
                            Task { await unpublish() }
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis")
                }
                .accessibilityLabel(String(localized: L10n.Playlists.more))
            }
        }
        .sheet(isPresented: $showsSpotifyExport) {
            SpotifyExportSheet(name: playlist.name, songs: songs.map { ($0.id, $0.title) })
        }
        .alert(String(localized: L10n.Playlists.renameTitle), isPresented: $isRenaming) {
            TextField(String(localized: L10n.Playlists.name), text: $renameText)
            Button(String(localized: L10n.Playlists.renameAction)) { Task { await rename() } }
            Button(String(localized: L10n.Playlists.cancel), role: .cancel) {}
        }
        .alert(playlist.publishedId == nil ? String(localized: L10n.Playlists.publishStart) : String(localized: L10n.Playlists.publishUpdate), isPresented: $isPublishing) {
            TextField(String(localized: L10n.Playlists.publishTitlePrompt), text: $publishTitle)
            TextField(String(localized: L10n.Playlists.publishCommentPrompt), text: $publishDescription)
            Button(playlist.publishedId == nil ? String(localized: L10n.Playlists.publishAction) : String(localized: L10n.Playlists.publishUpdateAction)) { Task { await publish() } }
            Button(String(localized: L10n.Playlists.cancel), role: .cancel) {}
        } message: {
            Text(String(localized: L10n.Playlists.publishMessage))
        }
        .alert(publishMessage ?? "", isPresented: Binding(get: { publishMessage != nil },
                                                          set: { if !$0 { publishMessage = nil } })) {
            Button("OK", role: .cancel) {}
        }
        .sheet(isPresented: $showsLoginPrompt) { LoginToEditSheet() }
        .sheet(isPresented: $showsPicker) {
            SongSearchPickerView { picked in
                Task { await add(picked) }
            }
            .environment(database)
        }
        .sheet(item: $sheetDestination) { DetailSheetView(destination: $0) }
        .task { await load() }
        .task(id: songs.map(\.id)) { await PlaylistPlayback.checkStreamable(songs) }
        .trackScreen("playlist_detail")
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: DS.sp3) {
            ImasButton(title: String(localized: L10n.Playlists.play), systemImage: "play.fill", role: .primary, size: .large) {
                AppAnalytics.tap("playlist.play_all")
                play(from: 0)
            }
            if playFailed {
                ImasNote(String(localized: L10n.Playlists.playNeedSubscription), systemImage: "music.note")
            }
            let unplayable = PlaylistPlayback.unplayableCount(songs)
            if unplayable > 0 {
                ImasNote(String(localized: L10n.Playlists.playSkips(count: unplayable)), systemImage: "forward.end")
            }
        }
    }

    private func add(_ picked: [Song]) async {
        guard !picked.isEmpty else { return }
        AppAnalytics.tap("playlist.add_from_picker")
        do {
            try await store.append(playlistId: playlist.id, songIds: picked.map(\.id))
        } catch {
            LocalWriteFailure.report(error, action: String(localized: L10n.Playlists.writeAdd))
        }
        await load()
    }

    private func beginPublish() {
        switch EditPermission.rules.outcomeOnEditTap {
        case .present:
            publishTitle = playlist.name
            publishDescription = ""
            isPublishing = true
        case .promptLogin: showsLoginPrompt = true
        case .ignore: break
        }
    }

    private var communityAPI: any CommunityPlaylistStoring { AppContainer.shared.communityPlaylists }

    private func publish() async {
        let title = publishTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        let description = publishDescription.trimmingCharacters(in: .whitespacesAndNewlines)
        let input = CommunityPlaylistInput(title: String(title.prefix(40)),
                                           description: description.isEmpty ? nil : String(description.prefix(200)),
                                           songIds: songs.map(\.id))
        AppAnalytics.tap(playlist.publishedId == nil ? "playlist.publish" : "playlist.update_published")
        do {
            let published: CommunityPlaylist
            if let id = playlist.publishedId {
                published = try await communityAPI.update(id: id, input)
            } else {
                published = try await communityAPI.publish(input)
            }
            try await store.setPublishedId(playlistId: playlist.id, publishedId: published.id)
            playlist.publishedId = published.id
            publishMessage = String(localized: L10n.Playlists.publishDone)
        } catch {
            publishMessage = String(localized: L10n.Playlists.publishFailed(reason: (error as? LocalizedError)?.errorDescription ?? error.localizedDescription))
        }
    }

    private func unpublish() async {
        guard let id = playlist.publishedId else { return }
        do {
            try await communityAPI.remove(id: id)
            try await store.setPublishedId(playlistId: playlist.id, publishedId: nil)
            playlist.publishedId = nil
        } catch {
            publishMessage = String(localized: L10n.Playlists.publishStopFailed(reason: (error as? LocalizedError)?.errorDescription ?? error.localizedDescription))
        }
    }

    private func play(from index: Int) {
        Task { playFailed = !(await PlaylistPlayback.play(songs, startAt: index)) }
    }

    private func load() async {
        let ids = (try? await store.songIds(playlistId: playlist.id)) ?? []
        let found = (try? await AppContainer.shared.songReading.songs(ids: ids)) ?? []
        let byId = Dictionary(found.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        songs = ids.compactMap { byId[$0] }
        loaded = true
    }

    private func move(_ from: IndexSet, _ to: Int) {
        guard let source = from.first else { return }
        // List の to は「抜く前の並びでの挿入位置」。抜いた後の位置に直してコアへ渡す。
        let destination = to > source ? to - 1 : to
        let ids = playlistMoveSong(ids: songs.map(\.id), from: UInt32(source), to: UInt32(destination))
        save(ids)
    }

    private func remove(_ offsets: IndexSet) {
        let removed = Set(offsets.map { songs[$0].id })
        save(songs.map(\.id).filter { !removed.contains($0) })
    }

    private func save(_ ids: [String]) {
        let byId = Dictionary(songs.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        songs = ids.compactMap { byId[$0] }
        Task {
            do { try await store.setSongIds(playlistId: playlist.id, songIds: ids) } catch {
                LocalWriteFailure.report(error, action: String(localized: L10n.Playlists.writeReorder))
            }
        }
    }

    private func rename() async {
        let name = renameText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        do {
            try await store.rename(id: playlist.id, name: name)
            playlist.name = name
        } catch {
            LocalWriteFailure.report(error, action: String(localized: L10n.Playlists.writeRename))
        }
    }
}
