/**
 * 楽曲の絞り込みシート (アプリの F1 と同じ構成) と、その中の「CDシリーズで絞る」「ライブで絞る」
 * 「名前で選ぶ」の画面。
 *
 * **中身・並び・文言はコアが返す。** 曲タイプ・サブスク・サービス・ブランドの選択肢
 * (`song_search_options`)、名前の行の値 (`query_chips`)、CD とライブの一覧 (`cd_picker` /
 * `cd_picker_group` / `live_picker`)、名前の候補 (`name_candidates`)、条件を外す
 * (`remove_chip`) はすべて wasm 越しのコアの関数。ここは並べて、押された値を条件に足すだけ。
 * 区画の見出しなど画面の言葉だけはここにある (アプリの画面と同じ文言)。
 *
 * シートは下書き (`draft`) を持ち、✓ で確定、× で捨てる。
 */
import type { Query } from "../query/imas_query_wasm";
import type { SongSearchQuery } from "../schema/SongSearchQuery";
import type { PerformedCondition } from "../schema/PerformedCondition";
import type { CreatorRole } from "../schema/CreatorRole";
import type { CdGroup, CdRow, CdSection, LiveSection, NameHit, SearchChip, SongSearchOptions } from "./song-types";

type NameKind = "singer" | "creator" | "venue";

type View =
  | { kind: "main" }
  | { kind: "names"; name: NameKind; query: string; role: CreatorRole }
  | { kind: "cd"; query: string; brands: string[] }
  | { kind: "cdGroup"; rowKind: string; value: string; from: { query: string; brands: string[] } }
  | { kind: "live"; query: string; brands: string[] };

/** 「名前で選ぶ」の行。どの札がその行の値かは、コアの札の鍵 (`query_chips` の `key`) の頭で見る。 */
const NAME_ROWS: { label: string; open: "singer" | "creator" | "cd" | "live" | "venue"; keys: RegExp }[] = [
  { label: "歌唱", open: "singer", keys: /^singer:/ },
  { label: "作詞・作曲・編曲", open: "creator", keys: /^creator:/ },
  { label: "CDシリーズ", open: "cd", keys: /^(cd|series):/ },
  { label: "ライブ", open: "live", keys: /^performed:\d+:live:/ },
  { label: "会場", open: "venue", keys: /^performed:\d+:venue:/ },
];

const NAME_TITLES: Record<NameKind, string> = { singer: "歌唱", creator: "作詞・作曲・編曲", venue: "会場" };
const NAME_PLACEHOLDERS: Record<NameKind, string> = {
  singer: "アイドル・ユニットの名前",
  creator: "作詞・作曲・編曲の名前",
  venue: "会場の名前",
};
const CREATOR_ROLES: { role: CreatorRole; label: string }[] = [
  { role: "any", label: "すべて" },
  { role: "lyricist", label: "作詞" },
  { role: "composer", label: "作曲" },
  { role: "arranger", label: "編曲" },
];

const INPUT_DEBOUNCE_MS = 100;

export interface SongSheetDeps {
  engine: Query;
  options: SongSearchOptions;
  /** ブランドをページが決めている (ブランド別の一覧)。シートにブランドの区画を出さない。 */
  brandsFixed: boolean;
}

export interface SongSheet {
  /** シートを開く。✓ なら新しい条件、× なら `null` で `done` を呼ぶ。 */
  open(sheet: SongSearchQuery, done: (next: SongSearchQuery | null) => void): void;
}

