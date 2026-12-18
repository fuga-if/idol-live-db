// route_doc.ts — ルート表に添える API の説明 (OpenAPI の spec の元)。
//
// spec はテストで作る (test/openapi.test.ts が openapi.json に書き出し、ずれていたら落ちる)。
// 本番の Worker は spec を作らないので、ここで使うのは valibot のスキーマだけ。
// spec を作る hono-openapi と @valibot/to-json-schema は devDependencies にあり、バンドルに入らない。
//
// スキーマは応答の形の宣言で、本番では応答も要求も検証しない (400 の文言を変えないため)。
// 代わりにテストの get が、説明のあるルートの応答をスキーマに照らす (test/support/openapi.ts)。
//
// 照らし方は 2 通り:
//   - Worker が組む応答 (一覧・meta・sync-digest・エラー) は v.object。宣言に無いキーも落とす。
//   - imas-core が組む文書 (idol・song・unit・facts) は v.looseObject。キーの正は imas-core の
//     agent::tools::publish で、ここは主なキーだけを宣言する (知らないキーは通す)。
//     同じ質問に MCP・アプリと違う答えを出さないため、文書の形をここで二重に定義しない。

import * as v from "valibot";

export type Schema = v.GenericSchema;

export interface ResponseDoc {
  description: string;
  /** JSON の本文。無ければ本文の形は書かない (照らさない)。 */
  schema?: Schema;
}

export interface RouteDoc {
  summary: string;
  description?: string;
  /** spec の tags。 */
  tags: readonly string[];
  /** クエリの値。値はどれも文字列で届くので、schema は文字列の形を書く。 */
  query?: Readonly<Record<string, { description: string; schema: Schema; required?: boolean }>>;
  responses: Readonly<Record<number, ResponseDoc>>;
}

/** `{"error":{"code","message"}}` (responders.ts の fail)。 */
export const ErrorBody = v.object({
  error: v.object({ code: v.string(), message: v.string() }),
});

/** よく使う失敗の応答。 */
export const errors = {
  badRequest: { description: "パスの値・引数が不正 (D1 に行く前に返す)", schema: ErrorBody },
  notFound: { description: "その id の文書が無い (60 秒キャッシュする)", schema: ErrorBody },
  rateLimited: { description: "キャッシュに当たらない要求が IP ごとの上限 (60 回/分) を超えた。Retry-After つき", schema: ErrorBody },
  unavailable: { description: "データベースを読めない (未同期・D1 の無料枠の超過など)", schema: ErrorBody },
} satisfies Record<string, ResponseDoc>;

/** どのルートにも付く失敗 (文書の無い 404 と 400 はルートごと)。 */
export const commonErrors = { 429: errors.rateLimited, 503: errors.unavailable } as const;

/** 文書の中のブランドの参照 (imas-core `brand_ref`)。 */
export const BrandRef = v.object({ id: v.string(), name: v.string(), short_name: v.string() });
