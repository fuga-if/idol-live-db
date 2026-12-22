// poll-og.ts — お題 1 件の共有画像を SVG で組む。PNG にするのは og-render.ts。
//
// 2 枚ある (2026-12-23 に fuga さんが見本で決めた形、docs/WEB-POLLS.md「共有画像」):
//   - リンクのカード (pollCardSvg、1200×600 = X の summary_large_image の 2:1)。左に題と説明、右に締切と順位。
//   - 投稿に付ける縦長 (pollPostSvg、幅 900・高さは中身に合わせて最大 1200 = 3:4)。アプリのシェアが付ける。
// どちらも 1 位を大きく (「1位」の印字・名前と票数・太い棒)、2 位以下は小さく。票の差は棒の長さで見せる。
// 締切まで順位を伏せるお題は候補を並べず、ページと同じ一行を出す。
// 書体は LINE Seed JP (SIL OFL 1.1)。ジャケ・キャラクターの画像・公式ロゴは入れない (版権物ゼロ)。
// グラデーション・光・影は使わない (DESIGN_SYSTEM)。
//
// SVG の中では字の幅を測れないので、幅は LINE Seed JP の字幅を多めに見積もって決める (はみ出さない側)。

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

export type PollShareEntry = { name: string; color: string | null; votes: number };

/** お題の共有画像に載せる値 (Worker が API のお題・札・/poll-pick/brands.json から組む。polls.ts の pollShare)。 */
export type PollShare = {
  title: string;
  description: string | null;
  /** ブランド限定のお題のブランドの短い名前 (「シャイニーカラーズ」。複数は「・」でつなぐ)。限定でなければ空。 */
  brandLabel: string;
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

/** 「みんなの投票」と、ブランド限定ならブランドの札。y は字の下の線。 */
function kicker(px: number, py: number, p: PollShare, size: number): string {
  let out = text(px, py, "みんなの投票", size, "b", C.stamp);
  if (p.brandLabel) {
    const label = `${p.brandLabel}限定`;
    const cx = px + widthOf("みんなの投票", size, "b") + 14;
    const w = widthOf(label, size - 2, "b") + 28;
    const fill = p.bandColors.find((c) => HEX.test(c)) ?? C.track;
    out += rect(cx, py - size - 2, w, size + 12, fill, (size + 12) / 2) + text(cx + 14, py - 1, label, size - 2, "b", C.ink);
  }
  return out;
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

/** 2 位から下: 順位・名前・票数と細い棒。返り値は次の y。 */
function others(px: number, py: number, w: number, list: PollShareEntry[], max: number, size: number, rowH: number): { svg: string; y: number } {
  let svg = "";
  let y = py;
  list.forEach((e, i) => {
    const base = y + size;
    const v = votes(px + w, base, e.votes, size);
    const name = ellipsize(e.name, w - 46 - v.width - 20, size, "b");
    const by = base + 12;
    const bw = Math.max(10, ((w - 46) * e.votes) / Math.max(1, max));
    svg +=
      text(px + 30, base, String(i + 2), size, "b", C.sub, "end") +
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

/**
 * X などのリンクのカード (1200×600)。左に題 (3 行まで) と説明、右上に締切、その下に 1 位と 2〜4 位。
 * 左下は X がページ名の札を重ねるので、下の行は右に寄せる。
 */
export function pollCardSvg(p: PollShare): string {
  const L = 56;
  const R = CARD_W - 56;
  const split = 540;
  const colW = split - L - 28;
  let svg = svgOpen(CARD_W, CARD_H) + band(CARD_W, 10, p.bandColors) + kicker(L, 80, p, 26);
  const t = titleFit(p.title, colW, [60, 54, 48], 3);
  let y = 98;
  for (const l of t.lines) {
    y += Math.round(t.size * 1.22);
    svg += text(L, y, l, t.size, "k", C.ink);
  }
  if (p.description) {
    y += 14;
    for (const l of wrapSeed(p.description, colW, 28, "r", Math.max(1, 6 - t.lines.length))) {
      y += 40;
      svg += text(L, y, l, 28, "r", C.sub);
    }
  }
  svg += text(R, 80, cardDeadline(p.endsAt, p.open), 30, "k", C.ink, "end");
  svg += `<line x1="${split}" y1="112" x2="${split}" y2="540" stroke="${C.line}" stroke-width="2"/>`;
  const rx = split + 28;
  const rw = R - rx;
  let shown = 0;
  if (p.hidden) {
    svg += noteBox(rx, 150, rw, 240, HIDDEN_NOTE, 28);
  } else if (!p.entries.length) {
    svg += text(rx, 200, EMPTY_NOTE, 30, "b", C.sub);
  } else {
    const first = leader(rx, 108, rw, p.entries[0]!, 46);
    const rest = p.entries.slice(1, 4);
    svg += first.svg + others(rx, 108 + first.h + 24, rw, rest, p.entries[0]!.votes, 30, 72).svg;
    shown = 1 + rest.length;
  }
  svg += text(R, 576, footLabel(p, shown), 24, "b", C.sub, "end");
  return svg + "</svg>";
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
  let body = band(POST_W, 12, p.bandColors) + kicker(L, 92, p, 28);
  const t = titleFit(p.title, w, [72, 64, 56], 3);
  let y = 110;
  for (const l of t.lines) {
    y += Math.round(t.size * 1.22);
    body += text(L, y, l, t.size, "k", C.ink);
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
    const o = others(L, y, w, p.entries.slice(1, 1 + k), p.entries[0]!.votes, 32, 78);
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
