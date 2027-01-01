import Foundation
import Observation

/// お題のひとこと (公開コメント) の状態 (Presentation)。
///
/// 規則 (並び・隠す判定・断りの出し分け・字数) はコアの `pollCommentSection` / `pollCommentDraft` /
/// `pollCommentRejection`、送る中身は `pollCommentRequest`。ここは状態を持ち、1 操作 = 1 回の FFI と 1 回の通信にする。
/// お題の詳細の区画と「すべて見る」の一覧で別々に持つ (一覧は並び替えるので)。
@MainActor
@Observable
final class PollCommentsViewModel {
    let pollId: String
    /// 一覧の画面も同じ口で読む。
    let api: any PollCommenting
    /// 絞る投票先 (ランキングの行の下の「ほか2件」から開いた一覧)。nil なら全部。
    let entityId: String?
    private let hideStore: any PollCommentHideStoring

    private(set) var sort: PollCommentSort = .popular
    private(set) var comments: [PollComment] = []
    private(set) var total: UInt32 = 0
    private(set) var nextOffset: UInt32?
    /// 投票先ごとの数件 (ランキングの行の下に置く分)。お題の詳細だけが `loadTop()` で読む。
    private(set) var top: PollCommentTop?
    /// 自分の分 (サインインしていなければ nil)。
    private(set) var mine: PollCommentMine?
    /// 端末に覚えた非表示 (読むたびに取り直す。一覧で隠したものを詳細にも効かせるため)。
    private(set) var hides = PollCommentLocalHides(commentIds: [], authorPublicIds: [])
    /// 押して開いた「通報が多いため隠しています」。
    private(set) var revealedIds: Set<String> = []
    private(set) var isLoading = false
    private(set) var didLoad = false
    private(set) var likeBusyIds: Set<String> = []
    /// 失敗の一言 (♥・通報・消す)。
    var errorMessage: String?

    // MARK: 書くシート

    var draft = ""
    var draftEntityId: String?
    private(set) var rejection: PollCommentRejection?
    private(set) var isSending = false

    // MARK: 画面の出し入れ (詳細の区画と一覧で同じシートを使う)

    var isComposing = false
    /// 投票した行の真下に開く欄の投票先 (投票した直後に入る)。nil なら出さない。
    private(set) var inlineComposeEntityId: String?
    /// 欄を開いているか。×で閉じると 1 行の入口に縮む。
    private(set) var isInlineComposeOpen = false
    var reportTarget: PollComment?
    var hideTarget: PollComment?
    var isConfirmingWithdraw = false

    nonisolated static let limits = pollCommentLimits()

    nonisolated init(pollId: String, api: any PollCommenting, entityId: String? = nil,
                     hideStore: any PollCommentHideStoring = PollCommentHideStore.shared) {
        self.pollId = pollId
        self.api = api
        self.entityId = entityId
        self.hideStore = hideStore
    }

    // MARK: - 読む

    /// 読み込みの世代。並びを素早く替えたとき、遅れて返った古い読み込みを捨てる。
    private var generation = 0

    func load(signedIn: Bool) async {
        hides = hideStore.load()
        generation += 1
        let mine = generation
        isLoading = true
        defer {
            if mine == generation {
                isLoading = false
                didLoad = true
            }
        }
        async let page = fetchPage(offset: 0, limit: Self.limits.pageSize)
        async let me = signedIn ? fetchMine() : nil
        let (p, m) = await (page, me)
        guard mine == generation else { return }
        if let p {
            comments = p.comments
            total = p.total
            nextOffset = p.nextOffset
        }
        self.mine = m
    }

    func loadMore() async {
        guard let offset = nextOffset, !isLoading else { return }
        let started = generation
        isLoading = true
        defer { if started == generation { isLoading = false } }
        guard let p = await fetchPage(offset: offset, limit: Self.limits.pageSize), started == generation else { return }
        let known = Set(comments.map(\.id))
        comments += p.comments.filter { !known.contains($0.id) }
        total = p.total
        nextOffset = p.nextOffset
    }

    func setSort(_ sort: PollCommentSort, signedIn: Bool) async {
        guard sort != self.sort else { return }
        self.sort = sort
        await load(signedIn: signedIn)
    }

    /// 結果のシェアで全体の画像に載せるコメント (♥ の多い上位 1 件)。いまの並びに関わらず人気順の先頭を読む。
    func shareComment() async -> PollShareCommentPick? {
        let request = pollCommentRequest(op: .list(pollId: pollId, sort: .popular, offset: 0, limit: Self.limits.pageSize,
                                                   entityId: nil))
        guard let json = try? await api.send(request), let page = pollCommentPageFromJson(json: json) else { return nil }
        return pollShareComment(input: PollShareCommentInput(comments: page.comments, hides: hideStore.load()))
    }

