// プロフィール画像 (R2)。上げる・差し替えで古いものを消す・消す・運営が消す・退会で消す・書き手の情報に載る。
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { createExecutionContext, env, waitOnExecutionContext } from "cloudflare:test";
import { webRead } from "../src/index";
import { MAX_AVATAR_BYTES, avatarUrl } from "../src/routes/avatars";
import { BASE, TEST_IP, bearer, callJson, fetchWorker, makeEnv } from "./support/worker";
import { exec, insertUser, row } from "./support/d1";

const A = "001094.av_a";
const B = "001094.av_b";
const ADMIN = "001094.av_admin";

beforeEach(async () => {
  vi.spyOn(console, "log").mockImplementation(() => undefined);
  await insertUser(A, { displayName: "A" });
  await insertUser(B, { displayName: "B" });
  await insertUser(ADMIN, { isAdmin: true });
});
afterEach(() => vi.restoreAllMocks());

function jpegWithExif(): Uint8Array {
  const seg = (m: number, body: number[]) => [0xff, m, ((body.length + 2) >> 8) & 0xff, (body.length + 2) & 0xff, ...body];
  return new Uint8Array([
    0xff, 0xd8,
    ...seg(0xe0, [0x4a, 0x46, 0x49, 0x46, 0]),
    ...seg(0xe1, [0x45, 0x78, 0x69, 0x66, 0, 0, 0x47, 0x50, 0x53]),
    ...seg(0xda, [9]),
    0x11, 0x22, 0xff, 0xd9,
  ]);
}

async function put(uid: string | null, bytes: Uint8Array) {
  const req = new Request(`${BASE}/me/avatar`, {
    method: "PUT",
    headers: { "CF-Connecting-IP": TEST_IP, "Content-Type": "image/jpeg", ...(uid ? await bearer(uid) : {}) },
    body: bytes,
  });
  const res = await fetchWorker(req);
  return { status: res.status, body: (await res.json()) as any };
}

async function read(path: string) {
  const ctx = createExecutionContext();
  const res = await webRead(new Request(`https://api.internal${path}`), makeEnv(), ctx);
  await waitOnExecutionContext(ctx);
  return res;
}

const fileOf = (url: string) => url.split("/").pop()!;
const stored = async (file: string) => (await env.NOTE_IMAGES!.get(`avatars/${file}`)) !== null;

describe("上げる", () => {
  it("ログインが要り、画像でないもの・GIF・大きすぎるものは断る", async () => {
    expect((await put(null, jpegWithExif())).status).toBe(401);
    expect((await put(A, new TextEncoder().encode("<svg/>"))).status).toBe(415);
    expect((await put(A, new TextEncoder().encode("GIF89a……"))).status).toBe(415);
    expect((await put(A, new Uint8Array(MAX_AVATAR_BYTES + 1))).status).toBe(413);
  });

  it("上げると URL が返り、/auth/me と API・Web の両方の口から見える。付帯情報は外す", async () => {
    const up = await put(A, jpegWithExif());
    expect(up.status).toBe(200);
    expect(up.body.avatarUrl).toMatch(/^https:\/\/idollivedb\.fugaapp\.site\/notes\/avatars\/[a-z0-9]{16}\.jpg$/);
    const file = fileOf(up.body.avatarUrl);

    const me = await callJson("GET", "/auth/me", { headers: await bearer(A) });
    expect(me.body.avatarUrl).toBe(up.body.avatarUrl);

    const web = await read(`/avatars/${file}`);
    expect(web.status).toBe(200);
    expect(web.headers.get("Content-Type")).toBe("image/jpeg");
    expect(web.headers.get("Cache-Control")).toContain("max-age=86400");
    expect(new Uint8Array(await web.arrayBuffer()).length).toBeLessThan(jpegWithExif().length);

    const api = await fetchWorker(new Request(`${BASE}/avatars/${file}`, { headers: { "CF-Connecting-IP": TEST_IP } }));
    expect(api.status).toBe(200);
    expect((await read(`/avatars/${file.replace(".jpg", ".png")}`)).status).toBe(404);
  });

  it("差し替えると古い画像は消え、見えなくなる", async () => {
    const first = fileOf((await put(A, jpegWithExif())).body.avatarUrl);
    const second = fileOf((await put(A, jpegWithExif())).body.avatarUrl);
    expect(second).not.toBe(first);
    expect(await stored(first)).toBe(false);
    expect((await read(`/avatars/${first}`)).status).toBe(404);
    expect((await read(`/avatars/${second}`)).status).toBe(200);
  });

  it("BAN された人は上げられない", async () => {
    await exec("UPDATE users SET is_banned = 1 WHERE id = ?", A);
    expect((await put(A, jpegWithExif())).status).toBe(403);
  });
});

