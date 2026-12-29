// 回収率と未回収の一覧のシェアのリンク (routes/collection_shares.ts)。
import { beforeEach, describe, expect, it } from "vitest";
import { createExecutionContext, env } from "cloudflare:test";
import { bearer, callJson } from "./support/worker";
import { insertUser, row } from "./support/d1";
import { webRead } from "../src/index";
import { MAX_SHARES } from "../src/routes/collection_shares";

const A = "001094.share_a";
const B = "001094.share_b";

const input = (over: Record<string, unknown> = {}) => ({
  scope: { kind: "brand", brandId: "ml" },
  showName: false,
  collected: 1,
  total: 4,
  performedCollected: 1,
  performedTotal: 3,
  performed: [["s1", 12, "staple"], ["s2", 2, "rare"]],
  unperformed: ["s3"],
  ...over,
});
const create = async (uid: string, over = {}) => callJson("POST", "/me/collection-shares", { headers: await bearer(uid), body: input(over) });
const read = async (id: string) => {
  const res = await webRead(new Request(`https://api.internal/collection-shares/${id}`), env, createExecutionContext());
  return { status: res.status, cache: res.headers.get("Cache-Control"), body: (await res.json()) as Record<string, any> };
};

beforeEach(async () => {
  const master = env.MASTER_DB!;
  await master.prepare("CREATE TABLE IF NOT EXISTS docs (kind TEXT NOT NULL, id TEXT NOT NULL, body TEXT NOT NULL, PRIMARY KEY (kind, id))").run();
  await master.prepare("DELETE FROM docs").run();
  await master.batch(
    ["s1", "s2", "s3"].map((id) =>
      master.prepare("INSERT INTO docs (kind, id, body) VALUES ('card', ?, ?)").bind(
        `song:${id}`,
        JSON.stringify({ kind: "song", id, title: `曲${id}`, singer: "歌手", path: `/songs/${id}/`, themeKey: "brand:ml" })
      )
    )
  );
  await env.DB.prepare("DELETE FROM collection_shares").run();
  await insertUser(A, { displayName: "ミズキP" });
  await insertUser(B, { displayName: "B" });
});

describe("回収のシェア", () => {
  it("作る・見る・消すは本人だけ、中身は URL を知っていれば誰でも読める", async () => {
    expect((await callJson("POST", "/me/collection-shares", { body: input() })).status).toBe(401);
    const made = await create(A);
    expect(made.status).toBe(201);
    expect(made.body).toMatchObject({ scopeKind: "brand", brandId: "ml", uncollected: 3, showName: false });
    expect(made.body.url).toBe(`https://idollivedb.fugaapp.site/collection/${made.body.id}/`);

    const got = await read(made.body.id);
    expect(got.status).toBe(200);
    expect(got.cache).toBe("no-store");
    expect(got.body.performed).toEqual([
      expect.objectContaining({ title: "曲s1", count: 12, frequency: "staple" }),
      expect.objectContaining({ title: "曲s2", count: 2, frequency: "rare" }),
    ]);
    expect(got.body.unperformed).toHaveLength(1);

    const list = async (uid: string) => (await callJson("GET", "/me/collection-shares", { headers: await bearer(uid) })).body.shares;
    expect(await list(A)).toHaveLength(1);
    expect(await list(B)).toEqual([]);
    const del = async (uid: string) => (await callJson("DELETE", `/me/collection-shares/${made.body.id}`, { headers: await bearer(uid) })).status;
    expect(await del(B)).toBe(404);
    expect(await del(A)).toBe(200);
    expect((await read(made.body.id)).status).toBe(404);
  });

  it("名前は出すと選んだときだけ。だれのものかは応答に出ない", async () => {
    const hidden = await read((await create(A)).body.id);
    expect(hidden.body.name).toBeNull();
    expect(JSON.stringify(hidden.body)).not.toContain("ミズキP");
    expect(JSON.stringify(hidden.body)).not.toContain(A);
    expect((await read((await create(A, { showName: true })).body.id)).body.name).toBe("ミズキP");
  });

  it("マスタに無い曲は落とす", async () => {
    const got = await read((await create(A, { unperformed: ["gone"] })).body.id);
    expect(got.body.unperformed).toEqual([]);
  });

  it("壊れた本文は 400", async () => {
    for (const bad of [
      { scope: { kind: "idol" } },
      { scope: { kind: "brand" } },
      { showName: 1 },
      { collected: 9 },
      { performed: [["s1", 1, "often"]] },
      { unperformed: [1] },
      { unperformed: Array.from({ length: 5001 }, () => "s1") },
    ]) {
      expect((await create(A, bad)).status).toBe(400);
    }
  });

  it("置ける数に上限がある", async () => {
    await env.DB.batch(
      Array.from({ length: MAX_SHARES }, (_, i) =>
        env.DB.prepare("INSERT INTO collection_shares VALUES (?, ?, 'all', NULL, 0, 0, 0, 0, 0, 0, '{}', ?)").bind(`old${i}`, A, i)
      )
    );
    expect((await create(A)).status).toBe(409);
    expect((await create(B)).status).toBe(201);
  });

  it("BAN・退会した人のものは見られない", async () => {
    const id = (await create(A)).body.id;
    await env.DB.prepare("UPDATE users SET is_banned = 1 WHERE id = ?").bind(A).run();
    expect((await read(id)).status).toBe(404);
    await env.DB.prepare("UPDATE users SET is_banned = 0 WHERE id = ?").bind(A).run();
    expect((await callJson("DELETE", "/users/me", { headers: await bearer(A) })).status).toBe(200);
    expect(await row("SELECT id FROM collection_shares WHERE uid = ?", A)).toBeNull();
  });
});
