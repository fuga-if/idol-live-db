// polls.ts — お題の一覧 (/polls/) と 1 件 (/polls/<id>/) をその場で組む (docs/WEB-POLLS.md)。
//
// ノートと同じ組み方: 枠は Astro が焼いた /polls-shell/、中身は API の WebReader から読み、
// index.ts の shell() が HTMLRewriter で差し込んでエッジに 60 秒置く。
//   - お題と票数: GET /polls?kinds=v2 (一覧)、GET /polls/<id>?kinds=v2 (1 件)
//   - 候補の名前・色・URL: GET /cards?keys=… (公開データ API の札。ノートの差し込みと同じもの)
// WebReader にはログインを持ち込めないので、ここで組むものは誰が見ても同じ。自分の票・残り票数・
// 投票の押し手はページの島 (src/lib/poll-vote.ts) が /api/polls/<id> を読んで重ねる。
//
// 文字はすべて esc を通す。style 属性は書かない (CSP の style-src 'self' で捨てられる)。

import type { PollShare } from "./poll-og";
import type { Page } from "./render";
import { TARGET_LABEL, VOTE_LIMIT, candidateLives, cardKeys, competitionRanks, entryView, esc, groupsByShow, num, pollCardHtml, rowHtml, type Card, type EntryView } from "../src/lib/poll-view";

export { VOTE_LIMIT, cardKeys, entryView, rowHtml, type Card };

/** 札を 1 度に引ける数 (imas-live-api の MAX_CARD_KEYS と同じ)。 */
const CARD_CHUNK = 100;
/** /polls/cards.json の札を 1 枚ずつエッジに置く秒数 (API の /cards の公開キャッシュと同じ 5 分)。 */
export const CARD_CACHE_SECONDS = 300;
/** 無いお題 (404) のページと属性別の結果をエッジに置く秒数。 */
export const NOT_FOUND_CACHE_SECONDS = 60;
/** 1 件のページに並べる候補の上限。指定候補の上限 (imas-live-api の 500 件) は全部並べる。 */
export const MAX_ENTRIES = 500;

export type PollRow = {
  id: string;
  title: string;
  description: string | null;
  target_type: string;
  ends_at: number;
  status: string;
  candidate_scope: string | null;
  hide_interim: boolean | number;
  total_votes: number;
  entry_count: number | null;
  top_entity_id: string | null;
  top_vote_count: number | null;
  /** 直近 48 時間に初めて投票した人数 (sort=hot のときだけ。古い API では無い)。 */
  recent_voters?: number | null;
};

/**
 * 開催中の一覧の 4 つの並び。名前・並べる順・最初に開く並びはアプリと同じ
 * (imas-core の domain/poll_feed.rs)。並べるのは API の `sort`。
 */
export type PollFeed = "ranking" | "hot" | "new" | "today";
export const POLL_FEEDS: { feed: PollFeed; label: string; query: string }[] = [
  { feed: "ranking", label: "ランキング", query: "sort=votes&order=desc" },
  { feed: "hot", label: "急上昇", query: "sort=hot&order=desc" },
  { feed: "new", label: "新着", query: "sort=created&order=desc" },
  { feed: "today", label: "本日締切", query: "sort=ends&order=asc" },
];
export const DEFAULT_POLL_FEED: PollFeed = "hot";

/** 一覧の住所。既定の並びは `/polls/` のまま (同じ中身を 2 つの住所に置かない)。 */
export function listPath(past: boolean, feed: PollFeed = DEFAULT_POLL_FEED): string {
  if (past) return "/polls/?status=past";
  return feed === DEFAULT_POLL_FEED ? "/polls/" : `/polls/?feed=${feed}`;
}

/** 一覧を組むために読む API の道。 */
export function listApiPath(past: boolean, feed: PollFeed): string {
  const query = past ? "status=past" : POLL_FEEDS.find((f) => f.feed === feed)!.query;
  return `/polls?kinds=v2&limit=100&${query}`;
}

