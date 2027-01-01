// routes/polls.ts — みんなの投票 (Community Theme Polls) API
//
// index.ts の if チェーンから切り出した 2 つめのルート群。
// 一覧 / 結果 / 実績 / 詳細 / 作成 / 投票 / 投票取消 / 削除。
//
// ⚠️ 本文は index.ts から移動しただけで、SQL もレスポンス JSON のキーも
//    ステータスコードも Cache-Control も変えていない。

import type { AuthUser } from "../auth";
import { checkRateLimit, peekRateLimit, VOTE_LIMIT } from "../rate_limit";
import { upsertUser, checkIsAdmin, isAllowlistedAdmin } from "../users";
import {
  parsePositiveInt, parseScopeIds, validateOpaqueKey, validateScopeIdsAgainstTable,
} from "../validation";
import { AGES, CAREERS, GENDERS, readPollSegments } from "../poll_segments";
import { guarded, type RawParams, type Route } from "../routing";
import type { RouteContext } from "./context";
import { authUser, optionalUser, pathParam } from "./steps";
import { readJsonBody, requireActiveUser, requireOpaqueKey } from "./guards";
import { queuePoints } from "../points";
import { pollEndsAtMs } from "../poll_deadline";
import * as v from "valibot";
import { errors, type RouteDoc } from "../route_doc";

/** 古いアプリが読める種類。kinds=v2 が無い呼び出しにはこれだけ返す (docs/POLLS-V2.md §3.2)。 */
const LEGACY_KINDS_SQL = "p.target_type IN ('song','idol','unit') AND p.hide_interim = 0";
const LEGACY_TYPES = ["song", "idol", "unit"];
const TARGET_TYPES = ["song", "idol", "unit", "pair", "event", "show", "performance"];
const SUBJECT_TYPES = ["idol", "unit", "song", "event", "show"];

/**
 * お題のカテゴリ (migration 0058、2026-12-07 に作り直し = 0068)。アイドル系 (idol / unit / pair) と曲系 (それ以外) で別の組。
 * 並びと名前の正本は imas-core domain/poll_category.rs。ここは値の検証と、やめた値の読み替えだけ。
 */
export const IDOL_POLL_CATEGORIES = ["looks", "character", "talent", "oshi", "neta", "idol_other"];
export const SONG_POLL_CATEGORIES = ["favorite", "mood", "feel", "craft", "live", "cover", "song_other"];
/** やめた値 → いまの値 (コアの RETIRED と同じ表)。古いアプリはまだやめた値で作る・絞る。 */
export const RETIRED_POLL_CATEGORIES: Record<string, string> = { relation: "character", together: "character", season: "mood" };
/** やめた値ならいまの値に。それ以外はそのまま。 */
export function currentPollCategory(wire: string): string {
  return RETIRED_POLL_CATEGORIES[wire] ?? wire;
}
export function pollCategoriesFor(targetType: string): string[] {
  return ["idol", "unit", "pair"].includes(targetType) ? IDOL_POLL_CATEGORIES : SONG_POLL_CATEGORIES;
}
const ALL_POLL_CATEGORIES = [...IDOL_POLL_CATEGORIES, ...SONG_POLL_CATEGORIES];

/** 開催中か (締切前か)。epoch 秒を受ける。 */
function isOpen(status: string, endsAtEpoch: number): boolean {
  return status === "active" && endsAtEpoch * 1000 > Date.now();
}

/** 投票の attrs を検証して票の行に写す 4 列にする。不正なら文字列 (エラー文) を返す。 */
function parseVoteAttrs(raw: unknown):
  | { gender: string | null; age: string | null; career: string | null; brands: string | null }
  | string {
  const out = { gender: null as string | null, age: null as string | null, career: null as string | null, brands: null as string | null };
  if (raw === undefined || raw === null) return out;
  if (typeof raw !== "object" || Array.isArray(raw)) return "attrs must be an object";
  const a = raw as Record<string, unknown>;
  for (const [key, allowed] of [["gender", GENDERS], ["age", AGES], ["career", CAREERS]] as const) {
    const v = a[key];
    if (v === undefined || v === null) continue;
    if (typeof v !== "string" || !(allowed as readonly string[]).includes(v)) return `attrs.${key} is invalid`;
    out[key] = v;
  }
  const b = a.brands;
  if (b !== undefined && b !== null) {
    if (!Array.isArray(b) || b.length > 16 || b.some((x) => typeof x !== "string" || x.length < 1 || x.length > 32)) {
      return "attrs.brands is invalid";
    }
    const uniq = [...new Set(b as string[])];
    out.brands = uniq.length > 0 ? JSON.stringify(uniq) : null;
  }
  return out;
}

/** 候補 id の形を種類ごとに確かめる。不正なら文字列 (エラー文) を返す。 */
function checkEntityShape(targetType: string, id: string): string | null {
  if (targetType === "pair") {
    const parts = id.split("|");
    if (parts.length !== 2 || parts[0] === "" || parts[1] === "" || parts[0] === parts[1] || !(parts[0] < parts[1])) {
      return "entity_id must be 'a|b' with a < b for pair polls";
    }
  } else if (targetType === "performance") {
    const parts = id.split("|");
    if (parts.length !== 2 || parts[0] === "" || parts[1] === "") {
      return "entity_id must be 'show_id|song_id' for performance polls";
    }
  }
  return null;
}

// ---- 応答の形 (OpenAPI)。iOS: Models/CommunityModels.swift の Poll・PollDetail など ----

const TAGS = ["お題"];
const TargetType = v.picklist(TARGET_TYPES);
const kindsQuery = {
  kinds: { description: "v2 なら新しい種類 (pair など) と順位を伏せたお題も返す。無ければ song・idol・unit だけ", schema: v.literal("v2") },
};
/** お題の項目のうち、一覧・詳細・作成で共通のもの。日時は epoch 秒。 */
const pollFields = {
  id: v.string(),
  title: v.string(),
  description: v.nullable(v.string()),
  target_type: TargetType,
  created_by: v.string(),
  is_own_poll: v.boolean(),
  created_at: v.number(),
  ends_at: v.number(),
  status: v.string(),
  candidate_scope: v.picklist(["all", "brand", "manual"]),
  scope_brand_ids: v.nullable(v.array(v.string())),
  scope_entity_ids: v.nullable(v.array(v.string())),
  subject_type: v.nullable(v.string()),
  subject_id: v.nullable(v.string()),
  hide_interim: v.boolean(),
  /** 開催中の票数と順位を、投票した人にだけ見せるお題 (true なら hide_interim も true)。 */
  reveal_on_vote: v.boolean(),
  category: v.nullable(v.string()),
  total_votes: v.number(),
};
/** 一覧の行 (GET /polls と /polls/subjects)。順位を伏せた開催中のお題は 1 位と候補数が null。 */
const PollRow = v.object({
  ...pollFields,
  entry_count: v.nullable(v.number()),
  my_vote_count: v.number(),
  /** 自分が最初に入れた候補。順位を伏せたお題の行で、本人にだけその絵を見せる。未投票・未ログインは null。 */
  my_first_entity_id: v.nullable(v.string()),
  reported_by_me: v.boolean(),
  /** 直近 48 時間にはじめて投票した人数。sort=hot のときだけ入り、ほかは null。 */
  recent_voters: v.nullable(v.number()),
  top_entity_id: v.nullable(v.string()),
  top_vote_count: v.nullable(v.number()),
  /** 結果を公式の X に投稿した日時 (epoch 秒)。運営にだけ、投稿済みのお題にだけ入る。 */
  x_posted_at: v.optional(v.number()),
});
const VoteResult = v.object({ entity_id: v.string(), vote_count: v.number(), my_vote_count: v.number() });
const notFound = { description: "お題が無い (隠した・消したお題も、見せない人には無いのと同じ)", schema: errors.badRequest.schema };

