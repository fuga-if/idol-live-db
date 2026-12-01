import SwiftUI

/// ファンアートの作者のページ。名前・pixiv と X へのリンク・公開中の絵の石垣。
/// ⋯ で「この作者を見ない / 見ないのをやめる」。
struct FanartArtistView: View {
    let artistId: String
    let navigate: (DetailDestination) -> Void

    @Environment(\.openURL) private var openURL
    @State private var page: FanartArtistPage?
    @State private var model = FanartBoardModel()
    @State private var showSignIn = false
    @State private var confirmBlock = false
    @State private var errorMessage: String?

    private var session: FanartSession { FanartSession.shared }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Space.section) {
                if let page { header(page) }
                if let page, session.isBlocked(page.artist.id) {
                    ImasNotice(kind: .info, title: "この作者の絵は見ないようにしています",
                               message: "一覧やアイドルのページには出ません。右上の ⋯ から戻せます。")
                } else {
                    FanartBoardContent(model: model, navigate: navigate, showsSummary: false)
                }
            }
            .padding(.horizontal, DS.Space.screen)
            .padding(.top, DS.Space.gap)
            .padding(.bottom, DS.Space.section)
        }
        .background(DS.bg)
        .navigationTitle(page?.artist.name ?? "作者")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let artist = page?.artist {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        if session.isBlocked(artist.id) {
                            Button { Task { await setBlocked(artist, false) } } label: {
                                Label("見ないのをやめる", systemImage: "eye")
                            }
                        } else if session.myArtist?.id != artist.id {
                            Button {
                                if session.isSignedIn { confirmBlock = true } else { showSignIn = true }
                            } label: { Label("この作者を見ない", systemImage: "eye.slash") }
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle").accessibilityLabel("その他")
                    }
                }
            }
        }
        .imasConfirmDestructive("この作者の絵を見ないようにしますか？", isPresented: $confirmBlock, actionTitle: "見ない",
                                message: "マイページの「自分のファンアート」からいつでも戻せます。") {
            if let artist = page?.artist { Task { await setBlocked(artist, true) } }
        }
        .sheet(isPresented: $showSignIn) { FanartSignInSheet() }
        .imasErrorAlert("できませんでした", message: $errorMessage)
        .imasLoadAfterTransition { await load() }
        .trackScreen("fanart_artist")
    }

    @ViewBuilder
    private func header(_ page: FanartArtistPage) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.gapLoose) {
            VStack(alignment: .leading, spacing: DS.Space.gapTight) {
                Text("ARTIST").imasText(.imprint, color: DS.ink3)
                Text(page.artist.name).imasText(.heroTitle)
                HStack(alignment: .firstTextBaseline, spacing: DS.Space.gapTight) {
                    Text("\(page.publishedCount)").font(ImasNumeralSize.medium.font).foregroundStyle(DS.ink)
                    Text("枚を公開").imasText(.meta)
                }
            }
            let links = [("pixiv", page.artist.pixivUrl), ("X", page.artist.xUrl)]
                .compactMap { name, url in url.flatMap(URL.init(string:)).map { (name, $0) } }
            if !links.isEmpty {
                HStack(spacing: DS.Space.gap) {
                    ForEach(links, id: \.0) { name, url in
                        Button { openURL(url) } label: {
                            Label(name, systemImage: "arrow.up.right.square")
                        }
                        .buttonStyle(.imas(.secondary, size: .medium, fillsWidth: true))
                    }
                }
            }
        }
    }

    private func load() async {
        async let p = try? AppContainer.shared.fanartGallery.artistPage(id: artistId)
        await model.start(scope: .artist(artistId))
        page = await p
    }

    private func setBlocked(_ artist: FanartArtist, _ blocked: Bool) async {
        do {
            try await session.setBlocked(artist, blocked: blocked)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
