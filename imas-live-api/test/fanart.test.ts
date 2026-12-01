// ファンアート。作者登録・投稿・確認待ち・公開・一覧・通報・削除・退会と、JPEG のメタデータ落とし。
import { env } from "cloudflare:test";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { hammingHex, sanitizeJpeg } from "../src/fanart_image";
import { sourceMismatch, validateArtistBody, validateFanartMeta } from "../src/routes/fanart";
import { BASE, TEST_IP, bearer, call, callJson, fetchWorker } from "./support/worker";
import { insertUser, row } from "./support/d1";

const ARTIST = "001094.fanart_artist";
const OTHER = "001094.fanart_other";
const THIRD = "001094.fanart_third";
const ADMIN = "001094.fanart_admin";

beforeEach(async () => {
  vi.spyOn(console, "log").mockImplementation(() => undefined);
  await insertUser(ARTIST);
  await insertUser(OTHER);
  await insertUser(THIRD);
  await insertUser(ADMIN, { isAdmin: true });
});
afterEach(() => vi.restoreAllMocks());

/** 縦横だけ正しい、構造として読める JPEG。exif を付けると APP1 (Exif) の区切りを入れる。 */
function jpeg(width: number, height: number, exif = false): Uint8Array {
  const seg = (marker: number, body: number[]) => [0xff, marker, ((body.length + 2) >> 8) & 0xff, (body.length + 2) & 0xff, ...body];
  const bytes = [
    0xff, 0xd8,
    ...seg(0xe0, [0x4a, 0x46, 0x49, 0x46, 0x00, 1, 1, 0, 0, 1, 0, 1, 0, 0]),
    ...(exif ? seg(0xe1, [0x45, 0x78, 0x69, 0x66, 0, 0, 0x47, 0x50, 0x53]) : []),
    ...seg(0xfe, [0x63, 0x6f, 0x6d]),
    ...seg(0xc0, [8, (height >> 8) & 0xff, height & 0xff, (width >> 8) & 0xff, width & 0xff, 1, 1, 0x11, 0]),
    ...seg(0xda, [1, 1, 0, 0, 0x3f, 0]),
    0x12, 0x34, 0x56,
    0xff, 0xd9,
  ];
  return new Uint8Array(bytes);
}

async function register(uid = ARTIST, body: Record<string, unknown> = {}) {
  return callJson("PUT", "/me/fanart-artist", {
    headers: await bearer(uid),
    body: { name: "はるかぜ", agreed_to_rules: true, ...body },
  });
}

async function post(uid = ARTIST, meta: Record<string, unknown> = {}, size: [number, number] = [1200, 1600]) {
  const form = new FormData();
  form.set("meta", JSON.stringify({ agreed_to_rules: true, idol_ids: ["haruka"], ...meta }));
  form.set("image", new File([jpeg(size[0], size[1], true)], "image.jpg", { type: "image/jpeg" }));
  form.set("thumb", new File([jpeg(Math.round(size[0] * 0.4), Math.round(size[1] * 0.4))], "thumb.jpg", { type: "image/jpeg" }));
  const req = new Request(`${BASE}/fanart`, {
    method: "POST",
    headers: { "CF-Connecting-IP": TEST_IP, ...(await bearer(uid)) },
    body: form,
  });
  const res = await fetchWorker(req);
  return { status: res.status, body: (await res.json()) as any };
}

async function mod(id: string, action: string) {
  return callJson("POST", `/admin/fanart/${id}/status`, { headers: await bearer(ADMIN), body: { action } });
}

describe("JPEG の確かめ", () => {
  it("縦横を読み、Exif とコメントを落とし、色の区切りは残す", () => {
    const out = sanitizeJpeg(jpeg(640, 480, true))!;
    expect(out).toMatchObject({ width: 640, height: 480 });
    const hex = Array.from(out.bytes, (b) => b.toString(16).padStart(2, "0")).join("");
    expect(hex).not.toContain("ffe1");
    expect(hex).not.toContain("fffe");
    expect(hex).toContain("ffe0");
    expect(hex.endsWith("ffd9")).toBe(true);
  });
  it("JPEG でないもの・途中で切れたものは null", () => {
    expect(sanitizeJpeg(new Uint8Array([0x89, 0x50, 0x4e, 0x47]))).toBeNull();
    expect(sanitizeJpeg(jpeg(10, 10).subarray(0, 20))).toBeNull();
  });
  it("見た目のハッシュの違うビット数", () => {
    expect(hammingHex("0000000000000000", "0000000000000003")).toBe(2);
    expect(hammingHex("ffffffffffffffff", "0000000000000000")).toBe(64);
  });
});

