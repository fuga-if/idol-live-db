// routes/notes.ts — ブログ (ユーザーのブログ)。
//
// 用語辞典 (articles.ts) と違い、ブログは書いた本人だけが直せる。公開はすぐ行い、通報が集まったら
// 自動で伏せ、運営 (#運営 に知らせる) が確かめて戻すか消す。DM や個別の連絡の手段は作らない
// (フォローは新着を並べるためだけ)。
//
// 本文は imas-article の Syntax::NOTE の Markdown。読み方は Rust にだけあり、ここは wasm を呼ぶ。
// 画像は `::web[https://…]` で外に上げたものを参照するか、アプリから上げたもの (note_images.ts) を使う。
// 書き手は uid を出さず、users.public_id (最初の公開で作る) で指す。
//
//   GET    /notes?sort=latest|popular&kind=&before=&limit=   一覧 (公開キャッシュ。&with=show で公演の札も)
//   GET    /notes/refs/:kind/:id                             その曲・公演などが出てくるブログ
//   GET    /notes/setlist-songs/:showId                      書く画面でセトリの曲を選ぶための公演のセトリ (公開キャッシュ)
//   GET    /notes/song-cards?ids=a,b                         書く画面で曲の差し込みを曲のカードで見せる中身 (公開キャッシュ)
//   GET    /notes/:id                                        1 本 (公開キャッシュ)
//   GET    /notes/:id/rendered                               Web の記事ページ用の HTML (札で埋めたもの)
//   GET    /notes/:id/me                                     自分のいいね・あとで読む・フォローの状態
//   POST   /notes                                            公開 (要ログイン)
//   PUT    /notes/:id                                        書き直し (本人)
//   DELETE /notes/:id                                        取り下げ (本人)
//   PUT|DELETE /notes/:id/like                               いいね
//   PUT|DELETE /notes/:id/bookmark                           あとで読む
//   POST   /notes/:id/report                                 通報
//   GET    /writers/:publicId                                書き手と、その人のブログ
//   PUT|DELETE /writers/:publicId/follow                     フォロー
//   GET    /me/notes | /me/note-bookmarks | /me/following-notes
//   GET|POST /me/note-drafts, PUT|DELETE /me/note-drafts/:id  下書き (本人だけ)
//   PUT    /admin/notes/:id { status }                       伏せる・戻す (モデレーター)

import { notesDocs } from "./notes_doc";
import { getAuthUser, type AuthUser } from "../auth";
import { checkNoteMarkdown } from "../article_markdown";
import { embedCardKind, loadCards, renderNote, sungCount, type Card } from "../note_render";
import { postChannelMessage } from "../discord";
import { checkRateLimit, type RateLimitAction } from "../rate_limit";
import { checkIsAdmin, upsertUser } from "../users";
import { parsePositiveInt, validateOpaqueKey } from "../validation";
import { AVATAR_COLUMNS, avatarUrl, type AvatarCols } from "./avatars";
import { guarded, type RawParams, type Route } from "../routing";
import type { RouteContext } from "./context";
import { authUser } from "./steps";
import { HANDLE_COOLDOWN_DAYS } from "./handles";
import { readJsonBody, requireActiveUser } from "./guards";
import { deleteNoteImages, foreignImage, imageUseStatements, ownImageIds, purgeNoteImages } from "./note_images";
import { queuePoints } from "../points";

export const NOTE_KINDS = ["report", "oshi", "songs", "ranking", "free"] as const;
export type NoteKind = (typeof NOTE_KINDS)[number];
export const REPORT_REASONS = ["spam", "abuse", "rights", "lyrics", "privacy", "other"] as const;

export const MAX_TITLE_CHARS = 80;
/** 送られてくる本文の大きさの上限 (確かめる前の空打ちを抑える。文字数の上限は imas-article)。 */
const MAX_BODY_BYTES = 200_000;
/** 1 人が 1 日に新しく公開できる本数。 */
export const MAX_PUBLISH_PER_DAY = 5;
export const MAX_DRAFTS = 30;
/** 1 本の参戦レポに付けられる公演の数 (同じライブの DAY1・DAY2 など。imas-core の NOTE_MAX_SHOWS と同じ)。 */
export const MAX_NOTE_SHOWS = 8;
/** この人数の通報で自動で伏せる。 */
export const AUTO_HIDE_REPORTS = 3;
const PUBLIC_CACHE = { "Cache-Control": "public, max-age=60" };
const PRIVATE = { "Cache-Control": "private, no-store" };

const chars = (s: string) => [...s].length;
const isKind = (v: unknown): v is NoteKind => typeof v === "string" && (NOTE_KINDS as readonly string[]).includes(v);

/** 推測しにくい短い id (ブログ・下書き・書き手の公開 id)。 */
export function newId(len = 12): string {
  const alphabet = "abcdefghijkmnpqrstuvwxyz23456789";
  const bytes = crypto.getRandomValues(new Uint8Array(len));
  return Array.from(bytes, (b) => alphabet[b % alphabet.length]).join("");
}

type NoteRow = {
  id: string;
  kind: string;
  title: string;
  preview: string | null;
  char_count: number;
  show_id: string | null;
  show_ids: string | null;
  status: string;
  like_count: number;
  published_at: string;
  updated_at: string;
  author_name: string | null;
  author_public_id: string | null;
  author_handle: string | null;
  author_avatar: string | null;
  author_photo: string | null;
  author_photo_hidden: number | null;
};
type FullRow = NoteRow & { body_md: string; author_id: string };

const LIST_COLUMNS = `n.id, n.kind, n.title, n.preview, n.char_count, n.show_id, n.show_ids, n.status, n.like_count,
  n.published_at, n.updated_at, u.display_name AS author_name, u.public_id AS author_public_id, u.handle AS author_handle,
  u.avatar_file AS author_avatar, u.avatar_url AS author_photo, u.avatar_google_hidden AS author_photo_hidden`;
const FROM = `FROM notes n LEFT JOIN users u ON u.id = n.author_id`;

/**
 * 付けた公演 (古い順)。show_ids が無い行 (列を足す前のブログ・1 公演だけ送る古いアプリ) は show_id の 1 つ。
 */
export function readShowIds(json: string | null, first: string | null): string[] {
  if (json) {
    try {
      const v = JSON.parse(json) as unknown;
      if (Array.isArray(v) && v.every((x) => typeof x === "string")) return v as string[];
    } catch {
      /* 壊れた値は show_id に落とす */
    }
  }
  return first ? [first] : [];
}

