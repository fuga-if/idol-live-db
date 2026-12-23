import SwiftUI

/// みんなの投票の push 遷移先。すべて値ベース push にして、親 (PDeskView) の
/// 単一 NavigationStack 上で「一覧→詳細」を一貫した順序で積む (destination クロージャ式と
/// 混在させない。混在すると詳細の上に一覧が二重表示される)。
enum PollRoute: Hashable {
    case list           // みんなの投票一覧 (PollListView)
    case detail(String) // pollId
    case images         // お題の画像 (運営だけ)
    case image(DailyPollImageRoute) // お題の画像の 1 枚
}

/// `PollRoute` の行き先。プロデュースのスタックとサイドバーの「みんなの投票」の
/// 2 箇所が同じ振り分けを使う。
struct PollRouteView: View {
    let route: PollRoute

    var body: some View {
        switch route {
        case .list: PollListView()
        case let .detail(pollId): PollDetailView(pollId: pollId)
        case .images: DailyPollImagesView()
        case let .image(route): DailyPollImageDetailView(route: route)
        }
    }
}

/// みんなの投票 — お題一覧。[開催中 / 終了] タブ切替。
/// タブの下に件数と並び替え (残り日数・作成日・票数 × 昇順 / 降順) の行を置く (曲一覧と同じ作法)。
struct PollListView: View {
    @State private var segmentIndex = 0
    @State private var vm: PollListViewModel

    init(voting: any CommunityVoting = AppContainer.shared.communityVoting) {
        _vm = State(initialValue: PollListViewModel(voting: voting))
    }
    @State private var showCreateSheet = false
    /// ブランド限定のお題の終了後のシェア文 (「シャイニーカラーズのお題「…」の結果が出ました！」) に使う。
    @State private var brandsById: [String: Brand] = [:]

    private var currentPolls: [Poll] { vm.polls(active: segmentIndex == 0) }

