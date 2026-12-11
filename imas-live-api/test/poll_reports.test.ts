// お題そのものの通報。1 アカウント 1 件・自分のお題は不可・3 人で自動で隠す・
// 隠したお題は一覧から消え、詳細は立てた本人と運営だけ・運営が戻すと数え直す・退会で通報を消す。
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { POLL_AUTO_HIDE_REPORTS } from "../src/routes/poll_reports";
import { bearer, callJson } from "./support/worker";
import { exec, insertUser, row } from "./support/d1";

const OWNER = "001096.pr_owner";
const A = "001096.pr_a";
const B = "001096.pr_b";
const C = "001096.pr_c";
const D = "001096.pr_d";
const ADMIN = "001096.pr_admin";
const P = "poll_r1";

let bust = 0;
const fresh = (path: string) => `${path}${path.includes("?") ? "&" : "?"}t=${++bust}`;
const report = async (uid: string, reason = "abuse", poll = P) =>
  callJson("POST", `/polls/${poll}/report`, { headers: await bearer(uid), body: { reason } });

beforeEach(async () => {
  vi.spyOn(console, "log").mockImplementation(() => undefined);
  for (const u of [OWNER, A, B, C, D, ADMIN]) await insertUser(u, { displayName: u.slice(-5), isAdmin: u === ADMIN });
  await exec(
    "INSERT INTO polls (id, title, target_type, created_by, ends_at) VALUES (?, 'いちばん○○なアイドルは？', 'idol', ?, datetime('now', '+1 day'))",
    P,
    OWNER
  );
});
afterEach(() => vi.restoreAllMocks());

