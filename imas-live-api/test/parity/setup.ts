// test/parity/setup.ts — 同じテストを旧の実装 (.parity-legacy/src、Hono 移行前の src の写し) にも流し、
// 新と旧の結果を比べる (npm run test:parity のときだけ setupFiles に入る。vitest.config.mts)。
//
// しくみ:
//   - テストが Worker を呼ぶ口 (support/worker.ts の fetchWorker / runScheduled) を横取りし、
//     同じ要求を新 → 旧の順に流す。テストには新の応答を返すので、テストの期待はそのまま新に掛かる。
//   - D1 は新 (DB) と旧 (DB_LEGACY) で別。テストが env.DB に直接書く準備の行は、両方に書く (tee)。
//     Worker を呼んでいる間は、その側の D1 だけに通す (テストが包んだ D1 のスタブもそのまま効く)。
//   - R2 (NOTE_IMAGES) とエッジのキャッシュ (caches.default) も、旧の側は別のものを使う。
//   - 乱数 (crypto.randomUUID / getRandomValues / Math.random) と時計 (Date) は、両方の側で同じ値にそろえる。
//   - 外への要求 (fetch) は新の側で実際に (テストの fetchMock に) 流して記録し、旧の側には記録を返す。
//     旧が送った要求は記録と比べる (テストの偽の CloudKit などを 2 回動かさないため)。
//   - テストの終わりに、D1 の全表と R2 の中身を比べる。
//   - 食い違いがあれば、そのテストを落として違いを並べる。
//
// 比べられないもの: ハンドラを直接呼ぶテスト (support/routes.ts の routeWith)。旧の実装には同じ口が無い。
// 同時に呼ぶテスト (Promise.all) は、ここで 1 本ずつに並べ直す (同時の競合そのものは比べない)。

import { env } from "cloudflare:test";
import { afterEach, beforeEach, vi } from "vitest";
// .parity-legacy は test/parity/prepare.mjs が作る (git には入れない)。型は見ない。
// @ts-ignore
import legacyWorker from "../../.parity-legacy/src/index";
// @ts-ignore
import { resetAppleMusicTokenCache as resetLegacyAppleMusicToken } from "../../.parity-legacy/src/apple_music_token";
import type { Env } from "../../src/env";
import srcWorker from "../../src/index";
import { runFetch, runScheduledOn, workerHooks, type WorkerEntry } from "../support/worker";
import { describeOutbound, diff, diffResponses, rebuild, shoot, sortRows, type Outbound, type ResponseShot } from "./compare";

type Side = "new" | "old";
const legacy = legacyWorker as WorkerEntry;
const newWorker = srcWorker as WorkerEntry;
const g = globalThis as { __paritySide?: Side };

type Bindings = typeof env & { DB_LEGACY: D1Database; NOTE_IMAGES_LEGACY: R2Bucket };
const bindings = env as Bindings;

// ---- D1 の tee ----

const TEE = Symbol("parity-tee");
type TeeDb = D1Database & { [TEE]: { a: D1Database; b: D1Database } };

/** tee そのもの。印 (TEE) はテストが {...env.DB} と広げると写るので、印ではなくこの集合で見分ける。 */
const tees = new WeakSet<object>();

function realOf(db: D1Database): D1Database {
  return tees.has(db) ? (db as TeeDb)[TEE].a : db;
}

