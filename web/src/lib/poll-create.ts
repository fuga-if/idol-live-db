/**
 * お題を作るページの島 (/polls/new/、docs/WEB-POLLS.md「お題を作る」)。
 *
 * アプリの作る画面 (PollCreateSheet) と同じ欄を、同じ規則で並べる:
 *   種類 → カテゴリ (必須) → 題・説明 → 主役 (任意) → 投票候補 (全て / ブランド限定 / 候補指定) → 募集期間 → 順位を伏せる
 * - 選択肢と上限は imas-core が出す `/poll-pick/create.json` (種類の並び・カテゴリ・選べるブランド・期間)。
 * - 字数の数え方 (サーバと同じ UTF-16・前後の空白) と「今日あと何件作れるか」の文はコア (wasm)。
 * - 指定候補と主役は候補ピッカー (poll-pick.ts) で選ぶ。ペア・披露の id もピッカーがコアで組む。
 * - 種類は初期値なしで開く (曲とアイドルの取り違えが多かったため)。選ぶまでカテゴリと投票候補の欄は出さず、送れない。
 * - 送り先は /api/polls (Worker の中継)。できたらそのお題のページへ移る。
 * - ログインの目印 (__Host-in) が無ければ何も読まない。Worker が置いた「ログインしてお題を作る」が見える。
 * - 上に一覧での見え方の見本を出す (一覧と同じ pollCardHtml。締切の行は Worker がいまの時刻から組んで置く)。
 * - 披露の「候補指定」は「公演を指定」。ライブ・公演をまるごと候補にし、曲ごとに外せる (poll-live-pick.ts)。
 * - 主役が公演で種類が披露なら、その公演で歌った曲 (コアの `/poll-pick/setlists.json`) を全部指定候補にする
 *   (アプリの作る画面の fillSetlistIfNeeded と同じ)。
 */
import { mountPicker, type PickWords } from "./poll-pick";
import { esc, pollCardHtml } from "./poll-view";
import type { PickRow } from "./poll-pick";
import type { PollCreateForm } from "./schema/PollCreateForm";
import type { PollCreateTarget } from "./schema/PollCreateTarget";

/** 選択肢と上限 (コアの web-export が出す形。ts-rs が Rust の DTO から生成)。 */
type CreateForm = PollCreateForm;
type Target = PollCreateTarget;
type Input = { length: number; max: number; clamped: string; acceptable: boolean };
type Wasm = {
  input(field: "title" | "description", text: string): Input | null;
  quota(body: string): { text: string; isExhausted: boolean } | null;
  performance(showId: string, songId: string): string;
};

export type Scope = "all" | "brand" | "manual";
export type Draft = {
  /** 種類の wire。null は未選択 (開いた直後)。 */
  target: string | null;
  category: string | null;
  title: string;
  description: string;
  subject: { kind: string; id: string; label: string } | null;
  scope: Scope;
  brands: string[];
  /** `group` は公演で選んだ披露の公演の名前 (「ライブ名 DAY1」)。同じ公演の候補は 1 行にまとめて出す。 */
  manual: { id: string; label: string; group?: string }[];
  days: number;
  hideInterim: boolean;
};

const MARK = "__Host-in";
const ADD_WORDS: PickWords = { open: "候補を追加", act: "追加", done: "追加済み", ok: "候補に足しました。" };
const SUBJECT_WORDS: PickWords = { open: "主役を探す", act: "主役にする", done: "選択中", ok: "主役にしました。" };

function signedIn(): boolean {
  return document.cookie.split(";").some((c) => c.trim().startsWith(`${MARK}=1`));
}

