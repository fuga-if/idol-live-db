// routes/notes_doc.ts — ブログ (ノート)・下書き・画像・書き手のルートの説明 (OpenAPI)。
// 実装は notes.ts・note_images.ts。日時は D1 の文字列 (UTC の "YYYY-MM-DD hh:mm:ss") のまま返る。

import * as v from "valibot";
import { ErrorBody, errors, type RouteDoc } from "../route_doc";
import type { NoteKind } from "./notes";

const TAGS = ["ブログ"];
const DRAFTS = ["ブログの下書き"];
const IMAGES = ["ブログの画像"];
const WRITERS = ["書き手"];

const Kind = v.picklist(["report", "oshi", "songs", "ranking", "free"] satisfies NoteKind[]);
const nullableString = v.nullable(v.string());
const notFound = { description: "ブログが無い", schema: ErrorBody };
const hidden = { description: "伏せられたブログ", schema: ErrorBody };
const noWriter = { description: "書き手がいない", schema: ErrorBody };
const noDraft = { description: "下書きが無い", schema: ErrorBody };

const listItem = {
  id: v.string(),
  kind: Kind,
  title: v.string(),
  preview: nullableString,
  charCount: v.number(),
  /** showIds の先頭 (1 公演しか知らない古いアプリ向け)。 */
  showId: nullableString,
  showIds: v.array(v.string()),
  likeCount: v.number(),
  publishedAt: v.string(),
  updatedAt: v.string(),
  author: v.object({ name: v.string(), publicId: nullableString, handle: nullableString, avatarUrl: nullableString }),
};

const ShowSummary = v.object({
  id: v.string(),
  title: v.string(),
  eventName: nullableString,
  day: nullableString,
  date: nullableString,
  venue: nullableString,
  color: nullableString,
  themeKey: nullableString,
  path: v.string(),
  songCount: v.number(),
});
const Cover = v.object({
  tiles: v.array(
    v.object({ kind: v.picklist(["song", "idol", "unit"]), title: v.string(), artworkUrl: nullableString, themeKey: nullableString })
  ),
  brand: nullableString,
  themeKey: nullableString,
});

const Note = v.object({ ...listItem, markdown: v.string() });
/** show・shows・cover は `?with=show` のときだけ。 */
const ListItem = v.object({
  ...listItem,
  show: v.optional(v.nullable(ShowSummary)),
  shows: v.optional(v.array(ShowSummary)),
  cover: v.optional(v.nullable(Cover)),
});
const Page = v.object({ notes: v.array(ListItem), next: nullableString });

const NoteInput = v.object({
  kind: Kind,
  title: v.pipe(v.string(), v.maxLength(80)),
  markdown: v.string(),
  showIds: v.optional(v.pipe(v.array(v.string()), v.maxLength(8))),
  showId: v.optional(nullableString),
  /** 公開・書き直しと同時に消す下書き。 */
  draftId: v.optional(v.string()),
});
const DraftInput = v.object({
  kind: Kind,
  title: v.optional(v.string()),
  markdown: v.optional(v.string()),
  showIds: v.optional(v.array(v.string())),
  showId: v.optional(nullableString),
  noteId: v.optional(nullableString),
});
const draftFields = {
  id: v.string(),
  noteId: nullableString,
  kind: Kind,
  title: v.string(),
  showId: nullableString,
  showIds: v.array(v.string()),
  updatedAt: v.string(),
};

const limit = { description: "件数 (既定 20、上限 50)", schema: v.string() };
const before = { description: "続きの位置 (直前の応答の next)", schema: v.string() };
const withShow = { description: "show なら、付けた公演の要約とサムネの材料も返す", schema: v.string() };

const actionErrors = {
  401: errors.unauthorized,
  403: errors.banned,
  404: notFound,
  429: errors.rateLimited,
};
const liked = { description: "今の状態と人数", schema: v.object({ liked: v.boolean(), likeCount: v.number() }) };
const bookmarked = { description: "今の状態", schema: v.object({ bookmarked: v.boolean() }) };
const following = { description: "今の状態", schema: v.object({ following: v.boolean() }) };
const writerParam = { handle: { description: "書き手の公開 id、または @ID (先頭に @ を付ける)" } };

