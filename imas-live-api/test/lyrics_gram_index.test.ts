// 歌詞検索の転置インデックスの増分更新 (lyrics_index.ts) の単体テスト。ローカル D1 で通す。
//
// 索引がずれると「出るはずの曲が検索に出ない」(routes/lyrics.ts は索引で候補を絞ってから
// 本文で確かめるので、誤ヒットではなく取りこぼし側に倒れる)。PUT /admin/lyrics を通した確認は
// lyrics_search.test.ts / lyrics_admin.test.ts にあるので、ここでは posting を複数行 (part) に
// 分けた後の追加・削除の境界を直接固定する。歌詞には実在の歌詞を使わない。

import { env } from "cloudflare:test";
import { describe, expect, it } from "vitest";
import type { Env } from "../src/env";
import { extractGrams, updateGramIndex } from "../src/lyrics_index";
import { exec, rows } from "./support/d1";

/** tools/lyrics/build_gram_index.py / lyrics_index.ts の MAX_POSTING_BYTES と同じ値。 */
const MAX_POSTING_BYTES = 20_000;

const testEnv = env as unknown as Env;

async function index(): Promise<Array<{ gram: string; part: number; song_ids: string }>> {
  return rows("SELECT gram, part, song_ids FROM lyrics_gram_index ORDER BY gram, part");
}

async function seed(gram: string, part: number, songIds: string[]): Promise<void> {
  await exec("INSERT INTO lyrics_gram_index (gram, part, song_ids) VALUES (?, ?, ?)", gram, part, songIds.join("\n"));
}

/** その曲が載っている gram (重複なし・並べ替え済み)。 */
async function gramsOf(songId: string): Promise<string[]> {
  const all = await index();
  return [...new Set(all.filter((r) => r.song_ids.split("\n").includes(songId)).map((r) => r.gram))].sort();
}

describe("extractGrams", () => {
  it("1 文字と、隣り合う 2 文字を取る", () => {
    expect([...extractGrams("アイウ")].sort()).toEqual(["ア", "アイ", "イ", "イウ", "ウ"].sort());
  });

  it("行をまたぐ 2 文字は作らない", () => {
    const grams = extractGrams("アイ\nウエ");
    expect(grams.has("イ\n")).toBe(false);
    expect(grams.has("\nウ")).toBe(false);
    expect(grams.has("イウ")).toBe(false);
    expect([...grams].sort()).toEqual(["ア", "アイ", "イ", "ウ", "ウエ", "エ"].sort());
  });

  it("サロゲートペア (絵文字など) を 1 文字として数える (片割れの gram を作らない)", () => {
    const grams = extractGrams("🎤ア");
    expect([...grams].sort()).toEqual(["🎤", "🎤ア", "ア"].sort());
  });

  it("同じ gram は 1 回だけ。空文字・空行だけなら空", () => {
    expect([...extractGrams("アアア")].sort()).toEqual(["ア", "アア"]);
    expect(extractGrams("").size).toBe(0);
    expect(extractGrams("\n\n").size).toBe(0);
  });

  it("1 文字だけの行は 1-gram だけ", () => {
    expect([...extractGrams("ア\nイ")].sort()).toEqual(["ア", "イ"]);
  });
});

