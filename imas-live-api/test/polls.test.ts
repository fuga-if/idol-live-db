// みんなの投票 (お題) の特性テスト。ローカル D1 で index.ts の入口から通す。
//
// ⚠️ 投票の read-modify-write の原子性と、本文を検証する前に枠を消費する順序は P2-16 で直すので、
//    ここでは固定しない (test/poll_votes_atomic.test.ts が直した後の挙動を固定する)。

import { describe, expect, it } from "vitest";
import { bearer, callJson, makeEnv } from "./support/worker";
import { exec, insertUser, row, rows } from "./support/d1";

const OWNER = "001094.poll-owner";
const VOTER = "001094.poll-voter";
const ADMIN = "001094.poll-admin";

// is_own_poll (呼び出した人のお題か) は Q-10 で足した。created_by はアプリの移行後に消す。
const POLL_KEYS = [
  "candidate_scope", "category", "created_at", "created_by", "description", "ends_at", "entry_count", "hide_interim", "id",
  "is_own_poll", "reveal_on_vote", "scope_brand_ids", "scope_entity_ids", "status", "subject_id", "subject_type",
  "target_type", "title", "total_votes",
];

/** お題を直接入れる。ends_at は SQLite の datetime 修飾子 ("+1 day" 等)。 */
async function insertPoll(
  id: string,
  opts: { endsIn?: string; status?: string; scope?: string; entities?: string[]; createdBy?: string } = {}
) {
  await exec(
    `INSERT INTO polls (id, title, description, target_type, created_by, ends_at, status,
                        candidate_scope, scope_entity_ids)
     VALUES (?, ?, NULL, 'song', ?, datetime('now', ?), ?, ?, ?)`,
    id,
    `title-${id}`,
    opts.createdBy ?? OWNER,
    opts.endsIn ?? "+1 day",
    opts.status ?? "active",
    opts.scope ?? "all",
    opts.entities ? JSON.stringify(opts.entities) : null
  );
}

async function vote(pollId: string, entityId: string, uid = VOTER) {
  return callJson("POST", `/polls/${pollId}/votes`, { headers: await bearer(uid), body: { entity_id: entityId } });
}

