import Foundation

// MARK: - Penlight Palette

struct PenlightPaletteEntry: Decodable, Identifiable {
    var id: String { colorHexRaw ?? name }
    /// "#FFFFFF" 等の生 hex 文字列。HexColor の strict バリデーションで配列全体の
    /// decode が失敗するケースを避けるため、生文字列で持って後で変換する。
    let colorHexRaw: String?
    let name: String
    let sortOrder: Int
    let note: String?

    var colorHex: HexColor? {
        colorHexRaw.flatMap { HexColor(rawValue: $0) }
    }

    enum CodingKeys: String, CodingKey {
        // 自動変換で "color_hex" → "colorHex" になるので rawValue を camelCase に。
        case colorHexRaw = "colorHex"
        case name
        case sortOrder
        case note
    }
}

// MARK: - Penlight Vote

struct PenlightColorSet: Identifiable {
    var id: String { key }
    let key: String
    let colors: [HexColor]
    let count: Int
}

struct PenlightVoteResult: Decodable {
    let topSets: [PenlightColorSetRaw]
    let totalVotes: Int
    let myVote: MyVoteRaw?

    var topColorSets: [PenlightColorSet] {
        topSets.map { PenlightColorSet(key: $0.key, colors: $0.hexColors, count: $0.count) }
    }

    var myColorSet: PenlightColorSet? {
        guard let mv = myVote else { return nil }
        return PenlightColorSet(key: mv.colorSetKey, colors: mv.hexColors, count: 0)
    }
}

struct PenlightColorSetRaw: Decodable {
    let key: String
    let colors: [String]
    let count: Int

    /// バリデーション済み HexColor 配列（無効値を除外）
    var hexColors: [HexColor] { colors.compactMap { HexColor(rawValue: $0) } }
}

struct MyVoteRaw: Decodable {
    let colorSetKey: String
    let colors: [String]

    var hexColors: [HexColor] { colors.compactMap { HexColor(rawValue: $0) } }
}

// MARK: - Favorite Toggle Response

struct FavoriteToggleResponse: Decodable {
    let songId: String
    let count: Int
}

// MARK: - Tag Enums

enum TagStatus: String, Codable, Sendable {
    case active
    case underReview = "under_review"
    case removed

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        self = TagStatus(rawValue: raw) ?? .removed
    }
}

/// タグのカテゴリの生値。**値は読んだまま持つ** (語彙はプールごとに違い、コアの `vocabulary()` が持つ)。
///
/// 以前は曲タグの 4 値 (mood / scene / special / free) の enum で、知らない値を `.free` に倒していた。
/// アイドル・ユニットのタグ (personality / charm / appearance / concept …) が全部「フリー」と出て、
/// 編集シートがその `free` を初期値にして保存するので、説明を直しただけでカテゴリが消えていた。
struct TagCategory: RawRepresentable, Codable, Hashable, Sendable {
    let rawValue: String

    init(rawValue: String) { self.rawValue = rawValue }

    init(from decoder: Decoder) throws {
        rawValue = try decoder.singleValueContainer().decode(String.self)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(rawValue)
    }
}

// MARK: - User Tags

