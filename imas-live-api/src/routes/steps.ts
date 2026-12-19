// routes/steps.ts — ルート表で guarded() に渡す前段の確認。
//
// 移す前は各ハンドラの先頭に `const user = await getAuthUser(...); if (!user) return ...` や
// `const id = decodePathParam(...); if (id instanceof Response) return id;` が並んでいた。
// その先頭の数行を、ここの確認の列としてルート表に書く。文言・ステータス・順は移す前と同じ。
//
// IP の枠 (ipQuota) はここで 1 つ取り、各ルートの成功の地点 (commitIpRateLimit) で使ったことにする。
// 使わずに終わった枠は routing.ts が返す。guards.ts の requireIpQuota のコメントを参照。

import { getAuthUser, type AuthUser } from "../auth";
import type { IpRateCheck, IpRateLimits, IpRateScope } from "../rate_limit";
import type { RawParams, Step } from "../routing";
import type { RouteContext } from "./context";
import { decodePathParam, requireDeviceWrite, requireIpQuota } from "./guards";

/** ログイン必須。無ければ 401 `Unauthorized`。 */
export const authUser: Step<{ user: AuthUser }> = Object.assign(
  async (ctx: RouteContext) => {
    const user = await getAuthUser(ctx.request, ctx.env);
    return user ? { user } : ctx.error("Unauthorized", 401);
  },
  { doc: { auth: "required" } as const }
);

/** ログインしていれば利用者、していなければ null (止めない)。 */
export const optionalUser: Step<{ user: AuthUser | null }> = Object.assign(
  async (ctx: RouteContext) => ({ user: await getAuthUser(ctx.request, ctx.env) }),
  { doc: { auth: "optional" } as const }
);

/**
 * パスの値 `:name` を percent-decode して、同じ名前で渡す。壊れた符号化は 400 `invalid <label>`。
 * label は応答の文言に出る名前 (song_id 等)。
 */
export function pathParam<const K extends string>(name: K, label: string): Step<Record<K, string>> {
  return Object.assign(
    (ctx: RouteContext, params: RawParams) => {
      const value = decodePathParam(ctx, params[name], label);
      return value instanceof Response ? value : ({ [name]: value } as Record<K, string>);
    },
    { doc: { pathParam: name } }
  );
}

/** 端末集計の書き込み: X-Device-Id 必須 → IP の枠 (成功しなければ返す)。 */
export const deviceWrite: Step<{ deviceId: string; ipQuota: IpRateCheck }> = Object.assign(
  (ctx: RouteContext) => requireDeviceWrite(ctx),
  { doc: { header: "X-Device-Id", description: "端末 ID (端末ごとの集計の主体)" } }
);

/** IP の枠を 1 つ取る (成功しなければ返す)。尽きていれば 429。 */
export function ipQuota(scope: IpRateScope, limits?: IpRateLimits): Step<{ ipQuota: IpRateCheck }> {
  return async (ctx) => {
    const check = await requireIpQuota(ctx, scope, limits);
    return check instanceof Response ? check : { ipQuota: check };
  };
}
