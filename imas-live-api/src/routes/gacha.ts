// routes/gacha.ts — 称号ガチャ。Pポイント (points.ts) で引き、曲・アイドル・ユニット・ライブの称号が当たる。
//
//   GET  /me/points    — 残高・今日ついた点・1 日の上限・はじめの 1 回が無料か・値段・ポイントがつくこと
//   POST /gacha/draw   — 引く。本文 { count: 1 | 10, brand?: "ml" など }。ブランドを選ぶと 1 回 30pt、
//                         すべてなら 20pt。はじめの 1 回 (単発) は 0pt。
//   GET  /me/titles    — 持っている称号と、P名刺に付けている称号
//   PUT  /me/title     — P名刺に付ける ({ kind, id, rarity })。外すのは { kind: null }
//
// 2026-12-18 fuga「Pポイント的なもの作って…楽曲ガチャとかで称号手に入る」。
// 2026-12-20 fuga「同じキャラでもN,R,SR,SSR、URがあったらいい」「ブランド別でガチャ…全部入りの方が単価安く」。
//
// 決め方:
//   - 1 枚ごとにレア度を決め (RARITY_PER_MILLE)、別に種類を決める (KIND_WEIGHTS)。同じ曲でもレア度が違えば別の称号。
//   - 10 回引くと SR 以上が 1 枚入る (入らなかったら最後の 1 枚を SR 以上で引き直す)。
//   - 出るものはマスタ (MASTER_DB の札) から。曲は Ver.・Remix・REM@STER を除く。ユニットは曲のあるものだけ。
//     ライブは「〜出演部分」を除く。足りない種類は曲で埋める。
//   - 使ったポイントは point_events に負の点で 1 行 (target は引いた記録の id)。残高が足りなければ 409。
//     残高の確認と引き落とし・記録・称号の書き込みは 1 つの batch なので、同時に 2 回押しても二重には引けない。
//
// 演出 (effect) はサーバーが決めて返す。アプリは受け取ったとおりに見せる (演出から結果を当てさせないため、
// 結果より上の色は出さない):
//   cue       開演の合図の色 (white | gold | rainbow)。gold は SR 以上、rainbow は SSR 以上があるときだけ出る
//   closeups  ステージに 3 回寄るときの色。前より下がらず、3 回目はいちばん上のレア度の色
//   puchun    プチュン (暗転)。UR は必ず、SSR はときどき
//   urBrand   UR のときのブランドの小ネタ (ml・cg・765as・gakuen・sc)。SideM はまだ無い (あとで募集する)
//   各称号の from はめくるときの昇格 (1 つ下のレア度で見せてから上げる)。

import { getAuthUser } from "../auth";
import { checkRateLimit } from "../rate_limit";
import { DAILY_CAP, POINT_RULES, jstDay, pointBalance, pointsToday, refillAdminPoints } from "../points";
import { checkIsAdmin, upsertUser } from "../users";
import type { Route } from "../routing";
import type { RouteContext } from "./context";
import { readJsonBody, requireActiveUser } from "./guards";

const PRIVATE = { "Cache-Control": "private, no-store" };

export const RARITIES = ["N", "R", "SR", "SSR", "UR"] as const;
export type Rarity = (typeof RARITIES)[number];
/** 1 枚あたりの出る割合 (千分率)。N 50%・R 30%・SR 15%・SSR 4.5%・UR 0.5%。 */
export const RARITY_PER_MILLE: Record<Rarity, number> = { N: 500, R: 300, SR: 150, SSR: 45, UR: 5 };

export const KINDS = ["song", "idol", "unit", "event"] as const;
export type ItemKind = (typeof KINDS)[number];
/** 出るものの割合。曲 60・アイドル 20・ユニット 10・ライブ 10。 */
export const KIND_WEIGHTS: Record<ItemKind, number> = { song: 60, idol: 20, unit: 10, event: 10 };

/** 1 回の値段。ブランドを選ぶと高い。 */
export const COST = { all: 20, brand: 30 } as const;