struct CommunityTag: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let description: String?
    let category: TagCategory?
    let color: HexColor?
    let createdBy: String?
    let createdAt: Date
    let updatedAt: Date?
    let isOfficial: Bool
    let status: TagStatus
    let totalUses: Int?

    /// APIClient の JSONDecoder は `convertFromSnakeCase` を効かせているため、
    /// ここの CodingKey の rawValue は camelCase で書く必要がある。 snake_case で
    /// 書くと変換後のキーと一致せず全件 keyNotFound でデコード失敗する。
    enum CodingKeys: String, CodingKey {
        case id, name, description, category, color, status
        case descriptionPreview
        case createdBy
        case createdAt
        case updatedAt
        case isOfficial
        case totalUses
    }

    init(from decoder: Decoder) throws {
        // /tags 一覧レスポンスは description_preview しか返さず、 updated_at /
        // is_official / status のキーも省略する。詳細 (/tags/:id) はすべて揃った
        // 形で返す。両方を 1 つの Codable で受けられるようにフォールバックする。
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decode(String.self, forKey: .id)
        self.name = try c.decode(String.self, forKey: .name)
        let fullDescription = try c.decodeIfPresent(String.self, forKey: .description)
        let previewDescription = try c.decodeIfPresent(String.self, forKey: .descriptionPreview)
        self.description = fullDescription ?? previewDescription
        self.category = try c.decodeIfPresent(TagCategory.self, forKey: .category)
        self.color = try c.decodeIfPresent(HexColor.self, forKey: .color)
        self.createdBy = try c.decodeIfPresent(String.self, forKey: .createdBy)
        self.createdAt = try c.decode(Date.self, forKey: .createdAt)
        self.updatedAt = try c.decodeIfPresent(Date.self, forKey: .updatedAt)
        // is_official は D1 (SQLite) が INTEGER 0/1 で返すため Bool 直デコードは typeMismatch になる。
        // /tags 一覧はこのキーを省くので一覧は通るが、/tags/:id 詳細は 0/1 を含むためデコード全体が失敗していた。
        // 数値・真偽どちらでも受けられるようにする。
        if let boolVal = try? c.decodeIfPresent(Bool.self, forKey: .isOfficial) {
            self.isOfficial = boolVal
        } else {
            self.isOfficial = (try c.decodeIfPresent(Int.self, forKey: .isOfficial) ?? 0) != 0
        }
        self.status = try c.decodeIfPresent(TagStatus.self, forKey: .status) ?? .active
        self.totalUses = try c.decodeIfPresent(Int.self, forKey: .totalUses)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(name, forKey: .name)
        try c.encodeIfPresent(description, forKey: .description)
        try c.encodeIfPresent(category, forKey: .category)
        try c.encodeIfPresent(color, forKey: .color)
        try c.encodeIfPresent(createdBy, forKey: .createdBy)
        try c.encode(createdAt, forKey: .createdAt)
        try c.encodeIfPresent(updatedAt, forKey: .updatedAt)
        try c.encode(isOfficial, forKey: .isOfficial)
        try c.encode(status, forKey: .status)
        try c.encodeIfPresent(totalUses, forKey: .totalUses)
    }
}

struct SongTagListResponse: Decodable, Sendable {
    let tags: [SongTagEntry]
    let myTagIds: [String]

    // APIClient の decoder が convertFromSnakeCase なので CodingKeys は不要
    // (省略すると derived の camelCase で自動マッチする)。
}

struct SongTagEntry: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let color: HexColor?
    let category: TagCategory?
    let voteCount: Int
}

/// GET /songs/:id/similar — タグが似ている楽曲 (この曲が好きな人にはこれもおすすめ)。
struct SimilarSongsResponse: Decodable, Sendable {
    let songId: String
    let songs: [SimilarSongEntry]
}

struct SimilarSongEntry: Decodable, Identifiable, Hashable, Sendable {
    var id: String { songId }
    let songId: String
    /// この曲と共有しているタグ数 (バッジ表示用)。
    let sharedTags: Int
    /// 減衰つき Jaccard 係数による近さ (0〜1)。おすすめの抽選重みに使う。
    ///
    /// サーバ側が旧実装のままだと返ってこないので optional。
    /// 未配信の Worker と新しいアプリが同時に存在しうる (審査期間など)。
    let score: Double?

    /// 抽選に使う重み。`score` が無い旧サーバでは共有タグ数で代用する
    /// (人気バイアスは残るが、少なくとも「近い順」ではある)。
    var pickWeight: Double { score ?? Double(sharedTags) }
}

/// GET /idols/:id/similar — タグが似ているアイドル。
struct SimilarIdolsResponse: Decodable, Sendable {
    let idolId: String
    let idols: [SimilarIdolEntry]
}

struct SimilarIdolEntry: Decodable, Identifiable, Hashable, Sendable {
    var id: String { idolId }
    let idolId: String
    /// このアイドルと共有しているタグ数 (近さの指標)。
    let sharedTags: Int
}

/// 曲タグ (tags マスタ) の詳細。アイドルタグは idol_tag_master に分離済みなのでここには出ない
/// (→ `IdolTagDetailResponse` / `CommunityAPI.idolTagDetail(id:)`)。
struct TagDetailResponse: Decodable, Sendable {
    let tag: CommunityTag
    let songs: [TagSongEntry]
}

