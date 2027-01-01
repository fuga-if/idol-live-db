import XCTest
@testable import ImasLiveDB

@MainActor
final class PollListViewModelTests: XCTestCase {

    private func makePoll(id: String, active: Bool, votes: Int = 0) -> Poll {
        Poll(id: id, title: "お題\(id)", description: nil, targetType: .song,
             createdBy: "u1", createdAt: Date(),
             endsAt: Date().addingTimeInterval(active ? 86400 : -86400),
             status: "active", totalVotes: votes, entryCount: 0,
             candidateScope: .all, scopeBrandIds: nil, scopeEntityIds: nil, topEntityId: nil)
    }

    func testLoadActivePopulatesActiveList() async {
        let fake = FakeCommunityVoting()
        fake.pollsByStatus["active"] = [makePoll(id: "p1", active: true)]
        let vm = PollListViewModel(voting: fake)

        await vm.load(active: true)

        XCTAssertFalse(vm.isLoading)
        XCTAssertNil(vm.loadError)
        XCTAssertEqual(vm.polls(active: true).map(\.id), ["p1"])
        XCTAssertTrue(vm.polls(active: false).isEmpty)
    }

    func testLoadErrorSetsMessage() async {
        let fake = FakeCommunityVoting()
        fake.shouldThrow = true
        let vm = PollListViewModel(voting: fake)

        await vm.load(active: true)

        XCTAssertNotNil(vm.loadError)
    }

    func testPastLoadsNewestMonthThenGoesBackOneMonthAtATime() async {
        let fake = FakeCommunityVoting()
        fake.monthsToReturn = [
            PollMonth(month: "2026-10", label: "2026.10", count: 1),
            PollMonth(month: "2026-09", label: "2026.09", count: 2),
        ]
        fake.pastPollsByMonth = [
            "2026-10": [makePoll(id: "oct", active: false)],
            "2026-09": [makePoll(id: "sep1", active: false), makePoll(id: "sep2", active: false)],
        ]
        let vm = PollListViewModel(voting: fake)

        await vm.load(active: false)
        XCTAssertEqual(vm.polls(active: false).map(\.id), ["oct"])
        XCTAssertTrue(vm.hasMorePast)

        await vm.loadMorePast()
        XCTAssertEqual(vm.pastSections.map(\.id), ["2026-10", "2026-09"])
        XCTAssertEqual(vm.polls(active: false).map(\.id), ["oct", "sep1", "sep2"])
        XCTAssertFalse(vm.hasMorePast)

        // 読み直しても、さかのぼった月は畳まない。
        await vm.load(active: false)
        XCTAssertEqual(vm.pastSections.map(\.id), ["2026-10", "2026-09"])
        XCTAssertEqual(fake.pastPollMonthCalls, ["2026-10", "2026-09", "2026-10", "2026-09"])
    }

    /// 1 か月に 100 件を超えたら、古い月へ進む前にその月の残りを読む。読み直しても畳まない。
    func testPastReadsTheRestOfAMonthBeforeTheNextOne() async {
        let fake = FakeCommunityVoting()
        fake.monthsToReturn = [
            PollMonth(month: "2026-12", label: "2026.12", count: 130),
            PollMonth(month: "2026-11", label: "2026.11", count: 1),
        ]
        fake.pastPollsByMonth = [
            "2026-12": (0..<130).map { makePoll(id: "dec\($0)", active: false) },
            "2026-11": [makePoll(id: "nov", active: false)],
        ]
        let vm = PollListViewModel(voting: fake)
        await vm.load(active: false)
        XCTAssertEqual(vm.polls(active: false).count, 100)

        await vm.loadMorePast()
        XCTAssertEqual(vm.pastSections.map(\.id), ["2026-12"])
        XCTAssertEqual(vm.polls(active: false).count, 130)
        XCTAssertTrue(vm.hasMorePast)

        await vm.loadMorePast()
        XCTAssertEqual(vm.pastSections.map(\.id), ["2026-12", "2026-11"])
        XCTAssertFalse(vm.hasMorePast)

        await vm.load(active: false)
        XCTAssertEqual(vm.polls(active: false).count, 131)

        // 新しい月が増えても、間の月は最後まで読む (続きを足せるのは最後の月だけ)。
        fake.monthsToReturn.insert(PollMonth(month: "2027-01", label: "2027.01", count: 1), at: 0)
        fake.pastPollsByMonth["2027-01"] = [makePoll(id: "jan", active: false)]
        await vm.load(active: false)
        XCTAssertEqual(vm.pastSections.map(\.polls.count), [1, 130])
        XCTAssertEqual(vm.pastSections.map(\.hasMore), [false, false])
        await vm.loadMorePast()
        XCTAssertEqual(vm.polls(active: false).count, 132)
    }

