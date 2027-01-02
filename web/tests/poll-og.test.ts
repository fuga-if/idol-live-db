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
  POST_PX,
  POST_W,
  asOfLabel,
  cardDeadline,
  chunks,
  ellipsize,
  footLabel,
  pollCardSvg,
  pollPostSvg,
  posterColors,
  printable,
  tileColors,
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
  subject: null,
  scopeNote: "シャイニーカラーズ限定",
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
    expect(wrapSeed("いちばん好きなシャニマスの冬の曲", 12 * 60, 60, 3)).toEqual(["いちばん好きな", "シャニマスの冬の曲"]);
    // 1 行に収まらないかたまりは送り仮名の手前で分ける (「2026年」で切り、「2026」「年いちば…」にしない)。
    expect(wrapSeed("2026年いちばん聴いた曲", 8 * 60, 60, 3)).toEqual(["2026年", "いちばん聴いた曲"]);
  });

  it("句読点を行頭に置かず、行数を越えたら … で終える", () => {
    const lines = wrapSeed("あいうえお。かきくけこ", 5 * 30, 30, 3);
    // 手前の 1 字を連れて次の行へ送り、幅からはみ出させない。
    expect(lines.slice(0, 2)).toEqual(["あいうえ", "お。かきく"]);
    const cut = wrapSeed("あ".repeat(40), 10 * 30, 30, 2);
    expect(cut).toHaveLength(2);
    expect(cut[1]!.endsWith("…")).toBe(true);
    expect(ellipsize("ヒカリのdestination", 200, 30).endsWith("…")).toBe(true);
    expect(ellipsize("約束", 200, 30)).toBe("約束");
  });

  it("括弧は行末に残さず、長いつながりは記号の後ろで分ける", () => {
    expect(wrapSeed("天の声(ナレーション)役", 6 * 30, 30, 3)[0]).toBe("天の声");
    expect(wrapSeed("GRAND-NEW UNIVERSE", 280, 40, 3)).toEqual(["GRAND-", "NEW", "UNIVERSE"]);
    // 「☆」だけ、「e!」だけを次の行に残さない。
    expect(wrapSeed("The Sky☆", 180, 40, 3)).toEqual(["The", "Sky☆"]);
    expect(chunks("１ヶ月１万円生活")).toEqual(["１ヶ月", "１万円生活"]);
  });
});

describe("文言", () => {
  it("締切・時点・下の行", () => {
    expect(cardDeadline(ENDS, true)).toBe("1/12（火）23:59 締切");
    expect(cardDeadline(ENDS, false)).toBe("1/12（火）23:59 終了");
    expect(asOfLabel(NOW)).toBe("12/22 13:05 時点");
    expect(footLabel(share(), 6)).toBe("12/22 13:05 時点　合計 1,284 票　ほか 6 件");
    expect(footLabel(share({ hidden: true, entries: [] }), 0)).toBe("12/22 13:05 時点");
  });
});

/** 四角 (地の 1 枚を除く)。 */
const tiles = (svg: string) => [...svg.matchAll(/<rect x="([\d.]+)" y="([\d.]+)" width="([\d.]+)" height="([\d.]+)"/g)].slice(1).map((m) => m.slice(1, 5).map(Number));
/** 名前と順位の字の大きさ。 */
const sizeOf = (svg: string, s: string) => Number(svg.match(new RegExp(`font-size="([\\d.]+)"[^>]*>${s}<`))?.[1]);
const marks = {
  mizuki: { label: "瑞希", color: "#99b7dc" },
  chihaya: { label: "千早", color: "#2743d2" },
};

