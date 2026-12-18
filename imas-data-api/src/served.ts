// served.ts — D1 を読むルートの費用の守り (docs/ARCHITECTURE-data-api.md §5)。
//
// ルートは引数を確かめて (400 はここより前に返す) キャッシュの鍵を決めてから served を呼ぶ。
//   1. 同期の版を読む (isolate に 1 分覚える)。読めなければ 503
//   2. 版つきの鍵でエッジのキャッシュを引く。当たれば D1 に行かない
//   3. 当たらなければ IP ごとのレート制限を数える。超えたら 429
//   4. run で D1 を読む。失敗は 503。public の応答だけをキャッシュに載せる
// HEAD の本文は Hono が落とす (キャッシュには GET と同じ本文つきで載る)。

import { SQL_VERSION } from "./queries";
import { fail } from "./responders";
import type { RouteContext } from "./routing";

const VERSION_TTL_MS = 60_000;

let versionMemo: { value: string; at: number } | undefined;
/** テストが isolate をまたいだ状態を捨てるため */
export function resetMemo(): void {
  versionMemo = undefined;
}

async function currentVersion(env: RouteContext["env"], now: number): Promise<string> {
  if (versionMemo && now - versionMemo.at < VERSION_TTL_MS) return versionMemo.value;
  const row = await env.DB.prepare(SQL_VERSION).first<{ value: string }>();
  if (!row) throw new Error("meta.version が無い (まだ同期されていない)");
  versionMemo = { value: row.value, at: now };
  return row.value;
}

/** key は正規化したパスとクエリ (`/v1/idols?brand=ml`)。同じ要求なら同じ鍵になるように作る。 */
export async function served(ctx: RouteContext, key: string, run: () => Promise<Response>): Promise<Response> {
  const { env, deps, request } = ctx;
  // 同期の版はエッジのキャッシュ鍵に入れる。isolate に 1 分覚えさせて D1 を毎回読まない。
  const now = (deps.now ?? Date.now)();
  let version: string;
  try {
    version = await currentVersion(env, now);
  } catch {
    return fail(503, "unavailable", "データベースを読めません");
  }
  const cacheKey = new Request(`https://cache.imas-data-api.invalid/${encodeURIComponent(version)}${key}`);
  const hit = await deps.cache.match(cacheKey);
  if (hit) return hit;

  // ここから先は D1 を読む。キャッシュに当たらないリクエストだけを数える。
  const ip = request.headers.get("CF-Connecting-IP") ?? "unknown";
  const verdict = await env.RATE_LIMITER.limit({ key: ip });
  if (!verdict.success) {
    const r = fail(429, "rate_limited", "リクエストが多すぎます。しばらくしてから再試行してください");
    r.headers.set("Retry-After", "60");
    return r;
  }

  let response: Response;
  try {
    response = await run();
  } catch {
    return fail(503, "unavailable", "データベースを読めません");
  }
  if (response.headers.get("Cache-Control")?.startsWith("public")) {
    ctx.waitUntil(deps.cache.put(cacheKey, response.clone()));
  }
  return response;
}