/** 新 (a) と旧 (b) の D1 を 1 つに見せる。Worker を呼んでいる間はその側だけ、それ以外は両方に通す。 */
function teeD1(a: D1Database, b: D1Database): TeeDb {
  type Stmt = { [TEE]: { a: D1PreparedStatement; b: D1PreparedStatement } };
  const run = async <T>(sa: T, sb: T, f: (s: T) => Promise<unknown>) => {
    if (g.__paritySide === "new") return f(sa);
    if (g.__paritySide === "old") return f(sb);
    const [ra, rb] = await Promise.allSettled([f(sa), f(sb)]);
    if (ra.status === "rejected") throw ra.reason;
    if (rb.status === "rejected") issues.push(`テストの準備の文が旧の D1 だけで失敗した: ${String(rb.reason)}`);
    return ra.value;
  };
  const stmt = (sa: D1PreparedStatement, sb: D1PreparedStatement): D1PreparedStatement =>
    ({
      [TEE]: { a: sa, b: sb },
      bind: (...v: unknown[]) => stmt(sa.bind(...v), sb.bind(...v)),
      first: (col?: string) => run(sa, sb, (s) => (col === undefined ? s.first() : s.first(col))),
      all: () => run(sa, sb, (s) => s.all()),
      run: () => run(sa, sb, (s) => s.run()),
      raw: (opts?: { columnNames?: boolean }) => run(sa, sb, (s) => s.raw(opts as { columnNames: true })),
    }) as unknown as D1PreparedStatement;
  const pick = (stmts: D1PreparedStatement[], side: "a" | "b") =>
    stmts.map((s) => (s as unknown as Partial<Stmt>)[TEE]?.[side] ?? s);
  const tee = {
    [TEE]: { a, b },
    prepare: (sql: string) => stmt(a.prepare(sql), b.prepare(sql)),
    batch: (stmts: D1PreparedStatement[]) =>
      run(a, b, (db) => db.batch(pick(stmts, db === a ? "a" : "b"))) as ReturnType<D1Database["batch"]>,
    exec: (sql: string) => run(a, b, (db) => db.exec(sql)) as ReturnType<D1Database["exec"]>,
    dump: () => a.dump(),
    withSession: () => {
      throw new Error("parity: withSession は tee していない");
    },
  } as unknown as TeeDb;
  tees.add(tee);
  return tee;
}

// ---- R2 の tee ----

/** 新 (a) と旧 (b) の R2 を 1 つに見せる (D1 の tee と同じ。テストが src の関数を直接呼ぶ掃除などのため)。 */
function teeR2(a: R2Bucket, b: R2Bucket): R2Bucket {
  const side = () => (g.__paritySide === "old" ? b : g.__paritySide === "new" ? a : null);
  const read = <K extends "get" | "head" | "list">(k: K) =>
    ((...args: unknown[]) => ((side() ?? a)[k] as (...x: unknown[]) => unknown)(...args)) as R2Bucket[K];
  const tee = {
    get: read("get"),
    head: read("head"),
    list: read("list"),
    put: async (key: string, value: unknown, opts?: R2PutOptions) => {
      const one = side();
      if (one) return one.put(key, value as never, opts);
      // 本文は 1 回しか読めない形 (stream・Blob) があるので、先にバイト列にしてから両方に置く。
      const bytes =
        value instanceof ReadableStream ? await new Response(value).arrayBuffer()
        : value instanceof Blob ? await value.arrayBuffer()
        : value;
      const r = await a.put(key, bytes as never, opts);
      await b.put(key, bytes as never, opts);
      return r;
    },
    delete: async (keys: string | string[]) => {
      const one = side();
      if (one) return one.delete(keys);
      await Promise.all([a.delete(keys), b.delete(keys)]);
    },
  } as unknown as R2Bucket;
  tees.add(tee);
  return tee;
}

// ---- 1 本ずつ流す ----

let chain: Promise<unknown> = Promise.resolve();
function serial<T>(f: () => Promise<T>): Promise<T> {
  const next = chain.then(f, f);
  chain = next.catch(() => undefined);
  return next;
}

// ---- 乱数と時計 ----

let uuidSeq = 0;
let pairSeq = 0;

