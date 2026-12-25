// Pポイント (points.ts) と称号ガチャ (routes/gacha.ts)。
import { beforeEach, describe, expect, it } from "vitest";
import { env } from "cloudflare:test";
import { bearer, callJson } from "./support/worker";
import { exec, insertUser, row, rows } from "./support/d1";
import { ADMIN_BALANCE, awardPoints, DAILY_CAP, jstDay, pointBalance } from "../src/points";
import { decideEffect, promotionFrom, rollRarities, rollRarity, stageOf, type Rarity } from "../src/routes/gacha";

const A = "001094.gacha_a";
const B = "001094.gacha_b";

/** 決まった順に値を返す乱数。尽きたら最後の値をくり返す。 */
const seq = (...xs: number[]) => {
  let i = 0;
  return () => xs[Math.min(i++, xs.length - 1)];
};

async function seedMaster(): Promise<void> {
  const master = env.MASTER_DB!;
  await master.prepare("CREATE TABLE IF NOT EXISTS docs (kind TEXT NOT NULL, id TEXT NOT NULL, body TEXT NOT NULL, PRIMARY KEY (kind, id))").run();
  await master.prepare("DELETE FROM docs").run();
  const put = (kind: string, id: string, body: unknown) =>
    master.prepare("INSERT INTO docs (kind, id, body) VALUES (?, ?, ?)").bind(kind, id, JSON.stringify(body));
  const stmts = [];
  for (const b of ["ml", "cg"]) {
    for (let i = 0; i < 25; i++) {
      stmts.push(put("card", `song:${b}_s${i}`, { kind: "song", title: `${b}の曲${i}`, brand: b, color: "#FFC30B", themeKey: `brand:${b}` }));
    }
  }
  stmts.push(put("card", "song:ml_rem", { kind: "song", title: "曲 (最上静香 Ver.)", brand: "ミリオン", themeKey: "brand:ml" }));
  stmts.push(put("card", "idol:ml_最上静香", { kind: "idol", title: "最上静香", brand: "ミリオン", color: "#6495CF", themeKey: "idol:ml_最上静香" }));
  stmts.push(put("card", "unit:ユニットA", { kind: "unit", title: "ユニットA", brand: "ミリオン", themeKey: "brand:ml" }));
  stmts.push(put("unit", "ユニットA", { brand: { id: "ml" }, song_count: 2 }));
  stmts.push(put("card", "unit:ユニットB", { kind: "unit", title: "ユニットB", brand: "ミリオン", themeKey: "brand:ml" }));
  stmts.push(put("unit", "ユニットB", { brand: { id: "ml" }, song_count: 0 }));
  stmts.push(put("card", "event:ev_1", { kind: "event", title: "定期公演", brand: "ミリオン", themeKey: "brand:ml" }));
  stmts.push(put("card", "event:ev_2", { kind: "event", title: "フェス（ミリオン出演部分）", brand: "ミリオン", themeKey: "brand:ml" }));
  await master.batch(stmts);
}

const give = (uid: string, points: number) =>
  exec(
    "INSERT INTO point_events (uid, kind, target, points, jst_day, created_at) VALUES (?, 'test', ?, ?, ?, ?)",
    uid,
    crypto.randomUUID(),
    points,
    jstDay(),
    new Date().toISOString()
  );

const draw = async (uid: string, body: Record<string, unknown>) => callJson("POST", "/gacha/draw", { headers: await bearer(uid), body });

beforeEach(async () => {
  for (const t of ["point_events", "gacha_draws", "gacha_titles", "gacha_worn"]) await exec(`DELETE FROM ${t}`);
  await insertUser(A, { displayName: "A" });
  await insertUser(B, { displayName: "B" });
  await seedMaster();
});