export type PollDetail = {
  votes_hidden?: boolean;
  poll: {
    id: string;
    title: string;
    description: string | null;
    target_type: string;
    ends_at: number;
    status: string;
    candidate_scope: string;
    scope_brand_ids: string[] | null;
    scope_entity_ids?: string[] | null;
    hide_interim: boolean;
    total_votes: number;
    /** 主役 (曲・アイドル・ユニット・ライブ・公演)。無いお題は null。 */
    subject_type?: string | null;
    subject_id?: string | null;
  };
  entries: { entity_id: string; vote_count: number }[];
};

export type PollRoute = { kind: "list"; past: boolean; feed: PollFeed } | { kind: "poll"; id: string } | { kind: "create" } | { kind: "jump"; id: string };

/** コメント 1 件 (API の GET /polls/:id/comments。WebReader には隠した本文が空で届く)。 */
export type PollComment = {
  id: string;
  body: string;
  entityId: string | null;
  author: { name: string; publicId: string | null };
  likeCount: number;
  status: string;
  createdAt: number;
};
export type PollComments = { comments: PollComment[]; total: number };

/** お題のページの決まった言葉 (imas-core が出す /poll-pick/texts.json。アプリと同じ言葉)。 */
export type PollTexts = { commentsTitle: string; commentReported: string; commentsEmpty: string; commentsInApp: string };
/** お題を作るページの見本に出す締切 (募集期間の日数 → 「締切 …」の行)。 */
export const CREATE_DAYS_FALLBACK = [7, 14, 30];

/** 1 件のページに並べるコメントの数 (いいねの多い順)。 */
export const MAX_COMMENTS = 20;

/** `/polls/<id>/segments.json` (締切後の属性別の集計。島が読む)。 */
/** お題の共有画像の道なら id と種類 (og.png = リンクのカード、share.png = 投稿に付ける縦長)。 */
export function matchPollImage(path: string): { id: string; kind: "card" | "post" } | null {
  const m = path.match(/^\/polls\/([A-Za-z0-9_-]{1,64})\/(og|share)\.png$/);
  return m ? { id: m[1]!, kind: m[2] === "og" ? "card" : "post" } : null;
}

/** 票が動くので、リンクのカードの版は 1 時間ごとに変える (X は画像を URL ごとに使い回す)。 */
export const OG_VERSION_SECONDS = 3600;

/** リンクのカードの道 (ページの og:image)。版は今の時刻を 1 時間で切ったもの。 */
export function pollOgPath(p: { id: string }, nowMs: number): string {
  return `/polls/${encodeURIComponent(p.id)}/og.png?v=${Math.floor(nowMs / 1000 / OG_VERSION_SECONDS)}`;
}

/** ブランドの短い名前と色 (/poll-pick/brands.json の 1 行)。 */
export type PollBrand = { brandId: string; shortName: string; color?: string | null };

/** 共有画像に並べる候補の数の上限 (縦長で 1 位 + 2〜6 位)。 */
export const SHARE_ENTRIES = 6;

/** 主役の札のキー (`song:<id>` など)。主役の無いお題は null。 */
function subjectKey({ subject_type: type, subject_id: id }: PollDetail["poll"]): string | null {
  return type && id && ["idol", "unit", "song", "event", "show"].includes(type) ? `${type}:${id}` : null;
}

/** 共有画像に出す名前と色を引く札のキー (主役と、上位の候補)。 */
export function shareCardKeys(d: PollDetail): string[] {
  const subject = subjectKey(d.poll);
  const entries = d.votes_hidden ? [] : d.entries.slice(0, SHARE_ENTRIES + 4).flatMap((e) => cardKeys(d.poll.target_type, e.entity_id));
  return [...(subject ? [subject] : []), ...entries];
}

/**
 * 主役の名前。公演の札の名前は「DAY1」だけのことがあるので、ライブ名を前に付ける (アプリと同じ)。
 * 題に主役の名前が入っているお題 (「電波感傷をカバーしてほしいペアは？」) は、同じ名前を 2 度出さない。
 */
function subjectName(d: PollDetail, cards: Record<string, Card>): string | null {
  const c = cards[subjectKey(d.poll) ?? ""];
  if (!c) return null;
  const name = c.eventName && !c.title.includes(c.eventName) ? `${c.eventName} ${c.title}` : c.title;
  return d.poll.title.includes(name) ? null : name;
}

