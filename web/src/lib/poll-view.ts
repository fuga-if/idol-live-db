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
  /** ブランド色 (アイドルはメンバーカラー)。お題の共有画像の棒に使う。 */
  color?: string | null;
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

/**
 * 披露の指定候補を、公演のまとまりで見せるか (コアの `poll_groups_by_show` と同じ規則)。
 * 平均して 1 公演 2 曲以上なら公演で決めたお題。1 曲を公演ごとに比べるお題などは今までどおり 1 本の一覧。
 */
export function groupsByShow(entityIds: string[]): boolean {
  const shows = new Set(entityIds.map((e) => e.split("|")[0]));
  return entityIds.length > 0 && entityIds.length >= shows.size * 2;
}

export type CandidateDay = { showId: string; label: string; date: string; entities: string[] };
export type CandidateLive = { name: string; days: CandidateDay[]; count: number };

/** 披露の指定候補を、札の名前でライブ → 公演にまとめる (候補に出てくる順。作る画面はセトリの順に入れる)。 */
export function candidateLives(entityIds: string[], cards: Record<string, Card>): CandidateLive[] {
  const lives = new Map<string, CandidateLive>();
  const days = new Map<string, CandidateDay>();
  for (const e of entityIds) {
    if (!entryView("performance", e, cards)) continue;
    const showId = e.split("|")[0]!;
    const show = cards[`show:${showId}`]!;
    const name = show.eventName ?? show.title;
    let live = lives.get(name);
    if (!live) lives.set(name, (live = { name, days: [], count: 0 }));
    let day = days.get(showId);
    if (!day) {
      const short = show.title.startsWith(name) ? show.title.slice(name.length).trim() : show.title;
      day = { showId, label: short || (show.date ?? name), date: short ? (show.date ?? "") : "", entities: [] };
      days.set(showId, day);
      live.days.push(day);
    }
    day.entities.push(e);
    live.count += 1;
  }
  for (const l of lives.values()) {
    l.days.sort((a, b) => (a.date || a.label).localeCompare(b.date || b.label) || (a.showId < b.showId ? -1 : 1));
    // 同じ日に同じ名前の公演が並ぶライブは、2 つ目から番号を添える (コアの `numbered` と同じ)。
    const seen = new Map<string, number>();
    for (const d of l.days) {
      const key = `${d.label}|${d.date}`;
      const n = (seen.get(key) ?? 0) + 1;
      seen.set(key, n);
      if (n > 1) d.label = `${d.label} (${n})`;
    }
  }
  return [...lives.values()];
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

/** 票の多い順の票数から順位を付ける。同票は同じ順位で、次は飛ぶ (1, 2, 2, 4)。アプリ (コアの `competition_ranks`) と同じ。 */
export function competitionRanks(votes: number[]): number[] {
  return votes.map((v) => votes.indexOf(v) + 1);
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


/** 一覧の 1 枚 (/polls/ の行と、お題を作るページの見本で同じものを使う)。 */
export type PollCard = {
  id: string;
  title: string;
  target: string;
  /** 題の上の印字を差し替える (作る画面の見本で種類が未選択のとき)。無ければ種類の名前。 */
  mark?: string;
  description: string | null;
  totalVotes: number;
  open: boolean;
  /** 「締切 2026.12.26 10:00」の行 (時刻の組み立ては呼ぶ側。src/ に new Date を書かないため)。 */
  endsHtml: string;
  /** 1 位の行 (伏せていない・票があるときだけ)。 */
  topHtml: string | null;
  /** 締切まで順位を伏せているか。 */
  hidden: boolean;
  /** 見本では行を押せないようにする。 */
  link: boolean;
};

export function pollCardHtml(c: PollCard): string {
  const title = c.link ? `<a class="u-underline-hover" href="/polls/${esc(c.id)}/">${esc(c.title)}</a>` : esc(c.title);
  const go = c.open ? "投票する" : "結果を見る";
  return (
    `<section class="poll" id="poll-${esc(c.id)}" aria-labelledby="poll-${esc(c.id)}-title">` +
    `<div class="poll__head"><div class="poll__top"><span class="poll__mark">${esc(c.mark ?? TARGET_LABEL[c.target] ?? "")}</span>` +
    `<span class="poll__votes"><b class="num num--large">${num(c.totalVotes)}</b><span class="num__unit">票</span></span></div>` +
    `<h2 class="poll__title" id="poll-${esc(c.id)}-title">${title}</h2>` +
    c.endsHtml +
    (c.description ? `<p class="lede lede--small">${esc(c.description)}</p>` : "") +
    `</div>` +
    (c.topHtml ? `<ol class="poll__entries"><li>${c.topHtml}</li></ol>` : "") +
    (c.hidden ? `<p class="poll__note">締切まで順位と票数は伏せています。</p>` : "") +
    (c.link
      ? `<a class="entry-link poll__app" href="/polls/${esc(c.id)}/"><span class="u-underline-hover">${go}</span><span class="chevron" aria-hidden="true">›</span></a>`
      : `<p class="entry-link poll__app"><span>${go}</span><span class="chevron" aria-hidden="true">›</span></p>`) +
    `</section>`
  );
}