const docs = {
  months: {
    summary: "終了したお題がある月と件数",
    description: "月は日本時間。新しい月から。",
    tags: TAGS,
    responses: {
      200: {
        description: "月ごとの件数",
        schema: v.array(v.object({ month: v.string(), label: v.string(), count: v.number() })),
      },
    },
  },
  counts: {
    summary: "開催中と終了のお題の件数",
    description: "Cache API に 30 秒置くので、最大 30 秒遅れる。",
    tags: TAGS,
    query: kindsQuery,
    responses: { 200: { description: "件数", schema: v.object({ active: v.number(), past: v.number() }) } },
  },
  quota: {
    summary: "今日あと何件お題を作れるか",
    description: "数えるだけで枠は使わない。",
    tags: TAGS,
    responses: {
      200: {
        description: "今日の枠",
        schema: v.object({ used: v.number(), limit: v.number(), remaining: v.number(), reset_at: v.string() }),
      },
      401: errors.unauthorized,
    },
  },
  list: {
    summary: "お題の一覧",
    description: "誰が見ても同じ部分は 30 秒キャッシュする (票数は最大 30 秒遅れる)。",
    tags: TAGS,
    query: {
      status: { description: "active (開催中、既定) か past (終了)", schema: v.string() },
      month: { description: "締切が日本時間でその月のものだけ (YYYY-MM)。付けると limit の既定は 100", schema: v.string() },
      sort: { description: "ends (締切、既定)・created (作った日時)・votes (票の合計)・hot (急上昇、開催中だけ)", schema: v.string() },
      order: { description: "asc か desc。省くと軸ごとの既定", schema: v.string() },
      category: { description: "そのカテゴリのお題だけ", schema: v.string() },
      limit: { description: "件数 (既定 20、上限 100)", schema: v.string() },
      offset: { description: "読み飛ばす件数", schema: v.string() },
      ...kindsQuery,
    },
    responses: { 200: { description: "お題の一覧", schema: v.array(PollRow) }, 400: errors.badRequest },
  },
  subjects: {
    summary: "主役 (アイドル・曲など) でお題を引く",
    description: "active は開催中を締切の近い順、all は開催中のあとに終了 (締切の新しい順)。30 件まで。",
    tags: TAGS,
    query: {
      keys: { description: "type:id のカンマ区切り (20 個まで)。type は idol・unit・song・event・show", schema: v.string(), required: true },
      status: { description: "active (既定) か all", schema: v.string() },
      ...kindsQuery,
    },
    responses: { 200: { description: "お題の一覧 (一覧の行と同じ形)", schema: v.array(PollRow) }, 400: errors.badRequest },
  },
  results: {
    summary: "終了したお題の 1 位の一覧",
    description: "締切の新しい順に 50 件。同点の 1 位は 1 つだけ返す。",
    tags: TAGS,
    query: kindsQuery,
    responses: {
      200: {
        description: "お題ごとの 1 位",
        schema: v.array(
          v.object({
            poll_id: v.string(),
            title: v.string(),
            target_type: TargetType,
            ends_at: v.number(),
            entity_id: v.string(),
            vote_count: v.number(),
          })
        ),
      },
    },
  },
  achievements: {
    summary: "曲・アイドルなどが終了したお題で取った順位 (3 位まで)",
    tags: TAGS,
    query: kindsQuery,
    responses: {
      200: {
        description: "順位の一覧 (順位の高い順、20 件まで)",
        schema: v.array(
          v.object({
            poll_id: v.string(),
            title: v.string(),
            target_type: TargetType,
            ends_at: v.number(),
            vote_count: v.number(),
            rnk: v.number(),
          })
        ),
      },
      400: errors.badRequest,
    },
  },
  detail: {
    summary: "お題の詳細と候補",
    description:
      "順位を伏せた開催中のお題は、票数を 0 にして候補を entity_id の順に返す (votes_hidden: true)。" +
      "reveal_on_vote のお題は、reveal=voted を付けた、もう投票した人の呼び出しにだけ票数と順位を返す。",
    tags: TAGS,
    query: {
      ...kindsQuery,
      reveal: { description: "voted なら、投票したら見えるお題 (reveal_on_vote) の票数を投票した人に返す", schema: v.literal("voted") },
    },
    responses: {
      200: {
        description: "お題の詳細",
        schema: v.object({
          votes_hidden: v.optional(v.literal(true)),
          poll: v.object({
            ...pollFields,
            entry_count: v.nullable(v.number()),
            reported_by_me: v.boolean(),
            my_rating: v.nullable(v.picklist(["good", "bad"])),
            /** 運営にだけ返す。 */
            good_count: v.optional(v.number()),
            /** 結果を公式の X に投稿した日時 (epoch 秒)。運営にだけ返り、まだなら null。 */
            x_posted_at: v.optional(v.nullable(v.number())),
          }),
          entries: v.array(v.object({ entity_id: v.string(), vote_count: v.number(), has_user_voted: v.boolean() })),
          my_vote_count: v.number(),
        }),
      },
      400: errors.badRequest,
      404: notFound,
    },
  },
  create: {
    summary: "お題を作る",
    description: "1 日の枠 (poll) を使う。締切は days 日後 (1〜30、既定 14) の、次の日本時間の朝 4 時。",
    tags: TAGS,
    body: v.object({
      title: v.pipe(v.string(), v.maxLength(80)),
      description: v.optional(v.nullable(v.pipe(v.string(), v.maxLength(280)))),
      target_type: TargetType,
      days: v.optional(v.number()),
      candidate_scope: v.optional(v.picklist(["all", "brand", "manual"])),
      scope_brand_ids: v.optional(v.array(v.string())),
      scope_entity_ids: v.optional(v.array(v.string())),
      subject_type: v.optional(v.nullable(v.picklist(SUBJECT_TYPES))),
      subject_id: v.optional(v.nullable(v.string())),
      hide_interim: v.optional(v.nullable(v.boolean())),
      reveal_on_vote: v.optional(v.nullable(v.boolean())),
      category: v.optional(v.nullable(v.string())),
    }),
    responses: {
      201: { description: "作った", schema: v.object({ ...pollFields, entry_count: v.number() }) },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: errors.banned,
      429: errors.rateLimited,
    },
  },
  vote: {
    summary: "お題に投票する",
    description: "1 お題 3 票まで。投票済みの候補なら票を増やさず 200。順位を伏せたお題は vote_count が 0。",
    tags: TAGS,
    body: v.object({
      entity_id: v.string(),
      attrs: v.optional(
        v.nullable(
          v.object({
            gender: v.optional(v.nullable(v.string())),
            age: v.optional(v.nullable(v.string())),
            career: v.optional(v.nullable(v.string())),
            brands: v.optional(v.nullable(v.array(v.string()))),
          })
        )
      ),
    }),
    responses: {
      200: { description: "投票済みだった", schema: VoteResult },
      201: { description: "投票した", schema: VoteResult },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: errors.banned,
      404: notFound,
      409: { description: "締切後・開催していない・3 票を使い切った", schema: errors.badRequest.schema },
      422: { description: "候補を指定したお題で、候補に無い", schema: errors.badRequest.schema },
    },
  },
  unvote: {
    summary: "お題の投票を取り消す",
    description: "締切後は取り消せない。投票していなければ何もせず 200。",
    tags: TAGS,
    responses: {
      200: { description: "取り消した", schema: VoteResult },
      400: errors.badRequest,
      401: errors.unauthorized,
      404: notFound,
      409: { description: "締切後", schema: errors.badRequest.schema },
    },
  },
  segments: {
    summary: "投票した人の属性ごとの結果 (締切後だけ)",
    description: "10 人に満たない区分は人数と候補を伏せる (hidden: true)。",
    tags: TAGS,
    responses: {
      200: {
        description: "属性ごとの結果",
        schema: v.object({
          total_voters: v.number(),
          answered_voters: v.number(),
          axes: v.array(
            v.object({
              axis: v.string(),
              segments: v.array(
                v.object({
                  segment: v.string(),
                  voters: v.nullable(v.number()),
                  hidden: v.boolean(),
                  entries: v.array(v.object({ entity_id: v.string(), vote_count: v.number() })),
                })
              ),
            })
          ),
        }),
      },
      400: errors.badRequest,
      404: notFound,
      409: { description: "まだ開催中", schema: errors.badRequest.schema },
    },
  },
  remove: {
    summary: "お題を消す (立てた本人か運営)",
    tags: TAGS,
    responses: {
      200: { description: "消した", schema: v.object({ id: v.string(), status: v.literal("removed") }) },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: { description: "立てた本人でも運営でもない", schema: errors.badRequest.schema },
      404: notFound,
    },
  },
} satisfies Record<string, RouteDoc>;

/**
 * /polls/*。
 */
export const pollsRoutes: readonly Route[] = [
  { method: "GET", path: "/polls/months", handler: (ctx) => getPollMonths(ctx), doc: docs.months },
  { method: "GET", path: "/polls/counts", handler: (ctx) => getPollCounts(ctx), doc: docs.counts },
  { method: "GET", path: "/polls/quota", handler: guarded(authUser)(getPollQuota), doc: docs.quota },
  { method: "GET", path: "/polls", handler: guarded(optionalUser)(getPolls), doc: docs.list },
  { method: "GET", path: "/polls/subjects", handler: guarded(optionalUser)(getPollSubjects), doc: docs.subjects },
  { method: "GET", path: "/polls/results", handler: (ctx, p) => getPollResults(ctx, p), doc: docs.results },
  { method: "GET", path: "/polls/achievements/:id", handler: guarded(pathParam("id", "entity_id"))(getPollAchievements), doc: docs.achievements },
  { method: "GET", path: "/polls/:id", handler: guarded(pathParam("id", "poll_id"), optionalUser)(getPoll), doc: docs.detail },
  { method: "POST", path: "/polls", handler: guarded(authUser)(postPoll), doc: docs.create },
  { method: "POST", path: "/polls/:id/votes", handler: guarded(pathParam("id", "poll_id"), authUser)(postPollVote), doc: docs.vote },
  { method: "DELETE", path: "/polls/:id/votes/:entityId", handler: guarded(pathParam("id", "poll_id"), pathParam("entityId", "entity_id"), authUser)(deletePollVote), doc: docs.unvote },
  { method: "GET", path: "/polls/:id/segments", handler: guarded(pathParam("id", "poll_id"))(getPollSegments), doc: docs.segments },
  { method: "DELETE", path: "/polls/:id", handler: guarded(pathParam("id", "poll_id"), authUser)(deletePoll), doc: docs.remove },
];

// ----------------------------------------------------------------
// GET /polls/months — 終了したお題がある月 (日本時間) と件数。新しい月から
//   ※ /polls/:id より前に置く。アプリは終了タブをこの月ごとにさかのぼって読む。
// ----------------------------------------------------------------
async function getPollMonths(ctx: RouteContext): Promise<Response | null> {
  const { env, json } = ctx;
  const { results } = await env.DB.prepare(`
    SELECT strftime('%Y-%m', ends_at, '+9 hours') AS month, COUNT(*) AS count
      FROM polls
     WHERE status = 'active' AND ends_at <= datetime('now')
     GROUP BY month
     ORDER BY month DESC
  `).all();
  return json(
    (results as any[]).map((r) => ({
      month: r.month,
      // 月の見出し (年月の大きい数字) の文言はここだけで作る。iOS / Android はそのまま出す。
      label: r.month.replace("-", "."),
      count: r.count,
    }))
  );
}

