/**
 * ブログの書く面 (ProseMirror)。iOS の WKWebView と Web の書く画面の iframe が同じものを読む。
 *
 * 呼び口 (window.editor) とメッセージは前の手書きの版と同じ形 (アプリ側は変えない):
 *   アプリ → ここ:  load(json) / setTitle / setMeta / setBlock('h1'|'h'|'p'|'ul'|'q') / setAlign(''|'center'|'right')
 *                   toggleBold / insertRule / insertEmbed(block) / insertEmbeds([block…]) / beginLink / insertLink / removeLink
 *                   placeImage(file?) → id / fillImage(id, block) / cancelImage(id)  (画像を上げている間の仮の枠)
 *                   theme({...}) / focusTitle / focusBody / blur / setReadOnly(bool) / serialize()
 *                   setPanel(bool)  (書式のパネルを開いている間。キーボードを下げ、カーソルの場所は覚えたまま)
 *                   moveBlock(-1|1) / writeBelow() / replaceEmbed(block)  (段・差し込みを上下に動かす・選んだ差し込み)
 *   ここ → アプリ:  {type:'ready'} / {type:'change', json} / {type:'title', text}
 *                   {type:'state', block, align, inLink, bold, focused, panel, embed, canMoveUp, canMoveDown}
 *                   / {type:'link', text} / {type:'meta'}
 *                   embed は選んでいる差し込み {kind, id, from, to, hidden} (無ければ null)
 *                   {type:'image', id, file (Web) | data (アプリ。data URL)}  画像が貼られた・落とされた (枠は置いてある)
 *
 * 日本語の変換中の扱い・箇条書きの抜け方・取り消しは ProseMirror に任せる (手書きの contenteditable で
 * 文字が二重になる不具合が出たため載せ替えた)。曲のカードのつながりは装飾 (Decoration) で付け、DOM に直に触らない。
 */
import { Fragment, Slice, type Node as PMNode, type ResolvedPos } from "prosemirror-model";
import { EditorState, NodeSelection, Plugin, TextSelection, type Command, type Transaction } from "prosemirror-state";
import { Decoration, DecorationSet, EditorView, type NodeView } from "prosemirror-view";
import { baseKeymap, chainCommands, setBlockType, splitBlock, toggleMark } from "prosemirror-commands";
import { keymap } from "prosemirror-keymap";
import { history, redo, redoDepth, undo, undoDepth } from "prosemirror-history";
import { InputRule, inputRules, textblockTypeInputRule, wrappingInputRule } from "prosemirror-inputrules";
import { liftListItem, sinkListItem, splitListItem, wrapInList } from "prosemirror-schema-list";
import { docFromJson, embedNode, isSongEmbed, jsonFromDoc, schema, type EmbedBlock, type SongSize } from "./schema";

const { nodes, marks } = schema;

const docEl = document.getElementById("doc") as HTMLElement;
const title = document.getElementById("title") as HTMLTextAreaElement;
const meta = document.getElementById("meta") as HTMLButtonElement;
const ctx = document.getElementById("ctx") as HTMLElement;

let reading = false;
/** 書式のパネルを開いている (キーボードは下げてあるが、書いている途中として扱う)。 */
let panel = false;
/**
 * 差し込みを押して選んでいる (キーボードは下げてある)。選んだ差し込みの上では打った字の行き場が無く
 * (WebKit が受け付けずに消える)、キーボードを出したままだと打った字が消えたように見えるため。
 */
let picking = false;
let changeTimer: number | undefined;
/** 編集面 (下で作る。作る途中で装飾が呼ばれるので let)。 */
let view!: EditorView;
/** リンクを付ける範囲 (アプリでリンク先を選んでいる間、覚えておく)。 */
let linkRange: { from: number; to: number } | null = null;

function send(msg: Record<string, unknown>): void {
  const w = window as unknown as {
    webkit?: { messageHandlers?: { editor?: { postMessage(m: unknown): void } } };
    AndroidEditor?: { postMessage(m: string): void };
  };
  if (w.webkit?.messageHandlers?.editor) w.webkit.messageHandlers.editor.postMessage(msg);
  else if (w.AndroidEditor) w.AndroidEditor.postMessage(JSON.stringify(msg));
  else if (window.parent !== window) window.parent.postMessage(msg, location.origin); // Web の書く画面の枠 (同じ origin)
}

// ---------------------------------------------------------------- 題

function growTitle(): void {
  title.style.height = "auto";
  title.style.height = title.scrollHeight + "px";
}
title.addEventListener("input", () => {
  // 題は 1 行 (改行は空白にする)。
  if (/\n/.test(title.value)) title.value = title.value.replace(/\n+/g, " ");
  growTitle();
  send({ type: "title", text: title.value });
});
title.addEventListener("keydown", (e) => {
  if (e.key === "Enter" && !e.isComposing) {
    e.preventDefault();
    focusBody(true);
  }
});
title.addEventListener("focus", () => reportState());
title.addEventListener("blur", () => setTimeout(reportState, 0));
meta.addEventListener("click", () => {
  if (!reading) send({ type: "meta" });
});

// ---------------------------------------------------------------- 差し込みの見た目

