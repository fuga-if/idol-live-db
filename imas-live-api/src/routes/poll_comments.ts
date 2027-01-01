// routes/poll_comments.ts — お題のコメント (公開コメント)。
//
// 対立煽りが起きにくい形にしてある (docs/POLL-COMMENTS.md)。
//   - 返信・宛先・DM は無い。人に向けて書く場所を作らない (電気通信事業の届出が要らない形でもある)。
//   - 書けるのはそのお題に投票した人だけ。中身は自分の投票先についてで、投票先の札が付く。
//   - 1 お題に 1 人 1 件 (書き直し・取り下げは自由)。140 字。評価は ♥ だけ。
//   - 禁止語は送る前に止める (どの語かを返す)。注意語は本人にだけ見える pending にして運営へ知らせる。
//   - Bad (通報と同じもの。理由 'bad') − ♥ が 3 ＋ ⌊投票した人数 ÷ 20⌋ 以上で自動で隠す
//     (2026-12-22 fuga「お題と同じ感じで非表示する」。お題のほうは 2026-12-25 に人数との比に変わったが、
//     コメントには ♥ がよく付くので差で数えたまま)。理由つきの通報も Bad と同じに数える。運営が戻すか消す。
//   - 作ったばかりのアカウント (24 時間) は書けない。30 秒に 1 回・1 日 20 回まで。締切から 30 日で書けなくなる。
//   - 順位を伏せるお題は、締切まで他の人のコメントの投票先を出さない。
//
//   GET    /polls/:id/comments?sort=popular|latest&offset=&limit=&entityId=  一覧 (公開キャッシュ 60 秒)。entityId で投票先を絞る
//   GET    /polls/:id/comments/top                               投票先ごとの ♥ の多い数件と件数 (ランキングの行の下に置く)
//   GET    /polls/:id/comments/me                                自分のコメント (確認中も) と ♥・通報・Bad した id
//   PUT    /polls/:id/comment { entityId, body }                 書く・書き直す
//   DELETE /polls/:id/comment                                    取り下げる
//   PUT|DELETE /poll-comments/:cid/like                          ♥
//   POST   /poll-comments/:cid/report { reason, detail? }        通報。アプリの Bad ボタンは reason: "bad"
//   DELETE /poll-comments/:cid/report                           自分の Bad を取り消す
//   PUT    /admin/poll-comments/:cid { status }                  運営が通す・隠す・消す

import { communityDocs } from "./community_doc";
import { getAuthUser } from "../auth";
import { postChannelMessage } from "../discord";
import { checkWords } from "../ng_words";
import { checkRateLimit, type RateLimitAction } from "../rate_limit";
import { sqliteTimestampToEpochSeconds } from "../time";
import { checkIsAdmin, upsertUser } from "../users";
import { parsePositiveInt } from "../validation";
import { internalReads } from "./app_attest";
import type { Route } from "../routing";
import type { RouteContext } from "./context";
import { decodePathParam, readJsonBody, requireActiveUser } from "./guards";
import { ensurePublicId, newId } from "./notes";
import { queuePoints } from "../points";

export const MAX_COMMENT_CHARS = 140;
export const MAX_COMMENT_LINES = 4;
/** 自動で隠すのに要る「Bad − ♥」の最低の差。 */
export const COMMENT_AUTO_HIDE_REPORTS = 3;
/** 投票した人数に応じて、隠すのに要る「Bad − ♥」の差を増やす (20 人ごとに 1)。 */
export function commentAutoHideMargin(voters: number): number {
  return COMMENT_AUTO_HIDE_REPORTS + Math.floor(voters / 20);
}
/** Bad ボタンの通報の理由 (理由は聞かない)。 */
export const COMMENT_BAD_REASON = "bad";
/** アカウントを作ってから書けるまでの時間 (秒)。 */
export const NEW_ACCOUNT_WAIT_SECONDS = 24 * 60 * 60;
/** 続けて書くときの間 (秒)。 */
export const COMMENT_COOLDOWN_SECONDS = 30;
/** 締切からこの日数を過ぎたら新しく書けない (読むのはそのまま)。 */
export const COMMENT_WINDOW_DAYS_AFTER_CLOSE = 30;
export const COMMENT_REPORT_REASONS = ["rivalry", "abuse", "spoiler", "spam", "other", COMMENT_BAD_REASON] as const;

