// render.ts — ノートの一覧・記事・書き手のページの「中身」(main の中) と <head> の値を組む。
//
// 本文の HTML は API (imas-live-api の WebReader) が Rust の規則で組み、札で埋めたものをそのまま置く。
// ここで組むのは枠 (見出し・書いた人・一覧の行) だけで、文字はすべて esc を通す。
// 形はサイトの部品 (チケット・カード・札・判子・ジャケ) を使い、色は data-theme (themes.css) で当てる。
// style 属性は書かない (CSP の style-src 'self' で捨てられる)。
//
// 読みものとしての作りは note と Pokenote に倣う:
//   - 一覧も記事も、差し込んだ曲のジャケ・アイドルの判子・セトリのジャケで自動の絵 (サムネ) を作る
//   - 記事の頭は 絵 → 題 → いいね → タグ → 書いた人、小見出しが 2 つ以上なら目次
//   - いいねと共有は画面の下に浮かせ、読みながら押せる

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
  author: { name: string; publicId: string | null; handle?: string | null };
  show?: ShowSummary | null;
  cover?: Cover | null;
};

export type CoverTile = { kind: "song" | "idol" | "unit"; title: string; artworkUrl: string | null; themeKey: string | null };
export type Cover = { tiles: CoverTile[]; brand: string | null; themeKey: string | null };

export type NoteList = { notes: NoteItem[]; next: string | null };
export type RenderedNote = { note: NoteItem; html: string };
export type Writer = { writer: { publicId: string; handle?: string | null; name: string; followerCount: number; noteCount: number }; notes: NoteItem[] };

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

