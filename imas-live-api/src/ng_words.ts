// ng_words.ts — 利用者が書く短い文 (お題のひとこと) の言葉の確かめ。
//
// 2 段に分ける。
//   block  (禁止語) … 送る前に止める。どの言葉かを返し、アプリはその場で示す。
//   review (注意語) … 送れるが本人にだけ見える状態 (pending) で止め、運営が Discord で確かめる。
//                     ほかの推し・ブランドと比べて下げる言い方 (対立煽り) が主な対象。
// URL・メール・電話番号は block (人を外へ連れ出す・個人情報)。
//
// 語のリストはここ (サーバー) にだけ置く。足すときは Worker を出し直すだけで、アプリは出し直さない。
// 照合の前に、全角半角・大文字小文字・カタカナ/ひらがなを揃え、空白と記号を抜く。
// 伏せ字 (〇・○・●・＊・* ・×) は、語の中のどの 1 文字の代わりにもなる (ただし語の全部は伏せられない)。

export type WordVerdict =
  | { level: "ok" }
  | { level: "block"; word: string; kind: "word" | "link" | "contact" }
  | { level: "review"; word: string };

/**
 * 送る前に止める言葉。揃えたあとの形 (ひらがな・小文字) で書く。
 * 日本語は語の切れ目が無く部分一致になるので、ほかの語の中に現れる短いかなは入れない
 * (「しね」は「推しね」、「しんで」は「シンデレラ」、「ばか」は「ばかり」、「えた」は「見えた」に当たる)。
 * 足すときは test/ng_words.test.ts の「ふつうの感想は止めない」に当たらないか確かめる。
 */
const BLOCK_WORDS: readonly string[] = [
  // 死・暴力
  "死ね", "氏ね", "市ね", "死んでくれ", "殺す", "殺せ", "ぶっころ", "きえろ", "消えろ", "くたばれ",
  // 人への悪口
  "きもい", "きもすぎ", "きっしょ", "きしょい", "うざい", "うぜえ", "ぶさいく", "不細工", "ぶすすぎ",
  "馬鹿", "低能", "池沼", "がいじ", "害児", "きちがい", "気違い", "ごみくず",
  // ファン同士で相手を下げる呼び方
  "にわか", "老害", "厨房", "いきりおた", "おたくきも",
  // 性的なこと
  "せっくす", "やりまん", "ちんこ", "まんこ",
  // 差別語 (代表的なもの)
  "しなじん", "支那", "めくら", "つんぼ",
];

/**
 * 本人にだけ見せて運営が確かめる言い方 (比べて下げる・不正を疑う・終わったと言う)。
 * 止めすぎると「確認中」ばかりになるので、ほめる文に出てくる語 (負けない・ありえないくらい好き) は入れない。
 */
const REVIEW_WORDS: readonly string[] = [
  "よりうえ", "より上", "よりした", "より下", "よりまし", "格下", "下位互換", "上位互換",
  "おわこん",
  // 「終わってる」だけだと「公演は終わってるのに」に当たるので、言い切る形に絞る (2026-12-11)。
  "終わってるわ", "おわってるわ", "終わってるじゃん", "おわってるじゃん", "終わってるだろ", "おわってるだろ",
  "終わってんな", "おわってんな", "完全に終わってる", "かんぜんにおわってる",
  "組織票", "そしきひょう", "不正", "工作", "複垢", "ふくあか", "自演", "票操作",
  "あんち", "害悪", "荒らし", "炎上", "信者", "おまえら", "お前ら",
  "ほかのぶらんど", "他ぶらんど", "他p", "よそのp", "ほかのp",
  // 「ださい」は「ください」に当たるので入れない (fuga「ださいを注意語にしないでほしい」2026-12-11)。「だっさ」は残す。
  "だっさ", "つまらない", "つまらん", "論外", "くそきょく", "糞曲", "いらないきょく", "いらない曲",
];

/**
 * 語を含むが悪口ではない言い方。照合の前に文から抜く (揃えたあとの形で書く)。
 * 語を消すと悪口の形まで通るので、ふつうの言葉のほうをここに足す (fuga「絞る」でOK 2026-12-11)。
 * 悪口の形が抜けないよう、語のあとに続く字まで含めて書く (「がいじら」だと「ガイジら」が通る)。
 */
const SAFE_PHRASES: readonly string[] = [
  // がいじ
  "がいじらし", "がいじり", "がいじる", "がいじわる", "がいじくる", "がいじめ", "いがいじ", "がいじゃ",
  // にわか
  "にわか雨", "にわかあめ", "にわかに信", "にわかにしん", "にわかには信", "にわかにはしん",
  // めくら
  "めくらな", "めくらず", "めくられ", "めくらせ", "めくらい",
  // 終わってる
  "終わってるわけ", "おわってるわけ",
  // ほかのP・よそのP (Pさん同士のふつうの話)
  "ほかのpさん", "よそのpさん", "他pさん",
  // 不正
  "不正解", "不正確",
  // 工作
  "図画工作", "ずがこうさく", "夏休みの工作", "工作きっと",
  // あんち
  "あんちょ", "あんちえいじ", "あんちゃん",
  // よりした
  "よりしたい", "よりしたく", "よりしたし", "よりしたが",
];

