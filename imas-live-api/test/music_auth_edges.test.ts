// Android の Apple Music サインインの受け渡し (routes/music_auth.ts) のうち、
// music_auth.test.ts が通っていない道: 入力の検証・期限切れ・預け直し・IP の枠・知らない口。

import { describe, expect, it } from "vitest";
import { exec, row } from "./support/d1";
import { call, callJson, TEST_IP } from "./support/worker";

const DEV = { "X-Device-Id": "dev-a" };
const CODE = "11111111-2222-3333-4444-555555555555";
const TTL = 10 * 60 * 1000;

async function seed(code: string, deviceId: string, token: string | null, createdAt: number) {
  await exec("INSERT INTO music_auth (code, device_id, token, created_at) VALUES (?, ?, ?, ?)", code, deviceId, token, createdAt);
}

describe("サインインの面 (GET /music-auth)", () => {
  it("合言葉の形でなければ 400", async () => {
    for (const q of ["", "?code=", "?code=abc", "?code=AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE", `?code=${CODE}0`]) {
      const res = await callJson("GET", `/music-auth${q}`);
      expect(res.status, q).toBe(400);
      expect(res.body).toEqual({ error: "code is required" });
    }
  });

  it("面は HTML でキャッシュさせず、合言葉を埋めて、トークンは /music-auth/deposit へ預ける", async () => {
    const res = await call("GET", `/music-auth?code=${CODE}`);
    expect(res.status).toBe(200);
    expect(res.headers.get("Content-Type")).toBe("text/html; charset=utf-8");
    expect(res.headers.get("Cache-Control")).toBe("no-store");
    const html = await res.text();
    expect(html).toContain(`const code = "${CODE}";`);
    expect(html).toContain('fetch("/music-auth/deposit"');
    expect(html).toContain('location.replace("imaslivedb://music-auth")');
  });
});

describe("POST /music-auth/start", () => {
  it("X-Device-Id が無い・空・長すぎるときは 400", async () => {
    const cases: Array<Record<string, string>> = [{}, { "X-Device-Id": "" }, { "X-Device-Id": "d".repeat(201) }];
    for (const headers of cases) {
      const res = await callJson("POST", "/music-auth/start", { headers });
      expect(res.status).toBe(400);
      expect(res.body).toEqual({ error: "X-Device-Id header is required" });
    }
    expect((await row<{ n: number }>("SELECT COUNT(*) AS n FROM music_auth"))?.n).toBe(0);
  });

  it("合言葉は UUID で、端末 ID と一緒に置く (200 文字の端末 ID までは通す)", async () => {
    const id = "d".repeat(200);
    const res = await callJson("POST", "/music-auth/start", { headers: { "X-Device-Id": id } });
    expect(res.status).toBe(200);
    expect(res.res.headers.get("Cache-Control")).toBe("no-store");
    expect(res.body.code).toMatch(/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/);
    const stored = await row<{ device_id: string; token: string | null }>("SELECT device_id, token FROM music_auth WHERE code = ?", res.body.code);
    expect(stored).toEqual({ device_id: id, token: null });
  });
});

describe("POST /music-auth/deposit", () => {
  it("本文が読めない・合言葉の形でなければ 400 code is required", async () => {
    for (const body of ["not json", { token: "t" }, { code: "abc", token: "t" }, { code: 1, token: "t" }]) {
      const res = await callJson("POST", "/music-auth/deposit", { body });
      expect(res.status, JSON.stringify(body)).toBe(400);
      expect(res.body).toEqual({ error: "code is required" });
    }
  });

  it("トークンが無い・空・文字でない・4096 文字を超えるときは 400 token is invalid", async () => {
    await seed(CODE, "dev-a", null, Date.now());
    for (const token of [undefined, "", 123, ["t"], "t".repeat(4097)]) {
      const res = await callJson("POST", "/music-auth/deposit", { body: { code: CODE, token } });
      expect(res.status).toBe(400);
      expect(res.body).toEqual({ error: "token is invalid" });
    }
    expect((await callJson("POST", "/music-auth/deposit", { body: { code: CODE, token: "t".repeat(4096) } })).status).toBe(200);
  });

  it("10 分を過ぎた合言葉には預けさせない (410)", async () => {
    await seed(CODE, "dev-a", null, Date.now() - TTL - 1000);
    const res = await callJson("POST", "/music-auth/deposit", { body: { code: CODE, token: "t" } });
    expect(res.status).toBe(410);
    expect(res.body).toEqual({ error: "code has expired" });
    expect((await row<{ token: string | null }>("SELECT token FROM music_auth WHERE code = ?", CODE))?.token).toBeNull();
  });

  it("同じトークンの預け直しは通す (応答の取りこぼし)", async () => {
    await seed(CODE, "dev-a", null, Date.now());
    expect((await callJson("POST", "/music-auth/deposit", { body: { code: CODE, token: "same" } })).body).toEqual({ ok: true });
    const again = await callJson("POST", "/music-auth/deposit", { body: { code: CODE, token: "same" } });
    expect(again.status).toBe(200);
    expect(again.res.headers.get("Cache-Control")).toBe("no-store");
    const other = await callJson("POST", "/music-auth/deposit", { body: { code: CODE, token: "other" } });
    expect(other.status).toBe(409);
    expect(other.body).toEqual({ error: "code already has a token" });
  });
});

