/**
 * ブログを書く画面 (/notes/write/) の動き。アプリの書く画面 (NoteWritingSheet.swift) を Web に移したもの。
 *
 * - 本文の編集面はアプリと同じ note_editor.html を iframe で開く (同じ origin なので `editor.*` を直に呼び、
 *   向こうからは postMessage で {type:'change'|'title'|'state'|'link'|'meta'|'ready'} が来る)。
 * - Markdown との行き来・公開の前の確かめ・断られたときの言葉・歌詞の行の選び方は imas-core (wasm)。
 *   ここに規則は書かない。
 * - 読み書きは Worker の中継 (/notes/api/…。Cookie のセッションを Bearer にして API へ) だけ。
 * - 書いている途中は 2 秒止まるたびに下書きに残す (アプリと同じ下書き。端末をまたいで続きから書ける)。
 *
 * 開き方: /notes/write/?draft=<下書き> | ?note=<書き直すブログ> | ?kind=<種類>[&show=<公演>]
 *
 * 参戦レポは同じライブの公演をいくつでも付けられる (DAY1・DAY2 をまとめて 1 本)。ライブを探して公演に印を付ける。
 */
import { loadFold, type Fold } from "./search/fold";
import { getMark, isMarkOn, syncMarks } from "./marks/store";

type Wasm = typeof import("./query/imas_query_wasm");
type Kind = { wire: string; label: string; hint: string };
type Payload = { kind: string; title: string; markdown: string; showIds: string[]; noteId: string | null };
/** `/notes-shows.json` (ライブの key → ライブと公演)。 */
/** `sung` はその公演のセトリの歌った行の数 (選べるかの判定に使う)。 */
type EventShows = { id: string; name: string; shows: { id: string; name: string; short: string; date: string; sung: number }[] };
type Row = { n: string; s: string | null; k: string; f: string };
type Shard = { kind: string; label: string; sep: string; rows: Row[] };
type Pick = { kind: "song" | "idol" | "event"; id: string; name: string; sub: string | null };

const API = "/notes/api";
const SAVE_AFTER_MS = 2000;

const $ = <T extends Element>(sel: string) => document.querySelector<T>(sel)!;

export function startNoteWriter(): void {
  new Writer().start().catch((e) => {
    console.error(e);
    toast("書く画面を開けませんでした。開き直してください。", "error");
  });
}

class Writer {
  private wasm!: Wasm;
  private frame = $<HTMLIFrameElement>("[data-nw-frame]");
  private kindSelect = $<HTMLSelectElement>("[data-nw-kind]");
  private status = $<HTMLElement>("[data-nw-status]");
  private publishBtn = $<HTMLButtonElement>("[data-nw-publish]");
  private dialog = $<HTMLDialogElement>("[data-nw-dialog]");

  private kind = "free";
  private title = "";
  private json = '{"blocks":[]}';
  /** 参戦レポの公演 (古い順)。 */
  private showIds: string[] = [];
  private noteId: string | null = null;
  private draftId: string | null = null;
  /** この画面が最後に読んだ・保存した下書きの updatedAt。保存のときに送り、別の端末が先に書き換えていたら 409 で知る。 */
  private draftUpdatedAt: string | null = null;
  private lastSaved = "";
  private saveTimer: number | undefined;
  private saving: Promise<void> | null = null;
  private saveState: "idle" | "saving" | "saved" | "failed" = "idle";
  private publishing = false;
  /** 公開前のプレビュー中 (書く面を読むだけにして見せている)。✓ をもう一度押すと公開する。 */
  private previewing = false;
  /** 上げている途中の画像の数 (書く面に仮の枠がある)。上がるまで公開させない。 */
  private uploading = 0;
  private state = { block: "p", align: "", inLink: false, bold: false, focused: "", canUndo: false, canRedo: false };

  async start(): Promise<void> {
    const ready = new Promise<void>((resolve) => {
      window.addEventListener("message", (e) => {
        if (e.origin !== location.origin || e.source !== this.frame.contentWindow) return;
        const msg = e.data as { type?: string } & Record<string, unknown>;
        if (msg.type === "ready") resolve();
        else this.onEditor(msg);
      });
    });
    this.frame.src = "/notes/write/editor/";
    const [wasm] = await Promise.all([loadWasm(), ready]);
    this.wasm = wasm;

    this.applyTheme();
    matchMedia("(prefers-color-scheme: dark)").addEventListener("change", () => this.applyTheme());
    this.wireBar();
    this.wireTools();

    const kinds = JSON.parse(wasm.note_kinds_json()) as Kind[];
    for (const k of kinds) this.kindSelect.append(new Option(k.label, k.wire));

    await this.loadInitial(kinds);
    this.lastSaved = this.key(this.payload());
    this.refresh();
    if (!this.title) this.editor().focusTitle();
    else this.editor().focusBody();
  }

  // ---------------------------------------------------------------- 読み込み

  private async loadInitial(kinds: Kind[]): Promise<void> {
    const q = new URLSearchParams(location.search);
    const draft = q.get("draft");
    const note = q.get("note");
    let markdown = "";
    if (draft && /^[a-z0-9]{1,20}$/.test(draft)) {
      const r = await api<{ draft: { id: string; noteId: string | null; kind: string; title: string; markdown: string; showId: string | null; showIds?: string[]; updatedAt?: string } }>("GET", `/me/note-drafts/${draft}`);
      if (r.ok) {
        const d = r.body.draft;
        this.draftId = d.id;
        this.draftUpdatedAt = d.updatedAt ?? null;
        this.noteId = d.noteId;
        this.kind = d.kind;
        this.title = d.title;
        this.showIds = d.showIds ?? (d.showId ? [d.showId] : []);
        markdown = d.markdown;
      } else if (r.status === 401) return goLogin();
      else toast("下書きが見つかりませんでした。新しく書きます。", "error");
    } else if (note && /^[a-z0-9]{1,20}$/.test(note)) {
      const [r, mine] = await Promise.all([
        api<{ note: { id: string; kind: string; title: string; markdown: string; showId?: string | null; showIds?: string[] } }>("GET", `/notes/${note}`),
        api<{ notes: { id: string }[] }>("GET", "/me/notes"),
      ]);
      if (r.status === 401 || mine.status === 401) return goLogin();
      if (r.ok && mine.ok && mine.body.notes.some((n) => n.id === note)) {
        const n = r.body.note;
        this.noteId = n.id;
        this.kind = n.kind;
        this.title = n.title;
        this.showIds = n.showIds ?? (n.showId ? [n.showId] : []);
        markdown = n.markdown;
      } else toast("このブログは書き直せません。新しく書きます。", "error");
    } else {
      const k = q.get("kind");
      if (k && kinds.some((x) => x.wire === k)) this.kind = k;
      const show = q.get("show");
      if (show && /^[\w@.\-]{1,120}$/.test(show)) this.showIds = [show];
    }
    if (!kinds.some((x) => x.wire === this.kind)) this.kind = "free";
    this.kindSelect.value = this.kind;

    const names = markdown ? await embedNames(JSON.parse(this.wasm.note_embeds_json(markdown)) as { kind: string; id: string }[]) : [];
    // 1 曲ずつのセトリの差し込みは曲のカードで見せる (その公演のセトリを引いておく)。
    const songShows = markdown ? (JSON.parse(this.wasm.note_setlist_song_shows_json(markdown)) as string[]) : [];
    const songs = (await Promise.all(songShows.map((id) => loadSetlistSongs(id)))).flatMap((r) => (r && r !== "login" ? r.songs : []));
    // 曲の差し込みも曲のカード (ジャケ・歌った人・試聴) で見せる。
    const cards = markdown ? await loadSongCards(JSON.parse(this.wasm.note_embedded_song_ids_json(markdown)) as string[]) : [];
    this.json = this.wasm.note_editor_json(markdown, JSON.stringify(names), JSON.stringify(songs), JSON.stringify(cards));
    const ed = this.editor();
    ed.load(this.json);
    ed.setTitle(this.title);
    this.refreshMeta();
    if (this.showIds.length) void this.loadShowLabel();
  }

