// /v1/{idols,songs,units} — 一覧・検索。索引行を名前と鍵だけの形にして返す。

import * as v from "valibot";
import { DEFAULT_LIMIT, MAX_LIMIT, buildList, type ListKind } from "../queries";
import { commonErrors, errors, type RouteDoc, type Schema } from "../route_doc";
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

const path = (plural: string) => v.pipe(v.string(), v.description(`詳細のパス (/v1/${plural}/<percent-encode した id>)`));

const ITEM: Record<ListKind, Schema> = {
  idol: v.object({
    id: v.string(), name: v.string(), kana: v.optional(v.string()), brand_id: v.optional(v.string()),
    is_external: v.optional(v.literal(true)), path: path("idols"),
  }),
  song: v.object({
    id: v.string(), title: v.string(), kana: v.optional(v.string()), brand_id: v.optional(v.string()),
    release_date: v.optional(v.string()), path: path("songs"),
  }),
  unit: v.object({
    id: v.string(), name: v.string(), kana: v.optional(v.string()), brand_id: v.optional(v.string()),
    is_permanent: v.boolean(), path: path("units"),
  }),
};

const digits = v.pipe(v.string(), v.regex(/^\d{1,9}$/));

function listDoc(kind: ListKind, plural: string, label: string): RouteDoc {
  return {
    summary: `${label}の一覧・検索`,
    description:
      "キーセット方式のページング。続きは next_cursor を cursor に渡す。総数は返さない。" +
      (kind === "song" ? " idol はそのアイドルの持ち歌 (原唱 + ユニット名義) で、q とは併用できない。" : ""),
    tags: [plural],
    query: {
      q: {
        description: "畳んだ語の前方一致 (大文字小文字・ひらがな/カタカナを吸収。名前・よみ・別名のどれでも)",
        schema: v.pipe(v.string(), v.maxLength(64)),
      },
      brand: { description: "ブランドの id (ml・cg…)", schema: v.pipe(v.string(), v.regex(/^[a-z0-9_]{1,32}$/)) },
      ...(kind === "song"
        ? { idol: { description: "アイドルの id。その子の持ち歌", schema: v.pipe(v.string(), v.maxLength(200)) } }
        : {}),
      limit: { description: `1 ページの件数 (1〜${MAX_LIMIT}、既定 ${DEFAULT_LIMIT})`, schema: digits },
      cursor: { description: "前のページの next_cursor", schema: digits },
    },
    responses: {
      200: {
        description: "1 ページ",
        schema: v.object({ items: v.array(ITEM[kind]), next_cursor: v.nullable(v.number()) }),
      },
      400: errors.badRequest,
      ...commonErrors,
    },
  };
}

function listRoute(kind: ListKind, plural: string, label: string): Route {
  return {
    path: `/v1/${plural}`,
    doc: listDoc(kind, plural, label),
    handler: guarded(listQuery(kind))((ctx, { query }) =>
      served(ctx, cacheKey(plural, query), () => runList(ctx, kind, plural, query))
    ),
  };
}

export const listsRoutes: readonly Route[] = [
  listRoute("idol", "idols", "アイドル"),
  listRoute("song", "songs", "曲"),
  listRoute("unit", "units", "ユニット"),
];
