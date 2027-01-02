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

    /// 候補を公演で決めた披露のお題は、ランキングに票の入ったもの (伏せているときは自分の票) だけを出す。
    func testShowsPollRanksOnlyVotedEntries() throws {
        let poll = try decoder().decode(Poll.self, from: Data(pollJSON(target: "performance")
            .replacingOccurrences(of: #""candidate_scope":"all""#, with: #""candidate_scope":"manual""#).utf8))
        func entry(_ id: String, _ votes: Int, mine: Bool = false) -> PollEntry {
            PollEntry(entityId: id, voteCount: votes, hasUserVoted: mine)
        }
        let entries = [entry("d1|a", 2), entry("d1|b", 1, mine: true), entry("d2|a", 0), entry("d2|c", 0)]
        let open = PollDetail(poll: poll, entries: entries, myVoteCount: 1)
        XCTAssertTrue(open.isGroupedByShow)
        XCTAssertEqual(open.rankedEntries().map(\.entityId), ["d1|a", "d1|b"])
        // 「候補の公演」に出せない候補は、票が無くても並べる。
        XCTAssertEqual(open.rankedEntries(unplaced: ["d2|c"]).map(\.entityId), ["d1|a", "d1|b", "d2|c"])
        let hidden = PollDetail(poll: poll, entries: entries.map { entry($0.entityId, 0, mine: $0.hasUserVoted) },
                                myVoteCount: 1, votesHidden: true)
        XCTAssertEqual(hidden.rankedEntries().map(\.entityId), ["d1|b"])

        // 1 曲を公演ごとに比べるお題は、票の無い候補も並べたまま。
        let oneSong = PollDetail(poll: poll, entries: [entry("d1|a", 2), entry("d2|a", 0), entry("d3|a", 0)], myVoteCount: 0)
        XCTAssertFalse(oneSong.isGroupedByShow)
        XCTAssertEqual(oneSong.rankedEntries().count, 3)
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

    private func idol(_ id: String, _ brandId: String) -> Idol {
        Idol(id: id, brandId: brandId, name: id, nameKana: nil, nameRomaji: nil, familyName: nil, givenName: nil,
             nickname: nil, color: "#\(id)", sortOrder: 0, birthday: nil, bloodType: nil, height: nil, weight: nil,
             birthPlace: nil, age: nil, bust: nil, waist: nil, hip: nil, constellation: nil, hobbies: nil,
             talents: nil, description: nil, gender: nil, handedness: nil, debutDate: nil, attribute: nil,
             aliases: nil)
    }

    /// ブランドをまたぐペアは 2 人のブランドを渡し、ブランド別ではそのブランドの子が先に出る。
    func testPairPassesBothBrandsAndLeadsWithTheBrandMember() {
        let pair = PollCandidate.pair(id: "a|b", idol("a", "gakuen"), idol("b", "sc"), subtitle: nil)
        XCTAssertNil(pair.brandId)
        XCTAssertEqual(pair.countedBrandIds, ["gakuen", "sc"])
        XCTAssertEqual(pair.led(by: "gakuen").title, "a × b")
        XCTAssertEqual(pair.led(by: "sc").title, "b × a")
        XCTAssertEqual(pair.led(by: "sc").id, "a|b")
        XCTAssertEqual(pair.led(by: nil).title, "a × b")

        var a = PollResultShareItem(name: "a", seed: "#a"), b = PollResultShareItem(name: "b", seed: "#b")
        (a.brandId, b.brandId) = ("gakuen", "sc")
        let item = PollResultShareItem.pair(a, b)
        XCTAssertEqual(item.led(by: "gakuen").name, "a × b")
        XCTAssertEqual(item.led(by: "sc").name, "b × a")
        XCTAssertEqual(item.led(by: "sc").seed, "#b")
        XCTAssertEqual(item.led(by: "sc").partners.map(\.name), ["b", "a"])
    }
}
