/**
 * お題の候補ピッカー (docs/WEB-POLLS.md「候補ピッカー」)。まだ票の無い候補にも投票するために選ぶ。
 *
 * - 候補の一覧は imas-core の web-export が出す `/poll-pick/<種類>.json` (照合用に畳んだ綴りつき)。
 *   開いたときに初めて読む (ページを見るだけの人に通信を足さない)。
 * - 照合はほかの検索と同じく、畳んだ検索語 (imas-text-fold の wasm) を `includes` するだけ。
 * - ブランドで絞るお題は行のブランドで絞る (サーバは絞らない。アプリのピッカーと同じ)。
 * - ペアは 2 人、披露は曲 → その曲を歌った公演の 2 段で選ぶ。候補 id はコアの
 *   `poll_pair_key` / `poll_performance_key` (wasm) で組む。
 * - 披露は「ライブから」(ライブ → セトリ。poll-live-pick.ts) と「曲から」を上で切り替える。開くとライブから。
 * - 投票そのものは呼び出し側 (poll-vote.ts) に任せる。お題を作るページ (poll-create.ts) は同じピッカーで
 *   指定候補を足す・主役を選ぶ (押し手の言葉だけ `words` で変える)。
 */
import { LivePicker, type PickBulk } from "./poll-live-pick";
import { esc } from "./poll-view";
import type { PollPickLives } from "./schema/PollPickLives";
import type { PollPickSetlists } from "./schema/PollPickSetlists";
import { loadFold, type Fold } from "./search/fold";

export type PickRow = { i: string; n: string; s?: string | null; b?: string | null; f: string };
type PickIndex = { target: string; sep: string; rows: PickRow[] };
type Performances = { bySong: [number, number][][] };

/** 1 度に並べる件数。 */
export const PICK_LIMIT = 30;

export type PickHost = {
  /** その候補に投票済みか。 */
  has(entityId: string): boolean;
  /** 残りの票。 */
  remaining(): number;
  /** 投票する。入ったら true。`label` は画面に出す名前 (ペアは「A × B」、披露は「曲 (公演)」)。 */
  vote(entityId: string, label: string): Promise<boolean>;
  /** 押し手の言葉。既定は投票 (お題のページ)。 */
  words?: PickWords;
  /** 公演をまるごと足す・外す (お題を作るページだけ)。 */
  bulk?: PickBulk;
};

export type PickWords = {
  /** 開く押し手。 */
  open: string;
  /** 押す前 (「投票」「追加」)。 */
  act: string;
  /** 押したあと (「投票済み」「追加済み」)。 */
  done: string;
  /** 入ったときの一行。 */
  ok: string;
};

export const VOTE_WORDS: PickWords = { open: "ほかの候補から選ぶ", act: "投票", done: "投票済み", ok: "投票しました。上の一覧に足しています。" };
const LIVE_VOTE_OPEN = "ライブから選ぶ";

/** 1 ページに複数のピッカーを置くときの入力欄の id。 */
let seq = 0;

/** 種類ごとに読む索引。ペアはアイドル、披露は曲と公演と披露の表。 */
export function pickFiles(target: string): string[] {
  switch (target) {
    case "song":
    case "idol":
    case "unit":
    case "event":
    case "show":
      return [target];
    case "pair":
      return ["idol"];
    case "performance":
      return ["song", "show", "performances", "lives", "setlists"];
    default:
      return [];
  }
}

/** 検索語 (畳み済み) とブランドで絞る。検索語が空なら何も出さない。 */
export function filterRows(rows: PickRow[], needle: string, brands: Set<string> | null, limit = PICK_LIMIT): PickRow[] {
  if (!needle) return [];
  const out: PickRow[] = [];
  for (const r of rows) {
    if (brands && !(r.b && brands.has(r.b))) continue;
    if (!r.f.includes(needle)) continue;
    out.push(r);
    if (out.length >= limit) break;
  }
  return out;
}

