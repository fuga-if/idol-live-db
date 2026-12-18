import { describe, expect, it } from "vitest";
import { routeTable } from "../src/app";
import { normalizePath, rawParams } from "../src/routing";

describe("ルート表", () => {
  it("rawParams はデコードせずに位置で取り出す", () => {
    expect(rawParams("/v1/idols/:id/facts", "/v1/idols/a%2Fb/facts")).toEqual({ id: "a%2Fb" });
    expect(rawParams("/v1/meta", "/v1/meta")).toEqual({});
  });

  it("normalizePath は空のセグメントを捨て、符号化は残す", () => {
    expect(normalizePath("//v1//idols/%E3%81%82/")).toBe("/v1/idols/%E3%81%82");
    expect(normalizePath("/")).toBe("/");
    expect(normalizePath("")).toBe("/");
  });

  it("全ルートのパスが重ならない", () => {
    const paths = routeTable.map((r) => r.path);
    expect(new Set(paths).size).toBe(paths.length);
    expect(paths.sort()).toEqual([
      "/v1/brands", "/v1/idols", "/v1/idols/:id", "/v1/idols/:id/facts", "/v1/meta",
      "/v1/songs", "/v1/songs/:id", "/v1/sync-digest", "/v1/units", "/v1/units/:id",
    ]);
  });
});
