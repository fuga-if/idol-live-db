// みんなの投票 v2 (docs/POLLS-V2.md §3) のテスト。種類・主役・順位を伏せる・投票者の属性・区分の集計。

import { describe, expect, it } from "vitest";
import { bearer, callJson, makeEnv } from "./support/worker";
import { env } from "cloudflare:test";
import { exec, insertUser, row, rows } from "./support/d1";
import { readPollSegments } from "../src/poll_segments";

async function seedBrands() {
  await exec("INSERT OR IGNORE INTO brands (id, name, short_name, sort_order) VALUES ('283', '283', 'S', 1), ('765', '765', 'M', 2)");
}

const OWNER = "001094.v2-owner";
const VOTER = "001094.v2-voter";

async function insertPoll(
  id: string,
  opts: {
    type?: string; endsIn?: string; subject?: [string, string]; hide?: boolean; status?: string;
  } = {}
) {
  await exec(
    `INSERT INTO polls (id, title, description, target_type, created_by, ends_at, status,
                        subject_type, subject_id, hide_interim)
     VALUES (?, ?, NULL, ?, ?, datetime('now', ?), ?, ?, ?, ?)`,
    id, `title-${id}`, opts.type ?? "song", OWNER, opts.endsIn ?? "+1 day", opts.status ?? "active",
    opts.subject?.[0] ?? null, opts.subject?.[1] ?? null, opts.hide ? 1 : 0
  );
}

async function vote(pollId: string, entityId: string, uid = VOTER, attrs?: unknown) {
  return callJson("POST", `/polls/${pollId}/votes`, {
    headers: await bearer(uid), body: attrs === undefined ? { entity_id: entityId } : { entity_id: entityId, attrs },
  });
}

describe("kinds=v2 による絞り込み", () => {
  async function seed() {
    await insertPoll("legacy");
    await insertPoll("legacy-subject", { type: "idol", subject: ["idol", "i1"] });
    await insertPoll("pair", { type: "pair" });
    await insertPoll("hidden", { hide: true });
    await insertPoll("show", { type: "show" });
  }

  it("一覧: kinds が無ければ旧 3 種かつ伏せないお題だけ。kinds=v2 なら全部。キャッシュは別", async () => {
    await seed();
    const old = await callJson("GET", "/polls");
    expect(old.body.map((p: any) => p.id).sort()).toEqual(["legacy", "legacy-subject"]);
    const v2 = await callJson("GET", "/polls?kinds=v2");
    expect(v2.body.map((p: any) => p.id).sort()).toEqual(["hidden", "legacy", "legacy-subject", "pair", "show"]);
    // 先に v2 を読んでも旧は旧のまま (キーに kinds が入る)。
    expect((await callJson("GET", "/polls")).body).toHaveLength(2);
    const subj = v2.body.find((p: any) => p.id === "legacy-subject");
    expect(subj).toMatchObject({ subject_type: "idol", subject_id: "i1", hide_interim: false });
    expect(v2.body.find((p: any) => p.id === "hidden").hide_interim).toBe(true);
  });

  it("results と achievements も kinds が無ければ旧 3 種だけ", async () => {
    await insertPoll("a", { endsIn: "-2 days" });
    await insertPoll("b", { type: "pair", endsIn: "-1 day" });
    await exec("INSERT INTO poll_entries (poll_id, entity_id, vote_count) VALUES ('a', 'x', 3), ('b', 'x', 5)");
    expect((await callJson("GET", "/polls/results")).body.map((r: any) => r.poll_id)).toEqual(["a"]);
    expect((await callJson("GET", "/polls/results?kinds=v2")).body.map((r: any) => r.poll_id)).toEqual(["b", "a"]);
    expect((await callJson("GET", "/polls/achievements/x")).body.map((r: any) => r.poll_id)).toEqual(["a"]);
    expect((await callJson("GET", "/polls/achievements/x?kinds=v2")).body.map((r: any) => r.poll_id)).toEqual(["b", "a"]);
  });
});

