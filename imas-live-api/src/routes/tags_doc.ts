// routes/tags_doc.ts — タグのルートの説明 (OpenAPI)。iOS: Models/CommunityModels.swift の CommunityTag など。
//
// 3 つのプール (曲・アイドル・ユニット) は同じ形なので、説明もプールから作る。
// 違うのは対象の ID のキー (song_id 等)・並べるキー (songs 等)・類似の行の形だけ。

import * as v from "valibot";
import { ErrorBody, errors, type RouteDoc } from "../route_doc";
import type { TagPool } from "./tags";

const NAME: Record<TagPool["listKey"], string> = { songs: "曲", idols: "アイドル", units: "ユニット" };

/** 語彙の行 (作成・詳細・更新)。is_official は D1 の 0 / 1 のまま返る。日時は epoch 秒。 */
const Tag = v.object({
  id: v.string(),
  name: v.string(),
  description: v.nullable(v.string()),
  category: v.nullable(v.string()),
  color: v.nullable(v.string()),
  created_at: v.number(),
  updated_at: v.nullable(v.number()),
  is_official: v.number(),
  status: v.picklist(["active", "under_review", "removed"]),
});
const notFound = { description: "タグが無い (消したタグを含む)", schema: ErrorBody };
const ipLimited = { description: "IP の枠が尽きた、または日次の上限", schema: ErrorBody };

/** 対象に付いたタグ (曲詳細の束ねにも載る)。 */
export const EntityTags = v.object({
  tags: v.array(
    v.object({
      id: v.string(),
      name: v.string(),
      color: v.nullable(v.string()),
      category: v.nullable(v.string()),
      vote_count: v.number(),
    })
  ),
  my_tag_ids: v.array(v.string()),
});
/** 似ている曲の 1 行 (曲詳細の束ねにも載る)。 */
export const SimilarSongRow = v.object({ song_id: v.string(), shared_tags: v.number(), vote_score: v.number(), score: v.number() });

