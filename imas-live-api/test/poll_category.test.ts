// お題のカテゴリ (migration 0058)。作るときの検証・一覧と詳細の応答・一覧の絞り込み。

import { describe, expect, it } from "vitest";
import { bearer, callJson } from "./support/worker";
import { exec, insertUser } from "./support/d1";

const OWNER = "001094.category-owner";

const create = async (body: unknown) => {
  await exec("DELETE FROM rate_limits");
  return callJson("POST", "/polls", { headers: await bearer(OWNER), body });
};

describe("POST /polls の category", () => {
  it("種類に合うカテゴリを受けて応答に載せる。アイドル系と曲系で組が違う", async () => {
    await insertUser(OWNER);
    for (const [t, c] of [["idol", "looks"], ["unit", "neta"], ["pair", "character"], ["song", "mood"], ["performance", "live"], ["show", "favorite"], ["idol", "idol_other"], ["song", "song_other"], ["idol", "wish"]]) {
      const res = await create({ title: "t", target_type: t, category: c });
      expect(res.status, `${t}/${c}`).toBe(201);
      expect(res.body.category).toBe(c);
    }
  });

  it("種類に合わないカテゴリ・知らない値・文字列でない値は 400", async () => {
    await insertUser(OWNER);
    for (const b of [
      { title: "t", target_type: "idol", category: "mood" },
      { title: "t", target_type: "song", category: "looks" },
      { title: "t", target_type: "song", category: "nope" },
      { title: "t", target_type: "idol", category: "song_other" },
      { title: "t", target_type: "song", category: "idol_other" },
      { title: "t", target_type: "song", category: 3 },
    ]) expect((await create(b)).status, JSON.stringify(b)).toBe(400);
  });

  it("古いアプリが送るやめた値は、いまの値に読み替えて保存する", async () => {
    await insertUser(OWNER);
    for (const [t, sent, stored] of [["idol", "relation", "character"], ["pair", "together", "character"], ["song", "season", "mood"]]) {
      const res = await create({ title: "t", target_type: t, category: sent });
      expect(res.status, `${t}/${sent}`).toBe(201);
      expect(res.body.category).toBe(stored);
    }
    // 読み替えた先も種類に合わなければ 400。
    expect((await create({ title: "t", target_type: "song", category: "relation" })).status).toBe(400);
  });

  it("送らない旧アプリのお題は NULL (未分類) で受ける", async () => {
    await insertUser(OWNER);
    const res = await create({ title: "t", target_type: "song" });
    expect(res.status).toBe(201);
    expect(res.body.category).toBeNull();
  });
});

describe("一覧・詳細の category", () => {
  async function seed() {
    await exec(
      `INSERT INTO polls (id, title, target_type, created_by, ends_at, category) VALUES
        ('a', 'a', 'idol', ?, datetime('now', '+1 day'), 'looks'),
        ('b', 'b', 'idol', ?, datetime('now', '+2 day'), 'neta'),
        ('c', 'c', 'song', ?, datetime('now', '+3 day'), NULL)`,
      OWNER, OWNER, OWNER
    );
  }

  it("一覧と詳細に載り、category= で絞れる。知らない値は 400", async () => {
    await seed();
    const all = await callJson("GET", "/polls?kinds=v2");
    expect(all.body.map((p: any) => [p.id, p.category])).toEqual([["a", "looks"], ["b", "neta"], ["c", null]]);
    const looks = await callJson("GET", "/polls?kinds=v2&category=looks");
    expect(looks.body.map((p: any) => p.id)).toEqual(["a"]);
    // 絞り込みはキャッシュのキーに入る (先に全部を読んでも混ざらない)。
    expect((await callJson("GET", "/polls?kinds=v2&category=neta")).body.map((p: any) => p.id)).toEqual(["b"]);
    expect((await callJson("GET", "/polls?category=x")).status).toBe(400);
    // 古いアプリのやめた値での絞り込みは、いまの値で絞る (together → character。該当なしで空)。
    expect((await callJson("GET", "/polls?kinds=v2&category=together")).body).toEqual([]);
    expect((await callJson("GET", "/polls/b?kinds=v2")).body.poll.category).toBe("neta");
  });
});
