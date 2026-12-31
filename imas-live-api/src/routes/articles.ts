// routes/articles.ts — 記事 (用語辞典)。タグ・曲・アイドル・ユニット・イベントごとに 1 本の読み物。
//
// Wiki と同じく自治に任せる: 登録ユーザーなら誰でも書き換え・前の版に戻せる。運営が手を出すのは
// 権利侵害の版を伏せること (hidden) と、荒らしアカウントの BAN (users.is_banned) だけ。
// 最初の記事だけ AI が書いた版を運営が入れる (edited_by = 'ai:initial'・is_ai = 1)。今の版が
// その版のままのあいだ、記事に is_initial_ai が立ち、アプリは「編集してね」の案内を出す。
//
//   GET  /articles?type=<種類>[&after=<id>&limit=]     記事のある対象の一覧 (頭の文つき・公開キャッシュ)
//   GET  /articles/:type/:id                           今の版 (公開キャッシュ)。無ければ { article: null }
//   GET  /articles/:type/:id/history[?before=&limit=]  版の一覧 (新しい順。本文は含まない)
//   GET  /articles/:type/:id/revisions/:rev            ある版の本文 (違いを見る用。伏せた版は 410)
//   PUT  /articles/:type/:id                           書き換える (要ログイン・article 枠)
//   POST /articles/:type/:id/revert                    前の版に戻す (要ログイン・article 枠)
//   GET  /articles/wanted?type=term                    リンクはあるのに記事がまだ無いもの (リンクの多い順)
//   GET  /articles/:type/:id/links                     つながっている記事 (ここへのリンク・同じ先へのリンク)
//   GET/PUT/DELETE /articles/:type/:id/draft          自分の下書き (要ログイン。公開するまで本人だけ)
//   GET  /me/article-drafts                            自分の下書きの一覧
//   PUT  /admin/article-revisions/:rev                 版を伏せる / 戻す { hidden } (モデレーター)
//   POST /admin/articles/seed                          AI の最初の記事を入れる (モデレーター。記事の無い対象だけ)
//
// 書き込みは「前に読んだ版 (baseRevisionId) が今の版のときだけ積む」。同時に 2 人が直したとき、
// 後の人の保存は 409 になり、今の版を読み直してもらう (黙って前の人の編集を消さない)。
// 本文は絞った Markdown (小見出し・段落・箇条書き・アプリ内リンクだけ。画像と外のリンクは持たない。
// 荒らしと転載の入口になるため)。読み方は Rust の imas-article が唯一の実体で、ここは wasm で
// 確かめて決まった形にそろえるだけ (article_markdown.ts)。表示はアプリ (imas-core) と Web が同じ crate で読む。

import { articlesDocs } from "./articles_doc";
import { getAuthUser, type AuthUser } from "../auth";
import { checkRateLimit } from "../rate_limit";
import { checkIsAdmin, upsertUser } from "../users";
import { checkArticleMarkdown } from "../article_markdown";
import { parsePositiveInt, validateOpaqueKey } from "../validation";
import { guarded, type RawParams, type Route } from "../routing";
import type { RouteContext } from "./context";
import { authUser } from "./steps";
import { decodePathParam, readJsonBody, requireActiveUser, type JsonFields } from "./guards";

/** 記事を持てる対象の種類。曲・アイドル・ユニットのタグは語彙の表が別なので種類も分ける。 */
/** term はタグになっていない言葉のページ (id は imas-article の term_id でそろえた言葉そのもの)。 */
export const ARTICLE_TARGET_TYPES = ["song_tag", "idol_tag", "unit_tag", "song", "idol", "unit", "event", "term"] as const;
export type ArticleTargetType = (typeof ARTICLE_TARGET_TYPES)[number];

/** タグの種類 → 語彙の表 (対象が実在し、消されていないことを確かめる)。他の種類はマスタが D1 に無い。 */
const TAG_MASTER: Partial<Record<ArticleTargetType, string>> = {
  song_tag: "tags",
  idol_tag: "idol_tag_master",
  unit_tag: "unit_tag_master",
};

