// Discord のロール受け取りの口 (routes/discord.ts) のうち、discord.test.ts が通っていない道:
// 止められた人・回数の上限、state の期限と種類、Discord / GitHub とのやりとりが途中で失敗したときの
// ページ、スラッシュコマンドの読み違い、設定が無いとき。

import { afterEach, describe, expect, it } from "vitest";
import { fetchMock } from "./support/fetch_mock";
import { exec, insertUser, row, rows } from "./support/d1";
import { BASE, bearer, call, callJson, fetchWorker, makeEnv } from "./support/worker";
import type { Env } from "../src/env";

const UID = "001094.edges";
const DISCORD = "https://discord.com";
const GITHUB = "https://github.com";
const GITHUB_API = "https://api.github.com";
const GUILD = "1530435001231868076";
const DATA_ROLE = "1552703794733645986";
const CONTRIBUTOR_ROLE = "1552703793081090259";
const DISCORD_USER = "900000000000000002";

const configured = (o: Partial<Env> = {}) =>
  makeEnv({
    DISCORD_BOT_TOKEN: "bot-token",
    DISCORD_CLIENT_SECRET: "client-secret",
    GITHUB_OAUTH_CLIENT_ID: "gh-client",
    GITHUB_OAUTH_CLIENT_SECRET: "gh-secret",
    ...o,
  });

afterEach(() => {
  fetchMock.assertNoPendingInterceptors();
});

const today = () => new Date().toISOString().slice(0, 10);

async function putState(state: string, kind: string, ids: { userId?: string; discordUserId?: string }, expiresInMs = 600_000) {
  const now = Date.now();
  await exec(
    "INSERT INTO discord_oauth_states (state, kind, user_id, discord_user_id, created_at, expires_at) VALUES (?, ?, ?, ?, ?, ?)",
    state,
    kind,
    ids.userId ?? null,
    ids.discordUserId ?? null,
    new Date(now).toISOString(),
    new Date(now + expiresInMs).toISOString()
  );
}

async function page(path: string, env: Env = configured()) {
  const res = await call("GET", path, { env });
  return { status: res.status, html: await res.text() };
}

const h1 = (html: string) => html.match(/<h1>([^<]*)<\/h1>/)?.[1];
const message = (html: string) => html.match(/<p>([^<]*)<\/p>/)?.[1];
const button = (html: string) => html.match(/<a class="btn primary" href="([^"]*)">([^<]*)<\/a>/)?.slice(1) ?? null;

async function seedEdits(uid: string, n: number, extra: { cloudkitOk?: number; source?: string } = {}) {
  for (let i = 0; i < n; i++) {
    await exec(
      "INSERT INTO edit_batch (editor_id, source, op, summary, cloudkit_ok, created_at) VALUES (?, ?, 'update', 's', ?, ?)",
      uid,
      extra.source ?? "app",
      extra.cloudkitOk ?? 1,
      Date.now()
    );
  }
}

function serveToken(status = 200, body: unknown = { access_token: "user-access" }) {
  fetchMock.get(DISCORD).intercept({ path: "/api/v10/oauth2/token", method: "POST" }).reply(status, body);
}
function serveMe(status = 200, body: unknown = { id: DISCORD_USER }) {
  fetchMock.get(DISCORD).intercept({ path: "/api/v10/users/@me", method: "GET" }).reply(status, body);
}
function serveJoin(status: number) {
  fetchMock.get(DISCORD).intercept({ path: `/api/v10/guilds/${GUILD}/members/${DISCORD_USER}`, method: "PUT" }).reply(status, "");
}
function serveRole(role: string, status: number) {
  fetchMock.get(DISCORD).intercept({ path: `/api/v10/guilds/${GUILD}/members/${DISCORD_USER}/roles/${role}`, method: "PUT" }).reply(status, "");
}

