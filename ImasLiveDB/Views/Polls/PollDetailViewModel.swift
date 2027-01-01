import Foundation
import Observation

/// お題詳細・投票の状態とビジネスロジック (Presentation)。
///
/// 投票/取消/まとめ投票の楽観的更新・多重リクエスト防止 (連打ガード)・エラー表示を担う。
/// データ取得は `CommunityVoting` プロトコル越しなので、フェイクを注入して単体テストできる。
/// 曲/アイドル名の解決 (master 参照) は表示時の責務として View 側に残す (Repository 化は別フェーズ)。
@MainActor
@Observable
final class PollDetailViewModel {
    let pollId: String
    private let voting: any CommunityVoting
    /// 投票に添える属性の JSON (コアの `voterAttrsPayload`)。テストでは差し替える。
    private let attrsProvider: @MainActor () async -> String?

    private(set) var detail: PollDetail?
    private(set) var isLoading = true
    /// いずれかの投票/取消が進行中。連打・複数候補同時タップを直列化するガード。
    private(set) var isVoting = false
    var errorMessage: String?
    /// お題削除の進行中フラグ (連打防止)。投票の連打ガード (isVoting) とは独立に扱う。
    private(set) var isDeleting = false
    /// 削除失敗時のエラーメッセージ。投票エラー (errorMessage) とは表示箇所が異なるため分離する。
    var deleteErrorMessage: String?
    /// 通報・運営の「戻す」の進行中 (連打防止)。
    private(set) var isModerating = false
    /// 「Xに投稿済み」の付け外しの通信中 (連打防止)。
    private(set) var isMarkingXPosted = false
    /// 通報・戻すの失敗。
    var moderationErrorMessage: String?

    /// View の init (nonisolated) から生成できるよう init も nonisolated にする。
    nonisolated init(pollId: String, voting: any CommunityVoting,
                     attrsProvider: @escaping @MainActor () async -> String? = { await VoterAttributesStore.shared.payload() }) {
        self.pollId = pollId
        self.voting = voting
        self.attrsProvider = attrsProvider
    }

    var poll: Poll? { detail?.poll }

    /// 開催中に順位を伏せているか (サーバの `votes_hidden`)。
    var isVotesHidden: Bool { detail?.isVotesHidden == true }

    /// 投票した人にだけ途中の票数と順位を見せるお題の、開催中か。
    var revealsOnVote: Bool { poll.map { $0.revealOnVote == true && $0.isActive } ?? false }

    /// 開催中に伏せるお題か (この人に今見えているかは問わない)。結果の画像のように、
    /// 投票していない人にも渡るものを出すかはこちらで決める。
    var isInterimSecret: Bool { poll.map { $0.hideInterim == true && $0.isActive } ?? false }

    /// 伏せるお題の開催中の札と注 (コアの `pollInterimNotice`)。伏せないお題・締切後は nil。
    var interimNotice: PollInterimNotice? {
        poll.flatMap {
            pollInterimNotice(hideInterim: $0.hideInterim == true, revealOnVote: $0.revealOnVote == true,
                              isActive: $0.isActive, votesHidden: isVotesHidden)
        }
    }

    /// 「あなたの投票」にまとめる、自分の票のいまの順位と票数。投票したら見えるお題だけ
    /// (締切後も残す)。票数が見えていなければ空。
    var myStandings: [PollMyStanding] {
        guard let detail, detail.poll.revealOnVote == true else { return [] }
        return detail.myStandings()
    }

    /// 投票券の帯の中身 (コアの `pollVoteTray`)。
    var tray: PollVoteTray? {
        detail.map { pollVoteTray(myVoteCount: UInt32(clamping: max(0, $0.myVoteCount)), isManualScope: $0.poll.scope == .manual) }
    }

    /// 締切後の区分の結果 (サーバの応答の JSON そのまま)。読めなかった・まだのときは nil。
    private(set) var segmentsJSON: String?

    /// 締切後だけ区分の結果を読む (開催中はサーバが 409)。
    func loadSegments() async {
        guard let poll, !poll.isActive, segmentsJSON == nil else { return }
        segmentsJSON = try? await voting.pollSegmentsJSON(id: pollId)
    }

    /// 残り投票可能数 (上限は CommunityVoteLimit が正)。
    var remaining: Int { detail.map { CommunityVoteLimit.remaining(myVoteCount: $0.myVoteCount) } ?? 0 }

    func load() async {
        isLoading = true
        defer { isLoading = false }
        detail = try? await voting.poll(id: pollId)
    }

    /// 既存候補へワンタップ投票。
    func vote(entityId: String) async {
        await mutate(errorText: String(localized: L10n.Polls.errorVoteFailed)) {
            let result = try await self.voting.votePoll(pollId: self.pollId, entityId: entityId,
                                                        attrsJson: await self.attrsProvider())
            self.applyVote(entityId: entityId, voteCount: result.voteCount, hasUserVoted: true, myVoteCount: result.myVoteCount)
            LocalPollVoteLog.shared.recordVote(pollId: self.pollId, entityId: entityId)
        }
    }

