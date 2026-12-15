// 自分の記録のアカウント同期 (POST /me/marks/sync)。
import { beforeEach, describe, expect, it } from "vitest";
import { env } from "cloudflare:test";
import { bearer, callJson } from "./support/worker";
import { insertUser } from "./support/d1";
import { decodePage, encodePage, PAGE_SIZE } from "../src/routes/marks";

const A = "001094.marks_a";
const B = "001094.marks_b";

const mark = (over: Record<string, unknown> = {}) => ({
  entityType: "show",
  entityId: "show_ml_2026_d2",
  kind: "attended",
  boolValue: true,
  textValue: "live",
  updatedAt: "2026-12-01T03:45:00.000Z",
  ...over,
});

const sync = async (uid: string, body: Record<string, unknown>) => callJson("POST", "/me/marks/sync", { headers: await bearer(uid), body });

beforeEach(async () => {
  await env.DB.prepare("DELETE FROM account_marks").run();
  await insertUser(A, { displayName: "A" });
  await insertUser(B, { displayName: "B" });
});

describe("記録の同期", () => {
  it("ログインが要る", async () => {
    expect((await callJson("POST", "/me/marks/sync", { body: { changes: [] } })).status).toBe(401);
  });

  it("送った記録は同じアカウントの別の端末で読め、他人には見えない", async () => {
    const first = await sync(A, { changes: [mark(), mark({ kind: "note", boolValue: false, textValue: "最高だった" })] });
    expect(first.status).toBe(200);
    expect(first.res.headers.get("Cache-Control")).toContain("no-store");
    const other = await sync(A, {});
    expect(other.body.marks).toHaveLength(2);
    expect(other.body.marks).toContainEqual(expect.objectContaining({ kind: "note", textValue: "最高だった" }));
    expect(other.body.cursor).toEqual(expect.any(Number));
    expect((await sync(B, {})).body.marks).toEqual([]);
  });

  it("同じ鍵は新しい方が勝つ (古い書き換えは捨てる)", async () => {
    await sync(A, { changes: [mark({ updatedAt: "2026-12-01T04:00:00.000Z" })] });
    await sync(A, { changes: [mark({ boolValue: false, textValue: null, updatedAt: "2026-12-01T03:00:00.000Z" })] });
    let got = (await sync(A, {})).body.marks;
    expect(got).toEqual([expect.objectContaining({ boolValue: true, textValue: "live" })]);
    // 外した (新しい) → 外れる
    await sync(A, { changes: [mark({ boolValue: false, textValue: null, updatedAt: "2026-12-01T05:00:00.000Z" })] });
    got = (await sync(A, {})).body.marks;
    expect(got).toEqual([expect.objectContaining({ boolValue: false })]);
    expect(got[0].textValue).toBeUndefined();
  });

  it("アカウントの方が新しくて入らなかった行は、今の行を返す (送った側の写しを直させる)", async () => {
    const r = await sync(A, { changes: [mark({ updatedAt: "2026-12-01T05:00:00.000Z" })] });
    // 巻き戻しの幅より前に書いた扱いにする (since 以降の読み出しには出てこない)。
    await env.DB.prepare("UPDATE account_marks SET server_at = server_at - 600000").run();
    const late = await sync(A, { since: r.body.cursor, changes: [mark({ boolValue: false, textValue: null, updatedAt: "2026-12-01T04:00:00.000Z" })] });
    expect(late.body.marks).toEqual([expect.objectContaining({ boolValue: true, updatedAt: "2026-12-01T05:00:00.000Z" })]);
  });

  it("どのアカウントの記録かを短いハッシュで返す (uid は出さない)", async () => {
    const a = (await sync(A, {})).body.account;
    const b = (await sync(B, {})).body.account;
    expect(a).toMatch(/^[0-9a-f]{16}$/);
    expect(a).not.toBe(b);
    expect(a).not.toContain("marks_a");
  });

  it("since より後に書き換わったものだけを返す (少し巻き戻して読む)", async () => {
    const r = await sync(A, { changes: [mark()] });
    const cursor = r.body.cursor as number;
    // 巻き戻しの幅より前の行は返さない。
    await env.DB.prepare("UPDATE account_marks SET server_at = ?").bind(cursor - 120_000).run();
    const later = await sync(A, { since: cursor });
    expect(later.body.marks).toEqual([]);
    // 覚える位置は下げない。
    expect(later.body.cursor).toBe(cursor);
  });

  it("多ければ分けて返し、page で続きを読む", async () => {
    const stmts = [];
    for (let i = 0; i < PAGE_SIZE + 5; i++) {
      stmts.push(
        env.DB.prepare(
          "INSERT INTO account_marks (uid, entity_type, entity_id, kind, bool_value, updated_at, server_at) VALUES (?, 'song', ?, 'favorite', 1, '2026-12-13T00:00:00.000Z', 1000)"
        ).bind(A, `s${String(i).padStart(5, "0")}`)
      );
    }
    await env.DB.batch(stmts);
    const p1 = await sync(A, {});
    expect(p1.body.marks).toHaveLength(PAGE_SIZE);
    expect(p1.body.next).toEqual(expect.any(String));
    const p2 = await sync(A, { page: p1.body.next });
    expect(p2.body.marks).toHaveLength(5);
    expect(p2.body.next).toBeNull();
    expect(p2.body.cursor).toBe(1000);
  });

  it("形の違う行は断る", async () => {
    expect((await sync(A, { changes: [mark({ updatedAt: "2026-12-13T03:45:00Z" })] })).status).toBe(400);
    expect((await sync(A, { changes: [mark({ entityType: "Show!" })] })).status).toBe(400);
    expect((await sync(A, { changes: [mark({ boolValue: "yes" })] })).status).toBe(400);
    expect((await sync(A, { changes: new Array(501).fill(mark()) })).status).toBe(400);
    expect((await sync(A, { page: "壊れた" })).status).toBe(400);
  });

  it("時計が進みすぎた端末の時刻は今に丸める", async () => {
    await sync(A, { changes: [mark({ updatedAt: "2099-01-01T00:00:00.000Z" })] });
    const got = (await sync(A, {})).body.marks[0];
    expect(Date.parse(got.updatedAt)).toBeLessThan(Date.now() + 60_000);
  });

  it("退会で消える", async () => {
    await sync(A, { changes: [mark()] });
    expect((await callJson("DELETE", "/users/me", { headers: await bearer(A) })).status).toBe(200);
    expect((await env.DB.prepare("SELECT COUNT(*) AS n FROM account_marks WHERE uid = ?").bind(A).first<{ n: number }>())?.n).toBe(0);
  });

  it("続きの印は往復できる", () => {
    expect(decodePage(encodePage([12, "show", "曲/id", "myPick"]))).toEqual([12, "show", "曲/id", "myPick"]);
    expect(decodePage("e30")).toBeNull();
  });
});
