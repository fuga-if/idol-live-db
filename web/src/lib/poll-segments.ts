/**
 * 締切後の属性別の結果 (男女・年代・P歴・担当) の島 (docs/WEB-POLLS.md)。
 *
 * 「属性別の結果を見る」を押したときに初めて読む (締切後のお題を見るだけの人に通信を足さない):
 *   - 集計: /polls/<id>/segments.json (Worker が API の /polls/<id>/segments を中継)
 *   - ブランドの短い名前: /poll-pick/brands.json (担当の区分の名前)
 *   - 見せ方: コアの poll_segment_view (wasm)。区分の並び・伏せる線・「全体では N 位」はここで決まる。
 * 候補の名前はページにある行から取り、無ければ /polls/cards.json で引く。
 */
import { cardKeys, entryView, esc, num, type Card } from "./poll-view";

type SegRow = { rank: number; entityId: string; voteCount: number; overallNote: string | null };
type SegSection = { key: string; title: string; votersLabel: string; hiddenNote: string | null; rows: SegRow[] };
type SegTab = { axis: string; label: string; winnersOnly: boolean; sections: SegSection[] };
export type SegView = { totalVoters: number; answeredVoters: number; unansweredNote: string | null; tabs: SegTab[] };

/** ページの候補の行から、全体のランキング (票の多い順) と名前を集める。 */
export function overallFromPage(root: ParentNode): { overall: { entityId: string; voteCount: number }[]; names: Map<string, string> } {
  const overall: { entityId: string; voteCount: number }[] = [];
  const names = new Map<string, string>();
  for (const li of root.querySelectorAll<HTMLElement>("[data-entity]")) {
    const id = li.dataset.entity ?? "";
    // 「候補の公演」の行は票数を持たない。全体のランキングに数えない。
    const votes = li.dataset.votes ? Number(li.dataset.votes) : NaN;
    if (id && Number.isFinite(votes)) overall.push({ entityId: id, voteCount: votes });
    const title = li.querySelector(".ranking-row__title")?.textContent?.trim();
    if (id && title) names.set(id, title);
  }
  return { overall, names };
}

/** 1 つのタブの中身。 */
export function tabHtml(tab: SegTab, names: Map<string, string>): string {
  return tab.sections
    .map((s) => {
      const head = `<h3 class="poll-seg__title">${esc(s.title)}${s.votersLabel ? ` <span class="poll-seg__voters">${esc(s.votersLabel)}</span>` : ""}</h3>`;
      if (s.hiddenNote) return `<div class="poll-seg__section">${head}<p class="poll-seg__note">${esc(s.hiddenNote)}</p></div>`;
      const rows = s.rows
        .map(
          (r) =>
            `<li class="poll-seg__row"><span class="poll-seg__rank">${r.rank}</span>` +
            `<span class="poll-seg__name">${esc(names.get(r.entityId) ?? r.entityId)}` +
            (r.overallNote ? `<span class="poll-seg__overall">${esc(r.overallNote)}</span>` : "") +
            `</span><span class="poll-seg__votes"><b>${num(r.voteCount)}</b><span class="num__unit">票</span></span></li>`
        )
        .join("");
      return `<div class="poll-seg__section">${head}<ol class="poll-seg__rows">${rows}</ol></div>`;
    })
    .join("");
}

export function startSegments(root: HTMLElement): void {
  const box = root.querySelector<HTMLElement>("[data-poll-segments]");
  const open = box?.querySelector<HTMLButtonElement>("[data-seg-open]");
  const body = box?.querySelector<HTMLElement>("[data-seg-body]");
  if (!box || !open || !body) return;
  let loaded = false;
  open.addEventListener("click", () => {
    body.hidden = !body.hidden;
    open.setAttribute("aria-expanded", String(!body.hidden));
    if (!body.hidden && !loaded) {
      loaded = true;
      void load(root, body).catch(() => {
        loaded = false;
        body.innerHTML = `<p class="poll-seg__note">属性別の結果を読み込めませんでした。少し時間をおいてもう一度。</p>`;
      });
    }
  });
}

async function load(root: HTMLElement, body: HTMLElement): Promise<void> {
  body.innerHTML = `<p class="poll-seg__note">読み込んでいます…</p>`;
  const id = root.dataset.poll ?? "";
  const [segRes, brandsRes, mod] = await Promise.all([
    fetch(`/polls/${encodeURIComponent(id)}/segments.json`, { headers: { Accept: "application/json" } }),
    fetch("/poll-pick/brands.json", { headers: { Accept: "application/json" } }),
    import("./query/imas_query_wasm"),
  ]);
  if (!segRes.ok) throw new Error(String(segRes.status));
  await mod.default();
  const { overall, names } = overallFromPage(root);
  const json = mod.poll_segment_view_json(await segRes.text(), JSON.stringify(overall), brandsRes.ok ? await brandsRes.text() : '{"brands":[]}');
  if (!json) throw new Error("view");
  const view = JSON.parse(json) as SegView;
  await fillNames(root.dataset.pollTarget ?? "", view, names);
  render(body, view, names);
}

/** 区分の上位にいて、ページの行に無い候補の名前を引く。 */
async function fillNames(target: string, view: SegView, names: Map<string, string>): Promise<void> {
  const missing = [...new Set(view.tabs.flatMap((t) => t.sections.flatMap((s) => s.rows.map((r) => r.entityId))))].filter((e) => !names.has(e));
  if (missing.length === 0) return;
  const keys = [...new Set(missing.flatMap((e) => cardKeys(target, e)))].slice(0, 100);
  try {
    const res = await fetch(`/polls/cards.json?keys=${keys.map(encodeURIComponent).join(",")}`, { headers: { Accept: "application/json" } });
    if (!res.ok) return;
    const cards = ((await res.json()) as { cards?: Record<string, Card> }).cards ?? {};
    for (const e of missing) {
      const v = entryView(target, e, cards);
      if (v) names.set(e, v.title);
    }
  } catch {
    // 名前が引けなければ id のまま出す。
  }
}

function render(body: HTMLElement, view: SegView, names: Map<string, string>): void {
  if (view.tabs.length === 0) {
    body.innerHTML = `<p class="poll-seg__note">属性を答えた人がまだ少ないため、属性別の結果はありません。</p>`;
    return;
  }
  const tabs = view.tabs
    .map((t, i) => `<button type="button" class="poll-seg__tab" data-seg-tab="${i}" aria-pressed="${i === 0}">${esc(t.label)}</button>`)
    .join("");
  body.innerHTML =
    `<div class="poll-seg__tabs" role="group" aria-label="切り口">${tabs}</div>` +
    (view.unansweredNote ? `<p class="poll-seg__note">${esc(view.unansweredNote)}</p>` : "") +
    `<div class="poll-seg__panel" data-seg-panel>${tabHtml(view.tabs[0]!, names)}</div>`;
  const panel = body.querySelector<HTMLElement>("[data-seg-panel]")!;
  body.addEventListener("click", (ev) => {
    const btn = (ev.target as Element | null)?.closest<HTMLButtonElement>("[data-seg-tab]");
    if (!btn) return;
    const i = Number(btn.dataset.segTab);
    const tab = view.tabs[i];
    if (!tab) return;
    for (const b of body.querySelectorAll<HTMLButtonElement>("[data-seg-tab]")) b.setAttribute("aria-pressed", String(b === btn));
    panel.innerHTML = tabHtml(tab, names);
  });
}
