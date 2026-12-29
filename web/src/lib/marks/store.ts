/**
 * 自分の記録 (参加・お気に入り・メモ・座席…) の Web の手元の写し。
 *
 * - 正はアカウント (API の account_marks)。アプリ (iOS・Android) と同じ口 `POST /me/marks/sync` を
 *   /notes/api/ の中継越しに使う。ログインしていなければ何もしない (通信も足さない)。
 * - 手元 (localStorage) には読んだ行と読んだ位置 (cursor) だけを置く。書き込みはその場で送り、
 *   API が返した行 (ぶつかったら新しい方が勝ったあとの行) で写しを上書きする。
 *   なので「どちらが新しいか」の判断はここに持たない (API とアプリはコアの domain::mark_sync)。
 * - ログアウト・セッション切れで写しを消す (別のアカウントの記録を見せない)。
 */

const MARK = "__Host-in";
const STORE = "imas.marks.v1";
const SYNC = "/notes/api/me/marks/sync";
/** ページを移るたびに読み直さない間隔。書き込みはこれに関わらずすぐ送る。 */
const FRESH_MS = 60 * 1000;

export type Mark = {
  entityType: string;
  entityId: string;
  kind: string;
  boolValue: boolean;
  textValue?: string | null;
  updatedAt: string;
};

/** account: 写しの持ち主 (API が返す uid の短いハッシュ)。別のアカウントのものなら捨てて読み直す。 */
type Saved = { account?: string; cursor: number | null; at: number; rows: Record<string, Mark> };

export function signedIn(): boolean {
  return document.cookie.split(";").some((c) => c.trim().startsWith(`${MARK}=1`));
}

const keyOf = (t: string, id: string, k: string) => `${t}\u001f${id}\u001f${k}`;

function load(): Saved {
  try {
    const v = JSON.parse(localStorage.getItem(STORE) ?? "null") as Saved | null;
    if (v && typeof v === "object" && v.rows && typeof v.rows === "object") return v;
  } catch {
    // 読めない写しは捨てて読み直す。
  }
  return { cursor: null, at: 0, rows: {} };
}

function save(s: Saved): void {
  try {
    localStorage.setItem(STORE, JSON.stringify(s));
  } catch {
    // 置けなくても (プライベートウィンドウ等)、このページの間は手元の値で動く。
  }
}

let state: Saved | null = null;
const current = () => (state ??= load());

/** アカウントから 1 度でも読めたか (読めるまで帯を出さない。API が古い・落ちているときに押せる帯を見せない)。 */
export function hasSynced(): boolean {
  return current().at > 0;
}

export function forgetMarks(): void {
  state = { cursor: null, at: 0, rows: {} };
  try {
    localStorage.removeItem(STORE);
  } catch {
    // 消せなくても次のログインで上書きされる。
  }
}

/**
 * 付いているか (フラグが立っているか、空白以外の文字がある)。コアの `is_meaningful_mark` と同じ読み方で、
 * 帯の点灯とレポの公演選びはこれ 1 つを使う。
 */
export function isMarkOn(m: Mark | undefined): boolean {
  return !!m && (m.boolValue || !!(m.textValue ?? "").trim());
}

export function getMark(entityType: string, entityId: string, kind: string): Mark | undefined {
  return current().rows[keyOf(entityType, entityId, kind)];
}

/** その種類の行を全部 (外した行も入る。付いているかは isMarkOn で見る)。 */
export function marksOfKind(kind: string): Mark[] {
  return Object.values(current().rows).filter((m) => m.kind === kind);
}

let queue: Promise<unknown> = Promise.resolve();
const listeners = new Set<() => void>();

/** 写しが変わったら呼ぶ (帯を描き直す)。 */
export function onMarksChange(fn: () => void): void {
  listeners.add(fn);
}

export type SyncResult = "ok" | "signed-out" | "failed";

/**
 * 送って (changes)、前回の位置より後に書き換わった行を読む。続きがあれば page で読み切る。
 * 書き込みが続いても 1 本ずつ順に送る。
 */
export function syncMarks(changes: Mark[] = [], force = false): Promise<SyncResult> {
  const run = async (): Promise<SyncResult> => {
    const s = current();
    if (!changes.length && !force && Date.now() - s.at < FRESH_MS) return "ok";
    let page: string | null = null;
    let first = true;
    for (let i = 0; i < 50; i++) {
      let res: Response;
      try {
        res = await fetch(SYNC, {
          method: "POST",
          credentials: "same-origin",
          headers: { "Content-Type": "application/json", Accept: "application/json" },
          body: JSON.stringify({ since: s.cursor ?? undefined, page: page ?? undefined, changes: first ? changes : [] }),
        });
      } catch {
        return "failed";
      }
      if (res.status === 401) {
        forgetMarks();
        listeners.forEach((f) => f());
        return "signed-out";
      }
      if (!res.ok) return "failed";
      const body = (await res.json().catch(() => null)) as { account?: string; marks?: Mark[]; next?: string | null; cursor?: number | null } | null;
      if (!body || !Array.isArray(body.marks)) return "failed";
      first = false;
      if (body.account && s.account !== body.account) {
        // 前のアカウントの写し (ログアウトせずに別のアカウントで入った)。捨てて最初から読む。
        const fresh = s.account != null;
        s.account = body.account;
        s.rows = {};
        s.cursor = null;
        if (fresh) {
          page = null;
          continue;
        }
      }
      for (const m of body.marks) s.rows[keyOf(m.entityType, m.entityId, m.kind)] = m;
      page = body.next ?? null;
      if (!page) {
        s.cursor = body.cursor ?? s.cursor;
        s.at = Date.now();
        save(s);
        listeners.forEach((f) => f());
        return "ok";
      }
    }
    return "failed";
  };
  const p = queue.then(run, run);
  queue = p.catch(() => undefined);
  return p;
}

/**
 * 1 行を書く。先に手元を書き換えて帯をすぐ変え、送れなかったら元に戻す。
 * 時刻はミリ秒 3 桁の UTC (API が受け取る形と同じ)。
 */
export async function putMark(m: Omit<Mark, "updatedAt">): Promise<SyncResult> {
  const s = current();
  const key = keyOf(m.entityType, m.entityId, m.kind);
  const before = s.rows[key];
  // 時刻は今。ただし前の値より必ず後 (時計の遅れた端末で付け直しても古い扱いにならない。規則はコア)。
  const { mark_sync_stamp } = await import("../query/imas_query_wasm").then(async (w) => (await w.default(), w));
  const row: Mark = { ...m, textValue: m.textValue ?? null, updatedAt: mark_sync_stamp(before?.updatedAt, Date.now()) };
  s.rows[key] = row;
  listeners.forEach((f) => f());
  const r = await syncMarks([row]);
  if (r === "failed") {
    if (before) s.rows[key] = before;
    else delete s.rows[key];
    listeners.forEach((f) => f());
  }
  return r;
}
