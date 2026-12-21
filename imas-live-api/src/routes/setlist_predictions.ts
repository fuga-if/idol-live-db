// routes/setlist_predictions.ts — 予想セトリ / 出演者予想 / セトリいいね
//
// index.ts から切り出した 4 つめのルート群。show 単位のコミュニティ集計で、
// マスタ (CloudKit) には無いデータを D1 に持つ。
//
// 曲・アイドルの実在チェックはしない。song_id / idol_id は不透明キーとして扱い、
// メタは iOS 側のローカルカタログが解決する (CloudKit にあるが D1 に未同期の
// 新曲でも投票できるようにするため)。
//
// ⚠️ ルート本文は移動しただけで、SQL もレスポンス JSON のキーも
//    ステータスコードも Cache-Control も変えていない
//    (そのあと Q-10 で、一覧の first_voted_by の値を先頭 8 文字にした。キーは残す)。

import type { AuthUser } from "../auth";
import { maskUserRef } from "../masking";
import { checkRateLimit, VOTE_LIMIT } from "../rate_limit";
import { upsertUser } from "../users";
import * as v from "valibot";
import { errors, type RouteDoc } from "../route_doc";
import { validateOpaqueKey } from "../validation";
import { guarded, type Route } from "../routing";
import type { RouteContext } from "./context";
import { authUser, optionalUser, pathParam } from "./steps";
import { readJsonBody, requireActiveUser, requireOpaqueKey } from "./guards";
import { queuePoints } from "../points";

/** 出演者予想の 1 曲あたりの上限 (1 人が選べるアイドルの数)。 */
const PERFORMER_VOTE_LIMIT = 8;

// ---- 応答の形 (OpenAPI)。iOS: Models/SetlistPrediction.swift・PerformerPrediction.swift ----

const TAGS = ["予想セトリ"];
/** 予想した人 (uid) の先頭 8 文字。古い行は null。 */
const MaskedUser = v.nullable(v.string());
const SongVote = v.object({
  song_id: v.string(),
  vote_count: v.number(),
  already_voted: v.boolean(),
  /** この公演で自分が入れた票の数 (上限 VOTE_LIMIT)。 */
  my_vote_count: v.number(),
});
const PerformerVote = v.object({ idol_id: v.string(), vote_count: v.number(), already_voted: v.boolean() });
const LikeState = v.object({ song_id: v.string(), like_count: v.number(), liked: v.boolean() });
const voteLimit = { description: "この公演の票を使い切った (1 公演 3 票)", schema: errors.badRequest.schema };