  // ---------------------------------------------------------------- 編集面

  private editor(): EditorApi {
    return (this.frame.contentWindow as unknown as { editor: EditorApi }).editor;
  }

  private onEditor(msg: Record<string, unknown>): void {
    switch (msg.type) {
      case "change":
        this.json = String(msg.json ?? this.json);
        this.changed();
        break;
      case "title":
        this.title = String(msg.text ?? "");
        this.changed();
        break;
      case "state":
        this.state = {
          block: String(msg.block ?? "p"),
          align: String(msg.align ?? ""),
          inLink: !!msg.inLink,
          bold: !!msg.bold,
          focused: String(msg.focused ?? ""),
          canUndo: !!msg.canUndo,
          canRedo: !!msg.canRedo,
        };
        this.refreshTools();
        break;
      case "link":
        this.openSearch("link", String(msg.text ?? ""));
        break;
      case "image":
        // 貼り付け・落とし込み (書く面が枠を置いてある)。
        if (msg.file instanceof Blob) void this.uploadInto(String(msg.id), msg.file);
        break;
      case "meta":
        // 参戦レポは公演を選ぶ (種類は上の帯で替えられる)。
        if (this.kind === "report") void this.openShows();
        else {
          this.kindSelect.focus();
          this.kindSelect.showPicker?.();
        }
        break;
    }
  }

  private applyTheme(): void {
    const css = getComputedStyle(document.body);
    const v = (name: string) => css.getPropertyValue(name).trim();
    this.editor()?.theme({ bg: v("--ds-bg"), ink: v("--ds-ink"), ink2: v("--ds-ink2"), ink3: v("--ds-ink3"), sep: v("--ds-sep") });
  }

  /** 選んだ公演の呼び名 (同じライブは「ライブ名 DAY1・DAY2」の 1 つに。まとめ方は core)。 */
  private showLabel = "";

  private refreshMeta(): void {
    const parts = [this.kindSelect.selectedOptions[0]?.text ?? ""];
    if (this.kind === "report") parts.push(this.showIds.length ? this.showLabel || `${this.showIds.length} 公演` : "公演を選ぶ");
    this.editor().setMeta(parts.join("  ·  "));
  }

  private async loadShowLabel(): Promise<void> {
    const all = await loadEventShows().catch(() => ({}) as Record<string, EventShows>);
    this.setShows(this.showIds, all);
  }

  /** 公演を付ける。並び (古い順・重なりなし・上限) と呼び名は core に任せる。 */
  private setShows(ids: string[], all: Record<string, EventShows>): void {
    const candidates = ids.flatMap((id) => {
      for (const ev of Object.values(all)) {
        const s = ev.shows.find((x) => x.id === id);
        if (s) return [{ id, eventId: ev.id, eventName: ev.name, showName: s.name, date: s.date }];
      }
      return [];
    });
    if (candidates.length === ids.length) {
      const r = JSON.parse(this.wasm.note_shows_json(JSON.stringify(candidates))) as { label: string; showIds: string[] };
      this.showIds = r.showIds;
      this.showLabel = r.label;
    } else {
      // 表に無い公演 (ビルドより新しい公演) は、並びも名前もそのまま。
      this.showIds = ids.slice(0, this.wasm.note_max_shows());
      this.showLabel = "";
    }
    this.refreshMeta();
  }

  // ---------------------------------------------------------------- 上の帯

  private wireBar(): void {
    this.kindSelect.addEventListener("change", () => {
      this.kind = this.kindSelect.value;
      this.refreshMeta();
      this.changed();
      if (this.kind === "report" && !this.showIds.length) void this.openShows();
    });
    $<HTMLButtonElement>("[data-nw-close]").addEventListener("click", () => {
      if (this.previewing) this.endPreview();
      else void this.close();
    });
    this.publishBtn.addEventListener("click", () => this.next());
    window.addEventListener("beforeunload", (e) => {
      if (this.publishing) return;
      if (this.key(this.payload()) !== this.lastSaved && !this.isEmpty()) {
        void this.saveNow();
        e.preventDefault();
      }
    });
    document.addEventListener("keydown", (e) => {
      if ((e.metaKey || e.ctrlKey) && e.key === "Enter") {
        e.preventDefault();
        this.next();
      }
      if (e.key === "Escape" && this.previewing && !this.dialog.open) this.endPreview();
    });
  }

  private markdown(): string {
    return this.wasm.note_markdown_from_editor_json(this.json);
  }

  private payload(): Payload {
    return {
      kind: this.kind,
      title: this.title.trim(),
      markdown: this.markdown(),
      showIds: this.kind === "report" ? this.showIds : [],
      noteId: this.noteId,
    };
  }

  private key(p: Payload): string {
    return JSON.stringify(p);
  }

  private isEmpty(): boolean {
    const p = this.payload();
    return !p.title && !p.markdown;
  }

  private refresh(): void {
    const count = this.wasm.note_char_count(this.markdown());
    const state =
      this.saveState === "saving" ? "保存しています"
      : this.saveState === "saved" ? "下書きに保存しました"
      : this.saveState === "failed" ? "下書きに保存できませんでした"
      : this.draftId ? "下書き" : this.noteId ? "書き直し" : "";
    const uploading = this.uploading > 0 ? `${this.imageTexts().uploading}…` : "";
    this.status.textContent = this.previewing
      ? "プレビュー · まだ公開していません"
      : [uploading || state, count > 0 ? `${count.toLocaleString("ja-JP")} 字` : ""].filter(Boolean).join(" · ");
    this.status.dataset.state = this.previewing ? "preview" : this.saveState;
    this.publishBtn.disabled = this.publishing || this.uploading > 0 || !this.title.trim() || !this.markdown();
  }

  // ---------------------------------------------------------------- 下書き

  private changed(): void {
    this.refresh();
    clearTimeout(this.saveTimer);
    if (this.publishing) return;
    this.saveTimer = window.setTimeout(() => void this.saveNow(), SAVE_AFTER_MS);
  }

  private async saveNow(): Promise<void> {
    clearTimeout(this.saveTimer);
    if (this.saving) await this.saving;
    const p = this.payload();
    const key = this.key(p);
    if (key === this.lastSaved || (!p.title && !p.markdown)) return;
    this.saving = (async () => {
      this.saveState = "saving";
      this.refresh();
      const body = { kind: p.kind, title: p.title, markdown: p.markdown, showIds: p.showIds, showId: p.showIds[0], noteId: p.noteId ?? undefined };
      const put = (id: string) => api<{ id: string; updatedAt?: string }>("PUT", `/me/note-drafts/${id}`, { ...body, baseUpdatedAt: this.draftUpdatedAt ?? undefined });
      const post = () => api<{ id: string; updatedAt?: string }>("POST", "/me/note-drafts", body);
      let r = this.draftId ? await put(this.draftId) : await post();
      // 同じ下書きを別の端末 (アプリ・別のタブ) が先に書き換えていた。向こうを消さないよう、こちらは新しい下書きに残す。
      let forked: string | null = null;
      if (r.status === 409 && /"conflict"\s*:\s*true/.test(r.text)) {
        forked = r.text;
        this.draftId = null;
        r = await post();
      }
      if (r.ok) {
        this.lastSaved = key;
        this.saveState = "saved";
        this.draftUpdatedAt = r.body.updatedAt ?? null;
        if (forked) toast(this.wasm.note_rejection_message(409, forked), "info", 8000);
        if (!this.draftId) {
          this.draftId = r.body.id;
          const u = new URL(location.href);
          u.search = `?draft=${this.draftId}`;
          history.replaceState(null, "", u);
        }
      } else {
        this.saveState = "failed";
        if (r.status === 401) toast("ログインが切れました。ログインし直してください。", "error");
        else if (r.status === 409 || r.status === 400) toast(this.wasm.note_rejection_message(r.status, r.text), "error");
      }
      this.refresh();
    })();
    try {
      await this.saving;
    } finally {
      this.saving = null;
    }
  }

