// routes/gacha.ts — 称号ガチャ。Pポイント (points.ts) で引き、曲・アイドル・ユニット・ライブの称号が当たる。
//
//   GET  /me/points    — 残高・今日ついた点・1 日の上限・値段・今日の10連が無料か・選べるSSRの残り・ポイントがつくこと
//   POST /gacha/draw   — 引く。本文 { count: 1 | 10, brand?: "ml" など }。ブランドを選ぶと 1 回 30pt、
//                         ALL (brand 無し) なら 20pt。ALL の 10 連は 1 日 1 回 0pt。
//                         brand: "song" は楽曲のガチャ (全ブランドの曲だけ。1 回 30pt)。
//   POST /gacha/pick   — UR がもう一度出たときに、好きな SSR を 1 つもらう。本文 { pickId, kind, id }
//   GET  /me/titles    — 持っている称号と、P名刺に付けている称号
//   PUT  /me/title     — P名刺に付ける ({ kind, id, rarity })。外すのは { kind: null }
//
// 2026-12-18 fuga「Pポイント的なもの作って…楽曲ガチャとかで称号手に入る」。
// 2026-12-20 fuga「同じキャラでもN,R,SR,SSR、URがあったらいい」「ブランド別でガチャ…全部入りの方が単価安く」。
// 2026-12-26 fuga「同じ曲やアイドル同士で昇格の方がいいな」「UR被りは好きなSSRと交換できるとか」。
// 2026-12-27 fuga「この形で作る」「毎日10連無料！」。
// 2026-12-29 fuga「楽曲限定ガチャもあるとよさそう」。
//
// 決め方:
//   - 1 枚ごとにレア度を決め (RARITY_PER_MILLE)、別に種類を決める (KIND_WEIGHTS)。1 回の 10 連の中で同じものは出ない。
//   - 称号は 1 つのもの (曲・アイドル・ユニット・ライブ) につき 1 つ。もう一度出たら 1 段上がる
//     (出たレア度の方が高ければ、そのレア度になる)。
//   - UR がもう一度出たら、同じガチャの中から好きなものを 1 つ SSR でもらえる (gacha_picks)。
//     SSR より下のものが無ければ、SSR を 1 つ UR にできる。
//   - 10 回引くと SR 以上が 1 枚入る (入らなかったら最後の 1 枚を SR 以上で引き直す)。
//     持っていないものも 3 つ入る (残りが 3 つより少なければ、その数だけ)。
//   - Other (カバー曲や、アイマス以外のフェス) はどのガチャにも入れない。前に引いた称号は残る。
//   - そのガチャの中身が全部 UR になったら、もう引けない (409 all_ur)。
//   - 出るものはマスタ (MASTER_DB の札) から。曲は Ver.・Remix・REM@STER を除く。ユニットは曲のあるものだけ。
//     ライブは「〜出演部分」を除く。足りない種類は曲で埋める。
//   - 使ったポイントは point_events に負の点で 1 行 (target は引いた記録の id)。残高が足りなければ 409。
//     残高の確認と引き落とし・記録・称号の書き込みは 1 つの batch。読んだ後にほかの回が先に書いていたら
//     (引いた回数で見分ける) 何も書かずに読み直すので、同時に 2 回押しても二重には引けず、昇格も数え落とさない。
//
// 演出 (effect) はサーバーが決めて返す。アプリは受け取ったとおりに見せる (演出から結果を当てさせないため、
// 結果より上の色は出さない):
//   cue       開演の合図の色 (white | gold | rainbow)。gold は SR 以上、rainbow は SSR 以上があるときだけ出る
//   closeups  ステージに 3 回寄るときの色。前より下がらず、3 回目はいちばん上のレア度の色
//   puchun    プチュン (暗転)。UR のときだけ
//   urBrand   UR のときのブランドの小ネタ (ml・cg・765as・gakuen・sc)。SideM はまだ無い (あとで募集する)
//   各称号の from はめくるときに先に見せるレア度。もう一度出て上がったときは、持っていたレア度。
//   新しく出たものは 2 割で 1 つ下。
//   もう持っている UR が出た回は、演出では SSR として扱う (集めきる頃に毎回 UR の演出になるのを防ぐ)。