describe("POST /polls (お題の作成)", () => {
  it("未ログインは 401、BAN は 403", async () => {
    expect((await callJson("POST", "/polls", { body: { title: "x" } })).status).toBe(401);
    await insertUser(OWNER, { isBanned: true });
    const res = await callJson("POST", "/polls", { headers: await bearer(OWNER), body: { title: "x" } });
    expect(res.status).toBe(403);
    expect(res.body).toEqual({ error: "Banned" });
  });

  it("本文を検証する", async () => {
    await insertUser(OWNER);
    const cases: Array<[unknown, string]> = [
      ["{", "invalid JSON body"],
      [{ target_type: "song" }, "title is required"],
      [{ title: "  ", target_type: "song" }, "title is required"],
      [{ title: "t".repeat(81), target_type: "song" }, "title must be 80 characters or less"],
      [{ title: "ok", description: 1, target_type: "song" }, "description must be 280 characters or less"],
      [{ title: "ok", target_type: "album" },
        "target_type must be 'song', 'idol', 'unit', 'pair', 'event', 'show', or 'performance'"],
      [{ title: "ok", target_type: "song", candidate_scope: "x" }, "candidate_scope must be 'all', 'brand', or 'manual'"],
      [{ title: "ok", target_type: "song", candidate_scope: "manual", scope_entity_ids: ["a"] },
        "scope_entity_ids must contain at least 2 entries"],
      [{ title: "ok", target_type: "song", candidate_scope: "manual", scope_entity_ids: ["a", "a"] },
        "scope_entity_ids contains duplicates"],
      [{ title: "ok", target_type: "song", candidate_scope: "brand", scope_brand_ids: ["nope"] },
        "scope_brand_ids contains unknown id"],
    ];
    const env = makeEnv();
    for (const [body, message] of cases) {
      // 作成は 1 日 5 件の枠を先に消費するので、ケースごとに枠を戻す。
      await exec("DELETE FROM rate_limits");
      const res = await callJson("POST", "/polls", { headers: await bearer(OWNER), body, env });
      expect(res.status, JSON.stringify(body)).toBe(400);
      expect(res.body).toEqual({ error: message });
    }
  });

  it("201 で作ったお題を返す。締切は日数 (1〜30、既定 14) のあとの朝 4 時", async () => {
    await insertUser(OWNER);
    const res = await callJson("POST", "/polls", {
      headers: await bearer(OWNER),
      body: { title: "  好きな曲  ", description: "説明", target_type: "idol", days: 99,
              candidate_scope: "manual", scope_entity_ids: ["b", "a"] },
    });
    expect(res.status).toBe(201);
    expect(Object.keys(res.body).sort()).toEqual(POLL_KEYS);
    expect(res.body).toMatchObject({
      title: "好きな曲", description: "説明", target_type: "idol", created_by: OWNER, is_own_poll: true, status: "active",
      candidate_scope: "manual", scope_brand_ids: null, scope_entity_ids: ["b", "a"],
      total_votes: 0, entry_count: 0,
    });
    expect(res.body.ends_at - res.body.created_at).toBeGreaterThanOrEqual(30 * 86400 - 5);
    expect(res.body.ends_at - res.body.created_at).toBeLessThanOrEqual(31 * 86400 + 5);
    // 日本時間の 4:00 ちょうど (UTC の 19:00)。
    expect(res.body.ends_at % 86400).toBe(19 * 3600);
  });

  it("brand スコープは D1 の brands に在る id だけ受け付ける (重複は畳む)", async () => {
    await insertUser(OWNER);
    await exec("INSERT INTO brands (id, name, short_name, sort_order) VALUES ('765', '765', '765', 1)");
    const res = await callJson("POST", "/polls", {
      headers: await bearer(OWNER),
      body: { title: "ok", target_type: "song", candidate_scope: "brand", scope_brand_ids: ["765", "765"] },
    });
    expect(res.status).toBe(201);
    expect(res.body.scope_brand_ids).toEqual(["765"]);
  });

  it("1 日 5 件まで。6 件目は 429 と使用量", async () => {
    await insertUser(OWNER);
    for (let i = 0; i < 5; i++) {
      const res = await callJson("POST", "/polls", {
        headers: await bearer(OWNER), body: { title: `p${i}`, target_type: "song" },
      });
      expect(res.status).toBe(201);
    }
    const res = await callJson("POST", "/polls", {
      headers: await bearer(OWNER), body: { title: "p5", target_type: "song" },
    });
    expect(res.status).toBe(429);
    expect(res.body).toMatchObject({ error: "rate_limit_exceeded", limit: 5, used: 6 });
    expect(Number(res.res.headers.get("Retry-After"))).toBeGreaterThan(0);
  });
});

describe("GET /polls/quota (今日あと何件作れるか)", () => {
  it("未ログインは 401。作るたびに減り、使い切ると 0 (429 で弾いた分も 0 のまま)。読むだけでは減らない", async () => {
    expect((await callJson("GET", "/polls/quota")).status).toBe(401);
    await insertUser(OWNER);
    const quota = async () => (await callJson("GET", "/polls/quota", { headers: await bearer(OWNER) })).body;

    const first = await quota();
    expect(first).toMatchObject({ used: 0, limit: 5, remaining: 5 });
    expect(new Date(first.reset_at).getUTCHours()).toBe(0);
    expect((await quota()).remaining).toBe(5);

    for (let i = 0; i < 2; i++) {
      await callJson("POST", "/polls", { headers: await bearer(OWNER), body: { title: `q${i}`, target_type: "song" } });
    }
    expect(await quota()).toMatchObject({ used: 2, remaining: 3 });

    for (let i = 2; i < 6; i++) {
      await callJson("POST", "/polls", { headers: await bearer(OWNER), body: { title: `q${i}`, target_type: "song" } });
    }
    expect(await quota()).toMatchObject({ used: 6, limit: 5, remaining: 0 });
  });
});