/// アイドルタグ (idol_tag_master) の詳細。曲タグとは別プールなので `songs` を持たない。
struct IdolTagDetailResponse: Decodable, Sendable {
    let tag: CommunityTag
    let idols: [TagIdolEntry]
}

/// ユニットタグ (unit_tag_master) の詳細。曲/アイドルタグとも別プール。
struct UnitTagDetailResponse: Decodable, Sendable {
    let tag: CommunityTag
    let units: [TagUnitEntry]
}

struct TagSongEntry: Codable, Identifiable, Hashable, Sendable {
    var id: String { songId }
    let songId: String
    let voteCount: Int
}

struct TagIdolEntry: Codable, Identifiable, Hashable, Sendable {
    var id: String { idolId }
    let idolId: String
    let voteCount: Int
}

struct TagUnitEntry: Codable, Identifiable, Hashable, Sendable {
    var id: String { unitId }
    let unitId: String
    let voteCount: Int
}

struct IdolTagListResponse: Decodable, Sendable {
    let tags: [SongTagEntry]
    let myTagIds: [String]
}

struct UnitTagListResponse: Decodable, Sendable {
    let tags: [SongTagEntry]
    let myTagIds: [String]
}

struct IdolTagApplyResponse: Decodable, Sendable {
    let idolId: String
    let appliedTagIds: [String]
}

struct UnitTagApplyResponse: Decodable, Sendable {
    let unitId: String
    let appliedTagIds: [String]
}

/// GET /units/:id/similar — タグが似ているユニット。
struct SimilarUnitsResponse: Decodable, Sendable {
    let unitId: String
    let units: [SimilarUnitEntry]
}

struct SimilarUnitEntry: Decodable, Identifiable, Hashable, Sendable {
    var id: String { unitId }
    let unitId: String
    /// このユニットと共有しているタグ数 (近さの指標)。
    let sharedTags: Int
}

// MARK: - Tag Activity (盛り上がり)

/// タグ付けの対象ドメイン (曲/アイドル)。GET /tags/activity は両方を横断して返す。
enum TagActivityDomain: String, Codable, Sendable {
    case song
    case idol
}

/// GET /tags/activity レスポンス。新規テーブル無しで device_song_tag / device_idol_tag の
/// タイムスタンプ付きイベントログから直近フィード・トレンドを算出したもの。
struct TagActivityResponse: Decodable, Sendable {
    let windowDays: Int
    let recent: [TagActivityEvent]
    let trendingTags: [TagActivityTrend]
    let risingEntities: [TagActivityRise]
}

/// 直近のタグ付けイベント1件。曲/アイドル名は entityId を元にクライアント側のローカル DB で解決する。
struct TagActivityEvent: Decodable, Identifiable, Sendable {
    let domain: TagActivityDomain
    let entityId: String
    let tagId: String
    let tagName: String
    let tagColor: HexColor?
    let tagCategory: TagCategory?
    let createdAt: Date

    var id: String { "\(domain.rawValue)_\(entityId)_\(tagId)_\(createdAt.timeIntervalSince1970)" }
}

/// 直近 window_days 日間で伸びているタグ。
struct TagActivityTrend: Decodable, Identifiable, Sendable {
    let domain: TagActivityDomain
    let tagId: String
    let tagName: String
    let tagColor: HexColor?
    let tagCategory: TagCategory?
    let recentCount: Int
    let totalCount: Int

    var id: String { "\(domain.rawValue)_\(tagId)" }
}

/// 直近 window_days 日間で特定の曲/アイドルにタグが急増した組み合わせ。
struct TagActivityRise: Decodable, Identifiable, Sendable {
    let domain: TagActivityDomain
    let entityId: String
    let tagId: String
    let tagName: String
    let tagColor: HexColor?
    let recentCount: Int

    var id: String { "\(domain.rawValue)_\(entityId)_\(tagId)" }
}

struct TagHistoryEntry: Codable, Identifiable, Hashable, Sendable {
    let id: Int
    let description: String?
    let editedBy: String
    let editedAt: Date
}

