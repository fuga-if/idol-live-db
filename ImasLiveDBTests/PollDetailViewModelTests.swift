import XCTest
@testable import ImasLiveDB

/// `CommunityVoting` のフェイク。注入して ViewModel の投票ロジックを単体検証する。
/// @MainActor にして状態アクセスを直列化 (テストも @MainActor)。
@MainActor
final class FakeCommunityVoting: CommunityVoting {
    var detailToReturn: PollDetail?
    private(set) var detailCalls = 0
    var pollsByStatus: [String: [Poll]] = [:]
    var voteResultByEntity: [String: PollVoteResult] = [:]
    var unvoteResultByEntity: [String: PollVoteResult] = [:]
    var shouldThrow = false
    private(set) var voteCalls: [String] = []
    private(set) var unvoteCalls: [String] = []

    enum FakeError: Error { case boom }

    func polls(status: String) async throws -> [Poll] {
        if shouldThrow { throw FakeError.boom }
        return pollsByStatus[status] ?? []
    }

    private(set) var activePageCalls: [(offset: Int, limit: Int, sort: PollListSort)] = []
    /// 一覧の読み込みに渡されたカテゴリ (開催中・終了の順に)。
    private(set) var categoryCalls: [String?] = []

    /// `pollsByStatus["active"]` を offset/limit で切って返す (サーバの LIMIT/OFFSET と同じ)。
    /// 並べるのはサーバなので、フェイクは受け取った並びを記録するだけで中身は並べ替えない。
    func activePolls(offset: Int, limit: Int, sort: PollListSort, category: String?) async throws -> [Poll] {
        if shouldThrow { throw FakeError.boom }
        activePageCalls.append((offset, limit, sort))
        categoryCalls.append(category)
        let all = (pollsByStatus["active"] ?? []).filter { category == nil || $0.category == category }
        guard offset < all.count else { return [] }
        return Array(all[offset..<min(all.count, offset + limit)])
    }

    var monthsToReturn: [PollMonth] = []
    var pastPollsByMonth: [String: [Poll]] = [:]
    private(set) var pastPollMonthCalls: [String] = []
    private(set) var pastPollSorts: [PollListSort] = []
    var countsToReturn: PollCounts?

    func pollMonths() async throws -> [PollMonth] {
        if shouldThrow { throw FakeError.boom }
        return monthsToReturn
    }

    func pastPolls(month: String, offset: Int, limit: Int, sort: PollListSort, category: String?) async throws -> [Poll] {
        if shouldThrow { throw FakeError.boom }
        pastPollMonthCalls.append(month)
        pastPollSorts.append(sort)
        categoryCalls.append(category)
        let all = (pastPollsByMonth[month] ?? []).filter { category == nil || $0.category == category }
        return Array(all.dropFirst(offset).prefix(limit))
    }

    func pollCounts() async throws -> PollCounts {
        if shouldThrow { throw FakeError.boom }
        guard let countsToReturn else { throw FakeError.boom }
        return countsToReturn
    }

    func poll(id: String) async throws -> PollDetail {
        if shouldThrow { throw FakeError.boom }
        guard let d = detailToReturn else { throw FakeError.boom }
        detailCalls += 1
        return d
    }

    func pollAchievements(entityId: String) async throws -> [PollAchievement] { [] }

    func pollCreateQuota() async throws -> PollCreateQuota {
        PollCreateQuota(used: 0, limit: 5, remaining: 5, resetAt: "2026-11-26T00:00:00.000Z")
    }

    var createPollResult: Poll?
    private(set) var createPollCalls: [(scope: PollCandidateScope, brandIds: [String]?, entityIds: [String]?, category: String?)] = []

    func createPoll(
        title: String,
        description: String?,
        targetType: PollTargetType,
        days: Int,
        candidateScope: PollCandidateScope,
        scopeBrandIds: [String]?,
        scopeEntityIds: [String]?,
        subject: PollSubject?,
        hideInterim: Bool,
        revealOnVote: Bool,
        category: String?
    ) async throws -> Poll {
        if shouldThrow { throw FakeError.boom }
        createPollCalls.append((candidateScope, scopeBrandIds, scopeEntityIds, category))
        if let r = createPollResult { return r }
        throw FakeError.boom
    }