  /** 閉じる。書きかけは下書きに残してから (捨てるかどうかは聞かない。下書きは自分のブログ (/notes/me/) から消せる)。 */
  private async close(): Promise<void> {
    await this.saveNow();
    if (this.saveState === "failed" && !confirm("下書きに保存できませんでした。閉じると書いたものが消えます。閉じますか？")) return;
    this.lastSaved = this.key(this.payload());
    const back = document.referrer && new URL(document.referrer).origin === location.origin && !document.referrer.includes("/notes/write/");
    if (back && history.length > 1) history.back();
    // 下書きに残ったら、続きを探す場所 (自分のブログ) へ。
    else location.href = this.noteId ? `/notes/${this.noteId}/` : this.draftId ? "/notes/me/" : "/notes/";
  }

  // ---------------------------------------------------------------- プレビューと公開

  /** ✓ (と ⌘Enter)。書いている間はプレビューへ、プレビュー中なら公開する。 */
  private next(): void {
    if (this.uploading > 0) return; // 上がるまで待つ (帯に「画像を上げています」)
    if (this.previewing) void this.publish();
    else this.startPreview();
  }

  /** 公開の前に、読む人に見える形で見せる (書く面を読むだけにする)。書けない問題があればここで止める。 */
  private startPreview(): void {
    this.json = this.editor().serialize();
    const p = this.payload();
    const problem = this.wasm.note_publish_problem(p.title, p.markdown);
    if (problem) {
      toast(problem, "error");
      return;
    }
    this.previewing = true;
    this.editor().setReadOnly(true);
    this.paintPreview();
  }

  private endPreview(): void {
    this.previewing = false;
    this.editor().setReadOnly(false);
    this.paintPreview();
  }

  /** 頭のボタンの読み上げと見た目 (× ↔ ‹、✓ の意味)、道具の列を隠す。 */
  private paintPreview(): void {
    document.body.toggleAttribute("data-nw-preview", this.previewing);
    const close = $<HTMLButtonElement>("[data-nw-close]");
    close.setAttribute("aria-label", this.previewing ? "書き直す" : "閉じる");
    close.title = this.previewing ? "書き直す" : "閉じる";
    close.innerHTML = this.previewing
      ? '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M15 5l-7 7 7 7" /></svg>'
      : '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M6 6l12 12M18 6L6 18" /></svg>';
    this.publishBtn.setAttribute("aria-label", this.previewing ? "公開する" : "プレビュー");
    this.publishBtn.title = this.previewing ? "公開する (⌘Enter)" : "プレビュー (⌘Enter)";
    this.refresh();
  }

  private async publish(): Promise<void> {
    if (this.publishing) return;
    // 編集面は 0.3 秒まとめて知らせてくるので、最新の中身を直に読む。
    this.json = this.editor().serialize();
    const p = this.payload();
    const problem = this.wasm.note_publish_problem(p.title, p.markdown);
    if (problem) {
      toast(problem, "error");
      return;
    }

    const me = await api<{ handle: string | null }>("GET", "/auth/me");
    if (me.status === 401) return goLogin();
    if (me.ok && !me.body.handle) {
      // @ID が無いと公開できない (ブログの URL と書き手のページに出る)。下書きに残して @ID を決めに行く。
      await this.saveNow();
      const next = this.draftId ? `/notes/write/?draft=${this.draftId}` : "/notes/write/";
      location.href = `/notes/welcome/?next=${encodeURIComponent(next)}`;
      return;
    }

    this.publishing = true;
    clearTimeout(this.saveTimer);
    this.publishBtn.setAttribute("aria-busy", "true");
    this.refresh();
    if (this.saving) await this.saving;
    const body: Record<string, unknown> = { kind: p.kind, title: p.title, markdown: p.markdown, showIds: p.showIds, showId: p.showIds[0] ?? null };
    if (this.draftId) body.draftId = this.draftId;
    const r = await api<{ note: { id: string } | null }>(p.noteId ? "PUT" : "POST", p.noteId ? `/notes/${p.noteId}` : "/notes", body);
    if (r.ok && r.body.note) {
      this.lastSaved = this.key(p);
      location.href = `/notes/${r.body.note.id}/`;
      return;
    }
    this.publishing = false;
    this.publishBtn.removeAttribute("aria-busy");
    this.refresh();
    if (r.status === 401) return goLogin();
    toast(this.wasm.note_rejection_message(r.status, r.text), "error");
  }

  // ---------------------------------------------------------------- 道具

  private wireTools(): void {
    const tools = $<HTMLElement>("[data-nw-tools]");
    // 押してもフォーカスを本文から動かさない (カーソルの位置で書式を当てるため)。
    tools.addEventListener("mousedown", (e) => {
      if ((e.target as Element).closest("button")) e.preventDefault();
    });
    tools.addEventListener("click", (e) => {
      const b = (e.target as Element).closest<HTMLButtonElement>("button");
      if (!b) return;
      const ed = this.editor();
      if ("nwUndo" in b.dataset) ed.undo();
      else if ("nwRedo" in b.dataset) ed.redo();
      else if (b.dataset.nwBlock) ed.setBlock(b.dataset.nwBlock);
      // 寄せはもう一度押すと左寄せに戻す。
      else if (b.dataset.nwAlign) ed.setAlign(this.state.align === b.dataset.nwAlign ? "" : b.dataset.nwAlign);
      else if ("nwBold" in b.dataset) ed.toggleBold();
      else if ("nwRule" in b.dataset) ed.insertRule();
      else if ("nwLink" in b.dataset) {
        if (this.state.inLink) ed.removeLink();
        else ed.beginLink();
      } else if ("nwImage" in b.dataset) $<HTMLInputElement>("[data-nw-file]").click();
      else if ("nwInsert" in b.dataset) this.openInsertMenu();
    });
    $<HTMLInputElement>("[data-nw-file]").addEventListener("change", (e) => {
      const input = e.target as HTMLInputElement;
      const files = Array.from(input.files ?? []);
      input.value = "";
      for (const file of files) {
        const id = this.editor().placeImage(file);
        if (id) void this.uploadInto(id, file);
      }
    });
    // ⌘B は編集面の中で押されるので、ここでは何もしない (contenteditable の既定)。
    this.refreshTools();
  }

  private refreshTools(): void {
    for (const b of document.querySelectorAll<HTMLButtonElement>("[data-nw-block]")) {
      b.setAttribute("aria-pressed", String(this.state.focused === "body" && this.state.block === b.dataset.nwBlock));
    }
    for (const b of document.querySelectorAll<HTMLButtonElement>("[data-nw-align]")) {
      b.setAttribute("aria-pressed", String(this.state.focused === "body" && this.state.align === b.dataset.nwAlign));
      b.disabled = this.state.focused === "body" && !["p", "h1", "h"].includes(this.state.block);
    }
    $<HTMLButtonElement>("[data-nw-bold]").setAttribute("aria-pressed", String(this.state.bold));
    $<HTMLButtonElement>("[data-nw-undo]").disabled = !this.state.canUndo;
    $<HTMLButtonElement>("[data-nw-redo]").disabled = !this.state.canRedo;
    const link = $<HTMLButtonElement>("[data-nw-link]");
    link.setAttribute("aria-pressed", String(this.state.inLink));
    link.setAttribute("aria-label", this.state.inLink ? "リンクを外す" : "リンク");
    link.title = this.state.inLink ? "リンクを外す" : "リンク (アプリの中のページ)";
  }

