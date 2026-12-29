// Pデスクの取り込みのうち、p_desk.test.ts が通っていない道 (失敗のまとめ方・スケジュールと動画の取り込み・
// CloudKit の差分からアプリの更新を数えるところ・壊れた行の読み直し・掃除の残り)。

import { env } from "cloudflare:test";
import { beforeEach, describe, expect, it } from "vitest";
import {
  addDeskUpdates,
  DESK_YOUTUBE_CHANNELS,
  ingestAppUpdates,
  ingestDesk,
  ingestOfficialNews,
  ingestOfficialSchedule,
  ingestVideos,
  jstDay,
  newsRowFromArticle,
  scheduleRowFromArticle,
  sweepDesk,
  videosFromFeed,
} from "../src/p_desk";
import { CK_ORIGIN, testCloudKitKey } from "./support/cloudkit";
import { fetchMock } from "./support/fetch_mock";

const CMS = "https://cmsapi-frontend.idolmaster-official.jp";
const TOKEN_PATH = "/sitern/api/cmsbase/Token/get";
const YT = "https://www.youtube.com";
const CHANNEL = DESK_YOUTUBE_CHANNELS[0];
const CK_QUERY = "/database/1/iCloud.com.fugaif.ImasLiveDB/production/public/records/query";
const NOW = 1_800_000_000_000;
const DAY = 86400_000;

type AnyEnv = Parameters<typeof ingestDesk>[0];
const dbOnly = (extra: Record<string, unknown> = {}): AnyEnv => ({ DB: env.DB, ...extra }) as unknown as AnyEnv;

function mockToken(status = 200, body: unknown = { data: { token: "tok" } }) {
  fetchMock.get(CMS).intercept({ path: TOKEN_PATH }).reply(status, JSON.stringify(body));
}

/** Article/list を 1 回だけ返す。送られた data (JSON) を拾えるようにする。 */
function mockList(category: "NEWS" | "SCHEDULE", body: unknown, status = 200): { data?: any; query?: URLSearchParams } {
  const seen: { data?: any; query?: URLSearchParams } = {};
  fetchMock
    .get(CMS)
    .intercept({
      path: (p: string) => {
        if (!p.startsWith("/sitern/api/idolmaster/Article/list?") || !p.includes(category)) return false;
        seen.query = new URLSearchParams(p.split("?")[1]);
        seen.data = JSON.parse(seen.query.get("data") ?? "null");
        return true;
      },
    })
    .reply(status, typeof body === "string" ? body : JSON.stringify(body));
  return seen;
}

function mockFeed(xml: string, status = 200) {
  fetchMock
    .get(YT)
    .intercept({ path: `/feeds/videos.xml?channel_id=${CHANNEL}` })
    .reply(status, xml);
}

async function cursorOf(source: string): Promise<number | null> {
  const r = await env.DB.prepare("SELECT last_rowid FROM discord_digest_cursors WHERE source = ?").bind(source).first<{ last_rowid: number }>();
  return r ? Number(r.last_rowid) : null;
}

beforeEach(async () => {
  await env.DB.batch([
    env.DB.prepare("DELETE FROM official_news"),
    env.DB.prepare("DELETE FROM official_schedule"),
    env.DB.prepare("DELETE FROM desk_videos"),
    env.DB.prepare("DELETE FROM desk_updates"),
    env.DB.prepare("DELETE FROM discord_digest_cursors"),
  ]);
});