export const MAX_SUMMARY_CHARS = 100;
/** 送られてくる本文の大きさの上限 (確かめる前の空打ちを抑える。文字数の上限は imas-article)。 */
const MAX_SOURCE_BYTES = 200_000;
/** 最初の記事 (AI) の版の書き手。users の行は無い。 */
export const AI_EDITOR = "ai:initial";
const PUBLIC_CACHE = { "Cache-Control": "public, max-age=300" };
const HISTORY_CACHE = { "Cache-Control": "public, max-age=60" };
const PRIVATE = { "Cache-Control": "private, no-store" };
/** 1 人が持てる下書きの数。 */
export const MAX_DRAFTS = 100;

const chars = (s: string) => [...s].length;
const hasControl = (s: string) => /[\u0000-\u001f\u007f]/.test(s);

type CheckedBody = { markdown: string; preview: string | null; charCount: number; links: { kind: string; id: string }[] };

/** 本文 (Markdown の文字列) を確かめて、保存する決まった形にする。断るなら理由の文。 */
function checkBody(raw: unknown): CheckedBody | string {
  if (typeof raw !== "string") return "markdown must be a string";
  if (new TextEncoder().encode(raw).length > MAX_SOURCE_BYTES) return "body is too long";
  const checked = checkArticleMarkdown(raw);
  if (!checked.ok) return checked.line > 0 ? `${checked.error} (line ${checked.line})` : checked.error;
  return checked;
}

function parseSummary(raw: unknown): string | null | Error {
  if (raw === undefined || raw === null) return null;
  if (typeof raw !== "string") return new Error("summary must be a string");
  const s = raw.trim();
  if (chars(s) > MAX_SUMMARY_CHARS) return new Error(`summary must be ${MAX_SUMMARY_CHARS} characters or less`);
  if (hasControl(s)) return new Error("summary must be one line");
  return s || null;
}

function isTargetType(v: string): v is ArticleTargetType {
  return (ARTICLE_TARGET_TYPES as readonly string[]).includes(v);
}

/** 対象が書けるものか。タグは語彙の表にあって消されていないこと。他はマスタが D1 に無いので形だけ。 */
async function checkTarget(ctx: RouteContext, type: ArticleTargetType, id: string): Promise<Response | null> {
  const invalid = validateOpaqueKey(id, "target id");
  if (invalid) return ctx.error(invalid);
  if (type === "term") {
    // 言葉はそろえた形のときだけ (「UO 曲」と「UO  曲」が別のページに割れないように)。
    // 読み方は imas-article にだけあるので、`[[言葉]]` を読ませて返ってきた id と比べる。
    const checked = checkArticleMarkdown(`[[${id}]]`);
    const ok = checked.ok && checked.links.length === 1 && checked.links[0].kind === "term" && checked.links[0].id === id;
    return ok ? null : ctx.error("term is invalid");
  }
  const table = TAG_MASTER[type];
  if (!table) return null;
  const tag = await ctx.env.DB.prepare(`SELECT 1 FROM ${table} WHERE id = ? AND status != 'removed'`).bind(id).first();
  return tag ? null : ctx.error("Target not found", 404);
}

type ArticleRow = {
  target_type: string;
  target_id: string;
  current_revision_id: number | null;
  preview: string | null;
  is_initial_ai: number;
  revision_count: number;
  editor_count: number;
  updated_at: string;
};

type CurrentRow = ArticleRow & { body_md: string; char_count: number };

async function readCurrent(ctx: RouteContext, type: string, id: string): Promise<CurrentRow | null> {
  return ctx.env.DB.prepare(
    `SELECT a.*, r.body_md, r.char_count FROM articles a
       JOIN article_revisions r ON r.id = a.current_revision_id
      WHERE a.target_type = ? AND a.target_id = ?`
  ).bind(type, id).first<CurrentRow>();
}

function presentArticle(row: CurrentRow) {
  return {
    targetType: row.target_type,
    targetId: row.target_id,
    revisionId: row.current_revision_id,
    markdown: row.body_md,
    preview: row.preview,
    isInitialAi: row.is_initial_ai === 1,
    revisionCount: row.revision_count,
    editorCount: row.editor_count,
    updatedAt: row.updated_at,
  };
}

/**
 * articles の 1 行を版の表から作り直す文。今の版 = 伏せていない最新の版。
 * 書き込み・戻し・伏せるのどれの後もこれ 1 つで辻褄が合う (行を足し引きして数えない)。
 */
