// アプリ証明の口 (routes/app_attest.ts) のうち、appattest.test.ts / app_attest_body.test.ts が
// 通っていない道: IP の日次上限・秘密鍵が無いとき・口とメソッドの組・attest のチャレンジ検証、
// それと集計の読み取りのゲートがどのパスに掛かるか。
//
// attestation の成功の道は Apple のルート証明書でしか通らない (verifyAttestation は自前のルートを
// 受けない) ので、ここでは扱わない。

import { afterEach, describe, expect, it, vi } from "vitest";
import { mintAppToken } from "../src/appattest";
import { bytesToBase64Url } from "../src/bytes";
import { exec, row } from "./support/d1";
import { bearer, call, callJson, makeEnv, TEST_IP, TEST_SECRET } from "./support/worker";

afterEach(() => vi.restoreAllMocks());

const today = () => new Date().toISOString().slice(0, 10);

describe("アプリ証明の口", () => {
  it("IP ごとの 1 日の上限 (50 回) を超えると 429。数えるのは口に来た回数", async () => {
    await exec("INSERT INTO rate_limits (user_id, date, action, count) VALUES (?, ?, 'app_attest', 49)", `ip:${TEST_IP}`, today());
    expect((await callJson("GET", "/app/challenge")).status).toBe(200);
    const res = await callJson("GET", "/app/challenge");
    expect(res.status).toBe(429);
    expect(res.body).toEqual({ error: "rate limited" });
    expect((await callJson("POST", "/app/attest", { body: {} })).status).toBe(429);
    expect((await row<{ count: number }>("SELECT count FROM rate_limits WHERE user_id = ? AND action = 'app_attest'", `ip:${TEST_IP}`))?.count).toBe(52);
    // 別の IP は別に数える。
    expect((await callJson("GET", "/app/challenge", { headers: { "CF-Connecting-IP": "198.51.100.7" } })).status).toBe(200);
  });

  it("共有リンクの着地ページ (/app/shows/... など) は上限の外", async () => {
    await call("GET", "/app/shows/sh_x");
    expect(await row("SELECT count FROM rate_limits WHERE action = 'app_attest'")).toBeNull();
  });

  it("SESSION_JWT_SECRET が無ければ 3 つとも 500 server not configured (本文は読まない)", async () => {
    const env = makeEnv({ SESSION_JWT_SECRET: undefined });
    for (const [method, path] of [
      ["GET", "/app/challenge"],
      ["POST", "/app/attest"],
      ["POST", "/app/assert"],
    ] as const) {
      const res = await callJson(method, path, { env, body: method === "POST" ? "not json" : undefined });
      expect(res.status, path).toBe(500);
      expect(res.body).toEqual({ error: "server not configured" });
    }
  });

  it("口とメソッドが合わなければ扱わない (404)", async () => {
    for (const [method, path] of [
      ["POST", "/app/challenge"],
      ["GET", "/app/attest"],
      ["GET", "/app/assert"],
    ] as const) {
      expect((await call(method, path)).status, `${method} ${path}`).toBe(404);
    }
  });

  it("チャレンジは毎回違い、base64url で返す", async () => {
    const a = (await callJson("GET", "/app/challenge")).body.challenge as string;
    const b = (await callJson("GET", "/app/challenge")).body.challenge as string;
    expect(a).toMatch(/^[A-Za-z0-9_-]+$/);
    expect(a).not.toBe(b);
  });

  it("/app/attest: こちらが出していないチャレンジは 400 bad challenge で、鍵は置かない", async () => {
    const forged = bytesToBase64Url(new Uint8Array(56));
    const res = await callJson("POST", "/app/attest", { body: { keyId: "a2V5", attestation: "YXR0", challenge: forged } });
    expect(res.status).toBe(400);
    expect(res.body).toEqual({ error: "bad challenge" });
    expect(await row("SELECT key_id FROM app_attest_keys")).toBeNull();
  });

  it("/app/attest・/app/assert: JSON として読めない本文は 400 bad request", async () => {
    for (const path of ["/app/attest", "/app/assert"]) {
      const res = await callJson("POST", path, { body: "{not json" });
      expect(res.status, path).toBe(400);
      expect(res.body).toEqual({ error: "bad request" });
    }
  });

  it("/app/attest: 検証で落ちた鍵は置かない (既にある鍵の counter も変えない)", async () => {
    vi.spyOn(console, "error").mockImplementation(() => {});
    await exec("INSERT INTO app_attest_keys (key_id, public_key, counter, created_at, updated_at) VALUES ('a2V5', 'AAAA', 7, 1, 1)");
    const challenge = (await callJson("GET", "/app/challenge")).body.challenge;
    const res = await callJson("POST", "/app/attest", { body: { keyId: "a2V5", attestation: "bm90", challenge } });
    expect(res.status).toBe(401);
    expect(await row("SELECT counter, updated_at FROM app_attest_keys WHERE key_id = 'a2V5'")).toEqual({ counter: 7, updated_at: 1 });
  });
});

