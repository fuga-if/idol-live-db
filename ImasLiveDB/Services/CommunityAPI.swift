import Foundation
import OSLog

private let logger = Logger(subsystem: "com.fugaif.ImasLiveDB", category: "community_api")

/// コミュニティ集計 API クライアント。X-Device-Id ヘッダを自動付与する。
actor CommunityAPI {
    static let shared = CommunityAPI()
    private init() {}

    /// キャッシュ済みパレット
    private var cachedPalette: [PenlightPaletteEntry]?

    /// タグ一覧の短期メモリキャッシュ。タグ追加 UI を開き直すたびに /tags を取りに行くと
    /// 体感ロードが長いため、クエリ単位で TTL キャッシュして再オープンを即時化する。
    /// タグ作成/付与で件数が変わるので、その時はキャッシュを無効化する。
    private var tagsCache: [String: (tags: [CommunityTag], at: Date)] = [:]
    private let tagsCacheTTL: TimeInterval = 300

    /// タグ詳細 (タグ絞り込みで叩く /tags/:id) の TTL キャッシュ。tag_id 単位。
    /// 絞り込みでタグを付け外しするたびに毎回ネットワークを叩くのを防ぐ。
    /// タグ所属・票数は変化が緩やかで、自分のタグ付け時は即無効化されるため長めで安全。
    private var tagDetailCache: [String: (detail: TagDetailResponse, at: Date)] = [:]
    private let tagDetailCacheTTL: TimeInterval = 300

    /// タグ類似アイドル (/idols/:id/similar) の TTL キャッシュ。idol_id 単位。
    /// レスポンスは完全にユーザー非依存 (共有タグ数の集計のみ) で、タグ分布で決まり
    /// 変化が非常に緩やかなので長めの TTL で安全。自分のタグ付け/取消で類似関係が
    /// 変わりうるので、そのアイドルのエントリは無効化する。
    private var similarIdolsCache: [String: (response: SimilarIdolsResponse, at: Date)] = [:]
    private let similarIdolsCacheTTL: TimeInterval = 600

    /// タグ類似ユニット (/units/:id/similar) の TTL キャッシュ。unit_id 単位。similarIdolsCache と同じ理由・同じ TTL。
    private var similarUnitsCache: [String: (response: SimilarUnitsResponse, at: Date)] = [:]
    private let similarUnitsCacheTTL: TimeInterval = 600

    /// ペンライト投票集計 (/penlight/votes/:id) の TTL キャッシュ。song_id 単位。
    /// レスポンスに my_vote (自分の投票) が含まれるため **ユーザー固有** であり、
    /// エッジ共有キャッシュには絶対載せられない (端末ごとに my_vote が異なる)。
    /// per-device のメモリキャッシュのみ許可。集計なので変化は中程度、TTL は短め (60s)。
    /// 自分が投票/取消したらその曲を即無効化する (my_vote が古いと UI が誤表示になる)。
    private var penlightVotesCache: [String: (result: PenlightVoteResult, at: Date)] = [:]
    private let penlightVotesCacheTTL: TimeInterval = 60

    /// 曲タグ一覧 (/songs/:id/tags) の TTL キャッシュ。song_id 単位。
    /// レスポンスに my_tag_ids (自分が付けたタグ) が含まれるため **ユーザー固有**。
    /// エッジ共有キャッシュ禁止。per-device メモリキャッシュのみ。曲詳細を開くたびに叩かれる。
    /// 票数集計の変化は緩やかだが、自分のタグ付け/取消で my_tag_ids が変わるので即無効化する。
    private var songTagsCache: [String: (response: SongTagListResponse, at: Date)] = [:]
    private let songTagsCacheTTL: TimeInterval = 120

    /// アイドルタグ一覧 (/idols/:id/tags) の TTL キャッシュ。song 版と同じ理由・同じ TTL。
    private var idolTagsCache: [String: (response: IdolTagListResponse, at: Date)] = [:]
    private let idolTagsCacheTTL: TimeInterval = 120

    /// ユニットタグ一覧 (/units/:id/tags) の TTL キャッシュ。idol 版と同じ理由・同じ TTL。
    private var unitTagsCache: [String: (response: UnitTagListResponse, at: Date)] = [:]
    private let unitTagsCacheTTL: TimeInterval = 120

    /// アイドルタグマスタ一覧 (/idol-tags) の TTL キャッシュ。tagsCache (曲タグマスタ) と同じ理由・同じ TTL。
    private var idolTagCatalogCache: [String: (tags: [CommunityTag], at: Date)] = [:]

    /// アイドルタグマスタ詳細 (/idol-tags/:id) の TTL キャッシュ。tagDetailCache と同じ理由・同じ TTL。
    private var idolTagDetailCache: [String: (detail: IdolTagDetailResponse, at: Date)] = [:]

    /// ユニットタグマスタ一覧 (/unit-tags) の TTL キャッシュ。idolTagCatalogCache と同じ理由・同じ TTL。
    private var unitTagCatalogCache: [String: (tags: [CommunityTag], at: Date)] = [:]

    /// ユニットタグマスタ詳細 (/unit-tags/:id) の TTL キャッシュ。idolTagDetailCache と同じ理由・同じ TTL。
    private var unitTagDetailCache: [String: (detail: UnitTagDetailResponse, at: Date)] = [:]

    /// タグ活動サマリ (/tags/activity) の TTL キャッシュ。完全にユーザー非依存 (自分のタグ付けの有無に
    /// 関わらず同じ集計) なので、エッジキャッシュ (10分) に合わせて端末側も同程度の TTL でよい。
    private var tagActivityCache: (response: TagActivityResponse, at: Date)?
    private let tagActivityCacheTTL: TimeInterval = 600

    /// タグ一覧・タグ詳細の両キャッシュを無効化する (タグ作成/付与/取消で件数・票数が変わるため)。
    /// あわせて、その曲/アイドル/ユニットのタグ集計に依存するタグ一覧・類似コンテンツキャッシュも単位で無効化する。
    private func invalidateTagsCache(songId: String? = nil, idolId: String? = nil, unitId: String? = nil) {
        tagsCache.removeAll()
        tagDetailCache.removeAll()
        if let songId {
            songTagsCache[songId] = nil
        }
        if let idolId {
            idolTagsCache[idolId] = nil
            // 自分のタグ付けは類似関係 (共有タグ) を変えうるので、そのアイドルの類似キャッシュも捨てる。
            similarIdolsCache[idolId] = nil
        }
        if let unitId {
            unitTagsCache[unitId] = nil
            // 自分のタグ付けは類似関係 (共有タグ) を変えうるので、そのユニットの類似キャッシュも捨てる。
            similarUnitsCache[unitId] = nil
        }
    }

    /// アイドルタグマスタ (idol_tag_master) 一覧・詳細キャッシュを無効化する。曲タグ側とはプールが
    /// 別なので invalidateTagsCache とは独立に管理する。
    private func invalidateIdolTagCatalogCache() {
        idolTagCatalogCache.removeAll()
        idolTagDetailCache.removeAll()
    }

    /// ユニットタグマスタ (unit_tag_master) 一覧・詳細キャッシュを無効化する。他プールとは独立に管理する。
    private func invalidateUnitTagCatalogCache() {
        unitTagCatalogCache.removeAll()
        unitTagDetailCache.removeAll()
    }

    // MARK: - Favorites

    func toggleFavorite(songId: String, value: Bool) async throws {
        struct Body: Encodable { let songId: String; let value: Bool }
        let _: FavoriteToggleResponse = try await APIClient.shared.request(
            "POST", path: "/favorites/toggle",
            body: Body(songId: songId, value: value)
        )
    }

    // MARK: - 全曲の数 (お気に入り・試聴・フル再生)

    private var statsCache: (stats: CommunityStats, at: Date)?
    private let statsCacheTTL: TimeInterval = 30 * 60

    /// 全曲の集計 (`GET /community/song-stats`)。応答は JSON のままコアが読む。30 分メモリに持つ。
    func songStats(forceRefresh: Bool = false) async throws -> CommunityStats {
        if !forceRefresh, let cached = statsCache, Date().timeIntervalSince(cached.at) < statsCacheTTL {
            return cached.stats
        }
        let data = try await APIClient.shared.requestData("GET", path: "/community/song-stats")
        guard let stats = communityStatsParse(json: String(decoding: data, as: UTF8.self)) else {
            throw APIClientError.decoding(URLError(.cannotParseResponse))
        }
        statsCache = (stats, Date())
        return stats
    }

    /// 再生回数のまとまりを送る。本文はコア (`playBatchBody`) が作った JSON そのまま。
    func sendPlayBatch(body: String) async throws {
        try await APIClient.shared.requestRawJSON("POST", path: "/plays/batch", jsonBody: body)
    }

    // MARK: - Penlight

    func votePenlight(songId: String, colors: [String]) async throws {
        struct Body: Encodable { let songId: String; let colors: [String] }
        try await APIClient.shared.requestVoid(
            "POST", path: "/penlight/vote",
            body: Body(songId: songId, colors: colors)
        )
        // 自分の投票で my_vote と集計が変わるので、その曲の集計キャッシュを無効化。
        penlightVotesCache[songId] = nil
    }

    func clearPenlightVote(songId: String) async throws {
        // クエリは URLQueryItem が自動エンコードするので raw のまま渡す。
        try await APIClient.shared.requestVoid(
            "DELETE", path: "/penlight/vote",
            query: ["song_id": songId]
        )
        // 自分の取消で my_vote と集計が変わるので、その曲の集計キャッシュを無効化。
        penlightVotesCache[songId] = nil
    }

    func penlightVotes(songId: String) async throws -> PenlightVoteResult {
        if let hit = penlightVotesCache[songId], Date().timeIntervalSince(hit.at) < penlightVotesCacheTTL {
            return hit.result
        }
        // path は APIClient の URLComponents が 1 回エンコードする。 ここでの手動 encode は
        // 二重エンコードとなり、 サーバ側の decodeURIComponent 1 回では戻りきらず別キー扱いになる。
        // レスポンスに my_vote (ユーザー固有) を含むため per-device メモリキャッシュのみ。
        let result: PenlightVoteResult = try await APIClient.shared.request("GET", path: "/penlight/votes/\(songId)")
        penlightVotesCache[songId] = (result, Date())
        return result
    }

    func penlightPalette() async throws -> [PenlightPaletteEntry] {
        if let cached = cachedPalette { return cached }
        let result: [PenlightPaletteEntry] = try await APIClient.shared.request("GET", path: "/penlight/palette")
        cachedPalette = result
        return result
    }

    // MARK: - Tags

    func createTag(name: String, description: String? = nil, category: String? = nil, color: String? = nil) async throws -> CommunityTag {
        var body: [String: String] = ["name": name]
        if let description { body["description"] = description }
        if let category { body["category"] = category }
        if let color { body["color"] = color }
        // 同名タグが既存なら 409 で既存タグが返るので、それを採用して冪等にする (名前で一意)。
        let response: TagCreateResponse = try await APIClient.shared.request(
            "POST", path: "/tags", body: body, treatConflictAsSuccess: true
        )
        invalidateTagsCache()
        return response.tag
    }

    /// タグマスタ一覧 (/tags・/idol-tags・/unit-tags) を total に届くまでページを送って全件取る。
    /// ピッカーや絞り込みは全件を並べる前提なので、件数で切ると多いプールで後ろのタグが出なくなる。
    /// 1 ページはサーバの既定 (1000)。サーバは offset を 10000 で頭打ちにするので、ページ数にも上限を置く。
    private func fetchAllTagPages(path: String, search: String, category: String, sort: String) async throws -> [CommunityTag] {
        let pageSize = 1000
        let maxPages = 10
        var all: [CommunityTag] = []
        for _ in 0..<maxPages {
            var query: [String: String] = [
                "sort": sort,
                "limit": "\(pageSize)",
                "offset": "\(all.count)"
            ]
            if !search.isEmpty { query["search"] = search }
            if !category.isEmpty { query["category"] = category }
            let response: TagsListResponse = try await APIClient.shared.request("GET", path: path, query: query)
            all += response.tags
            if response.tags.count < pageSize || all.count >= response.total { break }
        }
        return all
    }

    func tags(search: String = "", category: String = "", sort: String = "popular") async throws -> [CommunityTag] {
        let cacheKey = "\(sort)|\(category)|\(search)"
        if let hit = tagsCache[cacheKey], Date().timeIntervalSince(hit.at) < tagsCacheTTL {
            return hit.tags
        }
        let tags = try await fetchAllTagPages(path: "/tags", search: search, category: category, sort: sort)
        tagsCache[cacheKey] = (tags, Date())
        return tags
    }

    // path に渡す ID 系は全て raw のまま。 APIClient.URLComponents が path セグメントを
    // 自動で 1 回エンコードする。 手動 addingPercentEncoding を被せると二重エンコードになり、
    // サーバ側の decodeURIComponent 1 回では戻りきらず別キー扱いになる致命バグになる。

    func tag(id: String) async throws -> TagDetailResponse {
        if let hit = tagDetailCache[id], Date().timeIntervalSince(hit.at) < tagDetailCacheTTL {
            return hit.detail
        }
        let detail: TagDetailResponse = try await APIClient.shared.request("GET", path: "/tags/\(id)")
        tagDetailCache[id] = (detail, Date())
        return detail
    }

    func updateTag(id: String, description: String? = nil, category: String? = nil, color: String? = nil) async throws -> CommunityTag {
        var body: [String: String] = [:]
        if let description { body["description"] = description }
        if let category { body["category"] = category }
        if let color { body["color"] = color }
        let response: [String: CommunityTag] = try await APIClient.shared.request("PUT", path: "/tags/\(id)", body: body)
        guard let tag = response["tag"] else { throw URLError(.badServerResponse) }
        invalidateTagsCache()
        return tag
    }

    /// タグ説明の履歴の 1 ページの件数。
    static let tagHistoryPageSize = 30

    func tagHistory(id: String, before: Int?) async throws -> [TagHistoryEntry] {
        return try await APIClient.shared.request(
            "GET", path: "/tags/\(id)/history",
            query: ["limit": "\(Self.tagHistoryPageSize)", "before": before.map { "\($0)" }].compactMapValues { $0 }
        )
    }

    @discardableResult
    func applySongTags(songId: String, tagIds: [String]) async throws -> [String] {
        struct Body: Encodable { let tagIds: [String] }
        let response: SongTagApplyResponse = try await APIClient.shared.request(
            "POST", path: "/songs/\(songId)/tags",
            body: Body(tagIds: tagIds)
        )
        // 自分のタグ付けで my_tag_ids・票数・類似関係が変わるので該当 song も無効化。
        invalidateTagsCache(songId: songId)
        return response.appliedTagIds
    }

    func removeSongTag(songId: String, tagId: String) async throws {
        try await APIClient.shared.requestVoid(
            "DELETE", path: "/songs/\(songId)/tags/\(tagId)"
        )
        // 自分のタグ取消で my_tag_ids・票数・類似関係が変わるので該当 song も無効化。
        invalidateTagsCache(songId: songId)
    }

    func songTags(songId: String) async throws -> SongTagListResponse {
        if let hit = songTagsCache[songId], Date().timeIntervalSince(hit.at) < songTagsCacheTTL {
            return hit.response
        }
        // レスポンスに my_tag_ids (ユーザー固有) を含むため per-device メモリキャッシュのみ。
        let response: SongTagListResponse = try await APIClient.shared.request("GET", path: "/songs/\(songId)/tags")
        songTagsCache[songId] = (response, Date())
        return response
    }

    @discardableResult
    func applyIdolTags(idolId: String, tagIds: [String]) async throws -> [String] {
        struct Body: Encodable { let tagIds: [String] }
        let response: IdolTagApplyResponse = try await APIClient.shared.request(
            "POST", path: "/idols/\(idolId)/tags",
            body: Body(tagIds: tagIds)
        )
        // 自分のタグ付けで my_tag_ids・票数が変わるので該当 idol も無効化。
        invalidateTagsCache(idolId: idolId)
        return response.appliedTagIds
    }

    func removeIdolTag(idolId: String, tagId: String) async throws {
        try await APIClient.shared.requestVoid(
            "DELETE", path: "/idols/\(idolId)/tags/\(tagId)"
        )
        // 自分のタグ取消で my_tag_ids・票数が変わるので該当 idol も無効化。
        invalidateTagsCache(idolId: idolId)
    }

    func idolTags(idolId: String) async throws -> IdolTagListResponse {
        if let hit = idolTagsCache[idolId], Date().timeIntervalSince(hit.at) < idolTagsCacheTTL {
            return hit.response
        }
        // レスポンスに my_tag_ids (ユーザー固有) を含むため per-device メモリキャッシュのみ。
        let response: IdolTagListResponse = try await APIClient.shared.request("GET", path: "/idols/\(idolId)/tags")
        idolTagsCache[idolId] = (response, Date())
        return response
    }

    // MARK: - Unit Tags

    @discardableResult
    func applyUnitTags(unitId: String, tagIds: [String]) async throws -> [String] {
        struct Body: Encodable { let tagIds: [String] }
        let response: UnitTagApplyResponse = try await APIClient.shared.request(
            "POST", path: "/units/\(unitId)/tags",
            body: Body(tagIds: tagIds)
        )
        // 自分のタグ付けで my_tag_ids・票数が変わるので該当 unit も無効化。
        invalidateTagsCache(unitId: unitId)
        return response.appliedTagIds
    }

    func removeUnitTag(unitId: String, tagId: String) async throws {
        try await APIClient.shared.requestVoid(
            "DELETE", path: "/units/\(unitId)/tags/\(tagId)"
        )
        // 自分のタグ取消で my_tag_ids・票数が変わるので該当 unit も無効化。
        invalidateTagsCache(unitId: unitId)
    }

    func unitTags(unitId: String) async throws -> UnitTagListResponse {
        if let hit = unitTagsCache[unitId], Date().timeIntervalSince(hit.at) < unitTagsCacheTTL {
            return hit.response
        }
        // レスポンスに my_tag_ids (ユーザー固有) を含むため per-device メモリキャッシュのみ。
        let response: UnitTagListResponse = try await APIClient.shared.request("GET", path: "/units/\(unitId)/tags")
        unitTagsCache[unitId] = (response, Date())
        return response
    }

    // MARK: - Idol Tag Catalog (idol_tag_master — 曲タグとは別プール)

    /// アイドルタグを新規作成する。/tags (曲タグマスタ) とは別の /idol-tags エンドポイント。
    func createIdolTag(name: String, description: String? = nil, category: String? = nil, color: String? = nil) async throws -> CommunityTag {
        var body: [String: String] = ["name": name]
        if let description { body["description"] = description }
        if let category { body["category"] = category }
        if let color { body["color"] = color }
        let response: TagCreateResponse = try await APIClient.shared.request(
            "POST", path: "/idol-tags", body: body, treatConflictAsSuccess: true
        )
        invalidateIdolTagCatalogCache()
        return response.tag
    }

    func idolTagCatalog(search: String = "", category: String = "", sort: String = "popular") async throws -> [CommunityTag] {
        let cacheKey = "\(sort)|\(category)|\(search)"
        if let hit = idolTagCatalogCache[cacheKey], Date().timeIntervalSince(hit.at) < tagsCacheTTL {
            return hit.tags
        }
        let tags = try await fetchAllTagPages(path: "/idol-tags", search: search, category: category, sort: sort)
        idolTagCatalogCache[cacheKey] = (tags, Date())
        return tags
    }

    func idolTagDetail(id: String) async throws -> IdolTagDetailResponse {
        if let hit = idolTagDetailCache[id], Date().timeIntervalSince(hit.at) < tagDetailCacheTTL {
            return hit.detail
        }
        let detail: IdolTagDetailResponse = try await APIClient.shared.request("GET", path: "/idol-tags/\(id)")
        idolTagDetailCache[id] = (detail, Date())
        return detail
    }

    func updateIdolTag(id: String, description: String? = nil, category: String? = nil, color: String? = nil) async throws -> CommunityTag {
        var body: [String: String] = [:]
        if let description { body["description"] = description }
        if let category { body["category"] = category }
        if let color { body["color"] = color }
        let response: [String: CommunityTag] = try await APIClient.shared.request("PUT", path: "/idol-tags/\(id)", body: body)
        guard let tag = response["tag"] else { throw URLError(.badServerResponse) }
        invalidateIdolTagCatalogCache()
        return tag
    }

    func idolTagHistory(id: String, before: Int?) async throws -> [TagHistoryEntry] {
        return try await APIClient.shared.request(
            "GET", path: "/idol-tags/\(id)/history",
            query: ["limit": "\(Self.tagHistoryPageSize)", "before": before.map { "\($0)" }].compactMapValues { $0 }
        )
    }

    func reportIdolTag(id: String, reason: String? = nil) async throws {
        var body: [String: String] = [:]
        if let reason { body["reason"] = reason }
        try await APIClient.shared.requestVoid(
            "POST", path: "/idol-tags/\(id)/report",
            body: body
        )
    }

    // MARK: - Unit Tag Catalog (unit_tag_master — 曲/アイドルタグとは別プール)

    /// ユニットタグを新規作成する。/tags・/idol-tags とは別の /unit-tags エンドポイント。
    func createUnitTag(name: String, description: String? = nil, category: String? = nil, color: String? = nil) async throws -> CommunityTag {
        var body: [String: String] = ["name": name]
        if let description { body["description"] = description }
        if let category { body["category"] = category }
        if let color { body["color"] = color }
        let response: TagCreateResponse = try await APIClient.shared.request(
            "POST", path: "/unit-tags", body: body, treatConflictAsSuccess: true
        )
        invalidateUnitTagCatalogCache()
        return response.tag
    }

    func unitTagCatalog(search: String = "", category: String = "", sort: String = "popular") async throws -> [CommunityTag] {
        let cacheKey = "\(sort)|\(category)|\(search)"
        if let hit = unitTagCatalogCache[cacheKey], Date().timeIntervalSince(hit.at) < tagsCacheTTL {
            return hit.tags
        }
        let tags = try await fetchAllTagPages(path: "/unit-tags", search: search, category: category, sort: sort)
        unitTagCatalogCache[cacheKey] = (tags, Date())
        return tags
    }

    func unitTagDetail(id: String) async throws -> UnitTagDetailResponse {
        if let hit = unitTagDetailCache[id], Date().timeIntervalSince(hit.at) < tagDetailCacheTTL {
            return hit.detail
        }
        let detail: UnitTagDetailResponse = try await APIClient.shared.request("GET", path: "/unit-tags/\(id)")
        unitTagDetailCache[id] = (detail, Date())
        return detail
    }

    func updateUnitTag(id: String, description: String? = nil, category: String? = nil, color: String? = nil) async throws -> CommunityTag {
        var body: [String: String] = [:]
        if let description { body["description"] = description }
        if let category { body["category"] = category }
        if let color { body["color"] = color }
        let response: [String: CommunityTag] = try await APIClient.shared.request("PUT", path: "/unit-tags/\(id)", body: body)
        guard let tag = response["tag"] else { throw URLError(.badServerResponse) }
        invalidateUnitTagCatalogCache()
        return tag
    }

    func unitTagHistory(id: String, before: Int?) async throws -> [TagHistoryEntry] {
        return try await APIClient.shared.request(
            "GET", path: "/unit-tags/\(id)/history",
            query: ["limit": "\(Self.tagHistoryPageSize)", "before": before.map { "\($0)" }].compactMapValues { $0 }
        )
    }

    func reportUnitTag(id: String, reason: String? = nil) async throws {
        var body: [String: String] = [:]
        if let reason { body["reason"] = reason }
        try await APIClient.shared.requestVoid(
            "POST", path: "/unit-tags/\(id)/report",
            body: body
        )
    }

    /// タグが似ているアイドル (このアイドルが好きな人にはこれもおすすめ)。共有タグ数の多い順。
    func similarIdolsByTags(idolId: String, limit: Int = 10) async throws -> SimilarIdolsResponse {
        if let hit = similarIdolsCache[idolId], Date().timeIntervalSince(hit.at) < similarIdolsCacheTTL {
            return hit.response
        }
        let response: SimilarIdolsResponse = try await APIClient.shared.request(
            "GET", path: "/idols/\(idolId)/similar", query: ["limit": "\(limit)"]
        )
        similarIdolsCache[idolId] = (response, Date())
        return response
    }

    /// タグが似ているユニット (このユニットが好きな人にはこれもおすすめ)。共有タグ数の多い順。
    /// アイドルと異なり is_external 相当の除外概念が無いため、クライアント側フィルタは不要。
    func similarUnitsByTags(unitId: String, limit: Int = 10) async throws -> SimilarUnitsResponse {
        if let hit = similarUnitsCache[unitId], Date().timeIntervalSince(hit.at) < similarUnitsCacheTTL {
            return hit.response
        }
        let response: SimilarUnitsResponse = try await APIClient.shared.request(
            "GET", path: "/units/\(unitId)/similar", query: ["limit": "\(limit)"]
        )
        similarUnitsCache[unitId] = (response, Date())
        return response
    }

    /// タグ付けの盛り上がり (直近フィード/トレンドタグ/急上昇コンテンツ)。ユーザー非依存の集計。
    func tagActivity(windowDays: Int = 7) async throws -> TagActivityResponse {
        if let hit = tagActivityCache, Date().timeIntervalSince(hit.at) < tagActivityCacheTTL {
            return hit.response
        }
        let response: TagActivityResponse = try await APIClient.shared.request(
            "GET", path: "/tags/activity", query: ["window_days": "\(windowDays)"]
        )
        tagActivityCache = (response, Date())
        return response
    }

    func reportTag(id: String, reason: String? = nil) async throws {
        var body: [String: String] = [:]
        if let reason { body["reason"] = reason }
        try await APIClient.shared.requestVoid(
            "POST", path: "/tags/\(id)/report",
            body: body
        )
    }

    // MARK: - Polls

    func polls(status: String) async throws -> [Poll] {
        // authorized: true で署名済みなら myVoteCount が入る (未投票お題の判定用)。
        // 未ログインは匿名取得 (myVoteCount=nil)。poll(id:) と同じ任意認証の扱い。
        return try await APIClient.shared.request(
            "GET", path: "/polls", query: ["status": status, "kinds": "v2"], authorized: true)
    }

    func activePolls(offset: Int, limit: Int, sort: PollListSort, category: String?) async throws -> [Poll] {
        return try await APIClient.shared.request(
            "GET", path: "/polls",
            query: ["status": "active", "offset": String(offset), "limit": String(limit), "kinds": "v2"]
                .merging(sort.query) { current, _ in current }
                .merging(Self.categoryQuery(category)) { current, _ in current },
            authorized: true
        )
    }

    func pollMonths() async throws -> [PollMonth] {
        return try await APIClient.shared.request("GET", path: "/polls/months")
    }

    func pastPolls(month: String, offset: Int, limit: Int, sort: PollListSort, category: String?) async throws -> [Poll] {
        return try await APIClient.shared.request(
            "GET", path: "/polls",
            query: ["status": "past", "month": month, "offset": String(offset), "limit": String(limit), "kinds": "v2"].merging(sort.query) { current, _ in current }
                .merging(Self.categoryQuery(category)) { current, _ in current },
            authorized: true
        )
    }

    /// 一覧をカテゴリで絞る `category=`。nil なら付けない。
    private static func categoryQuery(_ category: String?) -> [String: String] {
        category.map { ["category": $0] } ?? [:]
    }

    func pollCounts() async throws -> PollCounts {
        return try await APIClient.shared.request("GET", path: "/polls/counts", query: ["kinds": "v2"])
    }

    func poll(id: String) async throws -> PollDetail {
        // authorized: true 必須。これが無いとサーバが利用者を識別できず myVoteCount=0 で返り、
        // 投票済みでも「残り3/3」表示 → 投票するとサーバに重複拒否されてエラーになる。
        // 未ログインは匿名で取得 (myVoteCount=0)、期限切れトークンは 401→sliding refresh で自己回復。
        // kinds=v2: 新しい種類・開催中の伏せたお題は、付けない呼び出し (古いアプリ) には 404 で返る。
        // reveal=voted: 投票した人にだけ見せるお題の票数を受け取る (付けない呼び出しには伏せたまま返る)。
        return try await APIClient.shared.request("GET", path: "/polls/\(id)", query: ["kinds": "v2", "reveal": "voted"],
                                                  authorized: true)
    }

    /// 指定エンティティ(曲/アイドル)の終了お題での順位実績 (上位3位)。
    func pollAchievements(entityId: String) async throws -> [PollAchievement] {
        return try await APIClient.shared.request("GET", path: "/polls/achievements/\(entityId)", query: ["kinds": "v2"])
    }

    func pollCreateQuota() async throws -> PollCreateQuota {
        return try await APIClient.shared.request("GET", path: "/polls/quota", authorized: true)
    }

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
        struct Body: Encodable {
            let title: String
            let description: String?
            let targetType: String
            let days: Int
            let candidateScope: String
            let scopeBrandIds: [String]?
            let scopeEntityIds: [String]?
            let subjectType: String?
            let subjectId: String?
            let hideInterim: Bool
            let revealOnVote: Bool
            let category: String?
        }
        return try await APIClient.shared.request(
            "POST", path: "/polls",
            body: Body(
                title: title,
                description: description,
                targetType: targetType.meta.wire,
                days: days,
                candidateScope: candidateScope.rawValue,
                scopeBrandIds: candidateScope == .brand ? scopeBrandIds : nil,
                scopeEntityIds: candidateScope == .manual ? scopeEntityIds : nil,
                subjectType: subject?.wire,
                subjectId: subject?.id,
                hideInterim: hideInterim,
                revealOnVote: revealOnVote,
                category: category
            ),
            authorized: true
        )
    }

    func votePoll(pollId: String, entityId: String, attrsJson: String?) async throws -> PollVoteResult {
        /// 属性の中身はコア (`voterAttrsPayload`) が決めた JSON。形だけ写して本文に入れる。
        struct Attrs: Codable { let gender: String?; let age: String?; let career: String?; let brands: [String]? }
        struct Body: Encodable { let entityId: String; let attrs: Attrs? }
        let attrs = attrsJson.flatMap { try? JSONDecoder().decode(Attrs.self, from: Data($0.utf8)) }
        return try await APIClient.shared.request(
            "POST", path: "/polls/\(pollId)/votes",
            body: Body(entityId: entityId, attrs: attrs),
            authorized: true,
            treatConflictAsSuccess: true
        )
    }

    func pollsBySubjects(keys: [String], includeEnded: Bool) async throws -> [Poll] {
        guard !keys.isEmpty else { return [] }
        return try await APIClient.shared.request(
            "GET", path: "/polls/subjects",
            query: ["keys": keys.prefix(20).joined(separator: ","), "status": includeEnded ? "all" : "active",
                    "kinds": "v2"],
            authorized: true
        )
    }

    func pollSegmentsJSON(id: String) async throws -> String {
        let data = try await APIClient.shared.requestData("GET", path: "/polls/\(id)/segments")
        return String(decoding: data, as: UTF8.self)
    }

    func unvotePoll(pollId: String, entityId: String) async throws -> PollVoteResult {
        return try await APIClient.shared.request(
            "DELETE", path: "/polls/\(pollId)/votes/\(entityId)",
            authorized: true
        )
    }

    func deletePoll(id: String) async throws {
        try await APIClient.shared.requestVoid(
            "DELETE", path: "/polls/\(id)",
            authorized: true
        )
    }

    func ratePoll(id: String, rating: PollRating?) async throws {
        try await APIClient.shared.requestRawJSON(
            "PUT", path: "/polls/\(id)/rating", jsonBody: pollRatingBodyJson(rating: rating),
            authorized: true
        )
    }

    func moderatePoll(id: String, status: String) async throws {
        try await APIClient.shared.requestVoid(
            "PUT", path: "/admin/polls/\(id)", body: ["status": status],
            authorized: true
        )
    }

    func setPollXPosted(id: String, posted: Bool) async throws -> Date? {
        struct Response: Decodable { let xPostedAt: Date? }
        let response: Response = try await APIClient.shared.request(
            "PUT", path: "/admin/polls/\(id)/x-posted", body: ["posted": posted],
            authorized: true
        )
        return response.xPostedAt
    }
}

