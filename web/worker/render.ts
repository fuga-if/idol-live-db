// render.ts — ノートの一覧・記事・書き手のページの「中身」(main の中) と <head> の値を組む。
//
// 本文の HTML は API (imas-live-api の WebReader) が Rust の規則で組み、札で埋めたものをそのまま置く。
// ここで組むのは枠 (見出し・書いた人・一覧の行) だけで、文字はすべて esc を通す。
// 色は style 属性に書かない (CSP の style-src 'self' で捨てられる)。SVG の fill で塗る。

export type ShowSummary = {
  title: string;
  eventName: string | null;
  date: string | null;
  venue: string | null;
  color: string | null;
  path: string;
  songCount: number;
};

export type NoteItem = {
  id: string;
  kind: string;
  title: string;
  preview: string | null;
  charCount: number;
  showId: string | null;
  likeCount: number;
  publishedAt: string;
  updatedAt: string;
  author: { name: string; publicId: string | null };
  show?: ShowSummary | null;
};

export type NoteList = { notes: NoteItem[]; next: string | null };
export type RenderedNote = { note: NoteItem; html: string };
export type Writer = { writer: { publicId: string; name: string; followerCount: number; noteCount: number }; notes: NoteItem[] };

export type Head = {
  title: string;
  description: string;
  /** サイト内の絶対パス。 */
  canonical: string;
  robots: "index,follow" | "noindex,follow";
  jsonLd?: Record<string, unknown>;
};

export type Page = { head: Head; main: string };

export const KIND_LABEL: Record<string, string> = {
  report: "参戦レポ",
  oshi: "推し語り",
  songs: "曲の話",
  ranking: "ランキング",
  free: "自由に",
};
const KINDS = Object.keys(KIND_LABEL);

export function esc(s: string): string {
  return s.replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]!);
}

function fill(c: string | null | undefined): string {
  return c && /^#[0-9a-fA-F]{6}$/.test(c) ? c : "currentColor";
}

/** 縦に伸びる色の帯 (チケットの左端)。 */
function band(color: string | null | undefined): string {
  return `<span class="note-band" aria-hidden="true"><svg viewBox="0 0 1 1" preserveAspectRatio="none"><rect width="1" height="1" fill="${fill(color)}"/></svg></span>`;
}

function safePath(p: string | null | undefined): string | null {
  return p && p.startsWith("/") && !p.startsWith("//") ? p : null;
}

/** D1 の `YYYY-MM-DD HH:MM:SS` (UTC) を日本時間の Date 相当の部品にする。 */
function jst(at: string): { y: number; m: number; d: number } | null {
  const t = Date.parse(`${at.replace(" ", "T")}Z`);
  if (Number.isNaN(t)) return null;
  const j = new Date(t + 9 * 3600_000);
  return { y: j.getUTCFullYear(), m: j.getUTCMonth() + 1, d: j.getUTCDate() };
}

/** 一覧・記事の日付。今年なら「12月1日」、それ以外は「2025年12月1日」。 */
export function dateLabel(at: string, now = new Date()): string {
  const p = jst(at);
  if (!p) return "";
  const thisYear = new Date(now.getTime() + 9 * 3600_000).getUTCFullYear();
  return p.y === thisYear ? `${p.m}月${p.d}日` : `${p.y}年${p.m}月${p.d}日`;
}

function isoDate(at: string): string {
  const t = Date.parse(`${at.replace(" ", "T")}Z`);
  return Number.isNaN(t) ? "" : new Date(t).toISOString();
}

/** 1 分に 500 字で数える。 */
export function readMinutes(chars: number): number {
  return Math.max(1, Math.round(chars / 500));
}

const WEEKDAY = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"];

/** 公演の日付 (YYYY-MM-DD) を「11.29」と「2026 SAT」に分ける。 */
function showDate(date: string | null): { md: string; sub: string } | null {
  const m = date?.match(/^(\d{4})-(\d{2})-(\d{2})$/);
  if (!m) return null;
  const wd = new Date(Date.UTC(Number(m[1]), Number(m[2]) - 1, Number(m[3]))).getUTCDay();
  return { md: `${Number(m[2])}.${m[3]}`, sub: `${m[1]} ${WEEKDAY[wd]}` };
}

function writerPath(publicId: string | null): string | null {
  return publicId && /^[a-z0-9]{1,20}$/.test(publicId) ? `/notes/writers/${publicId}/` : null;
}

function initial(name: string): string {
  return esc([...name.trim()][0] ?? "P");
}