function recomputeArticle(db: D1Database, type: string, id: string): D1PreparedStatement {
  const cur = `FROM article_revisions WHERE target_type = ?1 AND target_id = ?2 AND hidden = 0`;
  return db.prepare(
    `INSERT INTO articles (target_type, target_id, current_revision_id, preview, is_initial_ai,
                           revision_count, editor_count, updated_at)
     SELECT ?1, ?2,
            (SELECT id ${cur} ORDER BY id DESC LIMIT 1),
            (SELECT preview ${cur} ORDER BY id DESC LIMIT 1),
            COALESCE((SELECT is_ai ${cur} ORDER BY id DESC LIMIT 1), 0),
            (SELECT COUNT(*) ${cur}),
            (SELECT COUNT(DISTINCT edited_by) ${cur}),
            datetime('now')
     ON CONFLICT (target_type, target_id) DO UPDATE SET
       current_revision_id = excluded.current_revision_id,
       preview = excluded.preview,
       is_initial_ai = excluded.is_initial_ai,
       revision_count = excluded.revision_count,
       editor_count = excluded.editor_count,
       updated_at = excluded.updated_at`
  ).bind(type, id);
}

/** 記事・版の一覧・対象の一覧のエッジキャッシュを捨てる (この PoP の分だけ。他は max-age で切れる)。 */
function purge(ctx: RouteContext, type: string, id: string) {
  const base = `/articles/${encodeURIComponent(type)}/${encodeURIComponent(id)}`;
  for (const p of [base, `${base}/history`, `${base}/links`, `/articles?type=${encodeURIComponent(type)}`]) {
    const url = new URL(p, ctx.url);
    ctx.waitUntil?.(caches.default.delete(new Request(url.toString(), { method: "GET" })));
  }
}

type WriteInput = {
  type: ArticleTargetType;
  id: string;
  body: CheckedBody;
  summary: string | null;
  editor: string;
  isAi: boolean;
  revertedFrom: number | null;
  /** 前に読んだ今の版。null は「記事がまだ無い」と読んだ。 */
  baseRevisionId: number | null;
};

/**
 * つながり (page_refs) のこの記事の行を、今の版の本文のリンクで差し替える。ノートと同じ表で、
 * from_kind は記事の種類 (song_tag 等)、from_id は対象の id。今の版が無ければ行を消すだけ。
 * 版を積んだ後と、伏せた・戻した後に呼ぶ (今の版が変わるのはこの 2 つだけ)。
 */
async function syncRefs(ctx: RouteContext, type: string, id: string): Promise<void> {
  const db = ctx.env.DB;
  const current = await readCurrent(ctx, type, id);
  const checked = current ? checkArticleMarkdown(current.body_md) : null;
  const links = checked?.ok ? checked.links : [];
  await db.batch([
    db.prepare("DELETE FROM page_refs WHERE from_kind = ? AND from_id = ?").bind(type, id),
    ...links.map((l) =>
      db.prepare("INSERT OR IGNORE INTO page_refs (from_kind, from_id, ref_kind, ref_id) VALUES (?, ?, ?, ?)")
        .bind(type, id, l.kind, l.id)
    ),
  ]);
}

/** 公開 (または変わらなかった保存・戻し) のあと、その人のこの対象の下書きを消す。 */
async function dropDraft(ctx: RouteContext, uid: string, type: string, id: string): Promise<void> {
  await ctx.env.DB.prepare("DELETE FROM article_drafts WHERE user_id = ? AND target_type = ? AND target_id = ?")
    .bind(uid, type, id)
    .run();
}

/**
 * 版を 1 つ積む。今の版が baseRevisionId のときだけ積み、違えば conflict。
 * 本文が今の版と同じなら何も積まない (unchanged)。
 */
async function writeRevision(ctx: RouteContext, input: WriteInput): Promise<"written" | "unchanged" | "conflict"> {
  const db = ctx.env.DB;
  const current = await readCurrent(ctx, input.type, input.id);
  const currentId = current?.current_revision_id ?? null;
  if (currentId !== input.baseRevisionId) return "conflict";
  if (current && current.body_md === input.body.markdown) return "unchanged";
  const charCount = input.body.charCount;
  const [inserted] = await db.batch([
    db.prepare(
      `INSERT INTO article_revisions (target_type, target_id, body_md, preview, summary, edited_by, is_ai,
                                      char_count, char_delta, reverted_from)
       SELECT ?, ?, ?, ?, ?, ?, ?, ?, ?, ?
        WHERE (SELECT current_revision_id FROM articles WHERE target_type = ? AND target_id = ?) IS ?`
    ).bind(
      input.type, input.id, input.body.markdown, input.body.preview, input.summary, input.editor, input.isAi ? 1 : 0,
      charCount, charCount - (current?.char_count ?? 0), input.revertedFrom,
      input.type, input.id, input.baseRevisionId
    ),
    recomputeArticle(db, input.type, input.id),
  ]);
  if (!inserted.meta.changes) return "conflict";
  await syncRefs(ctx, input.type, input.id);
  purge(ctx, input.type, input.id);
  return "written";
}