    private(set) var voteAttrs: [String?] = []

    func votePoll(pollId: String, entityId: String, attrsJson: String?) async throws -> PollVoteResult {
        if shouldThrow { throw FakeError.boom }
        voteCalls.append(entityId)
        voteAttrs.append(attrsJson)
        return voteResultByEntity[entityId] ?? PollVoteResult(entityId: entityId, voteCount: 1, myVoteCount: 1)
    }

    func unvotePoll(pollId: String, entityId: String) async throws -> PollVoteResult {
        if shouldThrow { throw FakeError.boom }
        unvoteCalls.append(entityId)
        return unvoteResultByEntity[entityId] ?? PollVoteResult(entityId: entityId, voteCount: 0, myVoteCount: 0)
    }

    func deletePoll(id: String) async throws {
        if shouldThrow { throw FakeError.boom }
    }

    private(set) var rateCalls: [PollRating?] = []
    private(set) var moderateCalls: [(id: String, status: String)] = []

    func ratePoll(id: String, rating: PollRating?) async throws {
        if shouldThrow { throw FakeError.boom }
        rateCalls.append(rating)
    }

    func moderatePoll(id: String, status: String) async throws {
        if shouldThrow { throw FakeError.boom }
        moderateCalls.append((id, status))
    }

    var xPostedAt = Date(timeIntervalSince1970: 1_798_435_500)
    private(set) var xPostedCalls: [Bool] = []

    func setPollXPosted(id: String, posted: Bool) async throws -> Date? {
        if shouldThrow { throw FakeError.boom }
        xPostedCalls.append(posted)
        return posted ? xPostedAt : nil
    }

    var subjectPolls: [Poll] = []
    private(set) var subjectCalls: [(keys: [String], includeEnded: Bool)] = []

    func pollsBySubjects(keys: [String], includeEnded: Bool) async throws -> [Poll] {
        if shouldThrow { throw FakeError.boom }
        subjectCalls.append((keys, includeEnded))
        return subjectPolls
    }

    var segmentsJSON: String?

    func pollSegmentsJSON(id: String) async throws -> String {
        guard let segmentsJSON else { throw FakeError.boom }
        return segmentsJSON
    }
}

@MainActor
final class PollDetailViewModelTests: XCTestCase {

    private func makePoll(
        targetType: PollTargetType = .song,
        scope: PollCandidateScope = .all,
        brandIds: [String]? = nil,
        entityIds: [String]? = nil
    ) -> Poll {
        Poll(id: "p1", title: "好きな曲", description: nil, targetType: targetType,
             createdBy: "u1", createdAt: Date(), endsAt: Date().addingTimeInterval(86400),
             status: "active", totalVotes: 1, entryCount: 1,
             candidateScope: scope, scopeBrandIds: brandIds, scopeEntityIds: entityIds, topEntityId: nil)
    }

    func testVoteAppliesOptimisticUpdate() async {
        let fake = FakeCommunityVoting()
        fake.detailToReturn = PollDetail(
            poll: makePoll(),
            entries: [PollEntry(entityId: "s1", voteCount: 1, hasUserVoted: false)],
            myVoteCount: 0)
        fake.voteResultByEntity["s1"] = PollVoteResult(entityId: "s1", voteCount: 2, myVoteCount: 1)
        let vm = PollDetailViewModel(pollId: "p1", voting: fake)
        await vm.load()

        await vm.vote(entityId: "s1")

        let entry = vm.detail?.entries.first { $0.entityId == "s1" }
        XCTAssertEqual(entry?.voteCount, 2)
        XCTAssertEqual(entry?.hasUserVoted, true)
        XCTAssertEqual(vm.remaining, 2)
        XCTAssertEqual(fake.voteCalls, ["s1"])
        XCTAssertNil(vm.errorMessage)
    }