const PUBLIC_CACHE = { "Cache-Control": "public, max-age=60" };
const PRIVATE = { "Cache-Control": "private, no-store" };
const DEFAULT_LIMIT = 20;
const MAX_LIMIT = 50;
/**
 * 投票先ごとに返す件数。アプリが出すのは 1 件だが、上の 1 件を自分の画面で非表示にしている・
 * 通報したときに次の 1 件を出せるよう、少し多めに返す。
 */
export const TOP_PER_ENTITY = 3;

/**
 * 字数は書記素 (見た目の 1 文字) で数える。アプリ (imas-core の poll_comment_draft) と同じ数え方。
 * 絵文字の組み合わせ (👨‍👩‍👧 など) を 1 字にする。
 */
const graphemes = new Intl.Segmenter("ja", { granularity: "grapheme" });
const chars = (s: string) => [...graphemes.segment(s)].length;

type PollRow = { id: string; title: string; status: string; ends_at: number; hide_interim: number };

type CommentRow = {
  id: string;
  poll_id: string;
  author_id: string;
  entity_id: string;
  body: string;
  status: string;
  like_count: number;
  created_at: string;
  updated_at: string;
  author_name: string | null;
  author_public_id: string | null;
};

const COLUMNS = `c.id, c.poll_id, c.author_id, c.entity_id, c.body, c.status, c.like_count, c.created_at, c.updated_at,
  u.display_name AS author_name, u.public_id AS author_public_id`;
const FROM = "FROM poll_comments c LEFT JOIN users u ON u.id = c.author_id";

/**
 * 応答の 1 件。書き手は公開 id で指す (uid は出さない)。
 * hidden は本文を返すが、アプリは「隠しています」で畳み、押したときだけ開く。
 * entityId が null = 順位を伏せるお題の開催中 (投票先を伏せる)。
 */
function present(row: CommentRow, hideEntity: boolean, hideHiddenBody = false) {
  return {
    id: row.id,
    // Web (WebReader) には通報で隠した本文を渡さない (HTML に出て検索に載るため)。
    body: hideHiddenBody && row.status === "hidden" ? "" : row.body,
    entityId: hideEntity ? null : row.entity_id,
    author: { name: row.author_name ?? "名無しのP", publicId: row.author_public_id },
    likeCount: row.like_count,
    status: row.status,
    createdAt: sqliteTimestampToEpochSeconds(row.created_at),
    edited: row.updated_at !== row.created_at,
  };
}

async function readPoll(ctx: RouteContext, pollId: string): Promise<PollRow | null> {
  return ctx.env.DB.prepare(
    `SELECT id, title, status, CAST(strftime('%s', ends_at) AS INTEGER) AS ends_at, hide_interim FROM polls WHERE id = ?`
  )
    .bind(pollId)
    .first<PollRow>();
}

const isOpen = (poll: PollRow) => poll.status === "active" && poll.ends_at * 1000 > Date.now();

async function readComment(ctx: RouteContext, id: string): Promise<CommentRow | null> {
  return ctx.env.DB.prepare(`SELECT ${COLUMNS} ${FROM} WHERE c.id = ?`).bind(id).first<CommentRow>();
}

/** ログイン・BAN・日次枠。通すなら uid。 */
async function requireUser(ctx: RouteContext, action: RateLimitAction): Promise<string | Response> {
  const user = await getAuthUser(ctx.request, ctx.env);
  if (!user) return ctx.error("Unauthorized", 401);
  const [inactive, rl] = await Promise.all([requireActiveUser(ctx, user), checkRateLimit(ctx.env.DB, user.uid, action)]);
  if (inactive) return inactive;
  if (!rl.allowed) return ctx.rateLimitResponse(rl.used, rl.limit, rl.reset_at);
  await upsertUser(ctx.env, user.uid);
  return user.uid;
}

