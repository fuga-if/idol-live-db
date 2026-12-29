/**
 * 自分の回収率のページ (/collection/) の島。
 *
 * - 記録はアカウントの写し (lib/marks/store.ts)。ログインの目印が無ければ何も読まず、案内だけを見せる。
 * - 数えるのはコア (wasm の collection_*)。曲一覧の絞り込みと同じ生テーブル (/snapshot/) から組む。
 * - `?scope=ml` (`all`・`myPick`・ブランドの id) で未回収の一覧、無ければブランド別の回収率。
 * - シェア: 画像はこのブラウザの中で描く。リンクは /api/me/collection-shares (Worker の中継) に
 *   未回収の一覧だけを置く。参加した公演は送らない。置いたリンクはこのページから消せる。
 */
import { loadQuery } from "../listfilter/query";
import { getMark, isMarkOn, marksOfKind, signedIn, syncMarks } from "../marks/store";
import { esc } from "../poll-view";
import { drawList, drawRate, loadFonts, measure, toFile, type Font, type Layout } from "./image";
import { barHtml, boardHtml, listHtml, type Bar, type Counts, type SongLine } from "./view";

type Dashboard = { counts: Counts; brands: Bar[]; picks: Bar[] };
type List = { counts: Counts; performed: SongLine[]; unperformed: SongLine[] };
type Link = { id: string; url: string; scopeKind: string; brandId?: string; uncollected: number; showName: boolean; date: string };

const LINKS = "/api/me/collection-shares";

/** 手元の写しから、コアに渡す記録を詰める。 */
export function marksInput(): string {
  const attended = marksOfKind("attended").filter(isMarkOn);
  const pairs = (type: string) => attended.filter((m) => m.entityType === type).map((m) => [m.entityId, m.textValue ?? null]);
  return JSON.stringify({
    shows: pairs("show"),
    events: pairs("event"),
    picks: marksOfKind("myPick").filter((m) => m.entityType === "idol" && isMarkOn(m)).map((m) => m.entityId),
    // 「配信参加も回収に含める」(アプリの設定。記録と一緒に同期される)。
    includeStream: getMark("setting", "collection", "includeStream")?.boolValue === true,
  });
}

export function scopeName(scope: string, brands: { id: string; name: string }[]): string {
  if (scope === "all") return "全ブランド";
  if (scope === "myPick") return "担当のオリ曲";
  return brands.find((b) => b.id === scope)?.name ?? scope;
}

const linkScope = (l: Link): string => (l.scopeKind === "brand" ? (l.brandId ?? "") : l.scopeKind);
const jaDate = (ymd: string): string => {
  const [y, m, d] = ymd.split("-").map(Number);
  return `${y}年${m}月${d}日`;
};

