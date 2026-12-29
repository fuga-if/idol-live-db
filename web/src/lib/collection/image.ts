/**
 * 回収率と未回収の一覧の画像 (1080×1350) をブラウザの canvas で描く。アプリの `CollectionShareCard` /
 * `UncollectedListCard` と同じ画布 (540×675) と座標。どの曲をどこに置くかはコア (collection_share_layout)。
 */
import type { Bar, Counts } from "./view";
import { percent } from "./view";

const W = 540;
const H = 675;
const L = 28;
const R = 512;
const INK = "#1b1822";
const PAPER = "#fffdf8";
const SUB = "#6b6478";
const TRACK = "#ece5d8";
const RULE = "#dcd2c0";
const FOOT = "#c9c2d4";
const HEAD = '"Zen Kaku Gothic New"';
const NUM = '"Barlow Condensed"';

export type Font = { title: number; count: number; lineHeight: number; gap: number };
export type Layout = { font: Font; shown: number; pages: { headingY: number | null; items: { index: number; x: number; y: number; width: number }[] }[] };
export type ListSong = { title: string; count: number };

/** 使う字の書体を先に読む (書体は字の断片ごとに分かれているので、描く字を全部渡す)。 */
export async function loadFonts(text: string): Promise<void> {
  const t = `${text}0123456789/%.（）`;
  await Promise.all([`900 20px ${HEAD}`, `700 20px ${HEAD}`, `700 20px ${NUM}`].map((f) => document.fonts.load(f, t)));
}

class Pen {
  constructor(readonly c: CanvasRenderingContext2D) {}
  width(s: string, font: string): number {
    this.c.font = font;
    return this.c.measureText(s).width;
  }
  /** 文字を基線に置き、使った幅を返す。max を超えたら横を縮める。 */
  text(s: string, x: number, y: number, font: string, color = INK, align: "left" | "right" = "left", max = Infinity): number {
    const w = Math.min(this.width(s, font), max);
    this.c.fillStyle = color;
    this.c.textAlign = "left";
    this.c.fillText(s, align === "left" ? x : x - w, y, max === Infinity ? undefined : max);
    return w;
  }
  rect(x: number, y: number, w: number, h: number, color: string): void {
    this.c.fillStyle = color;
    this.c.fillRect(x, y, w, h);
  }
}

const zen = (weight: 700 | 900, size: number) => `${weight} ${size}px ${HEAD}`;
const num = (size: number) => `700 ${size}px ${NUM}`;

function sheet(colors: string[]): { canvas: HTMLCanvasElement; pen: Pen } {
  const canvas = document.createElement("canvas");
  canvas.width = W * 2;
  canvas.height = H * 2;
  const c = canvas.getContext("2d")!;
  c.scale(2, 2);
  const pen = new Pen(c);
  pen.rect(0, 0, W, H, PAPER);
  const each = W / Math.max(1, colors.length);
  (colors.length ? colors : [INK]).forEach((color, i) => pen.rect(i * each, 0, each + 0.5, 10, color));
  pen.rect(0, 638, W, 37, INK);
  pen.text("アイドルライブDB", L, 662, zen(900, 15), PAPER);
  pen.text("#アイドルライブDB", R, 661.5, zen(700, 12.5), FOOT, "right");
  return { canvas, pen };
}

/** 題と、右の一言 (日付・名前・枚数)。 */
function head(pen: Pen, title: string, note: string): void {
  const used = pen.text(note, R, 56, zen(700, 13), SUB, "right", 230);
  pen.text(title, L, 57, zen(900, 27), INK, "left", R - L - used - 14);
}

