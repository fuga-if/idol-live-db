/**
 * お題のコメントの島 (docs/WEB-POLLS.md「コメント」)。ログインしている人に、書く・直す・消す・♥・通報・非表示を出す。
 *
 * - Worker が組んだ節 (誰が見ても同じ一覧) を、ログインしている人のときだけ組み直す。していなければ何もしない
 *   (ログインへの入口がそのまま見える)。
 * - どの行に何を出すか (♥・通報・直す・非表示・畳み)、書く入口の言葉、時刻の言い方は、アプリと同じく
 *   コアの poll_comment_section (wasm)。書くシートの字数・送れるか・断られたときの言葉は poll_comment_draft。
 * - 自分で非表示にしたコメントと書き手は、アプリと同じく端末 (この Web ではブラウザの localStorage) にだけ覚える。
 * - 通信は /api/* (Worker の中継)。
 */
import { cardKeys, entryView, esc, type Card } from "./poll-view";

type Row = {
  id: string;
  body: string;
  entityId: string | null;
  authorName: string;
  authorPublicId: string | null;
  likeCount: number;
  status: string;
  kind: "comment" | "reported" | "hiddenByMe";
  isMine: boolean;
  liked: boolean;
  canLike: boolean;
  timeLabel: string;
  badge: string | null;
  collapsedText: string | null;
  collapsedAction: string | null;
  hiddenByAuthor: boolean;
  canHide: boolean;
  canReport: boolean;
  canEdit: boolean;
};
type Section = { rows: Row[]; countLabel: string; entry: { kind: "write" | "edit" | "signIn" | "disabled"; text: string }; isEmpty: boolean };
type Texts = {
  texts: Record<string, string>;
  reasons: { wire: string; label: string }[];
  sorts: { sort: "popular" | "latest"; label: string }[];
  limits: { maxChars: number; maxLines: number; pageSize: number };
};
type WireComment = { id: string; body: string; entityId: string | null; author: { name: string; publicId: string | null }; likeCount: number; status: string; createdAt: number; edited: boolean };
type Page = { comments: WireComment[]; total: number; nextOffset: number | null };
type Mine = { comment: WireComment | null; likedIds: string[]; reportedIds: string[]; votedEntityIds: string[]; canWrite: string };
type Wasm = typeof import("./query/imas_query_wasm");

const MARK = "__Host-in";
const HIDES_KEY = "poll-comment-hides";
/** 通報に添える言葉の上限 (サーバが切る長さ)。 */
const REPORT_DETAIL_MAX = 300;

function signedIn(): boolean {
  return document.cookie.split(";").some((c) => c.trim().startsWith(`${MARK}=1`));
}

type Hides = { commentIds: string[]; authorPublicIds: string[] };
export function readHides(): Hides {
  try {
    const v = JSON.parse(localStorage.getItem(HIDES_KEY) ?? "{}") as Partial<Hides>;
    return { commentIds: Array.isArray(v.commentIds) ? v.commentIds : [], authorPublicIds: Array.isArray(v.authorPublicIds) ? v.authorPublicIds : [] };
  } catch {
    return { commentIds: [], authorPublicIds: [] };
  }
}
function writeHides(h: Hides): void {
  try {
    localStorage.setItem(HIDES_KEY, JSON.stringify(h));
  } catch {
    // 覚えられなければ、このページの間だけ隠す。
  }
}
/** 非表示を足す・外す (同じ id は 1 つ)。 */
export function toggleHide(h: Hides, kind: "comment" | "author", id: string, on: boolean): Hides {
  const key = kind === "comment" ? "commentIds" : "authorPublicIds";
  const list = h[key].filter((x) => x !== id);
  return { ...h, [key]: on ? [...list, id] : list };
}

