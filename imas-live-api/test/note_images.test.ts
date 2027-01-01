// ノートに貼る画像 (R2)。上げる・付帯情報を外す・本人の画像だけ使える・見せる条件・消す。
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { createExecutionContext, env, waitOnExecutionContext } from "cloudflare:test";
import { webRead } from "../src/index";
import { sniffImage, stripMetadata, sweepUnusedImages } from "../src/routes/note_images";
import { BASE, TEST_IP, bearer, callJson, fetchWorker, makeEnv } from "./support/worker";
import { exec, insertUser, row } from "./support/d1";

const A = "001094.img_a";
const B = "001094.img_b";
const ADMIN = "001094.img_admin";

beforeEach(async () => {
  vi.spyOn(console, "log").mockImplementation(() => undefined);
  await insertUser(A, { displayName: "A" });
  await insertUser(B, { displayName: "B" });
  await insertUser(ADMIN, { isAdmin: true });
});
afterEach(() => vi.restoreAllMocks());

/** SOI + APP0 + APP1(EXIF) + DQT もどき + SOS + データ + EOI */
function jpegWithExif(): Uint8Array {
  const seg = (m: number, body: number[]) => [0xff, m, ((body.length + 2) >> 8) & 0xff, (body.length + 2) & 0xff, ...body];
  return new Uint8Array([
    0xff, 0xd8,
    ...seg(0xe0, [0x4a, 0x46, 0x49, 0x46, 0]),
    ...seg(0xe1, [0x45, 0x78, 0x69, 0x66, 0, 0, 0x47, 0x50, 0x53]),
    ...seg(0xdb, [1, 2, 3]),
    ...seg(0xda, [9]),
    0x11, 0x22, 0xff, 0xd9,
  ]);
}