/** 一覧の 1 行。参戦レポで公演があれば、上にチケットの見出しを付ける。 */
function listItem(n: NoteItem, now: Date): string {
  const show = n.show;
  const sd = show ? showDate(show.date) : null;
  const head = show
    ? `<div class="note-row__ticket">${band(show.color)}<div class="note-row__ticket-body"><span class="note-row__kind">${esc(KIND_LABEL[n.kind] ?? "")}${
        show.songCount ? " · セトリ付き" : ""
      }</span><span class="note-row__show">${esc([show.eventName, show.title].filter(Boolean).join(" "))}</span></div>${
        sd ? `<span class="note-row__date">${esc(sd.md)}</span>` : ""
      }</div>`
    : `<span class="note-row__kind note-row__kind--plain">${esc(KIND_LABEL[n.kind] ?? "")}</span>`;
  return `<li><a class="note-row${show ? " note-row--ticket" : ""}" href="/notes/${esc(n.id)}/">${head}<div class="note-row__body"><span class="note-row__title">${esc(n.title)}</span>${
    n.preview ? `<span class="note-row__preview">${esc(n.preview)}</span>` : ""
  }<span class="note-row__meta"><span class="note-mark" aria-hidden="true">${initial(n.author.name)}</span><span class="note-row__author">${esc(n.author.name)}</span><span>${esc(
    dateLabel(n.publishedAt, now)
  )}</span>${likes(n.likeCount, "note-row__likes")}</span></div></a></li>`;
}

function likes(count: number, cls: string): string {
  return `<span class="${cls}" aria-label="いいね ${count}"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M12 20s-7-4.4-7-10a4 4 0 0 1 7-2.6A4 4 0 0 1 19 10c0 5.6-7 10-7 10z"/></svg><span class="num">${count}</span></span>`;
}

function rows(notes: NoteItem[], now: Date): string {
  return `<ol class="note-rows">${notes.map((n) => listItem(n, now)).join("")}</ol>`;
}

const EMPTY = `<div class="note-empty"><p>まだノートはありません。</p><p class="u-muted">アプリの「プロデュース」→「みんな」から書けます。</p></div>`;

export type ListQuery = { sort: "latest" | "popular"; kind: string | null; before: string | null };

/** `/notes/` のクエリを読む。知らない値は既定に倒す。 */
export function listQuery(url: URL): ListQuery {
  const sort = url.searchParams.get("sort") === "popular" ? "popular" : "latest";
  const kind = url.searchParams.get("kind");
  const before = url.searchParams.get("before");
  return { sort, kind: kind && KINDS.includes(kind) ? kind : null, before: sort === "latest" && before && before.length <= 64 ? before : null };
}

function listHref(q: Partial<ListQuery>): string {
  const p = new URLSearchParams();
  if (q.sort === "popular") p.set("sort", "popular");
  if (q.kind) p.set("kind", q.kind);
  if (q.before) p.set("before", q.before);
  const s = p.toString();
  return s ? `/notes/?${s}` : "/notes/";
}

export function listPage(list: NoteList, q: ListQuery, now = new Date()): Page {
  const tabs = (["popular", "latest"] as const)
    .map((s) => {
      const on = q.sort === s;
      return `<a class="note-tabs__tab" href="${esc(listHref({ sort: s, kind: q.kind }))}"${on ? ' aria-current="page"' : ""}>${s === "popular" ? "注目" : "新着"}</a>`;
    })
    .join("");
  const kinds = [null, ...KINDS]
    .map((k) => {
      const on = q.kind === k;
      return `<a class="note-kinds__kind" href="${esc(listHref({ sort: q.sort, kind: k }))}"${on ? ' aria-current="page"' : ""}>${esc(k ? KIND_LABEL[k]! : "すべて")}</a>`;
    })
    .join("");
  const more = list.next ? `<a class="note-more" href="${esc(listHref({ sort: q.sort, kind: q.kind, before: list.next }))}">もっと見る<span class="chevron" aria-hidden="true">›</span></a>` : "";
  const main = `<header class="note-head"><p class="note-head__eyebrow">IM@S NOTE</p><h1 class="note-head__title">ノート</h1><p class="lede">プロデューサーが書いた、ライブの思い出や推しの話。</p></header>
<nav class="note-tabs" aria-label="並び">${tabs}</nav>
<nav class="note-kinds" aria-label="種類">${kinds}</nav>
${list.notes.length ? rows(list.notes, now) : EMPTY}${more}`;
  const plain = !q.kind && q.sort === "latest" && !q.before;
  return {
    head: {
      title: "ノート | アイドルライブDB",
      description: "アイマスのプロデューサーが書いたライブの参戦レポ、推し語り、曲の話。",
      canonical: "/notes/",
      robots: plain ? "index,follow" : "noindex,follow",
    },
    main,
  };
}

