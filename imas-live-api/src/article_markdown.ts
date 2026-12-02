// article_markdown.ts — 記事の本文 (絞った Markdown) を確かめる。規則は Rust の imas-article にだけあり、
// ここは wasm (wasm/imas-article-wasm) を呼ぶだけ。読み方を TS に書かないこと
// (アプリの表示と書き込みの確かめで読み方が割れる)。

import wasmModule from "./generated/imas_article.wasm";

type Exports = {
  memory: WebAssembly.Memory;
  alloc(len: number): number;
  dealloc(ptr: number, len: number): void;
  check(ptr: number, len: number): bigint;
  check_note(ptr: number, len: number): bigint;
  render_note(ptr: number, len: number): bigint;
};

let instance: Exports | null = null;
function wasm(): Exports {
  instance ??= new WebAssembly.Instance(wasmModule, {}).exports as unknown as Exports;
  return instance;
}

export type ArticleCheck =
  | { ok: true; markdown: string; preview: string | null; charCount: number; links: { kind: string; id: string }[] }
  | { ok: false; error: string; line: number };

/** 本文を確かめ、保存する決まった形 (markdown)・頭の文・文字数を返す。断るなら理由と行。 */
export function checkArticleMarkdown(src: string): ArticleCheck {
  return call("check", src) as ArticleCheck;
}

export type NoteCheck =
  | { ok: true; markdown: string; preview: string | null; charCount: number; embeds: { kind: string; id: string }[] }
  | { ok: false; error: string; line: number };

/** ノート (Syntax::NOTE) の本文を確かめる。差し込んだもの (種類と id) も返す。 */
export function checkNoteMarkdown(src: string): NoteCheck {
  return call("check_note", src) as NoteCheck;
}

export type NoteRender = { html: string; refs: { kind: string; id: string }[] };

/**
 * 保存済みのノートの本文を HTML にする。曲名や URL は入っていない: アプリ内リンクは
 * `href="/__ref/<種類>/<id>"`、差し込みは `<div data-note-embed=…>` の置き場で返る
 * (埋めるのは note_pages.ts。札は refs の分だけ引けばよい)。
 */
export function renderNoteMarkdown(src: string): NoteRender {
  return call("render_note", src) as NoteRender;
}

function call(fn: "check" | "check_note" | "render_note", src: string): unknown {
  const w = wasm();
  const input = new TextEncoder().encode(src);
  const ptr = w.alloc(input.length);
  new Uint8Array(w.memory.buffer, ptr, input.length).set(input);
  const packed = w[fn](ptr, input.length);
  w.dealloc(ptr, input.length);
  const outPtr = Number(packed >> 32n);
  const outLen = Number(packed & 0xffffffffn);
  const json = new TextDecoder().decode(new Uint8Array(w.memory.buffer, outPtr, outLen));
  w.dealloc(outPtr, outLen);
  return JSON.parse(json);
}