/** 回収率の 1 枚。 */
export function drawRate(d: { counts: Counts; brands: Bar[]; picks: Bar[] }, title: string, note: string): HTMLCanvasElement {
  const { canvas, pen } = sheet(d.brands.filter((b) => b.id !== "other").map((b) => b.color ?? INK));
  head(pen, title, note);
  pen.rect(L, 70, R - L, 2, INK);
  const c = d.counts;
  const rate = c.total > 0 ? ((c.collected / c.total) * 100).toFixed(1) : "0.0";
  const x = L + pen.text(rate, L, 168, num(108));
  const x2 = x + 3 + pen.text("%", x + 3, 168, num(44)) + 20;
  const line = (label: string, a: number, b: number, y: number, tail: string) => {
    const at = x2 + pen.text(label, x2, y, zen(700, 14)) + 6;
    const end = at + pen.text(`${a}/${b}`, at, y, num(21)) + 4;
    pen.text(tail, end, y, zen(700, 13));
  };
  line("全曲", c.collected, c.total, 142, "曲");
  line("披露済み", c.performedCollected, c.performedTotal, 168, `曲（${percent(c.performedCollected, c.performedTotal)}%）`);
  // 担当は 4 人まで (アプリのカードと同じ)。合わせて下の帯の上に収まる行の高さにする。
  const picks = d.picks.slice(0, 4);
  const rows = d.brands.length + picks.length + (picks.length ? 1.2 : 0);
  const h = Math.min(30, (626 - 190) / Math.max(1, rows));
  let y = 190;
  const bar = (b: Bar) => {
    const base = y + h * 0.66;
    pen.text(b.name, L, base, zen(700, 14), INK, "left", 128);
    pen.rect(164, y + h / 2 - 4.5, 214, 9, TRACK);
    pen.rect(164, y + h / 2 - 4.5, (214 * b.permille) / 1000, 9, b.color ?? INK);
    pen.text(`${b.collected}/${b.total}`, 460, base, num(18), INK, "right");
    pen.text(`${percent(b.collected, b.total)}%`, R, base, num(16), SUB, "right");
    y += h;
  };
  d.brands.forEach(bar);
  if (picks.length) {
    y += h * 0.2;
    pen.text("担当のオリ曲", L, y + h * 0.66, zen(900, 14));
    y += h;
    picks.forEach(bar);
  }
  return canvas;
}

/** 曲名と披露回数を合わせた幅を、コアが決めた 2 つの大きさで測る。 */
export function measure(songs: ListSong[], fonts: Font[]): Float64Array[] {
  const pen = new Pen(document.createElement("canvas").getContext("2d")!);
  return fonts.map((f) => Float64Array.from(songs, (s) => pen.width(s.title, zen(700, f.title)) + 3 + pen.width(String(s.count), num(f.count))));
}

/** 未回収の一覧 (コアが分けた枚数)。 */
export function drawList(title: string, colors: string[], counts: Counts, songs: ListSong[], layout: Layout, note: string): HTMLCanvasElement[] {
  return layout.pages.map((page, i) => {
    const { canvas, pen } = sheet(colors);
    head(pen, title, layout.pages.length > 1 ? `${note ? `${note}　` : ""}${i + 1} / ${layout.pages.length}` : note);
    let x = L;
    const figure = (label: string, a: number, b: number) => {
      x += pen.text(label, x, 88, zen(700, 13), SUB) + 5;
      x += pen.text(`${a}/${b}`, x, 88, num(22)) + 3;
      x += pen.text(`（${percent(a, b)}%）`, x, 88, zen(700, 13), SUB) + 12;
    };
    figure("全曲", counts.collected, counts.total);
    figure("披露済み", counts.performedCollected, counts.performedTotal);
    pen.rect(L, 98, R - L, 2, INK);
    if (page.headingY !== null) {
      const all = layout.shown === songs.length;
      pen.text(all ? `回収できる曲　${songs.length}曲` : `回収できる曲　${songs.length}曲のうち、披露の多い${layout.shown}曲`, L, page.headingY, zen(900, 14));
      pen.rect(L, page.headingY + 6, R - L, 1, RULE);
    }
    for (const it of page.items) {
      const s = songs[it.index]!;
      const count = pen.width(String(s.count), num(layout.font.count));
      const w = pen.text(s.title, it.x, it.y, zen(700, layout.font.title), INK, "left", Math.max(10, it.width - count - 3));
      pen.text(String(s.count), it.x + w + 3, it.y, num(layout.font.count), SUB);
    }
    return canvas;
  });
}

export function toFile(canvas: HTMLCanvasElement, name: string): Promise<File> {
  return new Promise((ok, ng) => canvas.toBlob((b) => (b ? ok(new File([b], name, { type: "image/png" })) : ng(new Error("画像を作れない"))), "image/png"));
}
