#if DEBUG
import SwiftUI

/// みんなの投票 v2 の画面をサンプルのお題で撮る DEBUG 専用ハーネス (本番 API には触らない)。
///
///     SIMCTL_CHILD_SCREENSHOT_MODE=1 SIMCTL_CHILD_POLL_PREVIEW=active \
///     xcrun simctl launch <udid> com.fugaif.ImasLiveDB
///
/// mode: list / active / ended / hidden / reveal (投票したら見えるお題。票を取り消すと伏せた画面) / pair / live / brands / create / createBlank (種類未選択で開いた作成画面)
/// `POLL_PREVIEW_ADMIN=1`: 運営だけの表示 (結果を X に投稿した印と絞り込み) を出す。
/// `POLL_PREVIEW_AUTOSHARE=1`: 詳細を開いたらシェアのシートを開く (brands で全体 + ブランド別の画像)。
struct PollPreviewHarness: View {
    enum Mode: String {
        case list, active, ended, hidden, reveal, pair, live, brands, create, createBlank
    }

    static var envMode: Mode? {
        ProcessInfo.processInfo.environment["POLL_PREVIEW"].flatMap(Mode.init(rawValue:))
    }

    static var forcesAdmin: Bool {
        envMode != nil && ProcessInfo.processInfo.environment["POLL_PREVIEW_ADMIN"] == "1"
    }

    /// `POLL_PREVIEW_AUTOPICK=<entity id>`: 詳細を開いたら「候補を足す」の選ぶ画面を開き、その id を選んで閉じる。
    /// 選ぶ画面が閉じてから属性のシートが出て、投票が送られるか (M6) を目で確かめる用。
    @MainActor
    static func autoPick(open: (PollPickerKind) -> Void, pick: (String) -> Void, close: () -> Void,
                         target: PollTargetType?) async {
        guard envMode != nil, let id = ProcessInfo.processInfo.environment["POLL_PREVIEW_AUTOPICK"],
              let target else { return }
        try? await Task.sleep(for: .seconds(1.5))
        open(PollPickerKind(target: target))
        try? await Task.sleep(for: .seconds(2))
        pick(id)
        close()
    }

    /// `POLL_PREVIEW_AUTOSHARE=1`: 候補が引けたあとにシェアのシートを開く。
    static func autoShare(open: () -> Void) async {
        guard envMode != nil, ProcessInfo.processInfo.environment["POLL_PREVIEW_AUTOSHARE"] == "1" else { return }
        try? await Task.sleep(for: .seconds(2))
        open()
    }

    /// `POLL_SHARE_DUMP=1`: シェアのシートが組んだ画像を tmp/poll_share_<n>.png に書き出す (版下の単体確認用)。
    /// `POLL_PREVIEW_LONG_COMMENT=1`: サンプルの上位コメントを長文にする (コメントが画像からはみ出さないかの確認用)。
    @MainActor
    static func dumpShareImages(_ cards: [some View]) {
        guard envMode != nil, ProcessInfo.processInfo.environment["POLL_SHARE_DUMP"] == "1" else { return }
        for (i, card) in cards.enumerated() {
            guard let data = ShareCardRenderer.render(card)?.pngData() else { continue }
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("poll_share_\(i).png")
            try? data.write(to: url)
            NSLog("POLL_SHARE_DUMP %@", url.path)
        }
    }

    /// `POLL_PREVIEW_AUTOLATER=<秒>`: 属性のシートの「あとで」を自動で押す。
    static var autoLaterDelay: Double? {
        guard envMode != nil else { return nil }
        return ProcessInfo.processInfo.environment["POLL_PREVIEW_AUTOLATER"].flatMap(Double.init)
    }

