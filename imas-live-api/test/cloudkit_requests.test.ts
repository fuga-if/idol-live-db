// CloudKit への要求 (cloudkit.ts) のうち、test/cloudkit.test.ts と各ルートのテストで通っていない分。
//   - S2S 署名: 日付・本文の SHA-256・path を結んだ文を P-256 で署名し、DER で送る (公開鍵で検証できること)
//   - 鍵が読めないときの扱い (各関数とも例外を投げずに ok: false)
//   - lookup / query / 最新 modifiedAt / 差分読み (Pデスク) の応答の読み方とページ送り
//   - forceUpdate の組み立てと、フィールドの平坦化

import { fetchMock } from "./support/fetch_mock";
import { beforeAll, describe, expect, it } from "vitest";
import {
  buildForceUpdate,
  cloudKitChangesSince,
  cloudKitLatestModifiedAt,
  cloudKitLookup,
  cloudKitModify,
  cloudKitQuery,
  flattenCkFields,
} from "../src/cloudkit";
import { base64ToBytes, bytesToBase64, sha256, utf8 } from "../src/bytes";

const CK_ORIGIN = "https://api.apple-cloudkit.com";
const PREFIX = "/database/1/iCloud.com.fugaif.ImasLiveDB/production/public/records";
const PATHS = { modify: `${PREFIX}/modify`, lookup: `${PREFIX}/lookup`, query: `${PREFIX}/query` };
const BAD_PEM = "-----BEGIN PRIVATE KEY-----\nbm90IGEga2V5\n-----END PRIVATE KEY-----";

let pem = "";
let publicKey: CryptoKey;

beforeAll(async () => {
  const pair = (await crypto.subtle.generateKey({ name: "ECDSA", namedCurve: "P-256" }, true, ["sign", "verify"])) as CryptoKeyPair;
  publicKey = pair.publicKey;
  const der = new Uint8Array((await crypto.subtle.exportKey("pkcs8", pair.privateKey)) as ArrayBuffer);
  let bin = "";
  for (const b of der) bin += String.fromCharCode(b);
  pem = `-----BEGIN PRIVATE KEY-----\n${btoa(bin)}\n-----END PRIVATE KEY-----`;
});

interface Seen {
  body: any;
  rawBody: string;
  headers: Record<string, string>;
}

/** undici の要求の headers は配列 (平ら / 組) かオブジェクトで来るので、小文字の鍵のオブジェクトにそろえる。 */
function normalizeHeaders(h: unknown): Record<string, string> {
  const out: Record<string, string> = {};
  if (!h) return out;
  if (Array.isArray(h)) {
    if (h.length && Array.isArray(h[0])) {
      for (const [k, v] of h as Array<[string, string]>) out[String(k).toLowerCase()] = String(v);
    } else {
      for (let i = 0; i + 1 < h.length; i += 2) out[String(h[i]).toLowerCase()] = String(h[i + 1]);
    }
    return out;
  }
  if (h instanceof Headers) {
    h.forEach((v, k) => (out[k.toLowerCase()] = v));
    return out;
  }
  for (const [k, v] of Object.entries(h as Record<string, unknown>)) out[k.toLowerCase()] = String(v);
  return out;
}

/** path への POST を、返す中身を順に決めて受ける。受けた要求を返す。 */
function serve(path: string, replies: Array<{ status?: number; body: unknown }>): Seen[] {
  const seen: Seen[] = [];
  for (const r of replies) {
    fetchMock
      .get(CK_ORIGIN)
      .intercept({ path, method: "POST" })
      .reply((req: { body?: unknown; headers?: unknown }) => {
        const rawBody = String(req.body ?? "");
        seen.push({ rawBody, body: JSON.parse(rawBody), headers: normalizeHeaders(req.headers) });
        return { statusCode: r.status ?? 200, data: typeof r.body === "string" ? r.body : JSON.stringify(r.body) };
      });
  }
  return seen;
}

/** DER の SEQUENCE { INTEGER r, INTEGER s } を r||s (各 32 バイト) に戻す。 */
function derToRaw(der: Uint8Array): Uint8Array {
  expect(der[0]).toBe(0x30);
  let i = 2;
  const ints: Uint8Array[] = [];
  for (let n = 0; n < 2; n++) {
    expect(der[i]).toBe(0x02);
    const len = der[i + 1];
    let v = der.subarray(i + 2, i + 2 + len);
    // 先頭の 0x00 は符号のための詰め物。付けるのは最上位ビットが立っているときだけ
    if (v[0] === 0x00) {
      expect(v.length).toBeGreaterThan(1);
      expect(v[1] & 0x80).toBe(0x80);
      v = v.subarray(1);
    } else {
      expect(v[0] & 0x80).toBe(0);
    }
    expect(v.length).toBeLessThanOrEqual(32);
    const padded = new Uint8Array(32);
    padded.set(v, 32 - v.length);
    ints.push(padded);
    i += 2 + len;
  }
  expect(i).toBe(der.length);
  expect(der[1]).toBe(der.length - 2);
  const raw = new Uint8Array(64);
  raw.set(ints[0], 0);
  raw.set(ints[1], 32);
  return raw;
}

