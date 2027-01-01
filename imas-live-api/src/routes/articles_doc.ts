// routes/articles_doc.ts — みんなで書く記事のルートの説明 (OpenAPI)。実装は articles.ts。
// 日時は D1 の文字列 (UTC の "YYYY-MM-DD hh:mm:ss") のまま返る。

import * as v from "valibot";
import { ErrorBody, errors, type RouteDoc } from "../route_doc";
import type { ArticleTargetType } from "./articles";

const TAGS = ["記事"];
const ADMIN = ["運営"];

const TargetType = v.picklist([
  "song_tag", "idol_tag", "unit_tag", "song", "idol", "unit", "event", "term",
] satisfies ArticleTargetType[]);
const nullableString = v.nullable(v.string());
const params = { type: { description: "対象の種類", schema: TargetType }, id: { description: "対象の id (term は言葉そのもの)" } };

const Article = v.object({
  targetType: TargetType,
  targetId: v.string(),
  revisionId: v.number(),
  markdown: v.string(),
  preview: nullableString,
  isInitialAi: v.boolean(),
  revisionCount: v.number(),
  editorCount: v.number(),
  updatedAt: v.string(),
});
const ArticleBody = v.object({ article: v.nullable(Article) });
const conflict = {
  description: "読んだあとに別の版が積まれた。article は今の版",
  schema: v.object({ error: v.literal("conflict"), article: v.nullable(Article) }),
};
const noTarget = { description: "対象のタグが無い", schema: ErrorBody };
const noRevision = { description: "版が無い", schema: ErrorBody };
const hiddenRevision = { description: "伏せられた版", schema: ErrorBody };
const baseRevisionId = v.optional(v.nullable(v.number()));
const Draft = v.object({ markdown: v.string(), baseRevisionId: v.nullable(v.number()), updatedAt: v.string() });
const linked = { targetType: TargetType, targetId: v.string(), preview: nullableString };

