// ルート表の登録 (routing.ts) の決めごと: パラメータは生のセグメントで渡す・正規表現の制約・
// 末尾スラッシュ・GET のルートは HEAD に応答しない。入口を通して確かめるものは entry.test.ts。

import { describe, expect, it } from "vitest";
import { rawParams } from "../src/routing";
import { call, callJson } from "./support/worker";

describe("rawParams", () => {
  it("パターンの :name の位置のセグメントを、デコードせずに返す", () => {
    expect(rawParams("/shows/:showId/songs/:songId/like", "/shows/s%2F1/songs/%E6%9B%B2/like")).toEqual({
      showId: "s%2F1",
      songId: "%E6%9B%B2",
    });
  });

  it("正規表現の中の / や {n,m} で区切りを誤らない", () => {
    expect(rawParams("/handles/:handle{[^/]{1,40}}", "/handles/shiori")).toEqual({ handle: "shiori" });
    expect(rawParams("/avatars/:file{[a-z0-9]{16}\\.(?:jpg|png|webp)}", "/avatars/0123456789abcdef.png")).toEqual({
      file: "0123456789abcdef.png",
    });
    expect(rawParams("/notes/refs/:kind{[a-z_]+}/:id", "/notes/refs/song/cg_1")).toEqual({ kind: "song", id: "cg_1" });
  });

  it("パラメータの無いパターンは空", () => {
    expect(rawParams("/polls/months", "/polls/months")).toEqual({});
  });
});

describe("ルートの照合", () => {
  it("パラメータの正規表現に合わない値は、そのルートに届かず 404", async () => {
    // /edits/:batchId は数字だけ (移行前の /^\/edits\/(\d+)\/good$/ と同じ)。
    const res = await callJson("POST", "/edits/abc/good");
    expect(res.status).toBe(404);
    expect(res.body).toEqual({ error: "Not found" });
  });

  it("method を問わないルートは、HEAD にも移行前と同じく応答する", async () => {
    // /me/marks/sync は POST 以外を 405 で返す (HEAD も)。
    expect((await call("HEAD", "/me/marks/sync")).status).toBe(405);
  });
});
