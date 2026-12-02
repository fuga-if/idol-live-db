// 投票に添える属性をアカウントに保存する口 (GET・PUT /users/me/voter-attributes)。

import { describe, expect, it } from "vitest";
import { parseVoterAttributes } from "../src/routes/voter_attributes";
import { bearer, callJson } from "./support/worker";
import { exec, insertUser, row } from "./support/d1";

const PATH = "/users/me/voter-attributes";

describe("parseVoterAttributes", () => {
  const now = Date.parse("2026-12-02T00:00:00Z");
  it("答えたものだけ残し、知らないキーは捨てる", () => {
    expect(
      parseVoterAttributes({ gender: "female", age: "20s", career_start_year: 2018, share_brands: true, prompted: true, age_confirmed_epoch: 5 }, now)
    ).toEqual({ gender: "female", age: "20s", career_start_year: 2018, share_brands: true, prompted: true });
    expect(parseVoterAttributes({}, now)).toEqual({ gender: null, age: null, career_start_year: null, share_brands: false, prompted: false });
  });
  it("選択肢の外は弾く", () => {
    expect(typeof parseVoterAttributes({ gender: "x" }, now)).toBe("string");
    expect(typeof parseVoterAttributes({ age: "60s" }, now)).toBe("string");
    expect(typeof parseVoterAttributes({ career_start_year: 2004 }, now)).toBe("string");
    expect(typeof parseVoterAttributes({ career_start_year: 2028 }, now)).toBe("string");
    expect(typeof parseVoterAttributes({ career_start_year: 2018.5 }, now)).toBe("string");
    expect(typeof parseVoterAttributes({ prompted: "yes" }, now)).toBe("string");
    expect(typeof parseVoterAttributes([], now)).toBe("string");
    expect(typeof parseVoterAttributes(null, now)).toBe("string");
  });
});

describe("/users/me/voter-attributes", () => {
  it("未ログインは 401", async () => {
    expect((await callJson("GET", PATH)).status).toBe(401);
    expect((await callJson("PUT", PATH, { body: { voter_attributes: {} } })).status).toBe(401);
  });

  it("まだ保存していなければ null、保存したら同じ形で返る", async () => {
    await insertUser("va.a");
    const headers = await bearer("va.a");
    const before = await callJson("GET", PATH, { headers });
    expect(before.status).toBe(200);
    expect(before.body).toEqual({ voter_attributes: null });

    const attrs = { gender: "male", age: "30s", career_start_year: 2013, share_brands: true, prompted: true };
    const put = await callJson("PUT", PATH, { headers, body: { voter_attributes: attrs } });
    expect(put.status).toBe(200);
    expect(put.body).toEqual({ voter_attributes: attrs });

    const after = await callJson("GET", PATH, { headers });
    expect(after.body).toEqual({ voter_attributes: attrs });
    expect((await row<{ voter_attrs: string }>("SELECT voter_attrs FROM users WHERE id = ?", "va.a"))!.voter_attrs).toBe(
      JSON.stringify(attrs)
    );
  });

  it("「あとで」だけ (何も答えず聞いたことだけ) も保存できる", async () => {
    await insertUser("va.b");
    const headers = await bearer("va.b");
    const put = await callJson("PUT", PATH, { headers, body: { voter_attributes: { prompted: true } } });
    expect(put.body.voter_attributes).toEqual({ gender: null, age: null, career_start_year: null, share_brands: false, prompted: true });
  });

  it("不正な値は 400 で、保存は変わらない", async () => {
    await insertUser("va.c");
    const headers = await bearer("va.c");
    expect((await callJson("PUT", PATH, { headers, body: { voter_attributes: { age: "99s" } } })).status).toBe(400);
    expect((await callJson("PUT", PATH, { headers, body: {} })).status).toBe(400);
    expect((await row<{ voter_attrs: string | null }>("SELECT voter_attrs FROM users WHERE id = ?", "va.c"))!.voter_attrs).toBeNull();
  });

  it("壊れた保存は null として返す", async () => {
    await insertUser("va.d");
    await exec("UPDATE users SET voter_attrs = ? WHERE id = ?", "{broken", "va.d");
    const res = await callJson("GET", PATH, { headers: await bearer("va.d") });
    expect(res.body).toEqual({ voter_attributes: null });
  });

  it("退会で消える (users 行ごと)", async () => {
    await insertUser("va.e");
    const headers = await bearer("va.e");
    await callJson("PUT", PATH, { headers, body: { voter_attributes: { gender: "female" } } });
    expect((await callJson("DELETE", "/users/me", { headers })).status).toBe(200);
    expect(await row("SELECT id FROM users WHERE id = ?", "va.e")).toBeNull();
  });
});
