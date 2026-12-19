// routes/poll_reports.ts — お題 (みんなの投票) の good / bad と通報、運営が隠す・戻す口。
//
// bad は通報と同じもの (2026-12-07 fuga「低評価と通報同じ」)。poll_reports に reason='bad' で入る。
// コメントの通報 (poll_comments.ts) と同じ作り (docs/POLL-REPORTS.md)。
//   - サインインした人だけ。1 アカウント 1 お題 1 件 (重ねて押しても数えない)。自分のお題には付けられない。
//   - bad (通報) − good が 3 ＋ ⌊投票した人数 ÷ 20⌋ 以上で自動で hidden にする (2026-12-17 fuga「差と人数の両方で」)。
//     少人数の荒らしで人気のお題が消えないように、投票が多いお題ほど猶予を増やし、good が付いた分も差し引く。
//     一覧・Web・結果の知らせから消え、投票もできなくなる。
//     詳細は立てた本人と運営にだけ見える (アプリは「隠しています」の帯を出す)。
//   - good は数を表に出さない。運営にだけ詳細で件数を返す。good と bad はどちらか片方。
//   - bad のたびに Discord の運営チャンネルへ知らせる。戻す・消すのは PUT /admin/polls/:id。
//   - 戻したら (reviewed_at) それより前の bad は数えない。
//
//   PUT  /polls/:id/rating { rating: "good" | "bad" | null }  good / bad を付ける・外す
//   POST /polls/:id/report { reason, detail? }              理由つきの通報 (開発版の旧画面。数え方は bad と同じ)
//   PUT  /admin/polls/:id { status }                        運営が戻す (active)・隠す (hidden)・消す (removed)

import { getAuthUser } from "../auth";
import { postChannelMessage } from "../discord";
import { checkRateLimit } from "../rate_limit";
import { checkIsAdmin, upsertUser } from "../users";
import type { Route } from "../routing";
import type { RouteContext } from "./context";
import { decodePathParam, readJsonBody, requireActiveUser } from "./guards";
import { awardPoints } from "../points";

/** 自動で隠すのに要る「bad − good」の最低の差。投票した人数に応じてここから増える。 */
export const POLL_AUTO_HIDE_REPORTS = 3;
/** 投票した人数がこの数増えるごとに、隠すのに要る差を 1 増やす。 */
export const POLL_AUTO_HIDE_VOTERS_PER_STEP = 20;

/** 隠すのに要る「bad − good」の差 (3 ＋ ⌊投票した人数 ÷ 20⌋)。 */
export function pollAutoHideMargin(voters: number): number {
  return POLL_AUTO_HIDE_REPORTS + Math.floor(Math.max(0, voters) / POLL_AUTO_HIDE_VOTERS_PER_STEP);
}

/** bad (運営が最後に見たあとの分)・good・投票した人数から、自動で隠すかを決める。 */
export function shouldAutoHidePoll(c: { bad: number; good: number; voters: number }): boolean {
  return c.bad - c.good >= pollAutoHideMargin(c.voters);
}
/** 理由つきの通報の値 (開発版の旧画面)。アプリの Bad ボタンは POLL_BAD_REASON。 */
export const POLL_REPORT_REASONS = ["rivalry", "abuse", "inappropriate", "spoiler", "spam", "other"] as const;
/** bad ボタンの通報の理由 (理由は聞かない)。 */
export const POLL_BAD_REASON = "bad";
const RATINGS = ["good", "bad"] as const;
const MODERATE_STATUSES = ["active", "hidden", "removed"] as const;

const PRIVATE = { "Cache-Control": "private, no-store" };

type PollRow = {
  id: string;
  title: string;
  description: string | null;
  status: string;
  created_by: string;
  creator_name: string | null;
};

async function readPoll(ctx: RouteContext, id: string): Promise<PollRow | null> {
  return ctx.env.DB.prepare(
    `SELECT p.id, p.title, p.description, p.status, p.created_by, u.display_name AS creator_name
       FROM polls p LEFT JOIN users u ON u.id = p.created_by WHERE p.id = ?`
  )
    .bind(id)
    .first<PollRow>();
}

