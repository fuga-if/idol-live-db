// /v1/{idols,songs,units}/:id と /v1/idols/:id/facts — imas-core が組んだ文書を 1 行返す。

import { SQL_DOC } from "../queries";
import { MISS_CACHE, OK_CACHE, fail, json } from "../responders";
import type { Env } from "../env";
import * as v from "valibot";
import { BrandRef, commonErrors, errors, type RouteDoc, type Schema } from "../route_doc";
import { guarded, type Route } from "../routing";
import { served } from "../served";
import { pathId } from "./steps";

export async function docResponse(env: Env, kind: string, id: string): Promise<Response> {
  const row = await env.DB.prepare(SQL_DOC).bind(kind, id).first<{ body: string }>();
  if (!row) return fail(404, "not_found", `${kind} ${id} は見つかりません`, MISS_CACHE);
  return json(200, row.body, OK_CACHE);
}

// 文書の形。キーの正は imas-core (agent::tools::publish)。ここは主なキーだけ (route_doc.ts の冒頭)。
// 値が無い項目はキーごと無い (null を返さない)。

const IdolDoc = v.looseObject({
  schema_version: v.number(),
  id: v.string(),
  name: v.string(),
  name_kana: v.optional(v.string()),
  brand: v.optional(BrandRef),
  units: v.optional(v.array(v.looseObject({ id: v.string(), name: v.string(), is_permanent: v.boolean() }))),
  original: v.optional(v.array(v.looseObject({ id: v.string(), title: v.string() }))),
  performed: v.optional(v.array(v.looseObject({ id: v.string(), title: v.string(), perform_count: v.number() }))),
  shows: v.optional(v.array(v.looseObject({ show_id: v.string(), date: v.string() }))),
});

const FactsDoc = v.looseObject({
  schema_version: v.number(),
  id: v.string(),
  name: v.string(),
  categories: v.pipe(
    v.record(v.string(), v.unknown()),
    v.description("カテゴリ (profile・appearance…) ごとの項目。値ごとに出どころ (source)。docs/ARCHITECTURE-facets.md")
  ),
});

const SongDoc = v.looseObject({
  schema_version: v.number(),
  id: v.string(),
  title: v.string(),
  title_kana: v.optional(v.string()),
  brand: v.optional(BrandRef),
  release_date: v.optional(v.string()),
});

/** ユニットの文書 (imas-core `unit_document`)。Worker の外で組むが、キーは全部わかっている。 */
const UnitDoc = v.object({
  schema_version: v.number(),
  id: v.string(),
  name: v.string(),
  name_kana: v.optional(v.string()),
  name_alt: v.optional(v.string()),
  is_permanent: v.boolean(),
  brand: v.optional(BrandRef),
  member_count: v.number(),
  members: v.array(v.object({ id: v.string(), name: v.string() })),
  song_count: v.number(),
  songs: v.array(v.object({ id: v.string(), title: v.string(), release_date: v.optional(v.string()) })),
});

function docDoc(summary: string, tag: string, schema: Schema, description?: string): RouteDoc {
  return {
    summary,
    ...(description ? { description } : {}),
    tags: [tag],
    responses: {
      200: { description: "文書", schema },
      400: errors.badRequest,
      404: errors.notFound,
      ...commonErrors,
    },
  };
}

/**
 * 文書の 1 行を返すルート。docKind は D1 の docs.kind。キャッシュの鍵はパスの :id を
 * 符号化し直したもの (同じ id なら符号化の揺れがあっても同じ鍵)。
 */
function docRoute(path: string, docKind: string, doc: RouteDoc): Route {
  return {
    path,
    doc,
    handler: guarded(pathId("id"))((ctx, { id }) =>
      served(ctx, path.replace(":id", encodeURIComponent(id)), () => docResponse(ctx.env, docKind, id))
    ),
  };
}

export const docsRoutes: readonly Route[] = [
  docRoute("/v1/idols/:id", "idol", docDoc(
    "アイドルの文書", "idols", IdolDoc,
    "プロフィール・ユニット・持ち歌 (全件)・ライブで歌った曲 (上位 50)・出演公演 (上位 30)・話し方。" +
      "切ったときは *_truncated と *_total。id は percent-encode する。"
  )),
  docRoute("/v1/songs/:id", "song", docDoc("曲の文書", "songs", SongDoc)),
  docRoute("/v1/units/:id", "unit", docDoc("ユニットの文書 (メンバー・持ち曲)", "units", UnitDoc)),
  // アイドルの項目の束。同期のときに組んだ文書を 1 行返すだけ。曲とユニットには無い。
  docRoute("/v1/idols/:id/facts", "facts", docDoc(
    "アイドルの項目の束", "idols", FactsDoc,
    "年齢帯・髪型・一人称・代表曲など。値ごとに出どころ。docs/ARCHITECTURE-facets.md"
  )),
];
