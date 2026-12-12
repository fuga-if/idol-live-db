// routes/marks.ts — 自分の記録 (参加・お気に入り・回収・所有・メモ・担当…) のアカウント同期。
//
//   POST /me/marks/sync { since?: number, page?: string, changes: Mark[] }
//     → { marks: Mark[], next: string | null, cursor: number | null }
//
//   1. changes (端末で書き換えた行) を入れる。同じ鍵は updated_at の新しい方が勝つ。
//   2. since (前回の cursor) より後に書き換わった行を返す。多ければ next を付けて分ける。
//      端末は next があれば同じ since と page=next でもう一度呼び、無くなったら cursor を覚える。
//
// 規則 (何を送るか・受けた行を書くか・時刻の形) はコアの domain::mark_sync。ここは置き場だけ。
// 表は migrations/0070_account_marks.sql。本人だけが読み書きでき、応答はキャッシュさせない。

import { getAuthUser } from "../auth";
import { checkRateLimit } from "../rate_limit";
import type { RouteContext } from "./context";
import { readJsonBody, requireActiveUser } from "./guards";

const PRIVATE = { "Cache-Control": "private, no-store" };
/** 1 回に受け取る行の上限 (コアの MARK_SYNC_MAX_CHANGES と同じ)。 */
export const MAX_CHANGES = 500;
/** 1 回に返す行の上限。 */
export const PAGE_SIZE = 1000;
/**
 * 読むときに since から巻き戻す幅 (ミリ秒)。同時に来た書き込みは server_at の順と書き終わる順が
 * 前後しうるので、境目の行を取りこぼさないよう少し前から読み直す (受けた側は新しい方だけ書くので重なっても無害)。
 */
export const REWIND_MS = 60_000;
/** 端末の時計が進みすぎている行は、今の時刻に丸める (未来の時刻の記録がずっと勝ち続けないように)。 */
const FUTURE_SLACK_MS = 5 * 60_000;
const MAX_TEXT = 4000;
const WIRE_TIME = /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z$/;

type Mark = { entityType: string; entityId: string; kind: string; boolValue: boolean; textValue?: string | null; updatedAt: string };
type Row = { entity_type: string; entity_id: string; kind: string; bool_value: number; text_value: string | null; updated_at: string; server_at: number };

/** 1 行を確かめる。だめなら理由。 */
export function checkMark(m: unknown, now: number): Mark | string {
  if (!m || typeof m !== "object") return "mark is invalid";
  const r = m as Record<string, unknown>;
  if (typeof r.entityType !== "string" || !/^[a-z_]{1,32}$/.test(r.entityType)) return "entityType is invalid";
  if (typeof r.kind !== "string" || !/^[A-Za-z_]{1,32}$/.test(r.kind)) return "kind is invalid";
  if (typeof r.entityId !== "string" || r.entityId.length === 0 || r.entityId.length > 200 || /[\u0000-\u001f]/.test(r.entityId)) return "entityId is invalid";
  if (typeof r.boolValue !== "boolean") return "boolValue is invalid";
  if (r.textValue != null && (typeof r.textValue !== "string" || [...r.textValue].length > MAX_TEXT)) return "textValue is invalid";
  if (typeof r.updatedAt !== "string" || !WIRE_TIME.test(r.updatedAt) || Number.isNaN(Date.parse(r.updatedAt))) return "updatedAt is invalid";
  const updatedAt = Date.parse(r.updatedAt) > now + FUTURE_SLACK_MS ? new Date(now).toISOString() : r.updatedAt;
  return { entityType: r.entityType, entityId: r.entityId, kind: r.kind, boolValue: r.boolValue, textValue: (r.textValue as string | null | undefined) ?? null, updatedAt };
}

type PageKey = [number, string, string, string];