describe("ingestDesk の入口", () => {
  it("P_DESK_INGEST が on でなければ何もしない (位置も置かない)", async () => {
    await ingestDesk(dbOnly({ P_DESK_INGEST: "off" }), NOW);
    await ingestDesk(dbOnly(), NOW);
    expect(await cursorOf("desk_ingest_at")).toBeNull();
  });

  it("on でも前回から 30 分経っていなければ通信しない", async () => {
    await env.DB.prepare("INSERT INTO discord_digest_cursors (source, last_rowid) VALUES ('desk_ingest_at', ?)").bind(NOW - 60_000).run();
    // fetchMock に何も積んでいないので、通信すれば失敗して投げる。
    await ingestDesk(dbOnly({ P_DESK_INGEST: "on" }), NOW);
    expect(await cursorOf("desk_ingest_at")).toBe(NOW - 60_000);
  });

  it("どれかが失敗しても残りは走り、失敗はまとめて 1 つにして投げる", async () => {
    // ニュースは通り、スケジュールはトークンが取れず、動画は 503。アプリの更新は鍵が無いので何もしない。
    mockToken();
    mockList("NEWS", { data: { article_list: [{ path: "01_9", title: "通った", startdate: 1796000000, brand: [] }] } });
    mockToken(500, { error: "down" });
    mockFeed("unavailable", 503);
    await expect(ingestDesk(dbOnly({ P_DESK_INGEST: "on" }), NOW)).rejects.toThrow(
      `schedule: HTTP 500 ${CMS}${TOKEN_PATH} / videos: HTTP 503 youtube ${CHANNEL}`
    );
    expect((await env.DB.prepare("SELECT id FROM official_news").all()).results).toEqual([{ id: "01_9" }]);
    // 失敗しても位置は進む (次の 30 分まで叩き直さない)。
    expect(await cursorOf("desk_ingest_at")).toBe(NOW);
  });

  it("全部失敗すると、ニュース・スケジュール・動画の順に並べる", async () => {
    mockToken(200, { data: {} });
    mockToken(200, { data: { token: "" } });
    mockFeed("", 404);
    let message = "";
    try {
      await ingestDesk(dbOnly(), NOW, true);
    } catch (e: any) {
      message = e.message;
    }
    expect(message).toBe(`news: no token / schedule: no token / videos: HTTP 404 youtube ${CHANNEL}`);
  });
});

describe("公式ニュース (端のところ)", () => {
  it("article_list が無ければ投げる", async () => {
    mockToken();
    mockList("NEWS", { data: {} });
    await expect(ingestOfficialNews(dbOnly(), NOW)).rejects.toThrow("no article_list");
  });

  it("一覧が HTTP エラーなら、URL の ? から後ろは出さずに投げる", async () => {
    mockToken();
    mockList("NEWS", "oops", 502);
    const err = await ingestOfficialNews(dbOnly(), NOW).catch((e: Error) => e);
    expect((err as Error).message).toBe(`HTTP 502 ${CMS}/sitern/api/idolmaster/Article/list`);
  });

  it("読める記事が 1 件も無ければ 0 で、何も書かない", async () => {
    mockToken();
    const seen = mockList("NEWS", { data: { article_list: [{ path: "x/y", title: "t", startdate: 1 }, null, { path: "01_1", title: " ", startdate: 1 }] } });
    expect(await ingestOfficialNews(dbOnly(), NOW)).toBe(0);
    expect(seen.data).toEqual({ category: ["NEWS"], brand: [], subcategory: [] });
    expect(seen.query?.get("sort")).toBe("desc");
    expect(seen.query?.get("limit")).toBe("80");
    expect(seen.query?.get("token")).toBe("tok");
    expect((await env.DB.prepare("SELECT COUNT(*) AS n FROM official_news").first<{ n: number }>())?.n).toBe(0);
  });

  it("記事の読み方の端 (題は 300 字まで・ブランドが配列でなければ空・日時は文字でも読む)", () => {
    const long = "あ".repeat(400);
    expect(newsRowFromArticle({ path: "01_long", title: long, startdate: "1796000000", brand: "SIDEM" })).toEqual({
      id: "01_long",
      title: "あ".repeat(300),
      brands: "",
      url: "https://idolmaster-official.jp/news/01_long.html",
      published_at: 1796000000000,
    });
    expect(newsRowFromArticle({ path: "01_b", title: "t", startdate: 1, brand: [{ code: "bad code" }, { code: 3 }, {}, { code: "ok_1" }] })?.brands).toBe("OK_1");
    expect(newsRowFromArticle({ path: "a".repeat(41), title: "t", startdate: 1 })).toBeNull();
    expect(newsRowFromArticle({ path: "01_z", title: "t", startdate: 0 })).toBeNull();
    expect(newsRowFromArticle({ path: "01_z", title: "t", startdate: -5 })).toBeNull();
    expect(newsRowFromArticle({ path: "01_z", title: "t", startdate: "abc" })).toBeNull();
    expect(newsRowFromArticle(null)).toBeNull();
    expect(newsRowFromArticle({ path: 1, title: "t", startdate: 1 })).toBeNull();
  });
});

