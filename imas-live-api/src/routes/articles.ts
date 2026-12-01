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
//   PUT  /admin/article-revisions/:rev                 版を伏せる / 戻す { hidden } (モデレーター)
//   POST /admin/articles/seed                          AI の最初の記事を入れる (モデレーター。記事の無い対象だけ)
//
// 書き込みは「前に読んだ版 (baseRevisionId) が今の版のときだけ積む」。同時に 2 人が直したとき、
// 後の人の保存は 409 になり、今の版を読み直してもらう (黙って前の人の編集を消さない)。
// 本文の形は validateArticleBody。段落・小見出し・内部リンクだけで、画像と外のリンクは持たない
// (荒らしと転載の入口になるため)。読み物への描き方は imas-core が持つ。

import { getAuthUser } from "../auth";
import { checkRateLimit } from "../rate_limit";
import { checkIsAdmin, upsertUser } from "../users";
import { parsePositiveInt, validateOpaqueKey } from "../validation";
import type { RouteContext } from "./context";
import { decodePathParam, readJsonBody, requireActiveUser, type JsonFields } from "./guards";

/** 記事を持てる対象の種類。曲・アイドル・ユニットのタグは語彙の表が別なので種類も分ける。 */
export const ARTICLE_TARGET_TYPES = ["song_tag", "idol_tag", "unit_tag", "song", "idol", "unit", "event"] as const;
export type ArticleTargetType = (typeof ARTICLE_TARGET_TYPES)[number];
/** 本文の中のリンク先の種類 (記事の対象に公演を足したもの)。 */
export const ARTICLE_LINK_TYPES = [...ARTICLE_TARGET_TYPES, "show"] as const;

/** タグの種類 → 語彙の表 (対象が実在し、消されていないことを確かめる)。他の種類はマスタが D1 に無い。 */
const TAG_MASTER: Partial<Record<ArticleTargetType, string>> = {
  song_tag: "tags",
  idol_tag: "idol_tag_master",
  unit_tag: "unit_tag_master",
};

export const MAX_BLOCKS = 300;
export const MAX_RUNS = 200;
export const MAX_TOTAL_CHARS = 20000;
export const MAX_HEADING_CHARS = 60;
export const MAX_SUMMARY_CHARS = 100;
const PREVIEW_CHARS = 80;
/** 最初の記事 (AI) の版の書き手。users の行は無い。 */
export const AI_EDITOR = "ai:initial";
const PUBLIC_CACHE = { "Cache-Control": "public, max-age=300" };
const HISTORY_CACHE = { "Cache-Control": "public, max-age=60" };

export type ArticleRun = { text: string; link?: { type: string; id: string } };
export type ArticleBlock = { type: "heading"; text: string } | { type: "paragraph"; runs: ArticleRun[] };
export type ArticleBody = { blocks: ArticleBlock[] };

const chars = (s: string) => [...s].length;
const hasControl = (s: string, allowNewline: boolean) =>
  (allowNewline ? /[\u0000-\u0009\u000b-\u001f\u007f]/ : /[\u0000-\u001f\u007f]/).test(s);

/**
 * 本文 `{ blocks: [...] }` を確かめて、余計な項目を落とした形で返す。
 *   heading   { type: "heading", text }            小見出し (改行なし・60 字まで)
 *   paragraph { type: "paragraph", runs: [...] }   段落。run は { text, link? }、link は { type, id }
 * 空の段落・空の run・知らない種類は 400。全体で 2 万字まで。
 */
