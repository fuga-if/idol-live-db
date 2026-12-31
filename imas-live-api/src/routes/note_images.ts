// routes/note_images.ts — ノートに貼る画像。書き手がアプリから上げ、R2 (NOTE_IMAGES) に置く。
//
//   POST   /notes/images              上げる (要ログイン)。本体は画像のバイト列そのもの。返すのは { id, url }
//   GET    /note-images/:id.:ext      中身 (Web の Worker が /notes/img/:id.:ext として出す。WebReader だけが通す)
//   DELETE /me/note-images/:id        自分の画像を消す
//
// 種類は送られてきた Content-Type ではなく中身の頭の数バイトで決める (jpg / png / webp / gif)。
// 写真の位置情報などが漏れないよう、JPEG・PNG・WebP の付帯情報 (EXIF・XMP・文字の注記) は外して置く。
// 見せる条件と消すときの決まりは migrations/0061_note_images.sql。
// 他人の著作物の無断転載は規約で禁止し、通報 (権利侵害) が集まったノートは伏せる = 画像も出なくなる。

import { notesDocs } from "./notes_doc";
import type { AuthUser } from "../auth";
import { checkRateLimit } from "../rate_limit";
import { upsertUser } from "../users";
import { guarded, type RawParams, type Route } from "../routing";
import type { RouteContext } from "./context";
import { authUser } from "./steps";
import { requireActiveUser } from "./guards";

/** Web に出すときの URL の頭。imas-article の OWN_IMAGE_PREFIX と同じにする。 */
export const NOTE_IMAGE_PREFIX = "https://idollivedb.fugaapp.site/notes/img/";
/** 1 枚の大きさの上限。アプリは長辺 2048px の JPEG に縮めてから送る。 */
export const MAX_IMAGE_BYTES = 5 * 1024 * 1024;
/** 1 人が持てる枚数の上限 (使っていない画像は 30 日で消えるので、普通は届かない)。 */
export const MAX_IMAGES_PER_USER = 1000;
/** どのノートにも使われていない画像を残しておく日数 (下書きのため)。 */
export const UNUSED_IMAGE_DAYS = 30;

const TYPES = { jpg: "image/jpeg", png: "image/png", webp: "image/webp", gif: "image/gif" } as const;
export type ImageExt = keyof typeof TYPES;
const FILE = /^([a-z0-9]{8,32})\.(jpg|png|webp|gif)$/;

const key = (id: string, ext: string) => `notes/${id}.${ext}`;

/** 本文の中の自前の画像の id (重ならないように)。 */
export function ownImageIds(urls: string[]): string[] {
  const out = new Set<string>();
  for (const u of urls) {
    if (!u.startsWith(NOTE_IMAGE_PREFIX)) continue;
    const m = u.slice(NOTE_IMAGE_PREFIX.length).match(FILE);
    if (m) out.add(m[1]);
  }
  return [...out];
}

/** 頭の数バイトから種類を決める。知らないものは null。 */
export function sniffImage(b: Uint8Array): ImageExt | null {
  if (b.length >= 3 && b[0] === 0xff && b[1] === 0xd8 && b[2] === 0xff) return "jpg";
  if (b.length >= 8 && [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a].every((v, i) => b[i] === v)) return "png";
  if (b.length >= 12 && ascii(b, 0, 4) === "RIFF" && ascii(b, 8, 4) === "WEBP") return "webp";
  if (b.length >= 6 && (ascii(b, 0, 6) === "GIF87a" || ascii(b, 0, 6) === "GIF89a")) return "gif";
  return null;
}

function ascii(b: Uint8Array, at: number, len: number): string {
  return String.fromCharCode(...b.subarray(at, at + len));
}

/** 付帯情報 (位置情報・撮影機器・注記) を外す。読めない形なら null (= 受け取らない)。 */
export function stripMetadata(b: Uint8Array, ext: ImageExt): Uint8Array | null {
  if (ext === "jpg") return stripJpeg(b);
  if (ext === "png") return stripPng(b);
  if (ext === "webp") return stripWebp(b);
  return b;
}

