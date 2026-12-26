/**
 * 楽曲一覧の検索の島 (検索欄・札・並べ替え・絞り込みシート)。
 *
 * **ここに条件も並び順も文の読み方も無い。** 打つたびに `song_search_view` (コア) を呼び、
 * 返ってきたクエリを `song_rows` (コア) に渡して、返ってきた id の順に行を並べ替えて見せ隠しする
 * (`island.ts` と同じ仕組み)。拾った語の範囲・札・行に添える一言・実際に使う並びもコアが返す。
 *
 * - 札を外す: 文から拾った札は鍵を「外した札」に足す (その語を拾わなくなる)。シートの札は
 *   `remove_chip` (コア) でシートの条件から消す。
 * - 並べ替え: 選んでいなければ「おまかせ」。条件が何も無いときはページに描いた並び (土台の並び)、
 *   条件があればコアの `effective_sort` に任せる (初披露を訊けば初披露の新しい順、など)。
 * - 状態は URL に置く (`song-url.ts`)。旧い URL の鍵も読む。
 *
 * **起動するのは検索欄に触れたか、絞り込み・並べ替えを押したか、URL に条件があるときだけ** (Q-14)。
 */
import type { Query } from "../query/imas_query_wasm";
import type { SongSearchQuery } from "../schema/SongSearchQuery";
import { loadQuery } from "./query";
import { hasIslandQuery } from "./start";
import { readSongSearchUrl, SEARCH_PARAMS, sheetPatch, writeSongSearchUrl } from "./song-url";
import { chipElement, createSongSheet, type SongSheet } from "./song-sheet";
import type { SearchChip, SongRowHit, SongSearchOptions, SongSearchView } from "./song-types";

const DEBOUNCE_MS = 80;

/** 「去年」「今年」の基準の日 (日本時間の今日)。 */
function todayJst(): string {
  return new Date(Date.now() + 9 * 3600_000).toISOString().slice(0, 10);
}