export function validateArticleBody(raw: unknown): { ok: true; value: ArticleBody; text: string } | { ok: false; error: string } {
  if (typeof raw !== "object" || raw === null || Array.isArray(raw)) return { ok: false, error: "body must be an object" };
  const blocks = (raw as JsonFields).blocks;
  if (!Array.isArray(blocks) || blocks.length === 0) return { ok: false, error: "body.blocks must be a non-empty array" };
  if (blocks.length > MAX_BLOCKS) return { ok: false, error: `body.blocks must be ${MAX_BLOCKS} or less` };
  const out: ArticleBlock[] = [];
  const texts: string[] = [];
  for (const b of blocks) {
    if (typeof b !== "object" || b === null) return { ok: false, error: "block must be an object" };
    const block = b as JsonFields;
    if (block.type === "heading") {
      const text = typeof block.text === "string" ? block.text.trim() : "";
      if (!text) return { ok: false, error: "heading text is required" };
      if (chars(text) > MAX_HEADING_CHARS) return { ok: false, error: `heading must be ${MAX_HEADING_CHARS} characters or less` };
      if (hasControl(text, false)) return { ok: false, error: "heading must be one line" };
      out.push({ type: "heading", text });
      texts.push(text);
    } else if (block.type === "paragraph") {
      const runs = block.runs;
      if (!Array.isArray(runs) || runs.length === 0) return { ok: false, error: "paragraph.runs must be a non-empty array" };
      if (runs.length > MAX_RUNS) return { ok: false, error: `paragraph.runs must be ${MAX_RUNS} or less` };
      const outRuns: ArticleRun[] = [];
      for (const r of runs) {
        if (typeof r !== "object" || r === null) return { ok: false, error: "run must be an object" };
        const run = r as JsonFields;
        if (typeof run.text !== "string" || run.text.length === 0) return { ok: false, error: "run text is required" };
        if (hasControl(run.text, true)) return { ok: false, error: "run text has control characters" };
        const outRun: ArticleRun = { text: run.text };
        if (run.link !== undefined && run.link !== null) {
          const link = run.link as JsonFields;
          if (typeof link !== "object" || !(ARTICLE_LINK_TYPES as readonly unknown[]).includes(link.type)) {
            return { ok: false, error: "link type is invalid" };
          }
          const invalid = validateOpaqueKey(link.id, "link id");
          if (invalid) return { ok: false, error: invalid };
          outRun.link = { type: link.type as string, id: link.id as string };
        }
        outRuns.push(outRun);
      }
      if (!outRuns.some((r) => r.text.trim())) return { ok: false, error: "paragraph must have text" };
      out.push({ type: "paragraph", runs: outRuns });
      texts.push(outRuns.map((r) => r.text).join(""));
    } else {
      return { ok: false, error: "block type is invalid" };
    }
  }
  const text = texts.join("\n");
  if (chars(text) > MAX_TOTAL_CHARS) return { ok: false, error: `body must be ${MAX_TOTAL_CHARS} characters or less` };
  return { ok: true, value: { blocks: out }, text };
}

/** 一覧と記事の頭に出す文。最初の段落の頭 (改行は空白に)。 */
export function previewOf(body: ArticleBody): string | null {
  const first = body.blocks.find((b) => b.type === "paragraph");
  if (!first || first.type !== "paragraph") return null;
  const text = first.runs.map((r) => r.text).join("").replace(/\s+/g, " ").trim();
  const cs = [...text];
  return cs.length > PREVIEW_CHARS ? `${cs.slice(0, PREVIEW_CHARS).join("")}…` : text;
}

function parseSummary(raw: unknown): string | null | Error {
  if (raw === undefined || raw === null) return null;
  if (typeof raw !== "string") return new Error("summary must be a string");
  const s = raw.trim();
  if (chars(s) > MAX_SUMMARY_CHARS) return new Error(`summary must be ${MAX_SUMMARY_CHARS} characters or less`);
  if (hasControl(s, false)) return new Error("summary must be one line");
  return s || null;
}

function isTargetType(v: string): v is ArticleTargetType {
  return (ARTICLE_TARGET_TYPES as readonly string[]).includes(v);
}

