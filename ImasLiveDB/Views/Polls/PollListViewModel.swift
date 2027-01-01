import Foundation
import Observation

/// お題一覧 (開催中 / 終了) の取得状態 (Presentation)。
/// データ取得は `CommunityVoting` プロトコル越しなのでフェイク注入で単体テストできる。
///
/// 開催中タブは 4 つの切り替え (ランキング / 急上昇 / 新着 / 本日締切、`PollFeed`) の並びで 20 件ずつ、
/// 末尾まで見たら続きを読む (一度に全件は読まない)。
/// 終了タブは月 (日本時間) ごとに読む。最初は新しい月だけ取り、末尾まで見たら 1 か月ずつさかのぼる
/// (件数で切ると古いお題が出なくなるため)。並びは月の中に効き、月の区切りは新しい月からのまま。
///
/// 並びはサーバが付ける (開催中は 20 件ずつしか読まないので、手元で並べ直すと 21 件目以降と食い違う)。
@MainActor
@Observable
final class PollListViewModel {
    private let voting: any CommunityVoting

    /// 開催中タブの 1 ページの件数。
    static let activePageSize = 20
    /// サーバが 1 回に返す上限 (`GET /polls` の limit の最大)。終了タブの 1 ページの件数でもある。
    static let maxPageSize = 100

    private(set) var activePolls: [Poll] = []
    /// 開催中にまだ読んでいない続きがあるか (直前のページが満杯だった)。
    private(set) var hasMoreActive = false
    /// 終了したお題がある月 (新しい月から)。
    private(set) var pastMonths: [PollMonth] = []
    /// 読み込んだ月。`pastMonths` の先頭から順に埋まる。
    private(set) var pastSections: [PollMonthSection] = []
    private(set) var isLoading = false
    private(set) var isLoadingMore = false
    private(set) var loadError: String?
    /// 担当のお題 (担当アイドル・担当のユニットが主役の開催中のお題)。
    private(set) var pickSubjectPolls: [Poll] = []
    /// 種類の絞り込み (端末で絞る)。nil = すべて。
    var kindFilter: PollTargetType?
    /// 結果を X に投稿したかの絞り込み (運営だけ。終了タブだけに効き、端末で絞る)。
    var xPostFilter: PollXPostFilter = .all
    /// カテゴリの絞り込み (`wire`)。nil = すべて。読み込みごとサーバで絞る (`category=`)。
    /// 開催中は 20 件ずつしか読まないので、端末で絞ると 21 件目以降のそのカテゴリのお題が出てこない。
    private(set) var categoryFilter: String?
    /// 開催中の 4 つの切り替え (並べる順・名前・API の並びはコア)。
    let feedOptions: [PollFeedOption] = pollFeedOptions()
    /// 選んでいる切り替え。
    private(set) var feed: PollFeed = pollFeedDefault()
    /// いま一覧に出ている並び。切り替えた直後は次の一覧が届くまで前の並びのまま
    /// (前の一覧に、次の並びの順位や「明日以降」を付けないため)。
    private(set) var shownFeed: PollFeed = pollFeedDefault()
    /// 並びごとに最後に読んだ先頭のページ。切り替えたときに先に出しておき、読み直して差し替える。
    private var firstPages: [PollFeed: [Poll]] = [:]
    /// 終了タブの並び。
    private(set) var pastSort = PollListSort.pastDefault
    /// 開催中 / 終了のお題の総数。開催中を読むたびに取り直す。取れていなければ nil。
    private(set) var counts: PollCounts?

    nonisolated init(voting: any CommunityVoting) {
        self.voting = voting
    }

    func polls(active: Bool) -> [Poll] { active ? filtered(activePolls) : pastSections.flatMap(visiblePolls) }

    /// 終了タブの 1 か月分のうち、絞り込みに合うもの。
    func visiblePolls(_ section: PollMonthSection) -> [Poll] {
        filtered(section.polls).filter(xPostFilter.includes)
    }

    /// 終了タブに出す月。サーバか X 投稿の絞り込みで空になった月は見出しごと出さない。
    var visiblePastSections: [PollMonthSection] {
        pastSections.filter {
            (categoryFilter == nil || !$0.polls.isEmpty) && (xPostFilter == .all || !visiblePolls($0).isEmpty)
        }
    }

