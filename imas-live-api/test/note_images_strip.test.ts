// ノートに貼る画像 (routes/note_images.ts) の、test/note_images.test.ts で通っていない分。
//   - PNG・WebP の付帯情報 (位置情報・注記) の外し方と、壊れた形を断ること
//   - JPEG の端 (詰め物の 0xFF、IPTC・コメント、SOS の前の EOI、壊れた長さ)
//   - 種類の見分けの端と、本文の中の自前の画像 id の拾い方
//   - 上げる口の断り方 (置き場が無い・大きすぎる・壊れている・回数・枚数)

import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { NOTE_IMAGE_PREFIX, ownImageIds, sniffImage, stripMetadata } from "../src/routes/note_images";
import { BASE, TEST_IP, bearer, fetchWorker, makeEnv } from "./support/worker";
import { exec, insertUser, row } from "./support/d1";
import { env } from "cloudflare:test";
import type { Env } from "../src/env";

const A = "001094.strip_a";

beforeEach(async () => {
  vi.spyOn(console, "log").mockImplementation(() => undefined);
  await insertUser(A, { displayName: "A" });
});
afterEach(() => vi.restoreAllMocks());

const enc = new TextEncoder();
const bytes = (...parts: Array<number[] | Uint8Array | string>): Uint8Array => {
  const arrs = parts.map((p) => (typeof p === "string" ? enc.encode(p) : p instanceof Uint8Array ? p : new Uint8Array(p)));
  const out = new Uint8Array(arrs.reduce((n, a) => n + a.length, 0));
  let at = 0;
  for (const a of arrs) { out.set(a, at); at += a.length; }
  return out;
};
const ascii = (b: Uint8Array) => String.fromCharCode(...b);

// ---- PNG ----
const PNG_SIG = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a];
/** 長さ (BE 4) + 種類 + 中身 + CRC もどき (4)。CRC は読まないので 0 でよい。 */
function pngChunk(type: string, data: number[] | string): Uint8Array {
  const body = typeof data === "string" ? enc.encode(data) : new Uint8Array(data);
  const len = body.length;
  return bytes([(len >>> 24) & 0xff, (len >> 16) & 0xff, (len >> 8) & 0xff, len & 0xff], type, body, [0, 0, 0, 0]);
}
function pngTypes(b: Uint8Array): string[] {
  const out: string[] = [];
  let i = 8;
  while (i + 12 <= b.length) {
    const len = (b[i] << 24) + (b[i + 1] << 16) + (b[i + 2] << 8) + b[i + 3];
    out.push(ascii(b.subarray(i + 4, i + 8)));
    i += 12 + len;
  }
  return out;
}
const pngWithText = () =>
  bytes(
    PNG_SIG,
    pngChunk("IHDR", [0, 0, 0, 1, 0, 0, 0, 1, 8, 2, 0, 0, 0]),
    pngChunk("tEXt", "Author\0someone"),
    pngChunk("eXIf", "GPS 35.6 139.7"),
    pngChunk("zTXt", "Comment\0\0xx"),
    pngChunk("iTXt", "XML\0\0\0\0\0<x/>"),
    pngChunk("IDAT", [1, 2, 3, 4]),
    pngChunk("IEND", [])
  );

// ---- WebP ----
/** 種類 (4) + 長さ (LE 4) + 中身 + 奇数なら詰め物 1 バイト。 */
function riffChunk(type: string, data: number[] | string): Uint8Array {
  const body = typeof data === "string" ? enc.encode(data) : new Uint8Array(data);
  const len = body.length;
  return bytes(type, [len & 0xff, (len >> 8) & 0xff, (len >> 16) & 0xff, (len >>> 24) & 0xff], body, len & 1 ? [0] : []);
}
function webp(...chunks: Uint8Array[]): Uint8Array {
  const body = bytes(...chunks);
  const size = 4 + body.length;
  return bytes("RIFF", [size & 0xff, (size >> 8) & 0xff, (size >> 16) & 0xff, (size >>> 24) & 0xff], "WEBP", body);
}
function riffTypes(b: Uint8Array): string[] {
  const out: string[] = [];
  let i = 12;
  while (i + 8 <= b.length) {
    const len = b[i + 4] | (b[i + 5] << 8) | (b[i + 6] << 16) | (b[i + 7] << 24);
    out.push(ascii(b.subarray(i, i + 4)));
    i += 8 + len + (len & 1);
  }
  return out;
}
const riffSize = (b: Uint8Array) => b[4] | (b[5] << 8) | (b[6] << 16) | (b[7] << 24);
// VP8X の印: 0x10 (透明) | 0x08 (EXIF) | 0x04 (XMP)
const VP8X = () => riffChunk("VP8X", [0x1c, 0, 0, 0, 0, 0, 0, 0, 0, 0]);