describe("S2S 署名", () => {
  it("日付:本文の SHA-256:path を署名し、公開鍵で検証できる DER で送る (何度送っても毎回正しい)", async () => {
    const N = 12;
    const seen = serve(PATHS.modify, Array.from({ length: N }, () => ({ body: { records: [] } })));
    for (let n = 0; n < N; n++) {
      expect(await cloudKitModify([buildForceUpdate("Song", `s${n}`, { title: "t" })], "key-id-1", pem)).toEqual({ ok: true });
    }
    expect(seen).toHaveLength(N);
    for (const s of seen) {
      expect(s.headers["content-type"]).toBe("application/json");
      expect(s.headers["x-apple-cloudkit-request-keyid"]).toBe("key-id-1");
      const date = s.headers["x-apple-cloudkit-request-iso8601date"];
      expect(date).toMatch(/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$/); // ミリ秒は付けない
      const bodyHash = bytesToBase64(await sha256(utf8(s.rawBody)));
      const message = utf8(`${date}:${bodyHash}:${PATHS.modify}`);
      const raw = derToRaw(base64ToBytes(s.headers["x-apple-cloudkit-request-signaturev1"]));
      expect(await crypto.subtle.verify({ name: "ECDSA", hash: "SHA-256" }, publicKey, raw, message)).toBe(true);
    }
  });

  it("鍵が読めなければ、どの関数も送らずに ok: false で sign error を返す", async () => {
    const op = [buildForceUpdate("Song", "s1", { title: "t" })];
    const results = [
      await cloudKitModify(op, "k", BAD_PEM),
      await cloudKitLookup(["s1"], "k", BAD_PEM),
      await cloudKitQuery("SetlistItem", "showId", "sh1", "k", BAD_PEM),
      await cloudKitLatestModifiedAt("Song", "k", BAD_PEM),
      await cloudKitChangesSince("Song", 0, [], "k", BAD_PEM),
    ];
    for (const r of results) {
      expect(r.ok).toBe(false);
      expect((r as { error: string }).error).toMatch(/^sign error: /);
    }
  });
});

describe("cloudKitLookup", () => {
  it("空なら送らずに空の Map を返す", async () => {
    const res = await cloudKitLookup([], "k", pem);
    expect(res.ok).toBe(true);
    expect(res.records!.size).toBe(0);
  });

  it("recordName を並べて送り、無いレコードと fields の無い行は載せない", async () => {
    const seen = serve(PATHS.lookup, [{
      body: {
        records: [
          { recordType: "Song", recordName: "s1", fields: { title: { value: "a" } } },
          { recordName: "s2", serverErrorCode: "NOT_FOUND" },
          { recordType: "Song", recordName: "s3" },
        ],
      },
    }]);
    const res = await cloudKitLookup(["s1", "s2", "s3"], "k", pem);
    expect(seen[0].body).toEqual({ records: [{ recordName: "s1" }, { recordName: "s2" }, { recordName: "s3" }] });
    expect(res.ok).toBe(true);
    expect([...res.records!.keys()]).toEqual(["s1"]);
    expect(res.records!.get("s1")).toEqual({ recordType: "Song", recordName: "s1", fields: { title: { value: "a" } } });
  });

  it("HTTP の失敗は本文の先頭 300 文字つきで ok: false。本文が JSON でなければ空として扱う", async () => {
    serve(PATHS.lookup, [{ status: 500, body: "x".repeat(400) }, { body: "not json" }]);
    const failed = await cloudKitLookup(["s1"], "k", pem);
    expect(failed).toEqual({ ok: false, error: `CloudKit HTTP 500: ${"x".repeat(300)}` });
    const unreadable = await cloudKitLookup(["s1"], "k", pem);
    expect(unreadable.ok).toBe(true);
    expect(unreadable.records!.size).toBe(0);
  });
});