export function encodePage(k: PageKey): string {
  return btoa(unescape(encodeURIComponent(JSON.stringify(k)))).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

export function decodePage(s: string): PageKey | null {
  try {
    const b = s.replace(/-/g, "+").replace(/_/g, "/");
    const v = JSON.parse(decodeURIComponent(escape(atob(b + "===".slice((b.length + 3) % 4))))) as unknown;
    if (Array.isArray(v) && v.length === 4 && typeof v[0] === "number" && v.slice(1).every((x) => typeof x === "string")) return v as PageKey;
  } catch {
    // 読めない印は無かったことにする (呼び出し側で 400)。
  }
  return null;
}

export async function handleMarks(ctx: RouteContext): Promise<Response | null> {
  const { request, env, path, json, error } = ctx;
  if (path !== "/me/marks/sync") return null;
  if (request.method !== "POST") return error("Method not allowed", 405);

  const user = await getAuthUser(request, env);
  if (!user) return error("Unauthorized", 401);
  const [inactive, rl] = await Promise.all([requireActiveUser(ctx, user), checkRateLimit(env.DB, user.uid, "mark_sync")]);
  if (inactive) return inactive;
  if (!rl.allowed) return ctx.rateLimitResponse(rl.used, rl.limit, rl.reset_at);

  const input = await readJsonBody(ctx);
  if (input instanceof Response) return input;
  const since = input.since == null ? null : typeof input.since === "number" && Number.isFinite(input.since) && input.since >= 0 ? Math.floor(input.since) : NaN;
  if (Number.isNaN(since)) return error("since is invalid");
  let start: PageKey = [since == null ? -1 : since - REWIND_MS, "", "", ""];
  if (input.page != null) {
    const p = typeof input.page === "string" && input.page.length <= 600 ? decodePage(input.page) : null;
    if (!p) return error("page is invalid");
    start = p;
  }
  const rawChanges = input.changes ?? [];
  if (!Array.isArray(rawChanges) || rawChanges.length > MAX_CHANGES) return error(`changes must be an array of up to ${MAX_CHANGES}`);

  const now = Date.now();
  const changes: Mark[] = [];
  for (const c of rawChanges) {
    const m = checkMark(c, now);
    if (typeof m === "string") return error(m);
    changes.push(m);
  }

  if (changes.length) {
    await env.DB.batch(
      changes.map((m) =>
        env.DB.prepare(
          `INSERT INTO account_marks (uid, entity_type, entity_id, kind, bool_value, text_value, updated_at, server_at)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?)
           ON CONFLICT (uid, entity_type, entity_id, kind) DO UPDATE SET
             bool_value = excluded.bool_value, text_value = excluded.text_value,
             updated_at = excluded.updated_at, server_at = excluded.server_at
           WHERE excluded.updated_at > account_marks.updated_at`
        ).bind(user.uid, m.entityType, m.entityId, m.kind, m.boolValue ? 1 : 0, m.textValue, m.updatedAt, now)
      )
    );
  }

  const { results } = await env.DB.prepare(
    `SELECT entity_type, entity_id, kind, bool_value, text_value, updated_at, server_at FROM account_marks
      WHERE uid = ? AND (server_at, entity_type, entity_id, kind) > (?, ?, ?, ?)
      ORDER BY server_at, entity_type, entity_id, kind LIMIT ?`
  )
    .bind(user.uid, ...start, PAGE_SIZE + 1)
    .all<Row>();
  const rows = results ?? [];
  const more = rows.length > PAGE_SIZE;
  const page = rows.slice(0, PAGE_SIZE);
  const last = page[page.length - 1];
  return json(
    {
      marks: page.map((r) => ({
        entityType: r.entity_type,
        entityId: r.entity_id,
        kind: r.kind,
        boolValue: r.bool_value === 1,
        ...(r.text_value != null ? { textValue: r.text_value } : {}),
        updatedAt: r.updated_at,
      })),
      next: more && last ? encodePage([last.server_at, last.entity_type, last.entity_id, last.kind]) : null,
      // 巻き戻して読んだ行しか無ければ since のまま (覚える位置を後ろへ下げない)。
      cursor: last ? Math.max(last.server_at, since ?? -1) : since,
    },
    200,
    PRIVATE
  );
}
