import os
import SwiftUI

/// 「あなたの記録」の数と、奥の画面に渡す一覧。プロデュースと横メニューの「記録」の両方が同じものを見る。
@MainActor
@Observable
final class MyRecordsModel {
    static let shared = MyRecordsModel()

    /// 参加したライブ (イベント参加 ∪ 公演参加→所属イベント、重複なし)。
    private(set) var attendedEvents: [EventWithDate] = []
    /// 視聴したライブ (視聴済みの公演→所属イベント)。参加とは別で回収には数えない。
    private(set) var watchedEvents: [EventWithDate] = []
    /// 円盤を持っているライブ。
    private(set) var discOwnedEvents: [EventWithDate] = []
    private(set) var predictionCount = 0
    /// 自分の編集の件数 (サーバ `editCount`)。未ログインなら 0。
    private(set) var contributionCount = 0
    /// 曲+アイドル+ライブのお気に入りの合計。
    private(set) var favoriteCount = 0
    /// 回収した原曲の id (ver 違いは原曲にまとめる)。
    private(set) var collectedSongIds: [String] = []
    /// 収支の合計 (件数では「いくら使ったか」が読めないので金額)。
    private(set) var ledgerTotal: Int64 = 0
    /// 名刺入れの枚数。
    private(set) var cardCaseCount = 0
    /// 担当の人数 (横メニューの「担当アイドル」に添える)。
    private(set) var pickCount = 0

    var attendedCount: Int { attendedEvents.count }
    var collectedCount: Int { collectedSongIds.count }
    /// 習熟度を 1 段でも付けた曲数。集計はコア、ここは件数だけ。
    var masteryCount: Int { UserMarkService.shared.masteryCounts().reduce(0, +) }
    var votedPollCount: Int { LocalPollVoteLog.shared.votedPollCount }

    func load() async {
        await loadLocal()
        await loadServer()
    }

    func refreshCardCase() async {
        cardCaseCount = (try? await AppContainer.shared.producerCards.receivedCount()) ?? cardCaseCount
    }

    /// ローカル DB から 参加・回収・お気に入り・収支・名刺入れ を読む。
    func loadLocal() async {
        do {
            let mark = AppContainer.shared.markReading
            pickCount = try await mark.markedEntityIds(entity: .idol, kind: .myPick).count
            attendedEvents = try await AppContainer.shared.eventReading.attendedEventsWithDate()
            watchedEvents = try await AppContainer.shared.eventReading.watchedEventsWithDate()
            discOwnedEvents = try await AppContainer.shared.eventReading.discOwnedEventsWithDate()
            collectedSongIds = try await AppContainer.shared.statsReading.collectedOriginalSongIds(
                collectedSongIds: try await mark.autoCollectedSongIds())
            let songFav = try await mark.markedEntityIds(entity: .song, kind: .favorite).count
            let idolFav = try await mark.markedEntityIds(entity: .idol, kind: .favorite).count
            let eventFav = try await mark.markedEntityIds(entity: .event, kind: .favorite).count
            favoriteCount = songFav + idolFav + eventFav
            // 合計はコアに出させる (画面で足し算しない)。
            let expenses = try await AppContainer.shared.ledgerReading.expenses().map {
                ExpenseEntry(id: $0.id, date: $0.date, category: $0.categoryValue,
                             amount: $0.amount, showId: $0.showId, eventId: $0.eventId,
                             showLabel: nil, note: $0.note)
            }
            ledgerTotal = buildLedgerSummary(
                entries: expenses, period: .all,
                filter: LedgerFilter(year: "", categories: [], linkage: .all, eventId: "")
            ).total
            cardCaseCount = try await AppContainer.shared.producerCards.receivedCount()
        } catch {
            Logger.database.error("load_failed my_records: \(error.localizedDescription)")
        }
    }

    /// サーバーの数 (予想・編集の件数) と手応え。未ログインなら 0。
    func loadServer() async {
        await ContributionFeedbackStore.shared.refresh()
        guard AuthService.shared.isSignedIn else {
            predictionCount = 0
            contributionCount = 0
            return
        }
        if let count = try? await PredictionService.shared.myPredictionCount() { predictionCount = count }
        if let badges = await BadgeService.shared.currentUserBadges() { contributionCount = badges.editCount }
    }
}

