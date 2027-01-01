// 共有リンクの着地ページ (routes/app_links.ts の /app/{events,shows,polls}/:id) のうち、
// app_links.test.ts が通っていない道: 公開サイトにまだページが無い公演・イベントの名前を
// CloudKit から引くところ (公演はイベント名を前に付ける)、引けない・失敗したときの 404、
// 公開サイトの確かめが失敗したとき、HTML への埋め込みの逃がし、お題の状態と説明。

import { beforeAll, beforeEach, describe, expect, it } from "vitest";
import { fetchMock } from "./support/fetch_mock";
import { FakeCloudKit, testCloudKitKey } from "./support/cloudkit";
import { exec } from "./support/d1";
import { call, makeEnv } from "./support/worker";
import type { Env } from "../src/env";

const WEB = "https://idollivedb.fugaapp.site";
const ck = new FakeCloudKit();
let env: Env;

beforeAll(async () => {
  ck.install();
  env = makeEnv({ CLOUDKIT_KEY_ID: "kid", CLOUDKIT_PRIVATE_KEY: await testCloudKitKey() });
});

beforeEach(() => ck.reset());

/** 公開サイトにまだページが無い (HEAD が 404)。 */
function noWebPage(kind: "events" | "shows", id: string) {
  fetchMock.get(WEB).intercept({ method: "HEAD", path: `/${kind}/${encodeURIComponent(id)}/` }).reply(404, "");
}

async function landing(path: string, e: Env = env) {
  const res = await call("GET", path, { env: e });
  return { status: res.status, html: await res.text(), res };
}

const heading = (html: string) => html.match(/<h1>([^<]*)<\/h1>/)?.[1];
const sub = (html: string) => html.match(/<p class="sub">([^<]*)<\/p>/)?.[1] ?? null;
const ogDescription = (html: string) => html.match(/<meta property="og:description" content="([^"]*)">/)?.[1];

describe("イベントの着地ページ (公開サイトにまだページが無いとき)", () => {
  it("名前を CloudKit から引いて 200。説明はセットリストの案内、アプリで開くリンクを付ける", async () => {
    ck.put("Event", "ev_1", { name: "THE IDOLM@STER 20th" });
    noWebPage("events", "ev_1");
    const { status, html, res } = await landing("/app/events/ev_1");
    expect(status).toBe(200);
    expect(res.headers.get("Content-Type")).toBe("text/html; charset=utf-8");
    expect(heading(html)).toBe("THE IDOLM@STER 20th");
    expect(html).toContain("<title>THE IDOLM@STER 20th | アイドルライブDB</title>");
    expect(ogDescription(html)).toBe("「THE IDOLM@STER 20th」のセットリスト・出演情報をアプリでチェック");
    expect(html).toContain('href="imaslivedb://events/ev_1"');
    expect(sub(html)).toBeNull();
    expect(ck.requests.map((r) => [r.endpoint, r.body.records])).toEqual([["lookup", [{ recordName: "ev_1" }]]]);
  });

  it("レコードはあっても名前が無ければ 404 の誘導ページ", async () => {
    ck.put("Event", "ev_2", { startDate: 1 });
    noWebPage("events", "ev_2");
    const { status, html } = await landing("/app/events/ev_2");
    expect(status).toBe(404);
    expect(heading(html)).toBe("イベントが見つかりません");
    expect(ogDescription(html)).toBe("アイマス全ブランドのライブ・セットリストデータベース");
  });
});

describe("公演の着地ページ (公開サイトにまだページが無いとき)", () => {
  it("イベント名を前に付け、日付と会場を下に出す", async () => {
    ck.put("Event", "ev_1", { name: "MILLION LIVE! 10thLIVE" });
    ck.put("Show", "sh_1", { name: "DAY1", date: "2026-12-01", venue: "ベルーナドーム", eventId: "ev_1" });
    noWebPage("shows", "sh_1");
    const { status, html } = await landing("/app/shows/sh_1");
    expect(status).toBe(200);
    expect(heading(html)).toBe("MILLION LIVE! 10thLIVE DAY1");
    expect(sub(html)).toBe("2026-12-01 ・ ベルーナドーム");
    expect(html).toContain('href="imaslivedb://shows/sh_1"');
    // 公演 → イベントの順に 2 回引く。
    expect(ck.requests.map((r) => r.body.records[0].recordName)).toEqual(["sh_1", "ev_1"]);
  });

  it("公演名がイベント名を含んでいれば重ねない", async () => {
    ck.put("Event", "ev_1", { name: "SideM 9thLIVE" });
    ck.put("Show", "sh_1", { name: "SideM 9thLIVE DAY2", eventId: "ev_1" });
    noWebPage("shows", "sh_1");
    expect(heading((await landing("/app/shows/sh_1")).html)).toBe("SideM 9thLIVE DAY2");
  });

  it("イベントが無い・引けないときは公演名だけ。日付か会場の片方だけでも出す", async () => {
    ck.put("Show", "sh_a", { name: "単独公演", venue: "Zepp Haneda" });
    ck.put("Show", "sh_b", { name: "名前だけ", date: "2026-11-30", eventId: "ev_missing" });
    noWebPage("shows", "sh_a");
    noWebPage("shows", "sh_b");
    const a = await landing("/app/shows/sh_a");
    expect([a.status, heading(a.html), sub(a.html)]).toEqual([200, "単独公演", "Zepp Haneda"]);
    const b = await landing("/app/shows/sh_b");
    expect([b.status, heading(b.html), sub(b.html)]).toEqual([200, "名前だけ", "2026-11-30"]);
  });

  it("公演名もイベント名も無ければ 404", async () => {
    ck.put("Show", "sh_c", { date: "2026-11-30" });
    noWebPage("shows", "sh_c");
    const { status, html } = await landing("/app/shows/sh_c");
    expect(status).toBe(404);
    expect(heading(html)).toBe("公演が見つかりません");
  });

  it("CloudKit が失敗したら名前なしの 404 (500 にしない)", async () => {
    ck.failNext("lookup");
    noWebPage("shows", "sh_1");
    const { status, html } = await landing("/app/shows/sh_1");
    expect(status).toBe(404);
    expect(heading(html)).toBe("公演が見つかりません");
  });

  it("CloudKit の鍵が無くても 404 の誘導ページを返す", async () => {
    noWebPage("shows", "sh_1");
    const { status } = await landing("/app/shows/sh_1", makeEnv());
    expect(status).toBe(404);
    expect(ck.requests).toHaveLength(0);
  });
});

