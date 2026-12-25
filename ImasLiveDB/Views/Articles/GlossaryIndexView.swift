import SwiftUI

/// 用語辞典の入口 (本の巻末の索引の形)。
///
/// 曲・アイドル・ユニットのタグと、タグでない言葉を切り替えて、五十音の行で区切って並べる。
/// 並べ方と行の決め方はコア (`articleIndex`。曲一覧のよみ目次と同じ規則)。記事の頭の文を下に出し、
/// まだ記事の無い言葉は「記事はまだありません」と薄く出す (書く入口になる)。
struct GlossaryIndexView: View {
    let navigate: (DetailDestination) -> Void
    var api: any ArticleSending = AppContainer.shared.articleSending

    enum Pool: String, CaseIterable, Hashable {
        case songTag = "song_tag", idolTag = "idol_tag", unitTag = "unit_tag", term = "term"
        var label: String {
            switch self {
            case .songTag: String(localized: L10n.Articles.glossaryTabSong)
            case .idolTag: String(localized: L10n.Articles.glossaryTabIdol)
            case .unitTag: String(localized: L10n.Articles.glossaryTabUnit)
            case .term: String(localized: L10n.Articles.glossaryTabTerm)
            }
        }
    }

    @State private var pool: Pool = .songTag
    @State private var view: ArticleIndexView?
    @State private var isLoading = true
    @State private var failed = false
    @State private var cache: [Pool: ArticleIndexView] = [:]

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: DS.Space.gap) {
                    ImasSegmented(options: Pool.allCases, selection: $pool) { $0.label }
                    if let view {
                        ImasNote(String(localized: L10n.Articles.glossaryCount(total: Int(view.total), written: Int(view.withArticle))))
                    }
                }
                .imasArticleRow()
            }
            if isLoading && view == nil {
                ImasInlineLoading().imasArticleRow()
            } else if failed && view == nil {
                ImasEmptyState(.failed, title: String(localized: L10n.Articles.glossaryLoadFailed), actionTitle: String(localized: L10n.Articles.loadErrorAction)) {
                    Task { await load(force: true) }
                }
                .imasArticleRow()
            } else if let view, view.sections.isEmpty {
                ImasEmptyState(.empty, title: pool == .term ? String(localized: L10n.Articles.glossaryEmptyTermTitle) : String(localized: L10n.Articles.glossaryEmptyTitle),
                               message: pool == .term ? String(localized: L10n.Articles.glossaryEmptyTermMessage) : nil)
                    .imasArticleRow()
            } else if let view {
                ForEach(view.sections, id: \.label) { section in
                    ImasListSection(section.label) {
                        ForEach(section.rows, id: \.targetId) { row in
                            Button { open(row) } label: {
                                ImasRow(title: row.name, subtitle: row.subtitle,
                                        trailing: row.count.map { .metric("\($0)", unit: unit) } ?? .chevron,
                                        emphasis: row.hasArticle ? .normal : .dimmed)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .imasList()
        .navigationTitle(String(localized: L10n.Articles.glossaryTitle))
        .refreshable { await load(force: true) }
        .task(id: pool) { await load(force: false) }
        .trackScreen("article_index")
    }

    private var unit: String {
        switch pool {
        case .songTag: String(localized: L10n.Articles.glossaryUnitSong)
        case .idolTag: String(localized: L10n.Articles.glossaryUnitIdol)
        case .unitTag: String(localized: L10n.Articles.glossaryUnitUnit)
        case .term: ""
        }
    }

    private func open(_ row: ArticleIndexRow) {
        let tag = SongTagEntry(id: row.targetId, name: row.name, color: nil, category: nil, voteCount: 0)
        switch pool {
        case .songTag: navigate(.tagDetail(tag))
        case .idolTag: navigate(.idolTagDetail(tag))
        case .unitTag: navigate(.unitTagDetail(tag))
        case .term: navigate(.article(ArticleTarget(targetType: "term", targetId: row.targetId), title: row.name))
        }
    }

    private func load(force: Bool) async {
        if !force, let cached = cache[pool] {
            view = cached
            return
        }
        let current = pool
        view = nil
        isLoading = true
        defer { isLoading = false }
        do {
            let indexJSON = try await api.send(articleRequest(op: .index(targetType: current.rawValue)))
            let articles = articleIndexFromJson(json: indexJSON) ?? []
            let byId = Dictionary(articles.map { ($0.targetId, $0) }, uniquingKeysWith: { a, _ in a })
            var inputs: [ArticleIndexInput] = []
            if current == .term {
                let wanted = (try? await api.send(articleRequest(op: .wanted(targetType: "term")))).flatMap { articleWantedFromJson(json: $0) } ?? []
                let ids = Set(articles.map(\.targetId)).union(wanted)
                inputs = ids.map { id in
                    ArticleIndexInput(targetId: id, name: id, preview: byId[id]?.preview,
                                      isInitialAi: byId[id]?.isInitialAi ?? false, count: nil)
                }
            } else {
                let tags = await ArticleNameBook.shared.tags(kind: current.rawValue)
                inputs = tags.map { tag in
                    ArticleIndexInput(targetId: tag.id, name: tag.name, preview: byId[tag.id]?.preview,
                                      isInitialAi: byId[tag.id]?.isInitialAi ?? false,
                                      count: tag.totalUses.map { UInt32(clamping: $0) })
                }
            }
            let built = articleIndex(entries: inputs)
            cache[current] = built
            if pool == current { view = built }
            failed = false
        } catch {
            failed = true
        }
    }
}

