import SwiftUI

/// アイドルタグ (idol_tag_master) の詳細。TagDetailView (曲タグ) と同じ構成だが、
/// タグプールが別なので付いたアイドルのランキングのみを表示する。
struct IdolTagDetailView: View {
    @Environment(AppDatabase.self) private var database
    let tagId: String
    let tagName: String

    @State private var tab: TagDetailTab = .article
    @State private var article: ArticleModel

    /// 詳細シートの中で開いたときの遷移 (同じシートの NavigationStack に push する)。
    /// 無いとき (タグ一覧などから push されたとき) だけ、自前のシートを 1 枚開く
    /// (その中の遷移はそのシートの中で push されるので、シートが何枚も重ならない)。
    private let navigate: ((DetailDestination) -> Void)?

    init(tagId: String, tagName: String, navigate: ((DetailDestination) -> Void)? = nil) {
        self.tagId = tagId
        self.tagName = tagName
        self.navigate = navigate
        _article = State(initialValue: ArticleModel(target: ArticleTarget(targetType: "idol_tag", targetId: tagId)))
        _attach = State(initialValue: .idol(tagId: tagId))
    }

    @State private var detail: IdolTagDetailResponse?
    @State private var isLoading = true
    @State private var showEditSheet = false
    @State private var showHistoryView = false
    @State private var showReportAlert = false
    @State private var reportSuccessAlert = false
    @State private var alertError: CommunityAPIError?
    @State private var idolCache: [String: Idol] = [:]
    @State private var nextDestination: DetailDestination?
    /// 付いたアイドルのランキング。付けた・外した直後は読み直さずに自分の票を足し引きする
    /// (詳細の応答は数分キャッシュされるので、読み直すと付けたものが出てこない)。
    @State private var votes: [TagVote] = []
    /// タグ詳細からアイドルを探して付ける。
    @State private var attach: TagAttachModel
    @State private var showAttachPicker = false
    @State private var showLoginPrompt = false