class EmbedView implements NodeView {
  dom: HTMLElement;
  constructor(node: PMNode, view: EditorView, getPos: () => number | undefined) {
    type Card = { no?: number; title: string; sub: string; art?: string; am?: string; detail?: string };
    const a = node.attrs as { kind: string; id: string; from: number | null; size: SongSize | null; hidden: boolean; caption: string; image: boolean; hint: string; lines: string[] | null; song: Card | null; songs: Card[] | null };
    const div = document.createElement("div");
    div.className = "embed";
    div.contentEditable = "false";
    div.dataset.kind = a.kind;
    div.dataset.id = a.id;
    const remove = document.createElement("button");
    remove.type = "button";
    remove.className = "remove";
    remove.textContent = "外す";
    remove.addEventListener("mousedown", (e) => e.preventDefault());
    remove.addEventListener("click", (e) => {
      e.preventDefault();
      const pos = getPos();
      if (pos !== undefined) removeEmbed(view, pos);
    });
    div.appendChild(remove);
    // セトリは外さずに伏せられる (読む側には出ない)。外すと選び直しになるので、目の記号 1 つで行き来する。
    if (a.kind === "setlist") {
      if (a.hidden) div.classList.add("hidden");
      div.insertBefore(visibilityToggle(view, getPos, a.hidden), remove);
    }
    if (!a.song && Array.isArray(a.songs) && a.songs.length) {
      // 何曲目から何曲目までのセトリ。曲の行を並べて 1 枚のカードに (外す・伏せるは 1 行目の右)。
      div.classList.add("song", "range");
      a.songs.forEach((song, i) => {
        const row = document.createElement("div");
        row.className = "row";
        const no = document.createElement("span");
        no.className = "no";
        if (typeof song.no === "number") no.textContent = "M" + song.no;
        const art = document.createElement("span");
        art.className = "art";
        if (song.art && song.art.startsWith("https://")) {
          const img = document.createElement("img");
          img.src = song.art;
          img.alt = "";
          img.loading = "lazy";
          img.referrerPolicy = "no-referrer";
          art.appendChild(img);
        }
        const main = document.createElement("div");
        main.className = "m";
        const t = document.createElement("div");
        t.className = "t";
        t.textContent = song.title;
        main.appendChild(t);
        if (song.sub) {
          const sub = document.createElement("div");
          sub.className = "s";
          sub.textContent = song.sub;
          main.appendChild(sub);
        }
        row.append(no, art, main);
        if (i === 0) {
          const vis = div.querySelector(".vis");
          if (vis) row.appendChild(vis);
          row.appendChild(remove);
        }
        if (song.am && /^\d{1,20}$/.test(song.am)) playableArt(row, art, song.am, song.title);
        div.appendChild(row);
      });
    } else if (a.song) {
      // 曲とセトリの 1 曲は曲のカード (曲順・ジャケ・曲名・歌った人・試聴)。読む側の 1 曲の行と同じ中身。
      // 曲順はセトリの 1 曲だけ (曲の差し込みには無いので、その列を詰める)。
      div.classList.add("song");
      const numbered = typeof a.song.no === "number";
      if (!numbered) div.classList.add("solo");
      // 曲の差し込みは書き手が大きさ (情報量) を選ぶ。小は曲名と歌った人だけ、大はジャケを大きく作詞・作曲まで。
      const size = a.kind === "song" ? a.size : null;
      if (size) div.classList.add(size);
      const no = document.createElement("span");
      no.className = "no";
      if (numbered) no.textContent = "M" + a.song.no;
      const art = document.createElement("span");
      art.className = "art";
      if (a.song.art && a.song.art.startsWith("https://")) {
        const img = document.createElement("img");
        img.src = a.song.art;
        img.alt = "";
        img.loading = "lazy";
        img.referrerPolicy = "no-referrer";
        art.appendChild(img);
      }
      const main = document.createElement("div");
      main.className = "m";
      const t = document.createElement("div");
      t.className = "t";
      t.textContent = a.song.title;
      main.appendChild(t);
      if (a.song.sub) {
        const sub = document.createElement("div");
        sub.className = "s";
        sub.textContent = a.song.sub;
        main.appendChild(sub);
      }
      if (size === "large" && a.song.detail) {
        const detail = document.createElement("div");
        detail.className = "d";
        detail.textContent = a.song.detail;
        main.appendChild(detail);
      }
      if (a.kind === "song") main.appendChild(sizePicker(view, getPos, size));
      if (numbered) div.prepend(no, art);
      else div.prepend(art);
      div.insertBefore(main, remove);
      if (size !== "small" && a.song.am && /^\d{1,20}$/.test(a.song.am)) playableArt(div, art, a.song.am, a.song.title);
    } else {
      if (a.image && a.kind === "web") {
        const img = document.createElement("img");
        img.src = a.id;
        img.alt = "";
        img.loading = "lazy";
        img.referrerPolicy = "no-referrer";
        div.appendChild(img);
      }
      // 歌詞の引用は、差し込んだときだけ選んだ行を見せる (アプリの中だけ。本文には入らない)。
      if (a.kind === "lyrics" && Array.isArray(a.lines)) {
        for (const text of a.lines) {
          const line = document.createElement("div");
          line.className = "lyric";
          line.textContent = text;
          div.appendChild(line);
        }
      }
      const cap = document.createElement("span");
      cap.textContent = a.caption || a.id;
      div.appendChild(cap);
      if (a.hint) {
        const hint = document.createElement("div");
        hint.className = "hint";
        hint.textContent = a.hint;
        div.appendChild(hint);
      }
    }
    this.dom = div;
  }
  stopEvent(e: Event): boolean {
    return !!(e.target as HTMLElement).closest?.(".remove, .vis, .art.playable, .player, .size");
  }
  ignoreMutation(): boolean {
    return true;
  }
}

const EYE = '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M2 12s3.6-7 10-7 10 7 10 7-3.6 7-10 7S2 12 2 12z"/><circle cx="12" cy="12" r="3"/></svg>';
const EYE_OFF =
  '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M3 3l18 18"/><path d="M10.6 5.1A10.8 10.8 0 0112 5c6.4 0 10 7 10 7a17.6 17.6 0 01-3.2 4.1M6.6 6.6C3.7 8.4 2 12 2 12s3.6 7 10 7a10.4 10.4 0 005.4-1.6"/><path d="M9.9 9.9a3 3 0 004.2 4.2"/></svg>';

/** セトリを伏せる／戻す目の記号。伏せている間は閉じた目。 */
function visibilityToggle(view: EditorView, getPos: () => number | undefined, hidden: boolean): HTMLElement {
  const btn = document.createElement("button");
  btn.type = "button";
  btn.className = "vis";
  btn.innerHTML = hidden ? EYE_OFF : EYE;
  btn.setAttribute("aria-pressed", String(hidden));
  btn.setAttribute("aria-label", hidden ? "伏せています。押すと読む人に見せる" : "読む人に見せています。押すと伏せる");
  btn.title = hidden ? "見せる" : "伏せる";
  btn.addEventListener("mousedown", (e) => e.preventDefault());
  btn.addEventListener("click", (e) => {
    e.preventDefault();
    const pos = getPos();
    const node = pos === undefined ? null : view.state.doc.nodeAt(pos);
    if (pos === undefined || !node) return;
    view.dispatch(view.state.tr.setNodeMarkup(pos, undefined, { ...node.attrs, hidden: !node.attrs.hidden }));
  });
  return btn;
}

const SIZES: { value: SongSize | null; label: string }[] = [
  { value: "small", label: "小" },
  { value: null, label: "中" },
  { value: "large", label: "大" },
];

