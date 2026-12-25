// CloudKit へ書くときの型付け (ck_schema.ts) と、op の組み立て (buildForceUpdate / buildSoftDelete /
// flattenCkFields) の単体テスト。
//
// CloudKit は送られた型がスキーマと違うレコードを、HTTP 200 のままレコード単位の serverErrorCode で
// 弾く。cloudKitModify はそれを ok: true のまま返す (cloudkit.test.ts) ので、型を取り違えると
// 「編集は成功と返り、履歴にも残るのに CloudKit には入っていない」になる。
// test/support/cloudkit.ts の模造は型を見ないので、ここで正本 (tools/cloudkit_schema.ckdb) と突き合わせる。

import { describe, expect, it } from "vitest";
import { ckFieldType, isKnownRecordType, type CKFieldType } from "../src/ck_schema";
import { buildForceUpdate, buildSoftDelete, flattenCkFields } from "../src/cloudkit";

// tools/cloudkit_schema.ckdb (2026-12-11 時点) から、ログイン済みユーザー / admin が /edits で書ける型
// (OPEN_EDIT_TYPES / ADMIN_ONLY_TYPES) の STRING 以外の列を写したもの。modifiedAt / deletedAt は共通なので除く。
// ckdb に列を足したらここにも足すこと (ck_schema.ts の NON_STRING_FIELDS の写しではなく、ckdb の写し)。
const CKDB_NON_STRING: Array<[recordType: string, field: string, type: CKFieldType]> = [
  ["Brand", "sortOrder", "INT64"],
  ["Event", "isSolo", "INT64"],
  ["Event", "isStreaming", "INT64"],
  ["Idol", "age", "INT64"],
  ["Idol", "isExternal", "INT64"],
  ["Idol", "sortOrder", "INT64"],
  ["Idol", "bust", "DOUBLE"],
  ["Idol", "height", "DOUBLE"],
  ["Idol", "hip", "DOUBLE"],
  ["Idol", "waist", "DOUBLE"],
  ["Idol", "weight", "DOUBLE"],
  ["IdolBrand", "isPrimary", "INT64"],
  ["IdolCast", "isCurrent", "INT64"],
  ["ImasUnit", "isPermanent", "INT64"],
  ["Show", "sortOrder", "INT64"],
  ["Song", "durationSec", "INT64"],
  ["SetlistItem", "position", "INT64"],
  ["SongVideo", "createdAt", "TIMESTAMP"],
  ["TicketSale", "sortOrder", "INT64"],
  ["Venue", "capacity", "INT64"],
  ["Venue", "sortOrder", "INT64"],
  ["VenueHall", "capacity", "INT64"],
];

// ckdb では INT64 なのに ck_schema.ts の NON_STRING_FIELDS に載っておらず STRING になる列。
// 既知の不具合 (報告済み)。直したら it.fails を外して上の表へ移す。
const CKDB_NON_STRING_MISSING: Array<[string, string, CKFieldType]> = [
  ["Song", "isCollab", "INT64"],
  ["Song", "hasKamisabiCard", "INT64"],
];

