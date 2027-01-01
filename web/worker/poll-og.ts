// poll-og.ts — お題 1 件の共有画像を SVG で組む。PNG にするのは og-render.ts。
//
// 2 枚ある (docs/WEB-POLLS.md「共有画像」)。どちらもアプリのシェア画像と同じ黒地:
//   - リンクのカード (pollCardSvg、1200×600 = X の summary_large_image の 2:1)。左に題と説明、右に 1〜3 位の表彰台。
//   - 投稿に付ける縦長 (pollPostSvg、幅 900・高さは中身に合わせて最大 1200 = 3:4)。アプリのシェアが付ける。
//     題と説明の下に表彰台、その下に 4〜6 位の行。
// 締切まで順位を伏せるお題は候補を並べず、ページと同じ一行を出す。
// 書体は LINE Seed JP (SIL OFL 1.1)。ジャケ・キャラクターの画像・公式ロゴは入れない (版権物ゼロ)。
// アイドルは、アプリで画像を登録していないときと同じ判子 (メンバーカラーの丸に略称)、曲・ユニット・ライブは名前の札で見せる。
// グラデーション・光・影は使わない (DESIGN_SYSTEM)。
//
// SVG の中では字の幅を測れないので、幅は LINE Seed JP の字幅を多めに見積もって決める (はみ出さない側)。

import { competitionRanks, hiddenNote } from "../src/lib/poll-view";

export const POLL_FONT = "LINE Seed JP";

export const CARD_W = 1200;
export const CARD_H = 600;
export const POST_W = 900;
export const POST_MAX_H = 1200;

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
  /** 締切 (UNIX 秒)。 */
  endsAt: number;
  /** まだ受け付けているか。締め切ったお題は「締切」を「終了」にする。 */
  open: boolean;
  /** 締切まで順位と票数を伏せている (API の votes_hidden)。 */
  hidden: boolean;
  /** 伏せていても、投票した人には見えるお題 (API の reveal_on_vote)。一行の言葉だけが変わる。 */
  revealOnVote?: boolean;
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
    entries: p.entries.map((e) => ({ ...e, name: printable(e.name) || e.name })),
  };
}

