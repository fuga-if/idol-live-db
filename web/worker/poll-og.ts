// poll-og.ts — お題 1 件の共有画像を SVG で組む。PNG にするのは og-render.ts。
//
// 2 枚ある (docs/WEB-POLLS.md「共有画像」)。どちらもアプリの結果の画像 (PollSharePoster) と同じ見た目:
// 1 位の色を暗くした 1 色の地に、主役の名前とお題、1〜3 位を順に小さく。
//   - リンクのカード (pollCardSvg、1200×600 = X の summary_large_image の 2:1)。左にお題、右に 1〜3 位。
//   - 投稿に付ける縦長 (pollPostSvg、幅 1080・高さは中身に合わせて最大 1440 = 3:4 の座標)。アプリのシェアが付ける。
//     お題の下に 1〜3 位、その下に 4〜6 位を 2 列。
// 締切まで順位を伏せるお題は候補を並べず、ページと同じ一行を出す。
// 書体は LINE Seed JP (SIL OFL 1.1) の Regular と Bold。ジャケ・キャラクターの画像・公式ロゴは入れない (版権物ゼロ)。
// アプリで写真の出る所は、アイドルならメンバーカラーの四角に略称。曲・ユニット・ライブは絵を置かず名前を大きくする。
// ペアの 2 人は重ねずに並べる。グラデーション・光・影は使わない (DESIGN_SYSTEM)。
//
// SVG の中では字の幅を測れないので、幅は LINE Seed JP の字幅を多めに見積もって決める (はみ出さない側)。

import { competitionRanks } from "../src/lib/poll-view";

export const POLL_FONT = "LINE Seed JP";

export const CARD_W = 1200;
export const CARD_H = 600;
/** 縦長の座標の幅 (アプリの画像と同じ)。PNG は [POST_PX] まで縮めて刷る。 */
export const POST_W = 1080;
export const POST_MAX_H = 1440;
export const POST_PX = 900;

/** 書体の太さ (LINE Seed JP の Regular / Bold)。 */
const W = { r: 400, b: 700 } as const;
type Weight = keyof typeof W;

/** アイドルの絵の代わりの四角。1 人なら 1 つ、ペアは 2 つを並べる。 */
export type PollStamp = { label: string; color: string | null };
export type PollShareEntry = {
  name: string;
  color: string | null;
  votes: number;
  /** アイドル・ペアの略称と色。曲・ユニット・ライブなどは無し。 */
  stamps?: PollStamp[];
};

