package com.fugaif.imaslivedb.data.community

import java.util.TimeZone
import uniffi.imas_core.CommunityStats
import uniffi.imas_core.PollDeadline
import uniffi.imas_core.PollFeedOption
import uniffi.imas_core.pollDeadline
import uniffi.imas_core.pollStatusLabel
import uniffi.imas_core.PollCardTarget
import uniffi.imas_core.PollCategoryOption
import uniffi.imas_core.pollCategory
import uniffi.imas_core.PollSubjectKind
import uniffi.imas_core.pollSubjectFromWire
import uniffi.imas_core.pollSubjectWire
import uniffi.imas_core.pollSubjectQueryKey
import uniffi.imas_core.pollTargetFromWire
import uniffi.imas_core.pollTargetMeta
import uniffi.imas_core.communityStatsParse
import uniffi.imas_core.PollInterimNotice
import uniffi.imas_core.PollMyStanding
import uniffi.imas_core.PollSegmentEntryInput
import uniffi.imas_core.pollInterimNotice
import uniffi.imas_core.pollMyStandings
import android.util.Log
import com.fugaif.imaslivedb.data.net.WorkerHttpClient
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.text
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.net.URLEncoder

/** 集計系コミュニティ (タグ / ペンライト投票 / お題) の Worker D1 クライアント。iOS CommunityAPI の移植。
 *  サインイン済みなら Authorization: Bearer を全リクエストに付与する ([WorkerHttpClient])
 *  (投票系エンドポイントはサーバ側で認証必須。タグ/ペンライト等は未指定でも動く匿名 read/write)。 */
class CommunityApi(private val http: WorkerHttpClient) : PollCommenting, ArticleSending {

    data class SongTag(val id: String, val name: String, val color: String?, val voteCount: Int, val mine: Boolean)
    data class IdolTag(val id: String, val name: String, val color: String?, val voteCount: Int, val mine: Boolean)
    data class UnitTag(val id: String, val name: String, val color: String?, val voteCount: Int, val mine: Boolean)
    data class PollSummary(
        val id: String,
        val title: String,
        val targetType: String,
        /** お題を立てた人の説明文。シェアの本文に添える。 */
        val description: String? = null,
        /** サーバのお題ステータス ("active"/"removed" 等)。締切済みでも status は active のまま。 */
        val status: String = "active",
        /** 締切日時 (epoch millis)。未知/欠損なら Long.MAX_VALUE (常に「開催中」扱い)。 */
        val endsAtMs: Long = Long.MAX_VALUE,
        /** 全候補の票の合計。 */
        val totalVotes: Int = 0,
        val candidateScope: PollCandidateScope = PollCandidateScope.ALL,
        val scopeBrandIds: List<String> = emptyList(),
        val scopeEntityIds: List<String> = emptyList(),
        /** いま 1 位の曲/アイドル/ユニットの ID。まだ票が無ければ null。 */
        val topEntityId: String? = null,
        /** 1 位の票数 (無投票なら null)。終了タブの行に「1位 ○○ · N票」と出す。古いサーバでは null。 */
        val topVoteCount: Int? = null,
        /** 候補の数。 */
        val entryCount: Int = 0,
        /** 自分が入れた票数 (未ログインは 0)。 */
        val myVoteCount: Int = 0,
        /** 主役の種類 ('idol' / 'unit' / 'song' / 'event' / 'show')。古いサーバ・主役なしは null。 */
        val subjectType: String? = null,
        val subjectId: String? = null,
        /** 締切まで順位を伏せるお題か。古いサーバでは false。 */
        val hideInterim: Boolean = false,
        /** 伏せるお題のうち、投票した人にだけ途中の票数と順位を見せるもの。古いサーバでは false。 */
        val revealOnVote: Boolean = false,
        /** カテゴリの値 (`looks` / `season` …)。古いサーバ・振り分け前のお題は null (未分類)。 */
        val category: String? = null,
        /** 呼び出した人がこのお題を通報したか。一覧では外して出す (コアの `pollListShows`)。 */
        val reportedByMe: Boolean = false,
        /** お題を作った日時 (epoch millis)。無ければ null。 */
        val createdAtMs: Long? = null,
        /** 自分が最初に入れた候補の entity_id。順位を伏せたお題の行の絵に使う (本人にだけ返る)。未投票・匿名・古いサーバは null。 */
        val myFirstEntityId: String? = null,
        /** 直近 48 時間に初めて投票した人数。急上昇の並びで読んだときだけ入る。 */
        val recentVoters: Int? = null,
        /** 結果を公式の X に投稿した日時 (epoch millis)。運営にだけ返る。まだ・運営でない・古いサーバは null。 */
        val xPostedAtMs: Long? = null,
    ) {
        /** iOS Poll.isActive の移植: サーバが active かつ締切前。 */
        val isActive: Boolean get() = status == "active" && endsAtMs > System.currentTimeMillis()

        /** 順位を伏せている最中か。 */
        val hidesRanking: Boolean get() = hideInterim && isActive

        /** 一覧の札 (「残り3日」「明日締切」「本日締切」「終了」。朝 4 時の区切りで決める。コアの `pollStatusLabel`)。 */
        val statusLabel: String get() = statusLabel(System.currentTimeMillis(), precise = false)

        /** 状態の札。詳細は [precise] で分まで (「残り 5時間12分」)。 */
        fun statusLabel(nowMs: Long, precise: Boolean): String = pollStatusLabel(isActive, endsAtMs, nowMs, precise)

        /** 締切の日付と時刻 (端末の暦、コアの `pollDeadline`)。 */
        val deadline: PollDeadline get() = pollDeadline(endsAtMs, TimeZone.getDefault().getOffset(endsAtMs) / 1000)

        /** お題の種類 (読み方はコア。知らない値は曲)。 */
        val target: PollCardTarget get() = pollTargetOrSong(targetType)

        /** カテゴリ (種類に合わない・知らない値は null = 未分類)。読み方はコア。 */
        val categoryOption: PollCategoryOption? get() = pollCategory(target, category)

        /** 主役 (読めない種類は null)。 */
        val subject: PollSubject? get() = PollSubject.from(subjectType, subjectId)
    }
    /** お題の主役 (任意)。値はコアの [PollSubjectKind]。iOS `PollSubject` の移植。 */
    data class PollSubject(val kind: PollSubjectKind, val id: String) {
        val wire: String get() = pollSubjectWire(kind)
        /** `/polls/subjects` の keys の 1 つ (`idol:ID`)。 */
        val queryKey: String get() = pollSubjectQueryKey(kind, id)

        companion object {
            fun from(type: String?, id: String?): PollSubject? {
                if (type == null || id == null) return null
                val kind = pollSubjectFromWire(type) ?: return null
                return PollSubject(kind, id)
            }
        }
    }
    data class PollEntry(val entityId: String, val voteCount: Int, val mine: Boolean)
    /** 終了したお題がある月 (日本時間) と件数。終了タブを月ごとにさかのぼる単位 (iOS PollMonth の移植)。 */
    data class PollMonth(
        /** "YYYY-MM"。`pastPolls` にそのまま渡す。 */
        val month: String,
        /** 月の見出し ("2026.10")。文言はサーバが作る。 */
        val label: String,
        val count: Int,
    )
    /** 開催中 / 終了のお題の件数 (`GET /polls/counts`、iOS PollCounts の移植)。一覧は 20 件ずつなので総数はここで取る。 */
    data class PollCounts(val active: Int, val past: Int)

    /** お題一覧の並びの軸 (`GET /polls` の `sort`、iOS PollSortKey の移植)。 */
    enum class PollSortKey(val apiValue: String) {
        /** 締切。 */
        DEADLINE("ends"),
        /** お題を作った日時。 */
        CREATED("created"),
        /** 票の合計。 */
        VOTES("votes"),
        /** この 2 日の伸び (開催中だけ。終了したお題には無い)。 */
        HOT("hot");

        /** 終了タブのメニューと並び替えボタンの文言。 */
        val label: String get() = when (this) {
            DEADLINE -> L10n.Models.pollSortDeadline.text()
            CREATED -> L10n.Models.pollSortCreated.text()
            VOTES -> L10n.Models.pollSortVotes.text()
            HOT -> L10n.Models.pollSortHot.text()
        }

        companion object {
            /** 終了タブの並び替えのメニューに並べる軸。開催中は 4 つの切り替え (`PollFeed`) で選ぶ。 */
            val pastOptions = listOf(DEADLINE, CREATED, VOTES)
        }
    }

    /** お題一覧の並び (軸と向き)。 */
    data class PollListSort(val key: PollSortKey, val ascending: Boolean) {
        /** `GET /polls` に足すクエリ。 */
        val query: String get() = "sort=${key.apiValue}&order=${if (ascending) "asc" else "desc"}"

