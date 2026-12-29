/**
 * 回収率と未回収の一覧の見た目 (HTML)。自分のページの島 (island.ts) と、シェアされたリンクを描く
 * Worker (worker/collection.ts) の両方が使う。数・並び・頻度の札はコアが決めたものを受け取るだけ。
 *
 * 文字はすべて esc を通す。style 属性は書かない (CSP の style-src 'self' で捨てられる)。
 */
import { esc } from "../poll-view";

export type Counts = { collected: number; total: number; performedCollected: number; performedTotal: number };
export type SongLine = {
  title: string;
  singer?: string | null;
  path: string;
  themeKey: string;
  artworkUrl?: string | null;
  /** 披露回数。未披露は 0。 */
  count: number;
  frequencyLabel: string;
};
export type Bar = { id: string; name: string; color: string | null; themeKey: string; collected: number; total: number; permille: number };

export const percent = (a: number, b: number): number => (b > 0 ? Math.round((a / b) * 100) : 0);
const n = (v: number): string => v.toLocaleString("ja-JP");

/** サイトの中の道だけ (札の中身は外から来る)。 */
const safePath = (p: string): string => (/^\/[^/\\]/.test(p) ? p : "/songs/");
/** ジャケは Apple Music の CDN だけ (CSP の img-src と同じ)。 */
const safeArt = (u: string | null | undefined): string | null => (u && /^https:\/\/[a-z0-9-]+\.mzstatic\.com\//.test(u) ? u : null);

export function boardHtml(c: Counts): string {
  const cell = (got: number, all: number, label: string) =>
    `<div class="board__cell"><span class="board__value"><span class="num num--large">${got}/${all}</span><span class="board__unit">曲</span></span><span class="board__label">${label}（${percent(got, all)}%）</span></div>`;
  return `<div class="board" role="group" aria-label="回収率"><div class="board__cells">${cell(c.collected, c.total, "全曲")}${cell(c.performedCollected, c.performedTotal, "披露済み")}</div></div>`;
}

function songHtml(s: SongLine): string {
  const art = safeArt(s.artworkUrl);
  const artwork = art
    ? `<span class="artwork artwork--sm"><img src="${esc(art)}" alt="" width="44" height="44" loading="lazy" decoding="async"></span>`
    : `<span class="artwork artwork--sm"><span class="artwork__fallback">${esc(s.title)}</span></span>`;
  const count = s.count > 0 ? `<span class="list-row__metric"><span class="num num--medium">${n(s.count)}</span><span class="num__unit">回披露</span></span>` : "";
  return (
    `<li><a class="list-row list-row--song" data-theme="${esc(s.themeKey)}" href="${esc(safePath(s.path))}"><span class="lead-bar" aria-hidden="true"></span>${artwork}` +
    `<span class="list-row__body"><span class="list-row__title u-underline-hover">${esc(s.title)}</span>${s.singer ? `<span class="list-row__sub">${esc(s.singer)}</span>` : ""}</span>` +
    `<span class="list-row__trailing collection-row__trailing"><span class="badge">${esc(s.frequencyLabel)}</span>${count}</span></a></li>`
  );
}

function sectionHtml(title: string, songs: SongLine[]): string {
  if (!songs.length) return "";
  return `<section class="section"><div class="section__head"><h2 class="section__title">${title}</h2><span class="section__count">${n(songs.length)}曲</span></div><ul class="card rows collection-rows">${songs.map(songHtml).join("")}</ul></section>`;
}

/** 未回収の一覧 (披露の多い順に回収できる曲、そのあとに未披露の曲)。 */
export function listHtml(performed: SongLine[], unperformed: SongLine[]): string {
  if (!performed.length && !unperformed.length) return `<div class="empty"><p>コンプリート！</p><p class="u-muted">ここにある曲はすべて生で聴けています。</p></div>`;
  return sectionHtml("回収できる曲", performed) + sectionHtml("まだ披露されていない曲", unperformed);
}

/** 割合の棒の行。`href` があれば押して中へ進める。 */
export function barHtml(b: Bar, href: string | null): string {
  const body =
    `<span class="collection-bar__name">${esc(b.name)}</span>` +
    `<svg class="collection-bar__bar" viewBox="0 0 1000 10" preserveAspectRatio="none" aria-hidden="true"><rect class="rank-row__track" width="1000" height="10"></rect><rect class="rank-row__fill" width="${Math.max(0, Math.min(1000, b.permille))}" height="10"></rect></svg>` +
    `<span class="collection-bar__value num num--medium">${b.collected}/${b.total}</span>`;
  return href
    ? `<li><a class="collection-bar" data-theme="${esc(b.themeKey)}" href="${esc(href)}">${body}<span class="chevron" aria-hidden="true">›</span></a></li>`
    : `<li><div class="collection-bar" data-theme="${esc(b.themeKey)}">${body}</div></li>`;
}
