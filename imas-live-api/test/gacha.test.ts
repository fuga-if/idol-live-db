// Pポイント (points.ts) と称号ガチャ (routes/gacha.ts)。
import { beforeEach, describe, expect, it } from "vitest";
import { env } from "cloudflare:test";
import { bearer, callJson } from "./support/worker";
import { exec, insertUser, row, rows } from "./support/d1";
import { ADMIN_BALANCE, awardPoints, DAILY_CAP, jstDay, pointBalance } from "../src/points";
import {
  decideEffect,
  pickItems,
  promotionFrom,
  rarityAfterRepeat,
  rollRarities,
  rollRarity,
  RARITIES,
  stageOf,
  type Rarity,
} from "../src/routes/gacha";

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
  // LIKE は大文字と小文字を区別しない。アプリのコア (gacha.rs の is_original_title) も同じ。
  stmts.push(put("card", "song:ml_ver", { kind: "song", title: "曲 (エンジェルスターズ ver.)", brand: "ミリオン", themeKey: "brand:ml" }));
  stmts.push(put("card", "song:ml_mr", { kind: "song", title: "曲 -MR remix-", brand: "ミリオン", themeKey: "brand:ml" }));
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

/** 称号を直接持たせる。 */
const own = (uid: string, kind: string, id: string, rarity: Rarity, count = 1) =>
  exec(
    `INSERT INTO gacha_titles (uid, item_kind, item_id, rarity, title, brand_id, color, count, first_drawn_at, last_drawn_at)
     VALUES (?, ?, ?, ?, ?, 'ml', NULL, ?, '2026-12-01T00:00:00.000Z', '2026-12-01T00:00:00.000Z')`,
    uid,
    kind,
    id,
    rarity,
    id,
    count
  );

/** ミリオンのガチャに入っているもの (seedMaster の 28 個) を全部、そのレア度で持たせる。 */
const ML_ITEMS: [string, string][] = [
  ...Array.from({ length: 25 }, (_, i): [string, string] => ["song", `ml_s${i}`]),
  ["idol", "ml_最上静香"],
  ["unit", "ユニットA"],
  ["event", "ev_1"],
];
const ownAllMl = async (uid: string, rarity: Rarity, except: string[] = []) => {
  for (const [kind, id] of ML_ITEMS) if (!except.includes(id)) await own(uid, kind, id, rarity);
};

const draw = async (uid: string, body: Record<string, unknown>) => callJson("POST", "/gacha/draw", { headers: await bearer(uid), body });

