// p_desk.ts — Pデスク (アプリのプロデュースタブ) の材料を集める。読む口は routes/desk.ts。
//
// 5 分 cron (scheduled.ts の EVERY_RUN) から ingestDesk を呼ぶ。中で 30 分に 1 回だけ動く
// (位置は discord_digest_cursors の source = 'desk_ingest_at' に epoch ミリ秒)。
//
//   1. 公式ニュース: 公式ポータルの CMS API の NEWS を新しい順に 80 件。題・ブランド・日時・URL だけ
//      official_news に持つ (本文は持たない。押すと公式サイトを開く)。題が変わっていたら直す。
//   2. アプリの更新: CloudKit の公開 DB の Song / SetlistItem を modifiedAt の差分で読み、
//      作られた (created) のが前回の位置より後のものだけを desk_updates に足す
//      (直しただけのレコードは数えない)。位置は source = 'desk_ck_<型>' に modifiedAt。
//      初回は 7 日前から読む。
//
// どちらも失敗したら投げる (scheduled.ts が 1 行のログにする)。片方が失敗しても、もう片方は走る。

import { cloudKitChangesSince } from "./cloudkit";
import type { Env } from "./env";

type DeskEnv = Pick<Env, "DB"> & Partial<Env>;

const CMS = "https://cmsapi-frontend.idolmaster-official.jp/sitern/api";
/** 1 回に取り込むニュースの件数 (公式は 1 日 5〜10 件)。 */
const NEWS_LIMIT = 80;
/** 取り込みの間隔。 */
export const DESK_INGEST_INTERVAL_MS = 30 * 60 * 1000;
/** 初回に遡る長さ。 */
const FIRST_LOOKBACK_MS = 7 * 86400 * 1000;
/** 古い行を消すまでの日数。 */
export const NEWS_KEEP_DAYS = 90;
export const UPDATES_KEEP_DAYS = 60;

async function cursor(env: DeskEnv, source: string): Promise<number | null> {
  const row = await env.DB.prepare("SELECT last_rowid FROM discord_digest_cursors WHERE source = ?")
    .bind(source)
    .first<{ last_rowid: number }>();
  return row ? Number(row.last_rowid) : null;
}

async function setCursor(env: DeskEnv, source: string, value: number): Promise<void> {
  await env.DB.prepare(
    `INSERT INTO discord_digest_cursors (source, last_rowid) VALUES (?, ?)
     ON CONFLICT(source) DO UPDATE SET last_rowid = excluded.last_rowid`
  )
    .bind(source, value)
    .run();
}

/** epoch ミリ秒の JST の日 (yyyy-MM-dd)。 */
export function jstDay(ms: number): string {
  return new Date(ms + 9 * 3600 * 1000).toISOString().slice(0, 10);
}

/** 5 分 cron の入口。前回から 30 分経っていなければ何もしない。 */
export async function ingestDesk(env: DeskEnv, now = Date.now(), force = false): Promise<void> {
  if (!force && env.P_DESK_INGEST !== "on") return;
  const last = await cursor(env, "desk_ingest_at");
  if (last != null && now - last < DESK_INGEST_INTERVAL_MS) return;
  await setCursor(env, "desk_ingest_at", now);
  const errors: string[] = [];
  try {
    await ingestOfficialNews(env, now);
  } catch (e: any) {
    errors.push(`news: ${e?.message ?? e}`);
  }
  try {
    await ingestAppUpdates(env, now);
  } catch (e: any) {
    errors.push(`updates: ${e?.message ?? e}`);
  }
  if (errors.length) throw new Error(errors.join(" / "));
}

// ---------------------------------------------------------------------------
// 公式ニュース
// ---------------------------------------------------------------------------

export interface OfficialNewsRow {
  id: string;
  title: string;
  brands: string;
  url: string;
  published_at: number;
}

/** CMS API の記事 1 件 → 行。読めない記事は null。 */
export function newsRowFromArticle(a: any): OfficialNewsRow | null {
  const id = typeof a?.path === "string" ? a.path.trim() : "";
  const title = typeof a?.title === "string" ? a.title.trim() : "";
  const startdate = Number(a?.startdate);
  if (!/^[0-9A-Za-z_-]{1,40}$/.test(id) || !title || !Number.isFinite(startdate) || startdate <= 0) return null;
  const brands = Array.isArray(a?.brand)
    ? a.brand.map((b: any) => (typeof b?.code === "string" ? b.code.trim().toUpperCase() : "")).filter((c: string) => /^[A-Z0-9_]{1,30}$/.test(c))
    : [];
  return {
    id,
    title: title.slice(0, 300),
    brands: [...new Set(brands)].join(","),
    // 公式の記事の URL は path から組む (一覧の url 欄は空のことがある)。
    url: `https://idolmaster-official.jp/news/${id}.html`,
    published_at: startdate * 1000,
  };
}

async function fetchJson(url: string): Promise<any> {
  const res = await fetch(url, { headers: { Accept: "application/json", "User-Agent": "imas-live-api" } });
  if (!res.ok) throw new Error(`HTTP ${res.status} ${url.split("?")[0]}`);
  return res.json();
}

