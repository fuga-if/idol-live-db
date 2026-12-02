/**
 * ノートの歌詞の引用 (歌詞ウィジェット) を埋める。
 *
 * ノートの HTML には歌詞の文字を入れていない (API の note_render.ts の lyricsWidget)。ここで 1 曲ずつ
 * 許諾済みの歌詞 API (`GET /songs/:id/lyrics`。1 回 1 曲・共有キャッシュなし・読まれた回数を数える) から取り、
 * from〜to 行目 (歌詞の行だけを数える) を描く。歌詞の置き方 (振り仮名・被せ) は core の
 * lyric_display (wasm) が決める。曲ページの歌詞と同じく、コピー・切り取り・ドラッグは止める。
 *
 * 取り先の origin は Rust が出した `meta.lyricsSearchUrl` から取る (ノートの枠の data-lyrics-api)。
 * 無ければ (Web で歌詞を出さない設定) 曲ページへの案内だけにする。
 */
import { lyricLinesDisplay, type LyricRun } from "./lyrics/display";

type Line = { kind?: string; text?: string };

export function wireNoteLyrics(): void {
  const api = document.querySelector<HTMLElement>("[data-lyrics-api]")?.dataset.lyricsApi ?? "";
  for (const box of document.querySelectorAll<HTMLElement>("[data-note-lyrics]")) {
    const songId = box.dataset.noteLyrics ?? "";
    const from = Number(box.dataset.from);
    const to = Number(box.dataset.to);
    const target = box.querySelector<HTMLElement>("[data-note-lyrics-lines]");
    if (!target || !songId || !(from >= 1 && to >= from)) continue;
    for (const type of ["copy", "cut", "dragstart"]) target.addEventListener(type, (e) => e.preventDefault());
    if (!api) {
      say(target, "歌詞は曲のページで読めます");
      continue;
    }
    fetch(`${api}/songs/${encodeURIComponent(songId)}/lyrics`)
      .then((r) => (r.ok ? (r.json() as Promise<{ lines?: Line[] }>) : null))
      .then(async (data) => {
        const lines = (data?.lines ?? []).filter((l) => l.kind === "lyric").slice(from - 1, to);
        if (!lines.length) return say(target, "この歌詞は今は読めません");
        let shown: LyricRun[][];
        try {
          shown = (await lyricLinesDisplay(lines, [])).map((d) => d.runs);
        } catch {
          shown = lines.map((l) => [{ start: 0, end: 0, text: l.text ?? "", ruby: null, aside: false, singers: [] }]);
        }
        target.replaceChildren(...shown.map(lineNode));
      })
      .catch(() => say(target, "歌詞を読み込めませんでした"));
  }
}

function say(target: HTMLElement, text: string) {
  const p = document.createElement("p");
  p.className = "note-lyrics__wait";
  p.textContent = text;
  target.replaceChildren(p);
}

function lineNode(runs: LyricRun[]): HTMLElement {
  const p = document.createElement("p");
  p.className = "note-lyrics__line";
  for (const run of runs) {
    let node: Node = document.createTextNode(run.text);
    if (run.ruby) {
      const ruby = document.createElement("ruby");
      const rt = document.createElement("rt");
      rt.textContent = run.ruby;
      ruby.append(node, rt);
      node = ruby;
    }
    if (run.aside) {
      const span = document.createElement("span");
      span.className = "note-lyrics__aside";
      span.append(node);
      node = span;
    }
    p.append(node);
  }
  return p;
}