/** f の間だけ、乱数を seed から決まる値にし、時計を now に止める。 */
async function deterministic<T>(
  seed: number,
  uuidStart: number,
  now: number,
  randomLog: { side: Side; bytes: Uint8Array[] },
  f: () => Promise<T>
): Promise<{ value: T; uuidEnd: number }> {
  let n = uuidStart;
  let x = (seed * 2654435761) >>> 0 || 1;
  const next = () => {
    x ^= x << 13;
    x >>>= 0;
    x ^= x >>> 17;
    x ^= x << 5;
    x >>>= 0;
    return x;
  };
  const spies: Array<{ mockRestore(): void }> = [];
  if (!vi.isMockFunction(crypto.randomUUID)) {
    spies.push(
      vi.spyOn(crypto, "randomUUID").mockImplementation(() => {
        n++;
        return `00000000-0000-4000-8000-${n.toString(16).padStart(12, "0")}` as `${string}-${string}-${string}-${string}-${string}`;
      })
    );
  }
  if (vi.isMockFunction(crypto.getRandomValues)) {
    // テストが自分で差し替えている (mockImplementationOnce など)。新の側はテストの差し替えに通して受けた
    // バイト列を記録し、旧の側には同じ順に返す (テストの「1 回だけ」を新の側だけが使い切らないように)。
    const testMock = crypto.getRandomValues;
    let i = 0;
    const replace = (<A extends ArrayBufferView | null>(arr: A): A => {
      if (!arr) return arr;
      const u8 = new Uint8Array(arr.buffer, arr.byteOffset, arr.byteLength);
      if (randomLog.side === "new") {
        testMock.call(crypto, arr as unknown as Uint8Array);
        randomLog.bytes.push(u8.slice());
      } else {
        const rec = randomLog.bytes[i++];
        if (rec && rec.length === u8.length) u8.set(rec);
        else for (let k = 0; k < u8.length; k++) u8[k] = next() & 0xff;
      }
      return arr;
    }) as typeof crypto.getRandomValues;
    crypto.getRandomValues = replace;
    spies.push({ mockRestore: () => void (crypto.getRandomValues = testMock) });
  } else {
    spies.push(
      vi.spyOn(crypto, "getRandomValues").mockImplementation(<T extends ArrayBufferView | null>(arr: T): T => {
        if (arr) {
          const u8 = new Uint8Array(arr.buffer, arr.byteOffset, arr.byteLength);
          for (let i = 0; i < u8.length; i++) u8[i] = next() & 0xff;
        }
        return arr;
      })
    );
  }
  if (!vi.isMockFunction(Math.random)) spies.push(vi.spyOn(Math, "random").mockImplementation(() => next() / 2 ** 32));
  const faked = vi.isFakeTimers();
  if (!faked) vi.useFakeTimers({ toFake: ["Date"] });
  vi.setSystemTime(now);
  try {
    const value = await f();
    return { value, uuidEnd: n };
  } finally {
    if (faked) vi.setSystemTime(now);
    else vi.useRealTimers();
    for (const s of spies) s.mockRestore();
  }
}

// ---- キャッシュ ----

let legacyCache: Cache | null = null;

/**
 * テストが caches.default に直接置いた・消した応答を、旧の側のキャッシュにも同じようにする
 * (Worker を呼んでいない間だけ。Worker の中の読み書きは、それぞれの側のキャッシュに行く)。
 */
async function mirrorTestCacheWrites(): Promise<void> {
  legacyCache ??= await caches.open("parity-legacy");
  const cache = caches.default as Cache & { [TEE]?: true };
  if (cache[TEE]) return;
  const put = cache.put.bind(cache);
  const del = cache.delete.bind(cache);
  const old = legacyCache;
  Object.assign(cache, {
    [TEE]: true,
    put: async (req: RequestInfo | URL, res: Response) => {
      if (g.__paritySide !== undefined) return put(req, res);
      const copy = res.clone();
      await put(req, res);
      await old.put(req instanceof Request ? req.clone() : req, copy);
    },
    delete: async (req: RequestInfo | URL, opts?: CacheQueryOptions) => {
      if (g.__paritySide !== undefined) return del(req, opts);
      const r = await del(req, opts);
      await old.delete(req instanceof Request ? req.clone() : req, opts);
      return r;
    },
  });
}

