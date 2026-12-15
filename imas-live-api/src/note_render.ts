// note_render.ts — ノートの本文を、Web の記事ページに置く HTML にする。
//
// 本文の読み方と文字の置き換えは Rust (imas-article の to_html を wasm で呼ぶ) にだけある。
// ここがするのは、Rust が残した置き場を札 (公開データ API の D1 の docs、kind = card) で埋めることだけ:
//   - アプリ内リンク `href="/__ref/<種類>/<id>"` → 札の path (札が無ければリンクを外して文字だけ)
//   - 差し込み `<div data-note-embed=…>` → 札の HTML (札が無ければ消す)
// 札の中の文字はすべて escapeHtml を通す (札は自前のデータだが、HTML として信じない)。
// 形は Web のほかのページの部品 (list-row・stub・setlist・artwork・stamp) と同じクラスで組み、
// 色は data-theme (themes.css のキー) で当てる。style 属性は使わない (Web の CSP で捨てられる)。

import { renderNoteMarkdown } from "./article_markdown";

export type CardSetlistRow = {
  /** 歌った行の曲順 (1 から)。DJ・BGM などの音源再生の行は null (番号を振らない。公演ページと同じ)。 */
  no: number | null;
  section: string | null;
  songId: string;
  title: string;
  color: string | null;
  themeKey?: string;
  artworkUrl?: string | null;
  path: string;
  /** 名義か歌った人の 1 行 (ブログの曲のカードの 2 行目。古い札には無い)。 */
  sub?: string;
  /** Apple Music の曲 id (ブログのセトリの 1 曲の試聴。古い札には無い)。 */
  appleMusicId?: string | null;
};
export type Card = {
  kind: string;
  id: string;
  title: string;
  brand?: string | null;
  color?: string | null;
  themeKey?: string;
  path: string;
  releaseDate?: string | null;
  artworkUrl?: string | null;
  singer?: string | null;
  /** 大きい曲の差し込みの添え書き (作詞・作曲)。 */
  detail?: string | null;
  appleMusicId?: string | null;
  eventName?: string;
  /** 公演の「DAY1」(無ければ null)。 */
  day?: string | null;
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

/** Web の themes.css のキー (`brand:ml` `idol:…` `neutral`) だけ通す。属性に入るので形を絞る。 */
export function themeAttr(k: string | null | undefined): string {
  return k && /^(neutral|[a-z]+:[A-Za-z0-9_-]{1,80})$/.test(k) ? ` data-theme="${k}"` : "";
}

/** URL はサイト内の絶対パスか https だけ通す。 */
function safeHref(p: string | null | undefined): string | null {
  if (!p) return null;
  if (p.startsWith("/") && !p.startsWith("//")) return p;
  if (p.startsWith("https://")) return p;
  return null;
}

/** ジャケ (Web の Artwork 部品と同じ形)。画像が無ければ色の面に曲名。`am` があれば押すと試聴する。 */
function artwork(title: string, url: string | null | undefined, am: string | null = null): string {
  const src = url && safeHref(url)?.startsWith("https://") ? url : null;
  const inner = src
    ? `<img src="${escapeHtml(src)}" alt="" width="44" height="44" loading="lazy" decoding="async">`
    : `<span class="artwork__fallback">${escapeHtml(title)}</span>`;
  return am ? playableArt(am, inner, "artwork artwork--sm", title) : `<span class="artwork artwork--sm">${inner}</span>`;
}

const CHEVRON = `<span class="chevron" aria-hidden="true">›</span>`;

const PLAY_ICON = `<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M8 5v14l11-7z"/></svg>`;

/** Apple Music の曲 id (数字だけ通す。埋め込みプレイヤーの URL に入る)。 */
function amId(id: string | null | undefined): string | null {
  return id && /^\d{1,20}$/.test(id) ? id : null;
}

/**
 * 押すと試聴するジャケ (Web の note-player.ts が同じ札の data-am-player に Apple Music の埋め込みを開く)。
 * 試聴のボタンは置かず、ジャケそのものを押す。右下の小さな ▶ が押せる印。
 */
function playableArt(am: string, inner: string, className: string, title: string): string {
  return `<button type="button" class="${className} note-song__art-play" data-am-embed="https://embed.music.apple.com/jp/song/${am}" aria-expanded="false" aria-label="${escapeHtml(title)} を試聴">${inner}<span class="note-song__play-mark" aria-hidden="true">${PLAY_ICON}</span></button>`;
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

const MONTH = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"];
const WEEK = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"];

/**
 * 曲・ユニット・アイドル・ライブ・公演の札。Web の一覧の行 (list-row / stub) と同じ形で、カードに入れる。
 * 曲は楽曲ウィジェットにする。`compact` (小さい曲の差し込み) のときだけ一覧の行で、副題は歌った人。
 */
function chipCard(card: Card, compact = false): string {
  const href = safeHref(card.path);
  const sub = compact && card.singer
    ? escapeHtml(card.singer)
    : [KIND_LABEL[card.kind], card.brand].filter(Boolean).map((s) => escapeHtml(s!)).join(" · ");
  const theme = themeAttr(card.themeKey);
  const tag = href ? "a" : "div";
  const hrefAttr = href ? ` href="${escapeHtml(href)}"` : "";
  if ((card.kind === "show" || card.kind === "event") && card.date) {
    // ライブ・公演は半券の行 (日付の半券 ┆ 帯 題 / 副題)。
    const m = card.date.match(/^(\d{4})-(\d{2})-(\d{2})$/);
    const wd = m ? WEEK[new Date(Date.UTC(+m[1], +m[2] - 1, +m[3])).getUTCDay()] : "";
    const date = m
      ? `<span class="stub__top" aria-hidden="true">${MONTH[+m[2] - 1]}</span><span class="stub__big num num--date" aria-hidden="true">${m[3]}</span><span class="stub__bottom" data-weekday="${wd === "SAT" ? "saturday" : wd === "SUN" ? "sunday" : "weekday"}" aria-hidden="true">${wd}</span><span class="u-visually-hidden">${+m[1]}年${+m[2]}月${+m[3]}日</span>`
      : `<span class="stub__none">未定</span>`;
    const title = [card.eventName, card.kind === "show" ? card.title : null].filter(Boolean).join(" ");
    const meta = [card.kind === "event" ? null : card.venue, sungCount(card) ? `${sungCount(card)}曲` : null].filter(Boolean).map((s) => escapeHtml(s!));
    return `<div class="note-embed note-embed--card"><${tag} class="stub"${theme}${hrefAttr}><span class="stub__date">${date}</span><span class="stub__perf" aria-hidden="true"></span><span class="stub__bar" aria-hidden="true"></span><span class="stub__body"><span class="stub__title u-underline-hover">${escapeHtml(
      title || card.title
    )}</span>${meta.length ? `<span class="stub__sub">${meta.join(" · ")}</span>` : ""}</span><span class="stub__trailing">${CHEVRON}</span></${tag}></div>`;
  }
  if (card.kind === "song" && !compact) return songWidget(card, "");
  const lead =
    card.kind === "song"
      ? artwork(card.title, card.artworkUrl)
      : `<span class="stamp stamp--sm" aria-hidden="true">${escapeHtml([...card.title][0] ?? "")}</span>`;
  return `<div class="note-embed note-embed--card card"><${tag} class="list-row${card.kind === "song" ? " list-row--song" : ""}"${theme}${hrefAttr}><span class="lead-bar" aria-hidden="true"></span>${lead}<span class="list-row__body"><span class="list-row__title u-underline-hover">${escapeHtml(
    card.title
  )}</span><span class="list-row__sub">${sub}</span></span><span class="list-row__trailing">${CHEVRON}</span></${tag}></div>`;
}

/**
 * 曲の札 (楽曲ウィジェット)。ジャケを大きく、題・歌った人、試聴と Apple Music。
 * 試聴は Apple Music 公式の埋め込みプレイヤーを押したときだけ開く (音源の URL は配らない。
 * Web の note-player.ts が data-am-embed の URL で iframe を差し込む)。
 * 大きさ (書き手が選ぶ情報量): small は曲の一覧の行、large はジャケをいっぱいに・作詞・作曲まで。
 */
function songWidget(card: Card, size: string): string {
  if (size === "small") return chipCard(card, true);
  const large = size === "large";
  const href = safeHref(card.path);
  const am = amId(card.appleMusicId);
  const sub = [KIND_LABEL.song, card.brand].filter(Boolean).map((s) => escapeHtml(s!)).join(" · ");
  const art = card.artworkUrl && safeHref(card.artworkUrl)?.startsWith("https://")
    ? `<img src="${escapeHtml(card.artworkUrl)}" alt="" width="96" height="96" loading="lazy" decoding="async">`
    : `<span class="artwork__fallback">${escapeHtml(card.title)}</span>`;
  const title = escapeHtml(card.title);
  const actions = am
    ? `<div class="note-song__actions"><a class="note-song__am" href="https://music.apple.com/jp/song/${am}" target="_blank" rel="noopener">Apple Music<span aria-hidden="true"> ↗</span></a></div>`
    : "";
  const detail = large && card.detail ? `<span class="note-song__detail">${escapeHtml(card.detail)}</span>` : "";
  return `<div class="note-embed note-song${large ? " note-song--large" : ""} card"${themeAttr(card.themeKey)}><div class="note-song__main">${
    am
      ? playableArt(am, art, "note-song__art artwork", card.title)
      : href
        ? `<a class="note-song__art artwork" href="${escapeHtml(href)}" tabindex="-1" aria-hidden="true">${art}</a>`
        : `<span class="note-song__art artwork">${art}</span>`
  }<div class="note-song__body"><span class="note-song__sub"><span class="penlight" aria-hidden="true"></span>${sub}</span>${
    href ? `<a class="note-song__title u-underline-hover" href="${escapeHtml(href)}">${title}</a>` : `<span class="note-song__title">${title}</span>`
  }${card.singer ? `<span class="note-song__singer">${escapeHtml(card.singer)}</span>` : ""}${detail}${actions}</div></div>${am ? `<div class="note-song__player" data-am-player hidden></div>` : ""}</div>`;
}

/** 歌った行の曲数 (音源再生の行は数えない)。 */
export function sungCount(card: Pick<Card, "setlist">): number {
  return (card.setlist ?? []).filter((r) => r.no !== null).length;
}

/**
 * 差し込みの範囲 (歌った曲の番号 from〜to) に入る行。DJ・BGM などの音源再生の行は番号を持たないので、
 * 「すぐ後ろの歌った曲に付く」とみなす: from の手前の音源の行は from の側、最後の曲の後ろの音源の行は
 * 最後の曲を含む範囲の側。1 曲だけ (from == to) の差し込みは、手前の曲の差し込みから続いているときだけ
 * 手前の音源の行を付ける (1 曲ずつ並べたセトリで DJ パートが抜けないように)。
 */
export function setlistRange(rows: CardSetlistRow[], from: number | null, to: number | null, continues = false): CardSetlistRow[] {
  if (from === null || to === null) return rows;
  const at = (n: number) => rows.findIndex((r) => r.no === n);
  const first = at(from);
  const last = at(to);
  if (first < 0 || last < 0) return rows.filter((r) => r.no !== null && r.no >= from && r.no <= to);
  const lastSung = rows.reduce((m, r) => (r.no !== null && r.no > m ? r.no : m), 0);
  const single = from === to;
  const lo = single && !continues && from !== 1 ? first : from === 1 ? 0 : at(from - 1) + 1;
  const hi = to === lastSung ? rows.length - 1 : last;
  return rows.slice(lo, hi + 1);
}

/**
 * セトリの抜き出し。Web の公演ページのセトリ (card setlist) と同じ形。
 * 1 曲だけ (from == to) は頭の帯を付けない曲の行だけにする: 感想を挟みながら 1 曲ずつ並べる書き方で、
 * 間に何も書かれていなければ続いた 1 曲の行どうしが CSS でつながって 1 つのセトリに見える。
 * `continues` は、すぐ前が同じ公演の 1 つ前の曲の 1 曲の差し込みのとき (間の音源の行をこちらに付ける)。
 */
function setlistCard(card: Card, from: number | null, to: number | null, joinsPrevious = false, continues = false): string {
  const rows = setlistRange(card.setlist ?? [], from, to, continues);
  // 曲が見つからない 1 曲 (セトリが直った等) は、黙って消さずに帯つきの札 (公演名と M 番号) で出す。
  if (from !== null && from === to && rows.some((r) => r.no === from)) {
    // 直前が同じ公演の 1 曲の行のときだけ、CSS でつなぐ印を付ける (公演が違えば別のセトリ)。
    // 1 曲の行は曲のカードと同じ中身 (ジャケ・曲名・歌った人・試聴)。試聴はこの札の下に開く。
    const joined = joinsPrevious ? " note-setlist--joined" : "";
    const am = amId(rows.find((r) => r.no === from)?.appleMusicId);
    return `<section class="note-embed note-setlist note-setlist--one${joined} card setlist"><ol class="setlist__rows">${setlistRows(rows, true)}</ol>${
      am ? `<div class="note-song__player" data-am-player hidden></div>` : ""
    }</section>`;
  }
  const total = sungCount(card);
  const range = from !== null && to !== null ? (from === to ? `M${from}` : `M${from} — M${to}`) : `全${total}曲`;
  const href = safeHref(card.path);
  const name = [card.eventName, card.title].filter(Boolean).join(" ");
  const head = `<div class="note-setlist__head"${themeAttr(card.themeKey)}><span class="penlight" aria-hidden="true"></span><span class="note-setlist__range">セトリ ${escapeHtml(range)}</span>${
    href
      ? `<a class="note-setlist__all u-underline-hover" href="${escapeHtml(href)}">${escapeHtml(name)}${total ? ` · 全${total}曲` : ""} ›</a>`
      : `<span class="note-setlist__all">${escapeHtml(name)}</span>`
  }</div>`;
  return `<section class="note-embed note-setlist card setlist">${head}<ol class="setlist__rows">${setlistRows(rows)}</ol></section>`;
}

/** セトリの行。`single` (1 曲の差し込み) は歌った人の行も付け、ジャケを押すと試聴できる。 */
function setlistRows(rows: CardSetlistRow[], single = false): string {
  return rows
    .map((r) => {
      const songHref = safeHref(r.path);
      const title = songHref
        ? `<a class="setlist__title u-underline-hover" href="${escapeHtml(songHref)}">${escapeHtml(r.title)}</a>`
        : `<span class="setlist__title">${escapeHtml(r.title)}</span>`;
      // 音源再生の行 (DJ・BGM) は番号を振らず、名義 (「DJ ○○」) を添える。試聴は付けない。
      const playback = r.no === null;
      const sub = (single || playback) && r.sub ? `<p class="note-setlist__sub">${escapeHtml(r.sub)}</p>` : "";
      const am = single && !playback ? amId(r.appleMusicId) : null;
      return `<li class="setlist__row"${themeAttr(r.themeKey)}><span class="setlist__no num num--small">${r.no ?? ""}</span>${artwork(r.title, r.artworkUrl, am)}<div class="setlist__main"><p class="setlist__head">${title}</p>${sub}</div></li>`;
    })
    .join("");
}

/** 行き先を Web の Worker が決めるリンクの種類 (タグと言葉)。 */
const WEB_RESOLVED = new Set(["song_tag", "idol_tag", "unit_tag", "term"]);

/** 差し込みの札を引く相手の種類 (imas-article の embed_card_kind と同じ)。セトリは公演、歌詞は曲。 */
export function embedCardKind(kind: string): string {
  return kind === "setlist" ? "show" : kind === "lyrics" ? "song" : kind;
}

/**
 * 歌詞の引用 (歌詞ウィジェット)。ここには歌詞の文字を入れない: 読み手のブラウザが
 * 許諾済みの歌詞 API (GET /songs/:id/lyrics、1 回 1 曲・共有キャッシュなし・読まれた回数を数える) から
 * 取って、from〜to 行目 (歌詞の行だけを数える) を描く (Web の note-lyrics.ts)。
 * ノートの HTML はキャッシュに載るので、ここに文字を焼くと回数が数えられず、まとめ取りにもなる。
 */
function lyricsWidget(songId: string, card: Card, from: number, to: number): string {
  const href = safeHref(card.path);
  const title = escapeHtml(card.title);
  return `<figure class="note-embed note-lyrics card"${themeAttr(card.themeKey)} data-note-lyrics="${escapeHtml(songId)}" data-from="${from}" data-to="${to}"><blockquote class="note-lyrics__lines" data-note-lyrics-lines><p class="note-lyrics__wait">歌詞を読み込んでいます</p></blockquote><figcaption class="note-lyrics__cap"><span class="penlight" aria-hidden="true"></span>${
    href ? `<a class="u-underline-hover" href="${escapeHtml(href)}">${title}</a>` : `<span>${title}</span>`
  }${card.singer ? `<span class="note-lyrics__singer">${escapeHtml(card.singer)}</span>` : ""}</figcaption></figure>`;
}

export type RenderedNote = { html: string; cards: Map<string, Card>; refs: { kind: string; id: string }[] };

/** 本文を HTML にし、札で埋める。 */
export async function renderNote(db: D1Database | undefined, markdown: string, extraRefs: { kind: string; id: string }[] = []): Promise<RenderedNote> {
  const { html, refs } = renderNoteMarkdown(markdown);
  const cards = await loadCards(db, [...refs, ...extraRefs]);
  const filled = html
    .replace(/<a href="\/__ref\/([a-z_]+)\/([^"]*)">([\s\S]*?)<\/a>/g, (_, kind: string, id: string, text: string) => {
      const refId = decodeURIComponent(id);
      // ほかのノートへは道が決まっている。
      if (kind === "note" && /^[a-z0-9]{1,20}$/.test(refId)) return `<a href="/notes/${refId}/">${text}</a>`;
      // タグ・言葉のページはあるかどうかが Web の日次ビルドで決まるので、印だけ付けて Web の Worker に任せる
      // (Worker はビルドが書き出した行き先表で href を付けるか、文字だけにする)。
      if (WEB_RESOLVED.has(kind)) return `<a data-ref="${escapeHtml(`${kind}:${refId}`)}">${text}</a>`;
      const card = cards.get(`${kind}:${refId}`);
      const href = safeHref(card?.path);
      return href ? `<a href="${escapeHtml(href)}">${text}</a>` : text;
    })
    .replace(
      /<div data-note-embed="([a-z_]+)" data-id="([^"]*)" data-from="(\d*)" data-to="(\d*)" data-size="([a-z]*)"><\/div>/g,
      (match: string, kind: string, rawId: string, from: string, to: string, size: string, offset: number, whole: string) => {
        const id = unescapeHtml(rawId);
        const card = cards.get(`${embedCardKind(kind)}:${id}`);
        if (!card) return "";
        if (kind === "lyrics" && from && to) return lyricsWidget(id, card, Number(from), Number(to));
        if (kind === "setlist") {
          // すぐ前 (間に文字が無い) が同じ公演の 1 曲の差し込みか。
          const prev = whole.slice(0, offset).match(/<div data-note-embed="setlist" data-id="([^"]*)" data-from="(\d+)" data-to="(\d+)" data-size=""><\/div>$/);
          const joinsPrevious = !!prev && prev[1] === rawId && prev[2] === prev[3] && from !== "" && from === to;
          const continues = joinsPrevious && Number(prev![2]) === Number(from) - 1;
          return setlistCard(card, from ? Number(from) : null, to ? Number(to) : null, joinsPrevious, continues);
        }
        if (kind === "song") return songWidget(card, size);
        return chipCard(card);
      }
    );
  return { html: filled, cards, refs };
}
