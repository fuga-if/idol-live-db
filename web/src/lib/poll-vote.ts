/**
 * お題のページの島 (docs/WEB-POLLS.md)。Worker (web/worker/polls.ts) が組んだページに、
 * ログインしている人だけの値 (自分の票・残り票数・投票と取り消しの押し手) を重ねる。
 *
 * - ログインの目印 (__Host-in) が無ければ何も読まない (ログインしていない人に通信を 1 本も足さない)。
 *   そのときは Worker が置いた「ログインして投票する」がそのまま見える。
 * - 自分の票は /api/polls/<id> (Worker の中継。Cookie のセッションを Bearer にして API へ) から。
 * - 票数・順位は Worker が組んだもの (最大 60 秒遅れ) をそのまま見せ、押した候補の数だけ応答の値で差し替える。
 * - 投票したら見えるお題 (data-poll-reveal) では、自分が 1 票でも入れていれば API が票数を返すので、行を順位の順に
 *   並べ直して順位と票数を足す。投票・取り消しのたびに読み直し、全部取り消したら伏せた並びに戻す。
 * - 伏せたお題で自分が入れた候補など、ページに無い候補は /polls/cards.json で名前を引いて足す。
 * - 古い共有 URL (/polls/#poll-<id>) で一覧に来たら、そのお題のページへ移る。
 * - まだ票の無い候補は、候補ピッカー (poll-pick.ts) で選んで投票する。選んだ候補は一覧の末尾に足す。
 * - 票には投票者の属性 (attrs) を添える。中身はアプリと同じくコアの voter_attrs_payload (wasm) が
 *   アカウントの値 (/api/users/me/voter-attributes) から決める。担当は Web から見えないのでブランドは添えない。
 * - まだ属性を聞いていない人には、はじめての投票の前に 1 度だけ聞く (poll-attrs.ts)。
 * - 票が入ったら・取り消したら `poll:voted` を投げる (コメントの島が「書けるか」を読み直す)。
 */
import { ensureVoterPrompt } from "./poll-attrs";
import { startComments } from "./poll-comments";
import { mountPicker } from "./poll-pick";
import { startSegments } from "./poll-segments";
import { cardKeys, entryView, hiddenNote, metricHtml, num, rankHtml, rowHtml, type Card } from "./poll-view";

const MARK = "__Host-in";

type Mine = { votes_hidden?: boolean; entries: { entity_id: string; vote_count: number; has_user_voted: boolean }[]; my_vote_count: number };
type VoteResult = { entity_id: string; vote_count: number; my_vote_count: number };

export function startPolls(): void {
  redirectOldShareUrl();
  // お題を作るページ (/polls/new/)。作る人だけが読む島なので、開いたときに読み込む。
  const create = document.querySelector<HTMLElement>("[data-poll-create]");
  if (create) {
    void import("./poll-create").then((m) => m.startCreate(create));
    return;
  }
  const root = document.querySelector<HTMLElement>("[data-poll]");
  if (!root) return;
  // 締切後の属性別の結果は、ログインしていなくても見られる。
  startSegments(root);
  void startPoll(root);
  startComments(root);
}

/** `/polls/#poll-<id>` → `/polls/<id>/`。アプリが入っていればその前にアプリが開く (Universal Links)。 */
export function shareTarget(pathname: string, hash: string): string | null {
  if (pathname !== "/polls/" || !hash.startsWith("#poll-")) return null;
  let id = "";
  try {
    id = decodeURIComponent(hash.slice("#poll-".length));
  } catch {
    return null;
  }
  return /^[A-Za-z0-9_-]{1,64}$/.test(id) ? `/polls/${id}/` : null;
}

function redirectOldShareUrl(): void {
  const to = shareTarget(window.location.pathname, window.location.hash);
  if (to) window.location.replace(to);
}

function signedIn(): boolean {
  return document.cookie.split(";").some((c) => c.trim().startsWith(`${MARK}=1`));
}

