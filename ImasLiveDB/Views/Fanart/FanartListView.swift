import SwiftUI

/// ファンアートの一覧。縦横比を保った 2 列の石垣、新しい順。下まで流すと続きを読み足す。
/// 右上の ＋ で投稿へ (開いていたアイドル・曲・公演が最初から入る)。見ない作者の絵は出さない。
struct FanartListView: View {
    let target: FanartListTarget
    let navigate: (DetailDestination) -> Void

    @Environment(AppDatabase.self) private var database
    @State private var model = FanartBoardModel()
    @State private var postPrefill: FanartPrefill?

    var body: some View {
        ScrollView {
            FanartBoardContent(model: model, navigate: navigate) {
                postPrefill = target.prefill
            }
            .padding(.horizontal, DS.Space.screen)
            .padding(.top, DS.Space.gap)
            .padding(.bottom, DS.Space.section)
        }
        .background(DS.bg)
        .refreshable { await model.reload() }
        .navigationTitle(target.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ImasToolbarButton(systemImage: "plus", label: "ファンアートを投稿") {
                    AppAnalytics.tap("fanart.list_post")
                    postPrefill = target.prefill
                }
            }
        }
        .sheet(item: $postPrefill) { prefill in
            FanartPostView(prefill: prefill) { Task { await model.reload() } }
                .environment(database)
        }
        .imasLoadAfterTransition { await model.start(scope: target.scope) }
        .trackScreen("fanart_list")
    }
}

/// 石垣に並べる絵を読む (一覧と作者のページで共通)。
@MainActor
@Observable
final class FanartBoardModel {
    enum Phase: Equatable { case loading, unavailable, failed, loaded }

    private(set) var items: [Fanart] = []
    private(set) var total: Int?
    private(set) var phase: Phase = .loading
    private(set) var isLoadingMore = false
    private var next: String?
    private var scope: FanartScope?

    nonisolated init() {}

    private var gallery: any FanartGallery { AppContainer.shared.fanartGallery }
    private static let pageSize = 30

    func start(scope: FanartScope) async {
        self.scope = scope
        await FanartSession.shared.refreshIfNeeded()
        await reload()
    }

    func reload() async {
        guard let scope else { return }
        do {
            let page = try await gallery.list(scope: scope, before: nil, limit: Self.pageSize)
            items = page.fanarts
            total = page.total
            next = page.next
            phase = .loaded
        } catch {
            phase = FanartUnavailable.matches(error) ? .unavailable : .failed
        }
    }

    /// 最後の数枚が見えたら呼ぶ。
    func loadMoreIfNeeded(after item: Fanart) async {
        guard let next, !isLoadingMore, let scope,
              let i = items.firstIndex(where: { $0.id == item.id }), i >= items.count - 6 else { return }
        isLoadingMore = true
        defer { isLoadingMore = false }
        guard let page = try? await gallery.list(scope: scope, before: next, limit: Self.pageSize) else { return }
        let known = Set(items.map(\.id))
        items += page.fanarts.filter { !known.contains($0.id) }
        self.next = page.next
    }

    /// 見ない作者の絵を外した 2 列の並び (コア)。
    func layout(blocked: [String]) -> FanartBoardLayout {
        fanartBoardLayout(tiles: items.map(\.tileInput), blockedArtistIds: blocked, columnCount: 2)
    }
}

/// 石垣と、読み込み・空・準備中の出し分け。
struct FanartBoardContent: View {
    let model: FanartBoardModel
    let navigate: (DetailDestination) -> Void
    /// 空のときの「最初の 1 枚を投稿する」。nil なら出さない (作者のページ)。
    var onPost: (() -> Void)? = nil
    /// 「N 枚」の行を出すか (作者のページは頭に数を出しているので出さない)。
    var showsSummary = true

    private var session: FanartSession { FanartSession.shared }

    var body: some View {
        switch model.phase {
        case .loading:
            ImasLoadingState().frame(maxWidth: .infinity).padding(.top, DS.Space.section)
        case .unavailable:
            ImasEmptyState(systemImage: "paintpalette", title: "ファンアートは準備中です",
                           message: "もうしばらくお待ちください。")
        case .failed:
            ImasEmptyState(systemImage: "wifi.exclamationmark", title: "読み込めませんでした",
                           actionTitle: "もう一度") { Task { await model.reload() } }
        case .loaded where model.items.isEmpty:
            ImasEmptyState(systemImage: "paintpalette", title: "まだファンアートがありません",
                           message: onPost == nil ? nil : "描いた絵を、作者として投稿できます。",
                           actionTitle: onPost == nil ? nil : "最初の 1 枚を投稿する", action: onPost)
        case .loaded:
            let layout = model.layout(blocked: session.blockedIds)
            VStack(alignment: .leading, spacing: DS.Space.gap) {
                if showsSummary, let total = model.total {
                    ImasListSummary(count: total, unit: "枚")
                }
                ImasFanartBoard(items: model.items, columns: layout.columns.map { $0.map(Int.init) }) { item in
                    Button { navigate(.fanart(id: item.id)) } label: {
                        ImasFanartThumb(url: item.thumbURL, aspect: item.aspect,
                                        accessibilityLabel: [item.title, item.artist.map { "\($0.name) さんの作品" }]
                                            .compactMap { $0 }.joined(separator: "、"))
                    }
                    .buttonStyle(.imasPress)
                    .task { await model.loadMoreIfNeeded(after: item) }
                }
                if model.isLoadingMore { ImasInlineLoading() }
            }
        }
    }
}
