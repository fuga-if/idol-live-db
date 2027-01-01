import Foundation

/// 「みんなの投票」のユースケース境界 (Domain)。
///
/// Presentation (ViewModel) はこのプロトコルにのみ依存し、具象 (Worker D1 集計 API) を知らない。
/// これにより ViewModel をフェイク実装で単体テストでき、Preview も安定化できる。
///
/// ⚠️ Domain レイヤの規約: このファイルは `SwiftUI` / `GRDB` / `CloudKit` を import しない。
/// 具象への適合 (`extension CommunityAPI: CommunityVoting`) は Data レイヤ側に置く。
protocol CommunityVoting: Sendable {
    /// お題一覧。status は "active" / "past" など。
    func polls(status: String) async throws -> [Poll]
    /// 開催中のお題を `sort` の並びで `offset` から `limit` 件 (サーバの上限は 100)。
    /// `category` を渡すとそのカテゴリのお題だけ (サーバで絞る)。
    func activePolls(offset: Int, limit: Int, sort: PollListSort, category: String?) async throws -> [Poll]
    /// 終了したお題がある月 (新しい月から)。
    func pollMonths() async throws -> [PollMonth]
    /// 締切がその月 (日本時間、"YYYY-MM") の終了したお題を `sort` の並びで `offset` から `limit` 件
    /// (サーバの上限は 100。1 か月に 100 件を超えることがある)。
    func pastPolls(month: String, offset: Int, limit: Int, sort: PollListSort, category: String?) async throws -> [Poll]
    /// 開催中 / 終了のお題の件数 (一覧の頭に出す総数)。
    func pollCounts() async throws -> PollCounts
    /// お題詳細 (ランキング + 自分の投票数)。
    func poll(id: String) async throws -> PollDetail
    /// ある曲/アイドルが終了お題で取った順位 (詳細バッジ用)。
    func pollAchievements(entityId: String) async throws -> [PollAchievement]
    /// 今日あと何件お題を作れるか (作成画面の頭に出す。読むだけで枠は使わない)。
    func pollCreateQuota() async throws -> PollCreateQuota
    /// 新しいお題を作成。
    /// - Parameters:
    ///   - candidateScope: 候補スコープ。`.all` で旧来挙動。
    ///   - scopeBrandIds: `.brand` 時の許可 brand_id 配列。それ以外では nil。
    ///   - scopeEntityIds: `.manual` 時の候補 entityId 配列。それ以外では nil。
    ///   - hideInterim: 途中の票数と順位を伏せる。
    ///   - revealOnVote: 伏せるお題で、投票した人にだけ見せる (コアの `pollVisibilityForm` の選択肢の値)。
    ///   - category: カテゴリの値 (コアの `pollCategoryOptions` の `wire`)。作る画面では必須。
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
    ) async throws -> Poll
    /// 既存候補へ1票投じる。`attrsJson` は投票者の属性 (コアの `voterAttrsPayload`)。nil なら添えない。
    func votePoll(pollId: String, entityId: String, attrsJson: String?) async throws -> PollVoteResult
    /// 主役で引く (`GET /polls/subjects`)。`keys` は `idol:ID` の形で 20 個まで。
    /// `includeEnded` が false なら開催中だけ (締切の近い順)、true なら開催中→終了で 30 件まで。
    func pollsBySubjects(keys: [String], includeEnded: Bool) async throws -> [Poll]
    /// 締切後の区分の結果 (`GET /polls/:id/segments`)。応答の JSON をそのまま返す (読むのはコア)。
    func pollSegmentsJSON(id: String) async throws -> String
    /// 自分の票を取り消す。
    func unvotePoll(pollId: String, entityId: String) async throws -> PollVoteResult
    /// お題を削除 (作成者/管理者)。
    func deletePoll(id: String) async throws
    /// お題に Good / Bad を付ける・外す (`PUT /polls/:id/rating`)。Bad は通報と同じ (3 人で自動で隠す)。
    func ratePoll(id: String, rating: PollRating?) async throws
    /// 運営がお題の状態を変える (`PUT /admin/polls/:id`。戻す = "active")。
    func moderatePoll(id: String, status: String) async throws
    /// 運営が「結果を公式の X に投稿した」印を付ける・外す (`PUT /admin/polls/:id/x-posted`)。付いた日時を返す (外したら nil)。
    func setPollXPosted(id: String, posted: Bool) async throws -> Date?
}