    /// 続きが読めなかったら案内を残し、押すと続きから読める。
    func testPastRetryAfterFailure() async {
        let fake = FakeCommunityVoting()
        fake.monthsToReturn = [
            PollMonth(month: "2026-12", label: "2026.12", count: 1),
            PollMonth(month: "2026-11", label: "2026.11", count: 1),
        ]
        fake.pastPollsByMonth = ["2026-12": [makePoll(id: "dec", active: false)], "2026-11": [makePoll(id: "nov", active: false)]]
        let vm = PollListViewModel(voting: fake)
        await vm.load(active: false)
        fake.shouldThrow = true
        await vm.loadMorePast()
        XCTAssertNotNil(vm.loadError)
        fake.shouldThrow = false
        vm.retryPast()
        XCTAssertNil(vm.loadError)
        await vm.loadMorePast()
        XCTAssertEqual(vm.polls(active: false).map(\.id), ["dec", "nov"])
    }

    /// 結果を X に投稿したかの絞り込みは終了タブだけに効き、空になった月は出さない。
    func testXPostFilterNarrowsPastOnly() async {
        let fake = FakeCommunityVoting()
        fake.monthsToReturn = [
            PollMonth(month: "2026-12", label: "2026.12", count: 2),
            PollMonth(month: "2026-11", label: "2026.11", count: 1),
        ]
        var posted = makePoll(id: "posted", active: false)
        posted.xPostedAt = Date()
        fake.pollsByStatus["active"] = [makePoll(id: "open", active: true)]
        fake.pastPollsByMonth = ["2026-12": [posted, makePoll(id: "yet", active: false)],
                                 "2026-11": [makePoll(id: "nov", active: false)]]
        let vm = PollListViewModel(voting: fake)
        await vm.load(active: true)
        await vm.load(active: false)
        XCTAssertEqual(vm.pastFilterLabel, "すべて")

        vm.xPostFilter = .posted
        XCTAssertNil(vm.totalCount(active: false))
        await vm.loadMorePast()
        XCTAssertEqual(vm.polls(active: false).map(\.id), ["posted"])
        XCTAssertEqual(vm.visiblePastSections.map(\.id), ["2026-12"])
        XCTAssertEqual(vm.totalCount(active: false), 1)
        XCTAssertEqual(vm.polls(active: true).map(\.id), ["open"])
        XCTAssertEqual(vm.filterLabel, "すべて")

        vm.xPostFilter = .notPosted
        vm.kindFilter = .song
        XCTAssertEqual(vm.polls(active: false).map(\.id), ["yet", "nov"])
        XCTAssertEqual(vm.pastFilterLabel, "まだ投稿していない · 曲")
    }

