// お題のページ (docs/WEB-POLLS.md): Worker が組む一覧と 1 件、中継の口、島の判断。
import { describe, expect, it } from "vitest";
import { MAX_ENTRIES, cachedCards, cardKeys, commentsHtml, createPage, entryView, listApiPath, listPage, listPath, matchPoll, matchPollImage, matchSegments, parseCardsQuery, pollOgPath, pollPage, pollShare, rowHtml, scopeNote, shareCardKeys, type PollBrand, type CardCache, type PollComments, type PollDetail, type PollRow, type PollTexts } from "../worker/polls";
import { tabHtml } from "../src/lib/poll-segments";
import { apiAllowed, safeNext } from "../worker/auth";
import { buttonState, failureMessage, meLine, shareTarget } from "../src/lib/poll-vote";
import { filterRows, performancesOf, pickFiles, type PickRow } from "../src/lib/poll-pick";
import { buildLives, liveSub, orderLives } from "../src/lib/poll-live-pick";
import type { Card } from "../src/lib/poll-view";
import { blocker, createFailure, manualRows, requestBody, setlistCandidates, switchTarget, type Draft } from "../src/lib/poll-create";
import { rowHtml as commentRowHtml, toggleHide } from "../src/lib/poll-comments";
import { candidateLives, competitionRanks, groupsByShow, pollCardHtml } from "../src/lib/poll-view";

const NOW = Date.UTC(2026, 11, 16, 3, 0, 0);
const LATER = Math.floor(NOW / 1000) + 86400;
const EARLIER = Math.floor(NOW / 1000) - 86400;

const cards: Record<string, Card> = {
  "song:s1": { kind: "song", id: "s1", title: "曲<1>", brand: "ミリオン", themeKey: "brand:ml", path: "/songs/s1/", artworkUrl: "https://is1.mzstatic.com/a.jpg" },
  "idol:a": { kind: "idol", id: "a", title: "春香", brand: "765", themeKey: "brand:as", path: "/idols/a/" },
  "idol:b": { kind: "idol", id: "b", title: "千早", brand: "765", path: "/idols/b/" },
  "show:sh": { kind: "show", id: "sh", title: "DAY1", eventName: "10thLIVE", date: "2026-01-01", path: "/shows/sh/" },
};

function detail(over: Partial<PollDetail["poll"]> = {}, entries = [{ entity_id: "s1", vote_count: 5 }], votesHidden = false): PollDetail {
  return {
    ...(votesHidden ? { votes_hidden: true } : {}),
    poll: {
      id: "p1",
      title: "好きな曲",
      description: null,
      target_type: "song",
      ends_at: LATER,
      status: "active",
      candidate_scope: "all",
      scope_brand_ids: null,
      hide_interim: votesHidden,
      total_votes: 5,
      ...over,
    },
    entries,
  };
}

describe("道", () => {
  it("一覧・終了の一覧・1 件を見分け、末尾の / を寄せる", () => {
    expect(matchPoll("/polls/", new URLSearchParams())).toEqual({ kind: "list", past: false, feed: "hot" });
    expect(matchPoll("/polls/", new URLSearchParams("feed=today"))).toEqual({ kind: "list", past: false, feed: "today" });
    expect(matchPoll("/polls/", new URLSearchParams("feed=x"))).toEqual({ kind: "list", past: false, feed: "hot" });
    expect(matchPoll("/polls/", new URLSearchParams("status=past"))).toEqual({ kind: "list", past: true, feed: "hot" });
    expect(matchPoll("/polls/abc-123/", new URLSearchParams())).toEqual({ kind: "poll", id: "abc-123" });
    expect(matchPoll("/polls", new URLSearchParams())).toBe("slash");
    expect(matchPoll("/polls/abc", new URLSearchParams())).toBe("slash");
    expect(matchPoll("/polls/a/b/", new URLSearchParams())).toBeNull();
    expect(matchPoll("/polls/cards.json", new URLSearchParams())).toBeNull();
    expect(matchPoll("/polls/new/", new URLSearchParams())).toEqual({ kind: "create" });
    expect(matchPoll("/polls/new", new URLSearchParams())).toBe("slash");
  });

  it("アプリの共有 URL (/polls/?poll=<id>) はお題ごとのページへ回す。形の違う id は一覧", () => {
    expect(matchPoll("/polls/", new URLSearchParams("poll=27384517-a77f-4d30-b654-84d08b79e105"))).toEqual({ kind: "jump", id: "27384517-a77f-4d30-b654-84d08b79e105" });
    expect(matchPoll("/polls/", new URLSearchParams("poll=a/b"))).toEqual({ kind: "list", past: false, feed: "hot" });
    expect(matchPoll("/polls/", new URLSearchParams("poll="))).toEqual({ kind: "list", past: false, feed: "hot" });
  });
});