function notifyMods(ctx: RouteContext, text: string) {
  const ch = ctx.env.DISCORD_MOD_CHANNEL_ID;
  if (!ch || !ctx.env.DISCORD_BOT_TOKEN) return;
  ctx.waitUntil?.(postChannelMessage(ctx.env, ch, { content: text.slice(0, 1900), allowed_mentions: { parse: [] } }).catch(() => false));
}

const quote = (s: string) => `> ${s.replace(/\n/g, "\n> ")}`;

export const pollReportsRoutes: readonly Route[] = [
  { method: "POST", path: "/polls/:id/report", handler: (ctx, p) => reportPoll(ctx, p.id) },
  { method: "PUT", path: "/polls/:id/rating", handler: (ctx, p) => ratePoll(ctx, p.id) },
  { method: "PUT", path: "/admin/polls/:id", handler: (ctx, p) => moderate(ctx, p.id) },
];

/** POST /polls/:id/report { reason, detail? } */
async function reportPoll(ctx: RouteContext, rawId: string): Promise<Response> {
  const { env, json, error } = ctx;
  const id = decodePathParam(ctx, rawId, "poll_id");
  if (id instanceof Response) return id;
  const user = await getAuthUser(ctx.request, env);
  if (!user) return error("Unauthorized", 401);
  const [inactive, rl] = await Promise.all([requireActiveUser(ctx, user), checkRateLimit(env.DB, user.uid, "poll_report")]);
  if (inactive) return inactive;
  if (!rl.allowed) return ctx.rateLimitResponse(rl.used, rl.limit, rl.reset_at);
  const uid = user.uid;

  const input = await readJsonBody(ctx);
  if (input instanceof Response) return input;
  const reason = input.reason;
  if (typeof reason !== "string" || !(POLL_REPORT_REASONS as readonly string[]).includes(reason)) return error("reason is invalid");
  const detail = typeof input.detail === "string" ? input.detail.trim().slice(0, 300) || null : null;

  const poll = await readPoll(ctx, id);
  if (!poll || (poll.status !== "active" && poll.status !== "hidden")) return error("Poll not found", 404);
  if (poll.created_by === uid) return error("cannot report your own poll");
  await upsertUser(env, uid);

  const added = await addBad(ctx, poll, uid, reason, detail);
  return json({ reported: true, hidden: added.status === "hidden" }, 200, PRIVATE);
}