struct TagCreateResponse: Decodable, Sendable {
    let tag: CommunityTag
    let created: Bool
}

struct SongTagApplyResponse: Decodable, Sendable {
    let songId: String
    let appliedTagIds: [String]
    // convertFromSnakeCase で自動マッチするので CodingKeys は省略
}

// MARK: - Community Polls

/// コミュニティ投票の 1人あたり票数上限と残り票数。
/// 「みんなの投票」(お題1件) と「セトリ予想」(公演1件) で同じ上限。値と数え方はコア
/// (`vote_limit_per_target` / `votes_remaining`、サーバの VOTE_LIMIT と同値)。
enum CommunityVoteLimit {
    static let perTarget = Int(voteLimitPerTarget())

    /// 残り票数 (0 未満にしない)。
    static func remaining(myVoteCount: Int) -> Int {
        Int(votesRemaining(myVoteCount: UInt32(clamping: max(0, myVoteCount))))
    }

    /// お題の一覧の行に出す「自分の投票」の札 (開催中は「投票済 2/3」、終了は「投票済」)。
    /// まだ入れていなければ nil。文言はコア (`poll_my_vote_badge`)。
    static func myVoteBadge(myVoteCount: Int, isActive: Bool) -> String? {
        pollMyVoteBadge(myVoteCount: UInt32(clamping: max(0, myVoteCount)), isActive: isActive)
    }
}

enum PollTargetType: String, Codable, Sendable, CaseIterable {
    case song
    case idol
    case unit
    /// アイドル 2 人の組 (v2)。entity_id は `a|b` (コアの `pollPairKey`)。
    case pair
    /// ライブ (v2)。
    case event
    /// 公演 (v2)。
    case show
    /// 披露 = 公演 × 曲 (v2)。entity_id は `show_id|song_id` (コアの `pollPerformanceKey`)。
    case performance

    /// 読み方はコア (`pollTargetFromWire`)。未知の値は `.song` (古い挙動のまま。一覧は `kinds=v2` で呼ぶので
    /// 新しい種類はここまで来る)。
    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = pollTargetFromWire(wire: raw).map(PollTargetType.init(card:)) ?? .song
    }

    init(card: PollCardTarget) {
        switch card {
        case .song: self = .song
        case .idol: self = .idol
        case .unit: self = .unit
        case .pair: self = .pair
        case .event: self = .event
        case .show: self = .show
        case .performance: self = .performance
        }
    }

    var cardTarget: PollCardTarget {
        switch self {
        case .song: return .song
        case .idol: return .idol
        case .unit: return .unit
        case .pair: return .pair
        case .event: return .event
        case .show: return .show
        case .performance: return .performance
        }
    }

    /// 名前・助数詞・印字・API の値 (コアの `pollTargetMeta`)。
    var meta: PollTargetMeta { pollTargetMeta(target: cardTarget) }

    /// UI 表示用の日本語ラベル。
    var label: String { meta.label }

    /// 作る画面に並べる順 (コアの `pollTargetsInOrder`)。
    static var inCreateOrder: [PollTargetType] { pollTargetsInOrder().map(PollTargetType.init(card:)) }

    /// 種類を表す記号 (作る画面の札・主役も 1 位も無い行の顔)。
    var systemImage: String {
        switch self {
        case .song: return "music.note"
        case .idol: return "person.fill"
        case .unit: return "person.3.fill"
        case .pair: return "person.2.fill"
        case .event: return "ticket.fill"
        case .show: return "calendar"
        case .performance: return "music.mic"
        }
    }
}

/// お題の主役 (任意)。値はコアの `PollSubjectKind` と同じ。
struct PollSubject: Hashable, Sendable {
    let kind: PollSubjectKind
    let id: String

    var wire: String { pollSubjectWire(kind: kind) }
    /// `/polls/subjects` の keys の 1 つ (`idol:ID`)。
    var queryKey: String { pollSubjectQueryKey(kind: kind, id: id) }
}