    /// 絞り込む前に 1 件でもあるか (絞り込みで空になっても、一覧と絞り込みのメニューは出したままにする)。
    func hasAny(active: Bool) -> Bool {
        if active { return !activePolls.isEmpty || (categoryFilter != nil && counts != nil) }
        return pastSections.contains { !$0.polls.isEmpty }
    }

    /// 種類・カテゴリの絞り込みを掛けた並び (カテゴリはサーバで絞った後だが、担当のお題はここで絞る)。
    func filtered(_ polls: [Poll]) -> [Poll] {
        polls.filter { poll in
            (kindFilter.map { poll.targetType == $0 } ?? true) && (categoryFilter.map { poll.category == $0 } ?? true)
        }
    }

    /// 絞り込みのメニューに並べるカテゴリの組。種類を選んでいればその種類の組だけ、
    /// 選んでいなければアイドル系・曲系の組を見出し (その組の種類の名前) で分けて並べる。
    var categoryGroups: [PollCategoryGroup] {
        PollCategoryGroup.groups(for: kindFilter.map { [$0] } ?? PollTargetType.inCreateOrder)
    }

    /// 終了タブの絞り込みのメニューの今の値 (「まだ投稿していない · 曲」)。
    var pastFilterLabel: String {
        guard xPostFilter != .all else { return filterLabel }
        return kindFilter == nil && categoryFilter == nil ? xPostFilter.label : "\(xPostFilter.label) · \(filterLabel)"
    }

    /// 絞り込みのメニューの今の値 (「曲 · 季節・時間」)。
    var filterLabel: String {
        let category = categoryFilter.flatMap { wire in
            categoryGroups.lazy.flatMap(\.options).first { $0.wire == wire }?.label
        }
        switch (kindFilter?.label, category) {
        case let (kind?, category?): return "\(kind) · \(category)"
        case let (kind?, nil): return kind
        case let (nil, category?): return category
        case (nil, nil): return String(localized: L10n.Polls.listFilterAll)
        }
    }

    /// 種類の絞り込みを変える。選んでいたカテゴリがその種類の組に無ければ外して読み直す。
    func changeKindFilter(_ kind: PollTargetType?) async {
        kindFilter = kind
        if let kind, let categoryFilter, pollCategory(target: kind.cardTarget, wire: categoryFilter) == nil {
            await changeCategoryFilter(nil)
        }
    }

    /// カテゴリの絞り込みを変えて、開催中と (読んでいれば) 終了を先頭から読み直す。
    func changeCategoryFilter(_ wire: String?) async {
        guard wire != categoryFilter else { return }
        categoryFilter = wire
        firstPages = [:]
        await load(active: true, resetPaging: true)
        if !pastMonths.isEmpty { await load(active: false, resetPaging: true) }
    }

    /// 終了タブの月の見出しの件数と、その月にまだ続きがあって「件以上」になるか。
    /// カテゴリ・X 投稿で絞っていれば読んだ中の件数 (月の件数は絞る前の数)。
    func pastCount(_ section: PollMonthSection) -> (count: Int, isPartial: Bool) {
        if xPostFilter != .all { return (visiblePolls(section).count, section.hasMore) }
        if categoryFilter != nil { return (section.polls.count, section.hasMore) }
        return (section.month.count, false)
    }

    /// 担当のお題を読む。`keys` は `idol:ID` / `unit:ID` (担当アイドルとそのユニット、20 個まで)。
    func loadPickSubjects(keys: [String]) async {
        guard !keys.isEmpty else { pickSubjectPolls = []; return }
        pickSubjectPolls = (try? await voting.pollsBySubjects(keys: Array(keys.prefix(20)), includeEnded: false)) ?? []
    }

    /// 終了タブにまだ読んでいない続き (最後の月の残りか、古い月) があるか。
    var hasMorePast: Bool { pastSections.last?.hasMore == true || pastSections.count < pastMonths.count }

    /// 終了タブで読んだ件数と月の数。絞り込みで 1 件も増えなかったときも続きを読む印を出し直すための値。
    /// 読み直しと重なって続きを読まずに終わったときも変わる。
    var pastProgress: [Int] { [pastSections.count, pastSections.last?.polls.count ?? 0, pastAttempt] }
    private var pastAttempt = 0