    var body: some View {
        // 親 (PDeskView) の NavigationStack 内に push される前提。
        // 自前 NavigationStack を持つとネストして、詳細 push 時に空画面がフラッシュするため持たない。
        VStack(spacing: 0) {
                ImasTabs(labels: ["開催中", "終了"], selection: $segmentIndex)
                    .padding(.horizontal, DS.sp5)
                    .padding(.vertical, DS.sp3)

                if vm.isLoading && !vm.hasAny(active: segmentIndex == 0) {
                    ImasLoadingState()
                } else if vm.hasAny(active: segmentIndex == 0) {
                    // 既にデータがあれば、リロードが一時的に失敗してもリストは消さない
                    // (引っ張って更新が通信エラーで全消えになる UX を防ぐ)。
                    countSortBar
                    pollList
                } else if let loadError = vm.loadError {
                    Spacer()
                    ImasEmptyState(
                        systemImage: "exclamationmark.triangle",
                        title: "読み込みに失敗しました",
                        message: loadError
                    )
                    Spacer()
                } else {
                    Spacer()
                    ImasEmptyState(
                        systemImage: "chart.bar.doc.horizontal",
                        title: segmentIndex == 0 ? "開催中のお題がありません" : "終了したお題がありません",
                        message: segmentIndex == 0 ? "右上の「＋」から新しいお題を投稿できます。" : nil
                    )
                    Spacer()
                }
            }
            .background(DS.bg.ignoresSafeArea())
            .navigationTitle("みんなの投票")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if AuthService.shared.isAdmin {
                        NavigationLink(value: PollRoute.images) { Image(systemName: "photo") }
                            .accessibilityLabel("お題の画像")
                    }
                    if AuthService.shared.isSignedIn {
                        ImasToolbarButton(systemImage: "plus", label: "お題を作成") {
                            AppAnalytics.tap("poll_list.create")
                            showCreateSheet = true
                        }
                    }
                }
            }
            // PollRoute の遷移先は親 (PDeskView) の1スタックに登録済み。
            // ここ (push される側) で navigationDestination を宣言すると親スタックに
            // 登録されず詳細へ飛べなくなるため宣言しない。
            .sheet(isPresented: $showCreateSheet) {
                PollCreateSheet { newPoll in
                    vm.insertCreated(newPoll)
                }
            }
            // .task ではなく .onAppear にして、詳細画面 (削除・投票) から戻ってきた際にも
            // 再ロードされるようにする (削除したお題が一覧から消える等)。
            .onAppear {
                Task {
                    await vm.load(active: segmentIndex == 0)
                    await vm.loadPickSubjects(keys: await Self.pickSubjectKeys())
                }
            }
            .task {
                let brands = (try? await AppContainer.shared.brandReading.brands()) ?? []
                brandsById = Dictionary(brands.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
            }
            .onChange(of: segmentIndex) { _, _ in Task { await vm.load(active: segmentIndex == 0) } }
            .refreshable { await vm.load(active: segmentIndex == 0) }
            .trackScreen("poll_list")
    }

    /// 件数 + 並び替え。並びはその場のメニューで切り替える (曲一覧の countSortBar と同じ部品)。
    /// 開催中は 20 件ずつしか読まないので、件数はサーバの総数を出す。取れなかったときは読んだ件数で、
    /// まだ続きがあれば「件以上」にする (読んだ分を総数のように見せない)。
    private var countSortBar: some View {
        let active = segmentIndex == 0
        let total = vm.totalCount(active: active)
        let isPartial = total == nil && (active ? vm.hasMoreActive : vm.hasMorePast)
        return ImasListSummary(
            count: total ?? currentPolls.count,
            unit: isPartial ? "件以上" : "件",
            sortOptions: PollSortKey.allCases,
            sortSelection: Binding(
                get: { vm.sort(active: active).key },
                set: { key in
                    AppAnalytics.tap("poll_list.sort")
                    Task { await vm.changeSortKey(key, active: active) }
                }
            ),
            sortLabel: { $0.label(active: active) },
            sortAscending: Binding(
                get: { vm.sort(active: active).ascending },
                set: { ascending in
                    AppAnalytics.tap("poll_list.sort_direction")
                    Task { await vm.changeSortAscending(ascending, active: active) }
                }
            )
        )
    }

    private var pollList: some View {
        // List ではなく ScrollView を使う。List の中に ImasCardList (VStack) を
        // 入れると、List は ImasCardList 全体を「1つのセル」として扱うため、
        // その1セル内に N 個の NavigationLink が詰め込まれた状態になる。
        // この状態だと、詳細から戻る時に List が「セル」を再評価する際に複数の
        // NavigationLink が同時にアクティブ状態として復元されてしまい、「戻ると
        // 隣のお題も開く」現象が起きる。ScrollView ならセル概念が無いので回避できる。
        ScrollViewReader { proxy in
            ScrollView {
                Color.clear.frame(height: 0).id(Self.topAnchor)
                if segmentIndex == 0 {
                    // 選んだ並び (既定は締切の近い順) で 20 件ずつ。末尾まで来たら続きを読む。
                    LazyVStack(alignment: .leading, spacing: 0) {
                        let picks = vm.filtered(vm.pickSubjectPolls)
                        if !picks.isEmpty {
                            ImasSectionHeader("担当のお題", count: "\(picks.count)", style: .small)
                                .padding(.horizontal, DS.Space.rowH)
                                .padding(.bottom, DS.Space.header)
                            pollCards(picks)
                                .padding(.bottom, DS.Space.section)
                        }
                        listHeader("開催中のお題")
                        pollCards(currentPolls)
                        if vm.hasMoreActive {
                            ImasInlineLoading()
                                .onAppear { Task { await vm.loadMoreActive() } }
                        }
                    }
                    .padding(.horizontal, DS.sp5)
                    .padding(.vertical, DS.sp3)
                } else {
                    // 終了したお題は締切の月 (日本時間) ごとに区切り、末尾まで来たら 1 か月古い月を読む。
                    // 並び替えは月の中に効く (月の区切りは新しい月からのまま)。
                    LazyVStack(alignment: .leading, spacing: 0) {
                        listHeader("終了したお題")
                        ForEach(vm.pastSections) { section in
                            // カテゴリで絞って空になった月は見出しごと出さない。
                            if vm.categoryFilter == nil || !section.polls.isEmpty {
                                ImasDateHeader(big: section.month.label, imprint: "\(vm.pastCount(section)) 件", isPast: true)
                                pollCards(vm.filtered(section.polls))
                            }
                        }
                        if vm.hasMorePast {
                            ImasInlineLoading()
                                .onAppear { Task { await vm.loadMorePast() } }
                        }
                    }
                    .padding(.horizontal, DS.sp5)
                    .padding(.bottom, DS.sp3)
                }
            }
            .scrollContentBackground(.hidden)
            // 並びを変えたら先頭から読み直すので、見る位置も先頭へ戻す (途中に居残ると何順か分からなくなる)。
            .onChange(of: vm.sort(active: segmentIndex == 0)) { _, _ in
                withAnimation { proxy.scrollTo(Self.topAnchor, anchor: .top) }
            }
        }
    }

    private static let topAnchor = "poll-list-top"

    /// 区画の見出しと、右に種類 (端末で絞る) とカテゴリ (サーバで絞る) の絞り込み。
    private func listHeader(_ title: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            ImasSectionHeader(title, style: .small)
            ImasHeaderFilterMenu(title: vm.filterLabel) {
                Section("種類") {
                    ForEach([nil] + PollTargetType.inCreateOrder.map(Optional.some), id: \.self) { kind in
                        Toggle(kind?.label ?? "すべての種類", isOn: Binding(
                            get: { vm.kindFilter == kind },
                            set: { on in
                                guard on else { return }
                                AppAnalytics.tap("poll_list.kind_filter")
                                Task { await vm.changeKindFilter(kind) }
                            }))
                    }
                }
                let groups = vm.categoryGroups
                Section("カテゴリ") {
                    categoryToggle(nil, label: "すべてのカテゴリ")
                    if groups.count == 1, let group = groups.first {
                        ForEach(group.options, id: \.wire) { categoryToggle($0.wire, label: $0.label) }
                    }
                }
                // 種類を選んでいなければ、アイドル系・曲系の組をその組の種類の名前を見出しにして分ける。
                if groups.count > 1 {
                    ForEach(groups) { group in
                        Section(group.title) {
                            ForEach(group.options, id: \.wire) { categoryToggle($0.wire, label: $0.label) }
                        }
                    }
                }
            }
            .fixedSize()
        }
        .padding(.horizontal, DS.Space.rowH)
        .padding(.bottom, DS.Space.header)
    }

    private func categoryToggle(_ wire: String?, label: String) -> some View {
        Toggle(label, isOn: Binding(
            get: { vm.categoryFilter == wire },
            set: { on in
                guard on else { return }
                AppAnalytics.tap("poll_list.category_filter")
                Task { await vm.changeCategoryFilter(wire) }
            }))
    }

    /// 担当のお題の keys: 担当アイドル (`idol:ID`) とそのユニット (`unit:ID`)。20 個まで。
    @MainActor
    static func pickSubjectKeys() async -> [String] {
        let c = AppContainer.shared
        let idolIds = (try? await c.markReading.markedEntityIds(entity: .idol, kind: .myPick)) ?? []
        var keys = idolIds.map { pollSubjectQueryKey(kind: .idol, id: $0) }
        for id in idolIds where keys.count < 20 {
            for unit in (try? await c.idolReading.idolUnits(idolId: id)) ?? [] {
                let key = pollSubjectQueryKey(kind: .unit, id: unit.id)
                if !keys.contains(key) { keys.append(key) }
            }
        }
        return Array(keys.prefix(20))
    }

    private func pollCards(_ all: [Poll]) -> some View {
        // 自分が通報したお題は出さない (ページ送りの数は変えないので、配列からは外さない)。
        let polls = all.filter { pollListShows(reportedByMe: $0.reportedByMe == true) }
        return ImasCardList {
            ForEach(polls) { poll in
                if poll.id != polls.first?.id {
                    ImasRowDivider(inset: DS.sp5)
                }
                NavigationLink(value: PollRoute.detail(poll.id)) {
                    PollRowView(poll: poll)
                }
                .buttonStyle(.plain)
                // 一覧から直接お題を拡散できるように (詳細を開かずに誘える)。
                .contextMenu {
                    SocialShareMenuItems(
                        payload: .pollInvite(poll: poll, scopeBrandNames: poll.scopeBrandNames(brandsById)),
                        analyticsKey: "poll_list.share"
                    )
                }
            }
        }
    }
}