/** 選べるブランド (札の themeKey の brand:xxx と、アイドルの id の頭)。 */
export const GACHA_BRANDS = ["765as", "876", "961", "cg", "ml", "sidem", "sc", "gakuen"] as const;
/** UR の小ネタがあるブランド。 */
const UR_EGG_BRANDS = new Set(["ml", "cg", "765as", "gakuen", "sc"]);

export type Stage = "white" | "gold" | "rainbow";

export interface DrawnItem {
  kind: ItemKind;
  id: string;
  title: string;
  brand: string | null;
  brandId: string | null;
  color: string | null;
  rarity: Rarity;
  /** めくるときの昇格の元 (無ければ null)。 */
  from: Rarity | null;
  isNew: boolean;
  /** その称号を引いた枚数 (今回の分まで)。 */
  count: number;
  /** 試聴する曲 (曲はその曲、SSR 以上のアイドルはソロ曲を 1 つ。無ければ null)。 */
  previewSongId: string | null;
}

export interface Effect {
  cue: Stage;
  closeups: [Stage, Stage, Stage];
  puchun: boolean;
  urBrand: string | null;
}

type Rand = () => number;

const defaultRand: Rand = () => crypto.getRandomValues(new Uint32Array(1))[0] / 2 ** 32;

const rank = (r: Rarity) => RARITIES.indexOf(r);

/** レア度を 1 枚分決める。 */
export function rollRarity(rand: Rand): Rarity {
  let x = rand() * 1000;
  for (const r of RARITIES) {
    x -= RARITY_PER_MILLE[r];
    if (x < 0) return r;
  }
  return "N";
}

/** SR 以上だけで 1 枚決める (10 回引くときの保証)。割合は SR:SSR:UR = 150:45:5。 */
function rollSrOrBetter(rand: Rand): Rarity {
  const upper = (["SR", "SSR", "UR"] as const).map((r) => [r, RARITY_PER_MILLE[r]] as const);
  let x = rand() * upper.reduce((s, [, w]) => s + w, 0);
  for (const [r, w] of upper) {
    x -= w;
    if (x < 0) return r;
  }
  return "SR";
}

/** count 枚分のレア度。10 回なら SR 以上を 1 枚入れる。 */
export function rollRarities(count: number, rand: Rand): Rarity[] {
  const out = Array.from({ length: count }, () => rollRarity(rand));
  if (count >= 10 && !out.some((r) => rank(r) >= rank("SR"))) out[count - 1] = rollSrOrBetter(rand);
  return out;
}

export function rollKind(rand: Rand): ItemKind {
  let x = rand() * KINDS.reduce((s, k) => s + KIND_WEIGHTS[k], 0);
  for (const k of KINDS) {
    x -= KIND_WEIGHTS[k];
    if (x < 0) return k;
  }
  return "song";
}

export function stageOf(r: Rarity): Stage {
  if (rank(r) >= rank("SSR")) return "rainbow";
  if (r === "SR") return "gold";
  return "white";
}

const STAGES: Stage[] = ["white", "gold", "rainbow"];

/** 演出を決める。結果より上の色は出さない。 */
export function decideEffect(items: { rarity: Rarity; brandId: string | null }[], rand: Rand): Effect {
  const top = items.reduce<Rarity>((m, i) => (rank(i.rarity) > rank(m) ? i.rarity : m), "N");
  const topStage = STAGES.indexOf(stageOf(top));
  // 合図は 0〜topStage のどれか。上の色ほど出やすくはしない (昇格の楽しみを残す)。
  const cue = Math.floor(rand() * (topStage + 1));
  const second = cue + Math.floor(rand() * (topStage - cue + 1));
  const closeups: [Stage, Stage, Stage] = [STAGES[cue], STAGES[second], STAGES[topStage]];
  const puchun = top === "UR" || (top === "SSR" && rand() < 0.3);
  let urBrand: string | null = null;
  if (top === "UR") {
    const b = items.find((i) => i.rarity === "UR")?.brandId ?? null;
    urBrand = b && UR_EGG_BRANDS.has(b) ? b : null;
  }
  return { cue: STAGES[cue], closeups, puchun, urBrand };
}

