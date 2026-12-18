// ルート表の説明 (Route.doc) から作る OpenAPI の spec。openapi.json と食い違えば落ちる。
// ルートの説明を変えたら `npx vitest run test/openapi.test.ts -u` で openapi.json を書き直す。

import { describe, expect, it } from "vitest";
import { routeTable } from "../src/app";
import type { Route } from "../src/routing";
import { buildSpec, checkResponse } from "./support/openapi";

describe("OpenAPI の spec", () => {
  it("ルート表の説明から作った spec が openapi.json と同じ", async () => {
    const spec = await buildSpec();
    await expect(JSON.stringify(spec, null, 2) + "\n").toMatchFileSnapshot("../openapi.json");
  });

  it("全ルートに説明がある", () => {
    expect(routeTable.filter((r) => !r.doc).map((r) => r.path)).toEqual([]);
  });

  it("パスの値・クエリ・応答の形が出る", async () => {
    const spec = await buildSpec();
    const doc = (spec.paths["/v1/idols/{id}/facts"] as Record<string, any>).get;
    expect(doc.parameters).toMatchObject([{ name: "id", in: "path", required: true }]);
    expect(Object.keys(doc.responses)).toEqual(["200", "400", "404", "429", "503"]);
    const songs = (spec.paths["/v1/songs"] as Record<string, any>).get;
    expect(songs.parameters.map((p: { name: string }) => p.name)).toEqual(["q", "brand", "idol", "limit", "cursor"]);
    expect(songs.parameters.find((p: { name: string }) => p.name === "limit").schema).toEqual({
      type: "string",
      pattern: "^\\d{1,9}$",
    });
    const idols = (spec.paths["/v1/idols"] as Record<string, any>).get;
    expect(idols.parameters.map((p: { name: string }) => p.name)).not.toContain("idol");
  });

  it("説明の無いルートは spec に出ない", async () => {
    const routes: Route[] = [
      { path: "/a", handler: () => new Response(), doc: { summary: "a", tags: [], responses: { 200: { description: "ok" } } } },
      { path: "/b", handler: () => new Response() },
    ];
    expect(Object.keys((await buildSpec(routes)).paths)).toEqual(["/a"]);
  });
});

describe("応答と説明の突き合わせ (テストの get が毎回呼ぶ)", () => {
  it("形が違えば落ちる", async () => {
    await expect(checkResponse("/v1/idols", 200, { items: [], next_cursor: "1" })).rejects.toThrow(/next_cursor/);
  });

  it("Worker が組む応答は、説明に無いキーがあれば落ちる", async () => {
    await expect(checkResponse("/v1/idols", 200, { items: [], next_cursor: null, total: 3 })).rejects.toThrow(
      /説明 \(Route.doc\) に無いキー/
    );
    await expect(
      checkResponse("/v1/units", 200, { items: [{ id: "u", name: "n", is_permanent: true, path: "/v1/units/u", x: 1 }], next_cursor: null })
    ).rejects.toThrow(/items\[0\]\.x/);
  });

  it("imas-core が組む文書は、主なキーだけを見て知らないキーは通す", async () => {
    const idol = { schema_version: 1, id: "a", name: "n", hobbies: "観劇" };
    await expect(checkResponse("/v1/idols/a", 200, idol)).resolves.toBeUndefined();
    await expect(checkResponse("/v1/idols/a", 200, { id: "a", name: "n" })).rejects.toThrow(/schema_version/);
  });

  it("説明の無いパスと、書いていないステータスは見ない", async () => {
    await expect(checkResponse("/nope", 200, { anything: 1 })).resolves.toBeUndefined();
    await expect(checkResponse("/v1/meta", 500, { anything: 1 })).resolves.toBeUndefined();
  });

  it("照合は本番と同じ (%2F を含む id・末尾スラッシュも当たる)", async () => {
    await expect(checkResponse("/v1/idols/a%2Fb/facts/", 200, { id: "a" })).rejects.toThrow(/categories/);
  });
});
