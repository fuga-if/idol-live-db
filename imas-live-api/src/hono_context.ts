// hono_context.ts — Hono の Context から、ルートが受け取る RouteContext を作る。
//
// ルートの中身 (routes/*.ts) は RouteContext だけを見る。Hono の Context をルートに
// 直接渡さないのは、応答の作り方 (charset の表記・statusText) と本文の読み方を
// 移行前と 1 ビットも変えないため。
//   - request は c.req.raw をそのまま渡す。本文を読むのはルートの 1 回だけ (c.req.json() と
//     両方を呼ぶと 2 回目が TypeError になる)。internalReads (WeakSet) も同じ Request で引く。
//   - 応答は makeResponders の生 Response。c.json() は Content-Type の表記が変わりうる。
//   - waitUntil は c.executionCtx から取る。実 Worker では app.fetch の第 3 引数が必ずある。

import type { Context } from "hono";
import type { Env } from "./env";
import { makeResponders } from "./responders";
import type { RouteContext } from "./routes/context";

export type AppEnv = { Bindings: Env; Variables: { route: RouteContext } };

export function toRouteContext(c: Context<AppEnv>): RouteContext {
  const request = c.req.raw;
  const env = c.env;
  const url = new URL(request.url);
  const { json, error, rateLimitResponse, rateLimitSimple } = makeResponders(request, env);
  const executionCtx = c.executionCtx;
  return {
    request, env, url, path: url.pathname, requestId: crypto.randomUUID(),
    json, error, rateLimitResponse, rateLimitSimple,
    waitUntil: executionCtx.waitUntil.bind(executionCtx),
  };
}