// ----------------------------------------------------------------
// GET /polls/counts — 開催中 / 終了のお題の件数 ({ active, past })
//   ※ /polls/:id より前に置く。一覧は 20 件ずつしか読まないので、並び替えの行に出す総数はここで取る。
//   お題の行だけを数える (候補は読まない)。誰が見ても同じなので一覧と同じく Cache API に 30 秒置く
//   (一覧を開くたびに呼ばれるため。件数は最大 30 秒遅れる)。
// ----------------------------------------------------------------
async function getPollCounts(ctx: RouteContext): Promise<Response | null> {
  const { env, url, json } = ctx;
  // 旧アプリ (kinds=v2 なし) には一覧と同じく旧 3 種だけを数える。
  const countsV2 = url.searchParams.get("kinds") === "v2";
  const countsKey = new Request(`${url.origin}/__cache/polls-counts?kinds=${countsV2 ? "v2" : "legacy"}`);
  const cachedCounts = await caches.default.match(countsKey);
  if (cachedCounts) return json(await cachedCounts.json());
  const r = await env.DB.prepare(`
    SELECT SUM(CASE WHEN ends_at > datetime('now') THEN 1 ELSE 0 END) AS active,
           SUM(CASE WHEN ends_at <= datetime('now') THEN 1 ELSE 0 END) AS past
      FROM polls p
     WHERE status = 'active' ${countsV2 ? "" : `AND ${LEGACY_KINDS_SQL}`}
  `).first<any>();
  const counts = { active: r?.active ?? 0, past: r?.past ?? 0 };
  const put = caches.default.put(countsKey, json(counts, 200, { "Cache-Control": "public, max-age=30" }));
  if (ctx.waitUntil) ctx.waitUntil(put);
  else await put;
  return json(counts);
}

// ----------------------------------------------------------------
// GET /polls/quota — 今日あと何件お題を作れるか (auth必須)。作成画面の頭に出す
//   ※ /polls/:id より前に置く。数えるだけで枠は使わない。人ごとの値なので no-store
// ----------------------------------------------------------------
async function getPollQuota(ctx: RouteContext, { user }: { user: AuthUser }): Promise<Response | null> {
  const { env, json } = ctx;
  const quota = await peekRateLimit(env.DB, user.uid, "poll");
  return json(quota, 200, { "Cache-Control": "private, no-store" });
}

// ----------------------------------------------------------------
// GET /polls?status=active|past&month=YYYY-MM&sort=ends|created|votes|hot&order=asc|desc&limit&offset
//   — 投票一覧 (auth任意)
// ----------------------------------------------------------------
// active = status='active' AND ends_at > now
// past   = status='active' AND ends_at <= now
// month  = 締切が日本時間でその月のものだけ (past の月送り用)。指定時は limit の既定を 100 にする
// sort   = 並びの軸。ends=締切 (既定) / created=作った日時 / votes=票の合計 / hot=急上昇 (開催中だけ)。知らない値は ends
// order  = asc / desc。省略時は今までと同じ (active は締切の近い順 = asc、past は新しい順 = desc)。
//          軸を指定して order を省くと、その軸の既定 (created / votes は desc = 新しい順・多い順)
async function getPolls(ctx: RouteContext, { user: authUser }: { user: AuthUser | null }): Promise<Response | null> {
  const { env, url, json, error } = ctx;
  const uid = authUser?.uid ?? "";
  const statusParam = url.searchParams.get("status") ?? "active";
  const monthParam = url.searchParams.get("month");
  const monthMatch = monthParam?.match(/^(\d{4})-(0[1-9]|1[0-2])$/);
  if (monthParam != null && !monthMatch) return error("month must be YYYY-MM", 400);
  const limit = parsePositiveInt(url.searchParams.get("limit"), monthMatch ? 100 : 20, 100);
  const offset = parsePositiveInt(url.searchParams.get("offset"), 0, Number.MAX_SAFE_INTEGER);

  const isActive = statusParam !== "past";
  const v2 = url.searchParams.get("kinds") === "v2";
  const sort = parsePollListSort(url.searchParams.get("sort"), url.searchParams.get("order"), isActive);
  // category = そのカテゴリのお題だけ。知らない値は 400 (SQL には決まった値だけを埋める)。
  const rawCategoryParam = url.searchParams.get("category");
  const categoryParam = rawCategoryParam == null ? null : currentPollCategory(rawCategoryParam);
  if (categoryParam != null && !ALL_POLL_CATEGORIES.includes(categoryParam)) {
    return error("unknown category", 400);
  }

  // 誰が見ても同じ部分 (お題・票数・1 位) は Worker の Cache API に 30 秒置いて使い回し、
  // 人ごとの部分 (自分の票数・自分のお題か) だけを毎回足す。応答の形は変えない。
  // 票数は最大 30 秒遅れる。キーは認証を含まないので、人ごとの値を shared に入れないこと。
  // kinds (旧アプリ向けの絞り込みか) もキーに入れる。
  const sharedKey = new Request(
    `${url.origin}/__cache/polls-list?status=${isActive ? "active" : "past"}` +
      `&month=${monthMatch ? monthParam : ""}&sort=${sort.key}&order=${sort.ascending ? "asc" : "desc"}` +
      `&limit=${limit}&offset=${offset}&kinds=${v2 ? "v2" : "legacy"}&category=${categoryParam ?? ""}`
  );
  const shared = await cachedShared(ctx, sharedKey, () =>
    fetchPollListShared(env.DB, isActive, monthMatch ? monthParam! : null, sort, limit, offset, v2, categoryParam)
  );
  return json(await personalizePollRows(env, shared, uid));
}

// ----------------------------------------------------------------
// GET /polls/subjects?keys=idol:ID,unit:ID&status=active|all&kinds=v2 — 主役で引く (auth任意)
//   ※ /polls/:id より前に置く。形は一覧の行と同じ (自分の票数入り)
// ----------------------------------------------------------------
async function getPollSubjects(ctx: RouteContext, { user: authUser }: { user: AuthUser | null }): Promise<Response | null> {
  const { env, url, json, error } = ctx;
  const uid = authUser?.uid ?? "";
  const statusParam = url.searchParams.get("status") ?? "active";
  if (statusParam !== "active" && statusParam !== "all") return error("status must be 'active' or 'all'", 400);
  const rawKeys = (url.searchParams.get("keys") ?? "").split(",").filter((k) => k !== "");
  if (rawKeys.length === 0) return error("keys is required", 400);
  if (rawKeys.length > 20) return error("keys must be 20 or fewer", 400);
  const pairs: Array<[string, string]> = [];
  for (const k of rawKeys) {
    const i = k.indexOf(":");
    const type = i < 0 ? "" : k.slice(0, i);
    const id = i < 0 ? "" : k.slice(i + 1);
    if (!SUBJECT_TYPES.includes(type) || validateOpaqueKey(id, "id") !== null) {
      return error("keys must be 'type:id' with type idol, unit, song, event or show", 400);
    }
    pairs.push([type, id]);
  }
  // キーを並べ替えて正規化 (同じ集合なら同じキャッシュ)。
  const normalized = [...new Set(pairs.map(([t, i]) => `${t}:${i}`))].sort();
  const v2 = url.searchParams.get("kinds") === "v2";
  const sharedKey = new Request(
    `${url.origin}/__cache/polls-subjects?keys=${encodeURIComponent(normalized.join(","))}` +
      `&status=${statusParam}&kinds=${v2 ? "v2" : "legacy"}`
  );
  const shared = await cachedShared(ctx, sharedKey, () =>
    fetchPollSubjectsShared(env.DB, normalized.map((k) => [k.slice(0, k.indexOf(":")), k.slice(k.indexOf(":") + 1)]), statusParam === "all", v2)
  );
  return json(await personalizePollRows(env, shared, uid));
}

// ----------------------------------------------------------------
// GET /polls/results — 終了したお題の結果(優勝者) 一覧 (公開・殿堂用)
//   ※ /polls/:id より前に置く (results が :id に食われないように)
// ----------------------------------------------------------------
async function getPollResults(ctx: RouteContext, p: RawParams): Promise<Response | null> {
  const { env, url, json } = ctx;
  // kinds=v2 が無ければ旧 3 種だけ (URL が違えば共有キャッシュも別になる)。
  const legacyOnly = url.searchParams.get("kinds") !== "v2" ? `AND ${LEGACY_KINDS_SQL}` : "";
  const { results } = await env.DB.prepare(
    `SELECT poll_id, title, target_type, ends_at, entity_id, vote_count
       FROM (
         SELECT p.id AS poll_id, p.title, p.target_type,
                CAST(strftime('%s', p.ends_at) AS INTEGER) AS ends_at,
                pe.entity_id, pe.vote_count,
                RANK() OVER (PARTITION BY p.id ORDER BY pe.vote_count DESC) AS rnk
           FROM polls p
           JOIN poll_entries pe ON pe.poll_id = p.id
          WHERE p.status = 'active'
            AND p.ends_at < datetime('now')
            AND pe.vote_count > 0
            ${legacyOnly}
       )
      WHERE rnk = 1
      ORDER BY ends_at DESC
      LIMIT 50`
  ).all();
  // 同点1位は複数行返るので poll_id 単位で先頭のみ採用。
  const seen = new Set<string>();
  const winners = (results as any[]).filter((r) => {
    if (seen.has(r.poll_id)) return false;
    seen.add(r.poll_id);
    return true;
  });
  return json(winners, 200, { "Cache-Control": "public, max-age=300" });
}