describe("順位を伏せる (hide_interim)", () => {
  it("開催中は一覧の 1 位を出さず、詳細は票数 0・entity_id 昇順 + votes_hidden。締切後は出す", async () => {
    await insertPoll("h", { hide: true });
    await insertUser(VOTER);
    await insertUser("001094.v2-other");
    await vote("h", "s2");
    await vote("h", "s2", "001094.v2-other");
    await vote("h", "s1");

    const list = await callJson("GET", "/polls?kinds=v2", { headers: await bearer(VOTER) });
    expect(list.body[0]).toMatchObject({ id: "h", total_votes: 3, top_entity_id: null, top_vote_count: null, my_vote_count: 2, entry_count: null });

    // 投票の応答も 0 票 (他人の票を漏らさない)。未投票の取消も 0。
    await insertUser("001094.v2-third");
    await insertUser("001094.v2-fourth");
    expect((await vote("h", "s2", "001094.v2-third")).body.vote_count).toBe(0);
    expect((await vote("h", "s2", "001094.v2-third")).body.vote_count).toBe(0); // 再投票 200
    const del = await callJson("DELETE", "/polls/h/votes/s2", { headers: await bearer("001094.v2-fourth") });
    expect(del.body.vote_count).toBe(0);
    expect((await callJson("DELETE", "/polls/h/votes/s2", { headers: await bearer("001094.v2-third") })).body.vote_count).toBe(0);
    await vote("h", "s2", "001094.v2-third");

    // kinds=v2 が無い旧アプリには、開催中で伏せたお題の詳細も見せない。
    expect((await callJson("GET", "/polls/h")).status).toBe(404);
    const detail = await callJson("GET", "/polls/h?kinds=v2", { headers: await bearer(VOTER) });
    expect(detail.body.votes_hidden).toBe(true);
    expect(detail.body.poll).toMatchObject({ hide_interim: true, total_votes: 4, entry_count: null });
    expect(detail.body.entries).toEqual([
      { entity_id: "s1", vote_count: 0, has_user_voted: true },
      { entity_id: "s2", vote_count: 0, has_user_voted: true },
    ]);

    await exec("UPDATE polls SET ends_at = datetime('now', '-1 minute') WHERE id = 'h'");
    const ended = await callJson("GET", "/polls/h?kinds=v2");
    expect(ended.body.votes_hidden).toBeUndefined();
    expect(ended.body.entries[0]).toMatchObject({ entity_id: "s2", vote_count: 3 });
  });
});

describe("投票したら順位が見える (reveal_on_vote)", () => {
  const OTHER = "001094.v2-other";
  const read = async (query: string, uid?: string) =>
    callJson("GET", `/polls/r?${query}`, uid ? { headers: await bearer(uid) } : {});

  async function seed() {
    await insertPoll("r", { hide: true });
    await exec("UPDATE polls SET reveal_on_vote = 1 WHERE id = 'r'");
    for (const uid of [VOTER, OTHER, OWNER]) await insertUser(uid);
    await vote("r", "s2", OTHER);
    await vote("r", "s1", OTHER);
  }

  it("投票した人の reveal=voted にだけ票数と順位を返し、全部取り消すとまた伏せる", async () => {
    await seed();
    const before = await read("kinds=v2&reveal=voted", VOTER);
    expect(before.body.votes_hidden).toBe(true);
    expect(before.body.poll).toMatchObject({ hide_interim: true, reveal_on_vote: true, entry_count: null });
    expect(before.body.entries.map((e: any) => e.vote_count)).toEqual([0, 0]);

    // 票の応答は 0 のまま (票数は詳細を読み直して受け取る)。
    expect((await vote("r", "s2")).body).toMatchObject({ vote_count: 0, my_vote_count: 1 });
    const after = await read("kinds=v2&reveal=voted", VOTER);
    expect(after.body.votes_hidden).toBeUndefined();
    expect(after.body.poll.entry_count).toBe(2);
    expect(after.body.entries).toEqual([
      { entity_id: "s2", vote_count: 2, has_user_voted: true },
      { entity_id: "s1", vote_count: 1, has_user_voted: false },
    ]);

    await callJson("DELETE", "/polls/r/votes/s2", { headers: await bearer(VOTER) });
    const undone = await read("kinds=v2&reveal=voted", VOTER);
    expect(undone.body.votes_hidden).toBe(true);
    expect(undone.body.entries.map((e: any) => e.vote_count)).toEqual([0, 0]);
  });

  it("未ログイン・立てた本人・reveal の無い古いアプリ・一覧には漏らさない", async () => {
    await seed();
    for (const res of [
      await read("kinds=v2&reveal=voted"),
      await read("kinds=v2&reveal=voted", OWNER),
      await read("kinds=v2", OTHER),
    ]) {
      expect(res.body.votes_hidden).toBe(true);
      expect(res.body.entries.map((e: any) => e.vote_count)).toEqual([0, 0]);
    }
    expect((await read("reveal=voted", OTHER)).status).toBe(404);
    const list = await callJson("GET", "/polls?kinds=v2", { headers: await bearer(OTHER) });
    expect(list.body[0]).toMatchObject({ reveal_on_vote: true, top_entity_id: null, top_vote_count: null, entry_count: null });
  });

  it("締切まで伏せるお題は、投票した人が reveal=voted を付けても伏せたまま", async () => {
    await seed();
    await exec("UPDATE polls SET reveal_on_vote = 0 WHERE id = 'r'");
    expect((await read("kinds=v2&reveal=voted", OTHER)).body.votes_hidden).toBe(true);
  });

  it("締切後は誰にでも見える", async () => {
    await seed();
    await exec("UPDATE polls SET ends_at = datetime('now', '-1 minute') WHERE id = 'r'");
    const ended = await read("kinds=v2");
    expect(ended.body.votes_hidden).toBeUndefined();
    expect(ended.body.entries.map((e: any) => e.vote_count)).toEqual([1, 1]);
  });
});