describe("ckFieldType", () => {
  it.each(CKDB_NON_STRING)("%s.%s は ckdb どおり %s", (recordType, field, type) => {
    expect(ckFieldType(recordType, field)).toBe(type);
  });

  for (const [recordType, field, type] of CKDB_NON_STRING_MISSING) {
    // 既知の不具合: ck_schema.ts が Song.isCollab / hasKamisabiCard を知らず STRING を返す。
    it.fails(`${recordType}.${field} は ckdb どおり ${type} (既知の不具合: STRING になる)`, () => {
      expect(ckFieldType(recordType, field)).toBe(type);
    });
  }

  it("modifiedAt / deletedAt はどの型でも (知らない型でも) TIMESTAMP", () => {
    for (const recordType of ["Song", "SetlistItem", "Users", "NoSuchType"]) {
      expect(ckFieldType(recordType, "modifiedAt")).toBe("TIMESTAMP");
      expect(ckFieldType(recordType, "deletedAt")).toBe("TIMESTAMP");
    }
  });

  it("query の絞り込みに使う参照列は STRING (型を間違えると 0 件になる)", () => {
    expect(ckFieldType("SetlistItem", "showId")).toBe("STRING");
    expect(ckFieldType("SetlistPerformer", "setlistItemId")).toBe("STRING");
    expect(ckFieldType("Event", "name")).toBe("STRING");
  });

  it("知らない列・知らない型は STRING", () => {
    expect(ckFieldType("Song", "title")).toBe("STRING");
    expect(ckFieldType("Song", "noSuchField")).toBe("STRING");
    expect(ckFieldType("NoSuchType", "sortOrder")).toBe("STRING");
    // 同じ名前の列でも、型が違えば別扱い (Song.sortOrder は ckdb に無い)。
    expect(ckFieldType("Song", "sortOrder")).toBe("STRING");
  });
});

describe("isKnownRecordType", () => {
  it("/edits で書ける型は既知", () => {
    for (const t of [
      "Event", "Show", "Idol", "Song", "SetlistItem", "SetlistPerformer", "SongArtist", "ShowCast",
      "SongVideo", "TicketSale",
      "Brand", "IdolBrand", "IdolCast", "ImasUnit", "UnitMember", "CastMember", "MetaData", "Users",
      "Venue", "VenueName", "VenueHall",
    ]) {
      expect(isKnownRecordType(t)).toBe(true);
    }
  });

  it("廃止した SongCall、/edits で扱わない型、空文字、大文字小文字違いは未知", () => {
    for (const t of ["SongCall", "Costume", "ShowTicket", "UnitVersion", "", "song", "SONG"]) {
      expect(isKnownRecordType(t)).toBe(false);
    }
  });
});

describe("buildForceUpdate", () => {
  it("各列に ck_schema の型を付ける。真偽値は INT64 の 0 / 1 に直す", () => {
    const op = buildForceUpdate("Event", "ev1", { name: "ライブ", isSolo: true, isStreaming: false });
    expect(op.operationType).toBe("forceUpdate");
    expect(op.record.recordType).toBe("Event");
    expect(op.record.recordName).toBe("ev1");
    expect(op.record.fields.name).toEqual({ value: "ライブ", type: "STRING" });
    expect(op.record.fields.isSolo).toEqual({ value: 1, type: "INT64" });
    expect(op.record.fields.isStreaming).toEqual({ value: 0, type: "INT64" });
  });

  it("数値の列は値をそのまま、型だけ付ける (DOUBLE を INT64 に丸めない)", () => {
    const op = buildForceUpdate("Idol", "i1", { height: 156.5, age: 17 });
    expect(op.record.fields.height).toEqual({ value: 156.5, type: "DOUBLE" });
    expect(op.record.fields.age).toEqual({ value: 17, type: "INT64" });
  });

  it("null は明示クリア (型つきで value: null を送る)。undefined は送らない", () => {
    const op = buildForceUpdate("Song", "s1", { lyricist: null, durationSec: null, composer: undefined });
    expect(op.record.fields.lyricist).toEqual({ value: null, type: "STRING" });
    expect(op.record.fields.durationSec).toEqual({ value: null, type: "INT64" });
    expect("composer" in op.record.fields).toBe(false);
  });

  it("modifiedAt は送られた値を捨てて、いまの時刻で必ず上書きする (差分同期の目印)", () => {
    const before = Date.now();
    const op = buildForceUpdate("Song", "s1", { title: "t", modifiedAt: 1 });
    const after = Date.now();
    const modifiedAt = op.record.fields.modifiedAt;
    expect(modifiedAt.type).toBe("TIMESTAMP");
    expect(typeof modifiedAt.value).toBe("number");
    expect(modifiedAt.value as number).toBeGreaterThanOrEqual(before);
    expect(modifiedAt.value as number).toBeLessThanOrEqual(after);
  });

  it("フィールドが空でも modifiedAt だけは付く", () => {
    const op = buildForceUpdate("Show", "sh1", {});
    expect(Object.keys(op.record.fields)).toEqual(["modifiedAt"]);
  });

  it("deletedAt: null (revert で復活させるときのクリア) は TIMESTAMP 型で送る", () => {
    const op = buildForceUpdate("SetlistItem", "sli1", { deletedAt: null, position: 3 });
    expect(op.record.fields.deletedAt).toEqual({ value: null, type: "TIMESTAMP" });
    expect(op.record.fields.position).toEqual({ value: 3, type: "INT64" });
  });

  // 既知の不具合: CloudKit から読んだ Song (isCollab: 1) を admin が update すると、edits.ts の
  // mergeUpdateFields が isCollab を書き戻し、ここで STRING 型が付く。
  it.fails("CloudKit から読んだ Song.isCollab / hasKamisabiCard を書き戻すときも INT64 (既知の不具合)", () => {
    const op = buildForceUpdate("Song", "s1", { title: "t", isCollab: 1, hasKamisabiCard: 0 });
    expect(op.record.fields.isCollab).toEqual({ value: 1, type: "INT64" });
    expect(op.record.fields.hasKamisabiCard).toEqual({ value: 0, type: "INT64" });
  });
});