    /// `POLL_COMMENTS_AUTO=compose|report|list`: 詳細を開いたら、コメントの書くシート (禁止語で断られたところ)・
    /// 通報シート・一覧を開く (見た目の確認用)。
    @MainActor
    static func autoComments(_ vm: PollCommentsViewModel, openList: () -> Void) async {
        guard envMode != nil, let auto = ProcessInfo.processInfo.environment["POLL_COMMENTS_AUTO"] else { return }
        try? await Task.sleep(for: .seconds(1.5))
        switch auto {
        case "compose":
            vm.startCompose()
            vm.draft = "秋はこれ一択。ほかの曲はにわか向け"
            try? await Task.sleep(for: .seconds(1))
            _ = await vm.send()
        case "report":
            vm.reportTarget = vm.comments.dropFirst().first
        case "list":
            openList()
        default: break
        }
    }

    /// `POLL_REPORT_AUTO=good|bad|owner`: Good を付けたあと / Bad を付けたあと / Bad で隠れた自分のお題 (見た目の確認用)。
    static var reportAuto: String? {
        guard envMode != nil else { return nil }
        return ProcessInfo.processInfo.environment["POLL_REPORT_AUTO"]
    }

    @MainActor
    static func autoRate(_ vm: PollDetailViewModel) async {
        guard let auto = reportAuto else { return }
        try? await Task.sleep(for: .seconds(1.5))
        switch auto {
        case "good": await vm.rate(.good, isAdmin: false)
        case "bad": await vm.rate(.bad, isAdmin: false)
        default: break
        }
    }

    let mode: Mode
    @State private var voting = SamplePollVoting()

    var body: some View {
        NavigationStack {
            switch mode {
            case .list:
                PollListView(voting: voting)
                    .navigationDestination(for: PollRoute.self) { PollDetailView(pollId: $0.pollId ?? "", voting: voting) }
            case .active: PollDetailView(pollId: "active", voting: voting, commenting: SamplePollCommenting(hideEntity: false))
            case .ended: PollDetailView(pollId: "ended", voting: voting)
            case .hidden: PollDetailView(pollId: "hidden", voting: voting, commenting: SamplePollCommenting(hideEntity: true))
            case .reveal: PollDetailView(pollId: "reveal", voting: voting, commenting: SamplePollCommenting(hideEntity: true))
            case .pair: PollDetailView(pollId: "pair", voting: voting)
            case .live:
                // 続くライブの行の面が、コメントの所で切れて見えるか。
                PollDetailView(pollId: "live", voting: voting,
                               commenting: SamplePollCommenting(hideEntity: false, entities: [
                                   "gakuen_ハッピーミルフィーユ": SamplePollVoting.eventId,
                               ]))
            case .brands: PollDetailView(pollId: "brands", voting: voting, commenting: SamplePollCommenting(hideEntity: false))
            case .create:
                PollCreateSheet(initialSubject: PollSubject(kind: .show, id: SamplePollVoting.showId),
                                initialTarget: .performance) { _ in }
            case .createBlank:
                PollCreateSheet { _ in }
            }
        }
    }
}

private extension PollRoute {
    var pollId: String? {
        if case let .detail(id) = self { return id }
        return nil
    }
}

/// 見た目確認用の固定のお題。id は master に実在するもの (学マス・シャニ)。
@MainActor
final class SamplePollVoting: CommunityVoting {
    static let showId = "sh_学園アイドルマスター_live_tour_-標-_kアリーナ横浜公演_final_2"
    static let eventId = "ev_学園アイドルマスター_live_tour_-標-_kアリーナ横浜公演_final"

    private func poll(_ id: String, _ title: String, _ target: PollTargetType, active: Bool = true,
                      subject: PollSubject? = nil, hide: Bool = false, reveal: Bool = false, top: String? = nil, total: Int = 0,
                      mine: Int = 0, scope: PollCandidateScope = .all, manual: [String]? = nil,
                      category: String? = nil, endsIn: TimeInterval = 86_400 * 5, createdAgo: TimeInterval = 86_400 * 7,
                      first: String? = nil, recent: Int? = nil) -> Poll {
        Poll(id: id, title: title, description: nil, targetType: target, createdBy: nil,
             createdAt: Date().addingTimeInterval(-createdAgo),
             endsAt: Date().addingTimeInterval(active ? endsIn : -86_400 * 2), status: "active",
             totalVotes: total, entryCount: 0, myVoteCount: mine, candidateScope: scope, scopeBrandIds: nil,
             scopeEntityIds: manual, topEntityId: top, topVoteCount: top == nil ? nil : 42,
             subjectType: subject?.wire, subjectId: subject?.id, hideInterim: hide, revealOnVote: reveal, category: category,
             myFirstEntityId: first, recentVoters: recent)
    }