describe("消す", () => {
  it("本人が消すと頭文字の表示に戻る (avatarUrl が null)", async () => {
    const file = fileOf((await put(A, jpegWithExif())).body.avatarUrl);
    const del = await callJson("DELETE", "/me/avatar", { headers: await bearer(A) });
    expect(del.status).toBe(200);
    expect(del.body).toEqual({ avatarUrl: null });
    expect((await callJson("GET", "/auth/me", { headers: await bearer(A) })).body.avatarUrl).toBeNull();
    expect(await stored(file)).toBe(false);
    expect((await read(`/avatars/${file}`)).status).toBe(404);
  });

  it("運営は他人の画像を消せる。運営でなければ 403", async () => {
    const file = fileOf((await put(A, jpegWithExif())).body.avatarUrl);
    expect((await callJson("DELETE", `/admin/users/${A}/avatar`, { headers: await bearer(B) })).status).toBe(403);
    const res = await callJson("DELETE", `/admin/users/${encodeURIComponent(A)}/avatar`, { headers: await bearer(ADMIN) });
    expect(res.body).toEqual({ removed: true });
    expect(await row("SELECT avatar_file FROM users WHERE id = ?", A)).toEqual({ avatar_file: null });
    expect(await stored(file)).toBe(false);
    expect((await callJson("DELETE", `/admin/users/${A}/avatar`, { headers: await bearer(ADMIN) })).body).toEqual({ removed: false });
  });

  it("退会すると画像も消える", async () => {
    const file = fileOf((await put(A, jpegWithExif())).body.avatarUrl);
    expect((await callJson("DELETE", "/users/me", { headers: await bearer(A) })).status).toBe(200);
    expect(await stored(file)).toBe(false);
    expect((await read(`/avatars/${file}`)).status).toBe(404);
  });
});

describe("Google の写真", () => {
  const G = "https://lh3.googleusercontent.com/a/photo=s96-c";

  it("自前の画像が無ければ Google の写真を出し、外すと 自前 → Google → 頭文字 の順に戻る", async () => {
    await exec("UPDATE users SET avatar_url = ? WHERE id = ?", G, A);
    const me = async () => (await callJson("GET", "/auth/me", { headers: await bearer(A) })).body.avatarUrl;
    expect(await me()).toBe(G);
    const own = (await put(A, jpegWithExif())).body.avatarUrl;
    expect(await me()).toBe(own);
    expect((await callJson("DELETE", "/me/avatar", { headers: await bearer(A) })).body).toEqual({ avatarUrl: G });
    expect((await callJson("DELETE", "/me/avatar", { headers: await bearer(A) })).body).toEqual({ avatarUrl: null });
    expect(await me()).toBeNull();
  });

  it("運営が消すと Google の写真も隠れる", async () => {
    await exec("UPDATE users SET avatar_url = ? WHERE id = ?", G, A);
    const res = await callJson("DELETE", `/admin/users/${A}/avatar`, { headers: await bearer(ADMIN) });
    expect(res.body).toEqual({ removed: true });
    expect((await callJson("GET", "/auth/me", { headers: await bearer(A) })).body.avatarUrl).toBeNull();
  });
});

describe("書き手の情報", () => {
  it("ノートの author と書き手のページに avatarUrl が載る (無ければ null)", async () => {
    const pub = await callJson("POST", "/notes", {
      headers: await bearer(A),
      body: { kind: "free", title: "はじめて", markdown: "ライブの話を書きます。".repeat(5) },
    });
    expect(pub.status).toBe(201);
    const id = pub.body.note.id as string;
    expect(pub.body.note.author.avatarUrl).toBeNull();

    const url = (await put(A, jpegWithExif())).body.avatarUrl;
    const note = await read(`/notes/${id}/rendered?t=1`);
    expect(((await note.json()) as any).note.author.avatarUrl).toBe(url);
    const writer = await read(`/writers/${pub.body.note.author.publicId}?t=1`);
    expect(((await writer.json()) as any).writer.avatarUrl).toBe(url);
  });

  it("出す順は 自前の画像 → Google の写真 (lh3 だけ、隠していなければ) → null", () => {
    const g = "https://lh3.googleusercontent.com/a/xyz=s96-c";
    expect(avatarUrl(null)).toBeNull();
    expect(avatarUrl({ avatar_url: "https://example.com/p.png" })).toBeNull();
    expect(avatarUrl({ avatar_url: g })).toBe(g);
    expect(avatarUrl({ avatar_url: g, avatar_google_hidden: 1 })).toBeNull();
    expect(avatarUrl({ avatar_file: "abcdefgh23456789.webp", avatar_url: g }))
      .toBe("https://idollivedb.fugaapp.site/notes/avatars/abcdefgh23456789.webp");
  });

});

describe("表示名にメールアドレスを使わない", () => {
  it("POST /users/me はメールの形を断る", async () => {
    const res = await callJson("POST", "/users/me", { headers: await bearer(A), body: { display_name: "x1@privaterelay.appleid.com" } });
    expect(res.status).toBe(400);
    expect((await callJson("POST", "/users/me", { headers: await bearer(A), body: { display_name: "しおりP" } })).status).toBe(200);
  });

  it("looksLikeEmail", async () => {
    const { looksLikeEmail } = await import("../src/users");
    expect(looksLikeEmail("289kzpqhqc@privaterelay.appleid.com")).toBe(true);
    expect(looksLikeEmail("@fuga")).toBe(false);
    expect(looksLikeEmail("しおりP")).toBe(false);
  });
});
