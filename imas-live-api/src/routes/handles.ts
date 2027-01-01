// routes/handles.ts — 書き手が自分で決める ID (@ID)。
//
//   GET /users/me/handle        — 自分の @ID と、次に変えられる日時 (要ログイン)
//   PUT /users/me/handle        — @ID を決める・変える (要ログイン。決めたあと最初の 1 回の変更は待たずにでき、以後 30 日に 1 回)
//   GET /handles/:handle        — その @ID が使えるか (チュートリアルの入力中に引く)
//
// 書き手のページの解決 (@ID → 書き手、手放した @ID → 今の @ID) は routes/notes.ts の handleWriter。

import { accountDocs } from "./account_doc";
import { getAuthUser, type AuthUser } from "../auth";
import { checkRateLimit } from "../rate_limit";
import { upsertUser } from "../users";
import { guarded, type Route } from "../routing";
import type { RouteContext } from "./context";
import { authUser } from "./steps";
import { readJsonBody, requireActiveUser } from "./guards";

/** 変えてから次に変えられるまでの日数。手放した @ID を伏せておく日数も同じ。 */
export const HANDLE_COOLDOWN_DAYS = 30;

export const HANDLE_PATTERN = /^[a-z0-9_]{3,20}$/;

/**
 * 使わせない @ID。サイトの道 (/notes/<id>/ と混ざるもの)・運営を名乗れるもの・公式を名乗れるもの。
 * 前方一致で見るもの (admin…, official… など) は RESERVED_PREFIXES。
 */
const RESERVED = new Set([
  "notes", "note", "writers", "writer", "refs", "me", "new", "edit", "drafts", "draft", "settings", "help",
  "about", "search", "tags", "words", "glossary", "songs", "idols", "units", "events", "shows", "venues",
  "polls", "ranking", "timeline", "calendar", "brands", "api", "app", "www", "mail", "root", "system",
  "null", "undefined", "anonymous", "deleted", "unknown",
  "imas", "idolmaster", "idollivedb", "imaslivedb", "bandainamco", "bnei", "765pro", "346pro", "876pro", "315pro", "283pro",
]);
const RESERVED_PREFIXES = ["admin", "official", "staff", "support", "moderator", "unei", "koushiki"];

export type HandleProblem = "format" | "reserved" | "taken";

/** 形と予約語だけを見る (使われているかは DB)。問題が無ければ null。 */
export function handleFormatProblem(handle: string): HandleProblem | null {
  if (!HANDLE_PATTERN.test(handle)) return "format";
  if (/^[0-9_]+$/.test(handle) || /^_|_$/.test(handle)) return "format";
  if (RESERVED.has(handle) || RESERVED_PREFIXES.some((p) => handle.startsWith(p))) return "reserved";
  return null;
}

/** 入力を @ID の形にそろえる (前後の空白と先頭の @ を落とし、小文字に)。 */
export function normalizeHandle(raw: unknown): string {
  return typeof raw === "string" ? raw.trim().replace(/^@/, "").toLowerCase() : "";
}

/** 他の人が使っているか、手放されて伏せている最中なら "taken"。自分が持っていた/持っている ID は使える。 */
async function availability(ctx: RouteContext, handle: string, uid: string | null): Promise<HandleProblem | null> {
  const format = handleFormatProblem(handle);
  if (format) return format;
  const row = await ctx.env.DB.prepare(
    `SELECT (SELECT id FROM users WHERE handle = ?1) AS owner,
            (SELECT user_id FROM handle_history WHERE handle = ?1 AND released_at > datetime('now', ?2)) AS held`
  )
    .bind(handle, `-${HANDLE_COOLDOWN_DAYS} days`)
    .first<{ owner: string | null; held: string | null }>();
  if (row?.owner && row.owner !== uid) return "taken";
  if (row?.held && row.held !== uid) return "taken";
  return null;
}

function changeableAt(changedAt: string | null): string | null {
  if (!changedAt) return null;
  const t = Date.parse(`${changedAt.replace(" ", "T")}Z`) + HANDLE_COOLDOWN_DAYS * 86400_000;
  return t > Date.now() ? new Date(t).toISOString() : null;
}

