// /v1/{idols,songs,units} — 一覧・検索。索引行を名前と鍵だけの形にして返す。

import { DEFAULT_LIMIT, MAX_LIMIT, buildList, type ListKind } from "../queries";
import { OK_CACHE, fail, json } from "../responders";
import type { Route, RouteContext } from "../routing";
import { served } from "../served";

const ID_MAX = 200;
const BRAND_RE = /^[a-z0-9_]{1,32}$/;

interface ListQuery {
  q?: string;
  brand?: string;
  idol?: string;
  limit: number;
  cursor: number;
}

/** 引数を確かめる。だめなら 400 の文言。 */
function parseQuery(kind: ListKind, p: URLSearchParams): ListQuery | string {
  const allowed = new Set(["q", "brand", "limit", "cursor", ...(kind === "song" ? ["idol"] : [])]);
  for (const k of p.keys()) {
    if (!allowed.has(k)) return `知らない引数: ${k} (使えるのは ${[...allowed].join(" / ")})`;
  }
  const num = (name: string, def: number, min: number, max: number): number | string => {
    const raw = p.get(name);
    if (raw === null || raw === "") return def;
    if (!/^\d{1,9}$/.test(raw)) return `${name} は整数です`;
    const n = Number(raw);
    return n < min || n > max ? `${name} は ${min}〜${max} です` : n;
  };
  const limit = num("limit", DEFAULT_LIMIT, 1, MAX_LIMIT);
  if (typeof limit === "string") return limit;
  const cursor = num("cursor", 0, 0, 999_999_999);
  if (typeof cursor === "string") return cursor;
  const brand = p.get("brand") || undefined;
  if (brand !== undefined && !BRAND_RE.test(brand)) return "brand が不正です";
  const idol = p.get("idol") || undefined;
  if (idol !== undefined && idol.length > ID_MAX) return "idol が不正です";
  const q = p.get("q") || undefined;
  if (q !== undefined && q.length > 64) return "q は 64 文字までです";
  if (q !== undefined && idol !== undefined) return "q と idol は同時に使えません";
  return { q, brand, idol, limit, cursor };
}

/** キャッシュの鍵。引数の並びと既定値の有無が違っても同じ鍵になる。 */
function cacheKey(plural: string, q: ListQuery): string {
  return `/v1/${plural}?` + [
    ["brand", q.brand], ["cursor", q.cursor === 0 ? undefined : String(q.cursor)], ["idol", q.idol],
    ["limit", q.limit === DEFAULT_LIMIT ? undefined : String(q.limit)], ["q", q.q],
  ]
    .filter(([, v]) => v !== undefined)
    .map(([k, v]) => `${k}=${encodeURIComponent(v as string)}`)
    .join("&");
}

async function runList(ctx: RouteContext, kind: ListKind, plural: string, query: ListQuery): Promise<Response> {
  const prefix = query.q === undefined ? undefined : ctx.deps.fold(query.q);
  if (prefix === "") return fail(400, "bad_request", "q が空になります");
  const built = buildList({
    kind, prefix, brand: query.brand, idol: query.idol, cursor: query.cursor, limit: query.limit,
  });
  const { results } = await ctx.env.DB.prepare(built.sql).bind(...built.binds).all<Record<string, unknown>>();
  const more = results.length > query.limit;
  const page = results.slice(0, query.limit);
  const items = page.map((r) => item(kind, plural, r));
  const next = more ? (page[page.length - 1].ord as number) : null;
  return json(200, { items, next_cursor: next }, OK_CACHE);
}

function item(kind: ListKind, plural: string, r: Record<string, unknown>): Record<string, unknown> {
  const out: Record<string, unknown> = { id: r.id };
  if (kind === "song") out.title = r.title;
  else out.name = r.name;
  if (r.name_kana ?? r.title_kana) out.kana = r.name_kana ?? r.title_kana;
  if (r.brand_id) out.brand_id = r.brand_id;
  if (kind === "idol" && r.is_external) out.is_external = true;
  if (kind === "unit") out.is_permanent = Boolean(r.is_permanent);
  if (kind === "song" && r.release_date) out.release_date = r.release_date;
  out.path = `/v1/${plural}/${encodeURIComponent(String(r.id))}`;
  return out;
}

function listRoute(kind: ListKind, plural: string): Route {
  return {
    path: `/v1/${plural}`,
    handler: (ctx) => {
      const query = parseQuery(kind, ctx.url.searchParams);
      if (typeof query === "string") return fail(400, "bad_request", query);
      return served(ctx, cacheKey(plural, query), () => runList(ctx, kind, plural, query));
    },
  };
}

export const listsRoutes: readonly Route[] = [
  listRoute("idol", "idols"),
  listRoute("song", "songs"),
  listRoute("unit", "units"),
];
