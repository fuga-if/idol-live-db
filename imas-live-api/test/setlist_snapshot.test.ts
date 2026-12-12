// セトリ編集の show 単位スナップショット (setlist_snapshot.ts) の単体テスト。
//
// edit_history の ShowSetlist 行は、セトリを巻き戻すときの唯一の元になる (revert.ts)。
// before を取り違えると、巻き戻しが別の曲で上書きしたり、残すべき曲を消したりする。
// POST /edits と revert を通した確認は edits_admin.test.ts / revert.test.ts にあるので、
// ここでは 2 つの関数の境界 (並び・除外・失敗・他の show) を直接固定する。

import { afterEach, beforeAll, beforeEach, describe, expect, it, vi } from "vitest";
import {
  SETLIST_RECORD_TYPES,
  SHOW_SETLIST_TYPE,
  applyOpsToSnapshot,
  fetchShowSetlistSnapshot,
  type ShowSetlistSnapshot,
} from "../src/setlist_snapshot";
import { FakeCloudKit, testCloudKitKey } from "./support/cloudkit";

type Op = Parameters<typeof applyOpsToSnapshot>[1][number];

function snapshot(): ShowSetlistSnapshot {
  return {
    showId: "sh1",
    items: [
      { recordName: "sli_a", fields: { showId: "sh1", songId: "s1", position: 1 } },
      { recordName: "sli_b", fields: { showId: "sh1", songId: "s2", position: 2 } },
    ],
    performers: [
      { recordName: "slp_a", fields: { setlistItemId: "sli_a", idolId: "i1" } },
      { recordName: "slp_b", fields: { setlistItemId: "sli_b", idolId: "i2" } },
    ],
  };
}

describe("定数", () => {
  it("スナップショットの対象はセトリの 2 型だけ。行の型名は ShowSetlist", () => {
    expect([...SETLIST_RECORD_TYPES].sort()).toEqual(["SetlistItem", "SetlistPerformer"]);
    expect(SHOW_SETLIST_TYPE).toBe("ShowSetlist");
  });
});