describe("GET /polls と GET /polls/:id", () => {
  it("一覧: 開催中は締切の近い順、past は終了したもの。自分の票数と 1 位を載せる", async () => {
    await insertPoll("later", { endsIn: "+3 days" });
    await insertPoll("sooner", { endsIn: "+1 day" });
    await insertPoll("ended", { endsIn: "-1 day" });
    await insertPoll("removed", { status: "removed" });
    await insertUser(VOTER);
    await insertUser("001094.other");
    await vote("sooner", "s1");
    await vote("sooner", "s2");
    await vote("sooner", "s2", "001094.other");

    const res = await callJson("GET", "/polls", { headers: await bearer(VOTER) });
    expect(res.status).toBe(200);
    expect(res.res.headers.get("Cache-Control")).toBeNull();
    expect(res.body.map((p: any) => p.id)).toEqual(["sooner", "later"]);
    expect(Object.keys(res.body[0]).sort()).toEqual(
      [...POLL_KEYS, "my_first_entity_id", "my_vote_count", "recent_voters", "reported_by_me", "top_entity_id", "top_vote_count"].sort()
    );
    expect(res.body[0]).toMatchObject({ total_votes: 3, entry_count: 2, my_vote_count: 2, top_entity_id: "s2", top_vote_count: 2 });
    expect(res.body[1]).toMatchObject({ total_votes: 0, entry_count: 0, my_vote_count: 0, top_entity_id: null, top_vote_count: null });

    const past = await callJson("GET", "/polls?status=past");
    expect(past.body.map((p: any) => p.id)).toEqual(["ended"]);

    // 共通部分は使い回すが、自分の票数・自分のお題かは呼んだ人ごとに変わる。
    const anon = await callJson("GET", "/polls");
    expect(anon.body[0]).toMatchObject({ id: "sooner", total_votes: 3, my_vote_count: 0, is_own_poll: false });
    const owner = await callJson("GET", "/polls", { headers: await bearer(OWNER) });
    expect(owner.body[0]).toMatchObject({ id: "sooner", my_vote_count: 0, is_own_poll: true });
    const other = await callJson("GET", "/polls", { headers: await bearer("001094.other") });
    expect(other.body[0]).toMatchObject({ my_vote_count: 1, is_own_poll: false });
  });

  it("months と month: 終了したお題を日本時間の月ごとに数え、月を指定するとその月だけ返す", async () => {
    const at = (id: string, endsAt: string, status = "active") =>
      exec(
        `INSERT INTO polls (id, title, description, target_type, created_by, ends_at, status, candidate_scope)
         VALUES (?, ?, NULL, 'song', ?, ?, ?, 'all')`,
        id, `title-${id}`, OWNER, endsAt, status
      );
    await at("aug-late", "2026-08-31 14:30:00"); // 日本時間 8/31 23:30
    await at("sep-early", "2026-08-31 15:30:00"); // 日本時間 9/1 0:30
    await at("sep-mid", "2026-09-15 03:00:00");
    await at("sep-removed", "2026-09-16 03:00:00", "removed");
    await insertPoll("open", { endsIn: "+1 day" });

    const months = await callJson("GET", "/polls/months");
    expect(months.status).toBe(200);
    expect(months.body).toEqual([
      { month: "2026-09", label: "2026.09", count: 2 },
      { month: "2026-08", label: "2026.08", count: 1 },
    ]);

    const sep = await callJson("GET", "/polls?status=past&month=2026-09");
    expect(sep.body.map((p: any) => p.id)).toEqual(["sep-mid", "sep-early"]);
    const aug = await callJson("GET", "/polls?status=past&month=2026-08");
    expect(aug.body.map((p: any) => p.id)).toEqual(["aug-late"]);

    expect((await callJson("GET", "/polls?status=past&month=2026-9")).status).toBe(400);
  });

  it("ログイン中でも 100 件ある月を読める (D1 の値の数の上限 100 を超えない)", async () => {
    await insertUser(VOTER);
    for (let i = 0; i < 100; i++) {
      await exec(
        `INSERT INTO polls (id, title, description, target_type, created_by, ends_at, status, candidate_scope)
         VALUES (?, ?, NULL, 'song', ?, ?, 'active', 'all')`,
        `p${String(i).padStart(3, "0")}`,
        `t${i}`,
        OWNER,
        `2026-09-10 0${i % 10}:${String(i % 60).padStart(2, "0")}:00`
      );
    }
    await exec(`INSERT INTO poll_votes (poll_id, user_id, entity_id) VALUES ('p042', ?, 's1')`, VOTER);
    const res = await callJson("GET", "/polls?status=past&month=2026-09&kinds=v2", { headers: await bearer(VOTER) });
    expect(res.status).toBe(200);
    expect(res.body).toHaveLength(100);
    expect(res.body.find((p: any) => p.id === "p042").my_vote_count).toBe(1);
    expect(res.body.find((p: any) => p.id === "p041").my_vote_count).toBe(0);
  });

  it("sort と order: 締切・作った日時・票数で並べ、向きを変えられる。省略時は今までと同じ", async () => {
    const at = (id: string, createdAgo: string, endsIn: string) =>
      exec(
        `INSERT INTO polls (id, title, description, target_type, created_by, created_at, ends_at, status, candidate_scope)
         VALUES (?, ?, NULL, 'song', ?, datetime('now', ?), datetime('now', ?), 'active', 'all')`,
        id, `title-${id}`, OWNER, createdAgo, endsIn
      );
    // 締切: soon < mid < late / 作った日時: late が新しい、soon が古い / 票: mid 3 > late 1 > soon 0
    await at("soon", "-3 days", "+1 day");
    await at("mid", "-2 days", "+3 days");
    await at("late", "-1 day", "+5 days");
    await at("gone", "-9 days", "-1 day");
    await insertUser(VOTER);
    await insertUser("001094.other");
    await vote("mid", "s1");
    await vote("mid", "s2");
    await vote("mid", "s1", "001094.other");
    await vote("late", "s1");
    const ids = async (query: string) => (await callJson("GET", `/polls${query}`)).body.map((p: any) => p.id);

    expect(await ids("")).toEqual(["soon", "mid", "late"]);
    expect(await ids("?sort=ends&order=desc")).toEqual(["late", "mid", "soon"]);
    // 作った日時・票数は向きを省くと新しい順・多い順。
    expect(await ids("?sort=created")).toEqual(["late", "mid", "soon"]);
    expect(await ids("?sort=created&order=asc")).toEqual(["soon", "mid", "late"]);
    expect(await ids("?sort=votes")).toEqual(["mid", "late", "soon"]);
    expect(await ids("?sort=votes&order=asc")).toEqual(["soon", "late", "mid"]);
    // 票数順でも offset で続きを読める (並べてからページを切る)。
    expect(await ids("?sort=votes&limit=1&offset=1")).toEqual(["late"]);
    // 知らない軸は締切に倒す。終了したお題は並べ替えても混ざらない。
    expect(await ids("?sort=nope")).toEqual(["soon", "mid", "late"]);
    expect(await ids("?status=past&sort=votes")).toEqual(["gone"]);
  });

  it("sort=hot: 直近 48 時間にはじめて投票した人数を票の合計で割り引いて並べる。人数は hot のときだけ返す", async () => {
    for (const id of ["tiny", "rising", "steady", "quiet"]) await insertPoll(id, { endsIn: "+5 days" });
    await insertPoll("gone", { endsIn: "-1 day" });
    const cast = async (pollId: string, from: number, count: number, ago: string, entity = "s1") => {
      for (let i = from; i < from + count; i++) {
        await exec(
          "INSERT INTO poll_votes (poll_id, entity_id, user_id, voted_at) VALUES (?, ?, ?, datetime('now', ?))",
          pollId, entity, `001094.hot-${i}`, ago
        );
      }
    };
    const total = (pollId: string, votes: number) =>
      exec("INSERT INTO poll_entries (poll_id, entity_id, vote_count) VALUES (?, 's1', ?)", pollId, votes);
    await cast("tiny", 0, 3, "-1 hour"); // 1 人が 3 人に増えただけ: 3 / √(3+30)
    await total("tiny", 3);
    await cast("rising", 0, 8, "-5 days"); // 8 人が 20 人に: 12 / √(20+30)
    await cast("rising", 8, 12, "-2 hours");
    await total("rising", 20);
    await cast("steady", 0, 30, "-5 days"); // 前から投票していた人が票を足しても人数に入れない
    await cast("steady", 0, 25, "-1 hour", "s2");
    await total("steady", 55);
    const list = async (query: string) => (await callJson("GET", `/polls${query}`)).body;

    const hot = await list("?sort=hot");
    expect(hot.map((p: any) => [p.id, p.recent_voters])).toEqual([["rising", 12], ["tiny", 3], ["steady", 0], ["quiet", 0]]);
    expect((await list("?sort=hot&limit=1&offset=1")).map((p: any) => p.id)).toEqual(["tiny"]);
    expect((await list("?sort=votes")).map((p: any) => p.recent_voters)).toEqual([null, null, null, null]);
    // 終了したお題には急上昇が無いので締切に倒す。
    expect((await list("?status=past&sort=hot")).map((p: any) => [p.id, p.recent_voters])).toEqual([["gone", null]]);
  });

  it("my_first_entity_id: 自分が最初に入れた候補を本人にだけ返す", async () => {
    await insertPoll("p1");
    await exec("UPDATE polls SET hide_interim = 1 WHERE id = 'p1'");
    await insertUser(VOTER);
    await insertUser("001094.other");
    await exec("INSERT INTO poll_votes (poll_id, entity_id, user_id, voted_at) VALUES ('p1', 'b', ?, datetime('now', '-2 hours'))", VOTER);
    await exec("INSERT INTO poll_votes (poll_id, entity_id, user_id, voted_at) VALUES ('p1', 'a', ?, datetime('now', '-1 hour'))", VOTER);
    const first = async (uid?: string) => {
      const res = await callJson("GET", "/polls?kinds=v2", uid ? { headers: await bearer(uid) } : {});
      return [res.body[0].my_first_entity_id, res.body[0].my_vote_count, res.body[0].top_entity_id];
    };
    expect(await first(VOTER)).toEqual(["b", 2, null]);
    expect(await first("001094.other")).toEqual([null, 0, null]);
    expect(await first()).toEqual([null, 0, null]);
  });

  it("counts: 開催中と終了のお題を数える (削除したお題は数えない)", async () => {
    await insertPoll("open1", { endsIn: "+1 day" });
    await insertPoll("open2", { endsIn: "+2 days" });
    await insertPoll("ended", { endsIn: "-1 day" });
    await insertPoll("removed", { status: "removed" });

    const res = await callJson("GET", "/polls/counts");
    expect(res.status).toBe(200);
    expect(res.body).toEqual({ active: 2, past: 1 });
  });

  it("is_own_poll: 呼び出した人が作ったお題だけ true。未ログインはすべて false", async () => {
    await insertPoll("mine", { createdBy: VOTER });
    await insertPoll("theirs");
    const mine = await callJson("GET", "/polls", { headers: await bearer(VOTER) });
    expect(Object.fromEntries(mine.body.map((p: any) => [p.id, p.is_own_poll]))).toEqual({ mine: true, theirs: false });
    const anon = await callJson("GET", "/polls?anon=1");
    expect(anon.body.map((p: any) => p.is_own_poll)).toEqual([false, false]);

    expect((await callJson("GET", "/polls/mine", { headers: await bearer(VOTER) })).body.poll.is_own_poll).toBe(true);
    expect((await callJson("GET", "/polls/mine", { headers: await bearer(OWNER) })).body.poll.is_own_poll).toBe(false);
    expect((await callJson("GET", "/polls/mine")).body.poll.is_own_poll).toBe(false);
  });

  it("詳細: 候補を票数順で返し、自分が入れた候補に印を付ける。manual は 0 票の候補も並べる", async () => {
    await insertPoll("m", { scope: "manual", entities: ["s1", "s2", "s3"] });
    await insertUser(VOTER);
    await insertUser("001094.other");
    await vote("m", "s2");
    await vote("m", "s2", "001094.other");
    await vote("m", "s1", "001094.other");

    const res = await callJson("GET", "/polls/m", { headers: await bearer(VOTER) });
    expect(res.status).toBe(200);
    expect(Object.keys(res.body).sort()).toEqual(["entries", "my_vote_count", "poll"]);
    expect(Object.keys(res.body.poll).sort()).toEqual([...POLL_KEYS, "reported_by_me", "my_rating"].sort());
    expect(res.body.poll).toMatchObject({ total_votes: 3, entry_count: 2, scope_entity_ids: ["s1", "s2", "s3"] });
    expect(res.body.entries).toEqual([
      { entity_id: "s2", vote_count: 2, has_user_voted: true },
      { entity_id: "s1", vote_count: 1, has_user_voted: false },
      { entity_id: "s3", vote_count: 0, has_user_voted: false },
    ]);
    expect(res.body.my_vote_count).toBe(1);

    expect((await callJson("GET", "/polls/none")).body).toEqual({ error: "Poll not found" });
  });
});