    /// 終了タブの続きが読めなかったあと、もう一度読む (案内を消すと、続きを読む印が出て読み始める)。
    func retryPast() { loadError = nil }

    /// 開催中の並び (選んでいる切り替えのもの)。
    private var activeSort: PollListSort {
        feedOptions.first { $0.feed == feed }.map(PollListSort.init(option:)) ?? .endingSoonest
    }

    /// 作った直後に先頭へ差し込んだお題 (並びの位置ではないので順位を付けない)。次の読み直しで消す。
    private var insertedIds: Set<String> = []

    /// ランキングの行の頭に出す順位。票の合計が同じお題は同じ順位 (お題の中の順位と同じ数え方)。ほかの並びでは空。
    func ranks(of polls: [Poll]) -> [String: Int] {
        guard feedOptions.contains(where: { $0.feed == shownFeed && $0.showsRank }) else { return [:] }
        let ranked = polls.filter { !insertedIds.contains($0.id) }
        let ranks = pollCompetitionRanks(votes: ranked.map { UInt32(clamping: $0.totalVotes ?? 0) })
        return Dictionary(zip(ranked.map(\.id), ranks.map { Int($0) }), uniquingKeysWith: { first, _ in first })
    }

    func feedLabel(_ feed: PollFeed) -> String { feedOptions.first { $0.feed == feed }?.label ?? "" }

    /// 「本日締切」の一覧を、今日 (次の朝 4 時まで) のぶんと明日以降に分ける。
    func splitByToday(_ polls: [Poll], now: Date = Date()) -> (today: [Poll], later: [Poll]) {
        let split = polls.partitioned { pollEndsToday(endsAtMs: $0.endsAtMs, nowMs: Poll.epochMs(now)) }
        return (split.matching, split.rest)
    }

    /// 開催中の一覧の頭に出す件数と、まだ続きがあって「件以上」になるか。
    /// 「本日締切」は今日のぶんの数。種類で絞っているときは、読んだ中の件数 (種類は端末で絞るため)。
    func activeCount(now: Date = Date()) -> (count: Int, isPartial: Bool) {
        // 自分が通報したお題は一覧に出さないので、数にも入れない。
        let visible = polls(active: true).filter { pollListShows(reportedByMe: $0.reportedByMe == true) }
        if shownFeed == .endingToday {
            // 締切の近い順なので、明日以降のお題まで読んでいれば今日のぶんは読み切っている。
            let readAllToday = !hasMoreActive
                || activePolls.contains { !pollEndsToday(endsAtMs: $0.endsAtMs, nowMs: Poll.epochMs(now)) }
            return (splitByToday(visible, now: now).today.count, !readAllToday)
        }
        if kindFilter == nil, let total = totalCount(active: true) { return (total, false) }
        return (visible.count, hasMoreActive)
    }

    /// 一覧の頭に出す総数。開催中は `GET /polls/counts`、終了は月ごとの件数の合計。
    /// 開催中の総数がまだ取れていなければ nil (読んだ件数を総数のように見せない)。
    /// カテゴリで絞っているときは件数の口が絞りを知らないので、読み切ったときだけ読んだ件数を出す。
    func totalCount(active: Bool) -> Int? {
        if !active, xPostFilter != .all { return hasMorePast ? nil : polls(active: false).count }
        if categoryFilter != nil {
            if active { return hasMoreActive ? nil : activePolls.count }
            return hasMorePast ? nil : pastSections.reduce(0) { $0 + $1.polls.count }
        }
        if active { return counts?.active }
        return pastMonths.isEmpty ? nil : pastMonths.reduce(0) { $0 + $1.count }
    }

