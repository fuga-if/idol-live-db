import SwiftUI

/// 記事の名前帳。つながりの一覧などで、タグの id から名前を引く。
///
/// タグの語彙は 3 つのプールに分かれていて、記事の API は id しか返さない。
/// プールごとに一度だけ一覧を読んで覚える (アプリが動いている間)。
actor ArticleNameBook {
    static let shared = ArticleNameBook()
    private var pools: [String: [String: String]] = [:]

    /// 覚えた語彙を捨てる (表示言語が変わったとき)。
    func forget() { pools = [:] }

    func name(kind: String, id: String) async -> String? {
        switch kind {
        case "term": return id
        case "song_tag", "idol_tag", "unit_tag":
            if pools[kind] == nil { pools[kind] = await load(kind) }
            return pools[kind]?[id]
        case "song": return (try? await AppContainer.shared.songReading.songs(ids: [id]))?.first?.title
        case "idol": return (try? await AppContainer.shared.idolReading.idol(id: id))?.flatMap { $0 }?.name
        case "unit": return (try? await AppContainer.shared.unitReading.unit(id: id))?.flatMap { $0 }?.name
        case "event": return (try? await AppContainer.shared.eventReading.event(id: id))?.flatMap { $0 }?.name
        default: return nil
        }
    }

    /// プール 1 つぶんの語彙 (id → 名前)。索引でも使う。
    func vocabulary(kind: String) async -> [String: String] {
        if pools[kind] == nil { pools[kind] = await load(kind) }
        return pools[kind] ?? [:]
    }

    func tags(kind: String) async -> [CommunityTag] {
        let r = AppContainer.shared.communityTagReading
        switch kind {
        case "song_tag": return (try? await r.tags(search: "", category: "", sort: "name")) ?? []
        case "idol_tag": return (try? await r.idolTagCatalog(search: "", category: "", sort: "name")) ?? []
        case "unit_tag": return (try? await r.unitTagCatalog(search: "", category: "", sort: "name")) ?? []
        default: return []
        }
    }

    private func load(_ kind: String) async -> [String: String] {
        Dictionary(await tags(kind: kind).map { ($0.id, $0.name) }, uniquingKeysWith: { a, _ in a })
    }
}

extension L10n.Articles {
    /// 記事が無いときの見出し。日本語はコアの `articleEmptyTitle` と同じ (CoreLabelParityTests が見る)。
    static func emptyTitle(targetType: String) -> LocalizedStringResource {
        switch targetType {
        case "song": emptyTitleSong
        case "idol": emptyTitleIdol
        case "unit": emptyTitleUnit
        case "event": emptyTitleEvent
        case "song_tag", "idol_tag", "unit_tag": emptyTitleTag
        default: emptyTitleTerm
        }
    }
}

/// 記事 1 本の区画 (List の中に置く)。記事が無ければ「最初に書く」の入口。
///
/// タグ詳細の「記事」タブと、言葉のページ (`ArticleScreen`) で同じものを使う。
/// 書くのはログインした人だけ (Wiki の自治)。
struct ArticleSections: View {
    let model: ArticleModel
    /// 見出し語 (編集画面の題に出す)。
    let title: String
    let navigate: (DetailDestination) -> Void

    @State private var editing: ArticleEditorRequest?
    @State private var showsHistory = false
    @State private var showsLogin = false
    @State private var linkNames: [String: String] = [:]

    var body: some View {
        Group {
            if model.isLoading && model.article == nil {
                Section { ImasInlineLoading().imasArticleRow() }
            } else if let article = model.article {
                articleBody(article)
                linksSections
            } else if model.failed {
                Section {
                    ImasCard {
                        ImasEmptyState(.failed, title: String(localized: L10n.Articles.loadErrorTitle),
                                       actionTitle: String(localized: L10n.Articles.loadErrorAction)) { Task { await model.load() } }
                    }
                    .imasArticleRow()
                }
            } else {
                Section {
                    VStack(alignment: .leading, spacing: DS.Space.gap) {
                        ImasCard {
                            ImasEmptyState(systemImage: "doc.text", title: String(localized: L10n.Articles.emptyTitle(targetType: model.target.targetType)),
                                           message: String(localized: L10n.Articles.emptyMessage),
                                           actionTitle: String(localized: L10n.Articles.emptyAction)) { startEditing() }
                        }
                        ImasNote(String(localized: L10n.Articles.emptySignUpNote))
                    }
                    .imasArticleRow()
                }
                linksSections
            }
        }
        .sheet(item: $editing) { req in
            ArticleEditorSheet(request: req) { saved in model.apply(saved) }
        }
        .sheet(isPresented: $showsHistory) {
            NavigationStack {
                ArticleHistoryView(target: model.target, current: model.article) { saved in model.apply(saved) }
            }
        }
        .sheet(isPresented: $showsLogin) {
            LoginToEditSheet(onSignedIn: { startEditing() })
        }
        .task(id: model.links?.linkedFrom.count ?? -1) { await resolveLinkNames() }
    }