/** 送られてきた公演。`showIds` (配列) が正、無ければ古いアプリの `showId` 1 つ。`undefined` は送られていない。 */
export function parseShowIds(input: Record<string, unknown>): string[] | undefined | string {
  if (Array.isArray(input.showIds)) {
    const out: string[] = [];
    for (const v of input.showIds) {
      if (validateOpaqueKey(v, "showIds")) return "showIds is invalid";
      if (!out.includes(v as string)) out.push(v as string);
    }
    if (out.length > MAX_NOTE_SHOWS) return "too many shows";
    return out;
  }
  if (input.showIds !== undefined && input.showIds !== null) return "showIds is invalid";
  if (input.showId === undefined) return undefined;
  if (input.showId === null) return [];
  const invalid = validateOpaqueKey(input.showId, "showId");
  return invalid ? "showId is invalid" : [input.showId as string];
}

/** 列に入れる形 (show_id は先頭、show_ids は配列の JSON。無ければどちらも NULL)。 */
function showColumns(ids: string[]): [string | null, string | null] {
  return ids.length ? [ids[0]!, JSON.stringify(ids)] : [null, null];
}

function presentListItem(r: NoteRow) {
  return {
    id: r.id,
    kind: r.kind,
    title: r.title,
    preview: r.preview,
    charCount: r.char_count,
    showId: r.show_id,
    showIds: readShowIds(r.show_ids, r.show_id),
    likeCount: r.like_count,
    publishedAt: r.published_at,
    updatedAt: r.updated_at,
    author: { name: r.author_name ?? "匿名", publicId: r.author_public_id, handle: r.author_handle, avatarUrl: avatarUrl({ avatar_file: r.author_avatar, avatar_url: r.author_photo, avatar_google_hidden: r.author_photo_hidden }) },
  };
}

function presentNote(r: FullRow) {
  return { ...presentListItem(r), markdown: r.body_md };
}

async function readNote(ctx: RouteContext, id: string): Promise<FullRow | null> {
  return ctx.env.DB.prepare(`SELECT ${LIST_COLUMNS}, n.body_md, n.author_id ${FROM} WHERE n.id = ?`)
    .bind(id)
    .first<FullRow>();
}

function page(rows: NoteRow[], limit: number) {
  return {
    notes: rows.map(presentListItem),
    next: rows.length === limit ? `${rows[rows.length - 1].published_at}|${rows[rows.length - 1].id}` : null,
  };
}

/** `before` (published_at|id) で続きを読む条件。 */
function beforeClause(raw: string | null): { sql: string; binds: string[] } {
  if (!raw) return { sql: "", binds: [] };
  const [at, id] = raw.split("|");
  if (!at || !id) return { sql: "", binds: [] };
  return { sql: "AND (n.published_at < ? OR (n.published_at = ? AND n.id < ?))", binds: [at, at, id] };
}

/** ログイン・BAN・日次枠。通すなら uid。 */
async function requireUser(ctx: RouteContext, action: RateLimitAction): Promise<string | Response> {
  const user = await getAuthUser(ctx.request, ctx.env);
  if (!user) return ctx.error("Unauthorized", 401);
  const [inactive, rl] = await Promise.all([requireActiveUser(ctx, user), checkRateLimit(ctx.env.DB, user.uid, action)]);
  if (inactive) return inactive;
  if (!rl.allowed) return ctx.rateLimitResponse(rl.used, rl.limit, rl.reset_at);
  await upsertUser(ctx.env, user.uid);
  return user.uid;
}

/** 書き手の公開 id。無ければ作る。 */
export async function ensurePublicId(ctx: RouteContext, uid: string): Promise<string> {
  const row = await ctx.env.DB.prepare("SELECT public_id FROM users WHERE id = ?").bind(uid).first<{ public_id: string | null }>();
  if (row?.public_id) return row.public_id;
  for (let i = 0; i < 3; i++) {
    const pid = newId(10);
    const res = await ctx.env.DB.prepare("UPDATE users SET public_id = ? WHERE id = ? AND public_id IS NULL")
      .bind(pid, uid)
      .run()
      .catch(() => null);
    if (res?.meta.changes) return pid;
    const again = await ctx.env.DB.prepare("SELECT public_id FROM users WHERE id = ?").bind(uid).first<{ public_id: string | null }>();
    if (again?.public_id) return again.public_id;
  }
  throw new Error("could not assign public_id");
}

type CheckedNote = {
  kind: NoteKind;
  title: string;
  markdown: string;
  preview: string | null;
  charCount: number;
  /** 付けた公演 (古い順)。`undefined` は送られていない (古いアプリの書き直しで今の公演を残す)。 */
  showIds: string[] | undefined;
  refs: { kind: string; id: string }[];
  /** 本文で使っている自前の画像 (note_images) の id。 */
  images: string[];
};

/** 送られてきた題・種類・本文・公演を確かめる。断るなら理由。 */
function checkInput(input: Record<string, unknown>): CheckedNote | string {
  if (!isKind(input.kind)) return "kind is invalid";
  const title = typeof input.title === "string" ? input.title.replace(/\s+/g, " ").trim() : "";
  if (!title) return "title is required";
  if (chars(title) > MAX_TITLE_CHARS) return `title must be ${MAX_TITLE_CHARS} characters or less`;
  if (/[\u0000-\u001f\u007f]/.test(title)) return "title has control characters";
  if (typeof input.markdown !== "string") return "markdown is required";
  if (new TextEncoder().encode(input.markdown).length > MAX_BODY_BYTES) return "body is too long";
  const checked = checkNoteMarkdown(input.markdown);
  if (!checked.ok) return checked.line > 0 ? `${checked.error} (line ${checked.line})` : checked.error;
  const showIds = parseShowIds(input);
  if (typeof showIds === "string") return showIds;
  const refs = checked.embeds.filter((e) => e.kind !== "web").map((e) => ({ kind: embedCardKind(e.kind), id: e.id }));
  const seen = new Set<string>();
  return {
    kind: input.kind,
    title,
    markdown: checked.markdown,
    preview: checked.preview,
    charCount: checked.charCount,
    showIds,
    refs: refs.filter((r) => (seen.has(`${r.kind}:${r.id}`) ? false : (seen.add(`${r.kind}:${r.id}`), true))),
    images: ownImageIds(checked.embeds.filter((e) => e.kind === "web").map((e) => e.id)),
  };
}

/** 本文の差し込みと付けた公演 (重なりなし)。 */
function withShowRefs(refs: CheckedNote["refs"], showIds: string[]): CheckedNote["refs"] {
  const out = [...refs];
  for (const id of showIds) if (!out.some((r) => r.kind === "show" && r.id === id)) out.push({ kind: "show", id });
  return out;
}