const docs = {
  myPredictions: {
    summary: "自分が投票した予想の一覧",
    description: "新しい順。limit を付けるとページ単位 (上限 100)。付けなければ新しい 200 件。",
    tags: TAGS,
    query: {
      limit: { description: "1 ページの件数 (1〜100)", schema: v.string() },
      before: { description: "続きの位置。直前のページ末尾の voted_at|show_id|song_id", schema: v.string() },
    },
    responses: {
      200: {
        description: "予想の一覧",
        schema: v.array(
          v.object({ show_id: v.string(), song_id: v.string(), vote_count: v.number(), voted_at: v.string() })
        ),
      },
      401: errors.unauthorized,
    },
  },
  myPredictionsCount: {
    summary: "自分の予想の票数",
    tags: TAGS,
    responses: { 200: { description: "票数", schema: v.object({ count: v.number() }) }, 401: errors.unauthorized },
  },
  predictions: {
    summary: "公演の予想の一覧",
    description: "票の多い順。曲名・ジャケットは返さない (song_id から端末のカタログで引く)。",
    tags: TAGS,
    responses: {
      200: {
        description: "予想の一覧",
        schema: v.array(
          v.object({
            show_id: v.string(),
            song_id: v.string(),
            vote_count: v.number(),
            first_voted_by: MaskedUser,
            first_voted_at: v.string(),
            has_user_voted: v.boolean(),
          })
        ),
      },
      400: errors.badRequest,
    },
  },
  postPrediction: {
    summary: "公演の予想に投票する",
    description: "投票済みの曲なら票を増やさず 200 (already_voted: true)。",
    tags: TAGS,
    body: v.object({ song_id: v.string() }),
    responses: {
      200: { description: "投票済みだった", schema: SongVote },
      201: { description: "投票した", schema: SongVote },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: errors.banned,
      409: voteLimit,
      429: errors.rateLimited,
    },
  },
  deletePrediction: {
    summary: "公演の予想の投票を取り消す",
    tags: TAGS,
    responses: {
      200: {
        description: "取り消した (投票していなければ not_voted: true)",
        schema: v.object({ song_id: v.string(), vote_count: v.number(), not_voted: v.optional(v.literal(true)) }),
      },
      400: errors.badRequest,
      401: errors.unauthorized,
    },
  },
  performers: {
    summary: "曲の出演者予想の一覧",
    tags: TAGS,
    responses: {
      200: {
        description: "出演者予想の一覧 (票の多い順)",
        schema: v.array(
          v.object({
            show_id: v.string(),
            song_id: v.string(),
            idol_id: v.string(),
            vote_count: v.number(),
            first_voted_by: MaskedUser,
            first_voted_at: v.nullable(v.string()),
            has_user_voted: v.boolean(),
          })
        ),
      },
      400: errors.badRequest,
    },
  },
  postPerformer: {
    summary: "曲の出演者予想に投票する",
    description: "1 曲に 8 人まで。投票済みなら票を増やさず 200 (already_voted: true)。",
    tags: TAGS,
    body: v.object({ idol_id: v.string() }),
    responses: {
      200: { description: "投票済みだった", schema: PerformerVote },
      201: { description: "投票した", schema: PerformerVote },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: errors.banned,
      422: { description: "この曲に 8 人入れた", schema: errors.badRequest.schema },
      429: errors.rateLimited,
    },
  },
  deletePerformer: {
    summary: "曲の出演者予想の投票を取り消す",
    tags: TAGS,
    responses: {
      200: {
        description: "取り消した (投票していなければ not_voted: true)",
        schema: v.object({ idol_id: v.string(), vote_count: v.number(), not_voted: v.optional(v.literal(true)) }),
      },
      400: errors.badRequest,
      401: errors.unauthorized,
    },
  },
  likes: {
    summary: "公演の曲の「良かった」の数と自分の状態",
    tags: TAGS,
    responses: {
      200: {
        description: "曲ごとの数",
        schema: v.array(v.object({ song_id: v.string(), like_count: v.number(), has_user_liked: v.boolean() })),
      },
      400: errors.badRequest,
    },
  },
  postLike: {
    summary: "曲に「良かった」を付ける (何度呼んでも 1 つ)",
    tags: TAGS,
    responses: {
      200: { description: "付けた", schema: LikeState },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: errors.banned,
    },
  },
  deleteLike: {
    summary: "曲の「良かった」を外す",
    tags: TAGS,
    responses: { 200: { description: "外した", schema: LikeState }, 400: errors.badRequest, 401: errors.unauthorized },
  },
} satisfies Record<string, RouteDoc>;

/**
 * /me/predictions, /shows/:showId/predictions,
 * /shows/:showId/songs/:songId/performers, /shows/:showId/likes,
 * /shows/:showId/songs/:songId/like。
 */