describe("お題の通報", () => {
  it("未ログインは 401、理由が変・自分のお題・無いお題は断る", async () => {
    expect((await callJson("POST", `/polls/${P}/report`, { body: { reason: "abuse" } })).status).toBe(401);
    expect((await report(A, "bad")).status).toBe(400);
    expect((await report(OWNER)).status).toBe(400);
    expect((await report(A, "abuse", "nope")).status).toBe(404);
  });

  it("同じ人が何度押しても 1 件。3 人で自動で隠し、一覧から消える", async () => {
    expect(POLL_AUTO_HIDE_REPORTS).toBe(3);
    for (let i = 0; i < 3; i++) expect((await report(A)).status).toBe(200);
    expect(await row("SELECT status, report_count FROM polls WHERE id = ?", P)).toEqual({ status: "active", report_count: 1 });
    expect((await report(B, "rivalry")).body).toEqual({ reported: true, hidden: false });
    expect((await report(C, "inappropriate")).body).toEqual({ reported: true, hidden: true });
    expect(await row("SELECT status, report_count FROM polls WHERE id = ?", P)).toEqual({ status: "hidden", report_count: 3 });

    const list = await callJson("GET", fresh("/polls?status=active&kinds=v2"));
    expect(list.body.map((p: any) => p.id)).not.toContain(P);
    // 投票もできない
    const v = await callJson("POST", `/polls/${P}/votes`, { headers: await bearer(D), body: { entity_id: "i1" } });
    expect(v.status).not.toBe(200);
  });

  it("隠したお題の詳細は立てた本人と運営だけ", async () => {
    await exec("UPDATE polls SET status = 'hidden' WHERE id = ?", P);
    expect((await callJson("GET", `/polls/${P}?kinds=v2`)).status).toBe(404);
    expect((await callJson("GET", `/polls/${P}?kinds=v2`, { headers: await bearer(A) })).status).toBe(404);
    const mine = await callJson("GET", `/polls/${P}?kinds=v2`, { headers: await bearer(OWNER) });
    expect(mine.status).toBe(200);
    expect(mine.body.poll.status).toBe("hidden");
    expect((await callJson("GET", `/polls/${P}?kinds=v2`, { headers: await bearer(ADMIN) })).body.poll.status).toBe("hidden");
  });

  it("通報した人には reported_by_me が立つ (詳細と一覧)", async () => {
    expect((await callJson("GET", `/polls/${P}?kinds=v2`, { headers: await bearer(A) })).body.poll.reported_by_me).toBe(false);
    await report(A);
    expect((await callJson("GET", `/polls/${P}?kinds=v2`, { headers: await bearer(A) })).body.poll.reported_by_me).toBe(true);
    const list = await callJson("GET", fresh("/polls?status=active&kinds=v2"), { headers: await bearer(A) });
    expect(list.body.find((p: any) => p.id === P)).toMatchObject({ reported_by_me: true, my_vote_count: 0 });
    const other = await callJson("GET", fresh("/polls?status=active&kinds=v2"), { headers: await bearer(B) });
    expect(other.body.find((p: any) => p.id === P)).toMatchObject({ reported_by_me: false });
  });

  it("運営が戻すと、それまでの通報は数えない。運営でなければ 403", async () => {
    for (const u of [A, B, C]) await report(u);
    expect((await callJson("PUT", `/admin/polls/${P}`, { headers: await bearer(A), body: { status: "active" } })).status).toBe(403);
    expect((await callJson("PUT", `/admin/polls/${P}`, { headers: await bearer(ADMIN), body: { status: "bad" } })).status).toBe(400);
    const res = await callJson("PUT", `/admin/polls/${P}`, { headers: await bearer(ADMIN), body: { status: "active" } });
    expect(res.body).toEqual({ id: P, status: "active" });
    // 戻した秒より後の通報だけ数える
    await exec("UPDATE polls SET reviewed_at = datetime('now', '-1 minute') WHERE id = ?", P);
    await exec("UPDATE poll_reports SET created_at = datetime('now', '-2 minutes') WHERE poll_id = ?", P);
    expect((await report(D)).body).toEqual({ reported: true, hidden: false });
    expect(await row("SELECT status, report_count FROM polls WHERE id = ?", P)).toEqual({ status: "active", report_count: 1 });
  });

  it("退会すると通報を消す", async () => {
    await report(A);
    const del = await callJson("DELETE", "/users/me", { headers: await bearer(A) });
    expect(del.status).toBe(200);
    expect(await row("SELECT COUNT(*) AS n FROM poll_reports WHERE reporter_id = ?", A)).toEqual({ n: 0 });
  });

  describe("good / bad", () => {
    const rate = async (uid: string, rating: string | null) =>
      callJson("PUT", `/polls/${P}/rating`, { headers: await bearer(uid), body: { rating } });
    const mine = async (uid: string) => (await callJson("GET", `/polls/${P}?kinds=v2`, { headers: await bearer(uid) })).body.poll;

    it("未ログイン・自分のお題・変な値は断る", async () => {
      expect((await callJson("PUT", `/polls/${P}/rating`, { body: { rating: "good" } })).status).toBe(401);
      expect((await rate(OWNER, "bad")).status).toBe(400);
      expect((await rate(A, "meh")).status).toBe(400);
    });

    it("bad は通報と同じ数え方で 3 人で隠す。good は数に入らない", async () => {
      await rate(D, "good");
      expect((await rate(A, "bad")).body).toEqual({ rating: "bad", hidden: false });
      await rate(A, "bad");
      await rate(B, "bad");
      expect(await row("SELECT status, report_count FROM polls WHERE id = ?", P)).toEqual({ status: "active", report_count: 2 });
      expect((await rate(C, "bad")).body).toEqual({ rating: "bad", hidden: true });
      expect(await row("SELECT reason FROM poll_reports WHERE reporter_id = ?", C)).toEqual({ reason: "bad" });
      // 隠れたら付けられない
      expect((await rate(D, "bad")).status).toBe(404);
    });

    it("自分の good / bad が詳細に出て、付け替え・外しができる。数は運営だけ", async () => {
      expect((await mine(A)).my_rating).toBeNull();
      await rate(A, "good");
      expect(await mine(A)).toMatchObject({ my_rating: "good", reported_by_me: false });
      expect((await mine(A)).good_count).toBeUndefined();
      await rate(A, "bad");
      expect(await mine(A)).toMatchObject({ my_rating: "bad", reported_by_me: true });
      expect(await row("SELECT COUNT(*) AS n FROM poll_goods WHERE user_id = ?", A)).toEqual({ n: 0 });
      await rate(B, "good");
      expect(await mine(ADMIN)).toMatchObject({ good_count: 1 });
      expect((await mine(ADMIN)).bad_count).toBeUndefined();
      await rate(A, null);
      expect((await mine(A)).my_rating).toBeNull();
      expect(await row("SELECT report_count FROM polls WHERE id = ?", P)).toEqual({ report_count: 0 });
      const list = await callJson("GET", fresh("/polls?status=active&kinds=v2"), { headers: await bearer(A) });
      expect(list.body.find((p: any) => p.id === P)).toMatchObject({ reported_by_me: false });
    });

    it("退会すると good も消す", async () => {
      await rate(A, "good");
      expect((await callJson("DELETE", "/users/me", { headers: await bearer(A) })).status).toBe(200);
      expect(await row("SELECT COUNT(*) AS n FROM poll_goods WHERE user_id = ?", A)).toEqual({ n: 0 });
    });
  });
});