/** /users/me/handle・/handles/:handle。 */
export const handlesRoutes: readonly Route[] = [
  { method: "GET", path: "/handles/:handle{[^/]{1,40}}", handler: (ctx, p) => checkHandle(ctx, p.handle), doc: accountDocs.checkHandle },
  // method を見る前にログインを確かめる (どの method でも未ログインは 401)。GET / PUT 以外は 404。
  { method: "ALL", path: "/users/me/handle", handler: guarded(authUser)(myHandle), docs: { GET: accountDocs.myHandle, PUT: accountDocs.setHandle } },
];

async function checkHandle(ctx: RouteContext, rawHandle: string): Promise<Response> {
  const { request, env, json } = ctx;
  const user = await getAuthUser(request, env);
  const handle = normalizeHandle(decodeURIComponent(rawHandle));
  const problem = await availability(ctx, handle, user?.uid ?? null);
  return json({ handle, available: problem === null, ...(problem ? { reason: problem } : {}) }, 200, { "Cache-Control": "no-store" });
}

async function myHandle(ctx: RouteContext, { user }: { user: AuthUser }): Promise<Response | null> {
  const { request, env, json } = ctx;
  if (request.method === "GET") {
    const row = await env.DB.prepare("SELECT handle, handle_changed_at FROM users WHERE id = ?")
      .bind(user.uid)
      .first<{ handle: string | null; handle_changed_at: string | null }>();
    return json({ handle: row?.handle ?? null, changeableAt: changeableAt(row?.handle_changed_at ?? null) }, 200, { "Cache-Control": "no-store" });
  }

  if (request.method !== "PUT") return null;
  const [inactive, rl] = await Promise.all([requireActiveUser(ctx, user), checkRateLimit(env.DB, user.uid, "handle")]);
  if (inactive) return inactive;
  if (!rl.allowed) return ctx.rateLimitResponse(rl.used, rl.limit, rl.reset_at);
  const body = await readJsonBody(ctx);
  if (body instanceof Response) return body;
  const handle = normalizeHandle(body.handle);

  await upsertUser(env, user.uid);
  const current = await env.DB.prepare("SELECT handle, handle_changed_at FROM users WHERE id = ?")
    .bind(user.uid)
    .first<{ handle: string | null; handle_changed_at: string | null }>();
  if (current?.handle === handle) return json({ handle, changeableAt: changeableAt(current.handle_changed_at) });
  // 変えた日 (handle_changed_at) から 30 日は変えられない。最初に決めたときは日を付けないので、1 回目の変更は待たない。
  const wait = current?.handle ? changeableAt(current.handle_changed_at) : null;
  if (wait) return json({ error: "handle can be changed once every 30 days", changeableAt: wait }, 429);

  const problem = await availability(ctx, handle, user.uid);
  if (problem) return json({ error: `handle ${problem}`, reason: problem }, problem === "taken" ? 409 : 400);

  const stmts = [
    // 取る ID が (自分の昔の ID として) 伏せてあれば外す。他人の伏せは availability で弾いてある。
    env.DB.prepare("DELETE FROM handle_history WHERE handle = ?").bind(handle),
    // 最初に決めたときは変えた日を付けない (チュートリアル直後の打ち間違いを 1 回は待たずに直せる)。
    env.DB.prepare(
      `UPDATE users SET handle = ?, handle_changed_at = ${current?.handle ? "datetime('now')" : "NULL"}, updated_at = datetime('now') WHERE id = ?`
    ).bind(handle, user.uid),
  ];
  if (current?.handle) {
    stmts.push(
      env.DB.prepare("INSERT OR REPLACE INTO handle_history (handle, user_id, released_at) VALUES (?, ?, datetime('now'))").bind(current.handle, user.uid)
    );
  }
  try {
    await env.DB.batch(stmts);
  } catch {
    // 同時に同じ ID を取りに来た人に負けた (一意の索引)。
    return json({ error: "handle taken", reason: "taken" }, 409);
  }
  // 返す日時は DB と同じ秒の精度で作る (GET と同じ値になるように)。
  return json({ handle, changeableAt: current?.handle ? changeableAt(new Date().toISOString().slice(0, 19).replace("T", " ")) : null });
}