/** 投票者の属性を、はじめて投票するときに 1 度だけ組む。読めなければ添えない (票は入れる)。 */
let attrsCache: Promise<Record<string, unknown> | null> | null = null;
/** P 歴の区分を数える年 (ビルドが決めた meta.todayJst の年)。 */
function currentYear(): number {
  return Number(document.querySelector<HTMLElement>("[data-current-year]")?.dataset.currentYear ?? "");
}
function voteAttrs(): Promise<Record<string, unknown> | null> {
  attrsCache ??= (async () => {
    try {
      const year = currentYear();
      if (!Number.isInteger(year) || year < 2000) return null;
      const res = await fetch("/api/users/me/voter-attributes", { credentials: "same-origin", headers: { Accept: "application/json" } });
      if (!res.ok) return null;
      const body = await res.text();
      const mod = await import("./query/imas_query_wasm");
      await mod.default();
      const json = mod.voter_attrs_payload_json(body, year);
      return json ? (JSON.parse(json) as Record<string, unknown>) : null;
    } catch {
      return null;
    }
  })();
  return attrsCache;
}

async function startPoll(root: HTMLElement): Promise<void> {
  const id = root.dataset.poll ?? "";
  const open = root.dataset.pollOpen === "1";
  const login = root.querySelector<HTMLElement>("[data-poll-login]");
  if (!signedIn()) return;
  if (login) login.hidden = true;

  let res: Response;
  try {
    res = await fetchMine(id);
  } catch {
    return showError(root, "通信できませんでした。少し時間をおいて開き直してください。");
  }
  if (res.status === 401) {
    if (login) login.hidden = false;
    return;
  }
  if (!res.ok) return showError(root, "自分の票を読み込めませんでした。");
  const mine = (await res.json()) as Mine;
  const state = new PollState(root, id, open, Number(root.dataset.pollLimit ?? "3"));
  state.mine = new Set(mine.entries.filter((e) => e.has_user_voted).map((e) => e.entity_id));
  state.used = mine.my_vote_count;
  await addMissingRows(root, [...state.mine]);
  if (root.dataset.pollReveal === "1") await applyStandings(root, mine);
  state.wire();
  state.render();
  const pick = root.querySelector<HTMLElement>("[data-poll-pick]");
  if (pick && open) {
    const brands = root.dataset.pollBrands ? new Set(root.dataset.pollBrands.split(",").filter(Boolean)) : null;
    mountPicker(pick, root.dataset.pollTarget ?? "", brands, {
      has: (e) => state.mine.has(e),
      remaining: () => state.limit - state.used,
      vote: (e) => state.pick(e),
    });
  }
}

function fetchMine(id: string): Promise<Response> {
  return fetch(`/api/polls/${encodeURIComponent(id)}?kinds=v2&reveal=voted`, { credentials: "same-origin", headers: { Accept: "application/json" } });
}

/**
 * 候補の並びと順位。票数が見えていれば API の並び (票の多い順) のまま同じ票数を同じ順位にし、
 * 伏せていれば順位も票数も持たない (並びは API の返す entity_id の順)。
 */
export function standings(mine: Pick<Mine, "votes_hidden" | "entries">): { id: string; rank: number | null; votes: number | null }[] {
  return mine.entries.map((e) => ({
    id: e.entity_id,
    rank: mine.votes_hidden ? null : 1 + mine.entries.filter((x) => x.vote_count > e.vote_count).length,
    votes: mine.votes_hidden ? null : e.vote_count,
  }));
}

/** 投票したら見えるお題の行を、いまの見え方 (順位と票数を出すか) に合わせて並べ直す。 */
async function applyStandings(root: HTMLElement, mine: Mine): Promise<void> {
  const list = root.querySelector<HTMLOListElement>("[data-poll-entries]");
  if (!list) return;
  const order = standings(mine);
  await addMissingRows(root, order.map((o) => o.id));
  const rows = new Map([...list.querySelectorAll<HTMLElement>("[data-entity]")].map((li) => [li.dataset.entity ?? "", li]));
  for (const o of order) {
    const li = rows.get(o.id);
    const row = li?.querySelector<HTMLElement>(".ranking-row");
    if (!li || !row) continue;
    row.querySelector(".ranking-row__rank")?.remove();
    row.querySelector(".ranking-row__metric")?.remove();
    if (o.rank !== null) row.insertAdjacentHTML("afterbegin", rankHtml(o.rank));
    if (o.votes !== null) row.insertAdjacentHTML("beforeend", metricHtml(o.votes));
    row.classList.toggle("ranking-row--top", o.rank !== null && o.rank <= 3);
    list.append(li);
  }
  const note = root.querySelector<HTMLElement>("[data-poll-hidden-note]");
  if (note) note.textContent = mine.votes_hidden ? hiddenNote(true) : "票数と順位は、投票した人にだけ見えます。";
}