describe("POST /discord/link", () => {
  it("認可 URL に client_id・prompt=none を載せ、state をその人の分として 10 分置く", async () => {
    await insertUser(UID);
    const before = Date.now();
    const res = await callJson("POST", "/discord/link", { headers: await bearer(UID), body: {}, env: configured() });
    expect(res.status).toBe(200);
    const url = new URL(res.body.url);
    expect(url.searchParams.get("client_id")).toBe("1552698081047347330");
    expect(url.searchParams.get("response_type")).toBe("code");
    expect(url.searchParams.get("prompt")).toBe("none");
    const state = url.searchParams.get("state")!;
    expect(state).toMatch(/^[A-Za-z0-9_-]{43}$/);
    const stored = await row<{ kind: string; user_id: string; discord_user_id: string | null; expires_at: string }>(
      "SELECT kind, user_id, discord_user_id, expires_at FROM discord_oauth_states WHERE state = ?",
      state
    );
    expect(stored).toMatchObject({ kind: "discord", user_id: UID, discord_user_id: null });
    const ttl = new Date(stored!.expires_at).getTime() - before;
    expect(ttl).toBeGreaterThanOrEqual(10 * 60 * 1000 - 1000);
    expect(ttl).toBeLessThanOrEqual(10 * 60 * 1000 + 5000);
  });

  it("止められている人は 403 で、state を置かない", async () => {
    await insertUser(UID, { isBanned: true });
    const res = await callJson("POST", "/discord/link", { headers: await bearer(UID), body: {}, env: configured() });
    expect(res.status).toBe(403);
    expect(res.body).toEqual({ error: "Banned" });
    expect(await rows("SELECT state FROM discord_oauth_states")).toEqual([]);
  });

  it("1 日 20 回を超えると 429 で、state を置かない", async () => {
    await insertUser(UID);
    await exec("INSERT INTO rate_limits (user_id, date, action, count) VALUES (?, ?, 'discord_link', 20)", UID, today());
    const res = await callJson("POST", "/discord/link", { headers: await bearer(UID), body: {}, env: configured() });
    expect(res.status).toBe(429);
    expect(await rows("SELECT state FROM discord_oauth_states")).toEqual([]);
  });
});