    func testActiveLoadsTwentyAtATimeAndKeepsLoadedCountOnReload() async {
        let fake = FakeCommunityVoting()
        fake.pollsByStatus["active"] = (0..<45).map { makePoll(id: "a\($0)", active: true) }
        let vm = PollListViewModel(voting: fake)

        await vm.load(active: true)
        XCTAssertEqual(vm.polls(active: true).count, 20)
        XCTAssertTrue(vm.hasMoreActive)

        await vm.loadMoreActive()
        await vm.loadMoreActive()
        XCTAssertEqual(vm.polls(active: true).map(\.id), (0..<45).map { "a\($0)" })
        XCTAssertFalse(vm.hasMoreActive)

        // 詳細から戻っての読み直しで、読んだところまで畳まない。
        await vm.load(active: true)
        XCTAssertEqual(vm.polls(active: true).count, 45)
        XCTAssertEqual(fake.activePageCalls.map(\.offset), [0, 20, 40, 0])
        XCTAssertEqual(fake.activePageCalls.last?.limit, 45)
    }

    func testActiveOpensOnHotAndPastOnNewestDeadline() async {
        let fake = FakeCommunityVoting()
        fake.pollsByStatus["active"] = [makePoll(id: "p1", active: true)]
        fake.monthsToReturn = [PollMonth(month: "2026-10", label: "2026.10", count: 1)]
        let vm = PollListViewModel(voting: fake)

        await vm.load(active: true)
        await vm.load(active: false)

        XCTAssertEqual(vm.feed, .hot)
        XCTAssertEqual(vm.feedOptions.map(\.label), ["ランキング", "急上昇", "新着", "本日締切"])
        XCTAssertEqual(fake.activePageCalls.last?.sort, PollListSort(key: .hot, ascending: false))
        XCTAssertEqual(fake.pastPollSorts.last, PollListSort(key: .deadline, ascending: false))
    }

    func testChangingFeedReadsFromTheTop() async {
        let fake = FakeCommunityVoting()
        // 2 件ずつ同じ票数。
        fake.pollsByStatus["active"] = (0..<45).map { makePoll(id: "a\($0)", active: true, votes: 100 - $0 / 2) }
        let vm = PollListViewModel(voting: fake)
        await vm.load(active: true)
        await vm.loadMoreActive()
        XCTAssertEqual(vm.polls(active: true).count, 40)
        XCTAssertTrue(vm.ranks(of: vm.polls(active: true)).isEmpty, "順位の数字はランキングだけ")

        // 読み進めた 40 件は捨てて先頭の 20 件から読み直す。
        await vm.changeFeed(.ranking)
        XCTAssertEqual(vm.shownFeed, .ranking)
        XCTAssertEqual(fake.activePageCalls.last?.sort, PollListSort(key: .votes, ascending: false))
        XCTAssertEqual(fake.activePageCalls.last?.offset, 0)
        XCTAssertEqual(fake.activePageCalls.last?.limit, PollListViewModel.activePageSize)
        XCTAssertEqual(vm.polls(active: true).count, 20)
        // 同票は同じ順位で、次は飛ぶ。
        let ranks = vm.ranks(of: vm.polls(active: true))
        XCTAssertEqual(ranks["a0"], 1)
        XCTAssertEqual(ranks["a1"], 1)
        XCTAssertEqual(ranks["a2"], 3)
        XCTAssertEqual(ranks["a19"], 19)

        // 続きも今の並びで読む。
        await vm.loadMoreActive()
        XCTAssertEqual(fake.activePageCalls.last?.offset, 20)
        XCTAssertEqual(fake.activePageCalls.last?.sort, PollListSort(key: .votes, ascending: false))

        await vm.changeFeed(.endingToday)
        XCTAssertEqual(fake.activePageCalls.last?.sort, PollListSort(key: .deadline, ascending: true))
        // 終了タブの並びは別に持つ。
        XCTAssertEqual(vm.pastSort, .pastDefault)
    }

    func testSameFeedDoesNotReload() async {
        let fake = FakeCommunityVoting()
        fake.pollsByStatus["active"] = [makePoll(id: "p1", active: true)]
        let vm = PollListViewModel(voting: fake)
        await vm.load(active: true)

        await vm.changeFeed(.hot)

        XCTAssertEqual(fake.activePageCalls.count, 1)
    }