/** 「ブランド限定」で選べないブランド (コアの `poll_scope_brand_selectable` と同じ)。 */
const UNSCOPABLE_BRANDS = ["other", "imas", "joint"];

/**
 * ブランド限定のお題の注釈 (「シャイニーカラーズ限定」「学マス以外」)。コアの `poll_scope_note` と同じ言い方:
 * 外したブランドのほうが少なければ「以外」、全部選んだお題と、題に名前が全部入っている「限定」は空。
 */
export function scopeNote(title: string, scoped: PollBrand[], brands: PollBrand[]): string {
  if (!scoped.length) return "";
  const ids = new Set(scoped.map((b) => b.brandId));
  const leftOut = brands.filter((b) => !ids.has(b.brandId) && !UNSCOPABLE_BRANDS.includes(b.brandId));
  if (!leftOut.length) return "";
  if (leftOut.length < ids.size) return `${leftOut.map((b) => b.shortName).join("・")}以外`;
  if (scoped.every((b) => title.includes(b.shortName))) return "";
  return `${scoped.map((b) => b.shortName).join("・")}限定`;
}

/**
 * お題の共有画像に載せる値。ブランド限定のお題だけ、そのブランドの注釈を付ける。
 * idolMarks はアイドルの id → 判子の略称 (/poll-pick/idol-marks.json)。読めなければ名前をそのまま使う。
 * 候補は API の並び (票の多い順) のまま、名前を引けたものを上から。伏せたお題は候補を載せない。
 */
export function pollShare(d: PollDetail, cards: Record<string, Card>, brands: PollBrand[], nowMs: number, idolMarks: Record<string, string> = {}): PollShare {
  const p = d.poll;
  const byId = new Map(brands.map((b) => [b.brandId, b]));
  const scoped = p.candidate_scope === "brand" ? (p.scope_brand_ids ?? []).map((id) => byId.get(id)).filter((b): b is PollBrand => !!b) : [];
  const hidden = !!d.votes_hidden;
  const voted = hidden ? [] : d.entries.filter((e) => e.vote_count > 0);
  const entries = voted
    .map((e) => {
      const v = entryView(p.target_type, e.entity_id, cards);
      if (!v) return null;
      // 色は札の色 (曲・ユニット・ライブはブランド色、アイドルはメンバーカラー)。披露は曲の札。
      const keys = cardKeys(p.target_type, e.entity_id);
      const c = cards[keys[p.target_type === "performance" ? 1 : 0]!]?.color ?? null;
      const people = p.target_type === "idol" || p.target_type === "pair" ? keys.map((k) => cards[k]!) : [];
      const stamps = people.map((i) => ({ label: idolMarks[i.id] ?? i.title, color: i.color ?? null }));
      return { name: v.title, color: c, votes: e.vote_count, ...(stamps.length ? { stamps } : {}) };
    })
    .filter((e): e is NonNullable<typeof e> => e !== null)
    .slice(0, SHARE_ENTRIES);
  return {
    title: p.title,
    description: p.description?.trim() || null,
    subject: subjectName(d, cards),
    scopeNote: scopeNote(p.title, scoped, brands),
    endsAt: p.ends_at,
    open: isOpen(p.status, p.ends_at, nowMs),
    hidden,
    entries,
    entryCount: voted.length,
    totalVotes: p.total_votes,
    asOf: Math.floor(nowMs / 1000),
  };
}

export function matchSegments(path: string): string | null {
  const m = path.match(/^\/polls\/([A-Za-z0-9_-]{1,64})\/segments\.json$/);
  return m ? m[1]! : null;
}

export function matchPoll(path: string, search: URLSearchParams): PollRoute | "slash" | null {
  if (path === "/polls") return "slash";
  if (path === "/polls/") {
    // アプリの共有 URL (/polls/?poll=<id>#poll-<id>、imas-core の poll_url)。お題ごとのページへ回す
    // (X などのカードがそのお題の共有画像になる。断片はアプリの Universal Links / App Links が使う)。
    const poll = search.get("poll");
    if (poll && /^[A-Za-z0-9_-]{1,64}$/.test(poll)) return { kind: "jump", id: poll };
    const feed = POLL_FEEDS.find((f) => f.feed === search.get("feed"))?.feed ?? DEFAULT_POLL_FEED;
    return { kind: "list", past: search.get("status") === "past", feed };
  }
  // お題を作るページ。お題の id は UUID なので "new" とは重ならない。
  if (path === "/polls/new/") return { kind: "create" };
  const m = path.match(/^\/polls\/([A-Za-z0-9_-]{1,64})(\/?)$/);
  if (m) return m[2] ? { kind: "poll", id: m[1]! } : "slash";
  return null;
}

