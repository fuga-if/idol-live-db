// routes/edits_doc.ts — オープン編集と、編集まわりの運営の操作の説明 (OpenAPI)。
// 実装は edits.ts・admin.ts と、../edits.ts・../feed.ts・../edit_good.ts・../revert.ts・../edit_requests.ts。

import * as v from "valibot";
import type { RevertOutcome } from "../revert";
import { ErrorBody, errors, type RouteDoc } from "../route_doc";

const TAGS = ["編集"];
const ADMIN = ["運営"];

const Fields = v.record(v.string(), v.unknown());
const Op = v.picklist(["create", "update", "delete"]);
const EditOps = v.object({
  ops: v.pipe(
    v.array(v.object({ op: Op, recordType: v.string(), recordName: v.optional(v.string()), fields: v.optional(Fields) })),
    v.minLength(1)
  ),
  summary: v.optional(v.nullable(v.string())),
});

const Outcome = v.picklist([
  "reverted", "already_reverted", "skipped_conflict", "not_found", "not_applied", "forbidden", "failed",
] satisfies RevertOutcome[]);
const RevertResult = v.object({
  batchId: v.number(),
  outcome: Outcome,
  /** 差し戻しを記録した編集の id (outcome が reverted のときだけ)。 */
  revertBatchId: v.optional(v.number()),
  reason: v.optional(v.string()),
});

const FeedPage = v.object({
  items: v.array(
    v.object({
      batchId: v.number(),
      editorDisplayName: v.string(),
      editorAvatarUrl: v.nullable(v.string()),
      editorBanned: v.boolean(),
      isOwnEdit: v.boolean(),
      op: v.string(),
      source: v.string(),
      revertsBatchId: v.nullable(v.number()),
      recordType: v.nullable(v.string()),
      recordName: v.nullable(v.string()),
      summary: v.nullable(v.string()),
      goodCount: v.number(),
      hasUserGood: v.boolean(),
      reverted: v.boolean(),
      createdAt: v.number(),
    })
  ),
  total: v.number(),
  page: v.number(),
  limit: v.number(),
});
const paging = {
  page: { description: "ページ (1 から)", schema: v.string() },
  limit: { description: "件数 (既定 20、上限 50)", schema: v.string() },
};

const Good = (gooded: boolean) => v.object({ batchId: v.number(), goodCount: v.number(), gooded: v.literal(gooded) });
const goodErrors = {
  400: { description: "batchId が不正、または自分の編集", schema: ErrorBody },
  401: errors.unauthorized,
  403: errors.banned,
  404: { description: "編集が無い", schema: ErrorBody },
  409: { description: "まだ反映されていない編集", schema: ErrorBody },
  429: errors.rateLimited,
};
const cloudKitFailed = { description: "CloudKit につながらない・書けない", schema: ErrorBody };