/** 送れるか。送れないときは理由 (送信の押し手の下に出す)。 */
export function blocker(d: Draft, titleOk: boolean, exhausted: boolean): string | null {
  if (exhausted) return "今日作れるお題は使い切りました。";
  if (!d.target) return "何に投票してもらうか選んでください。";
  if (!titleOk) return "タイトルを入れてください。";
  if (!d.category) return "カテゴリを 1 つ選んでください。";
  if (d.scope === "brand" && d.brands.length === 0) return "ブランドを 1 つ以上選んでください。";
  if (d.scope === "manual" && d.manual.length < 2) return d.target === "performance" ? "候補は 2 曲以上必要です。" : "候補は 2 件以上必要です。";
  return null;
}

/** API (POST /polls) に送る本文。アプリの createPoll と同じ形。 */
export function requestBody(d: Draft): Record<string, unknown> {
  const description = d.description.trim();
  const body: Record<string, unknown> = {
    title: d.title.trim(),
    target_type: d.target,
    days: d.days,
    candidate_scope: d.scope,
    hide_interim: d.hideInterim,
    category: d.category,
  };
  if (description) body.description = description;
  if (d.scope === "brand") body.scope_brand_ids = [...d.brands].sort();
  if (d.scope === "manual") body.scope_entity_ids = d.manual.map((m) => m.id);
  if (d.subject) {
    body.subject_type = d.subject.kind;
    body.subject_id = d.subject.id;
  }
  return body;
}

/** 作れなかったときの言葉。 */
export function createFailure(status: number, error: string | undefined): string {
  if (status === 401) return "ログインが切れました。ログインし直してください。";
  if (status === 429) return "今日作れるお題は使い切りました。明日また作れます。";
  if (status === 403) return "このアカウントではお題を作れません。";
  if (status === 400) return `入力を確かめてください${error ? ` (${error})` : ""}。`;
  return "作成に失敗しました。時間をおいて再試行してください。";
}

/**
 * 公演で歌った曲を、披露の指定候補 (`show_id|song_id`) にする。並びと歌ったかはコアの setlists.json のまま。
 * `key` はコアの poll_performance_key。公演が索引に無ければ空。
 */
export function setlistCandidates(
  showId: string,
  setlists: { byShow: number[][] },
  shows: PickRow[],
  songs: PickRow[],
  key: (show: string, song: string) => string
): { id: string; label: string; group: string }[] {
  const row = shows.findIndex((r) => r.i === showId);
  if (row < 0) return [];
  const show = shows[row]!;
  const seen = new Set<string>();
  const out: { id: string; label: string; group: string }[] = [];
  for (const si of setlists.byShow[row] ?? []) {
    const song = songs[si];
    if (!song) continue;
    const id = key(show.i, song.i);
    if (seen.has(id)) continue;
    seen.add(id);
    out.push({ id, label: `${song.n} (${show.n})`, group: show.n });
  }
  return out;
}

export type ManualRow = { label: string; sub: string | null; ids: string[] };

/** 指定候補の並び。同じ公演の披露が 2 曲以上なら 1 行にまとめる。 */
export function manualRows(manual: Draft["manual"]): ManualRow[] {
  const showOf = (id: string) => id.split("|")[0]!;
  const groups = new Map<string, Draft["manual"]>();
  for (const m of manual) {
    const k = m.group ? `show:${showOf(m.id)}` : `one:${m.id}`;
    groups.set(k, [...(groups.get(k) ?? []), m]);
  }
  return [...groups.values()].map((list) =>
    list.length > 1 ? { label: list[0]!.group!, sub: `${list.length}曲`, ids: list.map((m) => m.id) } : { label: list[0]!.label, sub: null, ids: [list[0]!.id] }
  );
}

/** 種類を替えたとき: 指定候補は捨て (種類が混ざらないように)、カテゴリは新しい組に無ければ外す。 */
export function switchTarget(d: Draft, next: Target): Draft {
  const keep = d.category && next.categories.some((c) => c.wire === d.category) ? d.category : null;
  return { ...d, target: next.wire, category: keep, manual: [] };
}

