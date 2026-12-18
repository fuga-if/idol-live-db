// /v1/{idols,songs,units}/:id と /v1/idols/:id/facts — imas-core が組んだ文書を 1 行返す。

import { SQL_DOC } from "../queries";
import { MISS_CACHE, OK_CACHE, fail, json } from "../responders";
import type { Env } from "../env";
import { guarded, type Route } from "../routing";
import { served } from "../served";
import { pathId } from "./steps";

export async function docResponse(env: Env, kind: string, id: string): Promise<Response> {
  const row = await env.DB.prepare(SQL_DOC).bind(kind, id).first<{ body: string }>();
  if (!row) return fail(404, "not_found", `${kind} ${id} は見つかりません`, MISS_CACHE);
  return json(200, row.body, OK_CACHE);
}

/**
 * 文書の 1 行を返すルート。docKind は D1 の docs.kind。キャッシュの鍵はパスの :id を
 * 符号化し直したもの (同じ id なら符号化の揺れがあっても同じ鍵)。
 */
function docRoute(path: string, docKind: string): Route {
  return {
    path,
    handler: guarded(pathId("id"))((ctx, { id }) =>
      served(ctx, path.replace(":id", encodeURIComponent(id)), () => docResponse(ctx.env, docKind, id))
    ),
  };
}

export const docsRoutes: readonly Route[] = [
  docRoute("/v1/idols/:id", "idol"),
  docRoute("/v1/songs/:id", "song"),
  docRoute("/v1/units/:id", "unit"),
  // アイドルの項目の束。同期のときに組んだ文書を 1 行返すだけ。曲とユニットには無い。
  docRoute("/v1/idols/:id/facts", "facts"),
];