/// 投票候補の絞り込みスコープ。
/// - `all`: 全曲 / 全アイドルから自由選択 (デフォルト・既存挙動)。
/// - `brand`: `scopeBrandIds` に含まれる brand_id の曲/アイドルのみ。
/// - `manual`: `scopeEntityIds` に列挙された候補のみ。
enum PollCandidateScope: String, Codable, Sendable {
    case all
    case brand
    case manual

    /// 未知の値が来ても安全に `.all` フォールバック (前方互換)。
    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = PollCandidateScope(rawValue: raw) ?? .all
    }
}

struct Poll: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let description: String?
    let targetType: PollTargetType
    /// 作成者 uid。サーバは `is_own_poll` に移ったので、判定には使わない (後でサーバから消える)。
    let createdBy: String?
    let createdAt: Date
    let endsAt: Date
    let status: String
    let totalVotes: Int?
    let entryCount: Int?
    /// 認証付きで一覧取得した時のみ入る、自分の投票数 (未投票=0)。匿名取得時は nil。
    var myVoteCount: Int?
    /// 候補スコープ。古いサーバから来た時は `nil` を `.all` 扱いにする (アクセサ参照)。
    let candidateScope: PollCandidateScope?
    /// `candidateScope == .brand` のときの許可ブランド ID 群。それ以外は nil。
    let scopeBrandIds: [String]?
    /// `candidateScope == .manual` のときの候補エンティティ ID 群。それ以外は nil。
    let scopeEntityIds: [String]?
    /// 現在1位の曲/アイドルの entity_id (無投票なら nil)。一覧行のサムネイルに使う。
    let topEntityId: String?
    /// 1 位の票数 (無投票なら nil)。終了タブの行に「1位 ○○ · N票」と出す。古いサーバでは nil。
    var topVoteCount: Int? = nil
    /// 呼び出した人のお題か (削除の導線を出す判定)。サーバが認証から決める。古いサーバでは nil。
    var isOwnPoll: Bool? = nil
    /// 主役の種類 ('idol' / 'unit' / 'song' / 'event' / 'show')。古いサーバ・主役なしは nil。
    var subjectType: String? = nil
    var subjectId: String? = nil
    /// 締切まで順位を伏せるお題か。古いサーバでは nil (= 伏せない)。
    var hideInterim: Bool? = nil
    /// 伏せるお題のうち、投票した人にだけ途中の票数と順位を見せるもの。古いサーバでは nil。
    var revealOnVote: Bool? = nil
    /// カテゴリの値 (`looks` / `season` …)。古いサーバ・振り分け前のお題は nil (未分類)。
    var category: String? = nil
    /// 呼び出した人がこのお題に Bad (通報) を付けたか。一覧では外して出す (コアの `pollListShows`)。古いサーバ・未ログインは nil。
    var reportedByMe: Bool? = nil
    /// 呼び出した人の Good / Bad ("good" / "bad")。詳細だけ。付けていない・古いサーバは nil。
    var myRating: String? = nil
    /// 運営にだけ返る Good / Bad の件数 (詳細だけ)。
    var goodCount: Int? = nil
    var badCount: Int? = nil
    /// 結果を公式の X に投稿した日時。運営にだけ返る。まだ・運営でない・古いサーバは nil。
    var xPostedAt: Date? = nil
    /// 自分が最初に入れた候補の entity_id。順位を伏せたお題の行の絵に使う (本人にだけ返る)。未投票・匿名・古いサーバは nil。
    var myFirstEntityId: String? = nil
    /// 直近 48 時間に初めて投票した人数。急上昇の並びで読んだときだけ入る。
    var recentVoters: Int? = nil

    /// nil 時のフォールバックを内包したアクセサ。
    var scope: PollCandidateScope { candidateScope ?? .all }

    /// ブランド限定のお題の候補ブランド ID (お題の並び順)。それ以外は空。
    var scopedBrandIds: [String] { scope == .brand ? (scopeBrandIds ?? []) : [] }

    /// ブランド限定のお題のシェア文の後ろに付ける注釈 (「シャイニーカラーズ限定」「学マス以外」)。言い方はコア。それ以外は nil。
    func scopeNote(_ brands: [Brand]) -> String? {
        sharePollScopeNote(
            title: title, scopeBrandIds: scopedBrandIds,
            brands: brands.sorted { $0.sortOrder < $1.sortOrder }.map { BrandShortName(brandId: $0.id, shortName: $0.shortName) })
    }

    /// カテゴリ (種類に合わない・知らない値は nil = 未分類)。読み方はコア (`pollCategory`)。
    var categoryOption: PollCategoryOption? { pollCategory(target: targetType.cardTarget, wire: category) }

    /// 主役 (読めない種類は nil)。読み方はコア (`pollSubjectFromWire`)。
    var subject: PollSubject? {
        guard let subjectType, let subjectId, let kind = pollSubjectFromWire(wire: subjectType) else { return nil }
        return PollSubject(kind: kind, id: subjectId)
    }
}