describe("お題を作る", () => {
  const base: Draft = {
    target: "pair",
    category: "looks",
    title: "最高のペアは？",
    description: "  ",
    subject: null,
    scope: "manual",
    brands: [],
    manual: [
      { id: "a|b", label: "A × B" },
      { id: "c|d", label: "C × D" },
    ],
    days: 14,
    hideInterim: false,
  };

  it("ページはログインへの入口と島の枠だけで、検索には載せない", () => {
    const p = createPage(NOW);
    expect(p.main).toContain("data-poll-create");
    expect(p.main).toContain(`href="/notes/login/?next=${encodeURIComponent("/polls/new/")}"`);
    expect(p.head.robots).toBe("noindex,follow");
    expect(safeNext("/polls/new/")).toBe("/polls/new/");
  });

  it("一覧から作るページへ行ける", () => {
    expect(listPage([], {}, false, 0).main).toContain('href="/polls/new/"');
  });

  it("中継は作る口と作成枠を通す", () => {
    expect(apiAllowed("POST", "/polls")).toBe(true);
    expect(apiAllowed("GET", "/polls/quota")).toBe(true);
    expect(apiAllowed("PUT", "/polls")).toBe(false);
    expect(apiAllowed("DELETE", "/polls/abc")).toBe(false);
  });

  it("送る本文はアプリと同じ形 (空の説明は送らず、指定候補は選んだ順)", () => {
    expect(requestBody(base)).toEqual({
      title: "最高のペアは？",
      target_type: "pair",
      days: 14,
      candidate_scope: "manual",
      hide_interim: false,
      category: "looks",
      scope_entity_ids: ["a|b", "c|d"],
    });
    const brand = requestBody({ ...base, scope: "brand", brands: ["sc", "ml"], subject: { kind: "idol", id: "ml_x", label: "x" } });
    expect(brand.scope_brand_ids).toEqual(["ml", "sc"]);
    expect(brand.scope_entity_ids).toBeUndefined();
    expect([brand.subject_type, brand.subject_id]).toEqual(["idol", "ml_x"]);
  });

  it("送れない理由を 1 つだけ出す", () => {
    expect(blocker(base, true, false)).toBeNull();
    expect(blocker(base, false, false)).toContain("タイトル");
    expect(blocker({ ...base, category: null }, true, false)).toContain("カテゴリ");
    expect(blocker({ ...base, manual: base.manual.slice(0, 1) }, true, false)).toContain("2 件以上");
    expect(blocker({ ...base, scope: "brand" }, true, false)).toContain("ブランド");
    expect(blocker(base, true, true)).toContain("使い切り");
  });

  it("種類を選ぶまで送れない (開いた直後は未選択)", () => {
    expect(blocker({ ...base, target: null }, true, false)).toBe("何に投票してもらうか選んでください。");
    // 題もカテゴリも空でも、まず種類を求める (上の欄から順に)。
    expect(blocker({ ...base, target: null, title: "", category: null }, false, false)).toContain("何に投票");
  });

  it("見本は種類が未選択なら印字を差し替える", () => {
    const card = { id: "preview", title: "t", target: "", description: null, totalVotes: 0, open: true, endsHtml: "", topHtml: null, hidden: false, link: false };
    expect(pollCardHtml({ ...card, mark: "種類を選ぶと、ここに出ます" })).toContain('<span class="poll__mark">種類を選ぶと、ここに出ます</span>');
    expect(pollCardHtml({ ...card, target: "idol" })).toContain('<span class="poll__mark">アイドル</span>');
  });

  it("種類を替えると指定候補を捨て、同じ組のカテゴリは残す", () => {
    const idol = { wire: "idol", label: "アイドル", subject: true, categories: [{ wire: "looks", label: "外見", hint: "" }] };
    const song = { wire: "song", label: "曲", subject: true, categories: [{ wire: "favorite", label: "名曲", hint: "" }] };
    expect(switchTarget(base, idol)).toMatchObject({ target: "idol", category: "looks", manual: [] });
    expect(switchTarget(base, song)).toMatchObject({ target: "song", category: null });
  });

  it("失敗の言葉", () => {
    expect(createFailure(429, "rate limit")).toContain("使い切り");
    expect(createFailure(400, "title is required")).toContain("title is required");
    expect(createFailure(401, undefined)).toContain("ログイン");
  });
});

describe("候補の見え方", () => {
  it("ペアはアイドル 2 人、披露は公演と曲の札を引く", () => {
    expect(cardKeys("song", "s1")).toEqual(["song:s1"]);
    expect(cardKeys("pair", "a|b")).toEqual(["idol:a", "idol:b"]);
    expect(cardKeys("performance", "sh|s1")).toEqual(["show:sh", "song:s1"]);
    expect(cardKeys("pair", "a")).toEqual([]);
    expect(cardKeys("album", "x")).toEqual([]);
  });

  it("ペアは「A × B」、披露は曲名と公演。札が欠けたら出さない", () => {
    expect(entryView("pair", "a|b", cards)?.title).toBe("春香 × 千早");
    expect(entryView("performance", "sh|s1", cards)).toMatchObject({ title: "曲<1>", sub: "10thLIVE · 2026-01-01", path: "/shows/sh/" });
    expect(entryView("song", "gone", cards)).toBeNull();
    expect(entryView("pair", "a|gone", cards)).toBeNull();
  });

  it("行の文字は escape し、外への道はリンクにしない", () => {
    const html = rowHtml({ title: "<b>x</b>", sub: null, path: "//evil.example/", artworkUrl: null, themeKey: "bad key", artwork: false }, 1, 3);
    expect(html).toContain("&lt;b&gt;x&lt;/b&gt;");
    expect(html).not.toContain("href=");
    expect(html).not.toContain("data-theme");
  });
});