/** JPEG: APP1 (EXIF・XMP)・APP13 (IPTC)・COM を落とす。SOS から先はそのまま。 */
function stripJpeg(b: Uint8Array): Uint8Array | null {
  const parts: Uint8Array[] = [b.subarray(0, 2)];
  let i = 2;
  while (i + 4 <= b.length) {
    if (b[i] !== 0xff) return null;
    const marker = b[i + 1];
    if (marker === 0xff) { i += 1; continue; }
    if (marker === 0xd9) { parts.push(b.subarray(i, i + 2)); return concat(parts); }
    const len = (b[i + 2] << 8) | b[i + 3];
    if (len < 2 || i + 2 + len > b.length) return null;
    if (marker === 0xda) { parts.push(b.subarray(i)); return concat(parts); }
    const drop = marker === 0xe1 || marker === 0xed || marker === 0xfe;
    if (!drop) parts.push(b.subarray(i, i + 2 + len));
    i += 2 + len;
  }
  return null;
}

/** PNG: eXIf と文字の注記 (tEXt・zTXt・iTXt) を落とす。 */
function stripPng(b: Uint8Array): Uint8Array | null {
  const parts: Uint8Array[] = [b.subarray(0, 8)];
  let i = 8;
  while (i + 12 <= b.length) {
    const len = ((b[i] << 24) >>> 0) + (b[i + 1] << 16) + (b[i + 2] << 8) + b[i + 3];
    const end = i + 12 + len;
    if (end > b.length) return null;
    const type = ascii(b, i + 4, 4);
    if (!["eXIf", "tEXt", "zTXt", "iTXt"].includes(type)) parts.push(b.subarray(i, end));
    i = end;
    if (type === "IEND") return concat(parts);
  }
  return null;
}

/** WebP: EXIF・XMP の塊を落とし、VP8X の印と RIFF の大きさを直す。 */
function stripWebp(b: Uint8Array): Uint8Array | null {
  const parts: Uint8Array[] = [];
  let i = 12;
  while (i + 8 <= b.length) {
    const type = ascii(b, i, 4);
    const len = b[i + 4] | (b[i + 5] << 8) | (b[i + 6] << 16) | ((b[i + 7] << 24) >>> 0);
    const end = i + 8 + len + (len & 1);
    if (i + 8 + len > b.length) return null;
    if (type === "VP8X") {
      const chunk = b.slice(i, Math.min(end, b.length));
      chunk[8] &= ~0x0c; // EXIF (0x08)・XMP (0x04) の印を消す
      parts.push(chunk);
    } else if (type !== "EXIF" && type !== "XMP ") {
      parts.push(b.subarray(i, Math.min(end, b.length)));
    }
    i = end;
  }
  const body = concat(parts);
  const out = new Uint8Array(12 + body.length);
  out.set(b.subarray(0, 12));
  const size = 4 + body.length;
  out[4] = size & 0xff; out[5] = (size >> 8) & 0xff; out[6] = (size >> 16) & 0xff; out[7] = (size >>> 24) & 0xff;
  out.set(body, 12);
  return out;
}

function concat(parts: Uint8Array[]): Uint8Array {
  const out = new Uint8Array(parts.reduce((n, p) => n + p.length, 0));
  let at = 0;
  for (const p of parts) { out.set(p, at); at += p.length; }
  return out;
}

function newImageId(): string {
  const alphabet = "abcdefghijkmnpqrstuvwxyz23456789";
  return Array.from(crypto.getRandomValues(new Uint8Array(16)), (x) => alphabet[x % alphabet.length]).join("");
}

/** 本文で使う自前の画像が、どれも書いた本人のものか。違うものがあれば最初の 1 つの id。 */
export async function foreignImage(db: D1Database, uid: string, ids: string[]): Promise<string | null> {
  if (!ids.length) return null;
  const { results } = await db
    .prepare(`SELECT id FROM note_images WHERE author_id = ? AND id IN (${ids.map(() => "?").join(",")})`)
    .bind(uid, ...ids)
    .all<{ id: string }>();
  const mine = new Set((results ?? []).map((r) => r.id));
  return ids.find((id) => !mine.has(id)) ?? null;
}

/** ノートが使う画像を入れ直す文。 */
export function imageUseStatements(db: D1Database, noteId: string, ids: string[]): D1PreparedStatement[] {
  return [
    db.prepare("DELETE FROM note_image_uses WHERE note_id = ?").bind(noteId),
    ...ids.map((id) => db.prepare("INSERT OR IGNORE INTO note_image_uses (note_id, image_id) VALUES (?, ?)").bind(noteId, id)),
  ];
}