export function endsDisplay(epoch: number): string {
  const d = new Date((epoch + 9 * 3600) * 1000);
  const p = (n: number) => String(n).padStart(2, "0");
  return `${d.getUTCFullYear()}.${p(d.getUTCMonth() + 1)}.${p(d.getUTCDate())} ${p(d.getUTCHours())}:${p(d.getUTCMinutes())}`;
}

/** 今日のうち (お題を締め切る次の朝 4 時まで、日本時間) に締め切るか。区切りはアプリ (imas-core の `poll_ends_today`) と同じ。 */
export function endsToday(endsAt: number, nowMs: number): boolean {
  const day = 86_400_000;
  const shift = (9 - 4) * 3_600_000;
  const nextClose = (Math.floor((nowMs + shift) / day) + 1) * day - shift;
  return endsAt * 1000 > nowMs && endsAt * 1000 <= nextClose;
}

/**
 * `nowMs` に作るお題の締切 (epoch 秒)。`days` 日後の時刻から、次の日本時間の朝 4 時まで延ばす。
 * 決めるのは API (imas-live-api/src/poll_deadline.ts)。作るページの見本のために同じ計算をする。
 */
export function newPollEndsAt(nowMs: number, days: number): number {
  const shift = 5 * 3600; // 日本時間の朝 4 時を UTC の 0 時に重ねる
  return Math.ceil((nowMs / 1000 + days * 86400 + shift) / 86400) * 86400 - shift;
}

export function isOpen(status: string, endsAt: number, nowMs: number): boolean {
  return status === "active" && endsAt * 1000 > nowMs;
}

function crumbs(items: { name: string; path?: string }[]): string {
  const li = items
    .map((c, i) => (i === items.length - 1 || !c.path ? `<li><span aria-current="page">${esc(c.name)}</span></li>` : `<li><a href="${esc(c.path)}">${esc(c.name)}</a></li>`))
    .join("");
  return `<nav class="crumbs" aria-label="パンくず"><ol>${li}</ol></nav>`;
}

export function endsLine(open: boolean, endsAt: number, extra: string | null = null): string {
  return `<p class="poll__sub">${open ? "締切" : "終了"} <time datetime="${new Date(endsAt * 1000).toISOString()}">${endsDisplay(endsAt)}</time>${extra ? ` · ${esc(extra)}` : ""}</p>`;
}

/**
 * 一覧 (/polls/ と /polls/?status=past)。題・票数・1 位だけを出し、詳しくは 1 件のページへ。
 * 開催中は 4 つの並びを切り替えられる。「本日締切」は今日 (次の朝 4 時まで) のぶんの下に明日以降を続ける。
 */