export const setlistPredictionsRoutes: readonly Route[] = [
  { method: "GET", path: "/me/predictions", handler: guarded(authUser)(getMyPredictions), doc: docs.myPredictions },
  { method: "GET", path: "/me/predictions/count", handler: guarded(authUser)(getMyPredictionsCount), doc: docs.myPredictionsCount },
  { method: "GET", path: "/shows/:showId/predictions", handler: guarded(pathParam("showId", "show_id"), optionalUser)(getPredictions), doc: docs.predictions },
  { method: "POST", path: "/shows/:showId/predictions", handler: guarded(pathParam("showId", "show_id"), authUser)(postPrediction), doc: docs.postPrediction },
  { method: "DELETE", path: "/shows/:showId/predictions/:songId", handler: guarded(pathParam("showId", "show_id"), pathParam("songId", "song_id"), authUser)(deletePrediction), doc: docs.deletePrediction },
  { method: "GET", path: "/shows/:showId/songs/:songId/performers", handler: guarded(pathParam("showId", "show_id"), pathParam("songId", "song_id"), optionalUser)(getPerformers), doc: docs.performers },
  { method: "POST", path: "/shows/:showId/songs/:songId/performers", handler: guarded(pathParam("showId", "show_id"), pathParam("songId", "song_id"), authUser)(postPerformer), doc: docs.postPerformer },
  { method: "DELETE", path: "/shows/:showId/songs/:songId/performers/:idolId", handler: guarded(pathParam("showId", "show_id"), pathParam("songId", "song_id"), pathParam("idolId", "idol_id"), authUser)(deletePerformer), doc: docs.deletePerformer },
  { method: "GET", path: "/shows/:showId/likes", handler: guarded(pathParam("showId", "show_id"), optionalUser)(getLikes), doc: docs.likes },
  { method: "POST", path: "/shows/:showId/songs/:songId/like", handler: guarded(pathParam("showId", "show_id"), pathParam("songId", "song_id"), authUser)(postLike), doc: docs.postLike },
  { method: "DELETE", path: "/shows/:showId/songs/:songId/like", handler: guarded(pathParam("showId", "show_id"), pathParam("songId", "song_id"), authUser)(deleteLike), doc: docs.deleteLike },
];

// ================================================================
// 予想セトリ API
// ================================================================
// ----------------------------------------------------------------
// GET /me/predictions — 自分が投票した予想一覧 (auth必須)
// ----------------------------------------------------------------
// 曲メタ・公演メタは返さず show_id/song_id のみ。iOS が local カタログで解決する
// (D1 songs ミラー非依存)。
async function getMyPredictions(ctx: RouteContext, { user }: { user: AuthUser }): Promise<Response | null> {
  const { env, url, json } = ctx;
  // limit を付けた呼び出しはページ単位 (上限 100)。続きは before=<voted_at>|<show_id>|<song_id>
  // (直前ページ末尾の行の値)。limit なしの旧アプリは今までどおり新しい 200 件。応答は配列のまま。
  const limitParam = url.searchParams.get("limit");
  const limit = limitParam ? Math.min(Math.max(Number(limitParam) || 50, 1), 100) : 200;
  const parts = url.searchParams.get("before")?.split("|");
  const before = parts?.length === 3 ? parts : null;
  const { results } = await env.DB.prepare(`
    SELECT spv.show_id, spv.song_id, sp.vote_count, spv.voted_at
    FROM setlist_prediction_votes spv
    LEFT JOIN setlist_predictions sp
      ON sp.show_id = spv.show_id AND sp.song_id = spv.song_id
    WHERE spv.user_id = ?
      ${before ? "AND (spv.voted_at, spv.show_id, spv.song_id) < (?, ?, ?)" : ""}
    ORDER BY spv.voted_at DESC, spv.show_id DESC, spv.song_id DESC
    LIMIT ?
  `).bind(user.uid, ...(before ?? []), limit).all();
  return json(results.map((r: any) => ({ ...r, vote_count: r.vote_count ?? 1 })));
}

// ----------------------------------------------------------------
// GET /me/predictions/count — 自分の予想の票数 (プロデュース画面の数字用。一覧は読まない)
// ----------------------------------------------------------------
async function getMyPredictionsCount(ctx: RouteContext, { user }: { user: AuthUser }): Promise<Response | null> {
  const { env, json } = ctx;
  const r = await env.DB.prepare(
    "SELECT COUNT(*) AS count FROM setlist_prediction_votes WHERE user_id = ?"
  ).bind(user.uid).first<{ count: number }>();
  return json({ count: r?.count ?? 0 });
}