function parseBase(raw: unknown): number | null | Error {
  if (raw === undefined || raw === null) return null;
  if (typeof raw === "number" && Number.isInteger(raw) && raw > 0) return raw;
  return new Error("baseRevisionId must be a positive integer or null");
}

/** 書き込みの入口 (ログイン・BAN・日次枠)。通すなら uid。 */
async function requireWriter(ctx: RouteContext): Promise<string | Response> {
  const user = await getAuthUser(ctx.request, ctx.env);
  if (!user) return ctx.error("Unauthorized", 401);
  const [inactive, rl] = await Promise.all([
    requireActiveUser(ctx, user),
    checkRateLimit(ctx.env.DB, user.uid, "article"),
  ]);
  if (inactive) return inactive;
  if (!rl.allowed) return ctx.rateLimitResponse(rl.used, rl.limit, rl.reset_at);
  await upsertUser(ctx.env, user.uid);
  return user.uid;
}

async function conflictResponse(ctx: RouteContext, type: string, id: string): Promise<Response> {
  const current = await readCurrent(ctx, type, id);
  return ctx.json({ error: "conflict", article: current ? presentArticle(current) : null }, 409);
}

async function saved(ctx: RouteContext, type: string, id: string, status: number): Promise<Response> {
  const current = await readCurrent(ctx, type, id);
  return ctx.json({ article: current ? presentArticle(current) : null }, status);
}

export const articlesRoutes: readonly Route[] = [
  { method: "GET", path: "/articles", handler: (ctx) => getArticles(ctx), doc: articlesDocs.list },
  { method: "GET", path: "/articles/wanted", handler: (ctx) => getWantedArticles(ctx), doc: articlesDocs.wanted },
  { method: "PUT", path: "/admin/article-revisions/:rev{[0-9]+}", handler: (ctx, p) => putRevisionHidden(ctx, p), doc: articlesDocs.hideRevision },
  { method: "POST", path: "/admin/articles/seed", handler: (ctx) => postSeed(ctx), doc: articlesDocs.seed },
  { method: "GET", path: "/me/article-drafts", handler: guarded(authUser)(getMyArticleDrafts), doc: articlesDocs.drafts },
  { method: "ALL", path: "/articles/:type/:id", handler: (ctx, p) => articleTarget(ctx, p), docs: { GET: articlesDocs.get, PUT: articlesDocs.put } },
  { method: "ALL", path: "/articles/:type/:id/history", handler: (ctx, p) => articleTarget(ctx, { ...p, sub: "history" }), docs: { GET: articlesDocs.history } },
  { method: "ALL", path: "/articles/:type/:id/revert", handler: (ctx, p) => articleTarget(ctx, { ...p, sub: "revert" }), docs: { POST: articlesDocs.revert } },
  { method: "ALL", path: "/articles/:type/:id/draft", handler: (ctx, p) => articleTarget(ctx, { ...p, sub: "draft" }), docs: { GET: articlesDocs.getDraft, PUT: articlesDocs.putDraft, DELETE: articlesDocs.deleteDraft } },
  { method: "ALL", path: "/articles/:type/:id/links", handler: (ctx, p) => articleTarget(ctx, { ...p, sub: "links" }), docs: { GET: articlesDocs.links } },
  { method: "ALL", path: "/articles/:type/:id/revisions/:rev{[0-9]+}", handler: (ctx, p) => articleTarget(ctx, { ...p, sub: `revisions/${p.rev}` }), docs: { GET: articlesDocs.revision } },
];

