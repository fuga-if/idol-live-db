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
/// 開催中は [ランキング / 急上昇 / 新着 / 本日締切] をワンタッチで切り替える。切り替えはスクロールしても上に残る。
/// 終了はタブの下に件数と並び替え (締切日・作成日・票数 × 昇順 / 降順) の行を置く (曲一覧と同じ作法)。
struct PollListView: View {
    @State private var segmentIndex = 0
    @State private var vm: PollListViewModel

    init(voting: any CommunityVoting = AppContainer.shared.communityVoting) {
        _vm = State(initialValue: PollListViewModel(voting: voting))
    }
    @State private var showCreateSheet = false
    /// 開催中の切り替えが上に貼り付くまで流れているか。
    @State private var feedScrolledPast = false
    /// ブランド限定のお題の終了後のシェア文 (「お題「…」の結果が出ました！（シャイニーカラーズ限定）」) に使う。
    @State private var brands: [Brand] = []

    private var currentPolls: [Poll] { vm.polls(active: segmentIndex == 0) }

    var body: some View {
        // 親 (PDeskView) の NavigationStack 内に push される前提。
        // 自前 NavigationStack を持つとネストして、詳細 push 時に空画面がフラッシュするため持たない。
        VStack(spacing: 0) {
                ImasTabs(labels: [String(localized: L10n.Polls.listTabActive), String(localized: L10n.Polls.listTabEnded)], selection: $segmentIndex)
                    .padding(.horizontal, DS.sp5)
                    .padding(.vertical, DS.sp3)

                if vm.isLoading && !vm.hasAny(active: segmentIndex == 0) {
                    ImasLoadingState()
                } else if vm.hasAny(active: segmentIndex == 0) {
                    // 既にデータがあれば、リロードが一時的に失敗してもリストは消さない
                    // (引っ張って更新が通信エラーで全消えになる UX を防ぐ)。
                    if segmentIndex == 1 { pastSortBar }
                    pollList
                } else if let loadError = vm.loadError {
                    Spacer()
                    ImasEmptyState(
                        systemImage: "exclamationmark.triangle",
                        title: String(localized: L10n.Units.detailLoadErrorTitle),
                        message: loadError
                    )
                    Spacer()
                } else {
                    Spacer()
                    ImasEmptyState(
                        systemImage: "chart.bar.doc.horizontal",
                        title: segmentIndex == 0 ? String(localized: L10n.Polls.listEmptyActiveTitle) : String(localized: L10n.Polls.listEmptyEndedTitle),
                        message: segmentIndex == 0 ? String(localized: L10n.Polls.listEmptyActiveMessage) : nil
                    )
                    Spacer()
                }
            }
            .background(DS.bg.ignoresSafeArea())
            .navigationTitle(String(localized: L10n.Nav.destinationPolls))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if AuthService.shared.isAdmin {
                        NavigationLink(value: PollRoute.images) { Image(systemName: "photo") }
                            .accessibilityLabel(String(localized: L10n.Polls.listImages))
                    }
                    if AuthService.shared.isSignedIn {
                        ImasToolbarButton(systemImage: "plus", label: String(localized: L10n.Polls.listCreate)) {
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
                brands = (try? await AppContainer.shared.brandReading.brands()) ?? []
            }
            .onChange(of: segmentIndex) { _, _ in Task { await vm.load(active: segmentIndex == 0) } }
            .refreshable { await vm.load(active: segmentIndex == 0) }
            // 運営でなくなったら、メニューから消える絞り込みを残さない。
            .onChange(of: PollAdmin.isAdmin) { _, isAdmin in if !isAdmin { vm.xPostFilter = .all } }
            .trackScreen("poll_list")
    }

    /// 終了タブの件数 + 並び替え。並びはその場のメニューで切り替える (曲一覧の countSortBar と同じ部品)。
    /// 月ごとに読むので、件数はサーバの総数を出す。取れなかったときは読んだ件数で、
    /// まだ続きがあれば「件以上」にする (読んだ分を総数のように見せない)。
    private var pastSortBar: some View {
        let total = vm.totalCount(active: false)
        return ImasListSummary(
            count: total ?? currentPolls.count,
            unit: total == nil && vm.hasMorePast ? String(localized: L10n.Polls.unitItemsOrMore) : String(localized: L10n.Polls.unitItems),
            sortOptions: PollSortKey.pastOptions,
            sortSelection: Binding(
                get: { vm.pastSort.key },
                set: { key in
                    AppAnalytics.tap("poll_list.sort")
                    Task { await vm.changePastSortKey(key) }
                }
            ),
            sortLabel: { $0.label },
            sortAscending: Binding(
                get: { vm.pastSort.ascending },
                set: { ascending in
                    AppAnalytics.tap("poll_list.sort_direction")
                    Task { await vm.changePastSortAscending(ascending) }
                }
            )
        )
    }

    /// 開催中の切り替え。スクロールしても上に残すので、下の行が透けないよう画面の端まで地の色を敷く。
    private var feedSwitch: some View {
        ImasSegmented(
            options: vm.feedOptions.map(\.feed),
            selection: Binding(
                get: { vm.feed },
                set: { feed in
                    AppAnalytics.tap("poll_list.feed_\(feed.analyticsName)")
                    Task { await vm.changeFeed(feed) }
                }
            ),
            label: { vm.feedLabel($0) }
        )
        .padding(.vertical, DS.sp2)
        .background(DS.bg.padding(.horizontal, -DS.sp5))
    }

    /// 切り替えの下の行: 左に件数、右に種類とカテゴリの絞り込み (4 つの並びすべてに効く)。
    private var activeSummary: some View {
        let count = vm.activeCount()
        return HStack(alignment: .firstTextBaseline) {
            ImasMetric(value: "\(count.count)", unit: count.isPartial ? String(localized: L10n.Polls.unitItemsOrMore) : String(localized: L10n.Polls.unitItems), size: .small)
            Spacer(minLength: DS.Space.gap)
            filterMenu(past: false)
        }
        .padding(.horizontal, DS.Space.rowH)
        .padding(.top, DS.Space.gapTight)
        .padding(.bottom, DS.Space.header)
    }

    /// 開催中の一覧の中身。「本日締切」は今日 (次の朝 4 時まで) のぶんの下に、明日以降を締切の近い順で続ける。
    @ViewBuilder
    private var activeRows: some View {
        let polls = currentPolls
        if polls.isEmpty {
            if !vm.hasMoreActive {
                ImasEmptyState(systemImage: "chart.bar.doc.horizontal", title: String(localized: L10n.Polls.listEmptyActiveTitle))
            }
        } else if vm.shownFeed == .endingToday {
            let split = vm.splitByToday(polls)
            if split.today.isEmpty {
                ImasNote(String(localized: L10n.Polls.listEmptyToday))
                    .padding(.horizontal, DS.Space.rowH)
            } else {
                pollCards(split.today, feed: .endingToday)
            }
            if !split.later.isEmpty {
                ImasSectionHeader(String(localized: L10n.Polls.listLater), style: .small)
                    .padding(.horizontal, DS.Space.rowH)
                    .padding(.top, DS.Space.section)
                    .padding(.bottom, DS.Space.header)
                pollCards(split.later, feed: .endingToday)
            }
        } else {
            pollCards(polls, feed: vm.shownFeed)
        }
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
                    // 選んだ並びで 20 件ずつ。末尾まで来たら続きを読む。
                    LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
                        let picks = vm.filtered(vm.pickSubjectPolls)
                        if !picks.isEmpty {
                            ImasSectionHeader(String(localized: L10n.Polls.listMyPick), count: "\(picks.count)", style: .small)
                                .padding(.horizontal, DS.Space.rowH)
                                .padding(.top, DS.sp3)
                                .padding(.bottom, DS.Space.header)
                            pollCards(picks)
                                .padding(.bottom, DS.Space.section)
                        }
                        // 切り替えの直前の印 (切り替えは上に貼り付くので、流れたかはこの印で見る)。
                        Color.clear.frame(height: 0)
                            .id(Self.feedAnchor)
                            .imasTracksScrolledPast(in: Self.scrollSpace, $feedScrolledPast)
                        Section {
                            activeSummary
                            activeRows
                            if vm.hasMoreActive {
                                // 種類で絞って 1 件も増えなかったときも続けて読むよう、読むたびに出し直す。
                                ImasInlineLoading()
                                    .id(vm.activePolls.count)
                                    .onAppear { Task { await vm.loadMoreActive() } }
                            }
                        } header: {
                            feedSwitch
                        }
                    }
                    .padding(.horizontal, DS.sp5)
                    .padding(.bottom, DS.sp3)
                } else {
                    // 終了したお題は締切の月 (日本時間) ごとに区切り、末尾まで来たら 1 か月古い月を読む。
                    // 並び替えは月の中に効く (月の区切りは新しい月からのまま)。
                    LazyVStack(alignment: .leading, spacing: 0) {
                        listHeader(String(localized: L10n.Polls.listEnded))
                        let sections = vm.visiblePastSections
                        ForEach(sections) { section in
                            ImasDateHeader(big: section.month.label, imprint: monthCountLabel(section), isPast: true)
                            pollCards(vm.visiblePolls(section))
                        }
                        if sections.isEmpty, !vm.hasMorePast {
                            ImasEmptyState(systemImage: "chart.bar.doc.horizontal", title: String(localized: L10n.Polls.listEmptyEndedTitle))
                        }
                        if vm.hasMorePast, let loadError = vm.loadError {
                            // 短い一覧では印が出直さないので、読めなかったら押して読み直せるようにする。
                            ImasEmptyState(systemImage: "exclamationmark.triangle", title: loadError,
                                           actionTitle: String(localized: L10n.Common.actionRetry), action: { vm.retryPast() })
                        } else if vm.hasMorePast {
                            // 絞り込みで 1 件も増えなかったときも続けて読むよう、読むたびに出し直す。
                            ImasInlineLoading()
                                .id(vm.pastProgress)
                                .onAppear { Task { await vm.loadMorePast() } }
                        }
                    }
                    .padding(.horizontal, DS.sp5)
                    .padding(.bottom, DS.sp3)
                }
            }
            .scrollContentBackground(.hidden)
            .coordinateSpace(name: Self.scrollSpace)
            // 並びを変えたら先頭から読み直すので、見る位置も一覧の頭へ戻す (途中に居残ると何順か分からなくなる)。
            // 開催中は、切り替えが上に貼り付くまで流していたときだけ、切り替えの下から見せる。
            .onChange(of: vm.shownFeed) { _, _ in
                if feedScrolledPast { proxy.scrollTo(Self.feedAnchor, anchor: .top) }
            }
            .onChange(of: vm.pastSort) { _, _ in
                withAnimation { proxy.scrollTo(Self.topAnchor, anchor: .top) }
            }
        }
    }

    private static let topAnchor = "poll-list-top"
    private static let feedAnchor = "poll-list-feed"
    private static let scrollSpace = "poll-list-scroll"

    /// 終了タブの見出しと絞り込み。
    private func listHeader(_ title: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            ImasSectionHeader(title, style: .small)
            filterMenu(past: true)
        }
        .padding(.horizontal, DS.Space.rowH)
        .padding(.bottom, DS.Space.header)
    }

    /// 月の見出しの件数 (「42 件」「42 件以上」)。
    private func monthCountLabel(_ section: PollMonthSection) -> String {
        let count = vm.pastCount(section)
        return String(localized: count.isPartial ? L10n.Polls.listMonthCountOrMore(count: count.count) : L10n.Polls.listMonthCount(count: count.count))
    }

    /// 種類 (端末で絞る) とカテゴリ (サーバで絞る) の絞り込み。終了では運営にだけ、結果を X に投稿したかも選べる。
    private func filterMenu(past: Bool) -> some View {
        ImasHeaderFilterMenu(title: past ? vm.pastFilterLabel : vm.filterLabel) {
            if past, PollAdmin.isAdmin {
                Section(String(localized: L10n.Polls.listXPost)) {
                    ForEach(PollXPostFilter.allCases, id: \.self) { filter in
                        Toggle(filter.label, isOn: Binding(
                            get: { vm.xPostFilter == filter },
                            set: { on in
                                guard on else { return }
                                AppAnalytics.tap("poll_list.x_post_filter")
                                vm.xPostFilter = filter
                            }))
                    }
                }
            }
            Section(String(localized: L10n.Polls.listKind)) {
                ForEach([nil] + PollTargetType.inCreateOrder.map(Optional.some), id: \.self) { kind in
                    Toggle(kind?.label ?? String(localized: L10n.Polls.listKindAll), isOn: Binding(
                        get: { vm.kindFilter == kind },
                        set: { on in
                            guard on else { return }
                            AppAnalytics.tap("poll_list.kind_filter")
                            Task { await vm.changeKindFilter(kind) }
                        }))
                }
            }
            let groups = vm.categoryGroups
            Section(String(localized: L10n.Polls.category)) {
                categoryToggle(nil, label: String(localized: L10n.Polls.listCategoryAll))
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

    /// - Parameter feed: 開催中の切り替えの並び。行に添える言葉 (「2日で14人」など) と順位が変わる。
    private func pollCards(_ all: [Poll], feed: PollFeed? = nil) -> some View {
        // 自分が通報したお題は出さない (ページ送りの数は変えないので、配列からは外さない)。
        let polls = all.filter { pollListShows(reportedByMe: $0.reportedByMe == true) }
        let ranks = feed == nil ? [:] : vm.ranks(of: polls)
        return ImasCardList {
            ForEach(polls) { poll in
                if poll.id != polls.first?.id {
                    ImasRowDivider(inset: DS.sp5)
                }
                NavigationLink(value: PollRoute.detail(poll.id)) {
                    PollRowView(poll: poll, feed: feed, rank: ranks[poll.id])
                }
                .buttonStyle(.plain)
                // 一覧から直接お題を拡散できるように (詳細を開かずに誘える)。
                .contextMenu {
                    SocialShareMenuItems(
                        payload: .pollInvite(poll: poll, scopeNote: poll.scopeNote(brands)),
                        analyticsKey: "poll_list.share",
                        imageURL: SharePayload.pollImageURL(pollId: poll.id)
                    )
                }
            }
        }
    }
}

/// 結果を X に投稿したかの印 (付け外し・絞り込み) を出すか。運営だけ。
@MainActor
enum PollAdmin {
    static var isAdmin: Bool {
        #if DEBUG
        if PollPreviewHarness.forcesAdmin { return true }
        #endif
        return AuthService.shared.isAdmin
    }
}

// MARK: - PollRowView

/// お題の一覧の行。題の上に種類の印字 (主役があれば「SONG · 花海咲季のお題」、文言はコアの `pollRowImprint`)、
/// カテゴリがあれば後ろに名前 (「SONG · 季節・時間」、コアの `pollRowImprintWithCategory`)。
/// 顔は主役 (アイドルの写真か判子・ユニットの顔・曲のジャケ・ライブは記号)、主役が無ければ 1 位、
/// まだ票が無いなら種類の記号。締切まで順位を伏せるお題は 1 位の代わりに、投票する前は選べる候補を 3 つ重ね、
/// 投票した後は自分が最初に入れた候補を出す (どちらも順位の手がかりにならない)。
struct PollRowView: View {
    let poll: Poll
    /// 開催中の一覧の並び。急上昇は「2日で14人」、新着は「7時間前」、本日締切は締切の時刻を添える。
    var feed: PollFeed? = nil
    /// ランキングの順位。
    var rank: Int? = nil
    /// 作成画面の見本で種類が未選択のとき、印字をこの文に差し替え、記号も種類のものを出さない。
    var placeholderImprint: String? = nil

    @State private var subject: PollCandidate?
    @State private var top: PollCandidate?
    /// 順位を伏せたお題で、自分が最初に入れた候補。
    @State private var mine: PollCandidate?
    /// 順位を伏せたお題の、選べる候補 3 つ。
    @State private var choices: [PollCandidate] = []
    @State private var didResolve = false

    /// 順位を伏せている最中か。
    private var hidesRanking: Bool { poll.hideInterim == true && poll.isActive }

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
        if let face = subject ?? (hidesRanking ? mine : top) {
            if case let .song(song) = face.face {
                return .artwork(title: song.title, imageURL: song.artworkUrl.flatMap(URL.init(string:)))
            }
            // バナーを取り込んであるライブは、ほかの行の絵と同じ高さでバナーを出す (順位を伏せたお題の重ねた絵は記号のまま)。
            if case let .event(event, _) = face.face, let banner = EventBannerService.shared.bannerURL(for: event.id) {
                let width = ImasEventBannerSlot.width(forHeight: DS.Size.Face.row)
                return .custom(AnyView(ImasEventBanner(url: banner, maxPointSize: width * 2, cornerRadius: 5).frame(width: width)),
                               width: width)
            }
            return .custom(AnyView(PollCandidateFace(candidate: face, size: DS.Size.Face.row)), width: DS.Size.Face.row)
        }
        if hidesRanking, !choices.isEmpty {
            return .custom(AnyView(PollChoiceFaces(candidates: choices)), width: DS.Size.Face.stack)
        }
        if hidesRanking, !didResolve {
            // 引けるまでは絵の幅だけ空けておく (記号から絵に替わると題の頭が動く)。
            return .custom(AnyView(Color.clear.frame(height: DS.Size.Face.stack)), width: DS.Size.Face.stack)
        }
        return .icon(poll.targetType.systemImage, tone: .themed, seed: poll.targetType.rawValue)
    }

    var body: some View {
        ImasRow(title: poll.title, leading: leading, rank: rank, trailing: .chevron,
                eyebrow: placeholderImprint ?? pollRowImprintWithCategory(
                    rowImprint: pollRowImprint(target: poll.targetType.cardTarget, subjectName: subject?.title),
                    target: poll.targetType.cardTarget, wire: poll.category)) {
            VStack(alignment: .leading, spacing: DS.Space.gapTight) {
                // 札と言葉が増える並びでも切れないよう、入りきらないぶんは次の行へ送る。
                FlowLayout(spacing: DS.Space.gapTight, centersLines: true) {
                    // 自分が入れたお題か。先頭に置いて、一覧を流し見しても入れたかどうかが拾えるように。
                    // 票数はサインインして読んだ一覧にだけ入る (匿名は nil = 投票できないので札なし)。
                    if let mine = CommunityVoteLimit.myVoteBadge(myVoteCount: poll.myVoteCount ?? 0, isActive: poll.isActive) {
                        ImasBadge(text: mine, kind: .positive, systemImage: "checkmark")
                    }
                    // 結果を公式の X に投稿したお題か (運営にだけ日時が返る)。
                    if !poll.isActive, let postedAt = poll.xPostedAt {
                        ImasBadge(text: pollXPostedBadge(postedAtMs: Poll.epochMs(postedAt)), kind: .planned)
                    }
                    scopeBadge
                    ImasBadge(text: deadlineLabel, kind: poll.isActive ? .attention : .neutral)
                    if let totalVotes = poll.totalVotes, totalVotes > 0 {
                        Text(String(localized: L10n.Polls.listTotalVotes(count: totalVotes))).imasText(.meta)
                    }
                    if let feedLabel { Text(feedLabel).fontWeight(feed == .hot ? .semibold : nil).imasText(.meta, color: feed == .hot ? DS.ink2 : DS.ink3) }
                }
                // 終わったお題は 1 位を名前で出す (殿堂をここにまとめた)。
                if !poll.isActive, let winnerLine {
                    Text(winnerLine).imasText(.meta).lineLimit(1)
                }
            }
        }
        .task(id: faceKey) { await resolve() }
    }

    /// 顔を引き直す条件。投票して戻ったとき・1 位が替わったときに絵も替わるように。
    private var faceKey: [String] {
        [poll.id, poll.targetType.rawValue, poll.topEntityId ?? "", poll.myFirstEntityId ?? "",
         hidesRanking ? "hidden" : "", poll.scope.rawValue]
            + (poll.scopeBrandIds ?? []).sorted() + (poll.scopeEntityIds ?? [])
    }

    /// 締切の札。「本日締切」の並びでは時刻まで (「14:40 締切」「明日 14:40 締切」)。
    private var deadlineLabel: String {
        guard feed == .endingToday, poll.isActive else { return poll.statusLabel }
        return pollDeadlineBadge(endsAtMs: poll.endsAtMs, nowMs: Poll.epochMs(Date()))
    }

    /// 並びの理由になる言葉。急上昇は伸び、新着は作った時刻。
    private var feedLabel: String? {
        switch feed {
        case .hot: return pollRecentVotersLabel(recentVoters: poll.recentVoters.map { UInt32(clamping: $0) })
        case .new: return relativeTime(epochMs: Poll.epochMs(poll.createdAt), nowMs: Poll.epochMs(Date()))
        default: return nil
        }
    }

    /// 「1位 ○○ · N票」。1 位の名前が引けるまでは出さない。
    private var winnerLine: String? {
        guard let name = top?.title else { return nil }
        if let votes = poll.topVoteCount { return String(localized: L10n.Polls.listWinnerVotes(name: name, votes: votes)) }
        return String(localized: L10n.Polls.listWinner(name: name))
    }

    private func resolve() async {
        defer { didResolve = true }
        if let s = poll.subject {
            subject = await PollCandidateResolver.resolveSubject(s)
        }
        if let topEntityId = poll.topEntityId {
            top = await PollCandidateResolver.resolve(ids: [topEntityId], target: poll.targetType)[topEntityId]
        }
        guard hidesRanking, subject == nil else { return }
        if let id = poll.myFirstEntityId {
            mine = await PollCandidateResolver.resolve(ids: [id], target: poll.targetType)[id]
        } else {
            mine = nil
        }
        // 自分の票の絵を出せるなら候補の 3 つは要らない。
        choices = mine == nil ? await PollCandidateResolver.choiceFaces(for: poll) : []
    }
}

private extension PollFeed {
    var analyticsName: String {
        switch self {
        case .ranking: return "ranking"
        case .hot: return "hot"
        case .new: return "new"
        case .endingToday: return "ending_today"
        }
    }
}

// MARK: - Poll helpers

extension Poll {
    var isActive: Bool {
        status == "active" && endsAt > Date()
    }

    /// 一覧の札 (「残り3日」「明日締切」「本日締切」「終了」。朝 4 時の区切りで決める。コアの `pollStatusLabel`)。
    var statusLabel: String { statusLabel(now: Date(), precise: false) }

    /// 状態の札。詳細は `precise` で分まで (「残り 5時間12分」)。
    func statusLabel(now: Date, precise: Bool) -> String {
        pollStatusLabel(isActive: isActive, endsAtMs: endsAtMs, nowMs: Self.epochMs(now), precise: precise)
    }

    /// 締切の日付と時刻 (端末の暦、コアの `pollDeadline`)。
    var deadline: PollDeadline {
        pollDeadline(endsAtMs: endsAtMs,
                     tzOffsetSeconds: Int32(TimeZone.current.secondsFromGMT(for: endsAt)))
    }

    var endsAtMs: Int64 { Self.epochMs(endsAt) }

    static func epochMs(_ date: Date) -> Int64 { Int64((date.timeIntervalSince1970 * 1000).rounded()) }

    /// 一覧・ヘッダで使う、スコープを一目で示すバッジ用ラベル。 `.all` は nil。
    var scopeShortLabel: String? {
        switch scope {
        case .all:
            return nil
        case .brand:
            let count = scopeBrandIds?.count ?? 0
            return count <= 1 ? String(localized: L10n.Polls.scopeBrand) : String(localized: L10n.Polls.scopeBrands(count: count))
        case .manual:
            let count = scopeEntityIds?.count ?? 0
            return String(localized: L10n.Polls.scopeManual(count: count))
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