describe("cloudKitQuery", () => {
  it("フィールドの型を付けた等値条件で引き、continuationMarker を辿って全部集める。論理削除と失敗行は除く", async () => {
    const seen = serve(PATHS.query, [
      {
        body: {
          records: [
            { recordType: "SetlistItem", recordName: "a", fields: { showId: { value: "sh1" } } },
            { recordType: "SetlistItem", recordName: "gone", fields: { deletedAt: { value: 5 } } },
            { recordName: "err", serverErrorCode: "ACCESS_DENIED" },
          ],
          continuationMarker: "next-1",
        },
      },
      {
        body: {
          records: [
            { recordType: "SetlistItem", recordName: "b", fields: { showId: { value: "sh1" }, deletedAt: { value: null } } },
            { recordType: "SetlistItem", fields: {} },
          ],
        },
      },
    ]);
    const res = await cloudKitQuery("SetlistItem", "showId", "sh1", "k", pem);
    expect(res.ok).toBe(true);
    expect(res.records!.map((r) => r.recordName)).toEqual(["a", "b"]);
    expect(seen).toHaveLength(2);
    expect(seen[0].body).toEqual({
      query: {
        recordType: "SetlistItem",
        filterBy: [{ fieldName: "showId", comparator: "EQUALS", fieldValue: { value: "sh1", type: "STRING" } }],
      },
      resultsLimit: 200,
    });
    expect(seen[1].body.continuationMarker).toBe("next-1");
  });

  it("数値のフィールドは ck_schema の型で送る", async () => {
    const seen = serve(PATHS.query, [{ body: { records: [] } }]);
    await cloudKitQuery("SetlistItem", "position", 3, "k", pem);
    expect(seen[0].body.query.filterBy[0].fieldValue).toEqual({ value: 3, type: "INT64" });
  });

  it("途中のページで HTTP が失敗したら、集めた分も捨てて ok: false", async () => {
    serve(PATHS.query, [
      { body: { records: [{ recordType: "SetlistItem", recordName: "a", fields: {} }], continuationMarker: "m" } },
      { status: 503, body: "busy" },
    ]);
    expect(await cloudKitQuery("SetlistItem", "showId", "sh1", "k", pem)).toEqual({ ok: false, error: "CloudKit HTTP 503: busy" });
  });
});

describe("cloudKitLatestModifiedAt", () => {
  it("modifiedAt の新しい順に 1 件だけ、列は modifiedAt だけを頼む", async () => {
    const seen = serve(PATHS.query, [{ body: { records: [{ fields: { modifiedAt: { value: 1_700_000_000_000 } } }] } }]);
    expect(await cloudKitLatestModifiedAt("Song", "k", pem)).toEqual({ ok: true, modifiedAt: 1_700_000_000_000 });
    expect(seen[0].body).toEqual({
      query: {
        recordType: "Song",
        filterBy: [{ fieldName: "modifiedAt", comparator: "GREATER_THAN", fieldValue: { value: 0, type: "TIMESTAMP" } }],
        sortBy: [{ fieldName: "modifiedAt", ascending: false }],
      },
      resultsLimit: 1,
      desiredKeys: ["modifiedAt"],
    });
  });

  it("レコードが無ければ null、失敗行・値の無い行・読めない本文・通信の失敗は ok: false", async () => {
    serve(PATHS.query, [
      { body: { records: [] } },
      { body: { records: [{ serverErrorCode: "ZONE_NOT_FOUND" }] } },
      { body: { records: [{ fields: { modifiedAt: { value: "soon" } } }] } },
      { body: { nope: true } },
      { status: 401, body: "auth" },
    ]);
    expect(await cloudKitLatestModifiedAt("Song", "k", pem)).toEqual({ ok: true, modifiedAt: null });
    expect(await cloudKitLatestModifiedAt("Song", "k", pem)).toEqual({ ok: false, error: "no modifiedAt: ZONE_NOT_FOUND" });
    expect(await cloudKitLatestModifiedAt("Song", "k", pem)).toEqual({ ok: false, error: "no modifiedAt: missing field" });
    expect(await cloudKitLatestModifiedAt("Song", "k", pem)).toEqual({ ok: false, error: "unreadable body" });
    expect(await cloudKitLatestModifiedAt("Song", "k", pem)).toEqual({ ok: false, error: "CloudKit HTTP 401: auth" });
  });

  it("つながらなければ fetch error", async () => {
    fetchMock.get(CK_ORIGIN).intercept({ path: PATHS.query, method: "POST" }).replyWithError(new Error("boom"));
    const res = await cloudKitLatestModifiedAt("Song", "k", pem);
    expect(res.ok).toBe(false);
    expect((res as { error: string }).error).toMatch(/^fetch error: /);
  });
});

