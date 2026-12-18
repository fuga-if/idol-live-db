// /v1/{idols,songs,units}/:id と /v1/idols/:id/facts — imas-core が組んだ文書を 1 行返す。

import { SQL_DOC } from "../queries";
import { MISS_CACHE, OK_CACHE, fail, json } from "../responders";
import type { Env } from "../env";
import type { Route } from "../routing";
import { served } from "../served";

const ID_MAX = 200;

export async function docResponse(env: Env, kind: string, id: string): Promise<Response> {
  const row = await env.DB.prepare(SQL_DOC).bind(kind, id).first<{ body: string }>();
  if (!row) return fail(404, "not_found", `${kind} ${id} は見つかりません`, MISS_CACHE);
  return json(200, row.body, OK_CACHE);
}

/** 生のセグメントの id をデコードして確かめる。だめなら 400 の文言。 */
function decodeId(raw: string): { id: string } | { message: string } {
  let id: string;
  try {
    id = decodeURIComponent(raw);
  } catch {
    return { message: "id の percent-encoding が壊れています" };
  }
  if (id.length === 0 || id.length > ID_MAX) return { message: "id が不正です" };
  return { id };
}

/** 文書の 1 行を返すルート。docKind は D1 の docs.kind、base は応答とキャッシュの鍵のパス。 */
function docRoute(path: string, docKind: string, key: (id: string) => string): Route {
  return {
    path,
    handler: (ctx, params) => {
      const d = decodeId(params.id);
      if ("message" in d) return fail(400, "bad_request", d.message);
      return served(ctx, key(encodeURIComponent(d.id)), () => docResponse(ctx.env, docKind, d.id));
    },
  };
}

export const docsRoutes: readonly Route[] = [
  docRoute("/v1/idols/:id", "idol", (id) => `/v1/idols/${id}`),
  docRoute("/v1/songs/:id", "song", (id) => `/v1/songs/${id}`),
  docRoute("/v1/units/:id", "unit", (id) => `/v1/units/${id}`),
  // アイドルの項目の束。同期のときに組んだ文書を 1 行返すだけ。曲とユニットには無い。
  docRoute("/v1/idols/:id/facts", "facts", (id) => `/v1/idols/${id}/facts`),
];
