// 共有リンクの着地ページの公演の見出し: 公演名が空でイベント名だけあるとき、末尾に空白を残さない。

import { beforeAll, beforeEach, describe, expect, it } from "vitest";
import { fetchMock } from "./support/fetch_mock";
import { FakeCloudKit, testCloudKitKey } from "./support/cloudkit";
import { call, makeEnv } from "./support/worker";
import type { Env } from "../src/env";

const ck = new FakeCloudKit();
let env: Env;

beforeAll(async () => {
  ck.install();
  env = makeEnv({ CLOUDKIT_KEY_ID: "kid", CLOUDKIT_PRIVATE_KEY: await testCloudKitKey() });
});

beforeEach(() => ck.reset());

async function landing(showId: string) {
  // 公開サイトにまだページが無い (HEAD が 404) ので、着地ページを返す。
  fetchMock.get("https://idollivedb.fugaapp.site").intercept({ method: "HEAD", path: `/shows/${showId}/` }).reply(404, "");
  const res = await call("GET", `/app/shows/${showId}`, { env });
  return { status: res.status, html: await res.text() };
}

describe("公演の着地ページの見出し", () => {
  it("公演名が空ならイベント名だけを出し、末尾に空白を残さない", async () => {
    ck.put("Event", "ev_1", { name: "MILLION LIVE! 10thLIVE" });
    ck.put("Show", "sh_1", { date: "2026-12-01", eventId: "ev_1" });
    const { status, html } = await landing("sh_1");
    expect(status).toBe(200);
    expect(html).toContain("<h1>MILLION LIVE! 10thLIVE</h1>");
    expect(html).toContain("<title>MILLION LIVE! 10thLIVE | アイドルライブDB</title>");
    expect(html).toContain('content="MILLION LIVE! 10thLIVE | アイドルライブDB"');
  });

  it("公演名があればこれまでどおりイベント名を前に付ける", async () => {
    ck.put("Event", "ev_1", { name: "MILLION LIVE! 10thLIVE" });
    ck.put("Show", "sh_2", { name: "DAY2", eventId: "ev_1" });
    expect((await landing("sh_2")).html).toContain("<h1>MILLION LIVE! 10thLIVE DAY2</h1>");
  });
});