/** 断る理由をアプリが出し分けられるように code を付ける。 */
function refuse(ctx: RouteContext, status: number, code: string, message: string, extra: Record<string, unknown> = {}) {
  return ctx.json({ error: message, code, ...extra }, status, PRIVATE);
}

function notifyMods(ctx: RouteContext, text: string) {
  const ch = ctx.env.DISCORD_MOD_CHANNEL_ID;
  if (!ch || !ctx.env.DISCORD_BOT_TOKEN) return;
  ctx.waitUntil?.(postChannelMessage(ctx.env, ch, { content: text, allowed_mentions: { parse: [] } }).catch(() => false));
}

/** 一覧のエッジキャッシュを捨てる (この PoP の分だけ。他は max-age で切れる)。 */
function purge(ctx: RouteContext, pollId: string) {
  const base = `/polls/${encodeURIComponent(pollId)}/comments`;
  for (const p of [base, `${base}?sort=popular`, `${base}?sort=latest`, `${base}/top`]) {
    ctx.waitUntil?.(caches.default.delete(new Request(new URL(p, ctx.url).toString(), { method: "GET" })));
  }
}

/** 本文を整える。断るなら理由。 */
export function cleanBody(raw: unknown): string | { code: string; message: string } {
  if (typeof raw !== "string") return { code: "empty", message: "body is required" };
  if (/[\u0000-\u0009\u000b-\u001f\u007f]/.test(raw)) return { code: "invalid", message: "body has control characters" };
  const lines = raw
    .replace(/\r\n?/g, "\n")
    .split("\n")
    .map((l) => l.replace(/[ \t　]+/g, " ").trim());
  // 空行の連続は 1 つに、頭と尻の空行は落とす。
  const kept: string[] = [];
  for (const l of lines) if (l !== "" || (kept.length > 0 && kept[kept.length - 1] !== "")) kept.push(l);
  while (kept.length > 0 && kept[kept.length - 1] === "") kept.pop();
  const body = kept.join("\n");
  if (!body) return { code: "empty", message: "body is required" };
  if (chars(body) > MAX_COMMENT_CHARS) return { code: "too_long", message: `body must be ${MAX_COMMENT_CHARS} characters or less` };
  if (kept.length > MAX_COMMENT_LINES) return { code: "too_many_lines", message: `body must be ${MAX_COMMENT_LINES} lines or less` };
  return body;
}

type PollSub = "comments" | "comments/me" | "comments/top" | "comment";

export const pollCommentsRoutes: readonly Route[] = [
  { method: "PUT", path: "/admin/poll-comments/:id{[a-z0-9]{1,20}}", handler: (ctx, p) => moderate(ctx, p.id), doc: communityDocs.moderateComment },
  { method: ["PUT", "DELETE"], path: "/poll-comments/:id{[a-z0-9]{1,20}}/like", handler: (ctx, p) => handleOne(ctx, p.id, "like"), docs: { PUT: communityDocs.likeComment, DELETE: communityDocs.unlikeComment } },
  { method: ["POST", "DELETE"], path: "/poll-comments/:id{[a-z0-9]{1,20}}/report", handler: (ctx, p) => handleOne(ctx, p.id, "report"), docs: { POST: communityDocs.reportComment, DELETE: communityDocs.undoBadComment } },
  // method を見る前にお題の id を確かめる (壊れた符号化はどの method でも 400)。
  { method: "ALL", path: "/polls/:pollId/comments", handler: (ctx, p) => pollComments(ctx, p.pollId, "comments"), docs: { GET: communityDocs.comments } },
  { method: "ALL", path: "/polls/:pollId/comments/me", handler: (ctx, p) => pollComments(ctx, p.pollId, "comments/me"), docs: { GET: communityDocs.myComment } },
  { method: "ALL", path: "/polls/:pollId/comments/top", handler: (ctx, p) => pollComments(ctx, p.pollId, "comments/top"), docs: { GET: communityDocs.topComments } },
  { method: "ALL", path: "/polls/:pollId/comment", handler: (ctx, p) => pollComments(ctx, p.pollId, "comment"), docs: { PUT: communityDocs.putComment, DELETE: communityDocs.withdrawComment } },
];