describe("applyOpsToSnapshot (編集後のスナップショットの再構成)", () => {
  it("op が無ければ before と同じ中身を返す", () => {
    expect(applyOpsToSnapshot(snapshot(), [])).toEqual(snapshot());
  });

  it("create は足し、update は送ったフィールドで置き換え、delete は外す", () => {
    const ops: Op[] = [
      { op: "create", recordType: "SetlistItem", recordName: "sli_c", fields: { showId: "sh1", songId: "s3", position: 3 } },
      { op: "update", recordType: "SetlistItem", recordName: "sli_a", fields: { showId: "sh1", songId: "s1", position: 9 } },
      { op: "delete", recordType: "SetlistItem", recordName: "sli_b", fields: {} },
      { op: "create", recordType: "SetlistPerformer", recordName: "slp_c", fields: { setlistItemId: "sli_c", idolId: "i3" } },
      { op: "delete", recordType: "SetlistPerformer", recordName: "slp_b", fields: {} },
    ];
    const after = applyOpsToSnapshot(snapshot(), ops);
    expect(after.showId).toBe("sh1");
    expect(after.items).toEqual([
      { recordName: "sli_a", fields: { showId: "sh1", songId: "s1", position: 9 } },
      { recordName: "sli_c", fields: { showId: "sh1", songId: "s3", position: 3 } },
    ]);
    expect(after.performers).toEqual([
      { recordName: "slp_a", fields: { setlistItemId: "sli_a", idolId: "i1" } },
      { recordName: "slp_c", fields: { setlistItemId: "sli_c", idolId: "i3" } },
    ]);
  });

  it("update の fields は丸ごと置き換える (呼び出し側が before とマージ済みの全フィールドを渡す前提)", () => {
    const after = applyOpsToSnapshot(snapshot(), [
      { op: "update", recordType: "SetlistItem", recordName: "sli_a", fields: { position: 4 } },
    ]);
    expect(after.items.find((i) => i.recordName === "sli_a")?.fields).toEqual({ position: 4 });
  });

  it("送られた modifiedAt / deletedAt はスナップショットに入れない", () => {
    const after = applyOpsToSnapshot(snapshot(), [
      {
        op: "update", recordType: "SetlistItem", recordName: "sli_a",
        fields: { showId: "sh1", songId: "s1", position: 1, modifiedAt: 123, deletedAt: null },
      },
      { op: "create", recordType: "SetlistPerformer", recordName: "slp_x", fields: { setlistItemId: "sli_a", idolId: "i9", modifiedAt: 1 } },
    ]);
    expect(after.items.find((i) => i.recordName === "sli_a")?.fields).toEqual({ showId: "sh1", songId: "s1", position: 1 });
    expect(after.performers.find((p) => p.recordName === "slp_x")?.fields).toEqual({ setlistItemId: "sli_a", idolId: "i9" });
  });

  it("セトリ以外の型の op は無視する (同じ batch の Show の編集などを混ぜない)", () => {
    const after = applyOpsToSnapshot(snapshot(), [
      { op: "update", recordType: "Show", recordName: "sh1", fields: { name: "x" } },
      { op: "delete", recordType: "Song", recordName: "sli_a", fields: {} },
    ]);
    expect(after).toEqual(snapshot());
  });

  it("同じレコードへの op は後のものが勝つ (足してから消す・消してから足す)", () => {
    const after = applyOpsToSnapshot(snapshot(), [
      { op: "create", recordType: "SetlistItem", recordName: "sli_c", fields: { position: 3 } },
      { op: "delete", recordType: "SetlistItem", recordName: "sli_c", fields: {} },
      { op: "delete", recordType: "SetlistItem", recordName: "sli_a", fields: {} },
      { op: "create", recordType: "SetlistItem", recordName: "sli_a", fields: { position: 7 } },
    ]);
    expect(after.items.map((i) => [i.recordName, i.fields.position])).toEqual([["sli_a", 7], ["sli_b", 2]]);
  });

  it("無いレコードの delete は何もしない", () => {
    const after = applyOpsToSnapshot(snapshot(), [
      { op: "delete", recordType: "SetlistItem", recordName: "sli_none", fields: {} },
      { op: "delete", recordType: "SetlistPerformer", recordName: "slp_none", fields: {} },
    ]);
    expect(after).toEqual(snapshot());
  });

  it("並びは recordName の順 (op の順や before の並びに依らない)", () => {
    const before: ShowSetlistSnapshot = {
      showId: "sh1",
      items: [
        { recordName: "sli_z", fields: {} },
        { recordName: "sli_m", fields: {} },
      ],
      performers: [],
    };
    const after = applyOpsToSnapshot(before, [
      { op: "create", recordType: "SetlistItem", recordName: "sli_a", fields: {} },
      { op: "create", recordType: "SetlistPerformer", recordName: "slp_b", fields: {} },
      { op: "create", recordType: "SetlistPerformer", recordName: "slp_a", fields: {} },
    ]);
    expect(after.items.map((i) => i.recordName)).toEqual(["sli_a", "sli_m", "sli_z"]);
    expect(after.performers.map((p) => p.recordName)).toEqual(["slp_a", "slp_b"]);
  });

  it("before (= edit_history.before_json に入る値) を書き換えない", () => {
    const before = snapshot();
    const copy = JSON.parse(JSON.stringify(before));
    applyOpsToSnapshot(before, [
      { op: "update", recordType: "SetlistItem", recordName: "sli_a", fields: { position: 99 } },
      { op: "delete", recordType: "SetlistItem", recordName: "sli_b", fields: {} },
      { op: "delete", recordType: "SetlistPerformer", recordName: "slp_a", fields: {} },
    ]);
    expect(before).toEqual(copy);
  });

  it("返した after の fields を書き換えても before に波及しない (浅いコピーの共有をしない)", () => {
    const before = snapshot();
    const after = applyOpsToSnapshot(before, []);
    after.items[0].fields.position = 42;
    after.performers[0].fields.idolId = "changed";
    expect(before.items[0].fields.position).toBe(1);
    expect(before.performers[0].fields.idolId).toBe("i1");
  });
});

