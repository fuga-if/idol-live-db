// quint/*.qnt のモデルが見つけた反例を、実装 (index.ts の入口) で同じ順に流して確かめる。
//
// 直した反例は、直したあとの正しい結果を期待する。直していない反例 (既知の制約) は、
// 今の結果を期待にして残す (直したら落ちるので、そのとき期待を書き換える)。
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

  // 既知の制約: 上限は書き込み前の SELECT で数えるので、同じ人の同時の投票はすり抜ける
  // (お題の投票と同じ。D1 の読み取りを増やさずには防げない。test/poll_votes_atomic.test.ts)。
  it("voteLimit (既知の制約): 2 票入れた人が別の曲へ同時に 2 票送ると、4 票入る (上限は 3)", async () => {
    await insertUser(A);
    const auth = await bearer(A);
    for (const s of ["s1", "s2"]) {
      expect((await callJson("POST", "/shows/sh1/predictions", { headers: auth, body: { song_id: s } })).status).toBe(201);
    }
    const e = makeEnv({ DB: gateBatches(2) });
    const res = await Promise.all(
      ["s3", "s4"].map((s) => callJson("POST", "/shows/sh1/predictions", { headers: auth, body: { song_id: s }, env: e }))
    );
    expect(res.map((r) => r.status)).toEqual([201, 201]);
    expect(await rows("SELECT song_id FROM setlist_prediction_votes WHERE user_id = ? ORDER BY song_id", A)).toHaveLength(4);
  });
});

describe("rate_limit.qnt の反例", () => {
  // 既知の制約: 枠は処理の前に読み、処理が成功してから +1 する (失敗した要求を数えないため)。
  // そのあいだに来た要求は同じ数を読むので、1 分の上限は「上限 + 同時に来た数 - 1」まで伸びうる。
  it("ipLimitHolds (既知の制約): 分の枠の残りが 1 回のとき、同時に来た 2 つの要求が両方とも通る", async () => {
    // 端末集計 (お気に入り) は community の枠 (1 分 30 回) を dry で見てから処理し、最後に +1 する。
    const ip = "198.51.100.7";
    const bucket = Math.floor(Date.now() / 1000 / 60);
    await exec("INSERT INTO api_rate_limits (ip, minute_bucket, count) VALUES (?, ?, 29)", `community:${ip}`, bucket);
    const e = makeEnv({ DB: gateBatches(2) });
    const res = await Promise.all(
      ["d1", "d2"].map((d) =>
        callJson("POST", "/favorites/toggle", { headers: { "CF-Connecting-IP": ip, "X-Device-Id": `dev-${d}` }, body: { song_id: "s1", value: true }, env: e })
      )
    );
    expect(res.map((r) => r.status)).toEqual([200, 200]);
    expect(await row("SELECT count FROM api_rate_limits WHERE ip = ? AND minute_bucket = ?", `community:${ip}`, bucket)).toEqual({ count: 31 });
  });
});