describe("入力の確かめ", () => {
  it("作者登録は同意と名前が要る。pixiv と X は本人のページの URL だけ", () => {
    expect(validateArtistBody({ name: "a" }).ok).toBe(false);
    expect(validateArtistBody({ name: " ", agreed_to_rules: true }).ok).toBe(false);
    expect(validateArtistBody({ name: "あ".repeat(21), agreed_to_rules: true }).ok).toBe(false);
    expect(validateArtistBody({ name: "a", agreed_to_rules: true, pixiv_url: "https://example.com/u" }).ok).toBe(false);
    const ok = validateArtistBody({ name: "a", agreed_to_rules: true, pixiv_url: "https://www.pixiv.net/users/123/", x_url: "https://x.com/haru_kaze?s=1" });
    expect(ok).toEqual({ ok: true, value: { name: "a", pixivUrl: "https://www.pixiv.net/users/123", xUrl: "https://x.com/haru_kaze" } });
  });
  it("投稿はアイドルが 1 人以上要る。元の投稿は pixiv・X・Bluesky の作品の URL だけ", () => {
    expect(validateFanartMeta({ agreed_to_rules: true, idol_ids: [] }).ok).toBe(false);
    expect(validateFanartMeta({ idol_ids: ["a"] }).ok).toBe(false);
    expect(validateFanartMeta({ agreed_to_rules: true, idol_ids: ["a"], source_url: "https://example.com/1" }).ok).toBe(false);
    expect(validateFanartMeta({ agreed_to_rules: true, idol_ids: ["a"], dhash: "xyz" }).ok).toBe(false);
    const v = validateFanartMeta({ agreed_to_rules: true, idol_ids: ["a", "a", "b"], song_ids: ["s"], source_url: "https://www.pixiv.net/artworks/99" });
    expect(v.ok && v.value.tags).toEqual([
      { kind: "idol", id: "a" },
      { kind: "idol", id: "b" },
      { kind: "song", id: "s" },
    ]);
  });
  it("元の投稿の X が作者登録の X と違えば疑う", () => {
    expect(sourceMismatch("https://x.com/haru/status/1", "https://x.com/Haru")).toBe(false);
    expect(sourceMismatch("https://x.com/other/status/1", "https://x.com/haru")).toBe(true);
    expect(sourceMismatch("https://x.com/other/status/1", null)).toBe(true);
    expect(sourceMismatch("https://www.pixiv.net/artworks/1", null)).toBe(false);
  });
});