describe("POST /polls/:id/votes と DELETE /polls/:id/votes/:entityId", () => {
  it("未ログインは 401。無いお題は 404、終了・削除は 409、候補外は 422", async () => {
    await insertUser(VOTER);
    expect((await callJson("POST", "/polls/p/votes", { body: { entity_id: "s1" } })).status).toBe(401);
    expect((await vote("none", "s1")).body).toEqual({ error: "Poll not found" });

    await insertPoll("removed", { status: "removed" });
    const removed = await vote("removed", "s1");
    expect(removed.status).toBe(409);
    expect(removed.body).toEqual({ error: "Poll is not active" });

    await insertPoll("ended", { endsIn: "-1 minute" });
    const ended = await vote("ended", "s1");
    expect(ended.status).toBe(409);
    expect(ended.body).toEqual({ error: "Poll has ended" });

    await insertPoll("m", { scope: "manual", entities: ["s1", "s2"] });
    const outside = await vote("m", "s9");
    expect(outside.status).toBe(422);
    expect(outside.body).toEqual({ error: "entity_id is not in poll candidates" });
  });

  it("entity_id を検証する", async () => {
    await insertUser(VOTER);
    await insertPoll("p");
    const res = await callJson("POST", "/polls/p/votes", { headers: await bearer(VOTER), body: {} });
    expect(res.status).toBe(400);
    expect(res.body).toEqual({ error: "entity_id is required" });
  });

  it("投票は 201 で票数と自分の票数。同じ候補への再投票は 200 で数を変えない。1 人 3 票まで", async () => {
    await insertUser(VOTER);
    await insertUser("001094.other");
    await insertPoll("p");
    const first = await vote("p", "s1");
    expect(first.status).toBe(201);
    expect(first.body).toEqual({ entity_id: "s1", vote_count: 1, my_vote_count: 1 });

    const again = await vote("p", "s1");
    expect(again.status).toBe(200);
    expect(again.body).toEqual({ entity_id: "s1", vote_count: 1, my_vote_count: 1 });

    expect((await vote("p", "s1", "001094.other")).body).toEqual({ entity_id: "s1", vote_count: 2, my_vote_count: 1 });
    expect((await vote("p", "s2")).status).toBe(201);
    expect((await vote("p", "s3")).body).toEqual({ entity_id: "s3", vote_count: 1, my_vote_count: 3 });

    const fourth = await vote("p", "s4");
    expect(fourth.status).toBe(409);
    expect(fourth.body).toEqual({ error: "vote limit" });
    expect(await row("SELECT first_voted_by FROM poll_entries WHERE poll_id = 'p' AND entity_id = 's1'"))
      .toEqual({ first_voted_by: VOTER });
  });

  it("取り消しは票数と自分の票数を返し、0 票の候補は消える。入れていなければそのままの数を返す", async () => {
    await insertUser(VOTER);
    await insertUser("001094.other");
    await insertPoll("p");
    await vote("p", "s1");
    await vote("p", "s1", "001094.other");
    await vote("p", "s2");

    const auth = await bearer(VOTER);
    expect((await callJson("DELETE", "/polls/p/votes/s9", { headers: auth })).body)
      .toEqual({ entity_id: "s9", vote_count: 0, my_vote_count: 2 });

    const res = await callJson("DELETE", "/polls/p/votes/s1", { headers: auth });
    expect(res.status).toBe(200);
    expect(res.body).toEqual({ entity_id: "s1", vote_count: 1, my_vote_count: 1 });

    expect((await callJson("DELETE", "/polls/p/votes/s2", { headers: auth })).body)
      .toEqual({ entity_id: "s2", vote_count: 0, my_vote_count: 0 });
    expect(await rows("SELECT entity_id FROM poll_entries WHERE poll_id = 'p'")).toEqual([{ entity_id: "s1" }]);

    expect((await callJson("DELETE", "/polls/p/votes/s1")).status).toBe(401);
  });
});