describe("公開サイトの確かめ", () => {
  it("200 以外 (転送・エラー) なら公開サイトへ送らず、着地ページを返す", async () => {
    ck.put("Show", "sh_1", { name: "DAY1" });
    for (const status of [301, 500]) {
      fetchMock.get(WEB).intercept({ method: "HEAD", path: "/shows/sh_1/" }).reply(status, "");
      const res = await landing("/app/shows/sh_1");
      expect(res.status, String(status)).toBe(200);
      expect(res.res.headers.get("Location")).toBeNull();
    }
  });

  it("確かめの通信そのものが失敗しても、着地ページを返す", async () => {
    ck.put("Event", "ev_1", { name: "イベント" });
    fetchMock.get(WEB).intercept({ method: "HEAD", path: "/events/ev_1/" }).replyWithError(new Error("timeout"));
    const { status, html } = await landing("/app/events/ev_1");
    expect(status).toBe(200);
    expect(heading(html)).toBe("イベント");
  });
});

describe("HTML への埋め込み", () => {
  it("名前・日付・会場は逃がし、アプリで開くリンクの id は URL に符号化して逃がす", async () => {
    const id = `sh_"<x>'&`;
    ck.put("Show", id, { name: `<script>alert(1)</script>`, venue: `"会場" & 'ホール'` });
    noWebPage("shows", id);
    const { status, html } = await landing(`/app/shows/${encodeURIComponent(id)}`);
    expect(status).toBe(200);
    expect(html).not.toContain("<script>");
    expect(heading(html)).toBe("&lt;script&gt;alert(1)&lt;/script&gt;");
    expect(sub(html)).toBe("&quot;会場&quot; &amp; &#39;ホール&#39;");
    expect(html).toContain(`href="imaslivedb://shows/${encodeURIComponent(id).replace(/'/g, "&#39;")}"`);
  });
});

describe("お題の着地ページ", () => {
  it("説明があれば下に出し、説明はお題の参加の案内にする", async () => {
    await exec(
      "INSERT INTO polls (id, title, description, target_type, created_by, ends_at) VALUES ('p1', '好きな曲', '1 曲選んでください', 'song', 'u', datetime('now', '+1 day'))"
    );
    const { status, html } = await landing("/app/polls/p1");
    expect(status).toBe(200);
    expect(sub(html)).toBe("1 曲選んでください");
    expect(ogDescription(html)).toBe("「好きな曲」の投票にアプリから参加しよう");
  });

  it("説明が空ならその行を出さない", async () => {
    await exec(
      "INSERT INTO polls (id, title, description, target_type, created_by, ends_at) VALUES ('p2', 't', '', 'song', 'u', datetime('now', '+1 day'))"
    );
    const { status, html } = await landing("/app/polls/p2");
    expect(status).toBe(200);
    expect(sub(html)).toBeNull();
  });

  it("消されたお題は 404。締め切ったお題は開ける", async () => {
    await exec(
      "INSERT INTO polls (id, title, target_type, created_by, ends_at, status) VALUES ('p_removed', 't', 'song', 'u', datetime('now', '+1 day'), 'removed')"
    );
    await exec(
      "INSERT INTO polls (id, title, target_type, created_by, ends_at) VALUES ('p_ended', '終わったお題', 'song', 'u', datetime('now', '-1 day'))"
    );
    const removed = await landing("/app/polls/p_removed");
    expect(removed.status).toBe(404);
    expect(heading(removed.html)).toBe("お題が見つかりません");
    const ended = await landing("/app/polls/p_ended");
    expect(ended.status).toBe(200);
    expect(heading(ended.html)).toBe("終わったお題");
  });
});