    private func fetchPage(offset: UInt32, limit: UInt32) async -> PollCommentPage? {
        let request = pollCommentRequest(op: .list(pollId: pollId, sort: sort, offset: offset, limit: limit, entityId: entityId))
        guard let json = try? await api.send(request) else { return nil }
        return pollCommentPageFromJson(json: json)
    }

    /// 投票先ごとの数件を読む (ランキングの行の下に置く分)。読めなければ前のまま。
    func loadTop() async {
        hides = hideStore.load()
        guard let json = try? await api.send(pollCommentRequest(op: .top(pollId: pollId))),
              let top = pollCommentTopFromJson(json: json) else { return }
        self.top = top
    }

    private func fetchMine() async -> PollCommentMine? {
        guard let json = try? await api.send(pollCommentRequest(op: .mine(pollId: pollId))) else { return nil }
        return pollCommentMineFromJson(json: json)
    }

    // MARK: - 見せ方 (コア)

    func section(limit: UInt32?, signedIn: Bool, votedNames: [PollCommentEntityName], now: Date = .now) -> PollCommentSectionView {
        // 投票先で絞った一覧には、ほかの投票先に書いた自分のコメントを出さない。
        var sectionMine = mine
        if let entityId, sectionMine?.comment?.entityId != entityId { sectionMine?.comment = nil }
        return pollCommentSection(input: PollCommentSectionInput(
            comments: comments, total: total, hasMore: nextOffset != nil, mine: sectionMine, hides: hides,
            revealedIds: Array(revealedIds), signedIn: signedIn,
            nowMs: Int64(now.timeIntervalSince1970 * 1000), votedNames: votedNames, limit: limit
        ))
    }

    /// ランキングの行の下に置くもの。読めていなければ nil。
    /// `enabled` が false (順位を伏せるお題の開催中) のときは、自分のコメントだけが入る。
    func inline(signedIn: Bool, now: Date = .now) -> PollCommentInlineView? {
        guard let top else { return nil }
        return pollCommentInline(input: PollCommentInlineInput(
            top: top, mine: mine, hides: hides, signedIn: signedIn, nowMs: Int64(now.timeIntervalSince1970 * 1000)
        ))
    }

    // MARK: - 投票した行の真下の欄

    /// 投票した直後に、その行の真下に欄を開く (もう書いた・書けない人には `canComposeInline` が false)。
    func openInlineCompose(entityId: String) {
        guard canComposeInline else { return }
        if inlineComposeEntityId != entityId || !isInlineComposeOpen {
            if inlineComposeEntityId != entityId { draft = "" }
            rejection = nil
        }
        inlineComposeEntityId = entityId
        draftEntityId = entityId
        isInlineComposeOpen = true
    }

    /// ×。欄を 1 行の入口に縮める (入口を押せばまた開く)。
    func closeInlineCompose() {
        isInlineComposeOpen = false
    }

    /// 投票を取り消したなど、その行に欄を出さなくなったとき。
    func dropInlineCompose() {
        inlineComposeEntityId = nil
        isInlineComposeOpen = false
    }

    var canComposeInline: Bool { pollCommentCanComposeInline(mine: mine) }

    /// 欄から送る。送れたら欄は自分のコメントに置き換わる。
    func sendInline() async {
        if await send() { dropInlineCompose() }
    }

    // MARK: - ♥

    func toggleLike(_ id: String) async {
        guard var me = mine, !likeBusyIds.contains(id), let beforeCount = likeCount(of: id) else { return }
        let on = !me.likedIds.contains(id)
        let beforeMine = me
        // 先に見た目を変える (押した手応えをすぐ返す)。
        me.likedIds = on ? me.likedIds + [id] : me.likedIds.filter { $0 != id }
        mine = me
        setLikeCount(id, on ? beforeCount + 1 : max(beforeCount, 1) - 1)
        likeBusyIds.insert(id)
        defer { likeBusyIds.remove(id) }
        do {
            let json = try await api.send(pollCommentRequest(op: .like(commentId: id, on: on)))
            if let result = pollCommentLikeFromJson(json: json) {
                setLikeCount(id, result.likeCount)
            }
        } catch {
            mine = beforeMine
            setLikeCount(id, beforeCount)
            errorMessage = String(localized: L10n.Polls.commentLikeFailed)
        }
    }

    /// ♥ の数。一覧と行の下の両方を見る (行の下の分は一覧に無いことがある)。
    private func likeCount(of id: String) -> UInt32? {
        if let c = comments.first(where: { $0.id == id }) { return c.likeCount }
        for group in top?.groups ?? [] {
            if let c = group.comments.first(where: { $0.id == id }) { return c.likeCount }
        }
        return nil
    }