    /// 自分の票を取り消す。
    func unvote(entityId: String) async {
        await mutate(errorText: String(localized: L10n.Polls.errorUnvoteFailed)) {
            let result = try await self.voting.unvotePoll(pollId: self.pollId, entityId: entityId)
            self.applyVote(entityId: entityId, voteCount: result.voteCount, hasUserVoted: false, myVoteCount: result.myVoteCount)
            LocalPollVoteLog.shared.removeVote(pollId: self.pollId, entityId: entityId)
        }
    }

    /// ピッカーから新規候補へまとめて投票 (曲/アイドル共通の entityId 配列)。
    func voteForEntities(_ entityIds: [String]) async {
        await mutate(errorText: String(localized: L10n.Polls.errorVoteFailed)) {
            let attrs = await self.attrsProvider()
            for id in entityIds {
                let result = try await self.voting.votePoll(pollId: self.pollId, entityId: id, attrsJson: attrs)
                self.applyVote(entityId: id, voteCount: result.voteCount, hasUserVoted: true, myVoteCount: result.myVoteCount)
                LocalPollVoteLog.shared.recordVote(pollId: self.pollId, entityId: id)
            }
        }
    }

    /// ピッカーで選択解除された既投票の候補をまとめて取り消す (曲/アイドル共通の entityId 配列)。
    func unvoteForEntities(_ entityIds: [String]) async {
        await mutate(errorText: String(localized: L10n.Polls.errorUnvoteFailed)) {
            for id in entityIds {
                let result = try await self.voting.unvotePoll(pollId: self.pollId, entityId: id)
                self.applyVote(entityId: id, voteCount: result.voteCount, hasUserVoted: false, myVoteCount: result.myVoteCount)
                LocalPollVoteLog.shared.removeVote(pollId: self.pollId, entityId: id)
            }
        }
    }

    /// アイドル/ユニットのピッカーの決定。選択差分から投票/取消をまとめて発火する。
    /// 何を入れて何を取り消すかはコア (`planVoteSelection`)。選択は選択肢の表示順で渡し、
    /// 選択肢に無い選択済みの id (一覧の読み込み前・絞り込みの外) も落とさず後ろに付ける。
    /// 落とすと「外された」と読まれて、投票済みの票が黙って取り消される。
    func applyPickerSelection(_ selectedIds: Set<String>, ordered: [String]) async {
        guard let detail else { return }
        let selectedInOrder = ordered.filter(selectedIds.contains)
            + selectedIds.subtracting(ordered).sorted()
        let plan = planVoteSelection(
            alreadyVoted: detail.entries.filter(\.hasUserVoted).map(\.entityId),
            selectedInOrder: selectedInOrder,
            myVoteCount: UInt32(clamping: detail.myVoteCount), unvoteDeselected: true)
        if !plan.toUnvote.isEmpty { await unvoteForEntities(plan.toUnvote) }
        if !plan.toVote.isEmpty { await voteForEntities(plan.toVote) }
    }

    /// お題を削除する。成否を返す (呼び出し元は成功時のみ pop する)。
    /// 連打防止のため isDeleting でガードし、失敗時は deleteErrorMessage にメッセージを立てる。
    @discardableResult
    func delete() async -> Bool {
        guard !isDeleting else { return false }
        isDeleting = true
        defer { isDeleting = false }
        deleteErrorMessage = nil
        do {
            try await voting.deletePoll(id: pollId)
            AppAnalytics.event("poll_delete")
            return true
        } catch {
            deleteErrorMessage = (error as? APIClientError)?.errorDescription ?? String(localized: L10n.Polls.deleteFailed)
            AppAnalytics.event("poll_delete_failed")
            return false
        }
    }

    // MARK: - Good / Bad・運営

    /// Good / Bad・隠したお題の帯・運営の「戻す」と件数。出し分けはコア (`pollModerationView`)。
    func moderation(isAdmin: Bool) -> PollModerationView? {
        poll.map {
            pollModerationView(input: PollModerationInput(
                status: $0.status, isOwnPoll: $0.isOwnPoll == true, isAdmin: isAdmin,
                myRating: $0.myRating, reportedByMe: $0.reportedByMe == true,
                goodCount: $0.goodCount.map { UInt32(clamping: $0) }, badCount: $0.badCount.map { UInt32(clamping: $0) }))
        }
    }

