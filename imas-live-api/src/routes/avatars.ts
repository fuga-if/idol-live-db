// routes/avatars.ts — ユーザーごとのプロフィール画像。本人がアプリから上げ、R2 (NOTE_IMAGES) の avatars/ に置く。
//
//   PUT    /me/avatar                 上げる・差し替える (要ログイン)。本体は画像のバイト列そのもの。返すのは { avatarUrl }
//   DELETE /me/avatar                 外す。自前の画像があればそれを消す (Google の写真があればそれに戻る)。
//                                     自前の画像が無いとき (Google の写真を出しているとき) は Google の写真を隠す (頭文字に戻る)
//   DELETE /admin/users/:id/avatar    運営が消す (モデレーター)
//   GET    /avatars/:file             中身。アプリはこの口を直接、Web は /notes/avatars/:file を Worker 経由 (WebReader) で読む
//
// 種類は中身の頭の数バイトで決める (jpg / png / webp。動く GIF は受けない)。付帯情報 (EXIF 等) は外して置く。
// ファイル名は上げるたびに新しいランダムの名前 (= 版) なので、同じ名前の中身は変わらない。
// 見せるのは users.avatar_file がその名前の行があるときだけ。差し替え・削除・退会で R2 からも消す。
// 出す順は 自前の画像 → Google ログインの写真 (users.avatar_url、lh3.googleusercontent.com だけ) → 頭文字 (null)。
// Google の写真は avatar_google_hidden = 1 で隠す (migrations/0063)。

import { accountDocs } from "./account_doc";
import type { AuthUser } from "../auth";
import { checkRateLimit } from "../rate_limit";
import { checkIsAdmin } from "../users";
import { guarded, type RawParams, type Route } from "../routing";
import type { RouteContext } from "./context";
import { authUser } from "./steps";
import { decodePathParam, requireActiveUser } from "./guards";
import { sniffImage, stripMetadata } from "./note_images";

/** 表示に使う URL の頭。Web の Worker が /notes/avatars/:file を API の /avatars/:file につなぐ。 */
export const AVATAR_PREFIX = "https://idollivedb.fugaapp.site/notes/avatars/";
/** 1 枚の上限。アプリは 512px 四方の JPEG に縮めてから送る (普通は 100KB 前後)。 */
export const MAX_AVATAR_BYTES = 1024 * 1024;
/** 配る側に持たせる秒数。名前が版なので長くてよいが、運営が消したときに残りすぎないよう 1 日にとどめる。 */
const AVATAR_MAX_AGE = 86400;

const TYPES = { jpg: "image/jpeg", png: "image/png", webp: "image/webp" } as const;
type AvatarExt = keyof typeof TYPES;
const FILE = /^[a-z0-9]{16}\.(jpg|png|webp)$/;

const key = (file: string) => `avatars/${file}`;

/** Google ログインの写真として出してよい URL の頭。ほかの外部の URL は出さない。 */
export const GOOGLE_PHOTO_PREFIX = "https://lh3.googleusercontent.com/";

/** 表示に使う URL を決める列 (SELECT で `u.` を付けて並べる)。 */
export const AVATAR_COLUMNS = "avatar_file, avatar_url, avatar_google_hidden";
export type AvatarCols = { avatar_file: string | null; avatar_url: string | null; avatar_google_hidden: number | null };

