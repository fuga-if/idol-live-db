// GET /edits・GET /me/edits — 最近の編集のフィード (feed.ts)。
//
// オープン編集の相互監視の入口。Hono 移行で壊したくない契約をここで固定する:
//   - CloudKit に反映済み (cloudkit_ok = 1) の batch だけを出す (未反映・失敗の幽霊 batch は出さない)
//   - 編集者の生の uid (editor_id) は返さない。返すのは「自分の編集か」(isOwnEdit) だけ
//   - 表示名にメールが入っていたら伏せる。名前が無ければ「匿名」
//   - 1 batch = 1 行。代表の recordType / recordName は batch の最初の op
//   - 絞り込み (record_type / editor_id / brand_id) と、page・limit の丸め

import { describe, expect, it } from "vitest";
import { maskDisplayName } from "../src/feed";
import { bearer, callJson } from "./support/worker";
import { exec, insertUser } from "./support/d1";

const ALICE = "001094.alice";
const BOB = "001094.bob";
const VIEWER = "001094.viewer";

async function seedBatch(
  id: number,
  opts: {
    editor?: string;
    cloudkitOk?: number;
    createdAt?: number;
    op?: string;
    summary?: string | null;
    source?: string;
    revertsBatchId?: number | null;
    revertedAt?: number | null;
  } = {}
): Promise<void> {
  await exec(
    `INSERT INTO edit_batch (id, editor_id, source, op, summary, reverts_batch_id, cloudkit_ok, created_at, reverted_at)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
    id,
    opts.editor ?? ALICE,
    opts.source ?? "app",
    opts.op ?? "update",
    opts.summary === undefined ? `batch ${id}` : opts.summary,
    opts.revertsBatchId ?? null,
    opts.cloudkitOk ?? 1,
    opts.createdAt ?? id * 1000,
    opts.revertedAt ?? null
  );
}

async function seedHistory(
  batchId: number,
  recordType: string,
  recordName: string,
  opts: { after?: unknown; before?: unknown } = {}
): Promise<void> {
  await exec(
    `INSERT INTO edit_history (batch_id, record_type, record_name, op, before_json, after_json, modified_at, created_at)
     VALUES (?, ?, ?, 'update', ?, ?, 1, 1)`,
    batchId,
    recordType,
    recordName,
    opts.before === undefined ? null : JSON.stringify(opts.before),
    opts.after === undefined ? null : JSON.stringify(opts.after)
  );
}

async function seedGood(batchId: number, uid: string): Promise<void> {
  await exec("INSERT INTO edit_good (batch_id, user_id, created_at) VALUES (?, ?, 1)", batchId, uid);
}

const ids = (body: { items: Array<{ batchId: number }> }) => body.items.map((i) => i.batchId);

describe("maskDisplayName", () => {
  it("メールの形だけを伏せ、それ以外の名前はそのまま。空は「匿名」", () => {
    expect(maskDisplayName("foo@example.com")).toBe("f***");
    expect(maskDisplayName("プロデューサー")).toBe("プロデューサー");
    expect(maskDisplayName("@handle")).toBe("@handle");
    expect(maskDisplayName("")).toBe("匿名");
    expect(maskDisplayName(null)).toBe("匿名");
  });
});

describe("GET /edits", () => {
  it("反映済みの batch だけを新しい順に出し、1 batch を 1 行の決まった形にする", async () => {
    await insertUser(ALICE, { displayName: "alice@example.com" });
    await insertUser(BOB, { displayName: "ボブ", isBanned: true });
    await exec(
      "UPDATE users SET avatar_url = ? WHERE id = ?",
      "https://lh3.googleusercontent.com/a/photo", BOB
    );

    await seedBatch(1, { editor: ALICE, createdAt: 1000 });
    await seedHistory(1, "Song", "song-1");
    await seedHistory(1, "Idol", "idol-1");
    await seedBatch(2, { editor: BOB, createdAt: 3000, op: "revert", source: "revert", revertsBatchId: 1, summary: null });
    await seedHistory(2, "Event", "event-1");
    await seedBatch(3, { editor: ALICE, createdAt: 2000, cloudkitOk: 0 }); // 未反映 → 出さない
    await exec("UPDATE edit_batch SET reverted_at = 3000 WHERE id = 1");

    const { status, body } = await callJson("GET", "/edits?case=shape");
    expect(status).toBe(200);
    expect(body).toEqual({
      items: [
        {
          batchId: 2,
          editorDisplayName: "ボブ",
          editorAvatarUrl: "https://lh3.googleusercontent.com/a/photo",
          editorBanned: true,
          isOwnEdit: false,
          op: "revert",
          source: "revert",
          revertsBatchId: 1,
          recordType: "Event",
          recordName: "event-1",
          summary: null,
          goodCount: 0,
          hasUserGood: false,
          reverted: false,
          createdAt: 3000,
        },
        {
          batchId: 1,
          editorDisplayName: "a***",
          editorAvatarUrl: null,
          editorBanned: false,
          isOwnEdit: false,
          op: "update",
          source: "app",
          revertsBatchId: null,
          recordType: "Song", // batch の最初の op
          recordName: "song-1",
          summary: "batch 1",
          goodCount: 0,
          hasUserGood: false,
          reverted: true,
          createdAt: 1000,
        },
      ],
      total: 2,
      page: 1,
      limit: 20,
    });
    // 生の uid はどのキーにも出さない
    expect(JSON.stringify(body)).not.toContain(ALICE);
    expect(JSON.stringify(body)).not.toContain(BOB);
  });

  it("表示名が空の編集者は「匿名」。履歴が無い batch は recordType / recordName が null", async () => {
    await insertUser(ALICE, { displayName: "" });
    await seedBatch(1, { editor: ALICE });

    const { body } = await callJson("GET", "/edits?case=anon");
    expect(body.items[0]).toMatchObject({
      batchId: 1,
      editorDisplayName: "匿名",
      editorAvatarUrl: null,
      recordType: null,
      recordName: null,
    });
  });

  it("Good の数を数え、ログインしていれば自分の Good と自分の編集を返す", async () => {
    await insertUser(ALICE);
    await insertUser(BOB);
    await insertUser(VIEWER);
    await seedBatch(1, { editor: ALICE });
    await seedBatch(2, { editor: VIEWER });
    await seedGood(1, BOB);
    await seedGood(1, VIEWER);

    const anon = await callJson("GET", "/edits?case=good-anon");
    expect(anon.body.items.map((i: any) => [i.batchId, i.goodCount, i.hasUserGood, i.isOwnEdit])).toEqual([
      [2, 0, false, false],
      [1, 2, false, false],
    ]);

    const signedIn = await callJson("GET", "/edits?case=good-auth", { headers: await bearer(VIEWER) });
    expect(signedIn.body.items.map((i: any) => [i.batchId, i.goodCount, i.hasUserGood, i.isOwnEdit])).toEqual([
      [2, 0, false, true],
      [1, 2, true, false],
    ]);
  });

  it("record_type は batch のどの op に当たっても拾う (代表の op でなくてもよい)", async () => {
    await insertUser(ALICE);
    await seedBatch(1);
    await seedHistory(1, "Song", "song-1");
    await seedHistory(1, "SetlistItem", "item-1");
    await seedBatch(2);
    await seedHistory(2, "Idol", "idol-1");

    const { body } = await callJson("GET", "/edits?record_type=SetlistItem");
    expect(ids(body)).toEqual([1]);
    expect(body.items[0].recordType).toBe("Song");
    expect(body.total).toBe(1);
  });

  it("editor_id で編集者を絞る。合計も同じ条件で数える", async () => {
    await insertUser(ALICE);
    await insertUser(BOB);
    await seedBatch(1, { editor: ALICE });
    await seedBatch(2, { editor: BOB });
    await seedBatch(3, { editor: ALICE });
    await seedBatch(4, { editor: ALICE, cloudkitOk: 0 });

    const { body } = await callJson("GET", `/edits?editor_id=${ALICE}`);
    expect(ids(body)).toEqual([3, 1]);
    expect(body.total).toBe(2);
  });

  it("brand_id は編集後と編集前のどちらの brandId でも拾う", async () => {
    await insertUser(ALICE);
    await seedBatch(1);
    await seedHistory(1, "Song", "s1", { after: { brandId: "mlth" } });
    await seedBatch(2);
    await seedHistory(2, "Song", "s2", { before: { brandId: "mlth" }, after: { brandId: "cg" } });
    await seedBatch(3);
    await seedHistory(3, "Song", "s3", { before: { brandId: "cg" }, after: { title: "x" } });

    const { body } = await callJson("GET", "/edits?brand_id=mlth");
    expect(ids(body)).toEqual([2, 1]);
    expect(body.total).toBe(2);
  });

  it("絞り込みは重ねると AND になる", async () => {
    await insertUser(ALICE);
    await insertUser(BOB);
    await seedBatch(1, { editor: ALICE });
    await seedHistory(1, "Song", "s1", { after: { brandId: "mlth" } });
    await seedBatch(2, { editor: BOB });
    await seedHistory(2, "Song", "s2", { after: { brandId: "mlth" } });
    await seedBatch(3, { editor: ALICE });
    await seedHistory(3, "Idol", "i1", { after: { brandId: "mlth" } });

    const { body } = await callJson("GET", `/edits?record_type=Song&brand_id=mlth&editor_id=${ALICE}`);
    expect(ids(body)).toEqual([1]);
    expect(body.total).toBe(1);
  });

  it("page と limit で区切る。合計は全件の数", async () => {
    await insertUser(ALICE);
    for (let i = 1; i <= 5; i++) await seedBatch(i);

    const p1 = await callJson("GET", "/edits?page=1&limit=2");
    expect(p1.body).toMatchObject({ total: 5, page: 1, limit: 2 });
    expect(ids(p1.body)).toEqual([5, 4]);

    const p3 = await callJson("GET", "/edits?page=3&limit=2");
    expect(ids(p3.body)).toEqual([1]);

    const past = await callJson("GET", "/edits?page=9&limit=2");
    expect(past.body).toMatchObject({ items: [], total: 5, page: 9 });
  });

  it("page・limit は範囲に丸め、数でなければ既定値にする", async () => {
    await insertUser(ALICE);
    await seedBatch(1);

    const cases: Array<[string, number, number]> = [
      ["page=0&limit=0", 1, 1],
      ["page=-3&limit=999", 1, 50],
      ["page=abc&limit=xyz", 1, 20],
      ["page=200000&limit=10", 100000, 10],
      ["page=2.9&limit=3.9", 2, 3],
    ];
    for (const [q, page, limit] of cases) {
      const { status, body } = await callJson("GET", `/edits?${q}`);
      expect(status, q).toBe(200);
      expect({ page: body.page, limit: body.limit }, q).toEqual({ page, limit });
    }
  });
});

describe("GET /me/edits", () => {
  it("ログインしていなければ 401", async () => {
    const { status } = await callJson("GET", "/me/edits");
    expect(status).toBe(401);
  });

  it("自分の反映済みの batch だけを新しい順に返し、isOwnEdit は常に true", async () => {
    await insertUser(ALICE);
    await insertUser(BOB);
    await seedBatch(1, { editor: ALICE });
    await seedHistory(1, "Song", "song-1");
    await seedBatch(2, { editor: BOB });
    await seedBatch(3, { editor: ALICE });
    await seedBatch(4, { editor: ALICE, cloudkitOk: 0 });
    await seedGood(3, BOB);

    const { status, body } = await callJson("GET", "/me/edits", { headers: await bearer(ALICE) });
    expect(status).toBe(200);
    expect(ids(body)).toEqual([3, 1]);
    expect(body).toMatchObject({ total: 2, page: 1, limit: 20 });
    expect(body.items.every((i: any) => i.isOwnEdit === true)).toBe(true);
    expect(body.items[0]).toMatchObject({ goodCount: 1, hasUserGood: false });
    expect(body.items[1]).toMatchObject({ recordType: "Song", recordName: "song-1" });
    expect(JSON.stringify(body)).not.toContain(ALICE);
  });

  it("page と limit で区切る", async () => {
    await insertUser(ALICE);
    for (let i = 1; i <= 3; i++) await seedBatch(i);

    const { body } = await callJson("GET", "/me/edits?page=2&limit=2", { headers: await bearer(ALICE) });
    expect(ids(body)).toEqual([1]);
    expect(body).toMatchObject({ total: 3, page: 2, limit: 2 });
  });
});
