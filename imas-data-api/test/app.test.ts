import { beforeEach, describe, expect, it } from "vitest";
import { handle, resetMemo, type Deps, type Env } from "../src/app";
type J = any;
import { ctx, d1, emptyDb, memoryCache, realFold } from "./helpers";
import { checked } from "./support/openapi";

/** handle を呼び、GET の JSON の応答をルートの説明 (Route.doc) に照らす。 */
async function call(request: Request, env: Env, c: ExecutionContext, deps: Deps): Promise<Response> {
  return checked(request, await handle(request.clone(), env, c, deps));
}

const fold = (await realFold()) ?? ((s: string) => s.toLowerCase());
const hasRealFold = (await realFold()) !== null;

function setup() {
  const db = emptyDb();
  db.exec(`
    INSERT INTO meta VALUES ('version','v-test'),('generated_at','2026-10-01T00:00:00Z');
    INSERT INTO idols VALUES (1,'ml_a','ml','春日未来','かすが みく',0),(2,'ml_b','ml','最上静香','もがみ しずか',0),(3,'cg_c','cg','島村卯月','しまむら うづき',0);
    INSERT INTO songs VALUES (1,'s1','ml','Thank You!','Thank You!','2020-01-01'),(2,'s2','cg','ありがとう','ありがとう','2019-01-01');
    INSERT INTO song_idols VALUES ('ml_a',1);
    INSERT INTO units VALUES (1,'u1','ml','LiLiLiLi','りりりり',1);
    INSERT INTO docs VALUES ('idol','ml_a','{"schema_version":1,"id":"ml_a","name":"春日未来"}'),('facts','ml_a','{"schema_version":1,"id":"ml_a","name":"春日未来","categories":{}}'),('brands','all','{"schema_version":1,"brands":[]}');
  `);
  const t = (kind: string, s: string, ord: number) =>
    db.prepare("INSERT INTO terms VALUES (?,?,?)").run(kind, fold(s), ord);
  t("idol", "春日未来", 1); t("idol", "かすが みく", 1); t("idol", "最上静香", 2); t("idol", "島村卯月", 3);
  t("song", "Thank You!", 1); t("song", "ありがとう", 2);
  const { db: env, stats } = d1(db);
  let limited = false;
  const e: Env = {
    DB: env,
    RATE_LIMITER: { limit: async () => ({ success: !limited }) },
  };
  const deps: Deps = { fold, cache: memoryCache() };
  const get = (path: string, init?: RequestInit) =>
    call(new Request(`https://x.test${path}`, init), e, ctx, deps);
  return { get, stats, limit: () => (limited = true), deps };
}

beforeEach(() => resetMemo());

describe("同期のダイジェスト", () => {
  it("/v1/sync-digest は型ごとの値を返し、/v1/meta には混ぜない", async () => {
    const { get } = setup();
    const empty = await get("/v1/sync-digest");
    expect(empty.status).toBe(200);
    expect(await empty.json()).toEqual({ generated_at: "2026-10-01T00:00:00Z", digests: {} });
  });

  it("meta に入った sync_digest:* だけを拾う", async () => {
    const db = emptyDb();
    db.exec(`INSERT INTO meta VALUES ('version','v-d'),('generated_at','2026-11-14T00:00:00Z'),
      ('sync_digest:Song','2-aaaa'),('sync_digest:Show','1-bbbb'),('song_count','2');`);
    const e: Env = { DB: d1(db).db, RATE_LIMITER: { limit: async () => ({ success: true }) } };
    const deps: Deps = { fold, cache: memoryCache() };
    const get = (path: string) => call(new Request(`https://x.test${path}`), e, ctx, deps);

    const r = await get("/v1/sync-digest");
    expect(r.headers.get("Cache-Control")).toBe("public, max-age=3600");
    expect(await r.json()).toEqual({
      generated_at: "2026-11-14T00:00:00Z",
      digests: { Song: "2-aaaa", Show: "1-bbbb" },
    });
    const meta = (await (await get("/v1/meta")).json()) as J;
    expect(Object.keys(meta).sort()).toEqual(["generated_at", "song_count", "version"]);
  });
});