describe("POST /polls (v2)", () => {
  const create = async (body: unknown) => {
    await exec("DELETE FROM rate_limits");
    return callJson("POST", "/polls", { headers: await bearer(OWNER), body });
  };

  it("新しい 4 種と主役・順位を伏せるを受け、応答に 3 キーを載せる", async () => {
    await insertUser(OWNER);
    const res = await create({ title: "t", target_type: "pair", subject_type: "unit", subject_id: "u1", hide_interim: true });
    expect(res.status).toBe(201);
    expect(res.body).toMatchObject({ target_type: "pair", subject_type: "unit", subject_id: "u1", hide_interim: true });
    for (const t of ["event", "show", "performance"]) expect((await create({ title: "t", target_type: t })).status).toBe(201);
    const plain = await create({ title: "t", target_type: "song" });
    expect(plain.body).toMatchObject({ subject_type: null, subject_id: null, hide_interim: false, reveal_on_vote: false });
  });

  it("reveal_on_vote のお題は hide_interim も立てる (この形を知らない読み手には伏せるお題)", async () => {
    await insertUser(OWNER);
    const res = await create({ title: "t", target_type: "song", hide_interim: false, reveal_on_vote: true });
    expect(res.status).toBe(201);
    expect(res.body).toMatchObject({ hide_interim: true, reveal_on_vote: true });
    expect(await row("SELECT hide_interim, reveal_on_vote FROM polls WHERE id = ?", res.body.id)).toEqual({ hide_interim: 1, reveal_on_vote: 1 });
  });

  it("主役は両方か両方なし。種類・id・hide_interim の型を検証する", async () => {
    await insertUser(OWNER);
    const bad: unknown[] = [
      { title: "t", target_type: "song", subject_type: "idol" },
      { title: "t", target_type: "song", subject_id: "x" },
      { title: "t", target_type: "song", subject_type: "pair", subject_id: "x" },
      { title: "t", target_type: "song", subject_type: "idol", subject_id: "" },
      { title: "t", target_type: "song", subject_type: "idol", subject_id: "x".repeat(201) },
      { title: "t", target_type: "song", hide_interim: "yes" },
      { title: "t", target_type: "song", reveal_on_vote: 1 },
    ];
    for (const b of bad) expect((await create(b)).status, JSON.stringify(b)).toBe(400);
  });
});