        companion object {
            /** 開催中を締切の近い順に。 */
            val endingSoonest = PollListSort(PollSortKey.DEADLINE, ascending = true)
            /** 終了タブの既定 (締切の新しい順)。 */
            val pastDefault = PollListSort(PollSortKey.DEADLINE, ascending = false)

            /** 開催中の 4 つの切り替えの並び。`sort` の値と向きはコア (`pollFeedOptions`)。 */
            fun of(option: PollFeedOption) = PollListSort(
                PollSortKey.entries.firstOrNull { it.apiValue == option.sort } ?: PollSortKey.DEADLINE, option.ascending
            )
        }
    }
    /**
     * お題作成の結果。作成は認証・レート制限 (1日◯件) の対象で、失敗理由を
     * 出し分けないと利用者が「なぜ作れないか」分からないので、タグ作成 ([TagCreateResult])
     * と同じく成功/上限/その他エラーを型で分ける。
     */
    sealed class PollCreateResult {
        data class Success(val poll: PollSummary) : PollCreateResult()
        object RateLimited : PollCreateResult()
        data class Error(val message: String?) : PollCreateResult()
    }
    /**
     * 投票候補の絞り込みスコープ。
     * - `all`: 既存挙動 (全曲/全アイドルから自由選択)
     * - `brand`: scopeBrandIds に含まれる brand_id のみ
     * - `manual`: scopeEntityIds に列挙された候補のみ
     *
     * サーバの未知値・古いレスポンスでは `all` にフォールバック (前方互換)。
     */
    enum class PollCandidateScope(val raw: String) {
        ALL("all"), BRAND("brand"), MANUAL("manual");
        companion object {
            fun fromRaw(s: String?): PollCandidateScope = when (s) {
                "brand" -> BRAND
                "manual" -> MANUAL
                else -> ALL
            }
        }
    }
    data class PollDetail(
        val id: String,
        val title: String,
        val description: String? = null,
        val targetType: String,
        val totalVotes: Int,
        val entries: List<PollEntry>,
        val candidateScope: PollCandidateScope = PollCandidateScope.ALL,
        val scopeBrandIds: List<String> = emptyList(),
        val scopeEntityIds: List<String> = emptyList(),
        /** 自分がこのお題に入れた合計票数 (1人3票まで)。 */
        val myVoteCount: Int = 0,
        /** サーバのお題ステータス ("active"/"ended"/"removed" 等)。 */
        val status: String = "active",
        /** 締切日時 (epoch millis)。未知/パース不可なら Long.MAX_VALUE (常に「開催中」扱い)。 */
        val endsAtMs: Long = Long.MAX_VALUE,
        /**
         * 呼び出した人のお題か (削除の導線を出す判定)。サーバが認証から決める
         * (作成者の uid との比較を端末でしない。created_by は後でサーバから消える)。
         */
        val isOwnPoll: Boolean = false,
        val subjectType: String? = null,
        val subjectId: String? = null,
        val hideInterim: Boolean = false,
        /** 伏せるお題のうち、投票した人にだけ途中の票数と順位を見せるもの。 */
        val revealOnVote: Boolean = false,
        /** 開催中に順位を伏せているとき true (サーバの `votes_hidden`)。票数は全部 0・並びは entity_id 順で来る。 */
        val votesHidden: Boolean = false,
        /** カテゴリの値。未分類は null。 */
        val category: String? = null,
        /** 自分がこのお題に Bad (通報) を付けたか (サーバの `reported_by_me`)。 */
        val reportedByMe: Boolean = false,
        /** 自分の Good / Bad ("good" / "bad"、サーバの `my_rating`)。付けていなければ null。 */
        val myRating: String? = null,
        /** 運営にだけ返る Good / Bad の件数。 */
        val goodCount: Int? = null,
        val badCount: Int? = null,
        /** 結果を公式の X に投稿した日時 (epoch millis)。運営にだけ返る。まだ・運営でない・古いサーバは null。 */
        val xPostedAtMs: Long? = null,
    ) {
        /** iOS Poll.isActive の移植: サーバが active かつ締切前。 */
        val isActive: Boolean get() = status == "active" && endsAtMs > System.currentTimeMillis()

        /** 一覧の札 (コアの `pollStatusLabel`)。 */
        val statusLabel: String get() = statusLabel(System.currentTimeMillis(), precise = false)

        /** 状態の札。詳細は [precise] で分まで。 */
        fun statusLabel(nowMs: Long, precise: Boolean): String = pollStatusLabel(isActive, endsAtMs, nowMs, precise)

        /** 締切の日付と時刻 (端末の暦)。 */
        val deadline: PollDeadline get() = pollDeadline(endsAtMs, TimeZone.getDefault().getOffset(endsAtMs) / 1000)

        val target: PollCardTarget get() = pollTargetOrSong(targetType)
        val subject: PollSubject? get() = PollSubject.from(subjectType, subjectId)
        val categoryOption: PollCategoryOption? get() = pollCategory(target, category)

        /** 投票した人にだけ途中の票数と順位を見せるお題の、開催中か。 */
        val revealsOnVote: Boolean get() = revealOnVote && isActive

        /**
         * 開催中に伏せるお題か (この人に今見えているかは問わない)。結果の画像のように、
         * 投票していない人にも渡るものを出すかはこちらで決める。
         */
        val isInterimSecret: Boolean get() = hideInterim && isActive

        /** 伏せるお題の開催中の札と注 (コアの `pollInterimNotice`)。伏せないお題・締切後は null。 */
        val interimNotice: PollInterimNotice?
            get() = pollInterimNotice(hideInterim, revealOnVote, isActive, votesHidden)

        /**
         * 自分の票のいまの順位と票数 (順位の高い順)。伏せているあいだは空。数え方はコア (`pollMyStandings`)。
         * [voted] を渡すと、端末に残した投票先で引く (マイ投票)。
         */
        fun myStandings(voted: Collection<String> = entries.filter { it.mine }.map { it.entityId }): List<PollMyStanding> =
            pollMyStandings(
                entries.map { PollSegmentEntryInput(it.entityId, it.voteCount.coerceAtLeast(0).toUInt()) },
                voted.toList(), votesHidden
            )
    }
    /** 投票/取消のレスポンス (対象 entity の確定票数 + 自分の合計投票数)。 */
    data class PollVoteResult(val entityId: String, val voteCount: Int, val myVoteCount: Int)
    /** 指定エンティティ(曲/アイドル)が終了お題で取った順位実績 (上位3位まで)。 */
    data class PollAchievement(
        val pollId: String,
        val title: String,
        val targetType: String,
        val endsAtMs: Long,
        val voteCount: Int,
        val rank: Int
    ) {
        val rankLabel: String get() = if (rank == 1) L10n.Models.pollRankWinner.text() else L10n.Models.pollRankPlace(rank = rank).text()
    }
    data class PenlightSet(val key: String, val colors: List<String>, val count: Int)
    data class PenlightResult(val topSets: List<PenlightSet>, val totalVotes: Int)
    data class PenlightPaletteEntry(val colorHex: String?, val name: String, val sortOrder: Int, val note: String?)
    /** タグが似ている楽曲 (songId, 共有タグ数)。この曲が好きな人向けのおすすめ算出に使う。 */
    /**
     * タグが似ている楽曲。[score] は減衰つき Jaccard 係数による近さ (0〜1) で、おすすめの抽選重みに使う。
     * サーバが旧実装のままだと返ってこないので null 許容 (新アプリが旧 Worker に当たる期間がある)。
     */
    data class SimilarSongEntry(val songId: String, val sharedTags: Int, val score: Double? = null) {
        /** 抽選に使う重み。score が無い旧サーバでは共有タグ数で代用する。 */
        val pickWeight: Double get() = score ?: sharedTags.toDouble()
    }
    /** タグが似ているアイドル (idolId, 共有タグ数)。この人が好きな人向けのおすすめ算出に使う。 */
    data class SimilarIdolEntry(val idolId: String, val sharedTags: Int)
    /** タグが似ているユニット (unitId, 共有タグ数)。このユニットが好きな人向けのおすすめ算出に使う。 */
    data class SimilarUnitEntry(val unitId: String, val sharedTags: Int)

    data class CommunityTag(
        val id: String,
        val name: String,
        val description: String?,
        val category: String?,
        val color: String?,
        val createdAt: Long,
        val totalUses: Int
    )
    data class TagSongEntry(val songId: String, val voteCount: Int)
    data class TagIdolEntry(val idolId: String, val voteCount: Int)
    data class TagUnitEntry(val unitId: String, val voteCount: Int)
    /** 曲タグ (tags マスタ) の詳細。アイドルタグは idol_tag_master に分離済みなのでここには出ない (→ IdolTagDetail)。 */
    data class TagDetail(val tag: CommunityTag, val songs: List<TagSongEntry>)
    /** アイドルタグ (idol_tag_master) の詳細。曲タグとは別プールなので songs を持たない。 */
    data class IdolTagDetail(val tag: CommunityTag, val idols: List<TagIdolEntry>)
    /** ユニットタグ (unit_tag_master) の詳細。曲/アイドルタグとは別プール。 */
    data class UnitTagDetail(val tag: CommunityTag, val units: List<TagUnitEntry>)
    data class TagHistoryEntry(
        /** 履歴行の id (編集順に増える)。続きを読むときは直前ページ末尾の id を before に渡す。 */
        val id: Int,
        val descriptionAfter: String?,
        val descriptionBefore: String?,
        val editedBy: String,
        val editedAt: Long
    )
    sealed class TagCreateResult {
        data class Success(val tag: CommunityTag, val alreadyExisted: Boolean) : TagCreateResult()
        object RateLimited : TagCreateResult()
        data class Error(val message: String?) : TagCreateResult()
    }

