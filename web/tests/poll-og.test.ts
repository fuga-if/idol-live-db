/**
 * お題の共有画像 (worker/poll-og.ts)。折り返し・文言・SVG に載る値。PNG にできるかは resvg で 1 枚ずつ組んで見る。
 */
import { readFileSync } from "node:fs";
import { initWasm, Resvg } from "@resvg/resvg-wasm";
import { describe, expect, it } from "vitest";
import {
  CARD_H,
  CARD_W,
  EMPTY_NOTE,
  HIDDEN_NOTE,
  POLL_FONT,
  POST_MAX_H,
  POST_W,
  asOfLabel,
  barColor,
  cardDeadline,
  chunks,
  ellipsize,
  footLabel,
  nightPalette,
  pollCardSvg,
  pollPostSvg,
  postDeadline,
  titleFit,
  wrapSeed,
  type PollShare,
} from "../worker/poll-og";

// 2027-01-12 23:59 JST
const ENDS = Date.UTC(2027, 0, 12, 14, 59) / 1000;
// 2026-12-22 13:05 JST
const NOW = Date.UTC(2026, 11, 22, 4, 5) / 1000;

const share = (over: Partial<PollShare> = {}): PollShare => ({
  title: "いちばん好きなシャニマスの冬の曲",
  description: "冬に聴きたくなる曲を3つまで。",
  scopeNote: "シャイニーカラーズ限定",
  bandColors: ["#8dbbff"],
  endsAt: ENDS,
  open: true,
  hidden: false,
  entries: [
    { name: "Mythmaker", color: "#8dbbff", votes: 312 },
    { name: "スーパー・ラバーズ", color: "#8dbbff", votes: 268 },
    { name: "ヒカリのdestination", color: "#8dbbff", votes: 201 },
    { name: "ハピリリ", color: "#8dbbff", votes: 143 },
    { name: "Resonance+", color: "#8dbbff", votes: 97 },
    { name: "Sweet Memorys", color: "#8dbbff", votes: 64 },
  ],
  entryCount: 12,
  totalVotes: 1284,
  asOf: NOW,
  ...over,
});

/** 折り返した行をつないだ文字。 */
const words = (svg: string) => [...svg.matchAll(/<text[^>]*>([^<]*)</g)].map((m) => m[1]).join("");

describe("折り返し", () => {
  it("言葉の途中で切らない (漢字・カナ・英数の連なりに続くひらがなを付ける)", () => {
    expect(chunks("いちばん好きなシャニマスの冬の曲")).toEqual(["い", "ち", "ば", "ん", "好きな", "シャニマスの", "冬の", "曲"]);
    expect(chunks("2026年いちばん")).toEqual(["2026年いちばん"]);
    expect(wrapSeed("いちばん好きなシャニマスの冬の曲", 12 * 60, 60, "k", 3)).toEqual(["いちばん好きな", "シャニマスの冬の曲"]);
    // 1 行に収まらないかたまりは送り仮名の手前で分ける (「2026年」で切り、「2026」「年いちば…」にしない)。
    expect(wrapSeed("2026年いちばん聴いた曲", 8 * 60, 60, "k", 3)).toEqual(["2026年", "いちばん聴いた曲"]);
  });

  it("句読点を行頭に置かず、行数を越えたら … で終える", () => {
    const lines = wrapSeed("あいうえお。かきくけこ", 5 * 30, 30, "b", 3);
    expect(lines[0]).toBe("あいうえお。");
    const cut = wrapSeed("あ".repeat(40), 10 * 30, 30, "b", 2);
    expect(cut).toHaveLength(2);
    expect(cut[1]!.endsWith("…")).toBe(true);
    expect(ellipsize("ヒカリのdestination", 200, 30, "b").endsWith("…")).toBe(true);
    expect(ellipsize("約束", 200, 30, "b")).toBe("約束");
  });

  it("題は最後の行に 1〜2 字だけ取り残されない大きさにする", () => {
    const t = titleFit("アイマスで一番泣いた曲", 780, [72, 64, 56], 3);
    expect(t.lines.length === 1 || [...t.lines[t.lines.length - 1]!].length > 2).toBe(true);
  });
});

describe("文言", () => {
  it("締切・時点・下の行", () => {
    expect(cardDeadline(ENDS, true)).toBe("1/12（火）23:59 締切");
    expect(cardDeadline(ENDS, false)).toBe("1/12（火）23:59 終了");
    expect(postDeadline(ENDS)).toBe("1月12日（火）23:59");
    expect(asOfLabel(NOW)).toBe("12/22 13:05 時点");
    expect(footLabel(share(), 6)).toBe("12/22 13:05 時点　合計 1,284 票　ほか 6 件");
    expect(footLabel(share({ hidden: true, entries: [] }), 0)).toBe("12/22 13:05 時点");
  });

  it("棒の色は候補の色を少し落とす。色が無ければ灰", () => {
    expect(barColor("#ffffff")).toBe("#d9d9d9");
    expect(barColor(null)).toBe("#8a8494");
    expect(barColor("red;")).toBe("#8a8494");
  });
});