/** 曲の差し込みの大きさを選ぶ 3 つの字 (小・中・大)。今の大きさだけ濃く。 */
function sizePicker(view: EditorView, getPos: () => number | undefined, current: SongSize | null): HTMLElement {
  const group = document.createElement("div");
  group.className = "size";
  group.setAttribute("role", "radiogroup");
  group.setAttribute("aria-label", "大きさ");
  for (const s of SIZES) {
    const btn = document.createElement("button");
    btn.type = "button";
    btn.textContent = s.label;
    btn.setAttribute("role", "radio");
    btn.setAttribute("aria-checked", String(s.value === current));
    btn.addEventListener("mousedown", (e) => e.preventDefault());
    btn.addEventListener("click", (e) => {
      e.preventDefault();
      const pos = getPos();
      const node = pos === undefined ? null : view.state.doc.nodeAt(pos);
      if (pos === undefined || !node || s.value === current) return;
      view.dispatch(view.state.tr.setNodeMarkup(pos, undefined, { ...node.attrs, size: s.value }));
    });
    group.appendChild(btn);
  }
  return group;
}

/**
 * ジャケを押すと試聴する (試聴のボタンは置かない)。カードの下に Apple Music 公式の埋め込みプレイヤーを開き、
 * もう一度押すと閉じる。右下の小さな ▶ が押せる印。
 */
function playableArt(card: HTMLElement, art: HTMLElement, am: string, title: string): void {
  art.classList.add("playable");
  art.setAttribute("role", "button");
  art.setAttribute("aria-label", `${title} を試聴`);
  art.setAttribute("aria-expanded", "false");
  const mark = document.createElement("span");
  mark.className = "mark";
  mark.setAttribute("aria-hidden", "true");
  mark.textContent = "▶";
  art.appendChild(mark);
  art.addEventListener("mousedown", (e) => e.preventDefault());
  art.addEventListener("click", (e) => {
    e.preventDefault();
    const open = card.querySelector(".player");
    if (open) {
      open.remove();
      art.setAttribute("aria-expanded", "false");
      return;
    }
    const frame = document.createElement("iframe");
    frame.className = "player";
    // 端末がダークならプレイヤーもダークに (Apple のプレイヤーは既定で白)。
    const dark = matchMedia("(prefers-color-scheme: dark)").matches;
    frame.src = `https://embed.music.apple.com/jp/song/${am}${dark ? "?theme=dark" : ""}`;
    frame.title = "Apple Music で試聴";
    frame.allow = "autoplay *; encrypted-media *; clipboard-write";
    frame.setAttribute("sandbox", "allow-forms allow-popups allow-same-origin allow-scripts allow-storage-access-by-user-activation allow-top-navigation-by-user-activation");
    card.appendChild(frame);
    art.setAttribute("aria-expanded", "true");
  });
}

const isEmptyPara = (n: PMNode | null | undefined): boolean => !!n && n.type === nodes.paragraph && n.content.size === 0;

/** 差し込みを外す。前後に空の段落が並ぶ (カードの間に置いた分) なら 1 つにまとめる。 */
function removeEmbed(view: EditorView, pos: number): void {
  const { doc } = view.state;
  const $pos = doc.resolve(pos);
  const index = $pos.index(0);
  const prev = index > 0 ? doc.child(index - 1) : null;
  const node = doc.child(index);
  const next = index + 1 < doc.childCount ? doc.child(index + 1) : null;
  let end = pos + node.nodeSize;
  if (isEmptyPara(prev) && isEmptyPara(next)) end += next!.nodeSize;
  let tr = view.state.tr.delete(pos, end);
  if (tr.doc.childCount === 0 || !tr.doc.lastChild!.isTextblock) tr = tr.insert(tr.doc.content.size, nodes.paragraph.create());
  view.dispatch(tr.scrollIntoView());
}

// ---------------------------------------------------------------- 曲のカードのつながり (装飾)

/**
 * 間に文字の無い同じ公演の曲のカードどうしをつなぐ (jt / jb)。カードの間の空の段落は畳む (seam)。
 * カーソルのある空の段落だけは開いて書けるようにする。カーソルのある見出しに here (左の余白に細い縦線)。
 */
function decorations(state: EditorState): DecorationSet {
  const focused = isActive() && !reading;
  const sel = state.selection;
  const curIndex = focused ? sel.$from.index(0) : -1;
  const kids: { node: PMNode; pos: number }[] = [];
  state.doc.forEach((node, pos) => kids.push({ node, pos }));
  // 伏せたセトリは公開前のプレビューでは無いもの (読む側と同じく、前後のカードがそのままつながる)。
  const gone = (i: number) => reading && kids[i]?.node.type === nodes.embed && !!kids[i]!.node.attrs.hidden;
  const open = (i: number) => (isEmptyPara(kids[i]?.node) && i !== curIndex) || gone(i);
  // つなぐのはセトリの曲どうしだけ (曲の差し込みは 1 枚ずつのカード)。
  const sameShow = (a?: PMNode, b?: PMNode) =>
    isSongEmbed(a) && isSongEmbed(b) && a!.attrs.kind === "setlist" && b!.attrs.kind === "setlist" && a!.attrs.id === b!.attrs.id;
  const shown = kids.map((k, i) => ({ ...k, i })).filter((k) => !open(k.i));
  const classes = new Map<number, string[]>();
  const add = (i: number, c: string) => classes.set(i, [...(classes.get(i) ?? []), c]);
  shown.forEach((k, j) => {
    if (!isSongEmbed(k.node)) return;
    if (sameShow(shown[j - 1]?.node, k.node)) add(k.i, "jt");
    if (sameShow(k.node, shown[j + 1]?.node)) add(k.i, "jb");
  });
  kids.forEach((_, i) => {
    if (!open(i) || gone(i)) return;
    add(i, "empty");
    let a = i - 1;
    let z = i + 1;
    while (a >= 0 && open(a)) a--;
    while (z < kids.length && open(z)) z++;
    if (sameShow(kids[a]?.node, kids[z]?.node)) add(i, "seam");
  });
  if (curIndex >= 0 && kids[curIndex]?.node.type === nodes.heading) add(curIndex, "here");
  const decos = [...classes].map(([i, cs]) => Decoration.node(kids[i]!.pos, kids[i]!.pos + kids[i]!.node.nodeSize, { class: cs.join(" ") }));
  // 書式のパネルを開いている間はキーボードが無く本物のカーソルも消えるので、どこに効くかを見せる。
  if (panel && !reading && !(sel instanceof NodeSelection)) {
    if (sel.empty) decos.push(Decoration.widget(sel.head, fakeCaret, { key: "fcaret", side: -1, ignoreSelection: true }));
    else decos.push(Decoration.inline(sel.from, sel.to, { class: "fsel" }));
  }
  return DecorationSet.create(state.doc, decos);
}

function fakeCaret(): HTMLElement {
  const c = document.createElement("span");
  c.className = "fcaret";
  c.setAttribute("aria-hidden", "true");
  return c;
}

