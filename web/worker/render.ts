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
  themeKey?: string | null;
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

/** body の data-theme (公演のブランド色。帯・ペンライトの色になる)。 */
export type Page = { head: Head; main: string; theme?: string };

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

/** themes.css のキー (`brand:ml` など) だけ通す。 */
export function theme(k: string | null | undefined): string | undefined {
  return k && /^(neutral|[a-z]+:[A-Za-z0-9_-]{1,80})$/.test(k) ? k : undefined;
}
const themeAttr = (k: string | null | undefined) => (theme(k) ? ` data-theme="${theme(k)}"` : "");

function safePath(p: string | null | undefined): string | null {
  return p && p.startsWith("/") && !p.startsWith("//") ? p : null;
}

/** D1 の `YYYY-MM-DD HH:MM:SS` (UTC) を日本時間の年月日にする。 */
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

const MONTH = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"];
const WEEKDAY = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"];

/** 公演の日付 (YYYY-MM-DD) を半券の 3 段と読み上げにする。 */
function stubDate(date: string | null): { top: string; big: string; bottom: string; spoken: string; short: string } | null {
  const m = date?.match(/^(\d{4})-(\d{2})-(\d{2})$/);
  if (!m) return null;
  const [y, mo, d] = [Number(m[1]), Number(m[2]), Number(m[3])];
  const wd = new Date(Date.UTC(y, mo - 1, d)).getUTCDay();
  return { top: MONTH[mo - 1]!, big: m[3]!, bottom: WEEKDAY[wd]!, spoken: `${y}年${mo}月${d}日`, short: `${mo}/${d}` };
}

function writerPath(publicId: string | null): string | null {
  return publicId && /^[a-z0-9]{1,20}$/.test(publicId) ? `/notes/writers/${publicId}/` : null;
}

function initial(name: string): string {
  return esc([...name.trim()][0] ?? "P");
}

function showName(show: ShowSummary): string {
  return [show.eventName, show.title].filter(Boolean).join(" ");
}

const HEART = `<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M12 20s-7-4.4-7-10a4 4 0 0 1 7-2.6A4 4 0 0 1 19 10c0 5.6-7 10-7 10z"/></svg>`;

function likes(count: number, cls: string): string {
  return `<span class="${cls}"><span class="u-visually-hidden">いいね</span>${HEART}<span class="num">${count.toLocaleString("ja-JP")}</span></span>`;
}

function crumbs(items: { name: string; path?: string }[]): string {
  return `<nav class="crumbs" aria-label="パンくず"><ol>${items
    .map((c) => (c.path ? `<li><a href="${esc(c.path)}">${esc(c.name)}</a></li>` : `<li><span aria-current="page">${esc(c.name)}</span></li>`))
    .join("")}</ol></nav>`;
}

/** 書いた人・日付・いいね (一覧の行の下段)。 */
function byline(n: NoteItem, now: Date): string {
  return `<span class="note-item__by"><span class="note-avatar" aria-hidden="true">${initial(n.author.name)}</span><span class="note-item__author">${esc(n.author.name)}</span><span aria-hidden="true">·</span><span>${esc(
    dateLabel(n.publishedAt, now)
  )}</span>${likes(n.likeCount, "note-likes")}</span>`;
}

/**
 * 一覧の 1 件。参戦レポで公演があれば紙のチケット (トップの「次のライブ」と同じ部品) にし、
 * 右の半券に公演の日付を置く。そうでなければカード。
 */
function listItem(n: NoteItem, now: Date): string {
  const href = `/notes/${esc(n.id)}/`;
  const kind = esc(KIND_LABEL[n.kind] ?? "");
  const show = n.show;
  const sd = show ? stubDate(show.date) : null;
  if (show) {
    return `<li class="ticket-wrap"><a class="ticket${sd ? "" : " ticket--plain"}"${themeAttr(show.themeKey)} href="${href}"><span class="ticket__main"><span class="ticket__label"><span class="penlight" aria-hidden="true"></span><span>${kind} · ${esc(
      showName(show)
    )}</span></span><span class="ticket__title">${esc(n.title)}</span>${n.preview ? `<span class="ticket__meta u-clamp2">${esc(n.preview)}</span>` : ""}${byline(n, now)}</span>${
      sd
        ? `<span class="ticket__stub"><span class="u-visually-hidden">${esc(sd.spoken)}</span><span class="ticket__unit" aria-hidden="true">${sd.top}</span><b class="num num--countdown" aria-hidden="true">${sd.big}</b><span class="ticket__unit" aria-hidden="true">${sd.bottom}</span></span>`
        : ""
    }</a></li>`;
  }
  return `<li><a class="note-item card" href="${href}"><span class="ticket__label">${kind}</span><span class="ticket__title u-underline-hover">${esc(n.title)}</span>${
    n.preview ? `<span class="ticket__meta u-clamp2">${esc(n.preview)}</span>` : ""
  }${byline(n, now)}</a></li>`;
}

function rows(notes: NoteItem[], now: Date): string {
  return `<ol class="note-list">${notes.map((n) => listItem(n, now)).join("")}</ol>`;
}

const EMPTY = `<div class="empty"><svg class="empty__glyph" width="40" height="40" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M6 3h9l4 4v14H6z"/><path d="M14 3v5h5"/><path d="M9 13h7M9 17h5"/></svg><p class="empty__title">まだノートはありません</p><p class="empty__body u-muted">アプリの「プロデュース」→「みんな」から書けます。</p></div>`;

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

const cur = (on: boolean) => (on ? ' aria-current="page"' : "");