async function loadWasm(): Promise<Wasm> {
  const mod = await import("./query/imas_query_wasm");
  await mod.default();
  return {
    input: (field, text) => {
      const j = mod.poll_input_json(field, text);
      return j ? (JSON.parse(j) as Input) : null;
    },
    quota: (body) => {
      const j = mod.poll_create_quota_note_json(body);
      return j ? (JSON.parse(j) as { text: string; isExhausted: boolean }) : null;
    },
    performance: (show, song) => mod.poll_performance_key(show, song),
  };
}

export function startCreate(root: HTMLElement): void {
  if (!signedIn()) return;
  const login = root.querySelector<HTMLElement>("[data-create-login]");
  const body = root.querySelector<HTMLElement>("[data-create-body]");
  if (!body) return;
  if (login) login.hidden = true;
  body.hidden = false;
  body.innerHTML = `<p class="poll-create__note">読み込んでいます…</p>`;
  void (async () => {
    try {
      const [formRes, wasm] = await Promise.all([fetch("/poll-pick/create.json", { headers: { Accept: "application/json" } }), loadWasm()]);
      if (!formRes.ok) throw new Error(String(formRes.status));
      new Creator(root, body, (await formRes.json()) as CreateForm, wasm).start();
    } catch {
      body.innerHTML = `<p class="poll__error">作る画面を読み込めませんでした。少し時間をおいて開き直してください。</p>`;
    }
  })();
}

class Creator {
  private d: Draft;
  private exhausted = false;
  private busy = false;
  /** 候補を一覧から外したあと、開いているピッカーの押し手を描き直す。 */
  private picker: (() => void) | null = null;
  /** 見本の締切の行 (募集期間の日数 → HTML)。 */
  private ends: Record<string, string> = {};
  private setlistData: Promise<{ setlists: { byShow: number[][] }; shows: PickRow[]; songs: PickRow[] } | null> | null = null;

  constructor(
    private root: HTMLElement,
    private body: HTMLElement,
    private form: CreateForm,
    private wasm: Wasm
  ) {
    this.d = {
      target: null,
      category: null,
      title: "",
      description: "",
      subject: null,
      scope: "all",
      brands: [],
      manual: [],
      days: form.defaultDays,
      hideInterim: false,
    };
  }

  private targetOf(wire: string | null): Target | undefined {
    return this.form.targets.find((t) => t.wire === wire);
  }

  /** 披露だけ、候補を公演で決める。 */
  private manualLabel(): string {
    return this.d.target === "performance" ? "公演を指定" : "候補指定";
  }