    func testFailedFeedChangeGoesBackToTheShownFeed() async {
        let fake = FakeCommunityVoting()
        fake.pollsByStatus["active"] = [makePoll(id: "p1", active: true)]
        let vm = PollListViewModel(voting: fake)
        await vm.load(active: true)

        fake.shouldThrow = true
        await vm.changeFeed(.ranking)

        XCTAssertEqual(vm.feed, .hot)
        XCTAssertEqual(vm.shownFeed, .hot)
        XCTAssertEqual(vm.polls(active: true).map(\.id), ["p1"])
    }

    func testCreatedPollHasNoRankUntilReload() async {
        let fake = FakeCommunityVoting()
        fake.pollsByStatus["active"] = [makePoll(id: "p1", active: true, votes: 2), makePoll(id: "p2", active: true, votes: 1)]
        let vm = PollListViewModel(voting: fake)
        await vm.changeFeed(.ranking)

        vm.insertCreated(makePoll(id: "new", active: true))

        XCTAssertEqual(vm.ranks(of: vm.polls(active: true)), ["p1": 1, "p2": 2])
    }

    func testEndingTodaySplitsAtFourInTheMorning() async {
        // 2026-12-25 12:00 JST。
        let now = Date(timeIntervalSince1970: 1_798_167_600)
        func poll(_ id: String, _ hours: Double) -> Poll {
            Poll(id: id, title: id, description: nil, targetType: .song, createdBy: nil, createdAt: now,
                 endsAt: now.addingTimeInterval(hours * 3600), status: "active", totalVotes: 0, entryCount: 0,
                 candidateScope: .all, scopeBrandIds: nil, scopeEntityIds: nil, topEntityId: nil)
        }
        let fake = FakeCommunityVoting()
        fake.countsToReturn = PollCounts(active: 205, past: 0)
        // 16 時間後は翌朝 4:00 ちょうど (今日のぶん)、17 時間後は 5:00 (24 時間を切っていても明日)。
        fake.pollsByStatus["active"] = [poll("a", 1), poll("b", 16), poll("c", 17), poll("d", 60)]
        let vm = PollListViewModel(voting: fake)
        await vm.load(active: true)
        XCTAssertEqual(vm.activeCount(now: now).count, 205)

        await vm.changeFeed(.endingToday)

        let split = vm.splitByToday(vm.polls(active: true), now: now)
        XCTAssertEqual(split.today.map(\.id), ["a", "b"])
        XCTAssertEqual(split.later.map(\.id), ["c", "d"])
        XCTAssertEqual(vm.activeCount(now: now).count, 2)
        XCTAssertFalse(vm.activeCount(now: now).isPartial)
    }

    func testPastSortGoesBackToNewestMonthOnly() async {
        let fake = FakeCommunityVoting()
        fake.monthsToReturn = [
            PollMonth(month: "2026-10", label: "2026.10", count: 1),
            PollMonth(month: "2026-09", label: "2026.09", count: 2),
        ]
        let vm = PollListViewModel(voting: fake)
        await vm.load(active: false)
        await vm.loadMorePast()
        XCTAssertEqual(vm.pastSections.count, 2)
        XCTAssertEqual(vm.totalCount(active: false), 3)

        await vm.changePastSortKey(.votes)
        XCTAssertEqual(vm.pastSections.map(\.id), ["2026-10"])
        XCTAssertEqual(fake.pastPollSorts.last, PollListSort(key: .votes, ascending: false))

        // 軸を変えたら向きは多い順・新しい順に戻る。
        await vm.changePastSortAscending(true)
        XCTAssertEqual(fake.pastPollSorts.last, PollListSort(key: .votes, ascending: true))
        await vm.changePastSortKey(.created)
        XCTAssertEqual(fake.pastPollSorts.last, PollListSort(key: .created, ascending: false))
    }