/** 1 行の HTML (区画の表示はコアが決めたものをそのまま置く)。 */
export function rowHtml(r: Row, names: Map<string, string>, t: Record<string, string>): string {
  const about = r.entityId ? names.get(r.entityId) : null;
  const meta =
    `<p class="poll-comment__meta"><b>${esc(r.authorName)}</b>` +
    (about ? `<span class="poll-comment__about">${esc(about)}</span>` : "") +
    `<span class="poll-comment__time">${esc(r.timeLabel)}</span>` +
    (r.badge ? `<span class="poll-comment__badge">${esc(r.badge)}</span>` : "") +
    `</p>`;
  if (r.kind !== "comment") {
    return (
      `<li class="poll-comment poll-comment--collapsed" data-comment="${esc(r.id)}">` +
      `<p class="poll-comment__body poll-comment__body--hidden">${esc(r.collapsedText ?? "")}` +
      (r.collapsedAction
        ? ` <button type="button" class="poll-pick__reset" data-comment-${r.kind === "reported" ? "reveal" : "restore"}${r.hiddenByAuthor ? ` data-author="${esc(r.authorPublicId ?? "")}"` : ""}>${esc(r.collapsedAction)}</button>`
        : "") +
      `</p></li>`
    );
  }
  const like = r.canLike
    ? `<button type="button" class="poll-comment__like" data-comment-like aria-pressed="${r.liked}"><span aria-hidden="true">♥</span> ${r.likeCount}</button>`
    : r.likeCount > 0
      ? `<span class="poll-comment__likes"><span aria-hidden="true">♥</span> ${r.likeCount}</span>`
      : "";
  const actions = [
    r.canEdit ? `<button type="button" class="poll-pick__reset" data-comment-edit>${esc(t.swipeEdit ?? "直す")}</button>` : "",
    r.isMine && r.status !== "hidden" ? `<button type="button" class="poll-pick__reset" data-comment-delete>${esc(t.swipeDelete ?? "消す")}</button>` : "",
    r.canHide ? `<button type="button" class="poll-pick__reset" data-comment-hide>${esc(t.swipeHide ?? "非表示")}</button>` : "",
    r.canReport ? `<button type="button" class="poll-pick__reset" data-comment-report>${esc(t.swipeReport ?? "通報")}</button>` : "",
  ].join("");
  return (
    `<li class="poll-comment${r.isMine ? " poll-comment--mine" : ""}" data-comment="${esc(r.id)}"${r.authorPublicId ? ` data-author="${esc(r.authorPublicId)}"` : ""}>` +
    meta +
    `<p class="poll-comment__body">${esc(r.body)}</p>` +
    `<div class="poll-comment__actions">${like}${actions}</div>` +
    `</li>`
  );
}

export function startComments(root: HTMLElement): void {
  const section = document.querySelector<HTMLElement>("[data-poll-comments]");
  if (!section || !signedIn()) return;
  const island = section.querySelector<HTMLElement>("[data-comments-island]");
  const fixed = section.querySelector<HTMLElement>("[data-comments-static]");
  if (!island || !fixed) return;
  void new Comments(root, section, island, fixed).start();
}

class Comments {
  private wasm!: Wasm;
  private t!: Texts;
  private page: Page = { comments: [], total: 0, nextOffset: null };
  private mine: Mine | null = null;
  private mineJson = "";
  private sort: "popular" | "latest" = "popular";
  private revealed: string[] = [];
  private names = new Map<string, string>();
  private id: string;
  private target: string;

  constructor(
    root: HTMLElement,
    private section: HTMLElement,
    private island: HTMLElement,
    private fixed: HTMLElement
  ) {
    this.id = root.dataset.poll ?? "";
    this.target = root.dataset.pollTarget ?? "";
    // ページの候補の行から名前を集める (無い分はあとで札を引く)。
    for (const li of root.querySelectorAll<HTMLElement>("[data-entity]")) {
      const title = li.querySelector(".ranking-row__title")?.textContent?.trim();
      if (li.dataset.entity && title) this.names.set(li.dataset.entity, title);
    }
  }

  private api(path: string, init: RequestInit = {}): Promise<Response> {
    return fetch(`/api${path}`, { credentials: "same-origin", ...init, headers: { Accept: "application/json", ...(init.body ? { "Content-Type": "application/json" } : {}), ...(init.headers ?? {}) } });
  }