    /// - Parameter resetPaging: true なら読み進めた続きを捨てて先頭のページ (月) だけ読み直す (並びを変えたとき)。
    ///   false なら詳細から戻ったときの読み直しとして、読み進めたところまで畳まない。
    func load(active: Bool, resetPaging: Bool = false) async {
        isLoading = true
        defer {
            isLoading = false
            if !active { pastAttempt += 1 }
        }
        do {
            if active {
                let feed = self.feed
                let sort = activeSort
                let category = categoryFilter
                let limit = resetPaging
                    ? Self.activePageSize
                    : min(Self.maxPageSize, max(Self.activePageSize, activePolls.count))
                // 総数は一覧と並べて取る。取れなくても一覧は出す (並び替えの行に件数が出ないだけ)。
                let voting = self.voting
                async let newCounts = try? await voting.pollCounts()
                let page = try await voting.activePolls(offset: 0, limit: limit, sort: sort, category: category)
                let fetchedCounts = await newCounts
                // 待っている間に並び・カテゴリを変えられていたら、古い結果で上書きしない。
                guard feed == self.feed, category == categoryFilter else { return }
                activePolls = page
                shownFeed = feed
                insertedIds = []
                firstPages[feed] = Array(page.prefix(Self.activePageSize))
                hasMoreActive = page.count == limit
                if let fetchedCounts { counts = fetchedCounts }
            } else {
                let sort = pastSort
                let category = categoryFilter
                let months = try await voting.pollMonths()
                let keep = months.prefix(resetPaging ? 1 : max(1, pastSections.count))
                let loaded = try await sections(for: Array(keep), readCount: resetPaging ? 0 : keep.last.flatMap { last in pastSections.first { $0.month.month == last.month }?.polls.count } ?? 0,
                                                sort: sort, category: category)
                guard sort == pastSort, category == categoryFilter else { return }
                pastSections = loaded
                pastMonths = months
            }
            loadError = nil
        } catch {
            loadError = Self.message(for: error)
        }
    }

    /// 開催中の切り替えを変えて、先頭から読み直す。
    /// 前に読んだ並びなら先にその一覧を出す。初めての並びは、届くまで今の一覧を出しておく
    /// (空にすると読み込み中の表示に切り替わって画面が跳ねる)。
    func changeFeed(_ next: PollFeed) async {
        guard next != feed else { return }
        feed = next
        if let page = firstPages[next] {
            activePolls = page
            hasMoreActive = page.count == Self.activePageSize
            shownFeed = next
        }
        await load(active: true, resetPaging: true)
        // 読めなかったときは、出ている一覧の並びに切り替えを戻す (名前と中身を食い違わせない)。
        if feed == next, shownFeed != next, loadError != nil { feed = shownFeed }
    }

    /// 終了タブの並びの軸を変える。向きは新しい順・多い順に戻す。前の軸で選んだ向きを持ち越すと、
    /// 「票数順」が少ない順から始まるような、選んだ直後に意図と逆の並びになる (曲一覧と同じ)。
    func changePastSortKey(_ key: PollSortKey) async {
        await applyPast(PollListSort(key: key, ascending: false))
    }

    /// 終了タブの並びの向き (昇順 / 降順) を変える。
    func changePastSortAscending(_ ascending: Bool) async {
        await applyPast(PollListSort(key: pastSort.key, ascending: ascending))
    }

    private func applyPast(_ sort: PollListSort) async {
        guard sort != pastSort else { return }
        pastSort = sort
        // さかのぼった月は古い並びのものなので捨て、新しい月から読み直す。読み直すまでは今の一覧を出しておく。
        await load(active: false, resetPaging: true)
    }

    /// 開催中タブの続きを読む。末尾の行が見えたときに呼ぶ。
    func loadMoreActive() async {
        guard hasMoreActive, !isLoadingMore, !isLoading else { return }
        isLoadingMore = true
        defer { isLoadingMore = false }
        let offset = activePolls.count
        let feed = self.feed
        let sort = activeSort
        let category = categoryFilter
        do {
            let page = try await voting.activePolls(offset: offset, limit: Self.activePageSize, sort: sort,
                                                    category: category)
            // 待っている間に読み直し・並び替えで中身が入れ替わっていたら付け足さない。
            guard activePolls.count == offset, feed == self.feed, category == categoryFilter else { return }
            let known = Set(activePolls.map(\.id))
            activePolls += page.filter { !known.contains($0.id) }
            hasMoreActive = page.count == Self.activePageSize
            loadError = nil
        } catch {
            loadError = Self.message(for: error)
        }
    }

