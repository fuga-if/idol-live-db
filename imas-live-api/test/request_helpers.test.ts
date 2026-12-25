// ルートの入口で共通に使う小さな関数の単体テスト。
//   - validation.ts: クエリの正整数 / 不透明キーの長さ / お題の対象 ID の検証と、保存した JSON の読み戻し
//   - time.ts:       D1 の日時 → epoch 秒 (iOS は秒の数値でしか読めない)
//   - masking.ts / feed.ts: 公開の応答に載せる利用者 ID・表示名の丸め
// どれも多くのルートから呼ばれるので、境界をここで固定する (ルートごとの確認は各テストにある)。

import { describe, expect, it } from "vitest";
import {
  isNonEmptyString,
  parsePositiveInt,
  parseScopeIds,
  validateOpaqueKey,
  validateScopeIdsAgainstTable,
} from "../src/validation";
import { sqliteTimestampToEpochSeconds } from "../src/time";
import { maskUserRef } from "../src/masking";
import { maskDisplayName } from "../src/feed";

describe("isNonEmptyString", () => {
  it("空でない文字列だけ true", () => {
    expect(isNonEmptyString("a")).toBe(true);
    expect(isNonEmptyString(" ")).toBe(true);
    for (const v of ["", null, undefined, 0, 1, [], {}, ["a"]]) expect(isNonEmptyString(v)).toBe(false);
  });
});

describe("parsePositiveInt", () => {
  it("1 以上の整数はそのまま。上限で頭打ち", () => {
    expect(parsePositiveInt("1", 30)).toBe(1);
    expect(parsePositiveInt("50", 30, 100)).toBe(50);
    expect(parsePositiveInt("100", 30, 100)).toBe(100);
    expect(parsePositiveInt("101", 30, 100)).toBe(100);
    expect(parsePositiveInt("999999999", 30)).toBe(1000);
  });

  it("無い・0 以下・数でないものは既定値", () => {
    for (const v of [null, "", "0", "-1", "-100", "abc", "NaN", "Infinity"]) {
      expect(parsePositiveInt(v, 30)).toBe(30);
    }
  });

  it("小数や数字で始まる文字列は parseInt どおり先頭の整数部を使う", () => {
    expect(parsePositiveInt("2.9", 30)).toBe(2);
    expect(parsePositiveInt("10abc", 30)).toBe(10);
    expect(parsePositiveInt("0.5", 30)).toBe(30);
  });

  it("既定値は上限で丸めない (呼び出し側の値をそのまま返す)", () => {
    expect(parsePositiveInt(null, 0, 100000)).toBe(0);
    expect(parsePositiveInt(null, 5000, 100)).toBe(5000);
  });
});

describe("validateOpaqueKey", () => {
  it("1〜200 文字の文字列は通す", () => {
    expect(validateOpaqueKey("s", "song_id")).toBeNull();
    expect(validateOpaqueKey("x".repeat(200), "song_id")).toBeNull();
  });

  it("空・文字列以外は required、201 文字以上は長さのエラー (項目名を入れる)", () => {
    for (const v of ["", null, undefined, 1, ["s1"], { id: "s1" }]) {
      expect(validateOpaqueKey(v, "song_id")).toBe("song_id is required");
    }
    expect(validateOpaqueKey("x".repeat(201), "idol_id")).toBe("idol_id must be 200 characters or less");
  });
});

describe("parseScopeIds (保存した JSON の読み戻し)", () => {
  it("文字列の配列だけを返す", () => {
    expect(parseScopeIds('["b1","b2"]')).toEqual(["b1", "b2"]);
    expect(parseScopeIds("[]")).toEqual([]);
  });

  it("無い・壊れた JSON・配列でない・文字列以外を含むものは null (例外を投げない)", () => {
    for (const raw of [null, undefined, "", "{", "null", '"b1"', '{"0":"b1"}', "[1,2]", '["b1",null]', '[["b1"]]']) {
      expect(parseScopeIds(raw)).toBeNull();
    }
  });
});

