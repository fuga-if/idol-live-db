// routes/desk.ts — Pデスク (アプリのプロデュースタブ) の材料。
//
//   GET /desk?days=14 — {
//     news:    [{ id, title, brands: ["SIDEM", ...], url, publishedAt }],   公式ニュース (新しい順)
//     updates: [{ kind: "songs" | "setlist" | "lyrics", subjectId, ids: [...], at }],  アプリに入ったもの
//     schedule:[{ id, title, kinds: ["RADIO", ...], brands: [...], url, startsAt, endsAt }],
//              公式スケジュールのうち、昨日から明後日までに始まるもの (始まりの早い順)
//     videos:  [{ id, title, channel, url, thumbnail, publishedAt }],          公式 YouTube の新着 (新しい順)
//     polls:   [{ id, title, createdAt, endsAt, totalVotes, subjectType, subjectId, scopeBrandIds }],
//              受付中のお題 (締切の近い順) を先に、続けてこの期間に締め切ったお題 (新しい順)。合わせて 80 件まで。
//              投票の依頼と「結果が出ました」のどちらを出すかはコア。
//              totalVotes は途中の票を伏せるお題 (hide_interim) の受付中は null。
//   }
//   時刻はどれも epoch ミリ秒。days は 1〜60 (既定 14)。
//
//   GET /me/poll-results?days=14 (ログイン中だけ) — 自分が投票して締め切られたお題と、投票先の順位。
//     { polls: [{ id, title, endsAt, hideInterim, targetType, subjectType, subjectId, scopeBrandIds,
//                 picks: [{ entityId, rank, tied }] }] }   締切の新しい順。
//     /desk の polls は受付中を先に 80 件までなので、受付中が多いと締め切ったお題が入らない
//     (2026-12-21 に受付中 235 件)。結果の行はこちらから作る。票はサーバーにあるので端末をまたぐ。
//
// 誰が呼んでも同じなので公開キャッシュ (5 分)。人ごとのもの (フォロー中のノート・自分の投稿の手応え・
// 担当・参加) はアプリが別の口から読み、並べ方 (日ごとの見出し・自分に関係あるものを先に) は
// imas-core の p_desk.rs が決める。鍵の綴りは p_desk.rs のテストが見張る。
//
// 材料の取り込みは p_desk.ts (5 分 cron の中で 30 分に 1 回)。歌詞の公開は song_lyrics の
// first_published_at (索引あり) をその場で日ごとに束ねる。

import { jstDay } from "../p_desk";
import { parseScopeIds } from "../validation";
import type { AuthUser } from "../auth";
import { guarded, type Route } from "../routing";
import type { RouteContext } from "./context";
import { authUser } from "./steps";

// 取り込み (30 分ごと) の直後に古い空の応答が長く残らないよう、短めに持つ。
const DESK_MAX_AGE_SECONDS = 120;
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

export const deskRoutes: readonly Route[] = [
  { method: "GET", path: "/desk", handler: (ctx) => handleDesk(ctx) },
];

/** days= を 1〜60 に丸める (無ければ 14)。 */
function deskDays(url: URL): number {
  const n = parseInt(url.searchParams.get("days") ?? "", 10);
  return Number.isFinite(n) ? Math.min(Math.max(n, 1), MAX_DAYS) : DEFAULT_DAYS;
}

