// app.ts — Hono の app。入口 (OPTIONS・method)・ルートの登録・404・500。
//
// 判断 (何を返すか) は持たない: 詳細は imas-core が組んだ文書 (D1 の docs.body) をそのまま返し、
// 一覧は索引行を名前と鍵だけの形にして返す (routes/*.ts)。費用の守りは served.ts。

import { Hono } from "hono";
import type { Deps, Env } from "./env";
import { CORS, MISS_CACHE, fail } from "./responders";
import { docsRoutes } from "./routes/docs";
import { listsRoutes } from "./routes/lists";
import { metaRoutes } from "./routes/meta";
import { HONO_OPTIONS, normalizePath, registerRoutes, type AppEnv, type Route } from "./routing";

export type { AppEnv } from "./routing";
export type { Deps, Env } from "./env";
export { resetMemo } from "./served";

/** 登録する全ルート (登録の順)。 */
export const routeTable: readonly Route[] = [...metaRoutes, ...docsRoutes, ...listsRoutes];

/** 本番は index.ts が isolate に 1 回だけ作る。テストは Deps を差し替えて作る。 */
export function createApp(deps: Deps): Hono<AppEnv> {
  const app = new Hono<AppEnv>(HONO_OPTIONS);

  // ルートを照らす前に method を見る (知らないパスでも OPTIONS は 204、POST は 405)。
  app.use("*", async (c, next) => {
    const request = c.req.raw;
    if (request.method === "OPTIONS") return new Response(null, { status: 204, headers: CORS });
    if (request.method !== "GET" && request.method !== "HEAD") {
      return fail(405, "method_not_allowed", "GET のみ受け付けます");
    }
    const url = new URL(request.url);
    const executionCtx = c.executionCtx;
    c.set("route", {
      request, env: c.env, deps, url, path: normalizePath(url.pathname),
      waitUntil: executionCtx.waitUntil.bind(executionCtx),
    });
    await next();
  });

  registerRoutes(app, routeTable);

  app.notFound(() => fail(404, "not_found", "知らないパスです。/v1/meta から辿れます", MISS_CACHE));

  // ハンドラの外で落ちたもの (キャッシュの読み書きなど)。エラー文は応答に出さない。
  app.onError((e) => {
    console.error("route_failed", e instanceof Error ? { message: e.message, stack: e.stack } : String(e));
    return fail(500, "internal_error", "内部のエラーです");
  });
  return app;
}

/** テスト用の入口。本番は index.ts の app.fetch。 */
export function handle(request: Request, env: Env, ctx: ExecutionContext, deps: Deps): Promise<Response> {
  return Promise.resolve(createApp(deps).fetch(request, env, ctx));
}
