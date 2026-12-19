import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
import { docFromJson, jsonFromDoc, type EditorDoc } from "../note-editor/src/schema";

describe("ブログの書く面 (note-editor)", () => {
  it("同梱の note_editor.html は web/note-editor のソースから作ったものと同じ", async () => {
    const { renderNoteEditor } = await import("../scripts/build-note-editor.mjs");
    const built: string = await renderNoteEditor();
    const shipped = readFileSync(path.resolve(__dirname, "../../ImasLiveDB/Resources/ArticleEditor/note_editor.html"), "utf8");
    expect(shipped === built, "cd web && npm run note-editor で作り直してください").toBe(true);
  }, 30_000);

  it("JSON → 文書 → JSON で形が変わらない (見せるだけの値は書き出さない)", () => {
    const card = (n: number) => ({ t: "embed" as const, kind: "setlist", id: "sh1", from: n, to: n, caption: "セトリ", song: { no: n, title: `曲${n}`, sub: "人" } });
    const input: EditorDoc = {
      blocks: [
        { t: "h", text: "LOVE", big: true, align: "center" },
        { t: "p", runs: [{ text: "とても" }, { text: "よかった", b: true }, { text: "曲", kind: "song", id: "s1" }, { text: "\n2行目" }], align: "right" },
        card(2),
        card(3),
        { t: "ul", items: [[{ text: "a" }], [{ text: "b", b: true }]] },
        { t: "q", runs: [{ text: "引用\n2" }] },
        { t: "hr" },
        { t: "h", text: "MC" },
      ],
    };
    const out = jsonFromDoc(docFromJson(input)).blocks;
    // 続いた曲のカードの間には書ける空の段落が入る (保存する Markdown ではコアが落とす)。
    expect(out.map((b) => b.t)).toEqual(["h", "p", "embed", "p", "embed", "ul", "q", "hr", "h"]);
    expect(out[0]).toEqual({ t: "h", text: "LOVE", big: true, align: "center" });
    expect(out[1]).toEqual(input.blocks[1]);
    expect(out[2]).toEqual({ t: "embed", kind: "setlist", id: "sh1", from: 2, to: 2 });
    expect(out[3]).toEqual({ t: "p", runs: [] });
    expect(out[5]).toEqual(input.blocks[4]);
    expect(out[6]).toEqual(input.blocks[5]);
    // 知らない寄せは捨て、空の文書は空の段落 1 つ。
    expect(jsonFromDoc(docFromJson({ blocks: [{ t: "p", runs: [{ text: "x" }], align: "left" }] })).blocks).toEqual([{ t: "p", runs: [{ text: "x" }] }]);
    expect(jsonFromDoc(docFromJson({ blocks: [] })).blocks).toEqual([{ t: "p", runs: [] }]);
  });

  it("何曲目から何曲目までのセトリは曲の行を持って見せ、書き出しは範囲だけ", () => {
    const rows = [3, 4, 5].map((n) => ({ no: n, title: `曲${n}`, sub: "人" }));
    const doc = docFromJson({ blocks: [{ t: "embed", kind: "setlist", id: "sh1", from: 3, to: 5, caption: "セトリ", songs: rows }, { t: "embed", kind: "setlist", id: "sh1", from: 6, to: 6, song: { no: 6, title: "曲6", sub: "" } }] });
    expect(doc.child(0).attrs.songs).toEqual(rows);
    // 曲の行のカードも曲のカードと同じく、続けば間に書ける空の段落が入る。
    expect(jsonFromDoc(doc).blocks).toEqual([
      { t: "embed", kind: "setlist", id: "sh1", from: 3, to: 5 },
      { t: "p", runs: [] },
      { t: "embed", kind: "setlist", id: "sh1", from: 6, to: 6 },
      { t: "p", runs: [] },
    ]);
  });
});