  async start(): Promise<void> {
    try {
      const mod = await import("./query/imas_query_wasm");
      await mod.default();
      this.wasm = mod;
      this.t = JSON.parse(mod.poll_comment_texts_json()) as Texts;
      await Promise.all([this.loadPage(false), this.loadMine()]);
    } catch {
      return; // 読めなければ Worker の一覧のまま。
    }
    this.fixed.hidden = true;
    this.island.hidden = false;
    this.island.addEventListener("click", (ev) => void this.onClick(ev));
    document.addEventListener("poll:voted", () => void this.loadMine().then(() => this.render()));
    this.render();
  }

  private async loadPage(more: boolean): Promise<void> {
    const offset = more ? (this.page.nextOffset ?? 0) : 0;
    const res = await this.api(`/polls/${encodeURIComponent(this.id)}/comments?sort=${this.sort}&limit=${this.t.limits.pageSize}&offset=${offset}`);
    if (!res.ok) throw new Error(String(res.status));
    const next = (await res.json()) as Page;
    this.page = more ? { comments: [...this.page.comments, ...next.comments], total: next.total, nextOffset: next.nextOffset } : next;
    await this.fillNames(next.comments.flatMap((c) => (c.entityId ? [c.entityId] : [])));
  }

  private async loadMine(): Promise<void> {
    const res = await this.api(`/polls/${encodeURIComponent(this.id)}/comments/me`);
    if (!res.ok) {
      this.mine = null;
      this.mineJson = "";
      return;
    }
    this.mineJson = await res.text();
    this.mine = JSON.parse(this.mineJson) as Mine;
    await this.fillNames([...this.mine.votedEntityIds, ...(this.mine.comment?.entityId ? [this.mine.comment.entityId] : [])]);
  }

  private async fillNames(ids: string[]): Promise<void> {
    const missing = [...new Set(ids)].filter((e) => !this.names.has(e));
    if (missing.length === 0) return;
    const keys = [...new Set(missing.flatMap((e) => cardKeys(this.target, e)))].slice(0, 100);
    try {
      const res = await fetch(`/polls/cards.json?keys=${keys.map(encodeURIComponent).join(",")}`, { headers: { Accept: "application/json" } });
      if (!res.ok) return;
      const cards = ((await res.json()) as { cards?: Record<string, Card> }).cards ?? {};
      for (const e of missing) {
        const v = entryView(this.target, e, cards);
        if (v) this.names.set(e, v.title);
      }
    } catch {
      // 名前が引けなければ投票先の札を出さない。
    }
  }

  private view(): Section | null {
    const voted = (this.mine?.votedEntityIds ?? []).map((e) => ({ entityId: e, name: this.names.get(e) ?? e }));
    const json = this.wasm.poll_comment_section_json(
      JSON.stringify(this.page),
      this.mineJson,
      JSON.stringify(readHides()),
      JSON.stringify(this.revealed),
      true,
      Date.now(),
      JSON.stringify(voted)
    );
    return json ? (JSON.parse(json) as Section) : null;
  }

  private render(): void {
    const v = this.view();
    if (!v) return;
    const count = this.section.querySelector<HTMLElement>("[data-comments-count]");
    if (count) count.textContent = v.countLabel;
    const t = this.t.texts;
    const sorts = this.t.sorts
      .map((o) => `<button type="button" class="poll-seg__tab" data-comment-sort="${o.sort}" aria-pressed="${o.sort === this.sort}">${esc(o.label)}</button>`)
      .join("");
    const entry =
      v.entry.kind === "write" || v.entry.kind === "edit"
        ? `<button type="button" class="btn poll-comments__write" data-comment-write>${esc(v.entry.text)}</button>`
        : `<p class="poll__note">${esc(v.entry.text)}</p>`;
    this.island.innerHTML =
      `<div class="poll-comments__bar">${entry}<div class="poll-seg__tabs" role="group" aria-label="並べ替え">${sorts}</div></div>` +
      (v.isEmpty
        ? `<p class="poll__note">${esc(t.emptyTitle ?? "")}。${esc(t.emptyMessage ?? "")}</p>`
        : `<ol class="poll-comments__list">${v.rows.map((r) => rowHtml(r, this.names, t)).join("")}</ol>`) +
      (this.page.nextOffset !== null ? `<button type="button" class="btn btn--ghost poll-comments__more" data-comment-more>もっと見る</button>` : "") +
      `<p class="poll__error" data-comment-error role="status" hidden></p>`;
  }