/** 1 字の幅 (em)。LINE Seed JP の英数は広めなので多めに見積もる。和字は全角。 */
export function seedWidth(ch: string, weight: Weight): number {
  const cp = ch.codePointAt(0)!;
  const wide = weight === "k" ? 1.06 : 1;
  if (cp === 0x20) return 0.35;
  // 実測 (ExtraBold) に少し足した値。W と @ は広く、I と E・L・S・T などは大文字でも狭い。
  if (cp < 0x7f) return (/[W@]/.test(ch) ? 1.2 : /[Mm%w]/.test(ch) ? 1.03 : /[EFJLST1-9]/.test(ch) ? 0.73 : /[ABCDGHKNOPQRUVXYZ0#&]/.test(ch) ? 0.86 : /[Iilj.,:;'!|]/.test(ch) ? 0.36 : 0.69) * wide;
  if (cp >= 0xff61 && cp <= 0xff9f) return 0.5;
  return 1;
}

function widthOf(s: string, size: number, weight: Weight): number {
  let w = 0;
  for (const ch of s) w += seedWidth(ch, weight);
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
export function wrapSeed(text: string, widthPx: number, size: number, weight: Weight, maxLines: number, hang = 0): string[] {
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
      // 句点・読点は字の右半分が空きなので、hang の余白があれば行末にぶら下げる。
      if (hang && /^[。、]$/.test(t) && widthOf(line + t, size, weight) - size / 2 <= widthPx + hang) {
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

export const HIDDEN_NOTE = hiddenNote(false);
export const EMPTY_NOTE = "まだ票がありません。";

// ---------------------------------------------------------------------------
// 部品
// ---------------------------------------------------------------------------

function x(s: string): string {
  return s.replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]!);
}

const HEX = /^#[0-9a-fA-F]{6}$/;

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

function svgOpen(w: number, h: number): string {
  return `<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}" font-family="${POLL_FONT}">` + rect(0, 0, w, h, NIGHT);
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

/** 入りきらず「…」で切ったか (元の名前が「…」で終わるときは数えない)。 */
const cut = (lines: string[], whole: string) => lines.at(-1)!.endsWith("…") && !whole.endsWith("…");

/** 題の字の大きさと、その大きさで許す行数。 */
const CARD_TITLE = [[60, 3], [54, 4], [48, 4], [42, 5], [38, 6], [34, 7]] as const;
const POST_TITLE = [[72, 2], [64, 3], [56, 4], [48, 5], [42, 5]] as const;

/**
 * 黒地の題。短い題は大きく、長い題は字を小さくして行を増やす。最後の行に 1〜2 字だけ残る大きさと、
 * 1 行に入らない言葉を途中で折る大きさは避ける。
 */
function nightTitle(title: string, widthPx: number, steps: readonly (readonly [number, number])[], hang: number): { size: number; lines: string[] } {
  const all = steps.map(([size, n]) => ({ size, lines: wrapSeed(title, widthPx, size, "k", n, hang) }));
  const fits = all.filter((t) => !cut(t.lines, title));
  const words = chunks(title).flatMap(atMarks);
  const whole = (t: { size: number }) => words.every((c) => widthOf(c, t.size, "k") <= widthPx);
  const tail = (t: { lines: string[] }) => t.lines.length === 1 || [...t.lines.at(-1)!].length > 2;
  return fits.find((t) => whole(t) && tail(t)) ?? fits.find(tail) ?? fits[0] ?? all.at(-1)!;
}

/** 判子 1 つ (メンバーカラーの丸に略称)。 */
function stamp(px: number, py: number, side: number, s: PollStamp): string {
  const c = nightPalette(s.color);
  let size = side * ([...s.label].length >= 3 ? 0.26 : 0.34);
  while (size > side * 0.13 && widthOf(s.label, size, "k") > side * 0.8) size -= 1;
  // 1 行では読めない大きさになる長い名前 (「アスラン=ベルゼビュートⅡ世」) は、言葉の切れ目で折る。
  let lines = [s.label];
  if (widthOf(s.label, size, "k") > side * 0.8) {
    size = side * 0.16;
    const whole = (z: number) => chunks(s.label).every((c) => widthOf(c, z, "k") <= side * 0.8);
    while (size > side * 0.09 && (!whole(size) || wrapSeed(s.label, side * 0.8, size, "k", 4).length > 3)) size -= 0.5;
    lines = wrapSeed(s.label, side * 0.8, size, "k", 3);
  }
  const cx = px + side / 2;
  const cy = py + side / 2;
  return (
    `<circle cx="${r(cx)}" cy="${r(cy)}" r="${r(side * 0.48)}" fill="${c.deep}" stroke="${c.accent}" stroke-width="${r(side * 0.035)}"/>` +
    lines.map((l, i) => text(cx, cy + size * (0.36 + (i - (lines.length - 1) / 2) * 1.2), l, size, "k", c.accent, "middle")).join("")
  );
}

/** 長いライブ名は、どれにも付く「THE IDOLM@STER」を省いて、見分けの付く後ろまで入れる。 */
const shortName = (name: string) => (name.length > 30 ? name.replace(/^THE IDOLM@STER /, "") : name);

/** 4〜6 位の 1 行の名前。入らなければ字を下げ、それでも長ければ真ん中を省いて、公演を見分ける後ろの字を残す。 */
function fitRow(name: string, widthPx: number): { text: string; size: number } {
  let size = 30;
  while (size > 22 && widthOf(name, size, "b") > widthPx) size -= 1;
  if (widthOf(name, size, "b") <= widthPx) return { text: name, size };
  const cs = [...name];
  for (let n = cs.length - 1; n > 8; n--) {
    const head = Math.ceil(n * 0.55);
    const t = `${cs.slice(0, head).join("").trimEnd()}…${cs.slice(cs.length - (n - head)).join("").trimStart()}`;
    if (widthOf(t, size, "b") <= widthPx) return { text: t, size };
  }
  return { text: ellipsize(name, widthPx, size, "b"), size };
}

/** 名前の札 (上の辺にブランドの色)。言葉が 1 行に収まる大きさまで字を下げ、長すぎる言葉だけ途中で折る。 */
function namePlate(px: number, py: number, w: number, h: number, e: PollShareEntry, base: number): string {
  const c = nightPalette(e.color);
  const inner = w - 28;
  const name = shortName(e.name);
  const wrap = (z: number) => wrapSeed(name, inner, z, "k", Math.max(1, Math.floor((h - 28) / (z * 1.24))));
  // 言葉が途中で折れず、札に収まる大きさまで下げる。半分まで下げても折れる長い言葉は、折ってでも大きいほうを取る。
  const bad = (ls: string[], z: number) => ls.length * z * 1.24 > h - 28 || cut(ls, name) || ls.some((l) => NO_LINE_START.has([...l][0]!));
  const sizes = Array.from({ length: Math.floor(base * 0.5) + 1 }, (_, i) => base - i);
  const size = sizes.find((z) => !bad(wrap(z), z) && !splitsWord(wrap(z), name)) ?? sizes.find((z) => !bad(wrap(z), z)) ?? sizes.at(-1)!;
  const lines = wrap(size);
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
    const min = first ? 24 : 19;
    while (size > min && widthOf(e.name, size, "b") > w + 10) size -= 1;
    // ペアは「×」で分けて 1 人 1 行にする。
    const [one, other] = e.stamps[1] ? e.name.split(" × ") : [];
    const split = one && other ? [`${one} ×`, other] : null;
    const two = () => split ?? wrapSeed(e.name, w, size, "b", 2);
    const over = (ls: string[]) => cut(ls, e.name) || ls.some((l) => widthOf(l, size, "b") > w + 10);
    let lines = widthOf(e.name, size, "b") > w + 10 ? two() : [e.name];
    while (size > min * 0.8 && over(lines)) {
      size -= 1;
      lines = two();
    }
    lines = lines.map((l) => ellipsize(l, w + 10, size, "b"));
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
export function pollCardSvg(share: PollShare): string {
  const p = printableShare(share);
  const L = 56;
  const R = CARD_W - 56;
  const colW = 452;
  const { accent } = nightPalette(p.hidden ? null : p.entries[0]?.color ?? null);
  const ring = (radius: number, alpha: number) => `<circle cx="1010" cy="70" r="${radius}" fill="none" stroke="${white(alpha)}" stroke-width="3"/>`;
  let svg =
    svgOpen(CARD_W, CARD_H) +
    ring(330, 0.06) +
    ring(220, 0.1) +
    rect(L, 62, 30, 6, accent) +
    text(L + 44, 75, "みんなの投票", 26, "b", white(0.82)) +
    text(R, 75, cardDeadline(p.endsAt, p.open), 28, "b", white(0.82), "end");
  const t = nightTitle(p.title, colW, CARD_TITLE, 10);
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
    const lines = wrapSeed(p.hidden ? hiddenNote(!!p.revealOnVote) : EMPTY_NOTE, 400, 34, "b", 2);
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
 * アプリのシェアが投稿に付ける縦長の画像。カードと同じ黒地に、題 (5 行まで)・注釈・説明 (3 行まで)・
 * 1〜3 位の表彰台・4〜6 位の行・下の行。候補が少ない・伏せたお題は高さを縮める (下を空けない)。
 * logo はアプリのマーク (PNG の data URL)。
 */
export function pollPostSvg(share: PollShare, logo?: string): { svg: string; height: number } {
  const p = printableShare(share);
  const L = 60;
  const R = POST_W - 60;
  const w = R - L;
  const { accent } = nightPalette(p.hidden ? null : p.entries[0]?.color ?? null);
  const ring = (radius: number, alpha: number) => `<circle cx="800" cy="90" r="${radius}" fill="none" stroke="${white(alpha)}" stroke-width="3"/>`;
  let body =
    ring(330, 0.06) +
    ring(220, 0.1) +
    rect(L, 78, 32, 7, accent) +
    text(L + 48, 92, "みんなの投票", 28, "b", white(0.82)) +
    text(R, 92, cardDeadline(p.endsAt, p.open), 28, "b", white(0.82), "end");
  const t = nightTitle(p.title, w, POST_TITLE, 30);
  let y = 116;
  for (const l of t.lines) {
    y += Math.round(t.size * 1.22);
    body += text(L, y, l, t.size, "k", "#ffffff");
  }
  if (p.scopeNote) {
    y += 54;
    body += text(L, y, ellipsize(p.scopeNote, w, 28, "b"), 28, "b", white(0.62));
  }
  if (p.description) {
    y += 16;
    for (const l of wrapSeed(p.description, w, 30, "r", 3)) {
      y += 46;
      body += text(L, y, l, 30, "r", white(0.7));
    }
  }
  y += 44;
  let shown = 0;
  if (p.hidden || !p.entries.length) {
    body += rect(L, y, w, 180, white(0.07), 18) + text(POST_W / 2, y + 102, p.hidden ? hiddenNote(!!p.revealOnVote) : EMPTY_NOTE, 32, "b", white(0.82), "middle");
    y += 180;
  } else {
    // 表彰台はカードと同じ部品を幅いっぱいまで広げる。題と説明が長いお題は、下に収まる大きさまで縮める。
    const ranks = competitionRanks(p.entries.map((e) => e.votes));
    const [w1, w2, gap, tall] = [226, 176, 14, 398];
    const top3 = Math.min(3, p.entries.length);
    const end = POST_MAX_H - 112;
    const more = Math.max(0, Math.min(p.entries.length - 3, 3));
    const full = Math.min(w / (w1 + 2 * (w2 + gap)), (end - y) / tall);
    // 少し縮めれば 4〜6 位が全部入るなら縮める。
    const snug = (end - y - 24 - more * 64) / tall;
    const k = more && snug >= 1 ? Math.min(full, snug) : full;
    let px = (POST_W / k - w1 - (top3 - 1) * (w2 + gap)) / 2;
    let stage = "";
    for (const i of [1, 0, 2].filter((n) => n < top3)) {
      const pw = i === 0 ? w1 : w2;
      stage += podium(px, tall, pw, p.entries[i]!, ranks[i]!, i === 0, accent);
      px += pw + gap;
    }
    body += `<g transform="translate(0 ${r(y)}) scale(${k.toFixed(3)})">${stage}</g>`;
    y += tall * k;
    const rows = Math.max(0, Math.min(more, Math.floor((end - y - 24) / 64 + 0.01)));
    if (rows) y += 24;
    for (let i = 3; i < 3 + rows; i++) {
      const e = p.entries[i]!;
      const n = e.votes.toLocaleString("ja-JP");
      const vw = n.length * 32 * 0.62 + 30;
      const row = fitRow(shortName(e.name), w - 84 - vw - 20);
      body +=
        `<line x1="${L}" y1="${r(y)}" x2="${R}" y2="${r(y)}" stroke="${white(0.14)}" stroke-width="2"/>` +
        text(L + 24, y + 43, String(ranks[i]!), 30, "k", white(0.62), "middle") +
        rect(L + 62, y + 18, 6, 30, nightPalette(e.color).accent) +
        text(L + 84, y + 43, row.text, row.size, "b", "#ffffff") +
        text(R - 24, y + 43, n, 32, "k", "#ffffff", "end") +
        text(R, y + 43, "票", 18, "b", white(0.62), "end");
      y += 64;
    }
    shown = top3 + rows;
  }
  // X が切らずに出すのは 2:1 から 3:4 まで。中身が少なくても 2:1 より平たくしない。
  const height = Math.max(POST_W / 2, Math.min(POST_MAX_H, Math.round(y + 112)));
  const name = "アイドルライブDB";
  const nameW = widthOf(name, 24, "b");
  const foot = footLabel(p, shown);
  let footSize = 24;
  while (footSize > 16 && widthOf(foot, footSize, "b") > w - nameW - 62) footSize -= 1;
  body += text(L, height - 40, foot, footSize, "b", white(0.55));
  if (logo) body += `<image href="${logo}" x="${r(R - nameW - 42)}" y="${height - 66}" width="32" height="32"/>`;
  body += text(R, height - 40, name, 24, "b", white(0.82), "end");
  return { svg: svgOpen(POST_W, height) + body + "</svg>", height };
}