/** 対象が書けるものか。タグは語彙の表にあって消されていないこと。他はマスタが D1 に無いので形だけ。 */
async function checkTarget(ctx: RouteContext, type: ArticleTargetType, id: string): Promise<Response | null> {
  const invalid = validateOpaqueKey(id, "target id");
  if (invalid) return ctx.error(invalid);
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

type CurrentRow = ArticleRow & { body_json: string; char_count: number };

async function readCurrent(ctx: RouteContext, type: string, id: string): Promise<CurrentRow | null> {
  return ctx.env.DB.prepare(
    `SELECT a.*, r.body_json, r.char_count FROM articles a
       JOIN article_revisions r ON r.id = a.current_revision_id
      WHERE a.target_type = ? AND a.target_id = ?`
  ).bind(type, id).first<CurrentRow>();
}

function presentArticle(row: CurrentRow) {
  let body: unknown = null;
  try {
    body = JSON.parse(row.body_json);
  } catch {
    body = null;
  }
  return {
    targetType: row.target_type,
    targetId: row.target_id,
    revisionId: row.current_revision_id,
    body,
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
  for (const p of [base, `${base}/history`, `/articles?type=${encodeURIComponent(type)}`]) {
    const url = new URL(p, ctx.url);
    ctx.waitUntil?.(caches.default.delete(new Request(url.toString(), { method: "GET" })));
  }
}

type WriteInput = {
  type: ArticleTargetType;
  id: string;
  body: ArticleBody;
  text: string;
  summary: string | null;
  editor: string;
  isAi: boolean;
  revertedFrom: number | null;
  /** 前に読んだ今の版。null は「記事がまだ無い」と読んだ。 */
  baseRevisionId: number | null;
};

/**
 * 版を 1 つ積む。今の版が baseRevisionId のときだけ積み、違えば conflict。
 * 本文が今の版と同じなら何も積まない (unchanged)。
 */
async function writeRevision(ctx: RouteContext, input: WriteInput): Promise<"written" | "unchanged" | "conflict"> {
  const db = ctx.env.DB;
  const current = await readCurrent(ctx, input.type, input.id);
  const currentId = current?.current_revision_id ?? null;
  if (currentId !== input.baseRevisionId) return "conflict";
  const bodyJson = JSON.stringify(input.body);
  if (current && current.body_json === bodyJson) return "unchanged";
  const charCount = chars(input.text);
  const [inserted] = await db.batch([
    db.prepare(
      `INSERT INTO article_revisions (target_type, target_id, body_json, preview, summary, edited_by, is_ai,
                                      char_count, char_delta, reverted_from)
       SELECT ?, ?, ?, ?, ?, ?, ?, ?, ?, ?
        WHERE (SELECT current_revision_id FROM articles WHERE target_type = ? AND target_id = ?) IS ?`
    ).bind(
      input.type, input.id, bodyJson, previewOf(input.body), input.summary, input.editor, input.isAi ? 1 : 0,
      charCount, charCount - (current?.char_count ?? 0), input.revertedFrom,
      input.type, input.id, input.baseRevisionId
    ),
    recomputeArticle(db, input.type, input.id),
  ]);
  if (!inserted.meta.changes) return "conflict";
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

export async function handleArticles(ctx: RouteContext): Promise<Response | null> {
  const { request, env, path, url, json, error } = ctx;

  if (path === "/articles" && request.method === "GET") {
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

  const hide = path.match(/^\/admin\/article-revisions\/(\d+)$/);
  if (hide && request.method === "PUT") return hideRevision(ctx, Number(hide[1]));
  if (path === "/admin/articles/seed" && request.method === "POST") return seed(ctx);

  const m = path.match(/^\/articles\/([^/]+)\/([^/]+)(?:\/(history|revert|revisions\/(\d+)))?$/);
  if (!m) return null;
  const type = m[1];
  if (!isTargetType(type)) return error("type is invalid");
  const id = decodePathParam(ctx, m[2], "target_id");
  if (id instanceof Response) return id;
  const sub = m[3];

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
      `SELECT id, body_json, hidden, created_at FROM article_revisions WHERE id = ? AND target_type = ? AND target_id = ?`
    ).bind(Number(m[4]), type, id).first<{ id: number; body_json: string; hidden: number; created_at: string }>();
    if (!rev) return error("Revision not found", 404);
    if (rev.hidden) return error("Revision has been hidden", 410);
    return json({ id: rev.id, body: JSON.parse(rev.body_json), createdAt: rev.created_at }, 200, PUBLIC_CACHE);
  }

  if (!sub && request.method === "PUT") {
    const uid = await requireWriter(ctx);
    if (uid instanceof Response) return uid;
    const target = await checkTarget(ctx, type, id);
    if (target) return target;
    const input = await readJsonBody(ctx);
    if (input instanceof Response) return input;
    const body = validateArticleBody(input.body);
    if (!body.ok) return error(body.error);
    const summary = parseSummary(input.summary);
    if (summary instanceof Error) return error(summary.message);
    const base = parseBase(input.baseRevisionId);
    if (base instanceof Error) return error(base.message);
    const result = await writeRevision(ctx, {
      type, id, body: body.value, text: body.text, summary, editor: uid, isAi: false, revertedFrom: null, baseRevisionId: base,
    });
    if (result === "conflict") return conflictResponse(ctx, type, id);
    return saved(ctx, type, id, result === "written" ? 201 : 200);
  }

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
      `SELECT body_json, hidden FROM article_revisions WHERE id = ? AND target_type = ? AND target_id = ?`
    ).bind(revisionId, type, id).first<{ body_json: string; hidden: number }>();
    if (!rev) return error("Revision not found", 404);
    if (rev.hidden) return error("Revision has been hidden", 410);
    const body = validateArticleBody(JSON.parse(rev.body_json));
    if (!body.ok) return error(body.error);
    const result = await writeRevision(ctx, {
      type, id, body: body.value, text: body.text, summary: null, editor: uid, isAi: false,
      revertedFrom: revisionId, baseRevisionId: base,
    });
    if (result === "conflict") return conflictResponse(ctx, type, id);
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
  purge(ctx, rev.target_type, rev.target_id);
  return saved(ctx, rev.target_type, rev.target_id, 200);
}

/**
 * POST /admin/articles/seed { targetType, items: [{ targetId, body }] } — AI の最初の記事を入れる。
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
    const body = validateArticleBody(item.body);
    if (!body.ok) return ctx.error(`${id}: ${body.error}`);
    const any = await ctx.env.DB.prepare(
      "SELECT 1 FROM article_revisions WHERE target_type = ? AND target_id = ? LIMIT 1"
    ).bind(type, id).first();
    if (any) {
      skipped.push(id);
      continue;
    }
    const result = await writeRevision(ctx, {
      type, id, body: body.value, text: body.text, summary: null, editor: AI_EDITOR, isAi: true,
      revertedFrom: null, baseRevisionId: null,
    });
    (result === "written" ? inserted : skipped).push(id);
  }
  return ctx.json({ inserted, skipped });
}