// ----------------------------------------------------------------
// GET /shows/:showId/predictions — 予想一覧 (auth optional)
// ----------------------------------------------------------------
// 公演単位の予想に統一 (旧 event-level 予想は 2026-05-28 クリーンスタートで全削除)
async function getPredictions(ctx: RouteContext, { showId, user: authUser }: { showId: string; user: AuthUser | null }): Promise<Response | null> {
  const { env, json } = ctx;
  const uid = authUser?.uid ?? "";

  // 曲メタデータ (title/artwork 等) は返さない。song_id はカタログ非依存の不透明キーとして扱い、
  // 曲名・ジャケ写は iOS が local カタログ (CloudKit が正) から解決する。
  // D1 に songs ミラーを持たせて JOIN すると、新曲追加のたびにズレて取りこぼすため。
  const { results } = await env.DB.prepare(`
    SELECT
      sp.show_id,
      sp.song_id,
      sp.vote_count,
      sp.first_voted_by,
      sp.first_voted_at,
      CASE WHEN spv.user_id IS NOT NULL THEN 1 ELSE 0 END as has_user_voted
    FROM setlist_predictions sp
    LEFT JOIN setlist_prediction_votes spv
      ON spv.show_id = sp.show_id
      AND spv.song_id = sp.song_id
      AND spv.user_id = ?
    WHERE sp.show_id = ?
    ORDER BY sp.vote_count DESC, sp.first_voted_at ASC
  `)
    .bind(uid, showId)
    .all();

  return json(
    results.map((r: any) => ({
      ...r,
      // 最初に入れた人 (uid) は先頭 8 文字だけ返す (タグの履歴の edited_by と同じ)。
      first_voted_by: maskUserRef(r.first_voted_by),
      has_user_voted: r.has_user_voted === 1,
    }))
  );
}