// ---------------------------------------------------------------- 書式の命令

/** 書いている途中か (本文にカーソルがある・書式のパネルを開いている)。 */
function isActive(): boolean {
  return !!view && (view.hasFocus() || panel || (picking && !!selectedEmbed(view.state)));
}

/** 命令のあと本文に戻す。書式のパネルを開いている間・差し込みを選んでいる間はキーボードを上げない。 */
function refocus(): void {
  if (!panel && !picking) view.focus();
}

/** カーソルのある一番上の段 (箇条書きなら箇条書き全体)。 */
function topBlock(state: EditorState): { node: PMNode; pos: number } | null {
  const $from = state.selection.$from;
  if ($from.depth < 1) {
    const n = state.selection instanceof NodeSelection ? state.selection.node : null;
    return n ? { node: n, pos: state.selection.from } : null;
  }
  return { node: $from.node(1), pos: $from.before(1) };
}

function blockKind(state: EditorState): string {
  const b = topBlock(state)?.node;
  if (!b) return "p";
  if (b.type === nodes.heading) return b.attrs.big ? "h1" : "h";
  if (b.type === nodes.bullet_list) return "ul";
  if (b.type === nodes.blockquote) return "q";
  return "p";
}

const inList = (state: EditorState) => topBlock(state)?.node.type === nodes.bullet_list;

function run(cmd: Command): boolean {
  return cmd(view.state, view.dispatch, view);
}

/** 段の種類を替える (見出し・本文・箇条書き・引用)。同じ種類をもう一度選ぶと本文に戻す。寄せは見出しと段落の間で持ち越す。 */
function setBlock(kind: string): void {
  if (reading) return;
  if (blockKind(view.state) === kind && kind !== "p") kind = "p";
  if (inList(view.state)) {
    if (kind === "ul") return;
    // 箇条書きの項目を外に出してから替える。
    while (inList(view.state) && run(liftListItem(nodes.list_item))) {
      /* 入れ子をほどききるまで */
    }
  }
  const align = topBlock(view.state)?.node.attrs.align ?? null;
  if (kind === "h1" || kind === "h") run(setBlockType(nodes.heading, { big: kind === "h1", align }));
  else if (kind === "q") run(setBlockType(nodes.blockquote));
  else if (kind === "ul") {
    run(setBlockType(nodes.paragraph));
    run(wrapInList(nodes.bullet_list));
  } else run(setBlockType(nodes.paragraph, { align }));
  refocus();
}

/** 見出し・段落を中央・右に寄せる ('' で左寄せに戻す)。 */
function setAlign(align: string): void {
  if (reading) return;
  const b = topBlock(view.state);
  if (!b || (b.node.type !== nodes.paragraph && b.node.type !== nodes.heading)) return;
  const value = align === "center" || align === "right" ? align : null;
  view.dispatch(view.state.tr.setNodeMarkup(b.pos, undefined, { ...b.node.attrs, align: value }));
  refocus();
}

function toggleBold(): void {
  if (reading) return;
  run(toggleMark(marks.bold));
  refocus();
}

/** 今の段の後ろに置き、その下の段落から書き続ける。空の段落にいればそこを置き換える。 */
function insertBlocks(blocks: PMNode[], gaps: boolean): void {
  if (reading || !blocks.length) return;
  const state = view.state;
  const b = topBlock(state);
  let tr = state.tr;
  let at: number;
  if (b && isEmptyPara(b.node)) {
    tr = tr.delete(b.pos, b.pos + b.node.nodeSize);
    at = b.pos;
  } else if (b) at = b.pos + b.node.nodeSize;
  else at = state.doc.content.size; // カーソルが本文に無ければ末尾に足す
  const content: PMNode[] = [];
  for (const n of blocks) {
    content.push(n);
    if (gaps) content.push(nodes.paragraph.create());
  }
  tr = tr.insert(at, Fragment.from(content));
  const end = at + content.reduce((s, n) => s + n.nodeSize, 0);
  // 置いたものの下に書ける段落が無ければ足す (gaps なら最後に空の段落を置いてある)。
  const after = tr.doc.resolve(end).nodeAfter;
  if (!gaps && (!after || !after.isTextblock)) tr = tr.insert(end, nodes.paragraph.create());
  // カーソルは、gaps なら 1 つ目のカードの下の段落、ほかは置いたものの下の段落の頭。
  const caret = gaps ? at + blocks[0]!.nodeSize + 1 : end + 1;
  tr = tr.setSelection(TextSelection.near(tr.doc.resolve(Math.min(caret, tr.doc.content.size))));
  view.dispatch(tr.scrollIntoView());
  refocus();
}

function insertRule(): void {
  insertBlocks([nodes.horizontal_rule.create()], false);
}

function insertEmbed(block: EmbedBlock | string): void {
  const b = (typeof block === "string" ? JSON.parse(block) : block) as EmbedBlock;
  restoreLinkRange();
  insertBlocks([embedNode(b)], false);
}

/** 差し込みをまとめて入れる (セトリの曲を 1 曲ずつ)。間に空の段落を置き、1 つ目の下から書ける。 */
function insertEmbeds(list: EmbedBlock[] | string): void {
  const blocks = (typeof list === "string" ? JSON.parse(list) : list) as EmbedBlock[];
  restoreLinkRange();
  insertBlocks(blocks.map((b) => embedNode(b)), true);
}

// ---------------------------------------------------------------- 段・差し込みを上下に動かす

/** 動かせる相手 (`dir` の向きで、空の段落を飛ばした隣の段)。動かせなければ null。 */
function moveTarget(state: EditorState, dir: number): { index: number; target: number } | null {
  const b = topBlock(state);
  if (!b || isEmptyPara(b.node)) return null;
  const index = state.doc.resolve(b.pos).index(0);
  let target = index + dir;
  while (target >= 0 && target < state.doc.childCount && isEmptyPara(state.doc.child(target))) target += dir;
  if (target < 0 || target >= state.doc.childCount) return null;
  return { index, target };
}

/**
 * カーソルのある段 (箇条書きは全体・選んだ差し込みはその差し込み) を、空の段落を飛ばした隣の段と入れ替える。
 * 間の空の段落はその場に残す (セトリのカードの間に書ける所がそのまま残る)。カーソルは動かした段について行く。
 */