/** ページに無い候補 (自分が入れたのに一覧に出ていない) を、名前を引いて末尾に足す。 */
async function addMissingRows(root: HTMLElement, entityIds: string[]): Promise<void> {
  const list = root.querySelector<HTMLOListElement>("[data-poll-entries]");
  if (!list) return;
  const target = root.dataset.pollTarget ?? "";
  const have = new Set([...list.querySelectorAll<HTMLElement>("[data-entity]")].map((li) => li.dataset.entity));
  const missing = entityIds.filter((e) => !have.has(e));
  if (missing.length === 0) return;
  const cards = await loadCards(missing.flatMap((e) => cardKeys(target, e)));
  for (const e of missing) {
    const v = entryView(target, e, cards);
    if (v) list.append(entryItem(e, rowHtml(v, null, null)));
  }
  root.querySelector<HTMLElement>("[data-poll-empty]")?.setAttribute("hidden", "");
}

export function entryItem(entityId: string, row: string): HTMLLIElement {
  const li = document.createElement("li");
  li.className = "poll-entry";
  li.dataset.entity = entityId;
  li.innerHTML = `${row}<button type="button" class="poll-entry__vote" data-poll-vote hidden>投票</button>`;
  return li;
}

async function loadCards(keys: string[]): Promise<Record<string, Card>> {
  if (keys.length === 0) return {};
  try {
    const res = await fetch(`/polls/cards.json?keys=${[...new Set(keys)].map(encodeURIComponent).join(",")}`, { headers: { Accept: "application/json" } });
    if (!res.ok) return {};
    return ((await res.json()) as { cards?: Record<string, Card> }).cards ?? {};
  } catch {
    return {};
  }
}

function showError(root: HTMLElement, message: string): void {
  const el = root.querySelector<HTMLElement>("[data-poll-error]");
  if (!el) return;
  el.textContent = message;
  el.hidden = false;
}

/** 押し手の文言と出し入れ。票の数え方は API が正 (応答の my_vote_count をそのまま使う)。 */
export function buttonState(voted: boolean, open: boolean, remaining: number): { hidden: boolean; label: string; disabled: boolean; pressed: boolean } {
  if (!open) return { hidden: !voted, label: "投票済み", disabled: true, pressed: voted };
  if (voted) return { hidden: false, label: "取り消す", disabled: false, pressed: true };
  return { hidden: false, label: "投票", disabled: remaining <= 0, pressed: false };
}

export function meLine(open: boolean, used: number, limit: number): string {
  if (!open) return used > 0 ? `このお題に ${used} 票入れました。` : "このお題には投票していません。";
  const left = Math.max(0, limit - used);
  return left > 0 ? `あと ${left} 票入れられます (1 お題 ${limit} 票まで)。` : `${limit} 票すべて入れました。入れ替えるときは取り消してから。`;
}

/** API の失敗を利用者の言葉に。 */
export function failureMessage(status: number, error: string | undefined): string {
  if (status === 401) return "ログインが切れました。ログインし直してください。";
  if (status === 409 && error === "vote limit") return "このお題にはもう票を入れられません (1 お題 3 票まで)。";
  if (status === 409) return "このお題は締め切られました。";
  if (status === 429) return "短い時間に続けて押されました。少し待ってからもう一度。";
  if (status === 403) return "このアカウントでは投票できません。";
  return "投票できませんでした。少し時間をおいてもう一度。";
}

class PollState {
  mine = new Set<string>();
  used = 0;
  private busy = false;

  constructor(
    private root: HTMLElement,
    private id: string,
    private open: boolean,
    readonly limit: number
  ) {}