/** めくるときの昇格: R 以上の 2 割を、1 つ下のレア度で見せてから上げる。 */
export function promotionFrom(r: Rarity, rand: Rand): Rarity | null {
  const i = rank(r);
  return i >= 1 && rand() < 0.2 ? RARITIES[i - 1] : null;
}

// ---------------------------------------------------------------------------
// マスタから引く
// ---------------------------------------------------------------------------

interface CardRow {
  id: string;
  body: string;
}
interface Card {
  title?: string;
  brand?: string | null;
  color?: string | null;
  themeKey?: string;
}

const ORIGINAL_SONG = `json_extract(body, '$.title') NOT LIKE '%Ver.%'
  AND json_extract(body, '$.title') NOT LIKE '%Remix%'
  AND json_extract(body, '$.title') NOT LIKE '%REM@STER%'`;

/** その種類から n 件 (重ならない)。brand を選んでいればそのブランドだけ。 */
async function pickCards(master: D1Database, kind: ItemKind, n: number, brand: string | null): Promise<CardRow[]> {
  if (n <= 0) return [];
  const brandIn = GACHA_BRANDS.map(() => "?").join(",");
  let sql: string;
  let binds: unknown[];
  switch (kind) {
    case "song":
      sql = `SELECT id, body FROM docs WHERE kind = 'card' AND id LIKE 'song:%' AND ${ORIGINAL_SONG}
              ${brand ? "AND json_extract(body, '$.themeKey') = ?" : ""} ORDER BY random() LIMIT ?`;
      binds = brand ? [`brand:${brand}`, n] : [n];
      break;
    case "idol":
      sql = `SELECT id, body FROM docs WHERE kind = 'card' AND id LIKE 'idol:%'
              AND substr(id, 6, instr(substr(id, 6), '_') - 1) IN (${brandIn})
              ${brand ? "AND substr(id, 6, instr(substr(id, 6), '_') - 1) = ?" : ""} ORDER BY random() LIMIT ?`;
      binds = [...GACHA_BRANDS, ...(brand ? [brand] : []), n];
      break;
    case "unit":
      sql = `SELECT c.id, c.body FROM docs c JOIN docs u ON u.kind = 'unit' AND c.id = 'unit:' || u.id
              WHERE c.kind = 'card' AND c.id LIKE 'unit:%' AND json_extract(u.body, '$.song_count') >= 1
              ${brand ? "AND json_extract(u.body, '$.brand.id') = ?" : ""} ORDER BY random() LIMIT ?`;
      binds = brand ? [brand, n] : [n];
      break;
    case "event":
      sql = `SELECT id, body FROM docs WHERE kind = 'card' AND id LIKE 'event:%'
              AND json_extract(body, '$.title') NOT LIKE '%出演部分%'
              ${brand ? "AND json_extract(body, '$.themeKey') = ?" : ""} ORDER BY random() LIMIT ?`;
      binds = brand ? [`brand:${brand}`, n] : [n];
      break;
  }
  const { results } = await master.prepare(sql).bind(...binds).all<CardRow>();
  return results ?? [];
}

/** アイドルのソロ曲を 1 つ (オリジナルだけ)。 */
async function soloSong(master: D1Database, idolId: string): Promise<string | null> {
  const row = await master
    .prepare(
      `SELECT id FROM docs WHERE kind = 'song' AND json_extract(body, '$.song_type') = 'solo'
         AND json_array_length(json_extract(body, '$.original_artists')) = 1
         AND json_extract(body, '$.original_artists[0].id') = ? AND ${ORIGINAL_SONG}
       ORDER BY random() LIMIT 1`
    )
    .bind(idolId)
    .first<{ id: string }>();
  return row?.id ?? null;
}

function brandIdOf(kind: ItemKind, id: string, card: Card): string | null {
  const m = card.themeKey?.match(/^brand:([a-z0-9]+)$/);
  if (m) return m[1];
  if (kind === "idol") return id.slice(0, Math.max(0, id.indexOf("_"))) || null;
  return null;
}