/** 選んだ曲を歌った公演 (新しい順)。同じ公演で 2 回歌っていれば 1 つにまとめる。 */
export function performancesOf(songRow: number, perf: Performances, shows: PickRow[]): { show: PickRow; position: number }[] {
  const seen = new Set<number>();
  const out: { show: PickRow; position: number }[] = [];
  for (const [row, position] of perf.bySong[songRow] ?? []) {
    const show = shows[row];
    if (!show || seen.has(row)) continue;
    seen.add(row);
    out.push({ show, position });
  }
  return out;
}

const LABEL: Record<string, string> = {
  song: "曲",
  idol: "アイドル",
  unit: "ユニット",
  event: "ライブ",
  show: "公演",
  pair: "アイドル",
  performance: "曲",
};

type Keys = { pair(a: string, b: string): string | null; performance(show: string, song: string): string };

let keysCache: Promise<Keys> | null = null;
function loadKeys(): Promise<Keys> {
  keysCache ??= (async () => {
    const mod = await import("./query/imas_query_wasm");
    await mod.default();
    return { pair: (a, b) => mod.poll_pair_key(a, b) ?? null, performance: (show, song) => mod.poll_performance_key(show, song) };
  })();
  return keysCache;
}

async function loadIndex(file: string): Promise<unknown> {
  const res = await fetch(`/poll-pick/${file}.json`, { headers: { Accept: "application/json" } });
  if (!res.ok) throw new Error(String(res.status));
  return res.json();
}

/** `[data-poll-pick]` にピッカーを組む。ログインしていて締切前のお題だけ呼ばれる。返すのは押し手の描き直し。 */
export function mountPicker(el: HTMLElement, target: string, brands: Set<string> | null, host: PickHost): (() => void) | null {
  if (pickFiles(target).length === 0) return null;
  const label = LABEL[target] ?? "候補";
  const words = host.words ?? VOTE_WORDS;
  const qid = `poll-pick-q${++seq}`;
  const live = target === "performance";
  const tab = (way: string, text: string, on: boolean) => `<button type="button" data-pick-way="${way}" aria-pressed="${on}">${text}</button>`;
  el.innerHTML =
    `<button type="button" class="btn poll-pick__open" data-pick-open aria-expanded="false">${esc(live && !host.words ? LIVE_VOTE_OPEN : words.open)}</button>` +
    `<div class="poll-pick__body" data-pick-body hidden>` +
    (live
      ? `<div class="poll-pick__ways" role="group" aria-label="探し方">${tab("live", "ライブから", true)}${tab("song", "曲から", false)}</div>` +
        `<div class="poll-pick__way" data-pick-panel="live"></div>`
      : "") +
    `<div class="poll-pick__way" data-pick-panel="song"${live ? " hidden" : ""}>` +
    `<label class="poll-pick__label" for="${qid}">${esc(label)}を名前で探す${brands ? " (このお題のブランドだけ)" : ""}</label>` +
    `<input id="${qid}" class="poll-pick__input" type="search" autocomplete="off" enterkeyhint="search" data-pick-q>` +
    `<p class="poll-pick__step" data-pick-step hidden></p>` +
    `<ul class="poll-pick__results" data-pick-results></ul>` +
    `<p class="poll-pick__status" data-pick-status role="status"></p>` +
    `</div></div>`;
  el.hidden = false;
  const picker = new Picker(el, target, brands, host);
  picker.wire();
  return () => picker.redraw();
}

class Picker {
  private fold: Fold | null = null;
  private main: PickRow[] = [];
  private shows: PickRow[] = [];
  private perf: Performances = { bySong: [] };
  private loading: Promise<void> | null = null;
  /** ペアの 1 人目 / 披露の曲 (main の行の添字)。 */
  private first: { row: PickRow; index: number } | null = null;
  private busy = false;
  private words: PickWords;
  private live: LivePicker | null = null;