async function withLegacyCache<T>(f: () => Promise<T>): Promise<T> {
  legacyCache ??= await caches.open("parity-legacy");
  const own = Object.getOwnPropertyDescriptor(caches, "default");
  Object.defineProperty(caches, "default", { value: legacyCache, configurable: true });
  try {
    return await f();
  } finally {
    if (own) Object.defineProperty(caches, "default", own);
    else delete (caches as { default?: Cache }).default;
  }
}

// ---- 外への要求 ----

interface Exchange {
  sent: Outbound;
  res?: ResponseShot;
  error?: string;
}

async function recording<T>(log: Exchange[], f: () => Promise<T>): Promise<T> {
  const inner = globalThis.fetch;
  globalThis.fetch = (async (input: RequestInfo | URL, init?: RequestInit) => {
    // テストが差し替えた fetch (vi.stubGlobal) は (url, init) で呼ばれる前提のものがあるので、受けた引数のまま渡す。
    const sent = await describeOutbound(input instanceof Request ? input.clone() : new Request(input, init));
    try {
      const res = await inner(input, init);
      const shot = await shoot(res);
      log.push({ sent, res: shot });
      return rebuild(shot);
    } catch (err) {
      log.push({ sent, error: String(err) });
      throw err;
    }
  }) as typeof fetch;
  try {
    return await f();
  } finally {
    globalThis.fetch = inner;
  }
}

async function replaying<T>(log: Exchange[], where: string, f: () => Promise<T>): Promise<T> {
  const inner = globalThis.fetch;
  let i = 0;
  globalThis.fetch = (async (input: RequestInfo | URL, init?: RequestInit) => {
    const sent = await describeOutbound(new Request(input, init));
    const ex = log[i++];
    if (!ex) {
      issues.push(`${where}: 外への要求 ${i} 件目を旧だけが送った: ${sent.method} ${sent.url}`);
      throw new Error("parity: 新の側が送らなかった要求");
    }
    const d = diff(ex.sent, sent, `外への要求 ${i} 件目`);
    if (d.length) issues.push(`${where}:\n    ${d.join("\n    ")}`);
    if (ex.error !== undefined) throw new Error(ex.error);
    return rebuild(ex.res!);
  }) as typeof fetch;
  try {
    return await f();
  } finally {
    globalThis.fetch = inner;
    if (i < log.length) {
      issues.push(`${where}: 外への要求を新だけが送った: ${log.slice(i).map((x) => `${x.sent.method} ${x.sent.url}`).join(", ")}`);
    }
  }
}

// ---- ログ ----

const LOG_METHODS = ["log", "info", "warn", "error", "debug"] as const;

/**
 * f の間の console の出力を記録する。新の側はそのまま出し (テストの spy が見る)、旧の側は出さない
 * (テストが数えるログを二重にしない)。両方の記録は呼び出しの後で比べる。
 */
async function capturingLogs<T>(log: unknown[][], forward: boolean, f: () => Promise<T>): Promise<T> {
  const saved = LOG_METHODS.map((m) => [m, console[m]] as const);
  for (const [m, orig] of saved) {
    console[m] = (...args: unknown[]) => {
      log.push([m, ...args.map((a) => (a instanceof Error ? `${a.name}: ${a.message}` : a))]);
      if (forward) orig.apply(console, args);
    };
  }
  try {
    return await f();
  } finally {
    for (const [m, orig] of saved) console[m] = orig;
  }
}

/** ログの 1 件を、比べられる値にする (JSON の文字列は開く)。 */
function logValue(entry: unknown[]): unknown {
  return entry.map((a) => {
    if (typeof a !== "string") return a;
    try {
      return JSON.parse(a);
    } catch {
      return a;
    }
  });
}

