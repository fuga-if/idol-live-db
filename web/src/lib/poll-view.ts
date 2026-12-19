// poll-view.ts — お題の候補 1 行の見え方。Worker (web/worker/polls.ts) がページを組むときと、
// ページの島 (poll-vote.ts) が後から候補を足すときの両方が使う (同じ形の行を 1 か所で組む)。
// 文字はすべて esc を通す。style 属性は書かない (CSP の style-src 'self')。

/** 1 お題に入れられる票 (API の routes/polls.ts が使う VOTE_LIMIT と同じ)。 */
export const VOTE_LIMIT = 3;

export function esc(s: string): string {
  return s.replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]!);
}

/** themes.css のキー (`brand:ml` など) だけ通す (worker/render.ts の theme と同じ規則)。 */
function theme(k: string | null | undefined): string | undefined {
  return k && /^(neutral|[a-z]+:[A-Za-z0-9_-]{1,80})$/.test(k) ? k : undefined;
}

export type Card = {
  kind: string;
  id: string;
  title: string;
  brand?: string | null;
  themeKey?: string;
  path: string;
  artworkUrl?: string | null;
  eventName?: string;
  date?: string;
};

export const TARGET_LABEL: Record<string, string> = {
  song: "曲",
  idol: "アイドル",
  unit: "ユニット",
  pair: "ペア",
  event: "ライブ",
  show: "公演",
  performance: "披露",
};

/** 候補 id から引く札のキー。ペアはアイドル 2 人、披露は公演と曲。 */
export function cardKeys(target: string, entityId: string): string[] {
  if (target === "pair") {
    const [a, b] = entityId.split("|");
    return a && b ? [`idol:${a}`, `idol:${b}`] : [];
  }
  if (target === "performance") {
    const [show, song] = entityId.split("|");
    return show && song ? [`show:${show}`, `song:${song}`] : [];
  }
  return TARGET_LABEL[target] ? [`${target}:${entityId}`] : [];
}

export type EntryView = { title: string; sub: string | null; path: string | null; artworkUrl: string | null; themeKey: string | null; artwork: boolean };

/** 候補 1 つの見え方。札が無い (マスタから消えた) ときは null。 */
export function entryView(target: string, entityId: string, cards: Record<string, Card>): EntryView | null {
  const got = cardKeys(target, entityId).map((k) => cards[k]);
  if (got.length === 0 || got.some((c) => !c)) return null;
  const [a, b] = got as Card[];
  if (target === "pair") {
    return { title: `${a!.title} × ${b!.title}`, sub: a!.brand ?? null, path: a!.path, artworkUrl: null, themeKey: a!.themeKey ?? null, artwork: false };
  }
  if (target === "performance") {
    const show = a!;
    const song = b!;
    const sub = [show.eventName ?? show.title, show.date].filter(Boolean).join(" · ");
    return { title: song.title, sub: sub || null, path: show.path, artworkUrl: song.artworkUrl ?? null, themeKey: song.themeKey ?? null, artwork: true };
  }
  return {
    title: a!.title,
    sub: a!.brand ?? null,
    path: a!.path,
    artworkUrl: a!.artworkUrl ?? null,
    themeKey: a!.themeKey ?? null,
    artwork: target === "song",
  };
}

/** 締切 (epoch 秒) を日本時間の「2026.12.20 23:59」に。 */
export function num(n: number): string {
  return Math.max(0, n).toLocaleString("ja-JP");
}

function artworkHtml(title: string, url: string | null): string {
  const src = url && url.startsWith("https://") ? url : null;
  return src
    ? `<span class="artwork artwork--sm"><img src="${esc(src)}" alt="" width="44" height="44" loading="lazy" decoding="async"></span>`
    : `<span class="artwork artwork--sm"><span class="artwork__fallback">${esc(title)}</span></span>`;
}

/** RankingRow.astro と同じ形の 1 行。順位と票数を伏せるときは rank / votes を null に。 */
export function rowHtml(v: EntryView, rank: number | null, votes: number | null): string {
  const t = theme(v.themeKey);
  const lead = v.artwork ? artworkHtml(v.title, v.artworkUrl) : `<span class="lead-bar" aria-hidden="true"></span>`;
  const inner =
    (rank !== null ? `<span class="ranking-row__rank num num--medium">${rank}</span>` : "") +
    lead +
    `<span class="ranking-row__body"><span class="ranking-row__title u-clamp1 u-underline-hover">${esc(v.title)}</span>` +
    (v.sub ? `<span class="ranking-row__sub u-clamp1">${esc(v.sub)}</span>` : "") +
    `</span>` +
    (votes !== null ? `<span class="ranking-row__metric"><b class="num num--medium">${num(votes)}</b><span class="num__unit">票</span></span>` : "");
  const cls = `ranking-row${rank !== null && rank <= 3 ? " ranking-row--top" : ""}`;
  const themeAttr = t ? ` data-theme="${esc(t)}"` : "";
  const href = v.path && v.path.startsWith("/") && !v.path.startsWith("//") ? v.path : null;
  return href ? `<a class="${cls}"${themeAttr} href="${esc(href)}">${inner}</a>` : `<span class="${cls}"${themeAttr}>${inner}</span>`;
}