/** PUT /polls/:id/rating { rating: "good" | "bad" | null } — good / bad を付ける・外す (どちらか片方)。 */
async function ratePoll(ctx: RouteContext, rawId: string): Promise<Response> {
  const { env, json, error } = ctx;
  const id = decodePathParam(ctx, rawId, "poll_id");
  if (id instanceof Response) return id;
  const user = await getAuthUser(ctx.request, env);
  if (!user) return error("Unauthorized", 401);
  const [inactive, rl] = await Promise.all([requireActiveUser(ctx, user), checkRateLimit(env.DB, user.uid, "poll_rating")]);
  if (inactive) return inactive;
  if (!rl.allowed) return ctx.rateLimitResponse(rl.used, rl.limit, rl.reset_at);
  const uid = user.uid;

  const input = await readJsonBody(ctx);
  if (input instanceof Response) return input;
  const rating = input.rating ?? null;
  if (rating !== null && !(RATINGS as readonly unknown[]).includes(rating)) return error("rating is invalid");

  const poll = await readPoll(ctx, id);
  // 隠したお題は立てた本人と運営にしか見えず、どちらも付けられないので active だけ。
  if (!poll || poll.status !== "active") return error("Poll not found", 404);
  if (poll.created_by === uid) return error("cannot rate your own poll");
  await upsertUser(env, uid);

  const db = env.DB;
  if (rating === "bad") {
    await db.prepare("DELETE FROM poll_goods WHERE poll_id = ? AND user_id = ?").bind(id, uid).run();
    const added = await addBad(ctx, poll, uid, POLL_BAD_REASON, null);
    await queueRatingPoints(ctx, id, uid, null);
    return json({ rating, hidden: added.status === "hidden" }, 200, PRIVATE);
  }
  // good・外す: 自分の bad (通報) を外して数え直す。隠れたあとは戻さない (戻すのは運営)。
  const stmts = [db.prepare("DELETE FROM poll_reports WHERE poll_id = ? AND reporter_id = ?").bind(id, uid)];
  if (rating === "good") stmts.push(db.prepare("INSERT OR IGNORE INTO poll_goods (poll_id, user_id) VALUES (?, ?)").bind(id, uid));
  else stmts.push(db.prepare("DELETE FROM poll_goods WHERE poll_id = ? AND user_id = ?").bind(id, uid));
  stmts.push(
    db
      .prepare(
        `UPDATE polls SET report_count = (SELECT COUNT(*) FROM poll_reports r WHERE r.poll_id = ?1 AND r.created_at > COALESCE(polls.reviewed_at, ''))
          WHERE id = ?1`
      )
      .bind(id)
  );
  const written = await db.batch(stmts);
  if (rating === "good") await queueRatingPoints(ctx, id, uid, written[1]?.meta.changes ? poll.created_by : null);
  return json({ rating, hidden: false }, 200, PRIVATE);
}

/**
 * Good / Bad を付けた人にポイント (投票したお題だけ。points.ts の rate)。
 * Good を新しく付けたときは、お題を立てた人にもポイント (付けた人ごとに 1 回。good_received)。
 */
async function queueRatingPoints(ctx: RouteContext, pollId: string, uid: string, goodTo: string | null): Promise<void> {
  const db = ctx.env.DB;
  const p = (async () => {
    const voted = await db.prepare("SELECT 1 FROM poll_votes WHERE poll_id = ? AND user_id = ? LIMIT 1").bind(pollId, uid).first();
    if (!voted) return;
    await awardPoints(db, uid, "rate", pollId);
    if (goodTo) await awardPoints(db, goodTo, "good_received", `${pollId}:${uid}`);
  })().catch((e: unknown) => {
    console.error(`[points] rating award failed: ${String((e as Error)?.message ?? e)}`);
  });
  if (ctx.waitUntil) ctx.waitUntil(p);
  else await p;
}