describe("共有画像", () => {
  const brands: PollBrand[] = [
    { brandId: "765as", shortName: "765AS", color: "#f34f6d" },
    { brandId: "876", shortName: "876", color: "#656a75" },
    { brandId: "cg", shortName: "シンデレラ", color: "#2681c8" },
    { brandId: "ml", shortName: "ミリオン", color: "#ffc30b" },
    { brandId: "sidem", shortName: "SideM", color: "#0fbe94" },
    { brandId: "sc", shortName: "シャイニーカラーズ", color: "#8dbbff" },
    { brandId: "gakuen", shortName: "学マス", color: "#f39800" },
  ];
  const shareCards: Record<string, Card> = {
    ...cards,
    "song:s1": { ...cards["song:s1"]!, color: "#ffc30b" },
    "song:s2": { kind: "song", id: "s2", title: "曲2", color: "#8dbbff", path: "/songs/s2/" },
  };

  it("道は /polls/<id>/og.png (カード) と share.png (縦長)。カードの版は 1 時間ごと", () => {
    expect(matchPollImage("/polls/abc-123/og.png")).toEqual({ id: "abc-123", kind: "card" });
    expect(matchPollImage("/polls/abc-123/share.png")).toEqual({ id: "abc-123", kind: "post" });
    expect(matchPollImage("/polls/abc-123/og.jpg")).toBeNull();
    expect(matchPollImage("/polls/a/b/og.png")).toBeNull();
    expect(matchPoll("/polls/abc-123/og.png", new URLSearchParams())).toBeNull();
    const v = Math.floor(NOW / 1000 / 3600);
    expect(pollOgPath({ id: "p1" }, NOW)).toBe(`/polls/p1/og.png?v=${v}`);
    expect(pollPage(detail(), cards, NOW).head.ogImage).toBe(`/polls/p1/og.png?v=${v}`);
  });

  it("アイドルのお題は四角に入れる略称を引き、無ければ名前。曲のお題には付けない", () => {
    const idol = pollShare(detail({ target_type: "idol" }, [{ entity_id: "a", vote_count: 3 }, { entity_id: "b", vote_count: 1 }]), cards, brands, NOW, { a: "はるか" });
    expect(idol.entries.map((e) => e.stamps?.map((m) => m.label))).toEqual([["はるか"], ["千早"]]);
    const pair = pollShare(detail({ target_type: "pair" }, [{ entity_id: "a|b", vote_count: 3 }]), cards, brands, NOW);
    expect(pair.entries[0]?.stamps).toHaveLength(2);
    expect(pollShare(detail(), shareCards, brands, NOW).entries[0]?.stamps).toBeUndefined();
  });

  it("ブランド限定はそのブランドの注釈、それ以外は注釈なし", () => {
    const sc = pollShare(detail({ candidate_scope: "brand", scope_brand_ids: ["sc"] }), shareCards, brands, NOW);
    expect(sc.scopeNote).toBe("シャイニーカラーズ限定");
    expect(sc.open).toBe(true);
    const two = pollShare(detail({ candidate_scope: "brand", scope_brand_ids: ["ml", "cg"] }), shareCards, brands, NOW);
    expect(two.scopeNote).toBe("ミリオン・シンデレラ限定");
    const all = pollShare(detail(), shareCards, brands, NOW);
    expect(all.scopeNote).toBe("");
    // 大半を選んだお題は外したほうを言う。「その他」は数えない。
    const others = [...brands, { brandId: "other", shortName: "Other", color: null }];
    const most = detail({ candidate_scope: "brand", scope_brand_ids: ["765as", "876", "cg", "ml", "sidem", "sc"] });
    expect(pollShare(most, shareCards, others, NOW).scopeNote).toBe("学マス以外");
    expect(scopeNote("学マスで一番好きな曲", [brands[6]!], brands)).toBe("");
    expect(scopeNote("学マスで一番好きな曲", [brands[6]!, brands[5]!], brands)).toBe("学マス・シャイニーカラーズ限定");
    expect(scopeNote("夏の曲", brands, others)).toBe("");
    // 候補指定のお題は scope_brand_ids があってもブランド限定ではない
    expect(pollShare(detail({ candidate_scope: "picked", scope_brand_ids: ["sc"] }), shareCards, brands, NOW).scopeNote).toBe("");
  });

  it("候補は票の多い順に名前と札の色。名前を引けない候補は飛ばし、票の無い候補は数えない", () => {
    const d = detail({}, [
      { entity_id: "s1", vote_count: 5 },
      { entity_id: "gone", vote_count: 3 },
      { entity_id: "s2", vote_count: 2 },
      { entity_id: "s3", vote_count: 0 },
    ]);
    const p = pollShare(d, shareCards, brands, NOW);
    expect(p.entries).toEqual([
      { name: "曲<1>", color: "#ffc30b", votes: 5 },
      { name: "曲2", color: "#8dbbff", votes: 2 },
    ]);
    expect(p.entryCount).toBe(3);
    expect(p.totalVotes).toBe(5);
    expect(p.asOf).toBe(Math.floor(NOW / 1000));
    expect(shareCardKeys(d)).toEqual(["song:s1", "song:gone", "song:s2", "song:s3"]);
  });

  it("伏せたお題は候補を載せず、札も引かない。締め切ったお題は open が false", () => {
    const hidden = detail({}, [{ entity_id: "s1", vote_count: 0 }], true);
    const p = pollShare(hidden, shareCards, brands, NOW);
    expect(p.hidden).toBe(true);
    expect(p.entries).toEqual([]);
    expect(shareCardKeys(hidden)).toEqual([]);
    expect(pollShare(detail({ ends_at: EARLIER }), shareCards, [], NOW).open).toBe(false);
    expect(pollShare(detail({ description: "  " }), shareCards, [], NOW).description).toBeNull();
  });

  it("主役のあるお題は、主役の札を引いて名前を載せる。公演はライブ名も付ける", () => {
    const withSubject = (type: string | null, id: string | null, hidden = false) => detail({ subject_type: type, subject_id: id }, [], hidden);
    const named: Record<string, Card> = {
      ...shareCards,
      "show:d1": { kind: "show", id: "d1", title: "DAY1", eventName: "冬のライブ", path: "/events/e1/" },
      "show:d2": { kind: "show", id: "d2", title: "冬のライブ DAY2", eventName: "冬のライブ", path: "/events/e1/" },
    };
    const name = (d: PollDetail) => pollShare(d, named, brands, NOW).subject;
    expect(shareCardKeys(withSubject("song", "s2"))).toEqual(["song:s2"]);
    // 順位を伏せていても、主役は出す。
    expect(shareCardKeys(withSubject("song", "s2", true))).toEqual(["song:s2"]);
    expect(name(withSubject("song", "s2", true))).toBe("曲2");
    expect(name(withSubject("show", "d1"))).toBe("冬のライブ DAY1");
    expect(name(withSubject("show", "d2"))).toBe("冬のライブ DAY2");
    // 札が無い・主役の無いお題は null。
    expect(name(withSubject("song", "gone"))).toBeNull();
    expect(name(withSubject(null, null))).toBeNull();
    expect(shareCardKeys(withSubject("other", "x"))).toEqual([]);
    // 題に主役の名前が入っていれば、くり返さない。
    expect(pollShare(detail({ title: "曲2をカバーしてほしいペアは？", subject_type: "song", subject_id: "s2" }, []), named, brands, NOW).subject).toBeNull();
  });
});

