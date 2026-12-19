// ルート表の登録 (routing.ts) の決めごと: パラメータは生のセグメントで渡す・正規表現の制約・
// 末尾スラッシュ・GET のルートは HEAD に応答しない。入口を通して確かめるものは entry.test.ts。

import { describe, expect, it } from "vitest";
import type { RouteContext } from "../src/routes/context";
import { guarded, rawParams, type Step } from "../src/routing";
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

describe("guarded (ハンドラの前段の確認)", () => {
  const ctx = {} as RouteContext;
  const pass =
    <T extends object>(log: string[], name: string, out: T): Step<T> =>
    () => {
      log.push(name);
      return out;
    };
  const stop =
    (log: string[], name: string, status: number): Step<object> =>
    () => {
      log.push(name);
      return new Response(null, { status });
    };

  it("書いた順に走らせ、渡す値をまとめてハンドラに渡す", async () => {
    const log: string[] = [];
    const handler = guarded(pass(log, "a", { a: 1 }), pass(log, "b", { b: "x" }))(async (_c, vars, p) => {
      log.push("handler");
      return Response.json({ ...vars, p });
    });
    const res = await handler(ctx, { id: "1" });
    expect(log).toEqual(["a", "b", "handler"]);
    expect(await res?.json()).toEqual({ a: 1, b: "x", p: { id: "1" } });
  });

  it("応答を返した確認で止め、後ろの確認とハンドラは呼ばない (先に書いた方の応答が返る)", async () => {
    const log: string[] = [];
    const handler = guarded(stop(log, "decode", 400), stop(log, "auth", 401))(() => {
      log.push("handler");
      return null;
    });
    expect((await handler(ctx, {}))?.status).toBe(400);
    expect(log).toEqual(["decode"]);
  });

  it("ハンドラの null (次のルートへ) はそのまま返す", async () => {
    expect(await guarded(pass([], "a", {}))(() => null)(ctx, {})).toBeNull();
  });
});

describe("前段の確認の順 (ルートごとに移す前と同じ)", () => {
  it("パスの値を先に確かめるルート: 壊れた符号化は未ログインでも 400", async () => {
    // POST /polls/:id/votes は poll_id → 認証の順。
    const res = await callJson("POST", "/polls/%E0%A4/votes");
    expect(res.status).toBe(400);
    expect(res.body).toEqual({ error: "invalid poll_id" });
  });

  it("認証を先にするルート: 未ログインは 401 (パスの値は見ない)", async () => {
    // POST /songs/:id/lyrics-report は認証 → song_id の順。
    const res = await callJson("POST", "/songs/%E0%A4/lyrics-report");
    expect(res.status).toBe(401);
  });
});
