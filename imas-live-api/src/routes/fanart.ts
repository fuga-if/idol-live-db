// routes/fanart.ts — ファンアート (描いた本人が作者登録して投稿する絵)。
//
// 2026-12-01 オーナー判断: 画像はこちらで預かる (R2)。投稿できるのは作者登録した本人だけ。
// AI 生成・成人向け・実在の演者・公式素材のトレースや加工は受け付けない (投稿時の同意で縛る)。
// 見る・投稿するのはアプリだけ (Web は表示専用でキャラクターの絵を載せない方針)。
//
//   GET    /fanart                       一覧 (?idol= / ?song= / ?show= / ?artist= で絞る。新しい順・公開キャッシュ)
//   GET    /fanart/:id                   1 枚 (公開中のもの。作者とモデレーターは確認待ちも見える)
//   GET    /fanart/:id/image?size=       画像 (thumb / full)。確認待ちは署名つきの k が要る
//   GET    /fanart/artists/:artist_id    作者のページ (名前・リンク・公開中の絵)
//   POST   /fanart                       投稿 (multipart: meta=JSON, image=JPEG, thumb=JPEG)
//   DELETE /fanart/:id                   消す (作者かモデレーター)
//   POST   /fanart/:id/like              ♡ を付ける / DELETE で外す
//   POST   /fanart/:id/report            通報 (2 人から届いたら一旦隠す)
//   GET    /me/fanart-artist             自分の作者登録 (無ければ artist: null)
//   PUT    /me/fanart-artist             作者登録・変更
//   GET    /me/fanart                    自分の投稿 (確認待ち・隠されたものも)
//   GET    /me/fanart-likes              ♡ を付けた絵の id
//   GET    /me/fanart-blocks             見ない作者 / PUT・DELETE /me/fanart-blocks/:artist_id
//   POST   /admin/fanart/:id/status      モデレーターの操作 (action: approve/reject/hide/restore/remove)
//
// 公開の流れ:
//   - 作者の最初の 2 枚は確認待ち (pending)。#運営 (DISCORD_MOD_CHANNEL_ID) に画像とボタンが届き、
//     「公開する」で公開。認められた数 (approved_count) が 2 になると、以降はすぐ公開する。
//   - すぐ公開でも、他の人の絵と見た目がほぼ同じとき (dhash) と、元の投稿の X のアカウントが
//     作者登録の X と違うときは確認待ちにする (無断転載の見分け)。
//   - 通報が 2 人から届いたら hidden にして #運営 に知らせる。
// ⚠️ 外に出す作者の id は fanart_artists.public_id。users.id (Apple/Google の uid) は返さない。

import { getAuthUser, type AuthUser } from "../auth";
import { postChannelMessage } from "../discord";
import { hammingHex, sanitizeJpeg } from "../fanart_image";
import { checkRateLimit } from "../rate_limit";
import { checkIsAdmin } from "../users";
import { parsePositiveInt, validateOpaqueKey } from "../validation";
import type { RouteContext } from "./context";
import { decodePathParam, readJsonBody, requireActiveUser } from "./guards";

export const ARTIST_NAME_MAX = 20;
export const TITLE_MAX = 40;
export const CAPTION_MAX = 200;
export const MAX_IDOLS = 10;
export const MAX_SONGS = 5;
export const MAX_SHOWS = 5;
export const FULL_MAX_BYTES = 5 * 1024 * 1024;
export const THUMB_MAX_BYTES = 512 * 1024;
export const FULL_MAX_SIDE = 4096;
export const FULL_MIN_SIDE = 320;
export const THUMB_MAX_SIDE = 800;
export const THUMB_MIN_SIDE = 160;
/** この数だけ運営が公開を認めたら、以降の投稿はすぐ公開する。 */
export const TRUST_AFTER = 2;
/** 他の人の絵とこのビット数以下しか違わなければ「同じ絵」とみなして確認待ちにする。 */
export const SIMILAR_BITS = 5;
/** この人数から通報が届いたら一旦隠す。 */
export const HIDE_AFTER_REPORTS = 2;

const PUBLIC_CACHE = { "Cache-Control": "public, max-age=120" };
const IMAGE_CACHE = "public, max-age=3600";
const NO_STORE = { "Cache-Control": "private, no-store" };

export const REPORT_REASONS: Readonly<Record<string, string>> = {
  copied: "無断転載 (本人の絵ではない)",
  traced: "公式素材のトレース・加工",
  ai: "AI 生成",
  adult: "成人向け・性的な内容",
  real_person: "実在の人物",
  other: "その他",
};
const REPORT_NOTE_MAX = 300;

type TagKind = "idol" | "song" | "show";

type FanartRow = {
  id: string;
  user_id: string;
  title: string | null;
  caption: string | null;
  source_url: string | null;
  width: number;
  height: number;
  thumb_width: number;
  thumb_height: number;
  status: string;
  hold_reason: string | null;
  like_count: number;
  created_at: string;
  published_at: string | null;
};

type ArtistRow = {
  user_id: string;
  public_id: string;
  name: string;
  pixiv_url: string | null;
  x_url: string | null;
  approved_count: number;
};

const FANART_COLUMNS =
  "f.id, f.user_id, f.title, f.caption, f.source_url, f.width, f.height, f.thumb_width, f.thumb_height, f.status, f.hold_reason, f.like_count, f.created_at, f.published_at";

// ---------------------------------------------------------------------------
// 入力の確かめ
// ---------------------------------------------------------------------------

const PIXIV_USER = /^https:\/\/www\.pixiv\.net\/(?:en\/)?users\/\d{1,12}$/;
const X_USER = /^https:\/\/(?:x|twitter)\.com\/([A-Za-z0-9_]{1,15})$/;
const SOURCE_PATTERNS = [
  /^https:\/\/www\.pixiv\.net\/(?:en\/)?artworks\/\d{1,12}$/,
  /^https:\/\/(?:x|twitter)\.com\/[A-Za-z0-9_]{1,15}\/status\/\d{1,25}$/,
  /^https:\/\/bsky\.app\/profile\/[A-Za-z0-9.:-]{1,100}\/post\/[A-Za-z0-9]{1,20}$/,
];

