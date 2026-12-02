// 書き手の @ID: 決める・使えるかを見る・30 日に 1 回の変更・手放した ID の伏せと飛ばし先・退会。
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { bearer, callJson } from "./support/worker";
import { exec, insertUser, row } from "./support/d1";
import { handleFormatProblem } from "../src/routes/handles";

const A = "001094.handle_a";
const B = "001094.handle_b";

beforeEach(async () => {
  vi.spyOn(console, "log").mockImplementation(() => undefined);
  await insertUser(A, { displayName: "しおりP" });
  await insertUser(B, { displayName: "みなとP" });
});
afterEach(() => vi.restoreAllMocks());

const put = async (uid: string, handle: string) => callJson("PUT", "/users/me/handle", { headers: await bearer(uid), body: { handle } });

describe("@ID", () => {
  it("形と予約語を見る", () => {
    expect(handleFormatProblem("shiori_p")).toBeNull();
    expect(handleFormatProblem("ab")).toBe("format");
    expect(handleFormatProblem("Shiori")).toBe("format");
    expect(handleFormatProblem("12345")).toBe("format");
    expect(handleFormatProblem("_shiori")).toBe("format");
    expect(handleFormatProblem("notes")).toBe("reserved");
    expect(handleFormatProblem("official_765")).toBe("reserved");
  });

  it("決めると /auth/me に出て、他の人は同じ ID を取れない", async () => {
    expect((await callJson("GET", "/users/me/handle", { headers: await bearer(A) })).body.handle).toBeNull();
    const res = await put(A, "@Shiori_P ");
    expect(res.status).toBe(200);
    expect(res.body).toEqual({ handle: "shiori_p", changeableAt: null });
    expect((await callJson("GET", "/auth/me", { headers: await bearer(A) })).body.handle).toBe("shiori_p");
    expect((await callJson("GET", "/handles/shiori_p")).body).toMatchObject({ available: false, reason: "taken" });
    expect((await callJson("GET", "/handles/shiori_p", { headers: await bearer(A) })).body.available).toBe(true);
    expect((await put(B, "shiori_p")).status).toBe(409);
  });

  it("決めたあと 1 回目の変更は待たず、2 回目からは 30 日待つ。古い ID は伏せて今の ID へ飛ばす", async () => {
    await put(A, "shiori");
    const first = await put(A, "shiori_p");
    expect(first.status).toBe(200);
    expect(first.body.changeableAt).toBeTruthy();
    const again = await put(A, "shiori_pp");
    expect(again.status).toBe(429);
    expect(again.body.changeableAt).toBe(first.body.changeableAt);

    // 古い ID は 30 日、他の人が取れない。書き手のページは今の ID を返す。
    expect((await put(B, "shiori")).status).toBe(409);
    await exec("UPDATE users SET public_id = 'pa' WHERE id = ?", A);
    expect((await callJson("GET", "/writers/@shiori")).body).toEqual({ movedTo: "shiori_p" });
    expect((await callJson("GET", "/writers/@shiori_p")).body.writer).toMatchObject({ publicId: "pa", handle: "shiori_p", name: "しおりP" });

    // 30 日を過ぎたら別の人が取れて、その人のページになる。
    await exec("UPDATE handle_history SET released_at = datetime('now', '-31 days') WHERE handle = 'shiori'");
    expect((await put(B, "shiori")).status).toBe(200);
    expect(await row("SELECT COUNT(*) AS n FROM handle_history WHERE handle = 'shiori'")).toEqual({ n: 0 });
    await exec("UPDATE users SET public_id = 'pb' WHERE id = ?", B);
    expect((await callJson("GET", "/writers/@shiori?t=2")).body.writer.publicId).toBe("pb");
  });

  it("自分が手放した ID は伏せている間でも取り戻せる", async () => {
    await put(A, "shiori");
    await put(A, "shiori_p");
    await exec("UPDATE users SET handle_changed_at = datetime('now', '-31 days') WHERE id = ?", A);
    expect((await put(A, "shiori")).status).toBe(200);
  });

  it("退会すると ID は 30 日伏せられ、飛ばし先は無い", async () => {
    await put(A, "shiori");
    expect((await callJson("DELETE", "/users/me", { headers: await bearer(A) })).status).toBe(200);
    expect((await put(B, "shiori")).status).toBe(409);
    expect((await callJson("GET", "/writers/@shiori")).status).toBe(404);
  });
});