/**
 * ノートの画像のエッジキャッシュを捨てる (伏せた・消したときにすぐ見えなくするため)。
 * API の公開 GET は index.ts でこの PoP のキャッシュに載る。Web の Worker からは https://api.internal で来る。
 */
export async function purgeNoteImages(ctx: Pick<RouteContext, "env" | "url" | "waitUntil">, noteId: string): Promise<void> {
  const { results } = await ctx.env.DB.prepare(
    "SELECT i.id, i.ext FROM note_image_uses u JOIN note_images i ON i.id = u.image_id WHERE u.note_id = ?"
  ).bind(noteId).all<{ id: string; ext: string }>();
  for (const r of results ?? []) {
    for (const origin of [ctx.url.origin, "https://api.internal"]) {
      ctx.waitUntil?.(caches.default.delete(new Request(`${origin}/note-images/${r.id}.${r.ext}`, { method: "GET" })));
    }
  }
}

/** 画像を R2 と表から消す。 */
async function deleteImages(db: D1Database, bucket: R2Bucket | undefined, rows: { id: string; ext: string }[]): Promise<void> {
  if (!rows.length) return;
  if (bucket) await bucket.delete(rows.map((r) => key(r.id, r.ext)));
  for (let i = 0; i < rows.length; i += 50) {
    const ids = rows.slice(i, i + 50).map((r) => r.id);
    const marks = ids.map(() => "?").join(",");
    await db.batch([
      db.prepare(`DELETE FROM note_image_uses WHERE image_id IN (${marks})`).bind(...ids),
      db.prepare(`DELETE FROM note_images WHERE id IN (${marks})`).bind(...ids),
    ]);
  }
}

/** ノートを消したとき: そのノートの画像のうち、ほかのノートで使っていないものを消す。 */
export async function deleteNoteImages(db: D1Database, bucket: R2Bucket | undefined, noteId: string): Promise<void> {
  const { results } = await db
    .prepare(
      `SELECT i.id, i.ext FROM note_image_uses u JOIN note_images i ON i.id = u.image_id
        WHERE u.note_id = ?1
          AND NOT EXISTS (SELECT 1 FROM note_image_uses o JOIN notes n ON n.id = o.note_id
                           WHERE o.image_id = u.image_id AND o.note_id <> ?1 AND n.status <> 'removed')`
    )
    .bind(noteId)
    .all<{ id: string; ext: string }>();
  await db.prepare("DELETE FROM note_image_uses WHERE note_id = ?").bind(noteId).run();
  await deleteImages(db, bucket, results ?? []);
}

/** 退会したとき: その人の画像を全部消す。 */
export async function deleteUserImages(db: D1Database, bucket: R2Bucket | undefined, uid: string): Promise<void> {
  const { results } = await db.prepare("SELECT id, ext FROM note_images WHERE author_id = ?").bind(uid).all<{ id: string; ext: string }>();
  await deleteImages(db, bucket, results ?? []);
}

/** 日次の掃除: どの (消していない) ノートにも使われないまま 30 日たった画像を消す。1 回 200 枚まで。 */
export async function sweepUnusedImages(db: D1Database, bucket: R2Bucket | undefined): Promise<void> {
  const { results } = await db
    .prepare(
      `SELECT i.id, i.ext FROM note_images i
        WHERE i.created_at < datetime('now', ?)
          AND NOT EXISTS (SELECT 1 FROM note_image_uses u JOIN notes n ON n.id = u.note_id
                           WHERE u.image_id = i.id AND n.status <> 'removed')
        LIMIT 200`
    )
    .bind(`-${UNUSED_IMAGE_DAYS} days`)
    .all<{ id: string; ext: string }>();
  await deleteImages(db, bucket, results ?? []);
}