  private error(message: string): void {
    const el = this.island.querySelector<HTMLElement>("[data-comment-error]");
    if (!el) return;
    el.textContent = message;
    el.hidden = false;
  }

  private async failure(res: Response, sent = ""): Promise<string> {
    return this.wasm.poll_comment_rejection_message(res.status, await res.text().catch(() => ""), sent);
  }

  private async onClick(ev: MouseEvent): Promise<void> {
    const el = ev.target as Element | null;
    const btn = el?.closest<HTMLButtonElement>("button");
    if (!btn) return;
    const li = btn.closest<HTMLElement>("[data-comment]");
    const cid = li?.dataset.comment ?? "";
    if (btn.dataset.commentSort) {
      this.sort = btn.dataset.commentSort === "latest" ? "latest" : "popular";
      await this.reload(() => this.loadPage(false));
    } else if (btn.hasAttribute("data-comment-more")) {
      await this.reload(() => this.loadPage(true));
    } else if (btn.hasAttribute("data-comment-reveal")) {
      this.revealed.push(cid);
      this.render();
    } else if (btn.hasAttribute("data-comment-restore")) {
      const author = btn.dataset.author;
      writeHides(author ? toggleHide(readHides(), "author", author, false) : toggleHide(readHides(), "comment", cid, false));
      this.render();
    } else if (btn.hasAttribute("data-comment-hide")) {
      const choice = await this.choose(this.t.texts.swipeHide ?? "非表示", [
        { value: "comment", label: this.t.texts.hideThis ?? "" },
        ...(li?.dataset.author ? [{ value: "author", label: this.t.texts.hideAuthor ?? "" }] : []),
      ]);
      if (choice === "comment") writeHides(toggleHide(readHides(), "comment", cid, true));
      if (choice === "author" && li?.dataset.author) writeHides(toggleHide(readHides(), "author", li.dataset.author, true));
      this.render();
    } else if (btn.hasAttribute("data-comment-like")) {
      btn.disabled = true;
      const on = btn.getAttribute("aria-pressed") !== "true";
      const res = await this.api(`/poll-comments/${encodeURIComponent(cid)}/like`, { method: on ? "PUT" : "DELETE" }).catch(() => null);
      if (!res || !res.ok) return this.error(res ? await this.failure(res) : "通信できませんでした。");
      const r = (await res.json()) as { liked: boolean; likeCount: number };
      const c = this.page.comments.find((x) => x.id === cid);
      if (c) c.likeCount = r.likeCount;
      if (this.mine) {
        this.mine.likedIds = r.liked ? [...new Set([...this.mine.likedIds, cid])] : this.mine.likedIds.filter((x) => x !== cid);
        this.mineJson = JSON.stringify(this.mine);
      }
      this.render();
    } else if (btn.hasAttribute("data-comment-report")) {
      await this.report(cid);
    } else if (btn.hasAttribute("data-comment-write") || btn.hasAttribute("data-comment-edit")) {
      await this.compose();
    } else if (btn.hasAttribute("data-comment-delete")) {
      const ok = await this.confirm(this.t.texts.deleteConfirmTitle ?? "", this.t.texts.deleteConfirmMessage ?? "", this.t.texts.swipeDelete ?? "消す");
      if (!ok) return;
      const res = await this.api(`/polls/${encodeURIComponent(this.id)}/comment`, { method: "DELETE" }).catch(() => null);
      if (!res || !res.ok) return this.error(res ? await this.failure(res) : "通信できませんでした。");
      await this.reload(() => Promise.all([this.loadPage(false), this.loadMine()]).then(() => undefined));
    }
  }

  private async reload(work: () => Promise<void>): Promise<void> {
    try {
      await work();
      this.render();
    } catch {
      this.error("コメントを読み込めませんでした。少し時間をおいてもう一度。");
    }
  }

