// discord.ts の外向きの呼び出し (Discord / GitHub の REST)・Interactions の署名・結果ページを、
// ルートを通さずに直接確かめる。ルート側の流れは discord.test.ts / discord_inquiries.test.ts。

import { fetchMock } from "./support/fetch_mock";
import { afterEach, describe, expect, it, vi } from "vitest";
import {
  addGuildMember,
  addGuildMemberRole,
  countMergedPullRequests,
  escapeHtml,
  exchangeDiscordCode,
  exchangeGithubCode,
  fetchDiscordUserId,
  fetchGithubLogin,
  isDiscordLinkConfigured,
  isGithubLinkConfigured,
  postChannelMessage,
  randomState,
  renderResultPage,
  verifyDiscordSignature,
} from "../src/discord";
import type { Env } from "../src/env";

const DISCORD = "https://discord.com";
const GH = "https://github.com";
const GH_API = "https://api.github.com";

const FULL = {
  DISCORD_APPLICATION_ID: "app1",
  DISCORD_CLIENT_SECRET: "secret1",
  DISCORD_BOT_TOKEN: "bot-token",
  DISCORD_GUILD_ID: "guild1",
  DISCORD_DATA_ROLE_ID: "role-data",
  DISCORD_CONTRIBUTOR_ROLE_ID: "role-contrib",
  GITHUB_OAUTH_CLIENT_ID: "gh-client",
  GITHUB_OAUTH_CLIENT_SECRET: "gh-secret",
};
const envWith = (o: Record<string, unknown> = {}): Env => ({ ...FULL, ...o }) as unknown as Env;

type Seen = { method?: string; body: string; headers: Record<string, string> };

function normalizeHeaders(h: unknown): Record<string, string> {
  const out: Record<string, string> = {};
  if (!h) return out;
  if (h instanceof Headers) {
    h.forEach((v, k) => (out[k.toLowerCase()] = v));
  } else if (Array.isArray(h)) {
    if (h.length && Array.isArray(h[0])) for (const [k, v] of h as string[][]) out[String(k).toLowerCase()] = String(v);
    else for (let i = 0; i + 1 < h.length; i += 2) out[String(h[i]).toLowerCase()] = String(h[i + 1]);
  } else if (typeof h === "object") {
    for (const [k, v] of Object.entries(h as Record<string, unknown>)) out[k.toLowerCase()] = String(v);
  }
  return out;
}

/** 1 回だけ返す。送られたメソッド・本文・ヘッダを拾う。 */
function serve(origin: string, path: string | ((p: string) => boolean), method: string, status: number, body: unknown): Seen[] {
  const seen: Seen[] = [];
  fetchMock
    .get(origin)
    .intercept({ path, method })
    .reply((req: { method?: string; body?: unknown; headers?: unknown }) => {
      seen.push({ method: req.method, body: String(req.body ?? ""), headers: normalizeHeaders(req.headers) });
      return { statusCode: status, data: typeof body === "string" ? body : JSON.stringify(body) };
    });
  return seen;
}

afterEach(() => vi.restoreAllMocks());

describe("設定がそろっているか", () => {
  it("Discord のロール受け取りは 5 つの値が全部要る", () => {
    expect(isDiscordLinkConfigured(envWith())).toBe(true);
    for (const k of ["DISCORD_APPLICATION_ID", "DISCORD_CLIENT_SECRET", "DISCORD_BOT_TOKEN", "DISCORD_GUILD_ID", "DISCORD_DATA_ROLE_ID"]) {
      expect(isDiscordLinkConfigured(envWith({ [k]: "" })), k).toBe(false);
      expect(isDiscordLinkConfigured(envWith({ [k]: undefined })), k).toBe(false);
    }
  });

  it("GitHub の確認は GitHub の 2 つと Bot・サーバー・コントリビューターのロールが要る", () => {
    expect(isGithubLinkConfigured(envWith())).toBe(true);
    // Discord の OAuth の値は要らない。
    expect(isGithubLinkConfigured(envWith({ DISCORD_APPLICATION_ID: undefined, DISCORD_CLIENT_SECRET: undefined }))).toBe(true);
    for (const k of ["GITHUB_OAUTH_CLIENT_ID", "GITHUB_OAUTH_CLIENT_SECRET", "DISCORD_BOT_TOKEN", "DISCORD_GUILD_ID", "DISCORD_CONTRIBUTOR_ROLE_ID"]) {
      expect(isGithubLinkConfigured(envWith({ [k]: "" })), k).toBe(false);
    }
  });
});