  private insertEmbed(json: string): void {
    this.editor().insertEmbed(json);
  }

  // ---------------------------------------------------------------- 画像

  private imageTexts(): { uploading: string; failedTitle: string } {
    return JSON.parse(this.wasm.note_image_texts_json()) as { uploading: string; failedTitle: string };
  }

  /**
   * 書く面に置いた仮の枠 `id` の画像を縮めて上げ、上がったら枠の所に差し込む。
   * 断られたら枠を外して理由を出す (ログインが切れていても書きかけを捨てないよう、ページは移らない)。
   */
  private async uploadInto(id: string, file: Blob): Promise<void> {
    this.uploading++;
    this.refresh();
    try {
      const texts = this.imageTexts();
      let blob: Blob;
      try {
        blob = await shrink(file, this.wasm);
      } catch {
        this.editor().cancelImage(id);
        toast(`${texts.failedTitle}。この画像は読めません。`, "error");
        return;
      }
      const r = await sendImage(blob);
      if (r.status === 201 || r.status === 200) {
        const url = (JSON.parse(r.text) as { url: string }).url;
        this.editor().fillImage(id, this.wasm.note_embed_block_json("web", url, url));
        return;
      }
      this.editor().cancelImage(id);
      toast(this.wasm.note_image_rejection_message(r.status, r.text), "error");
    } finally {
      this.uploading--;
      this.refresh();
    }
  }

  // ---------------------------------------------------------------- 小窓

  private openDialog(build: (d: HTMLDialogElement) => void): void {
    if (this.dialog.open) this.dialog.close();
    this.dialog.replaceChildren();
    build(this.dialog);
    this.dialog.showModal();
  }

  private closeDialog(): void {
    if (this.dialog.open) this.dialog.close();
  }

  private head(title: string): HTMLElement {
    const head = el("div", "nw-dlg__head");
    const h = el("h2", "nw-dlg__title");
    h.textContent = title;
    const x = el("button", "nw-icon") as HTMLButtonElement;
    x.type = "button";
    x.setAttribute("aria-label", "閉じる");
    x.innerHTML = '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M6 6l12 12M18 6L6 18"/></svg>';
    x.addEventListener("click", () => this.closeDialog());
    head.append(h, x);
    return head;
  }

  private openInsertMenu(): void {
    const items: [string, string, () => void][] = [
      ["曲", ICONS.song, () => this.openSearch("song")],
      ["アイドル", ICONS.idol, () => this.openSearch("idol")],
      ["ライブ", ICONS.event, () => this.openSearch("event")],
      ["セトリの曲", ICONS.setlist, () => void this.openSetlistShows()],
      ...(document.body.dataset.lyrics === "on" ? [["歌詞の引用", ICONS.quote, () => this.openSearch("lyrics")] as [string, string, () => void]] : []),
      ["画像", ICONS.image, () => { this.closeDialog(); $<HTMLInputElement>("[data-nw-file]").click(); }],
      ["ページ・画像の URL", ICONS.link, () => this.openUrl()],
    ];
    this.openDialog((d) => {
      d.setAttribute("aria-label", "差し込む");
      const ul = el("ul", "nw-rows nw-dlg__body");
      for (const [label, icon, run] of items) {
        const li = el("li");
        const b = el("button", "nw-row") as HTMLButtonElement;
        b.type = "button";
        b.innerHTML = icon;
        const span = el("span", "nw-row__name");
        span.textContent = label;
        b.append(span);
        b.addEventListener("click", run);
        li.append(b);
        ul.append(li);
      }
      d.append(this.head("差し込む"), ul);
    });
  }

  /** 曲・アイドル・ライブを探す。差し込み・リンク・歌詞の引用で同じ小窓を使う。 */
  private openSearch(purpose: "song" | "idol" | "event" | "lyrics" | "link", text = ""): void {
    const kinds: Pick["kind"][] = purpose === "link" ? ["song", "idol", "event"] : purpose === "lyrics" ? ["song"] : [purpose];
    const title = { song: "曲を差し込む", idol: "アイドルを差し込む", event: "ライブを差し込む", lyrics: "歌詞を引用する曲", link: "リンクを張る" }[purpose];
    this.openDialog((d) => {
      d.setAttribute("aria-label", title);
      const field = el("label", "nw-dlg__field");
      field.innerHTML = '<svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="11" cy="11" r="6"/><path d="M20 20l-4.5-4.5"/></svg>';
      const input = el("input") as HTMLInputElement;
      input.type = "search";
      input.placeholder = purpose === "link" ? "曲・アイドル・ライブの名前" : "名前で探す";
      input.setAttribute("aria-label", "探す");
      input.value = purpose === "link" ? text : "";
      field.append(input);
      const list = el("ul", "nw-rows nw-dlg__body");
      list.setAttribute("aria-live", "polite");
      const parts: HTMLElement[] = [this.head(title)];
      if (purpose === "link") {
        const lead = el("p", "nw-dlg__lead");
        lead.textContent = text ? `「${text}」をアプリの中のページへのリンクにします。` : "選んだページへのリンクを、名前の文字で入れます。";
        parts.push(lead);
      }
      d.append(...parts, field, list);
      let seq = 0;
      const run = async () => {
        const mine = ++seq;
        const hits = await search(input.value, kinds);
        if (mine !== seq) return;
        list.replaceChildren();
        if (!input.value.trim()) return;
        if (!hits.length) {
          const p = el("p", "nw-empty");
          p.textContent = "見つかりませんでした";
          list.append(p);
          return;
        }
        for (const h of hits) {
          const li = el("li");
          const b = el("button", "nw-row") as HTMLButtonElement;
          b.type = "button";
          b.innerHTML = ICONS[h.kind];
          const t = el("span", "nw-row__text");
          const n = el("span", "nw-row__name");
          n.textContent = h.name;
          t.append(n);
          if (h.sub) {
            const s = el("span", "nw-row__sub");
            s.textContent = h.sub;
            t.append(s);
          }
          b.append(t);
          b.addEventListener("click", () => this.picked(purpose, h, text));
          li.append(b);
          list.append(li);
        }
      };
      let timer: number | undefined;
      input.addEventListener("input", () => {
        clearTimeout(timer);
        timer = window.setTimeout(() => void run(), 120);
      });
      input.addEventListener("keydown", (e) => {
        if (e.key === "Enter" && !e.isComposing) {
          e.preventDefault();
          list.querySelector<HTMLButtonElement>("button")?.click();
        }
      });
      if (input.value) void run();
      queueMicrotask(() => input.focus());
    });
  }

  private picked(purpose: string, h: Pick, text: string): void {
    if (purpose === "lyrics") return void this.openLyrics(h);
    this.closeDialog();
    if (purpose === "link") this.editor().insertLink(h.kind, h.id, text || h.name);
    else if (h.kind === "song") void this.insertSong(h);
    else this.insertEmbed(this.wasm.note_embed_block_json(h.kind, h.id, h.name));
  }

  /** 曲を曲のカードで差し込む。中身が引けなければ札で。 */
  private async insertSong(h: Pick): Promise<void> {
    const card = (await loadSongCards([h.id]))[0];
    this.insertEmbed(card ? this.wasm.note_song_block_json(JSON.stringify(card)) : this.wasm.note_embed_block_json(h.kind, h.id, h.name));
  }