function cleanText(v: unknown, max: number, field: string): { ok: true; value: string | null } | { ok: false; error: string } {
  if (v === undefined || v === null) return { ok: true, value: null };
  if (typeof v !== "string") return { ok: false, error: `${field} must be a string` };
  // 制御文字は落とす (改行は説明文だけ残す)。
  const t = v.replace(field === "caption" ? /[\u0000-\u0009\u000b-\u001f\u007f]/g : /[\u0000-\u001f\u007f]/g, "").trim();
  if ([...t].length > max) return { ok: false, error: `${field} must be ${max} characters or less` };
  return { ok: true, value: t || null };
}

function cleanUrl(v: unknown, patterns: RegExp[], field: string): { ok: true; value: string | null } | { ok: false; error: string } {
  if (v === undefined || v === null || v === "") return { ok: true, value: null };
  if (typeof v !== "string") return { ok: false, error: `${field} must be a string` };
  const t = v.trim().replace(/\/+$/, "").replace(/\?.*$/, "");
  if (!patterns.some((p) => p.test(t))) return { ok: false, error: `${field} is not a supported URL` };
  return { ok: true, value: t };
}

export type ArtistInput = { name: string; pixivUrl: string | null; xUrl: string | null };

export function validateArtistBody(body: Readonly<Record<string, unknown>>): { ok: true; value: ArtistInput } | { ok: false; error: string } {
  if (body.agreed_to_rules !== true) return { ok: false, error: "agreed_to_rules must be true" };
  const name = cleanText(body.name, ARTIST_NAME_MAX, "name");
  if (!name.ok) return name;
  if (!name.value) return { ok: false, error: "name is required" };
  const pixiv = cleanUrl(body.pixiv_url, [PIXIV_USER], "pixiv_url");
  if (!pixiv.ok) return pixiv;
  const x = cleanUrl(body.x_url, [X_USER], "x_url");
  if (!x.ok) return x;
  return { ok: true, value: { name: name.value, pixivUrl: pixiv.value, xUrl: x.value } };
}

export type FanartMeta = {
  title: string | null;
  caption: string | null;
  sourceUrl: string | null;
  dhash: string | null;
  tags: Array<{ kind: TagKind; id: string }>;
};

function idList(v: unknown, max: number, field: string): { ok: true; value: string[] } | { ok: false; error: string } {
  if (v === undefined || v === null) return { ok: true, value: [] };
  if (!Array.isArray(v)) return { ok: false, error: `${field} must be an array` };
  const out: string[] = [];
  for (const x of v) {
    const bad = validateOpaqueKey(x, field);
    if (bad) return { ok: false, error: bad };
    if (/[\u0000-\u001f]/.test(x as string)) return { ok: false, error: `${field} is invalid` };
    if (!out.includes(x as string)) out.push(x as string);
  }
  if (out.length > max) return { ok: false, error: `${field} must be ${max} or less` };
  return { ok: true, value: out };
}

export function validateFanartMeta(body: Readonly<Record<string, unknown>>): { ok: true; value: FanartMeta } | { ok: false; error: string } {
  if (body.agreed_to_rules !== true) return { ok: false, error: "agreed_to_rules must be true" };
  const title = cleanText(body.title, TITLE_MAX, "title");
  if (!title.ok) return title;
  const caption = cleanText(body.caption, CAPTION_MAX, "caption");
  if (!caption.ok) return caption;
  const source = cleanUrl(body.source_url, SOURCE_PATTERNS, "source_url");
  if (!source.ok) return source;
  let dhash: string | null = null;
  if (body.dhash !== undefined && body.dhash !== null) {
    if (typeof body.dhash !== "string" || !/^[0-9a-f]{16}$/.test(body.dhash)) return { ok: false, error: "dhash must be 16 hex digits" };
    dhash = body.dhash;
  }
  const idols = idList(body.idol_ids, MAX_IDOLS, "idol_ids");
  if (!idols.ok) return idols;
  if (idols.value.length === 0) return { ok: false, error: "idol_ids must not be empty" };
  const songs = idList(body.song_ids, MAX_SONGS, "song_ids");
  if (!songs.ok) return songs;
  const shows = idList(body.show_ids, MAX_SHOWS, "show_ids");
  if (!shows.ok) return shows;
  return {
    ok: true,
    value: {
      title: title.value,
      caption: caption.value,
      sourceUrl: source.value,
      dhash,
      tags: [
        ...idols.value.map((id) => ({ kind: "idol" as const, id })),
        ...songs.value.map((id) => ({ kind: "song" as const, id })),
        ...shows.value.map((id) => ({ kind: "show" as const, id })),
      ],
    },
  };
}

/** 元の投稿が X で、作者登録の X と別のアカウントなら true (無断転載の疑い)。 */
export function sourceMismatch(sourceUrl: string | null, xUrl: string | null): boolean {
  if (!sourceUrl) return false;
  const m = /^https:\/\/(?:x|twitter)\.com\/([A-Za-z0-9_]{1,15})\/status\//.exec(sourceUrl);
  if (!m) return false;
  const own = xUrl ? X_USER.exec(xUrl)?.[1] : null;
  return !own || own.toLowerCase() !== m[1].toLowerCase();
}

// ---------------------------------------------------------------------------
// 画像の鍵と署名
// ---------------------------------------------------------------------------

function imageKey(id: string, size: "thumb" | "full"): string {
  return `fanart/${id}/${size}.jpg`;
}

async function signImage(secret: string, id: string): Promise<string> {
  const key = await crypto.subtle.importKey("raw", new TextEncoder().encode(secret), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  const sig = new Uint8Array(await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(`fanart-image:${id}`)));
  return Array.from(sig.subarray(0, 16), (b) => b.toString(16).padStart(2, "0")).join("");
}

function timingSafeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let d = 0;
  for (let i = 0; i < a.length; i++) d |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return d === 0;
}

async function imageUrls(ctx: RouteContext, row: FanartRow, signed: boolean) {
  const base = `${ctx.url.origin}/fanart/${encodeURIComponent(row.id)}/image`;
  const k = signed && ctx.env.SESSION_JWT_SECRET ? `&k=${await signImage(ctx.env.SESSION_JWT_SECRET, row.id)}` : "";
  return { thumb_url: `${base}?size=thumb${k}`, image_url: `${base}?size=full${k}` };
}

