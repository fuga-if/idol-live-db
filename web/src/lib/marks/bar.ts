/**
 * 詳細ページの記録の帯 (`MarkBar.astro`)。アプリの `UserMarkBar` と同じ項目を、同じ記録で付け外しする。
 *
 * - ログインしていなければ帯は隠れたまま (「アプリで開く」だけ)。
 * - 参加の形態 (現地・配信・LV) の選択肢と、付け外ししたあとの保存値はコア (wasm の mark_attendance_*)。
 * - メモと座席は <dialog> で書く。空にして保存すると外れる。座席は参加している公演だけ。
 * - 視聴 (公演) と円盤 (ライブの owned) は始まったライブだけ (判断はコア、wasm の mark_viewing_offered)。
 *   視聴は参加とは別の記録で、回収には数えない。
 */
import { getMark, hasSynced, isMarkOn, onMarksChange, putMark, signedIn, syncMarks } from "./store";

type Wasm = typeof import("../query/imas_query_wasm");
let wasmP: Promise<Wasm> | null = null;
function wasm(): Promise<Wasm> {
  return (wasmP ??= (async () => {
    const mod = await import("../query/imas_query_wasm");
    await mod.default();
    return mod;
  })());
}

const LABEL: Record<string, string> = { attended: "参加", watched: "視聴", favorite: "お気に入り", note: "メモ", seat: "座席", owned: "所有", myPick: "担当" };
const ICON: Record<string, string> = {
  attended: '<path d="M12 12a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM4 21c0-4 3.6-6.5 8-6.5s8 2.5 8 6.5"/>',
  favorite: '<path d="M12 3.5l2.6 5.3 5.9.9-4.3 4.1 1 5.8L12 16.9l-5.2 2.7 1-5.8L3.5 9.7l5.9-.9z"/>',
  note: '<path d="M6 3h9l4 4v14H6z"/><path d="M9 12h7M9 16h5"/>',
  seat: '<path d="M7 4h10v8H7zM5 12h14v3H5zM7 15v5M17 15v5"/>',
  owned: '<path d="M4 8l8-4 8 4v8l-8 4-8-4z"/><path d="M4 8l8 4 8-4M12 12v8"/>',
  watched: '<rect x="3" y="5" width="18" height="14" rx="2"/><path d="M10 9.5v5l4.5-2.5z"/>',
  disc: '<circle cx="12" cy="12" r="9"/><circle cx="12" cy="12" r="2.5"/>',
  myPick: '<path d="M12 20s-7-4.4-7-10a4 4 0 0 1 7-2.6A4 4 0 0 1 19 10c0 5.6-7 10-7 10z"/>',
};

const TEXT_KINDS = new Set(["note", "seat"]);

const isOn = isMarkOn;

const VIEWING_KINDS = new Set(["watched", "owned"]);
/** 視聴・円盤を出すか (bar ごとに 1 度だけ wasm に問う)。wasm がまだなら出さない。 */
const viewingOffered = new WeakMap<HTMLElement, boolean>();
function todayJst(): string {
  return new Date(Date.now() + 9 * 3600_000).toISOString().slice(0, 10);
}
async function resolveViewing(bar: HTMLElement): Promise<void> {
  const w = await wasm();
  viewingOffered.set(bar, w.mark_viewing_offered(bar.dataset.dates ?? "[]", todayJst()));
}
/** ライブの owned は「そのライブの円盤」。曲の owned (カード所持) と同じ kind だが、言葉と記号を変える。 */
function labelOf(entity: string, kind: string): string {
  return entity === "event" && kind === "owned" ? "円盤" : (LABEL[kind] ?? kind);
}
function iconOf(entity: string, kind: string): string {
  return ICON[entity === "event" && kind === "owned" ? "disc" : kind] ?? "";
}

export function startMarkBars(): void {
  const bars = [...document.querySelectorAll<HTMLElement>("[data-mark-bar]")];
  if (!bars.length || !signedIn()) return;
  const paint = () => bars.forEach(render);
  onMarksChange(paint);
  // 視聴・円盤の出し分けは wasm で決めるので、決まったら描き直す。
  void Promise.all(
    bars.filter((b) => (b.dataset.kinds ?? "").split(",").some((k) => VIEWING_KINDS.has(k))).map(resolveViewing)
  ).then(paint, () => {});
  if (hasSynced()) paint();
  // 1 度も読めていなければ、読めてから出す (読めなければ出さない)。
  void syncMarks().then((r) => {
    if (r === "ok") paint();
  });
}

