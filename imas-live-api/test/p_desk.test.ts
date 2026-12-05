// Pデスクの材料 (p_desk.ts の取り込みと routes/desk.ts の GET /desk)。

import { env, fetchMock } from "cloudflare:test";
import { beforeEach, describe, expect, it } from "vitest";
import {
  addDeskUpdates,
  DESK_INGEST_INTERVAL_MS,
  ingestDesk,
  ingestOfficialNews,
  jstDay,
  newlyCreated,
  newsRowFromArticle,
  sweepDesk,
} from "../src/p_desk";
import { callJson } from "./support/worker";

const CMS = "https://cmsapi-frontend.idolmaster-official.jp";

function article(path: string, title: string, startdate: number, codes: string[]) {
  return { path, title, startdate, brand: codes.map((code) => ({ code, name: code })), url: "" };
}

function mockCms(list: unknown[]) {
  const cms = fetchMock.get(CMS);
  cms.intercept({ path: "/sitern/api/cmsbase/Token/get" }).reply(200, JSON.stringify({ data: { token: "tok" } }));
  cms
    .intercept({ path: (p: string) => p.startsWith("/sitern/api/idolmaster/Article/list?") && p.includes("token=tok") && p.includes("NEWS") })
    .reply(200, JSON.stringify({ statusCode: 200, data: { article_list: list } }));
}

beforeEach(async () => {
  await env.DB.batch([
    env.DB.prepare("DELETE FROM official_news"),
    env.DB.prepare("DELETE FROM desk_updates"),
    env.DB.prepare("DELETE FROM discord_digest_cursors"),
    env.DB.prepare("DELETE FROM song_lyrics"),
    env.DB.prepare("DELETE FROM polls"),
  ]);
});

describe("公式ニュースの取り込み", () => {
  it("記事 1 件を行にする (URL は path から組む・読めない記事は捨てる)", () => {
    expect(newsRowFromArticle(article("01_20500", " 題 ", 1796464800, ["SIDEM", "sidem", "SHINYCOLORS"]))).toEqual({
      id: "01_20500",
      title: "題",
      brands: "SIDEM,SHINYCOLORS",
      url: "https://idolmaster-official.jp/news/01_20500.html",
      published_at: 1796464800000,
    });
    expect(newsRowFromArticle(article("../x", "t", 1, []))).toBeNull();
    expect(newsRowFromArticle(article("01_1", "", 1, []))).toBeNull();
    expect(newsRowFromArticle({ path: "01_1", title: "t" })).toBeNull();
  });

  it("新しい記事を足し、題が変わった記事は直す", async () => {
    mockCms([article("01_1", "一つ目", 1796000000, ["CINDERELLAGIRLS"]), article("01_2", "二つ目", 1796100000, ["OTHER"])]);
    expect(await ingestOfficialNews(env, 1)).toBe(2);
    mockCms([article("01_1", "一つ目 (更新)", 1796000000, ["CINDERELLAGIRLS"])]);
    await ingestOfficialNews(env, 2);
    const rows = await env.DB.prepare("SELECT id, title, brands, fetched_at FROM official_news ORDER BY id").all();
    expect(rows.results).toEqual([
      { id: "01_1", title: "一つ目 (更新)", brands: "CINDERELLAGIRLS", fetched_at: 1 },
      { id: "01_2", title: "二つ目", brands: "OTHER", fetched_at: 1 },
    ]);
  });

  it("30 分経つまでは取り込み直さない", async () => {
    const now = 1_800_000_000_000;
    mockCms([article("01_1", "一つ目", 1796000000, [])]);
    await ingestDesk(env, now, true);
    // 2 回目は通信しない (fetchMock に何も積んでいないので、通信すれば失敗する)。
    await ingestDesk(env, now + DESK_INGEST_INTERVAL_MS - 1, true);
    expect((await env.DB.prepare("SELECT COUNT(*) AS n FROM official_news").first<{ n: number }>())?.n).toBe(1);
  });
});

describe("アプリの更新", () => {
  const since = 1_800_000_000_000;
  const rec = (name: string, created: number | null, fields: Record<string, unknown> = {}, deleted = false) => ({
    recordName: name,
    fields: Object.fromEntries(Object.entries(fields).map(([k, v]) => [k, { value: v }])),
    created,
    deleted,
  });

  it("前回より後に作られたものだけを数える (直しただけ・消したものは数えない)", () => {
    const hits = newlyCreated(
      "setlist",
      [
        rec("si_new", since + 10, { showId: "sh_a" }),
        rec("si_old", since - 10, { showId: "sh_a" }),
        rec("si_del", since + 10, { showId: "sh_a" }, true),
        rec("si_noshow", since + 10),
      ],
      since
    );
    expect(hits).toEqual([{ kind: "setlist", subjectId: "sh_a", recordId: "si_new", at: since + 10 }]);
  });

  it("同じ日・同じ公演は 1 行に束ね、あとから来た分は足す", async () => {
    await addDeskUpdates(env, [
      { kind: "setlist", subjectId: "sh_a", recordId: "i1", at: since },
      { kind: "setlist", subjectId: "sh_a", recordId: "i2", at: since + 5 },
      { kind: "songs", subjectId: "", recordId: "song_1", at: since + 1 },
    ]);
    await addDeskUpdates(env, [{ kind: "setlist", subjectId: "sh_a", recordId: "i3", at: since + 9 }]);
    const rows = await env.DB.prepare("SELECT kind, subject_id, day, record_ids, at FROM desk_updates ORDER BY kind").all();
    expect(rows.results).toEqual([
      { kind: "setlist", subject_id: "sh_a", day: jstDay(since), record_ids: '["i1","i2","i3"]', at: since + 9 },
      { kind: "songs", subject_id: "", day: jstDay(since), record_ids: '["song_1"]', at: since + 1 },
    ]);
  });

  it("JST の日付で切る", () => {
    // 2026-12-05 15:00 UTC = 12-06 00:00 JST
    expect(jstDay(Date.UTC(2026, 11, 5, 14, 59))).toBe("2026-12-05");
    expect(jstDay(Date.UTC(2026, 11, 5, 15, 0))).toBe("2026-12-06");
  });
});