describe("公式スケジュールの取り込み", () => {
  const a = (path: string, title: string, start: number, end: number, extra: Record<string, unknown> = {}) => ({
    path,
    title,
    event_startdate: start,
    event_enddate: end,
    brand: [{ code: "MILLIONLIVE" }],
    categories: { subcategory: [{ code: "RADIO" }] },
    ...extra,
  });

  it("昨日から 3 日先までを古い順に頼み、読めるものだけ足す。題が変わったら直す", async () => {
    mockToken();
    const seen = mockList("SCHEDULE", {
      data: { article_list: [a("01_1", "ラジオ", 1796000000, 1796003600), a("x/../y", "壊れ", 1, 2), a("01_2", "配信", 1796100000, 1796100000)] },
    });
    expect(await ingestOfficialSchedule(dbOnly(), NOW)).toBe(2);
    expect(seen.query?.get("sort")).toBe("asc");
    expect(seen.query?.get("limit")).toBe("300");
    expect(seen.data).toEqual({
      category: ["SCHEDULE"],
      brand: [],
      subcategory: [],
      target_start_date: new Date(NOW - DAY).toISOString(),
      target_end_date: new Date(NOW + 3 * DAY).toISOString(),
    });

    mockToken();
    mockList("SCHEDULE", { data: { article_list: [a("01_1", "ラジオ (時間変更)", 1796000000, 1796007200)] } });
    expect(await ingestOfficialSchedule(dbOnly(), NOW + 1)).toBe(1);
    const rows = await env.DB.prepare("SELECT id, title, kinds, brands, starts_at, ends_at, fetched_at FROM official_schedule ORDER BY id").all();
    expect(rows.results).toEqual([
      { id: "01_1@1796000000", title: "ラジオ (時間変更)", kinds: "RADIO", brands: "MILLIONLIVE", starts_at: 1796000000000, ends_at: 1796007200000, fetched_at: NOW },
      { id: "01_2@1796100000", title: "配信", kinds: "RADIO", brands: "MILLIONLIVE", starts_at: 1796100000000, ends_at: 1796100000000, fetched_at: NOW },
    ]);
  });

  it("article_list が無ければ投げ、読める行が無ければ 0", async () => {
    mockToken();
    mockList("SCHEDULE", { data: { article_list: "nope" } });
    await expect(ingestOfficialSchedule(dbOnly(), NOW)).rejects.toThrow("no article_list");
    mockToken();
    mockList("SCHEDULE", { data: { article_list: [] } });
    expect(await ingestOfficialSchedule(dbOnly(), NOW)).toBe(0);
  });

  it("終わりが始まりより前・無いときは始まりにそろえ、区分とブランドは重ねない", () => {
    expect(scheduleRowFromArticle(a("01_3", "t", 1796000000, 1795000000))?.ends_at).toBe(1796000000000);
    const noEnd = scheduleRowFromArticle({ path: "01_4", title: "t", event_startdate: "1796000000" });
    expect(noEnd).toMatchObject({ starts_at: 1796000000000, ends_at: 1796000000000, kinds: "", brands: "" });
    const codes = scheduleRowFromArticle(
      a("01_5", "t", 1, 2, { categories: { subcategory: [{ code: "radio" }, { code: "RADIO" }, { code: "live-event" }, { code: "no good" }] } })
    );
    expect(codes?.kinds).toBe("RADIO,LIVE-EVENT");
    expect(scheduleRowFromArticle(a("01_6", "", 1, 2))).toBeNull();
    expect(scheduleRowFromArticle(a("01_6", "t", 0, 2))).toBeNull();
    expect(scheduleRowFromArticle(a("01_6", "t".repeat(301), 1, 2))?.title).toHaveLength(300);
  });
});