export function listPage(rows: PollRow[], cards: Record<string, Card>, past: boolean, nowMs: number, feed: PollFeed = DEFAULT_POLL_FEED): Page {
  const list = (part: PollRow[]) => part
    .map((p, i) => {
      const open = isOpen(p.status, p.ends_at, nowMs);
      const hidden = !!p.hide_interim && open;
      const top = !hidden && p.top_entity_id ? entryView(p.target_type, p.top_entity_id, cards) : null;
      return pollCardHtml({
        id: p.id,
        title: p.title,
        target: p.target_type,
        ...(!past && feed === "ranking" ? { mark: `${i + 1}位 · ${TARGET_LABEL[p.target_type] ?? ""}` } : {}),
        description: p.description,
        totalVotes: p.total_votes,
        open,
        endsHtml: endsLine(open, p.ends_at, !past && feed === "hot" && p.recent_voters ? `2日で${num(p.recent_voters)}人` : null),
        topHtml: top ? rowHtml(top, 1, p.top_vote_count ?? 0) : null,
        hidden,
        link: true,
      });
    })
    .join("");
  const today = !past && feed === "today" ? rows.filter((p) => endsToday(p.ends_at, nowMs)) : null;
  const wrap = (part: PollRow[]) => `<div class="poll-list" data-poll-list>${list(part)}</div>`;
  let body: string;
  if (!rows.length) body = `<p class="u-muted">${past ? "終了したお題はまだありません。" : "開催中のお題はありません。"}</p>`;
  else if (today) {
    const later = rows.filter((p) => !today.includes(p));
    body =
      (today.length ? wrap(today) : `<p class="u-muted">今日締め切るお題はありません</p>`) +
      (later.length ? `<h2 class="poll-list__later">明日以降</h2>${wrap(later)}` : "");
  } else body = wrap(rows);
  const feeds = past
    ? ""
    : `<nav class="poll-feeds" aria-label="並び">` +
      POLL_FEEDS.map((f) => (f.feed === feed ? `<span aria-current="page">${f.label}</span>` : `<a href="${listPath(false, f.feed)}">${f.label}</a>`)).join("") +
      `</nav>`;
  const tabs =
    `<nav class="poll-tabs" aria-label="お題の絞り込み">` +
    (past ? `<a href="/polls/">開催中</a><span aria-current="page">終了</span>` : `<span aria-current="page">開催中</span><a href="/polls/?status=past">終了</a>`) +
    `</nav>`;
  const main =
    `<div class="list-body"><div class="list-head">${crumbs([{ name: "ホーム", path: "/" }, { name: "みんなのお題" }])}` +
    `<div class="list-head__title"><h1>みんなのお題</h1><span class="list-head__count"><span class="num num--medium">${num(today ? today.length : rows.length)}</span><span class="num__unit">件</span></span></div>` +
    tabs +
    `<p class="u-muted">アプリと Web の利用者が出し合ったお題です。ログインすると 1 お題に ${VOTE_LIMIT} 票まで入れられます。</p>` +
    `<a class="btn poll-list__create" href="/polls/new/">お題を作る</a>${feeds}</div>` +
    body +
    `</div>`;
  return {
    head: {
      title: `みんなのお題${past ? " (終了)" : ""} | アイドルライブDB`,
      description: "アイマスのプロデューサーが出し合ったお題と、いまの得票。",
      // 並びが違うだけの一覧は、既定の並びの住所に寄せる。
      canonical: listPath(past),
      robots: "index,follow",
    },
    main,
  };
}

/**
 * お題を作るページ (/polls/new/)。中身は誰が見ても同じ枠だけで、フォームは島 (src/lib/poll-create.ts) が
 * `poll-pick/create.json` (コアが出す選択肢と上限) から組む。ログインしていなければログインへの入口だけが見える。
 */
export function createPage(nowMs: number, days: number[] = CREATE_DAYS_FALLBACK): Page {
  // 見本の締切の行は、いまの時刻から Worker が組んで置く (島は src/ に new Date を書かない)。
  const ends = Object.fromEntries(days.map((d) => [String(d), endsLine(true, newPollEndsAt(nowMs, d))]));
  const main =
    `<div class="list-body"><div class="list-head">${crumbs([{ name: "ホーム", path: "/" }, { name: "みんなのお題", path: "/polls/" }, { name: "お題を作る" }])}` +
    `<div class="list-head__title"><h1>お題を作る</h1></div>` +
    `<p class="u-muted">お題を作って、みんなに推しを投票してもらおう。期間中は誰でも ${VOTE_LIMIT} 票まで投票できます。</p></div>` +
    `<section class="poll-create" data-poll-create data-create-ends="${esc(JSON.stringify(ends))}">` +
    `<a class="btn poll__login" data-create-login href="/notes/login/?next=${encodeURIComponent("/polls/new/")}">ログインしてお題を作る</a>` +
    `<div data-create-body hidden></div>` +
    `</section></div>`;
  return {
    head: {
      title: "お題を作る | みんなのお題 | アイドルライブDB",
      description: "アイマスのお題を作って、みんなに投票してもらう。",
      canonical: "/polls/new/",
      robots: "noindex,follow",
    },
    main,
  };
}

const voteButton = `<button type="button" class="poll-entry__vote" data-poll-vote hidden>投票</button>`;