describe("レア度と演出の決め方", () => {
  it("割合どおりの境目でレア度が決まる", () => {
    expect(rollRarity(() => 0)).toBe("N");
    expect(rollRarity(() => 0.5)).toBe("R");
    expect(rollRarity(() => 0.8)).toBe("SR");
    expect(rollRarity(() => 0.95)).toBe("SSR");
    expect(rollRarity(() => 0.996)).toBe("UR");
  });

  it("10 回引くと SR 以上が 1 枚入る", () => {
    const r = rollRarities(10, seq(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0));
    expect(r.slice(0, 9)).toEqual(Array(9).fill("N"));
    expect(["SR", "SSR", "UR"]).toContain(r[9]);
    expect(rollRarities(1, () => 0)).toEqual(["N"]);
  });

  it("演出は結果より上の色を出さず、3 回目はいちばん上の色", () => {
    for (const top of ["N", "R", "SR", "SSR", "UR"] as Rarity[]) {
      for (const x of [0, 0.3, 0.6, 0.99]) {
        const e = decideEffect([{ rarity: "N", brandId: "ml" }, { rarity: top, brandId: "ml" }], () => x);
        const order = ["white", "gold", "rainbow"];
        expect(order.indexOf(e.cue)).toBeLessThanOrEqual(order.indexOf(stageOf(top)));
        expect(e.closeups[2]).toBe(stageOf(top));
        expect(order.indexOf(e.closeups[0])).toBeLessThanOrEqual(order.indexOf(e.closeups[1]));
        expect(order.indexOf(e.closeups[1])).toBeLessThanOrEqual(order.indexOf(e.closeups[2]));
        if (top === "UR") expect(e.puchun).toBe(true);
        if (top === "N" || top === "R" || top === "SR") expect(e.puchun).toBe(false);
      }
    }
  });

  it("UR の小ネタはブランドで決まり、SideM はまだ無い", () => {
    expect(decideEffect([{ rarity: "UR", brandId: "ml" }], () => 0).urBrand).toBe("ml");
    expect(decideEffect([{ rarity: "UR", brandId: "sidem" }], () => 0).urBrand).toBeNull();
    expect(decideEffect([{ rarity: "SSR", brandId: "ml" }], () => 0).urBrand).toBeNull();
  });

  it("めくるときの昇格は 1 つ下から。N は上がらない", () => {
    expect(promotionFrom("SSR", () => 0)).toBe("SR");
    expect(promotionFrom("N", () => 0)).toBeNull();
    expect(promotionFrom("SSR", () => 0.5)).toBeNull();
  });
});

describe("ポイントのつき方", () => {
  it("同じ対象では 1 回だけ", async () => {
    expect(await awardPoints(env.DB, A, "vote", "poll1")).toBe(2);
    expect(await awardPoints(env.DB, A, "vote", "poll1")).toBe(0);
    expect(await awardPoints(env.DB, A, "vote", "poll2")).toBe(2);
    expect(await pointBalance(env.DB, A)).toBe(4);
  });

  it("種類ごとの上限と 1 日の上限。上限で 0 点の回は行を残さない", async () => {
    for (let i = 0; i < 4; i++) await awardPoints(env.DB, A, "attended", `show${i}`);
    expect(await pointBalance(env.DB, A)).toBe(15);
    expect(await row("SELECT 1 AS x FROM point_events WHERE uid = ? AND target = 'show3'", A)).toBeNull();

    for (let i = 0; i < 10; i++) await awardPoints(env.DB, B, "note", `n${i}`);
    for (let i = 0; i < 60; i++) await awardPoints(env.DB, B, "vote", `p${i}`);
    expect(await pointBalance(env.DB, B)).toBe(DAILY_CAP);
  });
});

