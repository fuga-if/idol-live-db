// test/parity/compare.ts — 旧と新の結果 (応答・D1 の行・外への要求) を比べる。
//
// 同じ時刻・同じ乱数で動かしても、SQL の datetime('now') などは D1 の時計で決まるので、呼んだ瞬間がずれる。
// そこで日時に見える値だけは 5 秒までの差を許す。JWT は署名を外して比べる (ES256 の署名は毎回変わる)。
// それ以外は完全一致で比べる。

const TIME_TOLERANCE_MS = 5_000;
const DATETIME = /^\d{4}-\d{2}-\d{2}[T ]\d{2}:\d{2}(:\d{2}(\.\d+)?)?(Z|[+-]\d{2}:?\d{2})?$/;
/** 日時を数で持つ列・キーの名前 (epoch 秒・ミリ秒)。 */
const TIME_KEY = /(_at|At|_time|Time|_ts|epoch|expires|exp|iat|nbf|timestamp)$/;
const JWT = /^(Bearer )?(ey[\w-]+\.ey[\w-]+)\.[\w-]+$/;

/** HTTP の日時 (Date ヘッダなど。例: "Fri, 18 Dec 2026 23:53:48 GMT")。 */
const HTTP_DATE = /^[A-Z][a-z]{2}, \d{2} [A-Z][a-z]{2} \d{4} \d{2}:\d{2}:\d{2} GMT$/;

function parseDatetime(s: string): number | null {
  if (HTTP_DATE.test(s)) {
    const t = Date.parse(s);
    return Number.isNaN(t) ? null : t;
  }
  if (!DATETIME.test(s)) return null;
  const iso = s.replace(" ", "T");
  const t = Date.parse(/Z|[+-]\d{2}:?\d{2}$/.test(iso) ? iso : `${iso}Z`);
  return Number.isNaN(t) ? null : t;
}

function closeTimes(a: unknown, b: unknown, key: string): boolean {
  if (typeof a === "string" && typeof b === "string") {
    const ta = parseDatetime(a);
    const tb = parseDatetime(b);
    return ta !== null && tb !== null && Math.abs(ta - tb) <= TIME_TOLERANCE_MS;
  }
  // 名前で分からなくても、epoch 秒 (2001〜2096 年) やミリ秒に見える数は日時として扱う (例: 時刻を入れる位置の列)。
  const epochLike = (n: number) => (n > 1e9 && n < 4e9) || (n > 1e12 && n < 4e12);
  if (typeof a === "number" && typeof b === "number" && (TIME_KEY.test(key) || (epochLike(a) && epochLike(b)))) {
    const scale = Math.abs(a) > 1e11 ? 1 : 1000; // ミリ秒か秒か
    return Math.abs(a - b) * scale <= TIME_TOLERANCE_MS;
  }
  return false;
}

function sameJwt(a: unknown, b: unknown): boolean {
  if (typeof a !== "string" || typeof b !== "string") return false;
  const ma = JWT.exec(a);
  const mb = JWT.exec(b);
  return !!ma && !!mb && ma[1] === mb[1] && ma[2] === mb[2];
}

const show = (v: unknown) => {
  const s = typeof v === "string" ? JSON.stringify(v) : JSON.stringify(v) ?? String(v);
  return s.length > 160 ? `${s.slice(0, 160)}…` : s;
};

/** a (新) と b (旧) の違いを、位置つきの文の列で返す。同じなら空。 */
export function diff(a: unknown, b: unknown, at = "", key = ""): string[] {
  if (Object.is(a, b)) return [];
  if (closeTimes(a, b, key) || sameJwt(a, b)) return [];
  // スタックトレースは写しのファイルの位置が違うので、先頭の行 (例外の文) だけ比べる。
  if (key === "stack" && typeof a === "string" && typeof b === "string" && a.split("\n")[0] === b.split("\n")[0]) return [];
  if (Array.isArray(a) && Array.isArray(b)) {
    const out: string[] = [];
    if (a.length !== b.length) out.push(`${at || "(root)"}: 件数 新 ${a.length} / 旧 ${b.length}`);
    for (let i = 0; i < Math.min(a.length, b.length); i++) out.push(...diff(a[i], b[i], `${at}[${i}]`, key));
    return out;
  }
  if (a && b && typeof a === "object" && typeof b === "object" && !Array.isArray(a) && !Array.isArray(b)) {
    const ra = a as Record<string, unknown>;
    const rb = b as Record<string, unknown>;
    const keys = [...new Set([...Object.keys(ra), ...Object.keys(rb)])];
    return keys.flatMap((k) => {
      const p = at ? `${at}.${k}` : k;
      if (!(k in rb)) return [`${p}: 新だけにある (${show(ra[k])})`];
      if (!(k in ra)) return [`${p}: 旧だけにある (${show(rb[k])})`];
      return diff(ra[k], rb[k], p, k);
    });
  }
  return [`${at || "(root)"}: 新 ${show(a)} / 旧 ${show(b)}`];
}

