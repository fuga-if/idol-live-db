/**
 * ブログの書く面の文書の形 (ProseMirror のスキーマ) と、アプリとやりとりする JSON との行き来。
 *
 * 書ける形はここで絞る (大見出し・小見出し・段落・箇条書き・引用・区切り線・差し込み、文字は太字とアプリ内リンク)。
 * JSON の形は imas-core (`domain/notes.rs` の EditorDoc) が契約で、ここはその写し方だけを持つ:
 *
 *   {"blocks":[{"t":"h","text":"MC","big":true,"align":"center"},
 *              {"t":"p","runs":[{"text":"とても"},{"text":"よかった","b":true},{"text":"曲","kind":"song","id":"s1"}],"align":"right"},
 *              {"t":"ul","items":[[{"text":"項目"}]]},
 *              {"t":"q","runs":[{"text":"引用"}]},
 *              {"t":"hr"},
 *              {"t":"embed","kind":"setlist","id":"show_1","from":2,"to":2,"caption":"…","song":{"no":2,"title":"…","sub":"…"}},
 *              {"t":"embed","kind":"setlist","id":"show_1","from":3,"to":5,"caption":"…","songs":[{"no":3,…},…]}]}
 *
 * 差し込みの caption / image / hint / lines / song / songs は見せるためだけのもの。書き出す JSON には入れない。
 */
import { Schema, type Node as PMNode, type Mark } from "prosemirror-model";

export type Run = { text: string; b?: boolean; kind?: string; id?: string };
export type SongCard = { no?: number; title: string; sub: string; art?: string; am?: string; detail?: string };
/** 曲の差し込みの大きさ (見せる情報の量)。無ければふつう。 */
export type SongSize = "small" | "large";
export type EmbedBlock = {
  t: "embed";
  kind: string;
  id: string;
  from?: number;
  to?: number;
  size?: SongSize;
  /** 書き手が伏せたセトリ (本文に残り、読む側には出さない)。 */
  hidden?: boolean;
  caption?: string;
  image?: boolean;
  hint?: string;
  lines?: string[];
  song?: SongCard;
  /** 何曲目から何曲目までのセトリの曲の行 (見せるためだけ。1 曲だけなら song)。 */
  songs?: SongCard[];
};
export type Block =
  | { t: "h"; text: string; big?: boolean; align?: string }
  | { t: "p"; runs: Run[]; align?: string }
  | { t: "ul"; items: Run[][] }
  | { t: "q"; runs: Run[] }
  | { t: "hr" }
  | EmbedBlock;
export type EditorDoc = { blocks: Block[] };

const ALIGNS = ["center", "right"];
const alignAttr = (v: unknown) => (typeof v === "string" && ALIGNS.includes(v) ? v : null);