import { communityDocs } from "./community_doc";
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

/** 1 回の値段。ブランドや楽曲に絞ると高い。アプリは song があるときだけ、楽曲の券を出す。 */
export const COST = { all: 20, brand: 30, song: 30 } as const;

/** ALL の無料の 1 日 1 回は、この枚数で引くとき。 */
export const DAILY_FREE_COUNT = 10;
/** 10 連に必ず入る、持っていないものの数。 */
export const NEW_PER_TEN = 3;

/** 選べるブランド (札の themeKey の brand:xxx と、アイドルの id の頭)。 */
export const GACHA_BRANDS = ["765as", "876", "961", "cg", "ml", "sidem", "sc", "gakuen"] as const;
/** 楽曲のガチャ。ブランドと同じ欄 (draw の brand・gacha_picks.brand) に入れる。アプリのコアの GACHA_SONGS と同じ。 */
export const SONG_POOL = "song";
/** draw の brand に入れられるもの (ALL は無し)。 */
const DRAW_POOLS: readonly string[] = [...GACHA_BRANDS, SONG_POOL];
/** ALL にも入れない区分 (「カバー・外部」と「アイマス他」)。アプリのコアの GACHA_EXCLUDED_BRANDS と同じ。 */
const EXCLUDED_BRANDS = ["other", "imas"];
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
  /** はじめて出たか (どのレア度でも持っていなかった)。 */
  isNew: boolean;
  /** そのものが出た回数 (今回の分まで)。 */
  count: number;
  /** もう一度出て上がったとき、持っていたレア度 (無ければ null)。 */
  promotedFrom: Rarity | null;
  /** UR がもう一度出たとき、好きな SSR を選ぶための id (無ければ null)。 */
  pickId: string | null;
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

/**
 * 10 回引いて SR 以上が 1 枚も無かったときの、確定の 1 枚。
 * SSR と UR はふつうの 1 回と同じ割合 (4.5%・0.5%) で、残り (95%) は SR。
 */
function rollSrOrBetter(rand: Rand): Rarity {
  const x = rand() * 1000;
  if (x >= 1000 - RARITY_PER_MILLE.UR) return "UR";
  if (x >= 1000 - RARITY_PER_MILLE.UR - RARITY_PER_MILLE.SSR) return "SSR";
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
  const puchun = top === "UR";
  let urBrand: string | null = null;
  if (top === "UR") {
    const b = items.find((i) => i.rarity === "UR")?.brandId ?? null;
    urBrand = b && UR_EGG_BRANDS.has(b) ? b : null;
  }
  return { cue: STAGES[cue], closeups, puchun, urBrand };
}