// ---- JPEG ----
const seg = (m: number, body: number[]) => [0xff, m, ((body.length + 2) >> 8) & 0xff, (body.length + 2) & 0xff, ...body];

describe("PNG の付帯情報", () => {
  it("tEXt・eXIf・zTXt・iTXt を外し、ほかの塊は順番どおり残す", () => {
    const out = stripMetadata(pngWithText(), "png")!;
    expect(Array.from(out.subarray(0, 8))).toEqual(PNG_SIG);
    expect(pngTypes(out)).toEqual(["IHDR", "IDAT", "IEND"]);
    expect(ascii(out)).not.toContain("GPS");
    expect(ascii(out)).not.toContain("someone");
  });

  it("塊の長さが中身より長い・IEND で終わらないものは壊れているとみなす", () => {
    const full = pngWithText();
    expect(stripMetadata(full.subarray(0, full.length - 6), "png")).toBeNull();
    const noEnd = bytes(PNG_SIG, pngChunk("IHDR", [0, 0, 0, 1]), pngChunk("IDAT", [1]));
    expect(stripMetadata(noEnd, "png")).toBeNull();
  });
});

describe("WebP の付帯情報", () => {
  it("EXIF・XMP の塊を外し、VP8X の印を消し、RIFF の大きさを直す", () => {
    const src = webp(VP8X(), riffChunk("EXIF", "GPS 35.6"), riffChunk("VP8 ", [1, 2, 3]), riffChunk("XMP ", "<x:xmpmeta/>"));
    const out = stripMetadata(src, "webp")!;
    expect(ascii(out.subarray(0, 4))).toBe("RIFF");
    expect(ascii(out.subarray(8, 12))).toBe("WEBP");
    expect(riffTypes(out)).toEqual(["VP8X", "VP8 "]);
    expect(out[12 + 8]).toBe(0x10); // 透明の印だけ残る
    expect(riffSize(out)).toBe(out.length - 8);
    expect(ascii(out)).not.toContain("GPS");
    // 元の印は書き換えない (コピーして直す)
    expect(src[12 + 8]).toBe(0x1c);
  });

  it("奇数の長さの塊の詰め物を保つ", () => {
    const out = stripMetadata(webp(riffChunk("VP8L", [1, 2, 3]), riffChunk("EXIF", [9])), "webp")!;
    expect(riffTypes(out)).toEqual(["VP8L"]);
    expect(out.length).toBe(12 + 8 + 4);
    expect(riffSize(out)).toBe(out.length - 8);
  });

  it("塊の長さが中身より長いものは壊れているとみなす", () => {
    const src = webp(riffChunk("VP8 ", [1, 2, 3, 4]));
    expect(stripMetadata(src.subarray(0, src.length - 2), "webp")).toBeNull();
  });
});

describe("JPEG の端", () => {
  it("詰め物の 0xFF を読み飛ばし、APP13 (IPTC) とコメントも外す", () => {
    const src = new Uint8Array([
      0xff, 0xd8,
      0xff, ...seg(0xe0, [0x4a, 0x46]), // 詰め物の 0xFF のあとに APP0
      ...seg(0xed, [0x50, 0x68, 0x6f]), // APP13
      ...seg(0xfe, [0x68, 0x69]), // COM
      ...seg(0xda, [7]),
      0x01, 0xff, 0xd9,
    ]);
    const out = Array.from(stripMetadata(src, "jpg")!);
    expect(out).toEqual([0xff, 0xd8, ...seg(0xe0, [0x4a, 0x46]), ...seg(0xda, [7]), 0x01, 0xff, 0xd9]);
  });

  it("SOS の前に EOI が来たらそこで終える", () => {
    const src = new Uint8Array([0xff, 0xd8, ...seg(0xe0, [1]), 0xff, 0xd9, 0, 0]);
    expect(Array.from(stripMetadata(src, "jpg")!)).toEqual([0xff, 0xd8, ...seg(0xe0, [1]), 0xff, 0xd9]);
  });

  it("印の位置に 0xFF が無い・長さが 2 未満・SOS も EOI も無いものは壊れているとみなす", () => {
    expect(stripMetadata(new Uint8Array([0xff, 0xd8, 0x00, 0xe0, 0x00, 0x04, 1, 2]), "jpg")).toBeNull();
    expect(stripMetadata(new Uint8Array([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x01, 1, 2]), "jpg")).toBeNull();
    expect(stripMetadata(new Uint8Array([0xff, 0xd8, ...seg(0xe0, [1, 2])]), "jpg")).toBeNull();
  });

  it("GIF は付帯情報を持たないのでそのまま返す", () => {
    const gif = enc.encode("GIF89a\x01\x00\x01\x00");
    expect(stripMetadata(gif, "gif")).toBe(gif);
  });
});

