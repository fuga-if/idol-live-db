// ck_schema.ts の型表 (NON_STRING_FIELDS) が CloudKit スキーマの正本 (tools/cloudkit_schema.ckdb) と
// 食い違っていないかの突き合わせ。
//
// CloudKit は型がスキーマと違うレコードを HTTP 200 のままレコード単位で弾くので、型表に列を
// 足し忘れると「編集は 200 で返るのに CloudKit には入っていない」になる (Song.isCollab /
// hasKamisabiCard がそうだった)。ckdb に列を足したら、ここが落ちて型表の更新を促す。

import { env } from "cloudflare:test";
import { describe, expect, it } from "vitest";
import { ADMIN_ONLY_TYPES, OPEN_EDIT_TYPES, ckFieldType } from "../src/ck_schema";

/** ckdb から recordType ごとの「列名 → 型」を読む (システム列 ___* と GRANT 行は除く)。 */
function parseCkdb(text: string): Map<string, Map<string, string>> {
  const out = new Map<string, Map<string, string>>();
  for (const m of text.matchAll(/RECORD TYPE (\w+) \(([\s\S]*?)\n\s*\);/g)) {
    const fields = new Map<string, string>();
    for (const raw of m[2].split("\n")) {
      const line = raw.trim().replace(/,$/, "");
      const f = line.match(/^"?(\w+)"?\s+([A-Z0-9_<>]+)/);
      if (!f || f[1] === "GRANT" || f[1].startsWith("___")) continue;
      fields.set(f[1], f[2]);
    }
    out.set(m[1], fields);
  }
  return out;
}

// 型表の CKFieldType で表せない列 (LIST 型)。/edits の書き戻しでは今のところ使われない。
const NOT_REPRESENTABLE = new Set(["Users.roles"]);

describe("ck_schema.ts と cloudkit_schema.ckdb の型の突き合わせ", () => {
  const schema = parseCkdb(env.CKDB_SCHEMA);

  it("ckdb が読めている (Song に durationSec がある)", () => {
    expect(schema.get("Song")?.get("durationSec")).toBe("INT64");
  });

  it("/edits で書ける型の全列が、ckdb と同じ型で送られる", () => {
    const mismatches: string[] = [];
    for (const recordType of [...OPEN_EDIT_TYPES, ...ADMIN_ONLY_TYPES]) {
      const fields = schema.get(recordType);
      if (!fields) continue; // ckdb に無い型 (サーバ専用) は対象外
      for (const [field, type] of fields) {
        if (NOT_REPRESENTABLE.has(`${recordType}.${field}`)) continue;
        const got = ckFieldType(recordType, field);
        if (got !== type) mismatches.push(`${recordType}.${field}: ckdb=${type} ck_schema=${got}`);
      }
    }
    expect(mismatches).toEqual([]);
  });

  it("Song.isCollab / hasKamisabiCard は INT64", () => {
    expect(ckFieldType("Song", "isCollab")).toBe("INT64");
    expect(ckFieldType("Song", "hasKamisabiCard")).toBe("INT64");
  });
});
