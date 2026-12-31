// ルート表の説明 (Route.doc) から作る OpenAPI の spec。openapi.json と食い違えば落ちる。
// ルートの説明を変えたら `npm run openapi` で openapi.json を書き直す。

import { describe, expect, it } from "vitest";
import { buildSpec } from "../openapi/spec";
import { routeTable } from "../src/app";
import type { Route } from "../src/routing";
import { checkResponse } from "./support/openapi";

describe("OpenAPI の spec", () => {
  it("ルート表の説明から作った spec が openapi.json と同じ", async () => {
    const spec = await buildSpec();
    await expect(JSON.stringify(spec, null, 2) + "\n").toMatchFileSnapshot("../openapi.json");
  });

  it("パスの値・要ログイン・本文・応答の形が出る", async () => {
    const spec = await buildSpec();
    const op = (spec.paths["/shows/{showId}/predictions"] as Record<string, any>).post;
    expect(op.parameters).toEqual([{ name: "showId", in: "path", required: true, schema: { type: "string" } }]);
    expect(op.security).toEqual([{ session: [] }]);
    expect(op.requestBody.content["application/json"].schema).toMatchObject({
      type: "object",
      properties: { song_id: { type: "string" } },
      required: ["song_id"],
    });
    expect(Object.keys(op.responses)).toEqual(["200", "201", "400", "401", "403", "409", "429"]);
    // ログインは任意のルート
    const list = (spec.paths["/shows/{showId}/predictions"] as Record<string, any>).get;
    expect(list.security).toEqual([{}, { session: [] }]);
  });

  it("どのルートにも説明がある", () => {
    const missing = routeTable
      .filter((r) => {
        if (r.method === "ALL") return Object.keys(r.docs ?? {}).length === 0;
        return [r.method].flat().some((m) => !r.docs?.[m] && !r.doc);
      })
      .map((r) => `${[r.method].flat().join("・")} ${r.path}`);
    // 足りないときは、ルート表の行に doc (method が複数か "ALL" なら docs) を書く。
    expect(missing).toEqual([]);
  });

  it("説明の無いルートは spec に出ない", async () => {
    const routes: Route[] = [
      { method: "GET", path: "/a", handler: () => null, doc: { summary: "a", tags: [], responses: { 200: { description: "ok" } } } },
      { method: "GET", path: "/b", handler: () => null },
    ];
    expect(Object.keys((await buildSpec(routes)).paths)).toEqual(["/a"]);
  });

  it("運営だけの操作は spec に出ない (adminOnly の印と /admin/ のパス)", async () => {
    const doc = { summary: "x", tags: [], responses: { 200: { description: "ok" } } };
    const routes: Route[] = [
      { method: "GET", path: "/a/:id", handler: () => null, doc },
      { method: "DELETE", path: "/a/:id", handler: () => null, doc: { ...doc, adminOnly: true } },
      { method: "PUT", path: "/admin/a/:id", handler: () => null, doc },
    ];
    const { paths } = await buildSpec(routes);
    expect(Object.keys(paths)).toEqual(["/a/{id}"]);
    expect(Object.keys(paths["/a/{id}"] as object)).toEqual(["get"]);
  });

  it("ルート表の運営の操作 (タグが「運営」「歌詞の運営」) は、どれも spec に出ない", async () => {
    const { paths } = await buildSpec();
    const leaked = Object.entries(paths).flatMap(([path, item]) =>
      Object.entries(item as Record<string, { tags?: string[] }>)
        .filter(([, op]) => op.tags?.some((t) => t.endsWith("運営")))
        .map(([method]) => `${method} ${path}`)
    );
    // 出てしまったら、説明に adminOnly: true を書く。
    expect(leaked).toEqual([]);
  });

  it.each(["/tags/{id}", "/idol-tags/{id}", "/unit-tags/{id}"])("タグの削除 (運営だけ) は %s に出ない", async (path) => {
    expect(Object.keys((await buildSpec()).paths[path] as object).sort()).toEqual(["get", "put"]);
  });
});

describe("応答と説明の突き合わせ (callJson が毎回呼ぶ)", () => {
  it("形が違えば落ちる", async () => {
    await expect(checkResponse("GET", "/me/predictions/count", 200, { count: "1" })).rejects.toThrow(/count/);
  });

  it("説明に無いキーがあれば落ちる", async () => {
    await expect(checkResponse("GET", "/me/predictions/count", 200, { count: 1, extra: true })).rejects.toThrow(
      /説明 \(Route.doc\) に無いキー/
    );
  });

  it("spec に出さない運営だけの操作も照らす", async () => {
    await expect(checkResponse("DELETE", "/tags/t1", 200, { id: 1, status: "removed" })).rejects.toThrow(/id/);
  });

  it("ルート表に無いパスと、書いていないステータスは見ない", async () => {
    await expect(checkResponse("GET", "/no-such-route", 200, { anything: 1 })).resolves.toBeUndefined();
    await expect(checkResponse("GET", "/me/predictions/count", 500, { anything: 1 })).resolves.toBeUndefined();
  });

  it("照合は本番と同じ (パスの値の入ったパスも当たる)", async () => {
    await expect(checkResponse("GET", "/shows/s%2F1/likes", 200, [{ song_id: 1 }])).rejects.toThrow(/song_id/);
  });
});