export const schema = new Schema({
  nodes: {
    doc: { content: "block+" },
    paragraph: {
      group: "block",
      content: "inline*",
      attrs: { align: { default: null } },
      parseDOM: [{ tag: "p", getAttrs: (d) => ({ align: alignAttr((d as HTMLElement).dataset.align) }) }],
      toDOM: (n) => ["p", n.attrs.align ? { "data-align": n.attrs.align } : {}, 0],
    },
    // 大見出しは h2、小見出しは h3 (記事の題が h1)。中は文字だけ (太字・リンクは置かない)。
    heading: {
      group: "block",
      content: "text*",
      marks: "",
      defining: true,
      attrs: { big: { default: false }, align: { default: null } },
      parseDOM: [
        { tag: "h2", getAttrs: (d) => ({ big: true, align: alignAttr((d as HTMLElement).dataset.align) }) },
        { tag: "h3", getAttrs: (d) => ({ big: false, align: alignAttr((d as HTMLElement).dataset.align) }) },
      ],
      toDOM: (n) => [n.attrs.big ? "h2" : "h3", n.attrs.align ? { "data-align": n.attrs.align } : {}, 0],
    },
    bullet_list: {
      group: "block",
      content: "list_item+",
      parseDOM: [{ tag: "ul" }],
      toDOM: () => ["ul", 0],
    },
    list_item: {
      content: "paragraph",
      defining: true,
      parseDOM: [{ tag: "li" }],
      toDOM: () => ["li", 0],
    },
    // 引用は 1 つの段 (中の改行は改行のまま)。
    blockquote: {
      group: "block",
      content: "inline*",
      defining: true,
      parseDOM: [{ tag: "blockquote" }],
      toDOM: () => ["blockquote", 0],
    },
    horizontal_rule: {
      group: "block",
      parseDOM: [{ tag: "hr" }],
      toDOM: () => ["hr"],
    },
    // 差し込み (曲・公演・セトリ・歌詞・画像・外のページ)。中身は表示側が描く (main.ts の EmbedView)。
    embed: {
      group: "block",
      atom: true,
      selectable: true,
      draggable: false,
      attrs: {
        kind: {},
        id: {},
        from: { default: null },
        to: { default: null },
        size: { default: null },
        hidden: { default: false },
        caption: { default: "" },
        image: { default: false },
        hint: { default: "" },
        lines: { default: null },
        song: { default: null },
        songs: { default: null },
      },
      toDOM: (n) => ["div", { class: "embed", "data-kind": n.attrs.kind, "data-id": n.attrs.id }],
    },
    text: { group: "inline" },
    hard_break: {
      group: "inline",
      inline: true,
      selectable: false,
      parseDOM: [{ tag: "br" }],
      toDOM: () => ["br"],
    },
  },
  marks: {
    // アプリ内リンク。太字とは重ねない (Markdown の書き方の決まり)。
    link: {
      attrs: { kind: {}, id: {} },
      inclusive: false,
      excludes: "_",
      parseDOM: [],
      toDOM: (m) => ["a", { "data-kind": m.attrs.kind, "data-id": m.attrs.id }, 0],
    },
    bold: {
      parseDOM: [{ tag: "b" }, { tag: "strong" }],
      toDOM: () => ["b", 0],
    },
  },
});

const { nodes, marks } = schema;

// ---------------------------------------------------------------- JSON → 文書

function inline(runs: Run[] | undefined): PMNode[] {
  const out: PMNode[] = [];
  for (const r of runs ?? []) {
    if (!r || !r.text) continue;
    const ms: Mark[] = [];
    if (r.kind && r.id) ms.push(marks.link.create({ kind: r.kind, id: r.id }));
    else if (r.b) ms.push(marks.bold.create());
    r.text.split("\n").forEach((part, i) => {
      if (i > 0) out.push(nodes.hard_break.create());
      if (part) out.push(schema.text(part, ms));
    });
  }
  return out;
}

export function embedNode(b: EmbedBlock): PMNode {
  return nodes.embed.create({
    kind: b.kind,
    id: b.id,
    from: b.from ?? null,
    to: b.to ?? null,
    size: b.size === "small" || b.size === "large" ? b.size : null,
    hidden: b.kind === "setlist" && !!b.hidden,
    caption: b.caption ?? "",
    image: !!b.image,
    hint: b.hint ?? "",
    lines: Array.isArray(b.lines) ? b.lines : null,
    song: b.song ?? null,
    songs: Array.isArray(b.songs) && b.songs.length ? b.songs : null,
  });
}

/** 曲のカードで見せる差し込み (曲・セトリの 1 曲・何曲かのセトリの曲の行)。 */
export const isSongEmbed = (n: PMNode | null | undefined): boolean =>
  !!n && n.type === nodes.embed && (!!n.attrs.song || (Array.isArray(n.attrs.songs) && n.attrs.songs.length > 0));