// MARK: - PollRowView

/// お題の一覧の行。題の上に種類の印字 (主役があれば「SONG · 花海咲季のお題」、文言はコアの `pollRowImprint`)、
/// カテゴリがあれば後ろに名前 (「SONG · 季節・時間」、コアの `pollRowImprintWithCategory`)。
/// 顔は主役 (アイドルの写真か判子・ユニットの顔・曲のジャケ・ライブは記号)、主役が無ければ 1 位、
/// まだ票が無い (伏せたお題も) なら種類の記号。
struct PollRowView: View {
    let poll: Poll
    /// 作成画面の見本で種類が未選択のとき、印字をこの文に差し替え、記号も種類のものを出さない。
    var placeholderImprint: String? = nil

    @State private var subject: PollCandidate?
    @State private var top: PollCandidate?

    @ViewBuilder
    private var scopeBadge: some View {
        if let label = poll.scopeShortLabel, let icon = poll.scopeShortIcon {
            ImasChip(text: label, systemImage: icon)
        }
    }

    private var leading: ImasRowLeading {
        if placeholderImprint != nil {
            return .icon("square.dashed", tone: .themed, seed: "placeholder")
        }
        if let face = subject ?? top {
            if case let .song(song) = face.face {
                return .artwork(title: song.title, imageURL: song.artworkUrl.flatMap(URL.init(string:)))
            }
            return .custom(AnyView(PollCandidateFace(candidate: face, size: DS.Size.Face.row)), width: DS.Size.Face.row)
        }
        return .icon(poll.targetType.systemImage, tone: .themed, seed: poll.targetType.rawValue)
    }