    /** GET /songs/{id}/tags — タグ一覧 (件数 + 自分が付けたか)。 */
    suspend fun songTags(songId: String): List<SongTag> = withContext(Dispatchers.IO) {
        val json = get("/songs/${enc(songId)}/tags") ?: return@withContext emptyList()
        parseSongTags(json)
    }

    private fun parseSongTags(json: JSONObject): List<SongTag> {
        val mine = json.optJSONArray("my_tag_ids")?.let { a -> (0 until a.length()).map { a.getString(it) }.toSet() } ?: emptySet()
        val tags = json.optJSONArray("tags") ?: JSONArray()
        return (0 until tags.length()).map { i ->
            val t = tags.getJSONObject(i)
            SongTag(t.getString("id"), t.optString("name"), t.strOrNull("color"),
                t.optInt("vote_count"), mine.contains(t.getString("id")))
        }
    }

    /**
     * 曲詳細の集計の束ね。取れなかった部分は null (サーバが部分ごとに null を返す契約)。
     * 束ねごと取れなかったときは [songDetail] が null を返す。
     */
    data class SongDetail(
        val tags: List<SongTag>?,
        val similar: List<SimilarSongEntry>?,
        val penlight: PenlightResult?
    )

    /**
     * GET /songs/{id}/detail — タグ・似ている曲・ペンライトを 1 往復で取る (iOS `SongDetailAPI` と同じ口)。
     *
     * 曲を開くたびに 3 本を順に叩いていたのを 1 本にする。**認証は付けない**: 付けると
     * サーバが歌詞を同梱し、歌詞の閲覧として数える。この画面の歌詞は歌詞タブを開いたときに
     * 別の口で取る。
     */
    suspend fun songDetail(songId: String, similarLimit: Int = 50): SongDetail? = withContext(Dispatchers.IO) {
        val json = get("/songs/${enc(songId)}/detail?similar_limit=$similarLimit") ?: return@withContext null
        // 1 つの部分の形が合わなくても、ほかの部分は出す。
        fun <T> part(key: String, parse: (JSONObject) -> T): T? =
            json.optJSONObject(key)?.let { runCatching { parse(it) }.getOrNull() }
        SongDetail(
            tags = part("tags", ::parseSongTags),
            similar = part("similar", ::parseSimilarSongs),
            penlight = part("penlight", ::parsePenlight)
        )
    }

    /** POST /songs/{id}/tags — 自分のタグ投票を追加。 */
    suspend fun applyTag(songId: String, tagId: String): Boolean = withContext(Dispatchers.IO) {
        send("POST", "/songs/${enc(songId)}/tags", JSONObject().put("tag_ids", JSONArray().put(tagId)))
    }

    /** DELETE /songs/{id}/tags/{tagId} — 自分のタグ投票を外す。 */
    suspend fun removeTag(songId: String, tagId: String): Boolean = withContext(Dispatchers.IO) {
        send("DELETE", "/songs/${enc(songId)}/tags/${enc(tagId)}", null)
    }

    /** POST /songs/{id}/tags — 複数タグをまとめて曲に適用 (タグ追加ピッカーの「追加」)。 */
    suspend fun applySongTags(songId: String, tagIds: List<String>): List<String>? = withContext(Dispatchers.IO) {
        if (tagIds.isEmpty()) return@withContext emptyList()
        // 通信失敗・4xx/5xx は null (呼び出し側が「追加に失敗」を出す)。空リストで返すと成功に見える。
        val json = sendJson("POST", "/songs/${enc(songId)}/tags", JSONObject().put("tag_ids", JSONArray(tagIds)))
            ?: return@withContext null
        val arr = json.optJSONArray("applied_tag_ids") ?: JSONArray()
        (0 until arr.length()).map { arr.getString(it) }
    }

    /** GET /idols/{id}/tags — タグ一覧 (件数 + 自分が付けたか)。song 版と対のメソッド。 */
    suspend fun idolTags(idolId: String): List<IdolTag> = withContext(Dispatchers.IO) {
        val json = get("/idols/${enc(idolId)}/tags") ?: return@withContext emptyList()
        val mine = json.optJSONArray("my_tag_ids")?.let { a -> (0 until a.length()).map { a.getString(it) }.toSet() } ?: emptySet()
        val tags = json.optJSONArray("tags") ?: JSONArray()
        (0 until tags.length()).map { i ->
            val t = tags.getJSONObject(i)
            IdolTag(t.getString("id"), t.optString("name"), t.strOrNull("color"),
                t.optInt("vote_count"), mine.contains(t.getString("id")))
        }
    }

    /** DELETE /idols/{id}/tags/{tagId} — 自分のタグ投票を外す。 */
    suspend fun removeIdolTag(idolId: String, tagId: String): Boolean = withContext(Dispatchers.IO) {
        send("DELETE", "/idols/${enc(idolId)}/tags/${enc(tagId)}", null)
    }

    /** POST /idols/{id}/tags — 複数タグをまとめてアイドルに適用 (タグ追加ピッカーの「追加」)。 */
    suspend fun applyIdolTags(idolId: String, tagIds: List<String>): List<String>? = withContext(Dispatchers.IO) {
        if (tagIds.isEmpty()) return@withContext emptyList()
        // 通信失敗・4xx/5xx は null (呼び出し側が「追加に失敗」を出す)。空リストで返すと成功に見える。
        val json = sendJson("POST", "/idols/${enc(idolId)}/tags", JSONObject().put("tag_ids", JSONArray(tagIds)))
            ?: return@withContext null
        val arr = json.optJSONArray("applied_tag_ids") ?: JSONArray()
        (0 until arr.length()).map { arr.getString(it) }
    }

    /** GET /units/{id}/tags — タグ一覧 (件数 + 自分が付けたか)。idol 版と対のメソッド。 */
    suspend fun unitTags(unitId: String): List<UnitTag> = withContext(Dispatchers.IO) {
        val json = get("/units/${enc(unitId)}/tags") ?: return@withContext emptyList()
        val mine = json.optJSONArray("my_tag_ids")?.let { a -> (0 until a.length()).map { a.getString(it) }.toSet() } ?: emptySet()
        val tags = json.optJSONArray("tags") ?: JSONArray()
        (0 until tags.length()).map { i ->
            val t = tags.getJSONObject(i)
            UnitTag(t.getString("id"), t.optString("name"), t.strOrNull("color"),
                t.optInt("vote_count"), mine.contains(t.getString("id")))
        }
    }

    /** DELETE /units/{id}/tags/{tagId} — 自分のタグ投票を外す。 */
    suspend fun removeUnitTag(unitId: String, tagId: String): Boolean = withContext(Dispatchers.IO) {
        send("DELETE", "/units/${enc(unitId)}/tags/${enc(tagId)}", null)
    }

    /** POST /units/{id}/tags — 複数タグをまとめてユニットに適用 (タグ追加ピッカーの「追加」)。 */
    suspend fun applyUnitTags(unitId: String, tagIds: List<String>): List<String>? = withContext(Dispatchers.IO) {
        if (tagIds.isEmpty()) return@withContext emptyList()
        // 通信失敗・4xx/5xx は null (呼び出し側が「追加に失敗」を出す)。空リストで返すと成功に見える。
        val json = sendJson("POST", "/units/${enc(unitId)}/tags", JSONObject().put("tag_ids", JSONArray(tagIds)))
            ?: return@withContext null
        val arr = json.optJSONArray("applied_tag_ids") ?: JSONArray()
        (0 until arr.length()).map { arr.getString(it) }
    }

    /**
     * タグマスタ一覧 (/tags・/idol-tags・/unit-tags) を total に届くまでページを送って全件取る。
     * ピッカーや絞り込みは全件を並べる前提なので、件数で切ると多いプールで後ろのタグが出なくなる。
     * 1 ページはサーバの既定 (1000)。サーバは offset を 10000 で頭打ちにするので、ページ数にも上限を置く。
     */
    private suspend fun fetchAllTagPages(path: String, search: String, category: String, sort: String): List<CommunityTag> =
        withContext(Dispatchers.IO) {
            val pageSize = 1000
            val maxPages = 10
            val all = mutableListOf<CommunityTag>()
            for (page in 0 until maxPages) {
                val query = buildString {
                    append("?sort=").append(enc(sort)).append("&limit=").append(pageSize).append("&offset=").append(all.size)
                    if (search.isNotEmpty()) append("&search=").append(enc(search))
                    if (category.isNotEmpty()) append("&category=").append(enc(category))
                }
                val json = get("$path$query") ?: break
                val arr = json.optJSONArray("tags") ?: JSONArray()
                (0 until arr.length()).mapTo(all) { parseTagListItem(arr.getJSONObject(it)) }
                if (arr.length() < pageSize || all.size >= json.optInt("total", 0)) break
            }
            all
        }