    func testRatingTogglesAndBadMarksReported() async {
        let fake = FakeCommunityVoting()
        fake.detailToReturn = PollDetail(poll: makePoll(), entries: [], myVoteCount: 0)
        let vm = PollDetailViewModel(pollId: "p1", voting: fake)
        await vm.load()
        XCTAssertEqual(vm.moderation(isAdmin: false)?.showsRating, true)
        XCTAssertNil(vm.moderation(isAdmin: false)?.rating)

        _ = await vm.rate(.good, isAdmin: false)
        XCTAssertEqual(vm.moderation(isAdmin: false)?.rating, .good)
        _ = await vm.rate(.bad, isAdmin: false)
        XCTAssertEqual(vm.moderation(isAdmin: false)?.rating, .bad)
        XCTAssertEqual(vm.detail?.poll.reportedByMe, true)
        XCTAssertEqual(vm.moderation(isAdmin: false)?.notice?.kind, .bad)
        _ = await vm.rate(.bad, isAdmin: false)
        XCTAssertNil(vm.moderation(isAdmin: false)?.rating)
        XCTAssertEqual(vm.detail?.poll.reportedByMe, false)
        XCTAssertEqual(fake.rateCalls, [.good, .bad, nil])
    }

    func testXPostedMarkIsSetAndCleared() async {
        let fake = FakeCommunityVoting()
        fake.detailToReturn = PollDetail(poll: makePoll(), entries: [], myVoteCount: 0)
        let vm = PollDetailViewModel(pollId: "p1", voting: fake)
        await vm.load()
        XCTAssertNil(vm.poll?.xPostedAt)

        let marked = await vm.setXPosted(true)
        XCTAssertTrue(marked)
        XCTAssertEqual(vm.poll?.xPostedAt, fake.xPostedAt)
        // 通信に失敗したら印は変えない。
        fake.shouldThrow = true
        let failed = await vm.setXPosted(false)
        XCTAssertFalse(failed)
        XCTAssertEqual(vm.poll?.xPostedAt, fake.xPostedAt)
        fake.shouldThrow = false
        let cleared = await vm.setXPosted(false)
        XCTAssertTrue(cleared)
        XCTAssertNil(vm.poll?.xPostedAt)
        XCTAssertEqual(fake.xPostedCalls, [true, false])
    }

    func testRatingFailureKeepsState() async {
        let fake = FakeCommunityVoting()
        fake.detailToReturn = PollDetail(poll: makePoll(), entries: [], myVoteCount: 0)
        let vm = PollDetailViewModel(pollId: "p1", voting: fake)
        await vm.load()
        fake.shouldThrow = true

        let ok = await vm.rate(.bad, isAdmin: false)

        XCTAssertFalse(ok)
        XCTAssertNotNil(vm.moderationErrorMessage)
        XCTAssertNil(vm.moderation(isAdmin: false)?.rating)
    }

    func testVoteErrorSetsMessage() async {
        let fake = FakeCommunityVoting()
        fake.detailToReturn = PollDetail(poll: makePoll(), entries: [], myVoteCount: 0)
        let vm = PollDetailViewModel(pollId: "p1", voting: fake)
        await vm.load()

        fake.shouldThrow = true
        await vm.vote(entityId: "s1")

        XCTAssertNotNil(vm.errorMessage)
    }

    func testUnvoteRemovesEntryWhenZero() async {
        let fake = FakeCommunityVoting()
        fake.detailToReturn = PollDetail(
            poll: makePoll(),
            entries: [PollEntry(entityId: "s1", voteCount: 1, hasUserVoted: true)],
            myVoteCount: 1)
        fake.unvoteResultByEntity["s1"] = PollVoteResult(entityId: "s1", voteCount: 0, myVoteCount: 0)
        let vm = PollDetailViewModel(pollId: "p1", voting: fake)
        await vm.load()

        await vm.unvote(entityId: "s1")

        XCTAssertTrue(vm.detail?.entries.isEmpty ?? false)
        XCTAssertEqual(vm.remaining, 3)
        XCTAssertEqual(fake.unvoteCalls, ["s1"])
    }