describe("fetchShowSetlistSnapshot (編集前のセトリの権威取得)", () => {
  const ck = new FakeCloudKit();
  let pem = "";

  beforeAll(async () => {
    pem = await testCloudKitKey();
    ck.install();
  });

  beforeEach(() => ck.reset());
  afterEach(() => vi.restoreAllMocks());

  it("その show の曲と、その曲に付いた出演者だけを recordName の順で集める", async () => {
    ck.put("SetlistItem", "sli_b", { showId: "sh1", songId: "s2", position: 2 });
    ck.put("SetlistItem", "sli_a", { showId: "sh1", songId: "s1", position: 1 });
    ck.put("SetlistItem", "sli_other", { showId: "sh2", songId: "s9", position: 1 });
    ck.put("SetlistPerformer", "slp_b", { setlistItemId: "sli_a", idolId: "i2" });
    ck.put("SetlistPerformer", "slp_a", { setlistItemId: "sli_b", idolId: "i1" });
    ck.put("SetlistPerformer", "slp_other", { setlistItemId: "sli_other", idolId: "i3" });

    const res = await fetchShowSetlistSnapshot("sh1", "key", pem);
    expect(res).toEqual({
      ok: true,
      snapshot: {
        showId: "sh1",
        items: [
          { recordName: "sli_a", fields: { showId: "sh1", songId: "s1", position: 1 } },
          { recordName: "sli_b", fields: { showId: "sh1", songId: "s2", position: 2 } },
        ],
        performers: [
          { recordName: "slp_a", fields: { setlistItemId: "sli_b", idolId: "i1" } },
          { recordName: "slp_b", fields: { setlistItemId: "sli_a", idolId: "i2" } },
        ],
      },
    });
  });

  it("modifiedAt / deletedAt / システム列はスナップショットに入れない", async () => {
    ck.put("SetlistItem", "sli_a", {
      showId: "sh1", songId: "s1", position: 1, modifiedAt: 1700000000000, deletedAt: null, ___createTime: 1,
    });
    ck.put("SetlistPerformer", "slp_a", { setlistItemId: "sli_a", idolId: "i1", modifiedAt: 1700000000000 });

    const res = await fetchShowSetlistSnapshot("sh1", "key", pem);
    if (!res.ok) throw new Error(res.error);
    expect(res.snapshot.items).toEqual([{ recordName: "sli_a", fields: { showId: "sh1", songId: "s1", position: 1 } }]);
    expect(res.snapshot.performers).toEqual([{ recordName: "slp_a", fields: { setlistItemId: "sli_a", idolId: "i1" } }]);
  });

  it("ソフト削除済みの曲・出演者は現状に含めない (消した曲の出演者も引かない)", async () => {
    ck.put("SetlistItem", "sli_live", { showId: "sh1", songId: "s1", position: 1 });
    ck.put("SetlistItem", "sli_gone", { showId: "sh1", songId: "s2", position: 2, deletedAt: 1700000000000 });
    ck.put("SetlistPerformer", "slp_live", { setlistItemId: "sli_live", idolId: "i1" });
    ck.put("SetlistPerformer", "slp_gone", { setlistItemId: "sli_live", idolId: "i2", deletedAt: 1700000000000 });
    ck.put("SetlistPerformer", "slp_of_gone_item", { setlistItemId: "sli_gone", idolId: "i3" });

    const res = await fetchShowSetlistSnapshot("sh1", "key", pem);
    if (!res.ok) throw new Error(res.error);
    expect(res.snapshot.items.map((i) => i.recordName)).toEqual(["sli_live"]);
    expect(res.snapshot.performers.map((p) => p.recordName)).toEqual(["slp_live"]);
    // 問い合わせは 曲 1 回 + 生きている曲ごとに 1 回
    expect(ck.count("query")).toBe(2);
  });

  it("問い合わせは showId / setlistItemId の等値で、型は STRING", async () => {
    ck.put("SetlistItem", "sli_a", { showId: "sh1", songId: "s1", position: 1 });
    await fetchShowSetlistSnapshot("sh1", "key", pem);
    const queries = ck.requests.filter((r) => r.endpoint === "query").map((r) => r.body.query);
    expect(queries).toEqual([
      {
        recordType: "SetlistItem",
        filterBy: [{ fieldName: "showId", comparator: "EQUALS", fieldValue: { value: "sh1", type: "STRING" } }],
      },
      {
        recordType: "SetlistPerformer",
        filterBy: [{ fieldName: "setlistItemId", comparator: "EQUALS", fieldValue: { value: "sli_a", type: "STRING" } }],
      },
    ]);
  });

  it("曲の無い show は空のスナップショット (出演者は引きに行かない)", async () => {
    ck.put("SetlistItem", "sli_other", { showId: "sh2", songId: "s1", position: 1 });
    const res = await fetchShowSetlistSnapshot("sh1", "key", pem);
    expect(res).toEqual({ ok: true, snapshot: { showId: "sh1", items: [], performers: [] } });
    expect(ck.count("query")).toBe(1);
  });

  it("曲の問い合わせに失敗したら ok: false (空のセトリとして扱わない)", async () => {
    ck.put("SetlistItem", "sli_a", { showId: "sh1", songId: "s1", position: 1 });
    ck.failNext("query");
    const res = await fetchShowSetlistSnapshot("sh1", "key", pem);
    expect(res.ok).toBe(false);
    if (res.ok) return;
    expect(res.error).toMatch(/^setlist items query: CloudKit HTTP 503/);
  });

  it("出演者の問い合わせに失敗したら ok: false (出演者の欠けたスナップショットを返さない)", async () => {
    ck.put("SetlistItem", "sli_a", { showId: "sh1", songId: "s1", position: 1 });
    ck.put("SetlistPerformer", "slp_a", { setlistItemId: "sli_a", idolId: "i1" });
    // 1 回目 (曲) は模造へ通し、2 回目 (出演者) だけ 503 を返す。
    const realFetch = globalThis.fetch;
    let calls = 0;
    const spy = vi.spyOn(globalThis, "fetch").mockImplementation(async (input, init) => {
      calls += 1;
      if (calls === 1) return realFetch(input, init);
      return new Response("unavailable", { status: 503 });
    });
    try {
      const res = await fetchShowSetlistSnapshot("sh1", "key", pem);
      expect(res.ok).toBe(false);
      if (res.ok) return;
      expect(res.error).toMatch(/^setlist performers query: CloudKit HTTP 503/);
      expect(calls).toBe(2);
    } finally {
      spy.mockRestore();
    }
  });
});
