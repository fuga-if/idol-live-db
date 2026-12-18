// /v1/{idols,songs,units} — 一覧・検索。索引行を名前と鍵だけの形にして返す。

import { DEFAULT_LIMIT, buildList, type ListKind } from "../queries";
import { OK_CACHE, fail, json } from "../responders";
import { guarded, type Route, type RouteContext } from "../routing";
import { served } from "../served";
import { listQuery, type ListQuery } from "./steps";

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
    handler: guarded(listQuery(kind))((ctx, { query }) =>
      served(ctx, cacheKey(plural, query), () => runList(ctx, kind, plural, query))
    ),
  };
}

export const listsRoutes: readonly Route[] = [
  listRoute("idol", "idols"),
  listRoute("song", "songs"),
  listRoute("unit", "units"),
];