export function tagDocs(pool: TagPool) {
  const what = NAME[pool.listKey];
  const tags = [`${what}のタグ`];
  const key = pool.entityKey;
  const similarRow =
    pool.listKey === "songs"
      ? SimilarSongRow
      : v.object({ [key]: v.string(), shared_tags: v.number(), score: v.number() });
  return {
    create: {
      summary: `${what}のタグを作る`,
      description: "1 端末 1 日 10 件まで (3 プール共有)。同じ名前があれば作らずに 409 でそのタグを返す。",
      tags,
      body: v.object({
        name: v.pipe(v.string(), v.minLength(1), v.maxLength(30)),
        description: v.optional(v.nullable(v.pipe(v.string(), v.maxLength(300)))),
        category: v.optional(v.nullable(v.pipe(v.string(), v.maxLength(30)))),
        color: v.optional(v.nullable(v.string())),
      }),
      responses: {
        201: { description: "作った", schema: v.object({ tag: Tag, created: v.literal(true) }) },
        400: errors.badRequest,
        409: { description: "同じ名前のタグがある", schema: v.object({ tag: Tag, created: v.literal(false) }) },
        429: ipLimited,
      },
    },
    list: {
      summary: `${what}のタグの一覧`,
      description: "既定で 1000 件まで (上限 2000)。60 秒キャッシュする。",
      tags,
      query: {
        search: { description: "名前の部分一致", schema: v.string() },
        category: { description: "分類で絞る", schema: v.string() },
        sort: { description: "popular (付いた数、既定)・recent (新しい順)・それ以外は名前順", schema: v.string() },
        limit: { description: "件数", schema: v.string() },
        offset: { description: "読み飛ばす件数 (上限 10000)", schema: v.string() },
      },
      responses: {
        200: {
          description: "タグの一覧と総数",
          schema: v.object({
            tags: v.array(
              v.object({
                id: v.string(),
                name: v.string(),
                description_preview: v.nullable(v.string()),
                category: v.nullable(v.string()),
                color: v.nullable(v.string()),
                created_at: v.number(),
                total_uses: v.number(),
              })
            ),
            total: v.number(),
          }),
        },
      },
    },
    detail: {
      summary: `${what}のタグの詳細と、付いている${what}`,
      description: `付いている${what}は票数の多い順に全件 (1000 件まで)。`,
      tags,
      responses: {
        200: {
          description: "タグの詳細",
          schema: v.object({ tag: Tag, [pool.listKey]: v.array(v.object({ [key]: v.string(), vote_count: v.number() })) }),
        },
        400: errors.badRequest,
        404: notFound,
      },
    },
    update: {
      summary: `${what}のタグの説明・分類・色を変える`,
      description: "null を送ると消す。送らない項目は変えない。説明が変われば履歴に残る。マスタの編集と同じ日次の枠を使う。",
      tags,
      body: v.object({
        description: v.optional(v.nullable(v.pipe(v.string(), v.maxLength(300)))),
        category: v.optional(v.nullable(v.pipe(v.string(), v.maxLength(30)))),
        color: v.optional(v.nullable(v.string())),
      }),
      responses: {
        200: { description: "変えた", schema: v.object({ tag: Tag }) },
        400: errors.badRequest,
        401: errors.unauthorized,
        403: { description: "BAN されたアカウント、または消したタグ", schema: ErrorBody },
        404: notFound,
        429: errors.rateLimited,
      },
    },
    remove: {
      summary: `${what}のタグを消す (運営だけ)`,
      adminOnly: true,
      description: "status を removed にするだけで、付いた記録は残す。消し済みでも同じ応答。",
      tags,
      responses: {
        200: { description: "消した", schema: v.object({ id: v.string(), status: v.literal("removed") }) },
        400: errors.badRequest,
        401: errors.unauthorized,
        403: { description: "運営ではない", schema: ErrorBody },
        404: notFound,
      },
    },
    history: {
      summary: `${what}のタグの説明の編集履歴`,
      description: "新しい順。編集者は先頭 8 文字だけ返す。",
      tags,
      query: {
        limit: { description: "件数 (既定 30、上限 100)", schema: v.string() },
        before: { description: "続きの位置。直前のページ末尾の行の id", schema: v.string() },
      },
      responses: {
        200: {
          description: "編集履歴",
          schema: v.array(
            v.object({
              id: v.number(),
              tag_id: v.string(),
              description_after: v.nullable(v.string()),
              description_before: v.nullable(v.string()),
              edited_by: v.nullable(v.string()),
              edited_at: v.number(),
            })
          ),
        },
        400: errors.badRequest,
      },
    },
    report: {
      summary: `${what}のタグを通報する`,
      description: "同じ端末は 1 日 1 回。3 件で under_review になる。",
      tags,
      body: v.object({ reason: v.optional(v.nullable(v.string())) }),
      responses: {
        200: { description: "通報した", schema: v.object({ ok: v.literal(true), total_reports: v.number() }) },
        400: errors.badRequest,
        404: notFound,
        429: { description: "今日はもう通報した、または IP の枠が尽きた", schema: ErrorBody },
      },
    },
    apply: {
      summary: `${what}にタグを付ける`,
      description: "無いタグ・この端末が付け済みのタグは飛ばす。付けたタグの id だけを返す。",
      tags,
      body: v.object({ tag_ids: v.array(v.string()) }),
      responses: {
        200: { description: "付けた", schema: v.object({ [key]: v.string(), applied_tag_ids: v.array(v.string()) }) },
        400: errors.badRequest,
        429: ipLimited,
      },
    },
    entityTags: {
      summary: `${what}に付いたタグ`,
      description: "票数の多い順。X-Device-Id を付けると、その端末が付けたタグの id も返す。",
      tags,
      responses: {
        200: { description: "タグの一覧", schema: EntityTags },
        400: errors.badRequest,
      },
    },
    detach: {
      summary: `${what}からタグを外す (この端末が付けたもの)`,
      tags,
      responses: {
        200: {
          description: "外した (付けていなければ removed: false)",
          schema: v.object({ [key]: v.string(), tag_id: v.string(), removed: v.boolean() }),
        },
        400: errors.badRequest,
        429: ipLimited,
      },
    },
    similar: {
      summary: `タグが似ている${what}`,
      description:
        pool.listKey === "songs"
          ? "減衰つき Jaccard の高い順 (limit は既定 10、上限 50)。10 分キャッシュする。"
          : "共有タグ数 → 票数の合計の順 (limit は既定 10、上限 30)。10 分キャッシュする。",
      tags,
      query: { limit: { description: "件数", schema: v.string() } },
      responses: {
        200: { description: `似ている${what}`, schema: v.object({ [key]: v.string(), [pool.listKey]: v.array(similarRow) }) },
        400: errors.badRequest,
      },
    },
  } satisfies Record<string, RouteDoc>;
}

const ActivityTag = { tag_id: v.string(), tag_name: v.string(), tag_color: v.nullable(v.string()) };
const Domain = v.picklist(["song", "idol"]);

export const tagActivityDoc: RouteDoc = {
  summary: "タグ付けの盛り上がり (曲とアイドル)",
  description: "直近のタグ付け・期間内に多く付いたタグ・急に付いた曲とアイドル。運営が入れた票は除く。10 分キャッシュする。",
  tags: ["曲のタグ", "アイドルのタグ"],
  query: { window_days: { description: "期間の日数 (既定 7、1〜30)", schema: v.string() } },
  responses: {
    200: {
      description: "盛り上がり",
      schema: v.object({
        window_days: v.number(),
        recent: v.array(
          v.object({ domain: Domain, entity_id: v.string(), ...ActivityTag, tag_category: v.nullable(v.string()), created_at: v.number() })
        ),
        trending_tags: v.array(
          v.object({ domain: Domain, ...ActivityTag, tag_category: v.nullable(v.string()), recent_count: v.number(), total_count: v.number() })
        ),
        rising_entities: v.array(v.object({ domain: Domain, entity_id: v.string(), ...ActivityTag, recent_count: v.number() })),
      }),
    },
  },
};