/**
 * 候補を公演で決めた披露のお題の「候補の公演」(ライブ → 公演 → 歌った曲)。開くと曲が並び、投票もここからできる。
 * 公演の切り替え (`data-cand-day`) は島が出す。JavaScript が無ければ全公演が続けて並ぶ。
 */
function candidateSection(ids: string[], cards: Record<string, Card>): string {
  const lives = candidateLives(ids, cards);
  const showCount = lives.reduce((n, l) => n + l.days.length, 0);
  const row = (e: string): string => {
    const song = cards[`song:${e.split("|")[1]}`]!;
    const v: EntryView = { title: song.title, sub: null, path: song.path, artworkUrl: song.artworkUrl ?? null, themeKey: song.themeKey ?? null, artwork: true };
    return `<li class="poll-entry" data-entity="${esc(e)}">${rowHtml(v, null, null)}${voteButton}</li>`;
  };
  return (
    `<div class="poll__lives"><h2 class="poll__subhead">候補の公演 <span class="num__unit">${showCount}公演</span></h2>` +
    lives
      .map(
        (l) =>
          `<details class="poll-live"><summary><span class="poll-pick__text"><span class="poll-live__name">${esc(l.name)}</span>` +
          `<span class="poll-pick__sub">${esc(l.days.map((d) => d.label).join("・"))} · ${l.count}曲</span></span><span class="chevron" aria-hidden="true">›</span></summary>` +
          (l.days.length > 1
            ? `<div class="poll-live__days" data-cand-days role="group" aria-label="公演" hidden>` +
              l.days.map((d, i) => `<button type="button" class="poll-live__day" data-cand-day="${i}" aria-pressed="${i === 0}"><b>${esc(d.label)}</b>${d.date ? `<span>${esc(d.date)}</span>` : ""}</button>`).join("") +
              `</div>`
            : "") +
          l.days
            .map(
              (d) =>
                `<div data-cand-panel><h3 class="poll-live__head">${esc([d.label, d.date].filter(Boolean).join(" · "))}</h3><ol class="poll__entries">${d.entities.map(row).join("")}</ol></div>`
            )
            .join("") +
          `</details>`
      )
      .join("") +
    `</div>`
  );
}

