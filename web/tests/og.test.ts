/**
 * ノートの共有画像 (worker/og.ts)。折り返しの規則と、SVG に載る値。PNG にできるかは resvg で 1 枚組んで見る。
 */
import { readFileSync } from "node:fs";
import { initWasm, Resvg } from "@resvg/resvg-wasm";
import { describe, expect, it } from "vitest";
import { OG_FONT, ogSvg, pollOgSvg, pollStubDate, wrap, type PollOg } from "../worker/og";
import { notePage, ogPath, type NoteItem } from "../worker/render";

const note = (over: Partial<NoteItem> = {}): NoteItem => ({
  id: "abc123",
  kind: "report",
  title: "DAY2 で泣いた",
  preview: null,
  charCount: 1800,
  showId: null,
  likeCount: 0,
  publishedAt: "2026-12-01 10:00:00",
  updatedAt: "2026-12-02 03:04:05",
  author: { name: "ふが <P>", publicId: "w1" },
  ...over,
});

describe("wrap", () => {
  it("句読点・閉じ括弧を行頭に置かない", () => {
    const lines = wrap("あいうえお。かきくけこ", 5, 3);
    expect(lines[0]).toBe("あいうえお。");
    expect(lines[1]).toBe("かきくけこ");
  });

  it("開き括弧を行末に置かない", () => {
    const lines = wrap("あいうえ「かきく」", 5, 3);
    expect(lines[0]).toBe("あいうえ");
    expect(lines[1]!.startsWith("「")).toBe(true);
  });

  it("英単語の途中で切らない", () => {
    const lines = wrap("あい Wandering Dream", 8, 3);
    expect(lines.every((l) => !/[a-z]$/.test(l) || /(Wandering|Dream)$/.test(l))).toBe(true);
  });

  it("行数を越えたら最後を … で終える", () => {
    const lines = wrap("あ".repeat(40), 10, 2);
    expect(lines).toHaveLength(2);
    expect(lines[1]!.endsWith("…")).toBe(true);
  });
});

describe("ogSvg", () => {
  it("題・書いた人・種類を文字の無害化をして載せる", () => {
    const svg = ogSvg(note({ title: "<泣いた> & 笑った" }));
    expect(svg).toContain("&lt;泣いた&gt; &amp; 笑った");
    expect(svg).toContain("ふが &lt;P&gt;");
    expect(svg).toContain("参戦レポ");
    expect(svg).not.toMatch(/Gradient|filter=/);
  });

  it("公演を付けたら半券に日付、色は公演の帯", () => {
    const show = { title: "DAY2", eventName: "7thLIVE", date: "2026-11-29", venue: null, color: "#8dbbff", path: "/shows/x/", songCount: 30 };
    const svg = ogSvg(note({ shows: [show] }));
    expect(svg).toContain(">NOV<");
    expect(svg).toContain(">29<");
    expect(svg).toContain("#8dbbff");
    expect(ogSvg(note())).toContain(">NOTE<");
  });

  it("resvg で PNG にできる", async () => {
    await initWasm(readFileSync("node_modules/@resvg/resvg-wasm/index_bg.wasm"));
    const fonts = ["Bold", "Black"].map((w) => readFileSync(`public/fonts/og/ZenKakuGothicNew-${w}.ttf`));
    const png = new Resvg(ogSvg(note()), { font: { fontBuffers: fonts, defaultFontFamily: OG_FONT, loadSystemFonts: false } }).render().asPng();
    expect([...png.subarray(1, 4)].map((c) => String.fromCharCode(c)).join("")).toBe("PNG");
  });
});

describe("記事の head", () => {
  it("共有画像は更新日時の版付きの道", () => {
    expect(ogPath(note())).toBe("/notes/abc123/og.png?v=202612020304052");
    const page = notePage({ note: note(), html: "" }, "https://idollivedb.fugaapp.site");
    expect(page.head.ogImage).toBe("/notes/abc123/og.png?v=202612020304052");
  });
});

describe("pollOgSvg (お題の共有画像)", () => {
  // 2027-01-04 23:59 JST
  const poll = (over: Partial<PollOg> = {}): PollOg => ({
    title: "真崎エリカが関わっている楽曲総選挙",
    endsAt: Date.UTC(2027, 0, 4, 14, 59) / 1000,
    open: true,
    brandLabel: "",
    bandColors: ["#f34f6d", "#2681c8"],
    ...over,
  });

  it("半券は日本時間の締切の月・日・曜日", () => {
    expect(pollStubDate(Date.UTC(2027, 0, 4, 14, 59) / 1000)).toEqual({ top: "JAN", big: "04", bottom: "MON" });
    // UTC では 1/4 でも日本時間では 1/5
    expect(pollStubDate(Date.UTC(2027, 0, 4, 15, 30) / 1000)).toEqual({ top: "JAN", big: "05", bottom: "TUE" });
  });

  it("題・ブランド名を無害化して載せ、締切前は「締切」、後は「終了」", () => {
    const svg = pollOgSvg(poll({ title: "<好き> & 嫌い", brandLabel: "シャイニーカラーズ" }));
    expect(svg).toContain("&lt;好き&gt; &amp; 嫌い");
    expect(svg).toContain(">みんなの投票<");
    expect(svg).toContain(">シャイニーカラーズ<");
    expect(svg).toContain(">締切<");
    expect(svg).toContain(">JAN<");
    expect(svg).toContain(">04<");
    expect(svg).toContain("アイドルライブDB のお題");
    expect(pollOgSvg(poll({ open: false }))).toContain(">終了<");
    expect(svg).not.toMatch(/Gradient|filter=/);
  });

  it("帯は色を上から積む。1 色なら 1 本、無ければスタンプの赤", () => {
    const many = pollOgSvg(poll());
    expect(many).toContain('clip-path="url(#band)"');
    expect(many).toContain("#f34f6d");
    expect(many).toContain("#2681c8");
    expect(pollOgSvg(poll({ bandColors: ["#8dbbff"] }))).not.toContain("clipPath");
    expect(pollOgSvg(poll({ bandColors: ["red;x"] }))).not.toContain("red;x");
  });

  it("resvg で PNG にできる", async () => {
    await initWasm(readFileSync("node_modules/@resvg/resvg-wasm/index_bg.wasm")).catch(() => undefined);
    const fonts = ["Bold", "Black"].map((w) => readFileSync(`public/fonts/og/ZenKakuGothicNew-${w}.ttf`));
    const png = new Resvg(pollOgSvg(poll()), { font: { fontBuffers: fonts, defaultFontFamily: OG_FONT, loadSystemFonts: false } }).render().asPng();
    expect([...png.subarray(1, 4)].map((c) => String.fromCharCode(c)).join("")).toBe("PNG");
  });
});