describe("ルーティング", () => {
  it("詳細は文書をそのまま返し、CORS とキャッシュ指示が付く", async () => {
    const { get } = setup();
    const r = await get("/v1/idols/ml_a");
    expect(r.status).toBe(200);
    expect(await r.text()).toBe('{"schema_version":1,"id":"ml_a","name":"春日未来"}');
    expect(r.headers.get("Access-Control-Allow-Origin")).toBe("*");
    expect(r.headers.get("Cache-Control")).toBe("public, max-age=3600");
  });

  it("/v1/idols/:id/facts は項目の束の文書を 1 行で返す", async () => {
    const { get, stats } = setup();
    const r = await get("/v1/idols/ml_a/facts");
    expect(r.status).toBe(200);
    expect(await r.text()).toBe('{"schema_version":1,"id":"ml_a","name":"春日未来","categories":{}}');
    expect(r.headers.get("Cache-Control")).toBe("public, max-age=3600");
    expect(r.headers.get("Access-Control-Allow-Origin")).toBe("*");
    expect(stats.statements).toBe(2); // 版の確認 + 主キー 1 行
    expect((await get("/v1/idols/none/facts")).status).toBe(404);
    // facts は idols だけ。曲やユニットには無い。
    expect((await get("/v1/songs/s1/facts")).status).toBe(404);
    expect((await get("/v1/idols/ml_a/other")).status).toBe(404);
    expect((await get("/v1/idols/%E0%A4%A/facts")).status).toBe(400);
  });

  it("日本語 id は percent-encode のままでも引ける", async () => {
    const { get } = setup();
    expect((await get("/v1/idols/" + encodeURIComponent("ml_a"))).status).toBe(200);
    expect((await get("/v1/idols/%E3%81%82")).status).toBe(404);
  });

  it("無い id は 404 JSON、知らないパスも 404、POST は 405、OPTIONS は 204", async () => {
    const { get } = setup();
    const r = await get("/v1/songs/none");
    expect(r.status).toBe(404);
    expect((await r.json() as J).error.code).toBe("not_found");
    expect((await get("/")).status).toBe(404);
    expect((await get("/v1/idols/a", { method: "POST" })).status).toBe(405);
    const o = await get("/v1/idols", { method: "OPTIONS" });
    expect(o.status).toBe(204);
    expect(o.headers.get("Access-Control-Allow-Methods")).toContain("GET");
  });

  it("一覧はキーセットで続きを読める", async () => {
    const { get } = setup();
    const a = await (await get("/v1/idols?limit=2")).json() as J;
    expect(a.items.map((i: { id: string }) => i.id)).toEqual(["ml_a", "ml_b"]);
    expect(a.next_cursor).toBe(2);
    const b = await (await get("/v1/idols?limit=2&cursor=2")).json() as J;
    expect(b.items.map((i: { id: string }) => i.id)).toEqual(["cg_c"]);
    expect(b.next_cursor).toBeNull();
    expect(a.items[0].path).toBe("/v1/idols/ml_a");
  });

  it("brand と持ち歌 (idol) と前方一致で絞れる", async () => {
    const { get } = setup();
    expect((await (await get("/v1/idols?brand=cg")).json() as J).items.map((i: { id: string }) => i.id)).toEqual(["cg_c"]);
    expect((await (await get("/v1/songs?idol=ml_a")).json() as J).items.map((i: { id: string }) => i.id)).toEqual(["s1"]);
    expect((await (await get("/v1/idols?q=" + encodeURIComponent("春日"))).json() as J).items.map((i: { id: string }) => i.id)).toEqual(["ml_a"]);
    expect((await (await get("/v1/idols?q=" + encodeURIComponent("春日") + "&brand=cg")).json() as J).items).toEqual([]);
    expect((await (await get("/v1/songs?q=thank")).json() as J).items.map((i: { id: string }) => i.id)).toEqual(["s1"]);
  });

  it.runIf(hasRealFold)("かな・カナの揺れは本物の畳み込みで吸収される", async () => {
    const { get } = setup();
    expect((await (await get("/v1/idols?q=" + encodeURIComponent("カスガ"))).json() as J).items.map((i: { id: string }) => i.id)).toEqual(["ml_a"]);
  });

  it("不正な引数は 400 で、DB に行かない", async () => {
    const { get, stats } = setup();
    for (const p of ["limit=0", "limit=101", "limit=x", "cursor=-1", "brand=A%20B", "foo=1", "q=a&idol=b"]) {
      const path = p.startsWith("q=") ? `/v1/songs?${p}` : `/v1/idols?${p}`;
      expect((await get(path)).status, path).toBe(400);
    }
    expect(stats.statements).toBe(0);
  });
});