describe("1 件のページ", () => {
  it("候補に順位と票数、投票の押し手の置き場、ログインの導線を置く", () => {
    const { main, head } = pollPage(detail(), cards, NOW);
    expect(head.canonical).toBe("/polls/p1/");
    expect(main).toContain('data-poll="p1"');
    expect(main).toContain('data-poll-open="1"');
    expect(main).toContain('data-entity="s1"');
    expect(main).toContain("ranking-row__rank");
    expect(main).toContain("曲&lt;1&gt;");
    expect(main).toContain("/notes/login/?next=%2Fpolls%2Fp1%2F");
    expect(main).toContain("data-poll-pick");
  });

  it("伏せたお題は順位も票数も出さない", () => {
    const { main } = pollPage(detail({}, [{ entity_id: "s1", vote_count: 0 }], true), cards, NOW);
    expect(main).toContain("締切まで順位と票数は伏せています");
    expect(main).not.toContain("ranking-row__rank");
    expect(main).not.toContain("ranking-row__metric");
  });

  it("締切後はログインの導線もピッカーも置かない。消えたお題は検索に載せない", () => {
    const { main, head } = pollPage(detail({ ends_at: EARLIER, status: "removed" }), cards, NOW);
    expect(main).toContain('data-poll-open="0"');
    expect(main).not.toContain("data-poll-login");
    expect(main).not.toContain("data-poll-pick");
    expect(head.robots).toBe("noindex,follow");
  });

  it("指定した候補だけのお題にはピッカーを置かない", () => {
    expect(pollPage(detail({ candidate_scope: "manual" }), cards, NOW).main).not.toContain("data-poll-pick");
  });

  it("ブランドで絞るお題は、ピッカーが絞るブランドを置く", () => {
    const { main } = pollPage(detail({ candidate_scope: "brand", scope_brand_ids: ["ml", "<x>"] }), cards, NOW);
    expect(main).toContain('data-poll-brands="ml,&lt;x&gt;"');
    expect(pollPage(detail(), cards, NOW).main).not.toContain("data-poll-brands");
  });
});

describe("順位", () => {
  it("札の無い候補を飛ばしても、下の候補の順位は繰り上がらない", () => {
    const entries = [
      { entity_id: "gone", vote_count: 9 },
      { entity_id: "s1", vote_count: 5 },
    ];
    const { main } = pollPage(detail({}, entries), cards, NOW);
    expect(main).not.toContain('data-entity="gone"');
    expect(main).toMatch(/ranking-row__rank[^>]*>2</);
    expect(main).not.toMatch(/ranking-row__rank[^>]*>1</);
  });

  it("同票は同じ順位で、次は飛ぶ", () => {
    expect(competitionRanks([9, 7, 7, 5])).toEqual([1, 2, 2, 4]);
    expect(competitionRanks([3, 3, 1])).toEqual([1, 1, 3]);
    expect(competitionRanks([])).toEqual([]);
    const { main } = pollPage(detail({}, [{ entity_id: "s1", vote_count: 5 }, { entity_id: "s2", vote_count: 5 }]), { ...cards, "song:s2": { ...cards["song:s1"]!, id: "s2" } }, NOW);
    expect(main.match(/ranking-row__rank[^>]*>1</g)).toHaveLength(2);
  });
});

describe("札の中継 (/polls/cards.json)", () => {
  const memory = () => {
    const store = new Map<string, Card | null>();
    const cache: CardCache = {
      get: async (k) => (store.has(k) ? store.get(k) : undefined),
      put: (k, c) => void store.set(k, c),
    };
    return { store, cache };
  };
  const api = (calls: string[], status = 200) => async (path: string) => {
    calls.push(path);
    const keys = decodeURIComponent(path.split("keys=")[1] ?? "").split(",");
    const body = { cards: Object.fromEntries(keys.filter((k) => cards[k]).map((k) => [k, cards[k]])) };
    return new Response(JSON.stringify(body), { status });
  };

  it("keys は 100 件まで、種類と形が合うものだけ。同じ鍵は 1 つに", () => {
    expect(parseCardsQuery("song:s1,song:s1,idol:a")).toEqual(["song:s1", "idol:a"]);
    expect(parseCardsQuery("")).toBeNull();
    expect(parseCardsQuery("pair:a|b")).toBeNull();
    expect(parseCardsQuery("song:a/b")).toBeNull();
    expect(parseCardsQuery(Array.from({ length: 101 }, (_, i) => `song:${i}`).join(","))).toBeNull();
  });

  it("札は 1 枚ずつ置き、置いていない札だけを API に聞く。無い札も置く", async () => {
    const { store, cache } = memory();
    const calls: string[] = [];
    expect(Object.keys(await cachedCards(["song:s1", "song:none"], cache, api(calls)))).toEqual(["song:s1"]);
    expect(store.get("song:none")).toBeNull();
    // 組み合わせを変えても、置いた札は API に聞かない。
    const got = await cachedCards(["song:none", "idol:a", "song:s1"], cache, api(calls));
    expect(Object.keys(got).sort()).toEqual(["idol:a", "song:s1"]);
    expect(calls).toHaveLength(2);
    expect(calls[1]).toBe("/cards?keys=idol%3Aa");
    // 全部置いてあれば API は読まない。
    await cachedCards(["idol:a", "song:s1"], cache, api(calls));
    expect(calls).toHaveLength(2);
  });

  it("API が読めなければ投げ、何も置かない", async () => {
    const { store, cache } = memory();
    await expect(cachedCards(["song:s1"], cache, api([], 503))).rejects.toThrow();
    expect(store.size).toBe(0);
  });
});