function moveBlock(dir: number): void {
  if (reading) return;
  const state = view.state;
  const m = moveTarget(state, dir < 0 ? -1 : 1);
  if (!m) return;
  const lo = Math.min(m.index, m.target);
  const hi = Math.max(m.index, m.target);
  const kids: PMNode[] = [];
  state.doc.forEach((n) => kids.push(n));
  let start = 0;
  for (let i = 0; i < lo; i++) start += kids[i]!.nodeSize;
  const between = kids.slice(lo + 1, hi);
  const end = start + kids.slice(lo, hi + 1).reduce((s, n) => s + n.nodeSize, 0);
  const moved = kids[m.index]!;
  const other = kids[m.target]!;
  const oldPos = start + kids.slice(lo, m.index).reduce((s, n) => s + n.nodeSize, 0);
  const content = m.target > m.index ? [other, ...between, moved] : [moved, ...between, other];
  const newPos = m.target > m.index ? end - moved.nodeSize : start;
  let tr = state.tr.replaceWith(start, end, Fragment.from(content));
  const sel = state.selection;
  if (sel instanceof NodeSelection) tr = tr.setSelection(NodeSelection.create(tr.doc, newPos));
  else {
    const shift = newPos - oldPos;
    const at = (p: number) => Math.max(0, Math.min(tr.doc.content.size, p + shift));
    tr = tr.setSelection(TextSelection.create(tr.doc, at(sel.anchor), at(sel.head)));
  }
  view.dispatch(tr.scrollIntoView());
  refocus();
}

/** 選んでいる差し込み (無ければ null)。 */
function selectedEmbed(state: EditorState): { node: PMNode; pos: number } | null {
  const sel = state.selection;
  return sel instanceof NodeSelection && sel.node.type === nodes.embed ? { node: sel.node, pos: sel.from } : null;
}

/** 選んでいる差し込みの下の段落で書き始める (無ければ空の段落を作る)。 */
function writeBelow(): boolean {
  const e = selectedEmbed(view.state);
  if (!e || reading) return false;
  picking = false;
  const after = e.pos + e.node.nodeSize;
  let tr = view.state.tr;
  if (!isEmptyPara(tr.doc.resolve(after).nodeAfter)) tr = tr.insert(after, nodes.paragraph.create());
  tr = tr.setSelection(TextSelection.create(tr.doc, after + 1));
  view.dispatch(tr.scrollIntoView());
  view.focus();
  return true;
}

/** 選んでいる差し込みを置き換える (セトリの範囲を替えたとき)。選んだままにする。 */
function replaceEmbed(block: EmbedBlock | string): void {
  const e = selectedEmbed(view.state);
  if (!e || reading) return;
  const b = (typeof block === "string" ? JSON.parse(block) : block) as EmbedBlock;
  let tr = view.state.tr.replaceWith(e.pos, e.pos + e.node.nodeSize, embedNode(b));
  tr = tr.setSelection(NodeSelection.create(tr.doc, e.pos));
  view.dispatch(tr.scrollIntoView());
}

/** 差し込みを選んでいる間の Enter は、差し込みを消さずにその下に書く。 */
const typeBelowEmbed: Command = (state) => !!selectedEmbed(state) && writeBelow();

// ---------------------------------------------------------------- 画像を上げている間の仮置き
//
// 貼り付け・落とし込み・「画像」で選んだ写真は、上がるまでその場所に仮の枠 (装飾。本文には入らないので
// 下書きにも残らない) を置き、書き続けられるようにする。上がったら枠の所に画像の差し込みを置く。
// 貼り付けと落とし込みはここで枠を置いてから {type:'image', id, file | data} で上げるよう頼む
// (Web の枠には File をそのまま、アプリには data URL で渡す)。上げるのはアプリ・Web の書く画面。

type Pending = { id: string; preview: string | null };
const pendingKey: Plugin<DecorationSet> = new Plugin<DecorationSet>({
  state: {
    init: () => DecorationSet.empty,
    apply(tr, set) {
      set = set.map(tr.mapping, tr.doc);
      const a = tr.getMeta(pendingKey) as { add?: { pos: number } & Pending; remove?: string } | undefined;
      if (a?.add) {
        const { id, preview, pos } = a.add;
        set = set.add(tr.doc, [Decoration.widget(pos, () => pendingDom(id, preview), { id, side: 0, ignoreSelection: true })]);
      } else if (a?.remove) {
        set = set.remove(set.find(undefined, undefined, (s) => s.id === a.remove));
      }
      return set;
    },
  },
  props: {
    decorations(state) {
      return pendingKey.getState(state);
    },
  },
});

let pendingSerial = 0;
const previews = new Map<string, string>();

function pendingDom(id: string, preview: string | null): HTMLElement {
  const box = document.createElement("div");
  box.className = "embed pending";
  box.contentEditable = "false";
  box.setAttribute("role", "status");
  const stop = document.createElement("button");
  stop.type = "button";
  stop.className = "remove";
  stop.textContent = "やめる";
  stop.addEventListener("mousedown", (e) => e.preventDefault());
  stop.addEventListener("click", () => cancelImage(id));
  box.appendChild(stop);
  if (preview) {
    const img = document.createElement("img");
    img.src = preview;
    img.alt = "";
    box.appendChild(img);
  }
  const label = document.createElement("div");
  label.className = "hint";
  label.textContent = "画像を上げています…";
  box.appendChild(label);
  return box;
}

function findPending(id: string): number | null {
  const found = pendingKey.getState(view.state)?.find(undefined, undefined, (s) => s.id === id) ?? [];
  return found.length ? found[0]!.from : null;
}

/** 仮の枠を置く場所。カーソルが空の段落ならその前 (画像の下で書き続けられる)、ほかはその段の後ろ。 */
function pendingPos(state: EditorState, near?: number): number {
  if (near != null) {
    const $p = state.doc.resolve(near);
    if ($p.depth === 0) return near;
    const n = $p.node(1);
    return isEmptyPara(n) ? $p.before(1) : $p.after(1);
  }
  const b = topBlock(state);
  if (!b) return state.doc.content.size;
  return isEmptyPara(b.node) ? b.pos : b.pos + b.node.nodeSize;
}

/** 仮の枠を置いて、その印を返す (`file` を渡すと枠の中に薄く見せる)。読むだけのときは null。 */
function placeImage(file?: Blob | null, near?: number): string | null {
  if (reading) return null;
  const id = `img${++pendingSerial}`;
  let preview: string | null = null;
  if (file) {
    try {
      preview = URL.createObjectURL(file);
      previews.set(id, preview);
    } catch {
      preview = null;
    }
  }
  const pos = pendingPos(view.state, near);
  view.dispatch(view.state.tr.setMeta(pendingKey, { add: { id, preview, pos } }).setMeta("addToHistory", false));
  return id;
}