/** 表示の URL。自前の画像 → Google の写真 (隠していなければ) → null (頭文字)。 */
export function avatarUrl(row: Partial<AvatarCols> | null | undefined): string | null {
  if (!row) return null;
  if (row.avatar_file && FILE.test(row.avatar_file)) return `${AVATAR_PREFIX}${row.avatar_file}`;
  const g = row.avatar_url;
  if (!row.avatar_google_hidden && g && g.startsWith(GOOGLE_PHOTO_PREFIX) && !/[\s"'<>]/.test(g)) return g;
  return null;
}

function newFileName(ext: AvatarExt): string {
  const alphabet = "abcdefghijkmnpqrstuvwxyz23456789";
  const id = Array.from(crypto.getRandomValues(new Uint8Array(16)), (x) => alphabet[x % alphabet.length]).join("");
  return `${id}.${ext}`;
}

/** 古い画像を R2 から消し、配った分のこの PoP のキャッシュを捨てる。 */
async function dropFile(ctx: Pick<RouteContext, "env" | "url" | "waitUntil">, file: string | null | undefined): Promise<void> {
  if (!file || !FILE.test(file)) return;
  await ctx.env.NOTE_IMAGES?.delete(key(file));
  for (const origin of new Set([ctx.url.origin, "https://api.internal"])) {
    const p = caches.default.delete(new Request(`${origin}/avatars/${file}`, { method: "GET" }));
    if (ctx.waitUntil) ctx.waitUntil(p);
    else await p;
  }
}

/** 自前の画像を消す。消したら true。 */
async function clearAvatar(ctx: RouteContext, uid: string): Promise<boolean> {
  const row = await ctx.env.DB.prepare("SELECT avatar_file FROM users WHERE id = ?").bind(uid).first<{ avatar_file: string | null }>();
  if (!row?.avatar_file) return false;
  await ctx.env.DB.prepare("UPDATE users SET avatar_file = NULL, updated_at = datetime('now') WHERE id = ?").bind(uid).run();
  await dropFile(ctx, row.avatar_file);
  return true;
}

/** 退会したとき: R2 の画像を消す (users の行は呼び出し側が消す)。 */
export async function deleteUserAvatar(ctx: Pick<RouteContext, "env" | "url" | "waitUntil">, uid: string): Promise<void> {
  const row = await ctx.env.DB.prepare("SELECT avatar_file FROM users WHERE id = ?").bind(uid).first<{ avatar_file: string | null }>();
  await dropFile(ctx, row?.avatar_file);
}

export const avatarsRoutes: readonly Route[] = [
  { method: "PUT", path: "/me/avatar", handler: guarded(authUser)(putMyAvatar), doc: accountDocs.setAvatar },
  { method: "DELETE", path: "/me/avatar", handler: guarded(authUser)(deleteMyAvatar), doc: accountDocs.removeAvatar },
  { method: "DELETE", path: "/admin/users/:userId/avatar", handler: guarded(authUser)(deleteUserAvatarByAdmin), doc: accountDocs.removeUserAvatar },
  { method: "GET", path: "/avatars/:file{[a-z0-9]{16}\\.(?:jpg|png|webp)}", handler: (ctx, p) => getAvatarFile(ctx, p), doc: accountDocs.avatarFile },
];

async function putMyAvatar(ctx: RouteContext, { user }: { user: AuthUser }): Promise<Response | null> {
  const { request, env, json, error } = ctx;
  if (!env.NOTE_IMAGES) return error("image upload is not available", 503);
  const declared = Number(request.headers.get("Content-Length") ?? "0");
  if (declared > MAX_AVATAR_BYTES) return error("image is too large", 413);
  const [inactive, rl] = await Promise.all([requireActiveUser(ctx, user), checkRateLimit(env.DB, user.uid, "avatar")]);
  if (inactive) return inactive;
  if (!rl.allowed) return ctx.rateLimitResponse(rl.used, rl.limit, rl.reset_at);
  const raw = new Uint8Array(await request.arrayBuffer());
  if (raw.length > MAX_AVATAR_BYTES) return error("image is too large", 413);
  const sniffed = sniffImage(raw);
  if (!sniffed || sniffed === "gif") return error("only JPEG, PNG and WebP images can be uploaded", 415);
  const clean = stripMetadata(raw, sniffed);
  if (!clean) return error("image is broken", 400);
  const old = await env.DB.prepare("SELECT avatar_file FROM users WHERE id = ?").bind(user.uid).first<{ avatar_file: string | null }>();
  // 行はログインで作られている。無い (退会済みのトークン) なら作り直さない。
  if (!old) return error("user not found", 404);
  const file = newFileName(sniffed);
  await env.NOTE_IMAGES.put(key(file), clean, { httpMetadata: { contentType: TYPES[sniffed] } });
  await env.DB.prepare("UPDATE users SET avatar_file = ?, updated_at = datetime('now') WHERE id = ?").bind(file, user.uid).run();
  await dropFile(ctx, old.avatar_file);
  return json({ avatarUrl: avatarUrl({ avatar_file: file }) });
}

async function deleteMyAvatar(ctx: RouteContext, { user }: { user: AuthUser }): Promise<Response | null> {
  const { env, json } = ctx;
  // 自前の画像があればそれを消す (Google の写真があればそれが出る)。無ければ Google の写真を隠す。
  if (!(await clearAvatar(ctx, user.uid))) {
    await env.DB.prepare("UPDATE users SET avatar_google_hidden = 1, updated_at = datetime('now') WHERE id = ?").bind(user.uid).run();
  }
  const row = await env.DB.prepare(`SELECT ${AVATAR_COLUMNS} FROM users WHERE id = ?`).bind(user.uid).first<AvatarCols>();
  return json({ avatarUrl: avatarUrl(row) });
}

async function deleteUserAvatarByAdmin(ctx: RouteContext, { user }: { user: AuthUser }, p: RawParams): Promise<Response | null> {
  const { env, json, error } = ctx;
  if (!(await checkIsAdmin(env, user.uid))) return error("Forbidden", 403);
  const target = decodePathParam(ctx, p.userId, "user id");
  if (target instanceof Response) return target;
  // 運営が消すときは Google の写真も隠す (不適切な写真を出し続けないため)。
  const removed = await clearAvatar(ctx, target);
  const hid = await env.DB.prepare(
    "UPDATE users SET avatar_google_hidden = 1, updated_at = datetime('now') WHERE id = ? AND avatar_url IS NOT NULL AND avatar_google_hidden = 0"
  ).bind(target).run();
  return json({ removed: removed || !!hid.meta.changes });
}

async function getAvatarFile(ctx: RouteContext, p: RawParams): Promise<Response | null> {
  const { env, error } = ctx;
  const name = p.file;
  const ext = p.file.slice(p.file.indexOf(".") + 1);
  const owner = await env.DB.prepare("SELECT 1 AS ok FROM users WHERE avatar_file = ?").bind(name).first<{ ok: number }>();
  const obj = owner && env.NOTE_IMAGES ? await env.NOTE_IMAGES.get(key(name)) : null;
  if (!obj) return error("Image not found", 404);
  return new Response(obj.body, {
    headers: {
      "Content-Type": TYPES[ext as AvatarExt],
      "Cache-Control": `public, max-age=${AVATAR_MAX_AGE}`,
      "X-Content-Type-Options": "nosniff",
      "Content-Security-Policy": "default-src 'none'; sandbox",
      // アプリ (別オリジン扱いの画像読み込み) と Web の Worker 経由の両方から読む。
      "Cross-Origin-Resource-Policy": "cross-origin",
    },
  });
}
