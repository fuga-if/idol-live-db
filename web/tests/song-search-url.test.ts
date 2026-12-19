import { describe, expect, it } from "vitest";
import { readSongSearchUrl, sheetPatch, writeSongSearchUrl } from "../src/lib/listfilter/song-url";
import { hasIslandQuery } from "../src/lib/listfilter/start";

// 楽曲の検索の状態と URL の往復。条件の解釈はコア (wasm) なので、ここは文字列を運ぶだけを確かめる。
const legacyBase = {
  brandIds: [],
  title: null,
  idolIds: [],
  songwriter: null,
  cdSeries: null,
  songType: null,
  kamisabiOnly: false,
  sort: "kana",
  ascending: null,
};

describe("楽曲の検索の URL", () => {
  it("新しい鍵 (文・外した札・シートの差分・並び) を往復できる", () => {
    const qs = writeSongSearchUrl({
      text: "千早が武道館で歌った曲",
      dismissed: ["text:venue:venue_日本武道館", "a,b"],
      patch: { songTypes: ["solo"] },
      sort: "performance",
      ascending: false,
    });
    const back = readSongSearchUrl(`?${qs}`, legacyBase, new Set());
    expect(back.text).toBe("千早が武道館で歌った曲");
    expect(back.dismissed).toEqual(["text:venue:venue_日本武道館", "a,b"]);
    expect(back.patch).toEqual({ songTypes: ["solo"] });
    expect(back.sort).toBe("performance");
    expect(back.ascending).toBe(false);
    expect(back.legacy).toBeNull();
  });

  it("空の状態は空のクエリ", () => {
    expect(writeSongSearchUrl({ text: "  ", dismissed: [], patch: {}, sort: null, ascending: null })).toBe("");
  });

  it("旧い鍵 (title / idolIds / cdSeries …) を読む。title は検索欄の文に入れる", () => {
    const u = readSongSearchUrl("?title=未来&idolIds=a,b&songType=solo&kamisabiOnly=true", legacyBase, new Set());
    expect(u.text).toBe("未来");
    expect(u.legacy).toEqual({ idolIds: ["a", "b"], songType: "solo", kamisabiOnly: true });
  });

  it("ページが決めている軸は旧い鍵でも読まない。壊れた f は無視する", () => {
    const u = readSongSearchUrl("?brandIds=ml&f=%7Bbroken", legacyBase, new Set(["brandIds"]));
    expect(u.legacy).toBeNull();
    expect(u.patch).toEqual({});
  });

  it("シートの差分は土台と違う鍵だけ (並びは別に持つ)", () => {
    const base = { words: [], songTypes: [], hidden: { kamisabiOnly: false }, sort: { key: "kana", ascending: null } };
    const sheet = { ...base, songTypes: ["unit"], hidden: { kamisabiOnly: true }, sort: { key: "", ascending: null } };
    expect(sheetPatch(sheet, base)).toEqual({ songTypes: ["unit"], hidden: { kamisabiOnly: true } });
  });

  it("新しい鍵があれば島を起動する", () => {
    expect(hasIslandQuery("?q=千早", legacyBase, [], ["q", "x", "f"])).toBe(true);
    expect(hasIslandQuery("?f=%7B%7D", legacyBase, [], ["q", "x", "f"])).toBe(true);
    expect(hasIslandQuery("?q=千早", legacyBase, [])).toBe(false);
  });
});