describe("DELETE /polls/:id", () => {
  it("作成者か admin だけが removed にできる", async () => {
    await insertPoll("p");
    expect((await callJson("DELETE", "/polls/p")).status).toBe(401);
    expect((await callJson("DELETE", "/polls/none", { headers: await bearer(OWNER) })).status).toBe(404);

    const other = await callJson("DELETE", "/polls/p", { headers: await bearer(VOTER) });
    expect(other.status).toBe(403);
    expect(other.body).toEqual({ error: "Forbidden" });

    const res = await callJson("DELETE", "/polls/p", { headers: await bearer(OWNER) });
    expect(res.status).toBe(200);
    expect(res.body).toEqual({ id: "p", status: "removed" });

    await insertPoll("q");
    const admin = await callJson("DELETE", "/polls/q", {
      headers: await bearer(ADMIN), env: makeEnv({ ADMIN_USER_IDS: ADMIN }),
    });
    expect(admin.body).toEqual({ id: "q", status: "removed" });
  });

  it("消したお題の詳細は運営にだけ見え、未ログイン・ほかの人・立てた本人には 404", async () => {
    await insertPoll("gone", { status: "removed" });
    expect((await callJson("GET", "/polls/gone?kinds=v2")).status).toBe(404);
    expect((await callJson("GET", "/polls/gone?kinds=v2", { headers: await bearer(VOTER) })).status).toBe(404);
    expect((await callJson("GET", "/polls/gone?kinds=v2", { headers: await bearer(OWNER) })).status).toBe(404);
    const admin = await callJson("GET", "/polls/gone?kinds=v2", {
      headers: await bearer(ADMIN), env: makeEnv({ ADMIN_USER_IDS: ADMIN }),
    });
    expect(admin.status).toBe(200);
    expect(admin.body.poll.status).toBe("removed");
  });
});