    var body: some View {
        List {
            if isLoading {
                ImasInlineLoading()
                    .listRowBackground(Color.clear)
            } else if let detail {
                Section {
                    ImasTagHeaderCard(
                        name: detail.tag.name,
                        colorHex: detail.tag.color?.rawValue,
                        categoryLabel: detail.tag.category.map { categoryLabel($0.rawValue) },
                        description: detail.tag.description
                    )
                    .listRowInsets(EdgeInsets(top: DS.Space.rowV, leading: DS.Space.screen,
                                              bottom: DS.Space.rowV, trailing: DS.Space.screen))
                    .listRowBackground(DS.surface)
                    .listRowSeparator(.hidden)
                }

                Section {
                    ImasSegmented(options: TagDetailTab.allCases, selection: $tab) {
                        $0.label(ranking: String(localized: L10n.Tags.detailTabIdols(n: votes.count)))
                    }
                    .imasArticleRow()
                }

                if tab == .article {
                    ArticleSections(model: article, title: detail.tag.name, navigate: { go($0) })
                } else if !votes.isEmpty {
                    ImasListSection(String(localized: L10n.Tags.detailRankingIdols(tag: detail.tag.name, count: votes.count))) {
                        ForEach(Array(votes.enumerated()), id: \.element.targetId) { idx, entry in
                            idolRankRow(entry: entry, rank: idx + 1)
                        }
                        attachRow
                    }
                } else {
                    Section {
                        ImasEmptyState(systemImage: "tag", title: String(localized: L10n.Tags.detailEmptyIdols))
                            .listRowBackground(DS.surface)
                            .listRowSeparatorTint(DS.sep)
                        attachRow
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(DS.bg)
        .navigationTitle(tagName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ImasToolbarButton(systemImage: "plus", label: String(localized: L10n.Tags.detailAttachIdol)) { openAttachPicker() }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    // タグの説明 (1 行の説明文) の編集と履歴。記事の編集とは別なので、本文の前に並べず
                    // ここに置く (記事の「記事を編集・編集履歴」と取り違えない)。
                    Button {
                        AppAnalytics.tap("idol_tag_detail.edit")
                        showEditSheet = true
                    } label: {
                        Label(String(localized: L10n.Tags.detailEdit), systemImage: "pencil")
                    }
                    Button {
                        AppAnalytics.tap("idol_tag_detail.history")
                        showHistoryView = true
                    } label: {
                        Label(String(localized: L10n.Tags.detailHistory), systemImage: "clock.arrow.circlepath")
                    }
                    Button(role: .destructive) {
                        AppAnalytics.tap("idol_tag_detail.report")
                        showReportAlert = true
                    } label: {
                        Label(String(localized: L10n.Tags.detailReport), systemImage: "flag")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .foregroundStyle(DS.ink2)
                }
            }
        }
        .sheet(isPresented: $showEditSheet, onDismiss: { Task { await loadDetail() } }) {
            if let detail { TagEditSheet(tag: detail.tag, domain: .idol) }
        }
        .sheet(isPresented: $showHistoryView) {
            NavigationStack {
                TagHistoryView(tagId: tagId, domain: .idol)
            }
        }
        .sheet(isPresented: $showAttachPicker) {
            IdolPickerView(title: String(localized: L10n.Tags.attachTitle), mode: .multi, selected: []) { ids in
                Task { await attachTo(Array(ids)) }
            }
            .environment(database)
        }
        .sheet(isPresented: $showLoginPrompt) {
            LoginToEditSheet()
        }
        .tagAttachFeedback(attach) { removed in
            withAnimation(.imasStandard) { votes = tagVotesAfter(votes: votes, added: [], removed: removed) }
        }
        .sheet(item: $nextDestination) { dest in
            DetailSheetView(destination: dest)
                .environment(database)
        }
        .alert(String(localized: L10n.Tags.reportTitle), isPresented: $showReportAlert) {
            Button(String(localized: L10n.Tags.reportAction), role: .destructive) {
                Task { await reportTag() }
            }
            Button(String(localized: L10n.Common.actionCancel), role: .cancel) {}
        } message: {
            Text(String(localized: L10n.Tags.reportMessage))
        }
        .alert(String(localized: L10n.Tags.reportDoneTitle), isPresented: $reportSuccessAlert) {
            Button("OK") {}
        } message: {
            Text(String(localized: L10n.Tags.reportDoneMessage))
        }
        .alert(String(localized: L10n.Tags.reportErrorTitle), isPresented: Binding(
            get: { alertError != nil },
            set: { if !$0 { alertError = nil } }
        )) {
            Button("OK") { alertError = nil }
        } message: {
            if let err = alertError {
                if case .rateLimited = err {
                    Text(String(localized: L10n.Tags.reportErrorLimit))
                } else {
                    Text(err.errorDescription ?? String(localized: L10n.Tags.reportErrorUnknown))
                }
            }
        }
        .task { await loadDetail() }
        .task { await article.load() }
        .trackScreen("idol_tag_detail")
    }

    private func go(_ destination: DetailDestination) {
        if let navigate { navigate(destination) } else { nextDestination = destination }
    }

    private func reportTag() async {
        do {
            try await AppContainer.shared.communityTagWriting.reportIdolTag(id: tagId, reason: nil)
            reportSuccessAlert = true
        } catch let error as CommunityAPIError {
            alertError = error
        } catch {
            alertError = .transport(error)
        }
    }

    /// ランキングの末尾の「アイドルを探して付ける」。
    private var attachRow: some View {
        ImasActionRow(title: String(localized: L10n.Tags.detailFindIdol), systemImage: "plus") { openAttachPicker() }
            .listRowBackground(DS.surface)
            .listRowSeparatorTint(DS.sep)
    }

    private func openAttachPicker() {
        AppAnalytics.tap("idol_tag_detail.attach")
        // タグを付けるのは曲・アイドル詳細と同じくログインが要る (BAN 済みは何もしない)。
        switch EditPermission.rules.outcomeOnEditTap {
        case .present: showAttachPicker = true
        case .promptLogin: showLoginPrompt = true
        case .ignore: break
        }
    }

    private func attachTo(_ ids: [String]) async {
        let added = await attach.attach(ids)
        guard !added.isEmpty else { return }
        await resolve(added)
        withAnimation(.imasStandard) {
            votes = tagVotesAfter(votes: votes, added: added, removed: [])
            tab = .ranking
        }
    }

    private func loadDetail() async {
        isLoading = true
        defer { isLoading = false }
        detail = try? await AppContainer.shared.communityTagReading.idolTagDetail(id: tagId)
        if let idols = detail?.idols {
            votes = idols.map { TagVote(id: $0.idolId, count: $0.voteCount) }
            await resolve(idols.map(\.idolId))
        }
    }

    /// ランキングの行に出すアイドルを手元のマスタから引いておく。
    private func resolve(_ ids: [String]) async {
        let missingIds = ids.filter { idolCache[$0] == nil }
        guard !missingIds.isEmpty else { return }
        if let fetched = try? await AppContainer.shared.idolReading.idols(ids: missingIds) {
            for idol in fetched {
                idolCache[idol.id] = idol
            }
        }
    }

    private func categoryLabel(_ cat: String) -> String {
        TagCategoryOptions.idol.first { $0.value == cat }?.label ?? cat
    }

    /// アイドルランキング 1 行。アイコンは写真があれば写真、無ければ `IdolAvatarView` 自身の判子
    /// (アイコンを消さない)。未解決ならタイトルの代わりに ID を薄字で出す。
    @ViewBuilder
    private func idolRankRow(entry: TagVote, rank: Int) -> some View {
        if let idol = idolCache[entry.targetId] {
            Button { go(.idol(idol)) } label: {
                HStack(spacing: DS.Space.gapTight) {
                    ImasRankBadge(rank: rank)
                    ImasRow(
                        title: idol.name,
                        leading: .custom(AnyView(IdolAvatarView(idol: idol, size: 32)), width: 32),
                        trailing: .custom(AnyView(
                            HStack(spacing: DS.Space.gap) {
                                ImasMetric(value: "\(entry.voteCount)", unit: String(localized: L10n.Tags.unitVotes), size: .medium)
                                ImasRowChevron()
                            }
                        ))
                    )
                }
            }
            .buttonStyle(.plain)
        } else {
            HStack(spacing: DS.Space.gapTight) {
                ImasRankBadge(rank: rank)
                ImasRow(title: entry.targetId, trailing: .metric("\(entry.voteCount)", unit: String(localized: L10n.Tags.unitVotes)), emphasis: .dimmed)
            }
        }
    }
}