  /** 歌詞の行を選ぶ (続いた行を 8 行まで)。本文には曲と行の番号だけが入る。 */
  private async openLyrics(song: Pick): Promise<void> {
    const max = this.wasm.note_lyric_max_lines();
    let range: number[] = [];
    let lines: string[] = [];
    this.openDialog((d) => {
      d.setAttribute("aria-label", "歌詞を引用する");
      const lead = el("p", "nw-dlg__lead");
      lead.textContent = `${song.name}。引用する行を押して選んでください (続いた ${max} 行まで)。`;
      const body = el("div", "nw-dlg__body");
      body.setAttribute("data-nw-lyrics", "");
      const wait = el("p", "nw-empty");
      wait.textContent = "歌詞を読み込んでいます";
      body.append(wait);
      const foot = el("div", "nw-dlg__foot");
      const note = el("span", "nw-dlg__note");
      const ok = el("button", "nw-btn nw-btn--ink") as HTMLButtonElement;
      ok.type = "button";
      ok.textContent = "引用する";
      ok.disabled = true;
      foot.append(note, ok);
      d.append(this.head("歌詞の引用"), lead, body, foot);
      // 歌詞は選ぶ画面の中でも写せないようにする (曲ページと同じ)。
      for (const type of ["copy", "cut", "dragstart"]) body.addEventListener(type, (e) => e.preventDefault());

      const paint = () => {
        for (const b of body.querySelectorAll<HTMLButtonElement>("[data-line]")) {
          const n = Number(b.dataset.line);
          b.setAttribute("aria-pressed", String(range.length === 2 && n >= range[0]! && n <= range[1]!));
        }
        ok.disabled = range.length !== 2;
        note.textContent = range.length === 2 ? (range[0] === range[1] ? `${range[0]} 行目` : `${range[0]}〜${range[1]} 行目`) : "";
      };
      ok.addEventListener("click", () => {
        if (range.length !== 2) return;
        const [from, to] = range as [number, number];
        this.closeDialog();
        this.insertEmbed(this.wasm.note_lyrics_block_json(song.id, from, to, song.name, JSON.stringify(lines.slice(from - 1, to))));
      });

      void (async () => {
        const r = await api<{ lines?: unknown[] }>("GET", `/songs/${encodeURIComponent(song.id)}/lyrics`);
        if (!r.ok || !r.body.lines?.length) {
          wait.textContent = r.status === 404 || r.ok ? "この曲の歌詞はまだありません" : "歌詞を読み込めませんでした";
          return;
        }
        lines = JSON.parse(this.wasm.note_lyric_quote_lines(JSON.stringify(r.body.lines))) as string[];
        if (!lines.length) {
          wait.textContent = "この曲の歌詞はまだありません";
          return;
        }
        body.replaceChildren(
          ...lines.map((text, i) => {
            const b = el("button", "nw-lyric") as HTMLButtonElement;
            b.type = "button";
            b.dataset.line = String(i + 1);
            const no = el("span", "nw-lyric__no");
            no.textContent = String(i + 1);
            const t = el("span");
            t.textContent = text;
            b.append(no, t);
            b.addEventListener("click", () => {
              range = Array.from(this.wasm.note_lyric_select(range[0] ?? 0, range[1] ?? 0, i + 1));
              paint();
            });
            return b;
          })
        );
        paint();
      })();
    });
  }

  /**
   * 参戦レポの公演を選ぶ。ライブを探し、そのライブの公演に印を付けて決める (DAY1・DAY2 をまとめて 1 本に)。
   * 公演が 1 つだけのライブは押したらすぐ決まる。もう選んでいれば、そのライブの公演から始める。
   */
  private async openShows(): Promise<void> {
    // 参加した公演を先頭に出すため、アプリで付けた参加も読んでおく (新しければ通信しない)。
    const [all] = await Promise.all([this.loadReportableShows(), syncMarks().catch(() => "failed")]);
    if (!all) {
      toast("公演の一覧を読み込めませんでした。もう一度試してください。", "error");
      return;
    }
    const current = Object.values(all).find((ev) => ev.shows.some((s) => this.showIds.includes(s.id)));
    if (current) this.openEventShows(current, all);
    else this.openShowSearch(all);
  }

  /**
   * 選べる公演だけの表 (開催済みで、歌った行のあるセトリがある公演。規則は imas-core の
   * `note_show_reportable`)。開催前やセトリ未登録の公演はレポに付けても読む側に何も出ない。
   * 公演が 1 つも残らないライブは表から外す (検索にも出さない)。
   */
  private async loadReportableShows(): Promise<Record<string, EventShows> | null> {
    const all = await loadEventShows().catch(() => null);
    if (!all) return null;
    const today = new Date().toLocaleDateString("sv-SE", { timeZone: "Asia/Tokyo" });
    const out: Record<string, EventShows> = {};
    for (const [key, ev] of Object.entries(all)) {
      const shows = ev.shows.filter((s) => this.wasm.note_show_reportable(s.date, today, s.sung ?? 0));
      if (shows.length) out[key] = { ...ev, shows };
    }
    return out;
  }

  /**
   * 参加を付けた公演のあるライブ (選べる公演があるものだけ、新しい順)。参加はアプリと同じ記録 (アカウントで同期)。
   * 探す欄が空のときに先頭に並べ、押すとそのライブの参加した公演に印を付けた状態で開く。
   */
  private attendedEvents(all: Record<string, EventShows>): { ev: EventShows; attended: string[]; date: string }[] {
    const on = (id: string) => isMarkOn(getMark("show", id, "attended"));
    return Object.values(all)
      .map((ev) => {
        const attended = ev.shows.filter((s) => on(s.id));
        return { ev, attended: attended.map((s) => s.id), date: attended.map((s) => s.date).sort().at(-1) ?? "" };
      })
      .filter((x) => x.attended.length > 0)
      .sort((a, b) => b.date.localeCompare(a.date));
  }

  private openShowSearch(all: Record<string, EventShows>): void {
    const title = "どの公演のレポ？";
    this.openDialog((d) => {
      d.setAttribute("aria-label", title);
      const field = el("label", "nw-dlg__field");
      field.innerHTML = '<svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="11" cy="11" r="6"/><path d="M20 20l-4.5-4.5"/></svg>';
      const input = el("input") as HTMLInputElement;
      input.type = "search";
      input.placeholder = "ライブの名前で探す";
      input.setAttribute("aria-label", "ライブを探す");
      field.append(input);
      const list = el("ul", "nw-rows nw-dlg__body");
      list.setAttribute("aria-live", "polite");
      const foot = el("div", "nw-dlg__foot");
      const none = el("button", "nw-btn") as HTMLButtonElement;
      none.type = "button";
      none.textContent = "公演を選ばずに書く";
      none.addEventListener("click", () => this.pickShows([], all));
      foot.append(none);
      d.append(this.head(title), field, list, foot);
      let seq = 0;
      const run = async () => {
        const mine = ++seq;
        const hits = input.value.trim() ? (await search(input.value, ["event"])).filter((h) => all[h.id]) : [];
        if (mine !== seq) return;
        list.replaceChildren();
        if (!input.value.trim()) {
          paintAttended();
          return;
        }
        if (!hits.length) {
          const p = el("p", "nw-empty");
          p.textContent = "見つかりませんでした";
          list.append(p);
          return;
        }
        for (const h of hits) {
          const ev = all[h.id]!;
          const li = el("li");
          const b = el("button", "nw-row") as HTMLButtonElement;
          b.type = "button";
          b.innerHTML = ICONS.event;
          const t = el("span", "nw-row__text");
          const n = el("span", "nw-row__name");
          n.textContent = h.name;
          const s = el("span", "nw-row__sub");
          s.textContent = [h.sub, `${ev.shows.length} 公演`].filter(Boolean).join(" · ");
          t.append(n, s);
          b.append(t);
          b.addEventListener("click", () => {
            if (ev.shows.length === 1) this.pickShows([ev.shows[0]!.id], all);
            else this.openEventShows(ev, all);
          });
          li.append(b);
          list.append(li);
        }
      };
      // 探す欄が空のあいだは、参加した公演のあるライブを並べる (アプリの「参加した公演から選ぶ」と同じ入口)。
      const paintAttended = () => {
        const mine = this.attendedEvents(all);
        if (!mine.length) return;
        const head = el("p", "nw-dlg__lead");
        head.textContent = "参加した公演";
        list.append(head);
        for (const { ev, attended } of mine) {
          const li = el("li");
          const b = el("button", "nw-row") as HTMLButtonElement;
          b.type = "button";
          b.innerHTML = ICONS.event;
          const t = el("span", "nw-row__text");
          const n = el("span", "nw-row__name");
          n.textContent = ev.name;
          const sub = el("span", "nw-row__sub");
          sub.textContent = ev.shows
            .filter((x) => attended.includes(x.id))
            .map((x) => (ev.shows.length > 1 ? x.short : x.date))
            .join("・");
          t.append(n, sub);
          b.append(t);
          b.addEventListener("click", () => {
            if (ev.shows.length === 1) this.pickShows([ev.shows[0]!.id], all);
            else this.openEventShows(ev, all, attended);
          });
          li.append(b);
          list.append(li);
        }
      };
      paintAttended();
      let timer: number | undefined;
      input.addEventListener("input", () => {
        clearTimeout(timer);
        timer = window.setTimeout(() => void run(), 120);
      });
      input.addEventListener("keydown", (e) => {
        if (e.key === "Enter" && !e.isComposing) {
          e.preventDefault();
          list.querySelector<HTMLButtonElement>("button")?.click();
        }
      });
      queueMicrotask(() => input.focus());
    });
  }

