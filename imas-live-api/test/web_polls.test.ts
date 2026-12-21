// Web のお題のページ (docs/WEB-POLLS.md) が読む口: WebReader で読めるお題の道と、札をまとめて引く /cards。
import { beforeEach, describe, expect, it } from "vitest";
import { createExecutionContext, env, waitOnExecutionContext } from "cloudflare:test";
import { webRead } from "../src/index";
import { parseCardKeys } from "../src/routes/cards";
import { bearer, callJson, makeEnv } from "./support/worker";
import { exec, insertUser } from "./support/d1";

const VOTER = "001096.web_poll_voter";
const P = "11111111-2222-3333-4444-555555555555";

let bust = 0;
const fresh = (path: string) => `${path}${path.includes("?") ? "&" : "?"}t=${++bust}`;

async function read(path: string, init: RequestInit = {}) {
  const ctx = createExecutionContext();
  const res = await webRead(new Request(`https://api.internal${path}`, init), makeEnv({ APP_ATTEST_MODE: "enforce" }), ctx);
  await waitOnExecutionContext(ctx);
  return res;
}

async function putCard(key: string, body: Record<string, unknown>) {
  const master = env.MASTER_DB!;
  await master.prepare("CREATE TABLE IF NOT EXISTS docs (kind TEXT NOT NULL, id TEXT NOT NULL, body TEXT NOT NULL, PRIMARY KEY (kind, id))").run();
  await master.prepare("INSERT OR REPLACE INTO docs (kind, id, body) VALUES ('card', ?, ?)").bind(key, JSON.stringify(body)).run();
}

beforeEach(async () => {
  await insertUser(VOTER);
  await exec(
    `INSERT INTO polls (id, title, description, target_type, created_by, ends_at, status, candidate_scope)
     VALUES (?, 'すきな曲', NULL, 'song', ?, datetime('now', '+1 day'), 'active', 'all')`,
    P,
    VOTER
  );
});

describe("parseCardKeys", () => {
  it("kind:id を分ける。知らない種類・空・多すぎは断る", () => {
    expect(parseCardKeys("song:a,idol:b")).toEqual([{ kind: "song", id: "a" }, { kind: "idol", id: "b" }]);
    expect(parseCardKeys("show:x:y")).toEqual([{ kind: "show", id: "x:y" }]);
    expect(parseCardKeys(null)).toBe("keys is required");
    expect(parseCardKeys("venue:a")).toMatch(/^keys must be 'kind:id'/);
    expect(parseCardKeys("song:")).toMatch(/^keys must be 'kind:id'/);
    expect(parseCardKeys(Array.from({ length: 101 }, (_, i) => `song:${i}`).join(","))).toBe("keys must be 100 or fewer");
  });
});

describe("GET /cards", () => {
  it("ある札だけを返し、公演のセトリは落とす。公開キャッシュに置ける", async () => {
    await putCard("song:s1", { kind: "song", id: "s1", title: "曲1", path: "/songs/s1/" });
    await putCard("show:sh1", { kind: "show", id: "sh1", title: "公演", path: "/shows/sh1/", setlist: [{ no: 1 }] });
    const res = await read(fresh("/cards?keys=song:s1,show:sh1,idol:none"));
    expect(res.status).toBe(200);
    expect(res.headers.get("Cache-Control")).toBe("public, max-age=300");
    const body = (await res.json()) as { cards: Record<string, Record<string, unknown>> };
    expect(Object.keys(body.cards).sort()).toEqual(["show:sh1", "song:s1"]);
    expect(body.cards["song:s1"].title).toBe("曲1");
    expect(body.cards["show:sh1"]).not.toHaveProperty("setlist");
  });

  it("keys が不正なら 400", async () => {
    expect((await read(fresh("/cards?keys=venue:a"))).status).toBe(400);
  });

  it("アプリ証明が enforce なら、外からはログインかアプリの印が要る", async () => {
    expect((await callJson("GET", fresh("/cards?keys=song:s1"), { env: makeEnv({ APP_ATTEST_MODE: "enforce" }) })).status).toBe(401);
  });
});

describe("WebReader で読めるお題の道", () => {
  it("一覧・件数・1 件は読める。自分の票は持ち込めないのでいつも空", async () => {
    await callJson("POST", `/polls/${P}/votes`, { headers: await bearer(VOTER), body: { entity_id: "song_a" } });
    expect((await read(fresh("/polls?kinds=v2"))).status).toBe(200);
    expect((await read(fresh("/polls/counts?kinds=v2"))).status).toBe(200);
    const one = await read(`/polls/${P}?kinds=v2`, { headers: await bearer(VOTER) });
    expect(one.status).toBe(200);
    const body = (await one.json()) as { entries: { entity_id: string; vote_count: number; has_user_voted: boolean }[]; my_vote_count: number };
    expect(body.entries).toEqual([{ entity_id: "song_a", vote_count: 1, has_user_voted: false }]);
    expect(body.my_vote_count).toBe(0);
  });

  it("締切後の属性別結果は読める (開催中は 409)", async () => {
    expect((await read(`/polls/${P}/segments`)).status).toBe(409);
  });

  it("書き込み・本人向けは通さない", async () => {
    expect((await read(`/polls/${P}/votes`, { method: "POST" })).status).toBe(404);
    expect((await read(`/polls/${P}/votes/song_a`, { method: "DELETE" })).status).toBe(404);
    expect((await read("/polls/quota")).status).toBe(401);
    expect((await read(`/polls/${P}/comments/me`)).status).toBe(404);
    expect((await read("/me/poll-votes")).status).toBe(404);
  });
});
