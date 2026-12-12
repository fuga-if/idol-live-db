// 編集の巻き戻し (revert.ts) の端の挙動。基本の流れは test/revert.test.ts にあり、ここではそこで
// 通っていない分岐を固定する (Hono 移行でオープン編集の本体を書き換えるときの安全網)。
//   - batchId・本文の受け方 (0・空・null)
//   - 逆適用の組み立て (before の無い delete、システム列の扱い、知らない op)
//   - 競合の判定は created_at ではなく履歴の id で決まること。反映されていない他人の編集は数えないこと
//   - CloudKit へは 200 件ずつ送ること
//   - dryRun のスナップショット (保存済みの after から見積もり、CloudKit は読まない)

import { afterEach, beforeAll, beforeEach, describe, expect, it, vi } from "vitest";
import { bearer, callJson, makeEnv } from "./support/worker";
import { exec, insertUser, row } from "./support/d1";
import { FakeCloudKit, testCloudKitKey } from "./support/cloudkit";

const ADMIN = "001094.admin";
const EDITOR = "001094.editor";
const OTHER = "001094.other";
const ck = new FakeCloudKit();
let ckEnv: ReturnType<typeof makeEnv>;

beforeAll(async () => {
  ckEnv = makeEnv({ CLOUDKIT_KEY_ID: "test-key", CLOUDKIT_PRIVATE_KEY: await testCloudKitKey() });
  ck.install();
});

beforeEach(async () => {
  ck.reset();
  await insertUser(ADMIN, { isAdmin: true });
  await insertUser(EDITOR);
  await insertUser(OTHER);
});

afterEach(() => vi.restoreAllMocks());

interface Entry {
  type: string;
  name: string;
  op: string;
  before?: unknown;
  after?: unknown;
}