function unesc(s: string): string {
  return s.replace(/&(amp|lt|gt|quot|#39|#x27);/g, (_, e: string) => ({ amp: "&", lt: "<", gt: ">", quot: '"', "#39": "'", "#x27": "'" })[e]!);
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

/** 書き手のページ。@ID があれば /notes/@<handle>/、まだ決めていなければ変わらない公開 id の道。 */
export function writerPath(publicId: string | null, handle?: string | null): string | null {
  if (handle && /^[a-z0-9_]{3,20}$/.test(handle)) return `/notes/@${handle}/`;
  return publicId && /^[a-z0-9]{1,20}$/.test(publicId) ? `/notes/writers/${publicId}/` : null;
}

function initial(name: string): string {
  return esc([...name.trim()][0] ?? "P");
}

function showName(show: ShowSummary): string {
  return [show.eventName, show.title].filter(Boolean).join(" ");
}

/** 「3分前」「2日前」。1 週間を越えたら日付。 */
export function relTime(at: string, now = new Date()): string {
  const t = Date.parse(`${at.replace(" ", "T")}Z`);
  if (Number.isNaN(t)) return "";
  const s = Math.max(0, (now.getTime() - t) / 1000);
  if (s < 60) return "たった今";
  if (s < 3600) return `${Math.floor(s / 60)}分前`;
  if (s < 86400) return `${Math.floor(s / 3600)}時間前`;
  if (s < 86400 * 7) return `${Math.floor(s / 86400)}日前`;
  return dateLabel(at, now);
}

const HEART = `<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M12 20s-7-4.4-7-10a4 4 0 0 1 7-2.6A4 4 0 0 1 19 10c0 5.6-7 10-7 10z"/></svg>`;
const SHARE = `<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M12 3v12"/><path d="M7 8l5-5 5 5"/><path d="M5 13v8h14v-8"/></svg>`;

function likes(count: number, cls: string): string {
  return `<span class="${cls}"><span class="u-visually-hidden">いいね</span>${HEART}<span class="num">${count.toLocaleString("ja-JP")}</span></span>`;
}

function crumbs(items: { name: string; path?: string }[]): string {
  return `<nav class="crumbs" aria-label="パンくず"><ol>${items
    .map((c) => (c.path ? `<li><a href="${esc(c.path)}">${esc(c.name)}</a></li>` : `<li><span aria-current="page">${esc(c.name)}</span></li>`))
    .join("")}</ol></nav>`;
}

function safeImg(u: string | null): string | null {
  return u && u.startsWith("https://") ? u : null;
}

/**
 * 自動の絵 (サムネ)。ジャケは 3 列に並べ、アイドル・ユニットは判子。何も無ければ種類の文字を大きく。
 * 参戦レポは下に公演の帯 (日付・公演名) を重ねる。
 */
function coverArt(n: NoteItem, size: "list" | "hero"): string {
  const c = n.cover;
  const tiles = (c?.tiles ?? []).slice(0, 6);
  const themeKey = n.show?.themeKey ?? c?.themeKey ?? null;
  const sd = n.show ? stubDate(n.show.date) : null;
  const band = n.show
    ? `<span class="note-cover__band"><span class="penlight" aria-hidden="true"></span>${sd ? `<span class="num">${esc(sd.short)}</span><span class="note-cover__wd">${sd.bottom}</span>` : ""}<span class="note-cover__show">${esc(showName(n.show))}</span></span>`
    : "";
  if (tiles.length === 0) {
    return `<span class="note-cover note-cover--${size} note-cover--type"${themeAttr(themeKey)} aria-hidden="true"><span class="note-cover__word">${esc(KIND_LABEL[n.kind] ?? "ノート")}</span>${band}</span>`;
  }
  const cells = tiles
    .map((t) => {
      if (t.kind === "song") {
        const img = safeImg(t.artworkUrl);
        return `<span class="note-cover__cell artwork"${themeAttr(t.themeKey)}>${
          img ? `<img src="${esc(img)}" alt="" loading="lazy" decoding="async">` : `<span class="artwork__fallback">${esc(t.title)}</span>`
        }</span>`;
      }
      return `<span class="note-cover__cell note-cover__cell--stamp"${themeAttr(t.themeKey)}><span class="stamp">${esc([...t.title][0] ?? "")}</span><span class="note-cover__name">${esc(t.title)}</span></span>`;
    })
    .join("");
  return `<span class="note-cover note-cover--${size}" data-count="${tiles.length}"${themeAttr(themeKey)} aria-hidden="true"><span class="note-cover__grid">${cells}</span>${band}</span>`;
}

/** 札のタグ (種類・ブランド・公演)。 */
function tags(n: NoteItem, withShow: boolean): string {
  const items = [
    `<span class="badge badge--lead">${esc(KIND_LABEL[n.kind] ?? "ノート")}</span>`,
    n.cover?.brand ? `<span class="badge badge--themed"${themeAttr(n.cover.themeKey)}>${esc(n.cover.brand)}</span>` : "",
    withShow && n.show ? `<span class="badge">${esc(n.show.title)}</span>` : "",
  ].filter(Boolean);
  return `<span class="note-tags">${items.join("")}</span>`;
}

/** 書いた人・いつ・いいね (一覧の下段)。 */
function byline(n: NoteItem, now: Date): string {
  return `<span class="note-item__by"><span class="note-avatar" aria-hidden="true">${initial(n.author.name)}</span><span class="note-item__author">${esc(n.author.name)}</span><span class="note-item__when">${esc(
    relTime(n.publishedAt, now)
  )}</span>${likes(n.likeCount, "note-likes")}</span>`;
}

/** 一覧の 1 件。絵 → 題 → タグ → 書いた人 (Pokenote の一覧と同じ並び)。 */
function listItem(n: NoteItem, now: Date): string {
  return `<li><a class="note-item card" href="/notes/${esc(n.id)}/">${coverArt(n, "list")}<span class="note-item__body"><span class="note-item__title u-underline-hover">${esc(n.title)}</span>${tags(
    n,
    true
  )}${byline(n, now)}</span></a></li>`;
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

/** 本文の小見出しに id を振り、目次を作る。2 つ未満なら目次は出さない。 */
export function withToc(html: string): { html: string; toc: string } {
  const heads: string[] = [];
  const out = html.replace(/<h2>([\s\S]*?)<\/h2>/g, (_, inner: string) => {
    heads.push(inner);
    return `<h2 class="article-page__h" id="h${heads.length}">${inner}</h2>`;
  });
  if (heads.length < 2) return { html: out, toc: "" };
  const items = heads.map((h, i) => `<li><a href="#h${i + 1}">${h}</a></li>`).join("");
  // 目次は用語辞典の記事ページと同じ部品 (狭い画面は本文の前、広い画面は右に寄せて追いかける)。
  return { html: out, toc: `<nav class="article-page__toc" aria-label="目次"><p class="article-page__toc-title">目次</p><ol>${items}</ol></nav>` };
}

/**
 * 本文のタグ・言葉へのリンク (`<a data-ref="song_tag:id">`) に、ビルドが書き出した行き先表で道を付ける。
 * ページの無いものは文字だけにする。道は表のもの (自分のサイトの道) しか入れない。
 */
export function resolveRefs(html: string, links: Record<string, string>): string {
  return html.replace(/<a data-ref="([^"]*)">([\s\S]*?)<\/a>/g, (_, ref: string, text: string) => {
    const path = safePath(links[unesc(ref)] ?? null);
    return path ? `<a href="${esc(path)}">${text}</a>` : text;
  });
}

export function notePage(r: RenderedNote, siteOrigin: string, now = new Date(), links: Record<string, string> = {}): Page {
  const n = r.note;
  const show = n.show;
  const sd = show ? stubDate(show.date) : null;
  const showHref = show ? safePath(show.path) : null;
  const wp = writerPath(n.author.publicId, n.author.handle);

  const author = `<span class="note-avatar note-avatar--md" aria-hidden="true">${initial(n.author.name)}</span><span class="note-byline__text"><span class="note-byline__name">${esc(
    n.author.name
  )}</span><span class="note-byline__sub"><time datetime="${esc(isoDate(n.publishedAt))}">${esc(dateLabel(n.publishedAt, now))}</time> · ${readMinutes(n.charCount)}分で読めます</span></span>`;
  const by = wp ? `<a class="note-byline" href="${esc(wp)}">${author}</a>` : `<div class="note-byline">${author}</div>`;

  // 公演の記録から書いたノートは、本文の前にその公演のチケット (押すと公演ページ)。半券に曲数。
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

  const { html, toc } = withToc(resolveRefs(r.html, links));
  const url = `${siteOrigin}/notes/${n.id}/`;
  const shareBtn = `<button type="button" class="note-bar__btn" data-note-share data-url="${esc(url)}" data-title="${esc(n.title)}" aria-label="共有">${SHARE}</button>`;
  // 画面の下に浮かぶ いいね / 共有 (note の浮いた帯と同じ)。いいねはアプリから。
  const bar = `<div class="note-bar">${likes(n.likeCount, "note-bar__likes")}<span class="note-bar__hint">いいねはアプリから</span>${shareBtn}</div>`;
  const writer = wp
    ? `<a class="entry-card note-writer" href="${esc(wp)}"><span class="note-avatar note-avatar--lg" aria-hidden="true">${initial(n.author.name)}</span><span class="entry-card__body"><span class="entry-card__title u-underline-hover">${esc(
        n.author.name
      )}</span><span class="entry-card__preview">このプロデューサーのノートを読む</span></span><span class="chevron" aria-hidden="true">›</span></a>`
    : "";

  const main = `<article class="note">${crumbs([{ name: "ホーム", path: "/" }, { name: "ノート", path: "/notes/" }, { name: KIND_LABEL[n.kind] ?? "ノート" }])}${coverArt(
    n,
    "hero"
  )}<header class="note-head"><h1 class="note__title">${esc(n.title)}</h1>${likes(n.likeCount, "note-head__likes")}${tags(n, false)}${by}</header>${ticket}<div class="article-page__main${toc ? " article-page__main--toc" : ""}">${toc}<div class="note-body article-page__body">${html}</div></div>${tags(
    n,
    true
  )}${bar}${writer}<a class="note-more" href="/notes/"><span class="u-underline-hover">ノートの一覧へ</span><span class="chevron" aria-hidden="true">›</span></a></article>`;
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
    theme: theme(show?.themeKey ?? n.cover?.themeKey),
  };
}