describe("GET /discord/callback", () => {
  it("設定が無ければ 503 のページ (state には触らない)", async () => {
    await putState("st1", "discord", { userId: UID });
    const { status, html } = await page("/discord/callback?code=c&state=st1", makeEnv());
    expect(status).toBe(503);
    expect(h1(html)).toBe("いまは受け付けていません");
    expect(await row("SELECT state FROM discord_oauth_states WHERE state = 'st1'")).not.toBeNull();
  });

  it("state が無い・期限切れ・GitHub の state なら期限切れのページ。使った state は消える", async () => {
    expect((await page("/discord/callback?code=c")).status).toBe(400);
    await putState("old", "discord", { userId: UID }, -1000);
    const expired = await page("/discord/callback?code=c&state=old");
    expect(expired.status).toBe(400);
    expect(h1(expired.html)).toBe("リンクの期限が切れました");
    await putState("gh", "github", { discordUserId: DISCORD_USER });
    expect((await page("/discord/callback?code=c&state=gh")).status).toBe(400);
    expect(await rows("SELECT state FROM discord_oauth_states")).toEqual([]);
  });

  it("トークンに換えられなければ 502 で、紐付けは残さない", async () => {
    await putState("st1", "discord", { userId: UID });
    serveToken(401, { error: "invalid_grant" });
    const { status, html } = await page("/discord/callback?code=c&state=st1");
    expect(status).toBe(502);
    expect(h1(html)).toBe("Discord と連携できませんでした");
    expect(await rows("SELECT user_id FROM discord_links")).toEqual([]);
  });

  it("本人の id が読めなければ 502", async () => {
    await putState("st1", "discord", { userId: UID });
    serveToken();
    serveMe(401, { message: "401: Unauthorized" });
    const { status, html } = await page("/discord/callback?code=c&state=st1");
    expect(status).toBe(502);
    expect(h1(html)).toBe("Discord と連携できませんでした");
  });

  it("サーバーに参加させられなくても紐付けは残し、Discord を開くボタンを出す (502)", async () => {
    await putState("st1", "discord", { userId: UID });
    serveToken();
    serveMe();
    serveJoin(403);
    const { status, html } = await page("/discord/callback?code=c&state=st1");
    expect(status).toBe(502);
    expect(h1(html)).toBe("サーバーに参加できませんでした");
    expect(button(html)).toEqual([`https://discord.com/channels/${GUILD}`, "Discord を開く"]);
    expect(await row("SELECT discord_user_id FROM discord_links WHERE user_id = ?", UID)).toEqual({ discord_user_id: DISCORD_USER });
  });

  it("ロールを付けられなければ 502", async () => {
    await insertUser(UID);
    await seedEdits(UID, 10);
    await putState("st1", "discord", { userId: UID });
    serveToken();
    serveMe();
    serveJoin(204);
    serveRole(DATA_ROLE, 403);
    const { status, html } = await page("/discord/callback?code=c&state=st1");
    expect(status).toBe(502);
    expect(h1(html)).toBe("ロールを付けられませんでした");
  });

  it("数えるのはアプリからの (admin でない)・CloudKit に入った・本人の編集だけ", async () => {
    await insertUser(UID);
    await seedEdits(UID, 3);
    await seedEdits(UID, 4, { cloudkitOk: 0 });
    await seedEdits(UID, 4, { source: "admin" });
    await insertUser("someone_else");
    await seedEdits("someone_else", 10);
    await putState("st1", "discord", { userId: UID });
    serveToken();
    serveMe();
    serveJoin(201);
    const { status, html } = await page("/discord/callback?code=c&state=st1");
    expect(status).toBe(200);
    expect(h1(html)).toBe("サーバーに参加しました");
    expect(message(html)).toContain("あと 7 件編集すると");
  });

  it("連携し直すと、紐付けを新しい Discord のユーザーに付け替える", async () => {
    await exec("INSERT INTO discord_links (user_id, discord_user_id, linked_at) VALUES (?, 'old_discord_user', '2026-01-01T00:00:00.000Z')", UID);
    await putState("st1", "discord", { userId: UID });
    serveToken();
    serveMe();
    serveJoin(204);
    await page("/discord/callback?code=c&state=st1");
    const link = await row<{ discord_user_id: string; linked_at: string }>("SELECT discord_user_id, linked_at FROM discord_links WHERE user_id = ?", UID);
    expect(link?.discord_user_id).toBe(DISCORD_USER);
    expect(link?.linked_at).not.toBe("2026-01-01T00:00:00.000Z");
  });

  it("認可コードを、この Worker の /discord/callback を戻り先にして換える", async () => {
    await putState("st1", "discord", { userId: UID });
    let sent = "";
    fetchMock
      .get(DISCORD)
      .intercept({ path: "/api/v10/oauth2/token", method: "POST" })
      .reply(200, (req: { body?: string }) => {
        sent = req.body ?? "";
        return { error: "x" };
      });
    await page("/discord/callback?code=the-code&state=st1");
    expect(Object.fromEntries(new URLSearchParams(sent))).toMatchObject({
      code: "the-code",
      redirect_uri: `${BASE}/discord/callback`,
      client_id: "1552698081047347330",
      client_secret: "client-secret",
    });
  });
});

// ---------------------------------------------------------------------------
// Interactions
// ---------------------------------------------------------------------------

