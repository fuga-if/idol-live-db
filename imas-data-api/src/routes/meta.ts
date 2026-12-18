// /v1/meta・/v1/sync-digest・/v1/brands — 引数の無い 1 行もの。

import { SQL_META } from "../queries";
import { OK_CACHE, json } from "../responders";
import type { Route } from "../routing";
import { served } from "../served";
import { docResponse } from "./docs";

/** meta のキーの接頭辞。正は imas-core `sync_planning::SYNC_DIGEST_META_PREFIX`。 */
const SYNC_DIGEST_PREFIX = "sync_digest:";

export const metaRoutes: readonly Route[] = [
  {
    path: "/v1/meta",
    handler: (ctx) =>
      served(ctx, "/v1/meta", async () => {
        const { results } = await ctx.env.DB.prepare(SQL_META).all<{ key: string; value: string }>();
        // 同期のダイジェストはアプリの内部用なので、外向けの meta には混ぜない。
        const visible = results.filter((r) => !r.key.startsWith(SYNC_DIGEST_PREFIX));
        return json(200, Object.fromEntries(visible.map((r) => [r.key, r.value])), OK_CACHE);
      }),
  },
  {
    path: "/v1/sync-digest",
    // アプリのフル同期用。レコードタイプごとの ID 一覧のダイジェスト (imas-core の
    // sync_planning::ids_digest が作った値。書き出し時に meta に入る)。アプリは手元の
    // ID 一覧から同じ関数で作った値と突き合わせ、一致した型の全件取得を省く。
    handler: (ctx) =>
      served(ctx, "/v1/sync-digest", async () => {
        const { results } = await ctx.env.DB.prepare(SQL_META).all<{ key: string; value: string }>();
        const digests: Record<string, string> = {};
        let generatedAt: string | null = null;
        for (const r of results) {
          if (r.key.startsWith(SYNC_DIGEST_PREFIX)) digests[r.key.slice(SYNC_DIGEST_PREFIX.length)] = r.value;
          else if (r.key === "generated_at") generatedAt = r.value;
        }
        return json(200, { generated_at: generatedAt, digests }, OK_CACHE);
      }),
  },
  {
    path: "/v1/brands",
    handler: (ctx) => served(ctx, "/v1/brands", () => docResponse(ctx.env, "brands", "all")),
  },
];