describe("GET /polls/results と GET /polls/achievements/:entityId", () => {
  async function seedEnded() {
    await insertPoll("old", { endsIn: "-3 days" });
    await insertPoll("new", { endsIn: "-1 day" });
    await insertPoll("open", { endsIn: "+1 day" });
    await exec(
      `INSERT INTO poll_entries (poll_id, entity_id, vote_count) VALUES
         ('old', 's1', 5), ('old', 's2', 7),
         ('new', 's1', 4), ('new', 's3', 4), ('new', 's4', 1),
         ('open', 's1', 9)`
    );
  }

  it("results: 終了したお題の 1 位を新しい順に。同点は 1 件だけ。公開キャッシュ", async () => {
    await seedEnded();
    const res = await callJson("GET", "/polls/results");
    expect(res.status).toBe(200);
    expect(res.res.headers.get("Cache-Control")).toBe("public, max-age=300");
    expect(res.body.map((r: any) => [r.poll_id, r.vote_count])).toEqual([["new", 4], ["old", 7]]);
    expect(Object.keys(res.body[0]).sort()).toEqual(
      ["ends_at", "entity_id", "poll_id", "target_type", "title", "vote_count"]
    );
    expect(res.body[1].entity_id).toBe("s2");
  });

  it("achievements: その候補が終了したお題で取った 3 位以内。公開キャッシュ", async () => {
    await seedEnded();
    const res = await callJson("GET", "/polls/achievements/s1");
    expect(res.status).toBe(200);
    expect(res.res.headers.get("Cache-Control")).toBe("public, max-age=300");
    expect(res.body.map((r: any) => [r.poll_id, r.rnk])).toEqual([["new", 1], ["old", 2]]);
    expect(Object.keys(res.body[0]).sort()).toEqual(
      ["ends_at", "poll_id", "rnk", "target_type", "title", "vote_count"]
    );
  });
});
