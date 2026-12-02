// routes/poll_reports.ts — お題 (みんなの投票) そのものの通報と、運営が隠す・戻す口。
//
// コメントの通報 (poll_comments.ts) と同じ作り (docs/POLL-REPORTS.md)。
//   - サインインした人だけ。1 アカウント 1 お題 1 件 (重ねて押しても数えない)。自分のお題は通報できない。
//   - 3 人の通報で自動で hidden にする。一覧・Web・結果の知らせから消え、投票もできなくなる。
//     詳細は立てた本人と運営にだけ見える (アプリは「隠しています」の帯を出す)。
//   - 通報のたびに Discord の運営チャンネルへ知らせる。戻す・消すのは PUT /admin/polls/:id。
//   - 戻したら (reviewed_at) それより前の通報は数えない。
//
//   POST /polls/:id/report { reason, detail? }          通報
//   PUT  /admin/polls/:id { status }                    運営が戻す (active)・隠す (hidden)・消す (removed)

import { getAuthUser } from "../auth";
import { postChannelMessage } from "../discord";
import { checkRateLimit } from "../rate_limit";
import { checkIsAdmin, upsertUser } from "../users";
import type { RouteContext } from "./context";
import { decodePathParam, readJsonBody, requireActiveUser } from "./guards";

/** この人数の通報で自動で隠す (コメントと同じ)。 */
export const POLL_AUTO_HIDE_REPORTS = 3;
/** 理由の値。並びと出す言葉の正本は imas-core domain/poll_reports.rs。ここは値の検証だけ。 */
export const POLL_REPORT_REASONS = ["rivalry", "abuse", "inappropriate", "spoiler", "spam", "other"] as const;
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

export async function handlePollReports(ctx: RouteContext): Promise<Response | null> {
  const { path, request } = ctx;
  const report = path.match(/^\/polls\/([^/]+)\/report$/);
  if (report && request.method === "POST") return reportPoll(ctx, report[1]);
  const admin = path.match(/^\/admin\/polls\/([^/]+)$/);
  if (admin && request.method === "PUT") return moderate(ctx, admin[1]);
  return null;
}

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

  const res = await env.DB.prepare("INSERT OR IGNORE INTO poll_reports (poll_id, reporter_id, reason, detail) VALUES (?, ?, ?, ?)")
    .bind(id, uid, reason, detail)
    .run();
  // 2 回目は数えない (同じ人の重ね押しで隠れないように)。
  if (!res.meta.changes) return json({ reported: true }, 200, PRIVATE);

  // 数えるのは運営が最後に見た (reviewed_at) あとの通報だけ。
  const after = await env.DB.prepare(
    `UPDATE polls SET
        report_count = (SELECT COUNT(*) FROM poll_reports r WHERE r.poll_id = ?1 AND r.created_at > COALESCE(polls.reviewed_at, '')),
        status = CASE WHEN status = 'active'
                       AND (SELECT COUNT(*) FROM poll_reports r WHERE r.poll_id = ?1 AND r.created_at > COALESCE(polls.reviewed_at, '')) >= ?2
                      THEN 'hidden' ELSE status END
      WHERE id = ?1
      RETURNING status, report_count`
  )
    .bind(id, POLL_AUTO_HIDE_REPORTS)
    .first<{ status: string; report_count: number }>();
  const hiddenNow = poll.status === "active" && after?.status === "hidden";

  const lines = [
    `お題の通報 (${reason}${hiddenNow ? "・自動で隠しました" : ""}) ${after?.report_count ?? 1} 件目: poll=${id} 立てた人「${poll.creator_name ?? "?"}」`,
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
  return json({ reported: true, hidden: after?.status === "hidden" }, 200, PRIVATE);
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

/** 退会したとき。本人の通報を消す (立てたお題そのものの扱いは users.ts の匿名化)。 */
export function pollReportsAccountDeletionStatements(db: D1Database, uid: string): D1PreparedStatement[] {
  return [db.prepare("DELETE FROM poll_reports WHERE reporter_id = ?").bind(uid)];
}