async function getArticles(ctx: RouteContext): Promise<Response | null> {
  const { env, url, json, error } = ctx;
  const type = url.searchParams.get("type") ?? "";
  if (!isTargetType(type)) return error("type is invalid");
  const limit = parsePositiveInt(url.searchParams.get("limit"), 500, 1000);
  const after = url.searchParams.get("after");
  const { results } = await env.DB.prepare(
    `SELECT target_id, preview, is_initial_ai, revision_count, updated_at FROM articles
      WHERE target_type = ? AND current_revision_id IS NOT NULL ${after ? "AND target_id > ?" : ""}
      ORDER BY target_id LIMIT ?`
  ).bind(type, ...(after ? [after] : []), limit).all<ArticleRow>();
  const rows = results ?? [];
  return json(
    {
      articles: rows.map((r) => ({
        targetId: r.target_id,
        preview: r.preview,
        isInitialAi: r.is_initial_ai === 1,
        revisionCount: r.revision_count,
        updatedAt: r.updated_at,
      })),
      next: rows.length === limit ? rows[rows.length - 1].target_id : null,
    },
    200,
    PUBLIC_CACHE
  );
}

async function getWantedArticles(ctx: RouteContext): Promise<Response | null> {
  const { env, url, json, error } = ctx;
  const type = url.searchParams.get("type") ?? "term";
  if (!isTargetType(type)) return error("type is invalid");
  const limit = parsePositiveInt(url.searchParams.get("limit"), 50, 200);
  const { results } = await env.DB.prepare(
    `SELECT r.ref_id, COUNT(*) AS refs FROM page_refs r
      WHERE r.ref_kind = ?
        AND NOT EXISTS (SELECT 1 FROM articles a
                         WHERE a.target_type = r.ref_kind AND a.target_id = r.ref_id AND a.current_revision_id IS NOT NULL)
      GROUP BY r.ref_id ORDER BY refs DESC, r.ref_id LIMIT ?`
  ).bind(type, limit).all<{ ref_id: string; refs: number }>();
  return json({ wanted: (results ?? []).map((r) => ({ targetId: r.ref_id, refs: r.refs })) }, 200, PUBLIC_CACHE);
}

async function putRevisionHidden(ctx: RouteContext, p: RawParams): Promise<Response | null> {
  return hideRevision(ctx, Number(p.rev));
}

async function postSeed(ctx: RouteContext): Promise<Response | null> {
  return seed(ctx);
}

async function getMyArticleDrafts(ctx: RouteContext, { user }: { user: AuthUser }): Promise<Response | null> {
  const { env, json } = ctx;
  const { results } = await env.DB.prepare(
    `SELECT target_type, target_id, substr(markdown, 1, 200) AS head, base_revision_id, updated_at
       FROM article_drafts WHERE user_id = ? ORDER BY updated_at DESC LIMIT ?`
  ).bind(user.uid, MAX_DRAFTS).all<{
    target_type: string; target_id: string; head: string; base_revision_id: number | null; updated_at: string;
  }>();
  return json(
    {
      drafts: (results ?? []).map((r) => ({
        targetType: r.target_type,
        targetId: r.target_id,
        head: r.head,
        baseRevisionId: r.base_revision_id,
        updatedAt: r.updated_at,
      })),
    },
    200,
    PRIVATE
  );
}