function refStatements(db: D1Database, noteId: string, refs: CheckedNote["refs"]): D1PreparedStatement[] {
  return [
    db.prepare("DELETE FROM page_refs WHERE from_kind = 'note' AND from_id = ?").bind(noteId),
    ...refs.map((r) => db.prepare("INSERT OR IGNORE INTO page_refs (from_kind, from_id, ref_kind, ref_id) VALUES ('note', ?, ?, ?)").bind(noteId, r.kind, r.id)),
  ];
}

/** 一覧と 1 本のエッジキャッシュを捨てる (この PoP の分だけ。他は max-age で切れる)。 */
function purge(ctx: RouteContext, id: string) {
  for (const p of [`/notes/${encodeURIComponent(id)}`, "/notes", "/notes?sort=latest", "/notes?sort=popular"]) {
    ctx.waitUntil?.(caches.default.delete(new Request(new URL(p, ctx.url).toString(), { method: "GET" })));
  }
}

async function notifyMods(ctx: RouteContext, text: string) {
  const ch = ctx.env.DISCORD_MOD_CHANNEL_ID;
  if (!ch || !ctx.env.DISCORD_BOT_TOKEN) return;
  ctx.waitUntil?.(postChannelMessage(ctx.env, ch, { content: text, allowed_mentions: { parse: [] } }).catch(() => false));
}

export const notesRoutes: readonly Route[] = [
  { method: "GET", path: "/notes", handler: (ctx) => getNotes(ctx), doc: notesDocs.list },
  { method: "POST", path: "/notes", handler: (ctx) => postNote(ctx), doc: notesDocs.create },
  { method: "GET", path: "/me/notes", handler: guarded(authUser)(getMyNotes), doc: notesDocs.mine },
  { method: "GET", path: "/me/note-bookmarks", handler: guarded(authUser)(getMyNoteBookmarks), doc: notesDocs.bookmarks },
  { method: "GET", path: "/me/following-notes", handler: guarded(authUser)(getMyFollowingNotes), doc: notesDocs.following },
  { method: "GET", path: "/notes/setlist-songs/:showId", handler: (ctx, p) => getSetlistSongs(ctx, p), doc: notesDocs.setlistSongs },
  { method: "GET", path: "/notes/song-cards", handler: (ctx) => getSongCards(ctx), doc: notesDocs.songCards },
  { method: "GET", path: "/notes/refs/:kind{[a-z_]+}/:id", handler: (ctx, p) => getNotesByRef(ctx, p), doc: notesDocs.byRef },
  { method: "ALL", path: "/writers/:handle{@[a-z0-9_]{3,20}}", handler: (ctx, p) => writerByHandle(ctx, { ...p, follow: "" }), docs: { GET: notesDocs.writer } },
  { method: "ALL", path: "/writers/:handle{@[a-z0-9_]{3,20}}/follow", handler: (ctx, p) => writerByHandle(ctx, { ...p, follow: "1" }), docs: { PUT: notesDocs.follow, DELETE: notesDocs.unfollow } },
  { method: "ALL", path: "/writers/:id{[a-z0-9]{1,20}}", handler: (ctx, p) => writerByPublicId(ctx, { ...p, follow: "" }), docs: { GET: notesDocs.writer } },
  { method: "ALL", path: "/writers/:id{[a-z0-9]{1,20}}/follow", handler: (ctx, p) => writerByPublicId(ctx, { ...p, follow: "1" }), docs: { PUT: notesDocs.follow, DELETE: notesDocs.unfollow } },
  { method: "PUT", path: "/admin/notes/:id{[a-z0-9]{1,20}}", handler: (ctx, p) => putNoteModeration(ctx, p), doc: notesDocs.moderate },
  { method: "ALL", path: "/notes/:id{[a-z0-9]{1,20}}", handler: (ctx, p) => note(ctx, p), docs: { GET: notesDocs.detail, PUT: notesDocs.update, DELETE: notesDocs.remove } },
  { method: "ALL", path: "/notes/:id{[a-z0-9]{1,20}}/me", handler: (ctx, p) => note(ctx, { ...p, sub: "me" }), docs: { GET: notesDocs.myState } },
  { method: "ALL", path: "/notes/:id{[a-z0-9]{1,20}}/like", handler: (ctx, p) => note(ctx, { ...p, sub: "like" }), docs: { PUT: notesDocs.like, DELETE: notesDocs.unlike } },
  { method: "ALL", path: "/notes/:id{[a-z0-9]{1,20}}/bookmark", handler: (ctx, p) => note(ctx, { ...p, sub: "bookmark" }), docs: { PUT: notesDocs.bookmark, DELETE: notesDocs.unbookmark } },
  { method: "ALL", path: "/notes/:id{[a-z0-9]{1,20}}/report", handler: (ctx, p) => note(ctx, { ...p, sub: "report" }), docs: { POST: notesDocs.report } },
  { method: "ALL", path: "/notes/:id{[a-z0-9]{1,20}}/rendered", handler: (ctx, p) => note(ctx, { ...p, sub: "rendered" }), docs: { GET: notesDocs.rendered } },
];

async function getNotes(ctx: RouteContext): Promise<Response | null> {
  const { env, url, json, error } = ctx;
  const sort = url.searchParams.get("sort") ?? "latest";
  const kind = url.searchParams.get("kind");
  if (kind && !isKind(kind)) return error("kind is invalid");
  const limit = parsePositiveInt(url.searchParams.get("limit"), 20, 50);
  if (sort === "popular") {
    // 注目: 直近 30 日に公開されたものを、いいねの多い順。
    const { results } = await env.DB.prepare(
      `SELECT ${LIST_COLUMNS} ${FROM}
        WHERE n.status = 'published' AND n.published_at >= datetime('now', '-30 days') ${kind ? "AND n.kind = ?" : ""}
        ORDER BY n.like_count DESC, n.published_at DESC LIMIT ?`
    ).bind(...(kind ? [kind] : []), limit).all<NoteRow>();
    return json(await withShows(ctx, { notes: (results ?? []).map(presentListItem), next: null }), 200, PUBLIC_CACHE);
  }
  if (sort !== "latest") return error("sort is invalid");
  const before = beforeClause(url.searchParams.get("before"));
  const { results } = await env.DB.prepare(
    `SELECT ${LIST_COLUMNS} ${FROM}
      WHERE n.status = 'published' ${kind ? "AND n.kind = ?" : ""} ${before.sql}
      ORDER BY n.published_at DESC, n.id DESC LIMIT ?`
  ).bind(...(kind ? [kind] : []), ...before.binds, limit).all<NoteRow>();
  return json(await withShows(ctx, page(results ?? [], limit)), 200, PUBLIC_CACHE);
}