    /// 終了タブの続きを読む。最後の月に残りがあればその次のページ、読み切っていれば 1 か月古い月。
    /// 末尾の行が見えたときに呼ぶ。
    func loadMorePast() async {
        guard hasMorePast, !isLoadingMore, !isLoading else { return }
        isLoadingMore = true
        defer { isLoadingMore = false }
        if let last = pastSections.last, last.hasMore { return await loadRest(of: last) }
        let month = pastMonths[pastSections.count]
        let sort = pastSort
        let category = categoryFilter
        do {
            let polls = try await voting.pastPolls(month: month.month, offset: 0, limit: Self.maxPageSize, sort: sort,
                                                   category: category)
            // 待っている間に読み直し・並び替えで中身が入れ替わっていたら付け足さない。
            guard pastSections.count < pastMonths.count, pastMonths[pastSections.count] == month, sort == pastSort,
                  category == categoryFilter
            else { return pastAttempt += 1 }
            pastSections.append(PollMonthSection(month: month, polls: polls, hasMore: polls.count == Self.maxPageSize))
            loadError = nil
        } catch {
            loadError = Self.message(for: error)
        }
    }

    /// 最後の月の次のページを足す (1 か月に 100 件を超えることがある)。
    private func loadRest(of section: PollMonthSection) async {
        let offset = section.polls.count
        let sort = pastSort
        let category = categoryFilter
        do {
            let page = try await voting.pastPolls(month: section.id, offset: offset, limit: Self.maxPageSize, sort: sort,
                                                  category: category)
            // 待っている間に読み直し・並び替えで中身が入れ替わっていたら付け足さない。
            guard let last = pastSections.last, last.id == section.id, last.polls.count == offset, sort == pastSort,
                  category == categoryFilter
            else { return pastAttempt += 1 }
            let known = Set(last.polls.map(\.id))
            pastSections[pastSections.count - 1] = PollMonthSection(
                month: last.month, polls: last.polls + page.filter { !known.contains($0.id) },
                hasMore: page.count == Self.maxPageSize)
            loadError = nil
        } catch {
            loadError = Self.message(for: error)
        }
    }

    /// 作成直後のお題を一覧へ即時反映する (開催中のみ先頭に差し込む)。
    /// どの切り替えでも先頭に出す (作った直後に自分のお題が見えることを優先する。次の読み直しで並びの位置に戻る)。
    func insertCreated(_ poll: Poll) {
        guard poll.isActive, categoryFilter == nil || poll.category == categoryFilter else { return }
        activePolls.insert(poll, at: 0)
        insertedIds.insert(poll.id)
        firstPages = [:]
        if let counts { self.counts = PollCounts(active: counts.active + 1, past: counts.past) }
    }

    /// 月ごとに読む。続きを足せるのは最後の月だけなので、それより新しい月は読み切る。
    /// 最後の月は、前に読んだ件数 (`readCount`) までは読み直し、続きを畳まない。
    private func sections(for months: [PollMonth], readCount: Int, sort: PollListSort,
                          category: String?) async throws -> [PollMonthSection] {
        var result: [PollMonthSection] = []
        for month in months {
            let target = month.month == months.last?.month ? readCount : .max
            var offset = 0
            var polls: [Poll] = []
            var hasMore = false
            repeat {
                let page = try await voting.pastPolls(month: month.month, offset: offset, limit: Self.maxPageSize,
                                                      sort: sort, category: category)
                offset += page.count
                let known = Set(polls.map(\.id))
                polls += page.filter { !known.contains($0.id) }
                hasMore = page.count == Self.maxPageSize
            } while hasMore && offset < target
            result.append(PollMonthSection(month: month, polls: polls, hasMore: hasMore))
        }
        return result
    }

    private static func message(for error: Error) -> String {
        (error as? APIClientError)?.errorDescription ?? String(localized: L10n.Polls.errorNetwork)
    }
}

private extension Array {
    /// 並びを保ったまま、条件に合うものと残りに分ける。
    func partitioned(_ matches: (Element) -> Bool) -> (matching: [Element], rest: [Element]) {
        var matching: [Element] = []
        var rest: [Element] = []
        for element in self {
            if matches(element) { matching.append(element) } else { rest.append(element) }
        }
        return (matching, rest)
    }
}
