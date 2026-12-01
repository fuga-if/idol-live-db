// note_render.ts — ノートの本文を、Web の記事ページに置く HTML にする。
//
// 本文の読み方と文字の置き換えは Rust (imas-article の to_html を wasm で呼ぶ) にだけある。
// ここがするのは、Rust が残した置き場を札 (公開データ API の D1 の docs、kind = card) で埋めることだけ:
//   - アプリ内リンク `href="/__ref/<種類>/<id>"` → 札の path (札が無ければリンクを外して文字だけ)
//   - 差し込み `<div data-note-embed=…>` → 札の HTML (札が無ければ消す)
// 札の中の文字はすべて escapeHtml を通す (札は自前のデータだが、HTML として信じない)。
// 色は style 属性に書かない: Web の CSP (style-src 'self') で黙って捨てられる。SVG の fill 属性
// (表示属性は CSP の style-src の外) で塗る。

import { renderNoteMarkdown } from "./article_markdown";

export type CardSetlistRow = { no: number; section: string | null; songId: string; title: string; color: string | null; path: string };
export type Card = {
  kind: string;
  id: string;
  title: string;
  brand?: string | null;
  color?: string | null;
  path: string;
  releaseDate?: string | null;
  artworkUrl?: string | null;
  eventName?: string;
  date?: string;
  venue?: string | null;
  setlist?: CardSetlistRow[];
};

export function escapeHtml(s: string): string {
  return s.replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]!);
}

function unescapeHtml(s: string): string {
  return s.replace(/&(amp|lt|gt|quot|#39);/g, (_, e: string) => ({ amp: "&", lt: "<", gt: ">", quot: '"', "#39": "'" })[e]!);
}

/** 色は #RRGGBB だけ通す。無い・形が違うなら文字の色 (CSS 側で薄い墨にしてある)。 */
function color(c: string | null | undefined): string {
  return c && /^#[0-9a-fA-F]{6}$/.test(c) ? c : "currentColor";
}

/** 色見本 (四角、アイドルは丸)。 */
function swatch(cls: string, c: string | null | undefined, round = false): string {
  const shape = round ? `<circle cx="5" cy="5" r="5" fill="${color(c)}"/>` : `<rect width="10" height="10" fill="${color(c)}"/>`;
  return `<svg class="${cls}${round ? ` ${cls}--round` : ""}" viewBox="0 0 10 10" aria-hidden="true">${shape}</svg>`;
}

/** URL はサイト内の絶対パスか https だけ通す。 */
function safeHref(p: string | null | undefined): string | null {
  if (!p) return null;
  if (p.startsWith("/") && !p.startsWith("//")) return p;
  if (p.startsWith("https://")) return p;
  return null;
}

const KIND_LABEL: Record<string, string> = { song: "曲", idol: "アイドル", unit: "ユニット", event: "ライブ", show: "公演" };

/** 札を引く。MASTER_DB が無い (手元・テスト) なら空。 */
export async function loadCards(db: D1Database | undefined, refs: { kind: string; id: string }[]): Promise<Map<string, Card>> {
  const out = new Map<string, Card>();
  if (!db || refs.length === 0) return out;
  const keys = [...new Set(refs.map((r) => `${r.kind}:${r.id}`))].slice(0, 100);
  const { results } = await db
    .prepare(`SELECT id, body FROM docs WHERE kind = 'card' AND id IN (${keys.map(() => "?").join(",")})`)
    .bind(...keys)
    .all<{ id: string; body: string }>();
  for (const r of results ?? []) {
    try {
      out.set(r.id, JSON.parse(r.body) as Card);
    } catch {
      // 壊れた札は無いものとして扱う。
    }
  }
  return out;
}

function chipCard(card: Card): string {
  const href = safeHref(card.path);
  const art = card.kind === "song" && card.artworkUrl && safeHref(card.artworkUrl)
    ? `<img class="note-card__art" src="${escapeHtml(card.artworkUrl)}" alt="" loading="lazy" width="48" height="48">`
    : swatch("note-card__swatch", card.color, card.kind === "idol");
  const sub = [KIND_LABEL[card.kind], card.brand].filter(Boolean).map((s) => escapeHtml(s!)).join(" · ");
  const inner = `${art}<span class="note-card__body"><span class="note-card__sub">${sub}</span><span class="note-card__title">${escapeHtml(card.title)}</span></span><span class="note-card__chev" aria-hidden="true">›</span>`;
  return href ? `<a class="note-card" href="${escapeHtml(href)}">${inner}</a>` : `<div class="note-card">${inner}</div>`;
}

function setlistCard(card: Card, from: number | null, to: number | null): string {
  const rows = (card.setlist ?? []).filter((r) => (from === null || r.no >= from) && (to === null || r.no <= to));
  const total = card.setlist?.length ?? 0;
  const range = from !== null && to !== null ? (from === to ? `M${from}` : `M${from} — M${to}`) : `全${total}曲`;
  const href = safeHref(card.path);
  const head = `<div class="note-setlist__head"><span class="note-setlist__range">セトリ ${escapeHtml(range)}</span>${
    href ? `<a class="note-setlist__all" href="${escapeHtml(href)}">${escapeHtml(card.title)}のセトリ ›</a>` : ""
  }</div>`;
  const items = rows
    .map((r) => {
      const songHref = safeHref(r.path);
      const title = songHref ? `<a href="${escapeHtml(songHref)}">${escapeHtml(r.title)}</a>` : escapeHtml(r.title);
      return `<li class="note-setlist__row"><span class="note-setlist__no">${r.no}</span>${swatch("note-setlist__swatch", r.color)}<span class="note-setlist__title">${title}</span></li>`;
    })
    .join("");
  return `<section class="note-setlist">${head}<ol class="note-setlist__list">${items}</ol></section>`;
}

export type RenderedNote = { html: string; cards: Map<string, Card> };

/** 本文を HTML にし、札で埋める。 */
export async function renderNote(db: D1Database | undefined, markdown: string, extraRefs: { kind: string; id: string }[] = []): Promise<RenderedNote> {
  const { html, refs } = renderNoteMarkdown(markdown);
  const cards = await loadCards(db, [...refs, ...extraRefs]);
  const filled = html
    .replace(/<a href="\/__ref\/([a-z_]+)\/([^"]*)">([\s\S]*?)<\/a>/g, (_, kind: string, id: string, text: string) => {
      const card = cards.get(`${kind}:${decodeURIComponent(id)}`);
      const href = safeHref(card?.path);
      return href ? `<a href="${escapeHtml(href)}">${text}</a>` : text;
    })
    .replace(
      /<div data-note-embed="([a-z_]+)" data-id="([^"]*)" data-from="(\d*)" data-to="(\d*)"><\/div>/g,
      (_, kind: string, rawId: string, from: string, to: string) => {
        const id = unescapeHtml(rawId);
        const card = cards.get(`${kind === "setlist" ? "show" : kind}:${id}`);
        if (!card) return "";
        if (kind === "setlist") return setlistCard(card, from ? Number(from) : null, to ? Number(to) : null);
        return chipCard(card);
      }
    );
  return { html: filled, cards };
}
