#if DEBUG
import SwiftUI

/// みんなの投票 v2 の画面をサンプルのお題で撮る DEBUG 専用ハーネス (本番 API には触らない)。
///
///     SIMCTL_CHILD_SCREENSHOT_MODE=1 SIMCTL_CHILD_POLL_PREVIEW=active \
///     xcrun simctl launch <udid> com.fugaif.ImasLiveDB
///
/// mode: list / active / ended / hidden / pair / live / create
struct PollPreviewHarness: View {
    enum Mode: String {
        case list, active, ended, hidden, pair, live, create
    }

    static var envMode: Mode? {
        ProcessInfo.processInfo.environment["POLL_PREVIEW"].flatMap(Mode.init(rawValue:))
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

    /// `POLL_PREVIEW_AUTOLATER=<秒>`: 属性のシートの「あとで」を自動で押す。
    static var autoLaterDelay: Double? {
        guard envMode != nil else { return nil }
        return ProcessInfo.processInfo.environment["POLL_PREVIEW_AUTOLATER"].flatMap(Double.init)
    }

    let mode: Mode
    @State private var voting = SamplePollVoting()

    var body: some View {
        NavigationStack {
            switch mode {
            case .list:
                PollListView(voting: voting)
                    .navigationDestination(for: PollRoute.self) { PollDetailView(pollId: $0.pollId ?? "", voting: voting) }
            case .active: PollDetailView(pollId: "active", voting: voting)
            case .ended: PollDetailView(pollId: "ended", voting: voting)
            case .hidden: PollDetailView(pollId: "hidden", voting: voting)
            case .pair: PollDetailView(pollId: "pair", voting: voting)
            case .live: PollDetailView(pollId: "live", voting: voting)
            case .create:
                PollCreateSheet(initialSubject: PollSubject(kind: .show, id: SamplePollVoting.showId),
                                initialTarget: .performance) { _ in }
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
                      subject: PollSubject? = nil, hide: Bool = false, top: String? = nil, total: Int = 0,
                      mine: Int = 0, scope: PollCandidateScope = .all, manual: [String]? = nil,
                      category: String? = nil) -> Poll {
        Poll(id: id, title: title, description: nil, targetType: target, createdBy: nil,
             createdAt: Date().addingTimeInterval(-86_400 * 7),
             endsAt: Date().addingTimeInterval(active ? 86_400 * 5 : -86_400 * 2), status: "active",
             totalVotes: total, entryCount: 0, myVoteCount: mine, candidateScope: scope, scopeBrandIds: nil,
             scopeEntityIds: manual, topEntityId: top, topVoteCount: top == nil ? nil : 42,
             subjectType: subject?.wire, subjectId: subject?.id, hideInterim: hide, category: category)
    }

    private var polls: [Poll] {
        [
            poll("active", "咲季に歌ってほしい曲は？", .song, subject: PollSubject(kind: .idol, id: "gakuen_花海咲季"),
                 top: "gakuen_ハッピーミルフィーユ", total: 128, mine: 1, category: "favorite"),
            poll("hidden", "学マスで一番好きなアイドル", .idol, hide: true, total: 77, category: "oshi"),
            poll("pair", "最高のペアは？", .pair, top: pollPairKey(a: "gakuen_花海咲季", b: "gakuen_月村手毬"), total: 64,
                 category: "relation"),
            poll("live", "今年いちばんのライブは？", .event, total: 31, category: "live"),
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
        case "pair":
            return [("gakuen_花海咲季", "gakuen_月村手毬", 30), ("gakuen_藤田ことね", "gakuen_篠澤広", 18),
                    ("gakuen_紫雲清夏", "gakuen_葛城リーリヤ", 9)]
                .compactMap { a, b, n in pollPairKey(a: a, b: b).map { PollEntry(entityId: $0, voteCount: n, hasUserVoted: n == 18) } }
        case "live":
            return [PollEntry(entityId: Self.eventId, voteCount: 20, hasUserVoted: false),
                    PollEntry(entityId: "ev_学園アイドルマスター_live_tour_-標-_岩手公演", voteCount: 11, hasUserVoted: true)]
        case "ended":
            return [("gakuen_roar", 61), ("gakuen_め", 48), ("gakuen_ハッピーミルフィーユ", 40),
                    ("gakuen_ミラクルナナウ", 33), ("gakuen_howling_over_the_world", 30)]
                .map { PollEntry(entityId: pollPerformanceKey(showId: Self.showId, songId: $0.0), voteCount: $0.1, hasUserVoted: false) }
        default: return []
        }
    }

    func polls(status: String) async throws -> [Poll] { polls.filter { $0.isActive == (status == "active") } }
    func activePolls(offset: Int, limit: Int, sort: PollListSort, category: String?) async throws -> [Poll] {
        polls.filter { $0.isActive && (category == nil || $0.category == category) }
    }
    func pollMonths() async throws -> [PollMonth] { [PollMonth(month: "2026-11", label: "2026.11", count: 1)] }
    func pastPolls(month: String, sort: PollListSort, category: String?) async throws -> [Poll] {
        polls.filter { !$0.isActive && (category == nil || $0.category == category) }
    }
    func pollCounts() async throws -> PollCounts {
        PollCounts(active: polls.filter(\.isActive).count, past: polls.filter { !$0.isActive }.count)
    }
    func poll(id: String) async throws -> PollDetail {
        guard let p = polls.first(where: { $0.id == id }) else { throw URLError(.badURL) }
        let e = entries(id)
        return PollDetail(poll: p, entries: e, myVoteCount: e.filter(\.hasUserVoted).count, votesHidden: id == "hidden" ? true : nil)
    }
    func pollAchievements(entityId: String) async throws -> [PollAchievement] { [] }
    func pollCreateQuota() async throws -> PollCreateQuota {
        PollCreateQuota(used: 1, limit: 5, remaining: 4, resetAt: "2026-12-02T00:00:00.000Z")
    }
    func createPoll(title: String, description: String?, targetType: PollTargetType, days: Int,
                    candidateScope: PollCandidateScope, scopeBrandIds: [String]?, scopeEntityIds: [String]?,
                    subject: PollSubject?, hideInterim: Bool, category: String?) async throws -> Poll {
        throw URLError(.cancelled)
    }
    func votePoll(pollId: String, entityId: String, attrsJson: String?) async throws -> PollVoteResult {
        NSLog("POLL_PREVIEW vote sent: %@ attrs=%@", entityId, attrsJson ?? "nil")
        return PollVoteResult(entityId: entityId, voteCount: 1, myVoteCount: 2)
    }
    func unvotePoll(pollId: String, entityId: String) async throws -> PollVoteResult {
        PollVoteResult(entityId: entityId, voteCount: 0, myVoteCount: 0)
    }
    func deletePoll(id: String) async throws {}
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
#endif