describe("buildSoftDelete", () => {
  it("forceDelete ではなく、deletedAt と modifiedAt を同じ時刻で立てる forceUpdate", () => {
    const before = Date.now();
    const op = buildSoftDelete("SetlistPerformer", "slp1");
    expect(op.operationType).toBe("forceUpdate");
    expect(op.record.recordType).toBe("SetlistPerformer");
    expect(op.record.recordName).toBe("slp1");
    expect(Object.keys(op.record.fields).sort()).toEqual(["deletedAt", "modifiedAt"]);
    expect(op.record.fields.deletedAt.type).toBe("TIMESTAMP");
    expect(op.record.fields.modifiedAt.type).toBe("TIMESTAMP");
    expect(op.record.fields.deletedAt.value).toBe(op.record.fields.modifiedAt.value);
    expect(op.record.fields.deletedAt.value as number).toBeGreaterThanOrEqual(before);
  });
});

describe("flattenCkFields", () => {
  it("{ value, type } を値に平らにし、CloudKit のシステム列 (___*) だけを落とす", () => {
    const flat = flattenCkFields({
      ___createTime: { value: 1, type: "TIMESTAMP" },
      ___recordID: { value: "x", type: "REFERENCE" },
      title: { value: "曲", type: "STRING" },
      durationSec: { value: 240, type: "INT64" },
      modifiedAt: { value: 1700000000000, type: "TIMESTAMP" },
    });
    // modifiedAt / deletedAt は残る (落とすのは呼び出し側: mergeUpdateFields / setlist のスナップショット)。
    expect(flat).toEqual({ title: "曲", durationSec: 240, modifiedAt: 1700000000000 });
  });

  it("値の無い列は null にそろえる (undefined を残さない)", () => {
    const flat = flattenCkFields({
      note: { value: undefined },
      lyricist: { value: null },
      position: { value: 0, type: "INT64" },
      empty: { value: "" },
    } as Record<string, { value: unknown; type?: string }>);
    expect(flat).toEqual({ note: null, lyricist: null, position: 0, empty: "" });
  });

  it("buildForceUpdate で作った op を平らにすると、送った値 (真偽値は 0 / 1) に戻る", () => {
    const op = buildForceUpdate("Event", "ev1", { name: "n", isSolo: true, venue: null });
    const flat = flattenCkFields(op.record.fields);
    expect(flat).toMatchObject({ name: "n", isSolo: 1, venue: null });
    expect(typeof flat.modifiedAt).toBe("number");
  });
});