describe("種類の見分け", () => {
  it("PNG・WebP・GIF87a を見分け、短すぎるものと RIFF でも WebP でないものは断る", () => {
    expect(sniffImage(new Uint8Array(PNG_SIG))).toBe("png");
    expect(sniffImage(webp(riffChunk("VP8 ", [1])))).toBe("webp");
    expect(sniffImage(enc.encode("GIF87a"))).toBe("gif");
    expect(sniffImage(new Uint8Array([0xff, 0xd8]))).toBeNull();
    expect(sniffImage(new Uint8Array(PNG_SIG.slice(0, 7)))).toBeNull();
    expect(sniffImage(enc.encode("RIFF\0\0\0\0WAVE"))).toBeNull();
    expect(sniffImage(enc.encode("GIF90a"))).toBeNull();
  });
});

describe("ownImageIds", () => {
  it("自前の画像の URL だけから id を拾い、重ねない", () => {
    const id = "abcdefgh2345";
    expect(
      ownImageIds([
        `${NOTE_IMAGE_PREFIX}${id}.jpg`,
        `${NOTE_IMAGE_PREFIX}${id}.jpg`,
        `${NOTE_IMAGE_PREFIX}zzzzzzzz.png`,
        `${NOTE_IMAGE_PREFIX}short.png`, // 8 文字未満
        `${NOTE_IMAGE_PREFIX}${id}.svg`, // 受けない種類
        `${NOTE_IMAGE_PREFIX}${id}.jpg?x=1`,
        `https://example.com/notes/img/${id}.jpg`,
      ])
    ).toEqual([id, "zzzzzzzz"]);
    expect(ownImageIds([])).toEqual([]);
  });
});

describe("POST /notes/images の断り方", () => {
  async function upload(body: Uint8Array, e: Env = makeEnv()) {
    const req = new Request(`${BASE}/notes/images`, {
      method: "POST",
      headers: { "CF-Connecting-IP": TEST_IP, "Content-Type": "image/png", ...(await bearer(A)) },
      body,
    });
    const res = await fetchWorker(req, e);
    return { status: res.status, body: (await res.json()) as any };
  }

  it("PNG は付帯情報を外して置く", async () => {
    const up = await upload(pngWithText());
    expect(up.status).toBe(201);
    expect(up.body.url).toBe(`${NOTE_IMAGE_PREFIX}${up.body.id}.png`);
    const obj = await env.NOTE_IMAGES!.get(`notes/${up.body.id}.png`);
    expect(obj!.httpMetadata?.contentType).toBe("image/png");
    const stored = new Uint8Array(await obj!.arrayBuffer());
    expect(pngTypes(stored)).toEqual(["IHDR", "IDAT", "IEND"]);
    expect(await row("SELECT author_id, ext, bytes FROM note_images WHERE id = ?", up.body.id)).toEqual({
      author_id: A, ext: "png", bytes: stored.length,
    });
  });

  it("画像の置き場が無ければ 503", async () => {
    const res = await upload(pngWithText(), makeEnv({ NOTE_IMAGES: undefined }));
    expect(res).toEqual({ status: 503, body: { error: "image upload is not available" } });
  });

  it("5MB を超えると 413", async () => {
    const big = new Uint8Array(5 * 1024 * 1024 + 1);
    big.set([0xff, 0xd8, 0xff]);
    const res = await upload(big);
    expect(res).toEqual({ status: 413, body: { error: "image is too large" } });
    expect(await row("SELECT COUNT(*) AS n FROM note_images")).toEqual({ n: 0 });
  });

  it("頭は画像でも中身が壊れていれば 400 で、何も置かない", async () => {
    const res = await upload(bytes(PNG_SIG, pngChunk("IHDR", [0, 0, 0, 1])));
    expect(res).toEqual({ status: 400, body: { error: "image is broken" } });
    expect(await row("SELECT COUNT(*) AS n FROM note_images")).toEqual({ n: 0 });
  });

  it("1 日の回数を使い切ると 429", async () => {
    await exec(
      "INSERT INTO rate_limits (user_id, action, date, count) VALUES (?, 'note_image', ?, 60)",
      A, new Date().toISOString().slice(0, 10)
    );
    expect((await upload(pngWithText())).status).toBe(429);
  });

  it("持てる枚数 (1000 枚) に届いていれば 429 で、何も置かない", async () => {
    await exec(
      `WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM n WHERE i < 1000)
       INSERT INTO note_images (id, author_id, ext, bytes) SELECT printf('img%08d', i), ?, 'jpg', 1 FROM n`,
      A
    );
    const res = await upload(pngWithText());
    expect(res).toEqual({ status: 429, body: { error: "too many images" } });
    expect(await row("SELECT COUNT(*) AS n FROM note_images WHERE author_id = ?", A)).toEqual({ n: 1000 });
  });
});