// 記事 1 つとその下。method を見る前に type と id を確かめる (どの method でも 400)。
async function articleTarget(ctx: RouteContext, p: RawParams): Promise<Response | null> {
  const { request, env, url, json, error } = ctx;
  const type = p.type;
  if (!isTargetType(type)) return error("type is invalid");
  const id = decodePathParam(ctx, p.id, "target_id");
  if (id instanceof Response) return id;
  const sub = p.sub;

  if (!sub && request.method === "GET") {
    const current = await readCurrent(ctx, type, id);
    return json({ article: current ? presentArticle(current) : null }, 200, PUBLIC_CACHE);
  }

  if (sub === "history" && request.method === "GET") {
    const limit = parsePositiveInt(url.searchParams.get("limit"), 30, 100);
    const before = Number(url.searchParams.get("before"));
    const hasBefore = Number.isInteger(before) && before > 0;
    const { results } = await env.DB.prepare(
      `SELECT r.id, r.created_at, r.summary, r.is_ai, r.char_count, r.char_delta, r.reverted_from, r.hidden,
              u.display_name
         FROM article_revisions r LEFT JOIN users u ON u.id = r.edited_by
        WHERE r.target_type = ? AND r.target_id = ? ${hasBefore ? "AND r.id < ?" : ""}
        ORDER BY r.id DESC LIMIT ?`
    ).bind(type, id, ...(hasBefore ? [before] : []), limit).all<{
      id: number; created_at: string; summary: string | null; is_ai: number; char_count: number;
      char_delta: number; reverted_from: number | null; hidden: number; display_name: string | null;
    }>();
    const rows = results ?? [];
    return json(
      {
        revisions: rows.map((r) => ({
          id: r.id,
          createdAt: r.created_at,
          // 書き手は表示名だけ (uid は出さない)。AI の版は名前なしで isAi。伏せた版は要約も出さない。
          editorName: r.is_ai ? null : r.display_name,
          isAi: r.is_ai === 1,
          summary: r.hidden ? null : r.summary,
          charCount: r.char_count,
          charDelta: r.char_delta,
          revertedFrom: r.reverted_from,
          hidden: r.hidden === 1,
        })),
        next: rows.length === limit ? rows[rows.length - 1].id : null,
      },
      200,
      HISTORY_CACHE
    );
  }

  if (sub?.startsWith("revisions/") && request.method === "GET") {
    const rev = await env.DB.prepare(
      `SELECT id, body_md, hidden, created_at FROM article_revisions WHERE id = ? AND target_type = ? AND target_id = ?`
    ).bind(Number(p.rev), type, id).first<{ id: number; body_md: string; hidden: number; created_at: string }>();
    if (!rev) return error("Revision not found", 404);
    if (rev.hidden) return error("Revision has been hidden", 410);
    return json({ id: rev.id, markdown: rev.body_md, createdAt: rev.created_at }, 200, PUBLIC_CACHE);
  }

  if (!sub && request.method === "PUT") {
    const uid = await requireWriter(ctx);
    if (uid instanceof Response) return uid;
    const target = await checkTarget(ctx, type, id);
    if (target) return target;
    const input = await readJsonBody(ctx);
    if (input instanceof Response) return input;
    const body = checkBody(input.markdown);
    if (typeof body === "string") return error(body);
    const summary = parseSummary(input.summary);
    if (summary instanceof Error) return error(summary.message);
    const base = parseBase(input.baseRevisionId);
    if (base instanceof Error) return error(base.message);
    const result = await writeRevision(ctx, {
      type, id, body, summary, editor: uid, isAi: false, revertedFrom: null, baseRevisionId: base,
    });
    // 409 のときは下書きを残す (読み直した今の版と見比べて書き直すため)。
    if (result === "conflict") return conflictResponse(ctx, type, id);
    await dropDraft(ctx, uid, type, id);
    return saved(ctx, type, id, result === "written" ? 201 : 200);
  }

  if (sub === "draft") return handleDraft(ctx, type, id);
  if (sub === "links" && request.method === "GET") return links(ctx, type, id);

  if (sub === "revert" && request.method === "POST") {
    const uid = await requireWriter(ctx);
    if (uid instanceof Response) return uid;
    const input = await readJsonBody(ctx);
    if (input instanceof Response) return input;
    const revisionId = Number(input.revisionId);
    if (!Number.isInteger(revisionId) || revisionId <= 0) return error("revisionId is required");
    const base = parseBase(input.baseRevisionId);
    if (base instanceof Error) return error(base.message);
    const rev = await env.DB.prepare(
      `SELECT body_md, hidden FROM article_revisions WHERE id = ? AND target_type = ? AND target_id = ?`
    ).bind(revisionId, type, id).first<{ body_md: string; hidden: number }>();
    if (!rev) return error("Revision not found", 404);
    if (rev.hidden) return error("Revision has been hidden", 410);
    const body = checkBody(rev.body_md);
    if (typeof body === "string") return error(body);
    const result = await writeRevision(ctx, {
      type, id, body, summary: null, editor: uid, isAi: false,
      revertedFrom: revisionId, baseRevisionId: base,
    });
    if (result === "conflict") return conflictResponse(ctx, type, id);
    await dropDraft(ctx, uid, type, id);
    return saved(ctx, type, id, result === "written" ? 201 : 200);
  }

  return null;
}

async function requireAdmin(ctx: RouteContext): Promise<Response | null> {
  const user = await getAuthUser(ctx.request, ctx.env);
  if (!user) return ctx.error("Unauthorized", 401);
  return (await checkIsAdmin(ctx.env, user.uid)) ? null : ctx.error("Forbidden", 403);
}

