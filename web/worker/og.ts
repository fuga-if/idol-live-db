// og.ts — ノート 1 本の共有画像 (OGP、1200×630) を SVG で組む。PNG にするのは og-render.ts。
//
// 見た目は「会場とチケット」: 客席の暗転の地に、紙のチケットを 1 枚。左の帯は公演のペンライトの色、
// 右の半券は公演の日付 (公演を付けていなければ NOTE の印字)。
// ジャケ・キャラクターの画像・公式ロゴは入れない (共有画像は外へ配られる。版権物ゼロ。web/public/og と同じ)。
// グラデーション・光・影は使わない (DESIGN_SYSTEM)。

import { KIND_LABEL, showsName, stubDate, type NoteItem } from "./render";

export const OG_W = 1200;
export const OG_H = 630;

/** tokens.css の値 (ダークの地・チケットの紙)。 */
const C = {
  bg: "#15131c",
  ticket: "#fffdf8",
  ink: "#1b1822",
  sub: "#6b6478",
  dash: "#cec3b0",
  stamp: "#b42335",
  paperOnDark: "#f6f1e7",
  mutedOnDark: "#9a93a8",
};

export const OG_FONT = "Zen Kaku Gothic New";

/** 行頭に置かない字 (句読点・閉じ括弧・小書きの仮名・長音)。 */
const NO_LINE_START = new Set([..."、。，．・：；？！ー―‐～…‥）〕］｝〉》」』】〙〗〟’”ぁぃぅぇぉっゃゅょゎァィゥェォッャュョヮヵヶ)]},.!?:;%"]);

/** 行末に置かない字 (開き括弧)。 */
const NO_LINE_END = new Set([..."（〔［｛〈《「『【〘〖〝‘“([{"]);

/** 1 字の幅 (em)。和字は全角、英数は Zen Kaku Gothic New の平均より少し広めに見積もる (はみ出さない側)。 */
export function charWidth(ch: string): number {
  const cp = ch.codePointAt(0)!;
  if (cp === 0x20) return 0.3;
  if (cp < 0x7f) return /[A-Z0-9mwMW@%&]/.test(ch) ? 0.66 : 0.52;
  if (cp >= 0xff61 && cp <= 0xff9f) return 0.5; // 半角カナ
  return 1;
}

/**
 * 決まった幅 (em) に折り返す。英単語の途中では切らない (単語が 1 行より長いときだけ切る)。
 * maxLines を越えたら最後の行を「…」で終える。
 */
export function wrap(text: string, widthEm: number, maxLines: number): string[] {
  const s = text.replace(/\s+/g, " ").trim();
  // 英数の連なりは 1 かたまり、ほかは 1 字ずつ。
  const tokens = s.match(/[A-Za-z0-9@#&'’._\-!?]+|\s|./gu) ?? [];
  const lines: string[] = [];
  let line = "";
  let w = 0;
  const width = (t: string) => [...t].reduce((a, c) => a + charWidth(c), 0);
  const push = () => {
    // 行末禁則: 開き括弧は次の行へ送る。
    const chars = [...line.trimEnd()];
    let carry = "";
    while (chars.length > 1 && NO_LINE_END.has(chars[chars.length - 1]!)) carry = chars.pop()! + carry;
    lines.push(chars.join(""));
    line = carry;
    w = width(carry);
  };
  for (const t of tokens) {
    const tw = width(t);
    if (t === " " && line === "") continue;
    if (w + tw <= widthEm) {
      line += t;
      w += tw;
      continue;
    }
    if (tw > widthEm) {
      // 1 行に収まらない長い単語は字で切る。
      for (const c of t) {
        const cw = charWidth(c);
        if (w + cw > widthEm) push();
        line += c;
        w += cw;
      }
      continue;
    }
    // 行頭禁則: 句読点などは前の行にぶら下げる。
    if (NO_LINE_START.has([...t][0]!) && line) {
      line += t;
      push();
      continue;
    }
    push();
    if (t !== " ") {
      line += t;
      w += tw;
    }
  }
  if (line.trim()) push();
  if (lines.length <= maxLines) return lines;
  const kept = lines.slice(0, maxLines);
  let last = kept[maxLines - 1]!;
  while (last && width(last) + 1 > widthEm) last = [...last].slice(0, -1).join("");
  kept[maxLines - 1] = `${last}…`;
  return kept;
}

function x(s: string): string {
  return s.replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]!);
}