  private q: HTMLInputElement;
  private results: HTMLUListElement;
  private status: HTMLElement;
  private step: HTMLElement;

  constructor(
    private el: HTMLElement,
    private target: string,
    private brands: Set<string> | null,
    private host: PickHost
  ) {
    this.q = el.querySelector<HTMLInputElement>("[data-pick-q]")!;
    this.results = el.querySelector<HTMLUListElement>("[data-pick-results]")!;
    this.status = el.querySelector<HTMLElement>("[data-pick-status]")!;
    this.step = el.querySelector<HTMLElement>("[data-pick-step]")!;
    this.words = host.words ?? VOTE_WORDS;
    const panel = el.querySelector<HTMLElement>('[data-pick-panel="live"]');
    if (panel) this.live = new LivePicker(panel, host, `${this.q.id}-live`, !!brands);
  }

  wire(): void {
    const open = this.el.querySelector<HTMLButtonElement>("[data-pick-open]")!;
    const body = this.el.querySelector<HTMLElement>("[data-pick-body]")!;
    open.addEventListener("click", () => {
      body.hidden = !body.hidden;
      open.setAttribute("aria-expanded", String(!body.hidden));
      if (!body.hidden) {
        void this.load();
        if (this.live) this.live.focus();
        else this.q.focus();
      }
    });
    this.live?.wire();
    this.q.addEventListener("input", () => void this.render());
    this.el.addEventListener("click", (ev) => {
      const t = ev.target as Element | null;
      const way = t?.closest<HTMLElement>("[data-pick-way]")?.dataset.pickWay;
      if (way) return this.switchWay(way);
      if (t?.closest("[data-pick-reset]")) {
        this.first = null;
        void this.render();
        return;
      }
      const btn = t?.closest<HTMLButtonElement>("[data-pick-index]");
      if (btn && !this.busy) void this.choose(btn);
    });
  }

  /** 「ライブから｜曲から」。どちらで入れた票も、切り替えたときに押し手へ出す。 */
  private switchWay(way: string): void {
    for (const b of this.el.querySelectorAll<HTMLElement>("[data-pick-way]")) b.setAttribute("aria-pressed", String(b.dataset.pickWay === way));
    for (const p of this.el.querySelectorAll<HTMLElement>("[data-pick-panel]")) p.hidden = p.dataset.pickPanel !== way;
    if (way === "live") this.live?.render();
    else void this.render();
  }

  redraw(): void {
    this.live?.render();
    void this.render();
  }

  /** 読み込み中・失敗の一行は、見えている方に出す。 */
  private say(text: string): void {
    this.status.textContent = text;
    const live = this.el.querySelector<HTMLElement>("[data-live-status]");
    if (live) live.textContent = text;
  }

  private load(): Promise<void> {
    this.loading ??= (async () => {
      this.say("候補を読み込んでいます…");
      try {
        const [fold, keys, ...files] = await Promise.all([loadFold(), this.live ? loadKeys() : null, ...pickFiles(this.target).map(loadIndex)]);
        this.fold = fold;
        this.main = (files[0] as PickIndex).rows;
        if (this.target === "performance") {
          this.shows = (files[1] as PickIndex).rows;
          this.perf = files[2] as Performances;
        }
        this.say("");
        if (this.live && keys) {
          this.live.show(
            { lives: files[3] as PollPickLives, setlists: files[4] as PollPickSetlists, shows: this.shows, songs: this.main, key: keys.performance, fold },
            this.brands
          );
        }
      } catch {
        this.loading = null;
        this.say("候補を読み込めませんでした。開き直してください。");
        return;
      }
      void this.render();
    })();
    return this.loading;
  }