describe("費用の守り", () => {
  it("同じ要求の 2 回目はキャッシュに当たり、D1 を読まない", async () => {
    const { get, stats } = setup();
    await get("/v1/idols/ml_a");
    const before = stats.statements;
    const r = await get("/v1/idols/ml_a");
    expect(r.status).toBe(200);
    expect(stats.statements).toBe(before);
    // 引数の並びが違っても同じ鍵
    await get("/v1/idols?limit=5&brand=ml");
    const mid = stats.statements;
    await get("/v1/idols?brand=ml&limit=5");
    expect(stats.statements).toBe(mid);
  });

  it("キャッシュに無い要求は、制限を超えると 429 になる (当たる要求は通る)", async () => {
    const { get, limit } = setup();
    await get("/v1/idols/ml_a");
    limit();
    expect((await get("/v1/idols/ml_a")).status).toBe(200);
    const r = await get("/v1/songs/s1");
    expect(r.status).toBe(429);
    expect(r.headers.get("Retry-After")).toBe("60");
  });

  it("同期の版が変わるとキャッシュの鍵が変わる", async () => {
    const s = setup();
    await s.get("/v1/idols/ml_a");
    resetMemo();
    // 版を差し替える
    const db = emptyDb();
    db.exec(`INSERT INTO meta VALUES ('version','v2'); INSERT INTO docs VALUES ('idol','ml_a','{"schema_version":1,"id":"new","name":"x"}');`);
    const { db: d } = d1(db);
    const r = await call(new Request("https://x.test/v1/idols/ml_a"), {
      DB: d, RATE_LIMITER: { limit: async () => ({ success: true }) },
    }, ctx, s.deps);
    expect(((await r.json()) as J).id).toBe("new");
  });
});