describe("リンクのカード (2:1)", () => {
  it("黒地に、題・ブランド・締切・1〜3 位を無害化して載せる", () => {
    const svg = pollCardSvg(share({ title: "<好き> & 嫌い" }));
    expect(svg).toContain(`width="${CARD_W}" height="${CARD_H}"`);
    expect(svg).toContain(`font-family="${POLL_FONT}"`);
    expect(svg).toContain("&lt;好き&gt; &amp; 嫌い");
    expect(svg).toContain(">シャイニーカラーズ限定<");
    expect(svg).toContain(">1/12（火）23:59 締切<");
    expect(svg).toContain(">Mythmaker<");
    expect(svg).toContain(">スーパー・<");
    expect(svg).not.toContain(">ハピリリ<");
    expect(svg).toContain("ほか 9 件");
    // 曲は名前の札。判子は置かない (円は地の飾りの 2 つだけ)。
    expect(svg.match(/<circle/g)).toHaveLength(2);
    expect(svg).not.toMatch(/Gradient|filter=/);
  });

  it("伏せたお題は候補を並べない。票が無ければその一行", () => {
    const hidden = pollCardSvg(share({ hidden: true, entries: [], entryCount: 0 }));
    expect(words(hidden)).toContain(HIDDEN_NOTE);
    expect(hidden).not.toContain(">1<");
    expect(hidden).not.toContain("合計");
    expect(words(pollCardSvg(share({ entries: [], entryCount: 0 })))).toContain(EMPTY_NOTE);
  });

  it("アイドルは略称の判子、ペアは 2 つ重ねる", () => {
    const mizuki = { label: "瑞希", color: "#99b7dc" };
    const chihaya = { label: "千早", color: "#2743d2" };
    const idol = pollCardSvg(share({ entries: [{ name: "真壁瑞希", color: "#99b7dc", votes: 45, stamps: [mizuki] }], entryCount: 1 }));
    expect(idol.match(/<circle/g)).toHaveLength(3);
    expect(idol).toContain(">瑞希<");
    expect(idol).toContain(">真壁瑞希<");
    const pair = pollCardSvg(share({ entries: [{ name: "真壁瑞希 × 如月千早", color: "#99b7dc", votes: 4, stamps: [mizuki, chihaya] }], entryCount: 1 }));
    expect(pair.match(/<circle/g)).toHaveLength(4);
  });

  it("名前の札は言葉の途中で折らず、「ー」を行頭に置かない", () => {
    const names = ["サンタクロースには早すぎる", "放課後クライマックスガールズ", "ヒカリのdestination"];
    const svg = pollCardSvg(share({ entries: names.map((name, i) => ({ name, color: null, votes: 9 - i })) }));
    expect(svg).toContain(">サンタクロース<");
    expect(svg).not.toMatch(/>[ーァィゥェォッャュョ]/);
    for (const n of names) expect(words(svg)).toContain(n);
  });

  it("長い題は字を小さくして 6 行まで入れる", () => {
    const title = "秋葉原に着いたよ。降りないの？「違うよ、この人は10駅先の池袋で降りるんだよ」このBに当てはまるアイドルは？";
    expect(words(pollCardSvg(share({ title })))).toContain(title);
  });

  it("黒地の差し色は明るさを寄せ、色の無い候補は灰色にする", () => {
    expect(nightPalette("#000080").accent).not.toBe("#000080");
    expect(nightPalette(null)).toEqual(nightPalette("bad"));
  });
});

describe("投稿に付ける縦長", () => {
  it("同票は同じ順位で、次は飛ぶ (カードも同じ)", () => {
    const entries = [37, 21, 7, 7, 6].map((votes, i) => ({ name: `曲${"あいうえお"[i]}`, color: null, votes }));
    const ranks = (svg: string) => [...svg.matchAll(/text-anchor="end"[^>]*>([1-9])</g)].map((m) => m[1]);
    // 右寄せの 1 桁の数は、順位と 1 桁の票数 (1 行ずつ、順位が先)。
    expect(ranks(pollPostSvg(share({ entries })).svg)).toEqual(["2", "3", "7", "3", "7", "5", "6"]);
    expect(ranks(pollCardSvg(share({ entries })))).toEqual(["7"]);
    expect([...pollCardSvg(share({ entries: entries.slice(1) })).matchAll(/font-size="(?:40|52)"[^>]*>(\d)</g)].map((m) => m[1])).toEqual(["2", "1", "2"]);
  });

  it("1 位と 2〜6 位、高さは中身に合わせて 2:1〜3:4", () => {
    const many = pollPostSvg(share());
    expect(many.svg).toContain(">Sweet Memorys<");
    expect(many.svg).toContain(">締切<");
    expect(many.svg).toContain(">1月12日（火）23:59<");
    expect(many.height).toBeLessThanOrEqual(POST_MAX_H);
    const hidden = pollPostSvg(share({ hidden: true, entries: [], entryCount: 0 }));
    expect(hidden.height).toBeLessThan(many.height);
    expect(hidden.height).toBeGreaterThanOrEqual(POST_W / 2);
    expect(hidden.svg).toContain(HIDDEN_NOTE);
    expect(pollPostSvg(share({ open: false })).svg).toContain(">終了<");
  });

  it("resvg で PNG にできる", async () => {
    await initWasm(readFileSync("node_modules/@resvg/resvg-wasm/index_bg.wasm")).catch(() => undefined);
    const fonts = ["Regular", "Bold", "ExtraBold"].map((w) => readFileSync(`public/fonts/og/LINESeedJP-${w}.ttf`));
    for (const svg of [pollCardSvg(share()), pollPostSvg(share()).svg]) {
      const png = new Resvg(svg, { font: { fontBuffers: fonts, defaultFontFamily: POLL_FONT, loadSystemFonts: false } }).render().asPng();
      expect([...png.subarray(1, 4)].map((c) => String.fromCharCode(c)).join("")).toBe("PNG");
    }
  });
});
