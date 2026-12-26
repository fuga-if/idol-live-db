// docs.ts — API の説明の画面 (GET /docs の Swagger UI) と、その元の spec (GET /openapi.json)。
//
// spec はテストがルート表の説明から作った openapi.json をそのまま同梱する (route_doc.ts)。
// ここで作り直さないので、hono-openapi はバンドルに入らない。
//
// ルート表 (Route[]) には載せない。API ではないので spec にも parity の比較にも出さない。

import { swaggerUI } from "@hono/swagger-ui";
import type { Hono, MiddlewareHandler } from "hono";
import spec from "../openapi.json";
import { bytesToBase64, sha256, utf8 } from "./bytes";
import type { AppEnv } from "./hono_context";

/** CDN から読む swagger-ui-dist の版。固定しないと最新版が入り、確かめていない画面が出る。 */
const SWAGGER_UI_VERSION = "5.36.0";
const CDN = "https://cdn.jsdelivr.net/npm";

/** 接続先は、この spec を返した Worker 自身にする (手元の画面から本番を叩かない)。 */
const servedSpec = { ...spec, servers: [{ url: "/" }] };

const renderPage = swaggerUI({
  title: "imas-live-api",
  url: "/openapi.json",
  baseUrl: CDN,
  version: SWAGGER_UI_VERSION,
  // 「Try it out」は読み取りだけ (書き込みは本番のデータを変える)。
  supportedSubmitMethods: ["get"],
  // spec を外の検証サービスに送らない。
  validatorUrl: "none",
});

/** 画面のインラインスクリプトだけをハッシュで許す CSP。ほかの HTML の CSP は responders.ts。 */
async function docsCsp(html: string): Promise<string> {
  const inline = [...html.matchAll(/<script>([\s\S]*?)<\/script>/g)];
  const hashes = await Promise.all(inline.map(async ([, code]) => `'sha256-${bytesToBase64(await sha256(utf8(code)))}'`));
  const assets = `${CDN}/swagger-ui-dist@${SWAGGER_UI_VERSION}/`;
  return [
    "default-src 'none'",
    `script-src ${[assets, ...hashes].join(" ")}`,
    `style-src ${assets} 'unsafe-inline'`,
    "img-src 'self' data:",
    "connect-src 'self'",
    "base-uri 'none'",
    "form-action 'none'",
    "frame-ancestors 'none'",
  ].join("; ");
}

/** HEAD は GET のルートに回さず 404 にする (routing.ts の決めごとと同じ)。 */
const getOnly: MiddlewareHandler<AppEnv> = async (c, next) =>
  c.req.raw.method === "GET" ? next() : c.notFound();

export function registerDocs(app: Hono<AppEnv>): void {
  app.get("/openapi.json", getOnly, (c) => c.get("route").json(servedSpec));
  app.get(
    "/docs",
    getOnly,
    async (c, next) => {
      await next();
      c.header("Content-Security-Policy", await docsCsp(await c.res.clone().text()));
    },
    renderPage
  );
}