export function notePage(r: RenderedNote, siteOrigin: string, now = new Date()): Page {
  const n = r.note;
  const show = n.show;
  const sd = show ? showDate(show.date) : null;
  const showHref = show ? safePath(show.path) : null;
  const ticket = show
    ? `<header class="note-ticket">${band(show.color)}<div class="note-ticket__body"><span class="note-ticket__kind">${esc(KIND_LABEL[n.kind] ?? "")} · この公演の記録から</span>${
        showHref
          ? `<a class="note-ticket__show" href="${esc(showHref)}">${esc([show.eventName, show.title].filter(Boolean).join(" "))}</a>`
          : `<span class="note-ticket__show">${esc([show.eventName, show.title].filter(Boolean).join(" "))}</span>`
      }<span class="note-ticket__sub">${esc([show.venue, show.songCount ? `全${show.songCount}曲` : null].filter(Boolean).join(" · "))}</span></div>${
        sd ? `<div class="note-ticket__date"><span class="note-ticket__md num">${esc(sd.md)}</span><span class="note-ticket__yr">${esc(sd.sub)}</span></div>` : ""
      }</header>`
    : `<p class="note-kind">${esc(KIND_LABEL[n.kind] ?? "")}</p>`;
  const wp = writerPath(n.author.publicId);
  const by = `<span class="note-mark note-mark--lg" aria-hidden="true">${initial(n.author.name)}</span><span class="note-byline__text"><span class="note-byline__name">${esc(
    n.author.name
  )}</span><span class="note-byline__sub"><time datetime="${esc(isoDate(n.publishedAt))}">${esc(dateLabel(n.publishedAt, now))}</time> · ${readMinutes(n.charCount)}分で読めます</span></span>`;
  const byline = wp ? `<a class="note-byline" href="${esc(wp)}">${by}</a>` : `<div class="note-byline">${by}</div>`;
  const url = `${siteOrigin}/notes/${n.id}/`;
  const actions = `<div class="note-actions">${likes(n.likeCount, "note-actions__likes")}<button type="button" class="note-actions__btn" data-note-share data-url="${esc(url)}" data-title="${esc(
    n.title
  )}" aria-label="共有"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M12 3v12"/><path d="M7 8l5-5 5 5"/><path d="M5 13v8h14v-8"/></svg></button></div>`;
  const writer = wp
    ? `<a class="note-writer" href="${esc(wp)}"><span class="note-mark note-mark--xl" aria-hidden="true">${initial(n.author.name)}</span><span class="note-writer__text"><span class="note-writer__name">${esc(
        n.author.name
      )}</span><span class="note-writer__sub">このプロデューサーのノート</span></span><span class="chevron" aria-hidden="true">›</span></a>`
    : "";
  const main = `<article class="note">${ticket}<h1 class="note__title">${esc(n.title)}</h1>${byline}<div class="note-body">${r.html}</div>${actions}${writer}<a class="note-more" href="/notes/">ノートの一覧へ<span class="chevron" aria-hidden="true">›</span></a></article>`;
  const description = (n.preview ?? "").slice(0, 120) || `${n.author.name}さんのノート`;
  return {
    head: {
      title: `${n.title} | ノート | アイドルライブDB`,
      description,
      canonical: `/notes/${n.id}/`,
      robots: "index,follow",
      jsonLd: {
        "@context": "https://schema.org",
        "@type": "BlogPosting",
        headline: n.title,
        datePublished: isoDate(n.publishedAt),
        dateModified: isoDate(n.updatedAt),
        author: { "@type": "Person", name: n.author.name, ...(wp ? { url: `${siteOrigin}${wp}` } : {}) },
        url,
      },
    },
    main,
  };
}

export function writerPage(w: Writer, now = new Date()): Page {
  const { writer } = w;
  const main = `<header class="note-head note-head--writer"><span class="note-mark note-mark--xl" aria-hidden="true">${initial(writer.name)}</span><div><p class="note-head__eyebrow">IM@S NOTE</p><h1 class="note-head__title">${esc(
    writer.name
  )}</h1><p class="note-head__stats"><span><b class="num">${writer.noteCount}</b> ノート</span><span><b class="num">${writer.followerCount}</b> フォロワー</span></p></div></header>
${w.notes.length ? rows(w.notes, now) : EMPTY}<a class="note-more" href="/notes/">ノートの一覧へ<span class="chevron" aria-hidden="true">›</span></a>`;
  return {
    head: {
      title: `${writer.name}のノート | アイドルライブDB`,
      description: `${writer.name}さんが書いたノート ${writer.noteCount} 本。`,
      canonical: `/notes/writers/${writer.publicId}/`,
      robots: writer.noteCount > 0 ? "index,follow" : "noindex,follow",
    },
    main,
  };
}