describe("randomState", () => {
  it("32 バイトを base64url (詰め物なし) で、毎回違う", () => {
    const states = new Set(Array.from({ length: 20 }, () => randomState()));
    expect(states.size).toBe(20);
    for (const s of states) expect(s).toMatch(/^[A-Za-z0-9_-]{43}$/);
  });
});

describe("Discord の OAuth", () => {
  it("認可コードを form で送り、アクセストークンを返す", async () => {
    const seen = serve(DISCORD, "/api/v10/oauth2/token", "POST", 200, { access_token: "at-1", token_type: "Bearer" });
    expect(await exchangeDiscordCode(envWith(), "code-1", "https://api.example.com/discord/callback")).toBe("at-1");
    expect(seen[0].headers["content-type"]).toBe("application/x-www-form-urlencoded");
    expect(Object.fromEntries(new URLSearchParams(seen[0].body))).toEqual({
      grant_type: "authorization_code",
      code: "code-1",
      redirect_uri: "https://api.example.com/discord/callback",
      client_id: "app1",
      client_secret: "secret1",
    });
  });

  it("失敗 (HTTP エラー・{ error }・JSON でない) は null にしてログに残す", async () => {
    const warn = vi.spyOn(console, "warn").mockImplementation(() => {});
    serve(DISCORD, "/api/v10/oauth2/token", "POST", 401, { error: "invalid_client" });
    expect(await exchangeDiscordCode(envWith(), "c", "r")).toBeNull();
    serve(DISCORD, "/api/v10/oauth2/token", "POST", 200, { error: "invalid_grant" });
    expect(await exchangeDiscordCode(envWith(), "c", "r")).toBeNull();
    serve(DISCORD, "/api/v10/oauth2/token", "POST", 200, "<html>");
    expect(await exchangeDiscordCode(envWith(), "c", "r")).toBeNull();
    serve(DISCORD, "/api/v10/oauth2/token", "POST", 200, { access_token: 42 });
    expect(await exchangeDiscordCode(envWith(), "c", "r")).toBeNull();
    const logs = warn.mock.calls.map((c) => JSON.parse(String(c[0])));
    expect(logs.map((l) => [l.status, l.error])).toEqual([
      [401, null],
      [200, "invalid_grant"],
      [200, null],
      [200, null],
    ]);
  });

  it("本人の id はアクセストークンで読み、読めなければ null", async () => {
    const seen = serve(DISCORD, "/api/v10/users/@me", "GET", 200, { id: "1234567890", username: "p" });
    expect(await fetchDiscordUserId("at-1")).toBe("1234567890");
    expect(seen[0].headers.authorization).toBe("Bearer at-1");
    serve(DISCORD, "/api/v10/users/@me", "GET", 200, { id: 1234567890 });
    expect(await fetchDiscordUserId("at-1")).toBeNull();
    serve(DISCORD, "/api/v10/users/@me", "GET", 401, { message: "401: Unauthorized" });
    expect(await fetchDiscordUserId("at-1")).toBeNull();
  });
});

describe("Discord の Bot の操作", () => {
  it("サーバーに参加させる: 201 (参加させた) と 204 (もういた) は成功、ほかは失敗", async () => {
    const seen = serve(DISCORD, "/api/v10/guilds/guild1/members/u1", "PUT", 201, {});
    expect(await addGuildMember(envWith(), "u1", "at-1")).toBe(true);
    expect(seen[0].headers.authorization).toBe("Bot bot-token");
    expect(seen[0].headers["content-type"]).toBe("application/json");
    expect(JSON.parse(seen[0].body)).toEqual({ access_token: "at-1" });
    serve(DISCORD, "/api/v10/guilds/guild1/members/u1", "PUT", 204, "");
    expect(await addGuildMember(envWith(), "u1", "at-1")).toBe(true);
    serve(DISCORD, "/api/v10/guilds/guild1/members/u1", "PUT", 200, {});
    expect(await addGuildMember(envWith(), "u1", "at-1")).toBe(false);
    serve(DISCORD, "/api/v10/guilds/guild1/members/u1", "PUT", 403, { code: 50013 });
    expect(await addGuildMember(envWith(), "u1", "at-1")).toBe(false);
  });

  it("ロールを付ける: 204 だけが成功 (サーバーにいない人は 404)", async () => {
    const seen = serve(DISCORD, "/api/v10/guilds/guild1/members/u1/roles/role-data", "PUT", 204, "");
    expect(await addGuildMemberRole(envWith(), "u1", "role-data")).toBe(true);
    expect(seen[0].headers.authorization).toBe("Bot bot-token");
    // 本文の無い PUT なので Content-Type は付けない。
    expect(seen[0].headers["content-type"]).toBeUndefined();
    serve(DISCORD, "/api/v10/guilds/guild1/members/u1/roles/role-data", "PUT", 404, { code: 10007 });
    expect(await addGuildMemberRole(envWith(), "u1", "role-data")).toBe(false);
  });

  it("チャンネルへの投稿は本文を JSON で送り、2xx なら成功", async () => {
    const message = { content: "新しいお問い合わせ", allowed_mentions: { parse: [] } };
    const seen = serve(DISCORD, "/api/v10/channels/ch1/messages", "POST", 200, { id: "m1" });
    expect(await postChannelMessage(envWith(), "ch1", message)).toBe(true);
    expect(JSON.parse(seen[0].body)).toEqual(message);
    expect(seen[0].headers.authorization).toBe("Bot bot-token");
    serve(DISCORD, "/api/v10/channels/ch1/messages", "POST", 429, { retry_after: 1 });
    expect(await postChannelMessage(envWith(), "ch1", message)).toBe(false);
  });
});