  start(): void {
    const f = this.form;
    try {
      this.ends = JSON.parse(this.root.dataset.createEnds ?? "{}") as Record<string, string>;
    } catch {
      this.ends = {};
    }
    const radio = (name: string, value: string, label: string, checked: boolean, hint = "") =>
      `<label class="poll-create__choice"><input type="radio" name="${name}" value="${esc(value)}"${checked ? " checked" : ""}>` +
      `<span class="poll-create__choice-text"><span>${esc(label)}</span>${hint ? `<span class="poll-create__hint">${esc(hint)}</span>` : ""}</span></label>`;
    this.body.innerHTML =
      `<p class="poll-create__note" data-create-quota hidden></p>` +
      `<div class="poll-create__preview"><p class="poll-create__hint">一覧での見え方</p><div class="poll-list" data-create-preview></div></div>` +
      `<form class="poll-create__form" data-create-form novalidate>` +
      `<fieldset class="poll-create__field"><legend>投票対象</legend><div class="poll-create__choices poll-create__choices--grid">` +
      f.targets.map((t) => radio("target", t.wire, t.label, t.wire === this.d.target)).join("") +
      `</div><p class="poll-create__hint" data-create-target-note>何に投票してもらうか選んでください</p></fieldset>` +
      `<fieldset class="poll-create__field" data-create-needs-target><legend>カテゴリ</legend><div class="poll-create__choices" data-create-categories></div>` +
      `<p class="poll-create__hint" data-create-category-note>1つ選んでください</p></fieldset>` +
      `<div class="poll-create__field"><label for="poll-create-title">タイトル</label>` +
      `<input id="poll-create-title" class="poll-create__input" type="text" autocomplete="off" placeholder="例: 夏に聴きたい曲は？" data-create-title>` +
      `<span class="poll-create__count" data-create-title-count></span></div>` +
      `<div class="poll-create__field"><label for="poll-create-desc">説明（任意）</label>` +
      `<textarea id="poll-create-desc" class="poll-create__input poll-create__textarea" rows="3" placeholder="補足やルールがあれば（任意）" data-create-desc></textarea>` +
      `<span class="poll-create__count" data-create-desc-count></span></div>` +
      `<fieldset class="poll-create__field"><legend>主役（任意）</legend>` +
      `<p class="poll-create__hint">このお題の主役にするアイドル・曲など。お題の一覧で顔になります。</p>` +
      `<div class="poll-create__subject" data-create-subject></div>` +
      `<div class="poll-create__choices" data-create-subject-kinds>` +
      f.targets.filter((t) => t.subject).map((t) => radio("subject-kind", t.wire, t.label, false)).join("") +
      `</div><div class="poll-create__picker" data-create-subject-picker hidden></div></fieldset>` +
      `<fieldset class="poll-create__field" data-create-needs-target><legend>投票候補</legend><div class="poll-create__choices">` +
      radio("scope", "all", "全て", true) +
      radio("scope", "brand", "ブランド限定", false) +
      radio("scope", "manual", this.manualLabel(), false) +
      `</div><div data-create-scope></div></fieldset>` +
      `<fieldset class="poll-create__field"><legend>募集期間</legend><div class="poll-create__choices">` +
      f.days.map((n) => radio("days", String(n), `${n}日間`, n === this.d.days)).join("") +
      `</div></fieldset>` +
      `<div class="poll-create__field"><label class="poll-create__choice"><input type="checkbox" data-create-hide>` +
      `<span class="poll-create__choice-text"><span>締切まで順位を伏せる</span><span class="poll-create__hint">伏せると、締切まで票数と順位が誰にも見えません。</span></span></label></div>` +
      `<p class="poll__error" data-create-error role="status" hidden></p>` +
      `<div class="poll-create__submit"><button type="submit" class="btn" data-create-submit>お題を投稿</button>` +
      `<span class="poll-create__hint" data-create-why></span></div>` +
      `</form>`;
    this.wire();
    this.renderCategories();
    this.renderScope();
    this.renderSubject();
    this.refresh();
    void this.loadQuota();
  }

  private q<T extends HTMLElement>(sel: string): T {
    return this.body.querySelector<T>(sel)!;
  }

  private wire(): void {
    const form = this.q<HTMLFormElement>("[data-create-form]");
    form.addEventListener("change", (ev) => {
      const t = ev.target as HTMLInputElement;
      if (t.name === "target") {
        const next = this.targetOf(t.value);
        if (next) this.d = switchTarget(this.d, next);
        this.renderCategories();
        this.renderScope();
        void this.fillSetlistIfNeeded();
      } else if (t.name === "category") {
        this.d.category = t.value;
      } else if (t.name === "scope") {
        this.d.scope = t.value as Scope;
        this.renderScope();
      } else if (t.name === "brand") {
        this.d.brands = [...this.body.querySelectorAll<HTMLInputElement>('input[name="brand"]:checked')].map((x) => x.value);
      } else if (t.name === "days") {
        this.d.days = Number(t.value);
      } else if (t.name === "subject-kind") {
        this.openSubjectPicker(t.value);
      } else if (t.matches("[data-create-hide]")) {
        this.d.hideInterim = t.checked;
      }
      this.refresh();
    });
    for (const [sel, field] of [
      ["[data-create-title]", "title"],
      ["[data-create-desc]", "description"],
    ] as const) {
      const el = this.q<HTMLInputElement | HTMLTextAreaElement>(sel);
      el.addEventListener("input", () => {
        const r = this.wasm.input(field, el.value);
        if (r && r.clamped !== el.value) el.value = r.clamped;
        this.d[field] = el.value;
        this.refresh();
      });
    }
    this.body.addEventListener("click", (ev) => {
      const t = ev.target as Element | null;
      const remove = t?.closest<HTMLButtonElement>("[data-create-remove]");
      if (remove) {
        const row = manualRows(this.d.manual)[Number(remove.dataset.createRemove)];
        if (row) this.removeManual(row.ids);
        this.picker?.();
      }
      if (t?.closest("[data-create-subject-clear]")) {
        this.d.subject = null;
        this.renderSubject();
        this.refresh();
      }
    });
    form.addEventListener("submit", (ev) => {
      ev.preventDefault();
      void this.submit();
    });
  }