describe("一覧", () => {
  const row = (over: Partial<PollRow> = {}): PollRow => ({
    id: "p1",
    title: "好きな曲",
    description: null,
    target_type: "song",
    ends_at: LATER,
    status: "active",
    candidate_scope: "all",
    hide_interim: false,
    total_votes: 5,
    entry_count: 1,
    top_entity_id: "s1",
    top_vote_count: 5,
    ...over,
  });

  it("題・票数・1 位を出し、そのお題のページへ飛ばす", () => {
    const { main } = listPage([row()], cards, false, NOW);
    expect(main).toContain('href="/polls/p1/"');
    expect(main).toContain("曲&lt;1&gt;");
    expect(main).toContain("投票する");
  });

  it("伏せたお題は 1 位を出さない。終了の一覧は「結果を見る」", () => {
    expect(listPage([row({ hide_interim: 1 })], cards, false, NOW).main).not.toContain("曲&lt;1&gt;");
    expect(listPage([row({ ends_at: EARLIER })], cards, true, NOW).main).toContain("結果を見る");
  });

  it("開催中は 4 つの並びを切り替えられ、既定の急上昇は /polls/ のまま", () => {
    const { main, head } = listPage([row({ recent_voters: 14 })], cards, false, NOW);
    expect(main).toContain('<span aria-current="page">急上昇</span>');
    expect(main).toContain('<a href="/polls/?feed=ranking">ランキング</a>');
    expect(main).toContain("2日で14人");
    expect(head.canonical).toBe("/polls/");
    expect(listPath(false, "hot")).toBe("/polls/");
    expect(listApiPath(false, "hot")).toBe("/polls?kinds=v2&limit=100&sort=hot&order=desc");
    expect(listApiPath(true, "hot")).toBe("/polls?kinds=v2&limit=100&status=past");
    const ranking = listPage([row(), row({ id: "p2" })], cards, false, NOW, "ranking");
    expect(ranking.main).toContain("2位 · 曲");
    expect(ranking.main).toContain('<a href="/polls/">急上昇</a>');
    expect(ranking.head.canonical).toBe("/polls/");
    expect(listPage([row({ ends_at: EARLIER })], cards, true, NOW).main).not.toContain("poll-feeds");
  });

  it("本日締切は朝 4 時で区切り、明日以降を下に続ける", () => {
    // NOW は 12:00 JST。16 時間後の朝 4 時ちょうどまでが今日、17 時間後は明日。
    const at = (h: number) => Math.floor(NOW / 1000) + h * 3600;
    const { main } = listPage([row({ id: "today", ends_at: at(16) }), row({ id: "later", ends_at: at(17) })], cards, false, NOW, "today");
    expect(main).toContain('<span class="num num--medium">1</span>');
    const cut = main.indexOf("明日以降");
    expect(main.indexOf("poll-today")).toBeLessThan(cut);
    expect(main.indexOf("poll-later")).toBeGreaterThan(cut);
    const none = listPage([row({ ends_at: at(17) })], cards, false, NOW, "today").main;
    expect(none).toContain("今日締め切るお題はありません");
  });
});

describe("中継とログインの戻り先", () => {
  it("お題を作る・1 件読み・投票・取り消し・属性だけを通す", () => {
    expect(apiAllowed("GET", "/polls/p1")).toBe(true);
    expect(apiAllowed("POST", "/polls/p1/votes")).toBe(true);
    expect(apiAllowed("DELETE", "/polls/p1/votes/a%7Cb")).toBe(true);
    expect(apiAllowed("GET", "/users/me/voter-attributes")).toBe(true);
    expect(apiAllowed("DELETE", "/polls/p1")).toBe(false);
    expect(apiAllowed("POST", "/polls")).toBe(true);
    expect(apiAllowed("GET", "/polls")).toBe(false);
    expect(apiAllowed("POST", "/polls/p1")).toBe(false);
  });

  it("ログインのあとはお題のページにも戻れる", () => {
    expect(safeNext("/polls/p1/")).toBe("/polls/p1/");
    expect(safeNext("/pollsx/")).toBe("/notes/");
    expect(safeNext("//evil.example/polls/")).toBe("/notes/");
  });
});

describe("島の判断", () => {
  it("古い共有 URL はそのお題のページへ", () => {
    expect(shareTarget("/polls/", "#poll-abc-1")).toBe("/polls/abc-1/");
    expect(shareTarget("/polls/", "#poll-%E0")).toBeNull();
    expect(shareTarget("/polls/", "#poll-a/b")).toBeNull();
    expect(shareTarget("/polls/p1/", "#poll-abc")).toBeNull();
  });

  it("押し手: 入れた候補は取り消せ、残りが無ければ入れられない。締切後は自分の票の印だけ", () => {
    expect(buttonState(true, true, 0)).toEqual({ hidden: false, label: "取り消す", disabled: false, pressed: true });
    expect(buttonState(false, true, 0)).toMatchObject({ label: "投票", disabled: true });
    expect(buttonState(false, true, 2)).toMatchObject({ label: "投票", disabled: false });
    expect(buttonState(false, false, 3).hidden).toBe(true);
    expect(buttonState(true, false, 3)).toMatchObject({ hidden: false, label: "投票済み", disabled: true });
  });

  it("残り票数と失敗の言葉", () => {
    expect(meLine(true, 1, 3)).toBe("あと 2 票入れられます (1 お題 3 票まで)。");
    expect(meLine(true, 3, 3)).toContain("すべて入れました");
    expect(meLine(false, 0, 3)).toBe("このお題には投票していません。");
    expect(failureMessage(409, "vote limit")).toContain("3 票まで");
    expect(failureMessage(409, "Poll has ended")).toContain("締め切られました");
    expect(failureMessage(401, undefined)).toContain("ログイン");
  });
});