    /// `reveal` のお題に入れた票 (投票すると票数が見え、全部取り消すと伏せるのを手元で試せる)。
    private var revealVotes: Set<String> = ["gakuen_花海咲季"]
    /// 結果を X に投稿した印 (お題の id → 日時)。
    private var xPosted: [String: Date] = ["ended": Date().addingTimeInterval(-3600)]

    private var polls: [Poll] {
        samples.map {
            var poll = $0
            poll.xPostedAt = xPosted[poll.id]
            return poll
        }
    }

    private var samples: [Poll] {
        [
            poll("active", "咲季に歌ってほしい曲は？", .song, subject: PollSubject(kind: .idol, id: "gakuen_花海咲季"),
                 top: "gakuen_ハッピーミルフィーユ", total: 128, mine: 1, category: "favorite",
                 endsIn: 60 * 20, recent: 14),
            poll("hidden", "学マスで一番好きなアイドル", .idol, hide: true, total: 77, category: "oshi", endsIn: 86_400,
                 createdAgo: 3600 * 7, recent: 12),
            // 順位を伏せたお題の絵: 投票した後 (自分の票)・曲・ペア。
            poll("hiddenVoted", "一緒にごはんに行きたいのは？", .idol, hide: true, total: 40, mine: 1, category: "oshi",
                 createdAgo: 3600 * 30, first: "gakuen_花海咲季", recent: 9),
            poll("hiddenSong", "雨の日に聴きたい曲", .song, hide: true, total: 33, category: "mood", endsIn: 86_400 * 2, recent: 8),
            poll("hiddenPair", "見てみたい2人", .pair, hide: true, total: 12, category: "relation", endsIn: 86_400 * 3, recent: 3),
            poll("reveal", "冬のライブで見たいアイドルは？", .idol, hide: true, reveal: true, total: 96, category: "live"),
            poll("pair", "最高のペアは？", .pair, top: pollPairKey(a: "gakuen_花海咲季", b: "gakuen_月村手毬"), total: 64,
                 category: "relation"),
            poll("live", "今年いちばんのライブは？", .event, total: 31, category: "live"),
            poll("brands", "ロングヘアが似合うアイドルといえば？", .idol, active: false, top: "765as_如月千早", total: 154,
                 category: "looks"),
            poll("ended", "Kアリーナ DAY2 のベスト披露", .performance, active: false,
                 subject: PollSubject(kind: .show, id: Self.showId),
                 top: pollPerformanceKey(showId: Self.showId, songId: "gakuen_roar"), total: 212, scope: .manual,
                 manual: entries("ended").map(\.entityId), category: "live"),
        ]
    }