export const editsDocs = {
  feed: {
    summary: "最近の編集",
    description: "新しい順。ログインしていれば、自分の編集か・Good を付けたかも返す。時刻は epoch ミリ秒。",
    tags: TAGS,
    auth: "optional",
    query: {
      record_type: { description: "この種類のレコードを含む編集だけ", schema: v.string() },
      brand_id: { description: "このブランドの編集だけ", schema: v.string() },
      editor_id: { description: "この人の編集だけ", schema: v.string() },
      ...paging,
    },
    responses: { 200: { description: "編集の一覧", schema: FeedPage }, 429: errors.ipLimited },
  },
  mine: {
    summary: "自分の編集",
    tags: TAGS,
    auth: "required",
    query: paging,
    responses: { 200: { description: "編集の一覧 (GET /edits と同じ形)", schema: FeedPage }, 401: errors.unauthorized },
  },
  create: {
    summary: "マスタを編集する",
    description:
      "1 回の要求が 1 つの編集になる。運営以外が書けるのは SongVideo だけで、ほかは POST /edit-requests を使う。1 件でも不正なら何も書かない。",
    tags: TAGS,
    auth: "required",
    body: EditOps,
    responses: {
      200: {
        description: "反映した。create の recordName はサーバーが決める",
        schema: v.object({
          ok: v.literal(true),
          batchId: v.number(),
          results: v.array(
            v.object({ recordType: v.string(), recordName: v.string(), op: Op, ok: v.literal(true), fields: v.nullable(Fields) })
          ),
          /** CloudKit には反映したが、履歴を書けなかった。 */
          warning: v.optional(v.literal("history_not_recorded")),
        }),
      },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: errors.banned,
      410: { description: "終了した種類 (SongCall)", schema: ErrorBody },
      413: { description: "本文か件数が大きすぎる", schema: ErrorBody },
      422: { description: "修正リクエストで送る種類", schema: ErrorBody },
      429: errors.rateLimited,
      502: cloudKitFailed,
    },
  },
  request: {
    summary: "マスタの修正をリクエストする",
    description: "GitHub の issue にする。CloudKit には書かない。本文は 256 KB まで。",
    tags: TAGS,
    auth: "required",
    body: EditOps,
    responses: {
      201: {
        description: "issue を作った",
        schema: v.object({ ok: v.literal(true), issueNumber: v.number(), issueUrl: v.string() }),
      },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: errors.banned,
      413: { description: "本文が大きすぎる", schema: ErrorBody },
      429: errors.rateLimited,
      502: { description: "GitHub に書けなかった", schema: ErrorBody },
      503: { description: "サーバーの設定が無い", schema: ErrorBody },
    },
  },
  good: {
    summary: "編集に Good を付ける",
    tags: TAGS,
    auth: "required",
    responses: { 200: { description: "付けた (付けてあっても同じ)", schema: Good(true) }, ...goodErrors },
  },
  ungood: {
    summary: "編集の Good を外す",
    tags: TAGS,
    auth: "required",
    responses: { 200: { description: "外した (付けていなくても同じ)", schema: Good(false) }, ...goodErrors },
  },
  revert: {
    summary: "編集を 1 つ差し戻す (本人か運営)",
    description: "後から別の編集が入っていれば差し戻さない (skipped_conflict)。運営は force で押し切れる。",
    tags: TAGS,
    auth: "required",
    body: v.object({ force: v.optional(v.boolean()) }),
    bodyOptional: true,
    responses: {
      200: { description: "差し戻した、差し戻し済み、または競合で飛ばした", schema: RevertResult },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: { description: "本人でも運営でもない", schema: v.union([RevertResult, ErrorBody]) },
      404: { description: "編集が無い", schema: v.union([RevertResult, ErrorBody]) },
      409: { description: "まだ反映されていない編集", schema: RevertResult },
      502: { description: "CloudKit に書けなかった", schema: RevertResult },
    },
  },
  history: {
    summary: "レコードの編集履歴",
    description: "新しい順。続きは next を before に渡す。時刻は epoch ミリ秒。",
    tags: TAGS,
    query: {
      limit: { description: "件数 (既定 30、上限 100)", schema: v.string() },
      before: { description: "続きの位置 (直前の応答の next)", schema: v.string() },
    },
    responses: {
      200: {
        description: "編集履歴",
        schema: v.object({
          history: v.array(
            v.object({
              id: v.number(),
              batchId: v.number(),
              op: v.string(),
              changedFields: v.array(v.string()),
              before: v.nullable(Fields),
              after: v.nullable(Fields),
              editorName: v.string(),
              source: v.string(),
              modifiedAt: v.number(),
              createdAt: v.number(),
              reverted: v.boolean(),
            })
          ),
          next: v.nullable(v.string()),
        }),
      },
      400: errors.badRequest,
    },
  },
  ban: {
    summary: "ユーザーを BAN する (運営だけ)",
    description: "その人が付けた Good を外し、その人の投稿で出ている歌詞を非公開にする。",
    tags: ADMIN,
    body: v.object({ user_id: v.string() }),
    responses: {
      200: { description: "BAN した", schema: v.object({ banned: v.string() }) },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: errors.adminOnly,
    },
  },
  revertUser: {
    summary: "ユーザーの編集をまとめて差し戻す (運営だけ)",
    description: "dryRun なら書かずに結果の予測だけ返す (BAN もしない)。",
    tags: ADMIN,
    auth: "required",
    body: v.object({
      userId: v.string(),
      since: v.optional(v.number()),
      alsoBan: v.optional(v.boolean()),
      force: v.optional(v.boolean()),
      dryRun: v.optional(v.boolean()),
    }),
    responses: {
      200: {
        description: "差し戻した数と、編集ごとの結果",
        schema: v.object({
          userId: v.string(),
          banned: v.boolean(),
          reverted: v.number(),
          skipped: v.number(),
          failed: v.number(),
          alreadyReverted: v.number(),
          dryRun: v.boolean(),
          items: v.array(RevertResult),
        }),
      },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: errors.adminOnly,
    },
  },
  userEdits: {
    summary: "ユーザーの編集の一覧 (運営だけ)",
    tags: ADMIN,
    auth: "required",
    query: {
      limit: { description: "件数 (既定 50、上限 200)", schema: v.string() },
      offset: { description: "読み飛ばす件数", schema: v.string() },
      unreverted_only: { description: "true なら差し戻していないものだけ", schema: v.string() },
    },
    responses: {
      200: {
        description: "編集の一覧。時刻は epoch ミリ秒",
        schema: v.object({
          user: v.object({ uid: v.string(), displayName: v.nullable(v.string()), isBanned: v.boolean() }),
          total: v.number(),
          unreverted: v.number(),
          edits: v.array(
            v.object({
              batchId: v.number(),
              op: v.string(),
              source: v.string(),
              summary: v.nullable(v.string()),
              recordType: v.nullable(v.string()),
              recordName: v.nullable(v.string()),
              opCount: v.number(),
              reverted: v.boolean(),
              revertedAt: v.nullable(v.number()),
              createdAt: v.number(),
            })
          ),
        }),
      },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: errors.adminOnly,
    },
  },
} satisfies Record<string, RouteDoc>;