/** お題の共有画像に載せる値 (Worker が API のお題・札・/poll-pick/brands.json から組む。polls.ts の pollShare)。 */
export type PollShare = {
  title: string;
  description: string | null;
  /** ブランド限定のお題の注釈 (「シャイニーカラーズ限定」「学マス以外」)。題の下に小さく出す。付けないお題は空。 */
  scopeNote: string;
  /** 主役 (曲・アイドル・ユニット・ライブ・公演) の名前。お題の上に大きく出す。無いお題は null。 */
  subject: string | null;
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

/** 書体に無い絵文字などを落とす (そのまま刷ると四角になる)。❤ は書体にある ♥ に替える。 */
export function printable(s: string): string {
  return s
    .replace(/❤/g, "♥")
    .replace(/[\u{1F000}-\u{1FAFF}\u2614-\u261B\u2620-\u263F\u2648-\u265F\u2672-\u26FF\u2701-\u2775\u2795-\u27A0\u27A2-\u27BF\uFE0E\uFE0F\u200D\u20E3\u{E0020}-\u{E007F}]/gu, "")
    .trim();
}
function printableShare(p: PollShare): PollShare {
  return {
    ...p,
    title: printable(p.title) || "お題",
    description: (p.description && printable(p.description)) || null,
    subject: (p.subject && (printable(p.subject) || p.subject)) || null,
    entries: p.entries.map((e) => ({ ...e, name: printable(e.name) || e.name })),
  };
}

/** 1 字の幅 (em)。LINE Seed JP の英数は広めなので多めに見積もる。和字は全角。 */
export function seedWidth(ch: string): number {
  const cp = ch.codePointAt(0)!;
  if (cp === 0x20) return 0.35;
  // 実測 (Bold) に少し足した値。W と @ は広く、I と E・L・S・T などは大文字でも狭い。
  if (cp < 0x7f) return (/[W@]/.test(ch) ? 1.2 : /[Mm%w]/.test(ch) ? 1.03 : /[EFJLST1-9]/.test(ch) ? 0.73 : /[ABCDGHKNOPQRUVXYZ0#&]/.test(ch) ? 0.86 : /[Iilj.,:;'!|]/.test(ch) ? 0.36 : 0.69);
  if (cp >= 0xff61 && cp <= 0xff9f) return 0.5;
  return 1;
}

function widthOf(s: string, size: number): number {
  let w = 0;
  for (const ch of s) w += seedWidth(ch);
  return w * size;
}

/** 行頭に置かない字 (句読点・閉じ括弧・小書きの仮名・長音・名前の終わりに付く ☆ や ♪)。 */
const NO_LINE_START = new Set([..."☆★♪♡♥、。，．・：；？！ー―‐～…‥）〕］｝〉》」』】〙〗〟’”ぁぃぅぇぉっゃゅょゎァィゥェォッャュョヮヵヶ)]},.!?:;%"]);

type Script = "latin" | "kata" | "kanji" | "hira" | null;
function script(ch: string): Script {
  if (/[A-Za-z0-9０-９Ａ-Ｚａ-ｚ@#&'’._\-!?+]/.test(ch)) return "latin";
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
    // 数字に続く漢字 (「2026年」「1ヶ月」の助数詞) は離さない。
    else if (last && (/^[0-9０-９]+$/.test(last) ? sc === "kanji" || /[ヶヵ]/.test(ch) : sc === "kanji" && /^[0-9０-９]+[ヶヵ]?[一-龠々]*$/.test(last))) out[out.length - 1] = last + ch;
    else if (last && sc === "hira" && lastHead && lastHead !== "hira") out[out.length - 1] = last + ch;
    else out.push(ch);
  }
  return out;
}

/** 長い英数・カタカナのつながりを、中の記号の後ろ・大文字の前 (「HappyTwin」)・決まった終わり (「ガールズ」など) の前で分ける。 */
function atMarks(chunk: string): string[] {
  const parts = chunk.match(/[\-&._+・!?]*[^\-&._+・!?]+[\-&._+・!?]*/g) ?? [chunk];
  return parts.flatMap((c) => c.split(/(?<=[ァ-ヶー]{3})(?=(?:ガールズ|ボーイズ|カラーズ|スターズ))|(?<=[a-z0-9])(?=[A-Z][a-z]{2})/));
}

/** 行末に置かない字 (始めの括弧)。 */
const OPENING = /[（(「『【〈《［[｛{“‘｢〔]+$/;

/** 行の終わりから、次の行の頭に送る分を分ける。英数・カタカナの言葉は丸ごと、ほかは 1 字 (行頭に置けない字なら置ける字まで)。 */
function carryOver(line: string): [string, string] {
  const cs = [...line.trimEnd()];
  const kind = script(cs.at(-1) ?? "");
  let n = cs.length - 1;
  if (kind === "latin" || kind === "kata") while (n > 0 && script(cs[n - 1]!) === kind) n--;
  // 行がその言葉だけのときは、言葉の中で分けるしかない。
  if (n <= 0) n = cs.length - 1;
  while (n > 0 && NO_LINE_START.has(cs[n]!)) n--;
  return [cs.slice(0, n).join("").trimEnd(), cs.slice(n).join("")];
}

/**
 * 折り返した行のつなぎ目が、分けたくない言葉の途中にあるか。英数はどこでも、カタカナは 8 字までの言葉と、
 * 1〜2 字だけ離れるところ (長いカタカナは 3 字以上ずつなら分けてよい)。
 */
function splitsWord(lines: string[], whole: string): boolean {
  const flat = whole.replace(/\s+/g, " ");
  return lines.slice(1).some((l, i) => {
    const [a] = lines[i]!.match(/(?:[ァ-ヶー]+|[A-Za-z0-9@#&'’._\-!?+]+)$/) ?? [];
    const [b] = l.match(/^(?:[ァ-ヶー]+|[A-Za-z0-9@#&'’._\-!?+]+)/) ?? [];
    if (!a || !b || script([...a][0]!) !== script([...b][0]!) || !flat.includes(a + b)) return false;
    let at = 0;
    const parts = atMarks(a + b);
    if (parts.some((c) => (at += c.length) === a.length)) return false;
    if (parts.length > 1) return true;
    return script([...a][0]!) === "latin" || a.length + b.length <= 8 || Math.min(a.length, b.length) <= 2;
  });
}

/** 決まった幅に折り返す。maxLines を越えたら最後の行を「…」で終える。 */
export function wrapSeed(text: string, widthPx: number, size: number, maxLines: number, hang = 0): string[] {
  const lines: string[] = [];
  let line = "";
  const fits = (s: string) => widthOf(s, size) <= widthPx;
  const queue = chunks(text.replace(/\s+/g, " ").trim());
  while (queue.length) {
    const t = queue.shift()!;
    if (t === " " && line === "") continue;
    if (fits(line + t)) {
      line += t;
      continue;
    }
    if (line && NO_LINE_START.has([...t][0]!)) {
      // 句点・読点は字の右半分が空きなので、hang の余白があれば行末にぶら下げる。
      if (hang && /^[。、]$/.test(t) && widthOf(line + t, size) - size / 2 <= widthPx + hang) {
        lines.push(line + t);
        line = "";
        continue;
      }
      // 行頭禁則: 句読点などが行頭に来るときは、手前の 1 字を連れて次の行へ送る (幅からはみ出させない)。
      const [head, carry] = carryOver(line);
      if (head) {
        lines.push(head);
        line = "";
        queue.unshift(...chunks(carry + t));
        continue;
      }
    }
    if (!fits(t)) {
      // 長いつながりは、記号の後ろで分ける (「GRAND-」「NEW」、「U149&」「TIntMe!&」、「メアリー・」「コクラン」)。
      const parts = atMarks(t);
      if (parts.length > 1) {
        queue.unshift(...parts);
        continue;
      }
      // 1 行に収まらないかたまりは、まず送り仮名の手前で分ける (「2026年」と「いちばん」)。
      const cut = [...t].findIndex((c, i) => i > 0 && script(c) === "hira");
      if (cut > 0) {
        const cs = [...t];
        queue.unshift(cs.slice(0, cut).join(""), cs.slice(cut).join(""));
        continue;
      }
      // それでも収まらない長いかたまりは字で切る。英数・カタカナの言葉は行の頭から始める。
      if (line.trim() && ["latin", "kata"].includes(script([...t][0]!) ?? "")) {
        lines.push(line.trimEnd());
        line = "";
      }
      for (const c of t) {
        if (!fits(line + c) && line) {
          const [head, carry] = NO_LINE_START.has(c) ? carryOver(line) : [line, ""];
          lines.push(head || line);
          line = head ? carry : "";
        }
        line += c;
      }
      continue;
    }
    // 始めの括弧は行末に残さず、次の行へ送る。
    const open = line.trimEnd().match(OPENING)?.[0] ?? "";
    const rest = line.trimEnd().slice(0, line.trimEnd().length - open.length).trimEnd();
    if (rest) lines.push(rest);
    line = rest ? open : line.trimEnd();
    if (t !== " ") {
      if (fits(line + t)) line += t;
      else {
        if (line) lines.push(line);
        line = t;
      }
    }
  }
  if (line.trim()) lines.push(line);
  if (lines.length <= maxLines) return lines;
  const kept = lines.slice(0, maxLines);
  kept[maxLines - 1] = ellipsize(kept[maxLines - 1]!, widthPx, size, true);
  return kept;
}

/** 幅に収まらなければ末尾を「…」にする。force なら必ず「…」を付ける。 */
export function ellipsize(s: string, widthPx: number, size: number, force = false): string {
  if (!force && widthOf(s, size) <= widthPx) return s;
  let chars = [...s];
  while (chars.length && widthOf(chars.join("") + "…", size) > widthPx) chars = chars.slice(0, -1);
  return chars.join("") + "…";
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

type Anchor = "start" | "end" | "middle";
function text(px: number, py: number, s: string, size: number, weight: Weight, fill: string, anchor: Anchor = "start", opacity = 1): string {
  return `<text x="${r(px)}" y="${r(py)}" font-size="${r(size)}" font-weight="${W[weight]}" fill="${fill}"${opacity < 1 ? ` fill-opacity="${opacity}"` : ""}${anchor === "start" ? "" : ` text-anchor="${anchor}"`}>${x(s)}</text>`;
}
function rect(x0: number, y0: number, w: number, h: number, fill: string, rx = 0): string {
  return `<rect x="${r(x0)}" y="${r(y0)}" width="${r(Math.max(0, w))}" height="${r(h)}"${rx ? ` rx="${r(rx)}"` : ""} fill="${fill}"/>`;
}
function r(n: number): string {
  return String(Math.round(n * 10) / 10);
}

/** お題の地の色と、票数・注釈の色。アプリ (imas-core の `share_poster_colors`) と同じ計算。色が無ければ灰。 */
export function posterColors(hex: string | null): { ground: string; sub: string } {
  const rgb = hexRgb(hex);
  const { h, s } = toHsl(rgb);
  const spread = Math.max(...rgb) - Math.min(...rgb);
  const sat = s < 0.15 || spread < 15 ? Math.min(s, 0.08) : clamp(s * 0.75, 0.42, 0.62);
  // 色みを残したまま、白い字とのコントラストが 13 ほどになるまで暗くする。
  let l = 0.4;
  while (luminance(fromHsl(h, sat, l)) > 0.03 && l > 0.03) l -= 0.004;
  let light = rgb;
  for (let i = 0; i < 60 && luminance(light) < 0.16; i++) light = toWhite(light.map((v) => Math.min(255, v * 1.08 + 2)) as Rgb, 0.03);
  return { ground: css(fromHsl(h, sat, l)), sub: css(toWhite(light, 0.66)) };
}

/** アイドルの四角の地と字の色。メンバーカラーを、白か黒の字が読める明るさに寄せる。 */
export function tileColors(hex: string | null): { fill: string; ink: string } {
  const { h, s, l } = toHsl(hexRgb(hex));
  const fill = fromHsl(h, Math.min(s, 0.8), clamp(l, 0.34, 0.82));
  return { fill: css(fill), ink: luminance(fill) > 0.3 ? "#16161c" : "#ffffff" };
}

type Rgb = [number, number, number];
const clamp = (n: number, lo: number, hi: number) => Math.min(hi, Math.max(lo, n));
const css = (c: Rgb) => `#${c.map((v) => Math.round(v).toString(16).padStart(2, "0")).join("")}`;
const toWhite = (c: Rgb, t: number) => c.map((v) => v + (255 - v) * t) as Rgb;
function hexRgb(hex: string | null): Rgb {
  const v = parseInt((hex && HEX.test(hex) ? hex : "#8e8e93").slice(1), 16);
  return [v >> 16, (v >> 8) & 255, v & 255];
}
function luminance(c: Rgb): number {
  const [red, green, blue] = c.map((v) => (v / 255 <= 0.03928 ? v / 255 / 12.92 : ((v / 255 + 0.055) / 1.055) ** 2.4)) as Rgb;
  return 0.2126 * red + 0.7152 * green + 0.0722 * blue;
}
function toHsl(c: Rgb): { h: number; s: number; l: number } {
  const [red, green, blue] = c.map((v) => v / 255) as Rgb;
  const max = Math.max(red, green, blue);
  const min = Math.min(red, green, blue);
  const d = max - min;
  const l = (max + min) / 2;
  if (d === 0) return { h: 0, s: 0, l };
  const h = max === red ? (green - blue) / d + (green < blue ? 6 : 0) : max === green ? (blue - red) / d + 2 : (red - green) / d + 4;
  return { h: h * 60, s: l > 0.5 ? d / (2 - max - min) : d / (max + min), l };
}
function fromHsl(h: number, s: number, l: number): Rgb {
  const ch = (n: number) => {
    const k = (n + h / 30) % 12;
    return (l - s * Math.min(l, 1 - l) * Math.max(-1, Math.min(k - 3, 9 - k, 1))) * 255;
  };
  return [ch(0), ch(8), ch(4)];
}

const WHITE = "#ffffff";

/** 大きさの決まった字。 */
type Fitted = { size: number; lines: string[] };

/** 入りきらず「…」で切ったか (元の名前が「…」で終わるときは数えない)。 */
const cut = (lines: string[], whole: string) => lines.at(-1)!.endsWith("…") && !whole.endsWith("…");

/**
 * 字を、入る中でいちばん大きくする。1 行に入るなら `oneLine` 倍までは小さくしてよい。入らなければ言葉の切れ目で
 * `maxLines` 行まで折り、それでも入らないときだけ言葉の途中で折る。最後の手段は、後ろの字を残して真ん中を省く。
 */
function fit(s: string, widthPx: number, max: number, min: number, maxLines: number, oneLine = 0.72): Fitted {
  const one = Math.floor((widthPx / widthOf(s, 1)) * 2) / 2;
  if (one >= max * oneLine) return { size: Math.min(max, one), lines: [s] };
  const sizes: number[] = [];
  for (let z = max; z >= min; z -= 2) sizes.push(z);
  const words = chunks(s).flatMap(atMarks);
  const ok = (ls: string[], z: number) =>
    !cut(ls, s) && !ls.some((l) => NO_LINE_START.has([...l][0]!)) && !splitsWord(ls, s) && words.every((c) => widthOf(c, z) <= widthPx) && (ls.length === 1 || [...ls.at(-1)!].length > 1);
  for (const pass of [ok, (ls: string[]) => !cut(ls, s)]) {
    // 2 行で入る大きさがあれば、字を大きいまま 3 行にするより先に採る。
    for (let n = 1; n <= maxLines; n++) {
      const least = n < maxLines ? Math.max(min, max * 0.6) : min;
      const z = sizes.find((v) => v >= least && pass(wrapSeed(s, widthPx, v, n), v));
      if (z) return { size: z, lines: wrapSeed(s, widthPx, z, n) };
    }
  }
  const cs = [...s];
  for (let n = cs.length - 1; n > 8; n--) {
    const head = Math.ceil(n * 0.55);
    const t = `${cs.slice(0, head).join("").trimEnd()}…${cs.slice(cs.length - (n - head)).join("").trimStart()}`;
    const ls = wrapSeed(t, widthPx, min, maxLines);
    if (!cut(ls, t)) return { size: min, lines: ls };
  }
  return { size: min, lines: wrapSeed(s, widthPx, min, maxLines) };
}

/** 候補の名前。ペアは「×」のあとで必ず折る (1 行に入るなら折らない)。長い名前は姓と名の間でも折って 3 行まで。 */
function fitName(e: PollShareEntry, widthPx: number, max: number, min: number, maxLines: number, oneLine = 0.72, tall = Infinity): Fitted {
  const name = shortName(e.name);
  const [a, b] = e.stamps?.[1] ? name.split(" × ") : [];
  if (!a || !b || widthOf(name, max * oneLine) <= widthPx) return fit(name, widthPx, max, min, maxLines, oneLine);
  const sized = (lines: string[]) => ({ lines, size: clamp(Math.floor(Math.min(widthPx / Math.max(...lines.map((l) => widthOf(l, 1))), tall / lines.length)), min * 0.7, max) });
  const two = sized([`${a} ×`, b]);
  const three = sized([...`${a} ×`.replace(/ (?=.* ×$)/, "\n").split("\n"), ...(a.includes(" ") ? [b] : b.replace(" ", "\n").split("\n"))]);
  return maxLines > 2 && three.size > two.size * 1.15 ? three : two;
}

/** 長いライブ名は、どれにも付く「THE IDOLM@STER」を省いて、見分けの付く後ろまで入れる。 */
const shortName = (name: string) => (name.length > 30 ? name.replace(/^THE IDOLM@STER /, "") : name);

const linesHeight = (t: Fitted, step: number) => t.size * step * t.lines.length;
function drawLines(t: Fitted, px: number, baseline: number, step: number, weight: Weight = "b", fill: string = WHITE, opacity = 1): string {
  return t.lines.map((l, i) => text(px, baseline + i * t.size * step, l, t.size, weight, fill, "start", opacity)).join("");
}

/** 横に並べる四角の間。 */
const tileGap = (side: number) => Math.max(6, Math.round(side * 0.045));
/** 候補の絵の幅 (アイドルは 1 つ、ペアは 2 つ、曲などは 0)。 */
const tilesWidth = (e: PollShareEntry, side: number) => (e.stamps?.length ? e.stamps.length * side + (e.stamps.length - 1) * tileGap(side) : 0);

/** アイドルの四角 (メンバーカラーに略称)。長い略称は言葉の切れ目で折る。 */
function tiles(e: PollShareEntry, px: number, py: number, side: number): string {
  return (e.stamps ?? [])
    .map((s, i) => {
      const x0 = px + i * (side + tileGap(side));
      const { fill, ink } = tileColors(s.color);
      const t = fit(s.label, side * 0.86, Math.round(side * 0.34), side * 0.09, 3, 0.5);
      const top = py + (side - linesHeight(t, 1.2)) / 2;
      return rect(x0, py, side, side, fill, Math.min(14, side * 0.1)) + t.lines.map((l, j) => text(x0 + side / 2, top + t.size * (0.97 + j * 1.2), l, t.size, "b", ink, "middle")).join("");
    })
    .join("");
}

const votesLabel = (n: number) => `${n.toLocaleString("ja-JP")}票`;

/** 1〜3 位。上から順に置く。下の順位の名前を、上の順位より大きくしない。`sides` は行の高さ。 */
function bigRows(entries: PollShareEntry[], ranks: number[], px: number, py: number, right: number, sides: number[], gap: number, sub: string, k: number): string {
  let cap = Infinity;
  return sides
    .map((side, i) => {
      const row = bigRow(entries[i]!, ranks[i]!, px, py, right, side, sub, k, cap);
      py += side + gap;
      cap = Math.max(row.size, 46 * k);
      return row.svg;
    })
    .join("");
}

/** 1〜3 位の 1 行: 順位・四角・名前と票数。`size` は名前の字の大きさ。 */
function bigRow(e: PollShareEntry, rank: number, px: number, py: number, right: number, side: number, sub: string, k: number, cap: number): { svg: string; size: number } {
  const middle = py + side / 2;
  const column = 66 * k;
  const drawn = tilesWidth(e, side);
  const x0 = px + column + (drawn ? drawn + 34 * k : 8 * k);
  const room = right - x0;
  const votes = clamp(Math.round(side * 0.17), 28 * k, 50 * k);
  const max = Math.min(cap, e.stamps?.length ? clamp(side * 0.42, 40 * k, 112 * k) : clamp(side * 0.5, 40 * k, 92 * k));
  // 名前と票数を行の高さに収める。
  const tall = (side - votes * 1.3) / 1.16;
  let name = fitName(e, room, Math.round(max), 26 * k, 3, 0.72, tall);
  if (name.size * name.lines.length > tall) name = fitName(e, room, Math.max(Math.round(tall / name.lines.length), 24 * k), 20 * k, 3, 0.72, tall);
  const start = middle - (linesHeight(name, 1.16) + votes * 1.3) / 2;
  const svg =
    text(px, middle + 18 * k, String(rank), 50 * k, "b", WHITE) +
    tiles(e, px + column, py, side) +
    drawLines(name, x0 - 2, start + name.size * 0.93, 1.16) +
    text(x0, start + linesHeight(name, 1.16) + votes * 1.02, votesLabel(e.votes), votes, "b", sub);
  return { svg, size: name.size };
}

function svgOpen(w: number, h: number, ground: string, px = w): string {
  return `<svg xmlns="http://www.w3.org/2000/svg" width="${px}" height="${Math.round((h * px) / w)}" viewBox="0 0 ${w} ${h}" font-family="${POLL_FONT}">` + rect(0, 0, w, h, ground);
}

const posterOf = (p: PollShare) => posterColors(p.hidden ? null : (p.entries[0]?.color ?? null));

// ---------------------------------------------------------------------------
// リンクのカード (2:1)
// ---------------------------------------------------------------------------

/**
 * X などのリンクのカード (1200×600)。左に主役の名前・お題・注釈と締切・説明、右に 1〜3 位。
 * 左下は X がページ名の札を重ねるので空け、下の行は右に寄せる。
 */
export function pollCardSvg(share: PollShare): string {
  const p = printableShare(share);
  const L = 56;
  const R = CARD_W - 56;
  const colW = 484;
  const { ground, sub } = posterOf(p);
  let svg = svgOpen(CARD_W, CARD_H, ground);
  let y = 62;
  if (p.subject) {
    const name = fit(shortName(p.subject), colW, 64, 30, 3);
    svg += drawLines(name, L - 2, y + name.size * 0.88, 1.18);
    y += linesHeight(name, 1.18) + 12;
  }
  const room = 470 - y;
  let title = p.subject ? fit(p.title, colW, 46, 26, 4, 0.8) : fit(p.title, colW, 70, 26, 4, 0.9);
  if (linesHeight(title, 1.26) > room) title = fit(p.title, colW, 36, 24, 7, 0.9);
  svg += drawLines(title, L - 2, y + title.size * 0.9, 1.26);
  y += linesHeight(title, 1.26) + 30;
  const when = cardDeadline(p.endsAt, p.open);
  const notes = p.scopeNote && widthOf(`${p.scopeNote} ・ ${when}`, 26) > colW ? [p.scopeNote, when] : [[p.scopeNote, when].filter(Boolean).join(" ・ ")];
  for (const n of notes) {
    svg += text(L, y, ellipsize(n, colW, 26), 26, "r", sub);
    y += 38;
  }
  const more = Math.min(3, Math.floor((500 - y) / 36));
  if (p.description && more > 0) for (const [i, l] of wrapSeed(p.description, colW, 25, more).entries()) svg += text(L, y + 10 + i * 36, l, 25, "r", WHITE, "start", 0.8);

  const X = 604;
  let shown = 0;
  if (p.hidden || !p.entries.length) {
    const lines = wrapSeed(p.hidden ? HIDDEN_NOTE : EMPTY_NOTE, 400, 34, 2);
    lines.forEach((l, i) => (svg += text((X + R) / 2, 300 - (lines.length - 1) * 25 + i * 50, l, 34, "b", WHITE, "middle")));
  } else {
    const ranks = competitionRanks(p.entries.map((e) => e.votes));
    shown = Math.min(3, p.entries.length);
    const pair = p.entries.slice(0, shown).some((e) => e.stamps?.[1]);
    let sides = ranks.slice(0, shown).map((n) => (pair ? [126, 114, 104] : [186, 132, 112])[Math.min(n, 3) - 1]!);
    const sum = () => sides.reduce((a, b) => a + b, 0);
    const gap = 20;
    // 同じ順位が並んでも、下の行 (時点と合計) に当たらない高さにする。
    const scale = Math.min(shown === 1 ? 1.25 : 1, (470 - gap * (shown - 1)) / sum());
    sides = sides.map((v) => v * scale);
    svg += bigRows(p.entries, ranks, X, 50 + (470 - sum() - gap * (shown - 1)) / 2, R, sides, gap, sub, 0.72);
  }
  return `${svg}${text(R, 562, footLabel(p, shown), 22, "r", WHITE, "end", 0.8)}</svg>`;
}

// ---------------------------------------------------------------------------
// 投稿に付ける縦長 (座標の幅 1080、高さは中身に合わせて最大 3:4)
// ---------------------------------------------------------------------------

/**
 * アプリのシェアが投稿に付ける縦長の画像。主役の名前・お題・注釈と締切・説明 (3 行まで)・1〜3 位・4〜6 位 (2 列)。
 * 候補が少ない・伏せたお題は高さを縮める (下を空けない)。`height` は刷る画像の高さ (px)。
 */
export function pollPostSvg(share: PollShare): { svg: string; height: number } {
  const p = printableShare(share);
  const L = 72;
  const R = POST_W - 72;
  const w = R - L;
  const { ground, sub } = posterOf(p);
  let body = "";
  let y = 88;
  if (p.subject) {
    const name = fit(shortName(p.subject), w, 92, 44, 3);
    body += drawLines(name, L - 3, y + name.size * 0.88, 1.16);
    y += linesHeight(name, 1.16) + 16;
  }
  const title = fit(p.title, w, p.subject ? 60 : 76, 36, 5, 0.8);
  body += drawLines(title, L - 2, y + title.size * 0.9, 1.26);
  y += linesHeight(title, 1.26) + 34;
  const note = [p.scopeNote, cardDeadline(p.endsAt, p.open)].filter(Boolean).join(" ・ ");
  let noteSize = 34;
  while (noteSize > 22 && widthOf(note, noteSize) > w) noteSize -= 1;
  body += text(L, y, ellipsize(note, w, noteSize), noteSize, "r", sub);
  if (p.description) {
    y += 14;
    for (const l of wrapSeed(p.description, w, 32, 3)) {
      y += 46;
      body += text(L, y, l, 32, "r", WHITE, "start", 0.85);
    }
  }
  y += 52;
  let shown = 0;
  if (p.hidden || !p.entries.length) {
    const lines = wrapSeed(p.hidden ? HIDDEN_NOTE : EMPTY_NOTE, w, 44, 2);
    lines.forEach((l, i) => (body += text(L, y + 76 + i * 60, l, 44, "b", WHITE)));
    y += 110 + lines.length * 60;
  } else {
    const ranks = competitionRanks(p.entries.map((e) => e.votes));
    const big = Math.min(3, p.entries.length);
    const rest = p.entries.slice(3, 6);
    const end = POST_MAX_H - 130;
    const pair = p.entries.some((e) => e.stamps?.[1]);
    const people = p.entries.some((e) => e.stamps?.length);
    const sizes = pair ? [212, 180, 160] : people ? [268, 204, 178] : [190, 160, 146];
    let sides = ranks.slice(0, big).map((n) => sizes[Math.min(n, 3) - 1]!);
    const sum = (v: number[]) => v.reduce((a, b) => a + b, 0);
    let gap = 28;
    // 4 位から: アイドルは四角つき。ペアと、半分の幅では読めない長い名前は 1 列。
    const gutter = 44;
    const half = (w - gutter) / 2 - 66;
    const long = rest.some((e) => widthOf(shortName(e.name), 26) > (half - (people ? 114 : 0)) * 1.8);
    const folds = !people && !long && rest.some((e) => widthOf(shortName(e.name), 38) * 0.84 > half);
    const [side, restGap] = [people ? 92 : folds ? 104 : 78, 24];
    const columns = pair || long ? 1 : 2;
    let rows = Math.ceil(rest.length / columns);
    const restTall = () => (rows ? 48 + rows * side + (rows - 1) * restGap : 0);
    // 入らなければ、上の絵を 7 割まで小さくし、それでも入らなければ 4 位からを減らす。
    const over = () => sum(sides) * 0.7 + 18 * (big - 1) + restTall() > end - y;
    while (rows && over()) rows--;
    const free = end - y - restTall();
    if (sum(sides) + gap * (big - 1) > free) {
      gap = 18;
      const k = clamp((free - gap * (big - 1)) / sum(sides), 0.45, 1);
      sides = sides.map((v) => Math.floor(v * k));
    }
    body += bigRows(p.entries, ranks, L, y, R, sides, gap, sub, 1);
    y += sum(sides) + gap * (big - 1);
    if (rows) {
      y += 48;
      const column = (w - gutter * (columns - 1)) / columns;
      const count = Math.min(rest.length, rows * columns);
      const perColumn = Math.ceil(count / columns);
      for (let i = 0; i < count; i++) {
        const e = rest[i]!;
        const x0 = L + Math.floor(i / perColumn) * (column + gutter);
        const top = y + (i % perColumn) * (side + restGap);
        const drawn = tilesWidth(e, side);
        const left = x0 + 66 + (drawn ? drawn + 22 : 0);
        const name = fitName(e, x0 + column - left, 38, 22, 2, 0.84);
        const start = top + side / 2 - (linesHeight(name, 1.2) + 40) / 2;
        body +=
          text(x0, top + side / 2 + 13, String(ranks[i + 3]!), 36, "r", sub) +
          tiles(e, x0 + 66, top, side) +
          drawLines(name, left, start + name.size * 0.95, 1.2) +
          text(left, start + linesHeight(name, 1.2) + 31, votesLabel(e.votes), 31, "r", sub);
      }
      y += perColumn * side + (perColumn - 1) * restGap;
      shown = count;
    }
    shown += big;
  }
  // X が切らずに出すのは 2:1 から 3:4 まで。中身が少なくても 2:1 より平たくしない。
  const height = Math.max(POST_W / 2, Math.min(POST_MAX_H, Math.round(y + 130)));
  const tag = "#アイドルライブDB";
  const tagW = widthOf(tag, 25);
  const foot = footLabel(p, shown);
  let footSize = 25;
  while (footSize > 16 && widthOf(foot, footSize) > w - tagW - 32) footSize -= 1;
  body += text(L, height - 56, foot, footSize, "r", WHITE, "start", 0.8) + text(R, height - 56, tag, 25, "b", WHITE, "end", 0.95);
  return { svg: svgOpen(POST_W, height, ground, POST_PX) + body + "</svg>", height: Math.round((height * POST_PX) / POST_W) };
}
