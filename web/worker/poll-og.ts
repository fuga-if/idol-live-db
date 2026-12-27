// poll-og.ts — お題 1 件の共有画像を SVG で組む。PNG にするのは og-render.ts。
//
// 2 枚ある (2026-12-23 に fuga さんが見本で決めた形、docs/WEB-POLLS.md「共有画像」):
//   - リンクのカード (pollCardSvg、1200×600 = X の summary_large_image の 2:1)。アプリのシェア画像と同じ黒地に、
//     左に題と説明、右に 1〜3 位の表彰台 (2026-12-28 に fuga さんが見本で決めた形)。
//   - 投稿に付ける縦長 (pollPostSvg、幅 900・高さは中身に合わせて最大 1200 = 3:4)。アプリのシェアが付ける。
// 縦長は 1 位を大きく (「1位」の印字・名前と票数・太い棒)、2 位以下は小さく。票の差は棒の長さで見せる。
// 締切まで順位を伏せるお題は候補を並べず、ページと同じ一行を出す。
// 書体は LINE Seed JP (SIL OFL 1.1)。ジャケ・キャラクターの画像・公式ロゴは入れない (版権物ゼロ)。
// カードのアイドルは、アプリで画像を登録していないときと同じ判子 (メンバーカラーの丸に略称)、曲・ユニット・ライブは名前の札で見せる。
// グラデーション・光・影は使わない (DESIGN_SYSTEM)。
//
// SVG の中では字の幅を測れないので、幅は LINE Seed JP の字幅を多めに見積もって決める (はみ出さない側)。

import { competitionRanks } from "../src/lib/poll-view";

export const POLL_FONT = "LINE Seed JP";

export const CARD_W = 1200;
export const CARD_H = 600;
export const POST_W = 900;
export const POST_MAX_H = 1200;

const C = {
  paper: "#fffdf8",
  ink: "#1b1822",
  sub: "#5f586b",
  line: "#e6dfd2",
  track: "#efe9dd",
  stamp: "#b42335",
};

/** 書体の太さ (LINE Seed JP の Regular / Bold / ExtraBold)。 */
const W = { r: 400, b: 700, k: 800 } as const;
type Weight = keyof typeof W;

/** カードの表彰台に置く判子。1 人なら 1 つ、ペアは 2 つを斜めに重ねる。 */
export type PollStamp = { label: string; color: string | null };
export type PollShareEntry = {
  name: string;
  color: string | null;
  votes: number;
  /** アイドル・ペアの判子。曲・ユニット・ライブなどは無し (名前の札にする)。 */
  stamps?: PollStamp[];
};

/** お題の共有画像に載せる値 (Worker が API のお題・札・/poll-pick/brands.json から組む。polls.ts の pollShare)。 */
export type PollShare = {
  title: string;
  description: string | null;
  /** ブランド限定のお題の注釈 (「シャイニーカラーズ限定」「学マス以外」)。題の下に小さく出す。付けないお題は空。 */
  scopeNote: string;
  /** 上の帯の色 (左から)。ブランド限定ならそのブランド、それ以外は全ブランド。 */
  bandColors: string[];
  /** 締切 (UNIX 秒)。 */
  endsAt: number;
  /** まだ受け付けているか。締め切ったお題は「締切」を「終了」にする。 */
  open: boolean;
  /** 締切まで順位と票数を伏せている (API の votes_hidden)。 */
  hidden: boolean;
  /** 票の多い順の候補 (名前を引けたものだけ)。 */
  entries: PollShareEntry[];
  /** 票の入った候補の数 (「ほか N 件」の元)。 */
  entryCount: number;
  totalVotes: number;
  /** 組んだ時刻 (UNIX 秒)。「12/22 13:05 時点」。 */
  asOf: number;
};

// ---------------------------------------------------------------------------
// 字の幅と折り返し
// ---------------------------------------------------------------------------

