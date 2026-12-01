import SwiftUI

/// 自分のファンアート (マイ投稿・マイページから)。
///
/// 作者登録 (名前・pixiv・X、押すと編集)、投稿した絵 (確認待ち・公開中・非公開・却下を札で。
/// 左に引くと削除)、見ないようにしている作者 (戻せる)。札の文言と説明はコア (`fanartStatusInfo`)。
struct MyFanartView: View {
    @Environment(AppDatabase.self) private var database
    @State private var items: [Fanart] = []
    @State private var phase: Phase = .loading
    @State private var editArtist = false
    @State private var postPrefill: FanartPrefill?
    @State private var deleting: Fanart?
    @State private var sheetDestination: DetailDestination?
    @State private var errorMessage: String?

    private enum Phase { case loading, signedOut, unavailable, failed, loaded }
    private var session: FanartSession { FanartSession.shared }
    private var gallery: any FanartGallery { AppContainer.shared.fanartGallery }

    var body: some View {
        content
            .navigationTitle("自分のファンアート")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if phase == .loaded {
                    ToolbarItem(placement: .topBarTrailing) {
                        ImasToolbarButton(systemImage: "plus", label: "ファンアートを投稿") { postPrefill = FanartPrefill() }
                    }
                }
            }
            .sheet(isPresented: $editArtist) {
                FanartArtistEditSheet(existing: session.myArtist)
            }
            .sheet(item: $postPrefill) { prefill in
                FanartPostView(prefill: prefill) { Task { await load() } }
                .environment(database)
            }
            .sheet(item: $sheetDestination, onDismiss: { Task { await load() } }) { DetailSheetView(destination: $0).environment(database) }
            .imasConfirmDestructive("この絵を削除しますか？",
                                    isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                                    message: "削除すると元に戻せません。") {
                if let f = deleting { Task { await delete(f) } }
            }
            .imasErrorAlert("できませんでした", message: $errorMessage)
            .task { await load() }
            .refreshable { await load() }
            .trackScreen("my_fanart")
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .loading:
            ImasLoadingState().background(DS.bg)
        case .signedOut:
            ImasEmptyState(.signInRequired, title: "ファンアートの投稿にはログインが必要です")
                .background(DS.bg)
        case .unavailable:
            ImasEmptyState(systemImage: "paintpalette", title: "ファンアートは準備中です", message: "もうしばらくお待ちください。")
                .background(DS.bg)
        case .failed:
            ImasEmptyState(.failed, title: "読み込めませんでした", actionTitle: "もう一度") { Task { await load() } }
                .background(DS.bg)
        case .loaded:
            List {
                artistSection
                worksSection
                if !session.blockedArtists.isEmpty { blocksSection }
            }
            .imasList()
        }
    }

    // MARK: - 区画

    @ViewBuilder
    private var artistSection: some View {
        ImasListSection("作者登録", footer: session.myArtist?.trusted == true
                        ? "運営の確認が済んでいるので、投稿はすぐ公開されます。"
                        : "はじめの 2 枚は、運営が確認してから公開します。") {
            if let artist = session.myArtist {
                ImasValueRow(key: "作者名", value: artist.name)
                ImasValueRow(key: "pixiv", value: artist.pixivUrl ?? "なし")
                ImasValueRow(key: "X", value: artist.xUrl ?? "なし")
                ImasActionRow(title: "作者登録を編集", systemImage: "pencil") { editArtist = true }
            } else {
                ImasActionRow(title: "作者として登録する", systemImage: "signature") { editArtist = true }
            }
        }
    }

    @ViewBuilder
    private var worksSection: some View {
        ImasListSection("投稿した絵", count: items.isEmpty ? nil : "\(items.count)枚",
                        footer: items.isEmpty ? nil : "左に引くと削除できます。") {
            if items.isEmpty {
                ImasActionRow(title: "ファンアートを投稿する", systemImage: "paintbrush.pointed") { postPrefill = FanartPrefill() }
            }
            ForEach(items) { f in
                let info = fanartStatusInfo(status: f.status ?? "published", holdReason: f.holdReason)
                Button { sheetDestination = .fanart(id: f.id) } label: {
                    ImasRow(title: f.title ?? "題なし",
                            subtitle: info.note ?? f.publishedAt.flatMap { fanartDisplayDate(publishedAt: $0) },
                            leading: .custom(AnyView(
                                ImasFanartThumb(url: f.thumbURL, cropAspect: 4.0 / 3.0)
                            ), width: 48),
                            trailing: .badge(ImasBadge(text: info.label, kind: info.isLive ? .positive : .attention)),
                            subtitleLineLimit: 2)
                }
                .buttonStyle(.plain)
                .imasSwipe(trailing: [ImasSwipeAction(.delete, title: "削除") { deleting = f }])
            }
        }
    }

    private var blocksSection: some View {
        ImasListSection("見ないようにしている作者", footer: "押すと見ないのをやめます。") {
            ForEach(session.blockedArtists) { artist in
                ImasActionRow(title: artist.name, systemImage: "eye") {
                    Task {
                        do { try await session.setBlocked(artist, blocked: false) } catch { errorMessage = error.localizedDescription }
                    }
                }
            }
        }
    }

    // MARK: - 読み書き

    private func load() async {
        guard session.isSignedIn else { phase = .signedOut; return }
        await session.refreshIfNeeded()
        do {
            _ = try await session.reloadArtist()
            items = try await gallery.myFanarts()
            phase = .loaded
        } catch {
            phase = FanartUnavailable.matches(error) ? .unavailable : .failed
        }
    }

    private func delete(_ f: Fanart) async {
        do {
            try await gallery.delete(id: f.id)
            FanartSession.shared.didDelete(f.id)
            items.removeAll { $0.id == f.id }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