/** 行の並びを、日時の差に左右されないように揃える (日時に見える値を伏せた JSON で並べる)。 */
export function sortRows(rows: Record<string, unknown>[]): Record<string, unknown>[] {
  const keyOf = (r: Record<string, unknown>) =>
    JSON.stringify(
      Object.entries(r).map(([k, v]) =>
        (typeof v === "string" && parseDatetime(v) !== null) || (typeof v === "number" && TIME_KEY.test(k)) ? [k, "<t>"] : [k, v]
      )
    );
  return rows
    .map((r) => [keyOf(r), r] as const)
    .sort((x, y) => (x[0] < y[0] ? -1 : x[0] > y[0] ? 1 : 0))
    .map(([, r]) => r);
}

// ---- 応答 ----

export interface ResponseShot {
  status: number;
  headers: [string, string][];
  /** JSON なら値、文字なら文字列、それ以外はバイト列の 16 進。 */
  body: unknown;
  bytes: ArrayBuffer;
}

/** 応答の写し。比べるためと、テストに返し直すため (本文を 1 回読むと読めなくなる)。 */
export async function shoot(res: Response): Promise<ResponseShot> {
  const bytes = await res.arrayBuffer();
  const type = res.headers.get("content-type") ?? "";
  let body: unknown;
  const text = () => new TextDecoder().decode(bytes);
  if (/json/.test(type)) {
    try {
      body = JSON.parse(text());
    } catch {
      body = text();
    }
  } else if (/^text\/|xml|javascript|html/.test(type) || bytes.byteLength === 0) {
    body = text();
  } else {
    body = `<bytes ${bytes.byteLength}: ${hex(bytes).slice(0, 64)}…>`;
  }
  return { status: res.status, headers: [...res.headers].map(([k, v]) => [k.toLowerCase(), v] as [string, string]), body, bytes };
}

export function rebuild(s: ResponseShot): Response {
  const noBody = [101, 204, 205, 304].includes(s.status);
  const headers = new Headers();
  for (const [k, v] of s.headers) headers.append(k, v);
  return new Response(noBody ? null : s.bytes, { status: s.status, headers });
}

function hex(buf: ArrayBuffer): string {
  return Array.from(new Uint8Array(buf), (b) => b.toString(16).padStart(2, "0")).join("");
}

/** 比べないヘッダ。request id は毎回違う (あるかどうかだけ比べる)。 */
const VOLATILE_HEADERS = new Set(["x-request-id"]);

function headerMap(h: [string, string][]): Record<string, string> {
  const out: Record<string, string> = {};
  for (const [k, v] of h) out[k] = VOLATILE_HEADERS.has(k) ? "<あり>" : out[k] !== undefined ? `${out[k]}, ${v}` : v;
  return out;
}

export function diffResponses(a: ResponseShot, b: ResponseShot, opts: { body: boolean } = { body: true }): string[] {
  const out: string[] = [];
  if (a.status !== b.status) out.push(`status: 新 ${a.status} / 旧 ${b.status}`);
  out.push(...diff(headerMap(a.headers), headerMap(b.headers), "ヘッダ"));
  if (opts.body) out.push(...diff(a.body, b.body, "本文"));
  return out;
}

// ---- 外への要求 ----

export interface Outbound {
  method: string;
  url: string;
  headers: Record<string, string>;
  body: unknown;
}

/** 外への要求で比べないヘッダ (署名は毎回変わる)。 */
const VOLATILE_OUT_HEADERS = /signature|^x-request-id$/i;

export async function describeOutbound(req: Request): Promise<Outbound> {
  const text = req.body ? await req.text() : "";
  let body: unknown = text;
  try {
    body = text ? JSON.parse(text) : text;
  } catch {
    // そのまま文字列で比べる
  }
  const headers: Record<string, string> = {};
  for (const [k, v] of req.headers) if (!VOLATILE_OUT_HEADERS.test(k)) headers[k.toLowerCase()] = v;
  return { method: req.method, url: req.url, headers, body };
}
