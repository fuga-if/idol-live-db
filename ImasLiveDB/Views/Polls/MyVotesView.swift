import SwiftUI

/// 自分が投票したお題の履歴。プロデュースタブ「投票」タイル → ここに飛ぶ。
/// ローカル (LocalPollVoteLog) に積んだ pollId/entityId からお題詳細と
/// 投票先 (曲/アイドル) 名を解決して並べる。サーバに my-votes API が無いため
/// クライアント駆動の履歴になっている (再インストールで消えうる)。
struct MyVotesView: View {
    @Environment(AppDatabase.self) private var database

    @State private var entries: [Entry] = []
    @State private var isLoading = true
    @State private var sheetDestination: DetailDestination?

    /// 1お題ぶんの表示行。
    private struct Entry: Identifiable {
        let poll: Poll
        /// 自分が選んだエンティティの表示用 (曲名 or アイドル名 + DetailDestination)。
        let myChoices: [Choice]
        var id: String { poll.id }
    }

    private struct Choice: Identifiable {
        let entityId: String
        let label: String
        let destination: DetailDestination?
        /// いまの順位と票数。伏せているお題・候補から消えたものは nil (何も出さない)。
        var standing: PollMyStanding? = nil
        var id: String { entityId }
    }

    var body: some View {
        Group {
            if isLoading && entries.isEmpty {
                ImasLoadingState()
            } else if entries.isEmpty {
                ImasEmptyState(
                    systemImage: "chart.bar.doc.horizontal",
                    title: String(localized: L10n.Polls.myVotesEmptyTitle),
                    message: String(localized: L10n.Polls.myVotesEmptyMessage)
                )
            } else {
                List {
                    ForEach(entries) { entry in
                        Section {
                            ForEach(entry.myChoices) { choice in
                                Button {
                                    sheetDestination = choice.destination
                                } label: {
                                    ImasRow(
                                        title: choice.label,
                                        leading: .icon("checkmark.circle.fill", tone: .positive),
                                        trailing: choice.standing.map { ImasRowTrailing.custom(AnyView(PollStandingMetrics(standing: $0))) }
                                            ?? ImasRowTrailing.none,
                                        density: .compact,
                                        titleRole: .rowLabel
                                    )
                                }
                                .buttonStyle(.imasRow)
                                .disabled(choice.destination == nil)
                            }
                        } header: {
                            NavigationLink(value: PollRoute.detail(entry.poll.id)) {
                                // お題の題はユーザーが書く文なので区画見出しの既定 2 行で切らない。
                                ImasSectionHeader(entry.poll.title, count: entry.poll.statusLabel, style: .small,
                                                  titleLineLimit: Int.max)
                            }
                            .buttonStyle(.plain)
                            .textCase(nil)
                        }
                    }
                }
            }
        }
        .navigationTitle(String(localized: L10n.Polls.myVotesTitle))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $sheetDestination) { dest in
            DetailSheetView(destination: dest).environment(database)
        }
        .task { await load() }
        .trackScreen("my_votes")
    }

    private func load() async {
        isLoading = true
        defer { isLoading = false }
        let log = LocalPollVoteLog.shared.votes
        guard !log.isEmpty else { entries = []; return }

        // 候補の名前は種類ごとにまとめて引く (お題ごとに個別に引くより速い。読み方は PollCandidateResolver)。
        var pollDetails: [(PollDetail, Set<String>)] = []
        var idsByTarget: [PollTargetType: Set<String>] = [:]
        for (pollId, entityIds) in log {
            guard let detail = try? await AppContainer.shared.communityVoting.poll(id: pollId) else { continue }
            idsByTarget[detail.poll.targetType, default: []].formUnion(entityIds)
            pollDetails.append((detail, entityIds))
        }
        var resolvedByTarget: [PollTargetType: [String: PollCandidate]] = [:]
        for (target, ids) in idsByTarget {
            resolvedByTarget[target] = await PollCandidateResolver.resolve(ids: Array(ids), target: target)
        }

        let resolved: [Entry] = pollDetails.map { (detail, ids) in
            let poll = detail.poll
            let standings = Dictionary(detail.myStandings(mine: Array(ids)).map { ($0.entityId, $0) }, uniquingKeysWith: { a, _ in a })
            let choices: [Choice] = ids.sorted().map { entityId in
                if let c = resolvedByTarget[poll.targetType]?[entityId] {
                    return Choice(entityId: entityId, label: c.title, destination: c.destination,
                                  standing: standings[entityId])
                }
                return Choice(entityId: entityId, label: String(localized: L10n.Polls.deleted), destination: nil, standing: standings[entityId])
            }
            return Entry(poll: poll, myChoices: choices)
        }
        // 開催中→終了 の順、内部は終了日新しい順。
        entries = resolved.sorted { a, b in
            if a.poll.isActive != b.poll.isActive { return a.poll.isActive }
            return a.poll.endsAt > b.poll.endsAt
        }
    }
}

/// 自分の票の順位と票数 (「2位 112票」)。詳細の「あなたの投票」とマイ投票の行の右に置く。
struct PollStandingMetrics: View {
    let standing: PollMyStanding

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: DS.Space.gapLoose) {
            ImasMetric(value: String(localized: L10n.Design.rankA11y(rank: Int(standing.rank))), size: .small, emphasized: true)
            ImasMetric(value: standing.voteCount.formatted(), unit: String(localized: L10n.Polls.unitVotes), size: .small)
        }
        .fixedSize()
    }
}