describe("公式 YouTube の取り込み", () => {
  const feed = (entries: string, title = "<title>チャンネル &amp; 公式</title>") => `<feed>${title}${entries}</feed>`;
  const entry = (id: string, title: string, published: string, thumb = true) =>
    `<entry><yt:videoId>${id}</yt:videoId><title>${title}</title><published>${published}</published>` +
    (thumb ? `<media:group><media:thumbnail url="https://i1.ytimg.com/vi/${id}/hqdefault.jpg" width="480"/></media:group>` : "") +
    `</entry>`;

  it("文字参照を戻す (&amp; は最後に戻すので &amp;lt; は &lt; のまま)", () => {
    const rows = videosFromFeed(feed(entry("abcdef", "&lt;A&gt; &quot;B&quot; &#39;C&#39; &#12354; &amp;lt;", "2026-12-01T00:00:00Z", false)));
    expect(rows).toEqual([
      {
        id: "abcdef",
        title: `<A> "B" 'C' あ &lt;`,
        channel: "チャンネル & 公式",
        url: "https://www.youtube.com/watch?v=abcdef",
        thumbnail: null,
        published_at: Date.parse("2026-12-01T00:00:00Z"),
      },
    ]);
  });

  it("id・題・公開日時のどれかが読めない entry は捨て、チャンネル名が無ければ空", () => {
    const xml = feed(
      entry("short", "短い id", "2026-12-01T00:00:00Z") +
        entry("okvideo1", "", "2026-12-01T00:00:00Z") +
        entry("okvideo2", "日時なし", "そのうち") +
        entry("okvideo3", "残る", "2026-12-02T00:00:00Z"),
      ""
    );
    expect(videosFromFeed(xml).map((v) => [v.id, v.channel])).toEqual([["okvideo3", ""]]);
    expect(videosFromFeed("")).toEqual([]);
  });

  it("足して、題とサムネが変わったときだけ直す (公開日時と取り込んだ時刻はそのまま)", async () => {
    mockFeed(feed(entry("vid_aaa1", "一本目", "2026-12-01T00:00:00Z") + entry("vid_bbb2", "二本目", "2026-12-02T00:00:00Z", false)));
    expect(await ingestVideos(dbOnly(), NOW)).toBe(2);
    mockFeed(feed(entry("vid_aaa1", "一本目 (改題)", "2026-12-03T00:00:00Z") + entry("vid_bbb2", "二本目", "2026-12-02T00:00:00Z", true)));
    expect(await ingestVideos(dbOnly(), NOW + 1)).toBe(2);
    const rows = await env.DB.prepare("SELECT id, title, thumbnail, published_at, fetched_at FROM desk_videos ORDER BY id").all();
    expect(rows.results).toEqual([
      { id: "vid_aaa1", title: "一本目 (改題)", thumbnail: "https://i1.ytimg.com/vi/vid_aaa1/hqdefault.jpg", published_at: Date.parse("2026-12-01T00:00:00Z"), fetched_at: NOW },
      { id: "vid_bbb2", title: "二本目", thumbnail: "https://i1.ytimg.com/vi/vid_bbb2/hqdefault.jpg", published_at: Date.parse("2026-12-02T00:00:00Z"), fetched_at: NOW },
    ]);
  });

  it("前に読めてから 1 日は、混雑 (429・403・5xx) では投げない。1 日を超えたら投げる", async () => {
    mockFeed(feed(entry("vid_aaa1", "一本目", "2026-12-01T00:00:00Z")));
    await ingestVideos(dbOnly(), NOW);
    for (const status of [429, 403, 503]) {
      mockFeed("busy", status);
      expect(await ingestVideos(dbOnly(), NOW + DAY)).toBe(0);
    }
    mockFeed("busy", 503);
    await expect(ingestVideos(dbOnly(), NOW + DAY + 1)).rejects.toThrow(`HTTP 503 youtube ${CHANNEL}`);
    // チャンネルが消えたときの 404 は待たずに投げる。
    mockFeed("gone", 404);
    await expect(ingestVideos(dbOnly(), NOW + 1)).rejects.toThrow(`HTTP 404 youtube ${CHANNEL}`);
  });

  it("読める動画が無ければ 0、HTTP エラーなら投げる", async () => {
    mockFeed(feed(""));
    expect(await ingestVideos(dbOnly(), NOW)).toBe(0);
    mockFeed("gone", 404);
    await expect(ingestVideos(dbOnly(), NOW)).rejects.toThrow(`HTTP 404 youtube ${CHANNEL}`);
  });
});

