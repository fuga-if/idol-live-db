import XCTest
@testable import ImasLiveDB

/// みんなの投票 v2 (種類・主役・順位を伏せる・投票者の属性) の iOS 側の配線。規則そのものはコアのテストが見る。
@MainActor
final class PollV2Tests: XCTestCase {

    private func decoder() -> JSONDecoder {
        let dec = JSONDecoder()
        dec.keyDecodingStrategy = .convertFromSnakeCase
        dec.dateDecodingStrategy = .secondsSince1970
        return dec
    }

    private func pollJSON(target: String, extra: String = "") -> String {
        """
        {"id":"p1","title":"t","description":null,"target_type":"\(target)","created_by":null,
         "created_at":1764547200,"ends_at":4102444800,"status":"active","total_votes":3,"entry_count":2,
         "candidate_scope":"all","scope_brand_ids":null,"scope_entity_ids":null,"top_entity_id":null\(extra)}
        """
    }

    func testNewKindsDecodeAndUnknownFallsBackToSong() throws {
        for (wire, expected) in [("pair", PollTargetType.pair), ("event", .event), ("show", .show),
                                 ("performance", .performance), ("song", .song), ("nope", .song)] {
            let poll = try decoder().decode(Poll.self, from: Data(pollJSON(target: wire).utf8))
            XCTAssertEqual(poll.targetType, expected, wire)
        }
    }