  /** ピッカーで選んだ候補に投票する。一覧に無ければ先に足す。入ったら true。 */
  async pick(entityId: string): Promise<boolean> {
    if (this.busy || this.mine.has(entityId)) return false;
    await addMissingRows(this.root, [entityId]);
    const li = [...this.root.querySelectorAll<HTMLElement>("[data-entity]")].find((x) => x.dataset.entity === entityId);
    if (!li) {
      showError(this.root, "その候補の名前を読み込めませんでした。少し時間をおいてもう一度。");
      return false;
    }
    this.render();
    return this.toggle(entityId, li);
  }

  wire(): void {
    this.root.addEventListener("click", (ev) => {
      const btn = (ev.target as Element | null)?.closest<HTMLButtonElement>("[data-poll-vote]");
      const li = btn?.closest<HTMLElement>("[data-entity]");
      if (!btn || !li || this.busy) return;
      void this.toggle(li.dataset.entity ?? "", li);
    });
  }

  render(): void {
    const remaining = this.limit - this.used;
    for (const li of this.root.querySelectorAll<HTMLElement>("[data-entity]")) {
      const btn = li.querySelector<HTMLButtonElement>("[data-poll-vote]");
      if (!btn) continue;
      const s = buttonState(this.mine.has(li.dataset.entity ?? ""), this.open, remaining);
      btn.hidden = s.hidden;
      btn.textContent = s.label;
      btn.disabled = s.disabled || this.busy;
      btn.setAttribute("aria-pressed", String(s.pressed));
      li.classList.toggle("poll-entry--mine", this.mine.has(li.dataset.entity ?? ""));
    }
    const me = this.root.querySelector<HTMLElement>("[data-poll-me]");
    if (me) {
      me.textContent = meLine(this.open, this.used, this.limit);
      me.hidden = false;
    }
  }

  /** 投票・取り消しのあとに票数を読み直す。読めなければ今の並びのまま (票は入っている)。 */
  private async refreshStandings(): Promise<void> {
    try {
      const res = await fetchMine(this.id);
      if (res.ok) await applyStandings(this.root, (await res.json()) as Mine);
    } catch {
      // 次に開いたときに出る。
    }
  }

  private async toggle(entityId: string, li: HTMLElement): Promise<boolean> {
    const voted = this.mine.has(entityId);
    this.busy = true;
    this.render();
    const base = `/api/polls/${encodeURIComponent(this.id)}/votes`;
    let res: Response;
    try {
      // はじめての投票なら、属性を聞いてから (保存したら添える中身を読み直す)。
      if (!voted && (await ensureVoterPrompt(currentYear()))) attrsCache = null;
      const attrs = voted ? null : await voteAttrs();
      res = voted
        ? await fetch(`${base}/${encodeURIComponent(entityId)}`, { method: "DELETE", credentials: "same-origin" })
        : await fetch(base, {
            method: "POST",
            credentials: "same-origin",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify(attrs ? { entity_id: entityId, attrs } : { entity_id: entityId }),
          });
    } catch {
      this.busy = false;
      this.render();
      showError(this.root, "通信できませんでした。");
      return false;
    }
    this.busy = false;
    if (!res.ok) {
      const body = (await res.json().catch(() => ({}))) as { error?: string };
      this.render();
      showError(this.root, failureMessage(res.status, body.error));
      return false;
    }
    const r = (await res.json()) as VoteResult;
    if (voted) this.mine.delete(entityId);
    else this.mine.add(entityId);
    this.used = r.my_vote_count;
    // 票数を見せているお題だけ、押した候補の数を応答の値にする (順位は次に開いたときに並び直る)。
    if (this.root.dataset.pollHidden !== "1") {
      const metric = li.querySelector<HTMLElement>(".ranking-row__metric b");
      if (metric) metric.textContent = num(r.vote_count);
    }
    this.root.querySelector<HTMLElement>("[data-poll-error]")?.setAttribute("hidden", "");
    if (this.root.dataset.pollReveal === "1") await this.refreshStandings();
    this.render();
    document.dispatchEvent(new CustomEvent("poll:voted"));
    return true;
  }
}