// ---------------------------------------------------------------------------
// ルート
// ---------------------------------------------------------------------------

export const gachaRoutes: readonly Route[] = [
  { method: "GET", path: "/me/points", handler: (ctx) => getPoints(ctx) },
  { method: "POST", path: "/gacha/draw", handler: (ctx) => draw(ctx) },
  { method: "GET", path: "/me/titles", handler: (ctx) => getTitles(ctx) },
  { method: "PUT", path: "/me/title", handler: (ctx) => putTitle(ctx) },
];

async function firstDrawFree(db: D1Database, uid: string): Promise<boolean> {
  const row = await db.prepare("SELECT 1 FROM gacha_draws WHERE uid = ? LIMIT 1").bind(uid).first();
  return !row;
}

async function getPoints(ctx: RouteContext): Promise<Response> {
  const { env, json, error } = ctx;
  const user = await getAuthUser(ctx.request, env);
  if (!user) return error("Unauthorized", 401);
  if (await checkIsAdmin(env, user.uid)) await refillAdminPoints(env.DB, user.uid);
  const [balance, today, free] = await Promise.all([
    pointBalance(env.DB, user.uid),
    pointsToday(env.DB, user.uid),
    firstDrawFree(env.DB, user.uid),
  ]);
  const rules = Object.entries(POINT_RULES).map(([kind, r]) => ({
    kind,
    points: r.points,
    dailyCap: "dailyCap" in r ? r.dailyCap : null,
  }));
  return json({ balance, today, dailyCap: DAILY_CAP, firstDrawFree: free, cost: COST, rules }, 200, PRIVATE);
}