export async function startCollection(): Promise<void> {
  const root = document.querySelector<HTMLElement>("[data-collection]");
  if (!root) return;
  const part = <T extends HTMLElement>(name: string) => root.querySelector<T>(`[data-collection-${name}]`)!;
  const show = (name: "login" | "loading" | "failed" | "body") =>
    (["login", "loading", "failed", "body"] as const).forEach((k) => (part(k).hidden = k !== name));

  if (!signedIn()) return show("login");
  show("loading");
  const synced = await syncMarks([], true);
  if (synced === "signed-out") return show("login");
  if (synced === "failed") return show("failed");

  let q: Awaited<ReturnType<typeof loadQuery>>;
  let marks: string;
  let dash: Dashboard;
  try {
    q = await loadQuery();
    marks = marksInput();
    dash = JSON.parse(q.collection_dashboard_json(marks)) as Dashboard;
  } catch {
    return show("failed");
  }
  const hasPicks = dash.picks.length > 0;
  const listOf = (scope: string) => JSON.parse(q.collection_list_json(marks, scope)) as List;
  const known = (s: string | null): s is string => s === "all" || (s === "myPick" && hasPicks) || dash.brands.some((b) => b.id === s);

  const raw = new URLSearchParams(location.search).get("scope");
  const scope = known(raw) ? raw : null;
  const heading = part("title");
  if (scope) {
    const l = listOf(scope);
    heading.textContent = `${scopeName(scope, dash.brands)}の未回収 ${l.performed.length + l.unperformed.length}曲`;
    part("board").innerHTML = boardHtml(l.counts);
    part("content").innerHTML = `<p class="collection-note">ユニットVer.・Game Size などの ver 違いは原曲にまとめて数えます。どれか 1 つを生で聴けば回収です。</p>${listHtml(l.performed, l.unperformed)}`;
    part("back").hidden = false;
  } else {
    part("board").innerHTML = boardHtml(dash.counts);
    const card = (title: string, rows: string) =>
      `<section class="section"><div class="section__head"><h2 class="section__title">${title}</h2></div><ul class="card collection-bars">${rows}</ul></section>`;
    part("content").innerHTML =
      card("ブランド別の回収率", dash.brands.map((b) => barHtml(b, `/collection/?scope=${encodeURIComponent(b.id)}`)).join("")) +
      (hasPicks ? card("担当のオリ曲", dash.picks.map((b) => barHtml(b, null)).join("")) : "") +
      `<p class="collection-more"><a class="btn btn--ghost" href="/collection/?scope=all">未回収の曲をすべて見る</a>${hasPicks ? `<a class="btn btn--ghost" href="/collection/?scope=myPick">担当のオリ曲の未回収を見る</a>` : ""}</p>`;
  }
  show("body");
  part("share").addEventListener("click", () => void openShare(scope));

  // --- シェアの窓 ---------------------------------------------------------
  const dialog = part<HTMLDialogElement>("dialog");
  const select = part<HTMLSelectElement>("scope");
  const withLink = part<HTMLInputElement>("link");
  const withName = part<HTMLInputElement>("name");
  const submit = part<HTMLButtonElement>("submit");
  const previews = part("previews");
  const message = part("message");
  const say = (text: string) => {
    message.textContent = text;
    message.hidden = !text;
  };
  /** 見本は canvas をそのまま置く (blob: の画像は CSP の img-src で止まる)。 */
  type Shot = { canvas: HTMLCanvasElement; file: File; on: boolean };
  let shots: Shot[] = [];
  let drawing = 0;
  let name: string | null = null;
  /** 同じ内容でもう一度押したときに、リンクを作り直さない。 */
  let made: { key: string; url: string } | null = null;

  select.innerHTML = [
    ...(hasPicks ? [["myPick", "担当のオリ曲"]] : []),
    ...dash.brands.map((b) => [b.id, b.name]),
    ["all", "全ブランド"],
  ]
    .map(([v, label]) => `<option value="${esc(v!)}">${esc(label!)}</option>`)
    .join("");

  const label = () => {
    const n = shots.filter((s) => s.on).length;
    submit.textContent = n && withLink.checked ? `画像${n}枚とリンクをシェア` : n ? `画像${n}枚をシェア` : "リンクをシェア";
    submit.disabled = !n && !withLink.checked;
  };

  async function draw(): Promise<void> {
    const turn = ++drawing;
    submit.disabled = true;
    say("");
    const l = listOf(select.value);
    const songs = l.performed.map((s) => ({ title: s.title, count: s.count }));
    // 配信の参加も数える設定なら「現地で」とは言わない。
    const heard = (JSON.parse(marks) as { includeStream: boolean }).includeStream ? "ライブで聴けた曲" : "現地で聴けた曲";
    const title = `${scopeName(select.value, dash.brands)}の未回収`;
    const note = [withName.checked ? name : null, jaDate(root!.dataset.today ?? "")].filter(Boolean).join("　");
    try {
      await loadFonts([title, note, heard, "全曲披露済み担当のオリアイドルライブDB#回収できるうち、多い　", ...dash.brands.map((b) => b.name), ...dash.picks.map((b) => b.name), ...songs.map((s) => s.title)].join(""));
      const mod = await import("../query/imas_query_wasm");
      const [normal, tight] = measure(songs, JSON.parse(mod.collection_share_fonts_json()) as Font[]);
      const layout = JSON.parse(mod.collection_share_layout_json(normal!, tight!)) as Layout;
      const colors = dash.brands.filter((b) => (["all", "myPick"].includes(select.value) ? b.id !== "other" : b.id === select.value)).map((b) => b.color ?? "");
      const canvases = [drawRate(dash, heard, note), ...drawList(title, colors.filter(Boolean), l.counts, songs, layout, note)];
      const files = await Promise.all(canvases.map((c, i) => toFile(c, `collection-${i + 1}.png`)));
      if (turn !== drawing) return;
      const off = new Set(shots.flatMap((s, i) => (s.on ? [] : [i])));
      shots = files.map((file, i) => ({ canvas: canvases[i]!, file, on: !off.has(i) }));
      previews.replaceChildren(...shots.map(shotView));
      label();
    } catch {
      if (turn === drawing) say("画像を作れませんでした。もう一度開いてください。");
    }
  }

  function shotView(shot: Shot, i: number): HTMLElement {
    const wrap = document.createElement("label");
    wrap.className = "collection-shot";
    const box = document.createElement("input");
    box.type = "checkbox";
    box.checked = shot.on;
    box.setAttribute("aria-label", i === 0 ? "回収率の画像を付ける" : `未回収の一覧の画像 ${i} 枚目を付ける`);
    box.addEventListener("change", () => {
      shot.on = box.checked;
      label();
    });
    shot.canvas.setAttribute("aria-hidden", "true");
    wrap.append(shot.canvas, box);
    return wrap;
  }

  async function openShare(from: string | null): Promise<void> {
    select.value = from ?? (hasPicks ? "myPick" : "all");
    dialog.showModal();
    void refreshLinks();
    await draw();
  }

  select.addEventListener("change", () => void draw());
  withLink.addEventListener("change", label);
  withName.addEventListener("change", async () => {
    if (withName.checked && name === null) {
      const res = await fetch("/api/auth/me", { credentials: "same-origin", headers: { Accept: "application/json" } }).catch(() => null);
      const me = res?.ok ? ((await res.json().catch(() => null)) as { displayName?: string | null } | null) : null;
      name = me?.displayName?.trim() || null;
      if (!name) {
        withName.checked = false;
        return say("名前を読み込めませんでした。");
      }
    }
    await draw();
  });
  part("close").addEventListener("click", () => dialog.close());

  async function makeLink(): Promise<string | null> {
    const body = q.collection_share_create_json(marks, select.value, withName.checked);
    if (made?.key === body) return made.url;
    const res = await fetch(LINKS, { method: "POST", credentials: "same-origin", headers: { "Content-Type": "application/json" }, body }).catch(() => null);
    if (!res?.ok) {
      say(
        res?.status === 409
          ? "置けるリンクの数がいっぱいです。使っていないリンクを消してください。"
          : res?.status === 401
            ? "ログインが切れました。ログインし直してください。"
            : "リンクを作れませんでした。少し時間をおいてもう一度試してください。",
      );
      return null;
    }
    made = { key: body, url: ((await res.json()) as Link).url };
    void refreshLinks();
    return made.url;
  }

  submit.addEventListener("click", async () => {
    submit.disabled = true;
    say("");
    try {
      const files = shots.filter((s) => s.on).map((s) => s.file);
      const url = withLink.checked ? await makeLink() : null;
      if (withLink.checked && !url) return;
      const text = ["#アイドルライブDB", url].filter(Boolean).join("\n");
      const data: ShareData = files.length ? { files, text } : { text };
      if (navigator.canShare?.(data)) {
        await navigator.share(data);
        return;
      }
      // 画像を渡せないブラウザ: 画像を保存し、リンクはコピーする。
      for (const f of files) {
        const a = document.createElement("a");
        a.href = URL.createObjectURL(f);
        a.download = f.name;
        a.click();
        setTimeout(() => URL.revokeObjectURL(a.href), 10_000);
      }
      if (url) await navigator.clipboard.writeText(url);
      say(files.length && url ? "画像を保存し、リンクをコピーしました。" : url ? "リンクをコピーしました。" : "画像を保存しました。");
    } catch (e) {
      // シェアの画面を閉じただけなら何も言わない。
      if (!(e instanceof DOMException && e.name === "AbortError")) say(made ? `シェアできませんでした。リンクはこちらです: ${made.url}` : "シェアできませんでした。");
    } finally {
      label();
    }
  });

  async function refreshLinks(): Promise<void> {
    const box = part("links");
    const res = await fetch(LINKS, { credentials: "same-origin", headers: { Accept: "application/json" } }).catch(() => null);
    if (!res?.ok) return;
    const links = ((await res.json()) as { shares: Link[] }).shares;
    box.hidden = links.length === 0;
    box.querySelector("[data-collection-links-count]")!.textContent = `${links.length}件`;
    box.querySelector("ul")!.replaceChildren(
      ...links.map((l) => {
        const li = document.createElement("li");
        const a = document.createElement("a");
        a.href = l.url;
        a.textContent = `${scopeName(linkScope(l), dash.brands)}の未回収 ${l.uncollected}曲`;
        const date = document.createElement("span");
        date.className = "u-muted";
        date.textContent = `${jaDate(l.date)}${l.showName ? "・名前あり" : ""}`;
        const del = document.createElement("button");
        del.type = "button";
        del.className = "btn btn--ghost";
        del.textContent = "消す";
        del.addEventListener("click", async () => {
          del.disabled = true;
          const r = await fetch(`${LINKS}/${encodeURIComponent(l.id)}`, { method: "DELETE", credentials: "same-origin" }).catch(() => null);
          if (r?.ok || r?.status === 404) {
            if (made?.url === l.url) made = null;
            await refreshLinks();
          } else {
            del.disabled = false;
            say("消せませんでした。少し時間をおいてもう一度試してください。");
          }
        });
        li.append(a, date, del);
        return li;
      }),
    );
  }
}
