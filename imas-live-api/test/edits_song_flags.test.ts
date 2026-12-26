// POST /edits: CloudKit に isCollab / hasKamisabiCard (INT64) を持つ曲の update。
//
// update は CloudKit の現状 (before) の全列を書き戻す。型表に 2 列が無かったころは、曲名だけを
// 直す編集でもこの 2 列が STRING で送られ、本物の CloudKit ではレコードごと弾かれていた
// (応答は 200 のまま、履歴にも残る)。模造の CloudKit は型を見ないので、送った op の型を見る。

import { afterEach, beforeAll, beforeEach, describe, expect, it, vi } from "vitest";
import { bearer, callJson, makeEnv } from "./support/worker";
import { insertUser } from "./support/d1";
import { FakeCloudKit, testCloudKitKey } from "./support/cloudkit";

const ADMIN = "001094.admin";
const ck = new FakeCloudKit();
let ckEnv: ReturnType<typeof makeEnv>;

beforeAll(async () => {
  ckEnv = makeEnv({ CLOUDKIT_KEY_ID: "test-key", CLOUDKIT_PRIVATE_KEY: await testCloudKitKey() });
  ck.install();
});

beforeEach(async () => {
  ck.reset();
  await insertUser(ADMIN, { isAdmin: true, displayName: "管理者" });
});

afterEach(() => vi.restoreAllMocks());

describe("POST /edits — Song の真偽値列", () => {
  it("曲名だけの編集でも、isCollab / hasKamisabiCard は INT64 のまま書き戻す", async () => {
    ck.put("Song", "s2", { title: "曲", isCollab: 1, hasKamisabiCard: 0 });
    const res = await callJson("POST", "/edits", {
      headers: await bearer(ADMIN),
      env: ckEnv,
      body: { ops: [{ op: "update", recordType: "Song", recordName: "s2", fields: { title: "新しい曲名" } }] },
    });
    expect(res.status).toBe(200);
    const op = ck.modifiedOps().find((o) => o.record.recordName === "s2");
    expect(op?.record.fields.title).toEqual({ value: "新しい曲名", type: "STRING" });
    expect(op?.record.fields.isCollab).toEqual({ value: 1, type: "INT64" });
    expect(op?.record.fields.hasKamisabiCard).toEqual({ value: 0, type: "INT64" });
  });
});
