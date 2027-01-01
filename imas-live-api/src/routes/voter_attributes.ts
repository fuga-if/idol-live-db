// routes/voter_attributes.ts — 投票に添える属性をアカウント (users.voter_attrs) に保存する口。
//
//   GET /users/me/voter-attributes — 保存した属性 ({ voter_attributes: {...} | null })
//   PUT /users/me/voter-attributes — 保存する (本文 { voter_attributes: {...} })。保存した形を返す。
//
// 形は imas-core の VoterAttributes (キーは snake_case)。アプリは本文の組み立てと読み取りをコア
// (`voter_attributes_account_body` / `voter_attributes_from_account`) に任せる。投票の本文に添える
// `attrs` (P歴の区分・担当ブランド) はこれまでどおりアプリがコアで作る。ここは入れ物と検証だけ。
// どの属性も任意。10 人に満たない区分を伏せるのは集計の側 (poll_segments.ts)。

import { accountDocs } from "./account_doc";
import { getAuthUser } from "../auth";
import { AGES, GENDERS } from "../poll_segments";
import { checkRateLimit } from "../rate_limit";
import type { Route } from "../routing";
import type { RouteContext } from "./context";
import { readJsonBody, requireActiveUser } from "./guards";

/** アプリが選ばせる「P になった年」の最初の年 (imas-core FIRST_CAREER_YEAR と同じ)。 */
const FIRST_CAREER_YEAR = 2005;

export type StoredVoterAttributes = {
  gender: string | null;
  age: string | null;
  career_start_year: number | null;
  share_brands: boolean;
  prompted: boolean;
};

/** 本文の voter_attributes を検証して保存する形にする。不正なら文字列 (エラー文)。知らないキーは捨てる。 */
export function parseVoterAttributes(raw: unknown, nowMs: number = Date.now()): StoredVoterAttributes | string {
  if (typeof raw !== "object" || raw === null || Array.isArray(raw)) return "voter_attributes must be an object";
  const a = raw as Record<string, unknown>;
  const out: StoredVoterAttributes = { gender: null, age: null, career_start_year: null, share_brands: false, prompted: false };
  for (const [key, allowed] of [["gender", GENDERS], ["age", AGES]] as const) {
    const v = a[key];
    if (v === undefined || v === null) continue;
    if (typeof v !== "string" || !(allowed as readonly string[]).includes(v)) return `voter_attributes.${key} is invalid`;
    out[key] = v;
  }
  const y = a.career_start_year;
  if (y !== undefined && y !== null) {
    // 年の境目の時差を見て、来年までは受ける。
    const maxYear = new Date(nowMs).getUTCFullYear() + 1;
    if (typeof y !== "number" || !Number.isInteger(y) || y < FIRST_CAREER_YEAR || y > maxYear) {
      return "voter_attributes.career_start_year is invalid";
    }
    out.career_start_year = y;
  }
  for (const key of ["share_brands", "prompted"] as const) {
    const v = a[key];
    if (v === undefined || v === null) continue;
    if (typeof v !== "boolean") return `voter_attributes.${key} must be boolean`;
    out[key] = v;
  }
  return out;
}

/** 保存してある JSON を読む。壊れていれば null (まだ保存していない扱い)。 */
function readStored(text: string | null | undefined): StoredVoterAttributes | null {
  if (!text) return null;
  try {
    const parsed = parseVoterAttributes(JSON.parse(text));
    return typeof parsed === "string" ? null : parsed;
  } catch {
    return null;
  }
}

/** /users/me/voter-attributes (GET・PUT)。 */
export const voterAttributesRoutes: readonly Route[] = [
  { method: ["GET", "PUT"], path: "/users/me/voter-attributes", handler: (ctx) => handleVoterAttributes(ctx), docs: { GET: accountDocs.voterAttributes, PUT: accountDocs.setVoterAttributes } },
];

async function handleVoterAttributes(ctx: RouteContext): Promise<Response | null> {
  const { request, env, json, error, rateLimitResponse } = ctx;

  if (request.method === "GET") {
    const user = await getAuthUser(request, env);
    if (!user) return error("Unauthorized", 401);
    const row = await env.DB.prepare("SELECT voter_attrs FROM users WHERE id = ?")
      .bind(user.uid)
      .first<{ voter_attrs: string | null }>();
    if (!row) return error("user not found", 404);
    return json({ voter_attributes: readStored(row.voter_attrs) });
  }

  if (request.method === "PUT") {
    const user = await getAuthUser(request, env);
    if (!user) return error("Unauthorized", 401);
    const body = await readJsonBody(ctx, "voter_attributes is required");
    if (body instanceof Response) return body;
    const attrs = parseVoterAttributes(body.voter_attributes);
    if (typeof attrs === "string") return error(attrs, 400);

    // 検証のあとに枠を数える (400 で枠を使わせない)。
    const [inactive, rl] = await Promise.all([
      requireActiveUser(ctx, user),
      checkRateLimit(env.DB, user.uid, "voter_attrs"),
    ]);
    if (inactive) return inactive;
    if (!rl.allowed) return rateLimitResponse(rl.used, rl.limit, rl.reset_at);

    // 行はログイン時に作られている。無ければ (退会済みのトークン) 作り直さない。
    const updated = await env.DB.prepare(
      "UPDATE users SET voter_attrs = ?, updated_at = datetime('now') WHERE id = ?"
    )
      .bind(JSON.stringify(attrs), user.uid)
      .run();
    if (!updated.meta.changes) return error("user not found", 404);
    return json({ voter_attributes: attrs });
  }

  return null;
}