    /** GET /tags — 全タグ検索/一覧 (人気・新着・名前順)。 */
    suspend fun tags(search: String = "", category: String = "", sort: String = "popular"): List<CommunityTag> =
        fetchAllTagPages("/tags", search, category, sort)

    /** POST /tags — 新規タグ作成。同名タグが既存なら 409 で既存タグが返るので、それを採用して冪等にする。 */
    suspend fun createTag(name: String, description: String? = null, category: String? = null, color: String? = null): TagCreateResult =
        withContext(Dispatchers.IO) {
            val body = JSONObject().put("name", name)
            description?.let { body.put("description", it) }
            category?.let { body.put("category", it) }
            color?.let { body.put("color", it) }
            val (code, json) = sendJsonWithStatus("POST", "/tags", body, allowedExtra = setOf(409))
            when {
                code == 429 -> TagCreateResult.RateLimited
                json?.optJSONObject("tag") != null ->
                    TagCreateResult.Success(parseTagFull(json.getJSONObject("tag")), alreadyExisted = code == 409)
                else -> TagCreateResult.Error(null)
            }
        }

    /** GET /tags/{id} — タグ詳細 + 付いた曲一覧 (票数降順)。 */
    suspend fun tagDetail(id: String): TagDetail? = withContext(Dispatchers.IO) {
        val json = get("/tags/${enc(id)}") ?: return@withContext null
        val tagObj = json.optJSONObject("tag") ?: return@withContext null
        val songsArr = json.optJSONArray("songs") ?: JSONArray()
        val songs = (0 until songsArr.length()).map {
            val s = songsArr.getJSONObject(it)
            TagSongEntry(s.optString("song_id"), s.optInt("vote_count"))
        }
        TagDetail(parseTagFull(tagObj), songs)
    }

    /** PUT /tags/{id} — 説明文・カテゴリ・色を更新。 */
    suspend fun updateTag(id: String, description: String? = null, category: String? = null, color: String? = null): CommunityTag? =
        withContext(Dispatchers.IO) {
            val body = JSONObject()
            description?.let { body.put("description", it) }
            category?.let { body.put("category", it) }
            color?.let { body.put("color", it) }
            val json = sendJson("PUT", "/tags/${enc(id)}", body) ?: return@withContext null
            json.optJSONObject("tag")?.let { parseTagFull(it) }
        }

    /**
     * GET /tags/{id}/history?limit=&before= — 説明文の編集履歴を新しい順に 1 ページ ([TAG_HISTORY_PAGE_SIZE] 件)。
     * [before] に直前ページ末尾の [TagHistoryEntry.id] を渡すと、それより古い行を返す (iOS と同じ契約)。
     * 通信失敗は null、「もう無い」は空リストで返す。
     */
    suspend fun tagHistory(id: String, before: Int? = null): List<TagHistoryEntry>? =
        tagHistoryPage("/tags/${enc(id)}/history", before)

    /** 3 つのタグプール共通の説明履歴 1 ページ。応答は配列のまま (旧アプリ互換)。 */
    private suspend fun tagHistoryPage(path: String, before: Int?): List<TagHistoryEntry>? = withContext(Dispatchers.IO) {
        val query = "limit=$TAG_HISTORY_PAGE_SIZE" + (before?.let { "&before=$it" } ?: "")
        val arr = getArray("$path?$query") ?: return@withContext null
        (0 until arr.length()).map {
            val o = arr.getJSONObject(it)
            TagHistoryEntry(
                id = o.optInt("id"),
                descriptionAfter = o.strOrNull("description_after"),
                descriptionBefore = o.strOrNull("description_before"),
                editedBy = o.optString("edited_by"),
                editedAt = o.optLong("edited_at")
            )
        }
    }

    /** POST /tags/{id}/report — 不適切なタグを通報。 */
    suspend fun reportTag(id: String, reason: String? = null): Boolean = withContext(Dispatchers.IO) {
        val body = JSONObject()
        reason?.let { body.put("reason", it) }
        send("POST", "/tags/${enc(id)}/report", body)
    }

    // --- アイドルタグカタログ (idol_tag_master — 曲タグ (tags) とは別プール) ---

    /** GET /idol-tags — 全アイドルタグ検索/一覧。tags() の idol_tag_master 版。 */
    suspend fun idolTagCatalog(search: String = "", category: String = "", sort: String = "popular"): List<CommunityTag> =
        fetchAllTagPages("/idol-tags", search, category, sort)

    /** POST /idol-tags — 新規アイドルタグ作成。createTag() の idol_tag_master 版。 */
    suspend fun createIdolTagOption(name: String, description: String? = null, category: String? = null, color: String? = null): TagCreateResult =
        withContext(Dispatchers.IO) {
            val body = JSONObject().put("name", name)
            description?.let { body.put("description", it) }
            category?.let { body.put("category", it) }
            color?.let { body.put("color", it) }
            val (code, json) = sendJsonWithStatus("POST", "/idol-tags", body, allowedExtra = setOf(409))
            when {
                code == 429 -> TagCreateResult.RateLimited
                json?.optJSONObject("tag") != null ->
                    TagCreateResult.Success(parseTagFull(json.getJSONObject("tag")), alreadyExisted = code == 409)
                else -> TagCreateResult.Error(null)
            }
        }

    /** GET /idol-tags/{id} — アイドルタグ詳細 + 付いたアイドル一覧 (票数降順)。 */
    suspend fun idolTagDetail(id: String): IdolTagDetail? = withContext(Dispatchers.IO) {
        val json = get("/idol-tags/${enc(id)}") ?: return@withContext null
        val tagObj = json.optJSONObject("tag") ?: return@withContext null
        val idolsArr = json.optJSONArray("idols") ?: JSONArray()
        val idols = (0 until idolsArr.length()).map {
            val i = idolsArr.getJSONObject(it)
            TagIdolEntry(i.optString("idol_id"), i.optInt("vote_count"))
        }
        IdolTagDetail(parseTagFull(tagObj), idols)
    }

    /** PUT /idol-tags/{id} — 説明文・カテゴリ・色を更新。 */
    suspend fun updateIdolTagOption(id: String, description: String? = null, category: String? = null, color: String? = null): CommunityTag? =
        withContext(Dispatchers.IO) {
            val body = JSONObject()
            description?.let { body.put("description", it) }
            category?.let { body.put("category", it) }
            color?.let { body.put("color", it) }
            val json = sendJson("PUT", "/idol-tags/${enc(id)}", body) ?: return@withContext null
            json.optJSONObject("tag")?.let { parseTagFull(it) }
        }

    /** GET /idol-tags/{id}/history?limit=&before= — 説明文の編集履歴を 1 ページ ([tagHistory] と同じ契約)。 */
    suspend fun idolTagOptionHistory(id: String, before: Int? = null): List<TagHistoryEntry>? =
        tagHistoryPage("/idol-tags/${enc(id)}/history", before)

    /** POST /idol-tags/{id}/report — 不適切なアイドルタグを通報。 */
    suspend fun reportIdolTagOption(id: String, reason: String? = null): Boolean = withContext(Dispatchers.IO) {
        val body = JSONObject()
        reason?.let { body.put("reason", it) }
        send("POST", "/idol-tags/${enc(id)}/report", body)
    }

    // --- ユニットタグカタログ (unit_tag_master — 曲/アイドルタグとは別プール) ---

    /** GET /unit-tags — 全ユニットタグ検索/一覧。tags()/idolTagCatalog() の unit_tag_master 版。 */
    suspend fun unitTagCatalog(search: String = "", category: String = "", sort: String = "popular"): List<CommunityTag> =
        fetchAllTagPages("/unit-tags", search, category, sort)

    /** POST /unit-tags — 新規ユニットタグ作成。createIdolTagOption() の unit_tag_master 版。 */
    suspend fun createUnitTagOption(name: String, description: String? = null, category: String? = null, color: String? = null): TagCreateResult =
        withContext(Dispatchers.IO) {
            val body = JSONObject().put("name", name)
            description?.let { body.put("description", it) }
            category?.let { body.put("category", it) }
            color?.let { body.put("color", it) }
            val (code, json) = sendJsonWithStatus("POST", "/unit-tags", body, allowedExtra = setOf(409))
            when {
                code == 429 -> TagCreateResult.RateLimited
                json?.optJSONObject("tag") != null ->
                    TagCreateResult.Success(parseTagFull(json.getJSONObject("tag")), alreadyExisted = code == 409)
                else -> TagCreateResult.Error(null)
            }
        }

    /** GET /unit-tags/{id} — ユニットタグ詳細 + 付いたユニット一覧 (票数降順)。 */
    suspend fun unitTagDetail(id: String): UnitTagDetail? = withContext(Dispatchers.IO) {
        val json = get("/unit-tags/${enc(id)}") ?: return@withContext null
        val tagObj = json.optJSONObject("tag") ?: return@withContext null
        val unitsArr = json.optJSONArray("units") ?: JSONArray()
        val units = (0 until unitsArr.length()).map {
            val u = unitsArr.getJSONObject(it)
            TagUnitEntry(u.optString("unit_id"), u.optInt("vote_count"))
        }
        UnitTagDetail(parseTagFull(tagObj), units)
    }