  /** 1 つのライブの公演に印を付ける (はじめは今付けている公演に印)。 */
  private openEventShows(ev: EventShows, all: Record<string, EventShows>, initial?: string[]): void {
    const max = this.wasm.note_max_shows();
    const picked = new Set(ev.shows.filter((s) => (initial ?? this.showIds).includes(s.id)).map((s) => s.id));
    this.openDialog((d) => {
      d.setAttribute("aria-label", "どの公演のレポ？");
      const lead = el("p", "nw-dlg__lead");
      lead.textContent = `${ev.name}。行った公演を選んでください (いくつでも)。`;
      const list = el("ul", "nw-rows nw-dlg__body");
      const foot = el("div", "nw-dlg__foot");
      const other = el("button", "nw-btn") as HTMLButtonElement;
      other.type = "button";
      other.textContent = "ほかのライブ";
      other.addEventListener("click", () => this.openShowSearch(all));
      const note = el("span", "nw-dlg__note");
      const ok = el("button", "nw-btn nw-btn--ink") as HTMLButtonElement;
      ok.type = "button";
      ok.textContent = "決める";
      ok.addEventListener("click", () => this.pickShows(ev.shows.filter((s) => picked.has(s.id)).map((s) => s.id), all));
      foot.append(other, note, ok);
      const paint = () => {
        for (const b of list.querySelectorAll<HTMLButtonElement>("[data-show]")) b.setAttribute("aria-pressed", String(picked.has(b.dataset.show!)));
        ok.disabled = picked.size === 0;
        note.textContent = picked.size ? `${picked.size} 公演` : "";
      };
      for (const s of ev.shows) {
        const li = el("li");
        const b = el("button", "nw-row nw-row--check") as HTMLButtonElement;
        b.type = "button";
        b.dataset.show = s.id;
        const t = el("span", "nw-row__text");
        const n = el("span", "nw-row__name");
        n.textContent = s.short;
        const sub = el("span", "nw-row__sub");
        sub.textContent = s.date;
        t.append(n, sub);
        b.append(t);
        b.insertAdjacentHTML("beforeend", ICONS.check.replace("<svg ", '<svg class="nw-row__check" '));
        b.addEventListener("click", () => {
          if (picked.has(s.id)) picked.delete(s.id);
          else if (picked.size < max) picked.add(s.id);
          paint();
        });
        li.append(b);
        list.append(li);
      }
      d.append(this.head(ev.name), lead, list, foot);
      paint();
    });
  }

  private pickShows(ids: string[], all: Record<string, EventShows>): void {
    this.closeDialog();
    this.setShows(ids, all);
    this.changed();
  }

  // ---------------------------------------------------------------- セトリの曲を 1 曲ずつ

  /**
   * セトリの曲を差し込む: 公演を 1 つ選び、曲に印を付けて 1 曲 1 つの差し込みにする
   * (間に感想を挟める。何も書かなければ読む側でつながった 1 つのセトリに見える)。
   * 参戦レポで公演を付けていれば、その公演から選ぶ。
   */
  private async openSetlistShows(): Promise<void> {
    const all = await this.loadReportableShows();
    if (!all) {
      toast("公演の一覧を読み込めませんでした。もう一度試してください。", "error");
      return;
    }
    const current = Object.values(all).find((ev) => ev.shows.some((s) => this.showIds.includes(s.id)));
    if (current) this.openSetlistEvent(current, all);
    else this.openSetlistSearch(all);
  }

  private openSetlistSearch(all: Record<string, EventShows>): void {
    const title = "どの公演の曲？";
    this.openDialog((d) => {
      d.setAttribute("aria-label", title);
      const field = el("label", "nw-dlg__field");
      field.innerHTML = '<svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="11" cy="11" r="6"/><path d="M20 20l-4.5-4.5"/></svg>';
      const input = el("input") as HTMLInputElement;
      input.type = "search";
      input.placeholder = "ライブの名前で探す";
      input.setAttribute("aria-label", "ライブを探す");
      field.append(input);
      const list = el("ul", "nw-rows nw-dlg__body");
      list.setAttribute("aria-live", "polite");
      d.append(this.head(title), field, list);
      let seq = 0;
      const run = async () => {
        const mine = ++seq;
        const hits = (await search(input.value, ["event"])).filter((h) => all[h.id]);
        if (mine !== seq) return;
        list.replaceChildren();
        if (!input.value.trim()) return;
        if (!hits.length) {
          const p = el("p", "nw-empty");
          p.textContent = "見つかりませんでした";
          list.append(p);
          return;
        }
        for (const h of hits) {
          const ev = all[h.id]!;
          list.append(this.row(ICONS.event, h.name, [h.sub, `${ev.shows.length} 公演`].filter(Boolean).join(" · "), () => {
            if (ev.shows.length === 1) void this.openSetlistSongs(ev.shows[0]!.id);
            else this.openSetlistEvent(ev, all);
          }));
        }
      };
      let timer: number | undefined;
      input.addEventListener("input", () => {
        clearTimeout(timer);
        timer = window.setTimeout(() => void run(), 120);
      });
      queueMicrotask(() => input.focus());
    });
  }

  /** ライブの公演から 1 つ選ぶ。 */
  private openSetlistEvent(ev: EventShows, all: Record<string, EventShows>): void {
    this.openDialog((d) => {
      d.setAttribute("aria-label", "どの公演の曲？");
      const list = el("ul", "nw-rows nw-dlg__body");
      for (const s of ev.shows) list.append(this.row(ICONS.event, s.short, s.date, () => void this.openSetlistSongs(s.id)));
      const foot = el("div", "nw-dlg__foot");
      const other = el("button", "nw-btn") as HTMLButtonElement;
      other.type = "button";
      other.textContent = "ほかのライブ";
      other.addEventListener("click", () => this.openSetlistSearch(all));
      foot.append(other);
      d.append(this.head(ev.name), list, foot);
    });
  }