export function writerPage(w: Writer, now = new Date()): Page {
  const { writer } = w;
  const main = `<div class="list-body"><div class="list-head">${crumbs([{ name: "ホーム", path: "/" }, { name: "ノート", path: "/notes/" }, { name: writer.name }])}<div class="note-writer-head"><span class="note-avatar note-avatar--xl" aria-hidden="true">${initial(
    writer.name
  )}</span><div class="list-head__title"><h1>${esc(writer.name)}</h1>${
    writer.handle && /^[a-z0-9_]{3,20}$/.test(writer.handle) ? `<p class="note-writer-head__handle">@${writer.handle}</p>` : ""
  }</div><p class="note-writer-head__stats"><span><b class="num num--medium">${writer.noteCount}</b><span class="num__unit">ノート</span></span><span><b class="num num--medium">${
    writer.followerCount
  }</b><span class="num__unit">フォロワー</span></span></p></div></div>
${w.notes.length ? rows(w.notes, now) : EMPTY}<a class="note-more" href="/notes/"><span class="u-underline-hover">ノートの一覧へ</span><span class="chevron" aria-hidden="true">›</span></a></div>`;
  return {
    head: {
      title: `${writer.name}のノート | アイドルライブDB`,
      description: `${writer.name}さんが書いたノート ${writer.noteCount} 本。`,
      canonical: writerPath(writer.publicId, writer.handle) ?? `/notes/writers/${writer.publicId}/`,
      robots: writer.noteCount > 0 ? "index,follow" : "noindex,follow",
    },
    main,
  };
}