async function pollComments(ctx: RouteContext, rawPollId: string, sub: PollSub): Promise<Response | null> {
  const { request, env, json, error } = ctx;
  const method = request.method;
  const pollId = decodePathParam(ctx, rawPollId, "poll_id");
  if (pollId instanceof Response) return pollId;

  // ---------------------------------------------------------------- 一覧
  if (sub === "comments" && method === "GET") {
    const poll = await readPoll(ctx, pollId);
    if (!poll || poll.status !== "active") return error("Poll not found", 404);
    const sort = ctx.url.searchParams.get("sort") === "latest" ? "latest" : "popular";
    const limit = parsePositiveInt(ctx.url.searchParams.get("limit"), DEFAULT_LIMIT, MAX_LIMIT);
    const offset = parsePositiveInt(ctx.url.searchParams.get("offset"), 0, 10_000);
    const order = sort === "latest" ? "c.created_at DESC, c.id DESC" : "c.like_count DESC, c.created_at DESC, c.id DESC";
    const hideEntity = poll.hide_interim === 1 && isOpen(poll);
    const entityId = ctx.url.searchParams.get("entityId") || null;
    if (entityId !== null && (entityId.length > 128 || hideEntity)) {
      // 投票先を伏せている間に投票先で絞ると、件数から途中の傾向が漏れる。
      return json({ comments: [], total: 0, nextOffset: null }, 200, PUBLIC_CACHE);
    }
    const byEntity = entityId === null ? "" : " AND c.entity_id = ?";
    const keys = entityId === null ? [pollId] : [pollId, entityId];
    const [{ results }, counts] = await Promise.all([
      env.DB.prepare(
        `SELECT ${COLUMNS} ${FROM} WHERE c.poll_id = ?${byEntity} AND c.status IN ('published', 'hidden') ORDER BY ${order} LIMIT ? OFFSET ?`
      )
        .bind(...keys, limit + 1, offset)
        .all<CommentRow>(),
      env.DB.prepare(`SELECT COUNT(*) AS n FROM poll_comments c WHERE c.poll_id = ?${byEntity} AND c.status = 'published'`)
        .bind(...keys)
        .first<{ n: number }>(),
    ]);
    const rows = results.slice(0, limit);
    return json(
      {
        comments: rows.map((r) => present(r, hideEntity, internalReads.has(request))),
        total: counts?.n ?? 0,
        nextOffset: results.length > limit ? offset + limit : null,
      },
      200,
      PUBLIC_CACHE
    );
  }

  // ---------------------------------------------------------------- 投票先ごと
  // ランキングの各行の下に置く分。公開中だけを返す (通報で隠したものは行の下に出さない)。
  if (sub === "comments/top" && method === "GET") {
    const poll = await readPoll(ctx, pollId);
    if (!poll || poll.status !== "active") return error("Poll not found", 404);
    if (poll.hide_interim === 1 && isOpen(poll)) {
      // 順位を伏せるお題の開催中は投票先を出さない。アプリは今までどおり下にまとめる。
      return json({ hidden: true, groups: [] }, 200, PUBLIC_CACHE);
    }
    const [{ results }, { results: counts }] = await Promise.all([
      env.DB.prepare(
        `SELECT ${COLUMNS}
           FROM (SELECT *, ROW_NUMBER() OVER (PARTITION BY entity_id ORDER BY like_count DESC, created_at DESC, id DESC) AS rn
                   FROM poll_comments WHERE poll_id = ? AND status = 'published') c
           LEFT JOIN users u ON u.id = c.author_id
          WHERE c.rn <= ?
          ORDER BY c.entity_id, c.rn`
      )
        .bind(pollId, TOP_PER_ENTITY)
        .all<CommentRow>(),
      env.DB.prepare(`SELECT entity_id, COUNT(*) AS n FROM poll_comments WHERE poll_id = ? AND status = 'published' GROUP BY entity_id`)
        .bind(pollId)
        .all<{ entity_id: string; n: number }>(),
    ]);
    const groups = counts.map((c) => ({
      entityId: c.entity_id,
      total: c.n,
      comments: results.filter((r) => r.entity_id === c.entity_id).map((r) => present(r, false)),
    }));
    return json({ hidden: false, groups }, 200, PUBLIC_CACHE);
  }

  // ---------------------------------------------------------------- 自分の分
  if (sub === "comments/me" && method === "GET") {
    const user = await getAuthUser(request, env);
    if (!user) return error("Unauthorized", 401);
    const poll = await readPoll(ctx, pollId);
    if (!poll || poll.status !== "active") return error("Poll not found", 404);
    const [mine, liked, reported, votes] = await Promise.all([
      env.DB.prepare(`SELECT ${COLUMNS} ${FROM} WHERE c.poll_id = ? AND c.author_id = ? AND c.status IN ('published','pending','hidden')`)
        .bind(pollId, user.uid)
        .first<CommentRow>(),
      env.DB.prepare(
        `SELECT l.comment_id AS id FROM poll_comment_likes l JOIN poll_comments c ON c.id = l.comment_id WHERE c.poll_id = ? AND l.user_id = ?`
      )
        .bind(pollId, user.uid)
        .all<{ id: string }>(),
      env.DB.prepare(
        `SELECT r.comment_id AS id, r.reason FROM poll_comment_reports r JOIN poll_comments c ON c.id = r.comment_id WHERE c.poll_id = ? AND r.reporter_id = ?`
      )
        .bind(pollId, user.uid)
        .all<{ id: string; reason: string }>(),
      env.DB.prepare("SELECT entity_id FROM poll_votes WHERE poll_id = ? AND user_id = ? ORDER BY voted_at")
        .bind(pollId, user.uid)
        .all<{ entity_id: string }>(),
    ]);
    return json(
      {
        comment: mine ? present(mine, false) : null,
        likedIds: liked.results.map((r) => r.id),
        reportedIds: reported.results.map((r) => r.id),
        // Bad ボタンで付けたもの (アプリは畳んで「取り消す」を出す)。reportedIds にも入っている (古いアプリは消す)。
        badIds: reported.results.filter((r) => r.reason === COMMENT_BAD_REASON).map((r) => r.id),
        votedEntityIds: votes.results.map((r) => r.entity_id),
        canWrite: await writeBlocker(ctx, poll, user.uid, votes.results.length > 0, mine?.status ?? null),
      },
      200,
      PRIVATE
    );
  }

  // ---------------------------------------------------------------- 書く・書き直す
  if (sub === "comment" && method === "PUT") {
    const uid = await requireUser(ctx, "poll_comment");
    if (uid instanceof Response) return uid;
    const input = await readJsonBody(ctx);
    if (input instanceof Response) return input;
    const poll = await readPoll(ctx, pollId);
    if (!poll || poll.status !== "active") return error("Poll not found", 404);

    const body = cleanBody(input.body);
    if (typeof body !== "string") return refuse(ctx, 400, body.code, body.message);

    const { results: votes } = await env.DB.prepare("SELECT entity_id FROM poll_votes WHERE poll_id = ? AND user_id = ?")
      .bind(pollId, uid)
      .all<{ entity_id: string }>();
    const voted = votes.map((v) => v.entity_id);
    let entityId = typeof input.entityId === "string" ? input.entityId : null;
    if (entityId === null && voted.length === 1) entityId = voted[0];
    const existing = await env.DB.prepare("SELECT id, status, entity_id FROM poll_comments WHERE poll_id = ? AND author_id = ?")
      .bind(pollId, uid)
      .first<{ id: string; status: string; entity_id: string }>();

    const blocker = await writeBlocker(ctx, poll, uid, voted.length > 0, existing?.status ?? null);
    // 403 にしない: アプリは 403 を「止められたアカウント」と読んでサインインを捨てる。
    if (blocker !== "ok") return refuse(ctx, 409, blocker, blockerMessage(blocker));
    if (!entityId || !voted.includes(entityId)) return refuse(ctx, 400, "entity_not_voted", "entityId must be one of your votes");

    const verdict = checkWords(body);
    if (verdict.level === "block") {
      return refuse(ctx, 422, verdict.kind === "word" ? "ng_word" : verdict.kind, "this word can't be posted", { word: verdict.word });
    }

    // 30 秒に 1 回 (書き直しも数える)。
    const last = await env.DB.prepare(
      `SELECT CAST(strftime('%s', MAX(updated_at)) AS INTEGER) AS at FROM poll_comments WHERE author_id = ?`
    )
      .bind(uid)
      .first<{ at: number | null }>();
    if (last?.at && Date.now() / 1000 - last.at < COMMENT_COOLDOWN_SECONDS) {
      return refuse(ctx, 429, "cooldown", "please wait a moment", {
        retryAfter: Math.ceil(COMMENT_COOLDOWN_SECONDS - (Date.now() / 1000 - last.at)),
      });
    }

    const status = verdict.level === "review" ? "pending" : "published";
    const flagged = verdict.level === "review" ? verdict.word : null;
    const id = existing?.id ?? newId(12);
    await ensurePublicId(ctx, uid);
    if (existing) {
      // 投票先を変えたら ♥ は数え直さない (同じ人の同じ場所のコメントなので)。
      await env.DB.prepare(
        `UPDATE poll_comments SET entity_id = ?, body = ?, status = ?, flagged_word = ?,
                updated_at = datetime('now'),
                created_at = CASE WHEN status = 'withdrawn' THEN datetime('now') ELSE created_at END,
                like_count = CASE WHEN status = 'withdrawn' THEN 0 ELSE like_count END
          WHERE id = ?`
      )
        .bind(entityId, body, status, flagged, id)
        .run();
      if (existing.status === "withdrawn") await env.DB.prepare("DELETE FROM poll_comment_likes WHERE comment_id = ?").bind(id).run();
    } else {
      await env.DB.prepare(
        `INSERT INTO poll_comments (id, poll_id, author_id, entity_id, body, status, flagged_word) VALUES (?, ?, ?, ?, ?, ?, ?)`
      )
        .bind(id, pollId, uid, entityId, body, status, flagged)
        .run();
    }
    purge(ctx, pollId);
    if (status === "pending") {
      notifyMods(
        ctx,
        `お題のコメント 確認待ち (注意語「${flagged}」): お題「${poll.title}」 comment=${id}\n> ${body.replace(/\n/g, "\n> ")}\n通す: PUT /admin/poll-comments/${id} {"status":"published"}`
      );
    }
    // 確認待ち (注意語あり) の間はつけない。
    if (status === "published") await queuePoints(ctx, uid, "comment", pollId);
    const row = await readComment(ctx, id);
    return json({ comment: row ? present(row, false) : null }, existing ? 200 : 201, PRIVATE);
  }

  // ---------------------------------------------------------------- 取り下げ
  if (sub === "comment" && method === "DELETE") {
    const user = await getAuthUser(request, env);
    if (!user) return error("Unauthorized", 401);
    const res = await env.DB.prepare(
      `UPDATE poll_comments SET status = 'withdrawn', updated_at = datetime('now')
        WHERE poll_id = ? AND author_id = ? AND status IN ('published', 'pending')`
    )
      .bind(pollId, user.uid)
      .run();
    if (res.meta.changes) purge(ctx, pollId);
    return json({ withdrawn: res.meta.changes > 0 }, 200, PRIVATE);
  }

  return null;
}