    private func entries(_ id: String) -> [PollEntry] {
        switch id {
        case "active":
            return [("gakuen_ハッピーミルフィーユ", 42, true), ("gakuen_roar", 30, false), ("gakuen_め", 21, false),
                    ("gakuen_order_fake", 12, false)].map { PollEntry(entityId: $0.0, voteCount: $0.1, hasUserVoted: $0.2) }
        case "hidden":
            return ["gakuen_十王星南", "gakuen_花海咲季", "gakuen_月村手毬", "gakuen_藤田ことね"].sorted()
                .map { PollEntry(entityId: $0, voteCount: 0, hasUserVoted: $0 == "gakuen_花海咲季") }
        case "reveal":
            let votes = [("gakuen_十王星南", 31), ("gakuen_花海咲季", 28), ("gakuen_月村手毬", 28), ("gakuen_藤田ことね", 9)]
            guard !revealVotes.isEmpty else {
                return votes.map { $0.0 }.sorted().map { PollEntry(entityId: $0, voteCount: 0, hasUserVoted: false) }
            }
            return votes.map { PollEntry(entityId: $0.0, voteCount: $0.1, hasUserVoted: revealVotes.contains($0.0)) }
        case "pair":
            return [("gakuen_花海咲季", "gakuen_月村手毬", 30), ("gakuen_藤田ことね", "gakuen_篠澤広", 18),
                    ("gakuen_紫雲清夏", "gakuen_葛城リーリヤ", 9)]
                .compactMap { a, b, n in pollPairKey(a: a, b: b).map { PollEntry(entityId: $0, voteCount: n, hasUserVoted: n == 18) } }
        case "live":
            return [PollEntry(entityId: Self.eventId, voteCount: 20, hasUserVoted: false),
                    PollEntry(entityId: "ev_学園アイドルマスター_live_tour_-標-_岩手公演", voteCount: 11, hasUserVoted: true)]
        case "brands":
            return [("765as_如月千早", 31), ("cg_渋谷凛", 27), ("ml_最上静香", 22), ("sc_風野灯織", 18), ("sidem_桜庭薫", 14),
                    ("gakuen_月村手毬", 12), ("765as_天海春香", 10), ("cg_島村卯月", 8), ("ml_春日未来", 6), ("sc_櫻木真乃", 4),
                    ("sidem_天道輝", 2)]
                .map { PollEntry(entityId: $0.0, voteCount: $0.1, hasUserVoted: false) }
        case "ended":
            return [("gakuen_roar", 61), ("gakuen_め", 48), ("gakuen_ハッピーミルフィーユ", 40),
                    ("gakuen_ミラクルナナウ", 33), ("gakuen_howling_over_the_world", 30)]
                .map { PollEntry(entityId: pollPerformanceKey(showId: Self.showId, songId: $0.0), voteCount: $0.1, hasUserVoted: false) }
        default: return []
        }
    }