/** PUT /admin/article-revisions/:rev { hidden } — 版を伏せる / 戻す。今の版は作り直す。 */
async function hideRevision(ctx: RouteContext, revId: number): Promise<Response> {
  const denied = await requireAdmin(ctx);
  if (denied) return denied;
  const input = await readJsonBody(ctx);
  if (input instanceof Response) return input;
  if (typeof input.hidden !== "boolean") return ctx.error("hidden must be a boolean");
  const db = ctx.env.DB;
  const rev = await db.prepare("SELECT target_type, target_id FROM article_revisions WHERE id = ?")
    .bind(revId)
    .first<{ target_type: string; target_id: string }>();
  if (!rev) return ctx.error("Revision not found", 404);
  await db.batch([
    db.prepare("UPDATE article_revisions SET hidden = ? WHERE id = ?").bind(input.hidden ? 1 : 0, revId),
    recomputeArticle(db, rev.target_type, rev.target_id),
  ]);
  await syncRefs(ctx, rev.target_type, rev.target_id);
  purge(ctx, rev.target_type, rev.target_id);
  return saved(ctx, rev.target_type, rev.target_id, 200);
}

/**
 * POST /admin/articles/seed { targetType, items: [{ targetId, markdown }] } — AI の最初の記事を入れる。
 * 版が 1 つも無い対象だけに入れる (人が書いた記事や、伏せた版のある記事は上書きしない)。
 * 返すのは入れた id と飛ばした id。
 */
async function seed(ctx: RouteContext): Promise<Response> {
  const denied = await requireAdmin(ctx);
  if (denied) return denied;
  const input = await readJsonBody(ctx);
  if (input instanceof Response) return input;
  const type = typeof input.targetType === "string" ? input.targetType : "";
  if (!isTargetType(type)) return ctx.error("targetType is invalid");
  const items = input.items;
  if (!Array.isArray(items) || items.length === 0 || items.length > 50) return ctx.error("items must be 1 to 50 entries");
  const inserted: string[] = [];
  const skipped: string[] = [];
  for (const item of items as JsonFields[]) {
    const id = typeof item?.targetId === "string" ? item.targetId : "";
    const target = await checkTarget(ctx, type, id);
    if (target) return target;
    const body = checkBody(item.markdown);
    if (typeof body === "string") return ctx.error(`${id}: ${body}`);
    const any = await ctx.env.DB.prepare(
      "SELECT 1 FROM article_revisions WHERE target_type = ? AND target_id = ? LIMIT 1"
    ).bind(type, id).first();
    if (any) {
      skipped.push(id);
      continue;
    }
    const result = await writeRevision(ctx, {
      type, id, body, summary: null, editor: AI_EDITOR, isAi: true,
      revertedFrom: null, baseRevisionId: null,
    });
    (result === "written" ? inserted : skipped).push(id);
  }
  return ctx.json({ inserted, skipped });
}

/**
 * GET/PUT/DELETE /articles/:type/:id/draft — 自分の下書き。
 * PUT { markdown, baseRevisionId } は途中の本文なので書き方を確かめない (大きさだけ)。
 * 1 人 MAX_DRAFTS まで (新しく作るときだけ数える)。
 */