// ---- 1 回の呼び出しを両方に流す ----

let issues: string[] = [];
let calls = 0;

function sideEnv(e: Env, side: Side): Env {
  const out = { ...e };
  if (realOf(e.DB) === realOf(bindings.DB)) out.DB = bindings.DB; // tee (呼んでいる側だけに通る)
  // R2 は tee (呼んでいる側だけに通る)。tee 前の本物を渡された時も、旧の側は旧の R2 にする。
  if (side === "old" && e.NOTE_IMAGES && e.NOTE_IMAGES === realR2) out.NOTE_IMAGES = bindings.NOTE_IMAGES_LEGACY;
  return out;
}

async function both<T>(
  where: string,
  runNew: (e: Env) => Promise<T>,
  runOld: (e: Env) => Promise<T>,
  e: Env,
  compare: (a: T, b: T) => Promise<string[]>
): Promise<T> {
  return serial(async () => {
    calls++;
    const seed = ++pairSeq;
    const now = Date.now();
    const start = uuidSeq;
    const log: Exchange[] = [];
    const logsNew: unknown[][] = [];
    const logsOld: unknown[][] = [];
    const randomBytes: Uint8Array[] = [];

    g.__paritySide = "new";
    let newResult: { ok: true; value: T } | { ok: false; error: unknown };
    let uuidNew = start;
    try {
      const r = await deterministic(seed, start, now, { side: "new", bytes: randomBytes }, () =>
        capturingLogs(logsNew, true, () => recording(log, () => runNew(sideEnv(e, "new"))))
      );
      newResult = { ok: true, value: r.value };
      uuidNew = r.uuidEnd;
    } catch (error) {
      newResult = { ok: false, error };
    }

    g.__paritySide = "old";
    let oldResult: { ok: true; value: T } | { ok: false; error: unknown };
    let uuidOld = start;
    try {
      const r = await deterministic(seed, start, now, { side: "old", bytes: randomBytes }, () =>
        capturingLogs(logsOld, false, () => withLegacyCache(() => replaying(log, where, () => runOld(sideEnv(e, "old")))))
      );
      oldResult = { ok: true, value: r.value };
      uuidOld = r.uuidEnd;
    } catch (error) {
      oldResult = { ok: false, error };
    } finally {
      g.__paritySide = undefined;
    }
    uuidSeq = Math.max(uuidNew, uuidOld);
    const dl = diff(logsNew.map(logValue), logsOld.map(logValue), "ログ");
    if (dl.length) issues.push(`${where}:\n    ${dl.join("\n    ")}`);

    if (newResult.ok && oldResult.ok) {
      const d = await compare(newResult.value, oldResult.value);
      if (d.length) issues.push(`${where}:\n    ${d.join("\n    ")}`);
    } else if (newResult.ok !== oldResult.ok) {
      const err = newResult.ok ? (oldResult as { error: unknown }).error : newResult.error;
      issues.push(`${where}: ${newResult.ok ? "旧" : "新"}だけが例外を投げた: ${String(err)}`);
    } else {
      const d = diff(String((newResult as { error: unknown }).error), String((oldResult as { error: unknown }).error), "例外");
      if (d.length) issues.push(`${where}:\n    ${d.join("\n    ")}`);
    }
    if (!newResult.ok) throw newResult.error;
    return newResult.value;
  });
}

workerHooks.fetch = async (req: Request, e: Env) => {
  const url = new URL(req.url);
  const where = `${req.method} ${url.pathname}${url.search}`;
  const reqOld = req.clone();
  const shots = new WeakMap<Response, ResponseShot>();
  const take = async (r: Response) => {
    const s = await shoot(r);
    const rebuilt = rebuild(s);
    shots.set(rebuilt, s);
    return rebuilt;
  };
  return both<Response>(
    where,
    async (env) => take(await runFetch(newWorker, req, env)),
    async (env) => take(await runFetch(legacy, reqOld, env)),
    e,
    // HEAD の応答の本文はクライアントに届かない (ランタイムが捨てる) ので比べない。
    async (a, b) => diffResponses(shots.get(a)!, shots.get(b)!, { body: req.method !== "HEAD" })
  );
};