export async function ingestOfficialNews(env: DeskEnv, now = Date.now()): Promise<number> {
  const tokenBody = await fetchJson(`${CMS}/cmsbase/Token/get`);
  const token = tokenBody?.data?.token;
  if (typeof token !== "string" || !token) throw new Error("no token");
  const q = new URLSearchParams({
    site: "jp",
    ip: "idolmaster",
    token,
    sort: "desc",
    limit: String(NEWS_LIMIT),
    data: JSON.stringify({ category: ["NEWS"], brand: [], subcategory: [] }),
  });
  const body = await fetchJson(`${CMS}/idolmaster/Article/list?${q}`);
  const list = body?.data?.article_list;
  if (!Array.isArray(list)) throw new Error("no article_list");
  const rows = list.map(newsRowFromArticle).filter((r): r is OfficialNewsRow => r != null);
  if (rows.length === 0) return 0;
  // 題やブランドが変わったときだけ書く (同じなら行は書かれない)。
  const stmt = env.DB.prepare(
    `INSERT INTO official_news (id, title, brands, url, published_at, fetched_at) VALUES (?, ?, ?, ?, ?, ?)
     ON CONFLICT(id) DO UPDATE SET title = excluded.title, brands = excluded.brands, published_at = excluded.published_at
     WHERE official_news.title != excluded.title OR official_news.brands != excluded.brands
        OR official_news.published_at != excluded.published_at`
  );
  await env.DB.batch(rows.map((r) => stmt.bind(r.id, r.title, r.brands, r.url, r.published_at, now)));
  return rows.length;
}

// ---------------------------------------------------------------------------
// アプリの更新 (CloudKit の差分)
// ---------------------------------------------------------------------------

/** 差分の 1 件 → desk_updates のまとまりの鍵。数えないものは null。 */
export interface DeskUpdateHit {
  kind: "songs" | "setlist";
  subjectId: string;
  recordId: string;
  at: number;
}

/** 新しく作られたものだけを拾う (作られたのが since 以前 = 直しただけ・消したものは数えない)。 */
export function newlyCreated(
  kind: "songs" | "setlist",
  records: Array<{ recordName: string; fields: Record<string, { value: unknown }>; created: number | null; deleted: boolean }>,
  since: number
): DeskUpdateHit[] {
  const out: DeskUpdateHit[] = [];
  for (const r of records) {
    if (r.deleted || r.created == null || r.created <= since) continue;
    if (kind === "setlist") {
      const showId = r.fields.showId?.value;
      if (typeof showId !== "string" || !showId) continue;
      out.push({ kind, subjectId: showId, recordId: r.recordName, at: r.created });
    } else {
      out.push({ kind, subjectId: "", recordId: r.recordName, at: r.created });
    }
  }
  return out;
}

/** 拾ったものを (種類, 対象, JST の日) で束ねて desk_updates に足す (既にある行には id を足す)。 */
export async function addDeskUpdates(env: DeskEnv, hits: DeskUpdateHit[]): Promise<void> {
  const groups = new Map<string, { kind: string; subjectId: string; day: string; ids: Set<string>; at: number }>();
  for (const h of hits) {
    const day = jstDay(h.at);
    const key = `${h.kind}\u0000${h.subjectId}\u0000${day}`;
    const g = groups.get(key) ?? { kind: h.kind, subjectId: h.subjectId, day, ids: new Set(), at: 0 };
    g.ids.add(h.recordId);
    g.at = Math.max(g.at, h.at);
    groups.set(key, g);
  }
  for (const g of groups.values()) {
    const prev = await env.DB.prepare(
      "SELECT record_ids, at FROM desk_updates WHERE kind = ? AND subject_id = ? AND day = ?"
    )
      .bind(g.kind, g.subjectId, g.day)
      .first<{ record_ids: string; at: number }>();
    let ids = [...g.ids];
    let at = g.at;
    if (prev) {
      let old: unknown = [];
      try {
        old = JSON.parse(prev.record_ids);
      } catch {
        old = [];
      }
      ids = [...new Set([...(Array.isArray(old) ? old.filter((x) => typeof x === "string") : []), ...ids])];
      at = Math.max(at, Number(prev.at) || 0);
    }
    await env.DB.prepare(
      `INSERT INTO desk_updates (kind, subject_id, day, record_ids, at) VALUES (?, ?, ?, ?, ?)
       ON CONFLICT(kind, subject_id, day) DO UPDATE SET record_ids = excluded.record_ids, at = excluded.at`
    )
      .bind(g.kind, g.subjectId, g.day, JSON.stringify(ids), at)
      .run();
  }
}

export async function ingestAppUpdates(env: DeskEnv, now = Date.now()): Promise<void> {
  if (!env.CLOUDKIT_KEY_ID || !env.CLOUDKIT_PRIVATE_KEY) return;
  const types: Array<{ recordType: string; kind: "songs" | "setlist"; keys: string[] }> = [
    { recordType: "Song", kind: "songs", keys: [] },
    { recordType: "SetlistItem", kind: "setlist", keys: ["showId"] },
  ];
  for (const t of types) {
    const source = `desk_ck_${t.recordType}`;
    const since = (await cursor(env, source)) ?? now - FIRST_LOOKBACK_MS;
    const res = await cloudKitChangesSince(t.recordType, since, t.keys, env.CLOUDKIT_KEY_ID, env.CLOUDKIT_PRIVATE_KEY);
    if (!res.ok) throw new Error(`${t.recordType}: ${res.error}`);
    await addDeskUpdates(env, newlyCreated(t.kind, res.records, since));
    const last = res.records.reduce((m, r) => Math.max(m, r.modifiedAt), since);
    if (last > since) await setCursor(env, source, last);
  }
}

/** 日次の掃除。 */
export async function sweepDesk(env: DeskEnv, now = Date.now()): Promise<void> {
  await env.DB.prepare("DELETE FROM official_news WHERE published_at < ?").bind(now - NEWS_KEEP_DAYS * 86400_000).run();
  await env.DB.prepare("DELETE FROM desk_updates WHERE at < ?").bind(now - UPDATES_KEEP_DAYS * 86400_000).run();
}