  // ---------------------------------------------------------------- 小窓

  private dialog(inner: string): HTMLDialogElement {
    const dlg = document.createElement("dialog");
    dlg.className = "poll-dialog";
    dlg.innerHTML = inner;
    document.body.append(dlg);
    dlg.addEventListener("close", () => dlg.remove());
    dlg.showModal();
    return dlg;
  }

  /** 選んだ値。やめたら null。 */
  private choose(title: string, options: { value: string; label: string }[]): Promise<string | null> {
    return new Promise((resolve) => {
      const dlg = this.dialog(
        `<form method="dialog" class="poll-dialog__form"><h2 class="poll-dialog__title">${esc(title)}</h2>` +
          options.map((o) => `<button type="submit" class="btn btn--ghost poll-dialog__choice" value="${esc(o.value)}">${esc(o.label)}</button>`).join("") +
          `<div class="poll-dialog__actions"><button type="submit" class="btn btn--ghost" value="">キャンセル</button></div></form>`
      );
      dlg.addEventListener("close", () => resolve(dlg.returnValue || null));
    });
  }

  private confirm(title: string, message: string, ok: string): Promise<boolean> {
    return new Promise((resolve) => {
      const dlg = this.dialog(
        `<form method="dialog" class="poll-dialog__form"><h2 class="poll-dialog__title">${esc(title)}</h2>` +
          `<p class="poll-dialog__note">${esc(message)}</p>` +
          `<div class="poll-dialog__actions"><button type="submit" class="btn btn--ghost" value="">キャンセル</button>` +
          `<button type="submit" class="btn" value="ok">${esc(ok)}</button></div></form>`
      );
      dlg.addEventListener("close", () => resolve(dlg.returnValue === "ok"));
    });
  }

  /** 書く・直すシート。 */
  private compose(): Promise<void> {
    const t = this.t.texts;
    const mine = this.mine;
    if (!mine) return Promise.resolve();
    const voted = mine.votedEntityIds;
    const initial = this.wasm.poll_comment_default_entity(this.mineJson) ?? voted[0] ?? "";
    const choose =
      voted.length > 1
        ? `<fieldset class="poll-dialog__choices"><legend>${esc(t.composeChooseEntity ?? "")}</legend>` +
          voted
            .map(
              (e) =>
                `<label class="poll-create__choice"><input type="radio" name="entity" value="${esc(e)}"${e === initial ? " checked" : ""}>` +
                `<span class="poll-create__choice-text"><span>${esc(this.names.get(e) ?? e)}</span></span></label>`
            )
            .join("") +
          `</fieldset>`
        : `<p class="poll-dialog__note"><b>${esc(this.names.get(initial) ?? initial)}</b> ${esc(t.composeAsVoter ?? "")}</p>`;
    const dlg = this.dialog(
      `<form method="dialog" class="poll-dialog__form" data-compose>` +
        `<h2 class="poll-dialog__title">${esc(t.composeTitle ?? "")}</h2>` +
        choose +
        `<label class="poll-dialog__label" for="poll-comment-body">${esc(t.composeTitle ?? "")}</label>` +
        `<textarea id="poll-comment-body" class="poll-create__input poll-create__textarea" rows="4" placeholder="${esc(t.composePlaceholder ?? "")}" data-compose-body>${esc(mine.comment?.body ?? "")}</textarea>` +
        `<p class="poll-create__count" data-compose-count></p>` +
        `<p class="poll__error" data-compose-message role="status" hidden></p>` +
        `<p class="poll-dialog__note">${esc(t.composeRule ?? "")}</p>` +
        `<div class="poll-dialog__actions"><button type="submit" class="btn btn--ghost" value="">キャンセル</button>` +
        `<button type="button" class="btn" data-compose-send>送る</button></div></form>`
    );
    const body = dlg.querySelector<HTMLTextAreaElement>("[data-compose-body]")!;
    const count = dlg.querySelector<HTMLElement>("[data-compose-count]")!;
    const message = dlg.querySelector<HTMLElement>("[data-compose-message]")!;
    const send = dlg.querySelector<HTMLButtonElement>("[data-compose-send]")!;
    let rejected: { status: number; response: string; sent: string } | null = null;
    let busy = false;
    const draw = () => {
      const d = JSON.parse(this.wasm.poll_comment_draft_json(body.value, rejected?.status ?? 0, rejected?.response ?? "", rejected?.sent ?? "")) as {
        counterLabel: string;
        overLimit: boolean;
        canSend: boolean;
        message: string | null;
      };
      count.textContent = d.counterLabel;
      count.classList.toggle("poll-create__count--over", d.overLimit);
      message.textContent = d.message ?? "";
      message.hidden = !d.message;
      send.disabled = !d.canSend || busy;
    };
    body.addEventListener("input", draw);
    send.addEventListener("click", () =>
      void (async () => {
        const entityId = dlg.querySelector<HTMLInputElement>('input[name="entity"]:checked')?.value ?? initial;
        const sent = body.value;
        busy = true;
        draw();
        const res = await this.api(`/polls/${encodeURIComponent(this.id)}/comment`, { method: "PUT", body: JSON.stringify({ entityId, body: sent }) }).catch(() => null);
        busy = false;
        if (!res) {
          rejected = { status: 503, response: "", sent };
          return draw();
        }
        if (!res.ok) {
          rejected = { status: res.status, response: await res.text().catch(() => ""), sent };
          return draw();
        }
        dlg.close();
        await this.reload(() => Promise.all([this.loadPage(false), this.loadMine()]).then(() => undefined));
      })()
    );
    draw();
    body.focus();
    return Promise.resolve();
  }