// MARK: - CommunityAPIError (typealiased to APIClientError for compatibility)

typealias CommunityAPIError = APIClientError

// MARK: - Domain 適合 (Data レイヤ)

/// `CommunityVoting` (Domain の口) への適合。既存の poll 系メソッドがそのまま witness になる。
/// Presentation はこの actor 具象ではなく `any CommunityVoting` に依存する。
extension CommunityAPI: CommunityVoting {}

/// `CommunityTagReading` / `CommunityTagWriting` (Domain の口) への適合。既存のタグ系メソッドが
/// そのまま witness になる (プロトコル側はデフォルト引数を持てないため、呼び出し側で明示指定する)。
/// Presentation はこの actor 具象ではなく `any CommunityTagReading` / `any CommunityTagWriting` に依存する。
extension CommunityAPI: CommunityTagReading {}
extension CommunityAPI: CommunityTagWriting {}

/// お題のひとこと (Domain の口 `PollCommenting`)。中身はコアが組んだ要求をそのまま送る。
extension CommunityAPI: PollCommenting {
    func send(_ request: PollCommentRequest) async throws -> String {
        do {
            let data = try await APIClient.shared.requestKeepingRejection(
                request.method, path: request.path,
                queryItems: request.query.isEmpty ? nil : request.query.map { URLQueryItem(name: $0.name, value: $0.value) },
                jsonBody: request.jsonBody, authorized: request.authorized
            )
            return String(decoding: data, as: UTF8.self)
        } catch let rejection as APIRejection {
            throw PollCommentFailure(status: rejection.status, body: rejection.body)
        } catch APIClientError.notAuthorized {
            throw PollCommentFailure(status: 401, body: "")
        } catch {
            throw PollCommentFailure(status: 0, body: "")
        }
    }
}

/// 記事 (Domain の口 `ArticleSending`)。中身はコアが組んだ要求をそのまま送る。
extension CommunityAPI: ArticleSending {
    func send(_ request: ArticleRequest) async throws -> String {
        do {
            let data = try await APIClient.shared.requestKeepingRejection(
                request.method, path: request.path,
                queryItems: request.query.isEmpty ? nil : request.query.map { URLQueryItem(name: $0.name, value: $0.value) },
                jsonBody: request.jsonBody, authorized: request.authorized
            )
            return String(decoding: data, as: UTF8.self)
        } catch let rejection as APIRejection {
            throw ArticleFailure(status: rejection.status, body: rejection.body)
        } catch APIClientError.notAuthorized {
            throw ArticleFailure(status: 401, body: "")
        } catch {
            throw ArticleFailure(status: 0, body: "")
        }
    }
}