/** edit_batch と edit_history を直接入れる。返り値は batchId。 */
async function seedBatch(
  editor: string,
  entries: Entry[],
  opts: { cloudkitOk?: boolean; createdAt?: number } = {}
): Promise<number> {
  const created = opts.createdAt ?? Date.now();
  const batch = await row<{ id: number }>(
    `INSERT INTO edit_batch (editor_id, source, op, summary, cloudkit_ok, created_at)
     VALUES (?, 'app', 'update', 'seed', ?, ?) RETURNING id`,
    editor,
    opts.cloudkitOk === false ? 0 : 1,
    created
  );
  for (const e of entries) {
    await exec(
      `INSERT INTO edit_history (batch_id, record_type, record_name, op, before_json, after_json, modified_at, created_at)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
      batch!.id,
      e.type,
      e.name,
      e.op,
      e.before === undefined ? null : JSON.stringify(e.before),
      e.after === undefined ? null : JSON.stringify(e.after),
      created,
      created
    );
  }
  return batch!.id;
}

async function revert(batchId: number | string, as = EDITOR, body?: unknown) {
  return callJson("POST", `/edits/${batchId}/revert`, { headers: await bearer(as), env: ckEnv, body });
}

const update = (name: string, before: unknown, after: unknown): Entry => ({ type: "Song", name, op: "update", before, after });

describe("POST /edits/:batchId/revert — 受け口", () => {
  it("batchId が 0 なら 400", async () => {
    const res = await revert(0);
    expect(res.status).toBe(400);
    expect(res.body).toEqual({ error: "invalid batchId" });
  });

  it("本文が空でも JSON の null でも受け、force なしとして扱う", async () => {
    const a = await seedBatch(EDITOR, [update("s1", { title: "a" }, { title: "b" })]);
    const b = await seedBatch(EDITOR, [update("s2", { title: "a" }, { title: "b" })]);
    expect((await revert(a)).body.outcome).toBe("reverted");
    expect((await revert(b, EDITOR, "null")).body.outcome).toBe("reverted");
  });

  it("成功の応答は batchId・outcome・revertBatchId だけ (reason は付けない)", async () => {
    const id = await seedBatch(EDITOR, [update("s1", { title: "a" }, { title: "b" })]);
    const res = await revert(id);
    expect(res.body).toEqual({ batchId: id, outcome: "reverted", revertBatchId: expect.any(Number) });
  });
});

describe("POST /edits/:batchId/revert — 逆適用の組み立て", () => {
  it("before の無い delete は deletedAt のクリアだけを送る", async () => {
    const id = await seedBatch(EDITOR, [{ type: "Song", name: "s1", op: "delete" }]);
    expect((await revert(id)).body.outcome).toBe("reverted");
    const [op] = ck.modifiedOps();
    expect(Object.keys(op.record.fields).sort()).toEqual(["deletedAt", "modifiedAt"]);
    expect(op.record.fields.deletedAt.value).toBeNull();
  });

  it("update は before の deletedAt を送らず、after の modifiedAt / deletedAt を足されたフィールドとみなさない", async () => {
    const id = await seedBatch(EDITOR, [
      update("s1", { title: "旧", deletedAt: 5, modifiedAt: 1 }, { title: "新", modifiedAt: 9, deletedAt: null, extra: "x" }),
    ]);
    expect((await revert(id)).body.outcome).toBe("reverted");
    const [op] = ck.modifiedOps();
    expect(Object.keys(op.record.fields).sort()).toEqual(["extra", "modifiedAt", "title"]);
    expect(op.record.fields.title.value).toBe("旧");
    expect(op.record.fields.extra.value).toBeNull();
  });

  it("after の無い update は before に戻すだけ (null でクリアするものは無い)", async () => {
    const id = await seedBatch(EDITOR, [update("s1", { title: "旧" }, undefined)]);
    expect((await revert(id)).body.outcome).toBe("reverted");
    const [op] = ck.modifiedOps();
    expect(Object.keys(op.record.fields).sort()).toEqual(["modifiedAt", "title"]);
  });

  it("知らない op の履歴があれば batch ごと failed で、ほかの行も送らない", async () => {
    vi.spyOn(console, "error").mockImplementation(() => {});
    const id = await seedBatch(EDITOR, [
      update("s1", { title: "a" }, { title: "b" }),
      { type: "Song", name: "s2", op: "replace", before: { title: "a" }, after: { title: "b" } },
    ]);
    const res = await revert(id);
    expect(res.status).toBe(502);
    expect(res.body).toMatchObject({ outcome: "failed", reason: "cannot build revert op for Song/s2 (op=replace)" });
    expect(ck.count("modify")).toBe(0);
    expect(await row("SELECT reverted_at FROM edit_batch WHERE id = ?", id)).toEqual({ reverted_at: null });
  });

  it("before も今のセトリも空のスナップショットは、送るものが無いので failed", async () => {
    const id = await seedBatch(EDITOR, [
      { type: "ShowSetlist", name: "sh1", op: "snapshot", before: { items: [], performers: [] }, after: { items: [], performers: [] } },
    ]);
    const res = await revert(id);
    expect(res.status).toBe(502);
    expect(res.body).toMatchObject({ outcome: "failed", reason: "no revert operations" });
    expect(ck.count("modify")).toBe(0);
  });

  it("CloudKit へは 200 件ずつ分けて送る", async () => {
    const entries: Entry[] = Array.from({ length: 201 }, (_, i) => ({
      type: "SongVideo",
      name: `ytref_${i}`,
      op: "create",
      after: { songId: "s1" },
    }));
    const id = await seedBatch(EDITOR, entries);
    const res = await revert(id);
    expect(res.body.outcome).toBe("reverted");
    const sizes = ck.requests.filter((r) => r.endpoint === "modify").map((r) => r.body.operations.length);
    expect(sizes).toEqual([200, 1]);
    expect(await row("SELECT COUNT(*) AS n FROM edit_history WHERE batch_id = ?", res.body.revertBatchId)).toEqual({ n: 201 });
  });
});

describe("POST /edits/:batchId/revert — 競合の判定", () => {
  it("後から入った他人の編集は、created_at が古くても競合になる (順序は履歴の id で見る)", async () => {
    const mine = await seedBatch(EDITOR, [update("s1", { title: "a" }, { title: "b" })], { createdAt: 5_000 });
    await seedBatch(OTHER, [update("s1", { title: "b" }, { title: "c" })], { createdAt: 1_000 });
    expect((await revert(mine)).body.outcome).toBe("skipped_conflict");
  });

  it("先に入った他人の編集は、created_at が新しくても競合にならない", async () => {
    await seedBatch(OTHER, [update("s1", { title: "z" }, { title: "a" })], { createdAt: 9_000 });
    const mine = await seedBatch(EDITOR, [update("s1", { title: "a" }, { title: "b" })], { createdAt: 5_000 });
    expect((await revert(mine)).body.outcome).toBe("reverted");
  });

  it("CloudKit に反映されなかった他人の編集は競合に数えない", async () => {
    const mine = await seedBatch(EDITOR, [update("s1", { title: "a" }, { title: "b" })]);
    await seedBatch(OTHER, [update("s1", { title: "b" }, { title: "c" })], { cloudkitOk: false });
    expect((await revert(mine)).body.outcome).toBe("reverted");
  });

  it("別のレコードへの他人の編集は競合に数えない", async () => {
    const mine = await seedBatch(EDITOR, [update("s1", { title: "a" }, { title: "b" })]);
    await seedBatch(OTHER, [update("s2", { title: "b" }, { title: "c" })]);
    await seedBatch(OTHER, [{ type: "Idol", name: "s1", op: "update", before: {}, after: { name: "x" } }]);
    expect((await revert(mine)).body.outcome).toBe("reverted");
  });

  it("スナップショットのある batch は ShowSetlist の行だけで競合を見る (個別の曲の後続編集では止めない)", async () => {
    const mine = await seedBatch(EDITOR, [
      { type: "ShowSetlist", name: "sh1", op: "snapshot", before: { items: [{ recordName: "sli_a", fields: { position: 1 } }] }, after: { items: [] } },
      { type: "SetlistItem", name: "sli_a", op: "update", before: { position: 1 }, after: { position: 2 } },
    ]);
    await seedBatch(OTHER, [{ type: "SetlistItem", name: "sli_a", op: "update", before: { position: 2 }, after: { position: 3 } }]);
    expect((await revert(mine)).body.outcome).toBe("reverted");

    const blocked = await seedBatch(EDITOR, [
      { type: "ShowSetlist", name: "sh2", op: "snapshot", before: { items: [{ recordName: "sli_b", fields: {} }] }, after: { items: [] } },
    ]);
    await seedBatch(OTHER, [{ type: "ShowSetlist", name: "sh2", op: "snapshot", before: { items: [] }, after: { items: [] } }]);
    expect((await revert(blocked)).body).toMatchObject({ outcome: "skipped_conflict", reason: "newer edit by another user on ShowSetlist/sh2" });
  });
});

describe("POST /admin/revert-user — dryRun のスナップショット", () => {
  async function dryRun(userId: string) {
    return callJson("POST", "/admin/revert-user", { headers: await bearer(ADMIN), env: ckEnv, body: { userId, dryRun: true } });
  }

  it("保存済みの after から見積もり、CloudKit は読まない", async () => {
    const ok = await seedBatch(EDITOR, [
      { type: "ShowSetlist", name: "sh1", op: "snapshot", before: { items: [{ recordName: "sli_a", fields: {} }] }, after: { items: [] } },
    ]);
    const res = await dryRun(EDITOR);
    expect(res.body).toMatchObject({ dryRun: true, reverted: 1, failed: 0, items: [{ batchId: ok, outcome: "reverted" }] });
    expect(ck.requests).toEqual([]);
  });

  it("before の無いスナップショットと、戻すものが無いスナップショットは failed と見積もる", async () => {
    const noBefore = await seedBatch(EDITOR, [{ type: "ShowSetlist", name: "sh1", op: "snapshot", after: { items: [] } }]);
    const empty = await seedBatch(EDITOR, [
      { type: "ShowSetlist", name: "sh2", op: "snapshot", before: { items: [], performers: [] }, after: { items: [], performers: [] } },
    ]);
    const noRows = await seedBatch(EDITOR, []);
    const res = await dryRun(EDITOR);
    expect(res.body).toMatchObject({ reverted: 0, failed: 3 });
    expect(res.body.items).toEqual([
      { batchId: noRows, outcome: "failed", reason: "no edit_history rows" },
      { batchId: empty, outcome: "failed", reason: "no revert operations" },
      { batchId: noBefore, outcome: "failed", reason: "cannot build revert op for ShowSetlist/sh1 (op=snapshot)" },
    ]);
    expect(ck.requests).toEqual([]);
  });

  it("未ログインは 401", async () => {
    expect((await callJson("POST", "/admin/revert-user", { env: ckEnv, body: { userId: EDITOR } })).status).toBe(401);
  });
});