  /** 通報のシート。送れたら自分の通報に足す (コアの区画がその行を出さなくなる)。 */
  private async report(cid: string): Promise<void> {
    const t = this.t.texts;
    const dlg = this.dialog(
      `<form method="dialog" class="poll-dialog__form">` +
        `<h2 class="poll-dialog__title">${esc(t.reportTitle ?? "")}</h2>` +
        `<fieldset class="poll-dialog__choices"><legend>理由</legend>` +
        this.t.reasons
          .map(
            (r, i) =>
              `<label class="poll-create__choice"><input type="radio" name="reason" value="${esc(r.wire)}"${i === 0 ? " checked" : ""}>` +
              `<span class="poll-create__choice-text"><span>${esc(r.label)}</span></span></label>`
          )
          .join("") +
        `</fieldset>` +
        `<label class="poll-dialog__label" for="poll-report-detail">補足（任意）</label>` +
        `<textarea id="poll-report-detail" class="poll-create__input poll-create__textarea" rows="2" maxlength="${REPORT_DETAIL_MAX}" data-report-detail></textarea>` +
        `<p class="poll-dialog__note">${esc(t.reportRule ?? "")}</p>` +
        `<p class="poll__error" data-report-message role="status" hidden></p>` +
        `<div class="poll-dialog__actions"><button type="submit" class="btn btn--ghost" value="">キャンセル</button>` +
        `<button type="button" class="btn" data-report-send>${esc(t.reportButton ?? "")}</button></div></form>`
    );
    const send = dlg.querySelector<HTMLButtonElement>("[data-report-send]")!;
    const msg = dlg.querySelector<HTMLElement>("[data-report-message]")!;
    send.addEventListener("click", () =>
      void (async () => {
        const reason = dlg.querySelector<HTMLInputElement>('input[name="reason"]:checked')?.value ?? "other";
        const detail = dlg.querySelector<HTMLTextAreaElement>("[data-report-detail]")?.value.trim() ?? "";
        send.disabled = true;
        const res = await this.api(`/poll-comments/${encodeURIComponent(cid)}/report`, { method: "POST", body: JSON.stringify(detail ? { reason, detail } : { reason }) }).catch(() => null);
        send.disabled = false;
        if (!res || !res.ok) {
          msg.textContent = res ? await this.failure(res) : "通信できませんでした。";
          msg.hidden = false;
          return;
        }
        dlg.close();
        await this.reload(() => this.loadMine());
      })()
    );
  }
}