describe("集計の読み取りのゲート (enforce)", () => {
  const enforce = () => makeEnv({ APP_ATTEST_MODE: "enforce" });
  let n = 0;
  // 公開キャッシュに載った応答を読み直さないよう、毎回クエリで URL を変える。
  const fresh = (path: string) => `${path}${path.includes("?") ? "&" : "?"}_t=${++n}`;

  it.each([
    "/polls",
    "/favorites/ranking",
    "/penlight/x",
    "/tags",
    "/master/x",
    "/community",
    "/songs/s1/tags",
    "/songs/s1/similar",
    "/songs/s1/detail",
    "/idols/i1/similar",
    "/units/u1/similar",
    "/shows/sh1/predictions",
    "/shows/sh1/likes",
    "/shows/sh1/credits",
    "/calls/dashboard",
    "/lyrics/annotations",
    "/playlists",
    "/playlists/p1",
    "/articles/a1",
    "/notes",
    "/writers/w1",
  ])("GET %s はアプリ実体トークンもログインも無ければ 401", async (path) => {
    const res = await callJson("GET", fresh(path), { env: enforce() });
    expect(res.status).toBe(401);
    expect(res.body).toEqual({ error: "app attestation required" });
  });

  it.each([
    ["GET", "/songs"],
    ["GET", "/songs/s1"],
    ["GET", "/shows/sh1"],
    ["GET", "/pollsx"],
    ["GET", "/songs/s1/tags/extra"],
    ["GET", "/lyrics/s1"],
    ["POST", "/polls"],
  ] as const)("%s %s はゲートの外", async (method, path) => {
    const res = await callJson(method, fresh(path), { env: enforce() });
    expect(res.body?.error ?? null).not.toBe("app attestation required");
  });

  it("正しいアプリ実体トークンかログインがあれば通し、偽のトークンや秘密鍵の無い環境では通さない", async () => {
    const token = await mintAppToken("key-1", TEST_SECRET);
    expect((await callJson("GET", fresh("/calls/dashboard"), { env: enforce(), headers: { "X-App-Token": token } })).status).not.toBe(401);
    expect((await callJson("GET", fresh("/calls/dashboard"), { env: enforce(), headers: await bearer("u_gate") })).status).not.toBe(401);
    expect((await callJson("GET", fresh("/calls/dashboard"), { env: enforce(), headers: { "X-App-Token": token + "x" } })).status).toBe(401);
    expect((await callJson("GET", fresh("/calls/dashboard"), { env: enforce(), headers: { "X-App-Token": "" } })).status).toBe(401);
    const other = await mintAppToken("key-1", "another-secret-that-is-long-enough");
    expect((await callJson("GET", fresh("/calls/dashboard"), { env: enforce(), headers: { "X-App-Token": other } })).status).toBe(401);
  });

  it("monitor のときは通して、ログに 1 行残す", async () => {
    const log = vi.spyOn(console, "log").mockImplementation(() => {});
    const res = await callJson("GET", fresh("/lyrics/annotations"), { env: makeEnv({ APP_ATTEST_MODE: "monitor" }) });
    expect(res.status).not.toBe(401);
    expect(log.mock.calls.map((c) => String(c[0]))).toContain("[appattest:monitor] ungated community read /lyrics/annotations");
  });
});