export function createSongSheet(dialog: HTMLDialogElement, body: HTMLElement, deps: SongSheetDeps): SongSheet {
  const { engine, options } = deps;
  let draft: SongSearchQuery | null = null;
  let view: View = { kind: "main" };
  let finish: ((next: SongSearchQuery | null) => void) | null = null;
  let timer = 0;

  const chips = (): SearchChip[] => JSON.parse(engine.query_chips(JSON.stringify(draft))) as SearchChip[];
  const removeKey = (key: string): void => {
    draft = JSON.parse(engine.remove_chip(JSON.stringify(draft), key)) as SongSearchQuery;
  };

  function close(next: SongSearchQuery | null): void {
    const done = finish;
    finish = null;
    draft = null;
    if (dialog.open) dialog.close();
    done?.(next);
  }

  // Escape で閉じたら × と同じ (下書きを捨てる)。
  dialog.addEventListener("cancel", (e) => {
    e.preventDefault();
    if (view.kind === "main") close(null);
    else back();
  });
  // シートの外 (背景) を押したら × と同じ。
  dialog.addEventListener("click", (e) => {
    if (e.target === dialog) close(null);
  });

  function back(): void {
    view = view.kind === "cdGroup" ? { kind: "cd", ...view.from } : { kind: "main" };
    render();
  }

  function go(next: View): void {
    view = next;
    render();
    body.querySelector<HTMLElement>("input, button")?.focus();
  }

  // --- 部品 -----------------------------------------------------------------

  function el<K extends keyof HTMLElementTagNameMap>(tag: K, cls?: string, text?: string): HTMLElementTagNameMap[K] {
    const e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text !== undefined) e.textContent = text;
    return e;
  }

  function header(title: string, mode: "main" | "sub"): HTMLElement {
    const head = el("header", "song-sheet__head");
    const lead = el("button", "song-sheet__icon", mode === "main" ? "×" : "‹");
    lead.type = "button";
    lead.setAttribute("aria-label", mode === "main" ? "閉じる" : "戻る");
    lead.addEventListener("click", () => (mode === "main" ? close(null) : back()));
    const h = el("h2", "song-sheet__title", title);
    head.append(lead, h);
    if (mode === "main") {
      const ok = el("button", "song-sheet__icon song-sheet__icon--ok", "✓");
      ok.type = "button";
      ok.setAttribute("aria-label", "この条件で絞り込む");
      ok.addEventListener("click", () => close(draft));
      head.append(ok);
    } else {
      head.append(el("span", "song-sheet__icon song-sheet__icon--blank"));
    }
    return head;
  }

  function section(title: string, ...children: Node[]): HTMLElement {
    const s = el("section", "song-sheet__section");
    s.append(el("h3", "song-sheet__label", title), ...children);
    return s;
  }

  /** 選べる札の列 (`.song-filter__sort` と同じ見た目)。 */
  function pill(label: string, pressed: boolean, onClick: () => void): HTMLButtonElement {
    const b = el("button", "song-filter__sort", label);
    b.type = "button";
    b.setAttribute("aria-pressed", String(pressed));
    b.addEventListener("click", onClick);
    return b;
  }

  function pills(...buttons: HTMLButtonElement[]): HTMLElement {
    const row = el("div", "song-sheet__pills");
    row.append(...buttons);
    return row;
  }

  function searchInput(placeholder: string, value: string, onInput: (v: string) => void): HTMLElement {
    const label = el("label", "song-sheet__search");
    const name = el("span", "u-visually-hidden", placeholder);
    const input = el("input", "song-sheet__search-input");
    input.type = "search";
    input.placeholder = placeholder;
    input.autocomplete = "off";
    input.spellcheck = false;
    input.value = value;
    input.addEventListener("input", () => {
      window.clearTimeout(timer);
      timer = window.setTimeout(() => onInput(input.value), INPUT_DEBOUNCE_MS);
    });
    label.append(name, input);
    return label;
  }

  /** 一覧の 1 行 (押せる)。`trailing` は右に出す小さな字、`chevron` は › 、`checked` は ✓。 */
  function row(
    title: string,
    opts: {
      sub?: string;
      trailing?: string;
      /** 右の字を灰で (「なし」)。 */
      muted?: boolean;
      chevron?: boolean;
      checked?: boolean;
      themeKey?: string;
      lead?: string;
    },
    onClick: () => void,
  ): HTMLElement {
    const li = el("li");
    const b = el("button", "song-sheet__row");
    b.type = "button";
    if (opts.themeKey && opts.themeKey !== "neutral") {
      b.dataset.theme = opts.themeKey;
      b.append(el("span", "lead-bar"));
    }
    if (opts.lead) b.append(el("span", "song-sheet__row-lead", opts.lead));
    const main = el("span", "song-sheet__row-body");
    main.append(el("span", "song-sheet__row-title", title));
    if (opts.sub) main.append(el("span", "song-sheet__row-sub", opts.sub));
    b.append(main);
    if (opts.trailing) {
      const t = el("span", "song-sheet__row-trailing", opts.trailing);
      if (opts.muted) t.classList.add("song-sheet__row-trailing--muted");
      b.append(t);
    }
    if (opts.checked !== undefined) {
      b.setAttribute("aria-pressed", String(opts.checked));
      b.append(el("span", "song-sheet__check", opts.checked ? "✓" : ""));
    }
    if (opts.chevron) b.append(el("span", "song-sheet__chevron", "›"));
    b.addEventListener("click", onClick);
    li.append(b);
    return li;
  }

  function list(...items: HTMLElement[]): HTMLElement {
    const ul = el("ul", "song-sheet__list");
    ul.append(...items);
    return ul;
  }

  function groupHead(title: string, count?: string): HTMLElement {
    const h = el("div", "song-sheet__group");
    h.append(el("span", "song-sheet__group-title", title));
    if (count) h.append(el("span", "song-sheet__group-count", count));
    return h;
  }

  /** CD・ライブの画面のブランドの札 (1 段で横に流す)。 */
  function brandPills(selected: string[], onPick: (brands: string[]) => void): HTMLElement {
    const row = pills(
      pill("すべて", selected.length === 0, () => onPick([])),
      ...options.brands.map((b) => pill(b.label, selected.includes(b.key), () => onPick([b.key]))),
    );
    row.classList.add("song-sheet__pills--scroll");
    return row;
  }

  /** 選んであるブランドの札が横に隠れていたら見える所まで流す。 */
  function showPickedBrand(): void {
    body.querySelector<HTMLElement>('.song-sheet__pills--scroll [aria-pressed="true"]')?.scrollIntoView({ block: "nearest", inline: "nearest" });
  }

  function performed0(): PerformedCondition {
    const d = draft!;
    if (d.performed.length === 0) {
      d.performed.push({ lives: [], venues: [], by: [], when: null, joint: false, firstTime: false });
    }
    return d.performed[0]!;
  }

  // --- 画面 -----------------------------------------------------------------

  function render(): void {
    if (!draft) return;
    switch (view.kind) {
      case "main":
        return renderMain();
      case "names":
        return renderNames(view);
      case "cd":
        return renderCd(view);
      case "cdGroup":
        return renderCdGroup(view);
      case "live":
        return renderLive(view);
    }
  }

  function renderMain(): void {
    const d = draft!;
    const toggle = <T>(list: T[], v: T): T[] => (list.includes(v) ? list.filter((x) => x !== v) : [...list, v]);
    const types = section(
      "曲タイプ",
      pills(
        pill("すべて", d.songTypes.length === 0, () => {
          d.songTypes = [];
          render();
        }),
        ...options.songTypes.map((t) =>
          pill(t.label, d.songTypes.includes(t.key as never), () => {
            d.songTypes = toggle(d.songTypes as string[], t.key) as typeof d.songTypes;
            render();
          }),
        ),
      ),
    );
    const segmented = el("div", "song-sheet__segmented");
    segmented.setAttribute("role", "radiogroup");
    segmented.setAttribute("aria-label", "サブスク");
    for (const s of options.streamingStates) {
      const b = el("button", "song-sheet__segment", s.label);
      b.type = "button";
      b.setAttribute("role", "radio");
      b.setAttribute("aria-checked", String(d.streaming.state === s.key));
      b.addEventListener("click", () => {
        d.streaming.state = s.key as typeof d.streaming.state;
        render();
      });
      segmented.append(b);
    }
    const services = section(
      "サービス",
      pills(
        ...options.services.map((s) =>
          pill(s.label, d.streaming.services.includes(s.key as never), () => {
            d.streaming.services = toggle(d.streaming.services as string[], s.key) as typeof d.streaming.services;
            render();
          }),
        ),
      ),
    );
    const all = chips();
    const names = list(
      ...NAME_ROWS.map((r) => {
        const values = all.filter((c) => r.keys.test(c.key)).map((c) => c.name);
        const trailing = values.length ? values.join("、") : "なし";
        return row(r.label, { trailing, muted: values.length === 0, chevron: true }, () => {
          if (r.open === "cd") go({ kind: "cd", query: "", brands: [...d.brands] });
          else if (r.open === "live") go({ kind: "live", query: "", brands: [...d.brands] });
          else go({ kind: "names", name: r.open, query: "", role: "any" });
        });
      }),
    );
    const parts: Node[] = [header("絞り込み", "main"), types, section("サブスク", segmented), services];
    if (!deps.brandsFixed) {
      parts.push(
        section(
          "ブランド",
          pills(
            pill("すべて", d.brands.length === 0, () => {
              d.brands = [];
              render();
            }),
            ...options.brands.map((b) =>
              pill(b.label, d.brands.includes(b.key), () => {
                d.brands = toggle(d.brands, b.key);
                render();
              }),
            ),
          ),
        ),
      );
    }
    parts.push(section("名前で選ぶ", names));
    parts.push(
      section(
        "KAMISABI",
        pills(
          pill("すべて", !d.hidden.kamisabiOnly, () => {
            d.hidden.kamisabiOnly = false;
            render();
          }),
          pill("収録のみ", d.hidden.kamisabiOnly, () => {
            d.hidden.kamisabiOnly = true;
            render();
          }),
        ),
      ),
    );
    body.replaceChildren(...parts);
  }

  function renderNames(v: Extract<View, { kind: "names" }>): void {
    const keyOf = NAME_ROWS.find((r) => r.open === v.name)!.keys;
    const selected = chips().filter((c) => keyOf.test(c.key));
    const parts: Node[] = [header(NAME_TITLES[v.name], "sub")];
    if (selected.length > 0) {
      const ul = el("ul", "song-search__chips song-sheet__chips");
      ul.append(
        ...selected.map((c) =>
          chipElement(c, () => {
            removeKey(c.key);
            render();
          }),
        ),
      );
      parts.push(ul);
    }
    parts.push(
      searchInput(NAME_PLACEHOLDERS[v.name], v.query, (q) => {
        v.query = q;
        renderResults();
      }),
    );
    if (v.name === "creator") {
      parts.push(
        pills(
          ...CREATOR_ROLES.map((r) =>
            pill(r.label, v.role === r.role, () => {
              v.role = r.role;
              render();
            }),
          ),
        ),
      );
    }
    const results = el("div", "song-sheet__results");
    parts.push(results);
    body.replaceChildren(...parts);
    renderResults();

    function renderResults(): void {
      if (!v.query.trim()) {
        results.replaceChildren();
        return;
      }
      const hits = JSON.parse(engine.name_candidates(v.name, v.query, 30)) as NameHit[];
      results.replaceChildren(
        list(
          ...hits.map((h) =>
            row(h.name, { sub: h.hint || undefined }, () => {
              const d = draft!;
              if (v.name === "singer") {
                if (!d.singers.some((s) => s.id === h.id)) d.singers.push({ id: h.id, role: "original" });
              } else if (v.name === "creator") {
                if (!d.creators.some((c) => c.name === h.name && c.role === v.role)) d.creators.push({ name: h.name, role: v.role });
              } else {
                const p = performed0();
                if (!p.venues.includes(h.name)) p.venues.push(h.name);
              }
              v.query = "";
              render();
            }),
          ),
        ),
      );
    }
  }

  function cdRow(r: CdRow, onOpen: (r: CdRow) => void): HTMLElement {
    const d = draft!;
    if (r.kind === "cd") {
      return row(r.title, { sub: r.subtitle, checked: d.cdSeries.includes(r.value) }, () => {
        d.cdSeries = d.cdSeries.includes(r.value) ? d.cdSeries.filter((c) => c !== r.value) : [...d.cdSeries, r.value];
        render();
      });
    }
    // シリーズは名前の下に枚数と最新の日付、配信のシングル・「◯◯が歌っているCD」は右に数。
    const stacked = r.kind === "series";
    return row(r.title, { sub: stacked ? r.subtitle : undefined, trailing: stacked ? undefined : r.subtitle, chevron: true }, () => onOpen(r));
  }

  function renderCd(v: Extract<View, { kind: "cd" }>): void {
    const results = el("div", "song-sheet__results");
    body.replaceChildren(
      header("CDシリーズで絞る", "sub"),
      searchInput("CD名・シリーズ名", v.query, (q) => {
        v.query = q;
        renderResults();
      }),
      brandPills(v.brands, (brands) => {
        v.brands = brands;
        render();
      }),
      results,
    );
    showPickedBrand();
    renderResults();

    function renderResults(): void {
      const sections = JSON.parse(engine.cd_picker(JSON.stringify(v.brands), v.query)) as CdSection[];
      const open = (r: CdRow): void =>
        go({ kind: "cdGroup", rowKind: r.kind, value: r.value, from: { query: v.query, brands: v.brands } });
      results.replaceChildren(
        ...sections.flatMap((s) => [
          ...(s.title ? [groupHead(s.title, s.count === null ? undefined : String(s.count))] : []),
          list(...s.rows.map((r) => cdRow(r, open))),
        ]),
      );
    }
  }

  function renderCdGroup(v: Extract<View, { kind: "cdGroup" }>): void {
    const d = draft!;
    const g = JSON.parse(engine.cd_picker_group(JSON.stringify(v.from.brands), v.rowKind, v.value)) as CdGroup;
    const allChecked = g.allSeriesGroup
      ? d.seriesGroups.includes(g.allSeriesGroup)
      : g.allCdSeries.length > 0 && g.allCdSeries.every((c) => d.cdSeries.includes(c));
    const all = row(g.allLabel, { checked: allChecked }, () => {
      if (g.allSeriesGroup) {
        const s = g.allSeriesGroup;
        d.seriesGroups = allChecked ? d.seriesGroups.filter((x) => x !== s) : [...d.seriesGroups, s];
      } else {
        d.cdSeries = allChecked
          ? d.cdSeries.filter((c) => !g.allCdSeries.includes(c))
          : [...d.cdSeries, ...g.allCdSeries.filter((c) => !d.cdSeries.includes(c))];
      }
      render();
    });
    body.replaceChildren(
      header(g.title, "sub"),
      list(all),
      groupHead(g.orderLabel),
      list(...g.rows.map((r) => cdRow(r, (inner) => go({ ...v, rowKind: inner.kind, value: inner.value })))),
    );
  }

  function renderLive(v: Extract<View, { kind: "live" }>): void {
    const results = el("div", "song-sheet__results");
    body.replaceChildren(
      header("ライブで絞る", "sub"),
      searchInput("ライブ名・会場・年", v.query, (q) => {
        v.query = q;
        renderResults();
      }),
      brandPills(v.brands, (brands) => {
        v.brands = brands;
        render();
      }),
      results,
    );
    showPickedBrand();
    renderResults();

    function renderResults(): void {
      const liveChips = chips().filter((c) => /^performed:\d+:live:/.test(c.key));
      const selected = new Map(liveChips.map((c) => [c.key.replace(/^performed:\d+:live:/, ""), c.key]));
      const sections = JSON.parse(engine.live_picker(JSON.stringify(v.brands), v.query)) as LiveSection[];
      const everything = row("すべてのライブ", { checked: selected.size === 0 }, () => {
        for (const key of selected.values()) removeKey(key);
        renderResults();
      });
      results.replaceChildren(
        list(everything),
        ...sections.flatMap((s) => [
          groupHead(s.title, s.countLabel),
          list(
            ...s.rows.map((r) =>
              row(r.name, { sub: r.venue, lead: r.date, themeKey: r.themeKey, checked: selected.has(r.eventId) }, () => {
                const key = selected.get(r.eventId);
                if (key) removeKey(key);
                else performed0().lives.push(r.eventId);
                renderResults();
              }),
            ),
          ),
        ]),
      );
    }
  }

  return {
    open(sheet, done) {
      draft = structuredClone(sheet);
      finish = done;
      view = { kind: "main" };
      render();
      dialog.showModal();
    },
  };
}

/** 札 1 枚 (種類の小さな字 + 名前 + 添え字 + ×)。検索欄の下とシートの中で同じ形。 */
export function chipElement(chip: SearchChip, onRemove: () => void): HTMLLIElement {
  const li = document.createElement("li");
  li.className = "search-chip";
  if (chip.kind) {
    const kind = document.createElement("span");
    kind.className = "search-chip__kind";
    kind.textContent = chip.kind;
    li.append(kind);
  }
  const name = document.createElement("span");
  name.className = "search-chip__name";
  name.textContent = chip.name;
  li.append(name);
  if (chip.detail) {
    const detail = document.createElement("span");
    detail.className = "search-chip__detail";
    detail.textContent = chip.detail;
    li.append(detail);
  }
  const x = document.createElement("button");
  x.type = "button";
  x.className = "search-chip__remove";
  x.textContent = "×";
  x.setAttribute("aria-label", `${chip.kind ? `${chip.kind} ` : ""}${chip.name} を外す`);
  x.addEventListener("click", onRemove);
  li.append(x);
  return li;
}