describe("リンクのカード (2:1)", () => {
  it("1 色の地に、題・ブランド・締切・1〜3 位を無害化して載せる", () => {
    const svg = pollCardSvg(share({ title: "<好き> & 嫌い" }));
    expect(svg).toContain(`width="${CARD_W}" height="${CARD_H}"`);
    expect(svg).toContain(`font-family="${POLL_FONT}"`);
    expect(svg).toContain("&lt;好き&gt; &amp; 嫌い");
    expect(words(svg)).toContain("シャイニーカラーズ限定");
    expect(words(svg)).toContain("1/12（火）23:59 締切");
    for (const name of ["Mythmaker", "スーパー・ラバーズ", "ヒカリのdestination"]) expect(words(svg)).toContain(name);
    expect(svg).not.toContain(">ハピリリ<");
    expect(svg).toContain("ほか 9 件");
    // 曲は名前だけ。四角も、地の飾りも置かない。
    expect(tiles(svg)).toHaveLength(0);
    expect(svg).not.toMatch(/<circle|Gradient|filter=/);
  });

  it("伏せたお題は候補を並べない。票が無ければその一行", () => {
    const hidden = pollCardSvg(share({ hidden: true, entries: [], entryCount: 0 }));
    expect(words(hidden)).toContain(HIDDEN_NOTE);
    expect(hidden).not.toContain(">1<");
    expect(hidden).not.toContain("合計");
    expect(words(pollCardSvg(share({ entries: [], entryCount: 0 })))).toContain(EMPTY_NOTE);
  });

  it("英数の名前は言葉の途中で折らず、「ー」を行頭に置かない", () => {
    const names = ["GRAND-NEW UNIVERSE", "MILLIONSTARS", "サンタクロースには早すぎる"];
    const svg = pollCardSvg(share({ entries: names.map((name, i) => ({ name, color: null, votes: 9 - i })) }));
    expect(svg).toContain(">MILLIONSTARS<");
    expect(svg).not.toMatch(/>[ーァィゥェォッャュョ]/);
    for (const n of names) expect(words(svg).replaceAll(" ", "")).toContain(n.replaceAll(" ", ""));
  });

  it("長い題は字を小さくして全部入れる", () => {
    const title = "秋葉原に着いたよ。降りないの？「違うよ、この人は10駅先の池袋で降りるんだよ」このBに当てはまるアイドルは？";
    expect(words(pollCardSvg(share({ title })))).toContain(title);
    expect(words(pollCardSvg(share({ title, subject: "メタモルフォーゼ" })))).toContain(title);
  });

  it("同じ順位が 3 つ並んでも、四角どうしも下の行も重ならない", () => {
    const entries = ["蘭子", "こずえ", "歌織"].map((name) => ({ name, color: "#99b7dc", votes: 5, stamps: [{ label: name, color: "#99b7dc" }] }));
    const t = tiles(pollCardSvg(share({ entries })));
    expect(t).toHaveLength(3);
    for (let i = 1; i < t.length; i++) expect(t[i]![1]!).toBeGreaterThan(t[i - 1]![1]! + t[i - 1]![3]!);
    expect(t[2]![1]! + t[2]![3]!).toBeLessThan(CARD_H - 70);
  });
});

describe("どちらの画像にも", () => {
  const both = (over: Partial<PollShare>) => [pollCardSvg(share(over)), pollPostSvg(share(over)).svg];

  it("主役の名前を、題より大きく題の上に出す", () => {
    for (const svg of both({ subject: "メタモルフォーゼ", title: "カバーして欲しいアイドル" })) {
      expect(svg.indexOf(">メタモルフォーゼ<")).toBeGreaterThan(0);
      expect(svg.indexOf(">メタモルフォーゼ<")).toBeLessThan(svg.indexOf(">カバーして欲しいアイドル<"));
      expect(sizeOf(svg, "メタモルフォーゼ")).toBeGreaterThan(sizeOf(svg, "カバーして欲しいアイドル"));
    }
  });

  it("アイドルはメンバーカラーの四角に略称、ペアの 2 人は重ねずに並べる", () => {
    for (const svg of both({ entries: [{ name: "真壁瑞希", color: "#99b7dc", votes: 45, stamps: [marks.mizuki] }], entryCount: 1 })) {
      expect(tiles(svg)).toHaveLength(1);
      expect(svg).toContain(">瑞希<");
      expect(svg).toContain(">真壁瑞希<");
    }
    for (const svg of both({ entries: [{ name: "真壁瑞希 × 如月千早", color: "#99b7dc", votes: 4, stamps: [marks.mizuki, marks.chihaya] }], entryCount: 1 })) {
      const [a, b] = tiles(svg);
      expect(b![0]!).toBeGreaterThan(a![0]! + a![2]!);
      expect(b!.slice(1)).toEqual(a!.slice(1));
    }
  });

  it("下の順位の名前を、上の順位より大きくしない", () => {
    const names = ["SHINY COLORS 6thLIVE TOUR Come and Unite! Brilliant Blooming 横浜公演 DAY2", "MOIW2023"];
    for (const svg of both({ title: "題", description: null, scopeNote: "", entries: names.map((name, i) => ({ name, color: null, votes: 9 - i })) })) {
      expect(sizeOf(svg, "MOIW2023")).toBeLessThanOrEqual(Math.max(46, sizeOf(svg, "SHINY COLORS[^<]*")));
    }
  });

  it("地は 1 位の色を暗くした 1 色。白い字が読める暗さにし、色の無い候補は灰色", () => {
    const light = (hex: string) => parseInt(hex.slice(1, 3), 16) * 0.3 + parseInt(hex.slice(3, 5), 16) * 0.59 + parseInt(hex.slice(5, 7), 16) * 0.11;
    for (const c of ["#fff03c", "#ffffff", "#000080", "#f34f6d", "#111111"]) expect(light(posterColors(c).ground)).toBeLessThan(75);
    expect(posterColors(null)).toEqual(posterColors("bad"));
    expect(pollCardSvg(share())).toContain(`fill="${posterColors("#8dbbff").ground}"`);
    expect(tileColors("#fff03c").ink).not.toBe("#ffffff");
    expect(tileColors("#2743d2").ink).toBe("#ffffff");
  });
});