    func testActiveTotalCountComesFromServerAndIsNilWhenUnavailable() async {
        let fake = FakeCommunityVoting()
        fake.pollsByStatus["active"] = [makePoll(id: "p1", active: true)]
        let vm = PollListViewModel(voting: fake)

        await vm.load(active: true)
        XCTAssertNil(vm.totalCount(active: true))
        XCTAssertNil(vm.loadError)

        fake.countsToReturn = PollCounts(active: 37, past: 120)
        await vm.load(active: true)
        XCTAssertEqual(vm.totalCount(active: true), 37)

        vm.insertCreated(makePoll(id: "new", active: true))
        XCTAssertEqual(vm.totalCount(active: true), 38)
    }

    func testInsertCreatedPrependsActivePoll() async {
        let fake = FakeCommunityVoting()
        fake.pollsByStatus["active"] = [makePoll(id: "p1", active: true)]
        let vm = PollListViewModel(voting: fake)
        await vm.load(active: true)

        vm.insertCreated(makePoll(id: "new", active: true))

        XCTAssertEqual(vm.polls(active: true).map(\.id), ["new", "p1"])
    }

    // MARK: - カテゴリの絞り込み

    private func makePoll(id: String, target: PollTargetType, category: String?) -> Poll {
        Poll(id: id, title: "お題\(id)", description: nil, targetType: target,
             createdBy: "u1", createdAt: Date(), endsAt: Date().addingTimeInterval(86400),
             status: "active", totalVotes: 0, entryCount: 0,
             candidateScope: .all, scopeBrandIds: nil, scopeEntityIds: nil, topEntityId: nil, category: category)
    }

    func testCategoryFilterAsksServerAndReloadsFromTop() async {
        let fake = FakeCommunityVoting()
        fake.pollsByStatus["active"] = [
            makePoll(id: "s1", target: .song, category: "mood"),
            makePoll(id: "s2", target: .song, category: "feel"),
            makePoll(id: "i1", target: .idol, category: "looks"),
        ]
        let vm = PollListViewModel(voting: fake)
        await vm.load(active: true)
        XCTAssertEqual(vm.filterLabel, "すべて")

        await vm.changeCategoryFilter("mood")
        XCTAssertEqual(fake.categoryCalls.last, "mood")
        XCTAssertEqual(vm.polls(active: true).map(\.id), ["s1"])
        XCTAssertEqual(vm.filterLabel, "聴きたい場面")
        // 絞っているときの件数は読んだ件数 (件数の口は絞りを知らない)。
        XCTAssertEqual(vm.totalCount(active: true), 1)

        await vm.changeCategoryFilter(nil)
        XCTAssertEqual(fake.categoryCalls.last, .some(nil))
        XCTAssertEqual(vm.polls(active: true).count, 3)
    }

    func testKindFilterDropsCategoryOfOtherFamily() async {
        let fake = FakeCommunityVoting()
        let vm = PollListViewModel(voting: fake)
        await vm.changeCategoryFilter("looks")

        // アイドル系どうし (アイドル→ペア) なら選んだまま。
        await vm.changeKindFilter(.pair)
        XCTAssertEqual(vm.categoryFilter, "looks")
        XCTAssertEqual(vm.filterLabel, "ペア · 外見")
        XCTAssertEqual(vm.categoryGroups.count, 1)

        // 曲系に変えたら外して読み直す。
        await vm.changeKindFilter(.song)
        XCTAssertNil(vm.categoryFilter)
        XCTAssertEqual(fake.categoryCalls.last, .some(nil))

        await vm.changeKindFilter(nil)
        XCTAssertEqual(vm.categoryGroups.count, 2, "種類を選んでいなければアイドル系・曲系の両方")
    }

    func testInsertCreatedSkipsPollOutsideCategoryFilter() async {
        let vm = PollListViewModel(voting: FakeCommunityVoting())
        await vm.changeCategoryFilter("season")
        vm.insertCreated(makePoll(id: "other", target: .song, category: "mood"))
        vm.insertCreated(makePoll(id: "same", target: .song, category: "season"))
        XCTAssertEqual(vm.polls(active: true).map(\.id), ["same"])
    }
}