describe("POST /polls/:id/votes (v2)", () => {
  it("pair は a|b で a < b、a ≠ b、| ちょうど 1 個", async () => {
    await insertUser(VOTER);
    await insertPoll("pair", { type: "pair" });
    for (const bad of ["a", "b|a", "a|a", "|a", "a|", "a|b|c", "a||b"]) {
      expect((await vote("pair", bad)).status, bad).toBe(400);
    }
    expect((await vote("pair", "a|b")).status).toBe(201);
  });

  it("performance は | で 2 つに割れて両側が空でない", async () => {
    await insertUser(VOTER);
    await insertPoll("perf", { type: "performance" });
    for (const bad of ["show", "|song", "show|", "a|b|c"]) expect((await vote("perf", bad)).status, bad).toBe(400);
    expect((await vote("perf", "show1|song1")).status).toBe(201);
    // 旧 3 種と event/show は形を見ない。
    await insertPoll("ev", { type: "event" });
    expect((await vote("ev", "x|y")).status).toBe(201);
  });

  it("attrs を検証して票の行に写す。brands は JSON、空や無しは NULL", async () => {
    await insertUser(VOTER);
    await insertPoll("p");
    await seedBrands();
    expect((await vote("p", "s1", VOTER, { gender: "male", age: "20s", career: "3-5", brands: ["283", "765"] })).status).toBe(201);
    expect(await row("SELECT voter_gender, voter_age, voter_career, voter_brands FROM poll_votes WHERE entity_id = 's1'"))
      .toEqual({ voter_gender: "male", voter_age: "20s", voter_career: "3-5", voter_brands: '["283","765"]' });
    expect((await vote("p", "s2", VOTER, { brands: [] })).status).toBe(201);
    expect((await vote("p", "s3")).status).toBe(201);
    expect(await rows("SELECT voter_gender, voter_brands FROM poll_votes WHERE entity_id IN ('s2','s3')"))
      .toEqual([{ voter_gender: null, voter_brands: null }, { voter_gender: null, voter_brands: null }]);
  });

  it("知らない値・型違いは 400", async () => {
    await insertUser(VOTER);
    await insertPoll("p");
    await seedBrands();
    expect((await vote("p", "s1", VOTER, { brands: ["283", "nope"] })).status).toBe(400);
    const bad: unknown[] = [
      "x", [], { gender: "other" }, { gender: 1 }, { age: "60s" }, { career: "99" },
      { brands: "283" }, { brands: [1] }, { brands: [""] }, { brands: ["x".repeat(33)] },
      { brands: Array.from({ length: 17 }, (_, i) => `b${i}`) },
    ];
    for (const a of bad) expect((await vote("p", "s1", VOTER, a)).status, JSON.stringify(a)).toBe(400);
    expect(await rows("SELECT * FROM poll_votes")).toHaveLength(0);
  });
});

describe("DELETE /polls/:id/votes/:entityId (締切後)", () => {
  it("締切後は 409、お題が無ければ 404", async () => {
    await insertUser(VOTER);
    await insertPoll("p");
    await vote("p", "s1");
    await exec("UPDATE polls SET ends_at = datetime('now', '-1 minute') WHERE id = 'p'");
    const res = await callJson("DELETE", "/polls/p/votes/s1", { headers: await bearer(VOTER) });
    expect(res.status).toBe(409);
    expect(res.body).toEqual({ error: "Poll has ended" });
    expect(await rows("SELECT * FROM poll_votes")).toHaveLength(1);
    expect((await callJson("DELETE", "/polls/none/votes/s1", { headers: await bearer(VOTER) })).status).toBe(404);
  });
});

describe("GET /polls/subjects", () => {
  it("主役で引く。active は締切の近い順、all は開催中→終了 (新しい順)。形が不正なら 400。kinds を見る", async () => {
    await insertUser(VOTER);
    await insertPoll("late", { subject: ["idol", "i1"], endsIn: "+3 days" });
    await insertPoll("soon", { subject: ["unit", "u1"], endsIn: "+1 day" });
    await insertPoll("old", { subject: ["idol", "i1"], endsIn: "-3 days" });
    await insertPoll("new", { subject: ["idol", "i1"], endsIn: "-1 day" });
    await insertPoll("other", { subject: ["idol", "i2"] });
    await insertPoll("pair", { type: "pair", subject: ["idol", "i1"], endsIn: "+2 days" });
    await vote("soon", "s1");

    const active = await callJson("GET", "/polls/subjects?keys=idol:i1,unit:u1&kinds=v2", { headers: await bearer(VOTER) });
    expect(active.status).toBe(200);
    expect(active.body.map((p: any) => p.id)).toEqual(["soon", "pair", "late"]);
    expect(active.body[0]).toMatchObject({ my_vote_count: 1, is_own_poll: false, subject_type: "unit", subject_id: "u1" });

    // kinds=v2 が無ければ pair は出ない。キーの並び順が違っても同じ集合。
    expect((await callJson("GET", "/polls/subjects?keys=unit:u1,idol:i1")).body.map((p: any) => p.id)).toEqual(["soon", "late"]);

    const all = await callJson("GET", "/polls/subjects?keys=idol:i1,unit:u1&status=all&kinds=v2");
    expect(all.body.map((p: any) => p.id)).toEqual(["soon", "pair", "late", "new", "old"]);

    for (const q of ["", "keys=idol", "keys=pair:x", "keys=idol:", "keys=idol:i1&status=past",
      "keys=" + Array.from({ length: 21 }, (_, i) => `idol:i${i}`).join(",")]) {
      expect((await callJson("GET", `/polls/subjects?${q}`)).status, q).toBe(400);
    }
    expect((await callJson("GET", "/polls/subjects?keys=" + Array.from({ length: 20 }, (_, i) => `idol:i${i}`).join(","))).status).toBe(200);
  });

  it("順位を伏せる主役つきのお題は開催中の 1 位を出さない", async () => {
    await insertPoll("h", { subject: ["song", "s1"], hide: true });
    await insertUser(VOTER);
    await vote("h", "x");
    const res = await callJson("GET", "/polls/subjects?keys=song:s1&kinds=v2");
    expect(res.body[0]).toMatchObject({ id: "h", top_entity_id: null, top_vote_count: null, total_votes: 1 });
  });
});

