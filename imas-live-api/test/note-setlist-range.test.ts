// ブログのセトリの差し込みで、DJ・BGM などの音源再生の行 (番号なし) がどの範囲に入るか。
import { describe, expect, it } from "vitest";
import { setlistRange, sungCount, type CardSetlistRow } from "../src/note_render";

const row = (no: number | null, title: string): CardSetlistRow => ({ no, section: null, songId: title, title, color: null, path: `/songs/${title}/` });
// DJ 2 曲 → M1 → M2 → DJ → M3 → DJ (最後)
const rows = [row(null, "dj1"), row(null, "dj2"), row(1, "a"), row(2, "b"), row(null, "dj3"), row(3, "c"), row(null, "dj4")];
const titles = (r: CardSetlistRow[]) => r.map((x) => x.title);

describe("setlistRange", () => {
  it("全体は音源の行も全部", () => {
    expect(titles(setlistRange(rows, null, null))).toEqual(titles(rows));
    expect(sungCount({ setlist: rows })).toBe(3);
  });

  it("範囲は手前の音源の行を含み、最後の曲を含めば後ろの音源の行も", () => {
    expect(titles(setlistRange(rows, 1, 2))).toEqual(["dj1", "dj2", "a", "b"]);
    expect(titles(setlistRange(rows, 2, 3))).toEqual(["b", "dj3", "c", "dj4"]);
  });

  it("1 曲だけは、前の曲から続いているときだけ手前の音源の行を付ける", () => {
    expect(titles(setlistRange(rows, 3, 3))).toEqual(["c", "dj4"]);
    expect(titles(setlistRange(rows, 3, 3, true))).toEqual(["dj3", "c", "dj4"]);
    expect(titles(setlistRange(rows, 1, 1))).toEqual(["dj1", "dj2", "a"]);
    expect(titles(setlistRange(rows, 2, 2))).toEqual(["b"]);
  });

  it("無い番号は歌った行だけで切る", () => {
    expect(titles(setlistRange(rows, 9, 9))).toEqual([]);
  });
});