    /// 記事の本文。断り・本文 (面に入れず紙面に刷る)・編集の入口・数を 1 行にまとめる (List の行の区切り線と
    /// 見出しの帯を出さない。plain の List では区画の見出し・脚注が黒い帯になるため)。
    private func articleBody(_ article: Article) -> some View {
        Section {
            VStack(alignment: .leading, spacing: DS.Space.gapLoose) {
                if article.isInitialAi {
                    // 本文より前に出さない小さな断り (枠の案内にすると本文より目立つ)。
                    ImasNote(articleInitialAiNotice(), systemImage: "info.circle")
                }
                ImasArticleProse(blocks: model.blocks) { kind, id, text in
                    Task { if let d = await ArticleLinkRouting.destination(kind: kind, id: id, text: text) { navigate(d) } }
                }
                HStack {
                    Button(L10n.Articles.bodyActionEdit) { startEditing() }
                        .buttonStyle(.imas(.plain, size: .small))
                    Spacer()
                    Button(L10n.Articles.bodyActionHistory) { showsHistory = true }
                        .buttonStyle(.imas(.plain, size: .small))
                }
                ImasNote(String(localized: L10n.Articles.bodyCredit(revisions: Int(article.revisionCount), editors: Int(article.editorCount))))
            }
            .imasArticleRow()
        }
    }

    @ViewBuilder
    private var linksSections: some View {
        if let links = model.links, !links.linkedFrom.isEmpty {
            ImasListSection(String(localized: L10n.Articles.linksLinkedFrom), count: "\(links.linkedFrom.count)") {
                ForEach(links.linkedFrom, id: \.targetId) { linkRow($0) }
            }
        }
        if let links = model.links, !links.related.isEmpty {
            ImasListSection(String(localized: L10n.Articles.linksRelated), count: "\(links.related.count)") {
                ForEach(links.related, id: \.targetId) { linkRow($0) }
            }
        }
    }

    private func linkRow(_ entry: ArticleLinkEntry) -> some View {
        let name = linkNames["\(entry.targetType):\(entry.targetId)"] ?? entry.targetId
        return Button {
            Task {
                if let d = await ArticleLinkRouting.destination(kind: entry.targetType, id: entry.targetId, text: name) {
                    navigate(d)
                }
            }
        } label: {
            ImasRow(title: name, subtitle: entry.preview, trailing: .chevron)
        }
        .buttonStyle(.plain)
    }

    private func resolveLinkNames() async {
        guard let links = model.links else { return }
        var names: [String: String] = [:]
        for e in links.linkedFrom + links.related {
            let key = "\(e.targetType):\(e.targetId)"
            if names[key] == nil, let n = await ArticleNameBook.shared.name(kind: e.targetType, id: e.targetId) {
                names[key] = n
            }
        }
        linkNames = names
    }

    private func startEditing() {
        guard AuthService.shared.isSignedIn else {
            showsLogin = true
            return
        }
        editing = ArticleEditorRequest(target: model.target, title: title, article: model.article)
    }
}

/// 言葉のページ (タグでない言葉) や、記事だけを開く画面。
struct ArticleScreen: View {
    let target: ArticleTarget
    let title: String
    let navigate: (DetailDestination) -> Void
    @State private var model: ArticleModel

    init(target: ArticleTarget, title: String, navigate: @escaping (DetailDestination) -> Void) {
        self.target = target
        self.title = title
        self.navigate = navigate
        _model = State(initialValue: ArticleModel(target: target))
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: DS.Space.gapTight) {
                    Text("WORD").imasText(.imprint)
                    Text(title).imasText(.heroTitle)
                }
                .padding(.vertical, DS.Space.gap)
                .listRowBackground(Color.clear)
            }
            ArticleSections(model: model, title: title, navigate: navigate)
        }
        .imasList()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await model.load() }
        .task { await model.load() }
        .trackScreen("article")
    }
}

/// タグ詳細の中身の切り替え (記事を先に読ませる)。
enum TagDetailTab: Hashable, CaseIterable {
    case article, ranking

    func label(ranking: String) -> String {
        switch self {
        case .article: String(localized: L10n.Articles.tab)
        case .ranking: ranking
        }
    }
}

extension View {
    /// 記事の区画の行: 地のまま (面は中の ImasCard が持つ)・区切り線なし・画面の左右の余白。
    func imasArticleRow() -> some View {
        listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: DS.Space.gap, leading: DS.Space.screen, bottom: DS.Space.gap, trailing: DS.Space.screen))
    }
}

/// 曲・アイドル・ユニット・ライブの詳細に置く「読みもの」(その対象の記事)。
///
/// List の外 (詳細のタブの中の縦積み) に置く。中身はタグ詳細の記事タブと同じ `ArticleSections`。
/// 記事はまだ空で始まる (AI の最初の版はタグだけ)。書くのはログインした人だけ。
struct ArticleReadingSection: View {
    let title: String
    let navigate: (DetailDestination) -> Void
    @State private var model: ArticleModel

    init(targetType: String, targetId: String, title: String, navigate: @escaping (DetailDestination) -> Void) {
        self.title = title
        self.navigate = navigate
        _model = State(initialValue: ArticleModel(target: ArticleTarget(targetType: targetType, targetId: targetId)))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.gap) {
            ImasSectionHeader(String(localized: L10n.Articles.readingHeader), style: .large)
            ArticleSections(model: model, title: title, navigate: navigate)
        }
        .task { await model.load() }
    }
}
