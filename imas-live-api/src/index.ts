import type { Env } from "./env";
import { runScheduledTasks } from "./scheduled";
import { WorkerEntrypoint } from "cloudflare:workers";
import { internalReads } from "./routes/app_attest";
import { app } from "./app";
import { applySecurityHeaders, checkOrigin, CORS_BASE_HEADERS, makeResponders } from "./responders";

// ---------------------------------------------------------------------------
// Main fetch handler
// ---------------------------------------------------------------------------

const worker = {
  async fetch(request: Request, env: Env, ctx: ExecutionContext): Promise<Response> {
    // request id は、ここで返す応答 (OPTIONS と Origin の 403) の分だけここで作る。ルートに進む要求は
    // toRouteContext (hono_context.ts) が作る (1 要求に 1 つ。移行前と同じ回数)。
    const { cors } = makeResponders(request, env);

    if (request.method === "OPTIONS") {
      return new Response(null, { headers: { ...CORS_BASE_HEADERS, ...cors, "X-Request-Id": crypto.randomUUID() } });
    }

    if (!checkOrigin(request, env)) {
      const requestId = crypto.randomUUID();
      return new Response(JSON.stringify({ error: "Forbidden: origin not allowed" }), {
        status: 403,
        headers: {
          "Content-Type": "application/json; charset=utf-8",
          "Vary": "Origin",
          "X-Content-Type-Options": "nosniff",
          "X-Request-Id": requestId,
        },
      });
    }

    const url = new URL(request.url);
    const path = url.pathname;

    // ----------------------------------------------------------------
    // エッジキャッシュ (Cache API)
    // ----------------------------------------------------------------
    // 公開GET (レスポンスに Cache-Control: public を返すエンドポイント) を Cloudflare
    // エッジで全端末横断キャッシュし、Worker 起動回数と D1 行読みを大幅に削減する。
    // - ユーザー依存エンドポイント (my_tag_ids / has_user_voted / my_vote_count 等) は
    //   意図的に Cache-Control を付けていないので自動的に対象外になる。
    // - 認証付きリクエストは絶対にキャッシュしない (個人データ漏洩防止)。
    // - キャッシュキーは URL のみ (device/app-token ヘッダに依存させない) で正規化する。
    // - 応答が X-Device-Id で変わるエンドポイント (GET /songs/:id/detail の
    //   my_tag_ids / my_vote) は、端末ヘッダ付きリクエストを共有キャッシュから
    //   完全に外す (読みも書きもしない)。キャッシュキーが URL のみなので、外さないと
    //   他人の my_* が配られる / 自分の my_* が消えた応答を掴む。
    //   ※ 他の公開 GET (favorites/ranking, songs/:id/similar 等) は端末非依存なので
    //     従来どおり X-Device-Id 付きでもエッジで賄う。
    const varyByDeviceId = /^\/songs\/[^/]+\/detail$/.test(path);
    // 歌詞は共有キャッシュに載せない。**要件は「まとめ取りできないこと」と
    // 「リクエスト回数が数えられること」**の 2 つで、エッジで返してしまうと後者が
    // 崩れる (Worker に届かず logLyricsRead が走らない = JASRAC 年次報告の
    // 19 項目目が数えられない)。
    //
    // 以前はここを Authorization の有無で間接的に外していたが、それだと
    // 「未認証は配れない」という要件でない制約が付いてくる。除外はパスで明示する。
    const isLyricsRead =
      /^\/songs\/[^/]+\/lyrics$/.test(path) || path === "/lyrics/search";
    // 同期の目録は誰が呼んでも同じ値で、作るたびに CloudKit を型の数だけ問い合わせる。
    // Authorization を付ければ共有キャッシュを素通りできる、という抜け道を作らない。
    const sharedForEveryone = path === "/sync/manifest";
    const edgeCacheEligible =
      request.method === "GET" &&
      !isLyricsRead &&
      (sharedForEveryone || !request.headers.get("Authorization")) &&
      !(varyByDeviceId && request.headers.get("X-Device-Id"));
    const cacheKey = new Request(url.toString(), { method: "GET" });
    if (edgeCacheEligible) {
      const cached = await caches.default.match(cacheKey);
      if (cached) {
        // 観測用: エッジキャッシュ命中を明示 (cf-cache-status は Cache API では出ないため)。
        const hit = new Response(cached.body, cached);
        hit.headers.set("X-Edge-Cache", "HIT");
        return hit;
      }
    }

    // ルーティングと各ルートは Hono の app (app.ts)。request は同じオブジェクトのまま渡す
    // (internalReads の WeakSet を引くため)。第 3 引数の ctx は waitUntil に要る。
    const response = applySecurityHeaders(await app.fetch(request, env, ctx));
    // 公開 (Cache-Control: public) かつ成功GETのみエッジへ保存。TTL はレスポンスの max-age に従う。
    if (edgeCacheEligible && response.ok) {
      const cc = response.headers.get("Cache-Control");
      if (cc && cc.includes("public") && cc.includes("max-age")) {
        ctx.waitUntil(caches.default.put(cacheKey, response.clone()));
      }
    }
    return response;
  },

  // cron: 掃除と日次の集計 (scheduled.ts)。wrangler.jsonc の crons と対。
  async scheduled(event: ScheduledEvent, env: Env, _ctx: ExecutionContext): Promise<void> {
    await runScheduledTasks(event.cron, env);
  },
};
export default worker;

