// Pデスクの材料 (p_desk.ts の取り込みと routes/desk.ts の GET /desk)。

import { env } from "cloudflare:test";
import { fetchMock } from "./support/fetch_mock";
import { beforeEach, describe, expect, it } from "vitest";
import {
  addDeskUpdates,
  DESK_INGEST_INTERVAL_MS,
  ingestDesk,
  ingestOfficialNews,
  jstDay,
  newlyCreated,
  newsRowFromArticle,
  scheduleRowFromArticle,
  videosFromFeed,
  sweepDesk,
} from "../src/p_desk";
import { bearer, callJson } from "./support/worker";
import { mergeDeskReads } from "../src/routes/desk";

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
    env.DB.prepare("DELETE FROM poll_entries"),
    env.DB.prepare("DELETE FROM poll_votes"),
    env.DB.prepare("DELETE FROM desk_reads"),
    env.DB.prepare("DELETE FROM desk_videos"),
    env.DB.prepare("DELETE FROM official_schedule"),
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
    fetchMock.get(CMS)
      .intercept({ path: (p: string) => p.startsWith("/sitern/api/cmsbase/Token/get") })
      .reply(200, JSON.stringify({ data: { token: "tok" } }));
    fetchMock.get(CMS)
      .intercept({ path: (p: string) => p.includes("SCHEDULE") })
      .reply(200, JSON.stringify({ data: { article_list: [] } }));
    fetchMock.get("https://www.youtube.com")
      .intercept({ path: (p: string) => p.startsWith("/feeds/videos.xml?channel_id=") })
      .reply(200, "<feed><title>ch</title></feed>");
    await ingestDesk(env, now, true);
    // 2 回目は通信しない (fetchMock に何も積んでいないので、通信すれば失敗する)。
    await ingestDesk(env, now + DESK_INGEST_INTERVAL_MS - 1, true);
    expect((await env.DB.prepare("SELECT COUNT(*) AS n FROM official_news").first<{ n: number }>())?.n).toBe(1);
  });
});

describe("公式スケジュール", () => {
  it("記事 1 件を行にする (回ごとに id を分ける・URL は path から)", () => {
    const a = {
      path: "01_20011", title: " デレラジ☆（スター） ", event_startdate: 1796569200, event_enddate: 1796655599,
      brand: [{ code: "CINDERELLAGIRLS" }], categories: { subcategory: [{ code: "RADIO" }] },
    };
    expect(scheduleRowFromArticle(a)).toEqual({
      id: "01_20011@1796569200",
      title: "デレラジ☆（スター）",
      kinds: "RADIO",
      brands: "CINDERELLAGIRLS",
      url: "https://idolmaster-official.jp/news/01_20011.html",
      starts_at: 1796569200000,
      ends_at: 1796655599000,
    });
    expect(scheduleRowFromArticle({ path: "x/../y", title: "t", event_startdate: 1 })).toBeNull();
  });

  it("GET /desk は昨日から明後日までに始まるものを返す", async () => {
    const now = Date.now();
    await env.DB.batch([
      env.DB.prepare("INSERT INTO official_schedule (id, title, kinds, brands, url, starts_at, ends_at, fetched_at) VALUES ('a@1', 'ラジオ', 'RADIO', 'GAKUEN', 'https://idolmaster-official.jp/schedule/a.html', ?, ?, 0)").bind(now + 3600_000, now + 7200_000),
      env.DB.prepare("INSERT INTO official_schedule (id, title, kinds, brands, url, starts_at, ends_at, fetched_at) VALUES ('b@1', '先の話', '', '', 'https://idolmaster-official.jp/schedule/b.html', ?, ?, 0)").bind(now + 5 * 86400_000, now + 5 * 86400_000),
    ]);
    const { body } = await callJson("GET", "/desk?days=8");
    expect(body.schedule).toEqual([
      { id: "a@1", title: "ラジオ", kinds: ["RADIO"], brands: ["GAKUEN"], url: "https://idolmaster-official.jp/schedule/a.html", startsAt: now + 3600_000, endsAt: now + 7200_000 },
    ]);
  });
});

