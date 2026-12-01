import SwiftUI

/// 詳細の「ファンアート」の段の読み込み。置く側が持って `.task` で `load` を呼び、
/// `isVisible` のときだけ段 (`FanartSectionView`) を置く。
///
/// サーバにまだ無い (404 / 503)・読めないときは段ごと出さない (詳細の脇役なので、失敗を見せて画面を騒がせない)。
/// 置く側が出し分けるのは、List の中 (公演の情報) で空の行を作らないため。
@MainActor
@Observable
final class FanartSectionModel {
    private(set) var items: [Fanart] = []
    private(set) var total = 0
    private(set) var isVisible = false

    nonisolated init() {}

    func load(_ target: FanartListTarget) async {
        await FanartSession.shared.refreshIfNeeded()
        do {
            let page = try await AppContainer.shared.fanartGallery.list(scope: target.scope, before: nil, limit: 6)
            items = page.fanarts
            total = page.total ?? page.fanarts.count
            isVisible = true
        } catch {
            isVisible = false
        }
    }
}

/// アイドル・曲・公演の詳細に置く「ファンアート」の段。
///
/// 新しい 3 枚を横に並べ、見出しの右の「すべて見る N枚」で一覧へ。まだ 1 枚も無ければ
/// 「最初の 1 枚を投稿する」の導線だけ。
struct FanartSectionView: View {
    let model: FanartSectionModel
    let target: FanartListTarget
    let navigate: (DetailDestination) -> Void
    /// 見出しの大きさ (その画面のほかの区画に揃える)。
    var headerStyle: ImasSectionHeader.Style = .small

    @Environment(AppDatabase.self) private var database
    @State private var postPrefill: FanartPrefill?
    private var session: FanartSession { FanartSession.shared }

    var body: some View {
        let shown = fanartVisibleIndices(tiles: model.items.map(\.tileInput), blockedArtistIds: session.blockedIds, limit: 3)
            .map { model.items[Int($0)] }
        let isEmpty = model.total == 0 || shown.isEmpty
        VStack(alignment: .leading, spacing: DS.Space.header) {
            ImasSectionHeader("ファンアート", style: headerStyle, seeAllTitle: "すべて見る \(model.total)枚",
                              seeAll: isEmpty ? nil : {
                                  AppAnalytics.tap("fanart.section_see_all")
                                  navigate(.fanarts(target))
                              })
            if isEmpty {
                ImasButton(title: "最初の 1 枚を投稿する", systemImage: "paintbrush.pointed", role: .secondary,
                           size: .medium, fillsWidth: true) {
                    AppAnalytics.tap("fanart.section_first_post")
                    postPrefill = target.prefill
                }
            } else {
                ImasFanartStrip(urls: shown.map(\.thumbURL)) { i in
                    navigate(.fanart(id: shown[i].id))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sheet(item: $postPrefill) { prefill in
            FanartPostView(prefill: prefill) { Task { await model.load(target) } }
                .environment(database)
        }
    }
}