type Blocker = "ok" | "not_voted" | "new_account" | "closed" | "removed";

/** 書けるか。書けないなら理由の code。 */
async function writeBlocker(ctx: RouteContext, poll: PollRow, uid: string, hasVoted: boolean, existingStatus: string | null): Promise<Blocker> {
  if (existingStatus === "hidden" || existingStatus === "removed") return "removed";
  if (poll.ends_at * 1000 + COMMENT_WINDOW_DAYS_AFTER_CLOSE * 86400_000 < Date.now()) return "closed";
  if (!hasVoted) return "not_voted";
  const u = await ctx.env.DB.prepare("SELECT created_at, is_admin FROM users WHERE id = ?")
    .bind(uid)
    .first<{ created_at: string; is_admin: number }>();
  if (u && !u.is_admin && Date.now() / 1000 - sqliteTimestampToEpochSeconds(u.created_at) < NEW_ACCOUNT_WAIT_SECONDS) return "new_account";
  return "ok";
}

function blockerMessage(b: Blocker): string {
  switch (b) {
    case "not_voted": return "vote before commenting";
    case "new_account": return "new accounts can comment after 24 hours";
    case "closed": return "comments are closed for this poll";
    case "removed": return "your comment on this poll was hidden by moderation";
    default: return "";
  }
}