async function upload(uid: string, bytes: Uint8Array) {
  const req = new Request(`${BASE}/notes/images`, {
    method: "POST",
    headers: { "CF-Connecting-IP": TEST_IP, "Content-Type": "image/jpeg", ...(await bearer(uid)) },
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

const note = (url: string) => ({ kind: "free", title: "画像", markdown: `見て\n\n::web[${url}]` });

describe("中身の見分けと付帯情報", () => {
  it("頭の数バイトで種類を決め、知らないものは断る", () => {
    expect(sniffImage(jpegWithExif())).toBe("jpg");
    expect(sniffImage(new TextEncoder().encode("<svg xmlns=…>"))).toBeNull();
    expect(sniffImage(new TextEncoder().encode("GIF89a……"))).toBe("gif");
  });

  it("JPEG の EXIF (APP1) を外し、ほかは残す", () => {
    const out = stripMetadata(jpegWithExif(), "jpg")!;
    const s = Array.from(out);
    expect(s.join(",")).not.toContain([0x45, 0x78, 0x69, 0x66].join(","));
    expect(s.slice(0, 4)).toEqual([0xff, 0xd8, 0xff, 0xe0]);
    expect(s.slice(-2)).toEqual([0xff, 0xd9]);
    expect(stripMetadata(new Uint8Array([0xff, 0xd8, 0xff, 0xe1, 0xff, 0xff]), "jpg")).toBeNull();
  });
});

describe("上げて、ノートで使う", () => {
  it("ログインが要り、画像でないものは 415", async () => {
    const anon = await fetchWorker(new Request(`${BASE}/notes/images`, { method: "POST", headers: { "CF-Connecting-IP": TEST_IP }, body: jpegWithExif() }));
    expect(anon.status).toBe(401);
    expect((await upload(A, new TextEncoder().encode("<svg/>"))).status).toBe(415);
  });

  it("上げた画像は下書きのうちから見え、公開中のノートで使えば見え続け、伏せたら見えない", async () => {
    const up = await upload(A, jpegWithExif());
    expect(up.status).toBe(201);
    expect(up.body.url).toMatch(/^https:\/\/idollivedb\.fugaapp\.site\/notes\/img\/[a-z0-9]{16}\.jpg$/);
    const file = up.body.url.split("/").pop();
    const first = await read(`/note-images/${file}`);
    expect(first.status).toBe(200);
    expect(first.headers.get("Content-Type")).toBe("image/jpeg");
    const stored = new Uint8Array(await first.arrayBuffer());
    expect(stored.length).toBeLessThan(jpegWithExif().length);
    expect((await read(`/note-images/${file.replace(".jpg", ".png")}`)).status).toBe(404);

    // 他人の画像は使えない。
    expect((await callJson("POST", "/notes", { headers: await bearer(B), body: note(up.body.url) })).status).toBe(400);
    const pub = await callJson("POST", "/notes", { headers: await bearer(A), body: note(up.body.url) });
    expect(pub.status).toBe(201);
    expect(await row("SELECT COUNT(*) AS n FROM note_image_uses WHERE note_id = ?", pub.body.note.id)).toEqual({ n: 1 });

    const rendered = await callJson("GET", `/notes/${pub.body.note.id}/rendered`);
    expect(rendered.body.html).toContain(`<img src="${up.body.url}"`);

    const hide = await callJson("PUT", `/admin/notes/${pub.body.note.id}`, { headers: await bearer(ADMIN), body: { status: "hidden" } });
    expect(hide.status).toBe(200);
    expect((await read(`/note-images/${file}`)).status).toBe(404);
  });

  it("ノートを消すと、ほかで使っていない画像は R2 からも消える", async () => {
    const up = await upload(A, jpegWithExif());
    const id = up.body.id;
    const pub = await callJson("POST", "/notes", { headers: await bearer(A), body: note(up.body.url) });
    expect((await callJson("DELETE", `/notes/${pub.body.note.id}`, { headers: await bearer(A) })).status).toBe(200);
    expect(await row("SELECT COUNT(*) AS n FROM note_images WHERE id = ?", id)).toEqual({ n: 0 });
    expect(await env.NOTE_IMAGES!.head(`notes/${id}.jpg`)).toBeNull();
  });

  it("どこにも使われず 30 日たった画像は日次の掃除で消え、自分の画像は自分で消せる", async () => {
    const old = await upload(A, jpegWithExif());
    await exec("UPDATE note_images SET created_at = datetime('now', '-31 days') WHERE id = ?", old.body.id);
    expect((await read(`/note-images/${old.body.url.split("/").pop()}`)).status).toBe(404);
    await sweepUnusedImages(env.DB, env.NOTE_IMAGES);
    expect(await env.NOTE_IMAGES!.head(`notes/${old.body.id}.jpg`)).toBeNull();

    const mine = await upload(A, jpegWithExif());
    expect((await callJson("DELETE", `/me/note-images/${mine.body.id}`, { headers: await bearer(B) })).status).toBe(404);
    expect((await callJson("DELETE", `/me/note-images/${mine.body.id}`, { headers: await bearer(A) })).status).toBe(200);
    expect(await env.NOTE_IMAGES!.head(`notes/${mine.body.id}.jpg`)).toBeNull();
  });

  it("退会すると画像は消え、ノートは取り下げになる", async () => {
    const up = await upload(A, jpegWithExif());
    const pub = await callJson("POST", "/notes", { headers: await bearer(A), body: note(up.body.url) });
    expect((await callJson("DELETE", "/users/me", { headers: await bearer(A) })).status).toBe(200);
    expect(await row("SELECT status FROM notes WHERE id = ?", pub.body.note.id)).toEqual({ status: "removed" });
    expect(await env.NOTE_IMAGES!.head(`notes/${up.body.id}.jpg`)).toBeNull();
  });
});

describe("Web の Worker が読む口 (refs の id の長さ)", () => {
  it("日本語の長い id も通す。200 文字を超える id は API が 400 にする", async () => {
    const read = async (id: string) => {
      const ctx = createExecutionContext();
      const res = await webRead(new Request(`https://api.internal/notes/refs/event/${encodeURIComponent(id)}?limit=5`), makeEnv(), ctx);
      await waitOnExecutionContext(ctx);
      return res.status;
    };
    expect(await read(`ev_${"あ".repeat(60)}`)).toBe(200);
    expect(await read("あ".repeat(200))).toBe(200);
    expect(await read("a".repeat(201))).toBe(400);
  });
});
