// routes/collection_shares.ts — 回収率と未回収の一覧のシェアのリンク。
//
//   POST   /me/collection-shares      — 作る。本文はコアの share_create_json (domain::collection_share)
//   GET    /me/collection-shares      — 自分が作ったリンクの一覧 (新しい順)
//   DELETE /me/collection-shares/:id  — 消す (その場で見られなくなる。Web のエッジには最長 1 分残る)
//   GET    /collection-shares/:id     — 中身。URL を知っている人は誰でも読める (Web の Worker が /collection/<id>/ に描く)
//
// 置くのは作った時の一覧 (曲の id と披露回数と数) だけ。参加した公演・担当のアイドルは受け取らない。
// 名前 (ブログの名前) は show_name のときだけ、見る時に users から引く (名前を変えたら変わる)。
// 表は migrations/0074_collection_shares.sql。

import type { AuthUser } from "../auth";
import { loadCards } from "../note_render";
import { jstDay } from "../points";
import { checkRateLimit } from "../rate_limit";
import { guarded, type Route } from "../routing";
import type { RouteContext } from "./context";
import { readJsonBody, requireActiveUser } from "./guards";
import { newId } from "./notes";
import { authUser, pathParam } from "./steps";

const PRIVATE = { "Cache-Control": "private, no-store" };
const SITE = "https://idollivedb.fugaapp.site";
/** 1 人が置いておけるリンクの数。超えたら古いものを消してもらう。 */
export const MAX_SHARES = 30;
/** 1 つに載せられる曲の数 (全ブランドの原曲より十分多い)。 */
export const MAX_SONGS = 5000;
/** 札を 1 回に引く数 (loadCards の上限)。 */
const CARD_CHUNK = 100;

export const FREQUENCIES = ["staple", "sometimes", "rare", "never"] as const;
type Frequency = (typeof FREQUENCIES)[number];
type Performed = [id: string, count: number, frequency: Frequency];

type ShareInput = {
  scopeKind: "all" | "brand" | "myPick";
  brandId: string | null;
  showName: boolean;
  collected: number;
  total: number;
  performedCollected: number;
  performedTotal: number;
  performed: Performed[];
  unperformed: string[];
};

type Row = {
  id: string;
  uid: string;
  scope_kind: string;
  brand_id: string | null;
  show_name: number;
  collected: number;
  total: number;
  performed_collected: number;
  performed_total: number;
  uncollected: number;
  body: string;
  created_at: number;
};

const isCount = (v: unknown): v is number => typeof v === "number" && Number.isInteger(v) && v >= 0 && v <= 100_000;
const isId = (v: unknown): v is string => typeof v === "string" && v.length > 0 && v.length <= 200;

/** 本文を確かめる。だめなら理由。 */
export function parseShare(b: Record<string, unknown>): ShareInput | string {
  const scope = b.scope as { kind?: unknown; brandId?: unknown } | null | undefined;
  const kind = scope?.kind;
  if (kind !== "all" && kind !== "brand" && kind !== "myPick") return "scope is invalid";
  const brandId = kind === "brand" ? scope?.brandId : null;
  if (kind === "brand" && !(typeof brandId === "string" && /^[a-z0-9_]{1,32}$/.test(brandId))) return "scope is invalid";
  if (typeof b.showName !== "boolean") return "showName is invalid";
  const { collected, total, performedCollected, performedTotal } = b;
  if (!isCount(collected) || !isCount(total) || !isCount(performedCollected) || !isCount(performedTotal)) return "counts are invalid";
  if (collected > total || performedCollected > performedTotal || performedTotal > total) return "counts are invalid";
  const { performed, unperformed } = b;
  if (!Array.isArray(performed) || !Array.isArray(unperformed) || performed.length + unperformed.length > MAX_SONGS) return "songs are invalid";
  const okPerformed = performed.every(
    (p: unknown) => Array.isArray(p) && p.length === 3 && isId(p[0]) && isCount(p[1]) && (FREQUENCIES as readonly unknown[]).includes(p[2])
  );
  if (!okPerformed || !unperformed.every(isId)) return "songs are invalid";
  return {
    scopeKind: kind,
    brandId: (brandId as string | null) ?? null,
    showName: b.showName,
    collected,
    total,
    performedCollected,
    performedTotal,
    performed: performed as Performed[],
    unperformed: unperformed as string[],
  };
}

const link = (r: Omit<Row, "body" | "uid">) => ({
  id: r.id,
  url: `${SITE}/collection/${r.id}/`,
  scopeKind: r.scope_kind,
  ...(r.brand_id ? { brandId: r.brand_id } : {}),
  uncollected: r.uncollected,
  showName: r.show_name === 1,
  date: jstDay(r.created_at),
});