function dropPending(id: string): void {
  const url = previews.get(id);
  if (url) URL.revokeObjectURL(url);
  previews.delete(id);
  view.dispatch(view.state.tr.setMeta(pendingKey, { remove: id }).setMeta("addToHistory", false));
}

/** 上がった画像を枠の所に置く。枠が無ければ (やめた・読み込み直した) 何もしない。 */
function fillImage(id: string, block: EmbedBlock | string): boolean {
  const pos = findPending(id);
  if (pos == null) return false;
  const b = (typeof block === "string" ? JSON.parse(block) : block) as EmbedBlock;
  const url = previews.get(id);
  if (url) URL.revokeObjectURL(url);
  previews.delete(id);
  let tr = view.state.tr.setMeta(pendingKey, { remove: id });
  // 枠の前後の段がつながったなどで段の中に入っていたら、その段の後ろに置く。
  const $p = tr.doc.resolve(pos);
  const at = $p.depth === 0 ? pos : $p.after(1);
  const node = embedNode(b);
  tr = tr.insert(at, node);
  const end = at + node.nodeSize;
  const after = tr.doc.resolve(end).nodeAfter;
  if (!after || !after.isTextblock) tr = tr.insert(end, nodes.paragraph.create());
  view.dispatch(tr);
  return true;
}

function cancelImage(id: string): void {
  if (findPending(id) == null) return;
  dropPending(id);
}

/** 貼り付け・落とし込みで来た画像のファイル。 */
function imageFiles(data: DataTransfer | null): File[] {
  if (!data) return [];
  const out: File[] = [];
  for (const f of Array.from(data.files ?? [])) if (f.type.startsWith("image/")) out.push(f);
  if (!out.length) {
    for (const it of Array.from(data.items ?? [])) {
      if (it.kind !== "file" || !it.type.startsWith("image/")) continue;
      const f = it.getAsFile();
      if (f) out.push(f);
    }
  }
  return out;
}

/** 枠を置いて、上げるよう頼む。 */
function askUpload(files: File[], near?: number): void {
  for (const file of files) {
    const id = placeImage(file, near);
    if (!id) return;
    const w = window as unknown as { webkit?: { messageHandlers?: { editor?: unknown } }; AndroidEditor?: unknown };
    if (w.webkit?.messageHandlers?.editor || w.AndroidEditor) {
      const r = new FileReader();
      r.onload = () => send({ type: "image", id, data: String(r.result ?? "") });
      r.onerror = () => cancelImage(id);
      r.readAsDataURL(file);
    } else send({ type: "image", id, file });
  }
}

// ---------------------------------------------------------------- リンク

function restoreLinkRange(): void {
  if (!linkRange) return;
  const { from, to } = linkRange;
  linkRange = null;
  const size = view.state.doc.content.size;
  if (to <= size) view.dispatch(view.state.tr.setSelection(TextSelection.create(view.state.doc, from, to)));
}

function beginLink(): void {
  const { from, to } = view.state.selection;
  linkRange = { from, to };
  send({ type: "link", text: view.state.doc.textBetween(from, to, " ").trim() });
}

function insertLink(kind: string, id: string, text: string): void {
  restoreLinkRange();
  const { from, to } = view.state.selection;
  const label = text || view.state.doc.textBetween(from, to, " ") || id;
  const mark = marks.link.create({ kind, id });
  let tr = view.state.tr.replaceWith(from, to, schema.text(label, [mark]));
  tr = tr.setSelection(TextSelection.create(tr.doc, from + label.length)).removeStoredMark(marks.link);
  view.dispatch(tr);
  view.focus();
}

/** カーソルのあるリンクの範囲。 */
function linkAround($pos: ResolvedPos): { from: number; to: number } | null {
  const parent = $pos.parent;
  const index = $pos.index();
  const at = parent.maybeChild(index) ?? parent.maybeChild(index - 1);
  const link = at?.marks.find((m) => m.type === marks.link);
  if (!link) return null;
  let start = index;
  let end = index;
  while (start > 0 && link.isInSet(parent.child(start - 1).marks)) start--;
  while (end < parent.childCount && link.isInSet(parent.child(end).marks)) end++;
  let from = $pos.start();
  for (let i = 0; i < start; i++) from += parent.child(i).nodeSize;
  let to = from;
  for (let i = start; i < end; i++) to += parent.child(i).nodeSize;
  return { from, to };
}

function removeLink(): void {
  const r = linkAround(view.state.selection.$from);
  if (!r) return;
  view.dispatch(view.state.tr.removeMark(r.from, r.to, marks.link));
  view.focus();
}

function inLink(state: EditorState): boolean {
  const $from = state.selection.$from;
  return !!$from.marks().find((m) => m.type === marks.link) || !!$from.nodeAfter?.marks.find((m) => m.type === marks.link);
}

function boldActive(state: EditorState): boolean {
  const { from, to, empty, $from } = state.selection;
  if (empty) return !!marks.bold.isInSet(state.storedMarks ?? $from.marks());
  return state.doc.rangeHasMark(from, to, marks.bold);
}

// ---------------------------------------------------------------- 状態をアプリへ

function reportState(): void {
  if (!view) return;
  const focused = isActive() ? "body" : document.activeElement === title ? "title" : "";
  const state = view.state;
  const b = topBlock(state)?.node;
  const e = focused === "body" ? selectedEmbed(state)?.node : null;
  send({
    type: "state",
    block: focused === "body" ? blockKind(state) : "p",
    align: focused === "body" ? (b?.attrs.align ?? "") || "" : "",
    inLink: focused === "body" && inLink(state),
    bold: focused === "body" && boldActive(state),
    focused,
    // 戻る・進むはキーボードを閉じていても押せる (差し込みを外した直後など)。
    canUndo: !reading && undoDepth(state) > 0,
    canRedo: !reading && redoDepth(state) > 0,
    panel,
    embed: e ? { kind: e.attrs.kind, id: e.attrs.id, from: e.attrs.from, to: e.attrs.to, hidden: !!e.attrs.hidden } : null,
    canMoveUp: focused === "body" && !reading && !!moveTarget(state, -1),
    canMoveDown: focused === "body" && !reading && !!moveTarget(state, 1),
  });
}

function changed(): void {
  clearTimeout(changeTimer);
  changeTimer = window.setTimeout(() => send({ type: "change", json: serialize() }), 300);
}

function serialize(): string {
  return JSON.stringify(jsonFromDoc(view.state.doc));
}

// ---------------------------------------------------------------- キー・入力の決まり

