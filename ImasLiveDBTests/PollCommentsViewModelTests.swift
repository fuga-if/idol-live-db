import XCTest
@testable import ImasLiveDB

/// `PollCommenting` のフェイク。メソッドとパスで応答を引く。
final class FakePollCommenting: PollCommenting, @unchecked Sendable {
    /// "GET /polls/p1/comments" → 応答。PollCommentFailure を入れると投げる。
    var responses: [String: Result<String, PollCommentFailure>] = [:]
    private(set) var sent: [PollCommentRequest] = []

    func send(_ request: PollCommentRequest) async throws -> String {
        sent.append(request)
        switch responses["\(request.method) \(request.path)"] {
        case let .success(json): return json
        case let .failure(error): throw error
        case nil: throw PollCommentFailure(status: 500, body: "")
        }
    }
}

final class MemoryHideStore: PollCommentHideStoring, @unchecked Sendable {
    var hides = PollCommentLocalHides(commentIds: [], authorPublicIds: [])
    func load() -> PollCommentLocalHides { hides }
    func save(_ hides: PollCommentLocalHides) { self.hides = hides }
}

@MainActor
final class PollCommentsViewModelTests: XCTestCase {
    private let page = """
    {"comments":[
      {"id":"c1","body":"いい曲","entityId":"s1","author":{"name":"はるかP","publicId":"u1"},"likeCount":5,"status":"published","createdAt":1790000000,"edited":false},
      {"id":"c2","body":"隠れた","entityId":"s2","author":{"name":"x","publicId":"u2"},"likeCount":0,"status":"hidden","createdAt":1790000000,"edited":false},
      {"id":"c3","body":"夜道で","entityId":"s1","author":{"name":"y","publicId":"u3"},"likeCount":1,"status":"published","createdAt":1790000000,"edited":false}
    ],"total":2,"nextOffset":null}
    """
    private let mine = """
    {"comment":null,"likedIds":[],"reportedIds":[],"votedEntityIds":["s1"],"canWrite":"ok"}
    """

    private func makeVM() -> (PollCommentsViewModel, FakePollCommenting, MemoryHideStore) {
        let api = FakePollCommenting()
        api.responses["GET /polls/p1/comments"] = .success(page)
        api.responses["GET /polls/p1/comments/me"] = .success(mine)
        let store = MemoryHideStore()
        return (PollCommentsViewModel(pollId: "p1", api: api, hideStore: store), api, store)
    }

    private let names = [PollCommentEntityName(entityId: "s1", name: "M@STERPIECE")]

    func testLoadShowsRowsAndEntry() async {
        let (vm, _, _) = makeVM()
        await vm.load(signedIn: true)
        let view = vm.section(limit: 3, signedIn: true, votedNames: names)
        XCTAssertEqual(view.rows.map(\.comment.id), ["c1", "c2", "c3"])
        XCTAssertEqual(view.rows[1].kind, .reported)
        XCTAssertEqual(view.entry.text, "M@STERPIECE に入れた理由をコメント")
        XCTAssertNil(view.seeAll)
    }