describe("候補ピッカー", () => {
  const rows: PickRow[] = [
    { i: "s1", n: "曲A", b: "ml", f: "きょくa\u0001a" },
    { i: "s2", n: "曲B", b: "cg", f: "きょくb" },
    { i: "s3", n: "曲C", f: "きょくc" },
  ];

  it("種類ごとに読む索引。ペアはアイドル、披露は曲・公演・披露の表", () => {
    expect(pickFiles("song")).toEqual(["song"]);
    expect(pickFiles("pair")).toEqual(["idol"]);
    expect(pickFiles("performance")).toEqual(["song", "show", "performances", "lives", "setlists"]);
    expect(pickFiles("album")).toEqual([]);
  });

  it("畳んだ検索語を含む行だけ。空なら出さない。ブランドで絞るとブランドの無い行も落とす", () => {
    expect(filterRows(rows, "", null)).toEqual([]);
    expect(filterRows(rows, "きょく", null).map((r) => r.i)).toEqual(["s1", "s2", "s3"]);
    expect(filterRows(rows, "きょく", new Set(["ml"])).map((r) => r.i)).toEqual(["s1"]);
    expect(filterRows(rows, "きょく", null, 2)).toHaveLength(2);
  });

  it("披露は曲の行から公演の行を引き、同じ公演は 1 つに", () => {
    const shows: PickRow[] = [
      { i: "sh2", n: "DAY2", f: "" },
      { i: "sh1", n: "DAY1", f: "" },
    ];
    const perf = { bySong: [[[0, 3], [0, 9], [1, 5]] as [number, number][]] };
    expect(performancesOf(0, perf, shows).map((p) => [p.show.i, p.position])).toEqual([["sh2", 3], ["sh1", 5]]);
    expect(performancesOf(7, perf, shows)).toEqual([]);
  });
});

describe("締切後の属性別とコメント", () => {
  const texts: PollTexts = { commentsTitle: "コメント", commentReported: "通報が多いため隠しています", commentsEmpty: "まだコメントがありません", commentsInApp: "コメントを書く・通報するのはアプリから" };
  const comments: PollComments = {
    total: 2,
    comments: [
      { id: "c1", body: "<好き>", entityId: "s1", author: { name: "P<1>", publicId: null }, likeCount: 3, status: "published", createdAt: EARLIER },
      { id: "c2", body: "", entityId: null, author: { name: "名無しのP", publicId: null }, likeCount: 0, status: "hidden", createdAt: EARLIER },
    ],
  };

  it("集計の道は /polls/<id>/segments.json だけ", () => {
    expect(matchSegments("/polls/p1/segments.json")).toBe("p1");
    expect(matchSegments("/polls/p1/segments")).toBeNull();
    expect(matchSegments("/polls/a/b/segments.json")).toBeNull();
  });

  it("締切後で票があれば属性別の入口を置き、行に票数を持たせる。開催中には置かない", () => {
    const closed = pollPage(detail({ ends_at: EARLIER }), cards, NOW).main;
    expect(closed).toContain("data-poll-segments");
    expect(closed).toContain('data-votes="5"');
    expect(pollPage(detail(), cards, NOW).main).not.toContain("data-poll-segments");
    expect(pollPage(detail({ ends_at: EARLIER, total_votes: 0 }, []), cards, NOW).main).not.toContain("data-poll-segments");
  });

  it("コメントは escape し、隠したものは本文の代わりに決まった一行。投票先の名前を添える", () => {
    const html = commentsHtml(comments, texts, "song", cards, "p1");
    expect(html).toContain("&lt;好き&gt;");
    expect(html).toContain("P&lt;1&gt;");
    expect(html).toContain("通報が多いため隠しています");
    expect(html).toContain("曲&lt;1&gt;");
    // ログインしていない人にはログインへの入口 (ログインしている人には島が組み直す)。
    expect(html).toContain(`href="/notes/login/?next=${encodeURIComponent("/polls/p1/")}"`);
    expect(html).toContain("data-poll-comments");
    expect(html).toContain("data-comments-island");
    expect(pollPage(detail(), cards, NOW, comments, texts).main).toContain("poll-comments");
    expect(pollPage(detail(), cards, NOW).main).not.toContain("poll-comments");
  });

  it("区分の行は名前を escape し、伏せた区分は注だけ", () => {
    const names = new Map([["s1", "<曲>"]]);
    const html = tabHtml(
      {
        axis: "gender",
        label: "男女",
        winnersOnly: false,
        sections: [
          { key: "female", title: "女性P", votersLabel: "10 人", hiddenNote: null, rows: [{ rank: 1, entityId: "s1", voteCount: 4, overallNote: "全体では 2 位" }] },
          { key: "male", title: "男性P", votersLabel: "", hiddenNote: "人数が少ないため伏せています", rows: [] },
        ],
      },
      names
    );
    expect(html).toContain("&lt;曲&gt;");
    expect(html).toContain("全体では 2 位");
    expect(html).toContain("人数が少ないため伏せています");
  });
});