/** 伏せ字に使われる文字 (揃えたあとの形)。 */
const MASKS = "〇○●◯◎*×✕□■";

/** 全角半角・大小・カナを揃え、空白と記号 (伏せ字は残す) を抜く。 */
export function normalizeForMatch(text: string): string {
  let s = text.normalize("NFKC").toLowerCase();
  // カタカナ → ひらがな (ヴ・ヵ・ヶ もそのまま 0x60 ずらす)
  s = s.replace(/[ァ-ヶ]/g, (c) => String.fromCharCode(c.charCodeAt(0) - 0x60));
  // 長音・小書きを読みに寄せる (「キッショ」「キモーい」)
  s = s.replace(/[ーｰ〜~]/g, "");
  // 空白・句読点・記号を抜く (伏せ字に使う文字は残す)
  s = [...s].filter((c) => MASKS.includes(c) || /[\p{L}\p{N}]/u.test(c)).join("");
  return s;
}

function escapeRe(c: string): string {
  return c.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
}

const MASK_CLASS = `[${[...MASKS].map(escapeRe).join("")}]`;

/** 語ごとの照合。1 文字なら伏せ字を許さない (「厨」を「*」1 つで当てない)。 */
function compile(words: readonly string[]): { word: string; re: RegExp }[] {
  return [...new Set(words.map((w) => normalizeForMatch(w)).filter((w) => w.length > 0))].map((w) => {
    const chars = [...w];
    const body = chars.length < 2 ? escapeRe(w) : chars.map((c) => `(?:${escapeRe(c)}|${MASK_CLASS})`).join("");
    return { word: w, re: new RegExp(body, "u") };
  });
}

const BLOCK = compile(BLOCK_WORDS);
const REVIEW = compile(REVIEW_WORDS);
const SAFE = [...new Set(SAFE_PHRASES.map((w) => normalizeForMatch(w)).filter((w) => w.length > 0))].sort(
  (a, b) => b.length - a.length
);

/** ふつうの言い方を抜く。抜いた所は語にならない字 (「_」) にして、前後がつながって語にならないようにする。 */
function stripSafe(s: string): string {
  let out = s;
  for (const w of SAFE) out = out.split(w).join("_");
  return out;
}

/** 一致した部分が伏せ字だけでないか (「〇〇」だけで語に当てない)。 */
function firstRealMatch(rules: { word: string; re: RegExp }[], s: string): string | null {
  for (const { word, re } of rules) {
    const g = new RegExp(re.source, "gu");
    for (const m of s.matchAll(g)) {
      if ([...m[0]].some((c) => !MASKS.includes(c))) return word;
    }
  }
  return null;
}

const URL_RE = /(https?:\/\/|www\.|[a-z0-9-]+\.(com|net|jp|org|io|me|ly|be|co|app|xyz|info)\b)/i;
const MAIL_RE = /[a-z0-9._%+-]+@[a-z0-9.-]+\.[a-z]{2,}/i;
const PHONE_RE = /(?:\d[\s-]?){10,11}/;

/** 文を確かめる。block を先に、次に review。 */
export function checkWords(text: string): WordVerdict {
  const wide = text.normalize("NFKC");
  if (MAIL_RE.test(wide)) return { level: "block", word: "メールアドレス", kind: "contact" };
  if (URL_RE.test(wide)) return { level: "block", word: "URL", kind: "link" };
  if (PHONE_RE.test(wide)) return { level: "block", word: "電話番号", kind: "contact" };
  const s = stripSafe(normalizeForMatch(text));
  const blocked = firstRealMatch(BLOCK, s);
  if (blocked) return { level: "block", word: displayWord(text, blocked), kind: "word" };
  const review = firstRealMatch(REVIEW, s);
  if (review) return { level: "review", word: review };
  return { level: "ok" };
}

/**
 * 止めた語を、書いた人が打った字のまま返す (「ニワカ」と打ったら「ニワカ」)。
 * 元の文の中で揃えた形が一致する最短の部分を探す。見つからなければ揃えた形。
 */
function displayWord(original: string, normalizedWord: string): string {
  const chars = [...original];
  for (let len = 1; len <= Math.min(chars.length, normalizedWord.length * 3 + 2); len++) {
    for (let i = 0; i + len <= chars.length; i++) {
      const part = chars.slice(i, i + len).join("");
      const n = normalizeForMatch(part);
      if (n.length >= [...normalizedWord].length && new RegExp(compile([normalizedWord])[0].re.source, "u").test(n)) {
        return part;
      }
    }
  }
  return normalizedWord;
}