/// カテゴリの組 (アイドル系・曲系)。見出しはその組の種類の名前を「・」でつないだもの。
/// 組の中身と並びはコア (`pollCategoryOptions`)。同じ組かどうかは中身で決め、画面で種類を振り分けない。
struct PollCategoryGroup: Identifiable {
    let targets: [PollTargetType]
    let options: [PollCategoryOption]
    var id: String { options.first?.wire ?? "" }
    var title: String { targets.map(\.label).joined(separator: "・") }

    static func groups(for targets: [PollTargetType]) -> [PollCategoryGroup] {
        var result: [PollCategoryGroup] = []
        for target in targets {
            let options = pollCategoryOptions(target: target.cardTarget)
            if let i = result.firstIndex(where: { $0.options.map(\.wire) == options.map(\.wire) }) {
                result[i] = PollCategoryGroup(targets: result[i].targets + [target], options: options)
            } else {
                result.append(PollCategoryGroup(targets: [target], options: options))
            }
        }
        return result
    }
}

struct PollEntry: Codable, Identifiable, Hashable, Sendable {
    var id: String { entityId }
    let entityId: String
    let voteCount: Int
    let hasUserVoted: Bool
}

struct PollDetail: Codable, Sendable {
    let poll: Poll
    let entries: [PollEntry]
    let myVoteCount: Int
    /// 開催中に順位を伏せているとき true (サーバが詳細の頭に足す)。票数は全部 0・並びは entity_id 順で来る。
    var votesHidden: Bool? = nil

    var isVotesHidden: Bool { votesHidden == true }

    /// 自分の票のいまの順位と票数 (順位の高い順)。伏せているあいだは空。数え方はコア (`pollMyStandings`)。
    /// `mine` を渡すと、端末に残した投票先で引く (マイ投票)。
    func myStandings(mine: [String]? = nil) -> [PollMyStanding] {
        pollMyStandings(
            entries: entries.map { PollSegmentEntryInput(entityId: $0.entityId, voteCount: UInt32(clamping: $0.voteCount)) },
            mine: mine ?? entries.filter(\.hasUserVoted).map(\.entityId), votesHidden: isVotesHidden)
    }
}

struct PollVoteResult: Codable, Sendable {
    let entityId: String
    let voteCount: Int
    let myVoteCount: Int
}

/// 終了したお題がある月 (日本時間) と件数。終了タブを月ごとにさかのぼる単位。
struct PollMonth: Codable, Hashable, Sendable {
    /// "YYYY-MM"。`pastPolls(month:sort:)` にそのまま渡す。
    let month: String
    /// 月の見出し ("2026.10")。文言はサーバが作る。
    let label: String
    let count: Int
}

/// 開催中 / 終了のお題の件数 (`GET /polls/counts`)。一覧は 20 件ずつしか読まないので、総数はここで取る。
struct PollCounts: Codable, Equatable, Sendable {
    let active: Int
    let past: Int
}

/// お題一覧の並びの軸 (`GET /polls` の `sort`)。
enum PollSortKey: String, Hashable, Sendable {
    /// 締切。
    case deadline = "ends"
    /// お題を作った日時。
    case created
    /// 票の合計。
    case votes
    /// この 2 日の伸び (開催中だけ。終了したお題には無い)。
    case hot

    /// 終了タブの並び替えのメニューに並べる軸。開催中は 4 つの切り替え (`PollFeed`) で選ぶ。
    static let pastOptions: [PollSortKey] = [.deadline, .created, .votes]

