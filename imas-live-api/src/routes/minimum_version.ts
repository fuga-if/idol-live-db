// routes/minimum_version.ts — 古いアプリを締め出す下限 (最低バージョン)。
//
//   GET /minimum-version — {"ios": "2.11.0", "android": "2.11.0"}
//
// アプリは起動のたびと前面に居る間 30 分ごとにここを読み、いまの版が下限より古ければ
// 全画面の「更新してください」だけを出す (閉じられない)。前回の値は端末が覚えていて、
// 次の起動では取りに行く前から効く。比べ方と読めない値の扱いは imas-core
// `domain/app_version_gate.rs` (読めない値・空は誰も締め出さない)。
//
// 値は wrangler.jsonc の vars (`MINIMUM_VERSION_IOS` / `MINIMUM_VERSION_ANDROID`)。
// 変えるときは書き換えて `npm run deploy`。手順と注意は docs/MINIMUM_VERSION.md。
// D1 は読まない (起動のたびに全端末が叩く口なので、行読みを出さない)。
//
// 端末にも人にも依らない値なので、エッジで全端末に共有する (index.ts の Cache API)。
// 締め出しが届くまでの遅れは、この max-age とアプリの取り直し間隔の和が上限。
// パスと応答の鍵の綴りは imas-core のテスト (`api_route_uses_the_same_path_and_keys`) が見張る。

import { startupDocs } from "./startup_doc";
import type { Route } from "../routing";
import type { RouteContext } from "./context";

/** エッジで共有する秒数。 */
const MINIMUM_VERSION_MAX_AGE_SECONDS = 300;

export const minimumVersionRoutes: readonly Route[] = [
  { method: "GET", path: "/minimum-version", handler: (ctx) => handleMinimumVersion(ctx), doc: startupDocs.minimumVersion },
];

async function handleMinimumVersion(ctx: RouteContext): Promise<Response> {
  const { env, json } = ctx;
  return json(
    {
      ios: (env.MINIMUM_VERSION_IOS ?? "").trim(),
      android: (env.MINIMUM_VERSION_ANDROID ?? "").trim(),
    },
    200,
    { "Cache-Control": `public, max-age=${MINIMUM_VERSION_MAX_AGE_SECONDS}` }
  );
}