async function draw(ctx: RouteContext, rand: Rand = defaultRand): Promise<Response> {
  const { env, json, error } = ctx;
  const user = await getAuthUser(ctx.request, env);
  if (!user) return error("Unauthorized", 401);
  const input = await readJsonBody(ctx);
  if (input instanceof Response) return input;
  const count = input.count === 1 ? 1 : input.count === 10 ? 10 : null;
  if (count === null) return error("count must be 1 or 10");
  const rawBrand = input.brand ?? null;
  if (rawBrand !== null && (typeof rawBrand !== "string" || !(GACHA_BRANDS as readonly string[]).includes(rawBrand))) {
    return error("brand is invalid");
  }
  const brand = rawBrand as string | null;

  const [inactive, isAdmin, rl] = await Promise.all([
    requireActiveUser(ctx, user),
    checkIsAdmin(env, user.uid),
    checkRateLimit(env.DB, user.uid, "gacha_draw"),
  ]);
  if (inactive) return inactive;
  // 運営はテストで何度も引くので、1 日の回数で止めない。
  if (!rl.allowed && !isAdmin) return ctx.rateLimitResponse(rl.used, rl.limit, rl.reset_at);
  const master = env.MASTER_DB;
  if (!master) return error("gacha is not available", 503);
  const uid = user.uid;
  const db = env.DB;
  if (isAdmin) await refillAdminPoints(db, uid);

  const free = count === 1 && (await firstDrawFree(db, uid));
  const cost = free ? 0 : count * (brand ? COST.brand : COST.all);
  // 先に残高だけ見て、足りなければマスタを引かずに返す (本当の確認は下の batch の中)。
  const balanceBefore = await pointBalance(db, uid);
  if (balanceBefore < cost) return json({ error: "not_enough_points", balance: balanceBefore, cost }, 409, PRIVATE);

  // レア度と種類を決めて、種類ごとにまとめてマスタから引く。足りない分は曲で埋める。
  const rarities = rollRarities(count, rand);
  const kinds = rarities.map(() => rollKind(rand));
  const need = new Map<ItemKind, number>();
  for (const k of kinds) need.set(k, (need.get(k) ?? 0) + 1);
  const pools = new Map<ItemKind, CardRow[]>();
  for (const [k, n] of need) pools.set(k, await pickCards(master, k, n, brand));
  for (let i = 0; i < kinds.length; i++) {
    const k = kinds[i];
    if ((pools.get(k)?.length ?? 0) < (kinds.slice(0, i + 1).filter((x) => x === k).length)) kinds[i] = "song";
  }
  const songNeed = kinds.filter((k) => k === "song").length;
  if ((pools.get("song")?.length ?? 0) < songNeed) pools.set("song", await pickCards(master, "song", songNeed, brand));
  const taken = new Map<ItemKind, number>();
  const picked: { kind: ItemKind; id: string; card: Card; rarity: Rarity }[] = [];
  for (let i = 0; i < count; i++) {
    const k = kinds[i];
    const at = taken.get(k) ?? 0;
    const row = pools.get(k)?.[at];
    if (!row) return error("gacha pool is empty", 503);
    taken.set(k, at + 1);
    let card: Card = {};
    try {
      card = JSON.parse(row.body) as Card;
    } catch {
      // 壊れた札は題だけ id で出す。
    }
    picked.push({ kind: k, id: row.id.slice(row.id.indexOf(":") + 1), card, rarity: rarities[i] });
  }

  // 引き落とし → 記録 → 称号。引き落としが入らなければ (残高不足・無料の 2 回目) 後ろも入らない。
  const drawId = crypto.randomUUID();
  const now = new Date();
  const nowIso = now.toISOString();
  const stmts = [
    db
      .prepare(
        `INSERT INTO point_events (uid, kind, target, points, jst_day, created_at)
         SELECT ?1, 'gacha', ?2, ?3, ?4, ?5
          WHERE (SELECT COALESCE(SUM(points), 0) FROM point_events WHERE uid = ?1) >= ?6
            AND (?7 = 0 OR NOT EXISTS (SELECT 1 FROM gacha_draws WHERE uid = ?1))`
      )
      .bind(uid, drawId, -cost, jstDay(now.getTime()), nowIso, cost, free ? 1 : 0),
    db
      .prepare(`INSERT INTO gacha_draws (id, uid, count, cost, created_at) SELECT ?, ?, ?, ?, ? WHERE changes() > 0`)
      .bind(drawId, uid, count, cost, nowIso),
    ...picked.map((p) =>
      db
        .prepare(
          `INSERT INTO gacha_titles (uid, item_kind, item_id, rarity, title, brand_id, color, count, first_drawn_at, last_drawn_at)
           SELECT ?1, ?2, ?3, ?4, ?5, ?6, ?7, 1, ?8, ?8 WHERE EXISTS (SELECT 1 FROM gacha_draws WHERE id = ?9)
           ON CONFLICT (uid, item_kind, item_id, rarity) DO UPDATE SET count = count + 1, last_drawn_at = excluded.last_drawn_at
           RETURNING count`
        )
        .bind(uid, p.kind, p.id, p.rarity, p.card.title ?? p.id, brandIdOf(p.kind, p.id, p.card), p.card.color ?? null, nowIso, drawId)
    ),
  ];
  await upsertUser(env, uid);
  const written = await db.batch<{ count: number }>(stmts);
  if (!written[0].meta.changes) {
    const balance = await pointBalance(db, uid);
    return json({ error: "not_enough_points", balance, cost }, 409, PRIVATE);
  }

  const items: DrawnItem[] = [];
  for (let i = 0; i < picked.length; i++) {
    const p = picked[i];
    const n = written[i + 2]?.results?.[0]?.count ?? 1;
    let preview: string | null = null;
    if (p.kind === "song") preview = p.id;
    else if (p.kind === "idol" && rank(p.rarity) >= rank("SSR")) preview = await soloSong(master, p.id);
    items.push({
      kind: p.kind,
      id: p.id,
      title: p.card.title ?? p.id,
      brand: p.card.brand ?? null,
      brandId: brandIdOf(p.kind, p.id, p.card),
      color: p.card.color ?? null,
      rarity: p.rarity,
      from: promotionFrom(p.rarity, rand),
      isNew: n === 1,
      count: n,
      previewSongId: preview,
    });
  }
  const effect = decideEffect(items, rand);
  return json({ draw: { id: drawId, cost, balance: balanceBefore - cost }, effect, items }, 201, PRIVATE);
}