async function deleteImages(ctx: RouteContext, id: string) {
  const bucket = ctx.env.FANART;
  if (bucket) await bucket.delete([imageKey(id, "thumb"), imageKey(id, "full")]);
  purge(ctx, id);
}

/** この PoP のエッジキャッシュから 1 枚ぶんを捨てる (他の PoP は max-age で切れる)。 */
function purge(ctx: RouteContext, id: string) {
  const urls = [
    `/fanart/${encodeURIComponent(id)}`,
    `/fanart/${encodeURIComponent(id)}/image?size=thumb`,
    `/fanart/${encodeURIComponent(id)}/image?size=full`,
  ];
  for (const u of urls) {
    const req = new Request(new URL(u, ctx.url).toString(), { method: "GET" });
    ctx.waitUntil?.(caches.default.delete(req));
  }
}

// ---------------------------------------------------------------------------
// 応答の形
// ---------------------------------------------------------------------------

function presentArtist(a: ArtistRow | undefined, full = false) {
  if (!a) return null;
  return {
    id: a.public_id,
    name: a.name,
    ...(full ? { pixiv_url: a.pixiv_url, x_url: a.x_url } : {}),
  };
}

async function presentMany(ctx: RouteContext, rows: FanartRow[], opts: { signed?: boolean; withStatus?: boolean } = {}) {
  if (rows.length === 0) return [];
  const ids = rows.map((r) => r.id);
  const marks = ids.map(() => "?").join(",");
  const userIds = [...new Set(rows.map((r) => r.user_id))];
  const [tags, artists] = await Promise.all([
    ctx.env.DB.prepare(`SELECT fanart_id, kind, entity_id FROM fanart_tags WHERE fanart_id IN (${marks})`)
      .bind(...ids)
      .all<{ fanart_id: string; kind: TagKind; entity_id: string }>(),
    ctx.env.DB.prepare(
      `SELECT user_id, public_id, name, pixiv_url, x_url, approved_count FROM fanart_artists WHERE user_id IN (${userIds.map(() => "?").join(",")})`
    )
      .bind(...userIds)
      .all<ArtistRow>(),
  ]);
  const byFanart = new Map<string, Record<TagKind, string[]>>();
  for (const t of tags.results ?? []) {
    const m = byFanart.get(t.fanart_id) ?? { idol: [], song: [], show: [] };
    m[t.kind]?.push(t.entity_id);
    byFanart.set(t.fanart_id, m);
  }
  const artistOf = new Map((artists.results ?? []).map((a) => [a.user_id, a]));
  return Promise.all(
    rows.map(async (r) => {
      const t = byFanart.get(r.id) ?? { idol: [], song: [], show: [] };
      return {
        id: r.id,
        title: r.title,
        caption: r.caption,
        source_url: r.source_url,
        width: r.width,
        height: r.height,
        thumb_width: r.thumb_width,
        thumb_height: r.thumb_height,
        ...(await imageUrls(ctx, r, !!opts.signed)),
        artist: presentArtist(artistOf.get(r.user_id)),
        idol_ids: t.idol,
        song_ids: t.song,
        show_ids: t.show,
        like_count: r.like_count,
        published_at: r.published_at,
        created_at: r.created_at,
        ...(opts.withStatus ? { status: r.status, hold_reason: r.hold_reason } : {}),
      };
    })
  );
}

// ---------------------------------------------------------------------------
// 状態の変更 (アプリのモデレーター画面と Discord のボタンで共通)
// ---------------------------------------------------------------------------

export type ModAction = "approve" | "reject" | "hide" | "restore" | "remove";
const MOD_ACTIONS: ReadonlySet<string> = new Set(["approve", "reject", "hide", "restore", "remove"]);

/** 状態を変える。変えられたら新しい状態、その状態からは変えられなければ null。 */
export async function applyModAction(ctx: RouteContext, id: string, action: ModAction): Promise<string | null> {
  const { env } = ctx;
  const row = await env.DB.prepare("SELECT status, user_id FROM fanarts WHERE id = ?").bind(id).first<{ status: string; user_id: string }>();
  if (!row) return null;
  const from = row.status;
  const allowed: Record<ModAction, string[]> = {
    approve: ["pending", "hidden"],
    reject: ["pending"],
    hide: ["published", "pending"],
    restore: ["hidden"],
    remove: ["pending", "published", "hidden"],
  };
  if (!allowed[action].includes(from)) return null;
  const to = { approve: "published", reject: "rejected", hide: "hidden", restore: "published", remove: "removed" }[action];
  const stmts = [
    env.DB.prepare(
      `UPDATE fanarts SET status = ?, reviewed_at = datetime('now'),
         published_at = CASE WHEN ? = 'published' THEN COALESCE(published_at, datetime('now')) ELSE published_at END
       WHERE id = ? AND status = ?`
    ).bind(to, to, id, from),
  ];
  if (action === "approve" && from === "pending") {
    stmts.push(env.DB.prepare("UPDATE fanart_artists SET approved_count = approved_count + 1 WHERE user_id = ?").bind(row.user_id));
  }
  if (action === "restore") {
    // 戻したら通報は数え直し (同じ人がもう一度通報できるように消す)。
    stmts.push(env.DB.prepare("DELETE FROM fanart_reports WHERE fanart_id = ?").bind(id));
    stmts.push(env.DB.prepare("UPDATE fanarts SET report_count = 0 WHERE id = ?").bind(id));
  }
  const [res] = await env.DB.batch(stmts);
  if (!res.meta.changes) return null;
  if (to === "rejected" || to === "removed") await deleteImages(ctx, id);
  else purge(ctx, id);
  return to;
}

// ---------------------------------------------------------------------------
// #運営 への知らせ
// ---------------------------------------------------------------------------

const HOLD_LABELS: Record<string, string> = {
  first_posts: "作者の最初の投稿",
  similar: "他の人の絵とほぼ同じ",
  source_mismatch: "元の投稿の X が作者登録と違う",
};

function button(label: string, style: number, action: ModAction, id: string) {
  return { type: 2, style, label, custom_id: `fanart:${action}:${id}` };
}