    /** PUT /unit-tags/{id} — 説明文・カテゴリ・色を更新。 */
    suspend fun updateUnitTagOption(id: String, description: String? = null, category: String? = null, color: String? = null): CommunityTag? =
        withContext(Dispatchers.IO) {
            val body = JSONObject()
            description?.let { body.put("description", it) }
            category?.let { body.put("category", it) }
            color?.let { body.put("color", it) }
            val json = sendJson("PUT", "/unit-tags/${enc(id)}", body) ?: return@withContext null
            json.optJSONObject("tag")?.let { parseTagFull(it) }
        }

    /** GET /unit-tags/{id}/history?limit=&before= — 説明文の編集履歴を 1 ページ ([tagHistory] と同じ契約)。 */
    suspend fun unitTagOptionHistory(id: String, before: Int? = null): List<TagHistoryEntry>? =
        tagHistoryPage("/unit-tags/${enc(id)}/history", before)

    /** POST /unit-tags/{id}/report — 不適切なユニットタグを通報。 */
    suspend fun reportUnitTagOption(id: String, reason: String? = null): Boolean = withContext(Dispatchers.IO) {
        val body = JSONObject()
        reason?.let { body.put("reason", it) }
        send("POST", "/unit-tags/${enc(id)}/report", body)
    }

    private fun parseTagListItem(o: JSONObject): CommunityTag = CommunityTag(
        id = o.optString("id"),
        name = o.optString("name"),
        description = o.strOrNull("description_preview"),
        category = o.strOrNull("category"),
        color = o.strOrNull("color"),
        createdAt = o.optLong("created_at"),
        totalUses = o.optInt("total_uses")
    )

    private fun parseTagFull(o: JSONObject): CommunityTag = CommunityTag(
        id = o.optString("id"),
        name = o.optString("name"),
        description = o.strOrNull("description"),
        category = o.strOrNull("category"),
        color = o.strOrNull("color"),
        createdAt = o.optLong("created_at"),
        totalUses = o.optInt("total_uses")
    )

    /** GET /penlight/votes/{id} — ペンライト投票集計。 */
    suspend fun penlightVotes(songId: String): PenlightResult? = withContext(Dispatchers.IO) {
        val json = get("/penlight/votes/${enc(songId)}") ?: return@withContext null
        parsePenlight(json)
    }

    private fun parsePenlight(json: JSONObject): PenlightResult {
        val sets = json.optJSONArray("top_sets") ?: JSONArray()
        val top = (0 until sets.length()).map { i ->
            val s = sets.getJSONObject(i)
            val colors = s.optJSONArray("colors")?.let { a -> (0 until a.length()).map { a.getString(it) } } ?: emptyList()
            PenlightSet(s.optString("key"), colors, s.optInt("count"))
        }
        return PenlightResult(top, json.optInt("total_votes"))
    }

    /** POST /penlight/vote — 色セットに投票。 */
    suspend fun votePenlight(songId: String, colors: List<String>): Boolean = withContext(Dispatchers.IO) {
        val body = JSONObject().put("song_id", songId).put("colors", JSONArray(colors))
        send("POST", "/penlight/vote", body)
    }

    /** GET /penlight/palette — 投票ピッカー用の色候補一覧。 */
    suspend fun penlightPalette(): List<PenlightPaletteEntry> = withContext(Dispatchers.IO) {
        val arr = getArray("/penlight/palette") ?: return@withContext emptyList()
        (0 until arr.length()).map { i ->
            val o = arr.getJSONObject(i)
            PenlightPaletteEntry(o.strOrNull("color_hex"), o.optString("name"), o.optInt("sort_order"), o.strOrNull("note"))
        }.sortedBy { it.sortOrder }
    }

    /**
     * GET /songs/{id}/similar — タグが似ている楽曲 (近い順の**候補**、ユーザー非依存の集計)。
     *
     * 実際に画面に出す数件はクライアント側で重み付き抽選する ([WeightedSampling]) ため、
     * 表示数より多めに取っておく。サーバ応答は決定的なのでエッジキャッシュが効く。
     * 上限いっぱい (50) を取るのは、タグが疎でスコアの同点が大量に出るため
     * (本番実測でタグ 6 個の曲に候補 581 曲、最高スコアだけで 6 曲以上が同点)。
     */
    suspend fun similarSongsByTags(songId: String, limit: Int = 50): List<SimilarSongEntry> = withContext(Dispatchers.IO) {
        val json = get("/songs/${enc(songId)}/similar?limit=$limit") ?: return@withContext emptyList()
        parseSimilarSongs(json)
    }

    private fun parseSimilarSongs(json: JSONObject): List<SimilarSongEntry> {
        val arr = json.optJSONArray("songs") ?: JSONArray()
        return (0 until arr.length()).map { i ->
            val o = arr.getJSONObject(i)
            SimilarSongEntry(
                o.optString("song_id"),
                o.optInt("shared_tags"),
                if (o.has("score") && !o.isNull("score")) o.optDouble("score") else null
            )
        }
    }

    /** GET /idols/{id}/similar — タグが似ているアイドル (共有タグ数の降順、ユーザー非依存の集計)。song 版と対のメソッド。 */
    suspend fun similarIdolsByTags(idolId: String, limit: Int = 10): List<SimilarIdolEntry> = withContext(Dispatchers.IO) {
        val json = get("/idols/${enc(idolId)}/similar?limit=$limit") ?: return@withContext emptyList()
        val arr = json.optJSONArray("idols") ?: JSONArray()
        (0 until arr.length()).map { i ->
            val o = arr.getJSONObject(i)
            SimilarIdolEntry(o.optString("idol_id"), o.optInt("shared_tags"))
        }
    }

    /** GET /units/{id}/similar — タグが似ているユニット (共有タグ数の降順、ユーザー非依存の集計)。idol 版と対のメソッド。 */
    suspend fun similarUnitsByTags(unitId: String, limit: Int = 10): List<SimilarUnitEntry> = withContext(Dispatchers.IO) {
        val json = get("/units/${enc(unitId)}/similar?limit=$limit") ?: return@withContext emptyList()
        val arr = json.optJSONArray("units") ?: JSONArray()
        (0 until arr.length()).map { i ->
            val o = arr.getJSONObject(i)
            SimilarUnitEntry(o.optString("unit_id"), o.optInt("shared_tags"))
        }
    }

    /** タグ付けの盛り上がりの対象領域 (曲タグ / アイドルタグ)。iOS TagActivityDomain の移植。 */
    enum class TagActivityDomain(val raw: String) {
        SONG("song"), IDOL("idol");
        companion object {
            fun fromRaw(s: String?): TagActivityDomain? = entries.firstOrNull { it.raw == s }
        }
    }
    /** 直近のタグ付けイベント1件。曲/アイドル名は entityId を元にクライアント側のローカル DB で解決する。 */
    data class TagActivityEvent(
        val domain: TagActivityDomain,
        val entityId: String,
        val tagId: String,
        val tagName: String,
        val tagColor: String?,
        val tagCategory: String?,
        val createdAtMs: Long
    )
    /** 直近 window_days 日間で伸びているタグ。 */
    data class TagActivityTrend(
        val domain: TagActivityDomain,
        val tagId: String,
        val tagName: String,
        val tagColor: String?,
        val tagCategory: String?,
        val recentCount: Int,
        val totalCount: Int
    )
    /** 直近 window_days 日間で特定の曲/アイドルにタグが急増した組み合わせ。 */
    data class TagActivityRise(
        val domain: TagActivityDomain,
        val entityId: String,
        val tagId: String,
        val tagName: String,
        val tagColor: String?,
        val recentCount: Int
    )
    data class TagActivityResponse(
        val windowDays: Int,
        val recent: List<TagActivityEvent>,
        val trendingTags: List<TagActivityTrend>,
        val risingEntities: List<TagActivityRise>
    )