/** 1 件 (/polls/<id>/)。候補をすべて並べ、島が投票の押し手を重ねるための印を置く。 */
export function pollPage(d: PollDetail, cards: Record<string, Card>, nowMs: number, comments: PollComments | null = null, texts: PollTexts | null = null): Page {
  const p = d.poll;
  const open = isOpen(p.status, p.ends_at, nowMs);
  const hidden = !!d.votes_hidden;
  // 候補を公演で決めたお題は、候補を公演の中に置き、下の一覧は票の入ったものだけにする。
  const scopeIds = p.scope_entity_ids ?? d.entries.map((e) => e.entity_id);
  const byShow = p.target_type === "performance" && p.candidate_scope === "manual" && groupsByShow(scopeIds);
  const rows = d.entries
    .slice(0, MAX_ENTRIES)
    .filter((e) => !byShow || (!hidden && e.vote_count > 0))
    .map((e) => ({ e, v: entryView(p.target_type, e.entity_id, cards) }))
    .filter((x): x is { e: { entity_id: string; vote_count: number }; v: EntryView } => x.v !== null);
  // 順位は札で絞る前の並び (API の票数の順) で数える。札の無い候補 (マスタから消えた) を飛ばしても、
  // その下の候補の順位が繰り上がらない。
  const ranks = competitionRanks(d.entries.map((e) => e.vote_count));
  const rankOf = new Map(d.entries.map((e, i) => [e.entity_id, ranks[i]!]));
  const items = rows
    .map(
      ({ e, v }) =>
        `<li class="poll-entry" data-entity="${esc(e.entity_id)}"${hidden ? "" : ` data-votes="${e.vote_count}"`}>${rowHtml(v, hidden ? null : rankOf.get(e.entity_id) ?? null, hidden ? null : e.vote_count)}` +
        `${voteButton}</li>`
    )
    .join("");
  const canPick = open && (p.candidate_scope === "all" || p.candidate_scope === "brand");
  // 締切後で票があれば、属性別の結果 (男女・年代・P歴・担当) を島が開く。
  const canSegment = !open && p.status === "active" && p.total_votes > 0;
  const main =
    `<div class="list-body"><div class="list-head">${crumbs([{ name: "ホーム", path: "/" }, { name: "みんなのお題", path: "/polls/" }, { name: p.title }])}</div>` +
    `<section class="poll poll--detail" data-poll="${esc(p.id)}" data-poll-target="${esc(p.target_type)}" data-poll-scope="${esc(p.candidate_scope)}"` +
    ` data-poll-open="${open ? "1" : "0"}" data-poll-hidden="${hidden ? "1" : "0"}" data-poll-limit="${VOTE_LIMIT}"` +
    (p.candidate_scope === "brand" ? ` data-poll-brands="${esc((p.scope_brand_ids ?? []).join(","))}"` : "") +
    `>` +
    `<div class="poll__head"><div class="poll__top"><span class="poll__mark">${esc(TARGET_LABEL[p.target_type] ?? "")}</span>` +
    `<span class="poll__votes"><b class="num num--large">${num(p.total_votes)}</b><span class="num__unit">票</span></span></div>` +
    `<h1 class="poll__title">${esc(p.title)}</h1>` +
    endsLine(open, p.ends_at) +
    (p.description ? `<p class="lede lede--small">${esc(p.description)}</p>` : "") +
    `<p class="poll__me" data-poll-me hidden></p>` +
    (open ? `<a class="btn poll__login" data-poll-login href="/notes/login/?next=${encodeURIComponent(`/polls/${p.id}/`)}">ログインして投票する</a>` : "") +
    `</div>` +
    (hidden ? `<p class="poll__note">締切まで順位と票数は伏せています。</p>` : "") +
    (byShow ? candidateSection(scopeIds.slice(0, MAX_ENTRIES), cards) : "") +
    (byShow ? `<h2 class="poll__subhead"${hidden ? " data-poll-mine hidden" : ""}>${hidden ? "あなたの投票" : "ランキング"}</h2>` : "") +
    (items ? `<ol class="poll__entries" data-poll-entries>${items}</ol>` : `<ol class="poll__entries" data-poll-entries></ol>${byShow && hidden ? "" : `<p class="poll__note" data-poll-empty>まだ票がありません。</p>`}`) +
    (canPick ? `<div class="poll__pick" data-poll-pick hidden></div>` : "") +
    `<p class="poll__error" data-poll-error role="status" hidden></p>` +
    (canSegment
      ? `<div class="poll__segments" data-poll-segments><button type="button" class="btn poll-seg__open" data-seg-open aria-expanded="false">属性別の結果を見る</button>` +
        `<div class="poll-seg__body" data-seg-body hidden></div></div>`
      : "") +
    `</section>` +
    (comments && texts ? commentsHtml(comments, texts, p.target_type, cards, p.id) : "") +
    `</div>`;
  return {
    head: {
      title: `${p.title} | みんなのお題 | アイドルライブDB`,
      description: (p.description ?? `${TARGET_LABEL[p.target_type] ?? ""}のお題。いまの得票と、ログインして投票。`).slice(0, 120),
      canonical: `/polls/${p.id}/`,
      robots: p.status === "active" ? "index,follow" : "noindex,follow",
      ogImage: pollOgPath(p, nowMs),
    },
    main,
  };
}

/** 札をまとめて引く (100 件ずつ)。読めなかった分は無いものとして扱う。 */
export async function fetchCards(read: (path: string) => Promise<Response>, keys: string[], strict = false): Promise<Record<string, Card>> {
  const uniq = [...new Set(keys)];
  const chunks: string[][] = [];
  for (let i = 0; i < uniq.length; i += CARD_CHUNK) chunks.push(uniq.slice(i, i + CARD_CHUNK));
  const out: Record<string, Card> = {};
  await Promise.all(
    chunks.map(async (c) => {
      const res = await read(`/cards?keys=${c.map(encodeURIComponent).join(",")}`);
      if (!res.ok) {
        if (strict) throw new Error(`cards ${res.status}`);
        return;
      }
      const body = (await res.json()) as { cards?: Record<string, Card> };
      Object.assign(out, body.cards ?? {});
    })
  );
  return out;
}