/** もう一度出たときのレア度。1 段上がる。出たレア度の方が高ければ、そのレア度。 */
export function rarityAfterRepeat(held: Rarity, drawn: Rarity): Rarity {
  return RARITIES[Math.max(rank(drawn), Math.min(rank(held) + 1, rank("UR")))];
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

const keyOf = (kind: ItemKind, id: string) => `${kind}:${id}`;

/** 種類ごとの、そのガチャに入っているものの id (札の id から種類の頭を除いたもの)。 */
type Pool = Record<ItemKind, string[]>;

/**
 * ガチャに入っているもの全部。brand を選んでいればそのブランドだけ。ALL は Other を除く全部 (ブランドの無いものは入る)。
 * 楽曲 (SONG_POOL) は、ALL に入っている曲だけ。
 */
async function loadPool(master: D1Database, key: string | null): Promise<Pool> {
  const songsOnly = key === SONG_POOL;
  const brand = songsOnly ? null : key;
  // 札の id は「種類:」で始まる。範囲で書いて、ほかの種類の札を読まない (":" の次の文字は ";")。
  const cards = (kind: ItemKind) => `kind = 'card' AND id >= '${kind}:' AND id < '${kind};'`;
  const idolBrand = "substr(id, 6, instr(substr(id, 6), '_') - 1)";
  // ALL は外す区分だけを落とす。ブランドの無い札 (NULL) は残す。
  const brandIs = (path: string) =>
    brand ? `json_extract(${path}) = ?` : `COALESCE(json_extract(${path}), '') NOT IN (${EXCLUDED_BRANDS.map(() => "?").join(",")})`;
  const brandBinds = brand ? [brand] : EXCLUDED_BRANDS;
  const theme = `AND ${brandIs("body, '$.themeKey'")}`;
  const themeBinds = brandBinds.map((b) => `brand:${b}`);
  const idolBrands = brand ? [brand] : [...GACHA_BRANDS];
  const songs = master.prepare(`SELECT id FROM docs WHERE ${cards("song")} AND ${ORIGINAL_SONG} ${theme}`).bind(...themeBinds);
  const strip = (r: D1Result<{ id: string }>) => (r.results ?? []).map((x) => x.id.slice(x.id.indexOf(":") + 1));
  if (songsOnly) return { song: strip(await songs.all<{ id: string }>()), idol: [], unit: [], event: [] };
  const res = await master.batch<{ id: string }>([
    songs,
    master.prepare(`SELECT id FROM docs WHERE ${cards("idol")} AND ${idolBrand} IN (${idolBrands.map(() => "?").join(",")})`).bind(...idolBrands),
    master
      .prepare(
        `SELECT 'unit:' || u.id AS id FROM docs u JOIN docs c ON c.kind = 'card' AND c.id = 'unit:' || u.id
          WHERE u.kind = 'unit' AND json_extract(u.body, '$.song_count') >= 1
            AND ${brandIs("u.body, '$.brand.id'")}`
      )
      .bind(...brandBinds),
    master
      .prepare(`SELECT id FROM docs WHERE ${cards("event")} AND json_extract(body, '$.title') NOT LIKE '%出演部分%' ${theme}`)
      .bind(...themeBinds),
  ]);
  return { song: strip(res[0]), idol: strip(res[1]), unit: strip(res[2]), event: strip(res[3]) };
}

/** 選んだものの札 (題・色など)。 */
async function loadCards(master: D1Database, items: { kind: ItemKind; id: string }[]): Promise<Map<string, Card>> {
  if (items.length === 0) return new Map();
  const keys = items.map((i) => keyOf(i.kind, i.id));
  const { results } = await master
    .prepare(`SELECT id, body FROM docs WHERE kind = 'card' AND id IN (${keys.map(() => "?").join(",")})`)
    .bind(...keys)
    .all<CardRow>();
  const out = new Map<string, Card>();
  for (const r of results ?? []) {
    try {
      out.set(r.id, JSON.parse(r.body) as Card);
    } catch {
      // 壊れた札は題だけ id で出す。
    }
  }
  return out;
}

/**
 * count 枚分の中身を選ぶ。1 回の中で同じものは出ない (中身が count より少なければ、その数だけになる)。
 * 10 連なら、持っていないものを NEW_PER_TEN 個入れる。
 */
export function pickItems(pool: Pool, owned: ReadonlySet<string>, count: number, rand: Rand): { kind: ItemKind; id: string }[] {
  const at = (n: number) => Math.min(n - 1, Math.floor(rand() * n));
  const rest: Pool = { song: [...pool.song], idol: [...pool.idol], unit: [...pool.unit], event: [...pool.event] };
  const take = (kind: ItemKind, i: number) => {
    const list = rest[kind];
    const id = list[i];
    list[i] = list[list.length - 1];
    list.pop();
    return { kind, id };
  };
  const out: { kind: ItemKind; id: string }[] = [];
  while (out.length < count) {
    const want = rollKind(rand);
    const kind = rest[want].length > 0 ? want : rest.song.length > 0 ? "song" : KINDS.find((k) => rest[k].length > 0);
    if (!kind) break;
    out.push(take(kind, at(rest[kind].length)));
  }
  if (count < 10) return out;

  // 持っていないものが足りなければ、持っているものと入れ替える。種類は、なるべく元と同じにする。
  const isOwned = (i: { kind: ItemKind; id: string }) => owned.has(keyOf(i.kind, i.id));
  let missing = NEW_PER_TEN - out.filter((i) => !isOwned(i)).length;
  for (let n = 0; n < out.length && missing > 0; n++) {
    if (!isOwned(out[n])) continue;
    const kinds = [out[n].kind, ...KINDS.filter((k) => k !== out[n].kind)];
    const kind = kinds.find((k) => rest[k].some((id) => !owned.has(keyOf(k, id))));
    if (!kind) break;
    const fresh = rest[kind].flatMap((id, i) => (owned.has(keyOf(kind, id)) ? [] : [i]));
    out[n] = take(kind, fresh[at(fresh.length)]);
    missing--;
  }
  return out;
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
  { method: "GET", path: "/me/points", handler: (ctx) => getPoints(ctx), doc: communityDocs.points },
  { method: "POST", path: "/gacha/draw", handler: (ctx) => draw(ctx), doc: communityDocs.draw },
  { method: "POST", path: "/gacha/pick", handler: (ctx) => pick(ctx), doc: communityDocs.pick },
  { method: "GET", path: "/me/titles", handler: (ctx) => getTitles(ctx), doc: communityDocs.titles },
  { method: "PUT", path: "/me/title", handler: (ctx) => putTitle(ctx), doc: communityDocs.wearTitle },
];

/** 日本時間の今日の 0 時 (created_at と比べる形)。 */
const jstDayStart = (now: number) => new Date(`${jstDay(now)}T00:00:00+09:00`).toISOString();

/** ALL の 10 連の無料を、今日まだ使っていないか。 */
async function dailyFreeLeft(db: D1Database, uid: string, now: number): Promise<boolean> {
  const row = await db
    .prepare("SELECT 1 FROM gacha_draws WHERE uid = ? AND created_at >= ? AND cost = 0 AND count = ? LIMIT 1")
    .bind(uid, jstDayStart(now), DAILY_FREE_COUNT)
    .first();
  return !row;
}

interface PickRow {
  id: string;
  brand: string | null;
  item_kind: string;
  item_id: string;
  title: string;
}

/** まだ選んでいない SSR (古い順)。 */
async function openPicks(db: D1Database, uid: string) {
  const { results } = await db
    .prepare(
      "SELECT id, brand, item_kind, item_id, title FROM gacha_picks WHERE uid = ? AND used_at IS NULL ORDER BY created_at, id LIMIT 200"
    )
    .bind(uid)
    .all<PickRow>();
  return (results ?? []).map((r) => ({ id: r.id, brand: r.brand, kind: r.item_kind, itemId: r.item_id, title: r.title }));
}

async function getPoints(ctx: RouteContext): Promise<Response> {
  const { env, json, error } = ctx;
  const user = await getAuthUser(ctx.request, env);
  if (!user) return error("Unauthorized", 401);
  if (await checkIsAdmin(env, user.uid)) await refillAdminPoints(env.DB, user.uid);
  const now = Date.now();
  const [balance, today, free, picks] = await Promise.all([
    pointBalance(env.DB, user.uid),
    pointsToday(env.DB, user.uid),
    dailyFreeLeft(env.DB, user.uid, now),
    openPicks(env.DB, user.uid),
  ]);
  const rules = Object.entries(POINT_RULES).map(([kind, r]) => ({
    kind,
    points: r.points,
    dailyCap: "dailyCap" in r ? r.dailyCap : null,
  }));
  return json(
    {
      balance,
      today,
      dailyCap: DAILY_CAP,
      // 前の版のアプリが読む欄。はじめの 1 回の無料は、毎日の 10 連の無料に置き換えた。
      firstDrawFree: false,
      cost: COST,
      dailyFree: { count: DAILY_FREE_COUNT, available: free },
      picks,
      rules,
    },
    200,
    PRIVATE
  );
}

/** 持っている称号 1 つ (昔の行はレア度ごとに分かれているので、いちばん上のレア度にまとめたもの)。 */
interface Held {
  rarity: Rarity;
  count: number;
  firstDrawnAt: string;
}

/**
 * 引く・選ぶたびに増える数。読んだときの値を書き込みの条件にして、間にほかの回が入っていたら書かない。
 * ?1 は uid。
 */
const VERSION_SQL = `(SELECT COUNT(*) FROM gacha_draws WHERE uid = ?1)
  + (SELECT COUNT(*) FROM gacha_picks WHERE uid = ?1 AND used_at IS NOT NULL)`;

async function loadHeld(db: D1Database, uid: string): Promise<{ version: number; held: Map<string, Held> }> {
  const [v, t] = await db.batch<{ v: number; item_kind: string; item_id: string; rarity: Rarity; count: number; first_drawn_at: string }>([
    db.prepare(`SELECT ${VERSION_SQL} AS v`).bind(uid),
    db.prepare("SELECT item_kind, item_id, rarity, count, first_drawn_at FROM gacha_titles WHERE uid = ?").bind(uid),
  ]);
  const held = new Map<string, Held>();
  for (const r of t.results ?? []) {
    const key = `${r.item_kind}:${r.item_id}`;
    const h = held.get(key);
    held.set(key, {
      rarity: h && rank(h.rarity) >= rank(r.rarity) ? h.rarity : r.rarity,
      count: (h?.count ?? 0) + r.count,
      firstDrawnAt: h && h.firstDrawnAt < r.first_drawn_at ? h.firstDrawnAt : r.first_drawn_at,
    });
  }
  return { version: v.results?.[0]?.v ?? 0, held };
}

/**
 * 称号を 1 つ、そのレア度で持たせる文。昔の低いレア度の行は消し、P名刺に付けていれば上のレア度に付け替える。
 * `when` は書いてよいかの条件 (?1 = uid、?2 = 引いた記録や選んだ記録の id)。
 */
function grantStatements(
  db: D1Database,
  uid: string,
  when: { sql: string; id: string },
  item: { kind: ItemKind; id: string; card: Card },
  rarity: Rarity,
  held: Held | undefined,
  nowIso: string
): D1PreparedStatement[] {
  const stmts = [
    db
      .prepare(
        `INSERT INTO gacha_titles (uid, item_kind, item_id, rarity, title, brand_id, color, count, first_drawn_at, last_drawn_at)
         SELECT ?1, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, ?11 WHERE ${when.sql}
         ON CONFLICT (uid, item_kind, item_id, rarity) DO UPDATE SET count = excluded.count, last_drawn_at = excluded.last_drawn_at`
      )
      .bind(
        uid,
        when.id,
        item.kind,
        item.id,
        rarity,
        item.card.title ?? item.id,
        brandIdOf(item.kind, item.id, item.card),
        item.card.color ?? null,
        (held?.count ?? 0) + 1,
        held?.firstDrawnAt ?? nowIso,
        nowIso
      ),
  ];
  if (held) {
    stmts.push(
      db
        .prepare(`DELETE FROM gacha_titles WHERE uid = ?1 AND item_kind = ?3 AND item_id = ?4 AND rarity <> ?5 AND ${when.sql}`)
        .bind(uid, when.id, item.kind, item.id, rarity),
      db
        .prepare(`UPDATE gacha_worn SET rarity = ?5 WHERE uid = ?1 AND item_kind = ?3 AND item_id = ?4 AND ${when.sql}`)
        .bind(uid, when.id, item.kind, item.id, rarity)
    );
  }
  return stmts;
}

/** 読んだ後にほかの回が先に書いていたとき、読み直す回数。 */
const MAX_TRIES = 4;

async function draw(ctx: RouteContext, rand: Rand = defaultRand): Promise<Response> {
  const { env, json, error } = ctx;
  const user = await getAuthUser(ctx.request, env);
  if (!user) return error("Unauthorized", 401);
  const input = await readJsonBody(ctx);
  if (input instanceof Response) return input;
  const count = input.count === 1 ? 1 : input.count === 10 ? 10 : null;
  if (count === null) return error("count must be 1 or 10");
  const rawBrand = input.brand ?? null;
  if (rawBrand !== null && (typeof rawBrand !== "string" || !DRAW_POOLS.includes(rawBrand))) {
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

  let pool: Pool | null = null;
  for (let tries = 0; tries < MAX_TRIES; tries++) {
    const now = Date.now();
    const nowIso = new Date(now).toISOString();
    const free = count === DAILY_FREE_COUNT && brand === null && (await dailyFreeLeft(db, uid, now));
    const cost = free ? 0 : count * (brand === SONG_POOL ? COST.song : brand ? COST.brand : COST.all);
    // 先に残高だけ見て、足りなければマスタを引かずに返す (本当の確認は下の batch の中)。
    const balance = await pointBalance(db, uid);
    if (balance < cost) return json({ error: "not_enough_points", balance, cost }, 409, PRIVATE);

    pool ??= await loadPool(master, brand);
    const { version, held } = await loadHeld(db, uid);
    const all = KINDS.flatMap((k) => pool![k].map((id) => keyOf(k, id)));
    if (all.length === 0) return error("gacha pool is empty", 503);
    if (all.every((k) => held.get(k)?.rarity === "UR")) return json({ error: "all_ur", balance, cost }, 409, PRIVATE);

    const chosen = pickItems(pool, new Set(held.keys()), count, rand);
    const rarities = rollRarities(chosen.length, rand);
    const cards = await loadCards(master, chosen);
    const drawId = crypto.randomUUID();
    const picked = chosen.map((c, i) => {
      const before = held.get(keyOf(c.kind, c.id));
      const again = before?.rarity === "UR";
      return {
        ...c,
        card: cards.get(keyOf(c.kind, c.id)) ?? {},
        before,
        rarity: before ? rarityAfterRepeat(before.rarity, rarities[i]) : rarities[i],
        pickId: again ? crypto.randomUUID() : null,
      };
    });

    // 引き落とし → 記録 → 称号。引き落としが入らなければ (残高不足・無料の 2 回目・ほかの回が先) 後ろも入らない。
    const drawn = { sql: "EXISTS (SELECT 1 FROM gacha_draws WHERE id = ?2)", id: drawId };
    const stmts = [
      db
        .prepare(
          `INSERT INTO point_events (uid, kind, target, points, jst_day, created_at)
           SELECT ?1, 'gacha', ?2, ?3, ?4, ?5
            WHERE (SELECT COALESCE(SUM(points), 0) FROM point_events WHERE uid = ?1) >= ?6
              AND ${VERSION_SQL} = ?7`
        )
        .bind(uid, drawId, -cost, jstDay(now), nowIso, cost, version),
      db
        .prepare(`INSERT INTO gacha_draws (id, uid, count, cost, created_at) SELECT ?, ?, ?, ?, ? WHERE changes() > 0`)
        .bind(drawId, uid, count, cost, nowIso),
      ...picked.flatMap((p) => grantStatements(db, uid, drawn, p, p.rarity, p.before, nowIso)),
      ...picked
        .filter((p) => p.pickId)
        .map((p) =>
          db
            .prepare(
              `INSERT INTO gacha_picks (id, uid, draw_id, brand, item_kind, item_id, title, created_at)
               SELECT ?3, ?1, ?2, ?4, ?5, ?6, ?7, ?8 WHERE ${drawn.sql}`
            )
            .bind(uid, drawId, p.pickId, brand, p.kind, p.id, p.card.title ?? p.id, nowIso)
        ),
    ];
    await upsertUser(env, uid);
    const written = await db.batch(stmts);
    if (!written[0].meta.changes) continue;

    const items: DrawnItem[] = [];
    for (const p of picked) {
      let preview: string | null = null;
      if (p.kind === "song") preview = p.id;
      else if (p.kind === "idol" && rank(p.rarity) >= rank("SSR")) preview = await soloSong(master, p.id);
      const promotedFrom = p.before && p.before.rarity !== "UR" ? p.before.rarity : null;
      items.push({
        kind: p.kind,
        id: p.id,
        title: p.card.title ?? p.id,
        brand: p.card.brand ?? null,
        brandId: brandIdOf(p.kind, p.id, p.card),
        color: p.card.color ?? null,
        rarity: p.rarity,
        from: p.before ? promotedFrom : promotionFrom(p.rarity, rand),
        isNew: !p.before,
        count: (p.before?.count ?? 0) + 1,
        promotedFrom,
        pickId: p.pickId,
        previewSongId: preview,
      });
    }
    const effect = decideEffect(items.map((i) => (i.pickId ? { ...i, rarity: "SSR" as const } : i)), rand);
    return json({ draw: { id: drawId, cost, balance: balance - cost }, effect, items }, 201, PRIVATE);
  }
  return error("busy", 503);
}

/** UR がもう一度出たときに、同じガチャの中から好きなものを 1 つ SSR でもらう。 */
async function pick(ctx: RouteContext): Promise<Response> {
  const { env, json, error } = ctx;
  const user = await getAuthUser(ctx.request, env);
  if (!user) return error("Unauthorized", 401);
  const input = await readJsonBody(ctx);
  if (input instanceof Response) return input;
  const { pickId, kind, id } = input;
  if (typeof pickId !== "string" || pickId.length === 0 || pickId.length > 100) return error("pickId is invalid");
  if (!(KINDS as readonly unknown[]).includes(kind)) return error("kind is invalid");
  if (typeof id !== "string" || id.length === 0 || id.length > 200) return error("id is invalid");
  const itemKind = kind as ItemKind;
  const [inactive, isAdmin, rl] = await Promise.all([
    requireActiveUser(ctx, user),
    checkIsAdmin(env, user.uid),
    checkRateLimit(env.DB, user.uid, "gacha_pick"),
  ]);
  if (inactive) return inactive;
  if (!rl.allowed && !isAdmin) return ctx.rateLimitResponse(rl.used, rl.limit, rl.reset_at);
  const master = env.MASTER_DB;
  if (!master) return error("gacha is not available", 503);
  const uid = user.uid;
  const db = env.DB;

  const row = await db
    .prepare("SELECT id, brand, item_kind, item_id, title FROM gacha_picks WHERE id = ? AND uid = ? AND used_at IS NULL")
    .bind(pickId, uid)
    .first<PickRow>();
  if (!row) return error("pick not found", 404);
  const pool = await loadPool(master, row.brand);
  if (!pool[itemKind].includes(id)) return error("item is not in this gacha", 404);
  const card = (await loadCards(master, [{ kind: itemKind, id }])).get(keyOf(itemKind, id)) ?? {};

  for (let tries = 0; tries < MAX_TRIES; tries++) {
    const { version, held } = await loadHeld(db, uid);
    const before = held.get(keyOf(itemKind, id));
    let rarity: Rarity = "SSR";
    if (before && rank(before.rarity) >= rank("SSR")) {
      // SSR より下が残っているうちは、そちらから選ぶ。全部 SSR 以上なら、SSR を UR にできる。
      const lower = KINDS.some((k) => pool[k].some((x) => rank(held.get(keyOf(k, x))?.rarity ?? "N") < rank("SSR")));
      if (lower || before.rarity === "UR") return json({ error: "already_ssr" }, 409, PRIVATE);
      rarity = "UR";
    }
    const nowIso = new Date().toISOString();
    // 使った印には、この呼び出しだけの値を入れる (同時に 2 回押しても、片方しか称号を書かない)。
    const token = `${nowIso}#${crypto.randomUUID()}`;
    const used = { sql: "EXISTS (SELECT 1 FROM gacha_picks WHERE uid = ?1 AND used_at = ?2)", id: token };
    const written = await db.batch([
      db
        .prepare(
          `UPDATE gacha_picks SET used_at = ?2, picked_kind = ?3, picked_id = ?4
            WHERE id = ?5 AND uid = ?1 AND used_at IS NULL AND ${VERSION_SQL} = ?6`
        )
        .bind(uid, token, itemKind, id, pickId, version),
      ...grantStatements(db, uid, used, { kind: itemKind, id, card }, rarity, before, nowIso),
    ]);
    if (!written[0].meta.changes) {
      const still = await db.prepare("SELECT 1 FROM gacha_picks WHERE id = ? AND used_at IS NULL").bind(pickId).first();
      if (!still) return error("pick not found", 404);
      continue;
    }
    const item: DrawnItem = {
      kind: itemKind,
      id,
      title: card.title ?? id,
      brand: card.brand ?? null,
      brandId: brandIdOf(itemKind, id, card),
      color: card.color ?? null,
      rarity,
      from: before?.rarity ?? null,
      isNew: !before,
      count: (before?.count ?? 0) + 1,
      promotedFrom: before?.rarity ?? null,
      pickId: null,
      previewSongId: itemKind === "song" ? id : itemKind === "idol" ? await soloSong(master, id) : null,
    };
    return json({ item, picks: await openPicks(db, uid) }, 201, PRIVATE);
  }
  return error("busy", 503);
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

/** レア度の高い順 (UR から)。 */
const RARITY_ORDER = "CASE t.rarity WHEN 'UR' THEN 0 WHEN 'SSR' THEN 1 WHEN 'SR' THEN 2 WHEN 'R' THEN 3 ELSE 4 END";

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
      `SELECT item_kind, item_id, rarity, title, brand_id, color, count, first_drawn_at FROM gacha_titles t WHERE uid = ?
        ORDER BY ${RARITY_ORDER}, last_drawn_at DESC
        LIMIT 20000`
    )
      .bind(user.uid)
      .all<TitleRow>(),
    readWorn(env.DB, user.uid),
  ]);
  // 前の版で引いた分は、同じものがレア度ごとに分かれている。いちばん上のレア度の 1 つにまとめて返す
  // (レア度の高い順に並んでいるので、先に来た行に枚数を足す)。
  const byItem = new Map<string, TitleRow>();
  for (const r of titles.results ?? []) {
    const key = `${r.item_kind}:${r.item_id}`;
    const top = byItem.get(key);
    if (top) top.count += r.count;
    else byItem.set(key, { ...r });
  }
  return json({ titles: [...byItem.values()].map(presentTitle), worn }, 200, PRIVATE);
}

async function readWorn(db: D1Database, uid: string) {
  // 前の版で付けた低いレア度が残っていても、いちばん上のレア度で返す (getTitles の一覧とそろえる)。
  const row = await db
    .prepare(
      `SELECT t.item_kind, t.item_id, t.rarity, t.title, t.brand_id, t.color, t.count, t.first_drawn_at
         FROM gacha_worn w JOIN gacha_titles t
           ON t.uid = w.uid AND t.item_kind = w.item_kind AND t.item_id = w.item_id
        WHERE w.uid = ? ORDER BY ${RARITY_ORDER} LIMIT 1`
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