    var body: some View {
        ImasRow(title: poll.title, leading: leading, trailing: .chevron,
                eyebrow: placeholderImprint ?? pollRowImprintWithCategory(
                    rowImprint: pollRowImprint(target: poll.targetType.cardTarget, subjectName: subject?.title),
                    target: poll.targetType.cardTarget, wire: poll.category)) {
            VStack(alignment: .leading, spacing: DS.Space.gapTight) {
                HStack(spacing: DS.Space.gapTight) {
                    // 自分が入れたお題か。先頭に置いて、一覧を流し見しても入れたかどうかが拾えるように。
                    // 票数はサインインして読んだ一覧にだけ入る (匿名は nil = 投票できないので札なし)。
                    if let mine = CommunityVoteLimit.myVoteBadge(myVoteCount: poll.myVoteCount ?? 0, isActive: poll.isActive) {
                        ImasBadge(text: mine, kind: .positive, systemImage: "checkmark")
                    }
                    scopeBadge
                    ImasBadge(text: poll.statusLabel, kind: poll.isActive ? .attention : .neutral)
                    if let totalVotes = poll.totalVotes, totalVotes > 0 {
                        Text("計\(totalVotes)票").imasText(.meta)
                    }
                }
                // 終わったお題は 1 位を名前で出す (殿堂をここにまとめた)。
                if !poll.isActive, let winnerLine {
                    Text(winnerLine).imasText(.meta).lineLimit(1)
                }
            }
        }
        .task(id: poll.id) { await resolve() }
    }

    /// 「1位 ○○ · N票」。1 位の名前が引けるまでは出さない。
    private var winnerLine: String? {
        guard let name = top?.title else { return nil }
        if let votes = poll.topVoteCount { return "1位 \(name) · \(votes)票" }
        return "1位 \(name)"
    }

    private func resolve() async {
        if let s = poll.subject {
            subject = await PollCandidateResolver.resolveSubject(s)
        }
        if let topEntityId = poll.topEntityId {
            top = await PollCandidateResolver.resolve(ids: [topEntityId], target: poll.targetType)[topEntityId]
        }
    }
}

// MARK: - Poll helpers

extension Poll {
    var isActive: Bool {
        status == "active" && endsAt > Date()
    }

    /// 一覧の札 (「残り3日」「本日締切」「終了」、コアの `pollStatusLabel`)。
    var statusLabel: String { statusLabel(now: Date(), precise: false) }

    /// 状態の札。詳細は `precise` で分まで (「残り 5時間12分」)。
    func statusLabel(now: Date, precise: Bool) -> String {
        pollStatusLabel(isActive: isActive, endsAtMs: Self.epochMs(endsAt), nowMs: Self.epochMs(now), precise: precise)
    }

    /// 締切の日付と時刻 (端末の暦、コアの `pollDeadline`)。
    var deadline: PollDeadline {
        pollDeadline(endsAtMs: Self.epochMs(endsAt),
                     tzOffsetSeconds: Int32(TimeZone.current.secondsFromGMT(for: endsAt)))
    }

    private static func epochMs(_ date: Date) -> Int64 { Int64((date.timeIntervalSince1970 * 1000).rounded()) }

    /// 一覧・ヘッダで使う、スコープを一目で示すバッジ用ラベル。 `.all` は nil。
    var scopeShortLabel: String? {
        switch scope {
        case .all:
            return nil
        case .brand:
            let count = scopeBrandIds?.count ?? 0
            return count <= 1 ? "ブランド限定" : "ブランド限定×\(count)"
        case .manual:
            let count = scopeEntityIds?.count ?? 0
            return "指定候補\(count)件"
        }
    }

    /// `scopeShortLabel` と対になる SF Symbol 名。 `.all` は nil。
    var scopeShortIcon: String? {
        switch scope {
        case .all: return nil
        case .brand: return "tag.fill"
        case .manual: return "list.bullet"
        }
    }
}
