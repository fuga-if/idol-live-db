// quint/*.qnt のモデルが見つけた反例を、実装 (index.ts の入口) で同じ順に流して確かめる。
//
// どれも直したので、直したあとの正しい結果を期待する。
//
// parity (npm run test:parity) では呼び出しを 1 本ずつ流すため、batch で 2 本をそろえて待つ
// ここのテストは流さない (vitest.config.mts の exclude)。
//
// 反例は「2 つの要求が両方とも読む文を終えてから、どちらかが書く batch に進む」順で起きる。
// D1 をそのまま使うと順が毎回決まらないので、batch の手前で 2 つの要求がそろうまで待たせて、
// モデルの反例と同じ順にする。

import { env } from "cloudflare:test";
import { describe, expect, it } from "vitest";
import { exec, insertUser, row, rows } from "./support/d1";
import { bearer, callJson, makeEnv } from "./support/worker";

const A = "001094.alice";
const B = "001094.bob";

/** batch を n 本そろうまで待たせる D1。そろったら届いた順に流す。 */
function gateBatches(n: number): D1Database {
  const db = env.DB;
  let waiting: Array<() => void> = [];
  let arrived = 0;
  return new Proxy(db, {
    get(target, prop) {
      if (prop === "batch") {
        return async (stmts: D1PreparedStatement[]) => {
          arrived++;
          if (arrived <= n) {
            await new Promise<void>((resolve) => {
              waiting.push(resolve);
              if (waiting.length === n) {
                for (const w of waiting) w();
                waiting = [];
              }
            });
          }
          return target.batch(stmts);
        };
      }
      const v = Reflect.get(target, prop);
      return typeof v === "function" ? v.bind(target) : v;
    },
  });
}

describe("setlist_predictions.qnt の反例", () => {
  it("countMatchesVotes: 同じ票の取り消しを同時に 2 回送っても、二重に減らさない (ほかの人の票は数に残る)", async () => {
    await insertUser(A);
    await insertUser(B);
    for (const u of [A, B]) {
      expect((await callJson("POST", "/shows/sh1/predictions", { headers: await bearer(u), body: { song_id: "s1" } })).status).toBe(201);
    }
    const e = makeEnv({ DB: gateBatches(2) });
    const auth = await bearer(A);
    const res = await Promise.all([
      callJson("DELETE", "/shows/sh1/predictions/s1", { headers: auth, env: e }),
      callJson("DELETE", "/shows/sh1/predictions/s1", { headers: auth, env: e }),
    ]);
    // 票を消せた側は 1、消せなかった側は 0 を返す (応答の形は 1 回だけ送ったときと同じ)。
    expect(res.map((r) => r.status)).toEqual([200, 200]);
    expect(res.map((r) => r.body.vote_count).sort()).toEqual([0, 1]);
    expect(await rows("SELECT user_id FROM setlist_prediction_votes WHERE show_id = 'sh1'")).toEqual([{ user_id: B }]);
    expect(await row("SELECT vote_count FROM setlist_predictions WHERE show_id = 'sh1' AND song_id = 's1'")).toEqual({ vote_count: 1 });
    expect((await callJson("GET", "/shows/sh1/predictions?r=1")).body.map((p: { song_id: string; vote_count: number }) => [p.song_id, p.vote_count]))
      .toEqual([["s1", 1]]);
  });

  it("countMatchesVotes: 出演者予想も、同じ票の同時の取り消しで二重に減らさない", async () => {
    await insertUser(A);
    await insertUser(B);
    for (const u of [A, B]) {
      expect((await callJson("POST", "/shows/sh1/songs/s1/performers", { headers: await bearer(u), body: { idol_id: "i1" } })).status).toBe(201);
    }
    const e = makeEnv({ DB: gateBatches(2) });
    const auth = await bearer(A);
    await Promise.all([
      callJson("DELETE", "/shows/sh1/songs/s1/performers/i1", { headers: auth, env: e }),
      callJson("DELETE", "/shows/sh1/songs/s1/performers/i1", { headers: auth, env: e }),
    ]);
    expect(await rows("SELECT user_id FROM setlist_performer_prediction_votes")).toEqual([{ user_id: B }]);
    expect(await row("SELECT vote_count FROM setlist_performer_predictions")).toEqual({ vote_count: 1 });
  });

  it("voteLimit: 2 票入れた人が別の曲へ同時に 2 票送っても、3 票目までしか入らない", async () => {
    await insertUser(A);
    const auth = await bearer(A);
    for (const s of ["s1", "s2"]) {
      expect((await callJson("POST", "/shows/sh1/predictions", { headers: auth, body: { song_id: s } })).status).toBe(201);
    }
    // 両方とも上限の判定 (2 票 < 3) を通ってから batch に進む順にする。
    const e = makeEnv({ DB: gateBatches(2) });
    const res = await Promise.all(
      ["s3", "s4"].map((s) => callJson("POST", "/shows/sh1/predictions", { headers: auth, body: { song_id: s }, env: e }))
    );
    expect(res.map((r) => r.status).sort()).toEqual([201, 409]);
    expect(res.find((r) => r.status === 409)?.body).toEqual({ error: "vote limit" });
    expect(await rows("SELECT song_id FROM setlist_prediction_votes WHERE user_id = ?", A)).toHaveLength(3);
    // 入らなかった曲の集計の行もできない。
    expect(await rows("SELECT song_id, vote_count FROM setlist_predictions ORDER BY song_id")).toHaveLength(3);
  });

  it("voteLimit: 出演者予想も、同時の投票で 1 曲の上限 (8 人) を超えない", async () => {
    await insertUser(A);
    const auth = await bearer(A);
    for (let i = 1; i <= 7; i++) {
      expect((await callJson("POST", "/shows/sh1/songs/s1/performers", { headers: auth, body: { idol_id: `i${i}` } })).status).toBe(201);
    }
    const e = makeEnv({ DB: gateBatches(2) });
    const res = await Promise.all(
      ["i8", "i9"].map((i) => callJson("POST", "/shows/sh1/songs/s1/performers", { headers: auth, body: { idol_id: i }, env: e }))
    );
    expect(res.map((r) => r.status).sort()).toEqual([201, 422]);
    expect(await rows("SELECT idol_id FROM setlist_performer_prediction_votes WHERE user_id = ?", A)).toHaveLength(8);
    expect(await rows("SELECT idol_id FROM setlist_performer_predictions")).toHaveLength(8);
  });
});