// ----------------------------------------------------------------
// POST /shows/:showId/predictions — 投票 (auth必須)
// ----------------------------------------------------------------
async function postPrediction(ctx: RouteContext, { showId, user }: { showId: string; user: AuthUser }): Promise<Response | null> {
  const { env, json, error, rateLimitResponse } = ctx;
  const [inactive, rl] = await Promise.all([
    requireActiveUser(ctx, user),
    checkRateLimit(env.DB, user.uid, "prediction"),
  ]);
  if (inactive) return inactive;
  if (!rl.allowed) return rateLimitResponse(rl.used, rl.limit, rl.reset_at);

  await upsertUser(env, user.uid);

  const body = await readJsonBody(ctx);
  if (body instanceof Response) return body;
  const song_id = requireOpaqueKey(ctx, body.song_id, "song_id");
  if (song_id instanceof Response) return song_id;

  // 曲存在チェックは行わない。song_id は不透明キーとして保存し、曲メタは iOS local が解決する。
  // (D1 songs ミラーで検証すると、CloudKit にあるが D1 に未同期の新曲が 404 になる)

  // 「この曲に投票済みか」と「この公演で何票使ったか」は同じ行集合から判るので、
  // D1 は 1 クエリで済ませる (投票 POST ごとのクエリ数を増やさない)。
  const { results: myVotes } = await env.DB.prepare(
    "SELECT song_id FROM setlist_prediction_votes WHERE show_id = ? AND user_id = ?"
  )
    .bind(showId, user.uid)
    .all<{ song_id: string }>();
  const myVoteCount = myVotes.length;
  const existingVote = myVotes.some((v) => v.song_id === song_id);

  if (existingVote) {
    const current = await env.DB.prepare(
      "SELECT vote_count FROM setlist_predictions WHERE show_id = ? AND song_id = ?"
    )
      .bind(showId, song_id)
      .first<{ vote_count: number }>();
    return json({
      song_id,
      vote_count: current?.vote_count ?? 1,
      already_voted: true,
      my_vote_count: myVoteCount,
    });
  }

  // 1公演あたり 1人 3票まで (poll_votes と同じ上限)。
  // 上限導入前に3票超で投票済みのユーザーは、取り消して3以下に戻すまで新規投票のみ弾かれる。
  if (myVoteCount >= VOTE_LIMIT) {
    return error("vote limit", 409);
  }

  // votes INSERT + 集計の原子 upsert を batch で実行 (出演者予想と同じ形)。
  // 読んでから書く形だと、同時に入れた票が片方消える (同じ数を読んで同じ +1 を書く)。
  // 最初の 2 票が同時に来ると両方が INSERT に回り、後の方が主キーで落ちて票だけ残る。
  // batch は 1 トランザクションなので、票と集計は一緒に入るか一緒に入らないかのどちらか。
  // 上の上限の判定は読んだ時点の数なので、同じ人の別の曲への票が同時に来ると両方とも通る。
  // そこで INSERT の中でも数え直し、上限に達していれば票を入れない。集計は票が入ったとき
  // (changes() > 0) だけ動かすので、そのときは RETURNING が空になり 409 を返す
  // (quint/setlist_predictions.qnt の voteLimit)。
  const insertVote = env.DB.prepare(
    `INSERT INTO setlist_prediction_votes (show_id, song_id, user_id, voted_at)
     SELECT ?, ?, ?, datetime('now')
     WHERE (SELECT COUNT(*) FROM setlist_prediction_votes WHERE show_id = ? AND user_id = ?) < ?`
  ).bind(showId, song_id, user.uid, showId, user.uid, VOTE_LIMIT);
  const upsertCount = env.DB.prepare(
    `INSERT INTO setlist_predictions (show_id, song_id, vote_count, first_voted_by, first_voted_at)
     SELECT ?, ?, 1, ?, datetime('now') WHERE changes() > 0
     ON CONFLICT(show_id, song_id) DO UPDATE SET vote_count = vote_count + 1
     RETURNING vote_count`
  ).bind(showId, song_id, user.uid);
  const [, countResult] = await env.DB.batch<{ vote_count: number }>([
    insertVote,
    upsertCount,
  ]);
  if (countResult.results.length === 0) return error("vote limit", 409);
  const voteCount = countResult.results[0].vote_count;
  await queuePoints(ctx, user.uid, "prediction", showId);

  return json(
    { song_id, vote_count: voteCount, already_voted: false, my_vote_count: myVoteCount + 1 },
    201
  );
}

// ----------------------------------------------------------------
// DELETE /shows/:showId/predictions/:songId — 投票取消 (auth必須)
// ----------------------------------------------------------------
async function deletePrediction(ctx: RouteContext, { showId, songId, user }: { showId: string; songId: string; user: AuthUser }): Promise<Response | null> {
  const { env, json } = ctx;
  const vote = await env.DB.prepare(
    "SELECT 1 FROM setlist_prediction_votes WHERE show_id = ? AND song_id = ? AND user_id = ?"
  )
    .bind(showId, songId, user.uid)
    .first();

  if (!vote) {
    return json({ song_id: songId, vote_count: 0, not_voted: true });
  }

  // votes DELETE + 集計の原子デクリメント (MAX で負値防止) を batch で実行 (出演者予想と同じ形)。
  // 集計は票が実際に消えたとき (直前の DELETE の changes() > 0) だけ減らす。同じ票の取り消しが
  // 同時に 2 回来ると、どちらも上の SELECT で票を見つけてここへ来るが、票を消せるのは片方だけ。
  // 条件が無いと両方が減らし、ほかの人の票が数から消える (quint/setlist_predictions.qnt の反例)。
  // 減らさなかった側は RETURNING が空なので 0 を返す (下の掃除は vote_count <= 0 で確かめ直すので消さない)。
  const deleteVote = env.DB.prepare(
    "DELETE FROM setlist_prediction_votes WHERE show_id = ? AND song_id = ? AND user_id = ?"
  ).bind(showId, songId, user.uid);
  const decrementCount = env.DB.prepare(
    `UPDATE setlist_predictions SET vote_count = MAX(0, vote_count - 1)
     WHERE show_id = ? AND song_id = ? AND changes() > 0
     RETURNING vote_count`
  ).bind(showId, songId);
  const [, countResult] = await env.DB.batch<{ vote_count: number }>([
    deleteVote,
    decrementCount,
  ]);
  const newCount = countResult.results[0]?.vote_count ?? 0;

  // 0 になったら集計行を消す。間に別の人の票が入っていたら消さない (vote_count <= 0 で確かめ直す)。
  if (newCount <= 0) {
    await env.DB.prepare(
      "DELETE FROM setlist_predictions WHERE show_id = ? AND song_id = ? AND vote_count <= 0"
    )
      .bind(showId, songId)
      .run();
  }

  return json({ song_id: songId, vote_count: Math.max(0, newCount) });
}