async function notifyMods(ctx: RouteContext, id: string, heading: string, lines: string[], buttons: Array<ReturnType<typeof button>>) {
  const { env } = ctx;
  if (!env.DISCORD_MOD_CHANNEL_ID || !env.DISCORD_BOT_TOKEN || !env.SESSION_JWT_SECRET) return;
  const k = await signImage(env.SESSION_JWT_SECRET, id);
  const message = {
    content: `**${heading}**\n${lines.join("\n")}`,
    embeds: [{ image: { url: `${ctx.url.origin}/fanart/${encodeURIComponent(id)}/image?size=full&k=${k}` } }],
    components: buttons.length ? [{ type: 1, components: buttons }] : [],
    allowed_mentions: { parse: [] },
  };
  const send = postChannelMessage(env, env.DISCORD_MOD_CHANNEL_ID, message).catch((e) => {
    console.error("[fanart] discord notify failed", e);
    return false;
  });
  if (ctx.waitUntil) ctx.waitUntil(send);
  else await send;
}

function mdSafe(s: string): string {
  return s.replace(/[\\`*_~|>@#[\]()]/g, (c) => `\\${c}`);
}

// ---------------------------------------------------------------------------
// Discord のボタン (routes/discord.ts の Interactions から呼ぶ)
// ---------------------------------------------------------------------------

const MANAGE_MESSAGES = 1n << 13n;
const ADMINISTRATOR = 1n << 3n;

/** custom_id が fanart: で始まるボタンの処理。押した人が #運営 のメッセージを管理できる人かを確かめる。 */
export async function handleFanartComponent(
  ctx: RouteContext,
  interaction: { data?: { custom_id?: string }; member?: { permissions?: string; user?: { username?: string } }; message?: { content?: string } }
): Promise<Response> {
  const { json } = ctx;
  const ephemeral = (content: string) => json({ type: 4, data: { content, flags: 64 } });
  const [, action, id] = (interaction.data?.custom_id ?? "").split(":");
  let perms = 0n;
  try {
    perms = BigInt(interaction.member?.permissions ?? "0");
  } catch {
    perms = 0n;
  }
  if (!(perms & MANAGE_MESSAGES) && !(perms & ADMINISTRATOR)) return ephemeral("この操作はモデレーターだけができます。");
  if (!id || !MOD_ACTIONS.has(action)) return ephemeral("知らない操作です。");
  const to = await applyModAction(ctx, id, action as ModAction);
  if (!to) return ephemeral("いまの状態からはその操作はできません（もう処理済みかもしれません）。");
  const who = interaction.member?.user?.username ?? "モデレーター";
  const label: Record<string, string> = { published: "公開しました", rejected: "却下しました", hidden: "隠しました", removed: "消しました" };
  const followUps: Record<string, Array<ReturnType<typeof button>>> = {
    published: [button("隠す", 2, "hide", id)],
    hidden: [button("戻す", 3, "restore", id), button("消す", 4, "remove", id)],
    rejected: [],
    removed: [],
  };
  return json({
    type: 7,
    data: {
      content: `${interaction.message?.content ?? ""}\n→ ${label[to] ?? to}（${mdSafe(who)}）`,
      components: followUps[to]?.length ? [{ type: 1, components: followUps[to] }] : [],
      allowed_mentions: { parse: [] },
    },
  });
}

// ---------------------------------------------------------------------------
// ルート
// ---------------------------------------------------------------------------

async function requireWriter(ctx: RouteContext, action: Parameters<typeof checkRateLimit>[2]): Promise<AuthUser | Response> {
  const user = await getAuthUser(ctx.request, ctx.env);
  if (!user) return ctx.error("Unauthorized", 401);
  const [inactive, rl] = await Promise.all([requireActiveUser(ctx, user), checkRateLimit(ctx.env.DB, user.uid, action)]);
  if (inactive) return inactive;
  if (!rl.allowed) return ctx.rateLimitResponse(rl.used, rl.limit, rl.reset_at);
  return user;
}

async function loadArtistByUser(ctx: RouteContext, uid: string): Promise<ArtistRow | null> {
  return ctx.env.DB.prepare("SELECT user_id, public_id, name, pixiv_url, x_url, approved_count FROM fanart_artists WHERE user_id = ?")
    .bind(uid)
    .first<ArtistRow>();
}

function newId(): string {
  const b = crypto.getRandomValues(new Uint8Array(10));
  const alphabet = "abcdefghijkmnpqrstuvwxyz23456789";
  return Array.from(b, (x) => alphabet[x % alphabet.length]).join("");
}

export async function handleFanart(ctx: RouteContext): Promise<Response | null> {
  const { request, path, json, error } = ctx;
  const method = request.method;

  if (path === "/me/fanart-artist") return handleMyArtist(ctx);
  if (path === "/me/fanart" && method === "GET") return handleMyFanart(ctx);
  if (path === "/me/fanart-likes" && method === "GET") return handleMyLikes(ctx);
  if (path === "/me/fanart-blocks" && method === "GET") return handleMyBlocks(ctx);
  const blockMatch = path.match(/^\/me\/fanart-blocks\/([^/]+)$/);
  if (blockMatch && (method === "PUT" || method === "DELETE")) return handleBlock(ctx, blockMatch[1]);
  const adminMatch = path.match(/^\/admin\/fanart\/([^/]+)\/status$/);
  if (adminMatch && method === "POST") return handleAdminStatus(ctx, adminMatch[1]);

  if (!path.startsWith("/fanart")) return null;

  if (path === "/fanart" && method === "GET") return handleList(ctx);
  if (path === "/fanart" && method === "POST") return handlePost(ctx);

  const artistMatch = path.match(/^\/fanart\/artists\/([^/]+)$/);
  if (artistMatch && method === "GET") return handleArtistPage(ctx, artistMatch[1]);

  const m = path.match(/^\/fanart\/([^/]+)(?:\/(image|like|report))?$/);
  if (!m) return null;
  const id = decodePathParam(ctx, m[1], "id");
  if (id instanceof Response) return id;
  if (!/^[a-z0-9]{1,40}$/.test(id)) return error("not found", 404);
  const sub = m[2];
  if (!sub && method === "GET") return handleDetail(ctx, id);
  if (!sub && method === "DELETE") return handleDelete(ctx, id);
  if (sub === "image" && method === "GET") return handleImage(ctx, id);
  if (sub === "like" && (method === "POST" || method === "DELETE")) return handleLike(ctx, id);
  if (sub === "report" && method === "POST") return handleReport(ctx, id);
  return json({ error: "method not allowed" }, 405);
}

// --- 一覧 -------------------------------------------------------------------

async function handleList(ctx: RouteContext): Promise<Response> {
  const { env, url, json, error } = ctx;
  const limit = parsePositiveInt(url.searchParams.get("limit"), 30, 60);
  const before = url.searchParams.get("before");
  const [beforeAt, beforeId] = before ? before.split("|") : [null, null];
  const filters: Array<[TagKind, string | null]> = [
    ["idol", url.searchParams.get("idol")],
    ["song", url.searchParams.get("song")],
    ["show", url.searchParams.get("show")],
  ];
  const tag = filters.find(([, v]) => v);
  const artistPublic = url.searchParams.get("artist");

  const where: string[] = ["f.status = 'published'"];
  const binds: unknown[] = [];
  let from = "fanarts f";
  if (tag) {
    if ((tag[1] as string).length > 200) return error("invalid filter", 400);
    from = "fanart_tags t JOIN fanarts f ON f.id = t.fanart_id";
    where.push("t.kind = ? AND t.entity_id = ?");
    binds.push(tag[0], tag[1]);
  } else if (artistPublic) {
    from = "fanarts f JOIN fanart_artists a ON a.user_id = f.user_id";
    where.push("a.public_id = ?");
    binds.push(artistPublic);
  }
  const filterBinds = [...binds];
  const filterWhere = [...where];
  if (beforeAt && beforeId) {
    where.push("(f.published_at < ? OR (f.published_at = ? AND f.id < ?))");
    binds.push(beforeAt, beforeAt, beforeId);
  }
  const { results } = await env.DB.prepare(
    `SELECT ${FANART_COLUMNS} FROM ${from} WHERE ${where.join(" AND ")} ORDER BY f.published_at DESC, f.id DESC LIMIT ?`
  )
    .bind(...binds, limit)
    .all<FanartRow>();
  const rows = results ?? [];
  // 件数は最初のページだけ (アイドルページの「すべて見る N 枚」)。
  let total: number | null = null;
  if (!before) {
    const c = await env.DB.prepare(`SELECT COUNT(*) AS n FROM ${from} WHERE ${filterWhere.join(" AND ")}`)
      .bind(...filterBinds)
      .first<{ n: number }>();
    total = c?.n ?? 0;
  }
  const last = rows[rows.length - 1];
  return json(
    {
      fanarts: await presentMany(ctx, rows),
      total,
      next: rows.length === limit && last ? `${last.published_at}|${last.id}` : null,
    },
    200,
    PUBLIC_CACHE
  );
}

async function handleArtistPage(ctx: RouteContext, raw: string): Promise<Response> {
  const { env, json, error } = ctx;
  const publicId = decodePathParam(ctx, raw, "artist_id");
  if (publicId instanceof Response) return publicId;
  const a = await env.DB.prepare("SELECT user_id, public_id, name, pixiv_url, x_url, approved_count FROM fanart_artists WHERE public_id = ?")
    .bind(publicId)
    .first<ArtistRow>();
  if (!a) return error("not found", 404);
  const c = await env.DB.prepare("SELECT COUNT(*) AS n FROM fanarts WHERE user_id = ? AND status = 'published'").bind(a.user_id).first<{ n: number }>();
  return json({ artist: presentArtist(a, true), published_count: c?.n ?? 0 }, 200, PUBLIC_CACHE);
}

// --- 1 枚 -------------------------------------------------------------------

async function handleDetail(ctx: RouteContext, id: string): Promise<Response> {
  const { request, env, json, error } = ctx;
  const row = await env.DB.prepare(`SELECT ${FANART_COLUMNS} FROM fanarts f WHERE f.id = ?`).bind(id).first<FanartRow>();
  if (!row || row.status === "deleted") return error("not found", 404);
  if (row.status === "published") {
    const [item] = await presentMany(ctx, [row]);
    const artist = await env.DB.prepare("SELECT user_id, public_id, name, pixiv_url, x_url, approved_count FROM fanart_artists WHERE user_id = ?")
      .bind(row.user_id)
      .first<ArtistRow>();
    return json({ fanart: { ...item, artist: presentArtist(artist ?? undefined, true) } }, 200, request.headers.get("Authorization") ? NO_STORE : PUBLIC_CACHE);
  }
  // 公開中でなければ作者とモデレーターだけ。
  const user = await getAuthUser(request, env);
  if (!user || (user.uid !== row.user_id && !(await checkIsAdmin(env, user.uid)))) return error("not found", 404);
  const [item] = await presentMany(ctx, [row], { signed: true, withStatus: true });
  return json({ fanart: item }, 200, NO_STORE);
}

async function handleImage(ctx: RouteContext, id: string): Promise<Response> {
  const { env, url, error } = ctx;
  const size = url.searchParams.get("size") === "full" ? "full" : "thumb";
  if (!env.FANART) return error("images are not configured", 503);
  const row = await env.DB.prepare("SELECT status FROM fanarts WHERE id = ?").bind(id).first<{ status: string }>();
  if (!row) return error("not found", 404);
  const k = url.searchParams.get("k");
  let allowed = row.status === "published";
  let signed = false;
  if (!allowed && k && env.SESSION_JWT_SECRET && ["pending", "hidden"].includes(row.status)) {
    signed = timingSafeEqual(k, await signImage(env.SESSION_JWT_SECRET, id));
    allowed = signed;
  }
  if (!allowed) return error("not found", 404);
  const obj = await env.FANART.get(imageKey(id, size));
  if (!obj) return error("not found", 404);
  return new Response(obj.body, {
    status: 200,
    headers: {
      "Content-Type": "image/jpeg",
      "Cache-Control": signed || k ? "private, no-store" : IMAGE_CACHE,
      "X-Content-Type-Options": "nosniff",
      "Content-Security-Policy": "default-src 'none'",
      ...(obj.httpEtag ? { ETag: obj.httpEtag } : {}),
    },
  });
}

// --- 投稿 -------------------------------------------------------------------

async function handlePost(ctx: RouteContext): Promise<Response> {
  const { request, env, json, error } = ctx;
  if (!env.FANART) return error("images are not configured", 503);
  const declared = Number(request.headers.get("Content-Length") ?? "0");
  if (declared > FULL_MAX_BYTES + THUMB_MAX_BYTES + 64 * 1024) return error("payload too large", 413);
  const user = await requireWriter(ctx, "fanart_post");
  if (user instanceof Response) return user;
  const artist = await loadArtistByUser(ctx, user.uid);
  if (!artist) return error("artist registration required", 409);

  let form: FormData;
  try {
    form = await request.formData();
  } catch {
    return error("multipart body required", 400);
  }
  const metaRaw = form.get("meta");
  let metaBody: Record<string, unknown>;
  try {
    metaBody = typeof metaRaw === "string" ? (JSON.parse(metaRaw) as Record<string, unknown>) : {};
  } catch {
    return error("meta must be JSON", 400);
  }
  if (!metaBody || typeof metaBody !== "object" || Array.isArray(metaBody)) return error("meta must be an object", 400);
  const meta = validateFanartMeta(metaBody);
  if (!meta.ok) return error(meta.error, 400);

  const imageFile = form.get("image") as unknown;
  const thumbFile = form.get("thumb") as unknown;
  if (!(imageFile instanceof File) || !(thumbFile instanceof File)) return error("image and thumb are required", 400);
  if (imageFile.size > FULL_MAX_BYTES) return error("image is too large", 413);
  if (thumbFile.size > THUMB_MAX_BYTES) return error("thumb is too large", 413);
  const full = sanitizeJpeg(new Uint8Array(await imageFile.arrayBuffer()));
  const thumb = sanitizeJpeg(new Uint8Array(await thumbFile.arrayBuffer()));
  if (!full || !thumb) return error("image and thumb must be JPEG", 400);
  const fullLong = Math.max(full.width, full.height);
  const fullShort = Math.min(full.width, full.height);
  if (fullLong > FULL_MAX_SIDE || fullShort < FULL_MIN_SIDE) return error("image size is out of range", 400);
  if (fullLong / fullShort > 4) return error("image is too narrow", 400);
  const thumbLong = Math.max(thumb.width, thumb.height);
  if (thumbLong > THUMB_MAX_SIDE || Math.min(thumb.width, thumb.height) < 80 || thumbLong < THUMB_MIN_SIDE) return error("thumb size is out of range", 400);
  if (Math.abs(full.width / full.height - thumb.width / thumb.height) > 0.03 * (full.width / full.height)) {
    return error("thumb must have the same aspect ratio as image", 400);
  }

  // 確認待ちにするか。
  let hold: string | null = artist.approved_count < TRUST_AFTER ? "first_posts" : null;
  let similarTo: string | null = null;
  if (meta.value.dhash) {
    // 他の人の絵 (消したもの・却下も含む) と見比べる。行数が増えたら dhash の頭で絞る。
    const { results } = await env.DB.prepare("SELECT id, dhash FROM fanarts WHERE dhash IS NOT NULL AND user_id != ?")
      .bind(user.uid)
      .all<{ id: string; dhash: string }>();
    const hit = (results ?? []).find((r) => hammingHex(r.dhash, meta.value.dhash!) <= SIMILAR_BITS);
    if (hit) {
      hold = "similar";
      similarTo = hit.id;
    }
  }
  if (!hold && sourceMismatch(meta.value.sourceUrl, artist.x_url)) hold = "source_mismatch";

  const id = newId();
  await Promise.all([
    env.FANART.put(imageKey(id, "full"), full.bytes, { httpMetadata: { contentType: "image/jpeg" } }),
    env.FANART.put(imageKey(id, "thumb"), thumb.bytes, { httpMetadata: { contentType: "image/jpeg" } }),
  ]);
  const status = hold ? "pending" : "published";
  try {
    await env.DB.batch([
      env.DB.prepare(
        `INSERT INTO fanarts (id, user_id, title, caption, source_url, width, height, thumb_width, thumb_height, dhash, status, hold_reason, published_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, CASE WHEN ? = 'published' THEN datetime('now') ELSE NULL END)`
      ).bind(
        id, user.uid, meta.value.title, meta.value.caption, meta.value.sourceUrl,
        full.width, full.height, thumb.width, thumb.height, meta.value.dhash, status, hold, status
      ),
      ...meta.value.tags.map((t) =>
        env.DB.prepare("INSERT OR IGNORE INTO fanart_tags (fanart_id, kind, entity_id) VALUES (?, ?, ?)").bind(id, t.kind, t.id)
      ),
    ]);
  } catch (e) {
    await env.FANART.delete([imageKey(id, "full"), imageKey(id, "thumb")]);
    throw e;
  }

  const lines = [
    `作者: ${mdSafe(artist.name)}${artist.pixiv_url ? ` ・ ${artist.pixiv_url}` : ""}${artist.x_url ? ` ・ ${artist.x_url}` : ""}`,
    meta.value.title ? `題: ${mdSafe(meta.value.title)}` : "",
    meta.value.sourceUrl ? `元の投稿: ${meta.value.sourceUrl}` : "",
    `タグ: ${meta.value.tags.map((t) => `${t.kind}:${t.id}`).join(", ")}`,
    hold ? `確認の理由: ${HOLD_LABELS[hold]}${similarTo ? ` (似ている絵: ${similarTo})` : ""}` : "",
    `id: ${id}`,
  ].filter(Boolean);
  if (hold) {
    await notifyMods(ctx, id, "ファンアートの確認待ち", lines, [button("公開する", 3, "approve", id), button("却下", 4, "reject", id)]);
  } else {
    await notifyMods(ctx, id, "ファンアートが公開されました", lines, [button("隠す", 2, "hide", id)]);
  }

  const row = (await env.DB.prepare(`SELECT ${FANART_COLUMNS} FROM fanarts f WHERE f.id = ?`).bind(id).first<FanartRow>())!;
  const [item] = await presentMany(ctx, [row], { signed: status !== "published", withStatus: true });
  return json({ fanart: item }, 201, NO_STORE);
}

async function handleDelete(ctx: RouteContext, id: string): Promise<Response> {
  const { request, env, json, error } = ctx;
  const user = await getAuthUser(request, env);
  if (!user) return error("Unauthorized", 401);
  const row = await env.DB.prepare("SELECT user_id, status FROM fanarts WHERE id = ?").bind(id).first<{ user_id: string; status: string }>();
  if (!row || row.status === "deleted") return error("not found", 404);
  if (row.user_id === user.uid) {
    await env.DB.prepare("UPDATE fanarts SET status = 'deleted', reviewed_at = datetime('now') WHERE id = ?").bind(id).run();
    await deleteImages(ctx, id);
    return json({ deleted: true });
  }
  if (!(await checkIsAdmin(env, user.uid))) return error("not your work", 409);
  const to = await applyModAction(ctx, id, "remove");
  return to ? json({ deleted: true }) : error("cannot remove in this state", 409);
}

// --- ♡・通報 -----------------------------------------------------------------

async function handleLike(ctx: RouteContext, id: string): Promise<Response> {
  const { request, env, json, error } = ctx;
  const user = await requireWriter(ctx, "fanart_like");
  if (user instanceof Response) return user;
  const exists = await env.DB.prepare("SELECT status FROM fanarts WHERE id = ?").bind(id).first<{ status: string }>();
  if (!exists || exists.status !== "published") return error("not found", 404);
  if (request.method === "POST") {
    const r = await env.DB.prepare("INSERT OR IGNORE INTO fanart_likes (fanart_id, user_id) VALUES (?, ?)").bind(id, user.uid).run();
    if (r.meta.changes) await env.DB.prepare("UPDATE fanarts SET like_count = like_count + 1 WHERE id = ?").bind(id).run();
  } else {
    const r = await env.DB.prepare("DELETE FROM fanart_likes WHERE fanart_id = ? AND user_id = ?").bind(id, user.uid).run();
    if (r.meta.changes) await env.DB.prepare("UPDATE fanarts SET like_count = MAX(like_count - 1, 0) WHERE id = ?").bind(id).run();
  }
  const c = await env.DB.prepare("SELECT like_count FROM fanarts WHERE id = ?").bind(id).first<{ like_count: number }>();
  return json({ liked: request.method === "POST", like_count: c?.like_count ?? 0 }, 200, NO_STORE);
}

async function handleReport(ctx: RouteContext, id: string): Promise<Response> {
  const { env, json, error } = ctx;
  const user = await requireWriter(ctx, "fanart_report");
  if (user instanceof Response) return user;
  const body = await readJsonBody(ctx);
  if (body instanceof Response) return body;
  const reasonKey = typeof body.reason === "string" ? body.reason : "";
  const reason = REPORT_REASONS[reasonKey];
  if (!reason) return error("invalid reason", 400);
  const note = typeof body.note === "string" ? body.note.replace(/[\u0000-\u001f]/g, " ").trim().slice(0, REPORT_NOTE_MAX) : "";
  const row = await env.DB.prepare("SELECT status, user_id FROM fanarts WHERE id = ?").bind(id).first<{ status: string; user_id: string }>();
  if (!row || !["published", "hidden", "pending"].includes(row.status)) return error("not found", 404);
  if (row.user_id === user.uid) return error("cannot report your own work", 400);
  const r = await env.DB.prepare("INSERT OR IGNORE INTO fanart_reports (fanart_id, user_id, reason, note) VALUES (?, ?, ?, ?)")
    .bind(id, user.uid, reasonKey, note || null)
    .run();
  if (!r.meta.changes) return json({ reported: true, duplicate: true });
  const c = await env.DB.prepare("UPDATE fanarts SET report_count = report_count + 1 WHERE id = ? RETURNING report_count")
    .bind(id)
    .first<{ report_count: number }>();
  const count = c?.report_count ?? 1;
  let hidden = false;
  if (row.status === "published" && count >= HIDE_AFTER_REPORTS) {
    hidden = (await applyModAction(ctx, id, "hide")) === "hidden";
  }
  const lines = [`理由: ${reason}`, note ? `補足: ${mdSafe(note)}` : "", `通報 ${count} 件${hidden ? " → 自動で隠しました" : ""}`, `id: ${id}`].filter(Boolean);
  const buttons = hidden || row.status === "hidden"
    ? [button("戻す", 3, "restore", id), button("消す", 4, "remove", id)]
    : [button("隠す", 2, "hide", id), button("消す", 4, "remove", id)];
  await notifyMods(ctx, id, "ファンアートの通報", lines, buttons);
  return json({ reported: true });
}

// --- 自分 -------------------------------------------------------------------

async function handleMyArtist(ctx: RouteContext): Promise<Response> {
  const { request, env, json, error } = ctx;
  if (request.method === "GET") {
    const user = await getAuthUser(request, env);
    if (!user) return error("Unauthorized", 401);
    const a = await loadArtistByUser(ctx, user.uid);
    return json({ artist: a ? { ...presentArtist(a, true), trusted: a.approved_count >= TRUST_AFTER } : null }, 200, NO_STORE);
  }
  if (request.method !== "PUT") return json({ error: "method not allowed" }, 405);
  const user = await requireWriter(ctx, "fanart_artist");
  if (user instanceof Response) return user;
  const body = await readJsonBody(ctx);
  if (body instanceof Response) return body;
  const v = validateArtistBody(body);
  if (!v.ok) return error(v.error, 400);
  await env.DB.prepare(
    `INSERT INTO fanart_artists (user_id, public_id, name, pixiv_url, x_url, agreed_at) VALUES (?, ?, ?, ?, ?, datetime('now'))
     ON CONFLICT(user_id) DO UPDATE SET name = excluded.name, pixiv_url = excluded.pixiv_url, x_url = excluded.x_url,
       agreed_at = excluded.agreed_at, updated_at = datetime('now')`
  )
    .bind(user.uid, newId(), v.value.name, v.value.pixivUrl, v.value.xUrl)
    .run();
  const a = (await loadArtistByUser(ctx, user.uid))!;
  return json({ artist: { ...presentArtist(a, true), trusted: a.approved_count >= TRUST_AFTER } }, 200, NO_STORE);
}

async function handleMyFanart(ctx: RouteContext): Promise<Response> {
  const { request, env, json, error } = ctx;
  const user = await getAuthUser(request, env);
  if (!user) return error("Unauthorized", 401);
  const { results } = await env.DB.prepare(
    `SELECT ${FANART_COLUMNS} FROM fanarts f WHERE f.user_id = ? AND f.status IN ('pending', 'published', 'hidden', 'rejected')
     ORDER BY f.created_at DESC LIMIT 200`
  )
    .bind(user.uid)
    .all<FanartRow>();
  return json({ fanarts: await presentMany(ctx, results ?? [], { signed: true, withStatus: true }) }, 200, NO_STORE);
}

async function handleMyLikes(ctx: RouteContext): Promise<Response> {
  const { request, env, json, error } = ctx;
  const user = await getAuthUser(request, env);
  if (!user) return error("Unauthorized", 401);
  const { results } = await env.DB.prepare("SELECT fanart_id FROM fanart_likes WHERE user_id = ? ORDER BY created_at DESC LIMIT 2000")
    .bind(user.uid)
    .all<{ fanart_id: string }>();
  return json({ ids: (results ?? []).map((r) => r.fanart_id) }, 200, NO_STORE);
}

async function handleMyBlocks(ctx: RouteContext): Promise<Response> {
  const { request, env, json, error } = ctx;
  const user = await getAuthUser(request, env);
  if (!user) return error("Unauthorized", 401);
  const { results } = await env.DB.prepare(
    `SELECT a.public_id, a.name FROM fanart_blocks b JOIN fanart_artists a ON a.user_id = b.artist_user_id
     WHERE b.user_id = ? ORDER BY b.created_at DESC`
  )
    .bind(user.uid)
    .all<{ public_id: string; name: string }>();
  return json({ artists: (results ?? []).map((r) => ({ id: r.public_id, name: r.name })) }, 200, NO_STORE);
}

async function handleBlock(ctx: RouteContext, raw: string): Promise<Response> {
  const { request, env, json, error } = ctx;
  const user = await requireWriter(ctx, "fanart_like");
  if (user instanceof Response) return user;
  const publicId = decodePathParam(ctx, raw, "artist_id");
  if (publicId instanceof Response) return publicId;
  const a = await env.DB.prepare("SELECT user_id FROM fanart_artists WHERE public_id = ?").bind(publicId).first<{ user_id: string }>();
  if (!a) return error("not found", 404);
  if (request.method === "PUT") {
    if (a.user_id === user.uid) return error("cannot block yourself", 400);
    await env.DB.prepare("INSERT OR IGNORE INTO fanart_blocks (user_id, artist_user_id) VALUES (?, ?)").bind(user.uid, a.user_id).run();
    return json({ blocked: true });
  }
  await env.DB.prepare("DELETE FROM fanart_blocks WHERE user_id = ? AND artist_user_id = ?").bind(user.uid, a.user_id).run();
  return json({ blocked: false });
}

async function handleAdminStatus(ctx: RouteContext, raw: string): Promise<Response> {
  const { request, env, json, error } = ctx;
  const user = await getAuthUser(request, env);
  if (!user) return error("Unauthorized", 401);
  if (!(await checkIsAdmin(env, user.uid))) return error("Forbidden", 403);
  const id = decodePathParam(ctx, raw, "id");
  if (id instanceof Response) return id;
  const body = await readJsonBody(ctx);
  if (body instanceof Response) return body;
  const action = typeof body.action === "string" ? body.action : "";
  if (!MOD_ACTIONS.has(action)) return error("invalid action", 400);
  const to = await applyModAction(ctx, id, action as ModAction);
  if (!to) return error("cannot apply this action in the current state", 409);
  return json({ status: to });
}

// ---------------------------------------------------------------------------
// 退会 (routes/users.ts の DELETE /users/me から呼ぶ)
// ---------------------------------------------------------------------------

/** 本人の絵の画像を R2 から消す。D1 の行は fanartAccountDeletionStatements で消す。 */
export async function deleteFanartImagesOfUser(env: { DB: D1Database; FANART?: R2Bucket }, uid: string): Promise<void> {
  if (!env.FANART) return;
  const { results } = await env.DB.prepare("SELECT id FROM fanarts WHERE user_id = ?").bind(uid).all<{ id: string }>();
  const keys = (results ?? []).flatMap((r) => [imageKey(r.id, "thumb"), imageKey(r.id, "full")]);
  for (let i = 0; i < keys.length; i += 1000) await env.FANART.delete(keys.slice(i, i + 1000));
}

export function fanartAccountDeletionStatements(db: D1Database, uid: string): D1PreparedStatement[] {
  return [
    // 他の人の絵に付けた ♡ は数を減らしてから消す。
    db.prepare(
      "UPDATE fanarts SET like_count = MAX(like_count - 1, 0) WHERE id IN (SELECT fanart_id FROM fanart_likes WHERE user_id = ?)"
    ).bind(uid),
    db.prepare("DELETE FROM fanart_likes WHERE user_id = ?").bind(uid),
    db.prepare("DELETE FROM fanart_likes WHERE fanart_id IN (SELECT id FROM fanarts WHERE user_id = ?)").bind(uid),
    db.prepare("DELETE FROM fanart_reports WHERE user_id = ?").bind(uid),
    db.prepare("DELETE FROM fanart_reports WHERE fanart_id IN (SELECT id FROM fanarts WHERE user_id = ?)").bind(uid),
    db.prepare("DELETE FROM fanart_tags WHERE fanart_id IN (SELECT id FROM fanarts WHERE user_id = ?)").bind(uid),
    db.prepare("DELETE FROM fanarts WHERE user_id = ?").bind(uid),
    db.prepare("DELETE FROM fanart_blocks WHERE user_id = ? OR artist_user_id = ?").bind(uid, uid),
    db.prepare("DELETE FROM fanart_artists WHERE user_id = ?").bind(uid),
  ];
}