const ws = "[\\s\\u00a0\\u3000]";
const rules = inputRules({
  rules: [
    // 段落の頭で「# 」「## 」「- 」「> 」と打ったら、その場で見出し・箇条書き・引用にする (全角の空白も)。
    textblockTypeInputRule(new RegExp(`^##${ws}$`), nodes.heading, { big: false }),
    textblockTypeInputRule(new RegExp(`^#${ws}$`), nodes.heading, { big: true }),
    wrappingInputRule(new RegExp(`^[-・]${ws}$`), nodes.bullet_list),
    textblockTypeInputRule(new RegExp(`^[>＞]${ws}$`), nodes.blockquote),
  ] as InputRule[],
});

/** 箇条書きの中の Enter: 空の項目なら箇条書きを抜ける (後ろに項目があればそこで分ける)、ほかは項目を分ける。 */
const listEnter: Command = (state, dispatch) => {
  const $from = state.selection.$from;
  if ($from.depth < 2 || $from.node(-1).type !== nodes.list_item) return false;
  if ($from.parent.content.size === 0) return liftListItem(nodes.list_item)(state, dispatch);
  return splitListItem(nodes.list_item)(state, dispatch);
};

/** 段落を分けたら、寄せを次の段落にも持ち越す。 */
const splitKeepAlign: Command = (state, dispatch, v) => {
  const align = state.selection.$from.parent.type === nodes.paragraph ? state.selection.$from.parent.attrs.align : null;
  return splitBlock(state, dispatch && ((tr: Transaction) => {
    if (align) {
      const $pos = tr.selection.$from;
      if ($pos.parent.type === nodes.paragraph && !$pos.parent.attrs.align) tr.setNodeMarkup($pos.before(), undefined, { align });
    }
    dispatch(tr);
  }), v);
};

const hardBreak: Command = (state, dispatch) => {
  const parent = state.selection.$from.parent.type;
  if (parent !== nodes.paragraph && parent !== nodes.blockquote) return false;
  dispatch?.(state.tr.replaceSelectionWith(nodes.hard_break.create()).scrollIntoView());
  return true;
};

/** 箇条書きの項目の頭で Backspace: 箇条書きから出す。 */
const listBackspace: Command = (state, dispatch) => {
  const { $from, empty } = state.selection;
  if (!empty || $from.parentOffset > 0 || $from.depth < 2 || $from.node(-1).type !== nodes.list_item) return false;
  return liftListItem(nodes.list_item)(state, dispatch);
};

/**
 * 箇条書きのすぐ後ろの空の段落で Backspace: 段落を消して、最後の項目の文末に戻る。
 * 既定 (joinBackward) だと空の段落が最後の項目として箇条書きに戻され、点が消える (前の Backspace で
 * 箇条書きから出した) → 点が増える、を繰り返していた。
 */
const emptyAfterListBackspace: Command = (state, dispatch) => {
  const { $from, empty } = state.selection;
  if (!empty || $from.depth !== 1 || $from.parent.type !== nodes.paragraph || $from.parent.content.size > 0) return false;
  const index = $from.index(0);
  const prev = index > 0 ? state.doc.child(index - 1) : null;
  if (!prev || prev.type !== nodes.bullet_list) return false;
  if (dispatch) {
    const start = $from.before();
    const tr = state.tr.delete(start, $from.after());
    dispatch(tr.setSelection(TextSelection.near(tr.doc.resolve(start), -1)).scrollIntoView());
  }
  return true;
};

const keys = keymap({
  Enter: chainCommands(typeBelowEmbed, listEnter, splitKeepAlign),
  "Shift-Enter": hardBreak,
  Backspace: chainCommands(listBackspace, emptyAfterListBackspace),
  Tab: sinkListItem(nodes.list_item),
  "Shift-Tab": liftListItem(nodes.list_item),
  "Mod-b": toggleMark(marks.bold),
  "Mod-z": undo,
  "Shift-Mod-z": redo,
  "Mod-y": redo,
});

// ---------------------------------------------------------------- 編集面

function blankAttrs(state: EditorState): Record<string, string> {
  const d = state.doc;
  // 画像を上げている間の枠があれば、空の案内は出さない (枠と重なる)。
  const blank = d.childCount === 1 && isEmptyPara(d.firstChild) && !pendingKey.getState(state)?.find().length;
  return { class: blank ? "blank" : "", "data-placeholder": "ここから書きはじめる", spellcheck: "false", autocapitalize: "off" };
}

const ui = new Plugin({
  props: {
    decorations: (state) => decorations(state),
    attributes: (state) => blankAttrs(state),
    nodeViews: {
      embed: (node, v, getPos) => new EmbedView(node, v, getPos),
    },
    // 貼り付けは文字だけ (他のサイトの書式やリンクを持ち込まない)。空行で段落を分ける。
    handlePaste(v, e) {
      // 画像 (スクリーンショット・コピーした写真) は、その場に枠を置いて上げる。
      const files = imageFiles(e.clipboardData);
      if (files.length) {
        e.preventDefault();
        if (!reading) askUpload(files);
        return true;
      }
      const text = e.clipboardData?.getData("text/plain");
      if (text == null) return false;
      e.preventDefault();
      const paras = text.replace(/\r\n?/g, "\n").split(/\n{2,}/);
      if (paras.length === 1) {
        const lines = paras[0]!.split("\n");
        const inl: PMNode[] = [];
        lines.forEach((l, i) => {
          if (i > 0) inl.push(nodes.hard_break.create());
          if (l) inl.push(schema.text(l));
        });
        v.dispatch(v.state.tr.replaceSelection(new Slice(Fragment.from(inl), 0, 0)).scrollIntoView());
        return true;
      }
      const blocks = paras.map((p) => {
        const inl: PMNode[] = [];
        p.split("\n").forEach((l, i) => {
          if (i > 0) inl.push(nodes.hard_break.create());
          if (l) inl.push(schema.text(l));
        });
        return nodes.paragraph.create(null, inl);
      });
      v.dispatch(v.state.tr.replaceSelection(new Slice(Fragment.from(blocks), 1, 1)).scrollIntoView());
      return true;
    },
    // 外から落とし込めるのは画像のファイルだけ (落とした所に枠を置いて上げる)。ほかは受けない。
    handleDrop(v, e) {
      const files = imageFiles(e.dataTransfer);
      if (files.length && !reading) {
        e.preventDefault();
        const at = v.posAtCoords({ left: e.clientX, top: e.clientY });
        askUpload(files, at?.pos);
      }
      return true;
    },
    // 差し込みを押したら選ぶ (アプリの道具の帯が、動かす・セトリの範囲を替える・下に書くに替わる)。
    handleClickOn(v, _pos, node, nodePos, e) {
      if (reading || node.type !== nodes.embed) return false;
      if ((e.target as HTMLElement).closest?.(".remove") || (e.target as HTMLElement).closest?.("a")) return false;
      panel = false;
      picking = true;
      (document.activeElement as HTMLElement | null)?.blur();
      v.dispatch(v.state.tr.setSelection(NodeSelection.create(v.state.doc, nodePos)));
      return true;
    },
    // 差し込みを選んでいる間に打った文字は (パソコンのキーボード)、その下の段落に書く (差し込みを置き換えない)。
    handleTextInput(v, _from, _to, text) {
      if (!selectedEmbed(v.state)) return false;
      writeBelow();
      v.dispatch(v.state.tr.insertText(text));
      return true;
    },
    handleDOMEvents: {
      focus: () => {
        // 本文を押してキーボードが戻ったら、書式のパネル・差し込みの道具は閉じる。
        panel = false;
        picking = false;
        view.dispatch(view.state.tr.setMeta("focus", true));
        return false;
      },

      blur: () => {
        setTimeout(() => {
          if (!view.isDestroyed) view.dispatch(view.state.tr.setMeta("focus", false));
          reportState();
        }, 0);
        return false;
      },
    },
  },
});