  private renderCategories(): void {
    const t = this.targetOf(this.d.target);
    this.q("[data-create-categories]").innerHTML = (t?.categories ?? [])
      .map(
        (c) =>
          `<label class="poll-create__choice"><input type="radio" name="category" value="${esc(c.wire)}"${c.wire === this.d.category ? " checked" : ""}>` +
          `<span class="poll-create__choice-text"><span>${esc(c.label)}</span><span class="poll-create__hint">${esc(c.hint)}</span></span></label>`
      )
      .join("");
  }

  private renderScope(): void {
    const box = this.q("[data-create-scope]");
    const label = this.targetOf(this.d.target)?.label ?? "候補";
    const byShow = this.d.target === "performance";
    const name = this.body.querySelector<HTMLElement>('input[name="scope"][value="manual"] + .poll-create__choice-text > span');
    if (name) name.textContent = this.manualLabel();
    if (this.d.scope === "all") {
      box.innerHTML = `<p class="poll-create__hint">${byShow ? "すべてのライブから投票できます。" : `全${esc(label)}から自由に投票できます。`}</p>`;
      return;
    }
    if (this.d.scope === "brand") {
      const picked = new Set(this.d.brands);
      box.innerHTML =
        `<p class="poll-create__hint">チェックしたブランドの${esc(label)}だけが候補になります。複数選択可。</p>` +
        `<div class="poll-create__choices poll-create__choices--grid">` +
        this.form.scopeBrands
          .map(
            (b) =>
              `<label class="poll-create__choice"><input type="checkbox" name="brand" value="${esc(b.brandId)}"${picked.has(b.brandId) ? " checked" : ""}>` +
              `<span class="poll-create__choice-text"><span>${esc(b.name)}</span></span></label>`
          )
          .join("") +
        `</div>`;
      return;
    }
    box.innerHTML =
      `<p class="poll-create__hint">${byShow ? `選んだ公演で歌った曲だけが候補になります。${this.form.manualMax}曲まで。` : "候補は2件以上必要です。"}<span data-create-manual-count></span></p>` +
      `<ul class="poll-create__manual" data-create-manual></ul>` +
      `<div class="poll-create__picker" data-create-manual-picker></div>`;
    this.renderManual();
    if (!this.d.target) return;
    this.picker = mountPicker(this.q("[data-create-manual-picker]"), this.d.target, null, {
      has: (e) => this.d.manual.some((m) => m.id === e),
      remaining: () => this.form.manualMax - this.d.manual.length,
      vote: async (e, name) => {
        if (this.d.manual.some((m) => m.id === e)) return false;
        this.d.manual.push({ id: e, label: name || e });
        this.renderManual();
        this.refresh();
        return true;
      },
      words: byShow ? { ...ADD_WORDS, open: "公演を足す" } : ADD_WORDS,
      ...(byShow
        ? {
            bulk: {
              add: (items) => {
                if (this.d.manual.length + items.length > this.form.manualMax) return `候補は${this.form.manualMax}曲までです。いま${this.d.manual.length}曲選んでいます。`;
                this.d.manual.push(...items);
                this.renderManual();
                this.refresh();
                return null;
              },
              remove: (ids) => this.removeManual(ids),
            },
          }
        : {}),
    });
  }