function toHex(buf: ArrayBuffer): string {
  return [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

async function signer(envOverrides: Partial<Env> = {}) {
  const keys = (await crypto.subtle.generateKey({ name: "Ed25519" }, true, ["sign", "verify"])) as CryptoKeyPair;
  const publicKey = toHex((await crypto.subtle.exportKey("raw", keys.publicKey)) as ArrayBuffer);
  async function sendRaw(body: string, headers?: Record<string, string>) {
    const timestamp = String(Math.floor(Date.now() / 1000));
    const sig = await crypto.subtle.sign("Ed25519", keys.privateKey, new TextEncoder().encode(timestamp + body));
    const req = new Request(`${BASE}/discord/interactions`, {
      method: "POST",
      headers: headers ?? {
        "Content-Type": "application/json",
        "X-Signature-Ed25519": toHex(sig),
        "X-Signature-Timestamp": timestamp,
      },
      body,
    });
    const res = await fetchWorker(req, configured({ DISCORD_PUBLIC_KEY: publicKey, ...envOverrides }));
    const text = await res.text();
    return { status: res.status, body: text ? JSON.parse(text) : null };
  }
  return { send: (payload: unknown) => sendRaw(JSON.stringify(payload)), sendRaw };
}

const ephemeral = (content: string) => ({ type: 4, data: { content, flags: 64 } });

describe("POST /discord/interactions", () => {
  it("公開鍵が無ければ 503", async () => {
    const { send } = await signer({ DISCORD_PUBLIC_KEY: undefined });
    expect(await send({ type: 1 })).toEqual({ status: 503, body: { error: "discord_not_configured" } });
  });

  it("署名のヘッダが無ければ 401", async () => {
    const { sendRaw } = await signer();
    const res = await sendRaw('{"type":1}', { "Content-Type": "application/json" });
    expect(res).toEqual({ status: 401, body: { error: "invalid request signature" } });
  });

  it("署名は合っていても JSON として読めなければ 400", async () => {
    const { sendRaw } = await signer();
    expect(await sendRaw("{not json")).toEqual({ status: 400, body: { error: "invalid_json" } });
  });

  it("/申請 以外のコマンドや、コマンドでない操作には対応していないと返す", async () => {
    const { send } = await signer();
    const unsupported = ephemeral("このコマンドには対応していません。");
    expect((await send({ type: 2, data: { name: "help" } })).body).toEqual(unsupported);
    expect((await send({ type: 3, data: { name: "申請" } })).body).toEqual(unsupported);
    expect((await send({ type: 2 })).body).toEqual(unsupported);
  });

  it("ロールが無い・知らない値なら選ぶように返す", async () => {
    const { send } = await signer();
    const choose = ephemeral("ロールを選んでください。");
    expect((await send({ type: 2, data: { name: "申請" } })).body).toEqual(choose);
    expect((await send({ type: 2, data: { name: "申請", options: [{ name: "ロール", value: "admin" }] } })).body).toEqual(choose);
    expect((await send({ type: 2, data: { name: "申請", options: [{ name: "別の項目", value: "data" }] } })).body).toEqual(choose);
  });

  it("DM から (member の無い user) でも、コントリビューターの申請を受ける", async () => {
    const { send } = await signer();
    const res = await send({ type: 2, data: { name: "申請", options: [{ name: "ロール", value: "contributor" }] }, user: { id: DISCORD_USER } });
    const link = new URL(res.body.data.components[0].components[0].url);
    expect(link.searchParams.get("client_id")).toBe("gh-client");
    expect(link.searchParams.get("allow_signup")).toBe("false");
    expect(res.body.data.components[0].components[0]).toMatchObject({ type: 2, style: 5, label: "GitHub で確認する" });
    expect(res.body.data.flags).toBe(64);
    expect(await row("SELECT discord_user_id FROM discord_oauth_states WHERE state = ?", link.searchParams.get("state"))).toEqual({
      discord_user_id: DISCORD_USER,
    });
  });

  it("申請した人が分からない・GitHub の設定が無いときは、受け付けていないと返す (state を置かない)", async () => {
    const closed = ephemeral("いまはコントリビューターの申請を受け付けていません。");
    const cmd = { type: 2, data: { name: "申請", options: [{ name: "ロール", value: "contributor" }] } };
    expect((await (await signer()).send(cmd)).body).toEqual(closed);
    expect((await (await signer({ GITHUB_OAUTH_CLIENT_SECRET: undefined })).send({ ...cmd, member: { user: { id: DISCORD_USER } } })).body).toEqual(closed);
    expect(await rows("SELECT state FROM discord_oauth_states")).toEqual([]);
  });
});

// ---------------------------------------------------------------------------
// GET /github/callback
// ---------------------------------------------------------------------------

describe("GET /github/callback", () => {
  function serveGithub(o: { token?: number; user?: number; search?: number; merged?: number } = {}) {
    fetchMock
      .get(GITHUB)
      .intercept({ path: "/login/oauth/access_token", method: "POST" })
      .reply(o.token ?? 200, (o.token ?? 200) === 200 ? { access_token: "gh-access" } : "");
    if ((o.token ?? 200) !== 200) return;
    fetchMock.get(GITHUB_API).intercept({ path: "/user", method: "GET" }).reply(o.user ?? 200, { login: "some-one" });
    if ((o.user ?? 200) !== 200) return;
    fetchMock
      .get(GITHUB_API)
      .intercept({ path: (p) => p.startsWith("/search/issues"), method: "GET" })
      .reply(o.search ?? 200, { total_count: o.merged ?? 1 });
  }

  it("設定が無ければ 503", async () => {
    const { status, html } = await page("/github/callback?code=c&state=s", makeEnv({ GITHUB_OAUTH_CLIENT_SECRET: undefined }));
    expect(status).toBe(503);
    expect(h1(html)).toBe("いまは受け付けていません");
  });

  it("state が無い・期限切れなら期限切れのページ", async () => {
    expect((await page("/github/callback?code=c")).status).toBe(400);
    await putState("old", "github", { discordUserId: DISCORD_USER }, -1);
    expect(h1((await page("/github/callback?code=c&state=old")).html)).toBe("リンクの期限が切れました");
  });

  it("GitHub の画面でキャンセルしたら、もう一度 /申請 するように出す", async () => {
    await putState("gh1", "github", { discordUserId: DISCORD_USER });
    const { status, html } = await page("/github/callback?error=access_denied&state=gh1");
    expect(status).toBe(200);
    expect(h1(html)).toBe("キャンセルしました");
    expect(await row("SELECT state FROM discord_oauth_states WHERE state = 'gh1'")).toBeNull();
  });

  it.each([
    ["token", { token: 500 }],
    ["user", { user: 401 }],
    ["search", { search: 403 }],
  ] as const)("途中 (%s) で止まったら 502 で、止まった所を出す", async (step, o) => {
    await putState("gh1", "github", { discordUserId: DISCORD_USER });
    serveGithub(o);
    const { status, html } = await page("/github/callback?code=c&state=gh1");
    expect(status).toBe(502);
    expect(h1(html)).toBe("GitHub で確認できませんでした");
    expect(message(html)).toBe(`時間をおいて、Discord でもう一度 /申請 を使ってください。(${step})`);
  });

  it("ロールを付けられなければ 502 (サーバーにいない人)", async () => {
    await putState("gh1", "github", { discordUserId: DISCORD_USER });
    serveGithub({ merged: 3 });
    serveRole(CONTRIBUTOR_ROLE, 404);
    const { status, html } = await page("/github/callback?code=c&state=gh1");
    expect(status).toBe(502);
    expect(h1(html)).toBe("ロールを付けられませんでした");
    expect(button(html)).toEqual([`https://discord.com/channels/${GUILD}`, "Discord を開く"]);
  });

  it("付けられたらログイン名を添えて礼を出す", async () => {
    await putState("gh1", "github", { discordUserId: DISCORD_USER });
    serveGithub({ merged: 1 });
    serveRole(CONTRIBUTOR_ROLE, 204);
    const { status, html } = await page("/github/callback?code=c&state=gh1");
    expect(status).toBe(200);
    expect(message(html)).toBe("some-one さん、コードでの貢献ありがとうございます。");
  });
});