/** `/polls/cards.json` の keys (`song:<id>,…`、100 件まで)。不正なら null。 */
export function parseCardsQuery(raw: string | null): string[] | null {
  const keys = [...new Set((raw ?? "").split(",").filter(Boolean))];
  if (keys.length === 0 || keys.length > CARD_CHUNK) return null;
  return keys.every((k) => /^(song|idol|unit|event|show):[^/]{1,200}$/.test(k)) ? keys : null;
}

/** 札 1 枚ぶんのエッジのキャッシュの鍵。 */
export function cardCacheUrl(origin: string, key: string): string {
  return `${origin}/polls/cards/${encodeURIComponent(key)}`;
}

/**
 * 札 1 枚ずつのキャッシュ。get は置いていなければ undefined、「無い札」として置いたなら null。
 */
export type CardCache = {
  get(key: string): Promise<Card | null | undefined>;
  put(key: string, card: Card | null): void;
};

/**
 * 札をキャッシュから 1 枚ずつ引き、置いていない分だけ API に聞いて置く。API が無いと答えた札も null で置く
 * (同じ無い札を何度聞かれても API を読まない)。API が読めなければ投げる (何も置かない)。
 */
export async function cachedCards(keys: string[], cache: CardCache, read: (path: string) => Promise<Response>): Promise<Record<string, Card>> {
  const uniq = [...new Set(keys)];
  const out: Record<string, Card> = {};
  const misses: string[] = [];
  const got = await Promise.all(uniq.map(async (k) => [k, await cache.get(k)] as const));
  for (const [k, card] of got) {
    if (card === undefined) misses.push(k);
    else if (card) out[k] = card;
  }
  if (misses.length === 0) return out;
  const fresh = await fetchCards(read, misses, true);
  for (const k of misses) {
    const card = fresh[k] ?? null;
    cache.put(k, card);
    if (card) out[k] = card;
  }
  return out;
}

function dateDisplay(epoch: number): string {
  return endsDisplay(epoch).slice(0, 10);
}

/**
 * コメントの節。ここでは誰が見ても同じ一覧だけを組む。ログインしている人には島 (src/lib/poll-comments.ts) が
 * 自分の ♥・通報・書く入口を重ねて組み直す。ログインしていなければログインへの入口だけが見える。
 */
export function commentsHtml(c: PollComments, t: PollTexts, target: string, cards: Record<string, Card>, pollId = ""): string {
  const items = c.comments
    .slice(0, MAX_COMMENTS)
    .map((m) => {
      const about = m.entityId ? entryView(target, m.entityId, cards)?.title : null;
      const body = m.status === "hidden" || !m.body ? `<p class="poll-comment__body poll-comment__body--hidden">${esc(t.commentReported)}</p>` : `<p class="poll-comment__body">${esc(m.body)}</p>`;
      return (
        `<li class="poll-comment"><p class="poll-comment__meta"><b>${esc(m.author.name)}</b>` +
        (about ? `<span class="poll-comment__about">${esc(about)}</span>` : "") +
        `<time datetime="${new Date(m.createdAt * 1000).toISOString()}">${dateDisplay(m.createdAt)}</time></p>` +
        body +
        (m.likeCount > 0 ? `<p class="poll-comment__likes"><span aria-hidden="true">♥</span> ${num(m.likeCount)}</p>` : "") +
        `</li>`
      );
    })
    .join("");
  return (
    `<section class="poll-comments" aria-labelledby="poll-comments-title" data-poll-comments>` +
    `<h2 class="poll-comments__title" id="poll-comments-title">${esc(t.commentsTitle)} <span class="num__unit" data-comments-count>${num(c.total)}</span></h2>` +
    `<div data-comments-static>` +
    (items ? `<ol class="poll-comments__list">${items}</ol>` : `<p class="poll__note">${esc(t.commentsEmpty)}</p>`) +
    `<p class="poll__note"><a class="u-underline-hover" href="/notes/login/?next=${encodeURIComponent(`/polls/${pollId}/`)}">${esc(t.commentsInApp)}</a></p>` +
    `</div>` +
    `<div class="poll-comments__island" data-comments-island hidden></div>` +
    `</section>`
  );
}