async function postNote(ctx: RouteContext): Promise<Response | null> {
  const { env, json, error } = ctx;
  const uid = await requireUser(ctx, "note");
  if (uid instanceof Response) return uid;
  const input = await readJsonBody(ctx);
  if (input instanceof Response) return input;
  const checked = checkInput(input);
  if (typeof checked === "string") return error(checked);
  const today = await env.DB.prepare(
    "SELECT COUNT(*) AS n FROM notes WHERE author_id = ? AND published_at >= datetime('now', '-1 day')"
  ).bind(uid).first<{ n: number }>();
  if ((today?.n ?? 0) >= MAX_PUBLISH_PER_DAY) return error(`you can publish ${MAX_PUBLISH_PER_DAY} notes a day`, 429);
  if (await foreignImage(env.DB, uid, checked.images)) return error("image is not yours or was deleted");
  await ensurePublicId(ctx, uid);
  const id = newId();
  const draftId = typeof input.draftId === "string" ? input.draftId : null;
  const showIds = checked.showIds ?? [];
  await env.DB.batch([
    env.DB.prepare(
      `INSERT INTO notes (id, author_id, kind, title, body_md, preview, char_count, show_id, show_ids) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`
    ).bind(id, uid, checked.kind, checked.title, checked.markdown, checked.preview, checked.charCount, ...showColumns(showIds)),
    ...refStatements(env.DB, id, withShowRefs(checked.refs, showIds)),
    ...imageUseStatements(env.DB, id, checked.images),
    ...(draftId ? [env.DB.prepare("DELETE FROM note_drafts WHERE id = ? AND author_id = ?").bind(draftId, uid)] : []),
  ]);
  purge(ctx, id);
  await queuePoints(ctx, uid, "note", id);
  const row = await readNote(ctx, id);
  return json({ note: row ? presentNote(row) : null }, 201);
}

async function getMyNotes(ctx: RouteContext, { user }: { user: AuthUser }): Promise<Response | null> {
  const { env, json } = ctx;
  const { results } = await env.DB.prepare(
    `SELECT ${LIST_COLUMNS} ${FROM} WHERE n.author_id = ? AND n.status != 'removed' ORDER BY n.published_at DESC LIMIT 200`
  ).bind(user.uid).all<NoteRow>();
  return json({ notes: (results ?? []).map((r) => ({ ...presentListItem(r), status: r.status })) }, 200, PRIVATE);
}

async function getMyNoteBookmarks(ctx: RouteContext, { user }: { user: AuthUser }): Promise<Response | null> {
  const { env, json } = ctx;
  const { results } = await env.DB.prepare(
    `SELECT ${LIST_COLUMNS} FROM note_bookmarks b JOIN notes n ON n.id = b.note_id LEFT JOIN users u ON u.id = n.author_id
      WHERE b.user_id = ? AND n.status = 'published' ORDER BY b.created_at DESC LIMIT 200`
  ).bind(user.uid).all<NoteRow>();
  return json({ notes: (results ?? []).map(presentListItem) }, 200, PRIVATE);
}

async function getMyFollowingNotes(ctx: RouteContext, { user }: { user: AuthUser }): Promise<Response | null> {
  const { env, url, json } = ctx;
  const limit = parsePositiveInt(url.searchParams.get("limit"), 20, 50);
  const before = beforeClause(url.searchParams.get("before"));
  const { results } = await env.DB.prepare(
    `SELECT ${LIST_COLUMNS} ${FROM}
      WHERE n.status = 'published' AND n.author_id IN (SELECT followee_id FROM user_follows WHERE follower_id = ?) ${before.sql}
      ORDER BY n.published_at DESC, n.id DESC LIMIT ?`
  ).bind(user.uid, ...before.binds, limit).all<NoteRow>();
  return json(page(results ?? [], limit), 200, PRIVATE);
}

// 書く画面 (Web) でセトリの曲を 1 曲ずつ差し込むための、公演のセトリ。公演の札 (docs の card) から返すので
// 曲順は読む側と同じ「歌った行だけを 1 から数えた番号」。形はコアの NoteSetlistSong (camelCase)。
async function getSetlistSongs(ctx: RouteContext, p: RawParams): Promise<Response | null> {
  const { env, json, error } = ctx;
  const showId = decodeURIComponent(p.showId);
  const invalid = validateOpaqueKey(showId, "showId");
  if (invalid) return error(invalid);
  const card = (await loadCards(env.MASTER_DB, [{ kind: "show", id: showId }])).get(`show:${showId}`);
  if (!card) return error("Not found", 404);
  const name = [card.eventName, card.title].filter(Boolean).join(" ");
  // 選べるのは歌った行だけ (音源再生の行は番号が無く、1 曲ずつの差し込みでは前後の曲に付いて出る)。
  const songs = (card.setlist ?? []).flatMap((r) => (r.no === null ? [] : [{
    showId,
    position: r.no,
    section: r.section ?? "",
    title: r.title,
    sub: r.sub ?? "",
    artworkUrl: r.artworkUrl ?? null,
    appleMusicId: r.appleMusicId ?? null,
  }]));
  return json({ name, songs }, 200, PUBLIC_CACHE);
}

// 書く画面で曲の差し込みを曲のカード (ジャケ・歌った人・試聴) で見せる中身。曲の札 (docs の card) から返す。
// 形はコアの NoteSong (camelCase)。歌った人は読む側の曲の札と同じ singer。見つからない曲は飛ばす。
async function getSongCards(ctx: RouteContext): Promise<Response | null> {
  const { env, url, json, error } = ctx;
  const ids = [...new Set((url.searchParams.get("ids") ?? "").split(",").filter(Boolean))].slice(0, 50);
  for (const id of ids) {
    const invalid = validateOpaqueKey(id, "ids");
    if (invalid) return error(invalid);
  }
  const cards = await loadCards(env.MASTER_DB, ids.map((id) => ({ kind: "song", id })));
  const songs = ids.flatMap((id) => {
    const card = cards.get(`song:${id}`);
    return card ? [{ songId: id, title: card.title, sub: card.singer ?? "", artworkUrl: card.artworkUrl ?? null, appleMusicId: card.appleMusicId ?? null, detail: card.detail ?? "" }] : [];
  });
  return json({ songs }, 200, PUBLIC_CACHE);
}

