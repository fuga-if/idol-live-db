// API の説明の画面 (GET /docs) と spec (GET /openapi.json)。入口 (index.ts) から通して確かめる。

import { describe, expect, it } from "vitest";
import committed from "../openapi.json";
import { bytesToBase64, sha256, utf8 } from "../src/bytes";
import { call, callJson, makeEnv } from "./support/worker";

describe("GET /openapi.json", () => {
  it("openapi.json を返す。接続先だけは返した Worker 自身にする", async () => {
    const { status, body, res } = await callJson("GET", "/openapi.json");
    expect(status).toBe(200);
    expect(res.headers.get("Content-Type")).toContain("application/json");
    expect(body).toEqual({ ...committed, servers: [{ url: "/" }] });
  });
});

describe("GET /docs", () => {
  /** CSP を「名前 → 値の並び」にする。 */
  const directives = (res: Response) =>
    new Map(
      (res.headers.get("Content-Security-Policy") ?? "").split("; ").map((d) => {
        const [name, ...values] = d.split(" ");
        return [name, values] as const;
      })
    );

  it("spec を読む Swagger UI を返す。試し打ちは GET だけ", async () => {
    const res = await call("GET", "/docs");
    expect(res.status).toBe(200);
    expect(res.headers.get("Content-Type")).toContain("text/html");
    expect(res.headers.get("X-Content-Type-Options")).toBe("nosniff");
    const html = await res.text();
    expect(html).toContain('url: "/openapi.json"');
    expect(html).toContain('supportedSubmitMethods: ["get"]');
  });

  it("画面が使うスクリプトとスタイルは、どれも CSP で許してある", async () => {
    const res = await call("GET", "/docs");
    const csp = directives(res);
    const html = await res.text();
    const scripts = [...html.matchAll(/<script src="([^"]+)"/g)].map((m) => m[1]);
    const styles = [...html.matchAll(/<link rel="stylesheet" href="([^"]+)"/g)].map((m) => m[1]);
    const inline = [...html.matchAll(/<script>([\s\S]*?)<\/script>/g)].map((m) => m[1]);
    expect([scripts.length, styles.length, inline.length]).toEqual([1, 1, 1]);

    const allowed = (name: string, url: string) => csp.get(name)?.some((v) => v.startsWith("https://") && url.startsWith(v));
    expect(allowed("script-src", scripts[0])).toBe(true);
    expect(allowed("style-src", styles[0])).toBe(true);
    expect(csp.get("script-src")).toContain(`'sha256-${bytesToBase64(await sha256(utf8(inline[0])))}'`);
  });

  it("CSP は、版を固定した配布物とハッシュのほかにスクリプトを許さない", async () => {
    const csp = directives(await call("GET", "/docs"));
    expect(csp.get("default-src")).toEqual(["'none'"]);
    expect(csp.get("connect-src")).toEqual(["'self'"]);
    expect(csp.get("frame-ancestors")).toEqual(["'none'"]);
    for (const v of csp.get("script-src") ?? []) {
      expect(v).toMatch(/^(https:\/\/cdn\.jsdelivr\.net\/npm\/swagger-ui-dist@\d+\.\d+\.\d+\/|'sha256-[A-Za-z0-9+/]+=*')$/);
    }
  });
});

describe("/docs と /openapi.json の共通", () => {
  it.each(["/docs", "/openapi.json"])("%s はアプリ証明が enforce でも読める", async (path) => {
    expect((await call("GET", path, { env: makeEnv({ APP_ATTEST_MODE: "enforce" }) })).status).toBe(200);
  });

  it.each([
    ["HEAD", "/docs"],
    ["HEAD", "/openapi.json"],
    ["POST", "/docs"],
    ["POST", "/openapi.json"],
    ["GET", "/docs/"],
  ])("%s %s は request id 付きの 404", async (method, path) => {
    const res = await call(method, path);
    expect(res.status).toBe(404);
    expect(res.headers.get("X-Request-Id")).toBeTruthy();
  });
});