export const noteImagesRoutes: readonly Route[] = [
  { method: "POST", path: "/notes/images", handler: guarded(authUser)(postNoteImage), doc: notesDocs.uploadImage },
  { method: "DELETE", path: "/me/note-images/:id{[a-z0-9]{8,32}}", handler: guarded(authUser)(deleteNoteImage), doc: notesDocs.removeImage },
  { method: "GET", path: "/note-images/:file{[a-z0-9]{8,32}\\.(?:jpg|png|webp|gif)}", handler: (ctx, p) => getNoteImageFile(ctx, p), doc: notesDocs.imageFile },
];

async function postNoteImage(ctx: RouteContext, { user }: { user: AuthUser }): Promise<Response | null> {
  const { request, env, json, error } = ctx;
  if (!env.NOTE_IMAGES) return error("image upload is not available", 503);
  const declared = Number(request.headers.get("Content-Length") ?? "0");
  if (declared > MAX_IMAGE_BYTES) return error("image is too large", 413);
  const [inactive, rl] = await Promise.all([requireActiveUser(ctx, user), checkRateLimit(env.DB, user.uid, "note_image")]);
  if (inactive) return inactive;
  if (!rl.allowed) return ctx.rateLimitResponse(rl.used, rl.limit, rl.reset_at);
  const raw = new Uint8Array(await request.arrayBuffer());
  if (raw.length > MAX_IMAGE_BYTES) return error("image is too large", 413);
  const ext = sniffImage(raw);
  if (!ext) return error("only JPEG, PNG, WebP and GIF images can be uploaded", 415);
  const clean = stripMetadata(raw, ext);
  if (!clean) return error("image is broken", 400);
  const count = await env.DB.prepare("SELECT COUNT(*) AS n FROM note_images WHERE author_id = ?").bind(user.uid).first<{ n: number }>();
  if ((count?.n ?? 0) >= MAX_IMAGES_PER_USER) return error("too many images", 429);
  await upsertUser(env, user.uid);
  const id = newImageId();
  await env.NOTE_IMAGES.put(key(id, ext), clean, { httpMetadata: { contentType: TYPES[ext] } });
  await env.DB.prepare("INSERT INTO note_images (id, author_id, ext, bytes) VALUES (?, ?, ?, ?)").bind(id, user.uid, ext, clean.length).run();
  return json({ id, url: `${NOTE_IMAGE_PREFIX}${id}.${ext}` }, 201);
}

async function deleteNoteImage(ctx: RouteContext, { user }: { user: AuthUser }, p: RawParams): Promise<Response | null> {
  const { env, json, error } = ctx;
  const row = await env.DB.prepare("SELECT id, ext FROM note_images WHERE id = ? AND author_id = ?").bind(p.id, user.uid).first<{ id: string; ext: string }>();
  if (!row) return error("Image not found", 404);
  await deleteImages(env.DB, env.NOTE_IMAGES, [row]);
  return json({ deleted: true });
}

async function getNoteImageFile(ctx: RouteContext, p: RawParams): Promise<Response | null> {
  const { env, error } = ctx;
  const [id, ext] = p.file.split(".");
  const row = await env.DB.prepare(
    `SELECT i.ext,
            EXISTS (SELECT 1 FROM note_image_uses u JOIN notes n ON n.id = u.note_id WHERE u.image_id = i.id AND n.status = 'published') AS shown,
            EXISTS (SELECT 1 FROM note_image_uses u JOIN notes n ON n.id = u.note_id WHERE u.image_id = i.id AND n.status <> 'removed') AS used,
            i.created_at >= datetime('now', ?) AS fresh
       FROM note_images i WHERE i.id = ?`
  ).bind(`-${UNUSED_IMAGE_DAYS} days`, id).first<{ ext: string; shown: number; used: number; fresh: number }>();
  const visible = row && row.ext === ext && (row.shown === 1 || (row.used === 0 && row.fresh === 1));
  const obj = visible && env.NOTE_IMAGES ? await env.NOTE_IMAGES.get(key(id, ext)) : null;
  if (!obj) return error("Image not found", 404);
  return new Response(obj.body, {
    headers: {
      "Content-Type": TYPES[ext as ImageExt],
      // 伏せたら早めに見えなくなるよう、長くは持たせない。
      "Cache-Control": "public, max-age=600",
      "X-Content-Type-Options": "nosniff",
      "Content-Security-Policy": "default-src 'none'; sandbox",
      "Cross-Origin-Resource-Policy": "same-site",
    },
  });
}
