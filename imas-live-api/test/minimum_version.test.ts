// GET /minimum-version — 古いアプリを締め出す下限 (routes/minimum_version.ts)。
// 比べ方・読めない値の扱いは imas-core の app_version_gate が持ち、ここは値を返すだけ。

import { describe, expect, it } from "vitest";
import { callJson, makeEnv } from "./support/worker";

// エッジキャッシュ (URL だけが鍵) を避けて env の違いを見るため、Authorization を付ける。
const BYPASS_EDGE = { Authorization: "Bearer test-bypass-edge-cache" };

describe("GET /minimum-version", () => {
  it("OS ごとの下限を、公開キャッシュつきで返す", async () => {
    const env = makeEnv({ MINIMUM_VERSION_IOS: "2.11.0", MINIMUM_VERSION_ANDROID: " 2.9.1 " });
    const { status, body, res } = await callJson("GET", "/minimum-version", { env, headers: BYPASS_EDGE });
    expect(status).toBe(200);
    expect(body).toEqual({ ios: "2.11.0", android: "2.9.1" });
    expect(res.headers.get("Cache-Control")).toBe("public, max-age=300");
  });

  it("未設定なら空 (誰も締め出さない)", async () => {
    const env = makeEnv({ MINIMUM_VERSION_IOS: undefined, MINIMUM_VERSION_ANDROID: undefined });
    const { status, body } = await callJson("GET", "/minimum-version", { env, headers: BYPASS_EDGE });
    expect(status).toBe(200);
    expect(body).toEqual({ ios: "", android: "" });
  });

  it("GET 以外は受けない", async () => {
    const { status } = await callJson("POST", "/minimum-version", { headers: BYPASS_EDGE });
    expect(status).toBe(404);
  });
});