async function handleDesk(ctx: RouteContext): Promise<Response> {
  const { env, url, json } = ctx;
  const days = deskDays(url);
  const now = Date.now();
  const since = now - days * 86400_000;
  const sinceSql = new Date(since).toISOString().slice(0, 19).replace("T", " ");

  const [news, updates, lyrics, polls, videos, schedule] = await env.DB.batch([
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
      `SELECT p.id, p.title, p.created_at, p.ends_at, p.hide_interim, p.subject_type, p.subject_id, p.scope_brand_ids,
              (p.ends_at > datetime('now')) AS is_open,
              (SELECT COALESCE(SUM(e.vote_count), 0) FROM poll_entries e WHERE e.poll_id = p.id) AS total_votes
         FROM polls p
        WHERE p.status = 'active' AND p.ends_at > ?
        ORDER BY (p.ends_at > datetime('now')) DESC,
                 CASE WHEN p.ends_at > datetime('now') THEN p.ends_at END ASC,
                 p.ends_at DESC
        LIMIT 80`
    ).bind(sinceSql),
    env.DB.prepare(
      `SELECT id, title, channel, url, thumbnail, published_at FROM desk_videos
        WHERE published_at >= ? AND published_at <= ? ORDER BY published_at DESC LIMIT 100`
    ).bind(since, now),
    env.DB.prepare(
      `SELECT id, title, kinds, brands, url, starts_at, ends_at FROM official_schedule
        WHERE starts_at >= ? AND starts_at < ? ORDER BY starts_at ASC LIMIT 200`
    ).bind(now - 1.5 * 86400_000, now + 2.5 * 86400_000),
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
    schedule: ((schedule.results ?? []) as Array<{ id: string; title: string; kinds: string; brands: string; url: string; starts_at: number; ends_at: number }>).map((r) => ({
      id: r.id,
      title: r.title,
      kinds: r.kinds ? r.kinds.split(",").filter(Boolean) : [],
      brands: r.brands ? r.brands.split(",").filter(Boolean) : [],
      url: r.url,
      startsAt: Number(r.starts_at),
      endsAt: Number(r.ends_at),
    })),
    videos: ((videos.results ?? []) as Array<{ id: string; title: string; channel: string; url: string; thumbnail: string | null; published_at: number }>).map((r) => ({
      id: r.id,
      title: r.title,
      channel: r.channel,
      url: r.url,
      // 一覧のサムネは 16:9 の mqdefault (RSS の hqdefault は 4:3 で上下に黒帯が入る)。
      thumbnail: /^[A-Za-z0-9_-]{6,20}$/.test(r.id) ? `https://i.ytimg.com/vi/${r.id}/mqdefault.jpg` : r.thumbnail,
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
    polls: (
      (polls.results ?? []) as Array<{
        id: string; title: string; created_at: string; ends_at: string; hide_interim: number;
        subject_type: string | null; subject_id: string | null; scope_brand_ids: string | null;
        is_open: number; total_votes: number;
      }>
    )
      .map((r) => ({
        id: r.id,
        title: r.title,
        createdAt: sqlTimeMs(r.created_at),
        endsAt: sqlTimeMs(r.ends_at),
        totalVotes: r.hide_interim === 1 && r.is_open === 1 ? null : Number(r.total_votes) || 0,
        subjectType: r.subject_type ?? null,
        subjectId: r.subject_id ?? null,
        scopeBrandIds: parseScopeIds(r.scope_brand_ids) ?? [],
      }))
      .filter((p) => p.createdAt != null && p.endsAt != null),
  };
  return json(out, 200, { "Cache-Control": `public, max-age=${DESK_MAX_AGE_SECONDS}` });
}

// ---------------------------------------------------------------------------
// 既読 (ログイン中だけ端末をまたいで揃える)
//
//   GET /me/desk-reads → { readIds: [...], readBefore, lastSeen }
//   PUT /me/desk-reads   { readIds?: [...], readBefore?, lastSeen? } → 合わせた結果
//
// 合わせ方は「足すだけ」: 既読の id は和 (新しいものを後ろに、上限 1000)、時刻は大きい方。
// 端末どうしが同時に書いても既読が消えない (未読に戻す操作は無い)。
// ---------------------------------------------------------------------------

const READ_IDS_MAX = 1000;
// 行の id はコア (p_desk.rs) が実体の id から作るので、記号を絞らない (公式スケジュールの
// `schedule:<path>@<開始>`、公演 id の `@` `~` を落として、別の端末で既読が揃わなかった)。
// 制御文字と空白だけ弾く (保存は JSON 文字列)。
const READ_ID_RE = /^[^\p{C}\s]{1,200}$/u;

interface DeskReads {
  readIds: string[];
  readBefore: number;
  lastSeen: number;
}

function readIdsOf(v: unknown): string[] {
  if (!Array.isArray(v)) return [];
  return v.filter((x): x is string => typeof x === "string" && READ_ID_RE.test(x));
}

function epochOf(v: unknown): number {
  const n = typeof v === "number" ? Math.floor(v) : NaN;
  // 未来の時刻 (端末の時計のずれ) は今に丸める。
  return Number.isFinite(n) && n > 0 ? Math.min(n, Date.now() + 60_000) : 0;
}

/** 前の既読に今回の分を足す (純関数)。 */
export function mergeDeskReads(prev: DeskReads, add: Partial<DeskReads>): DeskReads {
  const ids = [...prev.readIds];
  const seen = new Set(ids);
  for (const id of readIdsOf(add.readIds)) {
    if (!seen.has(id)) {
      ids.push(id);
      seen.add(id);
    }
  }
  return {
    readIds: ids.slice(-READ_IDS_MAX),
    readBefore: Math.max(prev.readBefore, epochOf(add.readBefore)),
    lastSeen: Math.max(prev.lastSeen, epochOf(add.lastSeen)),
  };
}

async function loadReads(ctx: RouteContext, uid: string): Promise<DeskReads> {
  const row = await ctx.env.DB.prepare("SELECT read_ids, read_before, last_seen FROM desk_reads WHERE user_id = ?")
    .bind(uid)
    .first<{ read_ids: string; read_before: number; last_seen: number }>();
  return {
    readIds: readIdsOf(parseIds(row?.read_ids)),
    readBefore: Number(row?.read_before) || 0,
    lastSeen: Number(row?.last_seen) || 0,
  };
}

export const deskReadsRoutes: readonly Route[] = [
  { method: ["GET", "PUT"], path: "/me/desk-reads", handler: guarded(authUser)(handleDeskReads) },
];

async function handleDeskReads(ctx: RouteContext, { user }: { user: AuthUser }): Promise<Response> {
  const { request, env, json, error } = ctx;
  const PRIVATE = { "Cache-Control": "private, no-store" };
  if (request.method === "GET") return json(await loadReads(ctx, user.uid), 200, PRIVATE);

  const body = (await request.json().catch(() => null)) as Partial<DeskReads> | null;
  if (!body || typeof body !== "object") return error("bad body", 400);
  if (Array.isArray(body.readIds) && body.readIds.length > READ_IDS_MAX) return error("too many ids", 400);
  const merged = mergeDeskReads(await loadReads(ctx, user.uid), body);
  await env.DB.prepare(
    `INSERT INTO desk_reads (user_id, read_ids, read_before, last_seen, updated_at) VALUES (?, ?, ?, ?, ?)
     ON CONFLICT(user_id) DO UPDATE SET read_ids = excluded.read_ids, read_before = excluded.read_before,
       last_seen = excluded.last_seen, updated_at = excluded.updated_at`
  )
    .bind(user.uid, JSON.stringify(merged.readIds), merged.readBefore, merged.lastSeen, Date.now())
    .run();
  return json(merged, 200, PRIVATE);
}

// ---------------------------------------------------------------------------
// 自分が投票したお題の結果 (GET /me/poll-results)
// ---------------------------------------------------------------------------

/** 1 回に返すお題の上限 (多い人で 14 日に 300 件ほど)。 */
const POLL_RESULTS_MAX = 400;

export const pollResultsRoutes: readonly Route[] = [
  { method: "GET", path: "/me/poll-results", handler: guarded(authUser)(handlePollResults) },
];

async function handlePollResults(ctx: RouteContext, { user }: { user: AuthUser }): Promise<Response> {
  const { env, url, json } = ctx;
  const days = deskDays(url);
  const sinceSql = new Date(Date.now() - days * 86400_000).toISOString().slice(0, 19).replace("T", " ");
  // 締め切ったお題を idx_polls_status_ends の範囲で読み、自分の票は (poll_id, user_id) の索引で引く
  // (poll_votes に user_id だけの索引は無いので、user_id から読むと表を全部なめる)。
  const { results: polls } = await env.DB.prepare(
    `SELECT p.id, p.title, p.ends_at, p.hide_interim, p.target_type, p.subject_type, p.subject_id, p.scope_brand_ids
       FROM polls p
      WHERE p.status = 'active' AND p.ends_at <= datetime('now') AND p.ends_at > ?1
        AND EXISTS (SELECT 1 FROM poll_votes v WHERE v.poll_id = p.id AND v.user_id = ?2)
      ORDER BY p.ends_at DESC
      LIMIT ${POLL_RESULTS_MAX}`
  )
    .bind(sinceSql, user.uid)
    .all<{
      id: string; title: string; ends_at: string; hide_interim: number; target_type: string;
      subject_type: string | null; subject_id: string | null; scope_brand_ids: string | null;
    }>();
  const PRIVATE = { "Cache-Control": "private, no-store" };
  if (!polls || polls.length === 0) return json({ polls: [] }, 200, PRIVATE);

  // 投票先と順位。順位は票の多い順で、同じ票数は同じ順位 (次の順位は飛ぶ。コアの competition_ranks と同じ)。
  const { results: picks } = await env.DB.prepare(
    `SELECT v.poll_id, v.entity_id,
            1 + (SELECT COUNT(*) FROM poll_entries e2 WHERE e2.poll_id = e.poll_id AND e2.vote_count > e.vote_count) AS rank,
            (SELECT COUNT(*) FROM poll_entries e3 WHERE e3.poll_id = e.poll_id AND e3.vote_count = e.vote_count) AS same
       FROM poll_votes v
       JOIN poll_entries e ON e.poll_id = v.poll_id AND e.entity_id = v.entity_id
      WHERE v.poll_id IN (SELECT value FROM json_each(?1)) AND v.user_id = ?2
      ORDER BY rank ASC, v.entity_id ASC`
  )
    .bind(JSON.stringify(polls.map((p) => p.id)), user.uid)
    .all<{ poll_id: string; entity_id: string; rank: number; same: number }>();
  const byPoll = new Map<string, Array<{ entityId: string; rank: number; tied: boolean }>>();
  for (const r of picks ?? []) {
    const list = byPoll.get(r.poll_id) ?? [];
    list.push({ entityId: r.entity_id, rank: Number(r.rank), tied: Number(r.same) > 1 });
    byPoll.set(r.poll_id, list);
  }

  const out = polls
    .map((p) => ({
      id: p.id,
      title: p.title,
      endsAt: sqlTimeMs(p.ends_at),
      hideInterim: p.hide_interim === 1,
      targetType: p.target_type,
      subjectType: p.subject_type ?? null,
      subjectId: p.subject_id ?? null,
      scopeBrandIds: parseScopeIds(p.scope_brand_ids) ?? [],
      picks: byPoll.get(p.id) ?? [],
    }))
    .filter((p) => p.endsAt != null && p.picks.length > 0);
  return json({ polls: out }, 200, PRIVATE);
}