// ----------------------------------------------------------------
// GET /shows/:showId/songs/:songId/performers — 出演者予想一覧 (auth optional)
// ----------------------------------------------------------------
// idol_id は不透明キー。名前/色の解決は iOS ローカル DB が担う (D1 join なし)。
// has_user_voted を含む user 固有データなので Cache-Control は付けない。
async function getPerformers(ctx: RouteContext, { showId, songId, user: authUser }: { showId: string; songId: string; user: AuthUser | null }): Promise<Response | null> {
  const { env, json } = ctx;
  const uid = authUser?.uid ?? "";

  const { results } = await env.DB.prepare(`
    SELECT
      spp.show_id,
      spp.song_id,
      spp.idol_id,
      spp.vote_count,
      spp.first_voted_by,
      spp.first_voted_at,
      CASE WHEN sppv.user_id IS NOT NULL THEN 1 ELSE 0 END as has_user_voted
    FROM setlist_performer_predictions spp
    LEFT JOIN setlist_performer_prediction_votes sppv
      ON sppv.show_id = spp.show_id
      AND sppv.song_id = spp.song_id
      AND sppv.idol_id = spp.idol_id
      AND sppv.user_id = ?
    WHERE spp.show_id = ? AND spp.song_id = ?
    ORDER BY spp.vote_count DESC, spp.first_voted_at ASC
  `)
    .bind(uid, showId, songId)
    .all();

  return json(
    results.map((r: any) => ({
      ...r,
      // 最初に入れた人 (uid) は先頭 8 文字だけ返す (タグの履歴の edited_by と同じ)。
      first_voted_by: maskUserRef(r.first_voted_by),
      has_user_voted: r.has_user_voted === 1,
    }))
  );
}

