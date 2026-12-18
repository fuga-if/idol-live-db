import type { Hono } from "hono";
import { createApp, type AppEnv, type Env } from "./app";
import { fold } from "./fold";

let app: Hono<AppEnv> | undefined;

export default {
  fetch(request: Request, env: Env, ctx: ExecutionContext): Response | Promise<Response> {
    app ??= createApp({ fold, cache: (caches as unknown as { default: Cache }).default });
    return app.fetch(request, env, ctx);
  },
} satisfies ExportedHandler<Env>;