// ----------------------------------------------------------------
// GET /polls/achievements/:entityId — その曲/アイドルが終了お題で取った順位 (上位3位まで)
// ----------------------------------------------------------------
async function getPollAchievements(ctx: RouteContext, { id: entityId }: { id: string }, p: RawParams): Promise<Response | null> {
  const { env, url, json } = ctx;
  // 先に entity_id でエントリを絞り、その曲/アイドルが出たお題の中だけで順位を出す。
  // 旧実装は「終了お題の全エントリを RANK してから entity_id で絞る」形で、
  // 1 回あたり 3,954 行 (poll_entries ほぼ全件) を読んでいた。
  // RANK() は「自分より票が多いエントリ数 + 1」と等価なので、
  // 対象お題ごとの数え上げに置き換えても同点の扱いを含めて結果は変わらない。
  const legacyOnly = url.searchParams.get("kinds") !== "v2" ? `AND ${LEGACY_KINDS_SQL}` : "";
  const { results } = await env.DB.prepare(
    `SELECT poll_id, title, target_type, ends_at, vote_count, rnk
       FROM (
         SELECT p.id AS poll_id, p.title, p.target_type,
                CAST(strftime('%s', p.ends_at) AS INTEGER) AS ends_at,
                pe.vote_count,
                (SELECT COUNT(*) + 1
                   FROM poll_entries x
                  WHERE x.poll_id = pe.poll_id
                    AND x.vote_count > pe.vote_count) AS rnk
           FROM poll_entries pe
           JOIN polls p ON p.id = pe.poll_id
          WHERE pe.entity_id = ?
            AND pe.vote_count > 0
            AND p.status = 'active'
            AND p.ends_at < datetime('now')
            ${legacyOnly}
       )
      WHERE rnk <= 3
      ORDER BY rnk ASC, ends_at DESC
      LIMIT 20`
  ).bind(entityId).all();
  return json(results, 200, { "Cache-Control": "public, max-age=300" });
}

// ----------------------------------------------------------------
// GET /polls/:id — 投票詳細 (auth任意)
// ----------------------------------------------------------------
async function getPoll(ctx: RouteContext, { id: pollId, user: authUser }: { id: string; user: AuthUser | null }, p: RawParams): Promise<Response | null> {
  const { env, url, json, error } = ctx;
  const uid = authUser?.uid ?? "";

  const poll = await env.DB.prepare(`
    SELECT
      p.id,
      p.title,
      p.description,
      p.target_type,
      p.created_by,
      CAST(strftime('%s', p.created_at) AS INTEGER) AS created_at,
      CAST(strftime('%s', p.ends_at) AS INTEGER) AS ends_at,
      p.status,
      p.candidate_scope,
      p.scope_brand_ids,
      p.scope_entity_ids,
      p.subject_type,
      p.subject_id,
      p.hide_interim,
      p.reveal_on_vote,
      p.category,
      COALESCE(SUM(pe.vote_count), 0) AS total_votes,
      COUNT(pe.entity_id) AS entry_count
    FROM polls p
    LEFT JOIN poll_entries pe ON pe.poll_id = p.id
    WHERE p.id = ?
    GROUP BY p.id
  `)
    .bind(pollId)
    .first<any>();

  if (!poll) return error("Poll not found", 404);
  // 通報で隠したお題は、立てた本人と運営にだけ見せる (ほかの人には無いのと同じ)。
  if (poll.status === "hidden" && (uid === "" || (poll.created_by !== uid && !(await checkIsAdmin(env, uid))))) {
    return error("Poll not found", 404);
  }
  // 消したお題は運営にだけ見せる。共有リンク (X など) から開いても、ほかの人には無いのと同じ。
  if (poll.status === "removed" && (uid === "" || !(await checkIsAdmin(env, uid)))) {
    return error("Poll not found", 404);
  }

  // kinds=v2 が無い (旧アプリ) には、新しい 4 種と開催中で伏せたお題は見せない。
  const interimHidden = poll.hide_interim === 1 && isOpen(poll.status, poll.ends_at);
  if (url.searchParams.get("kinds") !== "v2" && (!LEGACY_TYPES.includes(poll.target_type) || interimHidden)) {
    return error("Poll not found", 404);
  }

  const scopeBrandIds = parseScopeIds(poll.scope_brand_ids);
  const scopeEntityIds = parseScopeIds(poll.scope_entity_ids);

  const { results: entries } = await env.DB.prepare(`
    SELECT
      pe.entity_id,
      pe.vote_count,
      CASE WHEN pv.user_id IS NOT NULL THEN 1 ELSE 0 END AS has_user_voted
    FROM poll_entries pe
    LEFT JOIN poll_votes pv
      ON pv.poll_id = pe.poll_id
      AND pv.entity_id = pe.entity_id
      AND pv.user_id = ?
    WHERE pe.poll_id = ?
    ORDER BY pe.vote_count DESC, pe.first_voted_at ASC
  `)
    .bind(uid, pollId)
    .all<any>();

  // 投票したら見えるお題は、いま 1 票以上入れている人にだけ票数と順位を返す (全部取り消せばまた伏せる)。
  // reveal=voted の無い呼び出し (この形を知らない古いアプリ) には、投票したあとも伏せたまま返す。
  // 自分の票が entries に無い投票者はいない (票を入れると候補の行ができる) ので、もう 1 度は読まない。
  const revealed =
    interimHidden &&
    poll.reveal_on_vote === 1 &&
    uid !== "" &&
    url.searchParams.get("reveal") === "voted" &&
    entries.some((e: any) => e.has_user_voted === 1);
  const votesHidden = interimHidden && !revealed;

  // manual スコープでは未投票の指定候補も 0 票で返す（候補が見えないと投票できない）
  let resultEntries = entries as any[];
  if ((poll.candidate_scope ?? "all") === "manual" && scopeEntityIds && scopeEntityIds.length > 0) {
    const seen = new Set(resultEntries.map((e: any) => e.entity_id));
    const placeholders = scopeEntityIds
      .filter((id) => !seen.has(id))
      .map((entity_id) => ({ entity_id, vote_count: 0, has_user_voted: 0 }));
    resultEntries = [...resultEntries, ...placeholders];
  }

  // 自分の票数・bad (通報)・good。運営には good の件数も (数は表に出さない。運営の確認用)。
  // bad の件数は運営にも返さない (fuga「Bad数は見れない方がよさそう」2026-12-11)。件数は Discord の通知で分かる。
  const myVoteRow = await env.DB.prepare(
    `SELECT (SELECT COUNT(*) FROM poll_votes WHERE poll_id = ?1 AND user_id = ?2) AS c,
            EXISTS (SELECT 1 FROM poll_reports WHERE poll_id = ?1 AND reporter_id = ?2) AS reported,
            EXISTS (SELECT 1 FROM poll_goods WHERE poll_id = ?1 AND user_id = ?2) AS good,
            (SELECT is_admin FROM users WHERE id = ?2) AS is_admin`
  )
    .bind(pollId, uid)
    .first<{ c: number; reported: number; good: number; is_admin: number | null }>();
  const myRating = myVoteRow?.reported === 1 ? "bad" : myVoteRow?.good === 1 ? "good" : null;
  const tally =
    uid !== "" && (isAllowlistedAdmin(env, uid) || myVoteRow?.is_admin === 1)
      ? await env.DB.prepare(
          `SELECT (SELECT COUNT(*) FROM poll_goods WHERE poll_id = ?1) AS good_count,
                  (SELECT CAST(strftime('%s', x_posted_at) AS INTEGER) FROM polls WHERE id = ?1) AS x_posted_at`
        )
          .bind(pollId)
          .first<{ good_count: number; x_posted_at: number | null }>()
      : null;

  // 順位を伏せたお題は、締切まで票数と順位を出さない (全部 0 票・entity_id の昇順)。
  // 候補 (票の入った候補) は出す。伏せるのは票数と順位だけで、候補まで消すと
  // ほかの人の候補に入れられず「候補すら出ない」お題になる。manual は指定候補だけ。
  if (votesHidden) {
    const manual = (poll.candidate_scope ?? "all") === "manual" && scopeEntityIds && scopeEntityIds.length > 0;
    const allowed = manual ? new Set(scopeEntityIds) : null;
    resultEntries = resultEntries
      .filter((e: any) => (allowed ? allowed.has(e.entity_id) : true))
      .map((e: any) => ({ ...e, vote_count: 0 }))
      .sort((x: any, y: any) => (x.entity_id < y.entity_id ? -1 : x.entity_id > y.entity_id ? 1 : 0));
  }

  return json({
    ...(votesHidden ? { votes_hidden: true } : {}),
    poll: {
      id: poll.id,
      title: poll.title,
      description: poll.description,
      target_type: poll.target_type,
      created_by: poll.created_by,
      is_own_poll: uid !== "" && poll.created_by === uid,
      // 自分が通報したお題か (通報の印を「通報済み」にする)。
      reported_by_me: myVoteRow?.reported === 1,
      // 自分の good / bad (bad は通報と同じ)。付けていなければ null。
      my_rating: myRating,
      // 運営にだけ。good の件数 (bad の件数は返さない) と、結果を X に投稿した日時 (まだなら null)。
      ...(tally ? { good_count: tally.good_count, x_posted_at: tally.x_posted_at } : {}),
      created_at: poll.created_at,
      ends_at: poll.ends_at,
      status: poll.status,
      candidate_scope: poll.candidate_scope ?? "all",
      scope_brand_ids: scopeBrandIds,
      scope_entity_ids: scopeEntityIds,
      subject_type: poll.subject_type ?? null,
      subject_id: poll.subject_id ?? null,
      hide_interim: poll.hide_interim === 1,
      reveal_on_vote: poll.reveal_on_vote === 1,
      category: poll.category ?? null,
      total_votes: poll.total_votes,
      entry_count: votesHidden ? null : poll.entry_count,
    },
    entries: resultEntries.map((e: any) => ({
      entity_id: e.entity_id,
      vote_count: e.vote_count,
      has_user_voted: e.has_user_voted === 1,
    })),
    my_vote_count: myVoteRow?.c ?? 0,
  }, 200, revealed ? { "Cache-Control": "private, no-store" } : undefined);
}