async function getNotesByRef(ctx: RouteContext, p: RawParams): Promise<Response | null> {
  const { env, url, json, error } = ctx;
  const refId = decodeURIComponent(p.id);
  const invalid = validateOpaqueKey(refId, "id");
  if (invalid) return error(invalid);
  const limit = parsePositiveInt(url.searchParams.get("limit"), 20, 50);
  const before = beforeClause(url.searchParams.get("before"));
  const { results } = await env.DB.prepare(
    `SELECT ${LIST_COLUMNS} FROM page_refs r JOIN notes n ON r.from_kind = 'note' AND n.id = r.from_id LEFT JOIN users u ON u.id = n.author_id
      WHERE r.ref_kind = ? AND r.ref_id = ? AND n.status = 'published' ${before.sql}
      ORDER BY n.published_at DESC, n.id DESC LIMIT ?`
  ).bind(p.kind, refId, ...before.binds, limit).all<NoteRow>();
  return json(await withShows(ctx, page(results ?? [], limit)), 200, PUBLIC_CACHE);
}

// 書き手は @ID (/writers/@<handle>) か、変わらない public_id (/writers/<publicId>) で指す。
async function writerByHandle(ctx: RouteContext, p: RawParams): Promise<Response | null> {
  const { request, env, json, error } = ctx;
  const row = await env.DB.prepare("SELECT public_id FROM users WHERE handle = ?").bind(p.handle.slice(1)).first<{ public_id: string | null }>();
  if (row?.public_id) return handleWriter(ctx, row.public_id, Boolean(p.follow));
  // 手放した @ID は、伏せている 30 日のあいだ持ち主の今の @ID を返す (Web はそこへ飛ばす)。
  if (request.method === "GET" && !p.follow) {
    const moved = await env.DB.prepare(
      `SELECT u.handle FROM handle_history h JOIN users u ON u.id = h.user_id
        WHERE h.handle = ? AND h.released_at > datetime('now', '-${HANDLE_COOLDOWN_DAYS} days') AND u.handle IS NOT NULL`
    ).bind(p.handle.slice(1)).first<{ handle: string }>();
    if (moved) return json({ movedTo: moved.handle }, 200, PUBLIC_CACHE);
  }
  return error("Writer not found", 404);
}

async function writerByPublicId(ctx: RouteContext, p: RawParams): Promise<Response | null> {
  return handleWriter(ctx, p.id, Boolean(p.follow));
}

async function putNoteModeration(ctx: RouteContext, p: RawParams): Promise<Response | null> {
  return moderate(ctx, p.id);
}