    func testInlinePutsTopCommentUnderItsEntity() async {
        let (vm, api, _) = makeVM()
        api.responses["GET /polls/p1/comments/top"] = .success("""
        {"hidden":false,"groups":[
          {"entityId":"s1","total":2,"comments":[
            {"id":"c1","body":"いい曲","entityId":"s1","author":{"name":"はるかP","publicId":"u1"},"likeCount":5,"status":"published","createdAt":1790000000,"edited":false}]}
        ]}
        """)
        XCTAssertNil(vm.inline(signedIn: true), "読む前は行の下に置かない")
        await vm.load(signedIn: true)
        await vm.loadTop()
        let view = vm.inline(signedIn: true)
        XCTAssertEqual(view?.items.first?.row?.comment.id, "c1")
        XCTAssertEqual(view?.items.first?.more, "ほか1件")
        // ♥ は行の下の分にも効く
        api.responses["PUT /poll-comments/c1/like"] = .success(#"{"liked":true,"likeCount":6}"#)
        await vm.toggleLike("c1")
        XCTAssertEqual(vm.inline(signedIn: true)?.items.first?.row?.comment.likeCount, 6)
    }

    func testInlineIsOffWhileEntitiesAreHidden() async {
        let (vm, api, _) = makeVM()
        api.responses["GET /polls/p1/comments/top"] = .success(#"{"hidden":true,"groups":[]}"#)
        await vm.load(signedIn: true)
        await vm.loadTop()
        let view = vm.inline(signedIn: true)
        XCTAssertEqual(view?.enabled, false, "順位を伏せる間はほかの人のコメントを行の下に置かない")
        XCTAssertEqual(view?.items.count, 0, "自分のコメントがなければ何も置かない")
    }

    func testBadFoldsTheCommentAndCanBeUndone() async {
        let (vm, api, _) = makeVM()
        await vm.load(signedIn: true)
        api.responses["POST /poll-comments/c1/report"] = .success(#"{"reported":true}"#)
        await vm.toggleBad("c1")
        XCTAssertEqual(api.sent.last?.jsonBody, #"{"reason":"bad"}"#)
        var row = vm.section(limit: nil, signedIn: true, votedNames: names).rows[0]
        XCTAssertEqual(row.kind, .badByMe)
        XCTAssertEqual(row.collapsedText, "Bad を付けたコメント")
        XCTAssertEqual(row.collapsedAction, "取り消す")
        api.responses["DELETE /poll-comments/c1/report"] = .success(#"{"reported":false}"#)
        await vm.toggleBad("c1")
        row = vm.section(limit: nil, signedIn: true, votedNames: names).rows[0]
        XCTAssertEqual(row.kind, .comment)
        XCTAssertTrue(row.canBad)
    }

    func testBadFailureRollsBack() async {
        let (vm, _, _) = makeVM()
        await vm.load(signedIn: true)
        await vm.toggleBad("c1")
        XCTAssertEqual(vm.section(limit: nil, signedIn: true, votedNames: names).rows[0].kind, .comment)
        XCTAssertNotNil(vm.errorMessage)
    }

    func testInlineComposeOpensOnlyWhenNothingIsWritten() async {
        let (vm, api, _) = makeVM()
        vm.openInlineCompose(entityId: "s1")
        XCTAssertFalse(vm.isInlineComposeOpen, "自分の分を読む前は開かない")
        await vm.load(signedIn: true)
        vm.openInlineCompose(entityId: "s1")
        XCTAssertTrue(vm.isInlineComposeOpen)
        XCTAssertEqual(vm.draftEntityId, "s1")
        vm.closeInlineCompose()
        XCTAssertFalse(vm.isInlineComposeOpen)
        XCTAssertEqual(vm.inlineComposeEntityId, "s1", "×では 1 行の入口に縮むだけ")

        api.responses["GET /polls/p1/comments/me"] = .success("""
        {"comment":{"id":"m1","body":"好き","entityId":"s1","author":{"name":"わたし","publicId":"me"},"likeCount":0,"status":"published","createdAt":1790000000,"edited":false},"likedIds":[],"reportedIds":[],"votedEntityIds":["s1"],"canWrite":"ok"}
        """)
        await vm.load(signedIn: true)
        XCTAssertFalse(vm.canComposeInline, "1 人 1 件なので、書いたあとは出さない")
    }

    func testSignedOutDoesNotAskForMine() async {
        let (vm, api, _) = makeVM()
        await vm.load(signedIn: false)
        XCTAssertEqual(api.sent.map(\.path), ["/polls/p1/comments"])
        XCTAssertEqual(vm.section(limit: 3, signedIn: false, votedNames: names).entry.kind, .signIn)
    }

    func testLikeIsOptimisticAndTakesServerCount() async {
        let (vm, api, _) = makeVM()
        await vm.load(signedIn: true)
        api.responses["PUT /poll-comments/c1/like"] = .success(#"{"liked":true,"likeCount":9}"#)
        await vm.toggleLike("c1")
        let row = vm.section(limit: nil, signedIn: true, votedNames: names).rows[0]
        XCTAssertTrue(row.liked)
        XCTAssertEqual(row.comment.likeCount, 9)
    }

    func testLikeFailureRollsBack() async {
        let (vm, api, _) = makeVM()
        await vm.load(signedIn: true)
        api.responses["PUT /poll-comments/c1/like"] = .failure(PollCommentFailure(status: 500, body: ""))
        await vm.toggleLike("c1")
        let row = vm.section(limit: nil, signedIn: true, votedNames: names).rows[0]
        XCTAssertFalse(row.liked)
        XCTAssertEqual(row.comment.likeCount, 5)
        XCTAssertNotNil(vm.errorMessage)
    }

    func testHideStaysOnDeviceAndRestores() async {
        let (vm, api, store) = makeVM()
        await vm.load(signedIn: true)
        let target = vm.comments[0]
        vm.hide(target, wholeAuthor: true)
        XCTAssertEqual(store.hides.authorPublicIds, ["u1"])
        let row = vm.section(limit: nil, signedIn: true, votedNames: names).rows[0]
        XCTAssertEqual(row.kind, .hiddenByMe)
        XCTAssertTrue(row.hiddenByAuthor)
        vm.restore(row)
        XCTAssertEqual(store.hides.authorPublicIds, [])
        XCTAssertFalse(api.sent.contains { $0.path.contains("hide") }, "非表示はサーバーに送らない")
    }

    func testReportRemovesFromMyScreen() async {
        let (vm, api, _) = makeVM()
        await vm.load(signedIn: true)
        api.responses["POST /poll-comments/c3/report"] = .success(#"{"reported":true}"#)
        let ok = await vm.report("c3", reason: "rivalry")
        XCTAssertTrue(ok)
        XCTAssertEqual(api.sent.last?.jsonBody, #"{"reason":"rivalry"}"#)
        XCTAssertFalse(vm.section(limit: nil, signedIn: true, votedNames: names).rows.contains { $0.comment.id == "c3" })
    }

    func testNgWordBlocksSendUntilFixed() async {
        let (vm, api, _) = makeVM()
        await vm.load(signedIn: true)
        vm.startCompose()
        XCTAssertEqual(vm.draftEntityId, "s1")
        vm.draft = "ほかの曲はにわか向け"
        api.responses["PUT /polls/p1/comment"] = .failure(
            PollCommentFailure(status: 422, body: #"{"code":"ng_word","word":"にわか"}"#))
        let sent = await vm.send()
        XCTAssertFalse(sent)
        XCTAssertFalse(vm.draftView.canSend)
        XCTAssertEqual(vm.draftView.highlights.map { Int($0.start)..<Int($0.end) }, [5..<8])
        XCTAssertEqual(vm.draftView.message, "「にわか」は使えません。ほかの曲やファンを下げる言葉は載せられません。")
        vm.draft = "夜に聴きたい"
        XCTAssertTrue(vm.draftView.canSend)
    }

    func testSendStoresMineAndWithdrawRemovesIt() async {
        let (vm, api, _) = makeVM()
        await vm.load(signedIn: true)
        vm.startCompose()
        vm.draft = "秋の夜長に"
        api.responses["PUT /polls/p1/comment"] = .success("""
        {"comment":{"id":"m1","body":"秋の夜長に","entityId":"s1","author":{"name":"me","publicId":"me"},"likeCount":0,"status":"pending","createdAt":1790000000,"edited":false}}
        """)
        let sent = await vm.send()
        XCTAssertTrue(sent)
        var view = vm.section(limit: 3, signedIn: true, votedNames: names)
        XCTAssertEqual(view.rows.first?.comment.id, "m1")
        XCTAssertEqual(view.rows.first?.badge, "確認中（自分にだけ見えています）")
        XCTAssertEqual(view.entry.kind, .edit)

        api.responses["DELETE /polls/p1/comment"] = .success(#"{"withdrawn":true}"#)
        await vm.withdraw()
        view = vm.section(limit: 3, signedIn: true, votedNames: names)
        XCTAssertNotEqual(view.rows.first?.comment.id, "m1")
        XCTAssertEqual(view.entry.kind, .write)
    }

    func testCooldownKeepsSendEnabled() async {
        let (vm, api, _) = makeVM()
        await vm.load(signedIn: true)
        vm.startCompose()
        vm.draft = "いい曲"
        api.responses["PUT /polls/p1/comment"] = .failure(
            PollCommentFailure(status: 429, body: #"{"code":"cooldown","retryAfter":10}"#))
        _ = await vm.send()
        XCTAssertTrue(vm.draftView.canSend)
        XCTAssertEqual(vm.draftView.message, "少し待ってから送ってください")
    }
}