// ----------------------------------------------------------------
// POST /polls — お題作成 (auth必須・rate limit "poll")
// ----------------------------------------------------------------
async function postPoll(ctx: RouteContext, { user }: { user: AuthUser }): Promise<Response | null> {
  const { env, json, error, rateLimitResponse } = ctx;
  const [inactive, rl] = await Promise.all([
    requireActiveUser(ctx, user),
    checkRateLimit(env.DB, user.uid, "poll"),
  ]);
  if (inactive) return inactive;
  if (!rl.allowed) return rateLimitResponse(rl.used, rl.limit, rl.reset_at);

  await upsertUser(env, user.uid);

  const body = await readJsonBody(ctx);
  if (body instanceof Response) return body;
  const { title, description, target_type, days } = body;
  const candidateScope = body.candidate_scope ?? "all";
  const scopeBrandIdsInput = body.scope_brand_ids;
  const scopeEntityIdsInput = body.scope_entity_ids;

  if (!title || typeof title !== "string" || title.trim().length === 0) {
    return error("title is required");
  }
  if (title.trim().length > 80) {
    return error("title must be 80 characters or less");
  }
  if (description !== undefined && description !== null) {
    if (typeof description !== "string" || description.length > 280) {
      return error("description must be 280 characters or less");
    }
  }
  if (!target_type || typeof target_type !== "string" || !TARGET_TYPES.includes(target_type)) {
    return error("target_type must be 'song', 'idol', 'unit', 'pair', 'event', 'show', or 'performance'");
  }
  const { subject_type, subject_id, hide_interim, reveal_on_vote } = body as {
    subject_type?: unknown; subject_id?: unknown; hide_interim?: unknown; reveal_on_vote?: unknown;
  };
  const hasSubjectType = subject_type !== undefined && subject_type !== null;
  const hasSubjectId = subject_id !== undefined && subject_id !== null;
  if (hasSubjectType !== hasSubjectId) {
    return error("subject_type and subject_id must be given together");
  }
  if (hasSubjectType) {
    if (typeof subject_type !== "string" || !SUBJECT_TYPES.includes(subject_type)) {
      return error("subject_type must be 'idol', 'unit', 'song', 'event', or 'show'");
    }
    const subjectIdError = validateOpaqueKey(subject_id, "subject_id");
    if (subjectIdError) return error(subjectIdError);
  }
  if (hide_interim !== undefined && hide_interim !== null && typeof hide_interim !== "boolean") {
    return error("hide_interim must be a boolean");
  }
  if (reveal_on_vote !== undefined && reveal_on_vote !== null && typeof reveal_on_vote !== "boolean") {
    return error("reveal_on_vote must be a boolean");
  }
  // カテゴリ。新しいアプリは必ず送る (作る画面で必須)。送らない旧アプリのお題は NULL (未分類) で受ける。
  const { category: rawCategory } = body as { category?: unknown };
  const category = typeof rawCategory === "string" ? currentPollCategory(rawCategory) : rawCategory;
  const hasCategory = category !== undefined && category !== null;
  if (hasCategory && (typeof category !== "string" || !pollCategoriesFor(target_type).includes(category))) {
    return error(`category must be one of: ${pollCategoriesFor(target_type).join(", ")}`);
  }
  if (candidateScope !== "all" && candidateScope !== "brand" && candidateScope !== "manual") {
    return error("candidate_scope must be 'all', 'brand', or 'manual'");
  }

  let scopeBrandIdsStored: string | null = null;
  let scopeEntityIdsStored: string | null = null;

  if (candidateScope === "brand") {
    const result = await validateScopeIdsAgainstTable(env.DB, scopeBrandIdsInput, {
      minLen: 1, maxLen: 16, maxEntryLen: 32,
      allowDuplicates: true, table: "brands", fieldName: "scope_brand_ids",
    });
    if ("error" in result) return error(result.error);
    scopeBrandIdsStored = result.json;
  } else if (candidateScope === "manual") {
    // 実在チェックは行わない (バンドル master.sqlite と server D1 の同期ラグで
    // クライアントに存在する曲が server 側に未投入のケースがある)
    const result = await validateScopeIdsAgainstTable(env.DB, scopeEntityIdsInput, {
      minLen: 2, maxLen: 500, maxEntryLen: 200,
      allowDuplicates: false, table: null,
      fieldName: "scope_entity_ids",
    });
    if ("error" in result) return error(result.error);
    scopeEntityIdsStored = result.json;
    // pair / performance の指定候補にも、投票と同じ形の検証をかける。
    for (const id of parseScopeIds(result.json) ?? []) {
      const shapeError = checkEntityShape(target_type, id);
      if (shapeError) return error(`scope_entity_ids: ${shapeError}`);
    }
  }

  const daysNum = typeof days === "number" ? Math.min(Math.max(1, Math.floor(days)), 30) : 14;
  const pollId = crypto.randomUUID();
  const endsAt = new Date(pollEndsAtMs(Date.now(), daysNum));
  const endsAtStr = endsAt.toISOString().replace("T", " ").replace(/\.\d{3}Z$/, "");

  await env.DB.prepare(
    `INSERT INTO polls (id, title, description, target_type, created_by, ends_at,
                        candidate_scope, scope_brand_ids, scope_entity_ids,
                        subject_type, subject_id, hide_interim, reveal_on_vote, category)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`
  )
    .bind(
      pollId,
      title.trim(),
      description ?? null,
      target_type,
      user.uid,
      endsAtStr,
      candidateScope,
      scopeBrandIdsStored,
      scopeEntityIdsStored,
      hasSubjectType ? subject_type : null,
      hasSubjectType ? subject_id : null,
      // 投票したら見えるお題も、列を知らない読み手には伏せるお題 (migration 0075)。
      hide_interim === true || reveal_on_vote === true ? 1 : 0,
      reveal_on_vote === true ? 1 : 0,
      hasCategory ? category : null
    )
    .run();
  await queuePoints(ctx, user.uid, "poll_create", pollId);

  const created = await env.DB.prepare(
    `SELECT id, title, description, target_type, created_by,
            CAST(strftime('%s', created_at) AS INTEGER) AS created_at,
            CAST(strftime('%s', ends_at) AS INTEGER) AS ends_at,
            status, candidate_scope, scope_brand_ids, scope_entity_ids,
            subject_type, subject_id, hide_interim, reveal_on_vote, category
     FROM polls WHERE id = ?`
  )
    .bind(pollId)
    .first<any>();

  return json(
    {
      id: created.id,
      title: created.title,
      description: created.description,
      target_type: created.target_type,
      created_by: created.created_by,
      is_own_poll: true,
      created_at: created.created_at,
      ends_at: created.ends_at,
      status: created.status,
      candidate_scope: created.candidate_scope ?? "all",
      scope_brand_ids: parseScopeIds(created.scope_brand_ids),
      scope_entity_ids: parseScopeIds(created.scope_entity_ids),
      subject_type: created.subject_type ?? null,
      subject_id: created.subject_id ?? null,
      hide_interim: created.hide_interim === 1,
      reveal_on_vote: created.reveal_on_vote === 1,
      category: created.category ?? null,
      total_votes: 0,
      entry_count: 0,
    },
    201
  );
}