describe("GET /polls/:id/segments", () => {
  /** n 人が entity に attrs つきで投票した状態を直接作る。 */
  async function seedVotes(pollId: string, who: string, n: number, entity: string,
    cols: { g?: string; a?: string; c?: string; b?: string[] }) {
    for (let i = 0; i < n; i++) {
      await exec(
        `INSERT INTO poll_votes (poll_id, entity_id, user_id, voter_gender, voter_age, voter_career, voter_brands, voted_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, datetime('now', '-2 days'))`,
        pollId, entity, `${who}-${i}`, cols.g ?? null, cols.a ?? null, cols.c ?? null, cols.b ? JSON.stringify(cols.b) : null
      );
    }
  }

  it("無ければ 404、開催中は 409", async () => {
    expect((await callJson("GET", "/polls/none/segments")).status).toBe(404);
    await insertPoll("open");
    const res = await callJson("GET", "/polls/open/segments");
    expect(res.status).toBe(409);
    await insertPoll("gone", { endsIn: "-1 day", status: "removed" });
    expect((await callJson("GET", "/polls/gone/segments")).status).toBe(404);
  });

  it("区分ごとに数え、10 人未満は hidden、brand は 1 票を各ブランドに数える。2 回目は集計し直さない", async () => {
    await insertPoll("p", { endsIn: "-1 day" });
    // 男性 12 人 (s1 に 8 人・s2 に 4 人)、女性 7 人 (s1)、無回答 3 人
    await seedVotes("p", "m1", 8, "s1", { g: "male", a: "20s", b: ["283"] });
    await seedVotes("p", "m2", 4, "s2", { g: "male", a: "20s", b: ["283", "765"] });
    await seedVotes("p", "f", 7, "s1", { g: "female", a: "30s", c: "1-3" });
    await seedVotes("p", "n", 3, "s3", {});
    // 同じ人が 2 候補に入れても投票者は 1 人
    await exec(
      "INSERT INTO poll_votes (poll_id, entity_id, user_id, voter_gender, voted_at) VALUES ('p', 's9', 'm1-0', 'male', datetime('now', '-2 days'))"
    );

    const res = await callJson("GET", "/polls/p/segments");
    expect(res.status).toBe(200);
    expect(res.res.headers.get("Cache-Control")).toBe("public, max-age=3600");
    expect(res.body.total_voters).toBe(22);
    expect(res.body.answered_voters).toBe(19);
    expect(res.body.axes.map((a: any) => a.axis)).toEqual(["gender", "age", "career", "brand"]);

    const gender = res.body.axes[0].segments;
    expect(gender[0]).toEqual({
      segment: "male", voters: 12, hidden: false,
      entries: [{ entity_id: "s1", vote_count: 8 }, { entity_id: "s2", vote_count: 4 }, { entity_id: "s9", vote_count: 1 }],
    });
    expect(gender[1]).toEqual({ segment: "female", voters: null, hidden: true, entries: [] });

    const age = res.body.axes[1].segments;
    expect(age.map((s: any) => [s.segment, s.voters, s.hidden])).toEqual([["20s", 12, false], ["30s", null, true]]);

    // 担当: 283 は 12 人 (m1 の 8 + m2 の 4)、765 は 4 人。多い順。
    const brand = res.body.axes[3].segments;
    expect(brand.map((s: any) => [s.segment, s.voters, s.hidden])).toEqual([["283", 12, false], ["765", null, true]]);
    expect(brand[0].entries).toEqual([{ entity_id: "s1", vote_count: 8 }, { entity_id: "s2", vote_count: 4 }]);

    // career 軸: 答えた 7 人は全員伏せ、答えていない人 15 + 7 >= 10 なので出る。
    expect(res.body.axes[2].segments).toEqual([{ segment: "1-3", voters: null, hidden: true, entries: [] }]);

    // 集計し直さない: 票を足しても同じ (キャッシュではなく集計表を直接読む)。
    await seedVotes("p", "late", 20, "s5", { g: "male" });
    expect(await readPollSegments(env.DB, "p")).toEqual(res.body);
    expect(await rows("SELECT poll_id FROM poll_segments_done")).toEqual([{ poll_id: "p" }]);
  });

  it("票が無いお題は空の集計", async () => {
    await insertPoll("empty", { endsIn: "-1 day" });
    const res = await callJson("GET", "/polls/empty/segments");
    expect(res.body).toEqual({ total_voters: 0, answered_voters: 0, axes: [] });
  });

  it("軸ごとの引き算で伏せた区分の人数が割れるときは、軸ごと出さない", async () => {
    await insertPoll("q", { endsIn: "-1 day" });
    // 男性 12 + 女性 3 (伏せる) = 全員 15 人。答えていない人 0 + 伏せた 3 < 10 → gender 軸を出さない。
    await seedVotes("q", "m", 12, "s1", { g: "male" });
    await seedVotes("q", "f", 3, "s1", { g: "female" });
    const res = await callJson("GET", "/polls/q/segments");
    expect(res.body.total_voters).toBe(15);
    expect(res.body.axes).toEqual([]);
  });

  it("締切後に入った票は数えない", async () => {
    await insertPoll("r", { endsIn: "-1 day" });
    await seedVotes("r", "ok", 10, "s1", { g: "male" });
    await exec(
      "INSERT INTO poll_votes (poll_id, entity_id, user_id, voter_gender, voted_at) VALUES ('r', 's1', 'late', 'male', datetime('now'))"
    );
    const res = await callJson("GET", "/polls/r/segments");
    expect(res.body.total_voters).toBe(10);
    expect(res.body.axes[0].segments[0]).toMatchObject({ segment: "male", voters: 10 });
  });
});