    func testSubjectAndHideInterimDecode() throws {
        let poll = try decoder().decode(Poll.self, from: Data(pollJSON(
            target: "song", extra: #","subject_type":"idol","subject_id":"saki","hide_interim":true"#).utf8))
        XCTAssertEqual(poll.subject, PollSubject(kind: .idol, id: "saki"))
        XCTAssertEqual(poll.subject?.queryKey, "idol:saki")
        XCTAssertEqual(poll.hideInterim, true)

        // 古いサーバ (キーなし) は主役なし・伏せない。
        let old = try decoder().decode(Poll.self, from: Data(pollJSON(target: "idol").utf8))
        XCTAssertNil(old.subject)
        XCTAssertNil(old.hideInterim)
    }

    // MARK: - カテゴリ

    func testCategoryDecodesAndIsReadByCore() throws {
        let poll = try decoder().decode(Poll.self, from: Data(pollJSON(target: "song", extra: #","category":"mood""#).utf8))
        XCTAssertEqual(poll.category, "mood")
        XCTAssertEqual(poll.categoryOption?.label, "聴きたい場面")
        // 古いサーバ・未分類は nil。種類に合わない値も未分類として読む。
        XCTAssertNil(try decoder().decode(Poll.self, from: Data(pollJSON(target: "song").utf8)).category)
        let mismatched = try decoder().decode(Poll.self, from: Data(pollJSON(target: "idol", extra: #","category":"mood""#).utf8))
        XCTAssertNil(mismatched.categoryOption)
    }

    func testCategoryGroupsSplitIdolAndSongFamilies() {
        let groups = PollCategoryGroup.groups(for: PollTargetType.inCreateOrder)
        XCTAssertEqual(groups.count, 2)
        XCTAssertEqual(Set(groups.flatMap(\.targets)), Set(PollTargetType.inCreateOrder))
        let idol = groups.first { $0.targets.contains(.idol) }
        XCTAssertEqual(Set(idol?.targets ?? []), [.idol, .unit, .pair])
        XCTAssertEqual(idol?.options.count, 6)
        XCTAssertEqual(PollCategoryGroup.groups(for: [.unit]).first?.options.map(\.wire),
                       pollCategoryOptions(target: .idol).map(\.wire))
    }

    func testDetailVotesHiddenDecodes() throws {
        let json = #"{"votes_hidden":true,"poll":"# + pollJSON(target: "song") + #","entries":[],"my_vote_count":0}"#
        let detail = try decoder().decode(PollDetail.self, from: Data(json.utf8))
        XCTAssertTrue(detail.isVotesHidden)
    }

    func testMetaComesFromCore() {
        XCTAssertEqual(PollTargetType.pair.label, "ペア")
        XCTAssertEqual(PollTargetType.performance.meta.imprint, "SETLIST")
        XCTAssertEqual(PollTargetType.inCreateOrder.count, 7)
        XCTAssertEqual(PollTargetType.show.meta.wire, "show")
    }

    private func hiddenPoll() -> Poll {
        Poll(id: "p1", title: "伏せ", description: nil, targetType: .idol,
             createdBy: nil, createdAt: Date(), endsAt: Date().addingTimeInterval(86400),
             status: "active", totalVotes: 2, entryCount: 2,
             candidateScope: .all, scopeBrandIds: nil, scopeEntityIds: nil, topEntityId: nil,
             hideInterim: true)
    }

    func testHiddenVoteKeepsEntityOrderAndZeroCounts() async {
        let fake = FakeCommunityVoting()
        fake.detailToReturn = PollDetail(
            poll: hiddenPoll(),
            entries: [PollEntry(entityId: "a", voteCount: 0, hasUserVoted: false),
                      PollEntry(entityId: "b", voteCount: 0, hasUserVoted: false)],
            myVoteCount: 0, votesHidden: true)
        fake.voteResultByEntity["b"] = PollVoteResult(entityId: "b", voteCount: 5, myVoteCount: 1)
        let vm = PollDetailViewModel(pollId: "p1", voting: fake, attrsProvider: { nil })
        await vm.load()
        await vm.vote(entityId: "b")

        XCTAssertTrue(vm.isVotesHidden)
        XCTAssertEqual(vm.detail?.entries.map(\.entityId), ["a", "b"])
        XCTAssertEqual(vm.detail?.entries.map(\.voteCount), [0, 0])
        XCTAssertEqual(vm.detail?.entries.last?.hasUserVoted, true)

        // 取り消しても伏せたお題の候補は消えない (ほかの人の票が見えないため)。
        await vm.unvote(entityId: "b")
        XCTAssertEqual(vm.detail?.entries.map(\.entityId), ["a", "b"])
    }

    // MARK: - 投票したら見えるお題 (reveal_on_vote)

    private func revealPoll(endsIn: TimeInterval = 86400) -> Poll {
        Poll(id: "p1", title: "投票したら見える", description: nil, targetType: .idol,
             createdBy: nil, createdAt: Date(), endsAt: Date().addingTimeInterval(endsIn),
             status: "active", totalVotes: 7, entryCount: 3,
             candidateScope: .all, scopeBrandIds: nil, scopeEntityIds: nil, topEntityId: nil,
             hideInterim: true, revealOnVote: true)
    }

    private func revealDetail(_ votes: [(String, Int, Bool)], hidden: Bool, endsIn: TimeInterval = 86400) -> PollDetail {
        PollDetail(poll: revealPoll(endsIn: endsIn),
                   entries: votes.map { PollEntry(entityId: $0.0, voteCount: $0.1, hasUserVoted: $0.2) },
                   myVoteCount: votes.filter { $0.2 }.count, votesHidden: hidden ? true : nil)
    }

    func testRevealOnVoteDecodesAndOldServerIsNil() throws {
        let poll = try decoder().decode(Poll.self, from: Data(pollJSON(
            target: "idol", extra: #","hide_interim":true,"reveal_on_vote":true"#).utf8))
        XCTAssertEqual(poll.revealOnVote, true)
        XCTAssertNil(try decoder().decode(Poll.self, from: Data(pollJSON(target: "idol").utf8)).revealOnVote)
    }

    func testVisibilityFormDefaultsToAfterVoting() {
        let form = pollVisibilityForm()
        XCTAssertEqual(form.options.map(\.label), ["いつでも", "投票したあと", "締切のあと"])
        let first = form.options[Int(form.defaultIndex)]
        XCTAssertTrue(first.hideInterim)
        XCTAssertTrue(first.revealOnVote)
    }

    /// 1 票入れると詳細を読み直して票数が開き、全部取り消すと伏せた形に戻る。
    func testVotingOpensStandingsAndUnvotingAllHidesThem() async {
        let fake = FakeCommunityVoting()
        fake.detailToReturn = revealDetail([("a", 0, false), ("b", 0, false), ("c", 0, false)], hidden: true)
        fake.voteResultByEntity["b"] = PollVoteResult(entityId: "b", voteCount: 0, myVoteCount: 1)
        let vm = PollDetailViewModel(pollId: "p1", voting: fake, attrsProvider: { nil })
        await vm.load()
        XCTAssertTrue(vm.myStandings.isEmpty)
        XCTAssertEqual(vm.interimNotice?.chip, "投票すると順位が見える")

        fake.detailToReturn = revealDetail([("a", 4, false), ("b", 3, true), ("c", 1, false)], hidden: false)
        await vm.vote(entityId: "b")
        XCTAssertFalse(vm.isVotesHidden)
        XCTAssertEqual(vm.myStandings.map(\.entityId), ["b"])
        XCTAssertEqual(vm.myStandings.first?.rank, 2)
        XCTAssertEqual(vm.myStandings.first?.voteCount, 3)
        XCTAssertEqual(vm.interimNotice?.chip, "順位は投票した人だけ")
        XCTAssertNil(vm.interimNotice?.listNote)
        XCTAssertTrue(vm.isInterimSecret, "見えていても、結果の画像は締切まで出さない")

        fake.detailToReturn = revealDetail([("a", 0, false), ("b", 0, false), ("c", 0, false)], hidden: true)
        await vm.unvote(entityId: "b")
        XCTAssertTrue(vm.isVotesHidden)
        XCTAssertTrue(vm.myStandings.isEmpty)
    }

    /// 投票の応答は票数を 0 で返す。読み直せなかったときも、見えている数を 0 にしない。
    func testRevealKeepsCountsWhenReloadFails() async {
        let fake = FakeCommunityVoting()
        fake.detailToReturn = revealDetail([("a", 4, true), ("b", 3, false)], hidden: false)
        fake.voteResultByEntity["b"] = PollVoteResult(entityId: "b", voteCount: 0, myVoteCount: 2)
        fake.unvoteResultByEntity["b"] = PollVoteResult(entityId: "b", voteCount: 0, myVoteCount: 1)
        fake.unvoteResultByEntity["a"] = PollVoteResult(entityId: "a", voteCount: 0, myVoteCount: 0)
        let vm = PollDetailViewModel(pollId: "p1", voting: fake, attrsProvider: { nil })
        await vm.load()
        fake.detailToReturn = nil

        await vm.vote(entityId: "b")
        XCTAssertEqual(vm.detail?.entries.map(\.voteCount), [4, 4])
        await vm.unvote(entityId: "b")
        XCTAssertEqual(vm.detail?.entries.map(\.voteCount), [4, 3])
        await vm.unvote(entityId: "a")
        XCTAssertTrue(vm.isVotesHidden)
        XCTAssertEqual(vm.detail?.entries.map(\.voteCount), [0, 0])
    }

    /// 締切後は投票していない人にも見える。札は出さず、結果の画像も出せる。
    func testRevealPollIsOrdinaryAfterClose() async {
        let fake = FakeCommunityVoting()
        fake.detailToReturn = revealDetail([("a", 4, false), ("b", 3, true)], hidden: false, endsIn: -60)
        let vm = PollDetailViewModel(pollId: "p1", voting: fake, attrsProvider: { nil })
        await vm.load()
        XCTAssertNil(vm.interimNotice)
        XCTAssertFalse(vm.isInterimSecret)
        XCTAssertEqual(vm.myStandings.first?.rank, 2)
    }

    /// 投票した人に見せるお題でなければ、投票のたびに読み直さない (今までどおり応答で書き換える)。
    func testOrdinaryPollDoesNotReloadAfterVoting() async {
        let fake = FakeCommunityVoting()
        fake.detailToReturn = PollDetail(poll: hiddenPoll(), entries: [], myVoteCount: 0, votesHidden: true)
        let vm = PollDetailViewModel(pollId: "p1", voting: fake, attrsProvider: { nil })
        await vm.load()
        await vm.vote(entityId: "a")
        XCTAssertEqual(fake.detailCalls, 1)
    }

    func testVoteSendsAttrsFromProvider() async {
        let fake = FakeCommunityVoting()
        fake.detailToReturn = PollDetail(poll: hiddenPoll(), entries: [], myVoteCount: 0)
        let vm = PollDetailViewModel(pollId: "p1", voting: fake, attrsProvider: { #"{"gender":"female"}"# })
        await vm.load()
        await vm.vote(entityId: "x")
        XCTAssertEqual(fake.voteAttrs, [#"{"gender":"female"}"#])
    }

    func testTrayFollowsCore() async {
        let fake = FakeCommunityVoting()
        fake.detailToReturn = PollDetail(poll: hiddenPoll(), entries: [], myVoteCount: 1)
        let vm = PollDetailViewModel(pollId: "p1", voting: fake, attrsProvider: { nil })
        await vm.load()
        XCTAssertEqual(vm.tray?.used, 1)
        XCTAssertEqual(vm.tray?.remainingLabel, "残り 2 票")
        XCTAssertEqual(vm.tray?.canAddCandidate, true)
    }

    func testSegmentsAreReadOnlyAfterClose() async {
        let fake = FakeCommunityVoting()
        fake.segmentsJSON = #"{"total_voters":0,"answered_voters":0,"axes":[]}"#
        fake.detailToReturn = PollDetail(poll: hiddenPoll(), entries: [], myVoteCount: 0)
        let vm = PollDetailViewModel(pollId: "p1", voting: fake, attrsProvider: { nil })
        await vm.load()
        await vm.loadSegments()
        XCTAssertNil(vm.segmentsJSON, "開催中は読まない (サーバは 409)")
    }
}