// ----------------------------------------------------------------
// POST /polls/:id/votes — 投票 (auth必須。1 お題 3 票の上限だけで、1 日の枠は持たない)
// ----------------------------------------------------------------
async function postPollVote(ctx: RouteContext, { id: pollId, user }: { id: string; user: AuthUser }): Promise<Response | null> {
  const { env, json, error } = ctx;
  // 1 日の枠 (旧 poll_vote、60 票) は 2026-11-25 に外した。開催中のお題が 79 件に増え、
  // 全部に入れたい人が枠切れで投票できなくなっていた。1 お題 3 票の上限 (VOTE_LIMIT) が
  // 1 人が動かせる票数をお題ごとに抑えているので、日次の枠は要らない。
  const body = await readJsonBody(ctx);
  if (body instanceof Response) return body;
  const entity_id = requireOpaqueKey(ctx, body.entity_id, "entity_id");
  if (entity_id instanceof Response) return entity_id;
  const attrs = parseVoteAttrs(body.attrs);
  if (typeof attrs === "string") return error(attrs, 400);

  const inactive = await requireActiveUser(ctx, user);
  if (inactive) return inactive;

  // 担当ブランドは brands にあるものだけ (読み 1 回)。
  if (attrs.brands) {
    const ids = JSON.parse(attrs.brands) as string[];
    const { results: known } = await env.DB.prepare(
      `SELECT id FROM brands WHERE id IN (${ids.map(() => "?").join(",")})`
    ).bind(...ids).all<{ id: string }>();
    if ((known ?? []).length !== ids.length) return error("attrs.brands contains unknown id", 400);
  }

  // poll 存在確認 + active チェック
  const poll = await env.DB.prepare(
    "SELECT id, status, ends_at, target_type, hide_interim, candidate_scope, scope_brand_ids, scope_entity_ids FROM polls WHERE id = ?"
  )
    .bind(pollId)
    .first<{
      id: string;
      status: string;
      ends_at: string;
      target_type: string;
      hide_interim: number;
      candidate_scope: string | null;
      scope_brand_ids: string | null;
      scope_entity_ids: string | null;
    }>();

  if (!poll) return error("Poll not found", 404);
  if (poll.status !== "active") {
    return error("Poll is not active", 409);
  }
  // ends_at は SQLite の datetime 文字列 "YYYY-MM-DD HH:MM:SS" または ISO
  const endsAtMs = new Date(poll.ends_at.replace(" ", "T") + (poll.ends_at.includes("T") ? "" : "Z")).getTime();
  if (Date.now() > endsAtMs) {
    return error("Poll has ended", 409);
  }

  // 種類ごとの候補 id の形 (pair は a|b で a < b、performance は show_id|song_id)
  const shapeError = checkEntityShape(poll.target_type, entity_id);
  if (shapeError) return error(shapeError, 400);

  // candidate_scope による entity_id 妥当性チェック
  // - manual: scope_entity_ids 配列との照合 (サーバ自己完結)
  // - brand : クライアントの picker UI 側で brand 内に絞り込むので、サーバでは検証しない。
  //           server には songs/idols マスタが無い (バンドル master.sqlite 側にしかない)
  //           ので brand_id を引けない。万一クライアント改造で scope 外の entity_id が
  //           来ても、悪用シナリオは「他ブランド限定の投票枠を埋める」程度で、
  //           レート制限 (60票/日) と合わせて実害は低い。
  const scope = poll.candidate_scope ?? "all";
  if (scope === "manual") {
    const allowed = new Set(parseScopeIds(poll.scope_entity_ids) ?? []);
    if (!allowed.has(entity_id)) {
      return error("entity_id is not in poll candidates", 422);
    }
  }

  // 順位を伏せたお題 (ここまで来れば開催中) は、応答の票数も 0 にする。投票したら見えるお題も同じで、
  // アプリと Web は票を入れたあとに詳細を読み直す (古いアプリに票数を渡さないため)。
  const shown = (n: number) => (poll.hide_interim === 1 ? 0 : n);

  // 3 票上限チェック (早道)。ここで断れば書かずに済む。同じ人の同時の投票はここをすり抜けるので、
  // 下の batch の INSERT でもう一度数える (docs: specs/quint/poll_votes.qnt)。
  const myVoteRow = await env.DB.prepare(
    "SELECT COUNT(*) AS c FROM poll_votes WHERE poll_id = ? AND user_id = ?"
  )
    .bind(pollId, user.uid)
    .first<{ c: number }>();
  const myVoteCount = myVoteRow?.c ?? 0;
  if (myVoteCount >= VOTE_LIMIT) {
    return error("vote limit", 409);
  }

  // 二重投票チェック（PK 制約でも弾かれるが先に返す）
  const existing = await env.DB.prepare(
    "SELECT 1 FROM poll_votes WHERE poll_id = ? AND entity_id = ? AND user_id = ?"
  )
    .bind(pollId, entity_id, user.uid)
    .first();
  if (existing) {
    const entry = await env.DB.prepare(
      "SELECT vote_count FROM poll_entries WHERE poll_id = ? AND entity_id = ?"
    )
      .bind(pollId, entity_id)
      .first<{ vote_count: number }>();
    return json({ entity_id, vote_count: shown(entry?.vote_count ?? 0), my_vote_count: myVoteCount }, 200);
  }

  await upsertUser(env, user.uid);

  // 票の INSERT と集計の +1 を 1 つの batch (= 1 トランザクション) で書く。
  // - 上限: INSERT は「いまの自分の票が VOTE_LIMIT 未満」のときだけ入る。上の早道の COUNT と
  //   ここまでのあいだに同じ人の別の投票が入っても、3 票を超えない。
  // - 集計: 読んだ値を書き戻さず相対で +1 し、票が実際に入ったとき (changes() > 0) だけ動かす。
  //   同時の投票で票を取りこぼさず、同じ候補への同時の再送で二重に数えない。
  // - 応答の票数・自分の票数・入っているかは、書いたあとの値を同じ batch で読む。
  const [inserted, , after] = await env.DB.batch<{ c: number; voted: number; vote_count: number | null }>([
    env.DB.prepare(
      `INSERT OR IGNORE INTO poll_votes (poll_id, entity_id, user_id, voted_at,
                                         voter_gender, voter_age, voter_career, voter_brands)
       SELECT ?1, ?2, ?3, datetime('now'), ?4, ?5, ?6, ?7
        WHERE (SELECT COUNT(*) FROM poll_votes WHERE poll_id = ?1 AND user_id = ?3) < ?8`
    ).bind(pollId, entity_id, user.uid, attrs.gender, attrs.age, attrs.career, attrs.brands, VOTE_LIMIT),
    env.DB.prepare(
      `INSERT INTO poll_entries (poll_id, entity_id, vote_count, first_voted_by, first_voted_at)
       SELECT ?, ?, 1, ?, datetime('now') WHERE changes() > 0
       ON CONFLICT(poll_id, entity_id) DO UPDATE SET vote_count = vote_count + 1`
    ).bind(pollId, entity_id, user.uid),
    env.DB.prepare(
      `SELECT (SELECT COUNT(*) FROM poll_votes WHERE poll_id = ?1 AND user_id = ?3) AS c,
              EXISTS (SELECT 1 FROM poll_votes WHERE poll_id = ?1 AND entity_id = ?2 AND user_id = ?3) AS voted,
              (SELECT vote_count FROM poll_entries WHERE poll_id = ?1 AND entity_id = ?2) AS vote_count`
    ).bind(pollId, entity_id, user.uid),
  ]);
  const now = after.results[0];
  const myNow = now?.c ?? myVoteCount;
  const countNow = shown(now?.vote_count ?? 0);
  if (inserted.meta.changes) {
    // ポイントはお題に 1 回だけなので、2 票目からは台帳を読まない。
    if (myVoteCount === 0) await queuePoints(ctx, user.uid, "vote", pollId);
    return json({ entity_id, vote_count: countNow, my_vote_count: myNow }, 201);
  }
  // 入らなかった: 同じ候補への同時の投票が先に入った (再投票と同じ 200) か、同じ人の別の投票が
  // 先に入って上限に達した (早道と同じ 409)。
  if (now?.voted) {
    return json({ entity_id, vote_count: countNow, my_vote_count: myNow }, 200);
  }
  return error("vote limit", 409);
}

// ----------------------------------------------------------------
// DELETE /polls/:id/votes/:entityId — 投票取消 (auth必須)
// ----------------------------------------------------------------
async function deletePollVote(ctx: RouteContext, { id: pollId, entityId, user }: { id: string; entityId: string; user: AuthUser }, p: RawParams): Promise<Response | null> {
  const { env, json, error } = ctx;
  // 締切後は取り消せない (結果と区分の集計が動かないように)。お題の締切と自分の票を 1 文で読む。
  const vote = await env.DB.prepare(
    `SELECT CAST(strftime('%s', p.ends_at) AS INTEGER) AS ends_at, p.hide_interim,
            (SELECT 1 FROM poll_votes WHERE poll_id = p.id AND entity_id = ? AND user_id = ?) AS voted
       FROM polls p WHERE p.id = ?`
  )
    .bind(entityId, user.uid, pollId)
    .first<{ ends_at: number; hide_interim: number; voted: number | null }>();
  if (!vote) return error("Poll not found", 404);
  if (vote.ends_at * 1000 <= Date.now()) return error("Poll has ended", 409);

  const hiddenVotes = vote.hide_interim === 1;
  if (!vote.voted) {
    // 順位を伏せたお題では票数を読まない (0 を返す)。
    const entry = hiddenVotes
      ? null
      : await env.DB.prepare("SELECT vote_count FROM poll_entries WHERE poll_id = ? AND entity_id = ?")
          .bind(pollId, entityId)
          .first<{ vote_count: number }>();
    const myVoteRow = await env.DB.prepare(
      "SELECT COUNT(*) AS c FROM poll_votes WHERE poll_id = ? AND user_id = ?"
    )
      .bind(pollId, user.uid)
      .first<{ c: number }>();
    return json({ entity_id: entityId, vote_count: entry?.vote_count ?? 0, my_vote_count: myVoteRow?.c ?? 0 });
  }

  // 票の DELETE と集計の変更を 1 つの batch で書く。
  // - 集計は票が実際に消えたとき (changes() > 0) だけ相対で -1 する (同じ票の同時の取り消しで二重に減らない)。
  //   1 票の行は減らさず、次の文で行ごと消す (最後の票で同じ行に 2 回書かない)。
  // - その候補の票がもう無ければ、集計の行を同じ batch で消す。事前に読んだ票数で「消すか減らすか」を
  //   決めると、読んでから書くまでに別の人の票が入ったとき、集計が実際より多いまま残ったり 0 票の行が
  //   残ったりした (specs/quint/poll_votes.qnt の tallyDriftsTest・emptyRowRemainsTest)。
  // - 応答の票数と自分の票数は、書いたあとの値を同じ batch で読む。
  const [, , , after] = await env.DB.batch<{ c: number; vote_count: number | null }>([
    env.DB.prepare(
      "DELETE FROM poll_votes WHERE poll_id = ? AND entity_id = ? AND user_id = ?"
    ).bind(pollId, entityId, user.uid),
    env.DB.prepare(
      `UPDATE poll_entries SET vote_count = vote_count - 1
        WHERE poll_id = ? AND entity_id = ? AND vote_count > 1 AND changes() > 0`
    ).bind(pollId, entityId),
    env.DB.prepare(
      `DELETE FROM poll_entries WHERE poll_id = ?1 AND entity_id = ?2
         AND NOT EXISTS (SELECT 1 FROM poll_votes WHERE poll_id = ?1 AND entity_id = ?2)`
    ).bind(pollId, entityId),
    env.DB.prepare(
      `SELECT (SELECT COUNT(*) FROM poll_votes WHERE poll_id = ?1 AND user_id = ?3) AS c,
              (SELECT vote_count FROM poll_entries WHERE poll_id = ?1 AND entity_id = ?2) AS vote_count`
    ).bind(pollId, entityId, user.uid),
  ]);
  const now = after.results[0];

  return json({ entity_id: entityId, vote_count: hiddenVotes ? 0 : (now?.vote_count ?? 0), my_vote_count: now?.c ?? 0 });
}

