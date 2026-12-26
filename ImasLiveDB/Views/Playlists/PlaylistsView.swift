import SwiftUI

/// プレイリストの入口。「自分」(端末にだけ保存) と「みんな」(ユーザーが公開したもの) を切り替える。
/// プロデュースタブから開く。
struct PlaylistsView: View {
    @State private var tab = 0
    @State private var summaries: [PlaylistSummary] = []
    @State private var loaded = false
    @State private var isNaming = false
    @State private var newName = ""
    @State private var openPlaylist: Playlist?

    private var store: any PlaylistStoring { AppContainer.shared.playlists }

    var body: some View {
        VStack(spacing: 0) {
            ImasTabs(labels: [String(localized: L10n.Playlists.tabMine), String(localized: L10n.Playlists.tabEveryone)], selection: $tab)
                .padding(.horizontal, DS.Space.screen)
                .padding(.vertical, DS.Space.gap)
            if tab == 0 { mine } else { CommunityPlaylistsList() }
        }
        .background(DS.bg.ignoresSafeArea())
        .navigationTitle(String(localized: L10n.Playlists.title))
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: Playlist.self) { PlaylistDetailView(playlist: $0) }
        .navigationDestination(item: $openPlaylist) { PlaylistDetailView(playlist: $0) }
        .navigationDestination(for: CommunityPlaylist.self) { CommunityPlaylistDetailView(summary: $0) }
        .alert(String(localized: L10n.Playlists.createTitle), isPresented: $isNaming) {
            TextField(String(localized: L10n.Playlists.name), text: $newName)
            Button(String(localized: L10n.Playlists.createAction)) { Task { await create() } }
            Button(String(localized: L10n.Playlists.cancel), role: .cancel) {}
        } message: {
            Text(String(localized: L10n.Playlists.createMessage))
        }
        .task { await load() }
        .trackScreen("playlists")
    }

    /// 自分のプレイリスト。作る入口はいつも一番上に出す (空のときだけでなく)。
    private var mine: some View {
        List {
            Section {
                Button {
                    newName = ""
                    isNaming = true
                } label: {
                    ImasNavRow(title: String(localized: L10n.Playlists.createTitle), subtitle: String(localized: L10n.Playlists.createSubtitle),
                               systemImage: "plus", showsChevron: false)
                }
                .buttonStyle(.imasRow)
            } footer: {
                if loaded && summaries.isEmpty {
                    ImasNote(String(localized: L10n.Playlists.listHint), systemImage: "text.badge.plus")
                }
            }
            if !summaries.isEmpty {
                ImasListSection(String(localized: L10n.Playlists.listCount(count: summaries.count))) {
                    ForEach(summaries) { summary in
                        NavigationLink(value: summary.playlist) {
                            ImasNavRow(title: summary.playlist.name, subtitle: subtitle(summary),
                                       systemImage: "music.note.list", showsChevron: false)
                        }
                    }
                    .onDelete(perform: delete)
                }
            }
        }
        .listStyle(.plain)
        .imasForm()
        .refreshable { await load() }
    }

    private func subtitle(_ summary: PlaylistSummary) -> String {
        summary.playlist.publishedId == nil ? String(localized: L10n.Playlists.songs(n: summary.songCount)) : String(localized: L10n.Playlists.songsPublished(n: summary.songCount))
    }

    private func load() async {
        summaries = (try? await store.summaries()) ?? []
        loaded = true
    }

    private func create() async {
        let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        AppAnalytics.tap("playlists.create")
        do {
            let playlist = try await store.create(name: name)
            await load()
            // 作ったらそのまま中へ入れて、曲を足すところから始めてもらう。
            openPlaylist = playlist
        } catch {
            LocalWriteFailure.report(error, action: String(localized: L10n.Playlists.writeCreate))
        }
    }

    private func delete(_ offsets: IndexSet) {
        let ids = offsets.map { summaries[$0].id }
        Task {
            for id in ids {
                do { try await store.delete(id: id) } catch {
                    LocalWriteFailure.report(error, action: String(localized: L10n.Playlists.writeDelete))
                }
            }
            await load()
        }
    }
}

/// みんなのプレイリストの一覧 (新しく更新された順)。下まで来たら続きを取る。
private struct CommunityPlaylistsList: View {
    @State private var playlists: [CommunityPlaylist] = []
    @State private var next: String?
    @State private var loaded = false
    @State private var failed = false
    @State private var songsById: [String: Song] = [:]

    private var api: any CommunityPlaylistStoring { AppContainer.shared.communityPlaylists }

    var body: some View {
        Group {
            if failed && playlists.isEmpty {
                VStack { Spacer(); ImasEmptyState(systemImage: "wifi.slash", title: String(localized: L10n.Playlists.loadFailed)); Spacer() }
            } else if loaded && playlists.isEmpty {
                VStack {
                    Spacer()
                    ImasEmptyState(systemImage: "music.note.list", title: String(localized: L10n.Playlists.communityEmptyTitle),
                                   message: String(localized: L10n.Playlists.communityEmptyMessage))
                    Spacer()
                }
                .padding(.horizontal, DS.Space.screen)
            } else {
                List {
                    ForEach(playlists) { playlist in
                        NavigationLink(value: playlist) { row(playlist) }
                            .onAppear { if playlist.id == playlists.last?.id { Task { await loadMore() } } }
                    }
                }
                .listStyle(.plain)
                .imasForm()
                .refreshable { await reload() }
            }
        }
        .task { if !loaded { await reload() } }
    }

    private func row(_ playlist: CommunityPlaylist) -> some View {
        let first = playlist.songIds.first.flatMap { songsById[$0] }
        let subtitle = [String(localized: L10n.Playlists.songs(n: playlist.songCount)), playlist.description].compactMap { $0 }.joined(separator: " · ")
        return ImasRow(title: playlist.title, subtitle: subtitle,
                       leading: .artwork(title: first?.title ?? playlist.title, seed: BrandColors.hex(for: first?.brandId),
                                         imageURL: first?.artworkUrl.flatMap(URL.init(string:))),
                       density: .compact)
    }

    private func reload() async {
        do {
            let page = try await api.page(before: nil)
            playlists = page.playlists
            next = page.next
            failed = false
            await resolveSongs(page.playlists)
        } catch {
            failed = true
        }
        loaded = true
    }

    private func loadMore() async {
        guard let cursor = next else { return }
        next = nil
        guard let page = try? await api.page(before: cursor) else { next = cursor; return }
        playlists += page.playlists.filter { p in !playlists.contains { $0.id == p.id } }
        next = page.next
        await resolveSongs(page.playlists)
    }

    /// 一覧のジャケに使う先頭の曲を端末のカタログから引く。
    private func resolveSongs(_ page: [CommunityPlaylist]) async {
        let ids = page.compactMap(\.songIds.first).filter { songsById[$0] == nil }
        guard !ids.isEmpty, let songs = try? await AppContainer.shared.songReading.songs(ids: ids) else { return }
        for song in songs { songsById[song.id] = song }
    }
}