    /** GET /tags/activity — タグ付けの盛り上がり (直近フィード/トレンドタグ/急上昇コンテンツ)。ユーザー非依存の集計。 */
    suspend fun tagActivity(windowDays: Int = 7): TagActivityResponse? = withContext(Dispatchers.IO) {
        val json = get("/tags/activity?window_days=$windowDays") ?: return@withContext null
        val recentArr = json.optJSONArray("recent") ?: JSONArray()
        val recent = (0 until recentArr.length()).mapNotNull { i ->
            val o = recentArr.getJSONObject(i)
            val domain = TagActivityDomain.fromRaw(o.optString("domain")) ?: return@mapNotNull null
            TagActivityEvent(
                domain = domain,
                entityId = o.optString("entity_id"),
                tagId = o.optString("tag_id"),
                tagName = o.optString("tag_name"),
                tagColor = o.strOrNull("tag_color"),
                tagCategory = o.strOrNull("tag_category"),
                createdAtMs = epochSecToMs(o.optLong("created_at"))
            )
        }
        val trendArr = json.optJSONArray("trending_tags") ?: JSONArray()
        val trendingTags = (0 until trendArr.length()).mapNotNull { i ->
            val o = trendArr.getJSONObject(i)
            val domain = TagActivityDomain.fromRaw(o.optString("domain")) ?: return@mapNotNull null
            TagActivityTrend(
                domain = domain,
                tagId = o.optString("tag_id"),
                tagName = o.optString("tag_name"),
                tagColor = o.strOrNull("tag_color"),
                tagCategory = o.strOrNull("tag_category"),
                recentCount = o.optInt("recent_count"),
                totalCount = o.optInt("total_count")
            )
        }
        val riseArr = json.optJSONArray("rising_entities") ?: JSONArray()
        val risingEntities = (0 until riseArr.length()).mapNotNull { i ->
            val o = riseArr.getJSONObject(i)
            val domain = TagActivityDomain.fromRaw(o.optString("domain")) ?: return@mapNotNull null
            TagActivityRise(
                domain = domain,
                entityId = o.optString("entity_id"),
                tagId = o.optString("tag_id"),
                tagName = o.optString("tag_name"),
                tagColor = o.strOrNull("tag_color"),
                recentCount = o.optInt("recent_count")
            )
        }
        TagActivityResponse(
            windowDays = json.optInt("window_days", windowDays),
            recent = recent,
            trendingTags = trendingTags,
            risingEntities = risingEntities
        )
    }

    /**
     * POST /favorites/toggle — 曲のお気に入りの付け外しを、みんなの集計に送る (端末単位で重複を除く)。
     * 失敗は例外にする (送り直しの判断は [FavoriteAggregation])。
     */
    suspend fun toggleFavorite(songId: String, value: Boolean): Unit = withContext(Dispatchers.IO) {
        val response = http.request(
            "POST", "/favorites/toggle", JSONObject().put("song_id", songId).put("value", value)
        )
        check(response.isSuccess) { "favorites/toggle -> HTTP ${response.code}" }
    }

    /**
     * POST /plays/batch — 端末が貯めた再生回数をまとめて送る。[body] は imas-core `playBatchBody` の文字列。
     * 429・失敗は例外 (貯めたまま残す判断は [PlayCountRepository])。
     */
    suspend fun postPlays(body: String): Unit = withContext(Dispatchers.IO) {
        val response = http.request("POST", "/plays/batch", JSONObject(body))
        check(response.isSuccess) { "plays/batch -> HTTP ${response.code}" }
    }

    /**
     * GET /community/song-stats — 全曲のお気に入り・再生回数。応答はコアの `communityStatsParse` がそのまま読む
     * (DTO は作らない)。30 分はメモリに持つ。取れなければ (古いのがあればそれを) null を返す。
     */
    suspend fun songStats(): CommunityStats? = withContext(Dispatchers.IO) {
        val now = System.currentTimeMillis()
        statsCache?.let { (at, stats) -> if (now - at < STATS_TTL_MS) return@withContext stats }
        val parsed = try {
            val response = http.request("GET", "/community/song-stats", authorized = false)
            if (response.isSuccess && !response.body.isNullOrEmpty()) communityStatsParse(response.body) else null
        } catch (e: Exception) {
            Log.w(TAG, "GET /community/song-stats failed: ${e.message}"); null
        }
        if (parsed != null) statsCache = now to parsed
        parsed ?: statsCache?.second
    }

    @Volatile private var statsCache: Pair<Long, CommunityStats>? = null

    /**
     * GET /polls?status= — お題一覧。
     * status は "active" (開催中) / "past" (締切済み)。サーバ側で締切日時と突き合わせて出し分けるので、
     * クライアントは 2 本のリストを status で切り替えるだけでよい (iOS PollListViewModel と同じ契約)。
     *
     * 通信失敗は null、「お題が 0 件」は空リストで返す。ここを両方 emptyList にすると、
     * 引っ張って更新が一度失敗しただけで表示中の一覧が消える (iOS も両者を区別している)。
     */
    suspend fun polls(status: String = "active"): List<PollSummary>? = withContext(Dispatchers.IO) {
        val arr = getArray("/polls?status=${enc(status)}&kinds=v2", authorized = true) ?: return@withContext null
        (0 until arr.length()).mapNotNull { i -> parsePollSummary(arr.getJSONObject(i)) }
    }

    /**
     * GET /polls?status=active&limit=&offset=&sort=&order= — 開催中のお題を 1 ページ分 (`sort` の並び、既定は締切が近い順)。
     * サーバの limit は既定 20・上限 100。開催中タブは末尾まで見たら offset を進めて次のページを読む
     * (iOS と同じ契約)。通信失敗は null、「もう無い」は空リストで返す。
     */
    suspend fun activePolls(
        offset: Int,
        limit: Int = 20,
        sort: PollListSort = PollListSort.endingSoonest,
        category: String? = null
    ): List<PollSummary>? = withContext(Dispatchers.IO) {
        val arr = getArray(
            "/polls?status=active&limit=$limit&offset=$offset&${sort.query}&kinds=v2${categoryQuery(category)}",
            authorized = true
        )
            ?: return@withContext null
        (0 until arr.length()).mapNotNull { i -> parsePollSummary(arr.getJSONObject(i)) }
    }

    /**
     * GET /polls/months — 終了したお題がある月 (日本時間、新しい月から)。認証不要。
     * `status=past` は件数既定 20 で切れるため、終了タブはこれで月ごとにさかのぼる (iOS と同じ契約)。
     * 通信失敗は null、「無い」は空リストで返す。
     */
    suspend fun pollMonths(): List<PollMonth>? = withContext(Dispatchers.IO) {
        val arr = getArray("/polls/months") ?: return@withContext null
        (0 until arr.length()).map { i ->
            val o = arr.getJSONObject(i)
            PollMonth(month = o.optString("month"), label = o.optString("label"), count = o.optInt("count"))
        }
    }

    /** GET /polls?status=past&month=&sort=&order= — 締切がその月 (日本時間、"YYYY-MM") の終了したお題を `sort` の並びで (既定は新しい順)。サーバの上限は 100 件 (1 か月に 100 件を超えることがある)。 */
    suspend fun pastPolls(
        month: String,
        offset: Int = 0,
        limit: Int = 100,
        sort: PollListSort = PollListSort.pastDefault,
        category: String? = null
    ): List<PollSummary>? = withContext(Dispatchers.IO) {
        val arr = getArray(
            "/polls?status=past&month=${enc(month)}&offset=$offset&limit=$limit&${sort.query}&kinds=v2${categoryQuery(category)}",
            authorized = true
        )
            ?: return@withContext null
        (0 until arr.length()).mapNotNull { i -> parsePollSummary(arr.getJSONObject(i)) }
    }

    /** 一覧をカテゴリで絞る `&category=`。null なら付けない。 */
    private fun categoryQuery(category: String?): String = category?.let { "&category=${enc(it)}" } ?: ""

    /** GET /polls/counts — 開催中 / 終了のお題の件数。認証不要。通信失敗は null。 */
    suspend fun pollCounts(): PollCounts? = withContext(Dispatchers.IO) {
        val o = get("/polls/counts?kinds=v2") ?: return@withContext null
        PollCounts(active = o.optInt("active"), past = o.optInt("past"))
    }

    /**
     * POST /polls — 新しいお題を作成 (認証必須)。iOS `CommunityVoting.createPoll` と同じ body。
     *
     * スコープ外の ID はサーバが弾くので送らない (brand スコープなら scope_brand_ids だけ、
     * manual スコープなら scope_entity_ids だけ)。
     */
    suspend fun createPoll(
        title: String,
        description: String?,
        targetType: String,
        days: Int,
        candidateScope: PollCandidateScope,
        scopeBrandIds: List<String>?,
        scopeEntityIds: List<String>?,
        subject: PollSubject? = null,
        hideInterim: Boolean = false,
        /** 伏せるお題で、投票した人にだけ見せる (コアの `pollVisibilityForm` の選択肢の値)。 */
        revealOnVote: Boolean = false,
        /** カテゴリの値 (コアの `pollCategoryOptions` の `wire`)。作る画面では必須。 */
        category: String? = null
    ): PollCreateResult = withContext(Dispatchers.IO) {
        val body = JSONObject()
            .put("title", title)
            .put("description", description ?: JSONObject.NULL)
            .put("target_type", targetType)
            .put("days", days)
            .put("candidate_scope", candidateScope.raw)
            .put("hide_interim", hideInterim)
            .put("reveal_on_vote", revealOnVote)
        if (subject != null) {
            body.put("subject_type", subject.wire).put("subject_id", subject.id)
        }
        if (category != null) body.put("category", category)
        if (candidateScope == PollCandidateScope.BRAND && scopeBrandIds != null) {
            body.put("scope_brand_ids", JSONArray(scopeBrandIds))
        }
        if (candidateScope == PollCandidateScope.MANUAL && scopeEntityIds != null) {
            body.put("scope_entity_ids", JSONArray(scopeEntityIds))
        }
        // 429 も body を読む: サーバは上限到達を JSON で返すので、通信失敗と区別して案内する。
        val (code, json) = sendJsonWithStatus("POST", "/polls", body, allowedExtra = setOf(429))
        when {
            code == 429 -> PollCreateResult.RateLimited
            code in 200..299 && json != null ->
                parsePollSummary(json)?.let { PollCreateResult.Success(it) }
                    ?: PollCreateResult.Error(null)
            // 401/403 は「作れない理由」が利用者側にある唯一のケースなので個別に案内する。
            // それ以外 (通信断・5xx) はサーバが本文を返さないこともあるので呼び出し側の既定文言に任せる。
            code == 401 -> PollCreateResult.Error(L10n.Errors.pollUnauthorized.text())
            code == 403 -> PollCreateResult.Error(L10n.Errors.apiBanned.text())
            else -> PollCreateResult.Error(null)
        }
    }