/// 「あなたの記録」の行き先。
enum MyRecordRoute: Hashable {
    case attendedEvents, watchedEvents, discOwnedEvents, myPredictions, favorites, myVotes, myContributions, collectedSongs, mastery, ledger
    case playlists, cardCase
}

/// 「あなたの記録」の数の格子・手応えのカード・プレイリストの行 (プロデュースと横メニューの「記録」で同じもの)。
struct MyRecordsSection: View {
    var seed: String?
    let onOpen: (MyRecordRoute) -> Void

    @State private var model = MyRecordsModel.shared
    @State private var feedbackStore = ContributionFeedbackStore.shared
    @State private var voteLog = LocalPollVoteLog.shared

    var body: some View {
        // 数の格子・手応えのカード・プレイリストの行は、どれも角丸の面 1 枚ずつ。面どうしは同じ間隔で積む。
        VStack(spacing: DS.Space.gap) {
            // 9 枚は 3 列 × 3 段で割り切る (4 列だと最後の 1 枚が 3 段目に取り残される)。
            ImasStatGrid(columns: 3) {
                tile(.attendedEvents, "music.mic", number(model.attendedCount), String(localized: L10n.Produce.recordsAttended))
                tile(.myPredictions, "sparkles", number(model.predictionCount), String(localized: L10n.Produce.recordsPredictions))
                tile(.favorites, "star.fill", number(model.favoriteCount), String(localized: L10n.Produce.recordsFavorites))
                tile(.myContributions, "square.and.pencil", number(model.contributionCount), String(localized: L10n.Produce.recordsContributions))
                tile(.myVotes, "chart.bar.doc.horizontal", number(voteLog.votedPollCount), String(localized: L10n.Produce.recordsVotes))
                tile(.collectedSongs, "music.note", number(model.collectedCount), String(localized: L10n.Produce.recordsCollected))
                tile(.mastery, "chart.bar.fill", number(model.masteryCount), String(localized: L10n.Produce.recordsMastery))
                tile(.ledger, "yensign.circle.fill", formatYen(amount: model.ledgerTotal), String(localized: L10n.Produce.recordsLedger))
                tile(.cardCase, "tray.full.fill", number(model.cardCaseCount), String(localized: L10n.Produce.recordsCardCase))
            }
            feedbackCards
            // 行は面を持たないので、ほかの面と同じ角丸の面に入れる。
            ImasCardList {
                // 視聴・円盤は参加 (回収) と別の記録なので、数の格子には混ぜず行で並べる。
                Button {
                    if NavThrottle.allow() { onOpen(.watchedEvents) }
                } label: {
                    ImasNavRow(title: String(localized: L10n.Produce.watchedTitle), subtitle: String(localized: L10n.Produce.watchedSubtitle),
                               systemImage: UserMarkKind.watched.activeIcon, value: number(model.watchedEvents.count))
                }
                .buttonStyle(.imasRow)
                ImasRowDivider()
                Button {
                    if NavThrottle.allow() { onOpen(.discOwnedEvents) }
                } label: {
                    ImasNavRow(title: String(localized: L10n.Produce.discTitle), subtitle: String(localized: L10n.Produce.discSubtitle),
                               systemImage: "opticaldisc.fill", value: number(model.discOwnedEvents.count))
                }
                .buttonStyle(.imasRow)
                ImasRowDivider()
                Button {
                    if NavThrottle.allow() { onOpen(.playlists) }
                } label: {
                    ImasNavRow(title: String(localized: L10n.Produce.playlists), subtitle: String(localized: L10n.Produce.playlistsSubtitle),
                               systemImage: "music.note.list")
                }
                .buttonStyle(.imasRow)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .producerCardsChanged)) { _ in
            Task { await model.refreshCardCase() }
        }
    }