describe("POST /polls の manual 候補 / 詳細の伏せ方 (v2)", () => {
  it("manual の候補は 200 文字まで。pair の候補は a|b の形", async () => {
    await insertUser(OWNER);
    const create = async (body: unknown) => {
      await exec("DELETE FROM rate_limits");
      return callJson("POST", "/polls", { headers: await bearer(OWNER), body });
    };
    const long = "x".repeat(200);
    expect((await create({ title: "t", target_type: "song", candidate_scope: "manual", scope_entity_ids: [long, "b"] })).status).toBe(201);
    expect((await create({ title: "t", target_type: "pair", candidate_scope: "manual", scope_entity_ids: ["a|b", "b|a"] })).status).toBe(400);
    expect((await create({ title: "t", target_type: "pair", candidate_scope: "manual", scope_entity_ids: ["a|b", "a|c"] })).status).toBe(201);
    expect((await create({ title: "t", target_type: "performance", candidate_scope: "manual", scope_entity_ids: ["s|x", "bad"] })).status).toBe(400);
  });

  it("旧アプリ (kinds 無し) は新しい種類の詳細が 404。伏せた詳細は manual なら指定候補だけ、それ以外は票の入った候補 (票数 0・id 順)", async () => {
    await insertUser(VOTER);
    await insertPoll("pairpoll", { type: "pair" });
    expect((await callJson("GET", "/polls/pairpoll")).status).toBe(404);
    expect((await callJson("GET", "/polls/pairpoll?kinds=v2")).status).toBe(200);

    await insertPoll("h", { hide: true });
    await insertUser("001094.v2-other");
    await vote("h", "x", "001094.v2-other");
    await vote("h", "y");
    const mine = await callJson("GET", "/polls/h?kinds=v2", { headers: await bearer(VOTER) });
    expect(mine.body.entries).toEqual([
      { entity_id: "x", vote_count: 0, has_user_voted: false },
      { entity_id: "y", vote_count: 0, has_user_voted: true },
    ]);

    await exec("UPDATE polls SET candidate_scope = 'manual', scope_entity_ids = '[\"z\",\"y\"]' WHERE id = 'h'");
    const manual = await callJson("GET", "/polls/h?kinds=v2", { headers: await bearer(VOTER) });
    expect(manual.body.entries.map((e: any) => [e.entity_id, e.vote_count, e.has_user_voted])).toEqual([["y", 0, true], ["z", 0, false]]);
  });
});