describe("GET /desk", () => {
  it("ニュース・アプリの更新・歌詞の公開・開催中のお題を返す", async () => {
    const now = Date.now();
    await env.DB.batch([
      env.DB.prepare("INSERT INTO official_news (id, title, brands, url, published_at, fetched_at) VALUES (?, ?, ?, ?, ?, 0)")
        .bind("01_new", "新しい", "SIDEM,SHINYCOLORS", "https://idolmaster-official.jp/news/01_new.html", now - 3600_000),
      env.DB.prepare("INSERT INTO official_news (id, title, brands, url, published_at, fetched_at) VALUES (?, ?, ?, ?, ?, 0)")
        .bind("01_old", "古い", "", "https://idolmaster-official.jp/news/01_old.html", now - 30 * 86400_000),
      env.DB.prepare("INSERT INTO desk_updates (kind, subject_id, day, record_ids, at) VALUES ('setlist', 'sh_a', '2026-12-05', '[\"i1\",\"i2\"]', ?)")
        .bind(now - 7200_000),
      env.DB.prepare("INSERT INTO song_lyrics (song_id, status, first_published_at) VALUES ('s1', 'published', datetime('now', '-1 hour'))"),
      env.DB.prepare("INSERT INTO song_lyrics (song_id, status, first_published_at) VALUES ('s2', 'draft', datetime('now', '-1 hour'))"),
      env.DB.prepare("INSERT INTO polls (id, title, target_type, created_by, ends_at) VALUES ('p1', 'お題', 'song', 'u', datetime('now', '+2 days'))"),
      env.DB.prepare("INSERT INTO polls (id, title, target_type, created_by, ends_at) VALUES ('p2', '終わった', 'song', 'u', datetime('now', '-1 day'))"),
    ]);
    const { status, body, res } = await callJson("GET", "/desk?days=14");
    expect(status).toBe(200);
    expect(res.headers.get("Cache-Control")).toBe("public, max-age=300");
    expect(body.news).toEqual([
      { id: "01_new", title: "新しい", brands: ["SIDEM", "SHINYCOLORS"], url: "https://idolmaster-official.jp/news/01_new.html", publishedAt: now - 3600_000 },
    ]);
    expect(body.updates.map((u: any) => [u.kind, u.subjectId, u.ids])).toEqual([
      ["lyrics", "", ["s1"]],
      ["setlist", "sh_a", ["i1", "i2"]],
    ]);
    expect(body.polls.map((p: any) => p.id)).toEqual(["p1"]);
    expect(typeof body.polls[0].createdAt).toBe("number");
    expect(body.polls[0].endsAt).toBeGreaterThan(now);
  });

  it("days は 1〜60 に収める", async () => {
    await env.DB.prepare("INSERT INTO official_news (id, title, brands, url, published_at, fetched_at) VALUES ('01_x', 'x', '', 'u', ?, 0)")
      .bind(Date.now() - 50 * 86400_000)
      .run();
    expect((await callJson("GET", "/desk?days=999")).body.news).toHaveLength(1);
    expect((await callJson("GET", "/desk?days=0")).body.news).toHaveLength(0);
  });
});

describe("掃除", () => {
  it("古いニュースとアプリの更新を消す", async () => {
    const now = 1_800_000_000_000;
    await env.DB.batch([
      env.DB.prepare("INSERT INTO official_news (id, title, url, published_at, fetched_at) VALUES ('old', 't', 'u', ?, 0)").bind(now - 91 * 86400_000),
      env.DB.prepare("INSERT INTO official_news (id, title, url, published_at, fetched_at) VALUES ('new', 't', 'u', ?, 0)").bind(now - 89 * 86400_000),
      env.DB.prepare("INSERT INTO desk_updates (kind, subject_id, day, at) VALUES ('songs', '', 'd1', ?)").bind(now - 61 * 86400_000),
      env.DB.prepare("INSERT INTO desk_updates (kind, subject_id, day, at) VALUES ('songs', '', 'd2', ?)").bind(now - 59 * 86400_000),
    ]);
    await sweepDesk(env, now);
    expect((await env.DB.prepare("SELECT id FROM official_news").all()).results).toEqual([{ id: "new" }]);
    expect((await env.DB.prepare("SELECT day FROM desk_updates").all()).results).toEqual([{ day: "d2" }]);
  });
});