    func polls(status: String) async throws -> [Poll] { polls.filter { $0.isActive == (status == "active") } }
    func activePolls(offset: Int, limit: Int, sort: PollListSort, category: String?) async throws -> [Poll] {
        let open = polls.filter { $0.isActive && (category == nil || $0.category == category) }
        switch sort.key {
        case .votes: return open.sorted { ($0.totalVotes ?? 0) > ($1.totalVotes ?? 0) }
        case .hot: return open.sorted { ($0.recentVoters ?? 0) > ($1.recentVoters ?? 0) }
        case .created: return open.sorted { $0.createdAt > $1.createdAt }
        case .deadline: return open.sorted { $0.endsAt < $1.endsAt }
        }
    }
    func pollMonths() async throws -> [PollMonth] { [PollMonth(month: "2026-11", label: "2026.11", count: 2)] }
    func pastPolls(month: String, offset: Int, limit: Int, sort: PollListSort, category: String?) async throws -> [Poll] {
        polls.filter { !$0.isActive && (category == nil || $0.category == category) }
    }
    func pollCounts() async throws -> PollCounts {
        PollCounts(active: polls.filter(\.isActive).count, past: polls.filter { !$0.isActive }.count)
    }
    func poll(id: String) async throws -> PollDetail {
        guard let p = polls.first(where: { $0.id == id }) else { throw URLError(.badURL) }
        let e = entries(id)
        if PollPreviewHarness.reportAuto == "owner" {
            let hidden = Poll(id: p.id, title: p.title, description: p.description, targetType: p.targetType, createdBy: nil,
                              createdAt: p.createdAt, endsAt: p.endsAt, status: "hidden", totalVotes: p.totalVotes,
                              entryCount: p.entryCount, myVoteCount: p.myVoteCount, candidateScope: p.candidateScope,
                              scopeBrandIds: nil, scopeEntityIds: p.scopeEntityIds, topEntityId: p.topEntityId, isOwnPoll: true,
                              subjectType: p.subjectType, subjectId: p.subjectId, category: p.category)
            return PollDetail(poll: hidden, entries: e, myVoteCount: e.filter(\.hasUserVoted).count)
        }
        return PollDetail(poll: p, entries: e, myVoteCount: e.filter(\.hasUserVoted).count, 
                          votesHidden: id == "hidden" || (id == "reveal" && revealVotes.isEmpty) ? true : nil)
    }
    func pollAchievements(entityId: String) async throws -> [PollAchievement] { [] }
    func pollCreateQuota() async throws -> PollCreateQuota {
        PollCreateQuota(used: 1, limit: 5, remaining: 4, resetAt: "2026-12-02T00:00:00.000Z")
    }
    func createPoll(title: String, description: String?, targetType: PollTargetType, days: Int,
                    candidateScope: PollCandidateScope, scopeBrandIds: [String]?, scopeEntityIds: [String]?,
                    subject: PollSubject?, hideInterim: Bool, revealOnVote: Bool,
                    category: String?) async throws -> Poll {
        throw URLError(.cancelled)
    }
    func votePoll(pollId: String, entityId: String, attrsJson: String?) async throws -> PollVoteResult {
        NSLog("POLL_PREVIEW vote sent: %@ attrs=%@", entityId, attrsJson ?? "nil")
        if pollId == "reveal" {
            revealVotes.insert(entityId)
            return PollVoteResult(entityId: entityId, voteCount: 0, myVoteCount: revealVotes.count)
        }
        return PollVoteResult(entityId: entityId, voteCount: 1, myVoteCount: 2)
    }
    func unvotePoll(pollId: String, entityId: String) async throws -> PollVoteResult {
        if pollId == "reveal" {
            revealVotes.remove(entityId)
            return PollVoteResult(entityId: entityId, voteCount: 0, myVoteCount: revealVotes.count)
        }
        return PollVoteResult(entityId: entityId, voteCount: 0, myVoteCount: 0)
    }
    func deletePoll(id: String) async throws {}
    func ratePoll(id: String, rating: PollRating?) async throws {}
    func moderatePoll(id: String, status: String) async throws {}
    func setPollXPosted(id: String, posted: Bool) async throws -> Date? {
        xPosted[id] = posted ? Date() : nil
        return xPosted[id]
    }
    func pollsBySubjects(keys: [String], includeEnded: Bool) async throws -> [Poll] { [polls[0]] }
    func pollSegmentsJSON(id: String) async throws -> String {
        let k = { (song: String) in pollPerformanceKey(showId: Self.showId, songId: song) }
        return """
        {"total_voters":212,"answered_voters":151,"axes":[
         {"axis":"gender","segments":[
           {"segment":"male","voters":88,"hidden":false,"entries":[{"entity_id":"\(k("gakuen_roar"))","vote_count":41},{"entity_id":"\(k("gakuen_め"))","vote_count":30}]},
           {"segment":"female","voters":51,"hidden":false,"entries":[{"entity_id":"\(k("gakuen_め"))","vote_count":28},{"entity_id":"\(k("gakuen_roar"))","vote_count":17}]}]},
         {"axis":"age","segments":[
           {"segment":"20s","voters":70,"hidden":false,"entries":[{"entity_id":"\(k("gakuen_roar"))","vote_count":33}]},
           {"segment":"50s+","voters":4,"hidden":true,"entries":[]}]},
         {"axis":"brand","segments":[
           {"segment":"gakuen","voters":120,"hidden":false,"entries":[{"entity_id":"\(k("gakuen_roar"))","vote_count":50}]},
           {"segment":"shiny","voters":22,"hidden":false,"entries":[{"entity_id":"\(k("gakuen_め"))","vote_count":9}]}]}]}
        """
    }
}
/// 見た目確認用のコメント。禁止語「にわか」を書くと 422 で断る。
final class SamplePollCommenting: PollCommenting, @unchecked Sendable {
    let hideEntity: Bool
    /// 見本の投票先 (曲) を別の候補に差し替える (ライブのお題で使う)。空なら曲のまま。
    let entities: [String: String]
    init(hideEntity: Bool, entities: [String: String] = [:]) {
        self.hideEntity = hideEntity
        self.entities = entities
    }