describe("ファンアート", () => {
  it("作者登録が無いと投稿できない。未ログインは 401", async () => {
    expect((await post()).status).toBe(409);
    expect((await callJson("GET", "/me/fanart-artist")).status).toBe(401);
    const me = await callJson("GET", "/me/fanart-artist", { headers: await bearer(ARTIST) });
    expect(me.body).toEqual({ artist: null });
  });

  it("最初の 2 枚は確認待ち。公開を 2 回認めると以降はすぐ公開", async () => {
    const reg = await register();
    expect(reg.status).toBe(200);
    expect(reg.body.artist).toMatchObject({ name: "はるかぜ", trusted: false });
    expect(JSON.stringify(reg.body)).not.toContain(ARTIST);

    const first = await post();
    expect(first.status).toBe(201);
    expect(first.body.fanart).toMatchObject({ status: "pending", hold_reason: "first_posts", width: 1200, height: 1600, idol_ids: ["haruka"] });
    // 確認待ちは一覧にも 1 枚取りにも出ない。画像は署名つきの URL でだけ見える。
    expect((await callJson("GET", "/fanart?idol=haruka")).body.fanarts).toHaveLength(0);
    expect((await callJson("GET", `/fanart/${first.body.fanart.id}`)).status).toBe(404);
    expect((await call("GET", `/fanart/${first.body.fanart.id}/image?size=full`)).status).toBe(404);
    const signed = new URL(first.body.fanart.image_url);
    const img = await call("GET", `${signed.pathname}${signed.search}`);
    expect(img.status).toBe(200);
    const bytes = new Uint8Array(await img.arrayBuffer());
    expect(Array.from(bytes.subarray(0, 2))).toEqual([0xff, 0xd8]);
    expect(bytes.some((b, i) => b === 0xff && bytes[i + 1] === 0xe1)).toBe(false);

    expect((await mod(first.body.fanart.id, "approve")).body).toEqual({ status: "published" });
    const second = await post();
    expect(second.body.fanart.status).toBe("pending");
    await mod(second.body.fanart.id, "approve");
    const third = await post(ARTIST, { song_ids: ["otome"] });
    expect(third.body.fanart).toMatchObject({ status: "published", hold_reason: null });

    const list = await callJson("GET", "/fanart?idol=haruka&v=1");
    expect(list.body.total).toBe(3);
    expect(list.body.fanarts.map((f: { id: string }) => f.id)).toContain(third.body.fanart.id);
    expect(list.body.fanarts[0].artist).toMatchObject({ name: "はるかぜ" });
    expect(JSON.stringify(list.body)).not.toContain(ARTIST);
    expect((await callJson("GET", "/fanart?song=otome")).body.total).toBe(1);
    expect((await call("GET", `/fanart/${third.body.fanart.id}/image?size=thumb`)).status).toBe(200);
  });

  it("他の人の絵とほぼ同じなら、信頼された作者でも確認待ち", async () => {
    await register();
    await register(OTHER, { name: "別の人" });
    await env.DB.prepare("UPDATE fanart_artists SET approved_count = 5").run();
    const original = await post(OTHER, { dhash: "0f0f0f0f0f0f0f0f" });
    expect(original.body.fanart.status).toBe("published");
    const copy = await post(ARTIST, { dhash: "0f0f0f0f0f0f0f0e" });
    expect(copy.body.fanart).toMatchObject({ status: "pending", hold_reason: "similar" });
    const xMismatch = await post(ARTIST, { source_url: "https://x.com/someone/status/1" });
    expect(xMismatch.body.fanart).toMatchObject({ status: "pending", hold_reason: "source_mismatch" });
  });

  it("2 人から通報が届くと隠れる。戻すと通報は数え直し", async () => {
    await register();
    await env.DB.prepare("UPDATE fanart_artists SET approved_count = 5").run();
    const { body } = await post();
    const id = body.fanart.id;
    const report = async (uid: string) => callJson("POST", `/fanart/${id}/report`, { headers: await bearer(uid), body: { reason: "copied" } });
    expect((await report(ARTIST)).status).toBe(400);
    expect((await report(OTHER)).body).toEqual({ reported: true });
    expect((await report(OTHER)).body).toEqual({ reported: true, duplicate: true });
    expect((await row<{ status: string }>("SELECT status FROM fanarts WHERE id = ?", id))!.status).toBe("published");
    await report(THIRD);
    expect((await row<{ status: string }>("SELECT status FROM fanarts WHERE id = ?", id))!.status).toBe("hidden");
    expect((await callJson("GET", "/fanart?idol=haruka&v=2")).body.fanarts).toHaveLength(0);
    await mod(id, "restore");
    expect((await row<{ status: string; report_count: number }>("SELECT status, report_count FROM fanarts WHERE id = ?", id))).toEqual({ status: "published", report_count: 0 });
    expect((await callJson("POST", `/fanart/${id}/report`, { headers: await bearer(OTHER), body: { reason: "nope" } })).status).toBe(400);
  });

  it("♡ は 1 人 1 回。自分の投稿は確認待ちも含めて見える。作者が消すと画像も消える", async () => {
    await register();
    const { body } = await post();
    const id = body.fanart.id;
    expect((await callJson("POST", `/fanart/${id}/like`, { headers: await bearer(OTHER) })).status).toBe(404);
    await mod(id, "approve");
    const h = await bearer(OTHER);
    await callJson("POST", `/fanart/${id}/like`, { headers: h });
    const liked = await callJson("POST", `/fanart/${id}/like`, { headers: h });
    expect(liked.body).toEqual({ liked: true, like_count: 1 });
    expect((await callJson("GET", "/me/fanart-likes", { headers: h })).body.ids).toEqual([id]);

    const mine = await callJson("GET", "/me/fanart", { headers: await bearer(ARTIST) });
    expect(mine.body.fanarts.map((f: { status: string }) => f.status)).toEqual(["published"]);

    expect((await callJson("DELETE", `/fanart/${id}`, { headers: h })).status).toBe(409);
    expect((await callJson("DELETE", `/fanart/${id}`, { headers: await bearer(ARTIST) })).body).toEqual({ deleted: true });
    expect(await env.FANART!.get(`fanart/${id}/full.jpg`)).toBeNull();
    expect((await callJson("GET", `/fanart/${id}?v=2`)).status).toBe(404);
  });

  it("見ない作者を登録・解除できる", async () => {
    const reg = await register();
    const artistId = reg.body.artist.id;
    const h = await bearer(OTHER);
    expect((await callJson("PUT", `/me/fanart-blocks/${artistId}`, { headers: h })).body).toEqual({ blocked: true });
    expect((await callJson("GET", "/me/fanart-blocks", { headers: h })).body.artists).toEqual([{ id: artistId, name: "はるかぜ" }]);
    expect((await callJson("PUT", `/me/fanart-blocks/${artistId}`, { headers: await bearer(ARTIST) })).status).toBe(400);
    await callJson("DELETE", `/me/fanart-blocks/${artistId}`, { headers: h });
    expect((await callJson("GET", "/me/fanart-blocks", { headers: h })).body.artists).toEqual([]);
  });

  it("モデレーター以外は状態を変えられない", async () => {
    await register();
    const { body } = await post();
    expect((await callJson("POST", `/admin/fanart/${body.fanart.id}/status`, { headers: await bearer(OTHER), body: { action: "approve" } })).status).toBe(403);
    expect((await mod(body.fanart.id, "restore")).status).toBe(409);
    expect((await mod(body.fanart.id, "reject")).body).toEqual({ status: "rejected" });
    expect(await env.FANART!.get(`fanart/${body.fanart.id}/thumb.jpg`)).toBeNull();
  });

  it("退会すると作者登録・絵・画像が消える", async () => {
    await register();
    const { body } = await post();
    expect((await callJson("DELETE", "/users/me", { headers: await bearer(ARTIST) })).status).toBe(200);
    expect(await row("SELECT 1 FROM fanart_artists WHERE user_id = ?", ARTIST)).toBeNull();
    expect(await row("SELECT 1 FROM fanarts WHERE id = ?", body.fanart.id)).toBeNull();
    expect(await env.FANART!.get(`fanart/${body.fanart.id}/full.jpg`)).toBeNull();
  });
});