describe("updateGramIndex", () => {
  it("本文が同じなら D1 に 1 文も投げない", async () => {
    const untouchable = {
      DB: new Proxy({}, { get: () => { throw new Error("DB must not be used"); } }),
    } as unknown as Env;
    await updateGramIndex(untouchable, "s1", "アイ", "アイ");
  });

  it("gram の集合が変わらない書き換えでも D1 に 1 文も投げない (行の入れ替えだけ等)", async () => {
    const untouchable = {
      DB: new Proxy({}, { get: () => { throw new Error("DB must not be used"); } }),
    } as unknown as Env;
    // 「アイ」と「アイア」は gram の集合が違う (イア) ので使わない。行の重複は集合を変えない。
    await updateGramIndex(untouchable, "s1", "アイ", "アイ\nアイ");
  });

  it("新しい曲は、無い gram を part 0 で作る", async () => {
    await updateGramIndex(testEnv, "s1", "", "アイ");
    expect(await index()).toEqual([
      { gram: "ア", part: 0, song_ids: "s1" },
      { gram: "アイ", part: 0, song_ids: "s1" },
      { gram: "イ", part: 0, song_ids: "s1" },
    ]);
  });

  it("既にある gram には末尾に足す (他の曲を消さない)", async () => {
    await seed("ア", 0, ["s0", "s2"]);
    await updateGramIndex(testEnv, "s1", "", "ア");
    expect(await index()).toEqual([{ gram: "ア", part: 0, song_ids: "s0\ns2\ns1" }]);
  });

  it("どこかの part に既に居れば二重に足さない", async () => {
    await seed("ア", 0, ["s1", "s0"]);
    await seed("ア", 1, ["s2"]);
    await updateGramIndex(testEnv, "s1", "", "ア");
    expect(await index()).toEqual([
      { gram: "ア", part: 0, song_ids: "s1\ns0" },
      { gram: "ア", part: 1, song_ids: "s2" },
    ]);
  });

  it("末尾の part は上限ちょうどまで詰める", async () => {
    // 既存 19,997 バイト + 改行 1 + "s1" 2 = 20,000 バイト (上限ちょうど) は同じ part に入る。
    const filler = "x".repeat(MAX_POSTING_BYTES - 3);
    await seed("ア", 0, [filler]);
    await updateGramIndex(testEnv, "s1", "", "ア");
    const list = await index();
    expect(list).toHaveLength(1);
    expect(list[0].part).toBe(0);
    expect(list[0].song_ids).toBe(`${filler}\ns1`);
  });

  it("上限を 1 バイトでも超えるなら新しい part を作る (先頭の part は書き換えない)", async () => {
    const filler = "x".repeat(MAX_POSTING_BYTES - 2);
    await seed("ア", 0, [filler]);
    await updateGramIndex(testEnv, "s1", "", "ア");
    expect(await index()).toEqual([
      { gram: "ア", part: 0, song_ids: filler },
      { gram: "ア", part: 1, song_ids: "s1" },
    ]);
  });

  it("上限はバイトで数える (全角の song_id でも超えない)", async () => {
    // "あ" は UTF-8 で 3 バイト。6,666 字 = 19,998 バイトに改行 1 と "曲1" (4 バイト) で 20,003 バイト。
    // 文字数 (6,669) なら上限の内側だが、バイトでは超える。
    const filler = "あ".repeat(6666);
    await seed("ア", 0, [filler]);
    await updateGramIndex(testEnv, "曲1", "", "ア");
    const list = await index();
    expect(list.map((r) => [r.part, r.song_ids])).toEqual([
      [0, filler],
      [1, "曲1"],
    ]);
  });

  it("新しい part は末尾の part の次の番号 (途中が欠けていても重ならない)", async () => {
    await seed("ア", 0, ["s0"]);
    await seed("ア", 3, ["x".repeat(MAX_POSTING_BYTES)]);
    await updateGramIndex(testEnv, "s1", "", "ア");
    expect((await index()).map((r) => r.part)).toEqual([0, 3, 4]);
    expect(await gramsOf("s1")).toEqual(["ア"]);
  });

  it("消えた gram からは曲を外し、残りの曲の並びは保つ", async () => {
    await seed("ア", 0, ["s0", "s1", "s2"]);
    await updateGramIndex(testEnv, "s1", "ア", "イ");
    const list = await index();
    expect(list.find((r) => r.gram === "ア")).toEqual({ gram: "ア", part: 0, song_ids: "s0\ns2" });
    expect(list.find((r) => r.gram === "イ")).toEqual({ gram: "イ", part: 0, song_ids: "s1" });
  });

  it("その曲しか居ない part は行ごと消す (空文字の行を残さない)", async () => {
    await seed("ア", 0, ["s0"]);
    await seed("ア", 1, ["s1"]);
    await updateGramIndex(testEnv, "s1", "ア", "");
    expect(await index()).toEqual([{ gram: "ア", part: 0, song_ids: "s0" }]);
    expect((await index()).some((r) => r.song_ids === "")).toBe(false);
  });

  it("2 つ目以降の part に居る曲も外す", async () => {
    await seed("ア", 0, ["s0"]);
    await seed("ア", 1, ["s2", "s1", "s3"]);
    await updateGramIndex(testEnv, "s1", "ア", "");
    expect(await index()).toEqual([
      { gram: "ア", part: 0, song_ids: "s0" },
      { gram: "ア", part: 1, song_ids: "s2\ns3" },
    ]);
  });

  it("song_id の部分一致では外さない (s1 を外しても s10 は残る)", async () => {
    await seed("ア", 0, ["s10", "s1", "s11"]);
    await updateGramIndex(testEnv, "s1", "ア", "");
    expect(await index()).toEqual([{ gram: "ア", part: 0, song_ids: "s10\ns11" }]);
  });

  it("差し替えは残る gram に触らず、増えた gram に足して消えた gram から外す", async () => {
    await updateGramIndex(testEnv, "s1", "", "アイ");
    await updateGramIndex(testEnv, "s2", "", "アイ");
    await updateGramIndex(testEnv, "s1", "アイ", "アウ");
    expect(await gramsOf("s1")).toEqual(["ア", "アウ", "ウ"].sort());
    expect(await gramsOf("s2")).toEqual(["ア", "アイ", "イ"].sort());
    // 残った「ア」は s1 が 2 回入らない
    expect((await index()).find((r) => r.gram === "ア")?.song_ids).toBe("s1\ns2");
  });

  it("触る gram が多くても (バインド変数・batch の分割をまたいでも) 全部反映する", async () => {
    // 1 行 150 文字のかな以外の文字 → 1-gram 150 + 2-gram 149 = 299 gram (読み 90 件ずつ、書き 100 文ずつを複数回)。
    const body = Array.from({ length: 150 }, (_, i) => String.fromCodePoint(0x4e00 + i)).join("");
    const expected = [...extractGrams(body)].sort();
    expect(expected).toHaveLength(299);

    await updateGramIndex(testEnv, "s1", "", body);
    expect(await gramsOf("s1")).toEqual(expected);
    expect(await index()).toHaveLength(299);

    await updateGramIndex(testEnv, "s1", body, "");
    expect(await index()).toEqual([]);
  });
});