describe("GitHub (コントリビューターの確認)", () => {
  it("認可コードを交換する。JSON を頼み、失敗は null", async () => {
    const warn = vi.spyOn(console, "warn").mockImplementation(() => {});
    const seen = serve(GH, "/login/oauth/access_token", "POST", 200, { access_token: "gho_1", scope: "" });
    expect(await exchangeGithubCode(envWith(), "c1", "https://api.example.com/github/callback")).toBe("gho_1");
    expect(seen[0].headers.accept).toBe("application/json");
    expect(seen[0].headers["user-agent"]).toBe("imas-live-api");
    expect(Object.fromEntries(new URLSearchParams(seen[0].body))).toEqual({
      client_id: "gh-client",
      client_secret: "gh-secret",
      code: "c1",
      redirect_uri: "https://api.example.com/github/callback",
    });
    serve(GH, "/login/oauth/access_token", "POST", 200, { error: "incorrect_client_credentials" });
    expect(await exchangeGithubCode(envWith(), "c1", "r")).toBeNull();
    serve(GH, "/login/oauth/access_token", "POST", 500, "down");
    expect(await exchangeGithubCode(envWith(), "c1", "r")).toBeNull();
    expect(warn.mock.calls.map((c) => JSON.parse(String(c[0])).error)).toEqual(["incorrect_client_credentials", null]);
  });

  it("ログイン名を読む。HTTP エラーはログに残して null、文字でなければ null", async () => {
    const warn = vi.spyOn(console, "warn").mockImplementation(() => {});
    const seen = serve(GH_API, "/user", "GET", 200, { login: "octo" });
    expect(await fetchGithubLogin("gho_1")).toBe("octo");
    expect(seen[0].headers.authorization).toBe("Bearer gho_1");
    expect(seen[0].headers.accept).toBe("application/vnd.github+json");
    serve(GH_API, "/user", "GET", 200, { login: null });
    expect(await fetchGithubLogin("gho_1")).toBeNull();
    serve(GH_API, "/user", "GET", 401, { message: "Bad credentials" });
    expect(await fetchGithubLogin("gho_1")).toBeNull();
    expect(JSON.parse(String(warn.mock.calls[0][0]))).toEqual({ event: "github_oauth_failed", step: "user", status: 401 });
  });

  it("マージ済みの PR を数える。リポジトリは既定で fuga-if/idol-live-db、GITHUB_REPO で差し替えられる", async () => {
    let asked = "";
    const capture = (p: string) => {
      if (!p.startsWith("/search/issues?")) return false;
      asked = new URLSearchParams(p.split("?")[1]).get("q") ?? "";
      return true;
    };
    serve(GH_API, capture, "GET", 200, { total_count: 3, items: [] });
    expect(await countMergedPullRequests(envWith(), "gho_1", "octo")).toBe(3);
    expect(asked).toBe("repo:fuga-if/idol-live-db is:pr is:merged author:octo");

    serve(GH_API, capture, "GET", 200, { total_count: 0 });
    expect(await countMergedPullRequests(envWith({ GITHUB_REPO: "someone/fork" }), "gho_1", "octo")).toBe(0);
    expect(asked).toBe("repo:someone/fork is:pr is:merged author:octo");
  });

  it("検索できなければ null (HTTP エラーはログにも残す)", async () => {
    const warn = vi.spyOn(console, "warn").mockImplementation(() => {});
    serve(GH_API, (p) => p.startsWith("/search/issues?"), "GET", 403, { message: "rate limited" });
    expect(await countMergedPullRequests(envWith(), "gho_1", "octo")).toBeNull();
    serve(GH_API, (p) => p.startsWith("/search/issues?"), "GET", 200, { total_count: "3" });
    expect(await countMergedPullRequests(envWith(), "gho_1", "octo")).toBeNull();
    expect(JSON.parse(String(warn.mock.calls[0][0]))).toEqual({ event: "github_oauth_failed", step: "search", status: 403 });
  });
});

