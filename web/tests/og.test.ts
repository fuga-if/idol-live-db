/**
 * ノートの共有画像 (worker/og.ts)。折り返しの規則と、SVG に載る値。PNG にできるかは resvg で 1 枚組んで見る。
 */
import { readFileSync } from "node:fs";
import { initWasm, Resvg } from "@resvg/resvg-wasm";
import { describe, expect, it } from "vitest";
import { OG_FONT, ogSvg, wrap } from "../worker/og";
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