/** bad (通報) を 1 件足し、数え直して「bad − good ≥ 3 ＋ ⌊投票した人数 ÷ 20⌋」なら隠す。2 回目は数えない。新しく足したときだけ運営へ知らせる。 */
async function addBad(
  ctx: RouteContext,
  poll: PollRow,
  uid: string,
  reason: string,
  detail: string | null
): Promise<{ status: string }> {
  const { env } = ctx;
  const id = poll.id;
  const res = await env.DB.prepare("INSERT OR IGNORE INTO poll_reports (poll_id, reporter_id, reason, detail) VALUES (?, ?, ?, ?)")
    .bind(id, uid, reason, detail)
    .run();
  // 2 回目は数えない (同じ人の重ね押しで隠れないように)。
  if (!res.meta.changes) return { status: poll.status };

  // bad は運営が最後に見た (reviewed_at) あとの通報だけ数える。good と投票した人数はいつの分も数える。
  // 判定は shouldAutoHidePoll と同じ式 (bad − good ≥ ?2 ＋ 投票した人数 / ?3。整数どうしの割り算なので切り捨て)。
  const after = await env.DB.prepare(
    `UPDATE polls SET
        report_count = (SELECT COUNT(*) FROM poll_reports r WHERE r.poll_id = ?1 AND r.created_at > COALESCE(polls.reviewed_at, '')),
        status = CASE WHEN status = 'active'
                       AND (SELECT COUNT(*) FROM poll_reports r WHERE r.poll_id = ?1 AND r.created_at > COALESCE(polls.reviewed_at, ''))
                         - (SELECT COUNT(*) FROM poll_goods g WHERE g.poll_id = ?1)
                         >= ?2 + (SELECT COUNT(DISTINCT v.user_id) FROM poll_votes v WHERE v.poll_id = ?1) / ?3
                      THEN 'hidden' ELSE status END
      WHERE id = ?1
      RETURNING status, report_count`
  )
    .bind(id, POLL_AUTO_HIDE_REPORTS, POLL_AUTO_HIDE_VOTERS_PER_STEP)
    .first<{ status: string; report_count: number }>();
  const hiddenNow = poll.status === "active" && after?.status === "hidden";
  const tally = await env.DB.prepare(
    `SELECT (SELECT COUNT(*) FROM poll_goods WHERE poll_id = ?1) AS good,
            (SELECT COUNT(DISTINCT user_id) FROM poll_votes WHERE poll_id = ?1) AS voters`
  )
    .bind(id)
    .first<{ good: number; voters: number }>();
  const good = tally?.good ?? 0;
  const voters = tally?.voters ?? 0;

  const lines = [
    `お題の${reason === POLL_BAD_REASON ? " bad" : `通報 (${reason})`}${hiddenNow ? "・自動で隠しました" : ""} ${after?.report_count ?? 1} 件目: poll=${id} 立てた人「${poll.creator_name ?? "?"}」`,
    `good ${good}・投票 ${voters} 人 (bad − good が ${pollAutoHideMargin(voters)} 以上で隠す)`,
    quote(poll.title),
  ];
  if (poll.description) lines.push(quote(poll.description.slice(0, 300)));
  if (detail) lines.push(`理由: ${detail}`);
  lines.push(`アプリで開く: imaslivedb://polls/${encodeURIComponent(id)}`);
  lines.push(
    hiddenNow || after?.status === "hidden"
      ? `戻す: PUT /admin/polls/${id} {"status":"active"} / 消す: {"status":"removed"}`
      : `隠す: PUT /admin/polls/${id} {"status":"hidden"}`
  );
  notifyMods(ctx, lines.join("\n"));
  return { status: after?.status ?? poll.status };
}

/** PUT /admin/polls/:id { status: "active" | "hidden" | "removed" } — 戻す・隠す・消す。 */
async function moderate(ctx: RouteContext, rawId: string): Promise<Response> {
  const id = decodePathParam(ctx, rawId, "poll_id");
  if (id instanceof Response) return id;
  const user = await getAuthUser(ctx.request, ctx.env);
  if (!user) return ctx.error("Unauthorized", 401);
  if (!(await checkIsAdmin(ctx.env, user.uid))) return ctx.error("Forbidden", 403);
  const input = await readJsonBody(ctx);
  if (input instanceof Response) return input;
  const status = input.status;
  if (typeof status !== "string" || !(MODERATE_STATUSES as readonly string[]).includes(status)) return ctx.error("status is invalid");
  const poll = await readPoll(ctx, id);
  if (!poll) return ctx.error("Poll not found", 404);
  // どの操作でも「運営が見た」ので、それまでの通報は数え直さない。
  await ctx.env.DB.prepare("UPDATE polls SET status = ?, reviewed_at = datetime('now'), report_count = 0 WHERE id = ?")
    .bind(status, id)
    .run();
  return ctx.json({ id, status }, 200, PRIVATE);
}

/** 退会したとき。本人の通報 (bad) と good を消す (立てたお題そのものの扱いは users.ts の匿名化)。 */
export function pollReportsAccountDeletionStatements(db: D1Database, uid: string): D1PreparedStatement[] {
  return [
    db.prepare("DELETE FROM poll_reports WHERE reporter_id = ?").bind(uid),
    db.prepare("DELETE FROM poll_goods WHERE user_id = ?").bind(uid),
  ];
}