async function handleOne(ctx: RouteContext, id: string, sub: "like" | "report"): Promise<Response | null> {
  const { env, json, error, request } = ctx;
  const method = request.method;

  if (sub === "like" && (method === "PUT" || method === "DELETE")) {
    const uid = await requireUser(ctx, "poll_comment_action");
    if (uid instanceof Response) return uid;
    const c = await env.DB.prepare("SELECT status, poll_id, author_id FROM poll_comments WHERE id = ?")
      .bind(id)
      .first<{ status: string; poll_id: string; author_id: string }>();
    if (!c || c.status !== "published") return error("Comment not found", 404);
    if (c.author_id === uid) return error("cannot like your own comment");
    await env.DB.batch([
      env.DB.prepare(
        method === "PUT"
          ? "INSERT OR IGNORE INTO poll_comment_likes (comment_id, user_id) VALUES (?, ?)"
          : "DELETE FROM poll_comment_likes WHERE comment_id = ? AND user_id = ?"
      ).bind(id, uid),
      env.DB.prepare("UPDATE poll_comments SET like_count = (SELECT COUNT(*) FROM poll_comment_likes WHERE comment_id = ?1) WHERE id = ?1").bind(id),
    ]);
    const after = await env.DB.prepare("SELECT like_count FROM poll_comments WHERE id = ?").bind(id).first<{ like_count: number }>();
    return json({ liked: method === "PUT", likeCount: after?.like_count ?? 0 }, 200, PRIVATE);
  }

  if (sub === "report" && method === "POST") {
    const uid = await requireUser(ctx, "poll_comment_report");
    if (uid instanceof Response) return uid;
    const input = await readJsonBody(ctx);
    if (input instanceof Response) return input;
    const reason = input.reason;
    if (typeof reason !== "string" || !(COMMENT_REPORT_REASONS as readonly string[]).includes(reason)) return error("reason is invalid");
    const detail = typeof input.detail === "string" ? input.detail.trim().slice(0, 300) || null : null;
    const c = await readComment(ctx, id);
    if (!c || !["published", "hidden"].includes(c.status)) return error("Comment not found", 404);
    if (c.author_id === uid) return error("cannot report your own comment");
    const res = await env.DB.prepare("INSERT OR IGNORE INTO poll_comment_reports (comment_id, reporter_id, reason, detail) VALUES (?, ?, ?, ?)")
      .bind(id, uid, reason, detail)
      .run();
    if (!res.meta.changes) return json({ reported: true }, 200, PRIVATE);
    // Bad (通報) − ♥ が 3 ＋ ⌊投票した人数 ÷ 20⌋ 以上で隠す。人の少ない荒らしで人気のコメントが消えないようにする。
    const voters = await env.DB.prepare("SELECT COUNT(DISTINCT user_id) AS n FROM poll_votes WHERE poll_id = ?")
      .bind(c.poll_id)
      .first<{ n: number }>();
    await env.DB.prepare(
      `UPDATE poll_comments SET report_count = (SELECT COUNT(*) FROM poll_comment_reports WHERE comment_id = ?1),
              status = CASE WHEN status = 'published'
                             AND (SELECT COUNT(*) FROM poll_comment_reports WHERE comment_id = ?1) - like_count >= ?2
                            THEN 'hidden' ELSE status END
        WHERE id = ?1`
    )
      .bind(id, commentAutoHideMargin(voters?.n ?? 0))
      .run();
    const after = await env.DB.prepare("SELECT status, report_count FROM poll_comments WHERE id = ?")
      .bind(id)
      .first<{ status: string; report_count: number }>();
    const hiddenNow = c.status === "published" && after?.status === "hidden";
    if (hiddenNow) purge(ctx, c.poll_id);
    notifyMods(
      ctx,
      `お題のコメントの${reason === COMMENT_BAD_REASON ? " Bad" : `通報 (${reason})`}${hiddenNow ? "・自動で隠しました" : ""} ${after?.report_count ?? 1} 件目: comment=${id} 書き手「${c.author_name ?? "?"}」\n> ${c.body.replace(/\n/g, "\n> ")}${detail ? `\n理由: ${detail}` : ""}`
    );
    return json({ reported: true }, 200, PRIVATE);
  }

  // 自分の Bad を取り消す。自動で隠れたものは戻さない (戻すのは運営)。
  if (sub === "report" && method === "DELETE") {
    const uid = await requireUser(ctx, "poll_comment_report");
    if (uid instanceof Response) return uid;
    await env.DB.batch([
      env.DB.prepare("DELETE FROM poll_comment_reports WHERE comment_id = ? AND reporter_id = ? AND reason = ?").bind(id, uid, COMMENT_BAD_REASON),
      env.DB.prepare("UPDATE poll_comments SET report_count = (SELECT COUNT(*) FROM poll_comment_reports WHERE comment_id = ?1) WHERE id = ?1").bind(id),
    ]);
    return json({ reported: false }, 200, PRIVATE);
  }

  return null;
}