describe("cloudKitChangesSince", () => {
  it("since より後を古い順に読み、作成時刻・論理削除を付けて返す。頼む列は重ねない", async () => {
    const seen = serve(PATHS.query, [
      {
        body: {
          records: [
            { recordName: "s1", fields: { modifiedAt: { value: 11 }, title: { value: "a" } }, created: { timestamp: 7 } },
            { recordName: "s2", fields: { modifiedAt: { value: 12 }, deletedAt: { value: 12 } } },
            { recordName: "s3", fields: { title: { value: "no time" } } },
            { recordName: "s4", serverErrorCode: "NOT_FOUND" },
          ],
          continuationMarker: "p2",
        },
      },
      { body: { records: [{ recordName: "s5", fields: { modifiedAt: { value: 13 }, deletedAt: { value: null } } }] } },
    ]);
    const res = await cloudKitChangesSince("Song", 10, ["title", "modifiedAt"], "k", pem);
    expect(res).toEqual({
      ok: true,
      truncated: false,
      records: [
        { recordName: "s1", fields: { modifiedAt: { value: 11 }, title: { value: "a" } }, created: 7, modifiedAt: 11, deleted: false },
        { recordName: "s2", fields: { modifiedAt: { value: 12 }, deletedAt: { value: 12 } }, created: null, modifiedAt: 12, deleted: true },
        { recordName: "s5", fields: { modifiedAt: { value: 13 }, deletedAt: { value: null } }, created: null, modifiedAt: 13, deleted: false },
      ],
    });
    expect(seen[0].body).toEqual({
      query: {
        recordType: "Song",
        filterBy: [{ fieldName: "modifiedAt", comparator: "GREATER_THAN", fieldValue: { value: 10, type: "TIMESTAMP" } }],
        sortBy: [{ fieldName: "modifiedAt", ascending: true }],
      },
      resultsLimit: 200,
      desiredKeys: ["title", "modifiedAt", "deletedAt"],
    });
    expect(seen[1].body.continuationMarker).toBe("p2");
  });

  it("maxPages で打ち切ったら truncated", async () => {
    const page = (n: number) => ({ body: { records: [{ recordName: `r${n}`, fields: { modifiedAt: { value: n } } }], continuationMarker: `m${n}` } });
    const seen = serve(PATHS.query, [page(1), page(2)]);
    const res = await cloudKitChangesSince("Song", 0, [], "k", pem, 2);
    expect(res.ok && res.truncated).toBe(true);
    expect(res.ok && res.records.map((r) => r.recordName)).toEqual(["r1", "r2"]);
    expect(seen).toHaveLength(2);
  });

  it("読めない本文・HTTP の失敗・通信の失敗は ok: false", async () => {
    serve(PATHS.query, [{ body: "<html>" }, { status: 500, body: "oops" }]);
    expect(await cloudKitChangesSince("Song", 0, [], "k", pem)).toEqual({ ok: false, error: "unreadable body" });
    expect(await cloudKitChangesSince("Song", 0, [], "k", pem)).toEqual({ ok: false, error: "CloudKit HTTP 500: oops" });
    fetchMock.get(CK_ORIGIN).intercept({ path: PATHS.query, method: "POST" }).replyWithError(new Error("down"));
    const res = await cloudKitChangesSince("Song", 0, [], "k", pem);
    expect(res.ok).toBe(false);
    expect((res as { error: string }).error).toMatch(/^fetch error: /);
  });
});

describe("フィールドの組み立て", () => {
  it("forceUpdate は undefined を送らず、null は消す指示、真偽は 0/1、modifiedAt はいまの時刻で上書きする", () => {
    const before = Date.now();
    const op = buildForceUpdate("Idol", "i1", {
      name: "名前",
      age: 17,
      isExternal: true,
      height: null,
      memo: undefined,
      modifiedAt: 1,
    });
    expect(op.operationType).toBe("forceUpdate");
    expect(op.record.recordType).toBe("Idol");
    expect(op.record.recordName).toBe("i1");
    const { modifiedAt, ...rest } = op.record.fields;
    expect(rest).toEqual({
      name: { value: "名前", type: "STRING" },
      age: { value: 17, type: "INT64" },
      isExternal: { value: 1, type: "INT64" },
      height: { value: null, type: "DOUBLE" },
    });
    expect(modifiedAt.type).toBe("TIMESTAMP");
    expect(modifiedAt.value as number).toBeGreaterThanOrEqual(before);
  });

  it("平坦化はシステムの ___ 列を落とし、値の無い列は null にする", () => {
    expect(
      flattenCkFields({
        title: { value: "a" },
        ___createTime: { value: 1 },
        empty: { value: undefined },
        nothing: null as unknown as { value: unknown },
      })
    ).toEqual({ title: "a", empty: null, nothing: null });
  });
});