// ----------------------------------------------------------------
// GET /polls/:id/segments — 投票者の属性ごとの結果 (締切後だけ。docs/POLLS-V2.md §3.4)
// ----------------------------------------------------------------
async function getPollSegments(ctx: RouteContext, { id: pollId }: { id: string }): Promise<Response | null> {
  const { env, url, json, error } = ctx;
  const poll = await env.DB.prepare(
    "SELECT status, CAST(strftime('%s', ends_at) AS INTEGER) AS ends_at FROM polls WHERE id = ?"
  )
    .bind(pollId)
    .first<{ status: string; ends_at: number }>();
  if (!poll || poll.status === "removed" || poll.status === "hidden") return error("Poll not found", 404);
  if (isOpen(poll.status, poll.ends_at)) return error("Poll is still open", 409);
  // 締切後は動かないので 1 時間 Cache API に置く (キーは URL のクエリを含まない)。
  const key = new Request(`${url.origin}/__cache/polls-segments?poll=${encodeURIComponent(pollId)}`);
  const hit = await caches.default.match(key);
  const body = hit ? await hit.json() : await readPollSegments(env.DB, pollId);
  if (!hit) {
    const put = caches.default.put(key, json(body, 200, { "Cache-Control": "public, max-age=3600" }));
    if (ctx.waitUntil) ctx.waitUntil(put);
    else await put;
  }
  return json(body, 200, { "Cache-Control": "public, max-age=3600" });
}

// ----------------------------------------------------------------
// DELETE /polls/:id — お題削除（作成者本人 or admin → status='removed'）
// ----------------------------------------------------------------
async function deletePoll(ctx: RouteContext, { id: pollId, user }: { id: string; user: AuthUser }): Promise<Response | null> {
  const { env, json, error } = ctx;
  const poll = await env.DB.prepare(
    "SELECT id, created_by, status FROM polls WHERE id = ?"
  )
    .bind(pollId)
    .first<{ id: string; created_by: string; status: string }>();

  if (!poll) return error("Poll not found", 404);

  const isAdmin = await checkIsAdmin(env, user.uid);
  if (poll.created_by !== user.uid && !isAdmin) {
    return error("Forbidden", 403);
  }

  await env.DB.prepare("UPDATE polls SET status = 'removed' WHERE id = ?")
    .bind(pollId)
    .run();

  return json({ id: pollId, status: "removed" });
}

/** Cache API に 30 秒置く共有部分の取得。人ごとの値を入れないこと。 */
async function cachedShared(ctx: RouteContext, key: Request, fetcher: () => Promise<any[]>): Promise<any[]> {
  const cached = await caches.default.match(key);
  if (cached) return cached.json();
  const shared = await fetcher();
  const put = caches.default.put(key, ctx.json(shared, 200, { "Cache-Control": "public, max-age=30" }));
  if (ctx.waitUntil) ctx.waitUntil(put);
  else await put;
  return shared;
}

/** 共有部分に人ごとの値 (自分の票数・自分のお題か) を足し、伏せるお題の 1 位を消す。 */
async function personalizePollRows(env: RouteContext["env"], shared: any[], uid: string): Promise<any[]> {
  // 自分の票数: ページのお題だけを (poll_id, user_id) の索引で数える。未ログインは 0。
  const myVotes = new Map<string, { count: number; first: string }>();
  const reported = new Set<string>();
  // 結果を公式の X に投稿した日時。運営にだけ返す (共有のキャッシュには入れない)。
  const xPosted = new Map<string, number>();
  if (uid !== "" && shared.length > 0) {
    // お題の id は JSON の配列 1 つで渡す。D1 は 1 つの文に値を 100 個までしか結べず、
    // 月の一覧 (最大 100 件) で id を 1 つずつ結ぶと自分の uid と合わせて 101 個になり 500 になる。
    const ids = JSON.stringify(shared.map((r) => r.id));
    // 自分の票数と、自分が通報したお題 (アプリは一覧から外して出す。ページの数は変えない)。
    const { results: mine } = await env.DB.prepare(
      // entity_id は MIN(voted_at) の行の値になる (SQLite は MIN / MAX が 1 つなら、ほかの列をその行から取る)。
      `SELECT poll_id, COUNT(*) AS c, entity_id AS first_entity_id, MIN(voted_at) AS first_at, 0 AS reported, NULL AS x_posted_at FROM poll_votes
        WHERE user_id = ?1 AND poll_id IN (SELECT value FROM json_each(?2))
        GROUP BY poll_id
       UNION ALL
       SELECT poll_id, 0 AS c, NULL AS first_entity_id, NULL AS first_at, 1 AS reported, NULL AS x_posted_at FROM poll_reports
        WHERE reporter_id = ?1 AND poll_id IN (SELECT value FROM json_each(?2))
       UNION ALL
       SELECT id, 0, NULL, NULL, 0, CAST(strftime('%s', x_posted_at) AS INTEGER) FROM polls
        WHERE (?3 = 1 OR (SELECT is_admin FROM users WHERE id = ?1) = 1)
          AND id IN (SELECT value FROM json_each(?2)) AND x_posted_at IS NOT NULL`
    ).bind(uid, ids, isAllowlistedAdmin(env, uid) ? 1 : 0).all<any>();
    for (const m of mine) {
      if (m.x_posted_at != null) xPosted.set(m.poll_id, m.x_posted_at);
      else if (m.reported === 1) reported.add(m.poll_id);
      else myVotes.set(m.poll_id, { count: m.c, first: m.first_entity_id });
    }
  }
  // この応答は Cache-Control を付けない (エッジの共有キャッシュに載らない) ので、人ごとの値を入れてよい。
  return shared.map((r) => {
    const hidden = r.hide_interim === true && isOpen(r.status, r.ends_at);
    return {
      ...r,
      // 呼び出した人のお題か (削除の導線を出す判定)。アプリはこれに移り、created_by は後で消す。
      is_own_poll: uid !== "" && r.created_by === uid,
      my_vote_count: myVotes.get(r.id)?.count ?? 0,
      my_first_entity_id: myVotes.get(r.id)?.first ?? null,
      reported_by_me: reported.has(r.id),
      ...(xPosted.has(r.id) ? { x_posted_at: xPosted.get(r.id) } : {}),
      // 開催中に順位を伏せるお題は 1 位も出さない。
      ...(hidden ? { top_entity_id: null, top_vote_count: null, entry_count: null } : {}),
    };
  });
}

/** GET /polls の並び。`key` は軸、`ascending` は向き。 */
export type PollListSort = { key: "ends" | "created" | "votes" | "hot"; ascending: boolean };

/** 急上昇 (sort=hot) で「最近」とみなす時間。 */
export const HOT_WINDOW_HOURS = 48;
/**
 * 急上昇の点 = 直近の人数 ÷ √(票の合計 + これ)。伸びた割合 (直近 ÷ 合計) に、票が多いほど大きい係数を掛けた形。
 * 足す数が小さいほど、数票しか無いお題が割合だけで上に来る (本番の 2026-12-25 のデータで 30 に決めた)。
 */
export const HOT_VOTE_BASE = 30;

/**
 * `sort` / `order` を読む。知らない軸は締切 (ends) に倒す (古いアプリ・打ち間違いでも一覧は出す)。
 * order を省いたときの向きは、締切なら今まで通り (開催中は近い順 = 昇順、終了は新しい順 = 降順)、
 * 作った日時・票数・急上昇は新しい順・多い順・点の高い順 (降順)。急上昇は開催中だけで、終了では締切に倒す。
 */
export function parsePollListSort(sortParam: string | null, orderParam: string | null, isActive: boolean): PollListSort {
  const key: PollListSort["key"] =
    sortParam === "created" || sortParam === "votes" || (sortParam === "hot" && isActive) ? sortParam : "ends";
  const defaultAscending = key === "ends" ? isActive : false;
  const ascending = orderParam === "asc" ? true : orderParam === "desc" ? false : defaultAscending;
  return { key, ascending };
}

/**
 * 並びの ORDER BY。同じ値が並んだときの順も毎回同じにする (offset で読み進めたとき、
 * ページの継ぎ目でお題が重なったり抜けたりしないように)。票数が同じなら締切の近い順。
 * `alias` を省くと列名だけで書く (page の中では sort_votes が SELECT の別名なので、表の名前を付けると引けない)。
 */