describe("validateScopeIdsAgainstTable", () => {
  const OPTS = { minLen: 1, maxLen: 3, maxEntryLen: 5, allowDuplicates: false, table: null, fieldName: "scope_ids" } as const;

  /** D1 を使わない経路 (table: null) で、もし触ったら落とす。 */
  const noDb = new Proxy({}, { get: () => { throw new Error("DB must not be used"); } }) as unknown as D1Database;

  it("件数の下限・上限", async () => {
    expect(await validateScopeIdsAgainstTable(noDb, [], OPTS)).toEqual({ error: "scope_ids must contain at least 1 entry" });
    expect(await validateScopeIdsAgainstTable(noDb, ["a"], { ...OPTS, minLen: 2 }))
      .toEqual({ error: "scope_ids must contain at least 2 entries" });
    expect(await validateScopeIdsAgainstTable(noDb, ["a", "b", "c", "d"], OPTS))
      .toEqual({ error: "scope_ids must contain at most 3 entries" });
  });

  it("配列でないものは下限のエラー", async () => {
    for (const input of [null, undefined, "a", { 0: "a" }]) {
      expect(await validateScopeIdsAgainstTable(noDb, input, OPTS)).toEqual({ error: "scope_ids must contain at least 1 entry" });
    }
  });

  it("要素は空でない文字列で、1 件の長さに上限がある", async () => {
    for (const input of [[""], [1], ["abcdef"], ["a", null]]) {
      expect(await validateScopeIdsAgainstTable(noDb, input, OPTS)).toEqual({ error: "scope_ids entries must be non-empty strings" });
    }
  });

  it("重複は allowDuplicates: false なら弾き、true なら 1 つにまとめて保存する", async () => {
    expect(await validateScopeIdsAgainstTable(noDb, ["a", "a"], OPTS)).toEqual({ error: "scope_ids contains duplicates" });
    expect(await validateScopeIdsAgainstTable(noDb, ["b", "a", "b"], { ...OPTS, allowDuplicates: true }))
      .toEqual({ json: '["b","a"]' });
  });

  it("table: null は実在を確かめず、並びを保った JSON を返す", async () => {
    expect(await validateScopeIdsAgainstTable(noDb, ["c", "a", "b"], OPTS)).toEqual({ json: '["c","a","b"]' });
  });

  /** brands の確認に使う D1 の代役。送られた SQL とバインド値を記録し、known に載っている id だけ返す。 */
  function fakeBrands(known: string[]) {
    const calls: Array<{ sql: string; params: unknown[] }> = [];
    const db = {
      prepare(sql: string) {
        return {
          bind(...params: unknown[]) {
            return {
              async all() {
                calls.push({ sql, params });
                return { results: params.filter((p) => known.includes(p as string)).map((id) => ({ id })) };
              },
            };
          },
        };
      },
    } as unknown as D1Database;
    return { db, calls };
  }

  it("table: brands はすべて実在すれば通し、1 件でも無ければ unknown id", async () => {
    const opts = { ...OPTS, table: "brands" as const };
    const ok = fakeBrands(["765", "cg"]);
    expect(await validateScopeIdsAgainstTable(ok.db, ["765", "cg"], opts)).toEqual({ json: '["765","cg"]' });
    expect(ok.calls).toEqual([{ sql: "SELECT id FROM brands WHERE id IN (?,?)", params: ["765", "cg"] }]);

    const missing = fakeBrands(["765"]);
    expect(await validateScopeIdsAgainstTable(missing.db, ["765", "typo"], opts)).toEqual({ error: "scope_ids contains unknown id" });
  });

  it("table: brands の実在確認は重複を除いた id で数える (重複を許す設定で数が合わなくならない)", async () => {
    const fake = fakeBrands(["765"]);
    const res = await validateScopeIdsAgainstTable(fake.db, ["765", "765"], { ...OPTS, table: "brands", allowDuplicates: true });
    expect(res).toEqual({ json: '["765"]' });
    expect(fake.calls[0].params).toEqual(["765"]);
  });

  it("形の検証で落ちるものは D1 を読まない", async () => {
    const fake = fakeBrands(["765"]);
    await validateScopeIdsAgainstTable(fake.db, ["765", "765"], { ...OPTS, table: "brands" });
    await validateScopeIdsAgainstTable(fake.db, [], { ...OPTS, table: "brands" });
    expect(fake.calls).toEqual([]);
  });
});

describe("sqliteTimestampToEpochSeconds", () => {
  it("datetime('now') の形 (UTC) を epoch 秒の整数にする", () => {
    expect(sqliteTimestampToEpochSeconds("1970-01-01 00:00:00")).toBe(0);
    expect(sqliteTimestampToEpochSeconds("2026-08-05 12:00:00")).toBe(Date.UTC(2026, 7, 5, 12, 0, 0) / 1000);
    // ローカル時刻として読まない (端末やランタイムのタイムゾーンに依らない)
    expect(sqliteTimestampToEpochSeconds("2026-01-01 00:00:00") % 86400).toBe(0);
  });

  it("ミリ秒は切り捨てて秒にする (iOS は .secondsSince1970 で読む)", () => {
    expect(sqliteTimestampToEpochSeconds("2026-08-05 12:00:00.999")).toBe(Date.UTC(2026, 7, 5, 12, 0, 0) / 1000);
  });

  it("無い・読めない値は 0", () => {
    for (const v of [null, undefined, "", "not a date", "2026-13-45 99:99:99"]) {
      expect(sqliteTimestampToEpochSeconds(v)).toBe(0);
    }
  });
});

describe("maskUserRef", () => {
  it("利用者の ID は先頭 8 文字だけ残す", () => {
    expect(maskUserRef("001094.abcdef0123456789")).toBe("001094.a");
    expect(maskUserRef("dev-1234-5678")).toBe("dev-1234");
    expect(maskUserRef("short")).toBe("short");
    expect(maskUserRef("")).toBe("");
  });

  it("文字列でない (NULL の列など) は null", () => {
    for (const v of [null, undefined, 12345678901, {}]) expect(maskUserRef(v)).toBeNull();
  });
});

describe("maskDisplayName", () => {
  it("メールアドレスの表示名は、ローカル部の先頭 1 文字 + *** にする (ドメインも出さない)", () => {
    expect(maskDisplayName("producer@example.com")).toBe("p***");
    expect(maskDisplayName("a.b+tag@mail.example.co.jp")).toBe("a***");
    expect(maskDisplayName("producer@example.com")).not.toContain("example");
  });

  it("メールでない表示名はそのまま。無ければ 匿名", () => {
    expect(maskDisplayName("プロデューサー")).toBe("プロデューサー");
    expect(maskDisplayName("P@ssword")).toBe("P@ssword");
    expect(maskDisplayName(null)).toBe("匿名");
    expect(maskDisplayName("")).toBe("匿名");
  });
});