/** 1 字の幅 (em)。LINE Seed JP の英数は広めなので多めに見積もる。和字は全角。 */
export function seedWidth(ch: string, weight: Weight): number {
  const cp = ch.codePointAt(0)!;
  const wide = weight === "k" ? 1.06 : 1;
  if (cp === 0x20) return 0.35;
  if (cp < 0x7f) return (/[A-Z0-9@#%&MW]/.test(ch) ? 0.82 : /[ilj.,:;'!|]/.test(ch) ? 0.36 : 0.66) * wide;
  if (cp >= 0xff61 && cp <= 0xff9f) return 0.5;
  return 1;
}

function widthOf(s: string, size: number, weight: Weight): number {
  let w = 0;
  for (const ch of s) w += seedWidth(ch, weight);
  return w * size;
}

/** 行頭に置かない字 (句読点・閉じ括弧・小書きの仮名・長音)。 */
const NO_LINE_START = new Set([..."、。，．・：；？！ー―‐～…‥）〕］｝〉》」』】〙〗〟’”ぁぃぅぇぉっゃゅょゎァィゥェォッャュョヮヵヶ)]},.!?:;%"]);

type Script = "latin" | "kata" | "kanji" | "hira" | null;
function script(ch: string): Script {
  if (/[A-Za-z0-9@#&'’._\-!?+]/.test(ch)) return "latin";
  if (/[\u30A0-\u30FF\u31F0-\u31FF\u30FC・]/.test(ch)) return "kata";
  if (/[\u3040-\u309F]/.test(ch)) return "hira";
  if (/[\u4E00-\u9FFF\u3400-\u4DBF々〆]/.test(ch)) return "kanji";
  return null;
}

/**
 * 文節に近いかたまりに分ける: 漢字・カタカナ・英数の連なりに、続くひらがなを付ける
 * (「シャニマスの」「冬の」)。頭のひらがなは 1 字ずつ。言葉の途中で行を変えないため。
 */
export function chunks(text: string): string[] {
  const out: string[] = [];
  for (const ch of text) {
    const sc = script(ch);
    const last = out[out.length - 1];
    const lastHead = last ? script([...last][0]!) : null;
    const lastTail = last ? script([...last].at(-1)!) : null;
    if (last && sc && sc !== "hira" && lastTail === sc && lastHead === sc) out[out.length - 1] = last + ch;
    // 数字に続く漢字 (「2026年」「3つ」の助数詞) は離さない。
    else if (last && sc === "kanji" && /^[0-9]+$/.test(last)) out[out.length - 1] = last + ch;
    else if (last && sc === "hira" && lastHead && lastHead !== "hira") out[out.length - 1] = last + ch;
    else out.push(ch);
  }
  return out;
}

/** 決まった幅に折り返す。maxLines を越えたら最後の行を「…」で終える。 */
export function wrapSeed(text: string, widthPx: number, size: number, weight: Weight, maxLines: number): string[] {
  const lines: string[] = [];
  let line = "";
  const fits = (s: string) => widthOf(s, size, weight) <= widthPx;
  const queue = chunks(text.replace(/\s+/g, " ").trim());
  while (queue.length) {
    const t = queue.shift()!;
    if (t === " " && line === "") continue;
    if (fits(line + t)) {
      line += t;
      continue;
    }
    if (line && NO_LINE_START.has([...t][0]!)) {
      // 行頭禁則: 句読点などは前の行にぶら下げる。
      lines.push(line + t);
      line = "";
      continue;
    }
    if (!fits(t)) {
      // 1 行に収まらないかたまりは、まず送り仮名の手前で分ける (「2026年」と「いちばん」)。
      const cut = [...t].findIndex((c, i) => i > 0 && script(c) === "hira");
      if (cut > 0) {
        const cs = [...t];
        queue.unshift(cs.slice(0, cut).join(""), cs.slice(cut).join(""));
        continue;
      }
      // それでも収まらない長いかたまりは字で切る。
      for (const c of t) {
        if (!fits(line + c) && line) {
          lines.push(line);
          line = "";
        }
        line += c;
      }
      continue;
    }
    if (line.trim()) lines.push(line.trimEnd());
    line = t === " " ? "" : t;
  }
  if (line.trim()) lines.push(line);
  if (lines.length <= maxLines) return lines;
  const kept = lines.slice(0, maxLines);
  kept[maxLines - 1] = ellipsize(kept[maxLines - 1]!, widthPx, size, weight, true);
  return kept;
}

/** 幅に収まらなければ末尾を「…」にする。force なら必ず「…」を付ける。 */
export function ellipsize(s: string, widthPx: number, size: number, weight: Weight, force = false): string {
  if (!force && widthOf(s, size, weight) <= widthPx) return s;
  let chars = [...s];
  while (chars.length && widthOf(chars.join("") + "…", size, weight) > widthPx) chars = chars.slice(0, -1);
  return chars.join("") + "…";
}

/** 題の大きさ。大きい順に試し、行数に収まり、最後の行に 1〜2 字だけ取り残されない最大。 */
export function titleFit(title: string, widthPx: number, sizes: number[], maxLines: number): { size: number; lines: string[] } {
  let last = { size: sizes[sizes.length - 1]!, lines: [] as string[] };
  for (const size of sizes) {
    const lines = wrapSeed(title, widthPx, size, "k", maxLines);
    last = { size, lines };
    if (!lines[lines.length - 1]!.endsWith("…") && (lines.length === 1 || [...lines[lines.length - 1]!].length > 2)) return last;
  }
  return last;
}

// ---------------------------------------------------------------------------
// 文言
// ---------------------------------------------------------------------------

const WEEKDAY_JA = ["日", "月", "火", "水", "木", "金", "土"];

function jst(epoch: number): Date {
  return new Date((epoch + 9 * 3600) * 1000);
}
function hm(d: Date): string {
  return `${String(d.getUTCHours()).padStart(2, "0")}:${String(d.getUTCMinutes()).padStart(2, "0")}`;
}

/** カードの締切の行 (「1/12（火）23:59 締切」、締め切ったら「… 終了」)。 */
export function cardDeadline(endsAt: number, open: boolean): string {
  const d = jst(endsAt);
  return `${d.getUTCMonth() + 1}/${d.getUTCDate()}（${WEEKDAY_JA[d.getUTCDay()]}）${hm(d)} ${open ? "締切" : "終了"}`;
}

/** 縦長の締切の日付 (「1月12日（火）23:59」)。頭の「締切」「終了」は別に刷る。 */
export function postDeadline(endsAt: number): string {
  const d = jst(endsAt);
  return `${d.getUTCMonth() + 1}月${d.getUTCDate()}日（${WEEKDAY_JA[d.getUTCDay()]}）${hm(d)}`;
}

/** 「12/22 13:05 時点」。 */
export function asOfLabel(epoch: number): string {
  const d = jst(epoch);
  return `${d.getUTCMonth() + 1}/${d.getUTCDate()} ${hm(d)} 時点`;
}

/** 下の行 (時点・合計・ほか N 件)。伏せたお題・票の無いお題は時点だけ。 */
export function footLabel(p: PollShare, shown: number): string {
  let s = asOfLabel(p.asOf);
  if (!p.hidden && p.entries.length) s += `　合計 ${p.totalVotes.toLocaleString("ja-JP")} 票`;
  const more = p.entryCount - shown;
  if (!p.hidden && shown > 0 && more > 0) s += `　ほか ${more} 件`;
  return s;
}

export const HIDDEN_NOTE = "締切まで順位と票数は伏せています。";
export const EMPTY_NOTE = "まだ票がありません。";

// ---------------------------------------------------------------------------
// 部品
// ---------------------------------------------------------------------------

function x(s: string): string {
  return s.replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]!);
}

const HEX = /^#[0-9a-fA-F]{6}$/;

/** 棒の色: 候補の色を少し落とす (紙の地で淡い色が消えないように)。無ければ墨の薄い色。 */
export function barColor(hex: string | null): string {
  if (!hex || !HEX.test(hex)) return "#8a8494";
  const n = parseInt(hex.slice(1), 16);
  const f = (v: number) => Math.round(v * 0.85).toString(16).padStart(2, "0");
  return `#${f((n >> 16) & 255)}${f((n >> 8) & 255)}${f(n & 255)}`;
}

type Anchor = "start" | "end" | "middle";
function text(px: number, py: number, s: string, size: number, weight: Weight, fill: string, anchor: Anchor = "start"): string {
  return `<text x="${r(px)}" y="${r(py)}" font-size="${size}" font-weight="${W[weight]}" fill="${fill}"${anchor === "start" ? "" : ` text-anchor="${anchor}"`}>${x(s)}</text>`;
}
function rect(x0: number, y0: number, w: number, h: number, fill: string, rx = 0): string {
  return `<rect x="${r(x0)}" y="${r(y0)}" width="${r(Math.max(0, w))}" height="${r(h)}"${rx ? ` rx="${r(rx)}"` : ""} fill="${fill}"/>`;
}
function r(n: number): string {
  return String(Math.round(n * 10) / 10);
}

/** 上の帯 (ブランドの色を左から同じ幅で並べる)。 */
function band(width: number, h: number, colors: string[]): string {
  const cs = colors.filter((c) => HEX.test(c));
  const list = cs.length ? cs : [C.stamp];
  return list.map((c, i) => rect((width * i) / list.length, 0, width / list.length + 0.5, h, c)).join("");
}

/** 「みんなの投票」。y は字の下の線。 */
function kicker(px: number, py: number, size: number): string {
  return text(px, py, "みんなの投票", size, "b", C.stamp);
}

/** 票数 (数は太く、「票」は小さく)。右端 xr に揃える。返り値は使った幅。 */
function votes(xr: number, base: number, n: number, size: number): { svg: string; width: number } {
  const unit = Math.round(size * 0.6);
  const num = n.toLocaleString("ja-JP");
  const uw = widthOf("票", unit, "b");
  return {
    svg: text(xr, base, "票", unit, "b", C.sub, "end") + text(xr - uw - 6, base, num, size, "k", C.ink, "end"),
    width: uw + 6 + widthOf(num, size, "k"),
  };
}

/** 1 位: 「1位」の印字、大きな名前と票数、太い棒。返り値は高さ。 */
function leader(px: number, py: number, w: number, e: PollShareEntry, size: number): { svg: string; h: number } {
  const base = py + 30 + size + 8;
  const v = votes(px + w, base, e.votes, size);
  const name = ellipsize(e.name, w - v.width - 24, size, "k");
  const by = py + 30 + size + 26;
  return {
    svg:
      text(px, py + 30, "1位", 28, "k", C.stamp) +
      v.svg +
      text(px, base, name, size, "k", C.ink) +
      rect(px, by, w, 20, C.track, 10) +
      rect(px, by, w, 20, barColor(e.color), 10),
    h: 30 + size + 26 + 20,
  };
}

/** 2 つ目から count 個: 順位 (同票は同じ)・名前・票数と細い棒。返り値は次の y。 */
function others(px: number, py: number, w: number, entries: PollShareEntry[], count: number, size: number, rowH: number): { svg: string; y: number } {
  const ranks = competitionRanks(entries.map((e) => e.votes));
  const max = entries[0]!.votes;
  let svg = "";
  let y = py;
  entries.slice(1, 1 + count).forEach((e, i) => {
    const base = y + size;
    const v = votes(px + w, base, e.votes, size);
    const name = ellipsize(e.name, w - 46 - v.width - 20, size, "b");
    const by = base + 12;
    const bw = Math.max(10, ((w - 46) * e.votes) / Math.max(1, max));
    svg +=
      text(px + 30, base, String(ranks[i + 1]), size, "b", C.sub, "end") +
      v.svg +
      text(px + 46, base, name, size, "b", C.ink) +
      rect(px + 46, by, w - 46, 10, C.track, 5) +
      rect(px + 46, by, bw, 10, barColor(e.color), 5);
    y += rowH;
  });
  return { svg, y };
}

function noteBox(px: number, py: number, w: number, h: number, s: string, size: number): string {
  return rect(px, py, w, h, C.track, 16) + text(px + w / 2, py + h / 2 + size * 0.36, s, size, "b", C.sub, "middle");
}

function svgOpen(w: number, h: number): string {
  return `<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}" font-family="${POLL_FONT}">` + rect(0, 0, w, h, C.paper);
}

// ---------------------------------------------------------------------------
// リンクのカード (2:1)
// ---------------------------------------------------------------------------

/** 黒地 (アプリのシェア画像の `ShareInk.nearBlack` と同じ役割) と、その上の白の濃さ。 */
const NIGHT = "#0e0e12";
function white(alpha: number): string {
  return `#${[14, 14, 18].map((v) => Math.round(v + (255 - v) * alpha).toString(16).padStart(2, "0")).join("")}`;
}

/** 黒地での差し色と、判子・札の地の深い色。アプリの `ShareCardPalette` と同じ帯域に寄せる (深い色だけ少し明るい)。 */
export function nightPalette(hex: string | null): { accent: string; deep: string } {
  const v = parseInt((hex && HEX.test(hex) ? hex : "#8a8f9a").slice(1), 16);
  const [red, green, blue] = [(v >> 16) / 255, ((v >> 8) & 255) / 255, (v & 255) / 255];
  const max = Math.max(red, green, blue);
  const min = Math.min(red, green, blue);
  const d = max - min;
  const l = (max + min) / 2;
  const sat = d === 0 ? 0 : d / (1 - Math.abs(2 * l - 1));
  const hue = d === 0 ? 0 : max === red ? ((green - blue) / d + 6) % 6 : max === green ? (blue - red) / d + 2 : (red - green) / d + 4;
  const clamp = (n: number, lo: number, hi: number) => Math.min(hi, Math.max(lo, n));
  const color = (sa: number, li: number) => {
    const ch = (n: number) => {
      const k = (n + hue * 2) % 12;
      return Math.round((li - sa * Math.min(li, 1 - li) * Math.max(-1, Math.min(k - 3, 9 - k, 1))) * 255).toString(16).padStart(2, "0");
    };
    return `#${ch(0)}${ch(8)}${ch(4)}`;
  };
  const neutral = sat < 0.1;
  return {
    accent: color(neutral ? sat : clamp(sat, 0.45, 0.95), clamp(l, 0.52, 0.66)),
    deep: color(neutral ? 0.06 : clamp(sat * 0.5, 0.12, 0.3), 0.16),
  };
}

/** カードの題。短い題は大きく、長い題は字を小さくして 6 行まで。最後の行に 1〜2 字だけ残る大きさは避ける。 */
function cardTitle(title: string, widthPx: number): { size: number; lines: string[] } {
  const steps = [[60, 3], [54, 4], [48, 4], [42, 5], [38, 6]] as const;
  const fits = steps.map(([size, n]) => ({ size, lines: wrapSeed(title, widthPx, size, "k", n) })).filter((t) => !t.lines.at(-1)!.endsWith("…") || title.endsWith("…"));
  return fits.find((t) => t.lines.length === 1 || [...t.lines.at(-1)!].length > 2) ?? fits[0] ?? { size: 38, lines: wrapSeed(title, widthPx, 38, "k", 6) };
}

/** 判子 1 つ (メンバーカラーの丸に略称)。 */
function stamp(px: number, py: number, side: number, s: PollStamp): string {
  const c = nightPalette(s.color);
  let size = side * ([...s.label].length >= 3 ? 0.26 : 0.34);
  while (size > 8 && widthOf(s.label, size, "k") > side * 0.8) size -= 1;
  const cx = px + side / 2;
  const cy = py + side / 2;
  return (
    `<circle cx="${r(cx)}" cy="${r(cy)}" r="${r(side * 0.48)}" fill="${c.deep}" stroke="${c.accent}" stroke-width="${r(side * 0.035)}"/>` +
    text(cx, cy + size * 0.36, s.label, size, "k", c.accent, "middle")
  );
}

/** 名前の札 (上の辺にブランドの色)。言葉が 1 行に収まる大きさまで字を下げ、長すぎる言葉だけ途中で折る。 */
function namePlate(px: number, py: number, w: number, h: number, e: PollShareEntry, base: number): string {
  const c = nightPalette(e.color);
  const inner = w - 28;
  // 長いライブ名は、どれにも付く「THE IDOLM@STER」を省いて、見分けの付く後ろまで入れる。
  const name = e.name.length > 30 ? e.name.replace(/^THE IDOLM@STER /, "") : e.name;
  const wrap = (z: number) => wrapSeed(name, inner, z, "k", 6);
  const words = name.match(/[ァ-ヶー]+|[一-龠々]+|[A-Za-z0-9]+/g) ?? [];
  const whole = Math.floor(Math.min(base, ...words.map((s) => (base * inner) / widthOf(s, base, "k"))));
  let size = whole >= base * 0.55 ? whole : base;
  let lines = wrap(size);
  // 札からはみ出す・「…」で切れる・「ー」や小さい仮名が行頭に来るあいだは下げる。
  const bad = () => lines.length * size * 1.24 > h - 28 || lines.at(-1)!.endsWith("…") || lines.some((l) => /^[ーァィゥェォッャュョぁぃぅぇぉっゃゅょ、。！？]/.test(l));
  while (size > base * 0.55 && bad()) lines = wrap(--size);
  const top = py + (h + 8 - lines.length * size * 1.24) / 2;
  return (
    rect(px, py, w, h, c.deep) +
    rect(px, py, w, 8, c.accent) +
    lines.map((l, i) => text(px + w / 2, top + size * 0.98 + i * size * 1.24, l, size, "k", "#ffffff", "middle")).join("")
  );
}

/** 表彰台の 1 つ: 順位・判子か札・名前・票数。下の線 bottom に票数を揃える。 */
function podium(px: number, bottom: number, w: number, e: PollShareEntry, rank: number, first: boolean, accent: string): string {
  const cx = px + w / 2;
  const vs = first ? 48 : 36;
  let top: number;
  let svg = "";
  if (e.stamps?.length) {
    const side = first ? 204 : 150;
    // 名前は 1 行に収まるまで下げ、それでも入らなければ 2 行にする。
    let size = first ? 36 : 28;
    const min = first ? 27 : 21;
    while (size > min && widthOf(e.name, size, "b") > w + 10) size -= 1;
    const lines = widthOf(e.name, size, "b") > w + 10 ? wrapSeed(e.name, w, size, "b", 2) : [e.name];
    const nameTop = bottom - vs - 8 - lines.length * size * 1.22;
    top = nameTop - side - 10;
    const [a, b] = e.stamps;
    svg = b ? stamp(cx - side / 2, top, side * 0.68, a!) + stamp(cx - side * 0.18, top + side * 0.32, side * 0.68, b) : stamp(cx - side / 2, top, side, a!);
    svg += lines.map((l, i) => text(cx, nameTop + size * 0.95 + i * size * 1.22, l, size, "b", "#ffffff", "middle")).join("");
  } else {
    const h = first ? 270 : 206;
    top = bottom - vs - 14 - h;
    svg = namePlate(px, top, w, h, e, first ? 38 : 29);
  }
  const n = e.votes.toLocaleString("ja-JP");
  const nw = n.length * vs * 0.62;
  const right = cx + (nw - vs * 0.5) / 2;
  return (
    text(cx, top - 14, String(rank), first ? 52 : 40, "k", rank === 1 ? accent : white(0.78), "middle") +
    svg +
    text(right, bottom, n, vs, "k", "#ffffff", "end") +
    text(right + 5, bottom, "票", vs * 0.5, "b", white(0.62))
  );
}

/**
 * X などのリンクのカード (1200×600)。アプリのシェア画像と同じ黒地で、左に題・注釈・説明、右上に締切、
 * 右に 1〜3 位の表彰台 (2 位・1 位・3 位の順)。左下は X がページ名の札を重ねるので空け、下の行は右に寄せる。
 */
export function pollCardSvg(p: PollShare): string {
  const L = 56;
  const R = CARD_W - 56;
  const colW = 452;
  const { accent } = nightPalette(p.hidden ? null : p.entries[0]?.color ?? null);
  const ring = (radius: number, alpha: number) => `<circle cx="1010" cy="70" r="${radius}" fill="none" stroke="${white(alpha)}" stroke-width="3"/>`;
  let svg =
    `<svg xmlns="http://www.w3.org/2000/svg" width="${CARD_W}" height="${CARD_H}" viewBox="0 0 ${CARD_W} ${CARD_H}" font-family="${POLL_FONT}">` +
    rect(0, 0, CARD_W, CARD_H, NIGHT) +
    ring(330, 0.06) +
    ring(220, 0.1) +
    rect(L, 62, 30, 6, accent) +
    text(L + 44, 75, "みんなの投票", 26, "b", white(0.82)) +
    text(R, 75, cardDeadline(p.endsAt, p.open), 28, "b", white(0.82), "end");
  const t = cardTitle(p.title, colW);
  let y = 100;
  for (const l of t.lines) {
    y += Math.round(t.size * 1.22);
    svg += text(L, y, l, t.size, "k", "#ffffff");
  }
  if (p.scopeNote) {
    y += 44;
    svg += text(L, y, ellipsize(p.scopeNote, colW, 24, "b"), 24, "b", white(0.62));
  }
  const room = Math.min(3, Math.floor((490 - y) / 36));
  if (p.description && room > 0) {
    y += 10;
    for (const l of wrapSeed(p.description, colW, 25, "r", room)) {
      y += 36;
      svg += text(L, y, l, 25, "r", white(0.62));
    }
  }
  const rx = 548;
  const rw = R - rx;
  let shown = 0;
  if (p.hidden || !p.entries.length) {
    const lines = wrapSeed(p.hidden ? HIDDEN_NOTE : EMPTY_NOTE, 400, 34, "b", 2);
    svg += rect(rx, 160, rw, 280, white(0.07), 16);
    lines.forEach((l, i) => (svg += text(rx + rw / 2, 312 - (lines.length - 1) * 25 + i * 50, l, 34, "b", white(0.82), "middle")));
  } else {
    const ranks = competitionRanks(p.entries.map((e) => e.votes));
    shown = Math.min(3, p.entries.length);
    const [w1, w2, gap] = [226, 176, 14];
    let px = rx + (rw - w1 - (shown - 1) * (w2 + gap)) / 2;
    for (const i of [1, 0, 2].filter((n) => n < shown)) {
      const w = i === 0 ? w1 : w2;
      svg += podium(px, 512, w, p.entries[i]!, ranks[i]!, i === 0, accent);
      px += w + gap;
    }
  }
  return `${svg}${text(R, 566, footLabel(p, shown), 22, "b", white(0.55), "end")}</svg>`;
}

// ---------------------------------------------------------------------------
// 投稿に付ける縦長 (幅 900、高さは中身に合わせて最大 3:4)
// ---------------------------------------------------------------------------

/**
 * アプリのシェアが投稿に付ける縦長の画像。題 (3 行まで)・説明 (3 行まで)・締切・1 位と 2〜6 位・下の行。
 * 候補が少ない・伏せたお題は高さを縮める (下を空けない)。logo はアプリのマーク (PNG の data URL)。
 */
export function pollPostSvg(p: PollShare, logo?: string): { svg: string; height: number } {
  const L = 60;
  const R = POST_W - 60;
  const w = R - L;
  let body = band(POST_W, 12, p.bandColors) + kicker(L, 92, 28);
  const t = titleFit(p.title, w, [72, 64, 56], 3);
  let y = 110;
  for (const l of t.lines) {
    y += Math.round(t.size * 1.22);
    body += text(L, y, l, t.size, "k", C.ink);
  }
  if (p.scopeNote) {
    y += 54;
    body += text(L, y, ellipsize(p.scopeNote, w, 28, "b"), 28, "b", C.sub);
  }
  if (p.description) {
    y += 16;
    for (const l of wrapSeed(p.description, w, 30, "r", 3)) {
      y += 46;
      body += text(L, y, l, 30, "r", C.sub);
    }
  }
  y += 34;
  const head = p.open ? "締切" : "終了";
  body += text(L, y + 32, head, 28, "b", C.stamp) + text(L + widthOf(head, 28, "b") + 14, y + 32, postDeadline(p.endsAt), 32, "k", C.ink);
  y += 62;
  body += `<line x1="${L}" y1="${y}" x2="${R}" y2="${y}" stroke="${C.line}" stroke-width="2"/>`;
  y += 28;
  let shown = 0;
  if (p.hidden) {
    body += noteBox(L, y, w, 140, HIDDEN_NOTE, 30);
    y += 140;
  } else if (!p.entries.length) {
    body += text(L, y + 40, EMPTY_NOTE, 32, "b", C.sub);
    y += 60;
  } else {
    const first = leader(L, y - 8, w, p.entries[0]!, 52);
    body += first.svg;
    y += first.h + 26;
    const k = Math.max(0, Math.min(p.entries.length - 1, 5, Math.floor((1100 - y) / 78)));
    const o = others(L, y, w, p.entries, k, 32, 78);
    body += o.svg;
    y = o.y;
    shown = 1 + k;
  }
  y += 40;
  // X が切らずに出すのは 2:1 から 3:4 まで。中身が少なくても 2:1 より平たくしない。
  const height = Math.max(POST_W / 2, Math.min(POST_MAX_H, Math.round(y + 50)));
  body += text(L, height - 40, footLabel(p, shown), 24, "b", C.sub);
  const name = "アイドルライブDB";
  const nameW = widthOf(name, 24, "b");
  if (logo) body += `<image href="${logo}" x="${r(R - nameW - 42)}" y="${height - 66}" width="32" height="32"/>`;
  body += text(R, height - 37, name, 24, "b", C.sub, "end");
  return { svg: svgOpen(POST_W, height) + body + "</svg>", height };
}