// ----------------------------------------------------------------
// POST /shows/:showId/songs/:songId/performers — 出演者予想投票 (auth必須)
// ----------------------------------------------------------------
// 1曲あたり同一 user の投票上限は 8 人 (ユニット曲・全体曲対応のため複数選択許可)。
async function postPerformer(ctx: RouteContext, { showId, songId, user }: { showId: string; songId: string; user: AuthUser }): Promise<Response | null> {
  const { env, json, error, rateLimitResponse } = ctx;
  const inactive = await requireActiveUser(ctx, user);
  if (inactive) return inactive;

  const body = await readJsonBody(ctx);
  if (body instanceof Response) return body;
  const idol_id = requireOpaqueKey(ctx, body.idol_id, "idol_id");
  if (idol_id instanceof Response) return idol_id;

  // idol_id は不透明キーとして保存 — 実在検証は行わない (既存 setlist 予想と同方針)。

  // 冪等チェック: 既に投票済みなら集計を増やさず・レートも消費せず即返す。
  const existingVote = await env.DB.prepare(
    "SELECT 1 FROM setlist_performer_prediction_votes WHERE show_id = ? AND song_id = ? AND idol_id = ? AND user_id = ?"
  )
    .bind(showId, songId, idol_id, user.uid)
    .first();

  if (existingVote) {
    const current = await env.DB.prepare(
      "SELECT vote_count FROM setlist_performer_predictions WHERE show_id = ? AND song_id = ? AND idol_id = ?"
    )
      .bind(showId, songId, idol_id)
      .first<{ vote_count: number }>();
    return json({ idol_id, vote_count: current?.vote_count ?? 1, already_voted: true });
  }

  // 新規投票のときだけレートを消費する。
  const rl = await checkRateLimit(env.DB, user.uid, "performer_prediction");
  if (!rl.allowed) return rateLimitResponse(rl.used, rl.limit, rl.reset_at);

  await upsertUser(env, user.uid);

  // 1曲あたりの投票数上限チェック (8人まで)
  const userVoteCount = await env.DB.prepare(
    "SELECT COUNT(*) as cnt FROM setlist_performer_prediction_votes WHERE show_id = ? AND song_id = ? AND user_id = ?"
  )
    .bind(showId, songId, user.uid)
    .first<{ cnt: number }>();

  if ((userVoteCount?.cnt ?? 0) >= PERFORMER_VOTE_LIMIT) {
    return error("Too many votes: max 8 performers per song", 422);
  }

  // votes INSERT + 集計の原子 upsert を batch で実行。
  // first_voted_by/at は INSERT 時のみ入り、ON CONFLICT 側では触らない (最初の投票者を保持)。
  // 予想セトリと同じく、INSERT の中でも 8 人の上限を数え直す (同じ人の同時の投票ですり抜けない)。
  // 票が入らなければ集計も動かず (changes() > 0)、RETURNING が空なので 422 を返す。
  const insertVote = env.DB.prepare(
    `INSERT INTO setlist_performer_prediction_votes (show_id, song_id, idol_id, user_id, voted_at)
     SELECT ?, ?, ?, ?, datetime('now')
     WHERE (SELECT COUNT(*) FROM setlist_performer_prediction_votes WHERE show_id = ? AND song_id = ? AND user_id = ?) < ?`
  ).bind(showId, songId, idol_id, user.uid, showId, songId, user.uid, PERFORMER_VOTE_LIMIT);
  const upsertCount = env.DB.prepare(
    `INSERT INTO setlist_performer_predictions (show_id, song_id, idol_id, vote_count, first_voted_by, first_voted_at)
     SELECT ?, ?, ?, 1, ?, datetime('now') WHERE changes() > 0
     ON CONFLICT(show_id, song_id, idol_id) DO UPDATE SET vote_count = vote_count + 1
     RETURNING vote_count`
  ).bind(showId, songId, idol_id, user.uid);
  const [, countResult] = await env.DB.batch<{ vote_count: number }>([
    insertVote,
    upsertCount,
  ]);
  if (countResult.results.length === 0) return error("Too many votes: max 8 performers per song", 422);
  const voteCount = countResult.results[0].vote_count;

  return json({ idol_id, vote_count: voteCount, already_voted: false }, 201);
}

// ----------------------------------------------------------------
// DELETE /shows/:showId/songs/:songId/performers/:idolId — 出演者予想取消 (auth必須)
// ----------------------------------------------------------------
async function deletePerformer(ctx: RouteContext, { showId, songId, idolId, user }: { showId: string; songId: string; idolId: string; user: AuthUser }): Promise<Response | null> {
  const { env, json } = ctx;
  const vote = await env.DB.prepare(
    "SELECT 1 FROM setlist_performer_prediction_votes WHERE show_id = ? AND song_id = ? AND idol_id = ? AND user_id = ?"
  )
    .bind(showId, songId, idolId, user.uid)
    .first();

  if (!vote) {
    return json({ idol_id: idolId, vote_count: 0, not_voted: true });
  }

  // votes DELETE + 集計の原子デクリメント (MAX で負値防止) を batch で実行。
  // 予想セトリと同じく、票が実際に消えたとき (changes() > 0) だけ減らす (同じ票の同時の取り消しで二重に減らさない)。
  const deleteVote = env.DB.prepare(
    "DELETE FROM setlist_performer_prediction_votes WHERE show_id = ? AND song_id = ? AND idol_id = ? AND user_id = ?"
  ).bind(showId, songId, idolId, user.uid);
  const decrementCount = env.DB.prepare(
    `UPDATE setlist_performer_predictions SET vote_count = MAX(0, vote_count - 1)
     WHERE show_id = ? AND song_id = ? AND idol_id = ? AND changes() > 0
     RETURNING vote_count`
  ).bind(showId, songId, idolId);
  const [, countResult] = await env.DB.batch<{ vote_count: number }>([
    deleteVote,
    decrementCount,
  ]);
  const newCount = countResult.results[0]?.vote_count ?? 0;

  // 0 になったら集計行を削除 (既存挙動を維持)。
  if (newCount <= 0) {
    await env.DB.prepare(
      "DELETE FROM setlist_performer_predictions WHERE show_id = ? AND song_id = ? AND idol_id = ? AND vote_count <= 0"
    )
      .bind(showId, songId, idolId)
      .run();
  }

  return json({ idol_id: idolId, vote_count: newCount });
}