// Hono への置き換えで既定の挙動が変わりやすい点を先に書き留める。
describe("入口の挙動 (Hono 移行の前に固定)", () => {
  it("末尾のスラッシュと空のセグメントは無視して同じルートに当たる", async () => {
    const { get } = setup();
    for (const path of ["/v1/meta/", "/v1//meta", "//v1/meta", "/v1/idols/ml_a/", "/v1//idols//ml_a", "/v1/idols/ml_a/facts/"]) {
      expect((await get(path)).status, path).toBe(200);
    }
    const list = await get("/v1/idols/?limit=1");
    expect(list.status).toBe(200);
    expect(((await list.json()) as J).items).toHaveLength(1);
  });

  it("v1 の外・大文字・深すぎるパスは 404 で、DB に行かない", async () => {
    const { get, stats } = setup();
    for (const path of ["/", "/v1", "/v2/meta", "/V1/meta", "/v1/META", "/v1/idols/a/b/c", "/v1/units/u1/facts", "/v1/meta/x"]) {
      const r = await get(path);
      expect(r.status, path).toBe(404);
      expect(r.headers.get("Cache-Control"), path).toBe("public, max-age=60");
      expect(r.headers.get("Access-Control-Allow-Origin"), path).toBe("*");
      expect(((await r.json()) as J).error.code, path).toBe("not_found");
    }
    expect(stats.statements).toBe(0);
  });

  it("GET と HEAD と OPTIONS 以外は、知らないパスでも 405", async () => {
    const { get, stats } = setup();
    for (const method of ["POST", "PUT", "DELETE", "PATCH"]) {
      for (const path of ["/v1/meta", "/nope"]) {
        const r = await get(path, { method });
        expect(r.status, `${method} ${path}`).toBe(405);
        expect(r.headers.get("Cache-Control")).toBe("no-store");
        expect(((await r.json()) as J).error.code).toBe("method_not_allowed");
      }
    }
    expect(stats.statements).toBe(0);
  });

  it("OPTIONS はどのパスでも 204 と CORS だけ", async () => {
    const { get, stats } = setup();
    for (const path of ["/v1/meta", "/nope"]) {
      const r = await get(path, { method: "OPTIONS" });
      expect(r.status).toBe(204);
      expect(r.headers.get("Access-Control-Allow-Origin")).toBe("*");
      expect(r.headers.get("Access-Control-Max-Age")).toBe("86400");
      expect(r.headers.get("Cache-Control")).toBeNull();
      expect(await r.text()).toBe("");
    }
    expect(stats.statements).toBe(0);
  });

  it("HEAD は GET と同じステータスとヘッダで、本文が無い", async () => {
    const { get } = setup();
    const r = await get("/v1/idols/ml_a", { method: "HEAD" });
    expect(r.status).toBe(200);
    expect(r.headers.get("Cache-Control")).toBe("public, max-age=3600");
    expect(r.headers.get("Content-Type")).toBe("application/json; charset=utf-8");
    expect(await r.text()).toBe("");
    // HEAD で載せたキャッシュを GET が読んでも本文がある
    expect(await (await get("/v1/idols/ml_a")).text()).toBe('{"schema_version":1,"id":"ml_a","name":"春日未来"}');
    expect((await get("/v1/idols/none", { method: "HEAD" })).status).toBe(404);
    expect((await get("/v1/idols?limit=0", { method: "HEAD" })).status).toBe(400);
  });

  it("%2F を含む id はデコードして 1 つの id として引く", async () => {
    const db = emptyDb();
    db.exec(`INSERT INTO meta VALUES ('version','v'); INSERT INTO docs VALUES ('idol','a/b','{"schema_version":1,"id":"a/b","name":"x"}'),('facts','a/b','{"schema_version":1,"id":"a/b","name":"x","categories":{}}');`);
    const e: Env = { DB: d1(db).db, RATE_LIMITER: { limit: async () => ({ success: true }) } };
    const deps: Deps = { fold, cache: memoryCache() };
    const get = (path: string) => call(new Request(`https://x.test${path}`), e, ctx, deps);
    expect(((await (await get("/v1/idols/a%2Fb")).json()) as J).id).toBe("a/b");
    expect(((await (await get("/v1/idols/a%2Fb/facts")).json()) as J).categories).toEqual({});
  });

  it("壊れた id と長すぎる id は 400 で、DB に行かない", async () => {
    const { get, stats } = setup();
    for (const path of ["/v1/idols/%E0%A4%A", "/v1/songs/%", "/v1/units/" + "a".repeat(201), "/v1/idols/%E0%A4%A/facts"]) {
      const r = await get(path);
      expect(r.status, path).toBe(400);
      expect(r.headers.get("Cache-Control")).toBe("no-store");
      expect(((await r.json()) as J).error.code).toBe("bad_request");
    }
    expect((await get("/v1/units/" + "a".repeat(200))).status).toBe(404);
    expect(stats.statements).toBe(2); // 200 文字の 404 のときの版の確認と主キー 1 行だけ
  });

  it("空の引数は無いものとして扱い、キャッシュの鍵も同じ", async () => {
    const { get, stats } = setup();
    const a = await (await get("/v1/idols?q=&brand=&limit=&cursor=")).json();
    const before = stats.statements;
    const b = await (await get("/v1/idols")).json();
    expect(b).toEqual(a);
    expect(stats.statements).toBe(before);
  });

  it("引数の 400 は文言まで固定する", async () => {
    const { get } = setup();
    const msg = async (path: string) => ((await (await get(path)).json()) as J).error.message;
    expect(await msg("/v1/idols?foo=1")).toBe("知らない引数: foo (使えるのは q / brand / limit / cursor)");
    expect(await msg("/v1/songs?foo=1")).toBe("知らない引数: foo (使えるのは q / brand / limit / cursor / idol)");
    expect(await msg("/v1/idols?idol=x")).toBe("知らない引数: idol (使えるのは q / brand / limit / cursor)");
    expect(await msg("/v1/idols?limit=x")).toBe("limit は整数です");
    expect(await msg("/v1/idols?limit=101")).toBe("limit は 1〜100 です");
    expect(await msg("/v1/idols?cursor=-1")).toBe("cursor は整数です");
    expect(await msg("/v1/idols?brand=A")).toBe("brand が不正です");
    expect(await msg("/v1/idols?q=" + "a".repeat(65))).toBe("q は 64 文字までです");
    expect(await msg("/v1/songs?idol=" + "a".repeat(201))).toBe("idol が不正です");
    expect(await msg("/v1/songs?q=a&idol=b")).toBe("q と idol は同時に使えません");
    expect(await msg("/v1/idols/%E0%A4%A")).toBe("id の percent-encoding が壊れています");
    expect(await msg("/v1/idols/" + "a".repeat(201))).toBe("id が不正です");
  });

  it("同期されていない (meta.version が無い) と 503", async () => {
    const e: Env = { DB: d1(emptyDb()).db, RATE_LIMITER: { limit: async () => ({ success: true }) } };
    const r = await call(new Request("https://x.test/v1/meta"), e, ctx, { fold, cache: memoryCache() });
    expect(r.status).toBe(503);
    expect(r.headers.get("Cache-Control")).toBe("no-store");
    expect(((await r.json()) as J).error.code).toBe("unavailable");
  });

  it("429 は no-store で、本文に code が入る", async () => {
    const { get, limit } = setup();
    limit();
    const r = await get("/v1/meta");
    expect(r.status).toBe(429);
    expect(r.headers.get("Cache-Control")).toBe("no-store");
    expect(r.headers.get("Access-Control-Allow-Origin")).toBe("*");
    expect(((await r.json()) as J).error.code).toBe("rate_limited");
  });
});

describe("ハンドラの外の失敗", () => {
  it("キャッシュが例外を投げたら 500 で、エラー文を応答に出さない", async () => {
    const db = emptyDb();
    db.exec(`INSERT INTO meta VALUES ('version','v');`);
    const e: Env = { DB: d1(db).db, RATE_LIMITER: { limit: async () => ({ success: true }) } };
    const cache = { match: async () => { throw new Error("secret detail"); } } as unknown as Cache;
    const errors: unknown[] = [];
    const orig = console.error;
    console.error = (...a: unknown[]) => void errors.push(a);
    try {
      const r = await call(new Request("https://x.test/v1/meta"), e, ctx, { fold, cache });
      expect(r.status).toBe(500);
      expect(r.headers.get("Cache-Control")).toBe("no-store");
      const text = await r.text();
      expect(JSON.parse(text).error.code).toBe("internal_error");
      expect(text).not.toContain("secret");
    } finally {
      console.error = orig;
    }
    expect(errors).toHaveLength(1);
  });
});