function pollListOrderBy(sort: PollListSort, alias?: string): string {
  const dir = sort.ascending ? "ASC" : "DESC";
  const c = (column: string) => (alias ? `${alias}.${column}` : column);
  // 点は 2 乗して比べる (人数は 0 以上なので順は同じ。平方根の関数に頼らない)。
  const hot = `(${c("recent_voters")} * ${c("recent_voters")} * 1.0 / (${c("sort_votes")} + ${HOT_VOTE_BASE}))`;
  switch (sort.key) {
    case "created":
      return `${c("created_at")} ${dir}, ${c("id")} ${dir}`;
    case "votes":
      return `${c("sort_votes")} ${dir}, ${c("ends_at")} ASC, ${c("id")} ASC`;
    case "hot":
      return `${hot} ${dir}, ${c("sort_votes")} ${dir}, ${c("ends_at")} ASC, ${c("id")} ASC`;
    default:
      return `${c("ends_at")} ${dir}, ${c("id")} ${dir}`;
  }
}

/**
 * GET /polls の、誰が見ても同じ部分。人ごとの値 (my_vote_count / is_own_poll) は入れない
 * (Cache API に置くため)。キーの並びは旧応答と同じに保つ (呼び出し側で人ごとの値を差し込む)。
 *
 * 先にお題をページ分だけ選び (page)、そのお題の候補だけを 1 回なめて集計する (agg)。
 * 旧実装は polls と poll_entries を JOIN して GROUP BY してから LIMIT していたので、
 * 条件に合う全お題の候補を毎回読んでいた (1 回 4,000〜7,000 行。D1 の読みの 7 割)。
 *
 * 票数順と急上昇だけは並べる前に合計が要るので、条件に合うお題 (開催中、または終了の 1 か月) の候補を
 * 合計してからページを切る。終了タブは月で絞った後なので、全期間をなめることはない。
 * 急上昇は直近の票だけを voted_at の索引 (migration 0073) で読む。
 */
function fetchPollListShared(
  db: D1Database,
  isActive: boolean,
  month: string | null,
  sort: PollListSort,
  limit: number,
  offset: number,
  v2: boolean,
  category: string | null = null
): Promise<any[]> {
  const timeCondition = isActive ? "p.ends_at > datetime('now')" : "p.ends_at <= datetime('now')";
  // 日本時間の月初〜翌月初を UTC に直した範囲で絞る (idx_polls_status_ends が効く形)。
  const monthStart = month ? `${month}-01` : null;
  const monthCondition = monthStart
    ? "AND p.ends_at >= datetime(?, '-9 hours') AND p.ends_at < datetime(?, '+1 month', '-9 hours')"
    : "";
  // category は呼び出し側で ALL_POLL_CATEGORIES と照合済みの値だけが来る。
  const categoryCondition = category && ALL_POLL_CATEGORIES.includes(category) ? `AND p.category = '${category}'` : "";
  const where = `p.status = 'active' AND ${timeCondition} ${monthCondition} ${categoryCondition} ${v2 ? "" : `AND ${LEGACY_KINDS_SQL}`}`;
  // 急上昇の人数: 直近にはじめて投票した人。前から投票していた人が票を足しても数えない。1 人 3 票まで入るので票では数えない。
  const since = `datetime('now', '-${HOT_WINDOW_HOURS} hours')`;
  const recent =
    sort.key === "hot"
      ? `
    recent AS (
      SELECT v.poll_id, COUNT(DISTINCT v.user_id) AS voters
      FROM poll_votes v
      WHERE v.voted_at >= ${since}
        AND v.poll_id IN (SELECT id FROM scoped)
        AND NOT EXISTS (
          SELECT 1 FROM poll_votes o
          WHERE o.poll_id = v.poll_id AND o.user_id = v.user_id AND o.voted_at < ${since}
        )
      GROUP BY v.poll_id
    ),`
      : "";
  const page =
    sort.key === "votes" || sort.key === "hot"
      ? `
    scoped AS (SELECT id FROM polls p WHERE ${where}),
    totals AS (
      SELECT poll_id, SUM(vote_count) AS votes
      FROM poll_entries
      WHERE poll_id IN (SELECT id FROM scoped)
      GROUP BY poll_id
    ),${recent}
    page AS (
      SELECT p.*, COALESCE(t.votes, 0) AS sort_votes, ${recent ? "COALESCE(rv.voters, 0)" : "NULL"} AS recent_voters
      FROM polls p
      LEFT JOIN totals t ON t.poll_id = p.id
      ${recent ? "LEFT JOIN recent rv ON rv.poll_id = p.id" : ""}
      WHERE p.id IN (SELECT id FROM scoped)
      ORDER BY ${pollListOrderBy(sort)}
      LIMIT ? OFFSET ?
    )`
      : `
    page AS (
      SELECT p.*, 0 AS sort_votes, NULL AS recent_voters FROM polls p
      WHERE ${where}
      ORDER BY ${pollListOrderBy(sort)}
      LIMIT ? OFFSET ?
    )`;
  return fetchPollRows(db, page, monthStart ? [monthStart, monthStart] : [], pollListOrderBy(sort, "p"), limit, offset);
}

/** GET /polls/subjects の共有部分。active は開催中を締切の近い順、all は開催中→終了 (締切の新しい順) で 30 件。 */
function fetchPollSubjectsShared(
  db: D1Database,
  subjects: Array<[string, string]>,
  includeEnded: boolean,
  v2: boolean
): Promise<any[]> {
  const subjectCondition = subjects.map(() => "(p.subject_type = ? AND p.subject_id = ?)").join(" OR ");
  const open = "p.ends_at > datetime('now')";
  const orderBy = includeEnded
    ? `CASE WHEN ${open} THEN 0 ELSE 1 END, CASE WHEN ${open} THEN p.ends_at END ASC, p.ends_at DESC`
    : "p.ends_at ASC";
  const page = `
    page AS (
      SELECT p.*, 0 AS sort_votes, NULL AS recent_voters FROM polls p
      WHERE p.status = 'active' AND (${subjectCondition}) ${includeEnded ? "" : `AND ${open}`} ${v2 ? "" : `AND ${LEGACY_KINDS_SQL}`}
      ORDER BY ${orderBy}
      LIMIT ? OFFSET ?
    )`;
  return fetchPollRows(db, page, subjects.flat(), orderBy, 30, 0);
}

/**
 * お題の行 (一覧・主役つきで共通)。`page` は page (と前置きの CTE) の定義で、LIMIT ? OFFSET ? を 1 回含む。
 * `binds` はその LIMIT より前の ? の値。`orderBy` は最後の並び (p. 付き)。
 */
async function fetchPollRows(
  db: D1Database,
  page: string,
  binds: unknown[],
  orderBy: string,
  limit: number,
  offset: number
): Promise<any[]> {
  // 日付は iOS デコーダ (.secondsSince1970) に合わせ epoch 秒の数値で返す
  const { results } = await db.prepare(`
    WITH ${page},
    agg AS (
      SELECT poll_id,
             SUM(vote_count) AS total_votes,
             COUNT(*) AS entry_count,
             MAX(vote_count) AS top_vote_count
      FROM poll_entries
      WHERE poll_id IN (SELECT id FROM page)
      GROUP BY poll_id
    )
    SELECT
      p.id,
      p.title,
      p.description,
      p.target_type,
      p.created_by,
      CAST(strftime('%s', p.created_at) AS INTEGER) AS created_at,
      CAST(strftime('%s', p.ends_at) AS INTEGER) AS ends_at,
      p.status,
      p.candidate_scope,
      p.scope_brand_ids,
      p.scope_entity_ids,
      p.subject_type,
      p.subject_id,
      p.hide_interim,
      p.reveal_on_vote,
      p.category,
      COALESCE(agg.total_votes, 0) AS total_votes,
      COALESCE(agg.entry_count, 0) AS entry_count,
      (SELECT pe2.entity_id FROM poll_entries pe2 WHERE pe2.poll_id = p.id AND pe2.vote_count > 0
         ORDER BY pe2.vote_count DESC LIMIT 1) AS top_entity_id,
      agg.top_vote_count AS top_vote_count,
      p.recent_voters
    FROM page p
    LEFT JOIN agg ON agg.poll_id = p.id
    ORDER BY ${orderBy}
  `)
    .bind(...binds, limit, offset)
    .all();

  return results.map((r: any) => ({
    id: r.id,
    title: r.title,
    description: r.description,
    target_type: r.target_type,
    created_by: r.created_by,
    is_own_poll: false,
    created_at: r.created_at,
    ends_at: r.ends_at,
    status: r.status,
    candidate_scope: r.candidate_scope ?? "all",
    scope_brand_ids: parseScopeIds(r.scope_brand_ids),
    scope_entity_ids: parseScopeIds(r.scope_entity_ids),
    subject_type: r.subject_type ?? null,
    subject_id: r.subject_id ?? null,
    hide_interim: r.hide_interim === 1,
    reveal_on_vote: r.reveal_on_vote === 1,
    category: r.category ?? null,
    total_votes: r.total_votes,
    entry_count: r.entry_count,
    my_vote_count: 0,
    recent_voters: r.recent_voters ?? null,
    // 一覧行に現在1位の曲/アイドルの写真を出すための ID (まだ無投票なら null → クライアント側で汎用表示)。
    top_entity_id: r.top_entity_id,
    // 1 位の票数 (終了タブの行に「1位 ○○ · N票」と出す)。
    top_vote_count: r.top_entity_id ? r.top_vote_count : null,
  }));
}
