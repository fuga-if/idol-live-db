import SwiftUI

struct TagDetailView: View {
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
        _article = State(initialValue: ArticleModel(target: ArticleTarget(targetType: "song_tag", targetId: tagId)))
        _attach = State(initialValue: .song(tagId: tagId))
    }

    @State private var detail: TagDetailResponse?
    @State private var isLoading = true
    @State private var showEditSheet = false
    @State private var showHistoryView = false
    @State private var showReportAlert = false
    @State private var reportSuccessAlert = false
    @State private var alertError: CommunityAPIError?
    @State private var songCache: [String: Song] = [:]
    @State private var nextDestination: DetailDestination?
    /// 付いた曲のランキング。付けた・外した直後は読み直さずに自分の票を足し引きする
    /// (詳細の応答は数分キャッシュされるので、読み直すと付けたものが出てこない)。
    @State private var votes: [TagVote] = []
    /// タグ詳細から曲を探して付ける。
    @State private var attach: TagAttachModel
    @State private var showAttachPicker = false
    @State private var showLoginPrompt = false

    var body: some View {
        List {
            if isLoading {
                ImasInlineLoading()
                    .listRowBackground(Color.clear)
            } else if let detail {
                // タグ情報セクション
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

                // 付いた曲セクション
                Section {
                    ImasSegmented(options: TagDetailTab.allCases, selection: $tab) {
                        $0.label(ranking: String(localized: L10n.Tags.detailTabSongs(n: votes.count)))
                    }
                    .imasArticleRow()
                }

                if tab == .article {
                    ArticleSections(model: article, title: detail.tag.name, navigate: { go($0) })
                } else if !votes.isEmpty {
                    // 「このタグが一番多く付いた曲」ランキング (票数降順)。順位バッジ + 票数。
                    ImasListSection(String(localized: L10n.Tags.detailRankingSongs(tag: detail.tag.name, n: votes.count))) {
                        ForEach(Array(votes.enumerated()), id: \.element.targetId) { idx, entry in
                            songRankRow(entry: entry, rank: idx + 1)
                        }
                        attachRow
                    }
                } else {
                    Section {
                        ImasEmptyState(systemImage: "tag", title: String(localized: L10n.Tags.detailEmptySongs))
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
                ImasToolbarButton(systemImage: "plus", label: String(localized: L10n.Tags.detailAttachSong)) { openAttachPicker() }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    // タグの説明 (1 行の説明文) の編集と履歴。記事の編集とは別なので、本文の前に並べず
                    // ここに置く (記事の「記事を編集・編集履歴」と取り違えない)。
                    Button {
                        AppAnalytics.tap("tag_detail.edit")
                        showEditSheet = true
                    } label: {
                        Label(String(localized: L10n.Tags.detailEdit), systemImage: "pencil")
                    }
                    Button {
                        AppAnalytics.tap("tag_detail.history")
                        showHistoryView = true
                    } label: {
                        Label(String(localized: L10n.Tags.detailHistory), systemImage: "clock.arrow.circlepath")
                    }
                    Button(role: .destructive) {
                        AppAnalytics.tap("tag_detail.report")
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
            if let detail { TagEditSheet(tag: detail.tag) }
        }
        .sheet(isPresented: $showHistoryView) {
            NavigationStack {
                TagHistoryView(tagId: tagId)
            }
        }
        .sheet(isPresented: $showAttachPicker) {
            SongSearchPickerView(title: String(localized: L10n.Tags.attachTitle)) { songs in
                for song in songs { songCache[song.id] = song }
                Task { await attachTo(songs.map(\.id)) }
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
        .trackScreen("tag_detail")
    }

    private func go(_ destination: DetailDestination) {
        if let navigate { navigate(destination) } else { nextDestination = destination }
    }

    private func reportTag() async {
        do {
            try await AppContainer.shared.communityTagWriting.reportTag(id: tagId, reason: nil)
            reportSuccessAlert = true
        } catch let error as CommunityAPIError {
            alertError = error
        } catch {
            alertError = .transport(error)
        }
    }

    /// ランキングの末尾の「曲を探して付ける」。
    private var attachRow: some View {
        ImasActionRow(title: String(localized: L10n.Tags.detailFindSong), systemImage: "plus") { openAttachPicker() }
            .listRowBackground(DS.surface)
            .listRowSeparatorTint(DS.sep)
    }

    private func openAttachPicker() {
        AppAnalytics.tap("tag_detail.attach")
        // タグを付けるのは曲・アイドル詳細と同じくログインが要る (BAN 済みは何もしない)。
        switch EditPermission.rules.outcomeOnEditTap {
        case .present: showAttachPicker = true
        case .promptLogin: showLoginPrompt = true
        case .ignore: break
        }
    }

    private func attachTo(_ songIds: [String]) async {
        let added = await attach.attach(songIds)
        guard !added.isEmpty else { return }
        withAnimation(.imasStandard) {
            votes = tagVotesAfter(votes: votes, added: added, removed: [])
            tab = .ranking
        }
    }

    private func loadDetail() async {
        isLoading = true
        defer { isLoading = false }
        detail = try? await AppContainer.shared.communityTagReading.tag(id: tagId)
        if let songs = detail?.songs {
            votes = songs.map { TagVote(id: $0.songId, count: $0.voteCount) }
            // N+1 を避けてIN句で一括取得し、O(1)辞書化。表示順序は ForEach(detail.songs) が維持。
            let missingIds = songs.map(\.songId).filter { songCache[$0] == nil }
            if let fetched = try? await AppContainer.shared.songReading.songs(ids: missingIds) {
                for song in fetched {
                    songCache[song.id] = song
                }
            }
        }
    }

    private func categoryLabel(_ cat: String) -> String {
        TagCategoryOptions.song.first { $0.value == cat }?.label ?? cat
    }

    /// 曲ランキング 1 行。解決済みなら曲の行 (ジャケ+曲名+歌唱者) とタップで詳細へ、
    /// 未解決ならタイトルの代わりに ID を薄字で出す。
    @ViewBuilder
    private func songRankRow(entry: TagVote, rank: Int) -> some View {
        if let song = songCache[entry.targetId] {
            // Button でラップすると内側のジャケ写プレビュー再生タップが吸われるため、
            // 行全体は onTapGesture で遷移を受ける。
            HStack(spacing: DS.Space.gapTight) {
                ImasRankBadge(rank: rank)
                ImasSongRow(song: song, subtitle: song.singerLine, trailing: .custom(AnyView(
                    HStack(spacing: DS.Space.gap) {
                        ImasMetric(value: "\(entry.voteCount)", unit: String(localized: L10n.Tags.unitVotes), size: .medium)
                        ImasRowChevron()
                    }
                )))
            }
            .contentShape(Rectangle())
            .onTapGesture {
                go(.song(song))
            }
        } else {
            HStack(spacing: DS.Space.gapTight) {
                ImasRankBadge(rank: rank)
                ImasRow(title: entry.targetId, trailing: .metric("\(entry.voteCount)", unit: String(localized: L10n.Tags.unitVotes)), emphasis: .dimmed)
            }
        }
    }
}
