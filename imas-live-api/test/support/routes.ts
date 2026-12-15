// test/support/routes.ts — ルート表を、テストが組み立てた RouteContext で直接試す。
//
// 入口 (index.ts) を通さず、スタブの D1 を入れた RouteContext でルートを呼びたいテスト用。
// 本番と同じ設定 (HONO_OPTIONS) の Hono にルート表だけを載せて振り分けるので、
// パスと method の照合は本番と同じになる。どのルートも応答しなければ null。

import { Hono } from "hono";
import type { AppEnv } from "../../src/hono_context";
import type { RouteContext } from "../../src/routes/context";
import { HONO_OPTIONS, registerRoutes, type Route } from "../../src/routing";

const MISS = "X-Test-Route-Miss";

export async function routeWith(routes: readonly Route[], ctx: RouteContext): Promise<Response | null> {
  const app = new Hono<AppEnv>(HONO_OPTIONS);
  app.use("*", async (c, next) => {
    c.set("route", ctx);
    await next();
  });
  registerRoutes(app, routes);
  app.notFound(() => new Response(null, { status: 404, headers: { [MISS]: "1" } }));
  const executionCtx = {
    waitUntil: (p: Promise<unknown>) => ctx.waitUntil?.(p),
    passThroughOnException() {},
    props: {},
  } as unknown as ExecutionContext;
  const res = await app.fetch(ctx.request, ctx.env, executionCtx);
  return res.headers.get(MISS) ? null : res;
}