  private async render(): Promise<void> {
    if (!this.fold) return;
    const firstName = this.first?.row.n ?? "";
    this.step.hidden = !this.first;
    if (this.first) {
      const what = this.target === "pair" ? "1 人目" : "曲";
      this.step.innerHTML = `${what}: <b>${esc(firstName)}</b> <button type="button" class="poll-pick__reset" data-pick-reset>選び直す</button>`;
    }
    // 披露の 2 段目: 選んだ曲を歌った公演を並べる (検索語は使わない)。
    if (this.target === "performance" && this.first) {
      const list = performancesOf(this.first.index, this.perf, this.shows);
      this.status.textContent = list.length ? "" : "この曲の披露はまだ記録がありません。";
      this.results.innerHTML = list
        .map(({ show, position }, k) => this.item(show.n, `${show.s ?? ""} · M${position}`, k, this.words.act, `perf:${show.i}`))
        .join("");
      return;
    }
    const needle = this.fold(this.q.value.trim());
    const rows = filterRows(this.main, needle, this.brands, PICK_LIMIT + 1);
    const more = rows.length > PICK_LIMIT;
    const shown = rows.slice(0, PICK_LIMIT);
    this.status.textContent = !needle
      ? ""
      : shown.length === 0
        ? "見つかりませんでした。"
        : more
          ? `先頭の ${PICK_LIMIT} 件です。もう少し詳しく入れてください。`
          : "";
    this.results.innerHTML = shown.map((r) => this.item(r.n, r.s ?? null, this.main.indexOf(r), this.action(r), `row:${r.i}`)).join("");
  }

  private action(r: PickRow): string {
    if (this.target === "performance") return "公演を選ぶ";
    if (this.target === "pair") return this.first ? (this.first.row.i === r.i ? "選択中" : "この人と組む") : "1 人目に選ぶ";
    return this.host.has(r.i) ? this.words.done : this.words.act;
  }

  private item(name: string, sub: string | null, index: number, action: string, key: string): string {
    const voted = action === this.words.done || action === "選択中";
    const disabled = voted || ((action === this.words.act || action === "この人と組む") && this.host.remaining() <= 0);
    return (
      `<li class="poll-pick__row"><span class="poll-pick__text"><span class="poll-pick__name">${esc(name)}</span>` +
      (sub ? `<span class="poll-pick__sub">${esc(sub)}</span>` : "") +
      `</span><button type="button" class="poll-entry__vote" data-pick-index="${index}" data-pick-key="${esc(key)}"${disabled ? " disabled" : ""}>${esc(action)}</button></li>`
    );
  }

  private async choose(btn: HTMLButtonElement): Promise<void> {
    const index = Number(btn.dataset.pickIndex);
    const key = btn.dataset.pickKey ?? "";
    if (this.target === "performance" && !this.first) {
      const row = this.main[index];
      if (row) this.first = { row, index };
      return this.render();
    }
    if (this.target === "pair" && !this.first) {
      const row = this.main[index];
      if (row) this.first = { row, index };
      return this.render();
    }
    let entity: string | null = null;
    let name = "";
    if (this.target === "pair") {
      const other = this.main[index];
      if (!other || !this.first) return;
      entity = (await loadKeys()).pair(this.first.row.i, other.i);
      name = `${this.first.row.n} × ${other.n}`;
    } else if (this.target === "performance") {
      if (!this.first || !key.startsWith("perf:")) return;
      const showId = key.slice("perf:".length);
      entity = (await loadKeys()).performance(showId, this.first.row.i);
      const show = this.shows.find((r) => r.i === showId);
      name = `${this.first.row.n} (${show?.n ?? showId})`;
    } else {
      const row = this.main[index];
      entity = row?.i ?? null;
      name = row?.n ?? "";
    }
    if (!entity) return;
    if (this.host.has(entity)) {
      this.status.textContent = `その候補は${this.words.done}です。`;
      return;
    }
    this.busy = true;
    btn.disabled = true;
    const ok = await this.host.vote(entity, name);
    this.busy = false;
    if (ok) {
      this.status.textContent = this.words.ok;
      if (this.target === "pair" || this.target === "performance") this.first = null;
    }
    void this.render();
  }
}