async function createShare(ctx: RouteContext, { user }: { user: AuthUser }): Promise<Response> {
  const { env, json, error } = ctx;
  const [inactive, rl] = await Promise.all([requireActiveUser(ctx, user), checkRateLimit(env.DB, user.uid, "collection_share")]);
  if (inactive) return inactive;
  if (!rl.allowed) return ctx.rateLimitResponse(rl.used, rl.limit, rl.reset_at);
  const body = await readJsonBody(ctx);
  if (body instanceof Response) return body;
  const s = parseShare(body);
  if (typeof s === "string") return error(s);

  const row = {
    id: newId(16),
    scope_kind: s.scopeKind,
    brand_id: s.brandId,
    show_name: s.showName ? 1 : 0,
    collected: s.collected,
    total: s.total,
    performed_collected: s.performedCollected,
    performed_total: s.performedTotal,
    uncollected: s.performed.length + s.unperformed.length,
    created_at: Date.now(),
  };
  // 数の上限は書き込みの中で見る (同時に作っても超えない)。
  const written = await env.DB.prepare(
    `INSERT INTO collection_shares
       (id, uid, scope_kind, brand_id, show_name, collected, total, performed_collected, performed_total, uncollected, body, created_at)
     SELECT ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?
      WHERE (SELECT COUNT(*) FROM collection_shares WHERE uid = ?) < ?`
  )
    .bind(
      row.id, user.uid, row.scope_kind, row.brand_id, row.show_name, row.collected, row.total,
      row.performed_collected, row.performed_total, row.uncollected,
      JSON.stringify({ performed: s.performed, unperformed: s.unperformed }), row.created_at,
      user.uid, MAX_SHARES
    )
    .run();
  if (!written.meta.changes) return error("too many shares", 409);
  return json(link(row), 201, PRIVATE);
}

async function myShares(ctx: RouteContext, { user }: { user: AuthUser }): Promise<Response> {
  const { results } = await ctx.env.DB.prepare(
    `SELECT id, scope_kind, brand_id, show_name, collected, total, performed_collected, performed_total, uncollected, created_at
       FROM collection_shares WHERE uid = ? ORDER BY created_at DESC, id LIMIT ?`
  )
    .bind(user.uid, MAX_SHARES)
    .all<Omit<Row, "body" | "uid">>();
  return ctx.json({ shares: (results ?? []).map(link) }, 200, PRIVATE);
}

async function deleteShare(ctx: RouteContext, { user, id }: { user: AuthUser; id: string }): Promise<Response> {
  const r = await ctx.env.DB.prepare("DELETE FROM collection_shares WHERE id = ? AND uid = ?").bind(id, user.uid).run();
  return r.meta.changes ? ctx.json({ ok: true }, 200, PRIVATE) : ctx.error("not found", 404);
}

async function readShare(ctx: RouteContext, { id }: { id: string }): Promise<Response> {
  const { env, json, error } = ctx;
  const row = await env.DB.prepare(
    `SELECT s.*, u.display_name AS name FROM collection_shares s
       JOIN users u ON u.id = s.uid AND u.is_banned = 0 WHERE s.id = ?`
  )
    .bind(id)
    .first<Row & { name: string | null }>();
  if (!row) return error("not found", 404);
  const { performed, unperformed } = JSON.parse(row.body) as Pick<ShareInput, "performed" | "unperformed">;
  const ids = [...performed.map((p) => p[0]), ...unperformed];
  const chunks: string[][] = [];
  for (let i = 0; i < ids.length; i += CARD_CHUNK) chunks.push(ids.slice(i, i + CARD_CHUNK));
  const cards = new Map(
    (await Promise.all(chunks.map((c) => loadCards(env.MASTER_DB, c.map((sid) => ({ kind: "song", id: sid })))))).flatMap((m) => [...m])
  );
  const song = (sid: string) => {
    const c = cards.get(`song:${sid}`);
    // マスタから消えた曲は出さない。
    return c ? { title: c.title, singer: c.singer ?? null, path: c.path, themeKey: c.themeKey, artworkUrl: c.artworkUrl ?? null } : null;
  };
  return json(
    {
      scopeKind: row.scope_kind,
      brandId: row.brand_id,
      name: row.show_name === 1 ? row.name : null,
      date: jstDay(row.created_at),
      collected: row.collected,
      total: row.total,
      performedCollected: row.performed_collected,
      performedTotal: row.performed_total,
      performed: performed.flatMap(([sid, count, frequency]) => {
        const c = song(sid);
        return c ? [{ ...c, count, frequency }] : [];
      }),
      unperformed: unperformed.flatMap((sid) => song(sid) ?? []),
    },
    200,
    // 消したらすぐ見られなくなるように、ここではキャッシュさせない (Web の Worker が 1 分だけ置く)。
    { "Cache-Control": "no-store" }
  );
}

export const collectionSharesRoutes: readonly Route[] = [
  { method: "POST", path: "/me/collection-shares", handler: guarded(authUser)(createShare) },
  { method: "GET", path: "/me/collection-shares", handler: guarded(authUser)(myShares) },
  { method: "DELETE", path: "/me/collection-shares/:id", handler: guarded(authUser, pathParam("id", "id"))(deleteShare) },
  { method: "GET", path: "/collection-shares/:id", handler: guarded(pathParam("id", "id"))(readShare) },
];

/** 退会で消す行。 */
export const collectionSharesAccountDeletionStatements = (db: D1Database, uid: string) => [
  db.prepare("DELETE FROM collection_shares WHERE uid = ?").bind(uid),
];