describe("GET /music-auth/take", () => {
  it("X-Device-Id が無ければ 400、合言葉の形でなければ 400", async () => {
    expect((await callJson("GET", `/music-auth/take?code=${CODE}`)).body).toEqual({ error: "X-Device-Id header is required" });
    expect((await callJson("GET", "/music-auth/take?code=nope", { headers: DEV })).body).toEqual({ error: "code is required" });
    expect((await callJson("GET", "/music-auth/take", { headers: DEV })).status).toBe(400);
  });

  it("知らない合言葉は 404", async () => {
    const res = await callJson("GET", `/music-auth/take?code=${CODE}`, { headers: DEV });
    expect(res.status).toBe(404);
    expect(res.body).toEqual({ error: "unknown code" });
  });

  it("10 分を過ぎたら 410 にして、その場で消す (預けたトークンも渡さない)", async () => {
    await seed(CODE, "dev-a", "user-token", Date.now() - TTL - 1000);
    const res = await callJson("GET", `/music-auth/take?code=${CODE}`, { headers: DEV });
    expect(res.status).toBe(410);
    expect(res.body).toEqual({ error: "code has expired" });
    expect(await row("SELECT code FROM music_auth WHERE code = ?", CODE)).toBeNull();
  });

  it("期限ちょうど手前ならまだ渡す", async () => {
    await seed(CODE, "dev-a", "user-token", Date.now() - TTL + 60_000);
    expect((await callJson("GET", `/music-auth/take?code=${CODE}`, { headers: DEV })).body).toEqual({ ready: true, token: "user-token" });
  });

  it("別の端末が取りに来ても、期限切れでも消さない (始めた端末の分を他人が消せない)", async () => {
    await seed(CODE, "dev-a", "user-token", Date.now() - TTL - 1000);
    expect((await callJson("GET", `/music-auth/take?code=${CODE}`, { headers: { "X-Device-Id": "dev-b" } })).status).toBe(404);
    expect(await row("SELECT code FROM music_auth WHERE code = ?", CODE)).not.toBeNull();
  });
});

describe("IP の枠と知らない口", () => {
  it("その IP の 1 日の枠を使い切っていたら、start・deposit・take は 429", async () => {
    const day = -Math.floor(Math.floor(Date.now() / 1000) / 86400);
    await exec("INSERT INTO api_rate_limits (ip, minute_bucket, count) VALUES (?, ?, 300)", `music_auth:${TEST_IP}`, day);
    expect((await call("POST", "/music-auth/start", { headers: DEV })).status).toBe(429);
    expect((await call("POST", "/music-auth/deposit", { body: { code: CODE, token: "t" } })).status).toBe(429);
    expect((await call("GET", `/music-auth/take?code=${CODE}`, { headers: DEV })).status).toBe(429);
    // サインインの面は枠の外 (ブラウザで開くだけ)。
    expect((await call("GET", `/music-auth?code=${CODE}`)).status).toBe(200);
    expect((await row<{ n: number }>("SELECT COUNT(*) AS n FROM music_auth"))?.n).toBe(0);
  });

  it("成功した呼び出しだけを数える (失敗した呼び出しは枠を減らさない)", async () => {
    const counted = async () =>
      (await row<{ count: number }>("SELECT SUM(count) AS count FROM api_rate_limits WHERE ip = ? AND minute_bucket > 0", `music_auth:${TEST_IP}`))
        ?.count ?? 0;
    await callJson("POST", "/music-auth/start", {});
    await callJson("POST", "/music-auth/deposit", { body: { code: CODE, token: "t" } });
    expect(await counted()).toBe(0);
    await callJson("POST", "/music-auth/start", { headers: DEV });
    expect(await counted()).toBe(1);
  });

  it("/music-auth の下でも、決まった 3 つ以外の口は扱わない (404)", async () => {
    for (const [method, path] of [
      ["GET", "/music-auth/start"],
      ["POST", "/music-auth/take"],
      ["GET", "/music-auth/deposit"],
      ["POST", "/music-auth"],
      ["GET", "/music-auth/other"],
    ] as const) {
      expect((await call(method, path, { headers: DEV })).status, `${method} ${path}`).toBe(404);
    }
  });
});