/** 公演のペンライトの色。付けた公演に色が無ければ スタンプの赤。 */
function bandColor(n: NoteItem): string {
  const shows = n.shows?.length ? n.shows : n.show ? [n.show] : [];
  const c = shows.find((s) => s.color && /^#[0-9a-fA-F]{6}$/.test(s.color))?.color;
  return c ?? C.stamp;
}

/** 題の大きさ。短い題ほど大きく (3 行に収まる最大)。 */
function titleLayout(title: string, widthPx: number): { size: number; lines: string[] } {
  for (const size of [72, 64, 56, 50]) {
    const lines = wrap(title, widthPx / size, 3);
    if (!lines[lines.length - 1]!.endsWith("…") || size === 50) return { size, lines };
  }
  return { size: 50, lines: wrap(title, widthPx / 50, 3) };
}

/** チケットの寸法: 地の上に 48px の余白。右 300px が半券。左 24px が帯。 */
const T = (() => {
  const tx = 48;
  const ty = 48;
  const tw = OG_W - 96;
  const th = OG_H - 96;
  const stubW = 300;
  const cut = tx + tw - stubW; // 切り取り線の x
  const bodyX = tx + 72; // 帯 (24px) の右
  return { tx, ty, tw, th, stubW, cut, r: 18, notch: 22, bodyX, bodyW: cut - bodyX - 56 };
})();

/**
 * 地・チケットの紙・左の帯・切り取り線。帯は colors を上から同じ高さで積む (1 色なら 1 本)。
 */
function ticket(colors: string[]): string {
  const { tx, ty, tw, th, cut, r, notch } = T;
  const band = `M${tx},${ty + r} A${r},${r} 0 0 1 ${tx + r},${ty} H${tx + 24} V${ty + th} H${tx + r} A${r},${r} 0 0 1 ${tx},${ty + th - r} Z`;
  const bandSvg =
    colors.length <= 1
      ? `<path d="${band}" fill="${colors[0] ?? C.stamp}"/>`
      : `<clipPath id="band"><path d="${band}"/></clipPath><g clip-path="url(#band)">` +
        colors.map((c, i) => `<rect x="${tx}" y="${(ty + (th * i) / colors.length).toFixed(2)}" width="24" height="${(th / colors.length + 0.5).toFixed(2)}" fill="${c}"/>`).join("") +
        `</g>`;
  return (
    `<rect width="${OG_W}" height="${OG_H}" fill="${C.bg}"/>\n` +
    `<path d="M${tx + r},${ty} H${cut - notch} A${notch},${notch} 0 0 0 ${cut + notch},${ty} H${tx + tw - r} A${r},${r} 0 0 1 ${tx + tw},${ty + r} V${ty + th - r} A${r},${r} 0 0 1 ${tx + tw - r},${ty + th} H${cut + notch} A${notch},${notch} 0 0 0 ${cut - notch},${ty + th} H${tx + r} A${r},${r} 0 0 1 ${tx},${ty + th - r} V${ty + r} A${r},${r} 0 0 1 ${tx + r},${ty} Z" fill="${C.ticket}"/>\n` +
    `${bandSvg}\n` +
    `<line x1="${cut}" y1="${ty + notch + 10}" x2="${cut}" y2="${ty + th - notch - 10}" stroke="${C.dash}" stroke-width="3" stroke-dasharray="10 10"/>`
  );
}

/** 題の文字列を、決まった大きさの中で行に組む。 */
function titleText(t: { size: number; lines: string[] }, top: number): string {
  const lineH = Math.round(t.size * 1.25);
  return t.lines
    .map((l, i) => `<text x="${T.bodyX}" y="${top + i * lineH + t.size}" font-size="${t.size}" font-weight="900" fill="${C.ink}">${x(l)}</text>`)
    .join("");
}

/**
 * ノートの共有画像の SVG。logo はアプリのマーク (PNG の data URL。無ければ置かない)。
 */
export function ogSvg(n: NoteItem, logo?: string): string {
  const shows = n.shows?.length ? n.shows : n.show ? [n.show] : [];
  const sd = shows[0] ? stubDate(shows[0].date) : null;
  const band = bandColor(n);

  const { ty, th, cut, stubW, bodyX, bodyW } = T;

  const kind = KIND_LABEL[n.kind] ?? "ノート";
  const t = titleLayout(n.title, bodyW);

  const kindW = [...kind].length * 30 + 24;
  const showLine = shows.length ? wrap(showsName(shows), (bodyW - kindW) / 26, 1)[0]! : "";

  // 半券
  const sx = cut + stubW / 2;
  const stub = sd
    ? `<text x="${sx}" y="${ty + 150}" text-anchor="middle" font-size="30" font-weight="700" fill="${C.sub}" letter-spacing="4">${x(sd.top)}</text>` +
      `<text x="${sx}" y="${ty + 290}" text-anchor="middle" font-size="150" font-weight="900" fill="${C.ink}">${x(sd.big)}</text>` +
      `<text x="${sx}" y="${ty + 350}" text-anchor="middle" font-size="30" font-weight="700" fill="${C.sub}" letter-spacing="4">${x(sd.bottom)}</text>` +
      `<text x="${sx}" y="${ty + 400}" text-anchor="middle" font-size="24" font-weight="700" fill="${C.sub}">${x(sd.spoken.replace(/^(\d+)年.*/, "$1"))}</text>`
    : `<text x="${sx}" y="${ty + th / 2 + 24}" text-anchor="middle" font-size="64" font-weight="900" fill="${C.ink}" letter-spacing="6">NOTE</text>`;

  const logoImg = logo ? `<image href="${logo}" x="${bodyX}" y="${ty + th - 92}" width="44" height="44"/>` : "";
  const siteX = logo ? bodyX + 58 : bodyX;

  return `<svg xmlns="http://www.w3.org/2000/svg" width="${OG_W}" height="${OG_H}" viewBox="0 0 ${OG_W} ${OG_H}" font-family="${OG_FONT}">
${ticket([band])}
<text x="${bodyX}" y="${ty + 96}" font-size="30" font-weight="700" fill="${C.stamp}">${x(kind)}</text>
${showLine ? `<text x="${bodyX + kindW}" y="${ty + 96}" font-size="26" font-weight="700" fill="${C.sub}">${x(showLine)}</text>` : ""}
${titleText(t, ty + 128)}
${logoImg}
<text x="${siteX}" y="${ty + th - 60}" font-size="26" font-weight="700" fill="${C.sub}">${x(n.author.name)}</text>
<text x="${siteX}" y="${ty + th - 26}" font-size="22" font-weight="700" fill="${C.sub}">アイドルライブDB のノート</text>
${stub}
</svg>`;
}

// ---------------------------------------------------------------------------
// お題の共有画像。ノートと同じチケットの形で、左の帯はブランドの色、半券は締切の日付。
// 見た目は 2026-12-22 に fuga さんが「案B」で決めたもの (お題のシェア画像の見本)。
// ---------------------------------------------------------------------------

/** お題の画像に載せる値 (Worker が API のお題と /poll-pick/brands.json から組む)。 */
export type PollOg = {
  title: string;
  /** 締切 (UNIX 秒)。半券に日本時間の月・日・曜日を刷る。 */
  endsAt: number;
  /** まだ受け付けているか。締め切ったお題は半券の頭を「終了」にする。 */
  open: boolean;
  /** 「みんなの投票」の右に添えるブランドの短い名前 (ブランド限定のお題だけ。無ければ空)。 */
  brandLabel: string;
  /** 帯の色 (上から)。ブランド限定ならそのブランド、それ以外は全ブランド。 */
  bandColors: string[];
};

/** UNIX 秒 → 日本時間の半券の日付 (月の英字・日・曜日の英字)。 */
export function pollStubDate(epoch: number): { top: string; big: string; bottom: string } {
  const d = new Date((epoch + 9 * 3600) * 1000);
  const p = (n: number) => String(n).padStart(2, "0");
  const iso = `${d.getUTCFullYear()}-${p(d.getUTCMonth() + 1)}-${p(d.getUTCDate())}`;
  const sd = stubDate(iso)!;
  return { top: sd.top, big: sd.big, bottom: sd.bottom };
}

/** 題の大きさ。見本の 64 から、3 行に収まるまで小さくする。 */
function pollTitleLayout(title: string, widthPx: number): { size: number; lines: string[] } {
  for (const size of [64, 56, 50]) {
    const lines = wrap(title, widthPx / size, 3);
    if (!lines[lines.length - 1]!.endsWith("…") || size === 50) return { size, lines };
  }
  return { size: 50, lines: wrap(title, widthPx / 50, 3) };
}

/** お題の共有画像の SVG。logo はアプリのマーク (PNG の data URL。無ければ置かない)。 */
export function pollOgSvg(p: PollOg, logo?: string): string {
  const { ty, th, cut, stubW, bodyX, bodyW } = T;
  const kicker = "みんなの投票";
  const kickerW = [...kicker].length * 30 + 18;
  const brand = p.brandLabel ? wrap(p.brandLabel, (bodyW - kickerW) / 26, 1)[0]! : "";
  const t = pollTitleLayout(p.title, bodyW);
  const colors = p.bandColors.filter((c) => /^#[0-9a-fA-F]{6}$/.test(c));
  const sd = pollStubDate(p.endsAt);
  const sx = cut + stubW / 2;
  const logoImg = logo ? `<image href="${logo}" x="${bodyX}" y="${ty + th - 92}" width="44" height="44"/>` : "";
  const siteX = logo ? bodyX + 58 : bodyX;
  return `<svg xmlns="http://www.w3.org/2000/svg" width="${OG_W}" height="${OG_H}" viewBox="0 0 ${OG_W} ${OG_H}" font-family="${OG_FONT}">
${ticket(colors.length ? colors : [C.stamp])}
<text x="${bodyX}" y="${ty + 96}" font-size="30" font-weight="700" fill="${C.stamp}">${kicker}</text>
${brand ? `<text x="${bodyX + kickerW}" y="${ty + 96}" font-size="26" font-weight="700" fill="${C.sub}">${x(brand)}</text>` : ""}
${titleText(t, ty + 128)}
${logoImg}
<text x="${siteX}" y="${ty + th - 61}" font-size="24" font-weight="700" fill="${C.sub}">アイドルライブDB のお題</text>
<text x="${sx}" y="${ty + 130}" text-anchor="middle" font-size="26" font-weight="700" fill="${C.stamp}">${p.open ? "締切" : "終了"}</text>
<text x="${sx}" y="${ty + 190}" text-anchor="middle" font-size="30" font-weight="700" fill="${C.sub}" letter-spacing="4">${x(sd.top)}</text>
<text x="${sx}" y="${ty + 330}" text-anchor="middle" font-size="150" font-weight="900" fill="${C.ink}">${x(sd.big)}</text>
<text x="${sx}" y="${ty + 390}" text-anchor="middle" font-size="30" font-weight="700" fill="${C.sub}" letter-spacing="4">${x(sd.bottom)}</text>
</svg>`;
}