export function listPage(list: NoteList, q: ListQuery, now = new Date()): Page {
  const kinds = [null, ...KINDS]
    .map((k) => `<a href="${esc(listHref({ sort: q.sort, kind: k }))}"${cur(q.kind === k)}>${esc(k ? KIND_LABEL[k]! : "すべて")}</a>`)
    .join("");
  const sorts = (["latest", "popular"] as const)
    .map((s) => `<a href="${esc(listHref({ sort: s, kind: q.kind }))}"${cur(q.sort === s)}>${s === "popular" ? "注目" : "新着"}</a>`)
    .join("");
  const more = list.next
    ? `<a class="note-more" href="${esc(listHref({ sort: q.sort, kind: q.kind, before: list.next }))}"><span class="u-underline-hover">もっと見る</span><span class="chevron" aria-hidden="true">›</span></a>`
    : "";
  const main = `<div class="list-body"><div class="list-head">${crumbs([{ name: "ホーム", path: "/" }, { name: "ノート" }])}<div class="list-head__title"><h1>ノート</h1></div><div class="list-head__filters"><nav class="segmented" aria-label="種類">${kinds}</nav></div><p class="lede note-lede">プロデューサーが書いた参戦レポや推し語り。<span class="note-sorts" role="group" aria-label="並び">${sorts}</span></p></div>
${list.notes.length ? rows(list.notes, now) : EMPTY}${more}</div>`;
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
  const sd = show ? stubDate(show.date) : null;
  const showHref = show ? safePath(show.path) : null;
  const wp = writerPath(n.author.publicId);
  const kind = esc(KIND_LABEL[n.kind] ?? "");

  const author = `<span class="note-avatar note-avatar--md" aria-hidden="true">${initial(n.author.name)}</span><span class="note-byline__text"><span class="note-byline__name">${esc(
    n.author.name
  )}</span><span class="note-byline__sub"><time datetime="${esc(isoDate(n.publishedAt))}">${esc(dateLabel(n.publishedAt, now))}</time> · ${readMinutes(n.charCount)}分で読めます</span></span>`;
  const by = wp ? `<a class="note-byline" href="${esc(wp)}">${author}</a>` : `<div class="note-byline">${author}</div>`;

  // 公演の記録から書いたノートは、頭にその公演のチケット (押すと公演ページ)。半券に曲数。
  const ticket =
    show && showHref
      ? `<div class="ticket-wrap note-show"><a class="ticket${show.songCount ? "" : " ticket--plain"}"${themeAttr(show.themeKey)} href="${esc(
          showHref
        )}"><span class="ticket__main"><span class="ticket__label"><span class="penlight" aria-hidden="true"></span><span>この公演のレポ</span></span><span class="ticket__title">${esc(showName(show))}</span><span class="ticket__meta">${
          sd ? `<span class="num">${esc(sd.short)} (${sd.bottom})</span>` : ""
        }${sd && show.venue ? " · " : ""}${show.venue ? esc(show.venue) : ""}</span></span>${
          show.songCount
            ? `<span class="ticket__stub"><span class="ticket__unit">全</span><b class="num num--countdown">${show.songCount}</b><span class="ticket__unit">曲</span></span>`
            : ""
        }</a></div>`
      : "";

  const url = `${siteOrigin}/notes/${n.id}/`;
  const actions = `<div class="note-actions">${likes(n.likeCount, "note-actions__likes")}<button type="button" class="note-actions__btn" data-note-share data-url="${esc(url)}" data-title="${esc(
    n.title
  )}" aria-label="共有"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M12 3v12"/><path d="M7 8l5-5 5 5"/><path d="M5 13v8h14v-8"/></svg></button></div>`;
  const writer = wp
    ? `<a class="entry-card note-writer" href="${esc(wp)}"><span class="note-avatar note-avatar--lg" aria-hidden="true">${initial(n.author.name)}</span><span class="entry-card__body"><span class="entry-card__title u-underline-hover">${esc(
        n.author.name
      )}</span><span class="entry-card__preview">このプロデューサーのノートを読む</span></span><span class="chevron" aria-hidden="true">›</span></a>`
    : "";

  const main = `<article class="note">${crumbs([{ name: "ホーム", path: "/" }, { name: "ノート", path: "/notes/" }, { name: KIND_LABEL[n.kind] ?? "ノート" }])}<header class="dhead note-head"><div class="dhead__body"><p class="note-kicker">${kind}</p><div class="dhead__titlerow"><span class="lead-bar" aria-hidden="true"></span><h1 class="dhead__title note__title">${esc(
    n.title
  )}</h1></div>${by}</div></header>${ticket}<div class="note-body">${r.html}</div>${actions}${writer}<a class="note-more" href="/notes/"><span class="u-underline-hover">ノートの一覧へ</span><span class="chevron" aria-hidden="true">›</span></a></article>`;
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
    theme: theme(show?.themeKey),
  };
}

export function writerPage(w: Writer, now = new Date()): Page {
  const { writer } = w;
  const main = `<div class="list-body"><div class="list-head">${crumbs([{ name: "ホーム", path: "/" }, { name: "ノート", path: "/notes/" }, { name: writer.name }])}<div class="note-writer-head"><span class="note-avatar note-avatar--xl" aria-hidden="true">${initial(
    writer.name
  )}</span><div class="list-head__title"><h1>${esc(writer.name)}</h1></div><p class="note-writer-head__stats"><span><b class="num num--medium">${writer.noteCount}</b><span class="num__unit">ノート</span></span><span><b class="num num--medium">${
    writer.followerCount
  }</b><span class="num__unit">フォロワー</span></span></p></div></div>
${w.notes.length ? rows(w.notes, now) : EMPTY}<a class="note-more" href="/notes/"><span class="u-underline-hover">ノートの一覧へ</span><span class="chevron" aria-hidden="true">›</span></a></div>`;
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