  /** 公演のセトリから曲に印を付けて入れる。並べ方・入れる JSON はコア (wasm)。 */
  private async openSetlistSongs(showId: string): Promise<void> {
    const r = await loadSetlistSongs(showId);
    if (r === "login") return goLogin();
    if (!r) {
      toast("セトリを読み込めませんでした。もう一度試してください。", "error");
      return;
    }
    if (!r.songs.length) {
      toast("この公演はセトリがまだありません。", "error");
      return;
    }
    const songsJson = JSON.stringify(r.songs);
    const sections = JSON.parse(this.wasm.note_setlist_pick_sections_json(songsJson)) as { title: string; songs: SetlistSong[] }[];
    const picked = new Set<number>();
    this.openDialog((d) => {
      d.setAttribute("aria-label", "差し込む曲");
      const lead = el("p", "nw-dlg__lead");
      lead.textContent = `${r.name}。選んだ曲は 1 曲ずつのカードで入り、間に感想を書けます。`;
      const body = el("div", "nw-dlg__body");
      const foot = el("div", "nw-dlg__foot");
      const back = el("button", "nw-btn") as HTMLButtonElement;
      back.type = "button";
      back.textContent = "ほかの公演";
      back.addEventListener("click", () => void this.openSetlistShows());
      const note = el("span", "nw-dlg__note");
      const ok = el("button", "nw-btn nw-btn--ink") as HTMLButtonElement;
      ok.type = "button";
      ok.textContent = "入れる";
      ok.addEventListener("click", () => {
        const json = this.wasm.note_setlist_song_blocks_json(songsJson, Uint32Array.from(picked), r.name);
        this.closeDialog();
        this.editor().insertEmbeds(json);
      });
      foot.append(back, note, ok);
      const paint = () => {
        for (const b of body.querySelectorAll<HTMLButtonElement>("[data-pos]")) b.setAttribute("aria-pressed", String(picked.has(Number(b.dataset.pos))));
        for (const b of body.querySelectorAll<HTMLButtonElement>("[data-sec]")) {
          const sec = sections[Number(b.dataset.sec)]!;
          b.textContent = sec.songs.every((s) => picked.has(s.position)) ? "外す" : "まとめて選ぶ";
        }
        ok.disabled = picked.size === 0;
        note.textContent = picked.size ? `${picked.size} 曲` : "";
      };
      sections.forEach((sec, i) => {
        if (sec.title) {
          const head = el("div", "nw-sec");
          const t = el("span", "nw-sec__title");
          t.textContent = sec.title;
          const all = el("button", "nw-sec__all") as HTMLButtonElement;
          all.type = "button";
          all.dataset.sec = String(i);
          all.addEventListener("click", () => {
            const every = sec.songs.every((s) => picked.has(s.position));
            for (const s of sec.songs) every ? picked.delete(s.position) : picked.add(s.position);
            paint();
          });
          head.append(t, all);
          body.append(head);
        }
        const list = el("ul", "nw-rows");
        for (const s of sec.songs) {
          const li = el("li");
          const b = el("button", "nw-row nw-row--check") as HTMLButtonElement;
          b.type = "button";
          b.dataset.pos = String(s.position);
          const no = el("span", "nw-row__no");
          no.textContent = `M${s.position}`;
          const t = el("span", "nw-row__text");
          const n = el("span", "nw-row__name");
          n.textContent = s.title;
          t.append(n);
          if (s.sub) {
            const sub = el("span", "nw-row__sub");
            sub.textContent = s.sub;
            t.append(sub);
          }
          b.append(no, t);
          b.insertAdjacentHTML("beforeend", ICONS.check.replace("<svg ", '<svg class="nw-row__check" '));
          b.addEventListener("click", () => {
            if (picked.has(s.position)) picked.delete(s.position);
            else picked.add(s.position);
            paint();
          });
          li.append(b);
          list.append(li);
        }
        body.append(list);
      });
      d.append(this.head("差し込む曲"), lead, body, foot);
      paint();
    });
  }

  /** 記号・題・添え書きの 1 行 (押すと選ぶ)。 */
  private row(icon: string, name: string, sub: string, onClick: () => void): HTMLLIElement {
    const li = el("li") as HTMLLIElement;
    const b = el("button", "nw-row") as HTMLButtonElement;
    b.type = "button";
    b.innerHTML = icon;
    const t = el("span", "nw-row__text");
    const n = el("span", "nw-row__name");
    n.textContent = name;
    const s = el("span", "nw-row__sub");
    s.textContent = sub;
    t.append(n, s);
    b.append(t);
    b.addEventListener("click", onClick);
    li.append(b);
    return li;
  }

  private openUrl(): void {
    const texts = JSON.parse(this.wasm.note_image_texts_json()) as { webPromptHint: string };
    this.openDialog((d) => {
      d.setAttribute("aria-label", "ページ・画像の URL");
      const lead = el("p", "nw-dlg__lead");
      lead.textContent = texts.webPromptHint;
      const problem = el("p", "nw-dlg__problem");
      problem.hidden = true;
      const field = el("label", "nw-dlg__field");
      const input = el("input") as HTMLInputElement;
      input.type = "url";
      input.placeholder = "https://";
      input.setAttribute("aria-label", "URL");
      field.append(input);
      const foot = el("div", "nw-dlg__foot");
      const ok = el("button", "nw-btn nw-btn--ink") as HTMLButtonElement;
      ok.type = "button";
      ok.textContent = "差し込む";
      foot.append(ok);
      const go = () => {
        const r = JSON.parse(this.wasm.note_web_url(input.value)) as { url?: string; problem?: string };
        if (!r.url) {
          problem.textContent = r.problem ?? "";
          problem.hidden = false;
          input.focus();
          return;
        }
        this.closeDialog();
        this.insertEmbed(this.wasm.note_embed_block_json("web", r.url, r.url));
      };
      ok.addEventListener("click", go);
      input.addEventListener("keydown", (e) => {
        if (e.key === "Enter" && !e.isComposing) {
          e.preventDefault();
          go();
        }
      });
      d.append(this.head("ページ・画像の URL"), lead, field, problem, foot);
      queueMicrotask(() => input.focus());
    });
  }
}

// ---------------------------------------------------------------- 編集面の口

type EditorApi = {
  load(json: string): void;
  setTitle(t: string): void;
  setMeta(t: string): void;
  setBlock(kind: string): void;
  setAlign(align: string): void;
  insertEmbeds(blocks: string): void;
  setReadOnly(on: boolean): void;
  toggleBold(): void;
  undo(): void;
  redo(): void;
  insertRule(): void;
  insertEmbed(block: string): void;
  /** 画像を上げている間の仮の枠を置く (読むだけのときは null)。 */
  placeImage(file?: Blob | null): string | null;
  fillImage(id: string, block: string): boolean;
  cancelImage(id: string): void;
  beginLink(): void;
  insertLink(kind: string, id: string, text: string): void;
  removeLink(): void;
  theme(t: Record<string, string>): void;
  focusTitle(): void;
  focusBody(): void;
  serialize(): string;
};

// ---------------------------------------------------------------- 中継

type Result<T> = { ok: true; status: number; body: T; text: string } | { ok: false; status: number; body: null; text: string };

async function api<T>(method: string, path: string, body?: unknown): Promise<Result<T>> {
  try {
    const res = await fetch(`${API}${path}`, {
      method,
      credentials: "same-origin",
      headers: body === undefined ? {} : { "Content-Type": "application/json" },
      body: body === undefined ? undefined : JSON.stringify(body),
    });
    const text = await res.text();
    if (!res.ok) return { ok: false, status: res.status, body: null, text };
    return { ok: true, status: res.status, body: JSON.parse(text) as T, text };
  } catch {
    return { ok: false, status: 0, body: null, text: "" };
  }
}

/** 画像を送る (縮めた JPEG をそのまま本体に)。 */
async function sendImage(body: Blob): Promise<{ status: number; text: string }> {
  try {
    const res = await fetch(`${API}/notes/images`, { method: "POST", credentials: "same-origin", headers: { "Content-Type": "image/jpeg" }, body });
    return { status: res.status, text: await res.text() };
  } catch {
    return { status: 0, text: "" };
  }
}

function goLogin(): void {
  location.href = `/notes/login/?next=${encodeURIComponent(location.pathname + location.search)}`;
}

// ---------------------------------------------------------------- 画像を縮める