    func testManualScopeKeepsZeroVoteEntryAfterUnvote() async {
        // manual スコープでは取消で 0 票になっても候補は消えない (候補リストとして残す)。
        let fake = FakeCommunityVoting()
        let manualPoll = makePoll(
            scope: .manual,
            entityIds: ["s1", "s2"]
        )
        fake.detailToReturn = PollDetail(
            poll: manualPoll,
            entries: [
                PollEntry(entityId: "s1", voteCount: 1, hasUserVoted: true),
                PollEntry(entityId: "s2", voteCount: 0, hasUserVoted: false),
            ],
            myVoteCount: 1)
        fake.unvoteResultByEntity["s1"] = PollVoteResult(entityId: "s1", voteCount: 0, myVoteCount: 0)
        let vm = PollDetailViewModel(pollId: "p1", voting: fake)
        await vm.load()

        await vm.unvote(entityId: "s1")

        // s1 が削除されず 0 票で残っていること
        XCTAssertEqual(vm.detail?.entries.count, 2)
        XCTAssertEqual(vm.detail?.entries.first { $0.entityId == "s1" }?.voteCount, 0)
        XCTAssertEqual(vm.detail?.entries.first { $0.entityId == "s1" }?.hasUserVoted, false)
    }

    func testPollCandidateScopeDecodesUnknownAsAll() throws {
        // 未知のスコープ文字列が来ても .all にフォールバック (前方互換)
        let json = "\"future_scope\"".data(using: .utf8)!
        let scope = try JSONDecoder().decode(PollCandidateScope.self, from: json)
        XCTAssertEqual(scope, .all)
    }

    func testVoteForEntitiesAppendsAndSortsDescending() async {
        let fake = FakeCommunityVoting()
        fake.detailToReturn = PollDetail(
            poll: makePoll(),
            entries: [PollEntry(entityId: "s1", voteCount: 5, hasUserVoted: false)],
            myVoteCount: 0)
        fake.voteResultByEntity["s2"] = PollVoteResult(entityId: "s2", voteCount: 1, myVoteCount: 1)
        fake.voteResultByEntity["s3"] = PollVoteResult(entityId: "s3", voteCount: 1, myVoteCount: 2)
        let vm = PollDetailViewModel(pollId: "p1", voting: fake)
        await vm.load()

        await vm.voteForEntities(["s2", "s3"])

        XCTAssertEqual(vm.detail?.entries.count, 3)
        // 票数降順なので先頭は 5 票の s1。
        XCTAssertEqual(vm.detail?.entries.first?.entityId, "s1")
        XCTAssertEqual(Set(vm.detail?.entries.map(\.entityId) ?? []), ["s1", "s2", "s3"])
        XCTAssertEqual(vm.remaining, 1) // myVoteCount 2 → 残り1
        XCTAssertEqual(fake.voteCalls, ["s2", "s3"])
    }

    /// 一覧 (選択肢) がまだ読めていないときに決定しても、選択済みのまま返ってきた票は取り消さない。
    /// 以前は選択肢に無い id を渡さず、投票済みの票が黙って取り消されていた (RedTeam H-1)。
    func testPickerDecisionKeepsVotesNotInTheLoadedChoices() async {
        let fake = FakeCommunityVoting()
        fake.detailToReturn = PollDetail(
            poll: makePoll(targetType: .idol),
            entries: [PollEntry(entityId: "i1", voteCount: 3, hasUserVoted: true)],
            myVoteCount: 1)
        let vm = PollDetailViewModel(pollId: "p1", voting: fake)
        await vm.load()

        // ピッカーは i1 を選択済みで開き、そのまま i2 を足して決定。選択肢の一覧はまだ空。
        await vm.applyPickerSelection(["i1", "i2"], ordered: [])

        XCTAssertEqual(fake.unvoteCalls, [])
        XCTAssertEqual(fake.voteCalls, ["i2"])
    }
}