// ----------------------------------------------------------------
// GET /shows/:showId/likes — セトリ post-vote 集計 + 自分の like 状態
// ----------------------------------------------------------------
// ライブ後にユーザが「この曲良かった」と複数選択する star toggle 用。
// 集計は count(*) で都度算出 (低トラフィック前提)。
async function getLikes(ctx: RouteContext, { showId, user: authUser }: { showId: string; user: AuthUser | null }): Promise<Response | null> {
  const { env, json } = ctx;
  const uid = authUser?.uid ?? "";

  const { results } = await env.DB.prepare(`
    SELECT
      l.song_id,
      COUNT(*) AS like_count,
      MAX(CASE WHEN l.user_id = ? THEN 1 ELSE 0 END) AS has_user_liked
    FROM setlist_song_likes l
    WHERE l.show_id = ?
    GROUP BY l.song_id
  `)
    .bind(uid, showId)
    .all();

  return json(
    results.map((r: any) => ({
      song_id: r.song_id,
      like_count: r.like_count,
      has_user_liked: r.has_user_liked === 1,
    }))
  );
}

// ----------------------------------------------------------------
// POST /shows/:showId/songs/:songId/like — like 登録 (auth必須、 idempotent)
// ----------------------------------------------------------------
async function postLike(ctx: RouteContext, { showId, songId, user }: { showId: string; songId: string; user: AuthUser }): Promise<Response | null> {
  const { env, json, error } = ctx;
  const likeSongIdErr = validateOpaqueKey(songId, "song_id");
  if (likeSongIdErr) return error(likeSongIdErr);

  const inactive = await requireActiveUser(ctx, user);
  if (inactive) return inactive;

  await upsertUser(env, user.uid);

  await env.DB.prepare(
    `INSERT OR IGNORE INTO setlist_song_likes (show_id, song_id, user_id, liked_at)
     VALUES (?, ?, ?, datetime('now'))`
  )
    .bind(showId, songId, user.uid)
    .run();

  const count = await env.DB.prepare(
    "SELECT COUNT(*) AS c FROM setlist_song_likes WHERE show_id = ? AND song_id = ?"
  )
    .bind(showId, songId)
    .first<{ c: number }>();

  return json({ song_id: songId, like_count: count?.c ?? 1, liked: true });
}

// ----------------------------------------------------------------
// DELETE /shows/:showId/songs/:songId/like — like 解除
// ----------------------------------------------------------------
async function deleteLike(ctx: RouteContext, { showId, songId, user }: { showId: string; songId: string; user: AuthUser }): Promise<Response | null> {
  const { env, json } = ctx;
  await env.DB.prepare(
    "DELETE FROM setlist_song_likes WHERE show_id = ? AND song_id = ? AND user_id = ?"
  )
    .bind(showId, songId, user.uid)
    .run();

  const count = await env.DB.prepare(
    "SELECT COUNT(*) AS c FROM setlist_song_likes WHERE show_id = ? AND song_id = ?"
  )
    .bind(showId, songId)
    .first<{ c: number }>();

  return json({ song_id: songId, like_count: count?.c ?? 0, liked: false });
}