/** 長辺を決まった大きさまで縮めて JPEG にする (写真の付帯情報もここで落ちる)。大きさと品質は core の値。 */
async function shrink(file: Blob, wasm: Wasm): Promise<Blob> {
  const max = wasm.note_image_max_edge();
  const quality = wasm.note_image_jpeg_quality();
  const bitmap = await createImageBitmap(file);
  const scale = Math.min(1, max / Math.max(bitmap.width, bitmap.height));
  const w = Math.max(1, Math.round(bitmap.width * scale));
  const h = Math.max(1, Math.round(bitmap.height * scale));
  const canvas = document.createElement("canvas");
  canvas.width = w;
  canvas.height = h;
  const ctx = canvas.getContext("2d")!;
  ctx.fillStyle = "#fff";
  ctx.fillRect(0, 0, w, h);
  ctx.drawImage(bitmap, 0, 0, w, h);
  bitmap.close();
  return new Promise((resolve, reject) => canvas.toBlob((b) => (b ? resolve(b) : reject(new Error("toBlob"))), "image/jpeg", quality));
}

// ---------------------------------------------------------------- 探す (サイトの検索と同じ索引)

let shards: Promise<Map<string, Shard>> | null = null;
let fold: Promise<Fold> | null = null;

function loadShards(): Promise<Map<string, Shard>> {
  shards ??= (async () => {
    const m = (await (await fetch("/search/manifest.json")).json()) as { shards: { kind: string; url: string; label: string }[] };
    const out = new Map<string, Shard>();
    await Promise.all(
      m.shards
        .filter((s) => ["song", "idol", "event"].includes(s.kind))
        .map(async (s) => {
          const body = (await (await fetch(s.url)).json()) as { sep: string; rows: Row[] };
          out.set(s.kind, { kind: s.kind, label: s.label, sep: body.sep, rows: body.rows });
        })
    );
    return out;
  })();
  return shards;
}

async function search(text: string, kinds: Pick["kind"][]): Promise<Pick[]> {
  if (!text.trim()) return [];
  const [all, f] = await Promise.all([loadShards(), (fold ??= loadFold())]);
  const needle = f(text);
  if (!needle) return [];
  const out: Pick[] = [];
  for (const kind of kinds) {
    const shard = all.get(kind);
    if (!shard || needle.includes(shard.sep)) continue;
    let n = 0;
    for (const row of shard.rows) {
      if (!row.f.includes(needle)) continue;
      out.push({ kind, id: row.k, name: row.n, sub: kinds.length > 1 ? [shard.label, row.s].filter(Boolean).join(" · ") : row.s });
      if (++n >= 40) break;
    }
  }
  return out;
}

/** 下書きの差し込みの名前 (曲名など) を索引から引く。引けなければ id のまま。 */
async function embedNames(refs: { kind: string; id: string }[]): Promise<{ kind: string; id: string; name: string }[]> {
  if (!refs.length) return [];
  const all = await loadShards().catch(() => new Map<string, Shard>());
  return refs.map((r) => {
    const shard = all.get(r.kind === "lyrics" ? "song" : r.kind);
    const row = shard?.rows.find((x) => x.k === r.id);
    return { kind: r.kind, id: r.id, name: row?.n ?? r.id };
  });
}

// ---------------------------------------------------------------- 公演の表

let eventShows: Promise<Record<string, EventShows>> | null = null;

function loadEventShows(): Promise<Record<string, EventShows>> {
  eventShows ??= fetch("/notes-shows.json").then((r) => {
    if (!r.ok) throw new Error(String(r.status));
    return r.json() as Promise<Record<string, EventShows>>;
  });
  eventShows.catch(() => (eventShows = null));
  return eventShows;
}

// ---------------------------------------------------------------- 公演のセトリ (曲を 1 曲ずつ差し込む)

/** セトリの 1 行 (コアの NoteSetlistSong と同じ形。曲順は歌った行だけを 1 から数えた番号)。 */
type SetlistSong = {
  showId: string;
  position: number;
  section: string;
  title: string;
  sub: string;
  artworkUrl?: string | null;
  appleMusicId?: string | null;
};

/** 曲の差し込みを曲のカードで見せる中身 (コアの NoteSong と同じ形)。 */
type SongCard = { songId: string; title: string; sub: string; artworkUrl?: string | null; appleMusicId?: string | null };

const songCardCache = new Map<string, SongCard>();

/** 曲のカードの中身 (API の曲の札から)。引けない曲は飛ばす。 */
async function loadSongCards(ids: string[]): Promise<SongCard[]> {
  const missing = [...new Set(ids)].filter((id) => !songCardCache.has(id));
  if (missing.length) {
    const r = await api<{ songs: SongCard[] }>("GET", `/notes/song-cards?ids=${missing.map(encodeURIComponent).join(",")}`);
    if (r.ok) for (const c of r.body.songs) songCardCache.set(c.songId, c);
  }
  return ids.flatMap((id) => songCardCache.get(id) ?? []);
}

const setlistCache = new Map<string, Promise<{ name: string; songs: SetlistSong[] } | "login" | null>>();

/** 公演のセトリ (API の公演の札から)。ログインが切れていれば "login"、読めなければ null。 */
function loadSetlistSongs(showId: string): Promise<{ name: string; songs: SetlistSong[] } | "login" | null> {
  let p = setlistCache.get(showId);
  if (!p) {
    p = api<{ name: string; songs: SetlistSong[] }>("GET", `/notes/setlist-songs/${encodeURIComponent(showId)}`).then((r) =>
      r.ok ? r.body : r.status === 401 ? "login" : null
    );
    setlistCache.set(showId, p);
    p.then((v) => {
      if (v === null || v === "login") setlistCache.delete(showId);
    });
  }
  return p;
}

// ---------------------------------------------------------------- 小物

let wasmMod: Promise<Wasm> | null = null;
function loadWasm(): Promise<Wasm> {
  wasmMod ??= (async () => {
    const mod = await import("./query/imas_query_wasm");
    await mod.default();
    return mod;
  })();
  return wasmMod;
}

function el(tag: string, cls?: string): HTMLElement {
  const e = document.createElement(tag);
  if (cls) e.className = cls;
  return e;
}

let toastTimer: number | undefined;
function toast(text: string, tone: "info" | "error" = "info", ms = 4000): HTMLElement {
  const t = $<HTMLElement>("[data-nw-toast]");
  t.textContent = text;
  t.dataset.tone = tone;
  t.hidden = false;
  clearTimeout(toastTimer);
  if (ms > 0) toastTimer = window.setTimeout(() => (t.hidden = true), ms);
  return t;
}

const svg = (d: string) => `<svg viewBox="0 0 24 24" aria-hidden="true">${d}</svg>`;
const ICONS = {
  song: svg('<path d="M9 18V6l10-2v12"/><circle cx="6.5" cy="18" r="2.5"/><circle cx="16.5" cy="16" r="2.5"/>'),
  idol: svg('<circle cx="12" cy="8" r="3.5"/><path d="M5 20c1-4 4-6 7-6s6 2 7 6"/>'),
  event: svg('<path d="M4 8h16v10H4zM4 8l2-3h12l2 3M9 12h6"/>'),
  quote: svg('<path d="M5 5v14M10 8h9M10 12h9M10 16h6"/>'),
  image: svg('<rect x="4" y="5" width="16" height="14" rx="1"/><path d="M4 16l5-5 4 4 2-2 5 5"/>'),
  check: svg('<path d="M5 12.5l4.5 4.5L19 7.5"/>'),
  setlist: svg('<path d="M9 7h11M9 12h11M9 17h11"/><path d="M4 6l1-1v4M4 14.5a1 1 0 012 0c0 1-2 1.5-2 3h2"/>'),
  link: svg('<path d="M10 14a4 4 0 005.7 0l3-3a4 4 0 00-5.7-5.7l-1 1M14 10a4 4 0 00-5.7 0l-3 3a4 4 0 005.7 5.7l1-1"/>'),
} satisfies Record<string, string>;
