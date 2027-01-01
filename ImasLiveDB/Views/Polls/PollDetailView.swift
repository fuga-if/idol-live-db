import SwiftUI

/// お題詳細・ランキング・投票。
///
/// 上から: 主役の名札 → 題・説明・札 → (締切後) 掲示板と表彰台 → 切り口のタブ → ランキング (候補) → 自分の投票のシェア。
/// 開催中は下に投票券の帯を固定する (残りの票・「候補を足す」)。行は右に引いて投票 / 取消 (行の投票ボタンも残す)。
/// 順位を伏せたお題は見出しが「候補」になり、票数と順位を出さない (並びはサーバが返す entity_id の順)。
/// 投票したら見えるお題は、1 票入れると頭に戻って「あなたの投票」(自分の票の順位と票数) とランキングを出し、
/// 全部取り消すと伏せた形に戻る。
/// 投票の行は `.imasSwipe` を使うため、本体は `List`。
struct PollDetailView: View {
    @Environment(AppDatabase.self) private var database
    @Environment(\.dismiss) private var dismiss
    @State private var vm: PollDetailViewModel
    /// ひとこと (公開コメント) の区画。
    @State private var comments: PollCommentsViewModel
    /// 「すべて見る」の一覧へ。
    @State private var showsAllComments = false
    /// 「ほか2件」で開く、投票先で絞ったコメントの一覧。
    @State private var commentFilter: PollCommentFilter?
    @State private var showLogin = false
    /// 削除ボタンタップ→即実行を防ぐ確認ダイアログの表示状態。
    @State private var showDeleteConfirm = false
    /// 未ログイン時のログイン誘導シートを初回表示でのみ出すためのガード
    /// (pull-to-refresh のたびに再ポップしないように)。
    @State private var didPromptLogin = false
    /// ランキングの候補・主役をタップで開く詳細シート。
    @State private var sheetDestination: DetailDestination?
    /// 結果の画像をシェアするシート。
    @State private var showResultShare = false
    /// 票の無い・伏せたお題のシェアで、お題の共有画像を読んでいる間。
    @State private var isPreparingInviteShare = false
    @State private var showVoteShare = false
    /// 「候補を足す」で開く選ぶ画面。
    @State private var picker: PollPickerKind?
    /// 披露の 2 段目 (曲を選んだあとに開く披露の一覧)。
    @State private var performanceSong: Song?
    @State private var pendingPerformanceSong: Song?
    /// 選ぶ画面で決めた投票。選ぶ画面が閉じきってから (属性のシートと重ならないよう) `guarded` で送る。
    @State private var pickedVote: (() -> Void)?
    /// はじめての投票で 1 度だけ聞くシート。閉じたら `pendingVote` を続ける。
    @State private var showsVotePrompt = false
    @State private var pendingVote: (() -> Void)?
    /// 切り口のタブ (0 = 全体)。
    @State private var resultTab = 0

    // 候補の名前と顔 (master 参照なので View 側)。
    @State private var candidates: [String: PollCandidate] = [:]
    @State private var subject: PollCandidate?
    @State private var allIdols: [Idol] = []
    @State private var allUnits: [Unit] = []
    @State private var brands: [Brand] = []

    init(pollId: String, voting: any CommunityVoting = AppContainer.shared.communityVoting,
         commenting: any PollCommenting = AppContainer.shared.pollCommenting) {
        _vm = State(initialValue: PollDetailViewModel(pollId: pollId, voting: voting))
        _comments = State(initialValue: PollCommentsViewModel(pollId: pollId, api: commenting))
    }

    /// 投票できる人か (ログイン済み)。見た目確認のハーネスはログインした体で撮る (DEBUG のみ)。
    private var isSignedIn: Bool {
        #if DEBUG
        if PollPreviewHarness.envMode != nil { return true }
        #endif
        return AuthService.shared.isSignedIn
    }