// ノート 1 つとその下。method ごとの分岐は中で見る。
async function note(ctx: RouteContext, p: RawParams): Promise<Response | null> {
  const { request, env, json, error } = ctx;
  const id = p.id;
  const sub = p.sub;

  if (!sub && request.method === "GET") {
    const row = await readNote(ctx, id);
    if (!row || row.status === "removed") return error("Note not found", 404);
    if (row.status === "hidden") return error("Note has been hidden", 410);
    return json({ note: presentNote(row) }, 200, PUBLIC_CACHE);
  }

  if (sub === "rendered" && request.method === "GET") {
    const row = await readNote(ctx, id);
    if (!row || row.status === "removed") return error("Note not found", 404);
    if (row.status === "hidden") return error("Note has been hidden", 410);
    const showIds = readShowIds(row.show_ids, row.show_id);
    const extra = showIds.map((id) => ({ kind: "show", id }));
    const { html, cards, refs: bodyRefs } = await renderNote(env.MASTER_DB, row.body_md, extra);
    const { markdown: _md, ...note } = presentNote(row);
    const shows = showSummaries(showIds, cards);
    const embedRefs = bodyRefs.map((r) => ({ kind: embedCardKind(r.kind), id: r.id }));
    return json({ note: { ...note, show: shows[0] ?? null, shows, cover: buildCover(embedRefs, showIds, cards) }, html }, 200, PUBLIC_CACHE);
  }

  if (!sub && (request.method === "PUT" || request.method === "DELETE")) {
    const uid = await requireUser(ctx, "note");
    if (uid instanceof Response) return uid;
    const row = await readNote(ctx, id);
    if (!row || row.status === "removed") return error("Note not found", 404);
    if (row.author_id !== uid) return error("Forbidden", 403);
    if (request.method === "DELETE") {
      await env.DB.batch([
        env.DB.prepare("UPDATE notes SET status = 'removed', updated_at = datetime('now') WHERE id = ?").bind(id),
        env.DB.prepare("DELETE FROM page_refs WHERE from_kind = 'note' AND from_id = ?").bind(id),
      ]);
      // ほかのブログで使っていない画像は R2 からも消す。
      await purgeNoteImages(ctx, id);
      await deleteNoteImages(env.DB, env.NOTE_IMAGES, id);
      purge(ctx, id);
      return json({ id, status: "removed" });
    }
    const input = await readJsonBody(ctx);
    if (input instanceof Response) return input;
    const checked = checkInput(input);
    if (typeof checked === "string") return error(checked);
    if (await foreignImage(env.DB, uid, checked.images)) return error("image is not yours or was deleted");
    const draftId = typeof input.draftId === "string" ? input.draftId : null;
    const before = readShowIds(row.show_ids, row.show_id);
    // 公演を 1 つしか知らない古いアプリが、まとめた公演の先頭をそのまま送ってきたら残りを消さない。
    const showIds =
      checked.showIds === undefined
        ? before
        : Array.isArray(input.showIds) || checked.showIds[0] !== before[0] || checked.showIds.length !== 1
          ? checked.showIds
          : before;
    await env.DB.batch([
      env.DB.prepare(
        `UPDATE notes SET kind = ?, title = ?, body_md = ?, preview = ?, char_count = ?, show_id = ?, show_ids = ?, updated_at = datetime('now')
          WHERE id = ?`
      ).bind(checked.kind, checked.title, checked.markdown, checked.preview, checked.charCount, ...showColumns(showIds), id),
      // 伏せたブログは書き直しても伏せたまま (refs も戻さない)。
      ...(row.status === "published" ? refStatements(env.DB, id, withShowRefs(checked.refs, showIds)) : []),
      ...imageUseStatements(env.DB, id, checked.images),
      ...(draftId ? [env.DB.prepare("DELETE FROM note_drafts WHERE id = ? AND author_id = ?").bind(draftId, uid)] : []),
    ]);
    purge(ctx, id);
    const after = await readNote(ctx, id);
    return json({ note: after ? presentNote(after) : null });
  }

  if (sub === "me" && request.method === "GET") {
    const user = await getAuthUser(request, env);
    if (!user) return error("Unauthorized", 401);
    const state = await env.DB.prepare(
      `SELECT
         EXISTS (SELECT 1 FROM note_likes WHERE note_id = ?1 AND user_id = ?2) AS liked,
         EXISTS (SELECT 1 FROM note_bookmarks WHERE note_id = ?1 AND user_id = ?2) AS bookmarked,
         EXISTS (SELECT 1 FROM user_follows f JOIN notes n ON n.author_id = f.followee_id WHERE n.id = ?1 AND f.follower_id = ?2) AS following,
         EXISTS (SELECT 1 FROM note_reports WHERE note_id = ?1 AND reporter_id = ?2) AS reported,
         EXISTS (SELECT 1 FROM notes WHERE id = ?1 AND author_id = ?2) AS mine`
    ).bind(id, user.uid).first<Record<string, number>>();
    return json(
      {
        liked: state?.liked === 1,
        bookmarked: state?.bookmarked === 1,
        following: state?.following === 1,
        reported: state?.reported === 1,
        mine: state?.mine === 1,
      },
      200,
      PRIVATE
    );
  }

  if ((sub === "like" || sub === "bookmark") && (request.method === "PUT" || request.method === "DELETE")) {
    const uid = await requireUser(ctx, "note_action");
    if (uid instanceof Response) return uid;
    const note = await env.DB.prepare("SELECT status FROM notes WHERE id = ?").bind(id).first<{ status: string }>();
    if (!note || note.status !== "published") return error("Note not found", 404);
    if (sub === "bookmark") {
      await env.DB.prepare(
        request.method === "PUT"
          ? "INSERT OR IGNORE INTO note_bookmarks (user_id, note_id) VALUES (?, ?)"
          : "DELETE FROM note_bookmarks WHERE user_id = ? AND note_id = ?"
      ).bind(uid, id).run();
      return json({ bookmarked: request.method === "PUT" });
    }
    await env.DB.batch([
      env.DB.prepare(
        request.method === "PUT"
          ? "INSERT OR IGNORE INTO note_likes (note_id, user_id) VALUES (?, ?)"
          : "DELETE FROM note_likes WHERE note_id = ? AND user_id = ?"
      ).bind(id, uid),
      env.DB.prepare("UPDATE notes SET like_count = (SELECT COUNT(*) FROM note_likes WHERE note_id = ?1) WHERE id = ?1").bind(id),
    ]);
    const after = await env.DB.prepare("SELECT like_count FROM notes WHERE id = ?").bind(id).first<{ like_count: number }>();
    return json({ liked: request.method === "PUT", likeCount: after?.like_count ?? 0 });
  }

  if (sub === "report" && request.method === "POST") {
    const uid = await requireUser(ctx, "note_report");
    if (uid instanceof Response) return uid;
    const input = await readJsonBody(ctx);
    if (input instanceof Response) return input;
    const reason = input.reason;
    if (typeof reason !== "string" || !(REPORT_REASONS as readonly string[]).includes(reason)) return error("reason is invalid");
    const detail = typeof input.detail === "string" ? input.detail.trim().slice(0, 500) || null : null;
    const note = await readNote(ctx, id);
    if (!note || note.status === "removed") return error("Note not found", 404);
    if (note.author_id === uid) return error("cannot report your own note");
    const res = await env.DB.prepare(
      "INSERT OR IGNORE INTO note_reports (note_id, reporter_id, reason, detail) VALUES (?, ?, ?, ?)"
    ).bind(id, uid, reason, detail).run();
    if (!res.meta.changes) return json({ reported: true });
    await env.DB.prepare(
      `UPDATE notes SET report_count = (SELECT COUNT(*) FROM note_reports WHERE note_id = ?1),
                        status = CASE WHEN status = 'published' AND (SELECT COUNT(*) FROM note_reports WHERE note_id = ?1) >= ?2
                                      THEN 'hidden' ELSE status END
        WHERE id = ?1`
    ).bind(id, AUTO_HIDE_REPORTS).run();
    const after = await env.DB.prepare("SELECT status, report_count FROM notes WHERE id = ?").bind(id).first<{ status: string; report_count: number }>();
    const hiddenNow = note.status === "published" && after?.status === "hidden";
    if (hiddenNow) {
      purge(ctx, id);
      await purgeNoteImages(ctx, id);
    }
    await notifyMods(
      ctx,
      `ブログの通報 (${reason}${hiddenNow ? "・自動で伏せました" : ""}) ${after?.report_count ?? 1} 件目: 「${note.title}」 id=${id}${detail ? `\n> ${detail}` : ""}`
    );
    return json({ reported: true });
  }

  return null;
}

/** 付けた公演の札の要約 (古い順。札の無い公演は落とす)。 */
function showSummaries(showIds: string[], cards: Map<string, Card>) {
  return showIds.map((id) => showSummary(id, cards.get(`show:${id}`))).filter((s): s is NonNullable<typeof s> => s !== null);
}

/** 一覧の見出しに使う公演の札の要約 (セトリは含めない)。 */
function showSummary(id: string, card: Card | undefined) {
  if (!card) return null;
  return { id, title: card.title, eventName: card.eventName ?? null, day: card.day ?? null, date: card.date ?? null, venue: card.venue ?? null, color: card.color ?? null, themeKey: card.themeKey ?? null, path: card.path, songCount: sungCount(card) };
}

export type CoverTile = { kind: "song" | "idol" | "unit"; title: string; artworkUrl: string | null; themeKey: string | null };
export type Cover = { tiles: CoverTile[]; brand: string | null; themeKey: string | null };
const COVER_TILES = 6;

/**
 * ブログの絵 (サムネ)。差し込んだ曲のジャケ → アイドル・ユニットの判子 → 公演のセトリのジャケ の順に
 * 最大 6 枚。書き手は画像を用意しなくてよい (Pokenote のパーティの絵と同じ考え方)。
 */
export function buildCover(refs: { kind: string; id: string }[], showIds: string[], cards: Map<string, Card>): Cover {
  const tiles: CoverTile[] = [];
  const seen = new Set<string>();
  const push = (t: CoverTile, key: string) => {
    if (tiles.length >= COVER_TILES || seen.has(key)) return;
    seen.add(key);
    tiles.push(t);
  };
  let brand: string | null = null;
  let themeKey: string | null = null;
  const note = (c: Card | undefined) => {
    if (c && !brand && c.brand) brand = c.brand;
    if (c && !themeKey && c.themeKey && c.themeKey !== "neutral") themeKey = c.themeKey;
  };
  const attached = showIds.map((id) => cards.get(`show:${id}`));
  for (const c of attached) note(c);
  for (const r of refs) {
    const c = cards.get(`${r.kind}:${r.id}`);
    if (!c) continue;
    note(c);
    if (r.kind === "song") push({ kind: "song", title: c.title, artworkUrl: c.artworkUrl ?? null, themeKey: c.themeKey ?? null }, `song:${c.id}`);
  }
  for (const r of refs) {
    const c = cards.get(`${r.kind}:${r.id}`);
    if (c && (r.kind === "idol" || r.kind === "unit")) push({ kind: r.kind, title: c.title, artworkUrl: null, themeKey: c.themeKey ?? null }, `${r.kind}:${c.id}`);
  }
  const shows = [...attached, ...refs.filter((r) => r.kind === "show" && !showIds.includes(r.id)).map((r) => cards.get(`show:${r.id}`))];
  for (const sc of shows) {
    for (const row of sc?.setlist ?? []) {
      if (row.no !== null && row.artworkUrl) push({ kind: "song", title: row.title, artworkUrl: row.artworkUrl, themeKey: row.themeKey ?? null }, `song:${row.songId}`);
    }
  }
  return { tiles, brand, themeKey };
}

