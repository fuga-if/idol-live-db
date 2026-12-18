// routing.ts — ルート表 (パス + ハンドラ) を Hono の app に登録する。
//
// 公開データ API は GET (と HEAD・OPTIONS) だけなので、ルート表は method を持たない。
// app.get で登録し、HEAD は Hono が GET のルートに回して本文を落とす。OPTIONS と
// それ以外の method は app.ts の入口で、ルートを照らす前に返す。
//
// 移行前と変えないための決めごと:
//   - 照合のパスは空のセグメントを捨てた生の pathname (HONO_OPTIONS.getPath)。
//     /v1/meta/ と /v1//meta は /v1/meta に当たる。
//   - パラメータはデコードしない生のセグメントで渡す。ハンドラの前段で
//     decodeURIComponent し、壊れた符号化は 400、%2F を含む id は 1 つの id として引く。
//     c.req.param() はデコード済みで、壊れた符号化でも例外を投げないので使わない。

import type { Hono } from "hono";
import type { HonoOptions } from "hono/hono-base";
import type { Deps, Env } from "./env";
import type { RouteDoc } from "./route_doc";

export type AppEnv = { Bindings: Env; Variables: { route: RouteContext } };

/**
 * Hono の app の設定。app.ts と、ルート表を直接試すテストで揃える。
 * strict: 末尾のスラッシュを区別する。既定に頼らず明示する (末尾のスラッシュは getPath で落とす)。
 * getPath: 照合に使うパス。空のセグメントを捨て、percent-encoding はデコードせずに残す。
 */
export const HONO_OPTIONS = {
  strict: true,
  getPath: (request: Request) => normalizePath(new URL(request.url).pathname),
} satisfies HonoOptions<AppEnv>;

/** `/v1//idols/a/` → `/v1/idols/a`。移行前の parseRoute と同じく空のセグメントを捨てる。 */
export function normalizePath(pathname: string): string {
  return "/" + pathname.split("/").filter((p) => p !== "").join("/");
}

/** ルートが受け取るもの。Hono の Context は渡さない。 */
export interface RouteContext {
  request: Request;
  env: Env;
  deps: Deps;
  url: URL;
  /** 照合に使ったパス (normalizePath 済み、デコードしていない) */
  path: string;
  waitUntil: (promise: Promise<unknown>) => void;
}

/** 生のパスパラメータ (デコードしていない)。名前はパスの `:name` の部分。 */
export type RawParams = Record<string, string>;

export type RouteHandler = (ctx: RouteContext, params: RawParams) => Promise<Response> | Response;

export interface Route {
  /** Hono のパス。パラメータは `:name` (1 セグメント)。 */
  path: string;
  handler: RouteHandler;
  /** API の説明 (OpenAPI の spec の元)。無いルートは spec に出ないだけで、動きは変わらない。 */
  doc?: RouteDoc;
}

/**
 * ハンドラの前段の確認 (パスの値のデコード・クエリの確かめ)。通すならハンドラに渡す値、
 * 止めるならそのまま返す応答 (400)。どれも routes/steps.ts にある。
 */
export type Step<T extends object> = ((ctx: RouteContext, params: RawParams) => Promise<T | Response> | T | Response) & {
  /** spec に書くこと (パスの値)。test/support/openapi.ts が読む。 */
  doc?: StepDoc;
};

export type StepDoc = { pathParam: string };

/** 前段の列が渡す値をまとめた型 (前から順に足す)。 */
export type StepVars<S extends readonly unknown[]> = S extends readonly [infer F, ...infer R]
  ? StepOut<F> & StepVars<R>
  : unknown;
type StepOut<F> = F extends (...args: never[]) => infer R ? Exclude<Awaited<R>, Response> : never;

/**
 * 前段の確認を、書いた順に走らせてからハンドラを呼ぶ。どれかが応答を返したらそこで止める。
 * 前段は D1 を読まない (400 はキャッシュと D1 より前に返す)。
 *
 *   handler: guarded(pathId("id"))((ctx, { id }) => ...)
 *
 * 2 段に分けてあるのは、前段の列とハンドラを 1 回の呼び出しで渡すと、TypeScript が
 * ハンドラに渡す値の型を推論できないため (imas-live-api と同じ)。
 */
export function guarded<const S extends readonly Step<object>[]>(...steps: S) {
  return (
    handler: (ctx: RouteContext, vars: StepVars<S>, params: RawParams) => Promise<Response> | Response
  ): GuardedHandler =>
    Object.assign(
      async (ctx: RouteContext, params: RawParams) => {
        const vars: Record<string, unknown> = {};
        for (const step of steps) {
          const out = await step(ctx, params);
          if (out instanceof Response) return out;
          Object.assign(vars, out);
        }
        return handler(ctx, vars as StepVars<S>, params);
      },
      { steps }
    );
}

/** guarded が返すハンドラ。前段の列を spec のために持っている。 */
export type GuardedHandler = RouteHandler & { steps: readonly Step<object>[] };

/** パスのパターンと実際のパスをセグメントごとに突き合わせて、生のパラメータを取り出す。 */
export function rawParams(pattern: string, path: string): RawParams {
  const names = pattern.split("/");
  const values = path.split("/");
  const params: RawParams = {};
  for (let i = 0; i < names.length; i++) {
    if (names[i].startsWith(":")) params[names[i].slice(1)] = values[i];
  }
  return params;
}

export function registerRoutes(app: Hono<AppEnv>, routes: readonly Route[]): void {
  for (const route of routes) {
    app.get(route.path, (c) => {
      const ctx = c.get("route");
      return route.handler(ctx, rawParams(route.path, ctx.path));
    });
  }
}