    private func setLikeCount(_ id: String, _ count: UInt32) {
        if let i = comments.firstIndex(where: { $0.id == id }) { comments[i].likeCount = count }
        guard var t = top else { return }
        for g in t.groups.indices {
            for c in t.groups[g].comments.indices where t.groups[g].comments[c].id == id {
                t.groups[g].comments[c].likeCount = count
            }
        }
        top = t
    }

    // MARK: - Bad

    /// Bad を付ける・取り消す。付けたものは自分の画面で畳まれる (コアの BadByMe)。
    func toggleBad(_ id: String) async {
        guard var me = mine, !likeBusyIds.contains(id) else { return }
        let on = !me.badIds.contains(id)
        let before = me
        me.badIds = on ? me.badIds + [id] : me.badIds.filter { $0 != id }
        me.reportedIds = on ? me.reportedIds + [id] : me.reportedIds.filter { $0 != id }
        mine = me
        likeBusyIds.insert(id)
        defer { likeBusyIds.remove(id) }
        do {
            _ = try await api.send(pollCommentRequest(op: .bad(commentId: id, on: on)))
        } catch {
            mine = before
            errorMessage = String(localized: L10n.Polls.commentBadFailed)
        }
    }

    // MARK: - 非表示 (端末だけ)

    func hide(_ comment: PollComment, wholeAuthor: Bool) {
        if wholeAuthor, let author = comment.authorPublicId {
            if !hides.authorPublicIds.contains(author) { hides.authorPublicIds.append(author) }
        } else if !hides.commentIds.contains(comment.id) {
            hides.commentIds.append(comment.id)
        }
        hideStore.save(hides)
    }

    /// 「戻す」。書き手ごと隠していれば書き手の非表示を外す。
    func restore(_ row: PollCommentRow) {
        hides.commentIds.removeAll { $0 == row.comment.id }
        if row.hiddenByAuthor, let author = row.comment.authorPublicId {
            hides.authorPublicIds.removeAll { $0 == author }
        }
        hideStore.save(hides)
    }

    /// 「表示」(通報が多いため畳んだもの)。
    func reveal(_ id: String) {
        revealedIds.insert(id)
    }

    // MARK: - 通報

    func report(_ id: String, reason: String) async -> Bool {
        do {
            _ = try await api.send(pollCommentRequest(op: .report(commentId: id, reason: reason)))
            // 通報したものは自分の画面からすぐ消す。
            if var me = mine, !me.reportedIds.contains(id) {
                me.reportedIds.append(id)
                mine = me
            }
            return true
        } catch {
            errorMessage = String(localized: L10n.Polls.commentReportFailedRetry)
            return false
        }
    }

    // MARK: - 書く・直す・消す

    /// 書くシートを開く。直すときは今の本文と投票先から始める。
    func startCompose() {
        guard let mine else { return }
        draft = mine.comment?.body ?? ""
        draftEntityId = pollCommentDefaultEntity(mine: mine)
        rejection = nil
        isComposing = true
    }

    var votedEntityIds: [String] { mine?.votedEntityIds ?? [] }

    var draftView: PollCommentDraftView {
        pollCommentDraft(body: draft, rejection: rejection)
    }

    /// 送る。送れたら true (シートを閉じる)。断られたら `rejection` に入れて欄の下に出す。
    func send() async -> Bool {
        guard draftView.canSend, !isSending else { return false }
        isSending = true
        defer { isSending = false }
        let body = draft
        do {
            let json = try await api.send(pollCommentRequest(op: .write(pollId: pollId, entityId: draftEntityId, body: body)))
            rejection = nil
            if let written = pollCommentWrittenFromJson(json: json) {
                if var me = mine {
                    me.comment = written
                    mine = me
                }
                if let i = comments.firstIndex(where: { $0.id == written.id }) {
                    comments[i] = written
                } else if written.status == .published {
                    total += 1
                }
            }
            if top != nil { await loadTop() }
            return true
        } catch let failure as PollCommentFailure {
            rejection = failure.status == 0
                ? nil
                : pollCommentRejection(status: UInt16(clamping: failure.status), responseJson: failure.body, sentBody: body)
            if failure.status == 0 { errorMessage = String(localized: L10n.Polls.commentOffline) }
            return false
        } catch {
            errorMessage = String(localized: L10n.Polls.commentSendFailed)
            return false
        }
    }

    /// 自分のひとことを取り下げる。
    func withdraw() async {
        guard let mineComment = mine?.comment else { return }
        do {
            _ = try await api.send(pollCommentRequest(op: .withdraw(pollId: pollId)))
            if var me = mine {
                me.comment = nil
                mine = me
            }
            if comments.contains(where: { $0.id == mineComment.id }) {
                comments.removeAll { $0.id == mineComment.id }
                if mineComment.status == .published, total > 0 { total -= 1 }
            }
            if top != nil { await loadTop() }
        } catch {
            errorMessage = String(localized: L10n.Polls.commentDeleteFailed)
        }
    }
}

extension PollComment: Identifiable {}