  private removeManual(ids: string[]): void {
    const gone = new Set(ids);
    this.d.manual = this.d.manual.filter((m) => !gone.has(m.id));
    this.renderManual();
    this.refresh();
  }

  private renderManual(): void {
    const list = this.body.querySelector<HTMLElement>("[data-create-manual]");
    if (!list) return;
    const byShow = this.d.target === "performance";
    list.innerHTML = this.d.manual.length
      ? manualRows(this.d.manual)
          .map(
            (r, i) =>
              `<li class="poll-create__manual-row"><span>${esc(r.label)}${r.sub ? ` <span class="poll-pick__sub">${esc(r.sub)}</span>` : ""}</span>` +
              `<button type="button" class="poll-pick__reset" data-create-remove="${i}" aria-label="${esc(r.label)}を外す">外す</button></li>`
          )
          .join("")
      : `<li class="poll-create__hint">「${byShow ? "公演を足す" : "候補を追加"}」から選んでください</li>`;
    const count = this.body.querySelector<HTMLElement>("[data-create-manual-count]");
    if (count) count.textContent = ` ${this.d.manual.length}${byShow ? "曲が候補" : "件選択中"}`;
  }

  private renderSubject(): void {
    const box = this.q("[data-create-subject]");
    const s = this.d.subject;
    box.innerHTML = s
      ? `<p class="poll-create__subject-now"><b>${esc(s.label)}</b>（${esc(this.targetOf(s.kind)?.label ?? "")}）` +
        `<button type="button" class="poll-pick__reset" data-create-subject-clear>主役を外す</button></p>`
      : "";
    if (!s) for (const r of this.body.querySelectorAll<HTMLInputElement>('input[name="subject-kind"]')) r.checked = false;
  }

  private openSubjectPicker(kind: string): void {
    const el = this.q("[data-create-subject-picker]");
    mountPicker(el, kind, null, {
      has: (e) => this.d.subject?.kind === kind && this.d.subject.id === e,
      remaining: () => 1,
      vote: async (e, name) => {
        this.d.subject = { kind, id: e, label: name || e };
        this.renderSubject();
        this.refresh();
        void this.fillSetlistIfNeeded();
        return true;
      },
      words: SUBJECT_WORDS,
    });
    // 種類を選んだらすぐ探せるように開いておく。
    el.querySelector<HTMLButtonElement>("[data-pick-open]")?.click();
  }

  /** 主役が公演で種類が披露なら、その公演で歌った曲を全部指定候補にして「候補指定」にする。 */
  private async fillSetlistIfNeeded(): Promise<void> {
    const s = this.d.subject;
    if (this.d.target !== "performance" || s?.kind !== "show") return;
    this.setlistData ??= (async () => {
      try {
        const get = async (f: string) => {
          const res = await fetch(`/poll-pick/${f}.json`, { headers: { Accept: "application/json" } });
          if (!res.ok) throw new Error(String(res.status));
          return res.json();
        };
        const [setlists, shows, songs] = await Promise.all([get("setlists"), get("show"), get("song")]);
        return { setlists, shows: shows.rows, songs: songs.rows };
      } catch {
        this.setlistData = null;
        return null;
      }
    })();
    const data = await this.setlistData;
    // 読み込むあいだに主役や種類が替わっていたらやめる。
    if (!data || this.d.target !== "performance" || this.d.subject?.id !== s.id) return;
    this.d.manual = setlistCandidates(s.id, data.setlists, data.shows, data.songs, this.wasm.performance).slice(0, this.form.manualMax);
    this.d.scope = "manual";
    const radio = this.body.querySelector<HTMLInputElement>('input[name="scope"][value="manual"]');
    if (radio) radio.checked = true;
    this.renderScope();
    this.refresh();
  }