/** 札をまとめて引けるだけ引いて、各ブログの絵を作る。 */
async function covers(ctx: RouteContext, notes: { id: string; showIds: string[] }[]): Promise<{ covers: Map<string, Cover>; cards: Map<string, Card> }> {
  const refsBy = new Map<string, { kind: string; id: string }[]>();
  if (notes.length) {
    const { results } = await ctx.env.DB.prepare(
      `SELECT from_id AS note_id, ref_kind, ref_id FROM page_refs WHERE from_kind = 'note' AND from_id IN (${notes.map(() => "?").join(",")})`
    ).bind(...notes.map((n) => n.id)).all<{ note_id: string; ref_kind: string; ref_id: string }>();
    for (const r of results ?? []) {
      const list = refsBy.get(r.note_id) ?? [];
      list.push({ kind: r.ref_kind, id: r.ref_id });
      refsBy.set(r.note_id, list);
    }
  }
  const want = notes.flatMap((n) => [...(refsBy.get(n.id) ?? []), ...n.showIds.map((id) => ({ kind: "show", id }))]);
  const cards = await loadCards(ctx.env.MASTER_DB, want);
  return { covers: new Map(notes.map((n) => [n.id, buildCover(refsBy.get(n.id) ?? [], n.showIds, cards)])), cards };
}

/** `?with=show` のとき、一覧の各ブログに公演の札の要約と絵を足す。 */
async function withShows<T extends { notes: ReturnType<typeof presentListItem>[] }>(ctx: RouteContext, body: T) {
  if (ctx.url.searchParams.get("with") !== "show") return body;
  const { covers: cv, cards } = await covers(ctx, body.notes);
  return {
    ...body,
    notes: body.notes.map((n) => {
      const shows = showSummaries(n.showIds, cards);
      return { ...n, show: shows[0] ?? null, shows, cover: cv.get(n.id) ?? null };
    }),
  };
}

async function handleWriter(ctx: RouteContext, publicId: string, follow: boolean): Promise<Response | null> {
  const { request, env, json, error } = ctx;
  const target = await env.DB.prepare(`SELECT id, display_name, handle, ${AVATAR_COLUMNS} FROM users WHERE public_id = ?`)
    .bind(publicId)
    .first<{ id: string; display_name: string; handle: string | null } & AvatarCols>();
  if (!target) return error("Writer not found", 404);
  if (!follow && request.method === "GET") {
    const [notes, counts] = await Promise.all([
      env.DB.prepare(
        `SELECT ${LIST_COLUMNS} ${FROM} WHERE n.author_id = ? AND n.status = 'published' ORDER BY n.published_at DESC LIMIT 100`
      ).bind(target.id).all<NoteRow>(),
      env.DB.prepare(
        `SELECT (SELECT COUNT(*) FROM user_follows WHERE followee_id = ?1) AS followers,
                (SELECT COUNT(*) FROM notes WHERE author_id = ?1 AND status = 'published') AS notes`
      ).bind(target.id).first<{ followers: number; notes: number }>(),
    ]);
    return json(
      {
        writer: { publicId, handle: target.handle, name: target.display_name, avatarUrl: avatarUrl(target), followerCount: counts?.followers ?? 0, noteCount: counts?.notes ?? 0 },
        ...(await withShows(ctx, { notes: (notes.results ?? []).map(presentListItem) })),
      },
      200,
      PUBLIC_CACHE
    );
  }
  if (follow && (request.method === "PUT" || request.method === "DELETE")) {
    const uid = await requireUser(ctx, "note_action");
    if (uid instanceof Response) return uid;
    if (uid === target.id) return error("cannot follow yourself");
    await env.DB.prepare(
      request.method === "PUT"
        ? "INSERT OR IGNORE INTO user_follows (follower_id, followee_id) VALUES (?, ?)"
        : "DELETE FROM user_follows WHERE follower_id = ? AND followee_id = ?"
    ).bind(uid, target.id).run();
    return json({ following: request.method === "PUT" });
  }
  return null;
}

export const noteDraftsRoutes: readonly Route[] = [
  { method: "GET", path: "/me/note-drafts", handler: guarded(authUser)(getMyNoteDrafts), doc: notesDocs.drafts },
  { method: "ALL", path: "/me/note-drafts", handler: (ctx, p) => noteDraft(ctx, p), docs: { POST: notesDocs.createDraft } },
  { method: "ALL", path: "/me/note-drafts/:id{[a-z0-9]{1,20}}", handler: (ctx, p) => noteDraft(ctx, p), docs: { GET: notesDocs.draft, PUT: notesDocs.updateDraft, DELETE: notesDocs.removeDraft } },
];

async function getMyNoteDrafts(ctx: RouteContext, { user }: { user: AuthUser }): Promise<Response | null> {
  const { env, json } = ctx;
  const { results } = await env.DB.prepare(
    `SELECT id, note_id, kind, title, substr(body_md, 1, 200) AS head, show_id, show_ids, updated_at
       FROM note_drafts WHERE author_id = ? ORDER BY updated_at DESC LIMIT ?`
  ).bind(user.uid, MAX_DRAFTS).all<{
    id: string; note_id: string | null; kind: string; title: string; head: string; show_id: string | null; show_ids: string | null; updated_at: string;
  }>();
  return json(
    {
      drafts: (results ?? []).map((r) => ({
        id: r.id, noteId: r.note_id, kind: r.kind, title: r.title, head: r.head, showId: r.show_id,
        showIds: readShowIds(r.show_ids, r.show_id), updatedAt: r.updated_at,
      })),
    },
    200,
    PRIVATE
  );
}

