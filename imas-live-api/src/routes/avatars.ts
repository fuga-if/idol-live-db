// routes/avatars.ts — ユーザーごとのプロフィール画像。本人がアプリから上げ、R2 (NOTE_IMAGES) の avatars/ に置く。
//
//   PUT    /me/avatar                 上げる・差し替える (要ログイン)。本体は画像のバイト列そのもの。返すのは { avatarUrl }
//   DELETE /me/avatar                 消す (頭文字の表示に戻る)
//   DELETE /admin/users/:id/avatar    運営が消す (モデレーター)
//   GET    /avatars/:file             中身。アプリはこの口を直接、Web は /notes/avatars/:file を Worker 経由 (WebReader) で読む
//
// 種類は中身の頭の数バイトで決める (jpg / png / webp。動く GIF は受けない)。付帯情報 (EXIF 等) は外して置く。
// ファイル名は上げるたびに新しいランダムの名前 (= 版) なので、同じ名前の中身は変わらない。
// 見せるのは users.avatar_file がその名前の行があるときだけ。差し替え・削除・退会で R2 からも消す。
// 表示に出すのは自前の画像だけ。users.avatar_url (Google の picture) は使わない (migrations/0063)。

import { getAuthUser } from "../auth";
import { checkRateLimit } from "../rate_limit";
import { checkIsAdmin } from "../users";
import type { RouteContext } from "./context";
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

/** users.avatar_file から表示の URL。無い・形が違うなら null。 */
export function avatarUrl(file: string | null | undefined): string | null {
  return file && FILE.test(file) ? `${AVATAR_PREFIX}${file}` : null;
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

/** 本人または運営が消す。消したら true。 */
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

export async function handleAvatars(ctx: RouteContext): Promise<Response | null> {
  const { request, env, path, json, error } = ctx;
  const method = request.method;

  if (path === "/me/avatar" && method === "PUT") {
    const user = await getAuthUser(request, env);
    if (!user) return error("Unauthorized", 401);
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
    return json({ avatarUrl: avatarUrl(file) });
  }

  if (path === "/me/avatar" && method === "DELETE") {
    const user = await getAuthUser(request, env);
    if (!user) return error("Unauthorized", 401);
    await clearAvatar(ctx, user.uid);
    return json({ avatarUrl: null });
  }

  const admin = path.match(/^\/admin\/users\/([^/]+)\/avatar$/);
  if (admin && method === "DELETE") {
    const user = await getAuthUser(request, env);
    if (!user) return error("Unauthorized", 401);
    if (!(await checkIsAdmin(env, user.uid))) return error("Forbidden", 403);
    const target = decodePathParam(ctx, admin[1], "user id");
    if (target instanceof Response) return target;
    return json({ removed: await clearAvatar(ctx, target) });
  }

  const file = path.match(/^\/avatars\/([a-z0-9]{16}\.(jpg|png|webp))$/);
  if (file && method === "GET") {
    const [, name, ext] = file;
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

  return null;
}
