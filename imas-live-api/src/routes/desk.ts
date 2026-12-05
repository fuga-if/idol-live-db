// routes/desk.ts — Pデスク (アプリのプロデュースタブ) の材料。
//
//   GET /desk?days=14 — {
//     news:    [{ id, title, brands: ["SIDEM", ...], url, publishedAt }],   公式ニュース (新しい順)
//     updates: [{ kind: "songs" | "setlist" | "lyrics", subjectId, ids: [...], at }],  アプリに入ったもの
//     polls:   [{ id, title, createdAt, endsAt }],                           開催中のお題
//   }
//   時刻はどれも epoch ミリ秒。days は 1〜60 (既定 14)。
//
// 誰が呼んでも同じなので公開キャッシュ (5 分)。人ごとのもの (フォロー中のノート・自分の投稿の手応え・
// 担当・参加) はアプリが別の口から読み、並べ方 (日ごとの見出し・自分に関係あるものを先に) は
// imas-core の p_desk.rs が決める。鍵の綴りは p_desk.rs のテストが見張る。
//
// 材料の取り込みは p_desk.ts (5 分 cron の中で 30 分に 1 回)。歌詞の公開は song_lyrics の
// first_published_at (索引あり) をその場で日ごとに束ねる。

import { jstDay } from "../p_desk";
import type { RouteContext } from "./context";

const DESK_MAX_AGE_SECONDS = 300;
const DEFAULT_DAYS = 14;
const MAX_DAYS = 60;
const NEWS_MAX = 200;

/** "YYYY-MM-DD HH:MM:SS" (UTC) / ISO → epoch ミリ秒。 */
function sqlTimeMs(v: unknown): number | null {
  if (typeof v === "number") return Number.isFinite(v) ? v * 1000 : null;
  if (typeof v !== "string" || !v) return null;
  const iso = v.includes("T") ? v : v.replace(" ", "T");
  const ms = Date.parse(/[zZ]|[+-]\d\d:?\d\d$/.test(iso) ? iso : `${iso}Z`);
  return Number.isFinite(ms) ? ms : null;
}

function parseIds(v: unknown): string[] {
  if (typeof v !== "string") return [];
  try {
    const a = JSON.parse(v);
    return Array.isArray(a) ? a.filter((x): x is string => typeof x === "string") : [];
  } catch {
    return [];
  }
}

export async function handleDesk(ctx: RouteContext): Promise<Response | null> {
  const { request, env, url, path, json } = ctx;
  if (path !== "/desk" || request.method !== "GET") return null;
  const n = parseInt(url.searchParams.get("days") ?? "", 10);
  const days = Number.isFinite(n) ? Math.min(Math.max(n, 1), MAX_DAYS) : DEFAULT_DAYS;
  const now = Date.now();
  const since = now - days * 86400_000;
  const sinceSql = new Date(since).toISOString().slice(0, 19).replace("T", " ");

  const [news, updates, lyrics, polls] = await env.DB.batch([
    env.DB.prepare(
      `SELECT id, title, brands, url, published_at FROM official_news
        WHERE published_at >= ? AND published_at <= ? ORDER BY published_at DESC LIMIT ${NEWS_MAX}`
    ).bind(since, now),
    env.DB.prepare(`SELECT kind, subject_id, record_ids, at FROM desk_updates WHERE at >= ? ORDER BY at DESC`).bind(since),
    env.DB.prepare(
      `SELECT song_id, first_published_at FROM song_lyrics
        WHERE first_published_at >= ? AND status = 'published' ORDER BY first_published_at DESC`
    ).bind(sinceSql),
    env.DB.prepare(
      `SELECT id, title, created_at, ends_at FROM polls
        WHERE status = 'active' AND ends_at > datetime('now') ORDER BY created_at DESC LIMIT 20`
    ),
  ]);

  // 歌詞の公開は JST の日ごとに 1 まとまり。
  const lyricDays = new Map<string, { ids: string[]; at: number }>();
  for (const r of (lyrics.results ?? []) as Array<{ song_id: string; first_published_at: string }>) {
    const at = sqlTimeMs(r.first_published_at);
    if (at == null) continue;
    const day = jstDay(at);
    const g = lyricDays.get(day) ?? { ids: [], at: 0 };
    g.ids.push(r.song_id);
    g.at = Math.max(g.at, at);
    lyricDays.set(day, g);
  }

  const out = {
    news: ((news.results ?? []) as Array<{ id: string; title: string; brands: string; url: string; published_at: number }>).map((r) => ({
      id: r.id,
      title: r.title,
      brands: r.brands ? r.brands.split(",").filter(Boolean) : [],
      url: r.url,
      publishedAt: Number(r.published_at),
    })),
    updates: [
      ...((updates.results ?? []) as Array<{ kind: string; subject_id: string; record_ids: string; at: number }>).map((r) => ({
        kind: r.kind,
        subjectId: r.subject_id,
        ids: parseIds(r.record_ids),
        at: Number(r.at),
      })),
      ...[...lyricDays.values()].map((g) => ({ kind: "lyrics", subjectId: "", ids: g.ids, at: g.at })),
    ].sort((a, b) => b.at - a.at),
    polls: ((polls.results ?? []) as Array<{ id: string; title: string; created_at: string; ends_at: string }>)
      .map((r) => ({ id: r.id, title: r.title, createdAt: sqlTimeMs(r.created_at), endsAt: sqlTimeMs(r.ends_at) }))
      .filter((p) => p.createdAt != null && p.endsAt != null),
  };
  return json(out, 200, { "Cache-Control": `public, max-age=${DESK_MAX_AGE_SECONDS}` });
}