    private func comment(_ id: String, _ name: String, _ entity: String, _ body: String, likes: Int,
                         status: String = "published", minutes: Int, author: String) -> String {
        let e = hideEntity ? "null" : "\"\(entities[entity] ?? entity)\""
        let at = Int(Date().timeIntervalSince1970) - minutes * 60
        return """
        {"id":"\(id)","body":"\(body)","entityId":\(e),"author":{"name":"\(name)","publicId":"\(author)"},        "likeCount":\(likes),"status":"\(status)","createdAt":\(at),"edited":false}
        """
    }

    func send(_ request: PollCommentRequest) async throws -> String {
        switch (request.method, request.path) {
        case ("GET", let p) where p.hasSuffix("/comments"):
            let topBody = ProcessInfo.processInfo.environment["POLL_PREVIEW_LONG_COMMENT"] == "1"
                ? "咲季の真っすぐな声にいちばん合う。サビで一気に景色が開けるところが本当に好きで、ライブで聴いたときは泣いてしまった。落ちサビの息づかいも含めて全部が咲季のための曲だと思う。次のツアーでも絶対に歌ってほしい"
                : "咲季の真っすぐな声にいちばん合う。サビで一気に景色が開ける"
            let list = [
                comment("c1", "はるかP", "gakuen_ハッピーミルフィーユ", topBody, likes: 31, minutes: 120, author: "u1"),
                comment("c2", "しまむー推し", "gakuen_roar", "イントロだけで泣ける。ライブで聴いてほしい", likes: 18, minutes: 300, author: "u2"),
                comment("c3", "ななし", "gakuen_め", "（通報で隠れた）", likes: 0, status: "hidden", minutes: 400, author: "u3"),
                comment("c4", "みらい", "gakuen_め", "落ちサビの息づかいが好き", likes: 9, minutes: 1500, author: "u4"),
                comment("c5", "ことねのP", "gakuen_roar", "強い曲を咲季が歌うところが見たい", likes: 4, minutes: 3000, author: "u5"),
            ]
            return #"{"comments":[\#(list.joined(separator: ","))],"total":24,"nextOffset":null}"#
        case ("GET", let p) where p.hasSuffix("/comments/top"):
            if hideEntity { return #"{"hidden":true,"groups":[]}"# }
            let groups = [
                ("gakuen_ハッピーミルフィーユ", 3, comment("c1", "はるかP", "gakuen_ハッピーミルフィーユ", "咲季の真っすぐな声にいちばん合う。サビで一気に景色が開ける", likes: 31, minutes: 120, author: "u1")),
                ("gakuen_roar", 2, comment("c2", "しまむー推し", "gakuen_roar", "イントロだけで泣ける。ライブで聴いてほしい", likes: 18, minutes: 300, author: "u2")),
                ("gakuen_め", 1, comment("c4", "みらい", "gakuen_め", "落ちサビの息づかいが好き", likes: 9, minutes: 1500, author: "u4")),
            ].map { #"{"entityId":"\#(entities[$0.0] ?? $0.0)","total":\#($0.1),"comments":[\#($0.2)]}"# }
            return #"{"hidden":false,"groups":[\#(groups.joined(separator: ","))]}"#
        case ("GET", _):
            return #"{"comment":null,"likedIds":["c1"],"reportedIds":[],"votedEntityIds":["gakuen_ハッピーミルフィーユ"],"canWrite":"ok"}"#
        case ("PUT", let p) where p.hasSuffix("/comment"):
            if request.jsonBody?.contains("にわか") == true {
                throw PollCommentFailure(status: 422, body: #"{"error":"x","code":"ng_word","word":"にわか"}"#)
            }
            return "{\"comment\":\(comment("me", "わたし", "gakuen_ハッピーミルフィーユ", "いい曲", likes: 0, status: "pending", minutes: 0, author: "me"))}"
        case ("PUT", _), ("DELETE", _):
            return #"{"liked":true,"likeCount":32,"withdrawn":true}"#
        default:
            return #"{"reported":true}"#
        }
    }
}
#endif