export const notesDocs = {
  list: {
    summary: "ブログの一覧",
    description: "60 秒キャッシュする。popular は直近 30 日の公開分だけで、続きは無い (next は null)。",
    tags: TAGS,
    query: {
      sort: { description: "latest (新しい順、既定)・popular (いいねの多い順)", schema: v.picklist(["latest", "popular"]) },
      kind: { description: "種類で絞る", schema: Kind },
      limit,
      before,
      with: withShow,
    },
    responses: { 200: { description: "ブログの一覧", schema: Page }, 400: errors.badRequest },
  },
  create: {
    summary: "ブログを公開する",
    tags: TAGS,
    auth: "required",
    body: NoteInput,
    responses: {
      201: { description: "公開した", schema: v.object({ note: v.nullable(Note) }) },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: errors.banned,
      429: { description: "日次の枠か、1 日に公開できる数の上限", schema: errors.limited.schema },
    },
  },
  mine: {
    summary: "自分のブログ",
    description: "伏せられたものも返す。新しい順に 200 件まで。",
    tags: TAGS,
    responses: {
      200: {
        description: "自分のブログ",
        schema: v.object({ notes: v.array(v.object({ ...listItem, status: v.picklist(["published", "hidden"]) })) }),
      },
      401: errors.unauthorized,
    },
  },
  bookmarks: {
    summary: "ブックマークしたブログ",
    description: "ブックマークした順に 200 件まで。",
    tags: TAGS,
    responses: {
      200: { description: "ブログの一覧", schema: v.object({ notes: v.array(v.object(listItem)) }) },
      401: errors.unauthorized,
    },
  },
  following: {
    summary: "フォロー中の書き手のブログ",
    tags: TAGS,
    query: { limit, before },
    responses: { 200: { description: "ブログの一覧", schema: Page }, 401: errors.unauthorized },
  },
  setlistSongs: {
    summary: "公演のセトリの曲 (書く画面で差し込む用)",
    description: "歌った曲だけ。position は 1 から。60 秒キャッシュする。",
    tags: TAGS,
    responses: {
      200: {
        description: "公演名と曲",
        schema: v.object({
          name: v.string(),
          songs: v.array(
            v.object({
              showId: v.string(),
              position: v.number(),
              section: v.string(),
              title: v.string(),
              sub: v.string(),
              artworkUrl: nullableString,
              appleMusicId: nullableString,
            })
          ),
        }),
      },
      400: errors.badRequest,
      404: { description: "公演が無い", schema: ErrorBody },
    },
  },
  songCards: {
    summary: "曲のカードの中身 (書く画面で差し込む用)",
    description: "見つからない曲は返さない。60 秒キャッシュする。",
    tags: TAGS,
    query: { ids: { description: "曲の id をカンマ区切りで 50 件まで", schema: v.string() } },
    responses: {
      200: {
        description: "曲",
        schema: v.object({
          songs: v.array(
            v.object({
              songId: v.string(),
              title: v.string(),
              sub: v.string(),
              artworkUrl: nullableString,
              appleMusicId: nullableString,
              detail: v.string(),
            })
          ),
        }),
      },
      400: errors.badRequest,
    },
  },
  byRef: {
    summary: "曲・公演などに触れているブログ",
    tags: TAGS,
    params: { kind: { description: "対象の種類 (song・idol・unit・event・show など)" }, id: { description: "対象の id" } },
    query: { limit, before, with: withShow },
    responses: { 200: { description: "ブログの一覧", schema: Page }, 400: errors.badRequest },
  },
  detail: {
    summary: "ブログを 1 つ読む (Markdown)",
    tags: TAGS,
    responses: { 200: { description: "ブログ", schema: v.object({ note: Note }) }, 404: notFound, 410: hidden },
  },
  rendered: {
    summary: "ブログを 1 つ読む (HTML)",
    description: "本文を HTML にし、差し込みを埋めて返す。",
    tags: TAGS,
    responses: {
      200: {
        description: "ブログと本文の HTML",
        schema: v.object({
          note: v.object({ ...listItem, show: v.nullable(ShowSummary), shows: v.array(ShowSummary), cover: Cover }),
          html: v.string(),
        }),
      },
      404: notFound,
      410: hidden,
    },
  },
  update: {
    summary: "自分のブログを書き直す",
    description: "showIds も showId も送らなければ、付けた公演はそのまま。",
    tags: TAGS,
    auth: "required",
    body: NoteInput,
    responses: {
      200: { description: "書き直した", schema: v.object({ note: v.nullable(Note) }) },
      400: errors.badRequest,
      ...actionErrors,
      403: { description: "自分のブログではない、または BAN されたアカウント", schema: ErrorBody },
    },
  },
  remove: {
    summary: "自分のブログを消す",
    description: "ほかのブログで使っていない画像も消す。",
    tags: TAGS,
    auth: "required",
    responses: {
      200: { description: "消した", schema: v.object({ id: v.string(), status: v.literal("removed") }) },
      ...actionErrors,
      403: { description: "自分のブログではない、または BAN されたアカウント", schema: ErrorBody },
    },
  },
  myState: {
    summary: "ブログに対する自分の状態",
    tags: TAGS,
    auth: "required",
    responses: {
      200: {
        description: "いいね・ブックマーク・書き手のフォロー・通報・自分のものか",
        schema: v.object({
          liked: v.boolean(),
          bookmarked: v.boolean(),
          following: v.boolean(),
          reported: v.boolean(),
          mine: v.boolean(),
        }),
      },
      401: errors.unauthorized,
    },
  },
  like: { summary: "ブログにいいねする", tags: TAGS, auth: "required", responses: { 200: liked, ...actionErrors } },
  unlike: { summary: "ブログのいいねを外す", tags: TAGS, auth: "required", responses: { 200: liked, ...actionErrors } },
  bookmark: { summary: "ブログをブックマークする", tags: TAGS, auth: "required", responses: { 200: bookmarked, ...actionErrors } },
  unbookmark: {
    summary: "ブログのブックマークを外す",
    tags: TAGS,
    auth: "required",
    responses: { 200: bookmarked, ...actionErrors },
  },
  report: {
    summary: "ブログを通報する",
    description: "通報が一定の人数に達すると自動で伏せる。2 回目からは数えない。detail は 500 文字で切る。",
    tags: TAGS,
    auth: "required",
    body: v.object({
      reason: v.picklist(["spam", "abuse", "rights", "lyrics", "privacy", "other"]),
      detail: v.optional(v.string()),
    }),
    responses: {
      200: { description: "通報した", schema: v.object({ reported: v.literal(true) }) },
      400: { description: "理由が不正、または自分のブログ", schema: ErrorBody },
      ...actionErrors,
    },
  },
  moderate: {
    summary: "ブログを伏せる・戻す・消す (運営だけ)",
    tags: ["運営"],
    auth: "required",
    body: v.object({ status: v.picklist(["published", "hidden", "removed"]) }),
    responses: {
      200: {
        description: "変えた",
        schema: v.object({ id: v.string(), status: v.picklist(["published", "hidden", "removed"]) }),
      },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: errors.adminOnly,
      404: notFound,
    },
  },
  writer: {
    summary: "書き手と、その人のブログ",
    description: "手放してから 30 日以内の @ID なら、持ち主の今の @ID を movedTo で返す。60 秒キャッシュする。",
    tags: WRITERS,
    params: writerParam,
    query: { with: withShow },
    responses: {
      200: {
        description: "書き手と、公開中のブログ (100 件まで)。または今の @ID",
        schema: v.union([
          v.object({
            writer: v.object({
              publicId: v.string(),
              handle: nullableString,
              name: v.string(),
              avatarUrl: nullableString,
              followerCount: v.number(),
              noteCount: v.number(),
            }),
            notes: v.array(ListItem),
          }),
          v.object({ movedTo: v.string() }),
        ]),
      },
      404: noWriter,
    },
  },
  follow: {
    summary: "書き手をフォローする",
    tags: WRITERS,
    auth: "required",
    params: writerParam,
    responses: {
      200: following,
      400: { description: "自分はフォローできない", schema: ErrorBody },
      ...actionErrors,
      404: noWriter,
    },
  },
  unfollow: {
    summary: "書き手のフォローを外す",
    tags: WRITERS,
    auth: "required",
    params: writerParam,
    responses: {
      200: following,
      400: { description: "自分は対象にできない", schema: ErrorBody },
      ...actionErrors,
      404: noWriter,
    },
  },
  drafts: {
    summary: "自分の下書きの一覧",
    description: "新しい順に 30 件まで。head は本文の先頭 200 文字。",
    tags: DRAFTS,
    responses: {
      200: {
        description: "下書きの一覧",
        schema: v.object({ drafts: v.array(v.object({ ...draftFields, head: v.string() })) }),
      },
      401: errors.unauthorized,
    },
  },
  createDraft: {
    summary: "下書きを作る",
    description: "noteId を付けると、そのブログの書き直しの下書きになる。",
    tags: DRAFTS,
    auth: "required",
    body: DraftInput,
    responses: {
      201: { description: "作った", schema: v.object({ id: v.string(), updatedAt: nullableString }) },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: { description: "自分のブログではない、または BAN されたアカウント", schema: ErrorBody },
      409: { description: "下書きの数の上限 (30)", schema: ErrorBody },
      429: errors.rateLimited,
    },
  },
  draft: {
    summary: "下書きを 1 つ読む",
    tags: DRAFTS,
    auth: "required",
    responses: {
      200: { description: "下書き", schema: v.object({ draft: v.object({ ...draftFields, markdown: v.string() }) }) },
      401: errors.unauthorized,
      404: noDraft,
    },
  },
  updateDraft: {
    summary: "下書きを保存する",
    description: "baseUpdatedAt (最後に読んだ updatedAt) を送ると、別の端末が先に保存していたときに上書きせず 409 を返す。",
    tags: DRAFTS,
    auth: "required",
    body: v.object({ ...DraftInput.entries, baseUpdatedAt: v.optional(v.string()) }),
    responses: {
      200: { description: "保存した", schema: v.object({ id: v.string(), updatedAt: v.string() }) },
      400: errors.badRequest,
      401: errors.unauthorized,
      403: { description: "自分のブログではない、または BAN されたアカウント", schema: ErrorBody },
      404: noDraft,
      409: { description: "別の端末が先に保存した", schema: v.object({ error: v.string(), conflict: v.literal(true) }) },
      429: errors.rateLimited,
    },
  },
  removeDraft: {
    summary: "下書きを消す",
    description: "無くても同じ応答。",
    tags: DRAFTS,
    auth: "required",
    responses: {
      200: { description: "消した", schema: v.object({ deleted: v.literal(true) }) },
      401: errors.unauthorized,
    },
  },
  uploadImage: {
    summary: "ブログの画像を上げる",
    description: "本文は画像のバイト列。種類は中身で決め、付帯情報は外す。30 日使われなければ消える。",
    tags: IMAGES,
    bodyContentTypes: ["image/jpeg", "image/png", "image/webp", "image/gif"],
    responses: {
      201: { description: "上げた。url を本文に書く", schema: v.object({ id: v.string(), url: v.string() }) },
      400: { description: "画像が壊れている", schema: ErrorBody },
      401: errors.unauthorized,
      403: errors.banned,
      413: { description: "大きすぎる", schema: ErrorBody },
      415: { description: "JPEG・PNG・WebP・GIF ではない", schema: ErrorBody },
      429: { description: "日次の枠か、1 人の枚数の上限", schema: errors.limited.schema },
      503: { description: "画像の置き場が使えない", schema: ErrorBody },
    },
  },
  removeImage: {
    summary: "自分の画像を消す",
    tags: IMAGES,
    responses: {
      200: { description: "消した", schema: v.object({ deleted: v.literal(true) }) },
      401: errors.unauthorized,
      404: { description: "画像が無い", schema: ErrorBody },
    },
  },
  imageFile: {
    summary: "ブログの画像の中身",
    description: "公開中のブログの画像と、上げたばかりの画像だけ返す。10 分キャッシュする。",
    tags: IMAGES,
    params: { file: { description: "画像の id と拡張子 (jpg・png・webp・gif)" } },
    responses: { 200: { description: "画像", contentType: "image/*" }, 404: { description: "画像が無い", schema: ErrorBody } },
  },
} satisfies Record<string, RouteDoc>;