    private func tile(_ route: MyRecordRoute, _ symbol: String, _ value: String, _ label: String) -> some View {
        link(route) {
            ImasStatTile(systemImage: symbol, value: value, label: label, seed: seed, tappable: true)
        }
    }

    /// 自分の編集への手応え。Good の新着と、先週セトリが見られた数 (どちらも 0 なら出さない)。
    /// 押すと「マイ投稿」へ (そこで新着を既読にする)。
    @ViewBuilder
    private var feedbackCards: some View {
        if feedbackStore.newLyricsCount > 0 {
            link(.myContributions) {
                ImasEntryCard(systemImage: "text.quote",
                              title: String(localized: L10n.Produce.feedbackLyricsPublished(count: feedbackStore.newLyricsCount)),
                              preview: (feedbackStore.feedback?.lyrics?.likeTotal ?? 0) > 0
                                  ? String(localized: L10n.Produce.feedbackLyricLikes(count: feedbackStore.feedback?.lyrics?.likeTotal ?? 0)) : nil,
                              seed: seed)
            }
        }
        if feedbackStore.newGoodTotal > 0 {
            link(.myContributions) {
                ImasEntryCard(systemImage: "hand.thumbsup.fill",
                              title: String(localized: L10n.Produce.feedbackGoods(count: feedbackStore.newGoodTotal)),
                              preview: feedbackStore.feedback?.goods.first(where: { $0.newGoodCount > 0 })?.summary,
                              seed: seed)
            }
        }
        if let reach = feedbackStore.feedback?.setlistReach, reach.viewers > 0 {
            link(.myContributions) {
                ImasEntryCard(systemImage: "eye.fill",
                              title: String(localized: L10n.Produce.feedbackSetlistViewers(count: reach.viewers)),
                              preview: String(localized: L10n.Produce.feedbackSetlistShows(count: reach.shows)),
                              seed: seed)
            }
        }
    }

    /// 二重タップは NavThrottle で止める。
    private func link<Label: View>(_ route: MyRecordRoute, @ViewBuilder label: () -> Label) -> some View {
        Button {
            if NavThrottle.allow() { onOpen(route) }
        } label: {
            label()
        }
        .buttonStyle(.imasPress)
    }

    private func number(_ value: Int) -> String {
        Self.decimal.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    private static let decimal: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        return f
    }()
}

/// 「あなたの記録」の奥の画面。曲の行を押したときは `onOpenSong` で詳細シートを開く。
struct MyRecordDestination: View {
    let route: MyRecordRoute
    let onOpenSong: (DetailDestination) -> Void

    @Environment(AppDatabase.self) private var database
    @State private var model = MyRecordsModel.shared

    var body: some View {
        switch route {
        case .attendedEvents: AttendedEventsListView(events: model.attendedEvents)
        case .watchedEvents:
            MarkedEventsListView(title: String(localized: L10n.Produce.watchedTitle), events: model.watchedEvents,
                                 emptyIcon: UserMarkKind.watched.icon, emptyTitle: String(localized: L10n.Produce.watchedEmptyTitle),
                                 emptyMessage: String(localized: L10n.Produce.watchedEmptyMessage),
                                 screenName: "watched_events")
        case .discOwnedEvents:
            MarkedEventsListView(title: String(localized: L10n.Produce.discTitle), events: model.discOwnedEvents,
                                 emptyIcon: "opticaldisc", emptyTitle: String(localized: L10n.Produce.discEmptyTitle),
                                 emptyMessage: String(localized: L10n.Produce.discEmptyMessage),
                                 screenName: "disc_owned_events")
        case .myPredictions: MyPredictionsView()
        case .favorites: FavoritesListView().environment(database)
        case .myVotes: MyVotesView().environment(database)
        case .myContributions: MyContributionsView()
        case .collectedSongs:
            FilteredSongsView(criterion: .songIds(model.collectedSongIds, title: String(localized: L10n.Produce.collectedSongs))) { onOpenSong($0) }
                .environment(database)
        case .mastery: MasteryView().environment(database)
        case .ledger: LedgerView().environment(database)
        case .playlists: PlaylistsView().environment(database)
        case .cardCase: CardCaseView()
        }
    }
}