    /** お題の 1 日の作成枠 (GET /polls/quota)。枠はサーバの日付 (UTC) で数える。 */
    data class PollCreateQuota(
        val used: Int,
        val limit: Int,
        val remaining: Int,
        /** 枠が戻る時刻 (ISO 8601、UTC の翌 0 時)。 */
        val resetAt: String,
    )

    /**
     * GET /polls/quota — 今日あと何件お題を作れるか (認証必須。読むだけで枠は使わない)。
     * 作成画面の頭に出す (iOS `CommunityVoting.pollCreateQuota` と同じ契約)。読めなければ null。
     */
    suspend fun pollCreateQuota(): PollCreateQuota? = withContext(Dispatchers.IO) {
        val o = get("/polls/quota", authorized = true) ?: return@withContext null
        PollCreateQuota(
            used = o.optInt("used"),
            limit = o.optInt("limit"),
            remaining = o.optInt("remaining"),
            resetAt = o.optString("reset_at"),
        )
    }

    /** DELETE /polls/{id} — お題を削除 (作成者本人 or 管理者のみ。それ以外はサーバが 403)。 */
    suspend fun deletePoll(id: String): Boolean = withContext(Dispatchers.IO) {
        send("DELETE", "/polls/${enc(id)}", null)
    }

    /** PUT /polls/{id}/rating — お題に Good / Bad を付ける・外す (null)。Bad は通報と同じ。本文はコア。 */
    suspend fun ratePoll(id: String, rating: uniffi.imas_core.PollRating?): Boolean = withContext(Dispatchers.IO) {
        send("PUT", "/polls/${enc(id)}/rating", JSONObject(uniffi.imas_core.pollRatingBodyJson(rating)))
    }

    /** PUT /admin/polls/{id} — 運営がお題の状態を変える (戻す = "active")。 */
    suspend fun moderatePoll(id: String, status: String): Boolean = withContext(Dispatchers.IO) {
        send("PUT", "/admin/polls/${enc(id)}", JSONObject().put("status", status))
    }

    /** 結果を公式の X に投稿した印の今の値。[postedAtMs] は付けた日時 (epoch millis)、外したら null。 */
    data class PollXPosted(val postedAtMs: Long?)

    /** PUT /admin/polls/{id}/x-posted — 運営が「結果を公式の X に投稿した」印を付ける・外す。失敗は null。 */
    suspend fun setPollXPosted(id: String, posted: Boolean): PollXPosted? = withContext(Dispatchers.IO) {
        val json = sendJson("PUT", "/admin/polls/${enc(id)}/x-posted", JSONObject().put("posted", posted)) ?: return@withContext null
        PollXPosted(if (json.isNull("x_posted_at")) null else epochSecToMs(json.optLong("x_posted_at")))
    }

    /** GET /polls と POST /polls は同じ poll オブジェクトを返すので、パースを 1 か所に寄せる。 */
    private fun parsePollSummary(o: JSONObject): PollSummary? {
        val id = o.optString("id")
        if (id.isEmpty()) return null
        return PollSummary(
            id = id,
            title = o.optString("title"),
            description = o.strOrNull("description"),
            targetType = o.optString("target_type"),
            status = o.strOrNull("status") ?: "active",
            endsAtMs = epochSecToMs(o.optLong("ends_at")),
            totalVotes = o.optInt("total_votes"),
            candidateScope = PollCandidateScope.fromRaw(o.strOrNull("candidate_scope")),
            scopeBrandIds = o.optJSONArray("scope_brand_ids")?.toStringList().orEmpty(),
            scopeEntityIds = o.optJSONArray("scope_entity_ids")?.toStringList().orEmpty(),
            topEntityId = o.strOrNull("top_entity_id"),
            topVoteCount = if (o.isNull("top_vote_count")) null else o.optInt("top_vote_count"),
            entryCount = o.optInt("entry_count"),
            myVoteCount = o.optInt("my_vote_count"),
            subjectType = o.strOrNull("subject_type"),
            subjectId = o.strOrNull("subject_id"),
            hideInterim = o.optBoolean("hide_interim", false),
            revealOnVote = o.optBoolean("reveal_on_vote", false),
            category = o.strOrNull("category"),
            reportedByMe = o.optBoolean("reported_by_me", false),
            createdAtMs = if (o.isNull("created_at")) null else epochSecToMs(o.optLong("created_at")),
            myFirstEntityId = o.strOrNull("my_first_entity_id"),
            recentVoters = if (o.isNull("recent_voters")) null else o.optInt("recent_voters"),
            xPostedAtMs = if (o.isNull("x_posted_at")) null else epochSecToMs(o.optLong("x_posted_at")),
        )
    }

    /** GET /polls/{id} — ポール詳細 (選択肢 + 票数 + 自分の投票)。 */
    suspend fun pollDetail(id: String): PollDetail? = withContext(Dispatchers.IO) {
        // reveal=voted: 投票した人にだけ見せるお題の票数を受け取る (付けない呼び出しには伏せたまま返る)。
        val json = get("/polls/${enc(id)}?kinds=v2&reveal=voted", authorized = true) ?: return@withContext null
        val poll = json.optJSONObject("poll") ?: return@withContext null
        val entriesArr = json.optJSONArray("entries") ?: JSONArray()
        val entries = (0 until entriesArr.length()).map { i ->
            val e = entriesArr.getJSONObject(i)
            PollEntry(e.optString("entity_id"), e.optInt("vote_count"), e.optBoolean("has_user_voted"))
        }
        PollDetail(
            id = poll.optString("id"),
            title = poll.optString("title"),
            description = poll.strOrNull("description"),
            targetType = poll.optString("target_type"),
            totalVotes = poll.optInt("total_votes"),
            entries = entries,
            candidateScope = PollCandidateScope.fromRaw(poll.strOrNull("candidate_scope")),
            scopeBrandIds = poll.optJSONArray("scope_brand_ids")?.toStringList().orEmpty(),
            scopeEntityIds = poll.optJSONArray("scope_entity_ids")?.toStringList().orEmpty(),
            // サーバは poll の外 (応答の頭) に置く。
            myVoteCount = json.optInt("my_vote_count"),
            status = poll.strOrNull("status") ?: "active",
            endsAtMs = epochSecToMs(poll.optLong("ends_at")),
            isOwnPoll = poll.optBoolean("is_own_poll", false),
            subjectType = poll.strOrNull("subject_type"),
            subjectId = poll.strOrNull("subject_id"),
            hideInterim = poll.optBoolean("hide_interim", false),
            revealOnVote = poll.optBoolean("reveal_on_vote", false),
            votesHidden = json.optBoolean("votes_hidden", false),
            category = poll.strOrNull("category"),
            reportedByMe = poll.optBoolean("reported_by_me", false),
            myRating = poll.strOrNull("my_rating"),
            goodCount = if (poll.has("good_count")) poll.optInt("good_count") else null,
            badCount = if (poll.has("bad_count")) poll.optInt("bad_count") else null,
            xPostedAtMs = if (poll.isNull("x_posted_at")) null else epochSecToMs(poll.optLong("x_posted_at")),
        )
    }

    /** GET /polls/achievements/{entityId} — 終了お題での順位実績 (上位3位まで)。 */
    suspend fun pollAchievements(entityId: String): List<PollAchievement> = withContext(Dispatchers.IO) {
        val arr = getArray("/polls/achievements/${enc(entityId)}?kinds=v2") ?: return@withContext emptyList()
        (0 until arr.length()).map { i ->
            val o = arr.getJSONObject(i)
            PollAchievement(
                pollId = o.optString("poll_id"),
                title = o.optString("title"),
                targetType = o.optString("target_type"),
                endsAtMs = epochSecToMs(o.optLong("ends_at")),
                voteCount = o.optInt("vote_count"),
                rank = o.optInt("rnk"),
            )
        }
    }

    private fun JSONArray.toStringList(): List<String> =
        (0 until length()).map { optString(it) }.filter { it.isNotEmpty() }

    /** サーバは ends_at を epoch 秒の数値で返す (`CAST(strftime('%s', ...) AS INTEGER)`)。0/欠損は Long.MAX_VALUE (常に「開催中」扱い)。 */
    private fun epochSecToMs(sec: Long): Long = if (sec <= 0) Long.MAX_VALUE else sec * 1000L