/**
 * Web の Worker が読んでよいもの: ノートの一覧・記事 (札で埋めたもの)・ある曲やタグが出てくるノート・書き手、お題のひとことの一覧、
 * ノートの画像とプロフィール画像。GET だけ。
 * お題 (docs/WEB-POLLS.md): 一覧・件数・1 件 (候補と票数)・締切後の属性別結果と、候補の名前を引く札 (/cards)。
 * ログインを持ち込めないので、/polls/:id の自分の票はいつも空 (自分の票は /api の中継で別に読む)。
 * ひとことは公開の一覧だけ (本人向けの /comments/me は通さない)。
 * refs の id は 200 文字まで (validateOpaqueKey)。ここで見る道は %E3%81%82 の形なので、日本語は 1 文字が 9 文字になる。
 */
export const WEB_READABLE =
  /^\/(notes|notes\/[a-z0-9]{1,20}\/rendered|notes\/refs\/[a-z_]{1,20}\/[^/]{1,1800}|writers\/[a-z0-9]{1,20}|writers\/@[a-z0-9_]{3,20}|polls|polls\/counts|polls\/[A-Za-z0-9_-]{1,64}|polls\/[A-Za-z0-9_-]{1,64}\/(?:comments|segments)|cards|note-images\/[a-z0-9]{8,32}\.(?:jpg|png|webp|gif)|avatars\/[a-z0-9]{16}\.(?:jpg|png|webp))$/;

/** WebReader の中身 (クラスの外に出してあるのはテストから呼ぶため)。 */
export async function webRead(request: Request, env: Env, ctx: ExecutionContext): Promise<Response> {
  const url = new URL(request.url);
  if (request.method !== "GET" || !WEB_READABLE.test(url.pathname)) {
    return new Response(JSON.stringify({ error: "Not found" }), { status: 404, headers: { "Content-Type": "application/json; charset=utf-8" } });
  }
  const inner = new Request(url.toString(), { method: "GET" });
  internalReads.add(inner);
  return worker.fetch(inner, env, ctx);
}

/**
 * Web の Worker (imas-live-web) 専用の口。wrangler の services で entrypoint: "WebReader" を
 * 指して繋ぐ。インターネットからは届かないので、ここを通った読み取りはアプリ証明の関所を通す。
 * ログインや端末の印は持ち込ませない (誰が読んでも同じ中身 = 公開キャッシュに載る形だけ)。
 */
export class WebReader extends WorkerEntrypoint<Env> {
  async fetch(request: Request): Promise<Response> {
    return webRead(request, this.env, this.ctx);
  }
}