    private var poll: Poll? { vm.poll }
    private var brandsById: [String: Brand] { Dictionary(brands.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a }) }

    var body: some View {
        Group {
            if vm.isLoading && vm.detail == nil {
                ImasLoadingState()
            } else if let detail = vm.detail {
                contentView(detail: detail)
            } else {
                ImasEmptyState(systemImage: "exclamationmark.triangle", title: String(localized: L10n.Units.detailLoadErrorTitle))
            }
        }
        .background(DS.bg.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) { voteTray }
        .navigationTitle(poll?.title ?? String(localized: L10n.Polls.detailTitle))
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await loadDetail()
            #if DEBUG
            await PollPreviewHarness.autoPick(open: { picker = $0 }, pick: { addCandidate($0) }, close: { picker = nil },
                                              target: vm.poll?.targetType)
            await PollPreviewHarness.autoComments(comments, openList: { showsAllComments = true })
            await PollPreviewHarness.autoRate(vm)
            await PollPreviewHarness.autoShare(open: { showResultShare = true })
            #endif
        }
        .trackScreen("poll_detail")
        .sheet(isPresented: $showLogin) {
            // ログイン完了で再ロード → myVoteCount 反映 + 投票可能に。
            LoginToEditSheet(onSignedIn: { Task { await loadDetail() } })
        }
        .sheet(isPresented: $showResultShare) {
            if let detail = vm.detail {
                PollShareSheet(poll: detail.poll, entries: detail.entries,
                               entryBrands: detail.entries.compactMap { e in
                                   candidates[e.entityId]?.brandId.map { PollEntryBrand(entityId: e.entityId, brandId: $0) }
                               },
                               brands: brands,
                               loadComment: { [comments] in await comments.shareComment() },
                               // 投稿したかを付けるのは運営だけ、終わったお題だけ。
                               setXPosted: PollAdmin.isAdmin && !detail.poll.isActive ? { [vm] in await vm.setXPosted($0) } : nil)
            }
        }
        .sheet(isPresented: $showVoteShare) {
            if let detail = vm.detail, let payload = myVotePayload(poll: detail.poll) {
                PollVoteShareSheet(poll: detail.poll, entries: detail.entries, shareText: sharePayloadPlainText(payload: payload))
            }
        }
        .sheet(item: $sheetDestination) { dest in
            DetailSheetView(destination: dest)
                .environment(database)
        }
        .sheet(item: $picker, onDismiss: {
            // 曲を選んだら 2 段目 (その曲の披露) を開く。
            if let song = pendingPerformanceSong {
                pendingPerformanceSong = nil
                performanceSong = song
            } else {
                flushPickedVote()
            }
        }) { kind in
            pickerSheet(kind)
        }
        .sheet(item: $performanceSong, onDismiss: { flushPickedVote() }) { song in
            PollPerformancePickerView(song: song) { key in addCandidate(key) }
        }
        .sheet(isPresented: $showsVotePrompt, onDismiss: {
            let next = pendingVote
            pendingVote = nil
            next?()
        }) {
            VoterAttributesPromptSheet {}
        }
        .toolbar {
            if let poll {
                ToolbarItem(placement: .topBarTrailing) {
                    // シェアは 1 つの入口。票が見えるお題は画像 (全体 + ブランド別) を選ぶシート、
                    // 票が無い・伏せているお題は本文だけを OS の共有シートへ
                    // (投票した人にだけ見えるお題も、画像にすると誰にでも見えるので締切まで本文だけ)。
                    if vm.detail?.entries.isEmpty == false, !vm.isInterimSecret {
                        Button {
                            AppAnalytics.tap("poll_detail.share")
                            showResultShare = true
                        } label: {
                            Image(systemName: "square.and.arrow.up")
                        }
                        .accessibilityLabel(String(localized: L10n.Polls.share))
                    } else if isPreparingInviteShare {
                        // お題の共有画像 (サーバが描く縦長) を読んでいる間。
                        ImasInlineSpinner()
                            .accessibilityLabel(String(localized: L10n.Polls.resultSharePreparing))
                    } else {
                        Button {
                            AppAnalytics.tap("poll_detail.share_invite")
                            isPreparingInviteShare = true
                            let text = sharePayloadPlainText(payload: .pollInvite(poll: poll, scopeNote: poll.scopeNote(brands)))
                            let imageURL = SharePayload.pollImageURL(pollId: poll.id)
                            Task {
                                await RemoteImageShare.present(imageURL: imageURL, text: text)
                                isPreparingInviteShare = false
                            }
                        } label: {
                            Image(systemName: "square.and.arrow.up")
                        }
                        .accessibilityLabel(String(localized: L10n.Polls.share))
                    }
                }
            }
            if let poll, canDelete(poll: poll) {
                ToolbarItem(placement: .topBarTrailing) {
                    deleteButton(poll: poll)
                }
            }
        }
        .imasErrorAlert(String(localized: L10n.Polls.errorFailed), message: Binding(
            get: { vm.moderationErrorMessage },
            set: { vm.moderationErrorMessage = $0 }
        ))
        .pollCommentActions(vm: comments, entity: commentEntity, signedIn: isSignedIn)
        // 一覧で書いた・消した・隠したものを、詳細の区画にも出す (一覧は別に読んでいる)。
        .onChange(of: showsAllComments) { _, showing in
            if !showing { Task { await reloadComments() } }
        }
        .onChange(of: commentFilter) { _, filter in
            if filter == nil { Task { await reloadComments() } }
        }
        .navigationDestination(isPresented: $showsAllComments) {
            PollCommentsListView(pollId: vm.pollId, signedIn: isSignedIn, votedNames: commentVotedNames,
                                 entity: commentEntity, onSignIn: { showLogin = true }, api: comments.api)
        }
        .navigationDestination(item: $commentFilter) { filter in
            PollCommentsListView(pollId: vm.pollId, signedIn: isSignedIn, votedNames: commentVotedNames,
                                 entity: commentEntity, entityId: filter.entityId, entityName: filter.name,
                                 onSignIn: { showLogin = true }, api: comments.api)
        }
        .task { await comments.loadTop() }
        // 投票・取消で書けるか (投票先) が変わるので、自分の分を読み直す。
        .onChange(of: vm.detail?.myVoteCount) { _, _ in
            Task { await comments.load(signedIn: isSignedIn) }
        }
        // 候補が変わるたびに名前と顔を引き直す (投票で増えた候補も)。
        .task(id: candidateKey) { await resolveCandidates() }
        .task(id: vm.segmentsJSON == nil) { resultTab = min(resultTab, max(0, resultTabs.count - 1)) }
        .imasErrorAlert(String(localized: L10n.Common.errorTitle), message: Binding(
            get: { vm.deleteErrorMessage },
            set: { vm.deleteErrorMessage = $0 }
        ))
        .confirmationDialog(
            String(localized: L10n.Polls.deleteConfirm),
            isPresented: $showDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button(String(localized: L10n.Polls.deleteAction), role: .destructive) { performDelete() }
            Button(String(localized: L10n.Common.actionCancel), role: .cancel) {}
        } message: {
            Text(String(localized: L10n.Polls.deleteMessage))
        }
    }

    // MARK: - Content

    private func contentView(detail: PollDetail) -> some View {
        ScrollViewReader { proxy in
            List {
                if let notice = moderation?.notice {
                    moderationNotice(notice)
                        .pollBlockRow()
                }
                pollHeader(poll: detail.poll)
                    .pollBlockRow()
                    .id(Self.topId)
                if !detail.poll.isActive, !detail.entries.isEmpty {
                    resultBoard(detail: detail)
                        .pollBlockRow()
                    // 表彰台は横並びで行の下に置けないので、すぐ下に 1〜3 位のコメントを順に並べる。
                    podiumComments(detail: detail)
                }
                let standings = vm.myStandings
                if !standings.isEmpty {
                    myStandingsBlock(standings, poll: detail.poll)
                        .pollBlockRow()
                }
                if resultTabs.count > 1 {
                    VStack(alignment: .leading, spacing: DS.Space.gap) {
                        ImasTabs(labels: resultTabs.map(\.label), selection: $resultTab)
                        if resultTab > 0, let note = segmentView?.unansweredNote, case .segment = resultTabs[safe: resultTab] {
                            ImasNote(note)
                        }
                    }
                    .pollBlockRow()
                }
                switch resultTabs[safe: resultTab] ?? .overall {
                case .overall:
                    rankingSection(detail: detail)
                case let .segment(tab):
                    segmentSection(tab)
                case .brand:
                    brandSection(detail: detail)
                }
                if !isSignedIn {
                    ImasSignInPrompt(message: String(localized: L10n.Polls.detailSignIn))
                        .pollBlockRow()
                }
                // 自分の投票のシェアは締切後も残す (結果が出てからの方が話題になる)。
                // 頭に「あなたの投票」を出しているときは、シェアもそちらに付いている。
                if standings.isEmpty {
                    myVoteShareBar(poll: detail.poll)
                        .pollBlockRow()
                }
                // コメントを行の下に置けているときは、下の区画は出さない。
                // 順位を伏せるお題の開催中だけ、ほかの人のコメントを締切までここにまとめる。
                if comments.inline(signedIn: isSignedIn)?.enabled != true {
                    PollCommentsSection(vm: comments, signedIn: isSignedIn,
                                        votedNames: commentVotedNames, entity: commentEntity,
                                        minesUnderRow: comments.top != nil,
                                        onSignIn: { showLogin = true }, onSeeAll: { showsAllComments = true })
                }
            }
            .imasList()
            .refreshable {
                async let detail: Void = loadDetail()
                async let comment: Void = reloadComments()
                _ = await (detail, comment)
            }
            // 投票した直後に、入れた行の真下に欄を開く (投票の取消で外す)。
            .onChange(of: votedEntityIdsIfLoaded) { old, new in
                guard let old, let new else { return }
                if let id = comments.inlineComposeEntityId, !new.contains(id) { comments.dropInlineCompose() }
                guard let added = new.last(where: { !old.contains($0) }) else { return }
                // 投票したら見えるお題は順位を見せるのが先。欄は 1 行の入口のまま置き、キーボードを出さない。
                guard !vm.revealsOnVote else { return }
                comments.openInlineCompose(entityId: added)
                guard comments.isInlineComposeOpen else { return }
                Task {
                    // 行が描かれてからスクロールする (候補を足して入れたときは行が画面の外にある)。
                    await Task.yield()
                    withAnimation { proxy.scrollTo(PollInlineCompose.scrollId) }
                }
            }
            // 票を入れて順位が見えたら、頭の「あなたの投票」まで戻す。
            .onChange(of: vm.isVotesHidden) { wasHidden, isHidden in
                guard wasHidden, !isHidden, !vm.myStandings.isEmpty else { return }
                Task {
                    await Task.yield()
                    withAnimation { proxy.scrollTo(Self.topId, anchor: .top) }
                }
            }
        }
    }

    private static let topId = "poll-detail-top"

    /// 読めたあとの自分の投票先 (読む前は nil。読んだときの変化を投票と取り違えないため)。
    private var votedEntityIdsIfLoaded: [String]? {
        vm.detail.map { $0.entries.filter(\.hasUserVoted).map(\.entityId) }
    }

    /// 行の真下に欄 (または縮んだ入口) を置く投票先。投票した直後はその行、
    /// あとから開いたときは自分の投票先の先頭の行。もう書いた・書けない人には出さない。
    private var inlineComposeTarget: String? {
        guard let detail = vm.detail, detail.poll.isActive, isSignedIn, comments.top != nil,
              comments.canComposeInline else { return nil }
        let voted = myVotedEntityIds
        if let id = comments.inlineComposeEntityId, voted.contains(id) { return id }
        return voted.first
    }

    // MARK: - Header

    private func pollHeader(poll: Poll) -> some View {
        VStack(alignment: .leading, spacing: DS.sp3) {
            if let subject {
                ImasSubjectPlate(imprint: String(localized: L10n.Polls.detailSubject(kind: subjectImprint(poll))), name: subject.title,
                                 action: subject.destination.map { dest in { openSubject(dest) } }) {
                    PollCandidateFace(candidate: subject, size: DS.Size.Face.row)
                }
            }

            // カテゴリの印字 (「SONG · 季節・時間」、一覧の行と同じコアの言葉)。未分類のお題には出さない。
            if poll.categoryOption != nil {
                Text(pollRowImprintWithCategory(rowImprint: poll.targetType.meta.imprint,
                                                target: poll.targetType.cardTarget, wire: poll.category))
                    .imasText(.imprint, color: DS.ink3)
            }

            Text(poll.title).imasText(.sectionTitle)

            if let desc = poll.description, !desc.isEmpty {
                Text(desc).imasText(.body, color: DS.ink2)
            }

            // 幅の狭い iPhone や大きな文字では、3 つの札が 1 行に収まらないので折り返す。
            FlowLayout(spacing: DS.sp2) {
                ImasChip(text: poll.targetType.label)
                // 開催中は分まで数える (1 分ごとに書き換える)。
                TimelineView(.everyMinute) { context in
                    ImasChip(text: poll.statusLabel(now: context.date, precise: true))
                }
                if let notice = vm.interimNotice {
                    ImasChip(text: notice.chip, systemImage: notice.isHidden ? "eye.slash" : "eye")
                }
            }

            scopeChips(poll: poll)

            if let moderation, moderation.showsRating || moderation.adminTally != nil {
                ratingRow(moderation)
            }
        }
    }

    private func subjectImprint(_ poll: Poll) -> String {
        guard let kind = poll.subject?.kind else { return "" }
        return kind.candidateTarget.meta.imprint
    }

    private func openSubject(_ dest: DetailDestination) {
        AppAnalytics.tap("poll_detail.open_subject")
        sheetDestination = dest
    }

    /// 候補スコープを表す小さなチップ列 (all は何も出さない)。
    @ViewBuilder
    private func scopeChips(poll: Poll) -> some View {
        switch poll.scope {
        case .all:
            EmptyView()
        case .brand:
            let ids = poll.scopeBrandIds ?? []
            if !ids.isEmpty {
                HStack(spacing: DS.sp2) {
                    Image(systemName: "tag.fill")
                        .font(.imasCaption)
                        .foregroundStyle(DS.ink3)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: DS.sp2) {
                            ForEach(ids, id: \.self) { id in
                                if let brand = brandsById[id] {
                                    ImasChip(text: brand.shortName, seed: brand.color)
                                } else {
                                    ImasChip(text: id)
                                }
                            }
                        }
                    }
                }
                .padding(.top, DS.sp1)
            }
        case .manual:
            let count = poll.scopeEntityIds?.count ?? 0
            HStack(spacing: DS.sp2) {
                Image(systemName: "list.bullet")
                    .font(.imasCaption)
                    .foregroundStyle(DS.ink3)
                ImasChip(text: String(localized: L10n.Polls.detailScopeManual(count: count)))
            }
            .padding(.top, DS.sp1)
        }
    }

    // MARK: - 掲示板と表彰台 (締切後)

    private func resultBoard(detail: PollDetail) -> some View {
        let meta = detail.poll.targetType.meta
        let deadline = detail.poll.deadline
        // 候補の数・属性を答えた人の割合は出さない (結果を見る人には要らない数)。
        var cells = [
            ImasBoard.Cell(value: (detail.poll.totalVotes ?? detail.entries.reduce(0) { $0 + $1.voteCount }).formatted(),
                           unit: String(localized: L10n.Polls.unitVotes), label: String(localized: L10n.Polls.voteNoun)),
        ]
        if let voters = segmentView?.totalVoters, voters > 0 {
            cells.append(ImasBoard.Cell(value: voters.formatted(), unit: String(localized: L10n.Polls.unitPeople), label: String(localized: L10n.Polls.detailVoters)))
        }
        cells.append(ImasBoard.Cell(value: deadline.date, unit: deadline.time, label: String(localized: L10n.Polls.detailDeadline)))
        let ranks = pollCompetitionRanks(votes: detail.entries.map { UInt32(clamping: $0.voteCount) })
        let podium = detail.entries.prefix(3).enumerated().map { index, entry in
            let c = candidates[entry.entityId]
            return ImasPodium.Entry(
                id: entry.entityId, rank: Int(ranks[index]), title: c?.title ?? String(localized: L10n.Polls.deleted),
                subtitle: String(localized: L10n.Polls.votes(votes: entry.voteCount)),
                visual: AnyView(Group {
                    if let c { PollCandidateFace(candidate: c, size: index == 0 ? DS.Size.Face.podiumFirst : DS.Size.Face.podium) }
                }),
                action: { if let dest = c?.destination { sheetDestination = dest } })
        }
        return VStack(alignment: .leading, spacing: DS.Space.gapLoose) {
            ImasBoard(title: "RESULT", trailing: meta.imprint, cells: cells)
            ImasPodium(entries: podium, layout: .row)
        }
    }

    // MARK: - Share

    /// 自分が投票した候補の entityId (ランキング順)。シェア文面と名前解決のキー。
    private var myVotedEntityIds: [String] {
        vm.detail?.entries.filter(\.hasUserVoted).map(\.entityId) ?? []
    }

    /// 自分が投票した候補の名前 (引けない候補は落とす。シェア文面に生 ID を出さない)。
    private var myVoteNames: [String] { myVotedEntityIds.compactMap { candidates[$0]?.title } }

    /// 「〇〇に投票しました！」のシェア内容。名前が1つも解決できていなければ nil。
    private func myVotePayload(poll: Poll) -> SharePayload? {
        guard !myVoteNames.isEmpty else { return nil }
        return sharePollVotesPayload(pollId: poll.id, pollTitle: poll.title, entityNames: myVoteNames)
    }

    /// 投票したら見えるお題の頭に置く、自分の票の順位と票数。候補が 50 を超えるお題でも、下まで探さずに分かる。
    private func myStandingsBlock(_ standings: [PollMyStanding], poll: Poll) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.header) {
            HStack(spacing: DS.sp2) {
                ImasSectionHeader(String(localized: L10n.Polls.detailStandings), count: "\(vm.detail?.myVoteCount ?? standings.count)/\(CommunityVoteLimit.perTarget)",
                                  style: .small)
                if let payload = myVotePayload(poll: poll) {
                    myVoteShareMenu(payload)
                }
            }
            ImasCard {
                VStack(alignment: .leading, spacing: DS.Space.gapLoose) {
                    ForEach(standings, id: \.entityId) { standing in
                        let candidate = candidates[standing.entityId]
                        HStack(spacing: DS.Space.rowGap) {
                            if let candidate { PollCandidateFace(candidate: candidate, size: DS.Size.Face.row) }
                            Text(candidate?.title ?? String(localized: L10n.Polls.deleted)).imasText(.rowTitle).lineLimit(2)
                            Spacer(minLength: 0)
                            PollStandingMetrics(standing: standing)
                        }
                        .contentShape(Rectangle())
                        .onTapGesture { openCandidate(candidate) }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func myVoteShareBar(poll: Poll) -> some View {
        if let payload = myVotePayload(poll: poll) {
            HStack(spacing: DS.sp2) {
                Text(String(localized: L10n.Polls.detailMyVotes(votes: myVoteNames.count, max: CommunityVoteLimit.perTarget)))
                    .font(.imasCaption)
                    .foregroundStyle(DS.ink3)
                Spacer(minLength: DS.sp3)
                myVoteShareMenu(payload)
            }
        }
    }

    private func myVoteShareMenu(_ payload: SharePayload) -> some View {
        // 画像 (私の投票) を先頭に。文字だけのシェア (X / その他) はその下。
        Menu {
            // 画像は自分の票のいまの順位と票数を刷るので、伏せるお題は締切まで出さない (文字だけのシェアは残す)。
            if !vm.isInterimSecret {
                Section {
                    Button {
                        AppAnalytics.tap("poll_detail.share_votes_image")
                        showVoteShare = true
                    } label: {
                        Label(String(localized: L10n.Polls.detailShareImage), systemImage: "photo")
                    }
                }
            }
            Section {
                SocialShareMenuItems(payload: payload, analyticsKey: "poll_detail.share_votes")
            }
        } label: {
            SocialShareChipLabel(title: String(localized: L10n.Polls.voteShareTitle))
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(String(localized: L10n.Polls.voteShareA11y))
    }

    // MARK: - Ranking

    @ViewBuilder
    private func rankingSection(detail: PollDetail) -> some View {
        let hidden = detail.isVotesHidden
        let entries = detail.poll.isActive ? detail.entries : Array(detail.entries.dropFirst(3))
        let offset = detail.poll.isActive ? 0 : 3
        let ranks = pollCompetitionRanks(votes: detail.entries.map { UInt32(clamping: $0.voteCount) })
        Section {
            if detail.entries.isEmpty {
                ImasEmptyState(systemImage: "chart.bar", title: String(localized: L10n.Polls.detailEmptyTitle), message: String(localized: L10n.Polls.detailEmptyMessage))
                    .pollBlockRow()
            }
            let inline = inlineComments
            let composeTarget = inlineComposeTarget
            ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                let composes = entry.entityId == composeTarget
                let item = composes ? nil : inline?[entry.entityId]
                let hasComment = composes || item != nil
                let previousId = index > 0 ? entries[index - 1].entityId : nil
                let followsComment = previousId.map { $0 == composeTarget || inline?[$0] != nil } ?? false
                candidateRow(entry: entry, rank: Int(ranks[index + offset]), detail: detail,
                             joinsAbove: index > 0 && !followsComment,
                             joinsBelow: index < entries.count - 1 && !hasComment,
                             hasComment: hasComment)
                if composes {
                    PollInlineCompose(vm: comments, entityId: entry.entityId)
                } else if let item {
                    inlineComment(item)
                }
            }
            if let note = vm.interimNotice?.listNote {
                ImasNote(note).pollBlockRow()
            }
        } header: {
            ImasSectionHeader(
                hidden ? String(localized: L10n.Polls.detailCandidates) : (detail.poll.isActive ? String(localized: L10n.Polls.detailRanking) : String(localized: L10n.Polls.detailRankFrom(rank: ranks[safe: offset].map { Int($0) } ?? 4))),
                count: detail.entries.isEmpty ? nil : "\(detail.entries.count)\(detail.poll.targetType.meta.countUnit)",
                style: .small
            )
            .textCase(nil)
            .opacity(!detail.poll.isActive && entries.isEmpty ? 0 : 1)
        }
    }

    /// 続くライブの行は 1 つの面に見せる。間にコメントが入る所では面を切る (`joinsAbove` / `joinsBelow`)。
    @ViewBuilder
    private func candidateRow(entry: PollEntry, rank: Int, detail: PollDetail,
                              joinsAbove: Bool, joinsBelow: Bool, hasComment: Bool) -> some View {
        let index = joinsAbove ? 1 : 0
        let count = index + (joinsBelow ? 2 : 1)
        let candidate = candidates[entry.entityId]
        let canVote = isSignedIn && detail.poll.isActive
        let voteDisabled = (!entry.hasUserVoted && vm.remaining <= 0) || vm.isVoting
        let toggle: () -> Void = { toggleVote(entry) }
        let swipe: [ImasSwipeAction] = canVote && !voteDisabled
            ? [entry.hasUserVoted ? ImasSwipeAction(.undo, title: String(localized: L10n.Polls.voteUndoShort), action: toggle)
                                  : ImasSwipeAction(.predict, title: String(localized: L10n.Polls.voteNoun), action: toggle)]
            : []
        Group {
            switch candidate?.face {
            case let .event(event, date):
                ImasEventRow(event: event, date: date, subtitle: candidate?.subtitle) {
                    stubVoteLine(entry: entry, rank: rank, hidden: detail.isVotesHidden,
                                 canVote: canVote, disabled: voteDisabled, toggle: toggle)
                }
                .imasStubListRow(index: index, count: count)
            case let .show(show):
                ImasShowRow(date: show.date, title: show.name, subtitle: candidate?.subtitle,
                            brandHex: BrandColors.hex(for: candidate?.brandId)) {
                    stubVoteLine(entry: entry, rank: rank, hidden: detail.isVotesHidden,
                                 canVote: canVote, disabled: voteDisabled, toggle: toggle)
                }
                .imasStubListRow(index: index, count: count)
            default:
                forecastRow(entry: entry, rank: rank, candidate: candidate, hidden: detail.isVotesHidden,
                            canVote: canVote, voteDisabled: voteDisabled, toggle: toggle)
                    .listRowSeparator(hasComment ? .hidden : .automatic, edges: .bottom)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { openCandidate(candidate) }
        .accessibilityAction { openCandidate(candidate) }
        .imasSwipe(leading: swipe)
    }

    private func forecastRow(entry: PollEntry, rank: Int, candidate: PollCandidate?, hidden: Bool,
                             canVote: Bool, voteDisabled: Bool, toggle: @escaping () -> Void) -> some View {
        let song: Song? = {
            switch candidate?.face {
            case let .song(s), let .performance(s, _): return s
            default: return nil
            }
        }()
        let preview = song.flatMap { URL.safeHTTP(string: $0.previewUrl) }
        let customLeading: AnyView? = {
            switch candidate?.face {
            case .idol, .unit, .pair: return candidate.map { AnyView(PollCandidateFace(candidate: $0, size: DS.Size.Face.row)) }
            default: return nil
            }
        }()
        return ImasForecastRow(
            rank: rank,
            title: candidate?.title ?? String(localized: L10n.Polls.deleted),
            subtitle: candidate?.subtitle,
            artworkURL: song?.artworkUrl.flatMap(URL.init(string:)),
            brand: song.flatMap { BrandColors.hex(for: $0.brandId) },
            previewURL: preview,
            isPreviewing: song.map { MusicKitService.shared.isPlaying(songId: $0.id) } ?? false,
            onPreviewTap: {
                if let song, let preview { MusicKitService.shared.togglePreview(url: preview, songId: song.id) }
            },
            measure: hidden ? .hidden : .votes(entry.voteCount, share: 0),
            showsProportionLine: false,
            isMine: entry.hasUserVoted,
            onVote: canVote ? toggle : nil,
            voteLabel: String(localized: L10n.Polls.voteAction),
            votedLabel: String(localized: L10n.Polls.voteDone),
            voteAccessibilityLabel: String(localized: L10n.Polls.voteNoun),
            votedAccessibilityLabel: String(localized: L10n.Polls.voteUndo),
            voteDisabled: voteDisabled,
            isVoteLoading: vm.isVoting && votingEntityId == entry.entityId,
            showsChevron: candidate?.destination != nil,
            combineAccessibility: false,
            customLeading: customLeading
        )
        .listRowInsets(EdgeInsets())
        .listRowBackground(DS.paper)
    }

    /// 半券の行 (ライブ・公演) の下段: 順位・票数・投票ボタン。
    private func stubVoteLine(entry: PollEntry, rank: Int, hidden: Bool, canVote: Bool, disabled: Bool,
                              toggle: @escaping () -> Void) -> some View {
        HStack(spacing: DS.Space.gap) {
            if !hidden {
                ImasRankBadge(rank: rank)
                ImasMetric(value: "\(entry.voteCount)", unit: String(localized: L10n.Polls.unitVotes), size: .small, emphasized: rank <= 3)
            }
            Spacer(minLength: 0)
            if canVote {
                ImasButton(title: entry.hasUserVoted ? String(localized: L10n.Polls.voteDone) : String(localized: L10n.Polls.voteAction),
                           systemImage: entry.hasUserVoted ? "checkmark" : "hand.thumbsup",
                           role: entry.hasUserVoted ? .primary : .secondary, size: .small,
                           isLoading: vm.isVoting && votingEntityId == entry.entityId, action: toggle)
                    .disabled(disabled)
                    .accessibilityLabel(entry.hasUserVoted ? String(localized: L10n.Polls.voteUndo) : String(localized: L10n.Polls.voteNoun))
            }
        }
    }

    private func openCandidate(_ candidate: PollCandidate?) {
        guard let dest = candidate?.destination else { return }
        AppAnalytics.tap("poll_detail.open_entity")
        sheetDestination = dest
    }

    // MARK: - 切り口

    private enum ResultTab {
        case overall
        case segment(PollSegmentTab)
        case brand

        var label: String {
            switch self {
            case .overall: return String(localized: L10n.Polls.detailTabOverall)
            case let .segment(tab): return tab.label
            case .brand: return String(localized: L10n.Polls.detailTabBrand)
            }
        }
    }

    private var segmentView: PollSegmentView? {
        guard let json = vm.segmentsJSON, let detail = vm.detail else { return nil }
        return pollSegmentView(
            segmentsJson: json,
            overall: detail.entries.map { PollSegmentEntryInput(entityId: $0.entityId, voteCount: UInt32(clamping: $0.voteCount)) },
            brandNames: brands.map { BrandShortName(brandId: $0.id, shortName: $0.shortName) })
    }

    /// 候補のブランド別 (伏せたお題では出さない)。ブランドが 2 つ以上に分かれるときだけタブにする。
    private var brandSections: [PollBrandSection] {
        guard let detail = vm.detail, !detail.isVotesHidden else { return [] }
        // ブランドの引けない候補も "" で渡す (コアは空のブランドを区画に出さないが、全体の順位には数える)。
        let input = detail.entries.map { e in
            PollBrandEntryInput(entityId: e.entityId, voteCount: UInt32(clamping: e.voteCount),
                                brandId: candidates[e.entityId]?.brandId ?? "")
        }
        return pollBrandBreakdown(entries: input, brandOrder: brands.sorted { $0.sortOrder < $1.sortOrder }.map(\.id))
    }

    private var resultTabs: [ResultTab] {
        var tabs: [ResultTab] = [.overall]
        if let segmentView { tabs += segmentView.tabs.map { .segment($0) } }
        if brandSections.count >= 2 { tabs.append(.brand) }
        return tabs
    }

    @ViewBuilder
    private func segmentSection(_ tab: PollSegmentTab) -> some View {
        ForEach(tab.sections, id: \.key) { section in
            Section {
                if let note = section.hiddenNote {
                    ImasNote(note).pollBlockRow()
                } else {
                    ForEach(section.rows, id: \.entityId) { row in
                        resultRow(row)
                    }
                }
            } header: {
                ImasSectionHeader(section.title, count: section.votersLabel, style: .small).textCase(nil)
            }
        }
    }

    @ViewBuilder
    private func brandSection(detail: PollDetail) -> some View {
        ForEach(brandSections, id: \.brandId) { section in
            Section {
                ForEach(section.rows, id: \.entityId) { row in
                    resultRow(row)
                }
            } header: {
                ImasSectionHeader(brandsById[section.brandId]?.shortName ?? section.brandId, style: .small).textCase(nil)
            }
        }
    }

    /// 区分・ブランド別の 1 行 (投票はしない。全体と順位が違えば「全体では N 位」)。
    private func resultRow(_ row: PollSegmentRow) -> some View {
        let candidate = candidates[row.entityId]
        let song: Song? = {
            switch candidate?.face {
            case let .song(s), let .performance(s, _): return s
            default: return nil
            }
        }()
        return ImasForecastRow(
            rank: Int(row.rank),
            title: candidate?.title ?? String(localized: L10n.Polls.deleted),
            subtitle: row.overallNote ?? candidate?.subtitle,
            artworkURL: song?.artworkUrl.flatMap(URL.init(string:)),
            brand: song.flatMap { BrandColors.hex(for: $0.brandId) },
            measure: .votes(Int(row.voteCount), share: 0),
            showsProportionLine: false,
            showsChevron: candidate?.destination != nil,
            customLeading: candidate.flatMap { c -> AnyView? in
                if case .song = c.face { return nil }
                if case .performance = c.face { return nil }
                return AnyView(PollCandidateFace(candidate: c, size: DS.Size.Face.row))
            }
        )
        .listRowInsets(EdgeInsets())
        .listRowBackground(DS.paper)
        .contentShape(Rectangle())
        .onTapGesture { openCandidate(candidate) }
    }

    // MARK: - 投票券の帯

    @ViewBuilder
    private var voteTray: some View {
        if let detail = vm.detail, detail.poll.isActive, isSignedIn, moderation?.votingLocked != true, let tray = vm.tray {
            ImasVoteTray(
                total: Int(tray.total), used: Int(tray.used), remainingLabel: tray.remainingLabel,
                isBusy: vm.isVoting, message: vm.errorMessage,
                onAdd: tray.canAddCandidate ? {
                    AppAnalytics.tap("poll_detail.add_vote")
                    picker = PollPickerKind(target: detail.poll.targetType)
                } : nil
            )
        }
    }

    // MARK: - 投票

    @State private var votingEntityId: String?

    private func toggleVote(_ entry: PollEntry) {
        guard !vm.isVoting else { return }
        if entry.hasUserVoted {
            run(entry.entityId) { await vm.unvote(entityId: entry.entityId) }
        } else {
            guarded { run(entry.entityId) { await vm.vote(entityId: entry.entityId) } }
        }
    }

    private func run(_ entityId: String, _ body: @escaping () async -> Void) {
        votingEntityId = entityId
        Task {
            await body()
            votingEntityId = nil
        }
    }

    /// はじめての投票で 1 度だけ属性を聞いてから投票を続ける。聞いたかはアカウントの値で見る
    /// (別の端末で答えていれば聞かない)。以後は答えた属性がすべての投票に添えられる。
    private func guarded(_ action: @escaping () -> Void) {
        Task {
            let store = VoterAttributesStore.shared
            await store.ensureLoaded()
            if store.needsFirstPrompt {
                pendingVote = action
                showsVotePrompt = true
            } else {
                action()
            }
        }
    }

    /// 選ぶ画面で決めた候補に入れる (もう入れてあれば何もしない)。選ぶ画面が閉じてから送る。
    private func addCandidate(_ entityId: String) {
        guard let detail = vm.detail,
              !detail.entries.contains(where: { $0.entityId == entityId && $0.hasUserVoted }) else { return }
        pickedVote = { Task { await vm.voteForEntities([entityId]) } }
    }

    /// 選ぶ画面が閉じきったあとに、溜めた投票を送る (はじめてなら属性のシートを先に出す)。
    /// 選ぶ画面の決定の中で属性のシートを立てると、閉じる動きと重なって出ないことがある。
    private func flushPickedVote() {
        guard let action = pickedVote else { return }
        pickedVote = nil
        guarded(action)
    }

    @ViewBuilder
    private func pickerSheet(_ kind: PollPickerKind) -> some View {
        if let detail = vm.detail {
            let scope = detail.poll.scope
            let brandIds = scope == .brand ? Set(detail.poll.scopeBrandIds ?? []) : nil
            let voted = detail.entries.filter(\.hasUserVoted).map(\.entityId)
            switch kind.target {
            case .song:
                // 投票済みの曲は除き、残票分だけ入れる (選び方はコアの planVoteSelection)。
                SongSearchPickerView(restrictedBrandIds: brandIds) { songs in
                    let plan = planVoteSelection(
                        alreadyVoted: voted, selectedInOrder: songs.map(\.id),
                        myVoteCount: UInt32(clamping: detail.myVoteCount), unvoteDeselected: false)
                    pickedVote = { Task { await vm.voteForEntities(plan.toVote) } }
                }
                .environment(database)
            case .idol:
                let pickIdols = brandIds.map { allowed in allIdols.filter { allowed.contains($0.brandId) } } ?? allIdols
                IdolPickerView(title: String(localized: L10n.Polls.voteAction), idols: pickIdols, selected: Set(voted)) { selectedIds in
                    pickedVote = { Task { await vm.applyPickerSelection(selectedIds, ordered: pickIdols.map(\.id)) } }
                }
                .environment(database)
            case .unit:
                let pickUnits = brandIds.map { allowed in allUnits.filter { allowed.contains($0.brandId) } } ?? allUnits
                UnitMultiPickerView(selected: Set(voted), units: pickUnits) { selectedIds in
                    pickedVote = { Task { await vm.applyPickerSelection(selectedIds, ordered: pickUnits.map(\.id)) } }
                }
            case .pair:
                // ペアは 2 人を選ぶ (候補の id はコアの pollPairKey)。
                let pickIdols = brandIds.map { allowed in allIdols.filter { allowed.contains($0.brandId) } } ?? allIdols
                IdolPickerView(title: String(localized: L10n.Polls.pair), idols: pickIdols, exactCount: 2) { selectedIds in
                    let ids = Array(selectedIds)
                    guard ids.count == 2, let key = pollPairKey(a: ids[0], b: ids[1]) else { return }
                    addCandidate(key)
                }
                .environment(database)
            case .event:
                PollLivePickerView(mode: .event, restrictedBrandIds: brandIds, selectedIds: Set(voted)) { addCandidate($0) }
            case .show:
                PollLivePickerView(mode: .show, restrictedBrandIds: brandIds, selectedIds: Set(voted)) { addCandidate($0) }
            case .performance:
                SongSearchPickerView(restrictedBrandIds: brandIds) { songs in
                    pendingPerformanceSong = songs.first
                }
                .environment(database)
            }
        }
    }

    // MARK: - Good / Bad

    private var moderation: PollModerationView? { vm.moderation(isAdmin: AuthService.shared.isAdmin) }

    /// 見出しの下の Good / Bad (数は出さない)。運営にだけ件数の一行。
    private func ratingRow(_ moderation: PollModerationView) -> some View {
        let texts = pollRatingTexts()
        return HStack(spacing: DS.sp4) {
            if moderation.showsRating {
                ratingButton(.good, isOn: moderation.rating == .good, label: texts.goodLabel,
                             a11y: moderation.rating == .good ? texts.goodSelectedLabel : texts.goodActionLabel)
                ratingButton(.bad, isOn: moderation.rating == .bad, label: texts.badLabel,
                             a11y: moderation.rating == .bad ? texts.badSelectedLabel : texts.badActionLabel)
            }
            if let tally = moderation.adminTally {
                Text(tally).imasText(.imprint, color: DS.ink3)
            }
        }
    }

    /// 親指の記号と言葉。付けたら塗る (Good は担当色、Bad は墨)。未ログインはログインへ。
    private func ratingButton(_ rating: PollRating, isOn: Bool, label: String, a11y: String) -> some View {
        let symbol = rating == .good ? "hand.thumbsup" : "hand.thumbsdown"
        return Button {
            AppAnalytics.tap(rating == .good ? "poll_detail.good" : "poll_detail.bad")
            guard isSignedIn else { showLogin = true; return }
            Task { await vm.rate(rating, isAdmin: AuthService.shared.isAdmin) }
        } label: {
            // Label は List の中だと記号の列の幅を取って字と離れるので、HStack で組む。
            HStack(spacing: DS.sp2) {
                Image(systemName: isOn ? "\(symbol).fill" : symbol)
                Text(label)
            }
            .imasText(.chip, color: isOn ? (rating == .good ? DS.pick : DS.ink) : DS.ink3)
            .frame(minWidth: DS.Size.touch, minHeight: DS.Size.chip)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .disabled(vm.isModerating)
        .sensoryFeedback(.impact(weight: .light), trigger: isOn)
        .accessibilityLabel(a11y)
    }

    /// 隠したお題 (立てた本人・運営) と、Bad を付けたあとの帯。運営には「戻す」。
    private func moderationNotice(_ notice: PollModerationNotice) -> some View {
        ImasNotice(
            kind: notice.kind == .hidden ? .warning : .info,
            title: notice.title,
            message: notice.message,
            systemImage: notice.kind == .hidden ? "eye.slash" : "hand.thumbsdown.fill",
            actionTitle: vm.isModerating ? nil : notice.actionTitle,
            actionSystemImage: "arrow.uturn.backward",
            action: notice.actionTitle == nil ? nil : {
                AppAnalytics.tap("poll_detail.restore")
                Task { await vm.restore() }
            }
        )
    }

    // MARK: - Delete

    /// 自分のお題かはサーバ (`is_own_poll`) が決める。admin はどのお題でも消せる。
    private func canDelete(poll: Poll) -> Bool {
        AuthService.shared.isAdmin || poll.isOwnPoll == true
    }

    private func deleteButton(poll: Poll) -> some View {
        ImasIconButton(systemImage: "trash", label: String(localized: L10n.Polls.deleteA11y), style: .plain, isLoading: vm.isDeleting) {
            AppAnalytics.tap("poll_detail.delete")
            showDeleteConfirm = true
        }
        .disabled(vm.isDeleting)
    }

    private func performDelete() {
        Task {
            if await vm.delete() {
                // 削除成功時のみ pop。一覧側は PollListView の再表示時 (.onAppear) の
                // 再ロードで自動的に消える。
                dismiss()
            }
        }
    }

    // MARK: - Data Loading

    /// 候補の id の並び (名前を引き直すきっかけ)。
    // MARK: - ひとこと

    /// 投票先ごとの、ランキングの行の下に置くコメント。読めていなければ nil。
    /// 順位を伏せるお題の開催中は、自分のコメント (自分の行の下) だけが入る。
    private var inlineComments: [String: PollCommentInline]? {
        guard let view = comments.inline(signedIn: isSignedIn) else { return nil }
        return Dictionary(view.items.map { ($0.entityId, $0) }, uniquingKeysWith: { a, _ in a })
    }

    private func inlineComment(_ item: PollCommentInline) -> some View {
        PollInlineComment(item: item, vm: comments, entity: commentEntity) {
            AppAnalytics.tap("poll_detail.open_entity_comments")
            commentFilter = PollCommentFilter(entityId: item.entityId,
                                              name: candidates[item.entityId]?.title ?? String(localized: L10n.Polls.commentVotedFor))
        }
    }

    /// 締切後の表彰台 (1〜3 位) のコメント。順位と名前の行を立て、その下に置く。
    @ViewBuilder
    private func podiumComments(detail: PollDetail) -> some View {
        if let inline = inlineComments {
            let ranks = pollCompetitionRanks(votes: detail.entries.map { UInt32(clamping: $0.voteCount) })
            ForEach(Array(detail.entries.prefix(3).enumerated()), id: \.element.id) { index, entry in
                if let item = inline[entry.entityId] {
                    let candidate = candidates[entry.entityId]
                    HStack(spacing: DS.Space.rowGap) {
                        ImasRankNumber(rank: Int(ranks[index]))
                        if let candidate { PollCandidateFace(candidate: candidate, size: DS.Size.Face.row) }
                        Text(candidate?.title ?? String(localized: L10n.Polls.deleted)).imasText(.rowTitle).lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, DS.Space.rowH)
                    .padding(.vertical, DS.Space.rowVCompact)
                    .contentShape(Rectangle())
                    .onTapGesture { openCandidate(candidate) }
                    .listRowInsets(EdgeInsets())
                    .listRowSeparator(.hidden, edges: .bottom)
                    .listRowBackground(DS.paper)
                    inlineComment(item)
                }
            }
        }
    }

    /// コメントの区画と、行の下に置く分を読み直す。
    private func reloadComments() async {
        async let section: Void = comments.load(signedIn: isSignedIn)
        async let top: Void = comments.loadTop()
        _ = await (section, top)
    }

    /// ひとことの札と帯に使う投票先 (候補の名前とブランド色)。
    private func commentEntity(_ entityId: String) -> PollCommentEntityInfo? {
        candidates[entityId].map { PollCommentEntityInfo(name: $0.title, seed: $0.seed) }
    }

    /// 書く入口の言葉に使う、候補の名前 (自分の投票先かどうかはコアが見る)。
    private var commentVotedNames: [PollCommentEntityName] {
        candidates.values.map { PollCommentEntityName(entityId: $0.id, name: $0.title) }
    }

    private var candidateKey: String { vm.detail?.entries.map(\.entityId).sorted().joined(separator: ",") ?? "" }

    private func resolveCandidates() async {
        guard let detail = vm.detail else { return }
        let missing = detail.entries.map(\.entityId).filter { candidates[$0] == nil }
        guard !missing.isEmpty else { return }
        let found = await PollCandidateResolver.resolve(ids: missing, target: detail.poll.targetType)
        candidates.merge(found) { _, new in new }
    }

    /// 投票ロジックは VM。ここでは VM のロードに加え、ピッカー用のアイドル・ユニット、主役、ブランドを
    /// master (AppDatabase) から読む (master 参照は View 側の責務)。
    private func loadDetail() async {
        await vm.load()
        guard let poll = vm.poll else { return }
        if brands.isEmpty {
            brands = (try? await AppContainer.shared.brandReading.brands()) ?? []
        }
        if [.idol, .pair].contains(poll.targetType), allIdols.isEmpty {
            allIdols = (try? await AppContainer.shared.idolReading.idols(brandId: nil)) ?? []
        }
        if poll.targetType == .unit, allUnits.isEmpty {
            allUnits = (try? await AppContainer.shared.unitReading.allUnits()) ?? []
        }
        if let s = poll.subject, subject == nil {
            subject = await PollCandidateResolver.resolveSubject(s)
        }
        await vm.loadSegments()
        // アクティブなお題を未ログインで開いたら、表示時点でログイン誘導 (投票はログイン必須)。
        // 「投票しようとして初めてログイン判定」を避け、最初に意図を明示する。
        // ただし初回のみ (didPromptLogin) — さもないと refreshable/再 loadDetail のたびに
        // ログインシートが再ポップしてしまう。
        if poll.isActive, !isSignedIn, !didPromptLogin {
            didPromptLogin = true
            showLogin = true
            AppAnalytics.event("login_prompt", ["where": "poll"])
        }
    }
}

/// 「候補を足す」で開く選ぶ画面の種類 (sheet(item:) 用)。
struct PollPickerKind: Identifiable {
    let target: PollTargetType
    var id: String { target.rawValue }
}

private extension View {
    /// List の中に置く行でない塊 (頭・掲示板・タブ・注)。区切り線なし・紙面の地・画面の左右の余白。
    func pollBlockRow() -> some View {
        listRowInsets(EdgeInsets(top: DS.sp3, leading: DS.sp5, bottom: DS.sp3, trailing: DS.sp5))
            .listRowSeparator(.hidden)
            .listRowBackground(DS.paper)
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? { indices.contains(index) ? self[index] : nil }
}

/// 「ほか2件」で開く、投票先で絞ったコメントの一覧 (navigationDestination(item:) 用)。
struct PollCommentFilter: Identifiable, Hashable {
    let entityId: String
    let name: String
    var id: String { entityId }
}