    /**
     * 投票・取消の 1 日の枠 (サーバの rate_limit "poll_vote") を使い切った。
     * 通信失敗 (null) と分けて、詳細画面で「今日はもう入れられない」と案内するために投げる。
     */
    class PollVoteRateLimited : Exception("poll_vote rate limit")

    /** 投票・取消の送信。429 は [PollVoteRateLimited] を投げ、それ以外の失敗は null。 */
    private fun sendVoteJson(method: String, path: String, body: JSONObject?): JSONObject? {
        val (code, json) = sendJsonWithStatus(method, path, body)
        if (code == 429) throw PollVoteRateLimited()
        return json
    }

    /** POST /polls/{id}/votes — entity に投票 (新規候補も可。サーバが未存在なら作る)。 */
    suspend fun votePoll(pollId: String, entityId: String, attrsJson: String? = null): PollVoteResult? = withContext(Dispatchers.IO) {
        val body = JSONObject().put("entity_id", entityId)
        // 属性の中身はコア (`voterAttrsPayload`) が決めた JSON。そのままオブジェクトとして本文に入れる。
        attrsJson?.let { runCatching { JSONObject(it) }.getOrNull() }?.let { body.put("attrs", it) }
        val json = sendVoteJson("POST", "/polls/${enc(pollId)}/votes", body)
            ?: return@withContext null
        PollVoteResult(
            entityId = json.strOrNull("entity_id") ?: entityId,
            voteCount = json.optInt("vote_count"),
            myVoteCount = json.optInt("my_vote_count"),
        )
    }

    /**
     * GET /polls/subjects — 主役で引く (keys は `idol:ID` の形で 20 個まで)。
     * [includeEnded] が false なら開催中だけ (締切の近い順)、true なら開催中→終了で 30 件まで。通信失敗は null。
     */
    suspend fun pollsBySubjects(keys: List<String>, includeEnded: Boolean): List<PollSummary>? = withContext(Dispatchers.IO) {
        if (keys.isEmpty()) return@withContext emptyList()
        val joined = enc(keys.take(20).joinToString(","))
        val status = if (includeEnded) "all" else "active"
        val arr = getArray("/polls/subjects?keys=$joined&status=$status&kinds=v2", authorized = true)
            ?: return@withContext null
        (0 until arr.length()).mapNotNull { i -> parsePollSummary(arr.getJSONObject(i)) }
    }

    /** GET /polls/{id}/segments — 締切後の区分の結果。応答の JSON をそのまま返す (読むのはコア)。読めなければ null。 */
    suspend fun pollSegmentsJson(id: String): String? = withContext(Dispatchers.IO) {
        try {
            val response = http.request("GET", "/polls/${enc(id)}/segments")
            if (response.isSuccess && !response.body.isNullOrEmpty()) response.body else null
        } catch (e: Exception) {
            Log.w(TAG, "GET segments failed: ${e.message}"); null
        }
    }

    /** DELETE /polls/{id}/votes/{entityId} — 自分の票を取り消す。 */
    suspend fun unvotePoll(pollId: String, entityId: String): PollVoteResult? = withContext(Dispatchers.IO) {
        val json = sendVoteJson("DELETE", "/polls/${enc(pollId)}/votes/${enc(entityId)}", null)
            ?: return@withContext null
        PollVoteResult(
            entityId = json.strOrNull("entity_id") ?: entityId,
            voteCount = json.optInt("vote_count"),
            myVoteCount = json.optInt("my_vote_count"),
        )
    }

    // --- HTTP ---

    /**
     * お題のひとこと (口 [PollCommenting])。中身はコアが組んだ要求をそのまま送る。
     * 401 は本文なしの 401、それ以外の 2xx でない応答は番号と本文を残して投げる (断りの code を読むのは呼んだ側)。
     * 届かなかったときは番号 0。
     */
    override suspend fun send(request: uniffi.imas_core.PollCommentRequest): String = withContext(Dispatchers.IO) {
        val path = if (request.query.isEmpty()) {
            request.path
        } else {
            request.path + "?" + request.query.joinToString("&") { "${enc(it.name)}=${enc(it.value)}" }
        }
        val response = try {
            http.request(request.method, path, request.jsonBody?.let { JSONObject(it) }, authorized = request.authorized)
        } catch (e: java.io.IOException) {
            throw PollCommentFailure(0, "")
        }
        when {
            response.isSuccess -> response.body.orEmpty()
            response.code == 401 -> throw PollCommentFailure(401, "")
            else -> throw PollCommentFailure(response.code, response.body.orEmpty())
        }
    }

    /**
     * 記事 (口 [ArticleSending])。中身はコアが組んだ要求をそのまま送る。
     * 2xx でない応答は番号と本文を残して投げる (409 の今の版・断りの文を読むのはコア)。届かなかったときは番号 0。
     */
    override suspend fun send(request: uniffi.imas_core.ArticleRequest): String = withContext(Dispatchers.IO) {
        val path = if (request.query.isEmpty()) {
            request.path
        } else {
            request.path + "?" + request.query.joinToString("&") { "${enc(it.name)}=${enc(it.value)}" }
        }
        val response = try {
            http.request(request.method, path, request.jsonBody?.let { JSONObject(it) }, authorized = request.authorized)
        } catch (e: java.io.IOException) {
            throw ArticleFailure(0, "")
        }
        if (response.isSuccess) response.body.orEmpty() else throw ArticleFailure(response.code, response.body.orEmpty())
    }

    private fun enc(s: String): String = URLEncoder.encode(s, "UTF-8").replace("+", "%20")

    /** JSON null と欠損キーを確実に null にする (JSONObject.optString は JSON null を文字列 "null" として返すため .ifEmpty{} では捕捉できない)。 */
    private fun JSONObject.strOrNull(key: String): String? =
        if (isNull(key)) null else optString(key).ifEmpty { null }

    // 読み取りは既定でセッションを付けない (iOS の APIClient と同じ)。Worker はセッション付きの GET を
    // エッジキャッシュに載せないので、付けるとサインイン中は公開の一覧も毎回 D1 まで読みに行く。
    // 利用者ごとの値を返す GET (お題の自分の票) だけ authorized = true で付ける。
    private fun get(path: String, authorized: Boolean = false): JSONObject? {
        return try {
            val response = http.request("GET", path, authorized = authorized)
            if (response.isSuccess && !response.body.isNullOrEmpty()) JSONObject(response.body) else null
        } catch (e: Exception) {
            Log.w(TAG, "GET $path failed: ${e.message}"); null
        }
    }

    private fun getArray(path: String, authorized: Boolean = false): JSONArray? {
        return try {
            val response = http.request("GET", path, authorized = authorized)
            if (response.isSuccess && !response.body.isNullOrEmpty()) JSONArray(response.body) else null
        } catch (e: Exception) {
            Log.w(TAG, "GET[] $path failed: ${e.message}"); null
        }
    }

    private fun send(method: String, path: String, body: JSONObject?): Boolean {
        return try {
            http.request(method, path, body).isSuccess
        } catch (e: Exception) {
            Log.w(TAG, "$method $path failed: ${e.message}"); false
        }
    }

    /** send と同じだがレスポンス body を JSON として返す (投票結果の票数反映に使う)。 */
    private fun sendJson(method: String, path: String, body: JSONObject?): JSONObject? {
        return try {
            val response = http.request(method, path, body)
            if (!response.isSuccess) Log.w(TAG, "$method $path -> HTTP ${response.code} body=${response.body}")
            if (response.isSuccess && !response.body.isNullOrEmpty()) JSONObject(response.body) else null
        } catch (e: Exception) {
            Log.w(TAG, "$method $path failed: ${e.message}"); null
        }
    }

    /** sendJson と同じだが、HTTP ステータスも一緒に返す (409 = 既存タグ・429 = レート制限などを
     *  呼び出し側で区別するため)。allowedExtra に含まれるステータスも成功扱いで body を読む。 */
    private fun sendJsonWithStatus(
        method: String, path: String, body: JSONObject?, allowedExtra: Set<Int> = emptySet()
    ): Pair<Int, JSONObject?> {
        return try {
            val response = http.request(method, path, body)
            val ok = response.isSuccess || response.code in allowedExtra
            if (!ok) Log.w(TAG, "$method $path -> HTTP ${response.code} body=${response.body}")
            response.code to (if (ok && !response.body.isNullOrEmpty()) JSONObject(response.body) else null)
        } catch (e: Exception) {
            Log.w(TAG, "$method $path failed: ${e.message}")
            -1 to null
        }
    }

    companion object {
        private const val TAG = "CommunityApi"

        /** タグ説明の履歴の 1 ページの件数 (サーバの既定と同じ)。満杯なら続きがあるかもしれない。 */
        const val TAG_HISTORY_PAGE_SIZE = 30
        private const val STATS_TTL_MS = 30 * 60 * 1000L
    }
}

/** お題の種類 (読み方はコアの `pollTargetFromWire`。知らない値は古い挙動のまま曲)。 */
fun pollTargetOrSong(wire: String): PollCardTarget = pollTargetFromWire(wire) ?: PollCardTarget.SONG