describe("アプリの更新 (CloudKit の差分)", () => {
  type Rec = { recordName: string; fields: Record<string, { value: unknown }>; created?: { timestamp: number } };
  const rec = (name: string, modifiedAt: number, created: number, fields: Record<string, unknown> = {}): Rec => ({
    recordName: name,
    fields: { ...Object.fromEntries(Object.entries(fields).map(([k, v]) => [k, { value: v }])), modifiedAt: { value: modifiedAt } },
    created: { timestamp: created },
  });

  /** records/query を返す順に積む。送られた本文を拾う。 */
  function serveQuery(replies: Array<{ status?: number; records?: Rec[]; raw?: string }>): any[] {
    const seen: any[] = [];
    for (const r of replies) {
      fetchMock
        .get(CK_ORIGIN)
        .intercept({ path: CK_QUERY, method: "POST" })
        .reply((opts: { body?: unknown }) => {
          seen.push(JSON.parse(String(opts.body ?? "null")));
          return { statusCode: r.status ?? 200, data: r.raw ?? JSON.stringify({ records: r.records ?? [] }) };
        });
    }
    return seen;
  }

  async function ckEnv(): Promise<AnyEnv> {
    return dbOnly({ CLOUDKIT_KEY_ID: "kid", CLOUDKIT_PRIVATE_KEY: await testCloudKitKey() });
  }

  it("鍵が無ければ何もしない", async () => {
    await ingestAppUpdates(dbOnly(), NOW);
    await ingestAppUpdates(dbOnly({ CLOUDKIT_KEY_ID: "kid" }), NOW);
    expect((await env.DB.prepare("SELECT COUNT(*) AS n FROM discord_digest_cursors").first<{ n: number }>())?.n).toBe(0);
  });

  it("初回は 7 日前から読み、新しく作られた曲とセトリの行だけを数えて、位置を最後の modifiedAt に進める", async () => {
    const seen = serveQuery([
      {
        records: [
          rec("song_new", NOW - 3000, NOW - 3000),
          // 直しただけ (作られたのは 30 日前) は数えない。位置はこちらの modifiedAt まで進む。
          rec("song_edit", NOW - 1000, NOW - 30 * DAY),
        ],
      },
      { records: [rec("si_1", NOW - 2000, NOW - 2000, { showId: "sh_a" }), rec("si_2", NOW - 1500, NOW - 1500, { showId: "sh_a" })] },
    ]);
    await ingestAppUpdates(await ckEnv(), NOW);

    expect(seen.map((b) => [b.query.recordType, b.query.filterBy[0].fieldValue.value, b.desiredKeys])).toEqual([
      ["Song", NOW - 7 * DAY, ["modifiedAt", "deletedAt"]],
      ["SetlistItem", NOW - 7 * DAY, ["showId", "modifiedAt", "deletedAt"]],
    ]);
    const rows = await env.DB.prepare("SELECT kind, subject_id, day, record_ids, at FROM desk_updates ORDER BY kind").all();
    expect(rows.results).toEqual([
      { kind: "setlist", subject_id: "sh_a", day: jstDay(NOW - 2000), record_ids: '["si_1","si_2"]', at: NOW - 1500 },
      { kind: "songs", subject_id: "", day: jstDay(NOW - 3000), record_ids: '["song_new"]', at: NOW - 3000 },
    ]);
    expect(await cursorOf("desk_ck_Song")).toBe(NOW - 1000);
    expect(await cursorOf("desk_ck_SetlistItem")).toBe(NOW - 1500);
  });

  it("2 回目は前回の位置から読み、何も来なければ位置は動かさない", async () => {
    await env.DB.batch([
      env.DB.prepare("INSERT INTO discord_digest_cursors (source, last_rowid) VALUES ('desk_ck_Song', ?)").bind(NOW - 500),
      env.DB.prepare("INSERT INTO discord_digest_cursors (source, last_rowid) VALUES ('desk_ck_SetlistItem', ?)").bind(NOW - 400),
    ]);
    const seen = serveQuery([{ records: [] }, { records: [] }]);
    await ingestAppUpdates(await ckEnv(), NOW);
    expect(seen.map((b) => b.query.filterBy[0].fieldValue.value)).toEqual([NOW - 500, NOW - 400]);
    expect(await cursorOf("desk_ck_Song")).toBe(NOW - 500);
    expect(await cursorOf("desk_ck_SetlistItem")).toBe(NOW - 400);
    expect((await env.DB.prepare("SELECT COUNT(*) AS n FROM desk_updates").first<{ n: number }>())?.n).toBe(0);
  });

  it("CloudKit が失敗したら型の名前を付けて投げ、残りの型は読まない", async () => {
    const seen = serveQuery([{ status: 500, raw: "boom" }]);
    await expect(ingestAppUpdates(await ckEnv(), NOW)).rejects.toThrow("Song: CloudKit HTTP 500: boom");
    expect(seen).toHaveLength(1);
    expect(await cursorOf("desk_ck_Song")).toBeNull();
  });

  it("曲が通ってセトリで失敗したら、曲の分は書いて位置も進め、セトリの位置は残す", async () => {
    serveQuery([{ records: [rec("song_x", NOW - 10, NOW - 10)] }, { raw: "not json" }]);
    await expect(ingestAppUpdates(await ckEnv(), NOW)).rejects.toThrow("SetlistItem: unreadable body");
    expect(await cursorOf("desk_ck_Song")).toBe(NOW - 10);
    expect(await cursorOf("desk_ck_SetlistItem")).toBeNull();
    expect((await env.DB.prepare("SELECT record_ids FROM desk_updates WHERE kind = 'songs'").first<{ record_ids: string }>())?.record_ids).toBe('["song_x"]');
  });

  it("ingestDesk からも走り、失敗は updates: として返す", async () => {
    mockToken();
    mockList("NEWS", { data: { article_list: [] } });
    mockToken();
    mockList("SCHEDULE", { data: { article_list: [] } });
    mockFeed("<feed></feed>");
    serveQuery([{ status: 503, raw: "later" }]);
    await expect(
      ingestDesk({ ...(await ckEnv()), P_DESK_INGEST: "on" } as unknown as AnyEnv, NOW)
    ).rejects.toThrow(/^updates: Song: CloudKit HTTP 503: later$/);
  });
});