function render(bar: HTMLElement): void {
  if (!signedIn() || !hasSynced()) {
    bar.hidden = true;
    return;
  }
  const entity = bar.dataset.entity ?? "";
  const id = bar.dataset.id ?? "";
  const kinds = (bar.dataset.kinds ?? "").split(",").filter(Boolean);
  const attended = isOn(getMark(entity, id, "attended"));
  const list = bar.querySelector<HTMLElement>("[data-mark-list]")!;
  list.replaceChildren(
    ...kinds
      .filter((k) => k !== "seat" || attended)
      // 曲の owned はカード所持で日付と関係ない。公演の視聴・ライブの円盤だけ始まったライブに限る。
      .filter((k) => !VIEWING_KINDS.has(k) || entity === "song" || viewingOffered.get(bar) === true)
      .map((kind) => {
        const m = getMark(entity, id, kind);
        const on = isOn(m);
        const btn = document.createElement("button");
        btn.type = "button";
        btn.className = "mark-bar__btn";
        btn.dataset.on = on ? "true" : "false";
        btn.dataset.kind = kind;
        btn.setAttribute("aria-pressed", String(on));
        btn.innerHTML = `<svg viewBox="0 0 24 24" aria-hidden="true">${iconOf(entity, kind)}</svg><span></span>`;
        btn.querySelector("span")!.textContent = TEXT_KINDS.has(kind) && on ? `${LABEL[kind]}あり` : labelOf(entity, kind);
        btn.addEventListener("click", () => void press(bar, entity, id, kind, btn));
        return btn;
      })
  );
  bar.hidden = false;
}

async function press(bar: HTMLElement, entity: string, id: string, kind: string, btn: HTMLButtonElement): Promise<void> {
  const m = getMark(entity, id, kind);
  if (kind === "attended") return openAttendance(bar, entity, id, btn);
  if (TEXT_KINDS.has(kind)) return openText(bar, entity, id, kind, m?.textValue ?? "");
  const r = await putMark({ entityType: entity, entityId: id, kind, boolValue: !(m?.boolValue ?? false), textValue: m?.textValue ?? null });
  report(bar, r);
}

function report(bar: HTMLElement, r: string): void {
  const msg = bar.querySelector<HTMLElement>("[data-mark-msg]")!;
  msg.textContent = r === "failed" ? "保存できませんでした。少し時間をおいてもう一度試してください。" : r === "signed-out" ? "ログインが切れました。ログインし直してください。" : "";
  msg.hidden = !msg.textContent;
}

/** 参加: 形態ごとに付ける・外す (アプリの「この公演への参加」と同じ並びと言葉)。 */
async function openAttendance(bar: HTMLElement, entity: string, id: string, btn: HTMLButtonElement): Promise<void> {
  const w = await wasm();
  const dialog = bar.querySelector<HTMLDialogElement>("[data-mark-attendance]")!;
  const m = getMark(entity, id, "attended");
  const attended = isOn(m);
  const current: string[] = attended ? JSON.parse(w.mark_attendance_types_json(m?.textValue ?? undefined)) : [];
  const options = JSON.parse(w.mark_attendance_options_json()) as { value: string; label: string }[];
  const box = dialog.querySelector<HTMLElement>("[data-mark-options]")!;
  box.replaceChildren(
    ...options.map((o) => {
      const has = current.includes(o.value);
      const b = document.createElement("button");
      b.type = "button";
      b.className = "mark-dialog__option";
      b.textContent = has ? `${o.label}を外す` : current.length ? `${o.label}も追加` : `${o.label}で参加`;
      b.addEventListener("click", async () => {
        dialog.close();
        const text = w.mark_attendance_set_type(m?.textValue ?? undefined, attended, o.value, !has);
        report(bar, await putMark({ entityType: entity, entityId: id, kind: "attended", boolValue: text != null, textValue: text ?? null }));
      });
      return b;
    }),
    ...(current.length
      ? [
          (() => {
            const b = document.createElement("button");
            b.type = "button";
            b.className = "mark-dialog__option mark-dialog__option--danger";
            b.textContent = "参加を取り消す";
            b.addEventListener("click", async () => {
              dialog.close();
              report(bar, await putMark({ entityType: entity, entityId: id, kind: "attended", boolValue: false, textValue: null }));
            });
            return b;
          })(),
        ]
      : [])
  );
  dialog.showModal();
  dialog.addEventListener("close", () => btn.focus(), { once: true });
}

/** メモ・座席: 書いて保存。空にして保存すると外れる。 */
function openText(bar: HTMLElement, entity: string, id: string, kind: string, value: string): void {
  const dialog = bar.querySelector<HTMLDialogElement>(`[data-mark-text]`)!;
  const title = dialog.querySelector<HTMLElement>("[data-mark-text-title]")!;
  const field = dialog.querySelector<HTMLTextAreaElement>("textarea")!;
  title.textContent = LABEL[kind] ?? kind;
  field.value = value;
  field.placeholder = kind === "seat" ? "例: アリーナ B ブロック 12 列 34 番" : "覚えておきたいこと";
  field.rows = kind === "seat" ? 2 : 6;
  const form = dialog.querySelector<HTMLFormElement>("form")!;
  form.onsubmit = async (e) => {
    e.preventDefault();
    dialog.close();
    const text = field.value.trim();
    report(bar, await putMark({ entityType: entity, entityId: id, kind, boolValue: false, textValue: text || null }));
  };
  dialog.querySelector<HTMLButtonElement>("[data-mark-cancel]")!.onclick = () => dialog.close();
  dialog.showModal();
  field.focus();
}