    /// 終了タブのメニューと並び替えボタンの文言。
    var label: String {
        switch self {
        case .deadline: return String(localized: L10n.Models.pollSortDeadline)
        case .created: return String(localized: L10n.Models.pollSortCreated)
        case .votes: return String(localized: L10n.Models.pollSortVotes)
        case .hot: return String(localized: L10n.Models.pollSortHot)
        }
    }
}

/// お題一覧の並び (軸と向き)。
struct PollListSort: Hashable, Sendable {
    var key: PollSortKey
    var ascending: Bool

    /// 開催中を締切の近い順に。
    static let endingSoonest = PollListSort(key: .deadline, ascending: true)
    /// 終了タブの既定 (締切の新しい順)。
    static let pastDefault = PollListSort(key: .deadline, ascending: false)

    /// 開催中の 4 つの切り替えの並び。`sort` の値と向きはコア (`pollFeedOptions`)。
    init(option: PollFeedOption) {
        self.init(key: PollSortKey(rawValue: option.sort) ?? .deadline, ascending: option.ascending)
    }

    init(key: PollSortKey, ascending: Bool) {
        self.key = key
        self.ascending = ascending
    }

    /// `GET /polls` に足すクエリ。
    var query: [String: String] { ["sort": key.rawValue, "order": ascending ? "asc" : "desc"] }
}

/// お題の 1 日の作成枠 (`GET /polls/quota`)。枠はサーバの日付 (UTC) で数える。
struct PollCreateQuota: Codable, Equatable, Sendable {
    let used: Int
    let limit: Int
    let remaining: Int
    /// 枠が戻る時刻 (ISO 8601、UTC の翌 0 時)。
    let resetAt: String

    /// 作成画面に出す文と、使い切ったか。戻る時刻は端末の時刻で出す。文言はコア (`poll_create_quota_note`)。
    func note(calendar: Calendar = .current) -> PollCreateQuotaNote {
        let reset = Self.parseResetAt(resetAt)
        let parts = reset.map { calendar.dateComponents([.hour, .minute], from: $0) }
        return pollCreateQuotaNote(
            remaining: UInt32(clamping: max(0, remaining)),
            limit: UInt32(clamping: max(0, limit)),
            resetHour: UInt32(clamping: parts?.hour ?? 0),
            resetMinute: UInt32(clamping: parts?.minute ?? 0)
        )
    }

    private static func parseResetAt(_ text: String) -> Date? {
        let withFraction = ISO8601DateFormatter()
        withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return withFraction.date(from: text) ?? ISO8601DateFormatter().date(from: text)
    }
}

/// 終了タブの 1 か月分。
struct PollMonthSection: Identifiable, Sendable {
    var id: String { month.month }
    let month: PollMonth
    var polls: [Poll]
    /// その月にまだ読んでいない続きがあるか (直前のページが満杯だった)。
    var hasMore = false
}

/// 終了したお題を、結果を公式の X に投稿したかで絞る (運営だけ)。
enum PollXPostFilter: CaseIterable, Hashable, Sendable {
    case all, notPosted, posted

    var label: String {
        switch self {
        case .all: return String(localized: L10n.Polls.listFilterAll)
        case .notPosted: return String(localized: L10n.Polls.listXPostNone)
        case .posted: return String(localized: L10n.Polls.listXPostDone)
        }
    }

    func includes(_ poll: Poll) -> Bool {
        switch self {
        case .all: return true
        case .notPosted: return poll.xPostedAt == nil
        case .posted: return poll.xPostedAt != nil
        }
    }
}

/// ある曲/アイドルが終了お題で取った順位 (詳細バッジ用)。
struct PollAchievement: Codable, Identifiable, Sendable {
    var id: String { pollId }
    let pollId: String
    let title: String
    let targetType: PollTargetType
    let endsAt: Date
    let voteCount: Int
    let rnk: Int

    /// 「優勝」or「第N位」。
    var rankLabel: String { rnk == 1 ? String(localized: L10n.Models.pollRankWinner) : String(localized: L10n.Models.pollRankPlace(rank: rnk)) }
}

struct TagsListResponse: Decodable, Sendable {
    let tags: [CommunityTag]
    let total: Int
}