describe("アプリの更新を束ねる (前からある行が壊れているとき)", () => {
  const since = NOW;
  const put = (recordIds: string, at: number) =>
    env.DB.prepare("INSERT INTO desk_updates (kind, subject_id, day, record_ids, at) VALUES ('setlist', 'sh_a', ?, ?, ?)")
      .bind(jstDay(since), recordIds, at)
      .run();
  const read = () =>
    env.DB.prepare("SELECT record_ids, at FROM desk_updates WHERE kind = 'setlist' AND subject_id = 'sh_a'").first<{ record_ids: string; at: number }>();

  it("JSON として読めなければ空として足し、時刻は大きい方を残す", async () => {
    await put("not json", since + 100);
    await addDeskUpdates(env, [{ kind: "setlist", subjectId: "sh_a", recordId: "i_new", at: since }]);
    expect(await read()).toEqual({ record_ids: '["i_new"]', at: since + 100 });
  });

  it("配列でなければ空として扱い、配列の中の文字でないものは捨てる", async () => {
    await put('{"a":1}', since);
    await addDeskUpdates(env, [{ kind: "setlist", subjectId: "sh_a", recordId: "i1", at: since + 1 }]);
    expect(await read()).toEqual({ record_ids: '["i1"]', at: since + 1 });

    await env.DB.prepare("UPDATE desk_updates SET record_ids = ? WHERE kind = 'setlist'").bind('["i0", 1, null, "i1"]').run();
    await addDeskUpdates(env, [{ kind: "setlist", subjectId: "sh_a", recordId: "i2", at: since + 2 }]);
    expect(await read()).toEqual({ record_ids: '["i0","i1","i2"]', at: since + 2 });
  });

  it("同じ id が何度来ても 1 回だけ、空の配列なら何も書かない", async () => {
    await addDeskUpdates(env, [
      { kind: "songs", subjectId: "", recordId: "s1", at: since },
      { kind: "songs", subjectId: "", recordId: "s1", at: since + 3 },
    ]);
    await addDeskUpdates(env, []);
    expect((await env.DB.prepare("SELECT record_ids, at FROM desk_updates").all()).results).toEqual([{ record_ids: '["s1"]', at: since + 3 }]);
  });
});

describe("掃除 (動画とスケジュール)", () => {
  it("90 日より前の動画と、終わって 7 日より前のスケジュールを消す", async () => {
    await env.DB.batch([
      env.DB.prepare("INSERT INTO desk_videos (id, title, channel, url, published_at, fetched_at) VALUES ('v_old', 't', 'c', 'u', ?, 0)").bind(NOW - 91 * DAY),
      env.DB.prepare("INSERT INTO desk_videos (id, title, channel, url, published_at, fetched_at) VALUES ('v_new', 't', 'c', 'u', ?, 0)").bind(NOW - 89 * DAY),
      env.DB.prepare("INSERT INTO official_schedule (id, title, url, starts_at, ends_at, fetched_at) VALUES ('s_old', 't', 'u', ?, ?, 0)").bind(NOW - 30 * DAY, NOW - 8 * DAY),
      env.DB.prepare("INSERT INTO official_schedule (id, title, url, starts_at, ends_at, fetched_at) VALUES ('s_new', 't', 'u', ?, ?, 0)").bind(NOW - 30 * DAY, NOW - 6 * DAY),
    ]);
    await sweepDesk(env, NOW);
    expect((await env.DB.prepare("SELECT id FROM desk_videos").all()).results).toEqual([{ id: "v_new" }]);
    expect((await env.DB.prepare("SELECT id FROM official_schedule").all()).results).toEqual([{ id: "s_new" }]);
  });
});