describe("称号ガチャ", () => {
  it("ログインが要る", async () => {
    expect((await callJson("GET", "/me/points")).status).toBe(401);
    expect((await callJson("POST", "/gacha/draw", { body: { count: 1 } })).status).toBe(401);
  });

  it("はじめの 1 回は 0pt。2 回目からはポイントが要る", async () => {
    const before = await callJson("GET", "/me/points", { headers: await bearer(A) });
    expect(before.body).toMatchObject({ balance: 0, today: 0, dailyCap: 100, firstDrawFree: true, cost: { all: 20, brand: 30 } });

    const first = await draw(A, { count: 1 });
    expect(first.status).toBe(201);
    expect(first.body.draw).toMatchObject({ cost: 0, balance: 0 });
    expect(first.body.items).toHaveLength(1);
    expect(first.body.items[0]).toMatchObject({ isNew: true, count: 1 });

    const second = await draw(A, { count: 1 });
    expect(second.status).toBe(409);
    expect(second.body).toMatchObject({ error: "not_enough_points", balance: 0, cost: 20 });
    expect((await callJson("GET", "/me/points", { headers: await bearer(A) })).body.firstDrawFree).toBe(false);
  });

  it("全部入りは 1 回 20pt、ブランドを選ぶと 30pt", async () => {
    await draw(A, { count: 1 });
    await give(A, 500);
    const all = await draw(A, { count: 10 });
    expect(all.status).toBe(201);
    expect(all.body.draw).toMatchObject({ cost: 200, balance: 300 });
    expect(all.body.items).toHaveLength(10);
    expect(all.body.items.some((i: { rarity: string }) => ["SR", "SSR", "UR"].includes(i.rarity))).toBe(true);
    expect(all.body.effect.closeups).toHaveLength(3);

    const ml = await draw(A, { count: 10, brand: "ml" });
    expect(ml.status).toBe(201);
    expect(ml.body.draw).toMatchObject({ cost: 300, balance: 0 });
    for (const item of ml.body.items) expect(item.brandId).toBe("ml");
    expect(await pointBalance(env.DB, A)).toBe(0);
  });

  it("出ないもの: Ver. の曲・曲の無いユニット・出演部分のライブ", async () => {
    await draw(A, { count: 1 });
    await give(A, 30 * 10 * 30);
    const seen = new Set<string>();
    for (let i = 0; i < 30; i++) {
      const r = await draw(A, { count: 10, brand: "ml" });
      for (const item of r.body.items) seen.add(`${item.kind}:${item.id}`);
    }
    expect(seen.has("song:ml_rem")).toBe(false);
    expect(seen.has("unit:ユニットB")).toBe(false);
    expect(seen.has("event:ev_2")).toBe(false);
  });

  it("引いた称号は残り、同じものは枚数が増える", async () => {
    await draw(A, { count: 1 });
    await give(A, 6000);
    for (let i = 0; i < 20; i++) await draw(A, { count: 10, brand: "ml" });
    const titles = await callJson("GET", "/me/titles", { headers: await bearer(A) });
    expect(titles.status).toBe(200);
    const total = (titles.body.titles as { count: number }[]).reduce((s, t) => s + t.count, 0);
    expect(total).toBe(201);
    expect((await rows("SELECT * FROM gacha_draws WHERE uid = ?", A)).length).toBe(21);
    expect((await callJson("GET", "/me/titles", { headers: await bearer(B) })).body.titles).toEqual([]);
  });

  it("引き落としは二重にならない (残高 1 回分で 2 回同時に押しても 1 回だけ)", async () => {
    await draw(A, { count: 1 });
    await give(A, 20);
    const [x, y] = await Promise.all([draw(A, { count: 1 }), draw(A, { count: 1 })]);
    expect([x.status, y.status].sort()).toEqual([201, 409]);
    expect(await pointBalance(env.DB, A)).toBe(0);
  });

  describe("運営 (admin) はポイントが尽きない", () => {
    const ADMIN = "001094.gacha_admin";
    const points = async (uid: string) => (await callJson("GET", "/me/points", { headers: await bearer(uid) })).body;
    const limitReached = (uid: string) =>
      exec("INSERT INTO rate_limits (user_id, date, action, count) VALUES (?, ?, 'gacha_draw', 200)", uid, new Date().toISOString().slice(0, 10));

    beforeEach(() => insertUser(ADMIN, { displayName: "運営", isAdmin: true }));

    it("残高が足り続け、値段と引いた記録は同じ。1 日の回数でも止まらない", async () => {
      expect(await points(ADMIN)).toMatchObject({ balance: ADMIN_BALANCE, today: 0, cost: { all: 20, brand: 30 } });
      await limitReached(ADMIN);
      // 10 回引き (300pt) を 40 回 = 12,000pt。はじめの残高では足りない。
      for (let i = 0; i < 40; i++) {
        const r = await draw(ADMIN, { count: 10, brand: "ml" });
        expect(r.status).toBe(201);
        expect(r.body.draw).toMatchObject({ cost: 300, balance: ADMIN_BALANCE - 300 });
      }
      expect((await rows("SELECT 1 FROM gacha_draws WHERE uid = ? AND cost = 300", ADMIN)).length).toBe(40);
      expect(await points(ADMIN)).toMatchObject({ balance: ADMIN_BALANCE, today: 0 });
    });

    it("補充は今日の点と 1 日の上限に数えず、足りているときは足さない", async () => {
      await points(ADMIN);
      expect(await awardPoints(env.DB, ADMIN, "note", "n1")).toBe(20);
      expect(await points(ADMIN)).toMatchObject({ balance: ADMIN_BALANCE + 20, today: 20 });
      expect((await rows("SELECT 1 FROM point_events WHERE uid = ? AND kind = 'admin_grant'", ADMIN)).length).toBe(1);
    });

    it("一般の人には補充せず、1 日の回数で止まる", async () => {
      expect(await points(A)).toMatchObject({ balance: 0, today: 0 });
      await give(A, 500);
      await limitReached(A);
      expect((await draw(A, { count: 1 })).status).toBe(429);
      expect(await pointBalance(env.DB, A)).toBe(500);
      expect(await rows("SELECT 1 FROM point_events WHERE kind = 'admin_grant'")).toEqual([]);
    });
  });

  it("本文が違えば 400", async () => {
    expect((await draw(A, { count: 3 })).status).toBe(400);
    expect((await draw(A, { count: 1, brand: "xx" })).status).toBe(400);
  });

  it("持っている称号だけ P名刺に付けられ、外せる", async () => {
    const first = await draw(A, { count: 1 });
    const t = first.body.items[0];
    const put = async (uid: string, body: unknown) => callJson("PUT", "/me/title", { headers: await bearer(uid), body });

    const ok = await put(A, { kind: t.kind, id: t.id, rarity: t.rarity });
    expect(ok.status).toBe(200);
    expect(ok.body.worn).toMatchObject({ kind: t.kind, id: t.id, rarity: t.rarity });
    expect((await callJson("GET", "/me/titles", { headers: await bearer(A) })).body.worn).toMatchObject({ id: t.id });

    expect((await put(B, { kind: t.kind, id: t.id, rarity: t.rarity })).status).toBe(404);
    const otherRarity = t.rarity === "UR" ? "N" : "UR";
    expect((await put(A, { kind: t.kind, id: t.id, rarity: otherRarity })).status).toBe(404);

    const off = await put(A, { kind: null });
    expect(off.body.worn).toBeNull();
  });

  it("参加記録を付けるとポイントがつく (同じ公演は 1 回)", async () => {
    const mark = (entityId: string, boolValue: boolean, updatedAt: string) => ({
      entityType: "show", entityId, kind: "attended", boolValue, textValue: null, updatedAt,
    });
    const sync = async (changes: unknown[]) => callJson("POST", "/me/marks/sync", { headers: await bearer(A), body: { changes } });
    await sync([mark("s1", true, "2026-12-01T00:00:00.000Z")]);
    expect(await pointBalance(env.DB, A)).toBe(5);
    await sync([mark("s1", false, "2026-12-01T01:00:00.000Z")]);
    await sync([mark("s1", true, "2026-12-01T02:00:00.000Z")]);
    expect(await pointBalance(env.DB, A)).toBe(5);
  });

  it("退会すると台帳と称号も消える", async () => {
    await draw(A, { count: 1 });
    await give(A, 100);
    const res = await callJson("DELETE", "/users/me", { headers: await bearer(A) });
    expect(res.status).toBeLessThan(300);
    for (const t of ["point_events", "gacha_draws", "gacha_titles", "gacha_worn"]) {
      expect(await rows(`SELECT 1 FROM ${t} WHERE uid = ?`, A)).toEqual([]);
    }
  });
});