describe("公式 YouTube の新着", () => {
  it("チャンネルの RSS から動画 id・題・チャンネル名・サムネ・公開日時を読む", () => {
    const xml = `<feed><title>アイドルマスターチャンネル</title>
      <entry><yt:videoId>Y4-BNqGItSI</yt:videoId><title>【ミリシタ】MV &amp; ほか</title><published>2026-12-05T10:00:35+00:00</published>
      <media:group><media:thumbnail url="https://i2.ytimg.com/vi/Y4-BNqGItSI/hqdefault.jpg" width="480"/></media:group></entry>
      <entry><title>id の無い entry</title></entry></feed>`;
    expect(videosFromFeed(xml)).toEqual([
      {
        id: "Y4-BNqGItSI",
        title: "【ミリシタ】MV & ほか",
        channel: "アイドルマスターチャンネル",
        url: "https://www.youtube.com/watch?v=Y4-BNqGItSI",
        thumbnail: "https://i2.ytimg.com/vi/Y4-BNqGItSI/hqdefault.jpg",
        published_at: Date.parse("2026-12-05T10:00:35+00:00"),
      },
    ]);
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
      env.DB.prepare("INSERT INTO desk_videos (id, title, channel, url, thumbnail, published_at, fetched_at) VALUES ('vid_000001', '動画', 'ch', 'https://www.youtube.com/watch?v=vid_000001', NULL, ?, 0)").bind(now - 600_000),
      env.DB.prepare("INSERT INTO song_lyrics (song_id, status, first_published_at) VALUES ('s2', 'draft', datetime('now', '-1 hour'))"),
      env.DB.prepare("INSERT INTO polls (id, title, target_type, created_by, ends_at) VALUES ('p1', 'お題', 'song', 'u', datetime('now', '+2 days'))"),
      env.DB.prepare("INSERT INTO polls (id, title, target_type, created_by, ends_at) VALUES ('p2', '終わった', 'song', 'u', datetime('now', '-1 day'))"),
    ]);
    const { status, body, res } = await callJson("GET", "/desk?days=14");
    expect(status).toBe(200);
    expect(res.headers.get("Cache-Control")).toBe("public, max-age=120");
    expect(body.news).toEqual([
      { id: "01_new", title: "新しい", brands: ["SIDEM", "SHINYCOLORS"], url: "https://idolmaster-official.jp/news/01_new.html", publishedAt: now - 3600_000 },
    ]);
    expect(body.videos).toEqual([
      { id: "vid_000001", title: "動画", channel: "ch", url: "https://www.youtube.com/watch?v=vid_000001", thumbnail: "https://i.ytimg.com/vi/vid_000001/mqdefault.jpg", publishedAt: now - 600_000 },
    ]);
    expect(body.updates.map((u: any) => [u.kind, u.subjectId, u.ids])).toEqual([
      ["lyrics", "", ["s1"]],
      ["setlist", "sh_a", ["i1", "i2"]],
    ]);
    // 受付中を先に、締め切ったお題も期間内なら続けて返す (「結果が出ました」の材料)。
    expect(body.polls.map((p: any) => p.id)).toEqual(["p1", "p2"]);
    expect(typeof body.polls[0].createdAt).toBe("number");
    expect(body.polls[0].endsAt).toBeGreaterThan(now);
  });

  it("お題に票数・主役・ブランドを添え、途中の票を伏せるお題は受付中は票数を出さない", async () => {
    await env.DB.batch([
      env.DB.prepare(
        "INSERT INTO polls (id, title, target_type, created_by, ends_at, subject_type, subject_id, scope_brand_ids) VALUES ('q1', 'a', 'song', 'u', datetime('now', '+1 day'), 'idol', 'idol_x', '[\"sc\"]')"
      ),
      env.DB.prepare("INSERT INTO polls (id, title, target_type, created_by, ends_at, hide_interim) VALUES ('q2', 'b', 'song', 'u', datetime('now', '+2 day'), 1)"),
      env.DB.prepare("INSERT INTO poll_entries (poll_id, entity_id, vote_count) VALUES ('q1', 's1', 3), ('q1', 's2', 4), ('q2', 's1', 9)"),
    ]);
    const { body } = await callJson("GET", "/desk?days=12");
    expect(body.polls).toEqual([
      expect.objectContaining({ id: "q1", totalVotes: 7, subjectType: "idol", subjectId: "idol_x", scopeBrandIds: ["sc"] }),
      expect.objectContaining({ id: "q2", totalVotes: null, subjectType: null, scopeBrandIds: [] }),
    ]);
  });

  it("締め切ったお題が多くても、受付中のお題は落ちない", async () => {
    const stmts = Array.from({ length: 90 }, (_, i) =>
      env.DB.prepare(`INSERT INTO polls (id, title, target_type, created_by, ends_at) VALUES (?, 't', 'song', 'u', datetime('now', '-${(i % 10) + 1} hours'))`).bind(`old${i}`)
    );
    stmts.push(env.DB.prepare("INSERT INTO polls (id, title, target_type, created_by, ends_at) VALUES ('open_far', 't', 'song', 'u', datetime('now', '+9 days'))"));
    stmts.push(env.DB.prepare("INSERT INTO polls (id, title, target_type, created_by, ends_at) VALUES ('open_near', 't', 'song', 'u', datetime('now', '+1 days'))"));
    await env.DB.batch(stmts);
    const { body } = await callJson("GET", "/desk?days=10");
    expect(body.polls.slice(0, 2).map((p: any) => p.id)).toEqual(["open_near", "open_far"]);
    expect(body.polls).toHaveLength(80);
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

describe("既読 (/me/desk-reads)", () => {
  it("足すだけで合わせる (id は和・時刻は大きい方・上限 1000)", () => {
    const prev = { readIds: ["a", "b"], readBefore: 10, lastSeen: 20 };
    expect(mergeDeskReads(prev, { readIds: ["b", "c", "bad id with spaces"], readBefore: 5, lastSeen: 30 })).toEqual({
      readIds: ["a", "b", "c"],
      readBefore: 10,
      lastSeen: 30,
    });
    const many = Array.from({ length: 1001 }, (_, i) => `news:${i}`);
    const merged = mergeDeskReads({ readIds: [], readBefore: 0, lastSeen: 0 }, { readIds: many });
    expect(merged.readIds).toHaveLength(1000);
    expect(merged.readIds[0]).toBe("news:1");
  });

  it("コアの行 id は記号を含んでも残す (スケジュールの @・公演 id の ~)", () => {
    const ids = ["schedule:01_23456@1796396400", "live:sh_315_f@ntastic_~wanna_step_in~_1", "birthday:765as_三浦あずさ:2026-12-11"];
    expect(mergeDeskReads({ readIds: [], readBefore: 0, lastSeen: 0 }, { readIds: [...ids, "a\nb"] }).readIds).toEqual(ids);
  });

  it("ログインしていなければ 401、本人の分だけ読み書きする", async () => {
    expect((await callJson("GET", "/me/desk-reads")).status).toBe(401);
    const me = await bearer("u_reads");
    const put = await callJson("PUT", "/me/desk-reads", { headers: me, body: { readIds: ["news:01_1", "setlist:sh|2026-12-05|3"], lastSeen: 100 } });
    expect(put.status).toBe(200);
    await callJson("PUT", "/me/desk-reads", { headers: me, body: { readIds: ["news:01_2"], readBefore: 50, lastSeen: 90 } });
    const got = await callJson("GET", "/me/desk-reads", { headers: me });
    expect(got.body).toEqual({ readIds: ["news:01_1", "setlist:sh|2026-12-05|3", "news:01_2"], readBefore: 50, lastSeen: 100 });
    expect((await callJson("GET", "/me/desk-reads", { headers: await bearer("someone_else") })).body.readIds).toEqual([]);
  });
});

describe("自分が投票したお題の結果 (/me/poll-results)", () => {
  async function seed() {
    const P = (id: string, title: string, ends: string, hide: number, status: string, subject = false) =>
      env.DB.prepare(
        `INSERT INTO polls (id, title, target_type, created_by, ends_at, hide_interim, status, subject_type, subject_id)
         VALUES (?, ?, 'song', 'u', datetime('now', ?), ?, ?, ?, ?)`
      ).bind(id, title, ends, hide, status, subject ? "idol" : null, subject ? "idol_x" : null);
    const E = (poll: string, entity: string, n: number) =>
      env.DB.prepare("INSERT INTO poll_entries (poll_id, entity_id, vote_count) VALUES (?, ?, ?)").bind(poll, entity, n);
    const V = (poll: string, entity: string, user: string) =>
      env.DB.prepare("INSERT INTO poll_votes (poll_id, entity_id, user_id) VALUES (?, ?, ?)").bind(poll, entity, user);
    await env.DB.batch([
      P("done", "締め切った", "-2 hours", 0, "active", true),
      P("hidden_votes", "伏せていた", "-1 day", 1, "active"),
      P("open", "受付中", "+1 day", 0, "active"),
      P("old", "古い", "-30 days", 0, "active"),
      P("removed", "消した", "-1 hour", 0, "removed"),
      P("skipped", "投票していない", "-1 hour", 0, "active"),
      E("done", "a", 10), E("done", "b", 7), E("done", "c", 7), E("done", "d", 3),
      E("hidden_votes", "x", 4), E("hidden_votes", "y", 9),
      E("open", "a", 1), E("old", "a", 1), E("removed", "a", 1), E("skipped", "a", 1),
      V("done", "b", "u_res"), V("done", "d", "u_res"), V("done", "a", "someone"),
      V("hidden_votes", "x", "u_res"),
      V("open", "a", "u_res"), V("old", "a", "u_res"), V("removed", "a", "u_res"),
    ]);
  }

  it("ログインしていなければ 401", async () => {
    expect((await callJson("GET", "/me/poll-results")).status).toBe(401);
  });

  it("締め切られた自分のお題だけを、締切の新しい順に、投票先の順位 (同率は同じ順位) と返す", async () => {
    await seed();
    const res = await callJson("GET", "/me/poll-results?days=14", { headers: await bearer("u_res") });
    expect(res.status).toBe(200);
    const polls = res.body.polls as any[];
    expect(polls.map((p) => p.id)).toEqual(["done", "hidden_votes"]);
    expect(polls[0]).toMatchObject({
      title: "締め切った",
      hideInterim: false,
      targetType: "song",
      subjectType: "idol",
      subjectId: "idol_x",
      scopeBrandIds: [],
      picks: [
        { entityId: "b", rank: 2, tied: true },
        { entityId: "d", rank: 4, tied: false },
      ],
    });
    expect(typeof polls[0].endsAt).toBe("number");
    expect(polls[1]).toMatchObject({ hideInterim: true, picks: [{ entityId: "x", rank: 2, tied: false }] });
  });

  it("ほかの人の票は返さない", async () => {
    await seed();
    const res = await callJson("GET", "/me/poll-results", { headers: await bearer("nobody") });
    expect(res.body.polls).toEqual([]);
  });
});