describe("コメントを書く・♥・通報 (島)", () => {
  const row = {
    id: "c1",
    body: "<好き>",
    entityId: "s1",
    authorName: "P<1>",
    authorPublicId: "pub1",
    likeCount: 2,
    status: "published",
    kind: "comment" as const,
    isMine: false,
    liked: true,
    canLike: true,
    timeLabel: "2時間前",
    badge: null,
    collapsedText: null,
    collapsedAction: null,
    hiddenByAuthor: false,
    canHide: true,
    canReport: true,
    canEdit: false,
  };
  const t = { swipeEdit: "直す", swipeDelete: "消す", swipeHide: "非表示", swipeReport: "通報" };

  it("中継はコメントの口を通す (運営の口は通さない)", () => {
    expect(apiAllowed("GET", "/polls/p1/comments")).toBe(true);
    expect(apiAllowed("GET", "/polls/p1/comments/me")).toBe(true);
    expect(apiAllowed("PUT", "/polls/p1/comment")).toBe(true);
    expect(apiAllowed("DELETE", "/polls/p1/comment")).toBe(true);
    expect(apiAllowed("PUT", "/poll-comments/abc123/like")).toBe(true);
    expect(apiAllowed("DELETE", "/poll-comments/abc123/like")).toBe(true);
    expect(apiAllowed("POST", "/poll-comments/abc123/report")).toBe(true);
    expect(apiAllowed("PUT", "/admin/poll-comments/abc123")).toBe(false);
    expect(apiAllowed("POST", "/polls/p1/comment")).toBe(false);
  });

  it("行は escape し、コアが決めた操作だけを置く", () => {
    const html = commentRowHtml(row, new Map([["s1", "曲<1>"]]), t);
    expect(html).toContain("&lt;好き&gt;");
    expect(html).toContain("P&lt;1&gt;");
    expect(html).toContain("曲&lt;1&gt;");
    expect(html).toContain('data-comment-like aria-pressed="true"');
    expect(html).toContain("data-comment-report");
    expect(html).toContain("data-comment-hide");
    expect(html).not.toContain("data-comment-edit");
    const mine = commentRowHtml({ ...row, isMine: true, canLike: false, canHide: false, canReport: false, canEdit: true }, new Map(), t);
    expect(mine).toContain("data-comment-edit");
    expect(mine).toContain("data-comment-delete");
    expect(mine).not.toContain("data-comment-like");
  });

  it("畳んだ行は言葉と開く・戻すだけ", () => {
    const reported = commentRowHtml({ ...row, kind: "reported", collapsedText: "通報が多いため隠しています", collapsedAction: "表示" }, new Map(), t);
    expect(reported).toContain("data-comment-reveal");
    expect(reported).not.toContain("&lt;好き&gt;");
    const byAuthor = commentRowHtml({ ...row, kind: "hiddenByMe", collapsedText: "非表示にしたコメント", collapsedAction: "戻す", hiddenByAuthor: true }, new Map(), t);
    expect(byAuthor).toContain('data-comment-restore data-author="pub1"');
  });

  it("非表示は同じ id を 1 つだけ持ち、外せる", () => {
    let h = { commentIds: [], authorPublicIds: [] } as { commentIds: string[]; authorPublicIds: string[] };
    h = toggleHide(h, "comment", "c1", true);
    h = toggleHide(h, "comment", "c1", true);
    h = toggleHide(h, "author", "pub1", true);
    expect(h).toEqual({ commentIds: ["c1"], authorPublicIds: ["pub1"] });
    expect(toggleHide(h, "comment", "c1", false).commentIds).toEqual([]);
  });
});

describe("作るページの見本とセトリ", () => {
  it("見本は一覧と同じ 1 枚で、押せない", () => {
    const html = pollCardHtml({
      id: "preview",
      title: "<夏>",
      target: "pair",
      description: null,
      totalVotes: 0,
      open: true,
      endsHtml: '<p class="poll__sub">締切 2026.12.26 10:00</p>',
      topHtml: null,
      hidden: true,
      link: false,
    });
    expect(html).toContain("&lt;夏&gt;");
    expect(html).toContain("ペア");
    expect(html).toContain("締切 2026.12.26 10:00");
    expect(html).toContain("締切まで順位と票数は伏せています。");
    expect(html).not.toContain("<a ");
  });

  it("作るページに期間ごとの締切の行を置く", () => {
    const main = createPage(NOW, [7, 14]).main;
    expect(main).toContain("data-create-ends=");
    expect(main).toContain("&quot;7&quot;");
    expect(main).toContain("&quot;14&quot;");
    expect(main).not.toContain("&quot;30&quot;");
    // 締切は N 日後の、次の朝 4 時 (12/16 12:00 に作るところ)。
    expect(main).toContain("2026.12.24 04:00");
    expect(main).toContain("2026.12.31 04:00");
  });

  it("公演で歌った曲を、曲順で披露の候補にする", () => {
    const shows = [
      { i: "sh2", n: "DAY2", f: "" },
      { i: "sh1", n: "DAY1", f: "" },
    ];
    const songs = [
      { i: "s0", n: "曲A", f: "" },
      { i: "s1", n: "曲B", f: "" },
      { i: "s2", n: "曲C", f: "" },
    ];
    const setlists = { byShow: [[2, 0], [1]] };
    const key = (show: string, song: string) => `${show}|${song}`;
    expect(setlistCandidates("sh2", setlists, shows, songs, key)).toEqual([
      { id: "sh2|s2", label: "曲C (DAY2)", group: "DAY2" },
      { id: "sh2|s0", label: "曲A (DAY2)", group: "DAY2" },
    ]);
    expect(setlistCandidates("sh1", setlists, shows, songs, key)).toEqual([{ id: "sh1|s1", label: "曲B (DAY1)", group: "DAY1" }]);
    expect(setlistCandidates("nope", setlists, shows, songs, key)).toEqual([]);
  });
});