  private renderPreview(): void {
    const box = this.body.querySelector<HTMLElement>("[data-create-preview]");
    if (!box) return;
    const title = this.d.title.trim();
    const description = this.d.description.trim();
    box.innerHTML = pollCardHtml({
      id: "preview",
      title: title || "お題のタイトル",
      target: this.d.target ?? "",
      // 種類を選ぶまでは種類の印字を出さない (曲と決めつけて見せない)。
      mark: this.d.target ? undefined : "種類を選ぶと、ここに出ます",
      description: description || null,
      totalVotes: 0,
      open: true,
      endsHtml: this.ends[String(this.d.days)] ?? "",
      topHtml: null,
      hidden: this.d.hideInterim,
      link: false,
    });
  }

  private titleOk(): boolean {
    return this.wasm.input("title", this.d.title)?.acceptable ?? false;
  }

  private refresh(): void {
    this.renderPreview();
    for (const [field, sel] of [
      ["title", "[data-create-title-count]"],
      ["description", "[data-create-desc-count]"],
    ] as const) {
      const r = this.wasm.input(field, this.d[field]);
      if (r) this.q(sel).textContent = `${r.length}/${r.max}`;
    }
    this.q("[data-create-target-note]").hidden = !!this.d.target;
    // カテゴリと投票候補は種類で選択肢が決まるので、種類を選ぶまで出さない。
    for (const el of this.body.querySelectorAll<HTMLElement>("[data-create-needs-target]")) el.hidden = !this.d.target;
    this.q("[data-create-category-note]").hidden = !!this.d.category;
    const why = blocker(this.d, this.titleOk(), this.exhausted);
    const submit = this.q<HTMLButtonElement>("[data-create-submit]");
    submit.disabled = !!why || this.busy;
    this.q("[data-create-why]").textContent = why ?? "";
  }

  private async loadQuota(): Promise<void> {
    try {
      const res = await fetch("/api/polls/quota", { credentials: "same-origin", headers: { Accept: "application/json" } });
      if (res.status === 401) return this.loggedOut();
      if (!res.ok) return;
      const note = this.wasm.quota(await res.text());
      if (!note) return;
      const el = this.q("[data-create-quota]");
      el.textContent = note.text;
      el.classList.toggle("poll-create__note--warn", note.isExhausted);
      el.hidden = false;
      this.exhausted = note.isExhausted;
      this.refresh();
    } catch {
      // 読めなければ出さない (送信も止めない)。
    }
  }

  private loggedOut(): void {
    this.body.hidden = true;
    const login = this.root.querySelector<HTMLElement>("[data-create-login]");
    if (login) login.hidden = false;
  }

  private async submit(): Promise<void> {
    if (this.busy || blocker(this.d, this.titleOk(), this.exhausted)) return;
    const err = this.q("[data-create-error]");
    err.hidden = true;
    this.busy = true;
    this.refresh();
    try {
      const res = await fetch("/api/polls", {
        method: "POST",
        credentials: "same-origin",
        headers: { "Content-Type": "application/json", Accept: "application/json" },
        body: JSON.stringify(requestBody(this.d)),
      });
      if (res.ok) {
        const created = (await res.json()) as { id?: string };
        if (created.id) {
          window.location.assign(`/polls/${encodeURIComponent(created.id)}/`);
          return;
        }
      }
      const b = (await res.json().catch(() => ({}))) as { error?: string };
      err.textContent = createFailure(res.status, b.error);
      err.hidden = false;
      // 弾かれた送信も枠に数えられるので、残りを読み直す。
      void this.loadQuota();
    } catch {
      err.textContent = "通信できませんでした。";
      err.hidden = false;
    }
    this.busy = false;
    this.refresh();
  }
}
