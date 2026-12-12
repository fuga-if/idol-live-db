// POST /edits (管理者の経路) が CloudKit へ送る op の「型」の確認。
//
// test/support/cloudkit.ts の模造は値しか見ないので、型を取り違えても edits_admin.test.ts は通る。
// 本物の CloudKit は型がスキーマ (tools/cloudkit_schema.ckdb) と違うレコードを、HTTP 200 のまま
// レコード単位のエラーで弾き、cloudKitModify はそれを ok: true で返す。つまり型の取り違えは
// 「200 と履歴が残るのに CloudKit には入っていない」になるので、送った op の型をここで見る。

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

async function postEdits(ops: unknown[]) {
  return callJson("POST", "/edits", { headers: await bearer(ADMIN), env: ckEnv, body: { ops } });
}

/** recordName の modify op の fields (型つき)。 */
function sentFields(recordName: string): Record<string, { value: unknown; type?: string }> {
  const op = ck.modifiedOps().find((o) => o.record.recordName === recordName);
  if (!op) throw new Error(`no modify op for ${recordName}`);
  return op.record.fields;
}

describe("POST /edits — CloudKit へ送る型", () => {
  it("Idol の数値は DOUBLE / INT64、文字列は STRING、modifiedAt は TIMESTAMP", async () => {
    ck.put("Idol", "i1", { name: "アイドル", height: 150, modifiedAt: 1 });
    const res = await postEdits([
      { op: "update", recordType: "Idol", recordName: "i1", fields: { height: 156.5, age: 17, nickname: "あだ名" } },
    ]);
    expect(res.status).toBe(200);
    const fields = sentFields("i1");
    expect(fields.height).toEqual({ value: 156.5, type: "DOUBLE" });
    expect(fields.age).toEqual({ value: 17, type: "INT64" });
    expect(fields.nickname).toEqual({ value: "あだ名", type: "STRING" });
    // 送っていない name も before から書き戻す。型は STRING
    expect(fields.name).toEqual({ value: "アイドル", type: "STRING" });
    expect(fields.modifiedAt.type).toBe("TIMESTAMP");
    expect(fields.modifiedAt.value).not.toBe(1);
  });

  it("Event の isSolo / isStreaming は INT64", async () => {
    ck.put("Event", "ev1", { name: "ライブ", isStreaming: 0 });
    const res = await postEdits([
      { op: "update", recordType: "Event", recordName: "ev1", fields: { isSolo: 1 } },
    ]);
    expect(res.status).toBe(200);
    const fields = sentFields("ev1");
    expect(fields.isSolo).toEqual({ value: 1, type: "INT64" });
    // before から書き戻す列も、値の型ではなくスキーマの型で送る
    expect(fields.isStreaming).toEqual({ value: 0, type: "INT64" });
  });

  it("新しいセトリの曲の position は INT64 (showId などの参照は STRING)", async () => {
    const res = await postEdits([
      { op: "create", recordType: "SetlistItem", fields: { showId: "sh1", songId: "s1", position: 3 } },
    ]);
    expect(res.status).toBe(200);
    const name = res.body.results[0].recordName as string;
    expect(name).toMatch(/^sli_/);
    const fields = sentFields(name);
    expect(fields.position).toEqual({ value: 3, type: "INT64" });
    expect(fields.showId).toEqual({ value: "sh1", type: "STRING" });
    expect(fields.songId).toEqual({ value: "s1", type: "STRING" });
  });

  it("delete は deletedAt と modifiedAt (TIMESTAMP) だけを送り、他の列には触れない", async () => {
    ck.put("SongVideo", "ytref_1", { songId: "s1", youtubeUrl: "https://youtu.be/abcdef" });
    const res = await postEdits([{ op: "delete", recordType: "SongVideo", recordName: "ytref_1" }]);
    expect(res.status).toBe(200);
    const fields = sentFields("ytref_1");
    expect(Object.keys(fields).sort()).toEqual(["deletedAt", "modifiedAt"]);
    expect(fields.deletedAt.type).toBe("TIMESTAMP");
    expect(fields.modifiedAt.type).toBe("TIMESTAMP");
    // ソフト削除なので、模造の上でも他の列は残る
    expect(ck.get("ytref_1")).toMatchObject({ songId: "s1", youtubeUrl: "https://youtu.be/abcdef" });
  });

  it("Song の durationSec は INT64。送っていない文字列の列は STRING で書き戻す", async () => {
    ck.put("Song", "s1", { title: "曲", durationSec: 240, lyricist: "作詞者" });
    const res = await postEdits([{ op: "update", recordType: "Song", recordName: "s1", fields: { title: "新しい曲名" } }]);
    expect(res.status).toBe(200);
    const fields = sentFields("s1");
    expect(fields.title).toEqual({ value: "新しい曲名", type: "STRING" });
    expect(fields.durationSec).toEqual({ value: 240, type: "INT64" });
    expect(fields.lyricist).toEqual({ value: "作詞者", type: "STRING" });
  });

  // 既知の不具合: ck_schema.ts の NON_STRING_FIELDS に Song.isCollab / hasKamisabiCard が無い。
  // update は before (CloudKit の現状) の全フィールドを書き戻すので、この 2 列を持つ曲は、曲名だけを
  // 直す編集でも 2 列が STRING 型で送られ、本物の CloudKit ではレコードごと弾かれる。
  it.fails("CloudKit に isCollab / hasKamisabiCard がある曲の update も INT64 で書き戻す (既知の不具合)", async () => {
    ck.put("Song", "s2", { title: "曲", isCollab: 1, hasKamisabiCard: 0 });
    const res = await postEdits([{ op: "update", recordType: "Song", recordName: "s2", fields: { title: "新しい曲名" } }]);
    expect(res.status).toBe(200);
    const fields = sentFields("s2");
    expect(fields.isCollab).toEqual({ value: 1, type: "INT64" });
    expect(fields.hasKamisabiCard).toEqual({ value: 0, type: "INT64" });
  });
});