    /// Good / Bad を押す。同じほうで外し、違うほうで付け替える (どうなるかはコア)。
    /// Bad を付けたお題は一覧から外れる (次に読むときサーバの印で)。
    @discardableResult
    func rate(_ tapped: PollRating, isAdmin: Bool) async -> Bool {
        guard !isModerating, let detail else { return false }
        let next = pollRatingAfterTap(current: moderation(isAdmin: isAdmin)?.rating, tapped: tapped)
        isModerating = true
        defer { isModerating = false }
        moderationErrorMessage = nil
        do {
            try await voting.ratePoll(id: pollId, rating: next)
            var poll = detail.poll
            poll.myRating = next.map { pollRatingWire(rating: $0) }
            poll.reportedByMe = next == .bad
            self.detail = PollDetail(poll: poll, entries: detail.entries, myVoteCount: detail.myVoteCount,
                                     votesHidden: detail.votesHidden)
            AppAnalytics.event(next == nil ? "poll_rating_clear" : next == .good ? "poll_rating_good" : "poll_rating_bad")
            return true
        } catch {
            moderationErrorMessage = pollRatingTexts().ratingFailed
            return false
        }
    }

    /// 運営が隠したお題を戻す。戻したら読み直す。
    func restore() async {
        guard !isModerating else { return }
        isModerating = true
        moderationErrorMessage = nil
        do {
            try await voting.moderatePoll(id: pollId, status: "active")
            isModerating = false
            await load()
        } catch {
            isModerating = false
            moderationErrorMessage = pollRatingTexts().restoreFailed
        }
    }

    /// 運営が「結果を公式の X に投稿した」印を付ける・外す。失敗したら false (印は変えない)。
    func setXPosted(_ posted: Bool) async -> Bool {
        guard !isMarkingXPosted else { return true }
        isMarkingXPosted = true
        defer { isMarkingXPosted = false }
        do {
            let postedAt = try await voting.setPollXPosted(id: pollId, posted: posted)
            // 待っている間に投票などで中身が変わっていても、印だけを差し替える。
            guard let detail else { return true }
            var poll = detail.poll
            poll.xPostedAt = postedAt
            self.detail = PollDetail(poll: poll, entries: detail.entries, myVoteCount: detail.myVoteCount,
                                     votesHidden: detail.votesHidden)
            AppAnalytics.event(posted ? "poll_x_posted_mark" : "poll_x_posted_clear")
            return true
        } catch {
            return false
        }
    }

    // MARK: - Private

    /// 投票系の共通ガード。多重実行を弾き、エラー時にメッセージを立てる。
    private func mutate(errorText: String, _ body: () async throws -> Void) async {
        guard !isVoting else { return }
        isVoting = true
        defer { isVoting = false }
        errorMessage = nil
        do {
            try await body()
            AppAnalytics.event("poll_vote")
        } catch {
            errorMessage = errorText
            AppAnalytics.event("poll_vote_failed")
        }
        // 投票したら見えるお題は、投票の応答が票数を持たない (古いアプリと同じ応答) ので、詳細を読み直して開く。
        // まとめて入れた途中で失敗しても、入った分は見えるようにする。
        if revealsOnVote, let fresh = try? await voting.poll(id: pollId) { detail = fresh }
    }

    /// エントリの票数/投票状態をローカルで楽観的更新し、票数降順で並べ替える。
    private func applyVote(entityId: String, voteCount answered: Int, hasUserVoted: Bool, myVoteCount: Int) {
        guard let detail else { return }
        // 投票したら見えるお題は応答の票数が 0 で来る。見えているあいだは手元の数に自分の票だけ足し引きし、
        // 全部取り消したら伏せた形に戻す (このあと詳細を読み直して揃える)。
        let hidden = detail.isVotesHidden || (revealsOnVote && myVoteCount == 0)
        let voteCount: Int
        if revealsOnVote {
            let current = detail.entries.first { $0.entityId == entityId }
            let was = current?.hasUserVoted == true
            voteCount = max(0, (current?.voteCount ?? 0) + (was == hasUserVoted ? 0 : hasUserVoted ? 1 : -1))
        } else {
            voteCount = answered
        }
        // manual スコープは「指定候補のリストそのもの」が見えてないと選びようがないので、
        // 0 票になっても entries から削除せず 0 票エントリのまま残す。
        let keepZeroVote = detail.poll.scope == .manual || hidden
        var entries = detail.entries
        let updated = PollEntry(entityId: entityId, voteCount: voteCount, hasUserVoted: hasUserVoted)
        if let index = entries.firstIndex(where: { $0.entityId == entityId }) {
            if voteCount == 0 && !hasUserVoted && !keepZeroVote {
                entries.remove(at: index)
            } else {
                entries[index] = updated
            }
        } else if voteCount > 0 || keepZeroVote {
            entries.append(updated)
        }
        if hidden {
            // 伏せたお題は票数を持たない (サーバは全部 0 で返す)。並びは entity_id の順のまま。
            entries = entries.map { PollEntry(entityId: $0.entityId, voteCount: 0, hasUserVoted: $0.hasUserVoted) }
            entries.sort { $0.entityId < $1.entityId }
        } else {
            entries.sort { $0.voteCount > $1.voteCount }
        }
        self.detail = PollDetail(poll: detail.poll, entries: entries, myVoteCount: myVoteCount,
                                 votesHidden: hidden ? true : detail.votesHidden)
    }
}