export const articlesDocs = {
  list: {
    summary: "記事のある対象の一覧",
    description: "対象の id の順。60 秒キャッシュする。",
    tags: TAGS,
    query: {
      type: { description: "対象の種類", schema: TargetType, required: true },
      limit: { description: "件数 (既定 500、上限 1000)", schema: v.string() },
      after: { description: "続きの位置 (直前の応答の next)", schema: v.string() },
    },
    responses: {
      200: {
        description: "一覧",
        schema: v.object({
          articles: v.array(
            v.object({
              targetId: v.string(),
              preview: nullableString,
              isInitialAi: v.boolean(),
              revisionCount: v.number(),
              updatedAt: v.string(),
            })
          ),
          next: nullableString,
        }),
      },
      400: errors.badRequest,
    },
  },
  wanted: {
    summary: "リンクされているのに記事が無い対象",
    description: "リンクの多い順。",
    tags: TAGS,
    query: {
      type: { description: "対象の種類 (既定 term)", schema: TargetType },
      limit: { description: "件数 (既定 50、上限 200)", schema: v.string() },
    },
    responses: {
      200: {
        description: "一覧",
        schema: v.object({ wanted: v.array(v.object({ targetId: v.string(), refs: v.number() })) }),
      },
      400: errors.badRequest,
    },
  },
  get: {
    summary: "記事を読む",
    description: "記事が無ければ article は null。60 秒キャッシュする。",
    tags: TAGS,
    params,
    responses: { 200: { description: "今の版", schema: ArticleBody }, 400: errors.badRequest },
  },
  put: {
    summary: "記事を書く・直す",
    description: "baseRevisionId に読んだ版の id (記事が無ければ null) を送る。公開すると自分の下書きは消える。",
    tags: TAGS,
    auth: "required",
    params,
    body: v.object({ markdown: v.string(), summary: v.optional(nullableString), baseRevisionId }),
    responses: {
      200: { description: "今の版と同じ本文なので、何も積まなかった", schema: ArticleBody },
      201: { description: "版を積んだ", schema: ArticleBody },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: errors.banned,
      404: noTarget,
      409: conflict,
      429: errors.rateLimited,
    },
  },
  history: {
    summary: "記事の版の一覧",
    description: "新しい順。",
    tags: TAGS,
    params,
    query: {
      limit: { description: "件数 (既定 30、上限 100)", schema: v.string() },
      before: { description: "続きの位置 (直前の応答の next)", schema: v.string() },
    },
    responses: {
      200: {
        description: "版の一覧",
        schema: v.object({
          revisions: v.array(
            v.object({
              id: v.number(),
              createdAt: v.string(),
              editorName: nullableString,
              isAi: v.boolean(),
              summary: nullableString,
              charCount: v.number(),
              charDelta: v.number(),
              revertedFrom: v.nullable(v.number()),
              hidden: v.boolean(),
            })
          ),
          next: v.nullable(v.number()),
        }),
      },
      400: errors.badRequest,
    },
  },
  revision: {
    summary: "記事の版を 1 つ読む",
    tags: TAGS,
    params: { ...params, rev: { description: "版の id" } },
    responses: {
      200: { description: "版の本文", schema: v.object({ id: v.number(), markdown: v.string(), createdAt: v.string() }) },
      400: errors.badRequest,
      404: noRevision,
      410: hiddenRevision,
    },
  },
  revert: {
    summary: "記事を前の版に戻す",
    description: "前の版と同じ本文の、新しい版を積む。",
    tags: TAGS,
    auth: "required",
    params,
    body: v.object({ revisionId: v.number(), baseRevisionId }),
    responses: {
      200: { description: "今の版と同じ本文なので、何も積まなかった", schema: ArticleBody },
      201: { description: "戻した", schema: ArticleBody },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: errors.banned,
      404: noRevision,
      409: conflict,
      410: hiddenRevision,
      429: errors.rateLimited,
    },
  },
  links: {
    summary: "つながっている記事",
    description: "linkedFrom はこの対象へリンクしている記事、related は同じ先へリンクしている記事 (それぞれ 50 件まで)。",
    tags: TAGS,
    params,
    responses: {
      200: {
        description: "つながり",
        schema: v.object({
          linkedFrom: v.array(v.object(linked)),
          related: v.array(v.object({ ...linked, shared: v.number() })),
        }),
      },
      400: errors.badRequest,
    },
  },
  drafts: {
    summary: "自分の記事の下書きの一覧",
    description: "新しい順に 100 件まで。head は本文の先頭 200 文字。",
    tags: TAGS,
    responses: {
      200: {
        description: "下書きの一覧",
        schema: v.object({
          drafts: v.array(
            v.object({
              targetType: TargetType,
              targetId: v.string(),
              head: v.string(),
              baseRevisionId: v.nullable(v.number()),
              updatedAt: v.string(),
            })
          ),
        }),
      },
      401: errors.unauthorized,
    },
  },
  getDraft: {
    summary: "自分の下書きを読む",
    tags: TAGS,
    auth: "required",
    params,
    responses: {
      200: { description: "下書き (無ければ null)", schema: v.object({ draft: v.nullable(Draft) }) },
      400: errors.badRequest,
      401: errors.unauthorized,
    },
  },
  putDraft: {
    summary: "下書きを保存する",
    description: "1 人 100 件まで。書き方は確かめない。",
    tags: TAGS,
    auth: "required",
    params,
    body: v.object({ markdown: v.string(), baseRevisionId }),
    responses: {
      200: { description: "保存した", schema: v.object({ draft: Draft }) },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: errors.banned,
      404: noTarget,
      429: errors.rateLimited,
    },
  },
  deleteDraft: {
    summary: "下書きを消す",
    description: "無くても同じ応答。",
    tags: TAGS,
    auth: "required",
    params,
    responses: {
      200: { description: "消した", schema: v.object({ ok: v.literal(true) }) },
      400: errors.badRequest,
      401: errors.unauthorized,
    },
  },
  hideRevision: {
    summary: "記事の版を伏せる・戻す (運営だけ)",
    tags: ADMIN,
    auth: "required",
    params: { rev: { description: "版の id" } },
    body: v.object({ hidden: v.boolean() }),
    responses: {
      200: { description: "変えたあとの今の版", schema: ArticleBody },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: errors.adminOnly,
      404: noRevision,
    },
  },
  seed: {
    summary: "AI の最初の記事を入れる (運営だけ)",
    description: "版が 1 つも無い対象にだけ入れる。",
    tags: ADMIN,
    auth: "required",
    body: v.object({
      targetType: TargetType,
      items: v.pipe(v.array(v.object({ targetId: v.string(), markdown: v.string() })), v.minLength(1), v.maxLength(50)),
    }),
    responses: {
      200: {
        description: "入れた id と飛ばした id",
        schema: v.object({ inserted: v.array(v.string()), skipped: v.array(v.string()) }),
      },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: errors.adminOnly,
      404: noTarget,
    },
  },
} satisfies Record<string, RouteDoc>;