describe("投稿に付ける縦長", () => {
  it("同票は同じ順位で、次は飛ぶ (カードも同じ)", () => {
    const entries = [37, 21, 7, 7, 6].map((votes, i) => ({ name: `曲${"あいうえお"[i]}`, color: null, votes }));
    const ranks = (svg: string) => [...svg.matchAll(/>(\d)</g)].map((m) => m[1]);
    expect(ranks(pollPostSvg(share({ entries })).svg)).toEqual(["1", "2", "3", "3", "5"]);
    expect(ranks(pollCardSvg(share({ entries })))).toEqual(["1", "2", "3"]);
    expect(ranks(pollCardSvg(share({ entries: entries.slice(1) })))).toEqual(["1", "2", "2"]);
  });

  it("1〜6 位、高さは中身に合わせて 2:1〜3:4", () => {
    const max = (POST_MAX_H * POST_PX) / POST_W;
    const many = pollPostSvg(share());
    expect(many.svg).toContain(`width="${POST_PX}" height="${many.height}"`);
    expect(many.svg).toContain(">Sweet Memorys<");
    expect(words(many.svg)).toContain("1/12（火）23:59 締切");
    expect(many.height).toBeLessThanOrEqual(max);
    const hidden = pollPostSvg(share({ hidden: true, entries: [], entryCount: 0 }));
    expect(hidden.height).toBeLessThan(many.height);
    expect(hidden.height).toBeGreaterThanOrEqual(POST_PX / 2);
    expect(hidden.svg).toContain(HIDDEN_NOTE);
    expect(pollPostSvg(share({ open: false })).svg).toContain("23:59 終了<");
  });

  it("いちばん長い題と説明でも、上限の高さに 3 位まで収まる", () => {
    const stamps = [marks.mizuki, marks.chihaya];
    for (const e of [{}, { stamps }]) {
      const entries = share().entries.map((v) => ({ ...v, ...e }));
      const post = pollPostSvg(share({ title: "あ".repeat(80), subject: "THE IDOLM@STER SHINY COLORS 6thLIVE TOUR Come and Unite! 横浜公演 DAY2", description: "い".repeat(280), entries }));
      expect(post.height).toBeLessThanOrEqual((POST_MAX_H * POST_PX) / POST_W);
      expect(words(post.svg)).toContain("あ".repeat(80));
      for (const name of ["Mythmaker", "ヒカリのdestination"]) expect(words(post.svg)).toContain(name);
      const foot = Number(post.svg.match(/y="([\d.]+)"[^>]*>12\/22 13:05 時点/)![1]);
      for (const [, , y] of post.svg.matchAll(/<text x="([\d.]+)" y="([\d.]+)"/g)) expect(Number(y)).toBeLessThanOrEqual(foot);
      for (const t of tiles(post.svg)) expect(t[1]! + t[3]!).toBeLessThan(foot - 30);
    }
  });

  it("4〜6 位の長いライブ名は、見分けの付く後ろの字を残す", () => {
    const live = (n: string) => `THE IDOLM@STER SHINY COLORS 6thLIVE TOUR Come and Unite! ${n}`;
    const names = ["a", "b", "c", live("大阪公演 DAY1"), live("横浜公演 DAY2")];
    const svg = pollPostSvg(share({ description: null, entries: names.map((name, i) => ({ name, color: null, votes: 9 - i })) })).svg;
    expect(words(svg)).toMatch(/SHINY COLORS.*大阪公演 DAY1/);
    expect(words(svg)).toMatch(/SHINY COLORS.*横浜公演 DAY2/);
  });

  it("書体に無い絵文字は落とし、長い略称は四角の中で折る", () => {
    expect(printable("推しは？🎤✨❤️")).toBe("推しは？♥");
    const name = "アスラン=ベルゼビュートⅡ世";
    const svg = pollPostSvg(share({ entries: [{ name, color: null, votes: 3, stamps: [{ label: name, color: null }] }], entryCount: 1 })).svg;
    expect(svg).toContain(">アスラン=<");
    expect(svg).not.toContain("…");
  });

  it("resvg で PNG にできる", async () => {
    await initWasm(readFileSync("node_modules/@resvg/resvg-wasm/index_bg.wasm")).catch(() => undefined);
    const fonts = ["Regular", "Bold"].map((w) => readFileSync(`public/fonts/og/LINESeedJP-${w}.ttf`));
    for (const svg of [pollCardSvg(share()), pollPostSvg(share()).svg]) {
      const png = new Resvg(svg, { font: { fontBuffers: fonts, defaultFontFamily: POLL_FONT, loadSystemFonts: false } }).render().asPng();
      expect([...png.subarray(1, 4)].map((c) => String.fromCharCode(c)).join("")).toBe("PNG");
    }
  });
});