/** PUT /admin/poll-comments/:id { status: "published" | "hidden" | "removed" } — 通す・隠す・消す。 */
async function moderate(ctx: RouteContext, id: string): Promise<Response> {
  const user = await getAuthUser(ctx.request, ctx.env);
  if (!user) return ctx.error("Unauthorized", 401);
  if (!(await checkIsAdmin(ctx.env, user.uid))) return ctx.error("Forbidden", 403);
  const input = await readJsonBody(ctx);
  if (input instanceof Response) return input;
  const status = input.status;
  if (status !== "published" && status !== "hidden" && status !== "removed") return ctx.error("status is invalid");
  const row = await readComment(ctx, id);
  if (!row) return ctx.error("Comment not found", 404);
  await ctx.env.DB.prepare("UPDATE poll_comments SET status = ?, flagged_word = CASE WHEN ? = 'published' THEN NULL ELSE flagged_word END WHERE id = ?")
    .bind(status, status, id)
    .run();
  purge(ctx, row.poll_id);
  return ctx.json({ id, status });
}

/** 退会したとき。本人のコメント・♥・通報を消し、♥ を付けた先の数を数え直す。 */
export function pollCommentsAccountDeletionStatements(db: D1Database, uid: string): D1PreparedStatement[] {
  return [
    db.prepare("UPDATE poll_comments SET like_count = like_count - 1 WHERE id IN (SELECT comment_id FROM poll_comment_likes WHERE user_id = ?)").bind(uid),
    db.prepare("DELETE FROM poll_comment_likes WHERE user_id = ?").bind(uid),
    db.prepare("DELETE FROM poll_comment_reports WHERE reporter_id = ?").bind(uid),
    db.prepare("DELETE FROM poll_comment_likes WHERE comment_id IN (SELECT id FROM poll_comments WHERE author_id = ?)").bind(uid),
    db.prepare("DELETE FROM poll_comment_reports WHERE comment_id IN (SELECT id FROM poll_comments WHERE author_id = ?)").bind(uid),
    db.prepare("DELETE FROM poll_comments WHERE author_id = ?").bind(uid),
  ];
}
