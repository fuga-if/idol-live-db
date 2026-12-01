import SwiftUI

/// ファンアート 1 枚。絵を大きく (ピンチで拡大、ダブルタップで ♡)、その下に作者と元の投稿、
/// 題とひとこと、付いているアイドル・曲・公演の札 (押すとその詳細へ)。
///
/// ⋯ と絵の長押しで「通報」「この作者を見ない」、自分の絵なら「削除」。
/// 画像の保存・共有のボタンは置かない (作者の権利のため。利用規約で保存・転載を禁じている)。
struct FanartDetailView: View {
    let fanartId: String
    let navigate: (DetailDestination) -> Void

    @Environment(AppDatabase.self) private var database
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    @State private var fanart: Fanart?
    @State private var phase: Phase = .loading
    @State private var tags = FanartTags()
    @State private var likeBusy = false
    @State private var showReport = false
    @State private var confirmDelete = false
    @State private var confirmBlock = false
    @State private var showSignIn = false
    @State private var message: String?
    @State private var errorMessage: String?

    private enum Phase { case loading, missing, failed, loaded }
    private var session: FanartSession { FanartSession.shared }

    var body: some View {
        ScrollView {
            switch phase {
            case .loading:
                ImasLoadingState().padding(.top, DS.Space.section)
            case .missing:
                ImasEmptyState(systemImage: "paintpalette", title: "この絵は見られません",
                               message: "作者が削除したか、公開をやめた絵です。")
            case .failed:
                ImasEmptyState(.failed, title: "読み込めませんでした", actionTitle: "もう一度") { Task { await load() } }
            case .loaded:
                if let fanart { content(fanart) }
            }
        }
        .background(DS.bg)
        .navigationTitle(fanart?.title ?? "ファンアート")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let fanart {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu { menuItems(fanart) } label: {
                        Image(systemName: "ellipsis.circle").accessibilityLabel("その他")
                    }
                }
            }
        }
        .confirmationDialog("通報の理由", isPresented: $showReport, titleVisibility: .visible) {
            ForEach(fanartReportReasons(), id: \.key) { reason in
                Button(reason.label) { Task { await report(reason.key) } }
            }
            Button("キャンセル", role: .cancel) {}
        } message: {
            Text("運営が確認します。2 人から届いた絵は、確認が済むまで隠します。")
        }
        .imasConfirmDestructive("この絵を削除しますか？", isPresented: $confirmDelete,
                                message: "削除すると元に戻せません。") { Task { await delete() } }
        .imasConfirmDestructive("この作者の絵を見ないようにしますか？", isPresented: $confirmBlock, actionTitle: "見ない",
                                message: "マイページの「自分のファンアート」からいつでも戻せます。") { Task { await block() } }
        .sheet(isPresented: $showSignIn) { FanartSignInSheet() }
        .imasErrorAlert("できませんでした", message: $errorMessage)
        .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK", role: .cancel) {}
        }
        .imasLoadAfterTransition { await load() }
        .trackScreen("fanart_detail")
    }

    // MARK: - 中身

    @ViewBuilder
    private func content(_ f: Fanart) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.gapLoose) {
            ImasZoomableImage(url: f.imageURL, aspect: f.aspect,
                              onDoubleTap: isLikable(f) ? { Task { await doubleTapLike(f) } } : nil)
                .contextMenu { menuItems(f) }
                .accessibilityLabel(f.title ?? "ファンアート")

            if let status = f.status, status != "published" {
                let info = fanartStatusInfo(status: status, holdReason: f.holdReason)
                ImasNotice(kind: .info, title: info.label, message: info.note)
            }

            ImasFanartCredit(
                artistName: f.artist?.name ?? "作者",
                date: f.publishedAt.flatMap { fanartDisplayDate(publishedAt: $0) },
                sourceTitle: f.sourceUrl.map { fanartSourceTitle(url: $0) },
                isLiked: session.likedIds.contains(f.id),
                likeCount: f.likeCount,
                isLikeBusy: likeBusy,
                onArtist: { if let a = f.artist { navigate(.fanartArtist(id: a.id)) } },
                onSource: f.sourceUrl.flatMap(URL.init(string:)).map { url in { openURL(url) } },
                onLike: isLikable(f) ? { Task { await toggleLike(f) } } : nil
            )

            if f.title != nil || f.caption != nil {
                VStack(alignment: .leading, spacing: DS.Space.gapTight) {
                    if let title = f.title { Text(title).imasText(.cardTitle) }
                    if let caption = f.caption { Text(caption).imasText(.body) }
                }
            }

            if !tags.isEmpty {
                FlowLayout(spacing: DS.Space.gap) {
                    ForEach(tags.idols) { idol in
                        Button { navigate(.idol(idol)) } label: {
                            ImasFanartTag(text: idol.name,
                                          kind: .idol(iconLabel: idol.shortName,
                                                      imageURL: CustomImageService.shared.imageURL(for: idol.id)),
                                          seed: idol.color, brand: BrandColors.hex(for: idol.brandId))
                        }
                        .buttonStyle(.imasPress)
                    }
                    ForEach(tags.songs) { song in
                        Button { navigate(.song(song)) } label: {
                            ImasFanartTag(text: song.title, kind: .song, brand: BrandColors.hex(for: song.brandId))
                        }
                        .buttonStyle(.imasPress)
                    }
                    ForEach(tags.shows, id: \.show.id) { entry in
                        Button { navigate(.show(entry.show)) } label: {
                            ImasFanartTag(text: entry.title, kind: .show, brand: entry.brandHex)
                        }
                        .buttonStyle(.imasPress)
                    }
                }
            }

            ImasNote("絵の著作権は作者にあります。作者の許可なく保存・転載・AI の学習に使わないでください。")
        }
        .padding(.horizontal, DS.Space.screen)
        .padding(.top, DS.Space.gap)
        .padding(.bottom, DS.Space.section)
    }

    @ViewBuilder
    private func menuItems(_ f: Fanart) -> some View {
        if session.isMine(f) {
            Button(role: .destructive) { confirmDelete = true } label: { Label("削除", systemImage: "trash") }
        } else {
            Button { requireSignIn { showReport = true } } label: {
                Label("通報", systemImage: "exclamationmark.bubble")
            }
            if f.artist != nil {
                Button { requireSignIn { confirmBlock = true } } label: {
                    Label("この作者を見ない", systemImage: "eye.slash")
                }
            }
        }
    }

    // MARK: - 操作

    /// ♡ は公開中の絵だけ (確認待ち・非公開に付けるとサーバが 404 を返す)。
    private func isLikable(_ f: Fanart) -> Bool { (f.status ?? "published") == "published" }

    private func requireSignIn(_ action: () -> Void) {
        if session.isSignedIn { action() } else { showSignIn = true }
    }

    private func load() async {
        await session.refreshIfNeeded()
        do {
            let f = try await AppContainer.shared.fanartGallery.fanart(id: fanartId)
            fanart = f
            tags = FanartTags.resolve(f, database: database)
            phase = .loaded
        } catch {
            phase = (error as? APIClientError).map { if case .notFound = $0 { true } else { false } } == true ? .missing : .failed
        }
    }

    private func doubleTapLike(_ f: Fanart) async {
        // ダブルタップは付けるだけ (付いていれば何もしない。Instagram と同じ)。
        guard !session.likedIds.contains(f.id) else { return }
        await toggleLike(f)
    }

    private func toggleLike(_ f: Fanart) async {
        guard session.isSignedIn else { showSignIn = true; return }
        guard !likeBusy else { return }
        likeBusy = true
        defer { likeBusy = false }
        do {
            let count = try await session.toggleLike(f.id)
            fanart?.likeCount = count
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func report(_ reason: String) async {
        do {
            try await AppContainer.shared.fanartGallery.report(id: fanartId, reason: reason, note: nil)
            message = "通報しました。運営が確認します。"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func block() async {
        guard let artist = fanart?.artist else { return }
        do {
            try await session.setBlocked(artist, blocked: true)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func delete() async {
        do {
            try await AppContainer.shared.fanartGallery.delete(id: fanartId)
            session.didDelete(fanartId)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// 作品に付いたタグを手元のマスタで引いたもの (マスタに無い id は出さない)。
struct FanartTags {
    struct ShowEntry {
        let show: Show
        let title: String
        let brandHex: String?
    }

    var idols: [Idol] = []
    var songs: [Song] = []
    var shows: [ShowEntry] = []

    var isEmpty: Bool { idols.isEmpty && songs.isEmpty && shows.isEmpty }

    @MainActor
    static func resolve(_ f: Fanart, database: AppDatabase) -> FanartTags {
        resolve(idolIds: f.idolIds, songIds: f.songIds, showIds: f.showIds, database: database)
    }

    /// 並びは付けた順 (マスタの並びではなく)。
    @MainActor
    static func resolve(idolIds: [String], songIds: [String], showIds: [String], database: AppDatabase) -> FanartTags {
        let idolById = Dictionary(((try? database.fetchIdols(ids: idolIds)) ?? []).map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let songById = Dictionary(((try? database.fetchSongs(ids: songIds)) ?? []).map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let shows: [ShowEntry] = showIds.compactMap { id in
            guard let show = try? database.fetchShow(id: id) else { return nil }
            let event = try? database.fetchEvent(id: show.eventId)
            let title = event.map { showDisplayTitle(eventName: $0.name, showName: show.name, date: show.date) } ?? show.name
            return ShowEntry(show: show, title: title, brandHex: event.flatMap { BrandColors.hex(for: $0.brandId) })
        }
        return FanartTags(idols: idolIds.compactMap { idolById[$0] }, songs: songIds.compactMap { songById[$0] }, shows: shows)
    }
}