describe("Interactions の署名 (Ed25519)", () => {
  const hex = (b: ArrayBuffer | Uint8Array) => [...new Uint8Array(b)].map((x) => x.toString(16).padStart(2, "0")).join("");

  async function keyPair() {
    const pair = (await crypto.subtle.generateKey({ name: "Ed25519" }, true, ["sign", "verify"])) as CryptoKeyPair;
    const pub = hex((await crypto.subtle.exportKey("raw", pair.publicKey)) as ArrayBuffer);
    const sign = async (msg: string) => hex(await crypto.subtle.sign("Ed25519", pair.privateKey, new TextEncoder().encode(msg)));
    return { pub, sign };
  }

  it("timestamp + 生のボディへの署名だけを通す", async () => {
    const k = await keyPair();
    const body = '{"type":1}';
    const sig = await k.sign("1700000000" + body);
    expect(await verifyDiscordSignature(k.pub, sig, "1700000000", body)).toBe(true);
    // 大文字の 16 進でも読める。
    expect(await verifyDiscordSignature(k.pub.toUpperCase(), sig.toUpperCase(), "1700000000", body)).toBe(true);
    expect(await verifyDiscordSignature(k.pub, sig, "1700000001", body)).toBe(false);
    expect(await verifyDiscordSignature(k.pub, sig, "1700000000", '{"type":2}')).toBe(false);
    const other = await keyPair();
    expect(await verifyDiscordSignature(other.pub, sig, "1700000000", body)).toBe(false);
  });

  it("16 進として読めない・空・長さの合わない鍵は例外にせず false", async () => {
    const k = await keyPair();
    const sig = await k.sign("t" + "b");
    expect(await verifyDiscordSignature("", sig, "t", "b")).toBe(false);
    expect(await verifyDiscordSignature(k.pub, "", "t", "b")).toBe(false);
    expect(await verifyDiscordSignature(k.pub.slice(1), sig, "t", "b")).toBe(false);
    expect(await verifyDiscordSignature(k.pub, "zz" + sig.slice(2), "t", "b")).toBe(false);
    // 16 進としては正しいが Ed25519 の鍵 (32 バイト) でない → importKey が投げる → false。
    expect(await verifyDiscordSignature("abcd", sig, "t", "b")).toBe(false);
    // 署名の長さが違う。
    expect(await verifyDiscordSignature(k.pub, sig.slice(0, 64), "t", "b")).toBe(false);
  });
});

describe("結果ページ", () => {
  it("HTML の特殊文字を全部逃がす", () => {
    expect(escapeHtml(`<a href="x">Tom & 'Jerry'</a>`)).toBe("&lt;a href=&quot;x&quot;&gt;Tom &amp; &#39;Jerry&#39;&lt;/a&gt;");
    expect(escapeHtml("&amp;")).toBe("&amp;amp;");
  });

  it("見出し・本文・ボタンを逃がして入れ、キャッシュさせない", async () => {
    const res = renderResultPage({
      heading: "<受け取りました>",
      message: `"データ班" のロールを付けました`,
      button: { label: "Discord を開く", href: "https://discord.com/channels/1?a=1&b=2" },
    });
    expect(res.status).toBe(200);
    expect(res.headers.get("Content-Type")).toBe("text/html; charset=utf-8");
    expect(res.headers.get("Cache-Control")).toBe("no-store");
    const html = await res.text();
    expect(html).toContain("<title>&lt;受け取りました&gt; | アイドルライブDB</title>");
    expect(html).toContain("<h1>&lt;受け取りました&gt;</h1>");
    expect(html).toContain("<p>&quot;データ班&quot; のロールを付けました</p>");
    expect(html).toContain('<a class="btn primary" href="https://discord.com/channels/1?a=1&amp;b=2">Discord を開く</a>');
    expect(html).not.toContain("<script");
  });

  it("ボタンが無ければ出さず、status を指定できる", async () => {
    const res = renderResultPage({ heading: "うまくいきませんでした", message: "もう一度お試しください", status: 400 });
    expect(res.status).toBe(400);
    expect(await res.text()).not.toContain('class="btn');
  });
});