// 下書きを 1 つ (id なしの POST は新規)。method ごとの分岐は中で見る。
async function noteDraft(ctx: RouteContext, p: RawParams): Promise<Response | null> {
  const { request, env, json, error } = ctx;
  const id = p.id;
  if (id && request.method === "GET") {
    const user = await getAuthUser(request, env);
    if (!user) return error("Unauthorized", 401);
    const d = await env.DB.prepare(
      "SELECT id, note_id, kind, title, body_md, show_id, show_ids, updated_at FROM note_drafts WHERE id = ? AND author_id = ?"
    ).bind(id, user.uid).first<{
      id: string; note_id: string | null; kind: string; title: string; body_md: string; show_id: string | null; show_ids: string | null; updated_at: string;
    }>();
    if (!d) return error("Draft not found", 404);
    return json(
      { draft: { id: d.id, noteId: d.note_id, kind: d.kind, title: d.title, markdown: d.body_md, showId: d.show_id,
          showIds: readShowIds(d.show_ids, d.show_id), updatedAt: d.updated_at } },
      200,
      PRIVATE
    );
  }
  if (id && request.method === "DELETE") {
    const user = await getAuthUser(request, env);
    if (!user) return error("Unauthorized", 401);
    await env.DB.prepare("DELETE FROM note_drafts WHERE id = ? AND author_id = ?").bind(id, user.uid).run();
    return json({ deleted: true });
  }
  if ((!id && request.method === "POST") || (id && request.method === "PUT")) {
    const uid = await requireUser(ctx, "note_draft");
    if (uid instanceof Response) return uid;
    const input = await readJsonBody(ctx);
    if (input instanceof Response) return input;
    // 下書きは書きかけなので本文の形は確かめない (公開のときに確かめる)。大きさと種類だけ。
    if (!isKind(input.kind)) return error("kind is invalid");
    const title = typeof input.title === "string" ? input.title.slice(0, 200) : "";
    const markdown = typeof input.markdown === "string" ? input.markdown : "";
    if (new TextEncoder().encode(markdown).length > MAX_BODY_BYTES) return error("body is too long");
    // 下書きは書きかけなので、読めない公演は黙って落とす。
    const parsed = parseShowIds(input);
    const [showId, showIdsJson] = showColumns(Array.isArray(parsed) ? parsed : []);
    const noteId = typeof input.noteId === "string" && /^[a-z0-9]{1,20}$/.test(input.noteId) ? input.noteId : null;
    if (noteId) {
      const owns = await env.DB.prepare("SELECT 1 FROM notes WHERE id = ? AND author_id = ?").bind(noteId, uid).first();
      if (!owns) return error("Forbidden", 403);
    }
    if (id) {
      // baseUpdatedAt: 書く画面が開いた (最後に保存した) ときの updatedAt。アプリと Web で同じ下書きを開いていて、
      // もう一方が先に書き換えていたら上書きせずに 409 (conflict) を返す。書く画面はそのとき別の下書きに残す。
      // 送らない古いアプリはこれまでどおり上書きする。
      const base = typeof input.baseUpdatedAt === "string" && input.baseUpdatedAt.length <= 32 ? input.baseUpdatedAt : null;
      const row = await env.DB.prepare(
        // 時刻はミリ秒まで (同じ秒に 2 つの端末から続けて保存しても、base の突き合わせで見分けられるように)。
        `UPDATE note_drafts SET kind = ?, title = ?, body_md = ?, show_id = ?, show_ids = ?, note_id = ?, updated_at = strftime('%Y-%m-%d %H:%M:%f', 'now')
          WHERE id = ? AND author_id = ? ${base ? "AND updated_at = ?" : ""} RETURNING updated_at`
      ).bind(input.kind, title, markdown, showId, showIdsJson, noteId, id, uid, ...(base ? [base] : [])).first<{ updated_at: string }>();
      if (row) return json({ id, updatedAt: row.updated_at });
      if (base) {
        const exists = await env.DB.prepare("SELECT 1 FROM note_drafts WHERE id = ? AND author_id = ?").bind(id, uid).first();
        if (exists) return json({ error: "draft was changed on another device", conflict: true }, 409);
      }
      return error("Draft not found", 404);
    }
    const count = await env.DB.prepare("SELECT COUNT(*) AS n FROM note_drafts WHERE author_id = ?").bind(uid).first<{ n: number }>();
    if ((count?.n ?? 0) >= MAX_DRAFTS) return error(`you can keep ${MAX_DRAFTS} drafts`, 409);
    const newDraft = newId();
    const created = await env.DB.prepare(
      "INSERT INTO note_drafts (id, author_id, note_id, kind, title, body_md, show_id, show_ids, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, strftime('%Y-%m-%d %H:%M:%f', 'now')) RETURNING updated_at"
    ).bind(newDraft, uid, noteId, input.kind, title, markdown, showId, showIdsJson).first<{ updated_at: string }>();
    return json({ id: newDraft, updatedAt: created?.updated_at ?? null }, 201);
  }
  return null;
}

/** PUT /admin/notes/:id { status: "published" | "hidden" | "removed" } — 伏せる・戻す・消す。 */
async function moderate(ctx: RouteContext, id: string): Promise<Response> {
  const user = await getAuthUser(ctx.request, ctx.env);
  if (!user) return ctx.error("Unauthorized", 401);
  if (!(await checkIsAdmin(ctx.env, user.uid))) return ctx.error("Forbidden", 403);
  const input = await readJsonBody(ctx);
  if (input instanceof Response) return input;
  const status = input.status;
  if (status !== "published" && status !== "hidden" && status !== "removed") return ctx.error("status is invalid");
  const row = await readNote(ctx, id);
  if (!row) return ctx.error("Note not found", 404);
  const stmts = [ctx.env.DB.prepare("UPDATE notes SET status = ?, updated_at = datetime('now') WHERE id = ?").bind(status, id)];
  if (status === "published") {
    const checked = checkNoteMarkdown(row.body_md);
    if (checked.ok) {
      const refs = checked.embeds.filter((e) => e.kind !== "web").map((e) => ({ kind: embedCardKind(e.kind), id: e.id }));
      stmts.push(...refStatements(ctx.env.DB, id, withShowRefs(refs, readShowIds(row.show_ids, row.show_id))));
    }
  } else {
    stmts.push(ctx.env.DB.prepare("DELETE FROM page_refs WHERE from_kind = 'note' AND from_id = ?").bind(id));
  }
  await ctx.env.DB.batch(stmts);
  if (status !== "published") await purgeNoteImages(ctx, id);
  if (status === "removed") await deleteNoteImages(ctx.env.DB, ctx.env.NOTE_IMAGES, id);
  purge(ctx, id);
  return ctx.json({ id, status });
}
