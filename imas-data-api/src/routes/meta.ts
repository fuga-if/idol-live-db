// /v1/meta・/v1/sync-digest・/v1/brands — 引数の無い 1 行もの。

import { SQL_META } from "../queries";
import { OK_CACHE, json } from "../responders";
import * as v from "valibot";
import { commonErrors, errors } from "../route_doc";
import type { Route } from "../routing";
import { served } from "../served";
import { docResponse } from "./docs";

/** meta のキーの接頭辞。正は imas-core `sync_planning::SYNC_DIGEST_META_PREFIX`。 */
const SYNC_DIGEST_PREFIX = "sync_digest:";

/** meta 表の値はどれも文字列 (件数も)。キーの正は imas-core `web_export::data_api`。 */
const MetaBody = v.object({
  api_version: v.optional(v.string()),
  schema_version: v.optional(v.pipe(v.string(), v.description("文書の schema_version (数字の文字列)"))),
  version: v.pipe(v.string(), v.description("同期の版 (日付 + 中身の指紋)。中身が変わると変わる")),
  generated_at: v.pipe(v.string(), v.description("書き出しの日時 (ISO 8601)")),
  idol_count: v.optional(v.string()),
  song_count: v.optional(v.string()),
  unit_count: v.optional(v.string()),
  source_hash: v.optional(v.string()),
  credits: v.optional(v.pipe(v.string(), v.description("データの出典の表記"))),
});

const SyncDigestBody = v.object({
  generated_at: v.nullable(v.string()),
  digests: v.pipe(
    v.record(v.string(), v.string()),
    v.description("レコードタイプ (Song・Show…) ごとの ID 一覧のダイジェスト (imas-core sync_planning::ids_digest)")
  ),
});

/** ブランド一覧の文書 (imas-core `brands_document`)。 */
const BrandsBody = v.object({
  schema_version: v.number(),
  brands: v.array(
    v.object({ id: v.string(), name: v.string(), short_name: v.string(), color: v.optional(v.string()) })
  ),
});

export const metaRoutes: readonly Route[] = [
  {
    path: "/v1/meta",
    doc: {
      summary: "同期の版・件数・クレジット",
      tags: ["meta"],
      responses: { 200: { description: "meta", schema: MetaBody }, ...commonErrors },
    },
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
    doc: {
      summary: "アプリのフル同期用のダイジェスト",
      description: "手元の ID 一覧と一致した型は全件取得を省ける。/v1/meta には出さない。",
      tags: ["meta"],
      responses: { 200: { description: "型ごとのダイジェスト", schema: SyncDigestBody }, ...commonErrors },
    },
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
    doc: {
      summary: "ブランド一覧",
      tags: ["brands"],
      responses: { 200: { description: "並び順どおりのブランド", schema: BrandsBody }, 404: errors.notFound, ...commonErrors },
    },
    handler: (ctx) => served(ctx, "/v1/brands", () => docResponse(ctx.env, "brands", "all")),
  },
];
