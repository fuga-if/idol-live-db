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
  id?: string;
  title: string;
  eventName: string | null;
  /** 公演名の「DAY1」(無ければ null。古い札には無い)。 */
  day?: string | null;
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
  /** 付けた公演 (古い順)。同じライブの DAY1・DAY2 などを 1 本に書ける。 */
  showIds?: string[];
  likeCount: number;
  publishedAt: string;
  updatedAt: string;
  author: { name: string; publicId: string | null; handle?: string | null; avatarUrl?: string | null };
  show?: ShowSummary | null;
  /** 付けた公演の札 (古い順)。古い API は show だけ。 */
  shows?: ShowSummary[] | null;
  cover?: Cover | null;
};

export type CoverTile = { kind: "song" | "idol" | "unit"; title: string; artworkUrl: string | null; themeKey: string | null };
export type Cover = { tiles: CoverTile[]; brand: string | null; themeKey: string | null };

export type NoteList = { notes: NoteItem[]; next: string | null };
export type RenderedNote = { note: NoteItem; html: string };
export type Writer = { writer: { publicId: string; handle?: string | null; name: string; avatarUrl?: string | null; followerCount: number; noteCount: number }; notes: NoteItem[] };

export type Head = {
  title: string;
  description: string;
  /** サイト内の絶対パス。 */
  canonical: string;
  robots: "index,follow" | "noindex,follow";
  /** 共有画像のサイト内の道 (無ければサイト共通の画像)。 */
  ogImage?: string;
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

/** 共有画像の道 (worker/og.ts が組む)。版 (更新日時) を付けて、書き直したら X などが取り直すようにする。 */
/** 共有画像の絵柄の版。worker/og.ts の見た目を変えたら 1 つ上げる (エッジと X の写しを取り直させる)。 */
const OG_REV = "2";

export function ogPath(n: Pick<NoteItem, "id" | "updatedAt">): string {
  const d = n.updatedAt.replace(/\D/g, "");
  const v = d ? `${d}${OG_REV}` : "";
  return `/notes/${n.id}/og.png${v ? `?v=${v}` : ""}`;
}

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
export function stubDate(date: string | null): { top: string; big: string; bottom: string; spoken: string; short: string } | null {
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

/**
 * 書き手のプロフィール画像の道。API は https://<サイト>/notes/avatars/<file> で返すので、道だけを使う
 * (別のドメインで開いても自分のオリジンから読む。CSP の img-src は 'self')。形が違えば null (頭文字に倒す)。
 */
export function avatarPath(url: string | null | undefined): string | null {
  if (!url) return null;
  // Google でログインした人の写真 (自分で上げていない人の初期表示)。そのホストの https だけ。
  if (url && /^https:\/\/lh3\.googleusercontent\.com\/[A-Za-z0-9_\-\/=.]{1,500}$/.test(url)) return url;
  const m = url.match(/^(?:https:\/\/[a-z0-9.-]+)?(\/notes\/avatars\/[a-z0-9]{16}\.(?:jpg|png|webp))$/);
  return m ? m[1]! : null;
}

/** 書き手の丸。画像があれば画像、無ければ名前の頭文字。 */
function avatar(name: string, url: string | null | undefined, size = ""): string {
  const path = avatarPath(url);
  const cls = `note-avatar${size ? ` note-avatar--${size}` : ""}${path ? " note-avatar--photo" : ""}`;
  return `<span class="${cls}" aria-hidden="true">${path ? `<img src="${esc(path)}" alt="" loading="lazy" decoding="async" referrerpolicy="no-referrer">` : initial(name)}</span>`;
}

function showName(show: ShowSummary): string {
  return [show.eventName, show.title].filter(Boolean).join(" ");
}

/** 付けた公演 (古い順)。 */
function attached(n: NoteItem): ShowSummary[] {
  return n.shows?.length ? n.shows : n.show ? [n.show] : [];
}

/**
 * 付けた公演の 1 行の呼び名。1 公演ならその公演、同じライブの公演はライブ名 + 「DAY1・DAY2」
 * (DAY が揃わなければ「2 公演」。アプリと年の振り返りと同じ言い方。規則の本体は imas-core の shows_group_title)。
 */
export function showsName(shows: ShowSummary[]): string {
  if (shows.length <= 1) return shows[0] ? showName(shows[0]) : "";
  const event = shows[0]!.eventName;
  if (!event || shows.some((s) => s.eventName !== event)) return shows.map(showName).join(" / ");
  const days = shows.map((s) => s.day).filter((d): d is string => Boolean(d));
  return `${event} ${days.length === shows.length && new Set(days).size === days.length ? days.join("・") : `${shows.length} 公演`}`;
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
  const shows = attached(n);
  const first = shows[0];
  const themeKey = first?.themeKey ?? c?.themeKey ?? null;
  const sd = first ? stubDate(first.date) : null;
  const band = first
    ? `<span class="note-cover__band"><span class="penlight" aria-hidden="true"></span>${sd ? `<span class="num">${esc(sd.short)}</span><span class="note-cover__wd">${sd.bottom}</span>` : ""}<span class="note-cover__show">${esc(showsName(shows))}</span></span>`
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

/** 一覧の種類・ブランド。札にせず小さな文字で。 */
function quietMeta(n: NoteItem): string {
  const words = [KIND_LABEL[n.kind] ?? "ノート", n.cover?.brand].filter((w): w is string => Boolean(w));
  return `<span class="note-item__meta">${words.map(esc).join(" · ")}</span>`;
}

/** 記事の終わりのタグ。札にせず、小さな文字の # の並び。 */
function quietTags(n: NoteItem): string {
  const words = [KIND_LABEL[n.kind] ?? "ノート", n.cover?.brand, ...attached(n).map((s) => s.title)].filter((w): w is string => Boolean(w));
  return `<p class="note-hashtags">${words.map((w) => `<span>#${esc(w)}</span>`).join("")}</p>`;
}


/** 書いた人・いつ・いいね (一覧の下段)。 */
function byline(n: NoteItem, now: Date): string {
  return `<span class="note-item__by">${avatar(n.author.name, n.author.avatarUrl)}<span class="note-item__author">${esc(n.author.name)}</span><span class="note-item__when">${esc(
    relTime(n.publishedAt, now)
  )}</span>${likes(n.likeCount, "note-likes")}</span>`;
}

/** 一覧の 1 件。絵 → 題 → タグ → 書いた人 (Pokenote の一覧と同じ並び)。 */
function listItem(n: NoteItem, now: Date): string {
  return `<li><a class="note-item card" href="/notes/${esc(n.id)}/">${coverArt(n, "list")}<span class="note-item__body"><span class="note-item__title u-underline-hover">${esc(n.title)}</span>${quietMeta(n)}${byline(n, now)}</span></a></li>`;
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
  const main = `<div class="list-body"><div class="list-head">${crumbs([{ name: "ホーム", path: "/" }, { name: "ノート" }])}<div class="list-head__title note-head"><h1>ノート</h1><a class="note-write-link" href="/notes/write/${q.kind ? `?kind=${esc(q.kind)}` : ""}"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 20h4L19 9l-4-4L4 16zM14 6l4 4"/></svg>書く</a></div><div class="list-head__filters"><nav class="segmented" aria-label="種類">${kinds}</nav></div><p class="lede note-lede">プロデューサーが書いた参戦レポや推し語り。<span class="note-sorts" role="group" aria-label="並び">${sorts}</span></p></div>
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

/**
 * 本文の一番上の段の見出し (`<h2>`、ノートの大見出しは `<h2 class="h-large">`) に id を振り、目次を作る。
 * 2 つ未満なら目次は出さない。大見出しのある本文の小見出し (`<h3>`) は目次に入れない。
 */
export function withToc(html: string): { html: string; toc: string } {
  const heads: string[] = [];
  const out = html.replace(/<h2( class="h-large")?>([\s\S]*?)<\/h2>/g, (_, large: string | undefined, inner: string) => {
    heads.push(inner);
    return `<h2 class="article-page__h${large ? " h-large" : ""}" id="h${heads.length}">${inner}</h2>`;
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
  const shows = attached(n);
  const wp = writerPath(n.author.publicId, n.author.handle);

  const author = `${avatar(n.author.name, n.author.avatarUrl, "md")}<span class="note-byline__text"><span class="note-byline__name">${esc(
    n.author.name
  )}</span><span class="note-byline__sub"><time datetime="${esc(isoDate(n.publishedAt))}">${esc(dateLabel(n.publishedAt, now))}</time> · ${readMinutes(n.charCount)}分で読めます</span></span>`;
  const by = wp ? `<a class="note-byline" href="${esc(wp)}">${author}</a>` : `<div class="note-byline">${author}</div>`;

  // 公演の記録から書いたノートは、本文の前にその公演への静かな 1 枚 (押すと公演ページ)。
  // 同じライブの DAY1・DAY2 をまとめたレポは公演ごとに 1 枚ずつ重ね、ラベルは最初の 1 枚にだけ。
  const tickets = shows.flatMap((show, i) => {
    const href = safePath(show.path);
    if (!href) return [];
    const sd = stubDate(show.date);
    const label = i === 0 ? `<span class="note-showref__label">${shows.length > 1 ? `${shows.length} 公演のレポ` : "この公演のレポ"}</span>` : "";
    return [
      `<a class="note-showref" href="${esc(href)}">${label}<span class="note-showref__title">${esc(showName(show))}</span><span class="note-showref__meta">${[
        sd ? `${sd.short} (${sd.bottom})` : "",
        show.venue ?? "",
        show.songCount ? `全${show.songCount}曲` : "",
      ]
        .filter(Boolean)
        .map(esc)
        .join(" · ")}</span></a>`,
    ];
  });
  const ticket = tickets.length > 1 ? `<div class="note-showrefs">${tickets.join("")}</div>` : (tickets[0] ?? "");

  const { html, toc } = withToc(resolveRefs(r.html, links));
  const url = `${siteOrigin}/notes/${n.id}/`;
  const shareBtn = `<button type="button" class="note-bar__btn" data-note-share data-url="${esc(url)}" data-title="${esc(n.title)}" aria-label="共有">${SHARE}</button>`;
  // 画面の下に浮かぶ いいね / 共有 (note の浮いた帯と同じ)。いいねはアプリから。
  const bar = `<div class="note-bar">${likes(n.likeCount, "note-bar__likes")}<span class="note-bar__hint">いいねはアプリから</span>${shareBtn}</div>`;
  const writer = wp
    ? `<a class="entry-card note-writer" href="${esc(wp)}">${avatar(n.author.name, n.author.avatarUrl, "lg")}<span class="entry-card__body"><span class="entry-card__title u-underline-hover">${esc(
        n.author.name
      )}</span><span class="entry-card__preview">このプロデューサーのノートを読む</span></span><span class="chevron" aria-hidden="true">›</span></a>`
    : "";

  const main = `<article class="note">${crumbs([{ name: "ホーム", path: "/" }, { name: "ノート", path: "/notes/" }, { name: KIND_LABEL[n.kind] ?? "ノート" }])}<header class="note-head"><p class="note-head__kind">${esc(KIND_LABEL[n.kind] ?? "ノート")}</p><h1 class="note__title">${esc(n.title)}</h1>${by}</header>${ticket}<div class="article-page__main${toc ? " article-page__main--toc" : ""}">${toc}<div class="note-body article-page__body">${html}</div></div>${quietTags(n)}${bar}${writer}<a class="note-more" href="/notes/"><span class="u-underline-hover">ノートの一覧へ</span><span class="chevron" aria-hidden="true">›</span></a><p class="note-report">ノートの著作権は書いた人に残ります。文章や画像の無断転載など、このノートで権利を侵害されたと考える方は、お名前・連絡先・問題の箇所・侵害された権利と理由を書いて <a href="mailto:info@fugaapp.site?subject=${encodeURIComponent(`ノートについて (${n.id})`)}">info@fugaapp.site</a> へお知らせください。確かめて速やかに非公開にします。アプリをお使いの方は、ノートの一覧の長押しから通報できます。</p></article>`;
  const description = (n.preview ?? "").slice(0, 120) || `${n.author.name}さんのノート`;
  return {
    head: {
      title: `${n.title} | ノート | アイドルライブDB`,
      description,
      canonical: `/notes/${n.id}/`,
      robots: "index,follow",
      ogImage: ogPath(n),
      jsonLd: {
        "@context": "https://schema.org",
        "@type": "BlogPosting",
        headline: n.title,
        datePublished: isoDate(n.publishedAt),
        dateModified: isoDate(n.updatedAt),
        author: { "@type": "Person", name: n.author.name, ...(wp ? { url: `${siteOrigin}${wp}` } : {}) },
        url,
        image: `${siteOrigin}${ogPath(n)}`,
      },
    },
    main,
    theme: theme(shows[0]?.themeKey ?? n.cover?.themeKey),
  };
}

export function writerPage(w: Writer, now = new Date()): Page {
  const { writer } = w;
  const main = `<div class="list-body"><div class="list-head">${crumbs([{ name: "ホーム", path: "/" }, { name: "ノート", path: "/notes/" }, { name: writer.name }])}<div class="note-writer-head">${avatar(writer.name, writer.avatarUrl, "xl")}<div class="list-head__title"><h1>${esc(writer.name)}</h1>${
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

const LOGIN_ERRORS: Record<string, string> = {
  expired: "時間がたったので、もう一度お試しください。",
  cancelled: "ログインを取りやめました。",
  mismatch: "ログインを確かめられませんでした。もう一度お試しください。",
  rejected: "ログインできませんでした。",
  busy: "混みあっています。少し時間をおいてお試しください。",
  unavailable: "いまはログインできません。",
};

/** ログイン。アプリと同じアカウントで入る (同じ @ID・同じノート)。 */
export function loginPage(next: string, error: string | null, providers: { apple: boolean; google: boolean }): Page {
  const q = `?next=${encodeURIComponent(next)}`;
  const buttons = [
    providers.apple ? `<a class="note-auth__btn" href="/notes/auth/apple/start${esc(q)}"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M16.4 12.6c0-2.4 2-3.6 2.1-3.7-1.1-1.7-2.9-1.9-3.5-1.9-1.5-.2-2.9.9-3.7.9-.8 0-1.9-.9-3.2-.8-1.6 0-3.2 1-4 2.5-1.7 3-.4 7.4 1.2 9.8.8 1.2 1.8 2.5 3 2.4 1.2 0 1.7-.8 3.1-.8 1.5 0 1.9.8 3.2.8 1.3 0 2.2-1.2 3-2.4.9-1.4 1.3-2.7 1.3-2.8 0 0-2.5-1-2.5-4zM14 5.4c.7-.8 1.1-1.9 1-3-1 0-2.1.7-2.8 1.5-.6.7-1.2 1.8-1 2.9 1.1.1 2.1-.6 2.8-1.4z"/></svg>Apple でログイン</a>` : "",
    providers.google ? `<a class="note-auth__btn" href="/notes/auth/google/start${esc(q)}"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M21.6 12.2c0-.7-.1-1.4-.2-2H12v3.8h5.4a4.6 4.6 0 0 1-2 3v2.5h3.2c1.9-1.7 3-4.3 3-7.3z"/><path d="M12 22c2.7 0 5-.9 6.6-2.4l-3.2-2.5c-.9.6-2 1-3.4 1-2.6 0-4.8-1.8-5.6-4.1H3.1v2.6A10 10 0 0 0 12 22z"/><path d="M6.4 14c-.2-.6-.3-1.3-.3-2s.1-1.4.3-2V7.4H3.1a10 10 0 0 0 0 9.2L6.4 14z"/><path d="M12 5.9c1.5 0 2.8.5 3.8 1.5l2.9-2.9A10 10 0 0 0 3.1 7.4L6.4 10c.8-2.3 3-4.1 5.6-4.1z"/></svg>Google でログイン</a>` : "",
  ].join("");
  const collection = next === "/collection/";
  const main = `<section class="note-auth"><h1 class="note-auth__title">${collection ? "ログイン" : "ノートを書く"}</h1><p class="note-auth__lead">${
    collection ? "アプリと同じアカウントでログインすると、アプリで記録した参加がそのまま使えます。" : "アプリと同じアカウントでログインすると、アプリで書いたノートや @ID がそのまま使えます。"
  }</p>${
    error ? `<p class="note-auth__error" role="alert">${esc(LOGIN_ERRORS[error] ?? LOGIN_ERRORS.rejected!)}</p>` : ""
  }<div class="note-auth__btns">${buttons || `<p class="note-auth__lead">いまは Web からログインできません。</p>`}</div><p class="note-auth__fine">ログインすると<a href="/about/">利用規約</a>に同意したものとみなします。ログインの情報はこのサイトの中だけで使います。</p></section>`;
  return { head: { title: "ログイン | ノート | アイドルライブDB", description: "", canonical: "/notes/login/", robots: "noindex,follow" }, main };
}

const HANDLE_ERRORS: Record<string, string> = {
  format: "英小文字・数字・_ で 3〜20 文字にしてください。",
  reserved: "この @ID は使えません。",
  taken: "この @ID はほかの人が使っています。",
  busy: "少し時間をおいてお試しください。",
  expired: "ログインし直してください。",
  unavailable: "いまは決められません。",
};

/** はじめてのログインのあとに @ID を決める。 */
export function welcomePage(next: string, error: string | null, handle: string): Page {
  const main = `<section class="note-auth"><h1 class="note-auth__title">@ID を決める</h1><p class="note-auth__lead">ノートの書き手の名前の下に出る ID です。ページの道にもなります（/notes/@ID/）。あとから 1 回はすぐ変えられ、そのあとは 30 日に 1 回変えられます。</p>${
    error ? `<p class="note-auth__error" role="alert">${esc(HANDLE_ERRORS[error] ?? HANDLE_ERRORS.unavailable!)}</p>` : ""
  }<form class="note-auth__form" method="post" action="/notes/auth/handle"><label class="note-auth__field"><span aria-hidden="true">@</span><input name="handle" value="${esc(handle)}" required minlength="3" maxlength="20" pattern="[a-z0-9_]{3,20}" autocomplete="off" autocapitalize="off" spellcheck="false" placeholder="shiori_p" aria-label="@ID"></label><input type="hidden" name="next" value="${esc(next)}"><button class="note-auth__btn note-auth__btn--ink" type="submit">決める</button></form></section>`;
  return { head: { title: "@ID を決める | ノート | アイドルライブDB", description: "", canonical: "/notes/welcome/", robots: "noindex,follow" }, main };
}

/** 自分の下書き (GET /me/note-drafts の 1 件)。head は本文の頭 (Markdown のまま 200 字)。 */
export type MyDraft = { id: string; noteId: string | null; kind: string; title: string; head: string; updatedAt: string };
/** 自分が公開したブログ (GET /me/notes の 1 件)。伏せられたもの (hidden) も入る。 */
export type MyNote = NoteItem & { status: string };

/** 下書きの頭の Markdown を、一覧の 1 行に読める文にする (差し込み・記号を落とす)。 */
export function draftPreview(md: string): string {
  return md
    .replace(/^:::.*$/gm, " ")
    .replace(/::[a-z_]+\[[^\]]*\](\{[^}]*\})?/g, " ")
    .replace(/!?\[([^\]]*)\]\([^)]*\)/g, "$1")
    .replace(/^\s{0,3}(#{1,6}|>|[-*+]|\d+\.)\s+/gm, "")
    .replace(/[*_~`]+/g, "")
    .replace(/\s+/g, " ")
    .trim()
    .slice(0, 90);
}

const PEN = `<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 20h4L19 9l-4-4L4 16zM14 6l4 4"/></svg>`;

function mineRow(href: string, title: string, meta: string[], preview: string, actions: string): string {
  return `<li class="note-mine__row"><a class="note-mine__main" href="${esc(href)}"><span class="note-mine__title u-underline-hover">${esc(title)}</span><span class="note-item__meta">${meta
    .filter(Boolean)
    .map(esc)
    .join(" · ")}</span>${preview ? `<span class="note-mine__preview">${esc(preview)}</span>` : ""}</a>${actions}</li>`;
}

/**
 * 自分のブログ: 下書き → 公開したもの (アプリの「自分」と同じ並び)。
 * 下書きは押すと書く画面で開き、消すは確かめてから (notes-shell の JS が API に投げる)。
 * 公開したものは押すとページ、「書き直す」で書く画面。伏せられたものはページが無いので書き直すだけ。
 */
export function minePage(drafts: MyDraft[], notes: MyNote[], now = new Date()): Page {
  const draftRows = drafts
    .map((d) =>
      mineRow(
        `/notes/write/?draft=${d.id}`,
        d.title.trim() || "（題なし）",
        [KIND_LABEL[d.kind] ?? "ブログ", d.noteId ? "公開中のブログの書き直し" : "", `${relTime(d.updatedAt, now)}に保存`],
        draftPreview(d.head),
        `<button type="button" class="note-mine__action" data-draft-delete="${esc(d.id)}" data-title="${esc(d.title.trim() || "（題なし）")}">消す</button>`
      )
    )
    .join("");
  const noteRows = notes
    .map((n) => {
      const hidden = n.status === "hidden";
      return mineRow(
        hidden ? `/notes/write/?note=${n.id}` : `/notes/${n.id}/`,
        n.title,
        [KIND_LABEL[n.kind] ?? "ブログ", hidden ? "通報が集まったため伏せられています" : dateLabel(n.publishedAt, now), hidden ? "" : `いいね ${n.likeCount.toLocaleString("ja-JP")}`],
        n.preview ?? "",
        hidden ? "" : `<a class="note-mine__action" href="/notes/write/?note=${esc(n.id)}">書き直す</a>`
      );
    })
    .join("");
  const section = (title: string, count: number, body: string) =>
    `<section class="note-mine__section"><h2 class="note-mine__label">${esc(title)}<span class="num">${count}</span></h2><ul class="note-mine__list">${body}</ul></section>`;
  const body =
    drafts.length || notes.length
      ? `${drafts.length ? section("下書き", drafts.length, draftRows) : ""}${notes.length ? section("公開したブログ", notes.length, noteRows) : ""}`
      : `<div class="empty"><p class="empty__title">まだブログも下書きもありません</p><p class="empty__body u-muted">書きはじめると、ここに下書きが残ります。</p></div>`;
  const main = `<div class="list-body note-mine"><div class="list-head">${crumbs([{ name: "ホーム", path: "/" }, { name: "ブログ", path: "/notes/" }, { name: "自分のブログ" }])}<div class="list-head__title note-head"><h1>自分のブログ</h1><a class="note-write-link" href="/notes/write/">${PEN}書く</a></div><p class="lede note-lede">アプリで書いた下書きも、同じアカウントならここに並びます。続きはどちらで書いても同じ下書きに残ります。</p></div>${body}</div>`;
  return { head: { title: "自分のブログ | アイドルライブDB", description: "", canonical: "/notes/me/", robots: "noindex,follow" }, main };
}