workerHooks.scheduled = async (cron: string, e: Env) => {
  const now = Date.now();
  await both<void>(
    `scheduled ${cron}`,
    (env) => runScheduledOn(newWorker, cron, env, now),
    (env) => runScheduledOn(legacy, cron, env, now),
    e,
    async () => []
  );
};

// ---- テストごとの準備と比べ ----

/** tee する前の本物の R2 (前のファイルの tee が残っていても本物を取る)。 */
const realR2: R2Bucket | undefined = bindings.NOTE_IMAGES && tees.has(bindings.NOTE_IMAGES) ? undefined : bindings.NOTE_IMAGES;

beforeEach(async () => {
  issues = [];
  // モジュールの変数に持つキャッシュのうち、テストが各テストの前に消すもの (apple_music_token の
  // 署名済みトークン) は、旧の写しの分もここで消す (テストは src の分しか消さない)。
  resetLegacyAppleMusicToken();
  calls = 0;
  const realDB = realOf(bindings.DB);
  await bindings.DB_LEGACY.batch(bindings.TEST_D1_SNAPSHOT.map((sql) => bindings.DB_LEGACY.prepare(sql)));
  bindings.DB = teeD1(realDB, bindings.DB_LEGACY);
  if (realR2) bindings.NOTE_IMAGES = teeR2(realR2, bindings.NOTE_IMAGES_LEGACY);
  await mirrorTestCacheWrites();
});

afterEach(async () => {
  bindings.DB = realOf(bindings.DB);
  if (realR2) bindings.NOTE_IMAGES = realR2;
  if (calls > 0) {
    issues.push(...(await diffD1(bindings.DB, bindings.DB_LEGACY)));
    if (realR2) issues.push(...(await diffR2(realR2, bindings.NOTE_IMAGES_LEGACY)));
  }
  if (issues.length) {
    const list = issues.slice(0, 40).join("\n  ");
    throw new Error(`旧の実装と食い違う (${issues.length} 件):\n  ${list}${issues.length > 40 ? "\n  …" : ""}`);
  }
});

async function tablesOf(db: D1Database): Promise<string[]> {
  const { results } = await db
    .prepare("SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE '_cf_%' ORDER BY name")
    .all<{ name: string }>();
  return results.map((r) => r.name);
}

async function diffD1(a: D1Database, b: D1Database): Promise<string[]> {
  const [ta, tb] = await Promise.all([tablesOf(a), tablesOf(b)]);
  const out = diff(ta, tb, "D1 の表");
  for (const t of ta.filter((x) => tb.includes(x))) {
    const q = `SELECT * FROM "${t.replace(/"/g, '""')}"`;
    const [ra, rb] = await Promise.all([a.prepare(q).all<Record<string, unknown>>(), b.prepare(q).all<Record<string, unknown>>()]);
    const d = diff(sortRows(ra.results), sortRows(rb.results), `D1 ${t}`);
    if (d.length) out.push(`D1 の ${t} が違う:\n    ${d.slice(0, 10).join("\n    ")}${d.length > 10 ? "\n    …" : ""}`);
  }
  return out;
}

async function diffR2(a: R2Bucket, b: R2Bucket): Promise<string[]> {
  const list = async (r: R2Bucket) =>
    (await r.list({ include: ["httpMetadata", "customMetadata"] })).objects.map((o) => ({
      key: o.key,
      size: o.size,
      etag: o.etag,
      httpMetadata: o.httpMetadata,
      customMetadata: o.customMetadata,
    }));
  const d = diff(await list(a), await list(b), "R2");
  return d.length ? [`R2 の中身が違う:\n    ${d.join("\n    ")}`] : [];
}