describe("rate_limit.qnt の反例", () => {
  const ip = "198.51.100.7";
  const key = `community:${ip}`;
  const bucket = () => Math.floor(Date.now() / 1000 / 60);
  const favorite = (d: string, body: unknown = { song_id: "s1", value: true }) =>
    callJson("POST", "/favorites/toggle", { headers: { "CF-Connecting-IP": ip, "X-Device-Id": `dev-${d}` }, body });

  // 枠は 1 文で数えて判定するので、同時に来た要求が同じ残りを読んで両方とも通る順はもう無い。
  it("ipLimitHolds: 分の枠の残りが 1 回のとき、同時に来た 2 つの要求は片方だけ通る", async () => {
    const b = bucket();
    await exec("INSERT INTO api_rate_limits (ip, minute_bucket, count) VALUES (?, ?, 29)", key, b);
    const res = await Promise.all(["d1", "d2"].map((d) => favorite(d)));
    expect(res.map((r) => r.status).sort()).toEqual([200, 429]);
    expect(await row("SELECT count FROM api_rate_limits WHERE ip = ? AND minute_bucket = ?", key, b)).toEqual({ count: 30 });
  });

  it("ipCountAtRest: 処理が失敗した要求は、取った枠を返す (行が無ければ行も残さない)", async () => {
    expect((await favorite("d1", { song_id: "s1" })).status).toBe(400);
    expect(await rows("SELECT * FROM api_rate_limits WHERE ip = ?", key)).toEqual([]);
    const b = bucket();
    await exec("INSERT INTO api_rate_limits (ip, minute_bucket, count) VALUES (?, ?, 5)", key, b);
    expect((await favorite("d1", { song_id: "s1" })).status).toBe(400);
    expect(await row("SELECT count FROM api_rate_limits WHERE ip = ? AND minute_bucket = ?", key, b)).toEqual({ count: 5 });
    expect((await favorite("d1")).status).toBe(200);
    expect(await row("SELECT count FROM api_rate_limits WHERE ip = ? AND minute_bucket = ?", key, b)).toEqual({ count: 6 });
  });
});