function makeState(doc: PMNode): EditorState {
  return EditorState.create({ doc, plugins: [rules, keys, keymap(baseKeymap), history(), ui, pendingKey] });
}

view = new EditorView(
  { mount: docEl },
  {
    state: makeState(docFromJson({ blocks: [] })),
    editable: () => !reading,
    dispatchTransaction(tr) {
      const next = view.state.apply(tr);
      view.updateState(next);
      if (tr.docChanged) changed();
      reportState();
    },
  }
);

function load(json: unknown): void {
  view.updateState(makeState(docFromJson(json as string)));
  reportState();
}

function focusBody(atStart: boolean): void {
  view.focus();
  const sel = atStart ? TextSelection.atStart(view.state.doc) : TextSelection.atEnd(view.state.doc);
  view.dispatch(view.state.tr.setSelection(sel).scrollIntoView());
}

function theme(t: Record<string, string>): void {
  const root = document.documentElement.style;
  for (const [k, v] of Object.entries(t || {})) root.setProperty("--" + k, v);
}

// ---------------------------------------------------------------- 右クリックの書式メニュー (パソコン)

function applyFormat(f: string): void {
  if (f === "bold") toggleBold();
  else if (f.startsWith("a:")) setAlign(f.slice(2));
  else setBlock(f);
}

docEl.addEventListener("contextmenu", (e) => {
  if (reading || (e.target as HTMLElement).closest?.(".embed")) return;
  e.preventDefault();
  if (view.state.selection.empty) {
    const at = view.posAtCoords({ left: e.clientX, top: e.clientY });
    if (at) view.dispatch(view.state.tr.setSelection(TextSelection.near(view.state.doc.resolve(at.pos))));
  }
  view.focus();
  const state = view.state;
  const kind = blockKind(state);
  const b = topBlock(state)?.node;
  const align = (b?.attrs.align as string | null) ?? "";
  const canAlign = !!b && (b.type === nodes.paragraph || b.type === nodes.heading);
  for (const x of Array.from(ctx.querySelectorAll<HTMLButtonElement>("[data-f]"))) {
    const f = x.dataset.f!;
    const on = f === "bold" ? boldActive(state) : f.startsWith("a:") ? f.slice(2) === align : f === kind;
    x.setAttribute("aria-checked", String(on));
    x.disabled = f.startsWith("a:") && !canAlign;
  }
  ctx.classList.add("open");
  const w = ctx.offsetWidth;
  const h = ctx.offsetHeight;
  ctx.style.left = Math.max(8, Math.min(e.clientX, innerWidth - w - 8)) + "px";
  ctx.style.top = Math.max(8, Math.min(e.clientY, innerHeight - h - 8)) + "px";
});
ctx.addEventListener("mousedown", (e) => e.preventDefault());
ctx.addEventListener("click", (e) => {
  const x = (e.target as HTMLElement).closest<HTMLButtonElement>("[data-f]");
  if (!x || x.disabled) return;
  applyFormat(x.dataset.f!);
  ctx.classList.remove("open");
});
document.addEventListener("mousedown", (e) => {
  if (!ctx.contains(e.target as Node)) ctx.classList.remove("open");
});
document.addEventListener("keydown", (e) => {
  if (e.key === "Escape") ctx.classList.remove("open");
});
window.addEventListener("scroll", () => ctx.classList.remove("open"), { passive: true });

// ---------------------------------------------------------------- 呼び口

(window as unknown as { editor: unknown }).editor = {
  load,
  setTitle: (t: string) => {
    title.value = t || "";
    growTitle();
  },
  setMeta: (t: string) => {
    meta.textContent = t || "";
  },
  setBlock,
  setAlign,
  toggleBold,
  insertRule,
  insertEmbed,
  insertEmbeds,
  // 画像を上げている間の仮の枠 (「画像」で選んだ写真。貼り付け・落とし込みはここで置く)。
  placeImage: (file?: Blob | null) => placeImage(file),
  fillImage,
  cancelImage,
  beginLink,
  insertLink,
  removeLink,
  theme,
  focusTitle: () => {
    title.focus();
    title.setSelectionRange(title.value.length, title.value.length);
  },
  focusBody: () => focusBody(false),
  blur: () => {
    const was = panel || picking;
    panel = picking = false;
    (document.activeElement as HTMLElement | null)?.blur();
    if (was) view.dispatch(view.state.tr.setMeta("panel", false));
  },
  // 戻る・進む (アプリ・Web の書く画面のボタンから)。キーボードは出さない。
  undo: () => {
    if (!reading) undo(view.state, view.dispatch);
  },
  redo: () => {
    if (!reading) redo(view.state, view.dispatch);
  },
  setReadOnly: (on: boolean) => {
    reading = !!on;
    if (reading) panel = picking = false;
    if (reading) (document.activeElement as HTMLElement | null)?.blur();
    document.body.classList.toggle("reading", reading);
    title.readOnly = reading;
    view.setProps({ editable: () => !reading });
    view.dispatch(view.state.tr.setMeta("reading", reading));
    if (reading) window.scrollTo(0, 0);
  },
  serialize,
  setPanel: (on: boolean) => {
    if (reading) return;
    panel = !!on;
    picking = false;
    if (panel) (document.activeElement as HTMLElement | null)?.blur();
    else view.focus();
    view.dispatch(view.state.tr.setMeta("panel", panel));
  },
  moveBlock,
  writeBelow,
  replaceEmbed,
};

growTitle();
send({ type: "ready" });