beforeEach(async () => {
  for (const t of ["point_events", "gacha_draws", "gacha_titles", "gacha_worn", "gacha_picks"]) await exec(`DELETE FROM ${t}`);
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

  it("確定の 1 枚は SR 95%・SSR 4.5%・UR 0.5%", () => {
    const last = (x: number) => rollRarities(10, seq(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, x))[9];
    expect(last(0)).toBe("SR");
    expect(last(0.9499)).toBe("SR");
    expect(last(0.9501)).toBe("SSR");
    expect(last(0.9949)).toBe("SSR");
    expect(last(0.9951)).toBe("UR");
    expect(last(0.9999)).toBe("UR");
  });

  it("SR 以上が出ている 10 回は引き直さない", () => {
    const r = rollRarities(10, seq(0.8, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0.9999));
    expect(r).toEqual(["SR", ...Array(9).fill("N")]);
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
        expect(e.puchun).toBe(top === "UR");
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

  it("もう一度出たら 1 段上がる。出たレア度の方が高ければ、そのレア度", () => {
    expect(rarityAfterRepeat("N", "N")).toBe("R");
    expect(rarityAfterRepeat("SR", "N")).toBe("SSR");
    expect(rarityAfterRepeat("N", "SSR")).toBe("SSR");
    expect(rarityAfterRepeat("SSR", "SR")).toBe("UR");
    expect(rarityAfterRepeat("UR", "N")).toBe("UR");
  });

  it("10 連には持っていないものが 3 つ入り、同じものは重ならない", () => {
    const pool = { song: Array.from({ length: 30 }, (_, i) => `s${i}`), idol: ["i0", "i1"], unit: [], event: ["e0"] };
    const owned = new Set([...Array.from({ length: 28 }, (_, i) => `song:s${i}`), "idol:i0", "event:e0"]);
    for (let t = 0; t < 200; t++) {
      const items = pickItems(pool, owned, 10, Math.random);
      expect(items).toHaveLength(10);
      expect(new Set(items.map((i) => `${i.kind}:${i.id}`)).size).toBe(10);
      expect(items.filter((i) => !owned.has(`${i.kind}:${i.id}`))).toHaveLength(3); // 残りはちょうど 3 つ
    }
    // 残りが 1 つなら 1 つ。単発には入れない。
    const almost = new Set([...owned, "song:s28", "song:s29"]);
    expect(pickItems(pool, almost, 10, () => 0).filter((i) => i.id === "i1")).toHaveLength(1);
    expect(pickItems(pool, almost, 1, () => 0)).toEqual([{ kind: "song", id: "s0" }]);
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

  it("ALL の 10 連は 1 日 1 回 0pt。日本時間の 0 時に戻る", async () => {
    const points = async () => (await callJson("GET", "/me/points", { headers: await bearer(A) })).body;
    expect(await points()).toMatchObject({
      balance: 0,
      today: 0,
      dailyCap: 100,
      firstDrawFree: false,
      cost: { all: 20, brand: 30, song: 30 },
      dailyFree: { count: 10, available: true },
      picks: [],
    });
    // 単発とブランドの 10 連は無料にならない。
    expect((await draw(A, { count: 1 })).body).toMatchObject({ error: "not_enough_points", balance: 0, cost: 20 });
    expect((await draw(A, { count: 10, brand: "ml" })).body).toMatchObject({ error: "not_enough_points", cost: 300 });

    const first = await draw(A, { count: 10 });
    expect(first.status).toBe(201);
    expect(first.body.draw).toMatchObject({ cost: 0, balance: 0 });
    expect(first.body.items).toHaveLength(10);
    for (const i of first.body.items) expect(i).toMatchObject({ isNew: true, count: 1, promotedFrom: null, pickId: null });
    expect((await points()).dailyFree.available).toBe(false);

    const second = await draw(A, { count: 10 });
    expect(second.status).toBe(409);
    expect(second.body).toMatchObject({ error: "not_enough_points", balance: 0, cost: 200 });

    // 引いたのが昨日 (日本時間) なら、また無料。
    const midnight = Date.parse(`${jstDay()}T00:00:00+09:00`);
    await exec("UPDATE gacha_draws SET created_at = ? WHERE uid = ?", new Date(midnight - 1).toISOString(), A);
    expect((await points()).dailyFree.available).toBe(true);
    await exec("UPDATE gacha_draws SET created_at = ? WHERE uid = ?", new Date(midnight).toISOString(), A);
    expect((await points()).dailyFree.available).toBe(false);
  });

  it("無料の 10 連を同時に 2 回押しても、無料は 1 回だけ", async () => {
    const [x, y] = await Promise.all([draw(A, { count: 10 }), draw(A, { count: 10 })]);
    expect([x.status, y.status].sort()).toEqual([201, 409]);
    expect((await rows("SELECT 1 FROM gacha_draws WHERE uid = ?", A)).length).toBe(1);
  });

  it("全部入りは 1 回 20pt、ブランドを選ぶと 30pt", async () => {
    await draw(A, { count: 10 });
    await give(A, 520);
    expect((await draw(A, { count: 1 })).body.draw).toMatchObject({ cost: 20, balance: 500 });
    const all = await draw(A, { count: 10 });
    expect(all.status).toBe(201);
    expect(all.body.draw).toMatchObject({ cost: 200, balance: 300 });
    expect(all.body.items).toHaveLength(10);
    expect(all.body.items.filter((i: { isNew: boolean }) => i.isNew).length).toBeGreaterThanOrEqual(3);
    expect(all.body.effect.closeups).toHaveLength(3);

    const ml = await draw(A, { count: 10, brand: "ml" });
    expect(ml.status).toBe(201);
    expect(ml.body.draw).toMatchObject({ cost: 300, balance: 0 });
    for (const item of ml.body.items) expect(item.brandId).toBe("ml");
    expect(await pointBalance(env.DB, A)).toBe(0);
  });

  it("楽曲のガチャは、全ブランドの曲だけが出て 1 回 30pt。10 連の無料は無い", async () => {
    expect((await draw(A, { count: 10, brand: "song" })).body).toMatchObject({ error: "not_enough_points", cost: 300 });
    await give(A, 30 * 31);
    expect((await draw(A, { count: 1, brand: "song" })).body.draw).toMatchObject({ cost: 30, balance: 900 });
    const brands = new Set<string>();
    for (let i = 0; i < 3; i++) {
      const r = await draw(A, { count: 10, brand: "song" });
      expect(r.status).toBe(201);
      expect(r.body.draw.cost).toBe(300);
      expect(new Set(r.body.items.map((x: { id: string }) => x.id)).size).toBe(10);
      expect(r.body.items.some((x: { rarity: Rarity }) => RARITIES.indexOf(x.rarity) >= RARITIES.indexOf("SR"))).toBe(true);
      for (const item of r.body.items) {
        expect(item.kind).toBe("song");
        expect(["ml_rem", "ml_ver", "ml_mr"]).not.toContain(item.id);
        brands.add(item.brandId);
      }
    }
    expect([...brands].sort()).toEqual(["cg", "ml"]);
    // ALL の無料の 10 連は、残ったまま。
    expect((await draw(A, { count: 10 })).body.draw.cost).toBe(0);
  });

  it("楽曲のガチャで UR がもう一度出たら、SSR は曲から選ぶ", async () => {
    await give(A, 300);
    for (const b of ["ml", "cg"]) for (let i = 0; i < 25; i++) await own(A, "song", `${b}_s${i}`, "UR");
    await exec("UPDATE gacha_titles SET rarity = 'N' WHERE uid = ? AND item_id = 'ml_s0'", A);
    const r = await draw(A, { count: 10, brand: "song" });
    expect(r.status).toBe(201);
    const points = (await callJson("GET", "/me/points", { headers: await bearer(A) })).body;
    expect(points.picks.length).toBeGreaterThanOrEqual(9);
    expect(points.picks.every((p: { brand: string; kind: string }) => p.brand === "song" && p.kind === "song")).toBe(true);
    const choose = async (kind: string, id: string) =>
      callJson("POST", "/gacha/pick", { headers: await bearer(A), body: { pickId: points.picks[0].id, kind, id } });
    // 楽曲のガチャに入っていないものは選べない。
    expect((await choose("idol", "ml_最上静香")).status).toBe(404);
    const got = await choose("song", "ml_s0");
    expect(got.status).toBe(201);
    expect(got.body.item).toMatchObject({ kind: "song", id: "ml_s0", rarity: "SSR" });
  });

  it("出ないもの: Ver. の曲・曲の無いユニット・出演部分のライブ", async () => {
    await give(A, 30 * 10 * 5);
    const seen = new Set<string>();
    for (let i = 0; i < 5; i++) {
      const r = await draw(A, { count: 10, brand: "ml" });
      for (const item of r.body.items) seen.add(`${item.kind}:${item.id}`);
    }
    expect(seen.has("song:ml_rem")).toBe(false);
    expect(seen.has("song:ml_ver")).toBe(false);
    expect(seen.has("song:ml_mr")).toBe(false);
    expect(seen.has("unit:ユニットB")).toBe(false);
    expect(seen.has("event:ev_2")).toBe(false);
  });

  it("持っているものがもう一度出たら 1 段上がり、行は 1 つのまま", async () => {
    await ownAllMl(A, "N");
    await callJson("PUT", "/me/title", { headers: await bearer(A), body: { kind: "song", id: "ml_s0", rarity: "N" } });
    await give(A, 30 * 40);
    for (let i = 0; i < 4; i++) {
      const before = new Map(
        (await rows<{ item_kind: string; item_id: string; rarity: Rarity }>("SELECT item_kind, item_id, rarity FROM gacha_titles WHERE uid = ?", A)).map(
          (t) => [`${t.item_kind}:${t.item_id}`, t.rarity]
        )
      );
      const res = await draw(A, { count: 10, brand: "ml" });
      expect(res.status).toBe(201);
      for (const item of res.body.items) {
        const held = before.get(`${item.kind}:${item.id}`)!;
        expect(item.isNew).toBe(false);
        if (held === "UR") {
          expect(item).toMatchObject({ rarity: "UR", promotedFrom: null });
          expect(item.pickId).toEqual(expect.any(String));
        } else {
          expect(item).toMatchObject({ promotedFrom: held, from: held, pickId: null });
          expect(["N", "R", "SR", "SSR", "UR"].indexOf(item.rarity)).toBeGreaterThan(["N", "R", "SR", "SSR", "UR"].indexOf(held));
        }
      }
    }
    const titles = await callJson("GET", "/me/titles", { headers: await bearer(A) });
    expect(titles.body.titles).toHaveLength(28);
    expect((titles.body.titles as { count: number }[]).reduce((n, t) => n + t.count, 0)).toBe(28 + 40);
    // 付けている称号は外れず、上がったレア度に付いてくる。
    const s0 = (titles.body.titles as { id: string; rarity: string }[]).find((t) => t.id === "ml_s0")!;
    expect(titles.body.worn).toMatchObject({ id: "ml_s0", rarity: s0.rarity });
    expect((await callJson("GET", "/me/titles", { headers: await bearer(B) })).body.titles).toEqual([]);
  });

  it("前の版でレア度ごとに分かれた行は、いちばん上のレア度の 1 つにまとめる", async () => {
    await own(A, "song", "ml_s0", "N", 2);
    await own(A, "song", "ml_s0", "SR", 1);
    await exec("INSERT INTO gacha_worn (uid, item_kind, item_id, rarity, updated_at) VALUES (?, 'song', 'ml_s0', 'N', '2026-12-01')", A);
    const t = (await callJson("GET", "/me/titles", { headers: await bearer(A) })).body;
    expect(t.titles).toHaveLength(1);
    expect(t.titles[0]).toMatchObject({ id: "ml_s0", rarity: "SR", count: 3 });
    expect(t.worn).toMatchObject({ id: "ml_s0", rarity: "SR" });
  });

  it("中身が全部 UR になったガチャは引けず、ポイントも減らない", async () => {
    await ownAllMl(A, "UR");
    await give(A, 300);
    const res = await draw(A, { count: 10, brand: "ml" });
    expect(res.status).toBe(409);
    expect(res.body.error).toBe("all_ur");
    expect(await pointBalance(env.DB, A)).toBe(300);
    // ほかのガチャは引ける。
    expect((await draw(A, { count: 10 })).status).toBe(201);
  });

  it("Other とアイマス他は ALL からも出ず、選べもしない。ブランドの無いものは出る", async () => {
    const put = (kind: string, id: string, body: unknown) =>
      env.MASTER_DB!.prepare("INSERT INTO docs (kind, id, body) VALUES (?, ?, ?)").bind(kind, id, JSON.stringify(body));
    await env.MASTER_DB!.batch([
      put("card", "song:o_s", { kind: "song", title: "カバー曲", brand: "Other", themeKey: "brand:other" }),
      put("card", "unit:ユニットO", { kind: "unit", title: "ユニットO", brand: "Other", themeKey: "brand:other" }),
      put("unit", "ユニットO", { brand: { id: "other" }, song_count: 3 }),
      put("card", "event:ev_o", { kind: "event", title: "ほかのフェス", brand: "Other", themeKey: "brand:other" }),
      // 「Other」から分けた「アイマス他」も同じ扱い。
      put("card", "song:i_s", { kind: "song", title: "KR の曲", brand: "アイマス他", themeKey: "brand:imas" }),
      put("card", "unit:ユニットI", { kind: "unit", title: "ユニットI", brand: "アイマス他", themeKey: "brand:imas" }),
      put("unit", "ユニットI", { brand: { id: "imas" }, song_count: 3 }),
      put("card", "event:ev_i", { kind: "event", title: "シリーズの催し", brand: "アイマス他", themeKey: "brand:imas" }),
      put("card", "song:n_s", { kind: "song", title: "ブランドの無い曲", brand: null, themeKey: "neutral" }),
    ]);
    // Other 以外を全部 UR にすると、残りは Other だけ。
    await ownAllMl(A, "UR");
    for (let i = 0; i < 25; i++) await own(A, "song", `cg_s${i}`, "UR");
    await own(A, "song", "n_s", "N");
    // 前に引いた Other は残る。
    await own(A, "song", "o_s", "SR");
    const res = await draw(A, { count: 10 });
    expect(res.status).toBe(201);
    for (const i of res.body.items as { id: string }[]) expect(["o_s", "ユニットO", "ev_o", "i_s", "ユニットI", "ev_i"]).not.toContain(i.id);

    await exec("UPDATE gacha_titles SET rarity = 'UR' WHERE uid = ? AND item_id = 'n_s'", A);
    await give(A, 200);
    expect((await draw(A, { count: 10 })).body.error).toBe("all_ur");

    await exec(
      `INSERT INTO gacha_picks (id, uid, draw_id, brand, item_kind, item_id, title, created_at)
       VALUES ('p_other', ?, 'd', NULL, 'song', 'ml_s0', 'ml_s0', '2026-12-28T00:00:00.000Z')`,
      A
    );
    const body = (kind: string, id: string) => ({ pickId: "p_other", kind, id });
    for (const [kind, id] of [["song", "o_s"], ["unit", "ユニットO"], ["event", "ev_o"]]) {
      expect((await callJson("POST", "/gacha/pick", { headers: await bearer(A), body: body(kind, id) })).status).toBe(404);
    }
    const mine = (await callJson("GET", "/me/titles", { headers: await bearer(A) })).body.titles as { id: string; rarity: string }[];
    expect(mine.find((t) => t.id === "o_s")).toMatchObject({ rarity: "SR" });
  });

  describe("UR がもう一度出たら、好きな SSR を 1 つもらえる", () => {
    const choose = async (uid: string, body: unknown) => callJson("POST", "/gacha/pick", { headers: await bearer(uid), body });
    /** 1 曲だけ SSR より下を残し、ほかは UR の状態でミリオンを 10 連する。 */
    const drawWithPicks = async () => {
      await ownAllMl(A, "UR", ["ml_s0", "ml_s1"]);
      await own(A, "song", "ml_s1", "SSR");
      await give(A, 300);
      const res = await draw(A, { count: 10, brand: "ml" });
      expect(res.status).toBe(201);
      return res.body.items as { id: string; pickId: string | null }[];
    };

    it("選ぶ前に閉じても残り、同じガチャの中から選べる。1 回しか使えない", async () => {
      const items = await drawWithPicks();
      const ids = items.flatMap((i) => (i.pickId ? [i.pickId] : []));
      expect(ids.length).toBeGreaterThanOrEqual(8);
      const open = (await callJson("GET", "/me/points", { headers: await bearer(A) })).body.picks as { id: string; brand: string }[];
      expect(open.map((p) => p.id).sort()).toEqual([...ids].sort());
      expect(open[0].brand).toBe("ml");

      // 持っていなかった ml_s0 は 10 連に必ず入る。レア度を N に戻して、選んだら SSR になるのを見る。
      expect(items.some((i) => i.id === "ml_s0")).toBe(true);
      await exec("UPDATE gacha_titles SET rarity = 'N' WHERE uid = ? AND item_id = 'ml_s0'", A);
      expect((await choose(A, { pickId: ids[0], kind: "song", id: "cg_s0" })).status).toBe(404);
      expect((await choose(A, { pickId: ids[0], kind: "song", id: "ml_s2" })).body.error).toBe("already_ssr");
      expect((await choose(B, { pickId: ids[0], kind: "song", id: "ml_s0" })).status).toBe(404);

      const ok = await choose(A, { pickId: ids[0], kind: "song", id: "ml_s0" });
      expect(ok.status).toBe(201);
      expect(ok.body.item).toMatchObject({ id: "ml_s0", rarity: "SSR", promotedFrom: "N", isNew: false });
      expect(ok.body.picks).toHaveLength(ids.length - 1);
      expect((await choose(A, { pickId: ids[0], kind: "song", id: "ml_s0" })).status).toBe(404);
      expect(await rows("SELECT rarity FROM gacha_titles WHERE uid = ? AND item_id = 'ml_s0'", A)).toEqual([{ rarity: "SSR" }]);

      // SSR より下が無くなったら、SSR を UR にできる。
      const up = await choose(A, { pickId: ids[1], kind: "song", id: "ml_s0" });
      expect(up.body.item).toMatchObject({ id: "ml_s0", rarity: "UR", promotedFrom: "SSR" });
    });

    it("同時に 2 回押しても 1 つだけ", async () => {
      const ids = (await drawWithPicks()).flatMap((i) => (i.pickId ? [i.pickId] : []));
      await exec("UPDATE gacha_titles SET rarity = 'N', count = 1 WHERE uid = ? AND item_id = 'ml_s0'", A);
      const [x, y] = await Promise.all([
        choose(A, { pickId: ids[0], kind: "song", id: "ml_s0" }),
        choose(A, { pickId: ids[0], kind: "song", id: "ml_s0" }),
      ]);
      expect([x.status, y.status].sort()).toEqual([201, 404]);
      expect(await rows("SELECT rarity, count FROM gacha_titles WHERE uid = ? AND item_id = 'ml_s0'", A)).toEqual([{ rarity: "SSR", count: 2 }]);
    });

    it("本文が違えば 400、ログインが要る", async () => {
      expect((await choose(A, { kind: "song", id: "ml_s0" })).status).toBe(400);
      expect((await choose(A, { pickId: "x", kind: "xx", id: "ml_s0" })).status).toBe(400);
      expect((await callJson("POST", "/gacha/pick", { body: { pickId: "x", kind: "song", id: "ml_s0" } })).status).toBe(401);
    });
  });

  it("引き落としは二重にならない (残高 1 回分で 2 回同時に押しても 1 回だけ)", async () => {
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
      // 続けて引くと全部 UR になって止まるので、称号は毎回空にする。
      for (let i = 0; i < 40; i++) {
        await exec("DELETE FROM gacha_titles WHERE uid = ?", ADMIN);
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
    const first = await draw(A, { count: 10 });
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
    await draw(A, { count: 10 });
    await exec("INSERT INTO gacha_picks (id, uid, draw_id, item_kind, item_id, title, created_at) VALUES ('p', ?, 'd', 'song', 's', 's', '2026')", A);
    await give(A, 100);
    const res = await callJson("DELETE", "/users/me", { headers: await bearer(A) });
    expect(res.status).toBeLessThan(300);
    for (const t of ["point_events", "gacha_draws", "gacha_titles", "gacha_worn", "gacha_picks"]) {
      expect(await rows(`SELECT 1 FROM ${t} WHERE uid = ?`, A)).toEqual([]);
    }
  });
});
