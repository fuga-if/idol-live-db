// 回収率と未回収の一覧 (/collection/): Worker が描くページ、道、中継の口。
import { describe, expect, it } from "vitest";
import { apiAllowed, safeNext } from "../worker/auth";
import { collectionPage, matchCollection, type SharedCollection } from "../worker/collection";
import { loginPage } from "../worker/render";
import { barHtml, percent } from "../src/lib/collection/view";

const shared = (over: Partial<SharedCollection> = {}): SharedCollection => ({
  scopeKind: "brand",
  brandId: "ml",
  name: null,
  date: "2026-12-30",
  collected: 1,
  total: 4,
  performedCollected: 1,
  performedTotal: 3,
  performed: [{ title: "曲<1>", singer: "春日未来", path: "/songs/s1/", themeKey: "brand:ml", artworkUrl: "https://evil.example/a.jpg", count: 12, frequency: "staple" }],
  unperformed: [{ title: "曲2", singer: null, path: "//evil.example/", themeKey: "brand:ml", artworkUrl: null }],
  ...over,
});
const brands = [{ brandId: "ml", shortName: "ミリオン" }];

describe("シェアされた未回収の一覧", () => {
  it("道は /collection/<id>/ だけ。/collection/ は静的ページに任せる", () => {
    expect(matchCollection("/collection/abcd2345efgh6789/")).toEqual({ id: "abcd2345efgh6789" });
    expect(matchCollection("/collection/abcd2345efgh6789")).toBe("slash");
    expect(matchCollection("/collection/")).toBeNull();
    expect(matchCollection("/collection/../notes/")).toBeNull();
  });

  it("題・数・曲を描き、文字は逃がし、検索に載せない", () => {
    const p = collectionPage("abcd2345", shared(), brands);
    expect(p.head.robots).toBe("noindex,follow");
    expect(p.head.title).toBe("ミリオンの未回収 2曲 | アイドルライブDB");
    expect(p.main).toContain("曲&lt;1&gt;");
    expect(p.main).toContain("2026年12月30日の記録");
    expect(p.main).toContain("定番");
    expect(p.main).toContain("まだ披露されていない曲");
    // 外の画像・外への道は出さない。style 属性は CSP で落ちるので書かない。
    expect(p.main).not.toContain("evil.example");
    expect(p.main).not.toMatch(/\sstyle=/);
  });

  it("名前は API が返したときだけ出る", () => {
    expect(collectionPage("abcd2345", shared({ name: "ミズキ<P>" }), brands).main).toContain("ミズキ&lt;P&gt;");
    expect(collectionPage("abcd2345", shared({ scopeKind: "myPick", brandId: null }), brands).main).toContain("担当のオリ曲の未回収 2曲");
  });
});

describe("自分の回収率", () => {
  it("中継するのは自分のリンクの口だけ", () => {
    expect(apiAllowed("POST", "/me/collection-shares")).toBe(true);
    expect(apiAllowed("GET", "/me/collection-shares")).toBe(true);
    expect(apiAllowed("DELETE", "/me/collection-shares/abcd2345")).toBe(true);
    expect(apiAllowed("PUT", "/me/collection-shares/abcd2345")).toBe(false);
  });

  it("ログインのあとに戻れて、ログインの画面はブログの話をしない", () => {
    expect(safeNext("/collection/")).toBe("/collection/");
    expect(safeNext("/collection/x")).toBe("/notes/");
    expect(loginPage("/collection/", null, { apple: true, google: true }).main).not.toContain("ノート");
  });

  it("割合と棒", () => {
    expect(percent(1, 3)).toBe(33);
    expect(percent(0, 0)).toBe(0);
    expect(barHtml({ id: "ml", name: "ミリオン", color: null, themeKey: "brand:ml", collected: 1, total: 4, permille: 250 }, "/collection/?scope=ml")).toContain('width="250"');
  });
});