export function mountSongSearch(root: HTMLElement): void {
  const legacyBase = JSON.parse(root.dataset.queryBase ?? "{}") as Record<string, unknown>;
  const fixed = new Set(JSON.parse(root.dataset.fixedAxes ?? "[]") as string[]);
  const pageSort = root.dataset.pageSort ?? "";
  const container = document.querySelector<HTMLElement>("[data-song-list]");
  if (!container) return;
  const kana = document.querySelector<HTMLElement>("[data-kana-index]");

  const el = {
    bar: must(root, "[data-search-bar]"),
    input: must<HTMLInputElement>(root, "[data-search-input]"),
    paint: must(root, "[data-search-paint]"),
    clear: must<HTMLButtonElement>(root, "[data-search-clear]"),
    chips: must(root, "[data-search-chips]"),
    sheetOpen: must<HTMLButtonElement>(root, "[data-sheet-open]"),
    badge: must(root, "[data-sheet-badge]"),
    status: must(root, "[data-filter-status]"),
    note: must(root, "[data-filter-note]"),
    open: must<HTMLButtonElement>(root, "[data-filter-open]"),
    arrow: must(root, "[data-filter-arrow]"),
    sortLabel: must(root, "[data-filter-sort-label]"),
    controls: must(root, "[data-filter-controls]"),
    sorts: must(root, "[data-filter-sorts]"),
    dir: must<HTMLButtonElement>(root, "[data-filter-dir]"),
    dialog: must<HTMLDialogElement>(root, "[data-sheet]"),
    sheetBody: must(root, "[data-sheet-body]"),
  };
  el.bar.hidden = false;
  el.open.hidden = false;

  // id → 行。ページに描いた行が母集団 (返ってきた id のうちページに無いものは捨てる)。
  const rows = new Map<string, HTMLElement>();
  for (const row of container.querySelectorAll<HTMLElement>("li[data-song-id]")) rows.set(row.dataset.songId!, row);
  const total = rows.size;

  let engine: Query | null = null;
  let options: SongSearchOptions | null = null;
  let sheetUi: SongSheet | null = null;
  /** 土台 (ページの行を必ず含む条件) を新しい形にしたもの。 */
  let base: SongSearchQuery | null = null;
  let ready: Promise<boolean> | null = null;
  let timer = 0;

  const state = {
    text: "",
    dismissed: [] as string[],
    sheet: null as SongSearchQuery | null,
    /** 選んだ並び。`null` はおまかせ。 */
    sort: null as string | null,
    ascending: null as boolean | null,
  };
  /** いま実際に使っている並び (コアの `effective_sort`)。 */
  let effective = { key: pageSort, ascending: true };

  // --- 起動 ------------------------------------------------------------------

  function start(): Promise<boolean> {
    ready ??= boot();
    return ready;
  }

  async function boot(): Promise<boolean> {
    root.dataset.state = "loading";
    el.note.textContent = "検索を準備しています…";
    try {
      engine = await loadQuery();
      options = JSON.parse(engine.song_search_options()) as SongSearchOptions;
      base = JSON.parse(engine.normalize_query(JSON.stringify(legacyBase))) as SongSearchQuery;
      sheetUi = createSongSheet(el.dialog, el.sheetBody, { engine, options, brandsFixed: fixed.has("brandIds") });
      readUrl();
      renderSorts();
      hideDuplicateAxes();
      el.note.replaceChildren();
      root.dataset.state = "ready";
      apply();
      return true;
    } catch (e) {
      el.note.textContent = "検索を読み込めませんでした。再読み込みしてください。";
      root.dataset.state = "failed";
      console.error("song search: 読み込みに失敗", e);
      return false;
    }
  }

  function readUrl(): void {
    const u = readSongSearchUrl(location.search, legacyBase, fixed);
    let sheet: SongSearchQuery = { ...base!, ...(u.patch as Partial<SongSearchQuery>) };
    if (u.legacy) {
      // 旧い鍵 (idolIds / cdSeries / liveName …) は土台に重ねて、コアに新しい形へ読み替えさせる。
      const read = JSON.parse(engine!.normalize_query(JSON.stringify({ ...legacyBase, ...u.legacy }))) as SongSearchQuery;
      sheet = { ...read, ...(u.patch as Partial<SongSearchQuery>), sort: base!.sort };
    }
    state.sheet = sheet;
    // 起動を待つ間に打った文は残す (URL に文があればそちら)。
    state.text = u.text || el.input.value;
    state.dismissed = u.dismissed;
    state.sort = u.sort;
    state.ascending = u.ascending;
    el.input.value = state.text;
  }

  const urlHasQuery = (): boolean => hasIslandQuery(location.search, legacyBase, fixed, SEARCH_PARAMS);
  if (urlHasQuery()) void start();

  // --- 操作 ------------------------------------------------------------------

  el.input.addEventListener("focus", () => void start(), { once: true });
  el.input.addEventListener("input", () => {
    state.text = el.input.value;
    // 文を消したら、外した札も忘れる (次に打った文は最初から読む)。
    if (!state.text.trim()) state.dismissed = [];
    paint(null);
    el.clear.hidden = !state.text;
    void start();
    window.clearTimeout(timer);
    timer = window.setTimeout(apply, DEBOUNCE_MS);
  });
  // 入力が横に流れたら、色付けの層も同じだけ流す。
  el.input.addEventListener("scroll", syncPaintScroll);
  el.input.addEventListener("keyup", syncPaintScroll);
  el.input.addEventListener("select", syncPaintScroll);
  el.input.addEventListener("click", syncPaintScroll);
  el.clear.addEventListener("click", () => {
    el.input.value = "";
    state.text = "";
    state.dismissed = [];
    el.clear.hidden = true;
    el.input.focus();
    apply();
  });

  el.sheetOpen.addEventListener("click", () => {
    void start().then((ok) => {
      if (!ok || !sheetUi || !state.sheet) return;
      sheetUi.open(state.sheet, (next) => {
        if (next) {
          state.sheet = next;
          apply();
        }
        el.sheetOpen.focus();
      });
    });
  });

  // 並べ替えのメニュー (ImasListSummary)。押すと起動して札を開き、もう一度押す・Escape で畳む。
  function setMenu(open: boolean): void {
    el.controls.hidden = !open;
    el.open.setAttribute("aria-expanded", String(open));
  }
  el.open.addEventListener("click", () => {
    if (!el.controls.hidden) {
      setMenu(false);
      return;
    }
    void start().then((ok) => {
      if (!ok) return;
      setMenu(true);
      el.sorts.querySelector<HTMLElement>("button")?.focus();
    });
  });
  root.addEventListener("keydown", (e) => {
    if (e.key === "Escape" && !el.controls.hidden) {
      setMenu(false);
      el.open.focus();
    }
  });
  el.dir.addEventListener("click", () => {
    state.sort = effective.key;
    state.ascending = !effective.ascending;
    apply();
  });

  window.addEventListener("popstate", () => {
    if (!engine) {
      if (urlHasQuery()) void start();
      return;
    }
    readUrl();
    apply();
  });

  function pickSort(key: string): void {
    if (effective.key === key) {
      state.ascending = !effective.ascending;
    } else {
      state.ascending = null; // その並びの既定の向き (決めるのはコア)。
    }
    state.sort = key;
    apply();
  }

  function removeChip(chip: SearchChip): void {
    if (!engine || !state.sheet) return;
    if (chip.fromText) {
      if (!state.dismissed.includes(chip.key)) state.dismissed.push(chip.key);
    } else {
      state.sheet = JSON.parse(engine.remove_chip(JSON.stringify(state.sheet), chip.key)) as SongSearchQuery;
    }
    apply();
  }

  // --- 当てる ----------------------------------------------------------------

  function patch(): Record<string, unknown> {
    return sheetPatch(state.sheet as unknown as Record<string, unknown>, base as unknown as Record<string, unknown>);
  }

  function apply(): void {
    if (!engine || !state.sheet || !base) return;
    const narrowed = state.text.trim() !== "" || Object.keys(patch()).length > 0;
    // 並び: 選んだもの > (条件があれば) コアのおまかせ > ページに描いた並び。文の「多い順」はコアが上書きする。
    const sort = state.sort
      ? { key: state.sort, ascending: state.ascending }
      : narrowed
        ? { key: "", ascending: state.ascending }
        : { key: base.sort.key, ascending: state.ascending ?? base.sort.ascending };

    let view: SongSearchView;
    let hits: SongRowHit[];
    try {
      view = JSON.parse(
        engine.song_search_view(state.text, JSON.stringify(state.dismissed), JSON.stringify({ ...state.sheet, sort }), todayJst()),
      ) as SongSearchView;
      const queryJson = JSON.stringify(view.query);
      hits = JSON.parse(engine.song_rows(queryJson)) as SongRowHit[];
      effective = JSON.parse(engine.effective_sort(queryJson)) as { key: string; ascending: boolean };
    } catch (e) {
      el.note.textContent = "検索に失敗しました。";
      console.error("song search: 条件の適用に失敗", e);
      return;
    }

    paint(view.highlights);
    renderChips(view.chips);
    const sheetChips = view.chips.filter((c) => !c.fromText).length;
    el.badge.hidden = sheetChips === 0;
    el.badge.textContent = String(sheetChips);
    el.clear.hidden = !state.text;

    const visible = placeRows(hits, narrowed);
    showCount(el.status, narrowed ? visible : null, total);
    root.dataset.filtered = String(narrowed);
    syncSort();
    const pageOrder = effective.key === pageSort && effective.ascending === defaultAscendingOf(pageSort);
    if (kana) kana.hidden = narrowed || !pageOrder;
    writeUrl();
  }

  /** 返ってきた順に行を並べ、載っていない行は隠す。行に添える一言・回数もここで置く。 */
  function placeRows(hits: SongRowHit[], narrowed: boolean): number {
    const order: HTMLElement[] = [];
    const byRow = new Map<HTMLElement, SongRowHit>();
    for (const hit of hits) {
      const row = rows.get(hit.id);
      if (!row) continue;
      order.push(row);
      byRow.set(row, hit);
    }
    for (const row of rows.values()) setRowNote(row, narrowed ? byRow.get(row) ?? null : null);
    if (!sameAsShown(order)) {
      const shown = new Set(order);
      const frag = document.createDocumentFragment();
      for (const row of order) {
        row.hidden = false;
        frag.appendChild(row);
      }
      for (const row of rows.values()) if (!shown.has(row)) row.hidden = true;
      container!.appendChild(frag);
    }
    return order.length;
  }

  function sameAsShown(order: readonly HTMLElement[]): boolean {
    const shown = [...container!.querySelectorAll<HTMLElement>("li[data-song-id]")].filter((r) => !r.hidden);
    return shown.length === order.length && shown.every((row, i) => row === order[i]);
  }

  /**
   * 行に添える一言 (`初披露 2025.03.30 …`) と、条件に合った披露の回数。回数があれば末尾の数を
   * その回数に差し替え (外したら元の数に戻す)、なければ一言を行の下に置く。
   */
  function setRowNote(row: HTMLElement, hit: SongRowHit | null): void {
    const num = row.querySelector<HTMLElement>(".list-row__metric .num");
    if (num) {
      num.dataset.pageCount ??= num.textContent ?? "";
      num.textContent = hit?.count != null ? hit.count.toLocaleString("ja-JP") : num.dataset.pageCount;
    }
    let note = row.querySelector<HTMLElement>("[data-search-note]");
    const text = hit && hit.count == null ? hit.note : null;
    if (!text) {
      note?.remove();
      return;
    }
    if (!note) {
      note = document.createElement("span");
      note.className = "list-row__note";
      note.dataset.searchNote = "";
      row.querySelector(".list-row__body")?.append(note);
    }
    note.textContent = text;
  }

  // --- 描画 ------------------------------------------------------------------

  /** 検索欄の背後の層に同じ文字を置き、拾った範囲を <mark> で塗る。`null` は色を外す (打った直後)。 */
  function paint(highlights: SongSearchView["highlights"] | null): void {
    const text = el.input.value;
    const parts: Node[] = [];
    let at = 0;
    for (const h of highlights ?? []) {
      if (h.start < at || h.end > text.length) continue;
      if (h.start > at) parts.push(document.createTextNode(text.slice(at, h.start)));
      const mark = document.createElement("mark");
      mark.textContent = text.slice(h.start, h.end);
      parts.push(mark);
      at = h.end;
    }
    if (at < text.length) parts.push(document.createTextNode(text.slice(at)));
    el.paint.replaceChildren(...parts);
    syncPaintScroll();
  }

  function syncPaintScroll(): void {
    el.paint.scrollLeft = el.input.scrollLeft;
  }

  function renderChips(chips: SearchChip[]): void {
    el.chips.replaceChildren(...chips.map((c) => chipElement(c, () => removeChip(c))));
    el.chips.hidden = chips.length === 0;
  }

  function defaultAscendingOf(key: string): boolean {
    return options?.sorts.find((o) => o.key === key)?.defaultAscending ?? true;
  }

  function renderSorts(): void {
    el.sorts.replaceChildren(
      ...(options?.sorts ?? []).map((o) => {
        const b = document.createElement("button");
        b.type = "button";
        b.className = "song-filter__sort";
        b.textContent = o.label;
        b.dataset.sortKey = o.key;
        b.addEventListener("click", () => pickSort(o.key));
        return b;
      }),
    );
  }

  /** 並べ替えの札・向き・メニューの語を、いま実際に使っている並びに合わせる。 */
  function syncSort(): void {
    for (const b of el.sorts.querySelectorAll<HTMLButtonElement>("[data-sort-key]")) {
      const active = b.dataset.sortKey === effective.key;
      if (active) b.dataset.dir = effective.ascending ? "asc" : "desc";
      else delete b.dataset.dir;
      b.setAttribute("aria-pressed", String(active));
    }
    const arrow = effective.ascending ? "↑" : "↓";
    el.dir.textContent = arrow;
    el.dir.setAttribute("aria-label", effective.ascending ? "昇順（クリックで降順）" : "降順（クリックで昇順）");
    el.arrow.textContent = arrow;
    const label = options?.sorts.find((o) => o.key === effective.key)?.label;
    if (label) el.sortLabel.textContent = label;
  }

  /** シートにブランドの区画があるので、同じ軸の畳んだメニュー (ページへのリンク) は隠す。 */
  function hideDuplicateAxes(): void {
    if (fixed.has("brandIds")) return;
    for (const menu of document.querySelectorAll<HTMLElement>('[data-island-key="brandIds"]')) menu.hidden = true;
  }

  function writeUrl(): void {
    const qs = writeSongSearchUrl({
      text: state.text,
      dismissed: state.dismissed,
      patch: patch(),
      sort: state.sort,
      ascending: state.ascending,
    });
    const next = qs ? `${location.pathname}?${qs}` : location.pathname;
    if (next !== location.pathname + location.search) history.replaceState(null, "", next);
  }
}

/** 件数 (`ImasListSummary` の左)。絞り込み中は「見えている数 / 全体の数」。 */
function showCount(status: HTMLElement, shown: number | null, of: number): void {
  const part = (n: number): Node[] => {
    const num = document.createElement("span");
    num.className = "num num--medium";
    num.textContent = n.toLocaleString("ja-JP");
    const unit = document.createElement("span");
    unit.className = "num__unit";
    unit.textContent = "件";
    return [num, unit];
  };
  if (shown === null) {
    status.replaceChildren(...part(of));
    return;
  }
  const sep = document.createElement("span");
  sep.className = "num__unit";
  sep.textContent = " / ";
  status.replaceChildren(...part(shown), sep, ...part(of));
}

function must<T extends HTMLElement>(root: HTMLElement, selector: string): T {
  const found = root.querySelector<T>(selector);
  if (!found) throw new Error(`検索の部品が無い: ${selector}`);
  return found;
}