describe("披露をライブから選ぶ", () => {
  const perfCards: Record<string, Card> = Object.fromEntries(
    [
      ...["d1", "d2"].map((d, i): Card => ({ kind: "show", id: d, title: `DAY${i + 1}`, eventName: "10th<LIVE>", date: `2026-01-0${i + 1}`, path: `/shows/${d}/` })),
      ...Array.from({ length: 500 }, (_, i): Card => ({ kind: "song", id: `s${i}`, title: `曲${i}`, path: `/songs/s${i}/` })),
    ].map((c) => [`${c.kind}:${c.id}`, c])
  );
  const perf = (ids: string[], votes: number[] = [], votesHidden = false) =>
    pollPage(
      detail({ target_type: "performance", candidate_scope: "manual", scope_entity_ids: ids }, ids.map((entity_id, i) => ({ entity_id, vote_count: votes[i] ?? 0 })), votesHidden),
      perfCards,
      NOW
    ).main;
  const count = (html: string, s: string) => html.split(s).length - 1;

  it("指定候補の上限 (500 件) まで、どの候補も押せる", () => {
    expect(MAX_ENTRIES).toBe(500);
    const ids = Array.from({ length: 500 }, (_, i) => `${i < 250 ? "d1" : "d2"}|s${i}`);
    const html = perf(ids);
    expect(count(html, "data-poll-vote")).toBe(500);
    expect(html).toContain('data-entity="d2|s499"');
    // まとまりで見せない種類も同じ。
    const songs = Array.from({ length: 500 }, (_, i) => ({ entity_id: `s${i}`, vote_count: 0 }));
    expect(count(pollPage(detail({ candidate_scope: "manual" }, songs), perfCards, NOW).main, "data-poll-vote")).toBe(500);
  });

  it("公演で決めたお題は候補を公演に分け、ランキングは票の入った候補だけ", () => {
    const html = perf(["d1|s1", "d1|s0", "d2|s2", "d2|s3"], [0, 4, 0, 0]);
    const [lives, ranking] = html.split("ランキング</h2>") as [string, string];
    expect(lives).toContain("候補の公演");
    expect(lives).toContain("10th&lt;LIVE&gt;");
    expect(lives).toContain("DAY1・DAY2 · 4曲");
    // セトリの順 (候補に入れた順) のまま。
    expect(lives.indexOf("d1|s1")).toBeLessThan(lives.indexOf("d1|s0"));
    expect(count(ranking, "data-entity")).toBe(1);
    expect(ranking).toContain('data-entity="d1|s0"');
  });

  it("伏せたお題は順位の代わりに「あなたの投票」(票を入れるまで見出しごと隠す)", () => {
    const html = perf(["d1|s0", "d1|s1"], [], true);
    expect(html).toContain("data-poll-mine hidden>あなたの投票");
    expect(html).not.toContain("ランキング");
    expect(html).not.toContain("まだ票がありません");
  });

  it("1 曲を公演ごとに比べるお題は、今までどおり 1 本の一覧", () => {
    const ids = ["d1|s0", "d2|s0"];
    expect(groupsByShow(ids)).toBe(false);
    expect(perf(ids)).not.toContain("候補の公演");
    expect(groupsByShow(["d1|s0", "d1|s1", "d2|s0", "d2|s1"])).toBe(true);
    expect(groupsByShow([])).toBe(false);
  });

  it("同じ日に同じ名前の公演は、2 つ目から番号を添える", () => {
    const show = (id: string) => ({ ...perfCards["show:d1"]!, key: `show:${id}` });
    const cards = { ...perfCards, "show:x2": show("x2"), "show:x1": show("x1") };
    const [live] = candidateLives(["x2|s1", "x1|s1"], cards);
    expect(live!.days.map((d) => d.showId)).toEqual(["x1", "x2"]);
    expect(live!.days[1]!.label).toBe(`${live!.days[0]!.label} (2)`);
  });

  it("候補のまとまりは札の無い候補を飛ばし、公演は日付の順", () => {
    expect(candidateLives(["d2|s0", "d1|s1", "gone|s1", "d1|none"], perfCards)).toEqual([
      {
        name: "10th<LIVE>",
        count: 2,
        days: [
          { showId: "d1", label: "DAY1", date: "2026-01-01", entities: ["d1|s1"] },
          { showId: "d2", label: "DAY2", date: "2026-01-02", entities: ["d2|s0"] },
        ],
      },
    ]);
  });

  const row = (i: string, n: string, b: string | null = null, s: string | null = null): PickRow => ({ i, n, s, b, f: n });
  const data = {
    lives: {
      rows: [row("e2", "新しいライブ", "ml", "2026-02-01 (日)"), row("e1", "古いライブ", "cg")],
      shows: [[{ r: 0, l: "DAY1", d: "2/1（日）" }, { r: 1, l: "DAY2", d: "2/2（月）" }], [{ r: 2, l: "1/1（木）", d: "" }]],
    },
    setlists: { byShow: [[1, 0], [2], [0]] },
    shows: [row("a", "A"), row("b", "B"), row("c", "C")],
    songs: [row("s0", "曲0", "ml"), row("s1", "曲1", "cg"), row("s2", "曲2", "cg")],
    key: (show: string, song: string) => `${show}|${song}`,
  };

  it("ライブの行とセトリ。ブランドで絞ると曲の無い公演を落とす", () => {
    const all = buildLives(data, null);
    expect(all.map((l) => [l.id, liveSub(l)])).toEqual([
      ["e2", "2026-02-01 (日) · 2公演 · 3曲"],
      ["e1", "1公演 · 1曲"],
    ]);
    expect(all[0]!.days[0]!.songs.map((s) => s.id)).toEqual(["a|s1", "a|s0"]);
    expect(all[0]!.days[0]!.songs[0]!.label).toBe("曲1 (新しいライブ DAY1)");
    const ml = buildLives(data, new Set(["ml"]));
    expect(ml.map((l) => [l.id, l.days.map((d) => d.label), l.songCount])).toEqual([
      ["e2", ["DAY1"], 1],
      ["e1", ["1/1（木）"], 1],
    ]);
  });

  it("参加したライブを先に、検索は両方に効く", () => {
    const all = buildLives(data, null);
    const attended = (s: string) => s === "c";
    expect(orderLives(all, "", attended)).toMatchObject({ mine: [{ id: "e1" }], rest: [{ id: "e2" }] });
    expect(orderLives(all, "新しい", attended)).toMatchObject({ mine: [], rest: [{ id: "e2" }] });
  });

  it("作る画面の指定候補は、公演で選んだぶんを 1 行にまとめる", () => {
    const g = (id: string, label: string) => ({ id, label, group: "ライブ DAY1" });
    expect(manualRows([g("a|s0", "曲0"), { id: "b|s0", label: "曲0 (B)" }, g("a|s1", "曲1")])).toEqual([
      { label: "ライブ DAY1", sub: "2曲", ids: ["a|s0", "a|s1"] },
      { label: "曲0 (B)", sub: null, ids: ["b|s0"] },
    ]);
    expect(manualRows([g("a|s0", "曲0")])).toEqual([{ label: "曲0", sub: null, ids: ["a|s0"] }]);
  });
});
