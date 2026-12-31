// route_doc.ts — ルート表に添える API の説明 (OpenAPI の spec の元)。
//
// spec は `npm run openapi` で作り、openapi.json に書き出す (openapi/spec.ts)。
// ずれていたら test/openapi.node.test.ts が落ちる。
// 本番の Worker は spec を作らないので、ここで使うのは valibot のスキーマだけ。
// spec を作る hono-openapi と @valibot/to-json-schema は devDependencies にあり、バンドルに入らない。
//
// スキーマは応答の形の宣言で、本番では応答を検証しない。代わりにテストの callJson が、
// 説明のあるルートの応答をスキーマに照らす (test/support/openapi.ts)。宣言に無いキーも落とす。
//
// キーの名前は応答のまま (snake_case)。iOS は convertFromSnakeCase で読んでいるので、
// ここで camelCase に揃えてはいけない。

import * as v from "valibot";

export type Schema = v.GenericSchema;

export interface ResponseDoc {
  description: string;
  /** JSON の本文。無ければ本文の形は書かない (照らさない)。 */
  schema?: Schema;
  /** JSON でない本文の種類 (画像・HTML など)。 */
  contentType?: string;
}

export interface RouteDoc {
  summary: string;
  description?: string;
  /** spec の tags。画面や機能のまとまり。 */
  tags: readonly string[];
  /**
   * 運営だけが使える操作。公開する spec (openapi.json と /docs) に出さない。応答の照合はほかと同じに行う。
   * /admin/ のルートは、これを書かなくても出ない。
   */
  adminOnly?: true;
  /**
   * ログインの要否。前段 (steps.ts の authUser・optionalUser) で確かめるルートには書かない。
   * operator は、ログインか運用者トークン (X-Push-Token) のどちらか。
   */
  auth?: "required" | "optional" | "operator";
  /** パスの値の補足。書かなければ、ただの文字列として spec に出る。 */
  params?: Readonly<Record<string, { description?: string; schema?: Schema }>>;
  /** ヘッダ。前段 (steps.ts の deviceWrite) で確かめるものは書かない。 */
  headers?: Readonly<Record<string, { description: string; required?: boolean }>>;
  /** クエリの値。値はどれも文字列で届くので、schema は文字列の形を書く。 */
  query?: Readonly<Record<string, { description: string; schema: Schema; required?: boolean }>>;
  /** JSON の本文。 */
  body?: Schema;
  /** 本文を省いてよいか。 */
  bodyOptional?: true;
  /** JSON でない本文の種類 (画像のアップロード)。 */
  bodyContentTypes?: readonly string[];
  responses: Readonly<Record<number, ResponseDoc>>;
}

/** `{ "error": "..." }` (ctx.error の応答)。 */
export const ErrorBody = v.object({ error: v.string() });

/** 日次の枠が尽きたとき (ctx.rateLimitResponse の応答)。 */
export const RateLimitBody = v.object({
  error: v.literal("rate_limit_exceeded"),
  limit: v.number(),
  used: v.number(),
  reset_at: v.string(),
});

/** よく使う失敗の応答。 */
export const errors = {
  badRequest: { description: "パスの値・本文が不正", schema: ErrorBody },
  unauthorized: { description: "ログインしていない、または無効になったセッション", schema: ErrorBody },
  banned: { description: "BAN されたアカウント", schema: ErrorBody },
  rateLimited: { description: "日次の枠が尽きた", schema: RateLimitBody },
  adminOnly: { description: "運営ではない", schema: ErrorBody },
  ipLimited: { description: "IP の枠が尽きた", schema: ErrorBody },
  limited: { description: "IP の枠か日次の枠が尽きた、または数の上限", schema: v.union([RateLimitBody, ErrorBody]) },
} satisfies Record<string, ResponseDoc>;