async function handleDraft(ctx: RouteContext, type: ArticleTargetType, id: string): Promise<Response | null> {
  const { request, env, json, error } = ctx;
  const user = await getAuthUser(request, env);
  if (!user) return error("Unauthorized", 401);
  const key = [user.uid, type, id] as const;
  const where = "user_id = ? AND target_type = ? AND target_id = ?";

  if (request.method === "GET") {
    const row = await env.DB.prepare(
      `SELECT markdown, base_revision_id, updated_at FROM article_drafts WHERE ${where}`
    ).bind(...key).first<{ markdown: string; base_revision_id: number | null; updated_at: string }>();
    return json(
      { draft: row ? { markdown: row.markdown, baseRevisionId: row.base_revision_id, updatedAt: row.updated_at } : null },
      200,
      PRIVATE
    );
  }

  if (request.method === "DELETE") {
    await dropDraft(ctx, user.uid, type, id);
    return json({ ok: true }, 200, PRIVATE);
  }

  if (request.method !== "PUT") return null;
  const [inactive, rl] = await Promise.all([
    requireActiveUser(ctx, user),
    checkRateLimit(env.DB, user.uid, "article_draft"),
  ]);
  if (inactive) return inactive;
  if (!rl.allowed) return ctx.rateLimitResponse(rl.used, rl.limit, rl.reset_at);
  const target = await checkTarget(ctx, type, id);
  if (target) return target;
  const input = await readJsonBody(ctx);
  if (input instanceof Response) return input;
  if (typeof input.markdown !== "string") return error("markdown must be a string");
  if (new TextEncoder().encode(input.markdown).length > MAX_SOURCE_BYTES) return error("body is too long");
  const base = parseBase(input.baseRevisionId);
  if (base instanceof Error) return error(base.message);

  const exists = await env.DB.prepare(`SELECT 1 FROM article_drafts WHERE ${where}`).bind(...key).first();
  if (!exists) {
    const count = await env.DB.prepare("SELECT COUNT(*) AS n FROM article_drafts WHERE user_id = ?")
      .bind(user.uid)
      .first<{ n: number }>();
    if ((count?.n ?? 0) >= MAX_DRAFTS) return error(`drafts must be ${MAX_DRAFTS} or less`);
  }
  const saved = await env.DB.prepare(
    `INSERT INTO article_drafts (user_id, target_type, target_id, markdown, base_revision_id, updated_at)
     VALUES (?, ?, ?, ?, ?, datetime('now'))
     ON CONFLICT (user_id, target_type, target_id) DO UPDATE SET
       markdown = excluded.markdown, base_revision_id = excluded.base_revision_id, updated_at = excluded.updated_at
     RETURNING updated_at`
  ).bind(...key, input.markdown, base).first<{ updated_at: string }>();
  return json({ draft: { markdown: input.markdown, baseRevisionId: base, updatedAt: saved!.updated_at } }, 200, PRIVATE);
}

/** つながりの一覧に載せる数の上限 (それぞれ)。 */
const MAX_LINKED = 50;

/**
 * GET /articles/:type/:id/links — この対象とつながっている記事 (Scrapbox の考え方。階層は持たない)。
 *   linkedFrom: この対象へリンクしている記事
 *   related:    この記事がリンクしている先へ、同じくリンクしている記事 (2 ホップ。共有数の多い順)
 * ノートは /notes/refs/:kind/:id が同じ表 (page_refs) から返すので、ここには含めない。
 * 記事が無い対象 (まだ書かれていない言葉) でも linkedFrom は返る。
 */
async function links(ctx: RouteContext, type: string, id: string): Promise<Response> {
  const db = ctx.env.DB;
  const kinds = ARTICLE_TARGET_TYPES.map(() => "?").join(",");
  const [from, related] = await db.batch<{ from_kind: string; from_id: string; preview: string | null; shared?: number }>([
    db.prepare(
      `SELECT r.from_kind, r.from_id, a.preview FROM page_refs r
         JOIN articles a ON a.target_type = r.from_kind AND a.target_id = r.from_id AND a.current_revision_id IS NOT NULL
        WHERE r.ref_kind = ? AND r.ref_id = ? AND r.from_kind IN (${kinds})
        ORDER BY a.updated_at DESC LIMIT ?`
    ).bind(type, id, ...ARTICLE_TARGET_TYPES, MAX_LINKED),
    db.prepare(
      `SELECT o.from_kind, o.from_id, a.preview, COUNT(*) AS shared
         FROM page_refs mine
         JOIN page_refs o ON o.ref_kind = mine.ref_kind AND o.ref_id = mine.ref_id
         JOIN articles a ON a.target_type = o.from_kind AND a.target_id = o.from_id AND a.current_revision_id IS NOT NULL
        WHERE mine.from_kind = ? AND mine.from_id = ? AND o.from_kind IN (${kinds})
          AND NOT (o.from_kind = ? AND o.from_id = ?)
        GROUP BY o.from_kind, o.from_id
        ORDER BY shared DESC, a.updated_at DESC LIMIT ?`
    ).bind(type, id, ...ARTICLE_TARGET_TYPES, type, id, MAX_LINKED),
  ]);
  const present = (r: { from_kind: string; from_id: string; preview: string | null; shared?: number }) => ({
    targetType: r.from_kind,
    targetId: r.from_id,
    preview: r.preview,
    ...(r.shared !== undefined ? { shared: r.shared } : {}),
  });
  return ctx.json(
    { linkedFrom: (from.results ?? []).map(present), related: (related.results ?? []).map(present) },
    200,
    PUBLIC_CACHE
  );
}