interface TitleRow {
  item_kind: string;
  item_id: string;
  rarity: string;
  title: string;
  brand_id: string | null;
  color: string | null;
  count: number;
  first_drawn_at: string;
}

const presentTitle = (r: TitleRow) => ({
  kind: r.item_kind,
  id: r.item_id,
  rarity: r.rarity,
  title: r.title,
  brandId: r.brand_id,
  color: r.color,
  count: r.count,
  firstDrawnAt: r.first_drawn_at,
});

async function getTitles(ctx: RouteContext): Promise<Response> {
  const { env, json, error } = ctx;
  const user = await getAuthUser(ctx.request, env);
  if (!user) return error("Unauthorized", 401);
  const [titles, worn] = await Promise.all([
    env.DB.prepare(
      `SELECT item_kind, item_id, rarity, title, brand_id, color, count, first_drawn_at FROM gacha_titles WHERE uid = ?
        ORDER BY CASE rarity WHEN 'UR' THEN 0 WHEN 'SSR' THEN 1 WHEN 'SR' THEN 2 WHEN 'R' THEN 3 ELSE 4 END, last_drawn_at DESC
        LIMIT 2000`
    )
      .bind(user.uid)
      .all<TitleRow>(),
    readWorn(env.DB, user.uid),
  ]);
  return json({ titles: (titles.results ?? []).map(presentTitle), worn }, 200, PRIVATE);
}

async function readWorn(db: D1Database, uid: string) {
  const row = await db
    .prepare(
      `SELECT t.item_kind, t.item_id, t.rarity, t.title, t.brand_id, t.color, t.count, t.first_drawn_at
         FROM gacha_worn w JOIN gacha_titles t
           ON t.uid = w.uid AND t.item_kind = w.item_kind AND t.item_id = w.item_id AND t.rarity = w.rarity
        WHERE w.uid = ?`
    )
    .bind(uid)
    .first<TitleRow>();
  return row ? presentTitle(row) : null;
}

async function putTitle(ctx: RouteContext): Promise<Response> {
  const { env, json, error } = ctx;
  const user = await getAuthUser(ctx.request, env);
  if (!user) return error("Unauthorized", 401);
  const input = await readJsonBody(ctx);
  if (input instanceof Response) return input;
  const [inactive, rl] = await Promise.all([requireActiveUser(ctx, user), checkRateLimit(env.DB, user.uid, "gacha_title")]);
  if (inactive) return inactive;
  if (!rl.allowed) return ctx.rateLimitResponse(rl.used, rl.limit, rl.reset_at);
  const uid = user.uid;

  if (input.kind === null) {
    await env.DB.prepare("DELETE FROM gacha_worn WHERE uid = ?").bind(uid).run();
    return json({ worn: null }, 200, PRIVATE);
  }
  const { kind, id, rarity } = input;
  if (!(KINDS as readonly unknown[]).includes(kind)) return error("kind is invalid");
  if (typeof id !== "string" || id.length === 0 || id.length > 200) return error("id is invalid");
  if (!(RARITIES as readonly unknown[]).includes(rarity)) return error("rarity is invalid");
  // 持っている称号だけ付けられる。
  const res = await env.DB.prepare(
    `INSERT INTO gacha_worn (uid, item_kind, item_id, rarity, updated_at)
     SELECT ?1, ?2, ?3, ?4, ?5 WHERE EXISTS (
       SELECT 1 FROM gacha_titles WHERE uid = ?1 AND item_kind = ?2 AND item_id = ?3 AND rarity = ?4)
     ON CONFLICT (uid) DO UPDATE SET item_kind = excluded.item_kind, item_id = excluded.item_id,
       rarity = excluded.rarity, updated_at = excluded.updated_at`
  )
    .bind(uid, kind, id, rarity, new Date().toISOString())
    .run();
  if (!res.meta.changes) return error("title not owned", 404);
  return json({ worn: await readWorn(env.DB, uid) }, 200, PRIVATE);
}

/** テストから乱数を差し替えて引くため。 */
export const __testing = { draw };