function blockNode(b: Block): PMNode | null {
  switch (b.t) {
    case "h":
      return nodes.heading.create({ big: !!b.big, align: alignAttr(b.align) }, b.text ? schema.text(b.text) : null);
    case "ul": {
      const items = (b.items ?? []).map((it) => nodes.list_item.create(null, nodes.paragraph.create(null, inline(it))));
      return items.length ? nodes.bullet_list.create(null, items) : null;
    }
    case "q":
      return nodes.blockquote.create(null, inline(b.runs));
    case "hr":
      return nodes.horizontal_rule.create();
    case "embed":
      return b.kind && b.id ? embedNode(b) : null;
    default:
      return nodes.paragraph.create({ align: alignAttr((b as { align?: string }).align) }, inline((b as { runs?: Run[] }).runs));
  }
}

/**
 * JSON から文書を作る。続いた曲のカードの間には書ける空の段落を置き (畳んで見せる)、
 * 最後が書ける段でなければ空の段落を足す。
 */
export function docFromJson(data: EditorDoc | string | null | undefined): PMNode {
  const d = (typeof data === "string" ? JSON.parse(data) : data) as EditorDoc | null;
  const out: PMNode[] = [];
  for (const b of d?.blocks ?? []) {
    const n = blockNode(b);
    if (!n) continue;
    if (isSongEmbed(n) && isSongEmbed(out[out.length - 1])) out.push(nodes.paragraph.create());
    out.push(n);
  }
  const last = out[out.length - 1];
  if (!last || !last.isTextblock) out.push(nodes.paragraph.create());
  return nodes.doc.create(null, out);
}

// ---------------------------------------------------------------- 文書 → JSON

function runsOf(n: PMNode): Run[] {
  const runs: Run[] = [];
  const push = (text: string, bold: boolean, kind?: string, id?: string) => {
    if (!text) return;
    const last = runs[runs.length - 1];
    if (kind) runs.push({ text, kind, id });
    else if (last && !last.kind && !!last.b === bold) last.text += text;
    else runs.push(bold ? { text, b: true } : { text });
  };
  n.forEach((c) => {
    if (c.type === nodes.hard_break) push("\n", false);
    else if (c.isText) {
      const link = c.marks.find((m) => m.type === marks.link);
      if (link) push(c.text ?? "", false, link.attrs.kind, link.attrs.id);
      else push(c.text ?? "", c.marks.some((m) => m.type === marks.bold));
    }
  });
  const last = runs[runs.length - 1];
  if (last && !last.kind) last.text = last.text.replace(/\n+$/, "");
  return runs.filter((r) => r.text);
}

const withAlign = <T extends object>(o: T, align: string | null): T => (align ? { ...o, align } : o);

export function jsonFromDoc(doc: PMNode): EditorDoc {
  const blocks: Block[] = [];
  doc.forEach((n) => {
    switch (n.type) {
      case nodes.heading:
        blocks.push(withAlign({ t: "h" as const, text: n.textContent.replace(/\s+/g, " ").trim(), ...(n.attrs.big ? { big: true } : {}) }, n.attrs.align));
        break;
      case nodes.bullet_list: {
        const items: Run[][] = [];
        n.forEach((li) => items.push(li.firstChild ? runsOf(li.firstChild) : []));
        blocks.push({ t: "ul", items });
        break;
      }
      case nodes.blockquote:
        blocks.push({ t: "q", runs: runsOf(n) });
        break;
      case nodes.horizontal_rule:
        blocks.push({ t: "hr" });
        break;
      case nodes.embed: {
        const b: EmbedBlock = { t: "embed", kind: n.attrs.kind, id: n.attrs.id };
        if (n.attrs.from != null) b.from = Number(n.attrs.from);
        if (n.attrs.to != null) b.to = Number(n.attrs.to);
        if (n.attrs.size) b.size = n.attrs.size;
        if (n.attrs.hidden) b.hidden = true;
        blocks.push(b);
        break;
      }
      default:
        blocks.push(withAlign({ t: "p" as const, runs: runsOf(n) }, n.attrs.align));
    }
  });
  return { blocks };
}
